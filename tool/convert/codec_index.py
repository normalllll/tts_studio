#!/usr/bin/env python3
"""Write the tensor index Studio uses to read the Irodori codec weights without PyTorch.

  python tool/convert/codec_index.py <weights.pth> rust/src/models/codec.json

Studio converts one published file, identified by its SHA-256. The index lists where each tensor
lies in it, so the conversion copies byte ranges and never interprets the pickle. Run this again
only when the download list moves to another version of the codec. It needs no packages.
"""

import argparse
import hashlib
import json
import math
import pickle
import struct
import zipfile
from collections import OrderedDict
from pathlib import Path

DTYPES = {"FloatStorage": ("F32", 4), "HalfStorage": ("F16", 2), "BFloat16Storage": ("BF16", 2),
          "LongStorage": ("I64", 8), "IntStorage": ("I32", 4)}


class Index(pickle.Unpickler):
    """Accepts only what a tensor dictionary is made of."""

    def find_class(self, module, name):
        if (module, name) == ("collections", "OrderedDict"):
            return OrderedDict
        if (module, name) == ("torch._utils", "_rebuild_tensor_v2"):
            return lambda storage, offset, shape, strides, *_: (storage, offset, shape, strides)
        if module == "torch" and name in DTYPES:
            return name
        raise pickle.UnpicklingError(f"unexpected {module}.{name}")

    def persistent_load(self, identifier):
        _, storage_type, key, _, _ = identifier
        return storage_type, key


def contiguous(shape, strides):
    expected = 1
    for size, stride in zip(reversed(shape), reversed(strides)):
        if size != 1 and stride != expected:
            return False
        expected *= size
    return True


def build(path):
    with open(path, "rb") as file:
        digest = hashlib.file_digest(file, "sha256").hexdigest()
    with zipfile.ZipFile(path) as archive, open(path, "rb") as file:
        entries = {}
        for info in archive.infolist():
            if info.compress_type != zipfile.ZIP_STORED:
                raise SystemExit(f"error: {info.filename} is compressed")
            # The local header repeats the name and has its own extra field.
            file.seek(info.header_offset + 26)
            name, extra = struct.unpack("<HH", file.read(4))
            entries[info.filename.split("/", 1)[1]] = info.header_offset + 30 + name + extra
            if info.filename.endswith("/data.pkl"):
                pickled = info
        with archive.open(pickled) as data:
            state = Index(data).load()["state_dict"]
    tensors = []
    for name, ((storage_type, key), offset, shape, strides) in state.items():
        if not contiguous(shape, strides):
            raise SystemExit(f"error: {name} is not contiguous")
        dtype, width = DTYPES[storage_type]
        tensors.append([name, dtype, list(shape), entries[f"data/{key}"] + offset * width,
                        math.prod(shape) * width])
    return {"sha256": digest, "size": path.stat().st_size, "tensors": tensors}


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("weights", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    index = build(args.weights)
    rows = ",\n".join("    " + json.dumps(row) for row in index["tensors"])
    text = (f'{{\n  "sha256": "{index["sha256"]}",\n  "size": {index["size"]},\n'
            f'  "tensors": [\n{rows}\n  ]\n}}\n')
    args.output.write_text(text, encoding="utf-8", newline="\n")
    print(f"{len(index['tensors'])} tensors")


if __name__ == "__main__":
    main()
