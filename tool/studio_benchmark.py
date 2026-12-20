"""Offline Studio gateway/MCP acceptance and timing with an isolated settings folder."""
import argparse
import io
import json
from pathlib import Path
import shutil
import socket
from statistics import median
import subprocess
import time
import urllib.request
import urllib.error
import wave


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("voice", type=Path)
    parser.add_argument("other", type=Path)
    parser.add_argument("reference", type=Path)
    parser.add_argument("transcript")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--irodori", action="store_true")
    parser.add_argument("--irodori-binary", type=Path,
                        help="Run Irodori regressions with a candidate executable outside the installation")
    parser.add_argument("--release", action="store_true", help="Use the optimized gateway and MCP binaries")
    parser.add_argument("--schedule", action="store_true",
                        help="Compare alternating and grouped independent requests, including WAV identity")
    parser.add_argument("--repeat", type=int, default=3)
    parser.add_argument("--device", default="auto")
    args = parser.parse_args()
    if args.repeat < 1:
        parser.error("--repeat must be positive")
    root = Path.cwd()
    profile = "release" if args.release else "debug"
    mcp = root / "rust" / "target" / profile / "studio-mcp.exe"
    if not mcp.is_file() or not mcp.with_name("studio-server.exe").is_file():
        parser.error(f"Build the {profile} MCP and gateway binaries first")
    out = args.output.resolve()
    (out / "user").mkdir(parents=True)
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]
    engines = ["qwen3tts"] + (["irodori-v5", "irodori"] if args.irodori or args.irodori_binary else [])
    for engine in engines:
        folder = out / "engines" / engine
        folder.mkdir(parents=True)
        manifest = json.loads((root / "engines" / engine / "engine.json").read_text("utf8"))
        launch = manifest["launch"]
        launch["command"] = launch["command"].replace("${studio_dir}", root.as_posix())
        if engine in ("irodori", "irodori-v5") and args.irodori_binary:
            launch["command"] = str(args.irodori_binary.resolve(strict=True))
        launch["cwd"] = str(root)
        (folder / "engine.json").write_text(json.dumps(manifest), "utf8")
        shutil.copyfile(root/"engines"/engine/"params.json", folder/"params.json")
    settings = {"gateway": {"port":port}, "engines": {
        e: {"settings": {"device": args.device}} for e in engines}}
    (out/"user/settings.json").write_text(json.dumps(settings), "utf8")
    gpu = None
    if shutil.which("nvidia-smi"):
        with (out/"gpu.csv").open("w") as log:
            gpu = subprocess.Popen(["nvidia-smi", "-i", "0", "--query-gpu=memory.used",
                                    "--format=csv,noheader,nounits", "-lms", "250"], stdout=log)
    t0 = time.perf_counter()
    process = subprocess.Popen([str(mcp), "--studio-dir", str(out)],
                               stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, encoding="utf8")
    samples = []

    def rpc(method, params, ident=1):
        msg = {"jsonrpc":"2.0","method":method,"params":params}
        if ident:
            msg["id"] = ident
        process.stdin.write(json.dumps(msg)+"\n")
        process.stdin.flush()
        if ident:
            while True:
                response = json.loads(process.stdout.readline())
                if response.get("id") == ident:
                    assert "result" in response, response
                    result = response["result"]
                    assert not result.get("isError"), result
                    return result

    def post(path, data):
        request = urllib.request.Request(f"http://127.0.0.1:{port}/{path}", json.dumps(data).encode(),
                                         {"Content-Type":"application/json"})
        try:
            with urllib.request.urlopen(request, timeout=300) as reply:
                return reply.read(), json.loads(reply.headers.get("X-TTS-Metadata","{}"))
        except urllib.error.HTTPError as error:
            raise RuntimeError(error.read().decode()) from error

    def measure(label, engine, text, params, record=False):
        before = time.perf_counter()
        raw, meta = post("tts", dict(text=text, engine=engine, params=params, record=record))
        elapsed = time.perf_counter()-before
        with wave.open(io.BytesIO(raw)) as f:
            duration = f.getnframes()/f.getframerate()
        start = time.perf_counter()
        (out/f"{label}-{len(samples)}.wav").write_bytes(raw)
        samples.append(dict(case=label, wall=elapsed, duration=duration, metadata=meta["engine"],
                            write=time.perf_counter()-start))
        print(label,round(elapsed,3),round(duration,3),meta["engine"].get("warning",""),flush=True)
        return raw, meta

    def compare_schedule(joint):
        # Both orders start with A already active and finish on B. Queue
        # position is not a request identity: compare by original script index.
        other = str(args.other.resolve())
        timeline = ["这是第一段。", "听起来怎么样？", "第三段的语气变了吗？", "这就是最后一句。"]
        jobs = [{**joint, "voice": other if i % 2 else joint["voice"], "seed": 1234+i}
                for i in range(len(timeline))]
        expected = {}
        orders = [("alternating", [0, 1, 2, 3]), ("grouped", [0, 2, 1, 3])]
        for repeat in range(args.repeat):
            for label, order in (orders if repeat % 2 == 0 else orders[::-1]):
                measure("schedule-reset", "qwen3tts", timeline[0], jobs[0])
                batch = []
                for i in order:
                    wav, meta = measure(label, "qwen3tts", timeline[i], jobs[i])
                    assert meta["engine"]["seed"] == jobs[i]["seed"]
                    assert wav == expected.setdefault(i, wav), f"Scheduling changed unit {i+1}"
                    batch.append(samples[-1])
                    batch[-1].update(unit=i+1, repeat=repeat)
                wall = sum(r["wall"] for r in batch)
                audio = sum(r["duration"] for r in batch)
                print("queue", label, "total", round(wall, 3), "first", round(batch[0]["wall"], 3),
                      "audio/wall", round(audio / wall, 3), flush=True)

    try:
        rpc("initialize", {"protocolVersion":"2025-03-26","capabilities":{},
                           "clientInfo":{"name":"studio-check","version":"1"}})
        rpc("notifications/initialized",{},None)
        print("startup",time.perf_counter()-t0)
        start = time.perf_counter()
        rpc("tools/call",{"name":"start_engine","arguments":{"engine":"qwen3tts"}},2)
        print("load",time.perf_counter()-start)
        text = "这两段声音，你能听出区别吗？"
        voice = {"voice":str(args.voice.resolve()),"language":"chinese","seed":1234}
        joint = {**voice,"semantic_reference":True,"reference":str(args.reference.resolve()),
                 "ref_text":args.transcript}
        first, meta = measure("first","qwen3tts",text,joint,True)
        assert meta["engine"]["mode"] == "lora_icl" and meta["engine"]["reference_frames"]
        record = json.loads(next((out/"user/outputs").glob("*.json")).read_text("utf8"))
        assert record["params"] == meta["params"] and record["metadata"]["seed"] == 1234
        rpc("tools/call",{"name":"synthesize","arguments":{"engine":"qwen3tts","params":joint,
            "text":text,"output_path":str(out/"mcp.wav")}},3)
        assert (out/"mcp.wav").read_bytes() == first
        for _ in range(args.repeat):
            wav, meta = measure("hit","qwen3tts",text,joint)
            assert wav == first and meta["engine"]["reference_cache_hit"]
            _, meta = measure("legacy","qwen3tts",text,{**joint,"semantic_reference":False})
            assert "reference" not in meta["params"] and meta["engine"]["mode"] == "lora"
            for mode in ("off","codes","audio"):
                measure(mode,"qwen3tts","我们来听听第一段声音。第二段听起来是不是更自然？",
                        {**joint,"continuation":mode,"chunk_chars":20})
        for name, phrase in [("statement","昨晚下了一整夜的雨。"), ("question",text),
                ("technical","模型每秒生成十二帧，输出采样率为二万四千赫兹。"),
                ("long","这次我们测试一段连续旁白。请留意句间停顿、尾音和节奏变化。"*4)]:
            for temp in (.75,.9):
                measure(f"{name}-{temp}","qwen3tts",phrase,{**joint,"temperature":temp})
        baseline = {"back": first}
        for _ in range(args.repeat):
            for case, params in [("other", {**joint, "voice": str(args.other.resolve())}),
                                 ("back", joint), ("scale", {**joint, "lora_scale": .85})]:
                wav, _ = measure(case, "qwen3tts", text, params)
                assert wav == baseline.setdefault(case, wav), f"Adapter switch changed {case}"
        if args.schedule:
            compare_schedule(joint)
        post("engines/qwen3tts/stop",{})
        for engine in engines[1:]:
            post(f"engines/{engine}/start",{})
            for name, phrase in [("short","おはようございます。"),
                                ("long","昨日は一晩中、雨が降っていました。今朝、窓を開けると、街がすっかりきれいになっていました。"*3),
                                ("single","静かな朝の公園を散歩しながら新しい一日の始まりについてゆっくりと考えました"*2+"。")]:
                baseline = None
                for _ in range(args.repeat):
                    wav, _ = measure(engine+"-"+name,engine,phrase,{"seed":1234})
                    if baseline is not None:
                        assert baseline == wav, f"PCM mismatch: {engine}-{name}"
                    baseline = wav
            post(f"engines/{engine}/stop",{})
    finally:
        process.stdin.close()
        process.wait(timeout=60)
        if gpu:
            gpu.terminate()
            gpu.wait()
            mem = [int(x) for x in (out/"gpu.csv").read_text().splitlines() if x.isdigit()]
            if mem:
                print("device MiB (initial / peak)",mem[0],max(mem))
        (out/"metrics.json").write_text(json.dumps(samples, ensure_ascii=False, indent=2),"utf8")
        for case in sorted({s["case"] for s in samples}):
            subset = [s for s in samples if s["case"] == case]
            print(case, len(subset), "median wall/audio (s)",
                  *(round(median(s[k] for s in subset),3) for k in ("wall","duration")))


if __name__ == "__main__":
    main()
