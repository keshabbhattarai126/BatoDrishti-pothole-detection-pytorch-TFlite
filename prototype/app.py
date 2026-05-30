from pathlib import Path
import subprocess
from uuid import uuid4

import cv2
from flask import Flask, jsonify, render_template, request, send_from_directory
from ultralytics import YOLO
from werkzeug.utils import secure_filename


BASE_DIR = Path(__file__).resolve().parent
PROJECT_DIR = BASE_DIR.parent
UPLOAD_DIR = BASE_DIR / "uploads"
OUTPUT_DIR = BASE_DIR / "outputs"
MODEL_PATH = PROJECT_DIR / "best.pt"

ALLOWED_EXTENSIONS = {".mp4", ".mov", ".avi", ".mkv"}
CONF_THRESHOLD = 0.25
SUMMARY_COOLDOWN_FRAMES = 25

app = Flask(__name__)
model = None


def allowed_video(filename):
    return Path(filename).suffix.lower() in ALLOWED_EXTENSIONS


def load_model():
    global model
    if model is None:
        if not MODEL_PATH.exists():
            raise FileNotFoundError(f"Model not found: {MODEL_PATH}")
        model = YOLO(str(MODEL_PATH))
    return model


def classify_severity(box, frame_width, frame_height):
    x1, y1, x2, y2 = box
    box_area = max(0, x2 - x1) * max(0, y2 - y1)
    frame_area = frame_width * frame_height
    area_ratio = box_area / frame_area if frame_area else 0

    if area_ratio >= 0.08:
        return "Severe"
    if area_ratio >= 0.035:
        return "Moderate"
    return "Minor"


def make_browser_playable(video_path):
    temp_path = video_path.with_name(f"{video_path.stem}_browser.mp4")
    command = [
        "ffmpeg",
        "-y",
        "-i",
        str(video_path),
        "-c:v",
        "libx264",
        "-preset",
        "veryfast",
        "-pix_fmt",
        "yuv420p",
        "-movflags",
        "+faststart",
        "-an",
        str(temp_path),
    ]

    subprocess.run(command, check=True, capture_output=True)
    temp_path.replace(video_path)


def run_detection(input_path, output_path):
    yolo_model = load_model()
    cap = cv2.VideoCapture(str(input_path))

    if not cap.isOpened():
        raise RuntimeError("Could not open uploaded video.")

    frame_width = int(cap.get(cv2.CAP_PROP_FRAME_WIDTH))
    frame_height = int(cap.get(cv2.CAP_PROP_FRAME_HEIGHT))
    fps = cap.get(cv2.CAP_PROP_FPS) or 25

    writer = cv2.VideoWriter(
        str(output_path),
        cv2.VideoWriter_fourcc(*"mp4v"),
        fps,
        (frame_width, frame_height),
    )

    potholes = []
    next_id = 1
    frame_index = 0
    last_summary_frame = -SUMMARY_COOLDOWN_FRAMES

    while True:
        ok, frame = cap.read()
        if not ok:
            break

        frame_index += 1
        results = yolo_model(frame, conf=CONF_THRESHOLD, verbose=False)
        result = results[0]

        if result.boxes is not None:
            for box in result.boxes:
                confidence = float(box.conf[0])
                xyxy = [float(value) for value in box.xyxy[0]]
                severity = classify_severity(xyxy, frame_width, frame_height)

                if frame_index - last_summary_frame >= SUMMARY_COOLDOWN_FRAMES:
                    potholes.append(
                        {
                            "id": f"POT-{next_id:03d}",
                            "frame": frame_index,
                            "confidence": round(confidence, 2),
                            "severity": severity,
                        }
                    )
                    next_id += 1
                    last_summary_frame = frame_index

        writer.write(result.plot())

    cap.release()
    writer.release()
    make_browser_playable(output_path)

    return potholes


@app.route("/")
def index():
    return render_template("index.html")


@app.route("/process", methods=["POST"])
def process_video():
    if "video" not in request.files:
        return jsonify({"error": "No video file was uploaded."}), 400

    video = request.files["video"]
    if video.filename == "":
        return jsonify({"error": "Please choose a video file."}), 400

    if not allowed_video(video.filename):
        return jsonify({"error": "Upload an MP4, MOV, AVI, or MKV video."}), 400

    UPLOAD_DIR.mkdir(exist_ok=True)
    OUTPUT_DIR.mkdir(exist_ok=True)

    original_name = secure_filename(video.filename)
    file_id = uuid4().hex
    upload_name = f"{file_id}_{original_name}"
    output_name = f"{file_id}_detected.mp4"
    upload_path = UPLOAD_DIR / upload_name
    output_path = OUTPUT_DIR / output_name

    video.save(upload_path)
    potholes = run_detection(upload_path, output_path)

    return jsonify(
        {
            "inputVideo": f"/uploads/{upload_name}",
            "outputVideo": f"/outputs/{output_name}",
            "downloadUrl": f"/outputs/{output_name}",
            "potholeCount": len(potholes),
            "potholes": potholes,
        }
    )


@app.route("/uploads/<path:filename>")
def uploaded_file(filename):
    return send_from_directory(UPLOAD_DIR, filename)


@app.route("/outputs/<path:filename>")
def output_file(filename):
    return send_from_directory(OUTPUT_DIR, filename)


if __name__ == "__main__":
    app.run(debug=True, port=5055)
