"""Engine-side helper for the TTS Studio engine protocol (standard library only).

An adapter subclasses :class:`Engine` and calls :func:`serve`::

    class MyEngine(Engine):
        def load(self, settings, report):
            report("loading weights")
            self.model = ...

        def describe(self):
            return {"params": [float_param("speed", 1.0, min=0.5, max=2.0, label="Speed")]}

        def synthesize(self, text, params):
            samples = self.model(text, **params)
            return Audio(samples, 24000, {"seed": 42})

    serve(MyEngine())

The HTTP server starts before ``load`` so Studio can show loading progress.
Synthesis calls are serialized. Cancellation is cooperative: Studio sends
``POST /cancel`` and the running ``synthesize`` stops at its next
:func:`check_cancelled` call, or at the next forward pass of a module
registered with :func:`cancel_hook`. See docs/engine-protocol.md for the wire
format.
"""

from __future__ import annotations

import io
import json
import os
import sys
import threading
import traceback
import uuid
import wave
from collections import OrderedDict
from dataclasses import dataclass, field
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from typing import Any, Callable

PROTOCOL = 1

__all__ = [
    "PROTOCOL",
    "Audio",
    "Cancelled",
    "Engine",
    "EngineError",
    "cancel_hook",
    "check_cancelled",
    "serve",
    "wav_bytes",
    "int_param",
    "float_param",
    "bool_param",
    "string_param",
    "enum_param",
    "file_param",
    "choice",
    "group",
]


class EngineError(Exception):
    """A failure caused by the request; reported to the user as-is."""

    def __init__(self, message: str, status: int = 400):
        super().__init__(message)
        self.status = status


class Cancelled(Exception):
    """Raised by :func:`check_cancelled` when Studio cancelled the request."""


_current = threading.local()


def check_cancelled() -> None:
    """Raise :class:`Cancelled` if the request being synthesized on this
    thread was cancelled. Call it between expensive steps."""
    event = getattr(_current, "cancel", None)
    if event is not None and event.is_set():
        raise Cancelled()


def cancel_hook(module):
    """Check for cancellation before every forward pass of a torch module, so
    iterative generation (one forward per token or diffusion step) stops
    promptly. Returns the hook handle."""
    return module.register_forward_pre_hook(lambda *_: check_cancelled())


@dataclass
class Audio:
    """Mono or interleaved samples (float in [-1, 1] or int16), or WAV bytes."""

    samples: Any
    sample_rate: int = 0
    metadata: dict = field(default_factory=dict)
    channels: int = 1


class Engine:
    def load(self, settings: dict, report: Callable[[str], None]) -> None:
        """Load models using the startup settings declared in engine.json."""

    def describe(self) -> dict:
        """Return ``{"params": [...], "groups": [...], "max_text_chars": n}``."""
        raise NotImplementedError

    def synthesize(self, text: str, params: dict) -> Audio:
        raise NotImplementedError

    def unload(self) -> None:
        """Release resources before the process exits."""


# ---------------------------------------------------------------- parameters


def _common(key, type_, default, label, comment, group, advanced, nullable, required, visible_when):
    spec = {"key": key, "type": type_, "default": default}
    for name, value in (
        ("label", label),
        ("comment", comment),
        ("group", group),
        ("visible_when", visible_when),
    ):
        if value is not None:
            spec[name] = value
    if advanced:
        spec["advanced"] = True
    if nullable:
        spec["nullable"] = True
    if required:
        spec["required"] = True
    return spec


def _with_range(spec, min, max, step):
    for name, value in (("min", min), ("max", max), ("step", step)):
        if value is not None:
            spec[name] = value
    return spec


def int_param(key, default, *, min=None, max=None, step=None, label=None, comment=None,
              group=None, advanced=False, nullable=False, required=False, visible_when=None):
    return _with_range(
        _common(key, "int", default, label, comment, group, advanced, nullable, required, visible_when),
        min, max, step)


def float_param(key, default, *, min=None, max=None, step=None, label=None, comment=None,
                group=None, advanced=False, nullable=False, required=False, visible_when=None):
    return _with_range(
        _common(key, "float", default, label, comment, group, advanced, nullable, required, visible_when),
        min, max, step)


def bool_param(key, default, *, label=None, comment=None, group=None, advanced=False, visible_when=None):
    return _common(key, "bool", default, label, comment, group, advanced, False, False, visible_when)


def string_param(key, default="", *, multiline=False, max_length=None, placeholder=None,
                 suggestions=None, label=None, comment=None, group=None, advanced=False,
                 nullable=False, required=False, visible_when=None):
    spec = _common(key, "string", default, label, comment, group, advanced, nullable, required, visible_when)
    if multiline:
        spec["multiline"] = True
    if max_length is not None:
        spec["max_length"] = max_length
    if placeholder is not None:
        spec["placeholder"] = placeholder
    if suggestions:
        spec["suggestions"] = list(suggestions)
    return spec


def enum_param(key, default, options, *, label=None, comment=None, group=None, advanced=False,
               nullable=False, visible_when=None):
    spec = _common(key, "enum", default, label, comment, group, advanced, nullable, False, visible_when)
    spec["options"] = [o if isinstance(o, dict) else {"value": o} for o in options]
    return spec


def file_param(key, default="", *, kind=None, extensions=None, label=None, comment=None, group=None,
               advanced=False, required=False, visible_when=None):
    spec = _common(key, "file", default, label, comment, group, advanced, False, required, visible_when)
    if kind:
        spec["kind"] = kind
    if extensions:
        spec["extensions"] = list(extensions)
    return spec


def choice(value, label=None, comment=None, *, audio=None, visible_when=None):
    """An enum option. ``audio`` is a local file the UI can preview; the option
    is only offered while ``visible_when`` holds (same rules as for parameters)."""
    item = {"value": value}
    for name, field_value in (
        ("label", label),
        ("comment", comment),
        ("audio", audio),
        ("visible_when", visible_when),
    ):
        if field_value is not None:
            item[name] = field_value
    return item


def group(key, label=None, comment=None):
    item = {"key": key}
    if label is not None:
        item["label"] = label
    if comment is not None:
        item["comment"] = comment
    return item


# ---------------------------------------------------------------- audio


def wav_bytes(samples: Any, sample_rate: int, channels: int = 1) -> bytes:
    """Encode float [-1, 1] or int16 samples as 16-bit PCM WAV."""
    if isinstance(samples, (bytes, bytearray)):
        return bytes(samples)
    if hasattr(samples, "dtype"):  # numpy array, imported lazily by the caller
        import numpy as np

        array = np.asarray(samples)
        if array.dtype.kind == "f":
            array = (np.clip(array, -1.0, 1.0) * 32767.0).round().astype("<i2")
        else:
            array = array.astype("<i2")
        pcm = array.tobytes()
    else:
        import array as array_module

        values = [
            int(max(-1.0, min(1.0, s)) * 32767) if isinstance(s, float) else int(s)
            for s in samples
        ]
        data = array_module.array("h", values)
        if sys.byteorder == "big":
            data.byteswap()
        pcm = data.tobytes()
    buffer = io.BytesIO()
    with wave.open(buffer, "wb") as writer:
        writer.setnchannels(channels)
        writer.setsampwidth(2)
        writer.setframerate(sample_rate)
        writer.writeframes(pcm)
    return buffer.getvalue()


# ---------------------------------------------------------------- server


class _State:
    def __init__(self, engine: Engine):
        self.engine = engine
        self.status = "loading"
        self.message = "starting"
        self.lock = threading.Lock()
        self.server: ThreadingHTTPServer | None = None
        self.requests_lock = threading.Lock()
        self.requests: dict[str, threading.Event] = {}
        # Cancellations that arrived before their request was registered.
        self.early_cancels: OrderedDict[str, None] = OrderedDict()

    def register(self, request_id: str) -> threading.Event:
        with self.requests_lock:
            event = threading.Event()
            if request_id in self.early_cancels:
                del self.early_cancels[request_id]
                event.set()
            self.requests[request_id] = event
            return event

    def release(self, request_id: str) -> None:
        with self.requests_lock:
            self.requests.pop(request_id, None)

    def cancel(self, request_id: str) -> bool:
        with self.requests_lock:
            event = self.requests.get(request_id)
            if event is not None:
                event.set()
                return True
            self.early_cancels[request_id] = None
            while len(self.early_cancels) > 256:
                self.early_cancels.popitem(last=False)
            return False

    def report(self, message: str) -> None:
        self.message = message
        print(f"[engine] {message}", flush=True)


def _handler(state: _State):
    class Handler(BaseHTTPRequestHandler):
        protocol_version = "HTTP/1.1"

        def log_message(self, format, *args):  # keep stdout for engine logs
            pass

        def _send(self, status: int, body: bytes, content_type: str, headers: dict | None = None):
            self.send_response(status)
            self.send_header("Content-Type", content_type)
            self.send_header("Content-Length", str(len(body)))
            for key, value in (headers or {}).items():
                self.send_header(key, value)
            self.end_headers()
            self.wfile.write(body)

        def _json(self, status: int, value: Any):
            self._send(status, json.dumps(value, ensure_ascii=False).encode("utf-8"),
                       "application/json; charset=utf-8")

        def _error(self, status: int, message: str, code: str | None = None):
            error = {"message": message}
            if code:
                error["code"] = code
            self._json(status, {"error": error})

        def _body(self) -> Any:
            length = int(self.headers.get("Content-Length") or 0)
            return json.loads(self.rfile.read(length) or b"{}")

        def do_GET(self):
            if self.path == "/health":
                body = {"status": state.status}
                if state.message:
                    body["message"] = state.message
                self._json(200, body)
            elif self.path == "/describe":
                if state.status != "ready":
                    return self._error(503, "engine is not ready")
                try:
                    description = dict(state.engine.describe())
                except Exception as error:  # noqa: BLE001
                    traceback.print_exc()
                    return self._error(500, f"describe failed: {error}")
                description.setdefault("protocol", PROTOCOL)
                description.setdefault("groups", [])
                self._json(200, description)
            else:
                self._error(404, "not found")

        def do_POST(self):
            if self.path == "/shutdown":
                self._json(200, {"status": "stopping"})
                threading.Thread(target=_shutdown, args=(state,), daemon=True).start()
                return
            if self.path == "/cancel":
                try:
                    request_id = self._body().get("request_id")
                except Exception as error:  # noqa: BLE001
                    return self._error(400, f"invalid request: {error}")
                if not isinstance(request_id, str) or not request_id:
                    return self._error(400, "request_id is required")
                return self._json(200, {"cancelled": state.cancel(request_id)})
            if self.path != "/synthesize":
                return self._error(404, "not found")
            if state.status != "ready":
                return self._error(503, "engine is not ready")
            try:
                request = self._body()
                text = request.get("text")
                params = request.get("params") or {}
                request_id = request.get("request_id") or uuid.uuid4().hex
                if not isinstance(text, str) or not text.strip():
                    raise EngineError("text is required")
                if not isinstance(params, dict):
                    raise EngineError("params must be an object")
                if not isinstance(request_id, str):
                    raise EngineError("request_id must be a string")
            except EngineError as error:
                return self._error(error.status, str(error))
            except Exception as error:  # noqa: BLE001
                return self._error(400, f"invalid request: {error}")
            cancel = state.register(request_id)
            try:
                audio = self._run(text, params, cancel)
                if not isinstance(audio, Audio):
                    raise TypeError("synthesize() must return Audio")
                body = wav_bytes(audio.samples, audio.sample_rate, audio.channels)
            except Cancelled:
                print("[engine] request cancelled", flush=True)
                return self._error(409, "cancelled", "cancelled")
            except EngineError as error:
                return self._error(error.status, str(error))
            except Exception as error:  # noqa: BLE001
                traceback.print_exc()
                return self._error(500, f"{type(error).__name__}: {error}")
            finally:
                state.release(request_id)
            self._send(200, body, "audio/wav",
                       {"X-TTS-Metadata": json.dumps(audio.metadata, ensure_ascii=True)})

        def _run(self, text: str, params: dict, cancel: threading.Event) -> Audio:
            # Requests wait for the engine here; a cancelled one leaves the
            # queue without ever running.
            while not state.lock.acquire(timeout=0.2):
                if cancel.is_set():
                    raise Cancelled()
            try:
                _current.cancel = cancel
                check_cancelled()
                return state.engine.synthesize(text, params)
            finally:
                _current.cancel = None
                state.lock.release()

    return Handler


def _shutdown(state: _State):
    try:
        state.engine.unload()
    finally:
        os._exit(0)


def _watch_parent(pid: int):
    """Exit when the Studio process that launched us is gone."""
    if os.name == "nt":
        import ctypes

        synchronize = 0x00100000
        handle = ctypes.windll.kernel32.OpenProcess(synchronize, False, pid)
        if not handle:
            return
        ctypes.windll.kernel32.WaitForSingleObject(handle, 0xFFFFFFFF)
        os._exit(0)
    import time

    while True:
        try:
            os.kill(pid, 0)
        except OSError:
            os._exit(0)
        time.sleep(2)


def serve(engine: Engine, port: int | None = None, settings: dict | None = None,
          host: str = "127.0.0.1") -> None:
    """Run the engine until shut down.

    Studio passes the port and startup settings through ``TTS_STUDIO_PORT`` and
    ``TTS_STUDIO_SETTINGS``. When started by hand (external mode), use
    ``--port`` and ``--settings '{...}'`` instead.
    """
    import argparse

    parser = argparse.ArgumentParser()
    parser.add_argument("--host", default=host)
    parser.add_argument("--port", type=int, default=None)
    parser.add_argument("--settings", default=None, help="startup settings as JSON")
    args, _ = parser.parse_known_args()

    port = port or args.port or int(os.environ.get("TTS_STUDIO_PORT") or 0)
    if not port:
        raise SystemExit("no port: pass --port or set TTS_STUDIO_PORT")
    if settings is None:
        settings = json.loads(args.settings or os.environ.get("TTS_STUDIO_SETTINGS") or "{}")

    parent = os.environ.get("TTS_STUDIO_PARENT_PID")
    if parent and parent.isdigit():
        threading.Thread(target=_watch_parent, args=(int(parent),), daemon=True).start()

    state = _State(engine)
    server = ThreadingHTTPServer((args.host, port), _handler(state))
    server.daemon_threads = True
    state.server = server

    def load():
        try:
            engine.load(settings, state.report)
            state.status, state.message = "ready", ""
            print("[engine] ready", flush=True)
        except Exception as error:  # noqa: BLE001
            traceback.print_exc()
            state.status, state.message = "failed", f"{type(error).__name__}: {error}"

    threading.Thread(target=load, daemon=True).start()
    print(f"[engine] listening on http://{args.host}:{port}", flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        engine.unload()
