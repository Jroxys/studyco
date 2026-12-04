# StudyCo

Üniversite içi, token (kahve) ekonomili birebir ders eşleştirme uygulaması.

| Klasör | İçerik |
| --- | --- |
| [`database/`](database/README.md) | PostgreSQL şeması, migration'lar, katalog verisi ve SQL testleri |
| [`backend/`](backend/README.md) | Node.js + TypeScript + Fastify REST API (`/api/v1`) |
| [`mobile/studyco_mobile/`](mobile/studyco_mobile/README.md) | Flutter istemcisi |
| [`ai-service/`](ai-service/README.md) | Yardım servisi: hazır konu ve soru-cevaplar (Python + FastAPI) |

Akış: **Flutter → REST API → PostgreSQL.** Mobil uygulama veritabanına doğrudan bağlanmaz.
Uygulamadaki **Yardım** ekranı ayrıca `ai-service`'e (port 8000) bağlanır; bu servis veritabanına bağlanmaz.
Yardım ekranında yazı alanı yoktur: kullanıcı konu ve soru kutularından seçer, cevaptaki butonla ilgili ekrana gider.

## Gereksinimler

- PostgreSQL 16 (`brew install postgresql@16 && brew services start postgresql@16`)
- Node.js 22 veya üstü
- Python 3.9 veya üstü (Yardım servisi için)
- Flutter 3.x (iOS için Xcode, Android için Android Studio)

## Yerelde çalıştırma

```bash
# 1) Veritabanı: oluştur, migration'ları uygula, ders ve kafe listesini yükle
cd database
bash scripts/setup_db.sh
psql -d studyco -f seeds/load_catalog.sql

# 2) Backend
cd ../backend
npm ci
cp .env.example .env   # DATABASE_URL, JWT_SECRET ve OTP_HMAC_SECRET değerlerini doldur
npm run dev            # http://127.0.0.1:3000

# 3) Yardım servisi (ayrı bir terminalde)
cd ../ai-service
python3 -m venv .venv                       # ilk seferde bir kez
.venv/bin/python -m pip install -r requirements.txt   # ilk seferde bir kez
.venv/bin/python -m uvicorn app.main:app --port 8000

# 4) Mobil uygulama
cd ../mobile/studyco_mobile
flutter pub get
flutter run            # iOS simülatörü 127.0.0.1'e, Android emülatörü 10.0.2.2'ye bağlanır
```

- Windows'ta `python3` yerine `py`, `.venv/bin/python` yerine `.venv\Scripts\python` yaz.
- Yardım servisi kapalıyken uygulama çalışır; yalnızca Yardım ekranı "Yardım içeriği yüklenemedi" der.

- Gerçek bir telefonda çalıştırırken backend'i `HOST=0.0.0.0` ile başlat ve uygulamaya bilgisayarın IP adresini ver:
  `flutter run --dart-define=API_BASE_URL=http://192.168.1.20:3000 --dart-define=AI_BASE_URL=http://192.168.1.20:8000`
  (yardım servisini de `--host 0.0.0.0` ile başlat)
- Geliştirmede `SMTP_URL` boş bırakılırsa doğrulama ve şifre sıfırlama kodları backend log'una yazılır.
  Production ortamında `SMTP_URL` zorunludur.

## Testler

```bash
cd database && bash scripts/run_tests.sh                        # SQL + eşzamanlılık testleri
cd backend && echo "TEST_PG_ADMIN_URL=postgresql://$USER@127.0.0.1:5432/postgres" > .env.test && npm test
cd mobile/studyco_mobile && flutter analyze && flutter test
cd ai-service && .venv/bin/python -m pytest -q
```

## Bilinen sınırlar

- **Bildirimler:** Backend'de bildirim ucu yok. Uygulama bildirimleri başvuru durumlarından türetiyor, okundu bilgisi yalnızca o oturumda tutuluyor.
- **İlan düzenleme:** Uygulamada ders saati düzenlenemiyor. Talep gelmemiş bir saat Programım'dan silinip yeniden eklenebilir.
- **E-posta doğrulama ekranı:** `REQUIRE_VERIFIED_EMAIL=false` (varsayılan) iken gerekmiyor. Açılırsa uygulamaya doğrulama ekranı eklenmeli.
- **iCloud Masaüstü:** Proje iCloud ile eşitlenen bir klasördeyse (ör. Masaüstü) iOS derlemesi
  `resource fork, Finder information, or similar detritus not allowed` hatası verebilir. Projeyi iCloud dışındaki bir klasöre taşıyın.
