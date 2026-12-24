use super::*;
use crate::files::testing::Temp;
use rand::{rngs::StdRng, Rng, SeedableRng};
use sha2::{Digest, Sha256};
use std::{fs, io::Write, path::PathBuf};
use zip::{write::SimpleFileOptions, ZipWriter};

const NAME: &str = "layers.0.lora_A.weight";

fn fixtures() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("src/training/pytorch/fixtures")
}

fn convert(source: &Path, output: &Path) -> Result<()> {
    convert_lora(source, output, &CancellationToken::new())
}

/// The outcome for a file with these bytes. Whatever it is, nothing but a
/// complete result may be left behind.
fn outcome(temp: &Temp, bytes: &[u8]) -> Result<Vec<u8>> {
    let source = temp.path("样本 1.bin");
    let output = temp.path("adapter_model.safetensors");
    fs::write(&source, bytes).unwrap();
    let result = convert(&source, &output);
    let result = result.map(|()| {
        let bytes = fs::read(&output).unwrap();
        fs::remove_file(&output).unwrap();
        bytes
    });
    assert_eq!(fs::read_dir(temp.path("")).unwrap().count(), 1);
    result
}

fn text(value: &str) -> Vec<u8> {
    let mut code = b"X".to_vec();
    code.extend((value.len() as u32).to_le_bytes());
    code.extend(value.as_bytes());
    code
}

fn number(value: i32) -> Vec<u8> {
    [b"J", &value.to_le_bytes()[..]].concat()
}

fn numbers(values: &[i32]) -> Vec<u8> {
    let items: Vec<u8> = values.iter().flat_map(|value| number(*value)).collect();
    [b"(", &items[..], b"t"].concat()
}

fn global(module: &str, name: &str) -> Vec<u8> {
    format!("c{module}\n{name}\n").into_bytes()
}

/// The instructions of a tensor that `torch.save` would write.
struct Dense {
    key: &'static str,
    count: i32,
    shape: Vec<i32>,
    stride: Vec<i32>,
    offset: i32,
}

impl Default for Dense {
    fn default() -> Self {
        Self {
            key: "0",
            count: 4,
            shape: vec![2, 2],
            stride: vec![2, 1],
            offset: 0,
        }
    }
}

impl Dense {
    fn code(&self) -> Vec<u8> {
        [
            global("torch._utils", "_rebuild_tensor_v2"),
            b"((".to_vec(),
            text("storage"),
            global("torch", "FloatStorage"),
            text(self.key),
            text("cpu"),
            number(self.count),
            b"tQ".to_vec(),
            number(self.offset),
            numbers(&self.shape),
            numbers(&self.stride),
            b"\x89".to_vec(),
            global("collections", "OrderedDict"),
            b")RtR".to_vec(),
        ]
        .concat()
    }
}

fn state(items: &[(&str, Vec<u8>)]) -> Vec<u8> {
    let items: Vec<u8> = items
        .iter()
        .flat_map(|(name, code)| [text(name), code.clone()].concat())
        .collect();
    [b"\x80\x02}(", &items[..], b"u."].concat()
}

fn archive_with(pickle: &[u8], method: CompressionMethod, extra: &[&str]) -> Vec<u8> {
    let mut file = ZipWriter::new(io::Cursor::new(Vec::new()));
    let options = SimpleFileOptions::default().compression_method(method);
    let data: Vec<u8> = [1f32, 2., 3., 4.]
        .iter()
        .flat_map(|value| value.to_le_bytes())
        .collect();
    let mut entries = vec![
        ("data.pkl", pickle),
        ("byteorder", b"little"),
        ("data/0", &data),
    ];
    entries.extend(extra.iter().map(|name| (*name, &b"x"[..])));
    for (name, bytes) in entries {
        file.start_file(format!("archive/{name}"), options).unwrap();
        file.write_all(bytes).unwrap();
    }
    file.finish().unwrap().into_inner()
}

fn archive(pickle: &[u8]) -> Vec<u8> {
    archive_with(pickle, CompressionMethod::Stored, &[])
}

/// The version, and an empty description of the machine.
const LEGACY_HEAD: &[u8] = b"\x80\x02M\xe9\x03.\x80\x02}.";

fn legacy(pickle: &[u8], key: &str, count: i64, data: &[u8]) -> Vec<u8> {
    [
        &LEGACY_START,
        LEGACY_HEAD,
        pickle,
        b"\x80\x02](",
        &text(key),
        b"e.",
        &count.to_le_bytes(),
        data,
    ]
    .concat()
}

/// A file with the instructions `code` as its description.
pub fn file(code: &[u8]) -> Vec<u8> {
    archive(&[b"\x80\x02", code].concat())
}

/// A LoRA with tensors of these names and shapes, all of the same four values.
pub fn lora_file(tensors: &[(&str, [u32; 2])]) -> Vec<u8> {
    let tensors: Vec<_> = tensors
        .iter()
        .map(|(name, shape)| {
            let tensor = Dense {
                shape: shape.map(|size| size as i32).into(),
                stride: vec![0, 0],
                ..Default::default()
            };
            (*name, tensor.code())
        })
        .collect();
    archive(&state(&tensors))
}

#[track_caller]
fn assert_damaged(result: Result<Vec<u8>>) {
    assert!(
        matches!(result, Err(Error::Damaged(_))),
        "{:?}",
        result.map(|bytes| bytes.len())
    );
}

#[test]
fn matches_the_files_pytorch_and_safetensors_wrote() {
    let expected = fs::read_to_string(fixtures().join("expected.json")).unwrap();
    let expected: serde_json::Value = serde_json::from_str(&expected).unwrap();
    let expected = expected["sha256"].as_object().unwrap();
    assert!(expected.len() > 10);
    let temp = Temp::new();
    for (name, digest) in expected {
        let result = outcome(&temp, &fs::read(fixtures().join(name)).unwrap())
            .unwrap_or_else(|error| panic!("{name}: {error}"));
        assert_eq!(
            format!("{:x}", Sha256::digest(result)),
            digest.as_str().unwrap(),
            "{name}"
        );
    }
}

#[test]
fn reads_storage_views_of_the_older_layout() {
    let tensor = [
        global("torch._utils", "_rebuild_tensor"),
        b"((".to_vec(),
        text("storage"),
        global("torch", "FloatStorage"),
        text("7"),
        text("cpu"),
        number(4),
        b"(".to_vec(),
        text("8"),
        number(1),
        number(2),
        b"ttQ".to_vec(),
        number(0),
        numbers(&[2]),
        numbers(&[1]),
        b"tR".to_vec(),
    ]
    .concat();
    let data: Vec<u8> = (0..16).collect();
    let result = outcome(
        &Temp::new(),
        &legacy(&state(&[(NAME, tensor)]), "7", 4, &data),
    );
    assert_eq!(
        result.unwrap()[..].last_chunk::<8>(),
        data[4..12].first_chunk()
    );
}

#[test]
fn other_functions_are_refused_by_name() {
    let temp = Temp::new();
    for (module, name) in [
        ("nt", "system"),
        ("posix", "system"),
        ("builtins", "eval"),
        ("builtins", "getattr"),
        ("__builtin__", "exec"),
        ("subprocess", "Popen"),
        ("torch", "load"),
        ("torch.hub", "load"),
        ("torch", "os.system"),
        ("torch.storage", "_load_from_bytes"),
        ("collections", "OrderedDict.__init__.__globals__"),
        ("numpy.core.multiarray", "_reconstruct"),
        ("copyreg", "_reconstructor"),
        ("", ""),
    ] {
        for call in [b"R".to_vec(), b"\x81".to_vec()] {
            let code = [
                b"\x80\x02".to_vec(),
                global(module, name),
                b"(".to_vec(),
                text("echo"),
                b"t".to_vec(),
                call,
                b".".to_vec(),
            ]
            .concat();
            // In the archive and in every pickle of the older layout.
            let version = &LEGACY_HEAD[..6];
            for file in [
                archive(&code),
                legacy(&code, "0", 0, &[]),
                [&LEGACY_START, &code[..]].concat(),
                [&LEGACY_START, version, &code].concat(),
                [&LEGACY_START, LEGACY_HEAD, b"\x80\x02}.", &code].concat(),
            ] {
                match outcome(&temp, &file) {
                    Err(Error::Unsafe(shown)) => {
                        let module = module.replace("__builtin__", "builtins");
                        assert_eq!(shown, format!("{module}.{name}"));
                    }
                    other => panic!("{module}.{name}: {other:?}"),
                }
            }
        }
    }
    let long = global(&format!("evil\x1b[2J{}", "x".repeat(900)), "y");
    match outcome(&temp, &archive(&[b"\x80\x02", &long[..], b"."].concat())) {
        Err(Error::Unsafe(shown)) => {
            assert!(shown.starts_with("evil?[2Jxxx") && shown.len() == 200);
        }
        other => panic!("{other:?}"),
    }
}

#[test]
fn other_instructions_and_wrong_calls_are_refused() {
    let temp = Temp::new();
    let call = global("torch._tensor", "_rebuild_from_type_v2");
    let class = global("torch", "Tensor");
    for code in [
        b"(S'x'\nios\nsystem\n".to_vec(),
        b"\x82\x01".to_vec(),
        b"P1\n".to_vec(),
        [text("os"), text("system"), b"\x93".to_vec()].concat(),
        [global("torch", "FloatStorage"), b")R".to_vec()].concat(),
        [class.clone(), b")\x81".to_vec()].concat(),
        [global("collections", "OrderedDict"), b"}b".to_vec()].concat(),
        [&call[..], b"(", &global("builtins", "set"), &class, b")NtR"].concat(),
        [&call[..], b"(", &call, &class, b")NtR"].concat(),
        [&global("torch._utils", "_rebuild_parameter")[..], b"(NNNtR"].concat(),
        [
            &global("_codecs", "encode")[..],
            b"(",
            &text("a"),
            &text("rot13"),
            b"tR",
        ]
        .concat(),
        [text("a"), b")R".to_vec()].concat(),
        b"R".to_vec(),
        b"t".to_vec(),
        b"0".to_vec(),
        b"\x87".to_vec(),
        b"h\x05".to_vec(),
        b"NQ".to_vec(),
        b"}](]Nuu".to_vec(),
        Vec::new(),
    ] {
        let result = outcome(&temp, &archive(&[b"\x80\x02", &code[..], b"."].concat()));
        assert!(
            matches!(
                result,
                Err(Error::Damaged(_) | Error::UnsupportedFormat(_) | Error::UnsupportedTensor(_))
            ),
            "{code:?}: {result:?}"
        );
    }
}

#[test]
fn only_dictionaries_of_tensors_with_lora_names_are_loras() {
    let temp = Temp::new();
    let tensor = || Dense::default().code();
    for code in [
        b"\x80\x02N.".to_vec(),
        state(&[]),
        state(&[("weight", tensor())]),
        state(&[(NAME, tensor()), ("rank", number(3))]),
        state(&[(NAME, tensor()), ("__metadata__", tensor())]),
        state(&[(NAME, tensor()), (NAME, number(3))]),
        [&b"\x80\x02}N"[..], &tensor(), b"s."].concat(),
    ] {
        let result = outcome(&temp, &archive(&code));
        assert!(matches!(result, Err(Error::NotLora)), "{result:?}");
    }
    let resumed = state(&[(NAME, tensor()), ("optimizer", b"}".to_vec())]);
    let result = outcome(&temp, &archive(&resumed));
    assert!(matches!(result, Err(Error::TrainingState)), "{result:?}");
    let once = outcome(&temp, &archive(&state(&[(NAME, tensor())]))).unwrap();
    let twice = state(&[(NAME, number(3)), (NAME, tensor())]);
    assert_eq!(outcome(&temp, &archive(&twice)).unwrap(), once);
}

#[test]
fn a_small_file_cannot_claim_much_memory_or_time() {
    let temp = Temp::new();
    let wrap = |code: &[u8]| archive(&[b"\x80\x02", code, b"."].concat());
    // Copies of a large dictionary.
    let items: Vec<u8> = (0..100_000)
        .flat_map(|index| [text(&index.to_string()), b"N".to_vec()].concat())
        .collect();
    let copies = [
        b"}(",
        &items[..],
        b"uq\x01](",
        &global("collections", "OrderedDict"),
        b"q\x02",
        &b"h\x02h\x01\x85R".repeat(5000),
        b"e",
    ]
    .concat();
    assert_damaged(outcome(&temp, &wrap(&copies)));
    // Nesting; dropping it must not recurse either.
    let nested = b"\x85".repeat(3_000_000);
    let result = outcome(&temp, &wrap(&[b")", &nested[..]].concat()));
    assert!(matches!(result, Err(Error::NotLora)), "{result:?}");
    assert_damaged(outcome(&temp, &wrap(&b")".repeat(9_000_000))));
    let doubled = b"q\x01h\x01\x86".repeat(500);
    let result = outcome(&temp, &wrap(&[b")", &doubled[..]].concat()));
    assert!(matches!(result, Err(Error::NotLora)), "{result:?}");
    // One small storage used for a very large tensor.
    let repeated = Dense {
        shape: vec![1 << 16, 1 << 16],
        stride: vec![0, 0],
        ..Default::default()
    };
    let result = outcome(&temp, &archive(&state(&[(NAME, repeated.code())])));
    assert!(
        matches!(result, Err(Error::UnsupportedFormat(_))),
        "{result:?}"
    );
    // A text and a storage that are not there.
    assert_damaged(outcome(&temp, &wrap(b"X\xff\xff\xff\xff")));
    let huge = Dense {
        count: i32::MAX,
        ..Default::default()
    };
    let pickle = state(&[(NAME, huge.code())]);
    assert_damaged(outcome(&temp, &archive(&pickle)));
    assert_damaged(outcome(&temp, &legacy(&pickle, "0", i32::MAX.into(), &[])));
}

#[test]
fn every_truncation_is_noticed() {
    let temp = Temp::new();
    for name in ["plain.bin", "plain-legacy.bin"] {
        let bytes = fs::read(fixtures().join(name)).unwrap();
        for length in 0..bytes.len() {
            let result = outcome(&temp, &bytes[..length]);
            match result {
                Err(Error::Damaged(_)) => {}
                Err(Error::UnsupportedFormat(_)) if length <= 32 => {}
                other => panic!("{name} {length}: {other:?}"),
            }
        }
    }
}

#[test]
fn changed_tensor_data_is_noticed_in_the_zip_layout() {
    let mut bytes = archive(&state(&[(NAME, Dense::default().code())]));
    let data = 3f32.to_le_bytes();
    let position = bytes.windows(4).position(|bytes| bytes == data).unwrap();
    bytes[position] ^= 1;
    assert_damaged(outcome(&Temp::new(), &bytes));
}

#[test]
fn shapes_are_read_without_the_data() {
    let temp = Temp::new();
    let mut bytes = archive(&state(&[(NAME, Dense::default().code())]));
    let data = 3f32.to_le_bytes();
    let position = bytes.windows(4).position(|bytes| bytes == data).unwrap();
    bytes[position] ^= 1;
    let shapes = shapes(&temp.write("a.bin", &bytes)).unwrap();
    assert_eq!(
        shapes.into_iter().collect::<Vec<_>>(),
        [(NAME.to_owned(), vec![2, 2])]
    );
}

#[test]
fn random_changes_end_with_an_error_or_a_result() {
    let temp = Temp::new();
    let mut random = StdRng::seed_from_u64(1);
    for name in [
        "ordered.bin",
        "ordered-legacy.bin",
        "names.bin",
        "names-legacy.bin",
    ] {
        let original = fs::read(fixtures().join(name)).unwrap();
        for _ in 0..1000 {
            let mut bytes = original.clone();
            for _ in 0..[1, 1, 2, 8][random.random_range(0..4)] {
                let position = random.random_range(0..bytes.len());
                bytes[position] = random.random();
            }
            let _ = outcome(&temp, &bytes);
        }
    }
}

#[test]
fn random_pickles_end_with_an_error_or_a_result() {
    let mut random = StdRng::seed_from_u64(2);
    let row = Dense {
        shape: vec![4],
        stride: vec![1],
        ..Default::default()
    };
    let original = state(&[(NAME, Dense::default().code()), ("b", row.code())]);
    let mut results = 0;
    for _ in 0..100_000 {
        let mut bytes = original.clone();
        for _ in 0..[1, 2, 5][random.random_range(0..3)] {
            let start = random.random_range(2..bytes.len());
            let end = (start + random.random_range(0..3)).min(bytes.len());
            let new: Vec<u8> = (0..random.random_range(0..3))
                .map(|_| random.random())
                .collect();
            bytes.splice(start..end, new);
        }
        let mut storages = Storages::default();
        if let Ok((pickle, value)) = pickle::read(&mut &bytes[..], Some(&mut storages)) {
            for storage in &mut storages.all {
                storage.start = Some(100);
            }
            if storages.place().is_ok() {
                results += usize::from(lora(&pickle, value, &storages).is_ok());
            }
        }
    }
    assert!(results > 100, "{results}");
}

#[test]
fn a_tensor_outside_its_storage_is_damage() {
    let temp = Temp::new();
    let change = |change: fn(&mut Dense)| {
        let mut tensor = Dense::default();
        change(&mut tensor);
        archive(&state(&[(NAME, tensor.code())]))
    };
    for file in [
        change(|tensor| tensor.shape = vec![2, 3]),
        change(|tensor| tensor.offset = 1),
        change(|tensor| tensor.offset = -1),
        change(|tensor| tensor.stride = vec![3, 1]),
        change(|tensor| tensor.stride = vec![-1, 1]),
        change(|tensor| tensor.shape = vec![2]),
        change(|tensor| tensor.shape = vec![-1, 2]),
        change(|tensor| {
            tensor.shape = vec![1 << 30; 3];
            tensor.stride = vec![0; 3];
        }),
        change(|tensor| tensor.count = 5),
        change(|tensor| tensor.count = -1),
        change(|tensor| tensor.key = "1"),
        change(|tensor| tensor.key = "../data.pkl"),
    ] {
        assert_damaged(outcome(&temp, &file));
    }
}

#[test]
fn unsupported_containers_are_named() {
    let temp = Temp::new();
    let pickle = state(&[(NAME, Dense::default().code())]);
    let mut plain = ZipWriter::new(io::Cursor::new(Vec::new()));
    plain
        .start_file("readme.txt", SimpleFileOptions::default())
        .unwrap();
    for (bytes, kind) in [
        ([&b"GGUF"[..], &[0; 40]].concat(), "gguf"),
        (b"hello, world, this is text".to_vec(), "unknown"),
        (pickle.clone(), "unknown"),
        (b"\x08\0\0\0\0\0\0\0{\"a\":1} ".to_vec(), "safetensors"),
        (plain.finish().unwrap().into_inner(), "zip"),
        (
            archive_with(&pickle, CompressionMethod::Deflated, &[]),
            "compressed zip",
        ),
        (
            archive_with(&pickle, CompressionMethod::Stored, &["constants.pkl"]),
            "torchscript",
        ),
        (
            [&LEGACY_START[..], b"\x80\x02K\x05."].concat(),
            "unknown version",
        ),
    ] {
        match outcome(&temp, &bytes) {
            Err(Error::UnsupportedFormat(found)) => assert_eq!(found, kind),
            other => panic!("{kind}: {other:?}"),
        }
    }
    assert_damaged(outcome(&temp, b""));
}

#[test]
fn nothing_is_left_after_a_cancel_or_a_failure() {
    let temp = Temp::new();
    let output = temp.path("adapter_model.safetensors");
    let source = fixtures().join("plain.bin");
    let cancelled = CancellationToken::new();
    cancelled.cancel();
    let result = convert_lora(&source, &output, &cancelled);
    assert!(matches!(result, Err(Error::Cancelled)), "{result:?}");

    let mut file = File::open(&source).unwrap();
    let (pickle, value, storages) = open(&mut file, None).unwrap();
    let tensors = lora(&pickle, value, &storages).unwrap();
    let result = tensor::write(&mut file, tensors.clone(), &output, None, &cancelled);
    assert!(matches!(result, Err(Error::Cancelled)), "{result:?}");
    let going = CancellationToken::new();
    let result = tensor::write(&mut file, tensors, &output, Some(100), &going);
    assert!(
        matches!(result, Err(Error::DiskFull(Some((needed, 100)))) if needed > 100),
        "{result:?}"
    );
    assert_eq!(fs::read_dir(temp.path("")).unwrap().count(), 0);

    fs::write(&output, "mine").unwrap();
    let result = convert(&source, &output);
    assert!(matches!(result, Err(Error::OutputExists)), "{result:?}");
    assert_eq!(fs::read(&output).unwrap(), b"mine");
    let missing = convert(&temp.path("none.bin"), &output);
    assert!(matches!(missing, Err(Error::Read(_))), "{missing:?}");
}
