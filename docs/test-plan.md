# Rencana Pengujian & Checklist QA — Isyaratify

Dokumen ini menjadi acuan pengujian teknis, real-time CV/ML, keamanan Supabase RLS, deployment, dan uji usability internal sesuai `AGENTS.md` §9 & `Technical-Docs.md` §15.

> **Prinsip Pelaporan Jujur:** Jangan mengisi angka FPS, latency, atau hasil uji pengguna sebelum pengujian benar-benar dijalankan pada perangkat nyata.

---

## 1. Pengujian Otomatis (CI / Lokal)

Perintah verifikasi dari folder `frontend/`:
```bash
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter build web --release --dart-define-from-file=../.env
flutter build apk --release --dart-define-from-file=../.env
```

Cakupan pengujian otomatis yang aktif:
- **Unit test:** `hand_landmark_model_test.dart`, `hand_tracking_contract_test.dart`, `ml_and_domain_test.dart` (normalisasi fitur, mirroring parity Web vs Android, parity Python↔Dart `classifier.json`, `TemporalSmoother`, `DioPlatformHttpClient`, `SyncService`), `commons_sign_service_test.dart`, `team_member_model_test.dart`.
- **Widget test:** `app_navigation_test.dart`, `app_shell_test.dart` (desktop, tablet, mobile `GNav` semua rute), `auth_onboarding_test.dart`, `dashboard_view_test.dart`, `dictionary_view_test.dart`, `practice_view_test.dart`, `profile_about_test.dart`, `quest_leaderboard_test.dart`, `responsive_layout_test.dart`.

---

## 2. Checklist Uji Manual End-to-End (Web & Android)

### 2.1 Autentikasi & Persistensi Sesi
- [ ] Register akun baru berhasil langsung masuk Dashboard (Confirm email = OFF di Supabase).
- [ ] Login dengan email/password salah menampilkan pesan error ramah pengguna.
- [ ] Login dengan *Ingat sesi* aktif tetap login setelah reload halaman Web / restart APK.
- [ ] Logout menghapus sesi lokal dan mengarahkan kembali ke `/login`.
- [ ] Rute privat (`/home`, `/practice`, `/quest`) tidak dapat diakses tanpa login.

### 2.2 Kamus & Video Wikimedia Commons
- [ ] Seluruh 26 huruf A–Z tampil beserta langkah gestur & kesalahan umum.
- [ ] Banner sumber data menampilkan status aktual Supabase REST API & Wikimedia Commons.
- [ ] Video peragaan WebM berputar di Chrome Desktop & HP Android beserta atribusi CC BY-SA 4.0.
- [ ] Filter 1 tangan / 2 tangan / dikuasai & pencarian berfungsi normal.

### 2.3 Real-Time Practice, Mirroring, & Offline (FR-16)
- [ ] Izin kamera Web (`https://isyaratify.kelompok-2.workers.dev`) dan Android bekerja dengan instruksi pemulihan bila ditolak.
- [ ] Deteksi 1 tangan (`C, E, I, J, L, O, R, U, V, Z`) dan 2 tangan (`A, B, D, F, K, M, N, W, X`) berfungsi pada kedua platform.
- [ ] Verifikasi orientasi kiri-kanan (mirroring): hasil huruf asimetris (`C, J, L, R, Z`) konsisten antara Web dan Android.
- [ ] DevTools Network (Web): **0 request** pengiriman frame/gambar saat tracking berjalan.
- [ ] Mode offline (FR-16): matikan koneksi setelah halaman Practice termuat → hand tracking MediaPipe (`./mediapipe/`) & `classifier.json` tetap mendeteksi dan memprediksi huruf.
- [ ] Tombol *Hentikan Kamera* dan navigasi keluar halaman mematikan lampu/akses kamera tanpa leak.
- [ ] Toggle preferensi di `Profil -> AI & Kamera` (mirror preview, overlay titik, banner teks) tersimpan dan berefek langsung pada `PracticeView`.
- [ ] Selebrasi konfeti (`flutter_confetti`) muncul hanya saat target cocok stabil / quest selesai / level-up.

### 2.4 Gamifikasi, Sync, & Isolasi RLS Supabase (Gate M5)
- [ ] Target Practice cocok stabil mencatat 1 attempt (tidak dobel per frame) dan menambah XP, mastery, quest, serta badge secara atomik via RPC `record_practice_attempt`.
- [ ] Berpindah dari `Practice` ke `Quest`, `Progress`, `Leaderboard` langsung memperlihatkan progres terbaru.
- [ ] **Uji RLS 2 Akun:** Login `userA` dan `userB` pada dua sesi terpisah → verifikasi `userB` tidak dapat membaca/mengubah `practice_attempts`, `user_progress`, `user_letter_mastery`, `quest_completions`, atau `user_badges` milik `userA`; verifikasi `leaderboard_view` tidak menampilkan email.

---

## 3. Tabel Pencatatan Performa & Domain Shift (Diisi Saat Uji Perangkat Nyata)

| Perangkat / Browser | Platform | Processed FPS | Median Inference (ms) | Waktu ke Stabil (detik) | Offline FR-16 | Catatan Huruf Rawan Tertukar / Pencahayaan |
|---|---|---:|---:|---:|---|---|
| *(isi setelah uji Chrome Desktop)* | Web | *belum diuji* | *belum diuji* | *belum diuji* | *belum diuji* | — |
| *(isi setelah uji HP Android #1)* | Android | *belum diuji* | *belum diuji* | *belum diuji* | *belum diuji* | — |
| *(isi setelah uji HP Android #2)* | Android | *belum diuji* | *belum diuji* | *belum diuji* | *belum diuji* | — |

---

## 4. Template Uji Usability Internal (Sampel Terbatas Teman Sekelas)

Skenario tugas (5–10 menit per peserta):
1. Daftar akun baru & buka Dashboard.
2. Cari huruf `A` (2 tangan) dan `C` (1 tangan) di Kamus lalu putar video peragaannya.
3. Buka `Latihan`, pilih target `C`, peragakan hingga terdeteksi stabil dan mendapat XP.
4. Periksa progres terbaru di halaman `Misi` (`Quest`) dan `Peringkat` (`Leaderboard`).
5. Catat waktu penyelesaian, kendala framing kamera/UI, dan skor umpan balik (jelaskan sebagai evaluasi awal sampel terbatas).
