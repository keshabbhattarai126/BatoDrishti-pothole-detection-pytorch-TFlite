#!/usr/bin/env bash
set -euo pipefail

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPO_DIR="$(cd "$APP_DIR/../.." && pwd)"
MODEL_PATH="$REPO_DIR/best.pt"
ASSET_DIR="$APP_DIR/assets/models"
PYTHON_BIN="${PYTHON_BIN:-$(command -v python3.12 || command -v python3.11 || command -v python3)}"

if [[ ! -f "$MODEL_PATH" ]]; then
  echo "Missing model: $MODEL_PATH"
  exit 1
fi

mkdir -p "$ASSET_DIR"

"$PYTHON_BIN" -m venv "$APP_DIR/.model-export-venv"
source "$APP_DIR/.model-export-venv/bin/activate"
python - <<'PY'
import sys
if sys.version_info >= (3, 13):
    raise SystemExit(
        "Python 3.13 is not recommended for YOLO TFLite export dependencies. "
        "Install Python 3.11 or 3.12 and rerun with PYTHON_BIN=/path/to/python3.12 ./scripts/export_model.sh"
    )
PY
pip install --upgrade pip >/dev/null
pip install ultralytics tensorflow >/dev/null

python - <<PY
from pathlib import Path
from ultralytics import YOLO

model_path = Path("$MODEL_PATH")
asset_dir = Path("$ASSET_DIR")
model = YOLO(str(model_path))
export_path = Path(model.export(format="tflite", imgsz=640))
target = asset_dir / "best_float32.tflite"
target.write_bytes(export_path.read_bytes())
print(f"Exported {target}")
PY
