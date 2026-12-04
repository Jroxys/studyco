"""Simülasyon testi: 568 gerçekçi kullanıcı cümlesiyle asistanın isabetini ölçer.

Cümleler (tests/data/simulation.json) eşleştirme kurallarını ve örnek cümleleri (data/examples.json)
hiç görmeyen ayrı bir yazar tarafından, 8 farklı kullanıcı tipi taklit edilerek yazıldı; ayar
yapılırken de kullanılmadı. Bu yüzden buradaki oranlar, gerçek kullanıcılardaki başarının dürüst bir
tahminidir. Çalıştırınca özet tablo yazdırılır:  python -m pytest tests/test_simulation.py -s

Sonuç türleri:
- doğru cevap: Asistan beklenen soruyu cevapladı.
- tek dokunuş: "Şunlardan hangisi?" ya da konu listesinde beklenen soru var.
- yanlış cevap: Asistan emin olup başka bir soruyu cevapladı (en kötü durum; düşük tutulmalı).
"""
import json
from pathlib import Path

from app.main import assistant

DATA = json.loads((Path(__file__).parent / "data" / "simulation.json").read_text(encoding="utf-8"))


def evaluate():
    total = exact = one_tap = wrong = 0
    for qid, phrases in DATA["questions"].items():
        category = assistant.kb.questions[qid].category
        for phrase in phrases:
            total += 1
            r = assistant.chat(phrase)
            options = [s.id for s in r.suggestions]
            if r.question_id == qid:
                exact += 1
            elif r.type == "clarify" and qid in options:
                one_tap += 1
            elif r.type == "category" and r.category_id == category:
                one_tap += 1
            elif r.type in ("answer", "argo") and qid not in options:
                wrong += 1
    return total, exact, one_tap, wrong


def test_questions_are_matched():
    total, exact, one_tap, wrong = evaluate()
    print(
        f"\n{total} cümle | doğru cevap %{100 * exact / total:.1f} | "
        f"tek dokunuşla ulaşılan %{100 * (exact + one_tap) / total:.1f} | yanlış cevap %{100 * wrong / total:.1f}"
    )
    assert exact / total >= 0.62
    assert (exact + one_tap) / total >= 0.78
    assert wrong / total <= 0.10


def test_off_topic_messages_are_not_answered():
    negatives = DATA["negatives"]
    answered = [m for m in negatives if assistant.chat(m).type == "answer"]
    assert len(answered) / len(negatives) <= 0.05, answered


def test_small_talk():
    phrases = [p for group in DATA["smalltalk"].values() for p in group]
    ok = sum(assistant.chat(p).type == "smalltalk" for p in phrases)
    assert ok / len(phrases) >= 0.85
