import cv2
import time
import math
from ultralytics import YOLO
import firebase_admin
from firebase_admin import credentials, db

# 1. Initialize Live Firebase Bridge
cred = credentials.Certificate("serviceAccountKey.json")
firebase_admin.initialize_app(cred, {
    'databaseURL': 'https://batodristi-default-rtdb.firebaseio.com/'
})
# Target database reference node
hazards_ref = db.reference('pothole_detections')

# 2. Load Your Newly Trained Custom Weights
model = YOLO("best.pt") 

# 3. Simulated Telemetry Logic (Driving along a path in Kathmandu)
def get_simulated_gps(frame_idx, total_frames):
    # Route: Simulating movement near Kathmandu Ring Road / Tinkune area
    start_lat, start_lon = 27.6825, 85.3430
    end_lat, end_lon = 27.6950, 85.3310
    
    fraction = frame_idx / max(1, total_frames)
    current_lat = start_lat + (end_lat - start_lat) * fraction
    current_lon = start_lon + (end_lon - start_lon) * fraction
    return current_lat, current_lon

# 4. Haversine Formula to compute exact ground distance in meters
def calculate_distance(lat1, lon1, lat2, lon2):
    R = 6371000 # Earth's radius in meters
    phi1 = math.radians(lat1)
    phi2 = math.radians(lat2)
    delta_phi = math.radians(lat2 - lat1)
    delta_lambda = math.radians(lon2 - lon1)
    a = math.sin(delta_phi/2)**2 + math.cos(phi1)*math.cos(phi2) * math.sin(delta_lambda/2)**2
    c = 2 * math.atan2(math.sqrt(a), math.sqrt(1-a))
    return R * c

# 5. Process the Road Video Source
# NOTE: Put any sample dashcam/road video clip in your folder and name it 'road_input.mp4'
video_path = 'road_input.mp4'
cap = cv2.VideoCapture(video_path)
total_frames = int(cap.get(cv2.CAP_PROP_FRAME_COUNT))

last_uploaded_gps = (0.0, 0.0)
frame_counter = 0

print("🚀 Bato-Drishti processing engine started. Scanning frames...")

while cap.isOpened():
    success, frame = cap.read()
    if not success:
        break
        
    frame_counter += 1
    current_lat, current_lon = get_simulated_gps(frame_counter, total_frames)
    
    # Run Inference (conf=0.35 threshold catches clear hazards while reducing edge noise)
    results = model.predict(frame, conf=0.35, verbose=False)
    
    for result in results:
        boxes = result.boxes
        for box in boxes:
            conf = float(box.conf[0])
            cls_id = int(box.cls[0])
            
            # Since 'pothole' is class index 0
            if cls_id == 0:
                x1, y1, x2, y2 = box.xyxy[0].tolist()
                box_area = (x2 - x1) * (y2 - y1)
                
                # Structural Advancement: Classify severity dynamically by pixel footprint sizes
                if box_area > 35000:
                    severity = "Critical"
                elif box_area > 12000:
                    severity = "Moderate"
                else:
                    severity = "Minor"
                
                # Check distance from the last logged anomaly location
                distance_moved = calculate_distance(current_lat, current_lon, last_uploaded_gps[0], last_uploaded_gps[1])
                
                # Only push to Firebase if the car moved more than 6 meters from the previous detection
                if distance_moved > 6.0:
                    hazard_payload = {
                        "latitude": current_lat,
                        "longitude": current_lon,
                        "confidence": round(conf, 2),
                        "severity": severity,
                        "timestamp": time.time(),
                        "resolved": False
                    }
                    
                    # Firebase Live Push
                    hazards_ref.push(hazard_payload)
                    last_uploaded_gps = (current_lat, current_lon)
                    
                    print(f"🔥 [LOGGED] {severity} Pothole detected (Conf: {conf:.2f}) -> Coordinates pushed to Firebase.")

    # Show local rendering preview window
    annotated_frame = results[0].plot()
    cv2.imshow("Bato-Drishti Cam Engine Feed", annotated_frame)
    
    # Press 'q' to break loop manually
    if cv2.waitKey(1) & 0xFF == ord('q'):
        break

cap.release()
cv2.destroyAllWindows()
print("🏁 Execution complete.")