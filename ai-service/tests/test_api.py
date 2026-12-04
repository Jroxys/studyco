from app.argo import tier_message
from app.knowledge import load_knowledge
from app.sessions import SessionStore

kb = load_knowledge()


def test_health(client):
    r = client.get("/health")
    assert r.status_code == 200 and r.json()["status"] == "ok"


def test_menu_lists_all_categories(client):
    body = client.get("/faq").json()
    assert body["welcome"]
    assert len(body["categories"]) == 11
    assert all(c["question_count"] > 0 for c in body["categories"])


def test_category_and_question_navigation(client):
    cat = client.get("/faq/categories/tokenlar").json()
    assert cat["title"] == "Tokenlarım"
    first = cat["questions"][0]["id"]
    ans = client.get(f"/faq/questions/{first}").json()
    assert ans["type"] == "answer" and ans["question_id"] == first
    assert ans["suggestions"]


def test_unknown_ids_return_404(client):
    assert client.get("/faq/categories/yok").status_code == 404
    assert client.get("/faq/questions/yok").status_code == 404


def test_chat_answer_has_action(client):
    body = client.post("/chat", json={"message": "ilan nasıl açarım"}).json()
    assert body["type"] == "answer"
    assert body["question_id"] == "ilan_nasil_acilir"
    assert body["action"]["screen"] == "schedule"
    assert body["action"]["screen_title"] == "Programım"


def test_chat_unknown_shows_menu(client):
    body = client.post("/chat", json={"message": "asdfgh qwerty"}).json()
    assert body["type"] == "menu"
    assert len(body["suggestions"]) == 11


def test_single_topic_word_shows_category(client):
    body = client.post("/chat", json={"message": "jeton"}).json()
    assert body["type"] == "category" and body["category_id"] == "tokenlar"


def test_empty_and_too_long(client):
    assert client.post("/chat", json={"message": "   "}).json()["type"] == "empty"
    assert client.post("/chat", json={"message": "a " * 400}).json()["type"] == "too_long"


def test_invalid_session_id_is_rejected(client):
    r = client.post("/chat", json={"message": "selam", "session_id": "x"})
    assert r.status_code == 422


def test_smalltalk(client):
    assert client.post("/chat", json={"message": "merhaba"}).json()["type"] == "smalltalk"


def test_question_beats_greeting(client):
    body = client.post("/chat", json={"message": "merhaba, şifremi nasıl değiştiririm"}).json()
    assert body["question_id"] == "sifre_degistir"


def test_argo_tiers_progress_and_stick(client):
    sid = "test-argo-session-1"
    replies = [
        client.post("/chat", json={"message": "salak bot", "session_id": sid}).json() for _ in range(14)
    ]
    assert all(r["type"] == "argo" for r in replies)
    expected = [tier_message(n, kb.argo) for n in range(1, 15)]
    assert [r["reply"] for r in replies] == expected
    assert "Sensörlerim" in replies[2]["reply"]  # 3. argo
    assert "kahve tokenlarınla" in replies[10]["reply"]  # 11. argo
    assert replies[13]["reply"] == replies[10]["reply"]  # sonrası hep aynı
    # Argosuz mesajda normal cevap döner ama sayaç sıfırlanmaz.
    normal = client.post("/chat", json={"message": "token nedir", "session_id": sid}).json()
    assert normal["type"] == "answer"
    again = client.post("/chat", json={"message": "aptal", "session_id": sid}).json()
    assert "kahve tokenlarınla" in again["reply"]


def test_argo_with_question_still_answers_below_last_tier(client):
    body = client.post("/chat", json={"message": "lan şifremi nasıl değiştiririm"}).json()
    assert body["type"] == "argo"
    assert body["question_id"] == "sifre_degistir"
    assert "Öz Değerlendirme" in body["reply"]


def test_innocent_words_are_not_argo(client):
    for text in ["malzeme listesi", "götürmek istiyorum", "dersi aldım", "sikayet etmek istiyorum"]:
        assert client.post("/chat", json={"message": text}).json()["type"] != "argo", text


def test_session_expires_after_timeout():
    now = [0.0]
    store = SessionStore(ttl_seconds=15 * 60, clock=lambda: now[0])
    assert store.increment_argo("abcdefgh") == 1
    assert store.increment_argo("abcdefgh") == 2
    now[0] += 15 * 60 + 1
    assert store.argo_count("abcdefgh") == 0
    assert len(store) == 0


def test_session_store_memory_limit():
    store = SessionStore(ttl_seconds=900, max_sessions=3)
    for i in range(10):
        store.increment_argo(f"session-{i:04d}")
    assert len(store) == 3


def test_token_touch_joke_is_in_answer(client):
    body = client.post("/chat", json={"message": "asistan tokenlarıma dokunabilir mi"}).json()
    assert body["question_id"] == "token_dokunur"
    assert "belki de dokunmam gerekiyordur" in body["reply"]


def test_other_services_are_off_topic(client):
    body = client.post("/chat", json={"message": "Instagram şifremi unuttum"}).json()
    assert body["type"] == "smalltalk" and "sadece StudyCo" in body["reply"]


def test_clarify_lists_options(client):
    from app.main import assistant

    r = assistant.chat("onay")
    assert r.type in ("clarify", "category", "answer")
    if r.type == "clarify":
        assert 2 <= len(r.suggestions) <= 3
