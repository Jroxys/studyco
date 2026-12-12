# Arama

`SearchScreen`, PostsRepository ilanlarını konu, bölüm, ders, konum ve token üst sınırına göre filtreler; sonuçları ders başlangıç saatine göre sıralar. Ortak ilan ve katalog verileri `posts/` modülünden gelir.

Şu an filtreler istemci belleğindeki snapshot'a uygulanır. Backend entegrasyonunda sunucu filtreleri ve cursor sayfalaması kullanılmalı; API alanları gerçek katalog kimlikleriyle eşlenmelidir. Tarih aralığı filtresi henüz ekranda yoktur.
