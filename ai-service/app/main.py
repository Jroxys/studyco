"""StudyCo Asistanı — FastAPI uygulaması.

Çalıştırma (ai-service klasöründeyken):
    uvicorn app.main:app --port 8000
Tarayıcıda http://127.0.0.1:8000/docs adresi bütün uçları dener.

Java/Spring karşılığı: Bu dosya bir @RestController gibidir. @app.get / @app.post satırları
Spring'deki @GetMapping / @PostMapping ile aynı işi yapar.
"""
from __future__ import annotations

from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware

from .assistant import Assistant
from .knowledge import load_knowledge
from .schemas import CategoryDetail, ChatRequest, ChatResponse, MenuResponse
from .sessions import SessionStore

knowledge = load_knowledge()
sessions = SessionStore(ttl_seconds=float(knowledge.settings["session_timeout_minutes"]) * 60)
assistant = Assistant(knowledge, sessions)

app = FastAPI(
    title="StudyCo Asistanı",
    version="1.0.0",
    description="Kural tabanlı yardım asistanı. Yapay zekâ API'si kullanmaz, veritabanına bağlanmaz, "
    "kullanıcı verisi saklamaz ve hiçbir işlem yapmaz; sadece bilgi verir ve ilgili ekrana yönlendirir.",
)

# Mobil uygulama için gerekmez; tarayıcıdan (ör. Flutter web) denemek isteyenler için açık.
# Kimlik bilgisi (cookie) kabul edilmediği için güvenlidir.
app.add_middleware(CORSMiddleware, allow_origins=["*"], allow_methods=["GET", "POST"], allow_headers=["*"])


@app.get("/", tags=["genel"])
def root() -> dict:
    return {"service": "StudyCo Asistanı", "status": "ok", "docs": "/docs"}


@app.get("/health", tags=["genel"])
def health() -> dict:
    return {"status": "ok", "questions": len(knowledge.questions), "categories": len(knowledge.categories)}


@app.get("/faq", response_model=MenuResponse, tags=["menü"])
def faq_menu() -> MenuResponse:
    """Sohbet ekranı açıldığında gösterilecek karşılama mesajı ve ana konu kutuları."""
    return assistant.menu()


@app.get("/faq/categories/{category_id}", response_model=CategoryDetail, tags=["menü"])
def faq_category(category_id: str) -> CategoryDetail:
    """Bir ana konuya dokunulduğunda o konunun soru kutuları."""
    detail = assistant.category(category_id)
    if detail is None:
        raise HTTPException(status_code=404, detail="Böyle bir konu yok.")
    return detail


@app.get("/faq/questions/{question_id}", response_model=ChatResponse, tags=["menü"])
def faq_question(question_id: str) -> ChatResponse:
    """Bir soru kutusuna dokunulduğunda cevap, yönlendirme butonu ve ilgili öneriler."""
    answer = assistant.question(question_id)
    if answer is None:
        raise HTTPException(status_code=404, detail="Böyle bir soru yok.")
    return answer


@app.post("/chat", response_model=ChatResponse, tags=["sohbet"])
def chat(request: ChatRequest) -> ChatResponse:
    """Kullanıcının kendi yazdığı mesaja cevap verir."""
    return assistant.chat(request.message, request.session_id)
