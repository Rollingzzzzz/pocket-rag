#!/bin/bash
set -e

BACKUP_DIR="/opt/pocket-rag/backups"
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
TAR_FILE="${BACKUP_DIR}/pocket_rag_backup_${TIMESTAMP}.tar.gz"
TMP_DIR="/tmp/pocket_rag_backup_${TIMESTAMP}"

echo "=========================================="
echo "📦 Starting Pocket-RAG Zero-Touch Backup"
echo "=========================================="

mkdir -p "${BACKUP_DIR}"
mkdir -p "${TMP_DIR}/pb_data"

# 1. Online WAL-safe SQLite backup
if [ -f "/opt/pocket-rag/pb_data/data.db" ]; then
    echo "💾 Backing up SQLite database safely (WAL mode)..."
    sqlite3 /opt/pocket-rag/pb_data/data.db ".backup '${TMP_DIR}/pb_data/data.db'"
else
    echo "⚠️ Warning: pb_data/data.db not found!"
fi

# 2. Storage files (PDF uploads)
if [ -d "/opt/pocket-rag/pb_data/storage" ]; then
    echo "📂 Copying uploaded storage files..."
    cp -r /opt/pocket-rag/pb_data/storage "${TMP_DIR}/pb_data/"
fi

# 3. ChromaDB Vector Store
if [ -d "/opt/pocket-rag/chroma_db" ]; then
    echo "🧠 Copying ChromaDB vector database..."
    cp -r /opt/pocket-rag/chroma_db "${TMP_DIR}/"
fi

# 4. Create compressed tar.gz
echo "🗜️ Archiving backup payload into ${TAR_FILE}..."
cd "${TMP_DIR}"
tar -czf "${TAR_FILE}" .

# Clean temporary directory
rm -rf "${TMP_DIR}"

# 5. Backup Retention: Remove backups older than 7 days
echo "🧹 Cleaning up backups older than 7 days..."
find "${BACKUP_DIR}" -name "pocket_rag_backup_*.tar.gz" -mtime +7 -delete

echo "=========================================="
echo "✅ Backup Completed Successfully!"
echo "📍 Archive Path: ${TAR_FILE}"
echo "=========================================="
