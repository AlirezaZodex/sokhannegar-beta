"""Pure-logic tests: run anywhere with `python -m unittest discover -s tests -p "test_logic.py"`"""
import os, sys, time, unittest, tempfile, zipfile
sys.path.insert(0, os.path.dirname(os.path.dirname(__file__)))
os.environ.setdefault("DATA_DIR", tempfile.mkdtemp())
from app import security as sec, logic as lg


class T(unittest.TestCase):
    def test_password(self):
        h = sec.hash_password("pässword-123")
        self.assertTrue(sec.verify_password("pässword-123", h))
        self.assertFalse(sec.verify_password("wrong", h))
        self.assertNotEqual(h, sec.hash_password("pässword-123"))  # random salt
        self.assertFalse(sec.verify_password("x", "garbage"))

    def test_jwt(self):
        t = sec.make_token("5", "user")
        self.assertEqual(sec.decode_token(t)["sub"], "5")
        self.assertIsNone(sec.decode_token(t, "apk"))          # wrong type
        self.assertIsNone(sec.decode_token(t + "x"))           # tampered
        self.assertIsNone(sec.decode_token(sec.make_token("5", minutes=-1)))  # expired

    def test_totp_rfc6238(self):
        import base64
        secret = base64.b32encode(b"12345678901234567890").decode()
        self.assertEqual(sec.totp_now(secret, 59), "287082")          # RFC 6238 test vector (last 6 digits of 94287082)
        self.assertTrue(sec.verify_totp(secret, "287082", 59))
        self.assertFalse(sec.verify_totp(secret, "000000", 59))

    def test_limiter(self):
        l = sec.RateLimiter()
        self.assertTrue(all(l.allow("k", 3, 60) for _ in range(3)))
        self.assertFalse(l.allow("k", 3, 60))

    def test_lang(self):
        self.assertEqual(lg.detect_lang("سلام دنیا"), "fa")
        self.assertEqual(lg.detect_lang("Hello world"), "en")
        self.assertEqual(lg.detect_lang("به SokhanNegar خوش آمدید"), "fa")

    def test_segments(self):
        out = lg.normalize_segments([{"start": 0, "end": 2, "text": " سلام  "}, {"start": 1.5, "end": 3, "text": "Hello"},
                                     {"start": 4, "end": 4, "text": ""}, {"start": 5, "end": 99, "text": "Bye"}], 8)
        self.assertEqual([s["lang"] for s in out], ["fa", "en", "en"])
        self.assertTrue(all(out[i]["start"] >= out[i - 1]["end"] for i in range(1, len(out))))
        self.assertLessEqual(out[-1]["end"], 8)

    def test_update_flow(self):
        latest = {"version_code": 3, "min_supported_code": 2, "mandatory": False}
        self.assertFalse(lg.update_info(latest, 3)["update_available"])
        self.assertEqual(lg.update_info(latest, 2), {"update_available": True, "mandatory": False})
        self.assertTrue(lg.update_info(latest, 1)["mandatory"])      # below minimum => forced
        self.assertTrue(lg.update_info({**latest, "mandatory": True}, 2)["mandatory"])
        self.assertEqual(lg.parse_version("1.0.0-beta"), (1, 0, 0))

    def test_files(self):
        self.assertEqual(lg.safe_filename("../../etc/pass wd.apk"), "etc_pass_wd.apk")
        self.assertEqual(lg.sniff_image(b"\x89PNG\r\n\x1a\n...."), "png")
        self.assertIsNone(lg.sniff_image(b"MZ\x90\x00 exe"))
        d = tempfile.mkdtemp()
        good, bad = os.path.join(d, "g.apk"), os.path.join(d, "b.apk")
        with zipfile.ZipFile(good, "w") as z:
            z.writestr("AndroidManifest.xml", "x"); z.writestr("classes.dex", "x")
        with zipfile.ZipFile(bad, "w") as z:
            z.writestr("readme.txt", "x")
        self.assertTrue(lg.looks_like_apk(good))
        self.assertFalse(lg.looks_like_apk(bad))
        self.assertFalse(lg.looks_like_apk(__file__))


if __name__ == "__main__":
    unittest.main()
