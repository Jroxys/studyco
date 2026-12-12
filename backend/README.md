# StudyCo Backend

Node.js 22, TypeScript ve Fastify tabanlı REST API. PostgreSQL 16+ kullanır; kritik ders, onay ve cüzdan kuralları veritabanı fonksiyonlarında tutulur.

## Kurulum

Önce `../database/README.md` yönergeleriyle veritabanı migration'larını uygulayın.

```sh
npm ci
cp .env.example .env
npm run dev
```

API varsayılan olarak `http://127.0.0.1:3000` adresinde açılır. `.env` içinde `DATABASE_URL`, en az 32 karakterli `JWT_SECRET` ve `OTP_HMAC_SECRET` tanımlayın. Üretimde ayrıca `SMTP_URL` gerekir; sırları repoya eklemeyin.

## Geliştirme ve test

| Komut | Amaç |
| --- | --- |
| `npm run check` | TypeScript ve lint kontrolleri |
| `npm test` | Birim ve PostgreSQL entegrasyon testleri |
| `npm run build` / `npm start` | Derle ve üretim sunucusunu çalıştır |
| `npm run openapi` | OpenAPI şemasını güncelle |

Entegrasyon testleri için git dışı `.env.test` dosyasında `TEST_PG_ADMIN_URL` gerekir. Test harness yalnızca geçici `studyco_test_*` veritabanı oluşturur.

## API

Tüm uygulama uçları `/api/v1` altındadır. OpenAPI: `/openapi.json`; geliştirme/test Swagger arayüzü: `/documentation/`.

| Alan | Uçlar |
| --- | --- |
| Kimlik ve profil | `/auth/*`, `/me`, `/users/:id` |
| Katalog ve ilanlar | `/departments`, `/courses`, `/locations`, `/listings` |
| Talepler ve cüzdan | `/requests/*`, `/me/requests`, `/wallet/*` |
| Mesajlar ve yorumlar | `/conversations/*`, `/requests/:id/reviews`, `/users/:id/reviews` |
| Sağlık | `/health`, `/health/ready` |

Arka plan işleri, süresi dolan onay ve talepleri işler. Hata yanıtları `{ "error": { "code", "message" } }` biçimindedir. API sözleşmesinin tamamı `/openapi.json` içindedir.
