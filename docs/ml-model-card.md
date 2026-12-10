# Model Card — Isyaratify BISINDO Static Alphabet MLP (`1.0.0-mlp-unimal`)

Dokumen ini mencatat spesifikasi, data pelatihan, hasil evaluasi aktual, dan keterbatasan model Machine Learning *on-device* yang digunakan pada aplikasi **Isyaratify** sesuai standar `AGENTS.md` §6 dan `Technical-Docs.md` §7.7.

---

## 1. Identitas Model

| Atribut | Nilai |
|---|---|
| **Nama & Versi Model** | `bisindo_mlp_landmark` (`1.0.0-mlp-unimal`) |
| **Arsitektur Keras Final (NB03)** | Multilayer Perceptron (MLP) — `126 -> Dense(256, ReLU) + BN + Dropout(0.30) -> Dense(128, ReLU) + BN + Dropout(0.25) -> Dense(64, ReLU) + BN + Dropout(0.20) -> Dense(26, Softmax)` |
| **Tugas** | Klasifikasi 26 alfabet statis BISINDO (`A`–`Z`) berbasis koordinat 21 landmark tangan MediaPipe (maksimum 2 tangan) |
| **Artefak Training** | `ml/artifacts/bisindo_mlp_landmark.keras` (`950.6 KB`), `ml/artifacts/bisindo_mlp_landmark_quant.tflite` (`84.2 KB`), `ml/artifacts/labels.txt`, `ml/artifacts/labels_and_rules.json` |
| **Artefak Runtime Flutter** | `frontend/assets/ml/classifier.json` (`693.8 KB`, *BatchNormalization* dilipat eksak ke lapisan `Dense`), `frontend/assets/ml/model_metadata.json` |
| **Checksum SHA-256 (`classifier.json`)** | `4e1705c43afeaa7989f90573b4c7e8a202cec0f8b5692814a465b44ca298c162` |
| **Lokasi Inferensi** | 100% On-Device (Flutter Web & Android APK) — tidak ada frame kamera yang dikirim ke server |

---

## 2. Dataset & Preprocessing

1. **Audit 3 Kandidat Dataset (`ml/notebooks/01_dataset_audit_comparison.ipynb`):**
   - **Kandidat 1 (UMN / Kaggle `achmadnoer/alfabet-bisindo`):** 312 gambar → 281 berhasil (gagal 9.94%, 1 kelas gagal >50%: `Z`).
   - **Kandidat 2 (Unimal / Kaggle `agungmrf/indonesian-sign-language-bisindo`):** 11.470 gambar → 9.070 berhasil (gagal 20.92%, 0 kelas gagal >50%).
   - **Kandidat 3 (Mendeley `4xnkvr88tk/1`):** 8.040 gambar → 5.763 berhasil (gagal 28.32%, 1 kelas gagal >50%: `V`).
2. **Dataset Pelatihan Model Final (`ml/notebooks/03_bisindo_mlp_landmark_final.ipynb`):**
   - Menggabungkan dataset Unimal dan UMN: total **`11.782` gambar mentah** → **`9.351` sampel** berhasil diekstrak landmark MediaPipe.
   - Setelah pembersihan aturan 1 tangan vs 2 tangan (menghapus sampel oklusi 1-tangan pada kelas 2-tangan), data dibagi secara stratified 80% train / 20% test (**`1.478` sampel uji**).
3. **Skema Fitur (126 float) & Konsistensi Web ↔ Android:**
   - Deteksi maksimum 2 tangan menggunakan MediaPipe Hand Landmarker (`21` titik $\times (x, y, z)$ per tangan).
   - Pada runtime Flutter (`FeatureService.extractMlpFeatures126`), apabila `frame.isMirrored == true` (mis. kamera depan Android), sumbu-X dikonversi (`1.0 - x`) sebelum pengurutan tangan sehingga orientasi fitur Web dan Android 100% identik.
   - Tangan diurutkan dari kiri ke kanan berdasarkan koordinat `wrist.x`, lalu setiap tangan ditranslasi ke titik wrist (`coords - wrist`) dan dibagi jarak Euclidean maksimum dari wrist ($\epsilon = 10^{-6}$).
   - **Aturan 1 vs 2 Tangan (`labels_and_rules.json`):**
     - **Huruf 1 Tangan (10 kelas):** `C, E, I, J, L, O, R, U, V, Z` (slot tangan kedua indeks `63..125` bernilai `0.0`).
     - **Huruf 2 Tangan (16 kelas):** `A, B, D, F, G, H, K, M, N, P, Q, S, T, W, X, Y`.

---

## 3. Hasil Evaluasi

### 3.1 Perbandingan Baseline (`02_feature_extraction_unimal_.ipynb`, Unimal 9.070 sampel, 1.814 test)
| Model Baseline (scikit-learn) | Test Accuracy | Macro F1-Score | Catatan |
|---|---:|---:|---|
| Random Forest (`n_estimators=200`) | `94.54%` | `94.49%` | Baseline non-linear |
| MLP Neural Net (`hidden=(256, 128)`) | `95.76%` | `95.72%` | Detail per huruf di `ml/reports/baseline_classification_report.csv` |
| SVM | *Belum dievaluasi* | *Belum dievaluasi* | Dicatat sebagai keterbatasan eksperimen baseline |

### 3.2 Model Keras MLP Final yang Diekspor ke Flutter (`03_bisindo_mlp_landmark_final.ipynb`, 1.478 test)
- **Test Accuracy:** `98.78%` (`0.9878`)
- **Test Loss:** `0.0594`
- **Macro Precision:** `98.22%`
- **Macro Recall:** `98.12%`
- **Macro F1-Score:** `98.15%` (`0.9815`)
- **Kelas dengan F1 terendah pada test split:** `F` (`91.89%`, support 18), `P` (`92.31%`, support 33), `N` (`94.74%`, support 19), `Y` (`94.74%`, support 10).
- **Parity Python vs Dart (`ml/src/export_dart_model.py` & `ml_and_domain_test.dart`):**
  - Selisih probabilitas absolut maksimum: `0.0000154` ($< 2 \times 10^{-5}$)
  - Kesepakatan prediksi kelas Top-1: `100.00%`
- **Parameter Stabilitas Real-Time:**
  - `confidence_threshold`: `0.55`
  - `smoothing_window`: `7` frame (`minMajorityCount: 4`)

Visualisasi kurva pelatihan dan matriks konfusi tersedia di `ml/reports/grafik_training_mlp.png` dan `ml/reports/confusion_matrix_mlp.png`.

---

## 4. Keterbatasan & Catatan Metodologi (Transparansi Akademik)

1. **Cakupan produk:** Model ini hanya mengenali **gestur alfabet statis BISINDO A–Z**, bukan penerjemah kalimat, percakapan, tata bahasa, ekspresi wajah, atau gerakan dinamis.
2. **Pemisahan Validasi/Test:** Pada skrip/notebook pelatihan final (`03_bisindo_mlp_landmark_final.ipynb` & `ml/src/train.py`), `X_test` digunakan langsung sebagai `validation_data` untuk `EarlyStopping` dan `ModelCheckpoint`. Selain itu, dataset publik tidak menyertakan metadata ID signer untuk *group split*. Karenanya, akurasi `98.78%` pada test set statis **tidak boleh diklaim langsung sebagai performa pengguna di kamera nyata** (*domain shift*).
3. **Distribusi support beberapa huruf 2 tangan:** Setelah pembersihan sampel oklusi, beberapa kelas 2 tangan memiliki sampel uji terbatas (`Y`: 10, `F`: 18, `N`: 19, `B`: 22) sehingga perlu dipantau khusus saat pengujian kamera nyata.
4. **Normalisasi independen per tangan:** Setiap tangan dinormalisasi terhadap wrist masing-masing, sehingga jarak absolut antartangan tidak dimasukkan sebagai fitur eksplisit; pembedaan bergantung pada bentuk jari dan filter aturan 1 vs 2 tangan.
5. **Interpretasi skor:** Nilai keluaran softmax adalah indikator keyakinan relatif untuk bantuan belajar, bukan probabilitas kebenaran yang terkalibrasi secara statistik.
