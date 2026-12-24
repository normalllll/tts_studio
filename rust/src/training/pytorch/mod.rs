//! Turns LoRA weights in a PyTorch file into safetensors, without PyTorch and
//! without running code the file names.
//!
//! `torch.save` writes a pickle that describes the objects and the raw data of
//! each storage: as entries of a zip archive since PyTorch 1.6, one after the
//! other before. `pickle` reads the description, `tensor` copies the data.

mod pickle;
mod tensor;
#[cfg(test)]
pub mod tests;

use crate::{
    api::problem::{Problem, ProblemCode},
    files::file_name,
};
use pickle::{Pickle, Storages, Value};
use std::{
    collections::BTreeMap,
    fmt,
    fs::File,
    io::{self, BufReader, Read, Seek, SeekFrom},
    path::Path,
};
use tensor::Tensor;
use tokio_util::sync::CancellationToken;
use zip::{result::ZipError, CompressionMethod, ZipArchive};

/// The bytes a LoRA may have as safetensors. Larger than any real one; stops
/// small files that repeat their data to fill the disk.
const LIMIT: u64 = 8 << 30;

/// What stopped a conversion.
#[derive(Debug)]
pub enum Error {
    Cancelled,
    /// Bytes needed and available, when known in advance.
    DiskFull(Option<(u64, u64)>),
    OutputExists,
    /// The file names something other than tensors, which was not run.
    Unsafe(String),
    Damaged(&'static str),
    NotLora,
    /// A checkpoint to continue a training from, with more than the LoRA.
    TrainingState,
    /// Not a PyTorch file this module reads; the text says what it is.
    UnsupportedFormat(String),
    /// A sparse, quantized or other tensor safetensors cannot hold.
    UnsupportedTensor(&'static str),
    Read(io::Error),
    Write(io::Error),
}

type Result<T> = std::result::Result<T, Error>;

impl Error {
    fn read(error: io::Error) -> Self {
        if error.kind() == io::ErrorKind::UnexpectedEof {
            Self::Damaged("the file ends early")
        } else {
            Self::Read(error)
        }
    }

    fn write(error: io::Error) -> Self {
        match error.kind() {
            io::ErrorKind::StorageFull | io::ErrorKind::QuotaExceeded => Self::DiskFull(None),
            _ => Self::Write(error),
        }
    }

    /// The error as users read it, about the file `source`.
    pub fn explain(self, source: &Path) -> anyhow::Error {
        let name = file_name(source);
        let code = match self {
            Self::Cancelled => ProblemCode::Cancelled,
            Self::DiskFull(Some((needed, available))) => {
                return Problem::disk_full(needed, available).into()
            }
            Self::DiskFull(None) => ProblemCode::DiskFull,
            Self::Unsafe(_) => ProblemCode::UnsafePytorchFile,
            Self::Damaged(_) => ProblemCode::DamagedFile,
            Self::NotLora => ProblemCode::NotALora,
            Self::TrainingState => ProblemCode::TrainingStateFile,
            Self::UnsupportedFormat(kind) => {
                return Problem::new(
                    ProblemCode::UnsupportedPytorchFile,
                    format!("{name} ({kind})"),
                )
                .into()
            }
            Self::UnsupportedTensor(kind) => {
                return Problem::new(
                    ProblemCode::UnsupportedPytorchFile,
                    format!("{name} ({kind})"),
                )
                .into()
            }
            Self::Read(error) => {
                return anyhow::Error::new(error)
                    .context(format!("cannot open {}", source.display()))
            }
            Self::Write(_) | Self::OutputExists => return self.into(),
        };
        Problem::new(code, name).into()
    }
}

impl fmt::Display for Error {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Cancelled => f.write_str("cancelled"),
            Self::DiskFull(Some((needed, available))) => write!(
                f,
                "not enough disk space: {needed} bytes needed, {available} available"
            ),
            Self::DiskFull(None) => f.write_str("the disk is full"),
            Self::OutputExists => f.write_str("the output exists already"),
            Self::Unsafe(name) => write!(f, "the file asks to run {name}"),
            Self::Damaged(reason) => write!(f, "the file is damaged: {reason}"),
            Self::TrainingState => f.write_str("the file holds the state of a training"),
            Self::NotLora => f.write_str("the file holds no LoRA weights"),
            Self::UnsupportedFormat(kind) => write!(f, "not a supported PyTorch file: {kind}"),
            Self::UnsupportedTensor(kind) => write!(f, "unsupported tensor: {kind}"),
            Self::Read(error) => write!(f, "cannot read the file: {error}"),
            Self::Write(error) => write!(f, "cannot write the result: {error}"),
        }
    }
}

impl std::error::Error for Error {}

fn damaged(reason: &'static str) -> Error {
    Error::Damaged(reason)
}

fn check(cancel: &CancellationToken) -> Result<()> {
    if cancel.is_cancelled() {
        return Err(Error::Cancelled);
    }
    Ok(())
}

/// Writes the LoRA in `source` as the safetensors file `output`. After a
/// failure or a cancel there is no output.
pub fn convert_lora(source: &Path, output: &Path, cancel: &CancellationToken) -> Result<()> {
    let mut file = File::open(source).map_err(Error::Read)?;
    let (pickle, value, storages) = open(&mut file, Some(cancel))?;
    let tensors = lora(&pickle, value, &storages)?;
    let free = crate::files::free_space(output);
    tensor::write(&mut file, tensors, output, free, cancel)
}

/// The names and shapes of the tensors of the LoRA in `source`. Reads only the
/// description, so damaged tensor data goes unnoticed until the conversion.
pub fn shapes(source: &Path) -> Result<BTreeMap<String, Vec<u64>>> {
    let mut file = File::open(source).map_err(Error::Read)?;
    let (pickle, value, storages) = open(&mut file, None)?;
    Ok(lora(&pickle, value, &storages)?
        .into_iter()
        .map(|(name, tensor)| (name.to_owned(), tensor.shape.clone()))
        .collect())
}

/// Entries training programs keep beside the weights to continue a training.
const TRAINING_STATE: [&str; 11] = [
    "optimizer",
    "optimizer_state_dict",
    "optimizer_states",
    "scheduler",
    "lr_scheduler",
    "lr_schedulers",
    "model_state_dict",
    "state_dict",
    "epoch",
    "step",
    "global_step",
];

/// The tensors by name, if the file is what PEFT saves: one dictionary with
/// nothing but tensors.
fn lora<'a>(
    pickle: &'a Pickle,
    value: Value,
    storages: &'a Storages,
) -> Result<Vec<(&'a str, &'a Tensor)>> {
    // A later entry replaces an earlier one with the same name.
    let mut entries = BTreeMap::new();
    let mut named = true;
    for (key, value) in pickle.dict(value).ok_or(Error::NotLora)? {
        match pickle.text(*key) {
            Some(name) => {
                entries.insert(name, storages.tensor(*value));
            }
            None => named = false,
        }
    }
    if TRAINING_STATE.iter().any(|name| entries.contains_key(name)) {
        return Err(Error::TrainingState);
    }
    let tensors: Vec<_> = entries
        .iter()
        .filter_map(|(name, tensor)| Some((*name, (*tensor)?)))
        .collect();
    if !named
        || tensors.len() != entries.len()
        || !entries.keys().any(|name| name.contains("lora_"))
        || entries.contains_key("__metadata__")
    {
        return Err(Error::NotLora);
    }
    let total = tensors.iter().try_fold(0u64, |total, (_, tensor)| {
        total.checked_add(tensor.bytes()?)
    });
    if total.is_none_or(|total| total > LIMIT) {
        return Err(Error::UnsupportedFormat(format!(
            "more than {} GB",
            LIMIT >> 30
        )));
    }
    Ok(tensors)
}

/// The first pickle of the older layout: protocol 2 and a number.
const LEGACY_START: [u8; 15] = [
    0x80, 2, 0x8a, 10, 0x6c, 0xfc, 0x9c, 0x46, 0xf9, 0x20, 0x6a, 0xa8, 0x50, 0x19, b'.',
];
const LEGACY_VERSION: i64 = 1001;

/// Reads the description of a file. With `data`, also compares the tensor data
/// with its checksums, until that token is cancelled.
fn open(file: &mut File, data: Option<&CancellationToken>) -> Result<(Pickle, Value, Storages)> {
    let size = file.metadata().map_err(Error::Read)?.len();
    let mut start = Vec::new();
    file.take(LEGACY_START.len() as u64)
        .read_to_end(&mut start)
        .map_err(Error::Read)?;
    if start.is_empty() {
        Err(damaged("the file is empty"))
    } else if start.starts_with(b"PK\x03\x04") {
        open_zip(file, size, data)
    } else if start == LEGACY_START {
        open_legacy(file, size)
    } else {
        Err(Error::UnsupportedFormat(recognize(&start, size).into()))
    }
}

fn recognize(start: &[u8], size: u64) -> &'static str {
    let safetensors = start
        .split_first_chunk::<8>()
        .is_some_and(|(length, rest)| {
            rest.first() == Some(&b'{')
                && (2..=size.saturating_sub(8)).contains(&u64::from_le_bytes(*length))
        });
    if safetensors {
        "safetensors"
    } else if start.starts_with(b"GGUF") {
        "gguf"
    } else {
        "unknown"
    }
}

/// The entries of an archive, which are stored as they are.
struct Entries {
    archive: ZipArchive<BufReader<File>>,
    root: String,
    file_size: u64,
}

struct Entry {
    start: u64,
    size: u64,
    checksum: u32,
}

fn unreadable(error: ZipError) -> Error {
    match error {
        ZipError::Io(error) => Error::read(error),
        _ => damaged("the archive is damaged"),
    }
}

impl Entries {
    fn find(&mut self, name: &str) -> Result<Option<Entry>> {
        let Some(index) = self.archive.index_for_name(&format!("{}{name}", self.root)) else {
            return Ok(None);
        };
        let entry = self.archive.by_index_raw(index).map_err(unreadable)?;
        if entry.compression() != CompressionMethod::Stored || entry.encrypted() {
            return Err(Error::UnsupportedFormat("compressed zip".into()));
        }
        let entry = Entry {
            start: entry.data_start(),
            size: entry.size(),
            checksum: entry.crc32(),
        };
        let end = entry.start.checked_add(entry.size);
        if end.is_none_or(|end| end > self.file_size) {
            return Err(damaged("an entry beyond the end of the file"));
        }
        Ok(Some(entry))
    }
}

/// Compares an entry with its checksum.
fn verify(file: &mut File, entry: &Entry, cancel: Option<&CancellationToken>) -> Result<()> {
    // PyTorch writes 0 when it is told not to compute checksums.
    if entry.checksum == 0 {
        return Ok(());
    }
    file.seek(SeekFrom::Start(entry.start))
        .map_err(Error::Read)?;
    let mut checksum = crc32fast::Hasher::new();
    tensor::copy(file, entry.size, |piece| {
        checksum.update(piece);
        cancel.map_or(Ok(()), check)
    })?;
    if checksum.finalize() != entry.checksum {
        return Err(damaged("a wrong checksum"));
    }
    Ok(())
}

fn open_zip(
    file: &mut File,
    size: u64,
    data: Option<&CancellationToken>,
) -> Result<(Pickle, Value, Storages)> {
    let unsupported = |kind: &str| Error::UnsupportedFormat(kind.into());
    // Both handles share one position, so every read of either seeks first.
    let input = BufReader::new(file.try_clone().map_err(Error::Read)?);
    let archive = ZipArchive::new(input).map_err(unreadable)?;
    let root = {
        let mut roots = archive
            .file_names()
            .filter_map(|name| name.strip_suffix("data.pkl"))
            .filter(|root| root.find('/').is_some_and(|slash| slash + 1 == root.len()));
        match (roots.next(), roots.next()) {
            (Some(root), None) => root.to_owned(),
            _ => return Err(unsupported("zip")),
        }
    };
    let mut entries = Entries {
        archive,
        root,
        file_size: size,
    };
    if entries.find("constants.pkl")?.is_some() {
        return Err(unsupported("torchscript"));
    }
    if let Some(order) = entries.find("byteorder")? {
        verify(file, &order, None)?;
        file.seek(SeekFrom::Start(order.start))
            .map_err(Error::Read)?;
        let mut text = Vec::new();
        file.take(order.size.min(16))
            .read_to_end(&mut text)
            .map_err(Error::Read)?;
        if text != b"little" {
            return Err(unsupported("big endian"));
        }
    }
    let description = entries
        .find("data.pkl")?
        .ok_or_else(|| damaged("no description"))?;
    if description.size > pickle::MAX_PICKLE {
        return Err(unsupported("large pickle"));
    }
    verify(file, &description, None)?;
    file.seek(SeekFrom::Start(description.start))
        .map_err(Error::Read)?;
    let mut storages = Storages::default();
    let mut input = BufReader::new((&mut *file).take(description.size));
    let (pickle, value) = pickle::read(&mut input, Some(&mut storages))?;

    for storage in &mut storages.all {
        if storage.bytes == 0 {
            storage.start = Some(0);
            continue;
        }
        let entry = entries
            .find(&format!("data/{}", storage.key))?
            .ok_or_else(|| damaged("a storage without data"))?;
        if entry.size != storage.bytes {
            return Err(damaged("a storage of another size"));
        }
        if let Some(cancel) = data {
            verify(file, &entry, Some(cancel))?;
        }
        storage.start = Some(entry.start);
    }
    storages.place()?;
    Ok((pickle, value, storages))
}

fn open_legacy(file: &mut File, size: u64) -> Result<(Pickle, Value, Storages)> {
    file.seek(SeekFrom::Start(LEGACY_START.len() as u64))
        .map_err(Error::Read)?;
    let mut input = BufReader::new(file);
    if pickle::read(&mut input, None)?.1 != Value::Int(LEGACY_VERSION) {
        return Err(Error::UnsupportedFormat("unknown version".into()));
    }
    // A description of the machine; the data is little endian on every one.
    pickle::read(&mut input, None)?;
    let mut storages = Storages::default();
    let (pickle, value) = pickle::read(&mut input, Some(&mut storages))?;
    let (order, keys) = pickle::read(&mut input, None)?;
    let keys = order
        .list(keys)
        .ok_or_else(|| damaged("no list of storages"))?;
    let mut position = input.stream_position().map_err(Error::Read)?;
    for key in keys {
        let storage = order
            .text(*key)
            .and_then(|key| storages.by_key.get(key))
            .map(|index| &mut storages.all[*index])
            .ok_or_else(|| damaged("data of an unknown storage"))?;
        let mut count = [0; 8];
        input
            .seek(SeekFrom::Start(position))
            .and_then(|_| input.read_exact(&mut count))
            .map_err(Error::read)?;
        let start = position + count.len() as u64;
        let end = start.checked_add(storage.bytes).filter(|end| *end <= size);
        position = match end {
            Some(end) if storage.holds(i64::from_le_bytes(count)) => end,
            _ => return Err(damaged("a storage of another size")),
        };
        storage.start = Some(start);
    }
    storages.place()?;
    Ok((pickle, value, storages))
}
