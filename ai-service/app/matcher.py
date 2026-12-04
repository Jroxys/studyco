"""Eşleştirme: kullanıcı mesajını puanlayıp en uygun soruyu bulur.

Yöntem:
1. Mesaj normalleştirilip kelimelere ayrılır.
2. Eş anlamlılar eklenir: "jeton" yazıldıysa aynı konuma "token" da eklenir.
3. Her sorunun ağırlıklı anahtar kelimeleri mesajda aranır; bulunanların ağırlıkları toplanır.
   Çok kelimeli anahtar kelimelerde (ör. "ders saati ekle") kelimelerin birbirine yakın olması gerekir.
4. En yüksek puanlı soru, eşik değerini geçerse cevap olarak seçilir.
"""
from __future__ import annotations

import math
from collections import Counter
from dataclasses import dataclass
from itertools import product
from typing import Optional

from .knowledge import STOPWORDS, Keyword, Knowledge
from .text import normalize, tokenize, word_similarity

# Mesaj içindeki bir kelime: (konum, kelime). Eş anlamlılar aynı konuma eklenir.
Token = tuple[float, str]


@dataclass
class Scored:
    id: str
    score: float


@dataclass
class MatchResult:
    tokens: list[Token]
    words: list[str]
    content_words: list[str]
    questions: list[Scored]  # puana göre azalan sırada
    categories: list[Scored]
    small_talk: Optional[Scored]


def _phrase_similarity(words: tuple[str, ...], tokens: list[Token]) -> float:
    """Anahtar kelime dizisinin mesajda geçme derecesi (0..1). Kelimeler birbirine yakın olmalı."""
    candidates = []
    for word in words:
        options = []
        for pos, tok in tokens:
            sim = word_similarity(word, tok)
            if sim > 0:
                options.append((pos, sim))
        if not options:
            return 0.0
        # En iyi birkaç adayı tutmak yeterli; kombinasyon sayısı küçük kalır.
        options.sort(key=lambda o: -o[1])
        candidates.append(options[:4])

    if len(words) == 1:
        return candidates[0][0][1]

    best = 0.0
    window = len(words) + 2
    for combo in product(*candidates):
        positions = [p for p, _ in combo]
        if max(positions) - min(positions) > window:
            continue
        sim = min(s for _, s in combo)
        best = max(best, sim)
    return best


def _score(keywords: list[Keyword], tokens: list[Token]) -> float:
    return sum(kw.weight * _phrase_similarity(kw.words, tokens) for kw in keywords)


def stem(word: str) -> str:
    """Kaba Türkçe kök: kelimenin ilk 5 harfi ("silinemedi" -> "silin", "basvurum" -> "basvu")."""
    return word[:5]


def features(words: list[str]) -> Counter:
    """Benzerlik için özellikler: kelime kökleri + harf üçlüleri.

    Harf üçlüleri ("tokn" -> " to", "tok", "okn", "kn ") yazım hatalarına ve Türkçe eklere karşı
    dayanıklıdır: "tokn" ile "token" birçok üçlüyü paylaşır.
    """
    bag: Counter = Counter()
    for w in words:
        if w in STOPWORDS or len(w) < 3:
            continue
        bag["w:" + stem(w)] += 1
        padded = f" {w} "
        for i in range(len(padded) - 2):
            bag[padded[i : i + 3]] += 0.5
    return bag


# Puan katkı katsayıları: cevap metniyle benzerlik ve en benzer örnek cümle.
TEXT_WEIGHT = 4.0
EXAMPLE_WEIGHT = 4.0


class Matcher:
    def __init__(self, knowledge: Knowledge):
        self.kb = knowledge
        self._build_index()

    def _build_index(self) -> None:
        """Her soru için (1) başlık+cevap+anahtar kelime metni ve (2) örnek cümleler vektörlenir (TF-IDF)."""
        docs: dict[str, Counter] = {}
        examples: dict[str, list[Counter]] = {}
        for q in self.kb.questions.values():
            words = normalize(q.title).split() * 2 + normalize(q.answer).split()
            for kw in q.keywords:
                words += list(kw.words) * 2
            docs[q.id] = features([w for _, w in self.expand(words)])
            examples[q.id] = [
                features([w for _, w in self.expand(normalize(e).split())]) for e in q.examples
            ]
        all_bags = list(docs.values()) + [b for bags in examples.values() for b in bags]
        n = len(all_bags)
        df = Counter(term for bag in all_bags for term in bag)
        self._idf = {term: math.log(1 + n / count) for term, count in df.items()}
        self._docs = {qid: self._vector(bag) for qid, bag in docs.items()}
        self._examples = {qid: [self._vector(b) for b in bags] for qid, bags in examples.items()}

    def _vector(self, bag: Counter) -> dict[str, float]:
        vec = {t: (1 + math.log(1 + c)) * self._idf.get(t, 0.0) for t, c in bag.items()}
        norm = math.sqrt(sum(v * v for v in vec.values())) or 1.0
        return {t: v / norm for t, v in vec.items()}

    @staticmethod
    def _cosine(a: dict[str, float], b: dict[str, float]) -> float:
        if len(a) > len(b):
            a, b = b, a
        return sum(v * b.get(t, 0.0) for t, v in a.items())

    def similarities(self, words: list[str]) -> tuple[dict[str, float], dict[str, float]]:
        message = self._vector(features(words))
        doc = {qid: self._cosine(message, vec) for qid, vec in self._docs.items()}
        example = {
            qid: max((self._cosine(message, vec) for vec in vecs), default=0.0)
            for qid, vecs in self._examples.items()
        }
        return doc, example

    def expand(self, words: list[str]) -> list[Token]:
        """Mesaj kelimelerine eş anlamlıların kanonik hâllerini ekler."""
        tokens: list[Token] = [(float(i), w) for i, w in enumerate(words)]
        extra: list[Token] = []
        for canonical, variants in self.kb.synonyms.items():
            canon_words = canonical.split()
            for variant in variants:
                for i in range(len(words) - len(variant) + 1):
                    window = words[i : i + len(variant)]
                    if all(word_similarity(v, w) == 1.0 for v, w in zip(variant, window)):
                        for j, cw in enumerate(canon_words):
                            extra.append((i + j * 0.01, cw))
        return tokens + extra

    def match(self, message: str) -> MatchResult:
        words = tokenize(message)
        tokens = self.expand(words)
        content_words = [w for w in words if w not in STOPWORDS]

        doc_sim, example_sim = self.similarities([w for _, w in tokens])
        questions = [
            Scored(
                q.id,
                _score(q.keywords, tokens) + TEXT_WEIGHT * doc_sim[q.id] + EXAMPLE_WEIGHT * example_sim[q.id],
            )
            for q in self.kb.questions.values()
        ]
        questions.sort(key=lambda s: -s.score)

        best_in_category: dict[str, float] = {}
        for s in questions:
            cat = self.kb.questions[s.id].category
            best_in_category[cat] = max(best_in_category.get(cat, 0.0), s.score)
        categories = [
            Scored(c.id, _score(c.keywords, tokens) + 0.5 * best_in_category.get(c.id, 0.0))
            for c in self.kb.categories.values()
        ]
        categories.sort(key=lambda s: -s.score)

        small = None
        for st in self.kb.small_talk:
            sc = _score(st.keywords, tokens)
            if sc > 0 and (small is None or sc > small.score):
                small = Scored(st.id, sc)

        return MatchResult(tokens, words, content_words, questions, categories, small)
