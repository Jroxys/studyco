# İlanlar

İlan modeli `models/`, repository sözleşmesi `domain/`, veri kaynakları `data/`, ortak kart ve konum bileşenleri `widgets/`, oluşturma ve detay ekranları `screens/` altındadır. Ekranlar repository'yi app katmanından alır; uzak API adaptörü `data/remote_posts_repository.dart` içindedir.

Başvuru akışı ilan repository'sinin ApplicationsRepository kaynağını kullanır. Konum ve bölüm/ders seçenekleri ortak katalog scope'larından sağlanır. Entegrasyon ayrıntıları: [İlanlarım](MY_POSTS_INTEGRATION.md) ve [Başvurular](../applications/APPLICATIONS_INTEGRATION.md).
