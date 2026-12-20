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
    process = subprocess.Popen(["bin/qwen3tts/qwen3tts.exe"], env={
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
    finally:
        if process.poll() is None:
            try:
                call("shutdown", {})
                process.wait(15)
            finally:
                if process.poll() is None:
                    process.terminate()

if __name__ == "__main__":
    main()
