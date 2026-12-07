# Aero CG

MVP для авиаинженеров и пилотов: центровка (CG), лог осмотра, вибродиагностика.
Flutter + MVVM (Provider). Данные — локальные JSON-файлы, без SQL и без сети.

## Сборка и запуск

```bash
flutter pub get
flutter run                    # отладка на подключённом устройстве
flutter build apk --release    # APK: build/app/outputs/flutter-apk/app-release.apk
```

Для своего ключа: положить keystore в `android/app/` и заполнить
`android/key.properties` (`storePassword`, `keyPassword`, `keyAlias`, `storeFile`).
Сейчас там демо-ключ `aero-release.jks` — перед раздачей заменить.

## Версии тулчейна

Gradle 8.14.3 (`android/gradle/wrapper/gradle-wrapper.properties`),
AGP 8.11.1 и Kotlin 2.2.20 (`android/settings.gradle`).
Это нижняя граница для свежих Flutter (3.35+ требует Gradle >= 8.14).
Если ваша Flutter новее и просит ещё более новый Gradle — поднимайте
`distributionUrl` и AGP вместе: AGP 8.9 и ниже падает на Gradle 8.14
с ошибкой `lintVitalAnalyzeRelease`.

Подробности и порядок перегенерации `android/` под свежий Flutter —
в `ANDROID_SETUP.md`.

## Структура

```
lib/
  models/       AircraftTemplate, MyAircraft, Inspection, CgResult + CgCalculator
  services/     JsonStore, AircraftRepository, InspectionRepository,
                CalibrationService, PdfService
  viewmodels/   AircraftList/Weighing/Calibration/Inspection/Vibration — ChangeNotifier
  screens/      Home, AircraftDetail (взвешивание), Calibration, DefectLog, Vibration
  widgets/      SilhouettePlaceholder, CgScale, WeighingInputBlock, SectionCard, WeightField
  theme/        AppTheme (тёмная тема: #1A1A1A, серебро, неон)
assets/
  data/         aircraft_db.json, my_aircrafts.json, inspections.json
  fonts/        DejaVuSans.ttf (кириллица для PDF)
```

## Как хранятся данные

`assets/data/*.json` — seed только для чтения. При первом запуске файлы копируются
в каталог приложения (`<documents>/aero_cg/`), дальше читаются и пишутся копии.
Фото осмотров копируются в `<documents>/aero_cg/photos/`.

## Экраны

1. **Главное меню** — список бортов, добавление из базы шаблонов или «Неизвестный борт».
2. **Карточка борта** — силуэт-заглушка, три веса (линии к колёсам), расчёт массы,
   момента, %САХ и шкала с зелёным конвертом.
3. **Калибровка** — размах крыла → фото → 4 тапа (опора, datum, стойка) → плечо в мм.
4. **Лог осмотра** — текст, диктовка (speech_to_text), фото, экспорт PDF через «Поделиться».
5. **Вибродиагностика** — UI-заглушка: выбор двигателя/винта, синтетические графики.

## Что помечено как заготовка

- `aircraft_db.json` — числа-заглушки, сверять с РЛЭ и формуляром.
- Силуэты — `SilhouettePlaceholder` (векторная схема спереди), реальные SVG позже.
- Вибро-анализ — синтетика, `TODO(wave-2)` в `viewmodels/vibration_viewmodel.dart`.
- Калибровка по фото — пропорция по опорному отрезку; перспективная коррекция
  (гомография) не реализована, о чём предупреждает подпись на экране.

## Тесты

```bash
flutter test
```
