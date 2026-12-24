//! Executes the few pickle instructions `torch.save` writes, without running
//! what the pickle names. Names select a [`Function`] or a data type of this
//! module; any other name ends the reading. This accepts what
//! `torch.load(weights_only=True)` accepts for dense tensors.
//!
//! Objects refer to each other by index, so that nesting of any depth is read
//! and dropped without recursion.

use super::{
    damaged,
    tensor::{DType, Tensor},
    Error, Result,
};
use std::{
    collections::HashMap,
    io::{BufRead, Read},
};

/// Bytes of a pickle. Those of real files are far smaller, even for models.
pub const MAX_PICKLE: u64 = 256 << 20;
/// Instructions, plus the items that calls copy. Bounds the memory a file can
/// claim, to a few hundred megabytes. A tensor takes about 50.
const MAX_STEPS: u64 = 8_000_000;

/// A data type by the name PyTorch gives it.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Kind {
    name: &'static str,
    /// Absent when safetensors cannot hold it.
    dtype: Option<DType>,
    size: u64,
}

fn kind(name: &str) -> Option<Kind> {
    let (name, dtype) = match name {
        "float64" | "double" => ("float64", DType::F64),
        "float32" | "float" => ("float32", DType::F32),
        "float16" | "half" => ("float16", DType::F16),
        "bfloat16" => ("bfloat16", DType::BF16),
        "int64" | "long" => ("int64", DType::I64),
        "int32" | "int" => ("int32", DType::I32),
        "int16" | "short" => ("int16", DType::I16),
        "int8" => ("int8", DType::I8),
        "uint64" => ("uint64", DType::U64),
        "uint32" => ("uint32", DType::U32),
        "uint16" => ("uint16", DType::U16),
        "uint8" => ("uint8", DType::U8),
        "bool" => ("bool", DType::BOOL),
        "complex64" | "cfloat" => ("complex64", DType::C64),
        "float8_e4m3fn" => ("float8_e4m3fn", DType::F8_E4M3),
        "float8_e4m3fnuz" => ("float8_e4m3fnuz", DType::F8_E4M3FNUZ),
        "float8_e5m2" => ("float8_e5m2", DType::F8_E5M2),
        "float8_e5m2fnuz" => ("float8_e5m2fnuz", DType::F8_E5M2FNUZ),
        "float8_e8m0fnu" => ("float8_e8m0fnu", DType::F8_E8M0),
        _ => {
            let (name, size) = match name {
                "complex128" | "cdouble" => ("complex128", 16),
                "complex32" | "chalf" => ("complex32", 4),
                "float4_e2m1fn_x2" => ("float4_e2m1fn_x2", 1),
                "qint8" => ("qint8", 1),
                "quint8" => ("quint8", 1),
                "qint32" => ("qint32", 4),
                "quint4x2" => ("quint4x2", 1),
                "quint2x4" => ("quint2x4", 1),
                _ => return None,
            };
            return Some(Kind {
                name,
                dtype: None,
                size,
            });
        }
    };
    Some(Kind {
        name,
        dtype: Some(dtype),
        size: dtype.size(),
    })
}

/// The type of the elements of a storage class.
fn storage_kind(class: &str) -> Option<Kind> {
    kind(match class {
        "DoubleStorage" => "float64",
        "FloatStorage" => "float32",
        "HalfStorage" => "float16",
        "BFloat16Storage" => "bfloat16",
        "LongStorage" => "int64",
        "IntStorage" => "int32",
        "ShortStorage" => "int16",
        "CharStorage" => "int8",
        "ByteStorage" | "UntypedStorage" => "uint8",
        "BoolStorage" => "bool",
        "ComplexFloatStorage" => "complex64",
        "ComplexDoubleStorage" => "complex128",
        "QInt8Storage" => "qint8",
        "QUInt8Storage" => "quint8",
        "QInt32Storage" => "qint32",
        "QUInt4x2Storage" => "quint4x2",
        "QUInt2x4Storage" => "quint2x4",
        _ => return None,
    })
}

/// What a pickle may call.
#[derive(Debug, Clone, Copy, PartialEq)]
pub enum Function {
    Dict,
    Set,
    Bytearray,
    Complex,
    Encode,
    Size,
    /// Makes something no tensor depends on.
    Opaque,
    Tensor,
    TensorV2,
    TensorV3,
    Parameter,
    FromType,
}

fn function(name: &str) -> Option<Function> {
    Some(match name {
        "collections.OrderedDict" | "collections.Counter" => Function::Dict,
        "builtins.set" => Function::Set,
        "builtins.bytearray" => Function::Bytearray,
        "builtins.complex" => Function::Complex,
        "_codecs.encode" => Function::Encode,
        "torch.Size" => Function::Size,
        "torch.device" | "torch.serialization._get_layout" => Function::Opaque,
        "torch._utils._rebuild_tensor" => Function::Tensor,
        "torch._utils._rebuild_tensor_v2" => Function::TensorV2,
        "torch._utils._rebuild_tensor_v3" => Function::TensorV3,
        "torch._utils._rebuild_parameter" | "torch._utils._rebuild_parameter_with_state" => {
            Function::Parameter
        }
        "torch._tensor._rebuild_from_type_v2" => Function::FromType,
        _ => return None,
    })
}

/// Functions of PyTorch that make something other than a dense tensor.
fn other_tensor(name: &str) -> Option<&'static str> {
    Some(match name.strip_prefix("torch._utils.")? {
        "_rebuild_qtensor" => "quantized",
        "_rebuild_sparse_tensor" | "_rebuild_sparse_csr_tensor" => "sparse",
        "_rebuild_nested_tensor" => "nested",
        "_rebuild_meta_tensor_no_storage" => "meta",
        "_rebuild_wrapper_subclass" => "subclass",
        "_rebuild_device_tensor_from_numpy" | "_rebuild_device_tensor_from_cpu_tensor" => "device",
        _ => return None,
    })
}

/// Names that are only passed on.
fn is_value(name: &str) -> bool {
    [
        "torch.per_tensor_affine",
        "torch.per_tensor_symmetric",
        "torch.per_channel_affine",
        "torch.per_channel_symmetric",
        "torch.per_channel_affine_float_qparams",
        "torch.nn.parameter.Parameter",
        "torch.Tensor",
    ]
    .contains(&name)
}

#[derive(Debug, Clone, Copy, PartialEq)]
pub enum Value {
    None,
    Bool(bool),
    Int(i64),
    /// An integer no size or position can have.
    Large,
    Float(f64),
    /// Something nothing here looks into, such as a device or a set.
    Opaque,
    Name,
    Function(Function),
    Kind(Kind),
    /// Index in [`Pickle::texts`].
    Text(u32),
    Bytes {
        empty: bool,
    },
    /// Index in [`Pickle::lists`].
    Tuple(u32),
    List(u32),
    /// Index in [`Pickle::dicts`].
    Dict(u32),
    /// Index in [`Storages::views`].
    View(u32),
    /// Index in [`Storages::tensors`].
    Tensor(u32),
}

/// The objects of one pickle.
#[derive(Default)]
pub struct Pickle {
    texts: Vec<Box<str>>,
    lists: Vec<Vec<Value>>,
    /// Entries in the order they were added; a later one replaces an earlier
    /// one with the same key.
    dicts: Vec<Vec<(Value, Value)>>,
}

impl Pickle {
    pub fn text(&self, value: Value) -> Option<&str> {
        match value {
            Value::Text(index) => Some(&self.texts[index as usize]),
            _ => None,
        }
    }

    pub fn list(&self, value: Value) -> Option<&[Value]> {
        match value {
            Value::List(index) => Some(&self.lists[index as usize]),
            _ => None,
        }
    }

    pub fn dict(&self, value: Value) -> Option<&[(Value, Value)]> {
        match value {
            Value::Dict(index) => Some(&self.dicts[index as usize]),
            _ => None,
        }
    }

    fn tuple(&self, value: Value) -> Result<&[Value]> {
        match value {
            Value::Tuple(index) => Ok(&self.lists[index as usize]),
            _ => Err(damaged("not a tuple")),
        }
    }

    fn sequence(&self, value: Value) -> Result<&[Value]> {
        self.list(value).map_or_else(|| self.tuple(value), Ok)
    }

    fn sizes(&self, value: Value) -> Result<Vec<u64>> {
        self.tuple(value)?
            .iter()
            .map(|value| match value {
                Value::Int(size) => u64::try_from(*size).ok(),
                _ => None,
            })
            .collect::<Option<_>>()
            .ok_or_else(|| damaged("a shape that is not a tuple of sizes"))
    }

    fn truthy(&self, value: Value) -> bool {
        match value {
            Value::None => false,
            Value::Bool(value) => value,
            Value::Int(value) => value != 0,
            Value::Float(value) => value != 0.0,
            Value::Text(index) => !self.texts[index as usize].is_empty(),
            Value::Bytes { empty } => !empty,
            Value::Tuple(index) | Value::List(index) => !self.lists[index as usize].is_empty(),
            Value::Dict(index) => !self.dicts[index as usize].is_empty(),
            _ => true,
        }
    }

    fn add_list(&mut self, items: Vec<Value>) -> u32 {
        self.lists.push(items);
        (self.lists.len() - 1) as u32
    }

    fn add_dict(&mut self, items: Vec<(Value, Value)>) -> Value {
        self.dicts.push(items);
        Value::Dict((self.dicts.len() - 1) as u32)
    }
}

/// The raw data of a storage. `start` is known only after the pickle.
pub struct Storage {
    pub key: Box<str>,
    kind: Kind,
    pub bytes: u64,
    pub start: Option<u64>,
}

impl Storage {
    /// Whether `count` elements are what the pickle announced.
    pub fn holds(&self, count: i64) -> bool {
        bytes(self.kind, count) == Some(self.bytes)
    }
}

/// Part of a storage; only the older layout has parts.
#[derive(Clone, Copy)]
struct View {
    storage: usize,
    offset: u64,
    bytes: u64,
}

struct Pending {
    tensor: Tensor,
    view: View,
    /// In bytes, from the start of the view.
    offset: u64,
}

/// The storages and tensors a pickle describes.
#[derive(Default)]
pub struct Storages {
    pub all: Vec<Storage>,
    pub by_key: HashMap<Box<str>, usize>,
    views: Vec<View>,
    tensors: Vec<Pending>,
}

fn bytes(kind: Kind, count: i64) -> Option<u64> {
    u64::try_from(count).ok()?.checked_mul(kind.size)
}

impl Storages {
    /// Tells the tensors where they are, once the storages know it.
    pub fn place(&mut self) -> Result<()> {
        let outside = || damaged("a tensor exceeds its storage");
        for pending in &mut self.tensors {
            let start = self.all[pending.view.storage]
                .start
                .ok_or_else(|| damaged("a storage without data"))?;
            let base = start.checked_add(pending.view.offset).ok_or_else(outside)?;
            let limit = base.checked_add(pending.view.bytes).ok_or_else(outside)?;
            pending.tensor.start = base.checked_add(pending.offset).ok_or_else(outside)?;
            pending.tensor.check(limit)?;
        }
        Ok(())
    }

    pub fn tensor(&self, value: Value) -> Option<&Tensor> {
        match value {
            Value::Tensor(index) => Some(&self.tensors[index as usize].tensor),
            _ => None,
        }
    }

    fn view(&mut self, pickle: &Pickle, reference: &[Value]) -> Result<Value> {
        let unknown = || damaged("an unknown kind of storage");
        let (Value::Kind(kind), Some(key), Value::Int(count)) = (match reference {
            [tag, kind, key, _location, count] | [tag, kind, key, _location, count, _]
                if pickle.text(*tag) == Some("storage") =>
            {
                (*kind, pickle.text(*key), *count)
            }
            _ => return Err(unknown()),
        }) else {
            return Err(unknown());
        };
        let size = bytes(kind, count).ok_or_else(unknown)?;
        let storage = match self.by_key.get(key) {
            Some(index) => *index,
            None => {
                self.all.push(Storage {
                    key: key.into(),
                    kind,
                    bytes: size,
                    start: None,
                });
                self.by_key.insert(key.into(), self.all.len() - 1);
                self.all.len() - 1
            }
        };
        let known = &self.all[storage];
        if known.kind != kind || known.bytes != size {
            return Err(damaged("a storage described in two ways"));
        }
        let (mut offset, mut length) = (0, size);
        if let Some(part) = reference.get(5).filter(|part| **part != Value::None) {
            let outside = || damaged("a storage view outside its storage");
            let [_, Value::Int(from), Value::Int(count)] = pickle.sequence(*part)? else {
                return Err(outside());
            };
            offset = bytes(kind, *from).ok_or_else(outside)?;
            length = bytes(kind, *count).ok_or_else(outside)?;
            if offset.checked_add(length).is_none_or(|end| end > size) {
                return Err(outside());
            }
        }
        self.views.push(View {
            storage,
            offset,
            bytes: length,
        });
        Ok(Value::View((self.views.len() - 1) as u32))
    }
}

/// Reads one pickle from `input` and returns its objects and the outermost
/// one. Without `storages` the pickle must not refer to any.
pub fn read(input: &mut impl BufRead, storages: Option<&mut Storages>) -> Result<(Pickle, Value)> {
    let mut reader = Reader {
        input,
        left: MAX_PICKLE,
        steps: 0,
        pickle: Pickle::default(),
        storages,
        stack: Vec::new(),
    };
    let value = reader.run()?;
    Ok((reader.pickle, value))
}

struct Reader<'a, R> {
    input: &'a mut R,
    left: u64,
    steps: u64,
    pickle: Pickle,
    storages: Option<&'a mut Storages>,
    stack: Vec<Value>,
}

impl<R: BufRead> Reader<'_, R> {
    fn spend(&mut self, count: usize) -> Result<()> {
        self.steps += count as u64;
        if self.steps > MAX_STEPS {
            return Err(damaged("the pickle is too large"));
        }
        Ok(())
    }

    fn take(&mut self, count: u64) -> Result<()> {
        self.left = self
            .left
            .checked_sub(count)
            .ok_or_else(|| damaged("the pickle is too large"))?;
        Ok(())
    }

    fn bytes<const N: usize>(&mut self) -> Result<[u8; N]> {
        self.take(N as u64)?;
        let mut bytes = [0; N];
        self.input.read_exact(&mut bytes).map_err(Error::read)?;
        Ok(bytes)
    }

    fn byte(&mut self) -> Result<u8> {
        Ok(self.bytes::<1>()?[0])
    }

    fn word(&mut self) -> Result<u32> {
        Ok(u32::from_le_bytes(self.bytes()?))
    }

    fn blob(&mut self, count: u64) -> Result<Vec<u8>> {
        self.take(count)?;
        let mut bytes = Vec::new();
        // Grows with what is really there, not with what the file claims.
        self.input
            .by_ref()
            .take(count)
            .read_to_end(&mut bytes)
            .map_err(Error::Read)?;
        if bytes.len() as u64 != count {
            return Err(damaged("the file ends early"));
        }
        Ok(bytes)
    }

    fn string(&mut self, count: u64) -> Result<Value> {
        let text = utf8(self.blob(count)?)?;
        self.pickle.texts.push(text.into_boxed_str());
        Ok(Value::Text((self.pickle.texts.len() - 1) as u32))
    }

    /// A line of a name, which ends with a line break.
    fn line(&mut self) -> Result<String> {
        let mut line = Vec::new();
        self.input
            .by_ref()
            .take(1024)
            .read_until(b'\n', &mut line)
            .map_err(Error::Read)?;
        self.take(line.len() as u64)?;
        if line.pop() != Some(b'\n') {
            return Err(damaged("a name without an end"));
        }
        utf8(line)
    }

    fn pop(&mut self) -> Result<Value> {
        self.stack.pop().ok_or_else(empty)
    }

    fn top(&self) -> Result<Value> {
        self.stack.last().copied().ok_or_else(empty)
    }

    fn run(&mut self) -> Result<Value> {
        let mut marks = Vec::new();
        let mut memo = HashMap::new();
        loop {
            self.spend(1)?;
            let code = self.byte()?;
            let value = match code {
                // PROTO
                0x80 => match self.byte()? {
                    2 => continue,
                    other => {
                        return Err(Error::UnsupportedFormat(format!("pickle protocol {other}")))
                    }
                },
                // STOP
                b'.' => return self.pop(),
                // GLOBAL
                b'c' => {
                    let (module, name) = (self.line()?, self.line()?);
                    find(&module, &name)?
                }
                // REDUCE, NEWOBJ
                b'R' | 0x81 => {
                    let args = self.pop()?;
                    let Value::Function(function) = self.pop()? else {
                        return Err(damaged("a call of something that is not a function"));
                    };
                    self.call(function, args)?
                }
                // BUILD: attributes, such as the module versions a state dict carries.
                b'b' => {
                    self.pop()?;
                    if !matches!(self.top()?, Value::Dict(_) | Value::Tensor(_)) {
                        return Err(Error::UnsupportedTensor("legacy"));
                    }
                    continue;
                }
                // BINPERSID
                b'Q' => {
                    let reference = self.pop()?;
                    let reference = self.pickle.tuple(reference)?;
                    match &mut self.storages {
                        Some(storages) => storages.view(&self.pickle, reference)?,
                        None => return Err(damaged("an unexpected storage")),
                    }
                }
                // MARK
                b'(' => {
                    marks.push(self.stack.len());
                    continue;
                }
                // TUPLE
                b't' => {
                    let items = self.pop_mark(&mut marks)?;
                    Value::Tuple(self.pickle.add_list(items))
                }
                b')' => Value::Tuple(self.pickle.add_list(Vec::new())),
                // TUPLE1, TUPLE2, TUPLE3
                0x85..=0x87 => {
                    let start = self.stack.len().checked_sub(usize::from(code - 0x84));
                    let items = self.stack.split_off(start.ok_or_else(empty)?);
                    Value::Tuple(self.pickle.add_list(items))
                }
                b']' => Value::List(self.pickle.add_list(Vec::new())),
                b'}' => self.pickle.add_dict(Vec::new()),
                // EMPTY_SET
                0x8f => Value::Opaque,
                // APPEND, APPENDS
                b'a' | b'e' => {
                    let items = match code {
                        b'a' => vec![self.pop()?],
                        _ => self.pop_mark(&mut marks)?,
                    };
                    let Value::List(list) = self.top()? else {
                        return Err(damaged("items for something that is not a list"));
                    };
                    self.pickle.lists[list as usize].extend(items);
                    continue;
                }
                // SETITEM, SETITEMS
                b's' | b'u' => {
                    let items = if code == b'u' {
                        self.pop_mark(&mut marks)?
                    } else {
                        let value = self.pop()?;
                        vec![self.pop()?, value]
                    };
                    let (Value::Dict(dict), (pairs, [])) = (self.top()?, items.as_chunks::<2>())
                    else {
                        return Err(damaged("items for something that is not a dictionary"));
                    };
                    for [key, value] in pairs {
                        check_key(*key)?;
                        self.pickle.dicts[dict as usize].push((*key, *value));
                    }
                    continue;
                }
                b'N' => Value::None,
                0x88 => Value::Bool(true),
                0x89 => Value::Bool(false),
                // BININT1, BININT2, BININT
                b'K' => Value::Int(self.byte()?.into()),
                b'M' => Value::Int(u16::from_le_bytes(self.bytes()?).into()),
                b'J' => Value::Int(i32::from_le_bytes(self.bytes()?).into()),
                // LONG1
                0x8a => {
                    let count = self.byte()?;
                    integer(&self.blob(count.into())?)
                }
                b'G' => Value::Float(f64::from_be_bytes(self.bytes()?)),
                // BINUNICODE; SHORT_BINSTRING, the text of Python 2
                b'X' => {
                    let count = self.word()?;
                    self.string(count.into())?
                }
                b'U' => {
                    let count = self.byte()?;
                    self.string(count.into())?
                }
                // BINPUT, LONG_BINPUT
                b'q' | b'r' => {
                    let index = self.index(code == b'q')?;
                    memo.insert(index, self.top()?);
                    continue;
                }
                // BINGET, LONG_BINGET
                b'h' | b'j' => {
                    let index = self.index(code == b'h')?;
                    let known = memo.get(&index).copied();
                    known.ok_or_else(|| damaged("an unknown reference"))?
                }
                other => {
                    return Err(Error::UnsupportedFormat(format!(
                        "pickle instruction 0x{other:02x}"
                    )))
                }
            };
            self.stack.push(value);
        }
    }

    fn index(&mut self, short: bool) -> Result<u32> {
        if short {
            Ok(self.byte()?.into())
        } else {
            self.word()
        }
    }

    fn pop_mark(&mut self, marks: &mut Vec<usize>) -> Result<Vec<Value>> {
        let start = marks.pop().ok_or_else(empty)?;
        Ok(self.stack.split_off(start.min(self.stack.len())))
    }

    fn call(&mut self, function: Function, args: Value) -> Result<Value> {
        let wrong = || damaged("a call with unexpected arguments");
        let items = self.pickle.tuple(args)?;
        // No function has more arguments that matter; copying a long tuple
        // for every call could take forever.
        let mut first = [Value::None; 8];
        let count = items.len().min(first.len());
        first[..count].copy_from_slice(&items[..count]);
        Ok(match (function, &first[..count]) {
            (Function::Dict, []) => self.pickle.add_dict(Vec::new()),
            (Function::Dict, [source @ Value::Dict(index)]) => {
                self.spend(self.pickle.dicts[*index as usize].len())?;
                let pairs = self.pickle.dict(*source).unwrap_or_default().to_vec();
                self.pickle.add_dict(pairs)
            }
            (Function::Dict, [source @ Value::List(index)]) => {
                self.spend(self.pickle.lists[*index as usize].len())?;
                let mut pairs = Vec::new();
                for pair in self.pickle.sequence(*source)? {
                    let [key, value] = self.pickle.sequence(*pair)? else {
                        return Err(wrong());
                    };
                    check_key(*key)?;
                    pairs.push((*key, *value));
                }
                self.pickle.add_dict(pairs)
            }
            (Function::Set, []) | (Function::Opaque, _) => Value::Opaque,
            (Function::Set, [items]) => {
                self.spend(self.pickle.sequence(*items)?.len())?;
                for item in self.pickle.sequence(*items)? {
                    check_key(*item)?;
                }
                Value::Opaque
            }
            (Function::Size, [size]) => {
                self.spend(self.pickle.sequence(*size)?.len())?;
                let sizes = self.pickle.sequence(*size)?.to_vec();
                if !sizes
                    .iter()
                    .all(|size| matches!(size, Value::Int(_) | Value::Large))
                {
                    return Err(wrong());
                }
                Value::Tuple(self.pickle.add_list(sizes))
            }
            (Function::Encode, [text, encoding]) => {
                let (Some(text), Some("latin1" | "latin-1")) =
                    (self.pickle.text(*text), self.pickle.text(*encoding))
                else {
                    return Err(wrong());
                };
                let count = text.len();
                self.spend(count)?;
                if self
                    .pickle
                    .text(first[0])
                    .is_some_and(|text| text.chars().any(|c| u32::from(c) > 0xff))
                {
                    return Err(damaged("bytes in an unknown encoding"));
                }
                Value::Bytes { empty: count == 0 }
            }
            (Function::Bytearray, []) => Value::Bytes { empty: true },
            (Function::Bytearray, [bytes @ Value::Bytes { .. }, ..]) => *bytes,
            (Function::Complex, [real, imaginary])
                if [real, imaginary].iter().all(|part| {
                    matches!(part, Value::Int(_) | Value::Float(_) | Value::Bool(_))
                }) =>
            {
                Value::Opaque
            }
            (Function::Parameter, [tensor @ Value::Tensor(_), ..]) => *tensor,
            (Function::FromType, [Value::Function(function), _type, inner, _state])
                if matches!(
                    function,
                    Function::Tensor | Function::TensorV2 | Function::TensorV3
                ) =>
            {
                self.tensor(*function, *inner)?
            }
            (Function::Tensor | Function::TensorV2 | Function::TensorV3, _) => {
                self.tensor(function, args)?
            }
            _ => return Err(wrong()),
        })
    }

    fn tensor(&mut self, function: Function, args: Value) -> Result<Value> {
        let without = || damaged("a tensor without a storage");
        let (view, offset, shape, stride, kind, metadata) =
            match (function, self.pickle.tuple(args)?) {
                (Function::Tensor, [view, offset, shape, stride]) => {
                    (view, offset, shape, stride, None, &[][..])
                }
                (
                    Function::TensorV2,
                    [view, offset, shape, stride, _grad, _hooks, metadata @ ..],
                ) => (view, offset, shape, stride, None, metadata),
                (
                    Function::TensorV3,
                    [view, offset, shape, stride, _grad, _hooks, Value::Kind(kind), metadata @ ..],
                ) => (view, offset, shape, stride, Some(*kind), metadata),
                _ => return Err(without()),
            };
        // The data of a conjugate or negative view differs from the values of the tensor.
        for flags in metadata.iter().filter_map(|value| self.pickle.dict(*value)) {
            for flag in ["conj", "neg"] {
                let set = flags
                    .iter()
                    .rfind(|(key, _)| self.pickle.text(*key) == Some(flag));
                if set.is_some_and(|(_, value)| self.pickle.truthy(*value)) {
                    return Err(Error::UnsupportedTensor("lazy view"));
                }
            }
        }
        let (Some(storages), Value::View(view), Value::Int(offset)) =
            (&mut self.storages, *view, *offset)
        else {
            return Err(without());
        };
        let view = storages.views[view as usize];
        let kind = kind.unwrap_or(storages.all[view.storage].kind);
        let dtype = kind.dtype.ok_or(Error::UnsupportedTensor(kind.name))?;
        storages.tensors.push(Pending {
            tensor: Tensor {
                dtype,
                shape: self.pickle.sizes(*shape)?,
                stride: self.pickle.sizes(*stride)?,
                start: 0,
            },
            view,
            offset: bytes(kind, offset).ok_or_else(|| damaged("a tensor before its storage"))?,
        });
        Ok(Value::Tensor((storages.tensors.len() - 1) as u32))
    }
}

fn empty() -> Error {
    damaged("the stack is empty")
}

fn utf8(bytes: Vec<u8>) -> Result<String> {
    String::from_utf8(bytes).map_err(|_| damaged("text that is not UTF-8"))
}

fn check_key(key: Value) -> Result<()> {
    match key {
        Value::None
        | Value::Bool(_)
        | Value::Int(_)
        | Value::Large
        | Value::Float(_)
        | Value::Text(_)
        | Value::Bytes { .. } => Ok(()),
        _ => Err(damaged("a key that is not a plain value")),
    }
}

/// A little-endian integer in two's complement of any length.
fn integer(bytes: &[u8]) -> Value {
    let fill = match bytes.last() {
        Some(last) if last & 0x80 != 0 => 0xff,
        _ => 0,
    };
    let mut value = [fill; 8];
    let count = bytes.len().min(8);
    value[..count].copy_from_slice(&bytes[..count]);
    let value = i64::from_le_bytes(value);
    let fits = bytes[count..].iter().all(|byte| *byte == fill) && (value < 0) == (fill != 0);
    if fits {
        Value::Int(value)
    } else {
        Value::Large
    }
}

fn find(module: &str, name: &str) -> Result<Value> {
    // The name in Python 2.
    let module = if module == "__builtin__" {
        "builtins"
    } else {
        module
    };
    if let Some(kind) = kind(name).filter(|_| module == "torch") {
        return Ok(Value::Kind(kind));
    }
    if matches!(module, "torch" | "torch.cuda" | "torch.storage") {
        if let Some(kind) = storage_kind(name) {
            return Ok(Value::Kind(kind));
        }
    }
    let full = format!("{module}.{name}");
    if let Some(kind) = other_tensor(&full) {
        return Err(Error::UnsupportedTensor(kind));
    }
    if let Some(function) = function(&full) {
        return Ok(Value::Function(function));
    }
    if is_value(&full) {
        return Ok(Value::Name);
    }
    // The name goes into messages and logs.
    let shown = full.chars().take(200).map(|c| {
        let plain = matches!(c, '\'' | '"' | '\\') || c.escape_debug().len() == 1;
        if plain {
            c
        } else {
            '?'
        }
    });
    Err(Error::Unsafe(shown.collect()))
}
