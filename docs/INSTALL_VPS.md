# نصب سرور روی ویندوز (IP: 5.57.32.75)

پیش‌نیاز: Windows Server 2019/2022 با دسترسی Administrator و اینترنت (برای نصب بسته‌ها و دانلود مدل).

۱) پوشهٔ `server/` را روی VPS کپی کنید، مثلاً `C:\SokhanNegar\server`.

۲) PowerShell را **Run as Administrator** باز کنید:
```powershell
cd C:\SokhanNegar\server
Set-ExecutionPolicy -Scope Process Bypass
.\scripts\install_dependencies.ps1     # Python 3.12، FFmpeg، NSSM و بسته‌های پایتون (اگر PATH تازه شد، ترمینال جدید باز کنید و دوباره اجرا کنید)
.\scripts\setup_environment.ps1        # ساخت .env با JWT_SECRET تصادفی (دسترسی فایل محدود می‌شود)
.\scripts\setup_database.ps1           # ساخت جدول‌ها + اولین مدیر (برای 2FA گزینهٔ y را بزنید و secret را در Google Authenticator ثبت کنید)
.\scripts\download_ai_models.ps1 -Model small   # مدل گفتار (tiny/base/small/medium)
.\scripts\install_services.ps1         # دو سرویس ویندوز: SokhanNegarAPI و SokhanNegarWorker (شروع خودکار + ری‌استارت خودکار) و باز کردن پورت 8000
.\scripts\health_check.ps1             # باید HEALTHY بدهد
```
۳) تست از بیرون: در مرورگر `http://5.57.32.75:8000/api/health` و مستندات `http://5.57.32.75:8000/docs`.

## انتخاب مدل
CPU بدون GPU: `small` با `int8` معمولاً مناسب است؛ `medium` دقیق‌تر ولی کندتر (RAM ≥ 8GB). اگر CUDA سازگار باشد خودکار استفاده می‌شود (`device=auto`). از برنامهٔ مدیر (تنظیمات هوش مصنوعی) قابل تغییر است.

## امنیت (مهم قبل از انتشار عمومی)
- فعلاً ارتباط **HTTP روی IP** است (فقط برای بتا). توکن‌ها در شبکه بدون رمزنگاری می‌روند. قبل از انتشار عمومی یک دامنه بگیرید، پشت Caddy/IIS/nginx با HTTPS بگذارید، `API_BASE` را در برنامه‌ها عوض کنید و بلوک `domain-config` را از `network_security_config.xml` حذف کنید.
- فقط پورت 8000 باز است. SQLite داخل فایل است و پورتی ندارد. اگر PostgreSQL گذاشتید، پورت 5432 را هرگز عمومی نکنید.
- `.env` را به کسی ندهید. پشتیبان: `.\scripts\backup_database.ps1` (می‌توانید در Task Scheduler روزانه بگذارید).

## به‌روزرسانی سرور
فایل‌های جدید را روی قبلی کپی کنید (بدون پاک کردن `.env` و `data\`) و `.\scripts\update_server.ps1` را اجرا کنید.

## لاگ‌ها
`logs\api.log`، `logs\worker.log`، `logs\SokhanNegarAPI.err.log`.
