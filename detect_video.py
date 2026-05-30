import cv2
import os
from ultralytics import YOLO

MODEL_PATH = "best.pt"
INPUT_VIDEO_PATH = "road_input.mp4"
OUTPUT_VIDEO_PATH = "output_detected.mp4"

CONF_THRESHOLD = 0.25


def main():
    print("Checking files...")

    if not os.path.exists(MODEL_PATH):
        raise FileNotFoundError(f"Model not found: {MODEL_PATH}")

    if not os.path.exists(INPUT_VIDEO_PATH):
        raise FileNotFoundError(f"Input video not found: {INPUT_VIDEO_PATH}")

    print("Loading model...")
    model = YOLO(MODEL_PATH)

    print("Opening video...")
    cap = cv2.VideoCapture(INPUT_VIDEO_PATH)

    if not cap.isOpened():
        raise Exception("Could not open input video.")

    frame_width = int(cap.get(cv2.CAP_PROP_FRAME_WIDTH))
    frame_height = int(cap.get(cv2.CAP_PROP_FRAME_HEIGHT))
    fps = cap.get(cv2.CAP_PROP_FPS)

    if fps == 0:
        fps = 25

    print(f"Video size: {frame_width}x{frame_height}")
    print(f"FPS: {fps}")

    fourcc = cv2.VideoWriter_fourcc(*"mp4v")
    out = cv2.VideoWriter(
        OUTPUT_VIDEO_PATH,
        fourcc,
        fps,
        (frame_width, frame_height)
    )

    frame_count = 0
    detection_count = 0

    print("Running detection...")

    while True:
        ret, frame = cap.read()

        if not ret:
            break

        frame_count += 1

        results = model(frame, conf=CONF_THRESHOLD)

        boxes = results[0].boxes
        if boxes is not None:
            detection_count += len(boxes)

        annotated_frame = results[0].plot()
        out.write(annotated_frame)

    cap.release()
    out.release()

    print("Detection completed.")
    print(f"Total frames processed: {frame_count}")
    print(f"Total detections: {detection_count}")
    print(f"Output saved as: {OUTPUT_VIDEO_PATH}")


if __name__ == "__main__":
    main()