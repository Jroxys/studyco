"""Argo tespiti ve kademeli cevap seçimi.

Kelime listesi yalnızca tespit içindir; asistan bu kelimeleri hiçbir zaman kullanmaz.
"""
from __future__ import annotations

from .knowledge import ArgoConfig


def contains_argo(words: list[str], config: ArgoConfig) -> bool:
    """Normalleştirilmiş kelimelerden biri argo listesinde varsa True döner.

    'exact' listesindeki kelimeler sadece tam kelime olarak eşleşir ("mal" -> "malzeme" eşleşmez).
    'prefix' listesindekiler kelimenin başında aranır ("salak" -> "salaksın" eşleşir).
    """
    for w in words:
        if w in config.exact:
            return True
        if any(w.startswith(p) for p in config.prefixes):
            return True
    return False


def tier_message(count: int, config: ArgoConfig) -> str:
    """Oturumdaki argo sayısına göre gösterilecek mesajı seçer.

    - Son kademe (11) ve sonrası: her seferinde son kademe mesajı.
    - Tam olarak bir kademe eşiğine (3, 5, 7, 9) gelindiyse: o kademenin mesajı.
    - Aradaki sayılarda: ilk mesaj.
    """
    last_min, last_msg = config.tiers[-1]
    if count >= last_min:
        return last_msg
    for min_count, message in config.tiers:
        if count == min_count:
            return message
    return config.tiers[0][1]
