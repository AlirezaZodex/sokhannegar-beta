# SQLite online backup into data\backups (keeps the 14 newest). For PostgreSQL use pg_dump instead.
. "$PSScriptRoot\_common.ps1"
Push-Location $Root
& $Python -c "import sqlite3,glob,os,datetime; from app.config import DATABASE_URL, BACKUP_DIR; assert DATABASE_URL.startswith('sqlite'), 'Use pg_dump for PostgreSQL'; src=sqlite3.connect(DATABASE_URL.replace('sqlite:///','')); dst=BACKUP_DIR/('sokhannegar_'+datetime.datetime.now().strftime('%Y%m%d_%H%M%S')+'.db'); d=sqlite3.connect(dst); src.backup(d); d.close(); src.close(); [os.remove(f) for f in sorted(glob.glob(str(BACKUP_DIR/'*.db')),key=os.path.getmtime,reverse=True)[14:]]; print('backup:',dst)"
Pop-Location
