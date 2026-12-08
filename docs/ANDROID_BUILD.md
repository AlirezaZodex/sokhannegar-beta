# ساخت APK

پیش‌نیاز: Flutter SDK (آخرین stable)، Android SDK، JDK 17، اینترنت. `flutter doctor` باید سالم باشد.

```bash
cd SokhanNegar
python tools/fetch_fonts.py          # دانلود فونت‌ها (یک بار)
python tools/bootstrap_flutter.py    # ساخت پوشهٔ android، اعمال Manifest/آیکون/minSdk=24 و flutter pub get
cd app_user  && flutter build apk --debug      # خروجی: build/app/outputs/flutter-apk/app-debug.apk
cd ../app_admin && flutter build apk --debug
```
آدرس سرور پیش‌فرض `http://5.57.32.75:8000` است. تغییر: `--dart-define=API_BASE=https://api.example.com`.

## نکته‌های وابستگی
- `pubspec.yaml`ها عمداً `any` دارند تا با آخرین نسخهٔ سازگار حل شوند. بعد از اولین ساخت موفق، نسخه‌ها را از `pubspec.lock` پین کنید.
- پکیج FFmpeg: `ffmpeg_kit_flutter_new` (جایگزین ffmpeg_kit رسمی که بایگانی شد). **باید نسخه‌ای باشد که libx264 و libass دارد** (variant «full-gpl»). اگر نام/API پکیج در زمان ساخت فرق کرد، فقط فایل `app_user/lib/core/media.dart` تغییر می‌کند.
- Release: کلید امضا بسازید (`keytool`) و `android/key.properties` را طبق مستندات Flutter تنظیم کنید؛ برای به‌روزرسانی درون‌برنامه‌ای **همیشه با همان کلید** امضا کنید.

## به‌روزرسانی درون‌برنامه‌ای
۱) APK جدید را با `versionCode` بزرگ‌تر بسازید (`pubspec.yaml`: `version: 1.0.1-beta+2` و ثابت‌های `lib/core/config.dart`).
۲) در برنامهٔ مدیر ← بیشتر ← به‌روزرسانی برنامه ← APK را آپلود و منتشر کنید.
۳) برنامهٔ کاربر هنگام باز شدن نسخه را می‌سنجد، یادداشت را نشان می‌دهد، APK را دانلود، SHA-256 را با سرور تطبیق می‌دهد و صفحهٔ نصب اندروید را باز می‌کند (کاربر باید تأیید کند؛ نصب بی‌صدا وجود ندارد). اندروید خودش امضای متفاوت را رد می‌کند.
۴) اگر از Google Play منتشر می‌کنید به‌جای این روش از In-App Updates رسمی گوگل استفاده کنید (این مسیر پیاده‌سازی نشده).
