"""Real engine reference matrix; takes a voice folder and two transcribed WAVs."""
import argparse
import json
import os
from pathlib import Path
import socket
import subprocess
import time
import urllib.request
import urllib.error

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("model")
    parser.add_argument("voice")
    parser.add_argument("natural")
    parser.add_argument("statement")
    parser.add_argument("question")
    parser.add_argument("interrogative")
    parser.add_argument("--project", action="store_true")
    parser.add_argument("--other")
    parser.add_argument("--cross")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--text", default="这两段声音，你能听出区别吗？")
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]

    def call(route, data=None):
        with urllib.request.urlopen(f"http://127.0.0.1:{port}/{route}",
                None if data is None else json.dumps(data).encode(), timeout=180) as response:
            return response.read(), json.loads(response.headers.get("X-TTS-Metadata", "{}"))

    start = time.perf_counter()
    process = subprocess.Popen(["bin/engines/qwen3tts.exe", "--params", "engines/qwen3tts/params.json"], env={
        **os.environ, "TTS_STUDIO_PORT": str(port),
        "TTS_STUDIO_SETTINGS": json.dumps({"base_model": args.model})})
    try:
        while True:
            assert process.poll() is None and time.perf_counter() - start < 150
            try:
                status = json.loads(call("health")[0])
                if status["status"] == "ready":
                    break
                assert status["status"] != "failed", status
            except urllib.error.URLError:
                pass
            time.sleep(.1)
        print("startup (s)", time.perf_counter() - start)
        assert any(p["key"] == "semantic_reference" for p in json.loads(call("describe")[0])["params"])

        def run(name, params, mode, text=args.text):
            begin = time.perf_counter()
            try:
                wav, meta = call("synthesize", {"request_id":name,"text":text,
                    "params":{"language":"chinese","seed":1234, **params}})
            except urllib.error.HTTPError as e:
                details = e.read().decode()
                print(name, e.code, details)
                assert mode is None and e.code in (400,409), details
                return
            print(name,round(time.perf_counter()-begin,3),len(wav),meta)
            assert meta["mode"] == mode and meta["seed"] == 1234
            if mode == "lora_icl":
                assert meta["reference_frames"] > 0 and meta["reference_tokens"] > 0
            assert wav.startswith(b"RIFF") and len(wav) > 44
            (args.output / (name+".wav")).write_bytes(wav)
            return wav

        voice = {"voice":args.voice}
        clip = {"reference":args.natural}
        joint = {**voice, **clip, "semantic_reference":True}
        natural = {**joint, "ref_text":args.statement}
        run("missing", {}, None)
        run("missing-wav", {**voice,"semantic_reference":True}, None)
        run("missing-transcript", joint, None)
        corrupt = args.output / "invalid.wav"
        corrupt.write_bytes(b"broken")
        run("corrupt", {**natural,"reference":str(corrupt)}, None)
        run("deleted", {**natural,"reference":str(args.output / "absent")}, None)
        run("clone", clip, "clone")
        run("icl", {**clip, "ref_text":args.statement}, "icl")
        pure = run("pure", voice, "lora")
        a = run("statement",natural,"lora_icl")
        assert a == run("repeat", natural,"lora_icl")
        b = run("question",{**natural,"reference":args.question,"ref_text":args.interrogative},"lora_icl")
        assert a != b and a != pure and b != pure
        assert a != run("audio-change",{**natural,"reference":args.question},"lora_icl")
        assert a != run("text-change",{**natural,"ref_text":args.interrogative},"lora_icl")
        call("cancel", {"request_id":"cancelled"})
        run("cancelled",natural,None)
        assert pure == run("disabled",{**natural,"semantic_reference":False},"lora")
        if args.cross:
            run("cross",{**natural,"reference":args.cross,"ref_text":"ignored"},"lora_icl")
        if args.other:
            run("other",{**natural,"voice":args.other},"lora_icl")
        run("scale",{**natural,"lora_scale":0.8},"lora_icl")
        assert a == run("restored",natural,"lora_icl")
        for option in ["off","codes","audio"]:
            run("long-"+option,{**natural,"continuation":option,"chunk_chars":20},"lora_icl",
                "我们来听听第一段声音。第二段听起来是不是更自然？")
        if args.project:
            project_matrix(call, args, natural, voice)
    finally:
        if process.poll() is None:
            try:
                call("shutdown", {})
                process.wait(15)
            finally:
                if process.poll() is None:
                    process.terminate()

def project_matrix(call, args, fixed, pure):
    """Keep the script, settings and seeds identical across all treatments."""
    lines = ["傍晚，我们终于到了山脚下。", "雨刚停，山路上还有一点积水。", "你看，远处是不是有一盏灯？",
             "等一下，让我把地图拿出来。", "沿着这条小路再走十分钟。", "过了前面的桥，我们就到家了。"]
    results = []

    def generate(name, text, params, mode="codes", previous=None, expected=None):
        project = {"mode": mode}
        if previous:
            project["previous"] = {"scope": previous["context_scope"], "text": previous["text"],
                                   mode: previous["_codec" if mode == "codes" else "path"]}
        params = {"language": "chinese", "seed": 1234, **params}
        start = time.perf_counter()
        wav, meta = call("synthesize", dict(request_id=name, params=params, text=text, project=project))
        wall = round(time.perf_counter() - start, 3)
        path = args.output / (name+".wav")
        path.write_bytes(wav)
        assert meta["context_used"] == (expected or (mode if previous else "none"))
        print("context", name, wall, meta.get("reference_frames"), meta["context_used"])
        row = dict(**meta, name=name, path=str(path.resolve()), text=text, params=params, wall=wall)
        results.append(row)
        return row

    for name, params, group in [("independent", pure, 1), ("group", pure, 2), ("fixed", fixed, 1),
                                ("codes", fixed, 1), ("audio", fixed, 1)]:
        prev = None
        for i in range(0, len(lines), group):
            mode = name if name in ("codes", "audio") else "codes"
            row = generate(f"{name}-{i}", "".join(lines[i:i+group]), params, mode, prev)
            if name in ("codes", "audio"):
                if prev:
                    assert row["reference_cache_hit"] and row["reference_frames"] > first["reference_frames"]
                else:
                    first = row
                    assert Path(row["path"]).read_bytes() == (args.output / "fixed-0.wav").read_bytes()
                prev = row
    prior = next(r for r in results if r["name"] == "codes-0")
    changesets = [("transcript", {"ref_text": args.interrogative}), ("wav", {"reference": args.question}),
                  ("scale", {"lora_scale": .8}), ("language", {"language": "auto"})]
    if args.other:
        changesets.append(("voice", {"voice": args.other}))
    for name, changes in changesets:
        generate("reset-"+name, lines[1], {**fixed, **changes}, previous=prior, expected="reset")
    absolute = {**fixed, "voice": str(Path(args.voice).resolve())}
    replay = generate("replay", lines[1], absolute, previous=prior)
    assert Path(replay["path"]).read_bytes() == (args.output / "codes-1.wav").read_bytes()
    for mode in ("audio", "codes"):
        generate("pure-"+mode, lines[1], pure, mode, results[0])
    for invalid in ["!", "_"*32, "A"*3232]:
        try:
            generate("invalid", lines[1], fixed, previous={**prior, "_codec": invalid})
        except urllib.error.HTTPError as e:
            assert e.code == 400
        else:
            raise AssertionError("invalid codes accepted")
    (args.output / "project.json").write_text(json.dumps(results, ensure_ascii=False), encoding="utf8")


if __name__ == "__main__":
    main()
