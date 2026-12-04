"""Bilgi dosyasını (data/faq.json) okur, kontrol eder ve eşleştirmeye hazır hâle getirir.

Program açılırken bir kez çalışır. Dosyada hatalı bir kayıt varsa (olmayan bir soruya bağlantı,
tanımsız bir ekran vb.) sunucu hiç başlamaz ve hatanın yerini söyler; böylece hata canlıya taşınmaz.
"""
from __future__ import annotations

import json
from dataclasses import dataclass, field
from pathlib import Path
from typing import Optional

from .text import normalize

DEFAULT_PATH = Path(__file__).resolve().parent.parent / "data" / "faq.json"
EXAMPLES_FILE = "examples.json"  # aynı klasörde; soru id -> örnek kullanıcı cümleleri

# Başlıklardan otomatik anahtar kelime çıkarırken atlanan, anlam taşımayan kelimeler.
STOPWORDS = frozenset(
    normalize(
        """
        ne nedir nasil neden niye nerede nereden nereye hangi kac kim kime bir bu su o ve ile icin
        de da ki mi mu miyim miyiz misin mudur midir ben benim bana beni sen senin ya veya ama
        olur olursa ise yaparim ederim gorurum alabilir miyim edebilir ederim yapabilir zaman
        ikimiz demek ne kadar gibi icinde
        """
    ).split()
)


class KnowledgeError(ValueError):
    """Bilgi dosyasında tutarsızlık bulunduğunda fırlatılır."""


@dataclass(frozen=True)
class Keyword:
    words: tuple[str, ...]
    weight: float


@dataclass(frozen=True)
class Action:
    screen: str
    screen_title: str
    label: str


@dataclass
class Question:
    id: str
    category: str
    title: str
    answer: str
    action: Optional[Action]
    keywords: list[Keyword]
    related: list[str]
    examples: list[str] = field(default_factory=list)


@dataclass
class Category:
    id: str
    title: str
    keywords: list[Keyword]
    question_ids: list[str] = field(default_factory=list)


@dataclass
class SmallTalk:
    id: str
    answer: str
    keywords: list[Keyword]


@dataclass
class ArgoConfig:
    exact: frozenset[str]
    prefixes: tuple[str, ...]
    tiers: list[tuple[int, str]]  # (min_count, message), artan sırada


@dataclass
class Knowledge:
    settings: dict
    messages: dict
    screens: dict
    contact_email: str
    synonyms: dict[str, list[tuple[str, ...]]]  # kanonik kelime -> eş anlamlıların kelime dizileri
    categories: dict[str, Category]
    questions: dict[str, Question]
    small_talk: list[SmallTalk]
    argo: ArgoConfig
    other_services: list[tuple[str, ...]] = field(default_factory=list)


def _keywords(raw: dict, where: str) -> list[Keyword]:
    result = []
    for phrase, weight in raw.items():
        words = tuple(normalize(phrase).split())
        if not words:
            raise KnowledgeError(f"{where}: boş anahtar kelime")
        if not isinstance(weight, (int, float)) or weight <= 0:
            raise KnowledgeError(f"{where}: '{phrase}' için ağırlık pozitif sayı olmalı")
        result.append(Keyword(words, float(weight)))
    return result


def _title_keywords(title: str, existing: list[Keyword]) -> list[Keyword]:
    """Soru başlığındaki anlamlı kelimeleri 1 puanlık ek anahtar kelime olarak ekler."""
    known = {kw.words for kw in existing}
    extra = []
    for word in normalize(title).split():
        if len(word) >= 4 and word not in STOPWORDS and (word,) not in known:
            extra.append(Keyword((word,), 1.0))
            known.add((word,))
    return extra


def _apply_rarity_weights(questions: dict[str, "Question"]) -> None:
    """Çok sayıda soruda geçen tek kelimelik anahtar kelimelerin ağırlığını düşürür.

    "token" kelimesi 10 farklı soruda geçiyorsa tek başına hangi sorunun sorulduğunu söylemez.
    Ağırlık, kelimenin geçtiği soru sayısının kareköküne bölünür (bilgi erişimindeki IDF fikri).
    Çok kelimeli ifadeler ("ders saati ekle") zaten ayırt edicidir; onlara dokunulmaz.
    """
    frequency: dict[str, int] = {}
    for q in questions.values():
        for word in {kw.words[0] for kw in q.keywords if len(kw.words) == 1}:
            frequency[word] = frequency.get(word, 0) + 1
    for q in questions.values():
        q.keywords = [
            Keyword(kw.words, kw.weight / (frequency[kw.words[0]] ** 0.5)) if len(kw.words) == 1 else kw
            for kw in q.keywords
        ]


def load_knowledge(path: Path = DEFAULT_PATH) -> Knowledge:
    with open(path, encoding="utf-8") as f:
        data = json.load(f)

    screens = data["screens"]
    categories: dict[str, Category] = {}
    for raw in data["categories"]:
        cid = raw["id"]
        if cid in categories:
            raise KnowledgeError(f"Aynı kategori iki kez tanımlanmış: {cid}")
        kws = _keywords(raw.get("keywords", {}), f"kategori {cid}")
        kws += _title_keywords(raw["title"], kws)
        categories[cid] = Category(cid, raw["title"], kws)

    questions: dict[str, Question] = {}
    for raw in data["questions"]:
        qid = raw["id"]
        if qid in questions:
            raise KnowledgeError(f"Aynı soru iki kez tanımlanmış: {qid}")
        if raw["category"] not in categories:
            raise KnowledgeError(f"{qid}: tanımsız kategori '{raw['category']}'")
        action = None
        if raw.get("action"):
            screen = raw["action"]["screen"]
            if screen not in screens:
                raise KnowledgeError(f"{qid}: tanımsız ekran '{screen}'")
            action = Action(screen, screens[screen], raw["action"]["label"])
        kws = _keywords(raw["keywords"], f"soru {qid}")
        kws += _title_keywords(raw["title"], kws)
        questions[qid] = Question(
            id=qid,
            category=raw["category"],
            title=raw["title"],
            answer=raw["answer"],
            action=action,
            keywords=kws,
            related=list(raw.get("related", [])),
        )
        categories[raw["category"]].question_ids.append(qid)

    _apply_rarity_weights(questions)

    examples_path = Path(path).parent / EXAMPLES_FILE
    if examples_path.exists():
        with open(examples_path, encoding="utf-8") as f:
            for qid, phrases in json.load(f).items():
                if qid not in questions:
                    raise KnowledgeError(f"{EXAMPLES_FILE}: tanımsız soru '{qid}'")
                questions[qid].examples = list(phrases)

    for q in questions.values():
        for rid in q.related:
            if rid not in questions:
                raise KnowledgeError(f"{q.id}: 'related' içinde tanımsız soru '{rid}'")
            if rid == q.id:
                raise KnowledgeError(f"{q.id}: soru kendisine bağlanmış")
    for c in categories.values():
        if not c.question_ids:
            raise KnowledgeError(f"Kategori boş: {c.id}")

    synonyms: dict[str, list[tuple[str, ...]]] = {}
    for canonical, variants in data.get("synonyms", {}).items():
        synonyms[normalize(canonical)] = [tuple(normalize(v).split()) for v in variants if normalize(v)]

    small_talk = [
        SmallTalk(raw["id"], raw["answer"], _keywords(raw["keywords"], f"sohbet {raw['id']}"))
        for raw in data.get("small_talk", [])
    ]

    argo_raw = data["argo"]
    tiers = sorted((int(t["min_count"]), t["message"]) for t in argo_raw["tiers"])
    if not tiers or tiers[0][0] != 1:
        raise KnowledgeError("argo: ilk kademe min_count=1 olmalı")
    argo = ArgoConfig(
        exact=frozenset(normalize(w) for w in argo_raw["exact"]),
        prefixes=tuple(normalize(w) for w in argo_raw["prefix"]),
        tiers=tiers,
    )

    return Knowledge(
        settings=data["settings"],
        messages=data["messages"],
        screens=screens,
        contact_email=data["meta"]["contact_email"],
        synonyms=synonyms,
        categories=categories,
        questions=questions,
        small_talk=small_talk,
        argo=argo,
        other_services=[tuple(normalize(w).split()) for w in data.get("other_services", {}).get("words", [])],
    )
