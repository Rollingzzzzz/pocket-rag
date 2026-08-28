# ⚡ Pocket-RAG

> **Offline, Secure, Zero-Touch & All-in-One Vector RAG System**
> Powered by **PocketBase v0.22.20**, **ChromaDB**, **Ollama (BAAI/bge-m3)**, and **FlashRank Cross-Encoder Reranker**.

Pocket-RAG is a lightweight, high-performance RAG (Retrieval-Augmented Generation) application designed for enterprise and privacy-first document search. It runs completely offline on any Linux VM without external API dependencies.

---

## ✨ Features

- **🚀 Zero-Touch Installation:** Single command setup (`sudo bash install.sh`) automatically configures PocketBase, Python venv, Ollama, systemd daemons, and UFW firewall rules.
- **🔒 Offline & Pinned Dependencies:** Guaranteed reproducible deployment with pinned library versions.
- **⚡ BAAI/bge-m3 + FlashRank Reranker:** 1024D vector embeddings paired with a fast CPU Cross-Encoder for high-accuracy document reranking.
- **🛡️ Row-Level Security:** User isolation enforced directly in PocketBase (`user = @request.auth.id`).
- **💬 Real-Time SSE & History Persistence:** Automatic chat history restoration with auto-pruning to keep memory light (max 20 messages per user).
- **💾 Safe Online Backups:** Non-blocking WAL-safe SQLite backups and one-click restoration scripts.

---

## 🚀 Quick Start (Zero-Touch Installation)

On any fresh Ubuntu/Debian VM (recommended: 2 vCPU, 4–6 GB RAM):

```bash
# Single-line automated setup:
git clone https://github.com/Rollingzzzzz/pocket-rag.git && cd pocket-rag && sudo bash install.sh
```

That's it! The installer will:
1. Install system tools (`python3-venv`, `sqlite3`, `ufw`, `curl`).
2. Download and pre-cache the `BAAI/bge-m3` embedding model in Ollama.
3. Fetch the pinned `PocketBase v0.22.20` executable.
4. Auto-initialize database schemas (`documents`, `messages`) with zero Admin UI setup needed.
5. Register and start background `systemd` services (`pocketbase` & `pocket-rag-engine`).
6. Harden the UFW firewall.

---

## ⚙️ Management & Health Checks

### Check System Status
```bash
sudo bash /opt/pocket-rag/scripts/healthcheck.sh
```

### View Logs
```bash
# PocketBase Service Logs
sudo journalctl -u pocketbase -f

# Vector Engine Logs
sudo journalctl -u pocket-rag-engine -f
```

---

## 💾 Backup & Restore Procedure

### 1. Take a Zero-Touch Backup
Executes a non-blocking online SQLite backup (WAL mode) and archives DB, storage PDFs, and vector embeddings into a timestamped `.tar.gz` file:

```bash
sudo bash /opt/pocket-rag/scripts/backup.sh
```
*Backups are saved under `/opt/pocket-rag/backups/`. Automatic retention deletes backups older than 7 days.*

### 2. Restore from Backup
To restore state on any instance:

```bash
sudo bash /opt/pocket-rag/scripts/restore.sh /opt/pocket-rag/backups/pocket_rag_backup_YYYYMMDD_HHMMSS.tar.gz
```

---

## 🏗️ Architecture Overview

```text
[ Browser Web UI ]
            │
            ▼ (HTTP Port 80 / SSE)
   [ PocketBase v0.22.20 ] ──(JS Hooks / SQLite data.db)
            │
            ▼ (Internal REST Port 8001)
  [ FastAPI Vector Engine ] ──► [ ChromaDB Embedded Store ]
            │
            ├──► [ Ollama BGE-M3 (1024D Embeddings) ]
            └──► [ FlashRank Cross-Encoder Reranker ]
```

---

## 📄 License
Released under the [MIT License](LICENSE).
Created and maintained by **Azizutku Özdemir**.
