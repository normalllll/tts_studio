//! Reading and writing the file formats models and training results use:
//! safetensors headers, GGUF headers and sampled fingerprints. Weights are
//! never interpreted here.

use crate::api::problem::{Problem, ProblemCode};
use anyhow::{ensure, Context, Result};
use serde_json::{json, Map, Value};
use sha2::{Digest, Sha256};
use std::{
    collections::BTreeMap,
    fs::File,
    io::{BufReader, Read, Seek, SeekFrom, Write},
    path::Path,
};

pub fn file_name(path: &Path) -> String {
    path.file_name()
        .map(|name| name.to_string_lossy().into_owned())
        .unwrap_or_default()
}

fn damaged(path: &Path) -> Problem {
    Problem::new(ProblemCode::DamagedFile, file_name(path))
}

pub fn read_json(path: &Path) -> Result<Value> {
    let bytes = std::fs::read(path).with_context(|| format!("cannot read {}", path.display()))?;
    let bytes = bytes.strip_prefix(b"\xef\xbb\xbf").unwrap_or(&bytes);
    serde_json::from_slice(bytes).map_err(|_| damaged(path).into())
}

/// The JSON header of a safetensors file.
pub struct Safetensors {
    header: Map<String, Value>,
    /// Where the tensor data starts in the file.
    data: u64,
}

impl Safetensors {
    /// Reads the header and checks that the file holds all the data the
    /// header describes, which a file still being written does not.
    pub fn open(path: &Path) -> Result<Self> {
        const LIMIT: u64 = 64 * 1024 * 1024;
        let mut file =
            File::open(path).with_context(|| format!("cannot open {}", path.display()))?;
        let size = file.metadata()?.len();
        let mut length = [0; 8];
        file.read_exact(&mut length).map_err(|_| damaged(path))?;
        let length = u64::from_le_bytes(length);
        ensure!(length <= LIMIT && length <= size - 8, damaged(path));
        let mut bytes = vec![0; length as usize];
        file.read_exact(&mut bytes).map_err(|_| damaged(path))?;
        let header: Map<String, Value> =
            serde_json::from_slice(&bytes).map_err(|_| damaged(path))?;
        let this = Self {
            header,
            data: 8 + length,
        };
        let end = this
            .tensors()
            .filter_map(|name| this.range(name))
            .map(|(_, end)| end)
            .max()
            .unwrap_or(0);
        ensure!(this.data + end <= size, damaged(path));
        Ok(this)
    }

    pub fn tensors(&self) -> impl Iterator<Item = &str> {
        self.header
            .keys()
            .map(String::as_str)
            .filter(|key| *key != "__metadata__")
    }

    pub fn shape(&self, tensor: &str) -> Option<Vec<u64>> {
        self.header
            .get(tensor)?
            .get("shape")?
            .as_array()?
            .iter()
            .map(Value::as_u64)
            .collect()
    }

    pub fn shapes(&self) -> BTreeMap<String, Vec<u64>> {
        self.tensors()
            .filter_map(|name| Some((name.to_owned(), self.shape(name)?)))
            .collect()
    }

    fn range(&self, tensor: &str) -> Option<(u64, u64)> {
        let offsets = self.header.get(tensor)?.get("data_offsets")?;
        Some((offsets.get(0)?.as_u64()?, offsets.get(1)?.as_u64()?))
    }

    /// A metadata value; training tools store nested JSON as strings.
    pub fn metadata(&self, key: &str) -> Option<&str> {
        self.header.get("__metadata__")?.get(key)?.as_str()
    }

    /// The bytes of a safetensors file holding only `tensor`, renamed.
    pub fn extract(&self, path: &Path, tensor: &str, name: &str) -> Result<Vec<u8>> {
        let (start, end) = self.range(tensor).ok_or_else(|| damaged(path))?;
        let mut file = File::open(path)?;
        file.seek(SeekFrom::Start(self.data + start))?;
        let mut data = vec![0; end.saturating_sub(start) as usize];
        file.read_exact(&mut data).map_err(|_| damaged(path))?;
        let entry = json!({
            "dtype": self.header[tensor]["dtype"],
            "shape": self.header[tensor]["shape"],
            "data_offsets": [0, data.len()],
        });
        let mut bytes = Vec::new();
        write_safetensors_header(&mut bytes, &json!({ name: entry }))?;
        bytes.extend_from_slice(&data);
        Ok(bytes)
    }
}

/// Writes a safetensors header, padded so the data after it is aligned.
pub fn write_safetensors_header(output: &mut impl Write, header: &Value) -> Result<()> {
    let mut header = header.to_string().into_bytes();
    header.resize(header.len().next_multiple_of(8), b' ');
    output.write_all(&(header.len() as u64).to_le_bytes())?;
    output.write_all(&header)?;
    Ok(())
}

/// What a model file says about itself.
#[derive(Debug, Clone, PartialEq)]
pub struct Gguf {
    /// The audio.cpp model family, absent in files made for other programs.
    pub family: Option<String>,
    pub tensors: usize,
    /// `orig` for native precision.
    pub weight_type: String,
    /// `config.json` or `model_config.json`, whichever the package embeds.
    pub config: Value,
}

struct GgufReader<'a> {
    file: BufReader<File>,
    path: &'a Path,
    left: u64,
}

impl GgufReader<'_> {
    fn take(&mut self, count: u64) -> Result<()> {
        self.left = self
            .left
            .checked_sub(count)
            .ok_or_else(|| Problem::new(ProblemCode::IncompleteModel, file_name(self.path)))?;
        Ok(())
    }
    fn bytes<const N: usize>(&mut self) -> Result<[u8; N]> {
        self.take(N as u64)?;
        let mut bytes = [0; N];
        self.file.read_exact(&mut bytes)?;
        Ok(bytes)
    }
    fn u32(&mut self) -> Result<u32> {
        Ok(u32::from_le_bytes(self.bytes()?))
    }
    fn u64(&mut self) -> Result<u64> {
        Ok(u64::from_le_bytes(self.bytes()?))
    }
    fn blob(&mut self, count: u64) -> Result<Vec<u8>> {
        self.take(count)?;
        let mut bytes = vec![0; count as usize];
        self.file.read_exact(&mut bytes)?;
        Ok(bytes)
    }
    fn text(&mut self) -> Result<String> {
        let count = self.u64()?;
        Ok(String::from_utf8_lossy(&self.blob(count)?).into_owned())
    }
    /// The width of a fixed-size metadata value.
    fn width(kind: u32) -> Option<u64> {
        match kind {
            0 | 1 | 7 => Some(1),
            2 | 3 => Some(2),
            4..=6 => Some(4),
            10..=12 => Some(8),
            _ => None,
        }
    }
    fn invalid(&self) -> Problem {
        Problem::new(ProblemCode::NotAModel, file_name(self.path))
    }
}

/// Bytes of `elements` values of a tensor type, or `None` for types no
/// supported engine uses.
fn tensor_bytes(kind: u32, elements: u64) -> Option<u64> {
    // (values per block, bytes per block)
    let (values, bytes) = match kind {
        0 | 26 => (1, 4),
        1 | 25 | 30 => (1, 2),
        24 => (1, 1),
        27 | 28 => (1, 8),
        2 => (32, 18),
        3 => (32, 20),
        6 => (32, 22),
        7 => (32, 24),
        8 => (32, 34),
        10 => (256, 84),
        11 => (256, 110),
        12 => (256, 144),
        13 => (256, 176),
        14 => (256, 210),
        _ => return None,
    };
    elements.div_ceil(values).checked_mul(bytes)
}

impl Gguf {
    /// Reads the header of `path` and checks that the file holds every
    /// tensor the header lists.
    pub fn open(path: &Path) -> Result<Self> {
        let file = File::open(path).with_context(|| format!("cannot open {}", path.display()))?;
        let size = file.metadata()?.len();
        let mut reader = GgufReader {
            file: BufReader::with_capacity(1 << 20, file),
            path,
            left: size,
        };
        let magic: Option<[u8; 4]> = reader.bytes().ok();
        ensure!(magic == Some(*b"GGUF"), reader.invalid());
        ensure!((2..=3).contains(&reader.u32()?), reader.invalid());
        let tensors = reader.u64()?;
        let pairs = reader.u64()?;

        let (mut texts, mut lists) = (Map::new(), Map::new());
        let mut offsets = Vec::new();
        let mut embedded = Vec::new();
        let mut alignment = 32u64;
        for _ in 0..pairs {
            let key = reader.text()?;
            match reader.u32()? {
                8 => {
                    let text = reader.text()?;
                    texts.insert(key, json!(text));
                }
                9 => {
                    let kind = reader.u32()?;
                    let count = reader.u64()?;
                    if kind == 8 {
                        let mut values = Vec::new();
                        for _ in 0..count {
                            values.push(json!(reader.text()?));
                        }
                        lists.insert(key, Value::Array(values));
                        continue;
                    }
                    let width = GgufReader::width(kind).ok_or_else(|| reader.invalid())?;
                    let length = count.checked_mul(width).ok_or_else(|| reader.invalid())?;
                    if key == "audiocpp.embedded_files.data" {
                        embedded = reader.blob(length)?;
                    } else if key == "audiocpp.embedded_files.offsets" {
                        offsets = reader
                            .blob(length)?
                            .as_chunks::<8>()
                            .0
                            .iter()
                            .map(|chunk| u64::from_le_bytes(*chunk) as usize)
                            .collect();
                    } else {
                        reader.take(length)?;
                        reader.file.seek_relative(length as i64)?;
                    }
                }
                4 if key == "general.alignment" => alignment = u64::from(reader.u32()?.max(1)),
                kind => {
                    let width = GgufReader::width(kind).ok_or_else(|| reader.invalid())?;
                    reader.blob(width)?;
                }
            }
        }
        let mut end = 0;
        for _ in 0..tensors {
            reader.text()?;
            let mut elements = 1u64;
            for _ in 0..reader.u32()? {
                let dimension = reader.u64()?;
                elements = elements
                    .checked_mul(dimension)
                    .ok_or_else(|| reader.invalid())?;
            }
            let kind = reader.u32()?;
            let offset = reader.u64()?;
            let bytes = tensor_bytes(kind, elements).unwrap_or(0);
            end = end.max(offset.saturating_add(bytes));
        }
        let data = (size - reader.left).next_multiple_of(alignment);
        ensure!(
            data.saturating_add(end) <= size,
            Problem::new(ProblemCode::IncompleteModel, file_name(path))
        );

        let embedded_json = |name: &str| -> Option<Value> {
            let names = lists.get("audiocpp.embedded_files.names")?.as_array()?;
            let index = names.iter().position(|value| value == name)?;
            let bytes = embedded.get(*offsets.get(index)?..*offsets.get(index + 1)?)?;
            serde_json::from_slice(bytes).ok()
        };
        let text = |key: &str| texts.get(key).and_then(Value::as_str).map(str::to_owned);
        Ok(Self {
            family: text("audiocpp.model_spec.family"),
            tensors: tensors as usize,
            weight_type: text("audiocpp.weight_type").unwrap_or_default(),
            config: embedded_json("model_config.json")
                .or_else(|| embedded_json("config.json"))
                .unwrap_or_default(),
        })
    }
}

const SAMPLE: u64 = 64 * 1024;

/// Identifies weights without reading them all: a hash of the length and of
/// samples from the start, the middle and the end. Weights of two training
/// steps differ everywhere, so samples tell them apart.
pub fn fingerprint(input: &mut (impl Read + Seek), size: u64) -> std::io::Result<[u8; 32]> {
    let mut hash = Sha256::new();
    hash.update(size.to_le_bytes());
    let mut buffer = vec![0; SAMPLE as usize];
    for position in 0..5 {
        let start = size.saturating_sub(SAMPLE) / 4 * position;
        input.seek(SeekFrom::Start(start))?;
        let count = SAMPLE.min(size - start) as usize;
        input.read_exact(&mut buffer[..count])?;
        hash.update(&buffer[..count]);
    }
    Ok(hash.finalize().into())
}

pub fn file_fingerprint(path: &Path) -> std::io::Result<[u8; 32]> {
    let mut file = File::open(path)?;
    let size = file.metadata()?.len();
    fingerprint(&mut file, size)
}

/// Bytes the user may still write to the volume that holds `path`.
pub fn free_space(path: &Path) -> Option<u64> {
    let folder = path.ancestors().find(|folder| folder.is_dir())?;
    #[cfg(windows)]
    {
        use std::os::windows::ffi::OsStrExt;
        let wide: Vec<u16> = folder.as_os_str().encode_wide().chain([0]).collect();
        let mut available = 0;
        let ok = unsafe {
            windows_sys::Win32::Storage::FileSystem::GetDiskFreeSpaceExW(
                wide.as_ptr(),
                &mut available,
                std::ptr::null_mut(),
                std::ptr::null_mut(),
            )
        };
        (ok != 0).then_some(available)
    }
    #[cfg(not(windows))]
    {
        let _ = folder;
        None
    }
}

#[cfg(test)]
pub mod testing {
    use super::*;

    pub fn safetensors(header: Value) -> Vec<u8> {
        let mut bytes = Vec::new();
        write_safetensors_header(&mut bytes, &header).unwrap();
        bytes.extend_from_slice(&[0; 16]);
        bytes
    }

    pub fn tensor(shape: &[u64]) -> Value {
        json!({"dtype": "F32", "shape": shape, "data_offsets": [0, 16]})
    }

    fn text(bytes: &mut Vec<u8>, value: &str) {
        bytes.extend((value.len() as u64).to_le_bytes());
        bytes.extend(value.as_bytes());
    }

    /// A model file with one F32 tensor of 8 values and an embedded config.
    pub fn gguf(family: &str, config: &Value) -> Vec<u8> {
        let mut bytes = b"GGUF".to_vec();
        bytes.extend(3u32.to_le_bytes());
        bytes.extend(1u64.to_le_bytes());
        bytes.extend(5u64.to_le_bytes());
        for (key, value) in [
            ("audiocpp.model_spec.family", family),
            ("audiocpp.weight_type", "orig"),
        ] {
            text(&mut bytes, key);
            bytes.extend(8u32.to_le_bytes());
            text(&mut bytes, value);
        }
        text(&mut bytes, "audiocpp.embedded_files.names");
        bytes.extend(9u32.to_le_bytes());
        bytes.extend(8u32.to_le_bytes());
        bytes.extend(1u64.to_le_bytes());
        text(&mut bytes, "model_config.json");
        let config = config.to_string();
        text(&mut bytes, "audiocpp.embedded_files.offsets");
        bytes.extend(9u32.to_le_bytes());
        bytes.extend(10u32.to_le_bytes());
        bytes.extend(2u64.to_le_bytes());
        bytes.extend(0u64.to_le_bytes());
        bytes.extend((config.len() as u64).to_le_bytes());
        text(&mut bytes, "audiocpp.embedded_files.data");
        bytes.extend(9u32.to_le_bytes());
        bytes.extend(0u32.to_le_bytes());
        text(&mut bytes, &config);
        text(&mut bytes, "weights/x");
        bytes.extend(1u32.to_le_bytes());
        bytes.extend(8u64.to_le_bytes());
        bytes.extend(0u32.to_le_bytes());
        bytes.extend(0u64.to_le_bytes());
        bytes.resize(bytes.len().next_multiple_of(32) + 32, 0);
        bytes
    }

    pub struct Temp(pub std::path::PathBuf);
    impl Temp {
        pub fn new() -> Self {
            let path =
                std::env::temp_dir().join(format!("tts-studio-{:016x}", rand::random::<u64>()));
            std::fs::create_dir_all(&path).unwrap();
            Self(path)
        }
        pub fn path(&self, name: &str) -> std::path::PathBuf {
            self.0.join(name)
        }
        pub fn write(&self, name: &str, bytes: impl AsRef<[u8]>) -> std::path::PathBuf {
            let path = self.path(name);
            std::fs::create_dir_all(path.parent().unwrap()).unwrap();
            std::fs::write(&path, bytes).unwrap();
            path
        }
    }
    impl Drop for Temp {
        fn drop(&mut self) {
            let _ = std::fs::remove_dir_all(&self.0);
        }
    }
}

#[cfg(test)]
mod tests {
    use super::{testing::*, *};

    fn code<T>(result: Result<T>) -> ProblemCode {
        Problem::from_error(result.err().expect("an error")).code
    }

    #[test]
    fn reads_a_model_header_and_notices_missing_data() {
        let temp = Temp::new();
        let bytes = gguf("irodori_tts_v5", &json!({"model_dim": 1280}));
        let model = Gguf::open(&temp.write("a.gguf", &bytes)).unwrap();
        assert_eq!(model.family.as_deref(), Some("irodori_tts_v5"));
        assert_eq!(model.weight_type, "orig");
        assert_eq!(model.tensors, 1);
        assert_eq!(model.config["model_dim"], 1280);
        for length in [bytes.len() - 1, bytes.len() - 40, 30] {
            let cut = temp.write("cut.gguf", &bytes[..length]);
            assert_eq!(code(Gguf::open(&cut)), ProblemCode::IncompleteModel);
        }
        let other = temp.write("other.gguf", "not a model");
        assert_eq!(code(Gguf::open(&other)), ProblemCode::NotAModel);
    }

    #[test]
    fn notices_a_safetensors_file_that_ends_early() {
        let temp = Temp::new();
        let bytes = safetensors(json!({"x": tensor(&[4])}));
        assert!(Safetensors::open(&temp.write("a.safetensors", &bytes)).is_ok());
        for length in [bytes.len() - 1, 12, 4, 0] {
            let cut = temp.write("cut.safetensors", &bytes[..length]);
            assert_eq!(code(Safetensors::open(&cut)), ProblemCode::DamagedFile);
        }
    }

    #[test]
    fn extracts_one_tensor_under_another_name() {
        let temp = Temp::new();
        let mut bytes = Vec::new();
        let header = json!({
            "a": {"dtype": "BF16", "shape": [2], "data_offsets": [0, 4]},
            "b": {"dtype": "BF16", "shape": [1], "data_offsets": [4, 6]},
        });
        write_safetensors_header(&mut bytes, &header).unwrap();
        bytes.extend([1, 2, 3, 4, 5, 6]);
        let path = temp.write("two.safetensors", bytes);
        let one = Safetensors::open(&path)
            .unwrap()
            .extract(&path, "b", "c")
            .unwrap();
        assert!(one.ends_with(&[5, 6]));
        let path = temp.write("one.safetensors", one);
        let one = Safetensors::open(&path).unwrap();
        assert_eq!(one.tensors().collect::<Vec<_>>(), ["c"]);
        assert_eq!(one.shape("c"), Some(vec![1]));
    }

    #[test]
    fn fingerprints_tell_files_apart() {
        let temp = Temp::new();
        let mut bytes = vec![7u8; 1_000_000];
        let first = file_fingerprint(&temp.write("a", &bytes)).unwrap();
        assert_eq!(first, file_fingerprint(&temp.write("b", &bytes)).unwrap());
        *bytes.last_mut().unwrap() = 8;
        assert_ne!(first, file_fingerprint(&temp.write("c", &bytes)).unwrap());
        assert!(file_fingerprint(&temp.write("empty", "")).is_ok());
    }
}
