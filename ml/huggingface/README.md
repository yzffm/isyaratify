---
language:
  - id
license: mit
library_name: keras
tags:
  - sign-language
  - bisindo
  - mediapipe
  - hand-landmarks
  - mlp
  - on-device
  - flutter
metrics:
  - accuracy
  - f1
---

# Isyaratify — BISINDO Static Alphabet MLP (`1.0.0-mlp-unimal`)

Model klasifikasi **26 alfabet statis BISINDO (A–Z)** berbasis **126 fitur koordinat landmark tangan MediaPipe** (maksimum 2 tangan $\times$ 21 titik $\times$ $(x, y, z)$) yang dirancang untuk berjalan **100% *on-device*** pada Flutter Web dan Android APK tanpa mengunggah frame kamera ke server.

- **Aplikasi Web Live:** https://isyaratify.kelompok-2.workers.dev
- **Repository Kode:** https://github.com/yzffm/isyaratify

> **Batasan Cakupan:** Model ini hanya mengenali gestur alfabet statis BISINDO A–Z, bukan penerjemah kalimat/percakapan BISINDO, tata bahasa, ekspresi wajah, atau gerakan dinamis.

## Artefak di Repository Ini

| Berkas | Deskripsi |
|---|---|
| `bisindo_mlp_landmark.keras` | Model Keras utama (`126 -> 256 -> 128 -> 64 -> 26`, ReLU + BatchNorm + Dropout + Softmax) |
| `bisindo_mlp_landmark_quant.tflite` | Versi TensorFlow Lite terkuantisasi dinamis (`~84 KB`) |
| `classifier.json` | Bobot MLP dengan lapisan `BatchNormalization` terlipat (*fused*) untuk inferensi pure Dart di Flutter Web & Android |
| `model_metadata.json` | Metadata versi, urutan kelas `A`–`Z`, threshold (`0.55`), smoothing window (`7`), aturan 1 vs 2 tangan, & SHA-256 checksum |
| `labels.txt` / `labels_and_rules.json` | Daftar label dan aturan kanonik 1 tangan (`C,E,I,J,L,O,R,U,V,Z`) vs 2 tangan (`A,B,D,F,G,H,K,M,N,P,Q,S,T,W,X,Y`) |
| `confusion_matrix_mlp.png`, `grafik_training_mlp.png` | Visualisasi evaluasi & kurva pelatihan |

## Ringkasan Evaluasi

- **Baseline Unimal (`02_feature_extraction_unimal_.ipynb`, 1.814 test):** Random Forest `94.54%` Acc (`94.49%` Macro F1) vs scikit-learn MLP `95.76%` Acc (`95.72%` Macro F1).
- **Model Keras Final (`03_bisindo_mlp_landmark_final.ipynb`, Unimal + UMN pasca-filter 1/2 tangan, 1.478 test):** Test Accuracy `98.78%`, Macro F1 `98.15%`, Test Loss `0.0594`.
- **Parity Python ↔ Dart (`export_dart_model.py`):** Selisih probabilitas maksimum `< 2e-5`, kesepakatan Top-1 `100%`.

## Catatan Keterbatasan

1. Pada notebook pelatihan final, `X_test` turut digunakan sebagai `validation_data` pada `EarlyStopping`/`ModelCheckpoint` dan dataset publik tidak memiliki metadata ID signer; performa pada kamera nyata dipengaruhi pencahayaan, latar, dan oklusi (*domain shift*).
2. Beberapa kelas 2 tangan memiliki jumlah sampel uji terbatas pasca-filter (`Y=10`, `F=18`, `N=19`, `B=22`).
3. Skor softmax tidak terkalibrasi secara probabilistik dan digunakan hanya sebagai indikator keyakinan bantu belajar.
