import os
import time
import firebase_admin
from firebase_admin import credentials, db
from langchain_huggingface import HuggingFaceEndpointEmbeddings,ChatHuggingFace,HuggingFaceEndpoint
from langchain_core.prompts import ChatPromptTemplate
from dotenv import load_dotenv

load_dotenv()

# 1. Initialize Firebase (Check if already initialized to prevent crashes)
if not firebase_admin._apps:
    cred = credentials.Certificate("serviceAccountKey.json")
    firebase_admin.initialize_app(cred, {
        'databaseURL': 'https://batodristi-default-rtdb.firebaseio.com/'
    })

# 2. Setup LangChain LLM Engine
llm=ChatHuggingFace(llm=HuggingFaceEndpoint(
    repo_id='openai/gpt-oss-20b',
    task='text-generation',))

# 3. Upgraded Prompt Template for a complete, production-grade formal body
prompt_template = ChatPromptTemplate.from_messages([
    ("system", (
        "You are an elite urban infrastructure communication expert working for Kathmandu Metropolitan City (KMC).\n"
        "Your job is to generate a comprehensive, ready-to-copy official dispatch letter based on raw coordinates.\n\n"
        "The letter MUST contain a formal body with the following structure:\n"
        "- Formal Letterhead (Kathmandu Metropolitan City, Department of Roads)\n"
        "- Date: Current Date\n"
        "- Clear Subject Line\n"
        "- Salutation to the Ward Chairperson\n"
        "- Body Paragraph 1: State that an automated AI computer vision monitoring system has flagged a critical, high-risk road collapse/pothole at the exact coordinates. Emphasize the immediate physical danger to public transport commuters, micro-buses, and motorcyclists.\n"
        "- Body Paragraph 2: Explicitly request immediate deployment of localized maintenance teams (gravel filling, asphalt patching, or temporary safety barricades) within 24 hours to prevent fatal accidents.\n"
        "- Formal Sign-off (Chief Engineer, Department of Roads & Bridges).\n\n"
        "CRITICAL REQUIREMENT:\n"
        "Provide the complete formal letter in full English first.\n"
        "Then, provide a complete, separate translated version in formal Nepali (using Devanagari script) addressing the 'वडा अध्यक्ष' so it is natively actionable by local ward offices."
    )),
    ("user", (
        "Generate the complete formal dispatch notice for these coordinates:\n"
        "Latitude: {latitude}\n"
        "Longitude: {longitude}\n"
        "Severity Tracker Tier: {severity}\n"
        "Confidence Score: {confidence}\n"
        "System Log Timestamp: {timestamp}"
    ))
])

chain = prompt_template | llm

def process_single_node(event):
    """
    Triggers automatically whenever a new pothole is appended or modified in Firebase.
    """
    # We only care about data being added or updated
    if event.data is None:
        return
        
    ref = db.reference('pothole_detections')
    
    # If a whole collection drops or a single path updates, read the data pool
    snapshots = ref.get()
    if not snapshots:
        return

    for key, value in snapshots.items():
        # Target critical hazards that don't have a report yet
        if value.get('severity') == 'Critical' and not value.get('reported'):
            print(f"\n⚡ [LIVE EVENT] Processing new Critical Anomaly [{key}]. Invoking LangChain...")
            
            try:
                response = chain.invoke({
                    "severity": value.get('severity'),
                    "latitude": value.get('latitude'),
                    "longitude": value.get('longitude'),
                    "confidence": value.get('confidence'),
                    "timestamp": time.ctime(value.get('timestamp'))
                })
                
                report_text = response.content
                
                # Push the letter straight back into the cloud node
                ref.child(key).update({
                    "reported": True,
                    "dispatch_report": report_text
                })
                print(f"Report compiled and successfully attached to frontend node [{key}].")
                
            except Exception as e:
                print(f"LangChain generation error: {e}")

if __name__ == "__main__":
    print("🤖 Muni-Bot Agentic Listener is fully active and watching Firebase real-time nodes...")
    print("Keep this terminal window running in the background. It will process items live!")
    
    # Hook up the live streaming database listener loop
    db.reference('pothole_detections').listen(process_single_node)