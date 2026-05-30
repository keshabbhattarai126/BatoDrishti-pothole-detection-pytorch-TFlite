import React, { useEffect, useState } from 'react';
import { MapContainer, TileLayer, CircleMarker, Popup } from 'react-leaflet';
import { initializeApp } from 'firebase/app';
import { getDatabase, ref, onValue } from 'firebase/database';
import 'leaflet/dist/leaflet.css';

// Firebase Config block linking straight to your database instance
const firebaseConfig = {
  databaseURL: "https://batodristi-default-rtdb.firebaseio.com/"
};

// Start the client instance bridge
const app = initializeApp(firebaseConfig);
const database = getDatabase(app);

export default function App() {
  const [hazards, setHazards] = useState([]);
  const [minConfidence, setMinConfidence] = useState(0.40); // Core XAI Slider Control
  const [selectedHazard, setSelectedHazard] = useState(null); // Tracks clicked marker for LangChain reports

  useEffect(() => {
    const hazardsRef = ref(database, 'pothole_detections');
    
    // Open a real-time reactive pipeline listener
    return onValue(hazardsRef, (snapshot) => {
      const data = snapshot.val();
      if (data) {
        const formattedList = Object.keys(data).map(key => ({
          id: key,
          ...data[key]
        }));
        setHazards(formattedList);
        
        // Dynamic update check: If the currently selected hazard gets updated by LangChain, refresh its state
        if (selectedHazard) {
          const updatedSelected = formattedList.find(h => h.id === selectedHazard.id);
          if (updatedSelected) setSelectedHazard(updatedSelected);
        }
      }
    });
  }, [selectedHazard]);

  // Mapping color layers dynamically from dynamic model area profile outputs
  const getSeverityColor = (severity) => {
    if (severity === 'Critical') return '#EF4444'; // Red
    if (severity === 'Moderate') return '#F59E0B'; // Orange
    return '#10B981'; // Green
  };

  // Filter target elements dynamically on screen based on live user threshold variables
  const filteredHazards = hazards.filter(h => h.confidence >= minConfidence);

  return (
    <div className="flex flex-col h-screen w-screen bg-gray-900 text-white font-sans overflow-hidden">
      {/* Top Professional Control Room Bar */}
      <header className="p-4 bg-gray-800 border-b border-gray-700 flex justify-between items-center z-10 shadow-lg">
        <div>
          <h1 className="text-2xl font-bold tracking-wide text-emerald-400 flex items-center gap-2">
            🇳🇵 BATO-DRISHTI <span className="text-xs px-2 py-0.5 rounded bg-emerald-500/20 text-emerald-300 border border-emerald-500/30 font-normal">v1.1-AGENTIC</span>
          </h1>
          <p className="text-xs text-gray-400">Crowdsourced Infrastructure Failure & Geolocation Hazard Analytics Platform</p>
        </div>
        <div className="text-sm bg-gray-900 border border-gray-700 px-4 py-1.5 rounded-full flex items-center gap-2">
          <span className="w-2.5 h-2.5 rounded-full bg-green-500 animate-pulse"></span>
          <span className="text-gray-300 font-medium text-xs">Systems Synchronized</span>
        </div>
      </header>

      {/* Main Screen Dashboard Viewport */}
      <div className="flex flex-1 overflow-hidden">
        
        {/* Left Control Panel & Information Drawer */}
        <aside className="w-96 bg-gray-800 border-r border-gray-700 flex flex-col shadow-2xl z-10 overflow-y-auto">
          
          {/* Section A: Core AI Filters */}
          <div className="p-4 border-b border-gray-700 space-y-4">
            <h2 className="text-xs uppercase tracking-wider font-bold text-gray-400">Model Transparency Engine</h2>
            <div className="bg-gray-900 p-3 rounded-xl border border-gray-700 shadow-inner">
              <label className="block text-xs font-semibold text-gray-300 mb-1.5 uppercase tracking-wide">
                Min Model Confidence: <span className="text-emerald-400 font-mono font-bold">{Math.round(minConfidence * 100)}%</span>
              </label>
              <input 
                type="range" 
                min="0.35" 
                max="0.95" 
                step="0.05"
                value={minConfidence} 
                onChange={(e) => setMinConfidence(parseFloat(e.target.value))}
                className="w-full accent-emerald-400 cursor-pointer bg-gray-700 h-1.5 rounded-lg"
              />
            </div>
            
            <div className="flex justify-between text-xs font-mono px-1">
              <span className="text-gray-400">Filtered View count: <b className="text-emerald-400">{filteredHazards.length}</b></span>
              <span className="text-gray-400">Global Pool: <b className="text-blue-400">{hazards.length}</b></span>
            </div>
          </div>

          {/* Section B: Dynamic LangChain Intelligent Agent Reporting Box */}
          <div className="flex-1 p-4 bg-gray-800/50">
            <h2 className="text-xs uppercase tracking-wider font-bold text-amber-400 mb-3 flex items-center gap-1.5">
              <span>🤖</span> Muni-Bot Dispatch Document Engine
            </h2>
            
            {selectedHazard ? (
              <div className="space-y-3">
                {/* Meta Summary Badge Row */}
                <div className="grid grid-cols-2 gap-2 text-xs font-mono">
                  <div className="bg-gray-900 p-2 rounded border border-gray-700">
                    <span className="text-gray-500 block text-[10px] uppercase">Severity</span>
                    <span className="font-bold" style={{ color: getSeverityColor(selectedHazard.severity) }}>
                      {selectedHazard.severity}
                    </span>
                  </div>
                  <div className="bg-gray-900 p-2 rounded border border-gray-700">
                    <span className="text-gray-500 block text-[10px] uppercase">Confidence</span>
                    <span className="text-gray-200 font-bold">{(selectedHazard.confidence * 100).toFixed(0)}%</span>
                  </div>
                </div>

                {/* The LangChain Dispatch Copy container */}
                <div className="bg-gray-900 p-3 rounded-xl border border-gray-700 max-h-96 overflow-y-auto shadow-inner text-xs leading-relaxed">
                  <span className="text-[10px] uppercase tracking-wider font-bold text-emerald-400 block mb-2 border-b border-gray-800 pb-1">
                    Generated Dispatch Manifest
                  </span>
                  {selectedHazard.dispatch_report ? (
                    <pre className="whitespace-pre-wrap font-sans text-gray-300 selection:bg-emerald-500/30">
                      {selectedHazard.dispatch_report}
                    </pre>
                  ) : (
                    <div className="text-gray-500 italic py-4 text-center">
                      {selectedHazard.severity === 'Critical' 
                        ? "🔄 LangChain agent is compiling the bilingual administrative reports... check python terminal console."
                        : "ℹ️ Automated reports are restricted to high-priority 'Critical' hazard classes to preserve ward resources."
                      }
                    </div>
                  )}
                </div>
              </div>
            ) : (
              <div className="h-48 border-2 border-dashed border-gray-700 rounded-xl flex flex-col items-center justify-center text-center p-4 text-gray-500">
                <span className="text-2xl mb-1">📍</span>
                <p className="text-xs font-medium">Select any mapped node coordinate marker on the screen to parse its automated municipal infrastructure brief.</p>
              </div>
            )}
          </div>

          {/* Map Layer Severity Legend Layout */}
          <div className="p-4 border-t border-gray-700 bg-gray-900/40 space-y-2">
            <div className="flex items-center gap-3 text-[11px]">
              <span className="w-2.5 h-2.5 rounded-full bg-red-500 block"></span> 
              <span className="text-gray-400">Critical Failure (&gt;35k px)</span>
            </div>
            <div className="flex items-center gap-3 text-[11px]">
              <span className="w-2.5 h-2.5 rounded-full bg-amber-500 block"></span> 
              <span className="text-gray-400">Moderate Damage</span>
            </div>
          </div>
        </aside>

        {/* Right Mapping Viewport Layer Frame */}
        <main className="flex-1 relative bg-gray-950">
          <MapContainer center={[27.6885, 85.3370]} zoom={14} className="w-full h-full">
            <TileLayer
              attribution='&copy; <a href="https://carto.com/attributions">CARTO</a>'
              url="https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png"
            />
            {filteredHazards.map((hazard) => (
              <CircleMarker
                key={hazard.id}
                center={[hazard.latitude, hazard.longitude]}
                radius={9}
                pathOptions={{
                  color: getSeverityColor(hazard.severity),
                  fillColor: getSeverityColor(hazard.severity),
                  fillOpacity: 0.85,
                  weight: selectedHazard?.id === hazard.id ? 4 : 1  // Highlights selected marker outline
                }}
                eventHandlers={{
                  click: () => {
                    setSelectedHazard(hazard); // Sets state to render LangChain output on click event
                  },
                }}
              >
                <Popup>
                  <div className="text-gray-900 font-sans p-1 text-xs">
                    <p className="font-bold border-b pb-1 mb-1">Pothole Track Node ID</p>
                    <p className="font-mono text-[10px] text-gray-500">{hazard.id}</p>
                  </div>
                </Popup>
              </CircleMarker>
            ))}
          </MapContainer>
        </main>
      </div>
    </div>
  );
}