#!/usr/bin/env bash
set -euo pipefail

REPO="I-SHOW-AKIRU200/AKIRU-GLORY"
EXPECTED_SHA256="eedbc489916071f8abda9738e6ee76346e78b40b80d3bea675900b6380a1cd28"
INSTALL_DIR="/opt/glory-node"
BIN_PATH="$INSTALL_DIR/glory-node"
SERVICE_NAME="glory-node"
LICENSE_KEY=""

for arg in "$@"; do
  case $arg in
    --token=*|--license=*)
      LICENSE_KEY="${arg#*=}"
      shift
      ;;
  esac
done

if [[ -z "$LICENSE_KEY" ]]; then
  read -r -p "Enter your Node License Key from glory.akiru.tech: " LICENSE_KEY
fi

if [[ -z "$LICENSE_KEY" ]]; then
  echo "Error: LICENSE_KEY is required."
  exit 1
fi

ARCH="$(uname -m)"
case "$ARCH" in
  x86_64|amd64) ASSET="glory-rust-linux-x64" ;;
  aarch64|arm64) ASSET="glory-rust-linux-arm64" ;;
  *) echo "Unsupported architecture: $ARCH"; exit 1 ;;
esac

echo "[1/4] Downloading $ASSET..."
mkdir -p "$INSTALL_DIR"
curl -fsSL "https://github.com/$REPO/releases/latest/download/$ASSET" -o "$BIN_PATH"

echo "[2/4] Verifying SHA-256..."
ACTUAL_SHA256="$(sha256sum "$BIN_PATH" | awk '{print $1}')"
if [[ "$ACTUAL_SHA256" != "$EXPECTED_SHA256" ]]; then
  rm -f "$BIN_PATH"
  echo "Error: SHA-256 mismatch! Expected $EXPECTED_SHA256, got $ACTUAL_SHA256"
  exit 1
fi
chmod +x "$BIN_PATH"

if command -v systemctl >/dev/null 2>&1; then
  echo "[3/4] Setting up systemd service ($SERVICE_NAME)..."
  cat > "/etc/systemd/system/${SERVICE_NAME}.service" <<EOF
[Unit]
Description=AKIRU Glory Node
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
Environment="LICENSE_KEY=${LICENSE_KEY}"
ExecStart=${BIN_PATH}
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF

  systemctl daemon-reload
  systemctl enable --now "$SERVICE_NAME"
  echo "[4/4] Done! Node is running 24/7."
  echo "View logs: journalctl -u $SERVICE_NAME -f"
else
  echo "[3/3] Starting node in foreground..."
  export LICENSE_KEY="$LICENSE_KEY"
  exec "$BIN_PATH"
fi
