"""Creates the Android scaffolding for both apps and applies our manifest, icons and settings.
Needs: Flutter SDK (flutter doctor OK), Android SDK, internet.     python tools/bootstrap_flutter.py
Safe to re-run."""
import os, re, shutil, subprocess, sys, tempfile
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WIN = os.name == "nt"


def run(cmd, cwd):
    print(">", " ".join(cmd))
    r = subprocess.run(cmd, cwd=cwd, shell=WIN)
    if r.returncode:
        sys.exit("Command failed: " + " ".join(cmd))


def patch_gradle(android):
    for rel in ("app/build.gradle.kts", "app/build.gradle"):
        p = os.path.join(android, rel)
        if os.path.exists(p):
            s = open(p, encoding="utf-8").read()
            s = re.sub(r"minSdk\s*=\s*flutter\.minSdkVersion", "minSdk = 24", s)
            s = re.sub(r"minSdkVersion\s+flutter\.minSdkVersion", "minSdkVersion 24", s)
            open(p, "w", encoding="utf-8").write(s)
            print("patched minSdk=24 in", rel)


for app, pid in (("app_user", "user"), ("app_admin", "admin")):
    d = os.path.join(ROOT, app)
    if not os.path.exists(os.path.join(d, "android")):
        tmp = tempfile.mkdtemp()
        run(["flutter", "create", "--org", "com.sokhannegar", "--project-name", pid, "--platforms", "android", os.path.join(tmp, pid)], ROOT)
        shutil.copytree(os.path.join(tmp, pid, "android"), os.path.join(d, "android"))
    ov = os.path.join(d, "android_overlay")
    main = os.path.join(d, "android", "app", "src", "main")
    shutil.copy(os.path.join(ov, "AndroidManifest.xml"), os.path.join(main, "AndroidManifest.xml"))
    shutil.copytree(os.path.join(ov, "res"), os.path.join(main, "res"), dirs_exist_ok=True)
    patch_gradle(os.path.join(d, "android"))
    run(["flutter", "pub", "get"], d)
print("\nDone. Next:  python tools/fetch_fonts.py   then   cd app_user && flutter build apk --debug")
