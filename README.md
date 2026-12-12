# StudyCo

Üniversite öğrencilerini birebir dersler için eşleştiren, token ekonomili uygulama.

## Proje bileşenleri

| Yol | İçerik |
| --- | --- |
| `mobile/studyco_mobile/` | Flutter mobil uygulaması |
| `backend/` | Node.js, TypeScript ve Fastify REST API |
| `database/` | PostgreSQL şeması, migration ve katalog verisi |
| `ai-service/` | Python/FastAPI ile kural tabanlı yardım servisi |

Akış: Flutter → REST API → PostgreSQL. Yardım servisi ayrı çalışır ve veritabanına bağlanmaz.

## Gereksinimler ve yerel çalıştırma

PostgreSQL 16+, Node.js 22+ ve Flutter 3+ gerekir; yardım servisi için Python 3.10+ gerekir. Aşağıdaki komutları depo kökünden çalıştırın. Veritabanını bir kez hazırlayın; ardından her servisi kendi terminalinde başlatın.

Veritabanını hazırlayın:

```bash
cd database && bash scripts/setup_db.sh && psql -d studyco -f seeds/load_catalog.sql
```

Backend terminalinde ilk kurulum:

```bash
cd backend && npm ci && (test -f .env || cp .env.example .env)
```

`backend/.env` içinde `DATABASE_URL`, `JWT_SECRET` ve `OTP_HMAC_SECRET` değerlerini ayarladıktan sonra aynı terminalde başlatın:

```bash
npm run dev
```

Yardım servisi terminali:

```bash
cd ai-service && python3 -m venv .venv && .venv/bin/python -m pip install -r requirements.txt
.venv/bin/python -m uvicorn app.main:app --port 8000
```

Mobil uygulama terminali:

```bash
cd mobile/studyco_mobile && flutter pub get && flutter run
```

Android emülatörü için API adresi `10.0.2.2`, iOS simülatörü için `127.0.0.1` kullanılır. Ayrıntılar için bileşen README'lerine bakın.

## Dal özeti

Bu tablo checkout'taki yerel ve `origin` dallarını, dal adları ve son commit başlıklarına göre özetler. `main` hedef daldır; diğer dallar ayrı çalışma kollarıdır. Push, birleştirme veya dal silme bu özette yapılmaz.

| Dal | Özet |
| --- | --- |
| `main` | Güncel ana proje ve yayımlanan entegrasyonlar |
| `codex/fix-lesson-confirmation-readmes` | Ders onayı düzeltmeleri ve dokümantasyon özeti (bu çalışma) |
| `chore/remove-web-demo` | Ders taleplerini görme akışı |
| `feature/ai-assistant` | AI Asistan ekranı entegrasyonu |
| `feature/help-menu` | AI Asistan yerine Yardım ekranı |
| `feature/web-demo` | Tarayıcıdan çalışan sunum demosu |
| `feature/weekly-schedule` | Haftalık program, token bakiyesi ve uygulama simgesi |
| `fix/request-location` | Ders taleplerinde konum ve açıklama gösterimi |
| `integration/backend-flutter` | Backend ve Flutter entegrasyonu, kök/veritabanı dokümantasyonu |
| `feature/backend` | Node.js/TypeScript backend API |
| `feature/chatbot` | Kural tabanlı yardım servisi |
| `feature/database` | PostgreSQL şeması, migration, katalog ve testler |
| `feature/flutter-ui` | Flutter arayüzü, mesajlaşma ve asistan ekranları |

Yerel test komutları:

```bash
(cd backend && npm run check && npm test)
(cd mobile/studyco_mobile && flutter analyze && flutter test)
(cd database && bash scripts/run_tests.sh)
(cd ai-service && .venv/bin/python -m pytest -q)
```
