"""Speech engines. Audio is read from a temp file; the caller deletes it afterwards."""
import threading
from .config import MODELS_DIR
from .logic import normalize_segments


class FakeEngine:
    """Deterministic engine for tests only (ENGINE=fake)."""
    def transcribe(self, path, duration, settings, language=None, progress=lambda p: None, cancelled=lambda: False):
        segs, t, i = [], 0.0, 0
        texts = ["سلام این یک آزمایش است", "This is a test sentence", "خوش آمدید", "Thanks for watching"]
        while t < duration and i < 40:
            if cancelled():
                return None
            segs.append({"start": t, "end": min(t + 2.5, duration), "text": texts[i % 4]})
            t += 3.0
            i += 1
            progress(int(min(t / max(duration, 1), 1) * 100))
        return normalize_segments(segs, duration)


class WhisperEngine:
    def __init__(self):
        self._model = None
        self._key = None
        self._lock = threading.Lock()

    def _load(self, settings):
        from faster_whisper import WhisperModel
        device = settings.get("device", "auto")
        if device == "auto":
            try:
                import ctranslate2
                device = "cuda" if ctranslate2.get_cuda_device_count() > 0 else "cpu"
            except Exception:
                device = "cpu"
        compute = "float16" if device == "cuda" else "int8"
        key = (settings["model_size"], device, compute, int(settings.get("worker_concurrency", 1)))
        with self._lock:
            if self._key != key:
                self._model = WhisperModel(
                    key[0], device=device, compute_type=compute,
                    download_root=str(MODELS_DIR), num_workers=key[3],
                )
                self._key = key
        return self._model

    def transcribe(self, path, duration, settings, language=None, progress=lambda p: None, cancelled=lambda: False):
        model = self._load(settings)
        kwargs = dict(vad_filter=True, beam_size=5, condition_on_previous_text=False)
        if settings.get("multilingual", True) and not language:
            kwargs["multilingual"] = True  # detect language for every segment (Persian + English mixed videos)
        elif language:
            kwargs["language"] = language
        segments, _info = model.transcribe(path, **kwargs)
        out = []
        for s in segments:
            if cancelled():
                return None
            out.append({"start": s.start, "end": s.end, "text": s.text})
            if duration > 0:
                progress(int(min(s.end / duration, 1) * 100))
        return normalize_segments(out, duration)


def make_engine(name: str):
    return FakeEngine() if name == "fake" else WhisperEngine()
