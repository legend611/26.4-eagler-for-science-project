#!/usr/bin/env bash
set -e

PORT="${1:-8000}"

# Validate port number
if ! [[ "$PORT" =~ ^[0-9]+$ ]] || [ "$PORT" -lt 1 ] || [ "$PORT" -gt 65535 ]; then
  echo "Error: Invalid port '$PORT'. Please provide a number between 1 and 65535."
  exit 1
fi

# Always start from the directory where this script lives
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# 1. Locate index.html (check this folder first, then search subfolders)
if [ -f "index.html" ]; then
  SITE_DIR="$SCRIPT_DIR"
else
  MATCHES=()
  while IFS= read -r -d '' file; do
    MATCHES+=("$file")
  done < <(find . -type f -name "index.html" \
    -not -path "./.git/*" \
    -not -path "./node_modules/*" \
    -print0 | sort -z)

  if [ "${#MATCHES[@]}" -eq 0 ]; then
    echo "Error: Could not find an index.html file in $SCRIPT_DIR or its subfolders."
    exit 1
  elif [ "${#MATCHES[@]}" -eq 1 ]; then
    SITE_DIR="$(cd "$(dirname "${MATCHES[0]}")" && pwd)"
  else
    echo "Found multiple index.html files:"
    for i in "${!MATCHES[@]}"; do
      echo "  $((i + 1))) ${MATCHES[$i]}"
    done
    read -r -p "Enter the number to run [1]: " CHOICE
    CHOICE="${CHOICE:-1}"
    if ! [[ "$CHOICE" =~ ^[0-9]+$ ]] || [ "$CHOICE" -lt 1 ] || [ "$CHOICE" -gt "${#MATCHES[@]}" ]; then
      echo "Invalid selection: $CHOICE"
      exit 1
    fi
    SITE_DIR="$(cd "$(dirname "${MATCHES[$((CHOICE - 1))]}")" && pwd)"
  fi
fi

cd "$SITE_DIR"
echo "Found index.html in: $SITE_DIR"

# 2. If the requested port is busy, automatically try the next 10 ports
if command -v python3 >/dev/null 2>&1; then
  ORIGINAL_PORT="$PORT"
  PORT="$(python3 - "$PORT" <<'EOF'
import socket, sys
start = int(sys.argv[1])
for p in range(start, min(start + 11, 65536)):
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
        if s.connect_ex(("127.0.0.1", p)) != 0:
            print(p)
            sys.exit(0)
sys.exit(1)
EOF
)" || {
    echo "Error: Ports $ORIGINAL_PORT-$((ORIGINAL_PORT + 10)) are all in use."
    exit 1
  }
  if [ "$PORT" != "$ORIGINAL_PORT" ]; then
    echo "Port $ORIGINAL_PORT is already in use; switching to port $PORT."
  fi
fi

# 3. Start the web server (prefer Python 3, fall back to Node.js npx serve)
echo ""
echo "Starting server on port $PORT..."
echo "In GitHub Codespaces: click 'Open in Browser' when prompted (or open the Ports tab -> port $PORT)."
echo "Press Ctrl + C to stop the server."
echo ""

if command -v python3 >/dev/null 2>&1; then
  exec python3 -m http.server "$PORT"
elif command -v python >/dev/null 2>&1 && python -c "import sys; sys.exit(0 if sys.version_info[0] == 3 else 1)" 2>/dev/null; then
  exec python -m http.server "$PORT"
elif command -v npx >/dev/null 2>&1; then
  exec npx --yes serve -l "$PORT" .
else
  echo "Error: Neither Python 3 nor Node.js (npx) is installed in this environment."
  echo "Install the 'Live Server' extension in Codespaces, or install Python 3."
  exit 1
fi
