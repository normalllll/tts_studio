//! Tensors as regions of a file, and writing them as safetensors. Nothing is
//! read before it is written, so memory use does not grow with the file.

use super::{check, damaged, Error, Result};
use serde_json::json;
use std::{
    fs::{self, File},
    io::{self, Read, Seek, SeekFrom, Write},
    path::{Path, PathBuf},
};
use tokio_util::sync::CancellationToken;

const CHUNK: u64 = 4 << 20;

/// Element types of safetensors, in the order its own library stores tensors.
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord)]
#[allow(non_camel_case_types, clippy::upper_case_acronyms)]
pub enum DType {
    U64,
    I64,
    F64,
    C64,
    F32,
    U32,
    I32,
    BF16,
    F16,
    U16,
    I16,
    F8_E5M2FNUZ,
    F8_E4M3FNUZ,
    F8_E8M0,
    F8_E4M3,
    F8_E5M2,
    I8,
    U8,
    BOOL,
}

impl DType {
    pub fn size(self) -> u64 {
        match self {
            Self::U64 | Self::I64 | Self::F64 | Self::C64 => 8,
            Self::F32 | Self::U32 | Self::I32 => 4,
            Self::BF16 | Self::F16 | Self::U16 | Self::I16 => 2,
            _ => 1,
        }
    }
}

/// A dense tensor. `shape` and `stride` count elements; `start` is the
/// position of the first one in the file.
#[derive(Debug, Clone)]
pub struct Tensor {
    pub dtype: DType,
    pub shape: Vec<u64>,
    pub stride: Vec<u64>,
    pub start: u64,
}

impl Tensor {
    /// The bytes all elements take, one after another.
    pub fn bytes(&self) -> Option<u64> {
        if self.shape.contains(&0) {
            return Some(0);
        }
        let count = self
            .shape
            .iter()
            .try_fold(1u64, |count, size| count.checked_mul(*size))?;
        count
            .checked_mul(self.dtype.size())
            .filter(|bytes| *bytes <= i64::MAX as u64)
    }

    /// The bytes from the first element to the end of the last one.
    fn extent(&self) -> Option<u64> {
        if self.shape.contains(&0) {
            return Some(0);
        }
        self.shape
            .iter()
            .zip(&self.stride)
            .try_fold(0u64, |reach, (size, step)| {
                reach.checked_add((size - 1).checked_mul(*step)?)
            })?
            .checked_add(1)?
            .checked_mul(self.dtype.size())
    }

    /// Fails when elements lie outside the stored data, which ends at `limit`.
    pub fn check(&self, limit: u64) -> Result<()> {
        if self.shape.len() != self.stride.len() || self.shape.len() > 64 {
            return Err(damaged("shape and stride do not match"));
        }
        let end = self
            .bytes()
            .and_then(|_| self.extent())
            .and_then(|extent| self.start.checked_add(extent));
        match end {
            Some(end) if end <= limit || self.shape.contains(&0) => Ok(()),
            _ => Err(damaged("a tensor exceeds its storage")),
        }
    }

    /// Passes the elements on in row-major order, in pieces.
    fn read(&self, file: &mut File, mut sink: impl FnMut(&[u8]) -> Result<()>) -> Result<()> {
        let bytes = self.bytes().unwrap_or(0);
        if bytes == 0 {
            return Ok(());
        }
        file.seek(SeekFrom::Start(self.start))
            .map_err(Error::Read)?;
        // Dimensions of one element have a stride nobody uses.
        let mut dims: Vec<_> = self
            .shape
            .iter()
            .copied()
            .zip(self.stride.iter().copied())
            .filter(|(size, _)| *size != 1)
            .collect();
        let mut packed = 1;
        if dims.iter().rev().all(|(size, step)| {
            let expected = *step == packed;
            packed *= size;
            expected
        }) {
            return copy(file, bytes, sink);
        }

        // The storage behind a view is held in memory while it is rearranged.
        let extent = self.extent().unwrap_or(0) as usize;
        let mut data = Vec::new();
        data.try_reserve_exact(extent)
            .map_err(|_| Error::Read(io::ErrorKind::OutOfMemory.into()))?;
        copy(file, extent as u64, |piece| {
            data.extend_from_slice(piece);
            Ok(())
        })?;
        let width = self.dtype.size() as usize;
        let (count, step) = dims.pop().unwrap_or((1, 0));
        let step = step as usize * width;
        let mut index = vec![0u64; dims.len()];
        let mut base = 0usize;
        let mut pending = Vec::with_capacity(CHUNK as usize + width);
        loop {
            let mut position = base;
            for _ in 0..count {
                pending.extend_from_slice(&data[position..position + width]);
                position += step;
                if pending.len() >= CHUNK as usize {
                    sink(&pending)?;
                    pending.clear();
                }
            }
            // The next row: count the outer dimensions up like an odometer.
            let mut axis = dims.len();
            loop {
                if axis == 0 {
                    return if pending.is_empty() {
                        Ok(())
                    } else {
                        sink(&pending)
                    };
                }
                axis -= 1;
                let (size, step) = dims[axis];
                let step = step as usize * width;
                index[axis] += 1;
                if index[axis] < size {
                    base += step;
                    break;
                }
                base -= step * (size as usize - 1);
                index[axis] = 0;
            }
        }
    }
}

/// Passes on the next `length` bytes of `file` in pieces.
pub fn copy(file: &mut File, length: u64, mut sink: impl FnMut(&[u8]) -> Result<()>) -> Result<()> {
    let mut buffer = vec![0; length.min(CHUNK) as usize];
    let mut left = length;
    while left > 0 {
        let count = left.min(CHUNK) as usize;
        file.read_exact(&mut buffer[..count]).map_err(Error::read)?;
        sink(&buffer[..count])?;
        left -= count as u64;
    }
    Ok(())
}

/// A file under a temporary name, deleted unless it is finished.
struct Partial {
    path: PathBuf,
    file: Option<File>,
}

impl Partial {
    fn create(output: &Path) -> Result<Self> {
        let mut name = std::ffi::OsString::from(".");
        name.push(output.file_name().unwrap_or_default());
        name.push(".partial");
        let path = output.with_file_name(name);
        let file = File::create_new(&path).map_err(Error::Write)?;
        Ok(Self {
            path,
            file: Some(file),
        })
    }

    fn write(&mut self, bytes: &[u8]) -> Result<()> {
        match &mut self.file {
            Some(file) => file.write_all(bytes).map_err(Error::write),
            None => Ok(()),
        }
    }

    fn finish(mut self, output: &Path) -> Result<()> {
        // Closed first: Windows does not rename an open file.
        drop(self.file.take());
        fs::rename(&self.path, output).map_err(Error::write)
    }
}

impl Drop for Partial {
    fn drop(&mut self) {
        drop(self.file.take());
        // Gone already when it was finished.
        let _ = fs::remove_file(&self.path);
    }
}

/// Writes `tensors` of `source` as the safetensors file `output`, the same
/// bytes the safetensors library would write. The file appears under its name
/// only when it is complete.
pub fn write(
    source: &mut File,
    mut tensors: Vec<(&str, &Tensor)>,
    output: &Path,
    free: Option<u64>,
    cancel: &CancellationToken,
) -> Result<()> {
    tensors.sort_by_key(|(name, tensor)| (tensor.dtype, *name));
    let too_large = || damaged("the tensors are larger than any file");
    // Written by hand, as the order of the entries matters.
    let mut header = String::from(r#"{"__metadata__":{"format":"pt"}"#);
    let mut total = 0u64;
    for (name, tensor) in &tensors {
        let start = total;
        total = tensor
            .bytes()
            .and_then(|bytes| total.checked_add(bytes))
            .filter(|total| *total <= i64::MAX as u64)
            .ok_or_else(too_large)?;
        header.push_str(&format!(
            r#",{}:{{"dtype":"{:?}","shape":{},"data_offsets":[{start},{total}]}}"#,
            json!(name),
            tensor.dtype,
            json!(tensor.shape),
        ));
    }
    header.push('}');
    while header.len() % 8 != 0 {
        header.push(' ');
    }
    let needed = total.saturating_add(8 + header.len() as u64);
    if let Some(available) = free.filter(|free| *free < needed) {
        return Err(Error::DiskFull(Some((needed, available))));
    }
    if output.exists() {
        return Err(Error::OutputExists);
    }

    let mut partial = Partial::create(output)?;
    partial.write(&(header.len() as u64).to_le_bytes())?;
    partial.write(header.as_bytes())?;
    for (_, tensor) in tensors {
        tensor.read(source, |piece| {
            check(cancel)?;
            partial.write(piece)
        })?;
    }
    partial.finish(output)
}
