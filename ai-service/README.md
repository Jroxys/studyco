# StudyCo Yardım Servisi

Python ve FastAPI ile geliştirilmiş kural tabanlı yardım servisi. LLM/API anahtarı kullanmaz, veritabanına bağlanmaz ve uygulamada işlem yapmaz; seçilen konu ve sorulara yanıt verir.

## Kurulum ve çalıştırma

Python 3.10+ gerekir. Bu dizinde:

```bash
python3 -m venv .venv
.venv/bin/python -m pip install -r requirements.txt
.venv/bin/python -m uvicorn app.main:app --port 8000
```

Windows'ta `.venv/bin/python` yerine `.venv\Scripts\python` kullanın. API belgeleri `http://127.0.0.1:8000/docs` adresindedir. Test: `.venv/bin/python -m pytest -q`.

## API ve içerik

| Uç | İşlev |
| --- | --- |
| `GET /faq` | Konu menüsü |
| `GET /faq/categories/{id}` | Konunun soru seçenekleri |
| `GET /faq/questions/{id}` | Seçilen sorunun yanıtı |
| `POST /chat` | Mesaj eşleştirme |
| `GET /health` | Sağlık kontrolü |

Yanıtlar `data/faq.json` içindedir; `data/examples.json` eşleştirme örneklerini içerir. Eşleştirme ve Türkçe normalleştirme kodu `app/` altındadır. API sözleşmesi değişince ilgili testleri de güncelleyin.
