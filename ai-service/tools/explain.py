"""Bir mesajın nasıl puanlandığını gösterir (anahtar kelime ayarlarken kullanılır).

Kullanım (ai-service klasöründe):  python -m tools.explain "sifremi unuttum"
"""
import sys

from app.main import assistant
from app.matcher import _phrase_similarity


def explain(message: str, top: int = 5) -> None:
    result = assistant.matcher.match(message)
    print("Kelimeler:", [w for _, w in result.tokens])
    for s in result.questions[:top]:
        q = assistant.kb.questions[s.id]
        hits = []
        for kw in q.keywords:
            sim = _phrase_similarity(kw.words, result.tokens)
            if sim:
                hits.append(f"{' '.join(kw.words)}={kw.weight * sim:.1f}")
        print(f"  {s.score:5.1f}  {s.id:28} {', '.join(hits)}")
    response = assistant.chat(message)
    print("Sonuç:", response.type, response.question_id or response.category_id or "")


if __name__ == "__main__":
    explain(" ".join(sys.argv[1:]))
