"""Metin işleme: Türkçe küçük harfe çevirme, harf sadeleştirme, kelimelere ayırma ve kelime benzerliği.

Java'daki bir "utility" sınıfı gibi düşünebilirsin: durum (state) tutmaz, sadece fonksiyonlar içerir.
"""
from __future__ import annotations

import re
from difflib import SequenceMatcher

# Türkçe karakterleri sadeleştirir: "şifremi" ile "sifremi" aynı kabul edilir.
_FOLD = str.maketrans("çğıöşüâîû", "cgiosuaiu")
# Harf ve rakam dışındaki her şeyi (noktalama, emoji, kesme işareti) boşluğa çevirir.
_NON_WORD = re.compile(r"[^a-z0-9\s]")
# Aynı harfin 3 veya daha fazla tekrarını teke indirir: "selaaaam" -> "selam".
_REPEAT = re.compile(r"(.)\1{2,}")

# Kısa (3 harf ve altı) kelimelerden sonra gelebilecek ekler.
# Kısa kelimelerde "başı uyuyor" kuralı tehlikelidir ("ara" -> "arasında" yanlış eşleşir);
# bu yüzden kısa kelimeler sadece tam hâlleriyle ya da bu listedeki eklerle kabul edilir.
SHORT_SUFFIXES = frozenset(
    """
    i u a e im um in un imi umu ini unu da de ta te dan den tan ten ya ye yi yu yim yum
    ler lar leri lari lerim larim lerimi larimi di du dim dum din dun dik duk ti tu tim tum
    mi mu ma me mak mek yor iyor uyor iyorum uyorum ip up dir dur acak ecek acagim ecegim
    ayim eyim sin sun miyor muyor mam mem madim medim amiyorum emiyorum ar er ir ur arim erim
    irim urum abilir ebilir abilirim ebilirim amam emem iniz unuz imiz umuz
    cem cam ecem acam cegim cagim ecegim acagim
    """.split()
) | {""}


def normalize(text: str) -> str:
    """Mesajı karşılaştırılabilir hâle getirir: 'ŞİFREMİ Unuttum!!' -> 'sifremi unuttum'."""
    text = text.replace("İ", "i").replace("I", "ı").lower()
    text = text.translate(_FOLD)
    text = _NON_WORD.sub(" ", text)
    text = _REPEAT.sub(r"\1", text)
    return " ".join(text.split())


def tokenize(text: str) -> list[str]:
    """Normalleştirilmiş metni kelime listesine çevirir."""
    return normalize(text).split()


def word_similarity(keyword: str, token: str) -> float:
    """Bir anahtar kelimenin, mesajdaki bir kelimeye ne kadar benzediğini 0 ile 1 arasında döndürür.

    Kurallar:
    - Birebir aynıysa 1.
    - Anahtar kelime 4+ harfliyse ve mesajdaki kelime onunla başlıyorsa 1 (Türkçe ekler: ilan -> ilanımı).
    - Anahtar kelime kısaysa sadece bilinen eklerle kabul edilir.
    - 5+ harfli kelimelerde küçük yazım hataları tolere edilir (sifre ~ sifer).
    """
    if token == keyword:
        return 1.0
    if len(keyword) <= 3:
        if token.startswith(keyword) and token[len(keyword):] in SHORT_SUFFIXES:
            return 1.0
        return 0.0
    if token.startswith(keyword):
        return 1.0
    # Mesajdaki kelime anahtar kelimenin biraz kısaltılmış hâli olabilir: "basvur" ~ "basvuru".
    if len(token) >= 4 and keyword.startswith(token) and len(token) >= len(keyword) - 2:
        return 0.9
    # Yazım hatası toleransı: sadece 5+ harfli kelimelerde ve ilk harf aynıysa.
    if len(keyword) >= 5 and len(token) >= 4 and token[0] == keyword[0]:
        best = 0.0
        for length in (len(keyword) - 1, len(keyword), len(keyword) + 1):
            ratio = SequenceMatcher(None, keyword, token[:length]).ratio()
            best = max(best, ratio)
        if best >= 0.8:
            return best
    return 0.0
