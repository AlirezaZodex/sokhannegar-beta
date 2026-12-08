"""Reference implementation of the on-device subtitle renderer (the Dart port in app_user/lib/render/ass_builder.dart mirrors this).
Verified here with ffmpeg+libass. Colors: ASS uses &HAABBGGRR."""
import re

EFFECTS = {  # id: dict(anim, color, hi (highlight), stroke, strokeW, shadow, glow, box)
    "classic": dict(anim="none", color="#FFFFFF", stroke="#000000", sw=3, shadow=1),
    "hormozi": dict(anim="hl",   color="#FFFFFF", hi="#FACC15", stroke="#000000", sw=5, shadow=0, pop=True),
    "karaoke": dict(anim="kf",   color="#FFFFFF", hi="#A855F7", stroke="#000000", sw=3, shadow=1),
    "type":    dict(anim="type", color="#FFFFFF", stroke="#000000", sw=3, shadow=1),
    "neonv":   dict(anim="fade", color="#F5D0FE", stroke="#A855F7", sw=2, shadow=0, glow="#A855F7"),
    "neonb":   dict(anim="fade", color="#DBEAFE", stroke="#3B82F6", sw=2, shadow=0, glow="#3B82F6"),
    "gold":    dict(anim="none", color="#FCD34D", stroke="#92400E", sw=3, shadow=2),
    "box":     dict(anim="pop",  color="#111111", box="#FDE047", sw=0, shadow=0),
    "comic":   dict(anim="pop",  color="#FFFFFF", stroke="#000000", sw=6, shadow=5, shadowc="#EC4899"),
    "pop":     dict(anim="pop",  color="#FFFFFF", stroke="#000000", sw=3, shadow=1),
    "slide":   dict(anim="slide",color="#FFFFFF", stroke="#000000", sw=3, shadow=1),
    "fade":    dict(anim="fade", color="#FFFFFF", stroke="#000000", sw=3, shadow=1),
    "zoom":    dict(anim="zoom", color="#FFFFFF", stroke="#000000", sw=4, shadow=0),
    "outline": dict(anim="none", color="#FFFFFF", stroke="#FFFFFF", sw=2, shadow=0, hollow=True),
    "retro":   dict(anim="none", color="#FDE68A", stroke="#9D174D", sw=3, shadow=6, shadowc="#DB2777"),
    "marker":  dict(anim="pop",  color="#111111", box="#FDE047", sw=0, shadow=0),
}


def c(hexcolor, alpha=0):
    h = hexcolor.lstrip("#")
    r, g, b = h[0:2], h[2:4], h[4:6]
    return "&H%02X%s%s%s" % (alpha, b, g, r)


def t(sec):
    cs = int(round(sec * 100))
    return "%d:%02d:%02d.%02d" % (cs // 360000, cs // 6000 % 60, cs // 100 % 60, cs % 100)


_AR = re.compile(r"[\u0600-\u06FF\u0750-\u077F\uFB50-\uFDFF\uFE70-\uFEFF]")
_LAT = re.compile(r"[A-Za-z]")


def is_rtl(text):
    """Majority-of-words by script (same rule as the server). libass defaults to an LTR paragraph, so Persian lines
    must be wrapped in RLE ... PDF (U+202B/U+202C) to get correct right-to-left ordering (verified with ffmpeg)."""
    fa = en = 0
    for w in text.split():
        a, l = len(_AR.findall(w)), len(_LAT.findall(w))
        fa += a > l
        en += l > a
    return fa >= en and fa > 0


def esc(s):
    return s.replace("\\", "\\\\").replace("{", "(").replace("}", ")").replace("\n", "\\N")


def build(segments, W, H, effect="classic", font="DejaVu Sans", size_pct=5.0, color=None, px=50, py=78,
          rot=0, speed=1.0, bold=True):
    """segments: [{start,end,text}], size_pct: font size as % of video height, px/py: position in %, speed: >1 faster animation."""
    e = EFFECTS[effect]
    fs = max(12, round(H * size_pct / 100))
    main = color or e["color"]
    hi = e.get("hi", main)
    bord = round(e.get("sw", 0) * H / 720 * 1.0, 1)
    shad = round(e.get("shadow", 0) * H / 720, 1)
    box = e.get("box")
    style_bs = 3 if box else 1
    outc = c(box) if box else c(e.get("stroke", "#000000"))
    backc = c(box) if box else c(e.get("shadowc", "#000000"), 0 if e.get("shadowc") else 100)
    prim_a = 0xFF if e.get("hollow") else 0
    head = ("[Script Info]\nScriptType: v4.00+\nPlayResX: %d\nPlayResY: %d\nWrapStyle: 0\nScaledBorderAndShadow: yes\n\n"
            "[V4+ Styles]\nFormat: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding\n"
            "Style: Main,%s,%d,%s,%s,%s,%s,%d,0,0,0,100,100,0,0,%d,%s,%s,5,%d,%d,20,1\n\n"
            "[Events]\nFormat: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text\n") % (
        W, H, font, fs, c(hi if e["anim"] in ("kf", "hl") else main, prim_a), c(main), outc, backc, -1 if bold else 0,
        style_bs, (fs * 0.18 if box else bord), (0 if box else shad), int(W * 0.06), int(W * 0.06))
    x, y = W * px / 100, H * py / 100
    lines = []
    sp = max(0.25, speed)
    for s in segments:
        raw = s["text"].strip()
        text = esc(raw)
        rtl = is_rtl(raw)
        dur = max(0.2, s["end"] - s["start"])
        tags = "\\pos(%d,%d)" % (x, y)
        if rot:
            tags += "\\frz%d" % (-rot)
        a = e["anim"]
        body = text
        if a == "fade" or e.get("glow"):
            tags += "\\fad(%d,%d)" % (250 / sp, 150 / sp)
        if a == "pop":
            tags += "\\fscx0\\fscy0\\t(0,%d,\\fscx115\\fscy115)\\t(%d,%d,\\fscx100\\fscy100)" % (180 / sp, 180 / sp, 300 / sp)
        if a == "zoom":
            tags += "\\fscx300\\fscy300\\alpha&HFF&\\t(0,%d,\\fscx100\\fscy100\\alpha&H00&)" % (250 / sp)
        if a == "slide":
            tags = tags.replace("\\pos(%d,%d)" % (x, y), "\\move(%d,%d,%d,%d,0,%d)" % (x, y + H * 0.04, x, y, 250 / sp)) + "\\fad(%d,0)" % (150 / sp)
        if a in ("kf", "hl", "type"):
            words = text.split(" ")
            weights = [max(1, len(w)) for w in words]
            tot = sum(weights)
            budget = dur * 100 * 0.9
            parts = []
            for w, wt in zip(words, weights):
                k = max(1, round(budget * wt / tot / sp if a == "type" else budget * wt / tot))
                parts.append("{\\%s%d}%s" % ("kf" if a == "kf" else "k", k, w))
            body = " ".join(parts)
            if a == "type":
                tags += "\\2a&HFF&"
            if a == "hl" and e.get("pop"):
                tags += "\\fscx60\\fscy60\\t(0,%d,\\fscx105\\fscy105)\\t(%d,%d,\\fscx100\\fscy100)" % (150 / sp, 150 / sp, 260 / sp)
        if rtl:
            body = "\u202b" + body + "\u202c"
        if e.get("glow"):
            lines.append("Dialogue: 0,%s,%s,Main,,0,0,0,,{%s\\blur10\\bord8\\3c%s\\1a&HFF&}%s" % (t(s["start"]), t(s["end"]), tags, c(e["glow"]), body))
        lines.append("Dialogue: 1,%s,%s,Main,,0,0,0,,{%s}%s" % (t(s["start"]), t(s["end"]), tags, body))
    return head + "\n".join(lines) + "\n"
