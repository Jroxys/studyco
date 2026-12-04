# StudyCo Asistanı (`ai-service/`)

Uygulamadaki **AI Asistan** butonunun arkasındaki yardım servisi. Python + FastAPI ile yazıldı.

- **Kural tabanlıdır:** Yapay zekâ / LLM API'si kullanmaz, API anahtarı yoktur.
- **Hiçbir işlem yapmaz:** Başvuru, onay, token aktarımı yok. Sadece bilgi verir ve ilgili ekrana yönlendirir.
- **Veri tutmaz:** Veritabanına bağlanmaz, backend'i çağırmaz, mesaj metinlerini kaydetmez.
- **Bağımsızdır:** `backend/`, `database/` ve `mobile/` klasörlerindeki hiçbir dosyayı değiştirmez.

Kullanıcı ya 11 ana konudan birini seçip soru kutularına dokunarak ilerler ya da sorusunu kendi cümleleriyle yazar. Yazılan mesaj üç puan kaynağıyla 71 sorudan en uygununa eşleştirilir:

1. **Ağırlıklı anahtar kelimeler** ve eş anlamlılar (token = kahve = jeton…), yazım hatası toleransıyla.
2. **Cevap metnine benzerlik** (TF-IDF, harf üçlüleri).
3. **Örnek cümlelere benzerlik:** Her soru için 16 gerçekçi kullanıcı cümlesi (`data/examples.json`).

Asistan emin değilse cevap uydurmaz: İki aday yakınsa "Şunlardan hangisini soruyorsun?" diye sorar, hiçbir şey tutmazsa ana menüyü gösterir. Başka bir uygulamadan söz edilirse ("Instagram şifremi unuttum") konunun dışında olduğunu söyler.

**Ölçülen başarı:** Örnek cümlelerden bağımsız, ayarlamada hiç kullanılmamış 568 cümlelik test setinde (8 farklı kullanıcı tipi):

| Sonuç | Oran |
|---|---|
| Doğrudan doğru cevap | %66 |
| Doğru cevap ya da tek dokunuşla doğru soruya ulaşma | %82 |
| Yanlış cevap | %8 |
| Alakasız mesaja cevap verme (40 mesaj) | 1/40 |

En zayıf kaldığı yer: durumunu uzun uzun anlatan ya da uygulamayı hiç tanımayan kullanıcılar (~%45 doğrudan doğru cevap).

---

## 1. Kurulum ve çalıştırma (Windows)

Gerekenler: **Python 3.10 veya üstü** (python.org'dan; kurulumda **"Add python.exe to PATH"** kutusunu işaretle).

PowerShell'de, bu klasördeyken:

```powershell
cd D:\GitHub\Projeler\studyco\ai-service

py -m venv .venv                                       # sanal ortam (ilk seferde bir kez)
.venv\Scripts\python -m pip install -r requirements.txt # kütüphaneler (ilk seferde bir kez)

.venv\Scripts\python -m uvicorn app.main:app --port 8000   # sunucuyu başlat
```

Tarayıcıda **http://127.0.0.1:8000/docs** adresini aç. Bütün uçları buradan deneyebilirsin (`POST /chat` → *Try it out*).

Testleri çalıştırmak için (`-s` başarı özetini de yazdırır):

```powershell
.venv\Scripts\python -m pytest -q -s
```

macOS / Linux'ta `py` yerine `python3`, `.venv\Scripts\python` yerine `.venv/bin/python` yaz.

---

## 2. Klasör yapısı

```
ai-service/
├── app/
│   ├── main.py        FastAPI uygulaması ve uç noktalar
│   ├── assistant.py   Karar mantığı (cevap mı, konu listesi mi, menü mü?)
│   ├── matcher.py     Anahtar kelime puanlaması ve eş anlamlılar
│   ├── text.py        Türkçe normalleştirme ve yazım hatası toleransı
│   ├── argo.py        Argo tespiti ve kademeli cevaplar
│   ├── sessions.py    15 dakikalık geçici oturum (sadece argo sayacı)
│   ├── knowledge.py   Bilgi dosyasını okur ve tutarlılığını kontrol eder
│   └── schemas.py     İstek/cevap şemaları (Pydantic)
├── data/faq.json      Bilgi dosyası: 11 konu, 71 soru-cevap, eş anlamlılar, argo kademeleri
├── data/examples.json Her soru için örnek kullanıcı cümleleri
├── tests/             pytest testleri + 568 cümlelik bağımsız simülasyon testi
├── tools/explain.py   Bir mesajın nasıl puanlandığını gösterir
└── requirements.txt
```

---

## 3. API

Taban adres: `http://<bilgisayar>:8000`. Kimlik doğrulama gerekmez (kişisel veri dönmez).

| Uç | Ne zaman çağrılır | Dönen |
|---|---|---|
| `GET /faq` | Sohbet ekranı açılınca | Karşılama mesajı + 11 ana konu kutusu |
| `GET /faq/categories/{id}` | Bir konu kutusuna dokununca | O konunun soru kutuları |
| `GET /faq/questions/{id}` | Bir soru kutusuna dokununca | Cevap (`ChatResponse`) |
| `POST /chat` | Kullanıcı mesaj yazınca | Cevap (`ChatResponse`) |
| `GET /health` | Servis ayakta mı? | `{"status": "ok"}` |

### `POST /chat`

İstek:

```json
{ "message": "ilan nasıl açarım", "session_id": "a1b2c3d4e5f6" }
```

`session_id` isteğe bağlıdır: Sohbet ekranı açılınca istemcinin ürettiği rastgele bir metin (8–64 karakter, harf/rakam/`-`/`_`). Kişiyi tanımlamaz; sadece argo sayacı için kullanılır ve 15 dakika sessizlikte silinir. Gönderilmezse asistan yine çalışır, yalnızca argo kademeleri ilerlemez.

Cevap (`ChatResponse`):

```json
{
  "type": "answer",
  "reply": "Alt menüden \"Programım\"a geç ve ... \"Ders ekle\"ye dokun. ...",
  "question_id": "ilan_nasil_acilir",
  "category_id": "ilan_acmak",
  "action": { "screen": "schedule", "screen_title": "Programım", "label": "Programım'a git" },
  "suggestions_title": "Bunlar da işine yarayabilir:",
  "suggestions": [
    { "type": "question", "id": "ilan_ucreti", "title": "Derse kaç Kahve (token) isteyebilirim?" }
  ]
}
```

| `type` | Anlamı | Ekranda gösterilecek |
|---|---|---|
| `answer` | Soru bulundu | `reply` + `action` butonu (varsa) + `suggestions` |
| `clarify` | İki-üç aday çok yakın | `reply` + aday soru kutuları (`suggestions`) |
| `category` | Konu belli, soru net değil | `reply` + o konunun soru kutuları (`suggestions`) |
| `menu` | Anlaşılamadı | `reply` + 11 ana konu kutusu |
| `smalltalk` | Selam, teşekkür, konu dışı soru vb. | `reply` + ana konu kutuları |
| `argo` | Argo içeren mesaj | `reply` (+ varsa `action`) + kutular |
| `empty` / `too_long` | Boş veya 500 karakterden uzun mesaj | `reply` + ana konu kutuları |

5000 karakteri aşan mesajlar şema tarafından `422` hatasıyla reddedilir; sohbet ekranı bu durumu genel bir hata olarak gösterebilir.

`suggestions` içindeki her kutunun `type` alanı `question` ise `GET /faq/questions/{id}`, `category` ise `GET /faq/categories/{id}` çağrılır.

---

## 4. Mobil uygulamaya bağlama (birleştirmeyi yapacak kişi için)

Bu servis mobil koda dokunmaz. Bağlantı için gerekenler:

1. **Giriş noktası:** `mobile/studyco_mobile/lib/features/home/screens/home_screen.dart` içindeki **AI Asistan** butonu şu an `_destination('AI Asistan')` çağırıp "henüz kullanıma açık değil" mesajı gösteriyor. Bu buton yeni bir sohbet ekranını açmalı.
2. **Adres:** Backend'deki `API_BASE_URL` gibi ayrı bir değer önerilir: `--dart-define=AI_BASE_URL=http://10.0.2.2:8000`.
   - Android emülatörü: `http://10.0.2.2:8000`
   - iOS simülatörü / masaüstü: `http://127.0.0.1:8000`
   - Gerçek telefon: Servisi `--host 0.0.0.0` ile başlat, bilgisayarın IP adresini ver (ör. `http://192.168.1.20:8000`).
3. **Paket:** Uygulamada zaten var olan `http` paketi yeterli; yeni bağımlılık gerekmez.
4. **Geri / Ana Menü:** Gezinme yığınını uygulama tutar. Sunucu her isteği bağımsız cevaplar, bu yüzden "← Geri" bir önceki cevabı tekrar göstermek, "⌂ Ana Menü" ise `GET /faq` cevabını göstermek demektir.
5. **`action.screen` → ekran eşlemesi:**

| `screen` | Ekran adı | Flutter sınıfı |
|---|---|---|
| `home` | Ana Sayfa | `HomeScreen` |
| `schedule` | Programım | `ScheduleScreen` |
| `search` | Ara | `SearchScreen` |
| `profile` | Profilim | `ProfileScreen` |
| `edit_profile` | Profili Düzenle | `EditProfileScreen` |
| `my_posts` | Verdiğim Dersler | `MyPostsScreen` |
| `my_applications` | Ders Taleplerim | `ApplicationsScreen(incoming: false)` |
| `incoming_applications` | Gelen Ders Talepleri | `ApplicationsScreen(incoming: true)` |
| `reviews` | Değerlendirmelerim | `ReviewsScreen` |
| `messages` | Mesajlar | `ConversationsScreen` |
| `settings` | Ayarlar | `SettingsScreen` |

Bir ekrana yönlendirme henüz bağlanmadıysa buton gizlenebilir; `reply` metni zaten ekranın yolunu tarif eder.

---

## 5. Bilgi dosyasını güncelleme

Her şey `data/faq.json` içinde. Kod değiştirmeden:

- **Yeni soru:** `questions` listesine aynı yapıda bir kayıt ekle (`id`, `category`, `title`, `answer`, `action`, `keywords`, `related`).
- **Anahtar kelime ağırlıkları:** 3 = güçlü (tek başına soruyu belirler), 2 = orta, 1 = zayıf. Bir sorunun cevaplanması için toplam en az 3 puan gerekir.
- **İletişim adresi:** Sadece `meta.contact_email` satırını değiştir; cevaplardaki `{iletisim_eposta}` otomatik dolar.
- **Örnek cümle:** `data/examples.json` içinde ilgili sorunun listesine kullanıcıların gerçekten yazdığı cümleleri ekle; isabeti en çok artıran yöntem budur.
- **Kontrol:** Bir mesajın nasıl puanlandığını görmek için `.venv\Scripts\python -m tools.explain "sifremi unuttum"`.

Dosyada hata varsa (olmayan bir soruya bağlantı, tanımsız ekran vb.) servis açılırken hatanın yerini söyleyerek durur. Değişiklikten sonra testleri çalıştır.

---

## 6. Tasarım kararları

| Karar | Gerekçe |
|---|---|
| LLM yerine kural tabanlı eşleştirme | Görev rehberinde LLM yazıyordu; API anahtarı, maliyet ve halüsinasyon riski olmadan çalışan, cevapları koddan doğrulanmış bir asistan tercih edildi. |
| Backend'e ve veritabanına bağlanmama | Asistan kişisel veri görmez, hiçbir işlem yapamaz; güvenlik riski en aza iner. |
| Flutter → FastAPI doğrudan bağlantı | Node.js backend'de değişiklik gerekmez. |
| Kalıcı sohbet kaydı yok | Bellekte yalnızca oturum başına bir sayı tutulur; 15 dakikada silinir, en fazla 10.000 oturum. |
| Cevaplar koddan doğrulandı | Her cevap uygulamanın mevcut koduyla iki ayrı bağımsız kontrolden geçirildi. Uygulamada bir davranış değişirse ilgili cevap da güncellenmeli. |
