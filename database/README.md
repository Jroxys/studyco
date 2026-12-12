# StudyCo Veritabanı

PostgreSQL şeması ve migration'lar; Flutter veritabanına bağlanmaz, yalnız backend bağlanır. Mimari kararlar için `docs/RAPOR.md`'ye bakın.

## Gereksinim ve kurulum

PostgreSQL 13+ (16'da test edildi), `psql` ve `createdb` gerekir. `database/` dizininde:

```bash
bash scripts/setup_db.sh       # studyco veritabanını oluşturur/günceller
psql -d studyco -f seeds/load_catalog.sql
bash scripts/run_tests.sh      # geçici test veritabanında çalışır
```

Bağlantı `PGHOST`, `PGPORT`, `PGUSER` ve `PGPASSWORD` ortam değişkenlerinden alınır. `setup_db.sh` mevcut veritabanını silmez. Migration durumunu `bash scripts/migrate.sh status` ile görün. Geri alma veri siler; migration kullanımını önce gözden geçirin.

## Tasarım özeti

- Bakiye işlemleri append-only ledger ile izlenir.
- Ders kabulü, onay ve token aktarımı atomik SQL fonksiyonlarıyla yürütülür; tablolar elle güncellenmez.
- Süresi dolan onay ve talepler için backend'in `process_expired_confirmations()` ve `expire_stale_requests()` işlerini çalıştırması gerekir.
- Sorgular parametreli olmalı; parolalar Argon2id, doğrulama kodları HMAC-SHA256 ile korunur.

Migration'lar `migrations/up/`, geri alma dosyaları `migrations/down/`, katalog CSV'leri `seeds/data/`, şema ve sözlük belgeleri `docs/` altındadır. Ders ve konum katalogları başlangıçta boş gelir; CSV verilerini yüklemek için seed komutunu çalıştırın.
