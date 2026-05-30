#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PID_FILE="$SCRIPT_DIR/server.pid"
PORT=5055
STOPPED=0

stop_pid() {
  local pid="$1"
  if kill -0 "$pid" 2>/dev/null; then
    kill "$pid" 2>/dev/null || true
    for _ in {1..10}; do
      if ! kill -0 "$pid" 2>/dev/null; then
        return
      fi
      sleep 0.2
    done
    kill -9 "$pid" 2>/dev/null || true
  fi
}

is_prototype_pid() {
  local pid="$1"
  local command
  command="$(ps -p "$pid" -o command= 2>/dev/null || true)"
  [[ "$command" == *".venv/bin/python"* && "$command" == *"from app import app"* ]]
}

if [[ -f "$PID_FILE" ]]; then
  PID="$(cat "$PID_FILE")"
  if kill -0 "$PID" 2>/dev/null; then
    echo "Stopping Bato Drishti prototype..."
    stop_pid "$PID"
    STOPPED=1
    rm -f "$PID_FILE"
  fi
  rm -f "$PID_FILE"
fi

PIDS="$(lsof -ti tcp:$PORT -sTCP:LISTEN || true)"
if [[ -n "$PIDS" ]]; then
  FOUND=0
  for pid in $PIDS; do
    if is_prototype_pid "$pid"; then
      FOUND=1
      echo "Stopping Bato Drishti prototype on port $PORT..."
      stop_pid "$pid"
    fi
  done
  if [[ "$FOUND" == "1" ]]; then
    STOPPED=1
    echo "Server stopped."
  elif [[ "$STOPPED" == "0" ]]; then
    echo "No Bato Drishti prototype server is running on port $PORT."
  fi
else
  if [[ "$STOPPED" == "1" ]]; then
    echo "Server stopped."
  else
    echo "No Bato Drishti prototype server is running on port $PORT."
  fi
fi
