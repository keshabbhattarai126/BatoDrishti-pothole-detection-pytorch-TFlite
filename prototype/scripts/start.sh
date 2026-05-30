#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PID_FILE="$SCRIPT_DIR/server.pid"
LOG_FILE="$SCRIPT_DIR/server.log"
PORT=5055

cd "$SCRIPT_DIR"

if [[ -f "$PID_FILE" ]]; then
  PID="$(cat "$PID_FILE")"
  if kill -0 "$PID" 2>/dev/null; then
    echo "Bato Drishti prototype is already running."
    echo "URL: http://127.0.0.1:$PORT"
    echo "PID: $PID"
    exit 0
  fi
  rm -f "$PID_FILE"
fi

if [[ ! -d ".venv" ]]; then
  echo "Creating virtual environment..."
  python3 -m venv .venv
fi

echo "Installing/updating dependencies..."
".venv/bin/pip" install -r requirements.txt >/dev/null

echo "Starting Bato Drishti prototype..."
nohup ".venv/bin/python" -c "from app import app; app.run(host='127.0.0.1', port=$PORT, debug=False, use_reloader=False)" >"$LOG_FILE" 2>&1 &
PID="$!"
echo "$PID" > "$PID_FILE"

for _ in {1..15}; do
  if curl -fsS "http://127.0.0.1:$PORT" >/dev/null 2>&1; then
    break
  fi
  sleep 1
done

if kill -0 "$PID" 2>/dev/null && curl -fsS "http://127.0.0.1:$PORT" >/dev/null 2>&1; then
  echo "Server started successfully."
  echo "URL: http://127.0.0.1:$PORT"
  echo "PID: $PID"
  echo "Log: $LOG_FILE"
else
  rm -f "$PID_FILE"
  echo "Server failed to start. Check log: $LOG_FILE"
  exit 1
fi
