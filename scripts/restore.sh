#!/bin/bash
set -e

if [ -z "$1" ]; then
    echo "❌ Error: Please specify the backup archive file!"
    echo "Usage: sudo bash scripts/restore.sh /opt/pocket-rag/backups/pocket_rag_backup_YYYYMMDD_HHMMSS.tar.gz"
    exit 1
fi

BACKUP_FILE="$1"

if [ ! -f "${BACKUP_FILE}" ]; then
    echo "❌ Error: Backup file ${BACKUP_FILE} does not exist!"
    exit 1
fi

echo "=========================================="
echo "🔄 Starting Pocket-RAG Safe Restore"
echo "=========================================="

echo "🛑 Stopping services..."
systemctl stop pocket-rag-engine || true
systemctl stop pocketbase || true

TMP_RESTORE="/tmp/pocket_rag_restore_tmp"
rm -rf "${TMP_RESTORE}"
mkdir -p "${TMP_RESTORE}"

echo "🗜️ Extracting archive..."
tar -xzf "${BACKUP_FILE}" -C "${TMP_RESTORE}"

if [ -f "${TMP_RESTORE}/pb_data/data.db" ]; then
    echo "💾 Restoring SQLite database..."
    mkdir -p /opt/pocket-rag/pb_data
    cp "${TMP_RESTORE}/pb_data/data.db" /opt/pocket-rag/pb_data/data.db
fi

if [ -d "${TMP_RESTORE}/pb_data/storage" ]; then
    echo "📂 Restoring uploaded files..."
    cp -r "${TMP_RESTORE}/pb_data/storage" /opt/pocket-rag/pb_data/
fi

if [ -d "${TMP_RESTORE}/chroma_db" ]; then
    echo "🧠 Restoring ChromaDB vector store..."
    rm -rf /opt/pocket-rag/chroma_db
    cp -r "${TMP_RESTORE}/chroma_db" /opt/pocket-rag/
fi

rm -rf "${TMP_RESTORE}"

echo "🚀 Restarting Pocket-RAG services..."
systemctl start pocketbase
systemctl start pocket-rag-engine

echo "=========================================="
echo "✅ Restore Completed Successfully!"
echo "=========================================="
