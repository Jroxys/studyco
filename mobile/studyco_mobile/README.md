# StudyCo Mobile

StudyCo'nun Flutter istemcisi. Kurulum ve servisleri başlatma adımları için repo kökündeki README'ye bakın.

## Mimari

- `lib/app/`: uygulama bileşimi, oturum ve tema.
- `lib/core/`: ortak API, oturum, widget ve katalog altyapısı.
- `lib/features/`: kimlik, ilan, arama, başvuru, mesaj ve profil gibi işlevler.
- Uzak veri kaynakları `features/*/data/remote_*_repository.dart` dosyalarındadır; ekranlar repository arayüzlerini kullanır.
- `--dart-define=API_BASE_URL=...` ile backend adresi verilir. Varsayılan: iOS/masaüstünde `127.0.0.1:3000`, Android emülatöründe `10.0.2.2:3000`.

## Kontroller

```sh
flutter analyze
flutter test
```
