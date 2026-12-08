# عیب‌یابی
- **برنامه به سرور وصل نمی‌شود:** `health_check.ps1`؛ فایروال پورت 8000؛ از مرورگر گوشی `http://5.57.32.75:8000/api/health` را باز کنید؛ اندروید HTTP را فقط برای این IP مجاز می‌کند (`network_security_config.xml`).
- **زیرنویس بیرون نمی‌آید / failed:** `logs\worker.log`؛ مدل دانلود شده؟ (`models\`)؛ `ffprobe` در PATH سرویس‌ها است؟ (بعد از نصب FFmpeg سرویس را ری‌استارت کنید).
- **سرور «No audio track»:** ویدیو صدا ندارد.
- **خروجی ناموفق (ffmpeg):** پکیج FFmpeg گوشی باید libx264 و libass داشته باشد؛ فونت‌ها با `fetch_fonts.py` در assets باشند.
- **حروف فارسی در خروجی جدا/برعکس:** باید libass با HarfBuzz/FriBidi ساخته شده باشد (در variant کامل هست). برنامه خودش متن فارسی را با نشانهٔ RLE می‌پیچد.
- **نصب APK کار نمی‌کند:** «نصب از منابع ناشناس» را برای برنامه روشن کنید؛ کلید امضا باید با نسخهٔ نصب‌شده یکی باشد؛ versionCode باید بزرگ‌تر باشد.
- **Worker آفلاین:** `Get-Service SokhanNegarWorker`؛ `logs\SokhanNegarWorker.err.log`.
