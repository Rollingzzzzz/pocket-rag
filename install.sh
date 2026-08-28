#!/bin/bash
set -e

if [ "$EUID" -ne 0 ]; then
    echo "❌ Error: Please run install.sh with sudo / root permissions!"
    exit 1
fi

export DEBIAN_FRONTEND=noninteractive
INSTALL_DIR="/opt/pocket-rag"
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "======================================================="
echo "⚡ Pocket-RAG Zero-Touch Automated Production Installer"
echo "======================================================="
echo "📍 Target Directory: ${INSTALL_DIR}"
echo "⏳ Checking background system apt / dpkg locks..."

while fuser /var/lib/dpkg/lock-frontend >/dev/null 2>&1 || fuser /var/lib/dpkg/lock >/dev/null 2>&1 || fuser /var/lib/apt/lists/lock >/dev/null 2>&1; do
    echo "   [Wait] Background OS updates in progress, waiting 3 seconds..."
    sleep 3
done

echo "✅ System environment clear! Starting Zero-Touch Installation..."

# Stop any running instances to avoid port conflicts
systemctl stop pocketbase pocket-rag-engine 2>/dev/null || true

# 1. System Dependencies
echo "📦 [1/7] Installing System Dependencies (curl, python3-venv, sqlite3, ufw)..."
apt-get update -qq
apt-get install -y -qq python3-venv python3-pip curl unzip sqlite3 ufw > /dev/null

# 2. Ollama & BGE-M3 Model Pre-caching
echo "🧠 [2/7] Installing Ollama & Pre-caching BGE-M3 Embedding Model..."
if ! command -v ollama &> /dev/null; then
    curl -fsSL https://ollama.com/install.sh | sh > /dev/null
fi

systemctl enable --now ollama || true
sleep 2

echo "📥 Pulling BAAI/bge-m3 embedding model (zero latency pre-cache)..."
ollama pull bge-m3

# 3. Create Target Directory & Copy App Files (Copy BEFORE starting services)
echo "📁 [3/7] Setting up /opt/pocket-rag application structure..."
mkdir -p "${INSTALL_DIR}"
cp -r "${REPO_DIR}/core" "${INSTALL_DIR}/"
cp -r "${REPO_DIR}/pb_hooks" "${INSTALL_DIR}/"
cp -r "${REPO_DIR}/pb_migrations" "${INSTALL_DIR}/"
cp -r "${REPO_DIR}/pb_public" "${INSTALL_DIR}/"
cp -r "${REPO_DIR}/scripts" "${INSTALL_DIR}/"
chmod +x ${INSTALL_DIR}/scripts/*.sh

# 4. Download Pinned PocketBase v0.22.20
echo "⬇️ [4/7] Downloading Pinned PocketBase v0.22.20..."
if [ ! -f "${INSTALL_DIR}/pocketbase" ]; then
    curl -sL -o /tmp/pb.zip https://github.com/pocketbase/pocketbase/releases/download/v0.22.20/pocketbase_0.22.20_linux_amd64.zip
    unzip -q -o /tmp/pb.zip -d "${INSTALL_DIR}/"
    rm -f /tmp/pb.zip
    chmod +x "${INSTALL_DIR}/pocketbase"
fi

# 5. Setup Python Virtual Environment & Pinned Dependencies
echo "🐍 [5/7] Creating Clean Virtual Environment & Installing Dependencies..."
python3 -m venv --clear "${INSTALL_DIR}/venv"
"${INSTALL_DIR}/venv/bin/pip" install --quiet --upgrade pip
"${INSTALL_DIR}/venv/bin/pip" install --quiet -r "${REPO_DIR}/requirements.txt"

echo "📥 Pre-caching FlashRank Cross-Encoder Reranker model..."
"${INSTALL_DIR}/venv/bin/python" -c "from flashrank import Ranker; Ranker(model_name='ms-marco-MiniLM-L-12-v2')"

# 6. Install Systemd Services & Firewall (Start Services LAST)
echo "⚙️ [6/7] Installing Systemd Services & Hardening UFW Firewall..."
cp "${REPO_DIR}/systemd/pocketbase.service" /etc/systemd/system/
cp "${REPO_DIR}/systemd/pocket-rag-engine.service" /etc/systemd/system/

systemctl daemon-reload
systemctl enable --now pocketbase
systemctl enable --now pocket-rag-engine
systemctl restart pocketbase pocket-rag-engine

# Firewall rules
ufw allow 80/tcp comment 'Allow PocketBase Web UI' || true
ufw allow 443/tcp comment 'Allow PocketBase HTTPS' || true
ufw allow from 35.235.240.0/20 to any port 22 comment 'Allow GCP IAP SSH' || true
ufw --force enable || true

# 7. Self-Healthcheck
echo "🩺 [7/7] Verifying System Health..."
bash "${INSTALL_DIR}/scripts/healthcheck.sh"

echo "======================================================="
echo "🎉 SUCCESS! Pocket-RAG Zero-Touch Installation Complete!"
echo "🌐 Access Web UI: http://<YOUR_VM_IP>/"
echo "⚙️ Access Admin UI: http://<YOUR_VM_IP>/_/"
echo "======================================================="
