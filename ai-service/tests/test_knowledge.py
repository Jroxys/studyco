from app.knowledge import load_knowledge

kb = load_knowledge()


def test_counts():
    assert len(kb.categories) == 11
    assert len(kb.questions) >= 70


def test_every_question_is_reachable_and_complete():
    for q in kb.questions.values():
        assert q.answer.strip(), q.id
        assert len(q.keywords) >= 3, q.id
        assert len(q.related) >= 2, q.id
        assert q.id in kb.categories[q.category].question_ids


def test_contact_email_is_filled_from_one_place():
    from app.main import assistant

    for q in kb.questions.values():
        reply = assistant.question(q.id).reply
        assert "{" not in reply and "}" not in reply, q.id


def test_argo_tiers():
    assert [t[0] for t in kb.argo.tiers] == [1, 3, 5, 7, 9, 11]
