"""Downloads the bundled fonts into app_user/assets/fonts and app_admin/assets/fonts.
Run once on a machine with internet:  python tools/fetch_fonts.py
All fonts are SIL OFL (free to bundle). If a URL has moved the script says which one failed - download it by hand."""
import os, sys, urllib.request
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
G = "https://raw.githubusercontent.com/google/fonts/main/ofl/"
V = "https://raw.githubusercontent.com/rastikerdar/vazirmatn/master/fonts/ttf/"
FONTS = {
    "Vazirmatn-Regular.ttf": V + "Vazirmatn-Regular.ttf", "Vazirmatn-Bold.ttf": V + "Vazirmatn-Bold.ttf", "Vazirmatn-ExtraBold.ttf": V + "Vazirmatn-ExtraBold.ttf",
    "Lalezar-Regular.ttf": G + "lalezar/Lalezar-Regular.ttf", "Poppins-Regular.ttf": G + "poppins/Poppins-Regular.ttf", "Poppins-Bold.ttf": G + "poppins/Poppins-Bold.ttf",
    "BebasNeue-Regular.ttf": G + "bebasneue/BebasNeue-Regular.ttf", "Anton-Regular.ttf": G + "anton/Anton-Regular.ttf",
    "Bangers-Regular.ttf": G + "bangers/Bangers-Regular.ttf", "Pacifico-Regular.ttf": G + "pacifico/Pacifico-Regular.ttf",
}
ADMIN_ONLY = ("Vazirmatn-Regular.ttf", "Vazirmatn-Bold.ttf", "Vazirmatn-ExtraBold.ttf")
bad = []
for name, url in FONTS.items():
    dests = [os.path.join(ROOT, "app_user", "assets", "fonts")] + ([os.path.join(ROOT, "app_admin", "assets", "fonts")] if name in ADMIN_ONLY else [])
    try:
        data = urllib.request.urlopen(url, timeout=60).read()
        if len(data) < 10000 or data[:4] not in (b"\x00\x01\x00\x00", b"OTTO", b"true"):
            raise ValueError("not a font file")
        for d in dests:
            os.makedirs(d, exist_ok=True)
            open(os.path.join(d, name), "wb").write(data)
        print("ok  ", name)
    except Exception as e:
        bad.append(name)
        print("FAIL", name, url, e)
sys.exit(1 if bad else 0)
