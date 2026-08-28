import os
import time
import requests
import math
import html
import chromadb
try:
    import pymupdf as fitz
except ImportError:
    import fitz
from fastapi import FastAPI
from pydantic import BaseModel
import threading
from flashrank import Ranker, RerankRequest

PB_URL = os.getenv("PB_URL", "http://127.0.0.1:80")
OLLAMA_URL = os.getenv("OLLAMA_URL", "http://127.0.0.1:11434/api/embeddings")
CHROMA_DB_DIR = os.getenv("CHROMA_DB_DIR", "/opt/pocket-rag/chroma_db")

os.makedirs(CHROMA_DB_DIR, exist_ok=True)
chroma_client = chromadb.PersistentClient(path=CHROMA_DB_DIR)
collection = chroma_client.get_or_create_collection(name="pocket_rag_docs")

print("⚡ Loading FlashRank Cross-Encoder Reranker model...")
ranker = Ranker(model_name="ms-marco-MiniLM-L-12-v2")
print("✅ FlashRank Reranker ready!")

app = FastAPI(title="Pocket-RAG Core Vector Engine")

class ChatRequest(BaseModel):
    question: str
    document_ids: list[str]

def clean_raw_text(text: str) -> str:
    if not text:
        return ""
    return html.unescape(str(text)).strip()

def is_valid_pdf_bytes(content: bytes) -> bool:
    if not content or len(content) < 5:
        return False
    return content[:5] == b"%PDF-"

def get_admin_token() -> str:
    try:
        res = requests.post(
            f"{PB_URL}/api/admins/auth-with-password",
            json={"identity": "worker_admin@pocketbase.local", "password": "password123456"},
            timeout=5
        )
        if res.status_code == 200:
            return res.json().get("token", "")
    except Exception as e:
        print(f"Admin auth error: {e}")
    return ""

def get_embedding(text: str):
    res = requests.post(OLLAMA_URL, json={"model": "bge-m3", "prompt": text}, timeout=60)
    res.raise_for_status()
    return res.json()["embedding"]

def update_document_status(token: str, doc_id: str, status_text: str):
    try:
        headers = {"Authorization": token, "Content-Type": "application/json"}
        requests.patch(
            f"{PB_URL}/api/collections/documents/records/{doc_id}",
            json={"status": status_text},
            headers=headers,
            timeout=5
        )
    except Exception as e:
        print(f"Status update error: {e}")

def process_pending_documents():
    while True:
        try:
            token = get_admin_token()
            if token:
                headers = {"Authorization": token}
                res = requests.get(
                    PB_URL + "/api/collections/documents/records?filter=(status~'pending' || status~'İşleniyor')",
                    headers=headers,
                    timeout=5
                )
                if res.status_code == 200:
                    items = res.json().get("items", [])
                    for doc in items:
                        doc_id = doc["id"]
                        doc_name = clean_raw_text(doc["name"])
                        file_name = doc["file"]
                        
                        file_url = PB_URL + "/api/files/documents/" + doc_id + "/" + file_name
                        pdf_res = requests.get(file_url, headers=headers, timeout=15)
                        
                        if not is_valid_pdf_bytes(pdf_res.content):
                            print(f"⚠️ Security Warning: {doc_name} is not a valid PDF!")
                            update_document_status(token, doc_id, "error")
                            continue

                        temp_pdf_path = "/tmp/" + doc_id + ".pdf"
                        with open(temp_pdf_path, "wb") as f:
                            f.write(pdf_res.content)
                        
                        try:
                            pdf_doc = fitz.open(temp_pdf_path)
                            total_pages = len(pdf_doc)
                            
                            if total_pages == 0:
                                update_document_status(token, doc_id, "error")
                                continue
                                
                            print(f"⏳ Ingesting {doc_name} ({total_pages} pages)...")
                            last_reported_pct = -1
                            
                            for idx, page in enumerate(pdf_doc):
                                blocks = page.get_text("blocks")
                                page_text = " ".join([b[4].strip() for b in blocks if len(b) > 4 and b[4].strip()])
                                clean_page_text = clean_raw_text(page_text)
                                words = clean_page_text.split()
                                chunk_size = 80
                                
                                for i in range(0, len(words), chunk_size):
                                    chunk_text = " ".join(words[i:i+chunk_size])
                                    if len(chunk_text.strip()) > 20:
                                        chunk_id = doc_id + "_" + str(idx) + "_" + str(i)
                                        embed = get_embedding(chunk_text)
                                        collection.add(
                                            ids=[chunk_id],
                                            embeddings=[embed],
                                            documents=[chunk_text],
                                            metadatas=[{"document_id": doc_id, "doc_name": doc_name, "page": idx + 1}]
                                        )
                                
                                pct = int(((idx + 1) / total_pages) * 100)
                                if pct > last_reported_pct:
                                    last_reported_pct = pct
                                    update_document_status(token, doc_id, f"İşleniyor %{pct}")
                                    print(f"   [{doc_name}] Progress: %{pct}")
                            
                            pdf_doc.close()
                            update_document_status(token, doc_id, "processed")
                            print(f"✅ Processed & Vectorised 100%: {doc_name}")
                        except Exception as parse_err:
                            print(f"❌ PDF Parse Error for {doc_name}: {parse_err}")
                            update_document_status(token, doc_id, "error")
                        finally:
                            if os.path.exists(temp_pdf_path):
                                os.remove(temp_pdf_path)
        except Exception as e:
            print("Worker error: " + str(e))
        time.sleep(3)

@app.delete("/delete_vectors/{document_id}")
def delete_vectors(document_id: str):
    try:
        collection.delete(where={"document_id": document_id})
        print("🗑️ Deleted all vector chunks for document_id: " + document_id)
        return {"status": "success", "message": "Vectors purged."}
    except Exception as e:
        return {"status": "error", "message": str(e)}

@app.post("/vector_search")
def vector_search(req: ChatRequest):
    if not req.document_ids:
        return {"answer": "Lutfen en az 1 dokuman secin.", "sources": []}
    
    clean_question = clean_raw_text(req.question)
    
    if len(clean_question) > 1000:
        return {"answer": "Sorunuz 1000 karakter sınırını asıyor (Maksimum 1000 karakter gönderebilirsiniz).", "sources": []}
    
    q_embed = get_embedding(clean_question)
    where_clause = {"document_id": {"$in": req.document_ids}} if len(req.document_ids) > 1 else {"document_id": req.document_ids[0]}
    
    results = collection.query(
        query_embeddings=[q_embed],
        n_results=10,
        where=where_clause
    )
    
    docs = results.get("documents", [[]])[0]
    metas = results.get("metadatas", [[]])[0]
    
    if not docs:
        return {"answer": "Aradiginiz sorunun cevabi secili dokumanda bulunamadi.", "sources": []}
    
    passages = []
    for idx, (d, m) in enumerate(zip(docs, metas)):
        clean_text_chunk = clean_raw_text(d)
        passages.append({
            "id": idx,
            "text": clean_text_chunk,
            "meta": m
        })
    
    rerank_req = RerankRequest(query=clean_question, passages=passages)
    reranked = ranker.rerank(rerank_req)
    
    sources = []
    answer_text = ""
    
    for r in reranked[:5]:
        raw_score = float(r.get("score", 0.0))
        m = r.get("meta", {})
        raw_text = r.get("text", "")
        
        if raw_score < 0.02:
            continue
            
        match_score = round(min(99.0, max(25.0, (raw_score * 35.0) + 65.0 if raw_score > 0.05 else (raw_score * 300.0))), 1)
        
        clean_doc_name = clean_raw_text(m.get("doc_name", ""))
        clean_text_snippet = clean_raw_text(raw_text)
        
        sources.append({
            "doc_name": clean_doc_name,
            "page": m.get("page"),
            "text": clean_text_snippet,
            "score_percent": match_score
        })
        answer_text += "- [" + str(clean_doc_name) + " (Sayfa " + str(m.get("page")) + ") - %" + str(match_score) + " Eslesti]: " + clean_text_snippet + "\n\n"
    
    if not sources:
        answer_text = "Aradiginiz sorunun cevabi secili dokumanda bulunamadi."
        
    return {"answer": answer_text, "sources": sources}

threading.Thread(target=process_pending_documents, daemon=True).start()
