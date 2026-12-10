# Isyaratify

Aplikasi pembelajaran **alfabet BISINDO** (huruf A–Z, gestur statis) berbasis kamera, hand tracking MediaPipe, dan klasifikasi Machine Learning *on-device*. Target platform: **Flutter Web** dan **Android APK**.

- **Web Live (Cloudflare Workers Static Assets):** https://isyaratify.kelompok-2.workers.dev
- **Repository:** https://github.com/yzffm/isyaratify

> **Cakupan MVP:** Latihan dan pengenalan alfabet statis BISINDO A–Z. Isyaratify bukan alat komunikasi atau penerjemah bahasa isyarat real-time dan tidak mengenali kalimat, tata bahasa, atau gerakan dinamis.

---

## Struktur Repository

| Folder | Isi |
|---|---|
| `frontend/` | Aplikasi Flutter satu codebase (Web + Android, MVC + Provider, `go_router`, `dio`, 14 package Flutter Gems) |
| `ml/` | Notebook riset, laporan audit dataset & evaluasi model, skrip modular Python (`ml/src/`), & arsip demo opsional (`ml/huggingface/`) |
| `supabase/` | Migrasi database PostgreSQL, kebijakan RLS, fungsi RPC atomik `record_practice_attempt`, & `seed.sql` |
| `scripts/` | Skrip build otomatis (`cloudflare-build.sh`) untuk Cloudflare Workers Builds |
| `docs/` | Kontrak API (`api-contract.md`), Model Card (`ml-model-card.md`), Rencana Uji (`test-plan.md`), dan ADR (`docs/decisions/`) |
| `.github/workflows/` | Pipeline CI GitHub Actions (`flutter-ci.yml`) |

---

## Menjalankan Frontend secara Lokal

Proyek dan CI menggunakan **Flutter 3.38.6 (Dart 3.10.7)**. Salin `.env.example` menjadi `.env` di root repository (jangan pernah di-commit) dan isi `SUPABASE_URL` serta `SUPABASE_PUBLISHABLE_KEY`.

```bash
cd frontend
flutter pub get
flutter run -d chrome --dart-define-from-file=../.env
```

Sebelum melakukan `git push` atau membuka Pull Request, jalankan pemeriksaan wajib berikut dari folder `frontend/`:

```bash
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

### Build Produksi (Web & Debug-Signed APK)

```bash
cd frontend
flutter build web --release --dart-define-from-file=../.env
flutter build apk --release --dart-define-from-file=../.env
```

Hitung checksum SHA-256 APK sebelum diunggah ke **GitHub Releases** (PowerShell):

```powershell
Get-FileHash frontend\build\app\outputs\flutter-apk\app-release.apk -Algorithm SHA256
```

---

## Deployment

### 1. Flutter Web — Cloudflare Workers Static Assets (Aktif)
Repository terhubung langsung dengan **Cloudflare Workers Builds** (`Workers Builds: isyaratify`) pada branch `main` menggunakan `scripts/cloudflare-build.sh`, `wrangler.jsonc` (`not_found_handling: "single-page-application"`), dan `frontend/web/_headers` (`Permissions-Policy: camera=(self)`):

- **URL Publik:** https://isyaratify.kelompok-2.workers.dev
- **Build command:** `bash scripts/cloudflare-build.sh`
- **Deploy command:** `npx wrangler deploy`
- **Environment variables (Cloudflare):** `SUPABASE_URL` dan `SUPABASE_PUBLISHABLE_KEY`

### 2. Supabase Cloud
- Jalankan `supabase/migrations/20261110000001_initial_schema.sql` dan `supabase/seed/seed.sql` pada SQL Editor Supabase.
- Pada **Authentication → Providers → Email**, matikan opsi **Confirm email** bila menginginkan pendaftaran langsung aktif.
- Pada **Authentication → URL Configuration**, atur **Site URL** ke `https://isyaratify.kelompok-2.workers.dev`.
- Catatan Free Plan: proyek Supabase dapat *auto-pause* setelah 7 hari tanpa aktivitas API; pastikan proyek aktif menjelang demonstrasi.

### 3. Artefak Model On-Device (+ Arsip Opsional Hugging Face Hub)
Aplikasi Web dan Android menjalankan model MLP (`frontend/assets/ml/classifier.json`) dan task MediaPipe secara penuh *on-device* tanpa ketergantungan jaringan ke Hugging Face. Paket arsip opsional untuk Hugging Face Hub dan demo Gradio ringan tersedia di `ml/huggingface/`:

```bash
pip install huggingface_hub
huggingface-cli login
python ml/huggingface/upload_to_hf.py --repo-id <username>/isyaratify-bisindo-mlp
```

---

## Package Flutter Gems yang Digunakan

`provider`, `go_router`, `dio`, `intl`, `flutter_animate`, `fl_chart`, `skeletonizer`, `smooth_page_indicator`, `showcaseview`, `google_nav_bar`, `video_player`, `flutter_confetti`, `shared_preferences`, `url_launcher`.

---

## Status Milestone

- **UI/UX & Navigasi (`go_router` + Material 3):** Seluruh rute utama (`/splash`, `/onboarding`, `/login`, `/register`, `/home`, `/dictionary`, `/practice`, `/quest`, `/leaderboard`, `/progress`, `/profile`, `/about`) aktif, responsif, tanpa placeholder sisa milestone awal.
- **Computer Vision & On-Device ML:** Adapter Web (`hand_tracking_web.js` dengan aset lokal `./mediapipe/` untuk dukungan offline FR-16 & fallback GPU→CPU) dan Android (`CameraX` + MediaPipe `0.10.14` di `MainActivity.kt`) terhubung ke model MLP 126-fitur (`1.0.0-mlp-unimal`, parity Python↔Dart `< 2e-5`, normalisasi mirroring Web↔Android) di `frontend/assets/ml/classifier.json`.
- **Backend & Gamifikasi:** Terintegrasi dengan Supabase Auth (persistensi sesi + auto-refresh JWT), PostgreSQL RLS, RPC `record_practice_attempt`, antrean offline `SyncService`, serta API publik Wikimedia Commons untuk video peragaan BISINDO di Kamus.
