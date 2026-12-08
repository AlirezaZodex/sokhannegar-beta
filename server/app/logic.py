"""Pure helpers (no framework imports) so they can be unit-tested anywhere."""
import re

_AR = re.compile(r"[\u0600-\u06FF\u0750-\u077F\uFB50-\uFDFF\uFE70-\uFEFF]")
_LAT = re.compile(r"[A-Za-z]")


def detect_lang(text: str) -> str:
    """Per-sentence language label by majority of WORDS by script: 'fa' (Persian/Arabic script) or 'en' (Latin).
    Word-based so a Persian sentence containing one long Latin brand name is still 'fa'."""
    fa = en = 0
    for w in text.split():
        a, l = len(_AR.findall(w)), len(_LAT.findall(w))
        if a > l:
            fa += 1
        elif l > a:
            en += 1
    return "en" if en > fa else "fa"


def parse_version(v: str) -> tuple:
    core = v.split("-")[0].split("+")[0]
    return tuple(int(x) if x.isdigit() else 0 for x in core.split("."))


def update_info(latest: dict | None, client_code: int) -> dict:
    """latest: dict(version_code, min_supported_code, mandatory, ...). Decide what the app must do."""
    if not latest or latest["version_code"] <= client_code:
        return {"update_available": False, "mandatory": False}
    forced = bool(latest.get("mandatory")) or client_code < int(latest.get("min_supported_code", 1))
    return {"update_available": True, "mandatory": forced}


def safe_filename(name: str, default: str = "file") -> str:
    name = re.sub(r"[^A-Za-z0-9._-]", "_", name or "")[:80].strip("._")
    return name or default


def normalize_segments(segs, max_end: float):
    """Clean engine output: drop empties, clamp times, keep order, no overlap."""
    out, last_end = [], 0.0
    for s in segs:
        text = " ".join(str(s["text"]).split())
        if not text:
            continue
        start = max(float(s["start"]), last_end)
        end = min(max(float(s["end"]), start + 0.2), max_end if max_end > 0 else float(s["end"]) + 1)
        if end <= start:
            continue
        out.append({"id": len(out) + 1, "start": round(start, 2), "end": round(end, 2), "text": text, "lang": detect_lang(text)})
        last_end = end
    return out


IMG_MAGIC = {b"\x89PNG\r\n\x1a\n": "png", b"\xff\xd8\xff": "jpg", b"RIFF": "webp"}


def sniff_image(head: bytes):
    for m, ext in IMG_MAGIC.items():
        if head.startswith(m):
            if ext == "webp" and head[8:12] != b"WEBP":
                return None
            return ext
    return None


def looks_like_apk(path: str) -> bool:
    import zipfile
    try:
        with zipfile.ZipFile(path) as z:
            names = set(z.namelist())
            return "AndroidManifest.xml" in names and any(n.startswith("classes") and n.endswith(".dex") for n in names)
    except Exception:
        return False
