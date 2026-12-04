"""İstek ve cevap şemaları (Pydantic).

Pydantic, Python'a Java'daki gibi tip denetimi getirir: gelen JSON bu sınıflara uymuyorsa FastAPI
isteği otomatik olarak 422 hatasıyla reddeder. Ayrıca /docs sayfasındaki dokümantasyon buradan üretilir.
"""
from __future__ import annotations

from typing import List, Literal, Optional

from pydantic import BaseModel, Field

ResponseType = Literal["answer", "clarify", "category", "menu", "smalltalk", "argo", "too_long", "empty"]


class ChatRequest(BaseModel):
    message: str = Field(..., max_length=5000, description="Kullanıcının yazdığı mesaj")
    session_id: Optional[str] = Field(
        None,
        pattern=r"^[A-Za-z0-9_-]{8,64}$",
        description="Sohbet penceresi açılınca istemcinin ürettiği rastgele numara (isteğe bağlı). "
        "Kişiyi tanımlamaz; sadece argo sayacı için kullanılır, 15 dakika sessizlikte silinir.",
    )


class ActionOut(BaseModel):
    screen: str = Field(..., description="Uygulamadaki hedef ekranın anahtarı, ör. 'schedule'")
    screen_title: str = Field(..., description="Ekranın uygulamadaki adı, ör. 'Programım'")
    label: str = Field(..., description="Butonda yazacak metin")


class Suggestion(BaseModel):
    type: Literal["question", "category"]
    id: str
    title: str


class ChatResponse(BaseModel):
    type: ResponseType
    reply: str
    question_id: Optional[str] = None
    category_id: Optional[str] = None
    action: Optional[ActionOut] = None
    suggestions_title: Optional[str] = None
    suggestions: List[Suggestion] = []


class CategoryOut(BaseModel):
    id: str
    title: str
    question_count: int


class MenuResponse(BaseModel):
    welcome: str
    categories: List[CategoryOut]


class CategoryDetail(BaseModel):
    id: str
    title: str
    intro: str
    questions: List[Suggestion]
