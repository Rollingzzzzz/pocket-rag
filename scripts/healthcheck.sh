#!/bin/bash

echo "=========================================="
echo "🩺 Running Pocket-RAG Health Check"
echo "=========================================="

MAX_RETRIES=15
RETRY_COUNT=0

while [ $RETRY_COUNT -lt $MAX_RETRIES ]; do
    ERRORS=0

    # 1. PocketBase HTTP Port 80
    PB_STATUS=$(curl -s -o /dev/null -w "%{http_code}" http://127.0.0.1:80/ || true)
    if [ "$PB_STATUS" != "200" ] && [ "$PB_STATUS" != "304" ]; then
        ERRORS=$((ERRORS+1))
    fi

    # 2. Vector Engine API Port 8001
    ENGINE_STATUS=$(curl -s -o /dev/null -w "%{http_code}" http://127.0.0.1:8001/docs || true)
    if [ "$ENGINE_STATUS" != "200" ]; then
        ERRORS=$((ERRORS+1))
    fi

    # 3. Ollama API Port 11434
    OLLAMA_STATUS=$(curl -s -o /dev/null -w "%{http_code}" http://127.0.0.1:11434/api/tags || true)
    if [ "$OLLAMA_STATUS" != "200" ]; then
        ERRORS=$((ERRORS+1))
    fi

    if [ $ERRORS -eq 0 ]; then
        echo "✅ PocketBase Web UI (Port 80): ONLINE (HTTP $PB_STATUS)"
        echo "✅ Vector Engine API (Port 8001): ONLINE (HTTP $ENGINE_STATUS)"
        echo "✅ Ollama Embedding Server (Port 11434): ONLINE (HTTP $OLLAMA_STATUS)"
        echo "=========================================="
        echo "🎉 ALL SYSTEMS GO! Pocket-RAG is 100% Healthy."
        exit 0
    fi

    RETRY_COUNT=$((RETRY_COUNT+1))
    echo "⏳ Waiting for services to initialize... (Attempt $RETRY_COUNT/$MAX_RETRIES)"
    sleep 2
done

echo "=========================================="
echo "❌ Health Check Failed after $MAX_RETRIES attempts!"
echo "   PocketBase HTTP Status: $PB_STATUS"
echo "   Vector Engine HTTP Status: $ENGINE_STATUS"
echo "   Ollama HTTP Status: $OLLAMA_STATUS"
exit 1
