//! Turns the published Irodori codec weights into safetensors. The PyTorch
//! file is identified by its SHA-256 and read through an index of where its
//! tensors lie (written by tool/convert/codec_index.py), so its pickle is
//! never interpreted.

use crate::{
    api::problem::{Problem, ProblemCode},
    files::{file_name, write_safetensors_header},
};
use anyhow::{bail, ensure, Result};
use serde::Deserialize;
use serde_json::{json, Map, Value};
use std::{
    fs::File,
    io::{BufWriter, Read, Seek, SeekFrom, Write},
    path::Path,
    sync::OnceLock,
};
use tokio_util::sync::CancellationToken;

#[derive(Debug, Deserialize)]
pub struct Index {
    pub sha256: String,
    pub size: u64,
    /// Name, type, shape, offset in the PyTorch file, length in bytes.
    tensors: Vec<(String, String, Vec<u64>, u64, u64)>,
}

impl Index {
    pub fn tensor_count(&self) -> usize {
        self.tensors.len()
    }
}

pub fn index() -> &'static Index {
    static INDEX: OnceLock<Index> = OnceLock::new();
    INDEX.get_or_init(|| serde_json::from_str(include_str!("codec.json")).expect("codec index"))
}

/// Writes `output` from `weights`, which must be the file `index` describes.
pub fn convert(
    index: &Index,
    weights: &Path,
    output: &Path,
    cancel: &CancellationToken,
) -> Result<()> {
    if weights.metadata()?.len() != index.size
        || super::download::sha256(weights, cancel, |_| {})? != index.sha256
    {
        // Damaged since its download; the next attempt gets it again.
        std::fs::remove_file(weights)?;
        bail!(Problem::new(ProblemCode::HashMismatch, file_name(weights)));
    }
    let mut header = Map::new();
    let mut end = 0;
    for (name, dtype, shape, _, length) in &index.tensors {
        header.insert(
            name.clone(),
            json!({"dtype": dtype, "shape": shape, "data_offsets": [end, end + length]}),
        );
        end += length;
    }
    let partial = output.with_extension("part");
    let mut input = File::open(weights)?;
    let mut file = BufWriter::with_capacity(1 << 20, File::create(&partial)?);
    write_safetensors_header(&mut file, &Value::Object(header))?;
    for (_, _, _, offset, length) in &index.tensors {
        ensure!(
            !cancel.is_cancelled(),
            Problem::new(ProblemCode::Cancelled, "")
        );
        input.seek(SeekFrom::Start(*offset))?;
        std::io::copy(&mut (&mut input).take(*length), &mut file)?;
    }
    file.flush()?;
    drop(file);
    std::fs::rename(partial, output)?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::files::{testing::Temp, Safetensors};
    use sha2::{Digest, Sha256};

    #[test]
    fn copies_the_indexed_ranges_of_the_known_file_only() {
        let temp = Temp::new();
        let bytes: Vec<u8> = (0..64).collect();
        let weights = temp.write("weights.pth", &bytes);
        let index = Index {
            sha256: super::super::download::hex(&Sha256::digest(&bytes)),
            size: 64,
            tensors: vec![
                ("b".into(), "F32".into(), vec![2], 40, 8),
                ("a".into(), "F32".into(), vec![1, 1], 8, 4),
            ],
        };
        let output = temp.path("codec.safetensors");
        let cancel = CancellationToken::new();
        convert(&index, &weights, &output, &cancel).unwrap();
        let file = Safetensors::open(&output).unwrap();
        assert_eq!(file.shape("a"), Some(vec![1, 1]));
        assert!(std::fs::read(&output)
            .unwrap()
            .ends_with(&[40, 41, 42, 43, 44, 45, 46, 47, 8, 9, 10, 11]));

        temp.write("weights.pth", [0; 64]);
        let error = convert(&index, &weights, &output, &cancel).unwrap_err();
        assert_eq!(Problem::from_error(error).code, ProblemCode::HashMismatch);
    }

    #[test]
    fn the_index_lies_inside_the_file() {
        let index = index();
        assert!(index.tensor_count() > 300);
        for (name, _, _, offset, length) in &index.tensors {
            assert!(offset + length <= index.size, "{name}");
        }
    }
}
