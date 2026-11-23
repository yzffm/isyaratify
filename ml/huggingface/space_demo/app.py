"""Playground Demo Gradio — Isyaratify BISINDO Static Alphabet MLP (1.0.0-mlp-unimal).

Menjalankan inferensi murni menggunakan bobot fused `classifier.json` + NumPy
dan MediaPipe Hand Landmarker (tanpa memuat TensorFlow penuh agar ringan di
CPU Basic Hugging Face Spaces). Tidak menyimpan gambar pengguna.
"""

import json
from pathlib import Path

import cv2
import gradio as gr
import mediapipe as mp
from mediapipe.tasks import python as mp_python
from mediapipe.tasks.python import vision
import numpy as np

BASE_DIR = Path(__file__).resolve().parent
CLASSIFIER_PATH = BASE_DIR / "classifier.json"
MODEL_TASK_PATH = BASE_DIR / "hand_landmarker.task"

with open(CLASSIFIER_PATH, "r", encoding="utf-8") as f:
    CLASSIFIER = json.load(f)

META = CLASSIFIER["metadata"]
LABELS = META["labels"]
ONE_HAND_SET = set(META.get("huruf_1_tangan", []))
TWO_HAND_SET = set(META.get("huruf_2_tangan", []))
THRESHOLD = float(META.get("confidence_threshold", 0.55))

LAYERS = [
    (
        np.array(layer["weights"], dtype=np.float64),
        np.array(layer["biases"], dtype=np.float64),
        layer["activation"].lower(),
    )
    for layer in CLASSIFIER["layers"]
]

DETECTOR = vision.HandLandmarker.create_from_options(
    vision.HandLandmarkerOptions(
        base_options=mp_python.BaseOptions(model_asset_path=str(MODEL_TASK_PATH)),
        num_hands=2,
        min_hand_detection_confidence=0.5,
    )
)

CONNECTIONS = [
    (0, 1), (1, 2), (2, 3), (3, 4),
    (0, 5), (5, 6), (6, 7), (7, 8),
    (5, 9), (9, 10), (10, 11), (11, 12),
    (9, 13), (13, 14), (14, 15), (15, 16),
    (13, 17), (17, 18), (18, 19), (19, 20), (0, 17),
]


def _normalize_hand(landmarks) -> np.ndarray:
    coords = np.array([[lm.x, lm.y, lm.z] for lm in landmarks], dtype=np.float64)
    coords = coords - coords[0]
    max_dist = float(np.max(np.linalg.norm(coords, axis=1)))
    if max_dist > 1e-6:
        coords = coords / max_dist
    return coords.flatten()


def _forward_mlp(features: np.ndarray) -> np.ndarray:
    h = features.astype(np.float64)
    for weights, biases, act in LAYERS:
        h = h @ weights.T + biases
        if act == "relu":
            h = np.maximum(0.0, h)
        elif act == "softmax":
            shifted = h - np.max(h)
            exps = np.exp(np.clip(shifted, -60.0, 60.0))
            h = exps / np.sum(exps)
    return h


def predict_image(image_rgb: np.ndarray):
    if image_rgb is None:
        return None, {}, "Unggah foto gestur tangan alfabet BISINDO A–Z."

    annotated = image_rgb.copy()
    h_img, w_img = annotated.shape[:2]
    mp_image = mp.Image(image_format=mp.ImageFormat.SRGB, data=image_rgb)
    result = DETECTOR.detect(mp_image)

    if not result.hand_landmarks:
        return annotated, {}, "Tangan belum terdeteksi. Pastikan pencahayaan cukup dan tangan terlihat jelas."

    hands = sorted(result.hand_landmarks, key=lambda hand: hand[0].x)[:2]
    for idx, hand in enumerate(hands):
        color = (56, 189, 248) if idx == 0 else (52, 211, 153)
        for i, j in CONNECTIONS:
            p1 = (int(hand[i].x * w_img), int(hand[i].y * h_img))
            p2 = (int(hand[j].x * w_img), int(hand[j].y * h_img))
            cv2.line(annotated, p1, p2, color, 2)
        for lm in hand:
            cv2.circle(annotated, (int(lm.x * w_img), int(lm.y * h_img)), 4, (253, 224, 71), -1)

    f1 = _normalize_hand(hands[0])
    f2 = _normalize_hand(hands[1]) if len(hands) > 1 else np.zeros(63, dtype=np.float64)
    probs = _forward_mlp(np.concatenate([f1, f2]))

    allowed = TWO_HAND_SET if len(hands) >= 2 else ONE_HAND_SET
    scores = {
        LABELS[i]: float(probs[i])
        for i in range(len(LABELS))
        if not allowed or LABELS[i] in allowed
    }
    top_label, top_score = max(scores.items(), key=lambda kv: kv[1])
    top5 = dict(sorted(scores.items(), key=lambda kv: kv[1], reverse=True)[:5])

    status = (
        f"Prediksi: **{top_label}** (skor model: {top_score * 100:.1f}%, "
        f"tangan terdeteksi: {len(hands)}/2)"
        if top_score >= THRESHOLD
        else f"Belum yakin (kandidat teratas: {top_label}, skor {top_score * 100:.1f}% < {THRESHOLD * 100:.0f}%)."
    )
    return annotated, top5, status


demo = gr.Interface(
    fn=predict_image,
    inputs=gr.Image(type="numpy", label="Foto Gestur Alfabet Statis BISINDO (A–Z)"),
    outputs=[
        gr.Image(type="numpy", label="Visualisasi Landmark MediaPipe"),
        gr.Label(num_top_classes=5, label="5 Kandidat Huruf Teratas"),
        gr.Markdown(label="Ringkasan Prediksi"),
    ],
    title="Isyaratify — Playground Demo Model BISINDO MLP (1.0.0)",
    description=(
        "Demo eksperimen model klasifikasi alfabet statis BISINDO A–Z menggunakan "
        "MediaPipe Hand Landmarker + MLP 126 fitur (identik dengan runtime Flutter on-device). "
        "Bukan penerjemah kalimat BISINDO dan tidak menyimpan gambar pengguna."
    ),
)

if __name__ == "__main__":
    demo.launch()
