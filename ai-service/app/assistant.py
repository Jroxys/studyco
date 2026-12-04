"""Asistanın karar mantığı: gelen mesaja hangi tür cevabın verileceğini seçer.

Karar sırası:
1. Boş veya çok uzun mesaj -> uyarı + ana menü.
2. Argo varsa -> kademeli laf sokma (11. argodan sonra sadece menü).
   Başka bir uygulama/kurum adı geçiyorsa (Instagram, KPSS...) -> "sadece StudyCo hakkında yardımcı olabilirim".
3. Mesaj tek bir konu kelimesiyse ("token") -> o konunun soru listesi.
4. Bir soru eşik puanını geçtiyse -> cevap + yönlendirme butonu + ilgili öneriler.
   İlk iki aday çok yakınsa -> "Şunlardan hangisini soruyorsun?" + en iyi 2-3 soru.
5. Selam / teşekkür gibi sohbet cümlesiyse -> kısa sohbet cevabı.
6. Konu tahmin edilebiliyorsa -> "Şunlardan biri mi?" + o konunun soruları.
7. Hiçbiri değilse -> "Anlayamadım" + ana menü. Asistan asla cevap uydurmaz.
"""
from __future__ import annotations

from typing import Optional

from .argo import contains_argo, tier_message
from .knowledge import Knowledge, Question
from .matcher import Matcher, MatchResult
from .schemas import (
    ActionOut,
    CategoryDetail,
    CategoryOut,
    ChatResponse,
    MenuResponse,
    Suggestion,
)
from .sessions import SessionStore
from .text import tokenize, word_similarity


class Assistant:
    def __init__(self, knowledge: Knowledge, sessions: SessionStore):
        self.kb = knowledge
        self.sessions = sessions
        self.matcher = Matcher(knowledge)
        s = knowledge.settings
        self.min_question_score = float(s["min_question_score"])
        self.min_category_score = float(s["min_category_score"])
        self.max_length = int(s["max_message_length"])
        self.related_count = int(s["related_count"])
        self.clarify_ratio = float(s["clarify_ratio"])
        self.min_smalltalk_score = float(s["min_smalltalk_score"])

    # ---- Yardımcılar -------------------------------------------------------------------------

    def _fill(self, text: str) -> str:
        return text.replace("{iletisim_eposta}", self.kb.contact_email)

    def _menu_suggestions(self) -> list[Suggestion]:
        return [Suggestion(type="category", id=c.id, title=c.title) for c in self.kb.categories.values()]

    def _question_suggestion(self, qid: str) -> Suggestion:
        return Suggestion(type="question", id=qid, title=self.kb.questions[qid].title)

    def _answer(self, q: Question, runner_up: Optional[str] = None, prefix: str = "") -> ChatResponse:
        ids: list[str] = []
        if runner_up and runner_up != q.id:
            ids.append(runner_up)
        for rid in q.related:
            if rid not in ids and rid != q.id:
                ids.append(rid)
        ids = ids[: self.related_count + (1 if runner_up else 0)]
        action = None
        if q.action:
            action = ActionOut(screen=q.action.screen, screen_title=q.action.screen_title, label=q.action.label)
        return ChatResponse(
            type="answer",
            reply=prefix + self._fill(q.answer),
            question_id=q.id,
            category_id=q.category,
            action=action,
            suggestions_title=self.kb.messages["related_title"],
            suggestions=[self._question_suggestion(i) for i in ids],
        )

    def _category(self, cid: str, guess: bool) -> ChatResponse:
        cat = self.kb.categories[cid]
        template = self.kb.messages["category_guess" if guess else "category_intro"]
        return ChatResponse(
            type="category",
            reply=template.replace("{kategori}", cat.title),
            category_id=cid,
            suggestions=[self._question_suggestion(q) for q in cat.question_ids],
        )

    def _menu(self, reply: str, type_: str = "menu") -> ChatResponse:
        return ChatResponse(type=type_, reply=reply, suggestions=self._menu_suggestions())

    def _single_word_category(self, result: MatchResult) -> Optional[str]:
        """Mesaj tek bir kelimeyse ve bu bir konu adıysa ("token", "mesaj") o konuyu döndürür."""
        if len(result.words) != 1:
            return None
        # Kelimenin kendisi ve eş anlamlı karşılıkları ("jeton" -> "token") birlikte denenir.
        index = next(i for i, (_, w) in enumerate(result.tokens) if w == result.words[0])
        position = result.tokens[index][0]
        candidates = {w for p, w in result.tokens if abs(p - position) < 0.5}
        for cat in self.kb.categories.values():
            for kw in cat.keywords:
                if len(kw.words) != 1 or kw.weight < 2:
                    continue
                if any(word_similarity(kw.words[0], w) >= 0.9 for w in candidates):
                    return cat.id
        return None

    def _mentions_other_service(self, words: list[str]) -> bool:
        """Mesaj başka bir uygulama/kurumdan söz ediyorsa ("Instagram şifremi unuttum") True döner."""
        if any(w.startswith("studyco") for w in words):
            return False
        for name in self.kb.other_services:
            for i in range(len(words) - len(name) + 1):
                if all(word_similarity(n, w) == 1.0 for n, w in zip(name, words[i : i + len(name)])):
                    return True
        return False

    def _decide(self, result: MatchResult) -> ChatResponse:
        if self._mentions_other_service(result.words):
            st = next((s for s in self.kb.small_talk if s.id == "konu_disi"), None)
            if st:
                return ChatResponse(type="smalltalk", reply=st.answer, suggestions=self._menu_suggestions())
        cid = self._single_word_category(result)
        if cid:
            return self._category(cid, guess=False)

        top = result.questions[0]
        if top.score >= self.min_question_score:
            runner = result.questions[1]
            if runner.score >= self.clarify_ratio * top.score:
                # İki aday birbirine çok yakın: tahmin etmek yerine kullanıcıya sor.
                options = [s.id for s in result.questions[:3] if s.score >= self.clarify_ratio * top.score]
                return ChatResponse(
                    type="clarify",
                    reply=self.kb.messages["clarify"],
                    category_id=self.kb.questions[top.id].category,
                    suggestions=[self._question_suggestion(i) for i in options],
                )
            return self._answer(self.kb.questions[top.id])

        if result.small_talk and result.small_talk.score >= self.min_smalltalk_score:
            st = next(s for s in self.kb.small_talk if s.id == result.small_talk.id)
            return ChatResponse(type="smalltalk", reply=st.answer, suggestions=self._menu_suggestions())

        cat = result.categories[0]
        if cat.score >= self.min_category_score:
            return self._category(cat.id, guess=True)

        return self._menu(self.kb.messages["unknown"])

    # ---- Dışarıya açık metotlar ------------------------------------------------------------------

    def menu(self) -> MenuResponse:
        return MenuResponse(
            welcome=self.kb.messages["welcome"],
            categories=[
                CategoryOut(id=c.id, title=c.title, question_count=len(c.question_ids))
                for c in self.kb.categories.values()
            ],
        )

    def category(self, cid: str) -> Optional[CategoryDetail]:
        cat = self.kb.categories.get(cid)
        if cat is None:
            return None
        return CategoryDetail(
            id=cat.id,
            title=cat.title,
            intro=self.kb.messages["category_intro"].replace("{kategori}", cat.title),
            questions=[self._question_suggestion(q) for q in cat.question_ids],
        )

    def question(self, qid: str) -> Optional[ChatResponse]:
        q = self.kb.questions.get(qid)
        return self._answer(q) if q else None

    def chat(self, message: str, session_id: Optional[str] = None) -> ChatResponse:
        text = message.strip()
        if not text or not tokenize(text):
            return self._menu(self.kb.messages["empty"], "empty")
        if len(text) > self.max_length:
            return self._menu(self.kb.messages["too_long"], "too_long")

        result = self.matcher.match(text)
        words = [w for _, w in result.tokens]

        if contains_argo(words, self.kb.argo):
            count = self.sessions.increment_argo(session_id) if session_id else 1
            message_ = tier_message(count, self.kb.argo)
            if count >= self.kb.argo.tiers[-1][0]:
                return self._menu(message_, "argo")
            decided = self._decide(result)
            if decided.type == "answer":
                decided.reply = message_ + "\n\n" + decided.reply
                decided.type = "argo"
                return decided
            return self._menu(message_, "argo")

        if session_id:
            self.sessions.touch(session_id)
        return self._decide(result)
