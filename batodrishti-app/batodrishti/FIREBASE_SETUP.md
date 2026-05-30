# Bato Drishti Firebase Setup

This Flutter app uses Firebase Authentication and Firebase Realtime Database.

## 1. Configure Firebase for Flutter

Install FlutterFire CLI once:

```bash
dart pub global activate flutterfire_cli
```

This project currently includes `lib/firebase_options.dart` for the existing `batodristi` Firebase project. If you create a new Firebase project, regenerate it from this folder:

```bash
flutterfire configure
```

Choose the Firebase project used by the hackathon backend. This creates `lib/firebase_options.dart` and platform Firebase files.

## 2. Enable Firebase Services

In Firebase Console:

- Enable Authentication with Email/Password provider.
- Enable Realtime Database.
- Use the app schema:

```text
users/{user_id}
tasks/{task_id}
pothole_detections/{detection_id}
```

## 3. Export YOLOv8 Model

Flutter cannot run `best.pt` directly. Export it to TFLite:

```bash
cd /Users/keshab/Desktop/bivek/softwarica-hackathon-2026-batodrishti/batodrishti-app/batodrishti
chmod +x scripts/export_model.sh
./scripts/export_model.sh
```

Use Python 3.11 or 3.12 for the export environment. If your default `python3` is 3.13, install Python 3.12 and run:

```bash
PYTHON_BIN=/path/to/python3.12 ./scripts/export_model.sh
```

The app expects:

```text
assets/models/best_float32.tflite
```

## 4. Run

```bash
flutter pub get
flutter run
```
