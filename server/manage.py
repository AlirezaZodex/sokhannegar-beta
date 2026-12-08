"""Admin CLI.  python manage.py initdb | create-admin <username> [--totp] | list-admins"""
import getpass, sys
from app.db import Base, engine, SessionLocal
from app.models import AdminUser
from app.security import hash_password, new_totp_secret


def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    Base.metadata.create_all(engine)
    if cmd == "initdb":
        print("Database ready.")
    elif cmd == "create-admin" and len(sys.argv) > 2:
        name = sys.argv[2]
        pw = getpass.getpass("Password (min 10 chars): ")
        if len(pw) < 10 or pw != getpass.getpass("Repeat: "):
            sys.exit("Password too short or mismatch.")
        with SessionLocal() as db:
            a = db.query(AdminUser).filter(AdminUser.username == name).first() or AdminUser(username=name, password_hash="")
            a.password_hash = hash_password(pw)
            if "--totp" in sys.argv:
                a.totp_secret = new_totp_secret()
                print("TOTP secret (add to Google Authenticator / any TOTP app):", a.totp_secret)
            db.add(a)
            db.commit()
        print("Admin saved:", name)
    elif cmd == "list-admins":
        with SessionLocal() as db:
            for a in db.query(AdminUser).all():
                print(a.username, "2FA" if a.totp_secret else "no-2FA")
    else:
        print(__doc__)


if __name__ == "__main__":
    main()
