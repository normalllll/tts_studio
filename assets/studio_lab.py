"""Local analysis and Qwen3 training worker. JSON request on stdin, result on stdout."""
import contextlib
import difflib
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import unicodedata
from collections import defaultdict

import numpy as np
import soundfile as sf
import librosa

os.environ["HF_HUB_OFFLINE"] = "1"


def chinese_number(match):
    digits = match.group().translate(str.maketrans("零一二三四五六七八九〇两", "012345678902"))
    if digits.isdigit():
        return digits
    units = {"十": 10, "百": 100, "千": 1000, "万": 10000, "亿": 100000000}
    total = section = number = 0
    for ch in digits:
        if ch.isdigit():
            number = number * 10 + int(ch)
        elif units[ch] < 10000:
            section += (number or 1) * units[ch]
            number = 0
        else:
            total += (section + number or 1) * units[ch]
            section = number = 0
    return str(total + section + number)


def normalized(text, aliases):
    text = unicodedata.normalize("NFKC", text).casefold()
    for key, value in aliases.items():
        text = text.replace(key.casefold(), value.casefold())
    text = re.sub(r"(?<=\d)\.(?=\d)", "点", text)
    text = text.replace("赫兹", "hz").replace("赫茲", "hz")
    text = re.sub(r"[零一二三四五六七八九〇两十百千万亿]+", chinese_number, text)
    return "".join(c for c in text if c.isalnum())


def word_clock(decoded, seconds, aliases):
    """Map normalized transcript characters to intervals inside Whisper words."""
    text = normalized(decoded["text"], aliases)
    raw, spans = [], []
    for chunk in decoded.get("chunks", []):
        start, end = chunk.get("timestamp") or (None, None)
        word = normalized(chunk["text"], aliases)
        if not word or start is None or end is None or not 0 <= start < end <= seconds + .12:
            continue
        raw.append(word)
        for i in range(len(word)):
            spans.append((start + (end-start)*i/len(word), start + (end-start)*(i+1)/len(word)))
    result = [None] * len(text)
    # Normalization across a word boundary can change length (e.g. 二万).
    for a, b, n in difflib.SequenceMatcher(None, "".join(raw), text, autojunk=False).get_matching_blocks():
        result[b:b+n] = spans[a:a+n]
    return result


def compare(script, transcript, seconds, aliases, clock=None):
    expected, heard = [normalized(s, aliases) for s in (script, transcript)]
    result = []
    for op, i, j, a, b in difflib.SequenceMatcher(None, expected, heard, autojunk=False).get_opcodes():
        if op == "equal":
            continue
        if clock and a < len(clock) and clock[a]:
            where = clock[a][0]
        elif clock and a and clock[a-1]:
            where = clock[a-1][1]
        else:
            where = seconds * a / max(1, len(heard))
        result.append(f"≈{min(seconds, where):.2f}s {expected[i:j] or '∅'} → {heard[a:b] or '∅'}")
    return result


def forced_cuts(asr, audio, parts):
    """Align an intact short take to the supplied script, not the ASR hypothesis."""
    import torch
    from scipy.ndimage import median_filter
    model = asr.model
    cfg = model.generation_config
    if len(audio) < 3200 or len(audio) > 16000 * 28 or not getattr(cfg, "alignment_heads", None):
        return []
    tokens = [asr.tokenizer.encode(s, add_special_tokens=False) for s in parts]
    offsets = np.cumsum([len(ids) for ids in tokens])
    if offsets[-1] + 5 >= model.config.max_target_positions or any(not ids for ids in tokens):
        return []
    with torch.inference_mode():
        mel = asr.feature_extractor(audio, sampling_rate=16000, return_tensors="pt").input_features
        memory = model.model.encoder(mel.to(model.device, model.dtype)).last_hidden_state
        start = cfg.decoder_start_token_id
        def decode(ids, weights=False):
            return model.model.decoder(input_ids=torch.tensor([ids], device=model.device),
                encoder_hidden_states=memory, output_attentions=weights, use_cache=False, return_dict=True)
        languages = list(cfg.lang_to_id.values())
        language = languages[int(model.proj_out(decode([start]).last_hidden_state)[0, 0, languages].argmax())]
        prefix = [start, language, cfg.task_to_id["transcribe"], cfg.no_timestamps_token_id]
        ids = prefix + [item for group in tokens for item in group]
        heads = decode(ids, True).cross_attentions
        frames = len(audio) // 320
        att = torch.stack([heads[layer][0, head, len(prefix)-1:, :frames]
                           for layer, head in cfg.alignment_heads]).float().cpu().numpy()
    att -= att.mean(axis=1, keepdims=True)
    att /= np.maximum(att.std(axis=1, keepdims=True), 1e-6)
    costs = -median_filter(att, size=(1, 1, 7)).mean(axis=0)
    _, path = librosa.sequence.dtw(C=costs)
    onset = np.full(len(costs), frames)
    np.minimum.at(onset, path[:, 0], path[:, 1])
    return [float(onset[i]) * .02 for i in offsets[:-1]]


def caption_cuts(audio, parts, transcript, aliases, clock, forced):
    """Accept only ordered text anchors confirmed by a quiet acoustic boundary."""
    words = [normalized(s, aliases) for s in parts]
    expected, heard = "".join(words), normalized(transcript, aliases)
    if not all(words) or not expected or not heard or len(parts) < 2:
        return None
    match = difflib.SequenceMatcher(None, expected, heard, autojunk=False)
    mapping = {a+i: b+i for a, b, n in match.get_matching_blocks() for i in range(n)}
    seconds = len(audio) / 16000
    # 10 ms RMS bins. Merge brief low-level bumps inside an otherwise quiet gap.
    frames = audio[:len(audio)//160*160].reshape(-1, 160)
    if len(frames) < 10:
        return None
    rms = np.sqrt(np.mean(frames**2, axis=1))
    floor = min(.012, max(.001, np.percentile(rms, 95) * .065))
    quiet = rms < floor
    edges = np.diff(np.r_[0, quiet, 0])
    gaps = []
    for a, b in zip(np.flatnonzero(edges == 1), np.flatnonzero(edges == -1)):
        if b-a < 4:
            continue
        if gaps and a-gaps[-1][1] <= 4 and rms[gaps[-1][1]:a].max(initial=0) < .018:
            gaps[-1] = (gaps[-1][0], b)
        else:
            gaps.append((a, b))
    # A missing short caption can hide inside a high global score.
    safe = match.ratio() >= .82
    cursor = 0
    for word in words:
        count = sum(i in mapping for i in range(cursor, cursor + len(word)))
        if count < .7 * len(word):
            safe = False
        cursor += len(word)
    cuts = []
    for index, pos in enumerate(np.cumsum([len(w) for w in words])[:-1]):
        left, right = mapping.get(pos-1), mapping.get(pos)
        linked = left is not None and right == left+1
        anchor = None
        if linked and clock and clock[left] and clock[right]:
            anchor = (clock[left][1] + clock[right][0]) / 2
        if forced:
            hint = forced[index]
            if not 0 < hint < seconds:
                return None
        elif anchor is not None:
            hint = anchor
        else:
            return None
        if not linked or anchor is None or abs(hint-anchor) > .55 or (not forced and clock[left][1] > clock[right][0] + .1):
            safe = False
        candidates = []
        for a, b in gaps:
            if a == 0 or b == len(frames):
                continue
            distance = max(a/100-hint, hint-b/100, 0)
            if distance <= .19:
                candidates.append((distance - min(.1, (b-a)/350), a, b))
        if candidates:
            _, a, b = min(candidates)
            middle = (a+b)//2
            # Keep the cut off a short transient even in a merged gap.
            bin_index = min((i for i in range(a+1, b-1) if quiet[i]), key=lambda i: abs(i-middle))
            hint = bin_index / 100
            if not quiet[bin_index-1:bin_index+2].all():
                safe = False
        else:
            safe = False
        if hint <= (cuts[-1] if cuts else 0) + .08 or hint >= seconds - .08:
            return None
        cuts.append(round(hint, 3))
    return dict(cuts=cuts, safe=bool(safe), method="dtw" if forced else "words", captions=parts)


def read_audio(path, rate=24000):
    data, sr = sf.read(path, always_2d=True, dtype="float32")
    if not len(data) or not np.isfinite(data).all():
        raise ValueError(f"Invalid WAV: {path}")
    y = data.mean(axis=1)
    return librosa.resample(y, orig_sr=sr, target_sr=rate) if sr != rate else y


def metrics(y):
    sr = 24000
    db = 20 * np.log10(np.maximum(librosa.feature.rms(y=y, frame_length=960, hop_length=240)[0], 1e-6))
    active = db > max(-52, np.max(db) - 35)
    changes = np.diff(np.r_[0, ~active, 0])
    starts, ends = np.where(changes == 1)[0], np.where(changes == -1)[0]
    reasons = []
    for start, end in zip(starts, ends):
        if end - start >= 100:
            reasons.append(f"silence {start/100:.2f}–{end/100:.2f}s")
    saturated = np.flatnonzero(np.abs(y) >= .999)
    if len(saturated) > 2:
        reasons.append(f"clip {saturated[0]/sr:.2f}s")
    if np.mean(y[-240:] ** 2) > .0025:
        reasons.append(f"tail {len(y)/sr:.2f}s")
    # A close-miked or fast speaker may have very little silence. Require
    # spectral evidence before labelling a high energy floor as noise.
    if len(y) >= 2400:
        spectrum = np.abs(librosa.stft(y, n_fft=1024, hop_length=240))
        band = spectrum[4:340]
        flat = librosa.feature.spectral_flatness(S=band)[0]
        quiet = db <= np.percentile(db, 20)
        if np.percentile(db, 10) > -42 and np.median(flat[quiet]) > .08 and np.mean(flat > .08) > .25:
            reasons.append("noise?")
        if active.any() and np.median(flat[active]) > .14 and np.max(db) < -22:
            reasons.append("breath?")
        # Sustained, separated tonal peaks through the quiet portions can
        # indicate accompaniment. Flag for listening, never auto-remove it.
        if len(y) >= sr * 2 and np.percentile(db, 20) > -52:
            from scipy.signal import find_peaks
            floor = np.percentile(band[:86, quiet], 25, axis=1)
            peaks, _ = find_peaks(floor, distance=4, prominence=max(.02, 5*np.median(floor)))
            if len(peaks) >= 4:
                reasons.append("music / tonal bed?")
    if len(y) < 2400 or not active.any():
        reasons.append("short/silent")
    pitch = librosa.yin(y, sr=sr, fmin=70, fmax=680, frame_length=2048, hop_length=240)
    pitch = pitch[active & (pitch > 74) & (pitch < 665)]
    f0 = span = 0.
    if len(pitch) > 6:
        semitones = 12 * np.log2(pitch)
        # Suppress isolated octave jumps, not sustained changes of register.
        from scipy.ndimage import median_filter
        delta = semitones - median_filter(semitones, size=9)
        octaves = np.abs(np.abs(delta) - 12) < 1.5
        semitones[octaves] -= np.sign(delta[octaves]) * 12
        f0 = float(2 ** (np.median(semitones) / 12))
        span = float(np.ptp(np.percentile(semitones, [10, 90])))
    elif len(y) > sr / 2 and "breath?" not in reasons:
        reasons.append("breath?")
    if len(db) > 60:
        decay = db[:-10]-db[10:]
        if np.percentile(decay, 95) < 6 and np.max(db) > -28:
            reasons.append("reverb?")
    return dict(seconds=len(y)/sr, db=float(10*np.log10(max(1e-12, np.mean(y*y)))),
                f0=round(f0, 2), span=round(span, 2), issues=reasons,
                fingerprint=hashlib.sha256(y.tobytes()).hexdigest())


def make_speaker(root):
    import torch
    from safetensors import safe_open
    from qwen_tts.core.models.configuration_qwen3_tts import Qwen3TTSSpeakerEncoderConfig
    from qwen_tts.core.models.modeling_qwen3_tts import Qwen3TTSSpeakerEncoder, mel_spectrogram

    base = root / "models/Qwen3-TTS-12Hz-1.7B-Base"
    config = json.loads((base / "config.json").read_text("utf8"))
    model = Qwen3TTSSpeakerEncoder(Qwen3TTSSpeakerEncoderConfig(**config["speaker_encoder_config"]))
    with safe_open(base / "model.safetensors", framework="pt") as tensors:
        model.load_state_dict({k.removeprefix("speaker_encoder."): tensors.get_tensor(k).float()
                               for k in tensors.keys() if k.startswith("speaker_encoder.")})
    model.eval()
    torch.set_num_threads(min(6, torch.get_num_threads()))

    @torch.no_grad()
    def encode(y):
        mel = mel_spectrogram(torch.from_numpy(y)[None], 1024, 128, 24000, 256, 1024, 0, 12000)
        v = model(mel.transpose(1, 2))[0].numpy().flatten()
        return v / max(1e-8, np.linalg.norm(v))
    return encode


def analyze(req):
    asr = encoder = None
    if req.get("asr"):
        import torch
        from transformers import pipeline
        asr = pipeline("automatic-speech-recognition", model=str(Path(req["asr"]).resolve(strict=True)),
                       device=0 if torch.cuda.is_available() else -1,
                       dtype=torch.float16 if torch.cuda.is_available() else torch.float32,
                       model_kwargs={"attn_implementation": "eager"})
    if req.get("speaker"):
        encoder = make_speaker(Path(req["root"]))
    rows = req["rows"]
    groups = defaultdict(list)
    seen = set()
    aliases = req.get("aliases", {})
    for row in rows:
        y = read_audio(row["path"])
        row.update(metrics(y))
        if row["fingerprint"] in seen:
            row["issues"].append("duplicate")
        seen.add(row["fingerprint"])
        if asr:
            audio = librosa.resample(y, orig_sr=24000, target_sr=16000)
            can_time = bool(getattr(asr.model.generation_config, "alignment_heads", None))
            decoded = asr(audio, chunk_length_s=28, generate_kwargs={"task": "transcribe"},
                          **({"return_timestamps": "word"} if can_time else {}))
            clock = word_clock(decoded, row["seconds"], aliases)
            row["heard"] = decoded["text"].strip()
            if not row.get("text"):
                row["text"] = row["heard"]
            row["issues"].extend(compare(row["text"], row["heard"], row["seconds"], aliases, clock))
            parts = row.get("captions", [])
            if len(parts) > 1:
                forced = forced_cuts(asr, audio, parts) if can_time else []
                row["alignment"] = caption_cuts(audio, parts, row["heard"], aliases, clock, forced)
        if encoder and len(y) > 2400:
            row["vector"] = encoder(y)
        row["speed"] = len(normalized(row.get("text", ""), aliases))/row["seconds"]
        groups[(row.get("role"), row.get("language"), row.get("style"))].append(row)
    for group in groups.values():
        med = {k: float(np.median([r[k] for r in group])) for k in ("f0", "span", "db", "speed")}
        vectors = [r["vector"] for r in group if "vector" in r]
        for r in group:
            if "vector" in r:
                v = r.pop("vector")
                if len(vectors) > 1:
                    others = np.sum(vectors, axis=0)-v
                    r["similarity"] = round(float(v @ others / max(np.linalg.norm(others), 1e-8)), 3)
                    if r["similarity"] < .6:
                        r["issues"].append("speaker?")
            if len(group) >= 3:
                if abs(r["db"]-med["db"]) > 7:
                    r["issues"].append("level")
                if med["speed"] and abs(r["speed"]/med["speed"]-1) > .45:
                    r["issues"].append("tempo")
                if med["f0"] and r["f0"] and abs(np.log2(r["f0"]/med["f0"])) > .45:
                    r["issues"].append("pitch")
                if r["f0"] > 1.35*med["f0"] and r["db"] > med["db"]+4:
                    r["issues"].append("shout?")
                if r["span"] < med["span"]*.45 and r["seconds"] >= 2:
                    r["issues"].append("narrow pitch range")
            # Compare pitch register, variation and tempo within this role.
            # A high habitual pitch alone is not an expressive performance.
            register = np.log2(max(1, r["f0"]) / max(1, med["f0"]))
            variation = r["span"] / max(1, med["span"])
            pace = r["speed"] / max(.1, med["speed"])
            r["cluster"] = ("expressive" if variation > 1.2 or (variation > 1.05 and register > .2)
                            else "dialogue" if pace > 1.05 or (register > .1 and pace > .9)
                            else "narration")
    return rows


def near_duplicate(a, b):
    if a == b:
        return True
    if 2 * min(len(a), len(b)) < .88 * (len(a) + len(b)):
        return False
    matcher = difflib.SequenceMatcher(None, a, b, autojunk=False)
    return matcher.quick_ratio() >= .88 and matcher.ratio() >= .88


def dataset(req, out):
    rows = []
    seen = set()
    for row in sorted(req["rows"], key=lambda r: r["path"]):
        if not row.get("selected") or not row.get("text", "").strip():
            continue
        key = normalized(row["text"], req.get("aliases", {}))
        if not key or row["fingerprint"] in seen:
            continue
        # Exclude near-duplicates entirely, so transitive variants cannot leak
        # through a random split. Keep different short replies distinct.
        if any(near_duplicate(key, old["key"]) for old in rows):
            continue
        seen.add(row["fingerprint"])
        rows.append(dict(row, key=key))
    if len(rows) < 2:
        raise ValueError("Select at least two distinct transcribed clips")
    rows.sort(key=lambda r: r["fingerprint"])
    split = max(1, len(rows)//10)
    ref = rows[split]["path"]
    for name, part in [("train", rows[split:]), ("val", rows[:split])]:
        with (out / f"{name}.jsonl").open("x", encoding="utf8") as fp:
            for r in part:
                if hashlib.sha256(read_audio(r["path"]).tobytes()).hexdigest() != r["fingerprint"]:
                    raise ValueError(f"Source changed: {r['path']}")
                fp.write(json.dumps(dict(audio=r["path"], text=r["text"], ref_audio=ref,
                                         language=req.get("language") or "Auto"), ensure_ascii=False)+"\n")
    (out / "evaluation.json").write_text(json.dumps({
        "seed": 1234, "temperature": .9, "texts": req["texts"],
        "sources": [r["fingerprint"] for r in rows]}, ensure_ascii=False, indent=2), "utf8")
    return {"train": len(rows)-split, "val": split, "seconds":sum(r["seconds"] for r in rows)}


def train(req, root, out):
    data = Path(req["data"])
    scripts = root / "finetuning"
    options = ["--init_model_path", str(root/"models/Qwen3-TTS-12Hz-1.7B-Base"),
               "--output_model_path", str(out/"checkpoints"), "--speaker_name", req["name"],
               "--num_epochs", str(int(req["epochs"])), "--attn_implementation", "sdpa",
               "--batch_size", "1", "--lr", str(float(req["lr"]))]
    if req.get("resume"):
        options += ["--resume_adapter", req["resume"]]
    for name in ("train", "val"):
        coded = str(out / f"{name}.codes.jsonl")
        options += [f"--{name}_jsonl", coded]
        subprocess.run([sys.executable, str(scripts/"prepare_data.py"),
                        "--tokenizer_model_path", str(root/"models/Qwen3-TTS-Tokenizer-12Hz"),
                        "--input_jsonl", str(data/f"{name}.jsonl"), "--output_jsonl", coded],
                       check=True, stdout=sys.stderr)
    (out/"config.json").write_text(json.dumps(options, indent=2), "utf8")
    loss = {}
    with subprocess.Popen([sys.executable, "-u", str(scripts/"sft_12hz_lora.py"), *options],
                          text=True, stdout=subprocess.PIPE) as process:
        for line in process.stdout:
            match = re.search(r"Epoch (\d+) \| Val Loss: ([\d.]+)", line)
            if match:
                loss[match[1]] = float(match[2])
                (out/"validation.json").write_text(json.dumps(loss), "utf8")
        if process.wait():
            raise RuntimeError("LoRA training failed")
    return loss


def package(folder, out, name):
    from safetensors.torch import load_file, save_file
    config = json.loads((folder/"config.json").read_text("utf8"))
    if config.get("tts_model_size") != "1b7" or len(config["talker_config"]["spk_id"]) != 1:
        raise ValueError("Expected one trained 1.7B speaker")
    files = {"adapter":"adapter_model.safetensors", "adapter_config":"adapter_config.json",
             "speaker_embedding":"speaker_embedding.safetensors", "tts_config":"tts_config.json"}
    for kind in ("adapter", "adapter_config"):
        shutil.copyfile(folder/files[kind], out/files[kind])
    speaker = load_file(folder/files["speaker_embedding"])["target_speaker_embedding"].float().flatten()
    if speaker.numel() != config["talker_config"]["hidden_size"]:
        raise ValueError("Incompatible speaker embedding")
    save_file({"speaker_embedding": speaker}, out/files["speaker_embedding"])
    shutil.copyfile(folder/"config.json", out/files["tts_config"])
    manifest = dict(format=1, kind="qwen3_voice", name=name, family="qwen3_tts",
                    model="qwen3-tts-12hz-1.7b-base", files=files, defaults={"lora_scale":1.})
    (out/"asset.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2), "utf8")
    return manifest


def run(req):
    root = Path(req.get("root", "")).resolve()
    if req.get("root") and (req.get("speaker") or req["action"] == "train"):
        sys.path.insert(0, str(root))
        os.environ["PYTHONPATH"] = str(root)
    action = req["action"]
    if action == "analyze":
        return analyze(req)
    if action == "train":
        if not req.get("root") or not req.get("data") or not req["name"].strip():
            raise ValueError("Specify Qwen3-TTS root, dataset and speaker")
        if int(req["epochs"]) < 1 or not 0 < float(req["lr"]) < 1:
            raise ValueError("Invalid epochs or learning rate")
    out = Path(req["out"])
    out.mkdir(parents=True, exist_ok=False)
    if action == "dataset":
        return dataset(req, out)
    if action == "train":
        return train(req, root, out)
    if action == "package":
        return package(Path(req["checkpoint"]), out, req["name"])
    raise ValueError(action)


if __name__ == "__main__":
    request = json.load(sys.stdin)
    with contextlib.redirect_stdout(sys.stderr):
        result = run(request)
    print(json.dumps(result, ensure_ascii=False, allow_nan=False))
