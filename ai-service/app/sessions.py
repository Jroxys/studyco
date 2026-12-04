"""Geçici oturum hafızası.

Sadece sohbet başına bir sayı (argo sayacı) ve son mesaj zamanı tutulur. Mesaj metni, kullanıcı adı
veya kimliği SAKLANMAZ. Her şey programın belleğinde (RAM) durur; dosyaya veya veritabanına yazılmaz.

Java karşılığı: ConcurrentHashMap<String, Session> gibi bir yapı. Burada sıradan bir sözlük (dict)
ve onu aynı anda tek bir isteğin değiştirmesini sağlayan bir kilit (Lock) kullanıyoruz.
"""
from __future__ import annotations

import threading
import time
from collections import OrderedDict
from typing import Callable


class SessionStore:
    def __init__(
        self,
        ttl_seconds: float,
        max_sessions: int = 10_000,
        clock: Callable[[], float] = time.monotonic,
    ):
        self.ttl = ttl_seconds
        self.max_sessions = max_sessions
        self._clock = clock
        self._lock = threading.Lock()
        # session_id -> (argo_sayısı, son_görülme_zamanı). OrderedDict en eskiyi bulmayı kolaylaştırır.
        self._data: "OrderedDict[str, tuple[int, float]]" = OrderedDict()

    def _purge(self, now: float) -> None:
        """15 dakikadır sessiz olan oturumları siler. En eskiler başta olduğu için ilk canlıda durur."""
        while self._data:
            sid, (_, last_seen) = next(iter(self._data.items()))
            if now - last_seen <= self.ttl:
                break
            del self._data[sid]

    def increment_argo(self, session_id: str) -> int:
        """Oturumun argo sayacını bir artırır ve yeni değeri döndürür."""
        with self._lock:
            now = self._clock()
            self._purge(now)
            count, _ = self._data.pop(session_id, (0, now))
            count += 1
            self._data[session_id] = (count, now)  # sona ekle = en yeni
            while len(self._data) > self.max_sessions:
                self._data.popitem(last=False)  # bellek sınırı: en eski oturumu at
            return count

    def touch(self, session_id: str) -> None:
        """Argosuz mesajda sadece son görülme zamanını yeniler (sayaç sıfırlanmaz)."""
        with self._lock:
            now = self._clock()
            self._purge(now)
            if session_id in self._data:
                count, _ = self._data.pop(session_id)
                self._data[session_id] = (count, now)

    def argo_count(self, session_id: str) -> int:
        with self._lock:
            self._purge(self._clock())
            return self._data.get(session_id, (0, 0.0))[0]

    def __len__(self) -> int:
        with self._lock:
            self._purge(self._clock())
            return len(self._data)
