"""Unggah artefak model Isyaratify BISINDO MLP ke Hugging Face Hub.

Contoh penggunaan:
    pip install huggingface_hub
    huggingface-cli login
    python ml/huggingface/upload_to_hf.py --repo-id <username>/isyaratify-bisindo-mlp

Opsional (sekaligus unggah Gradio Space demo):
    python ml/huggingface/upload_to_hf.py \
      --repo-id <username>/isyaratify-bisindo-mlp \
      --space-id <username>/isyaratify-bisindo-demo
"""

import argparse
import os
from pathlib import Path

from huggingface_hub import HfApi

REPO_ROOT = Path(__file__).resolve().parents[2]

MODEL_FILES = [
    (REPO_ROOT / "ml/huggingface/README.md", "README.md"),
    (REPO_ROOT / "ml/artifacts/bisindo_mlp_landmark.keras", "bisindo_mlp_landmark.keras"),
    (REPO_ROOT / "ml/artifacts/bisindo_mlp_landmark_quant.tflite", "bisindo_mlp_landmark_quant.tflite"),
    (REPO_ROOT / "ml/artifacts/labels.txt", "labels.txt"),
    (REPO_ROOT / "ml/artifacts/labels_and_rules.json", "labels_and_rules.json"),
    (REPO_ROOT / "frontend/assets/ml/classifier.json", "classifier.json"),
    (REPO_ROOT / "frontend/assets/ml/model_metadata.json", "model_metadata.json"),
    (REPO_ROOT / "ml/reports/confusion_matrix_mlp.png", "reports/confusion_matrix_mlp.png"),
    (REPO_ROOT / "ml/reports/grafik_training_mlp.png", "reports/grafik_training_mlp.png"),
    (REPO_ROOT / "ml/reports/audit_dataset_comparison.csv", "reports/audit_dataset_comparison.csv"),
    (REPO_ROOT / "ml/reports/baseline_classification_report.csv", "reports/baseline_classification_report.csv"),
]

SPACE_FILES = [
    (REPO_ROOT / "ml/huggingface/space_demo/app.py", "app.py"),
    (REPO_ROOT / "ml/huggingface/space_demo/requirements.txt", "requirements.txt"),
    (REPO_ROOT / "frontend/assets/ml/classifier.json", "classifier.json"),
    (REPO_ROOT / "frontend/assets/ml/model_metadata.json", "model_metadata.json"),
    (REPO_ROOT / "frontend/android/app/src/main/assets/hand_landmarker.task", "hand_landmarker.task"),
]


def upload_model_repo(api: HfApi, repo_id: str, private: bool) -> None:
    print(f"Menyiapkan Model Repo: https://huggingface.co/{repo_id}")
    api.create_repo(repo_id=repo_id, repo_type="model", private=private, exist_ok=True)
    for local_path, path_in_repo in MODEL_FILES:
        if not local_path.exists():
            print(f"  [SKIP] Tidak ditemukan: {local_path}")
            continue
        print(f"  Upload {local_path.relative_to(REPO_ROOT)} -> {path_in_repo}")
        api.upload_file(
            path_or_fileobj=str(local_path),
            path_in_repo=path_in_repo,
            repo_id=repo_id,
            repo_type="model",
            commit_message=f"Upload {path_in_repo} (1.0.0-mlp-unimal)",
        )
    print(f"Selesai! Model Hub: https://huggingface.co/{repo_id}")


def upload_space_repo(api: HfApi, space_id: str, private: bool) -> None:
    print(f"\nMenyiapkan Gradio Space: https://huggingface.co/spaces/{space_id}")
    api.create_repo(
        repo_id=space_id,
        repo_type="space",
        space_sdk="gradio",
        private=private,
        exist_ok=True,
    )
    for local_path, path_in_repo in SPACE_FILES:
        if not local_path.exists():
            print(f"  [SKIP] Tidak ditemukan: {local_path}")
            continue
        print(f"  Upload {local_path.relative_to(REPO_ROOT)} -> {path_in_repo}")
        api.upload_file(
            path_or_fileobj=str(local_path),
            path_in_repo=path_in_repo,
            repo_id=space_id,
            repo_type="space",
            commit_message=f"Update {path_in_repo}",
        )
    print(f"Selesai! Gradio Space: https://huggingface.co/spaces/{space_id}")


def main() -> None:
    parser = argparse.ArgumentParser(description="Upload model Isyaratify ke Hugging Face Hub")
    parser.add_argument("--repo-id", required=True, help="Contoh: username/isyaratify-bisindo-mlp")
    parser.add_argument("--space-id", default=None, help="Opsional: username/isyaratify-bisindo-demo")
    parser.add_argument("--private", action="store_true", help="Buat repo bersifat private")
    args = parser.parse_args()

    token = os.environ.get("HF_TOKEN")
    api = HfApi(token=token)
    upload_model_repo(api, args.repo_id, args.private)
    if args.space_id:
        upload_space_repo(api, args.space_id, args.private)


if __name__ == "__main__":
    main()
