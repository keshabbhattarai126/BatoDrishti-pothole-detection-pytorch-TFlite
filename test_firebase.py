import firebase_admin
from firebase_admin import credentials
from firebase_admin import db
import datetime
import random

def init_firebase():
    try:
        # 1. Initialize the SDK with your service account credentials
        cred = credentials.Certificate("batodristi-firebase-adminsdk.json")
        
        # 2. Initialize the app (CRITICAL: Replace with your actual DB URL)
        firebase_admin.initialize_app(cred, {
            'databaseURL': 'https://batodristi-default-rtdb.firebaseio.com' 
        })
        print("✅ Firebase initialized successfully.")
    except Exception as e:
        print(f"❌ Initialization Failed: {e}")

def test_push_data():
    try:
        # Reference the 'hazards' node (this matches our project schema)
        ref = db.reference('hazards')
        
        # Mock data representing a detected pothole along the Ring Road
        mock_pothole = {
            "latitude": 27.6710, # Near Koteshwor
            "longitude": 85.3400,
            "severity": random.choice(["Minor", "Severe"]),
            "confidence": round(random.uniform(0.65, 0.98), 2),
            "timestamp": datetime.datetime.now().isoformat()
        }
        
        print(f"Sending Mock Data: {mock_pothole}")
        
        # Push creates a unique, auto-generated ID (prevents overwrite)
        new_hazard_ref = ref.push(mock_pothole)
        
        print(f"🚀 Data written successfully! Unique Key: {new_hazard_ref.key}")
        
    except Exception as e:
        print(f"❌ Write Operation Failed: {e}")

if __name__ == "__main__":
    init_firebase()
    test_push_data()