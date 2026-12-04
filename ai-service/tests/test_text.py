from app.text import normalize, word_similarity


def test_normalize_turkish_characters_and_punctuation():
    assert normalize("ŞİFREMİ Unuttum!!") == "sifremi unuttum"
    assert normalize("İlanımı nasıl silerim?") == "ilanimi nasil silerim"
    assert normalize("StudyCo'da   token") == "studyco da token"
    assert normalize("selaaaam 👋") == "selam"


def test_suffixes_are_tolerated_for_long_words():
    assert word_similarity("ilan", "ilanimi") == 1.0
    assert word_similarity("basvuru", "basvurularim") == 1.0


def test_short_words_do_not_match_unrelated_words():
    assert word_similarity("ara", "aradim") == 1.0
    assert word_similarity("ara", "arasinda") == 0.0
    assert word_similarity("bul", "bulusma") == 0.0
    assert word_similarity("yer", "yerine") == 0.0


def test_typos_are_tolerated():
    assert word_similarity("sifre", "sifer") >= 0.8
    assert word_similarity("degerlendirme", "degerlendrme") >= 0.8
    assert word_similarity("ilan", "alan") == 0.0  # 4 harfte yazım hatası kabul edilmez
