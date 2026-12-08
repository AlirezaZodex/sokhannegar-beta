# API (خلاصه) — مستندات کامل OpenAPI: `GET /docs`
Auth: `POST /api/auth/register|login|refresh|logout`, `GET/PUT /api/auth/me` (توکن دسترسی ۳۰ دقیقه، refresh با چرخش؛ استفادهٔ مجدد از refresh قدیمی همهٔ نشست‌ها را باطل می‌کند)
Jobs: `POST /api/jobs/transcribe` (multipart: `audio`, `duration_sec`, `language?`) → `GET /api/jobs/{id}` (status: queued|processing|transcribing|ready|failed|cancelled؛ نتیجه شامل segments با `lang`) → `POST /api/jobs/{id}/cancel`, `GET /api/jobs`
Tickets: `POST/GET /api/tickets`, `GET /api/tickets/{id}`, `POST /api/tickets/{id}/reply|close` (category: bug|q|ad|idea|acc|vid)
Public: `GET /api/health`, `GET /api/app/update/check?version_code=`, `GET /api/app/update/latest`, `GET /api/app/update/download/{id}?t=` (لینک امضاشدهٔ ۳۰ دقیقه‌ای), `GET /api/app/ads/active`, `GET /api/app/ads/{id}/image`
Admin (توکن جدا): `POST /api/admin/login` {username,password,code?}; `GET /api/admin/dashboard|users|jobs|tickets|ads|updates|ai|system|audit` و عملیات مربوطه.
نکته: مسیرهای `/api/projects`, `/api/videos/*`, `/api/render` و `/api/download` حذف شدند چون ویدیو روی سرور نیست و رندر روی گوشی انجام می‌شود.
