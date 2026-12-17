# Freeman coding — iOS (iPhone)

Порт приложения «Freeman coding» (редактор кодов BCM / BDM) под iOS.

- Интерфейс: весь экран — `WKWebView` с `Resources/index.html` (тот же дизайн, что
  в Android-версии: светло-серый фон, голубые выпуклые кнопки, «Готовый код», QR на всю ширину).
- Логика (CRC-8/SAE-J1850, правки по символам, подпись, подсветка) — в JS внутри `index.html`
  (порт `ConfigLogic` / `HexUtil` / `Crc8`).
- Нативно (Swift):
  - **сканер камеры** — `ScannerViewController` (AVCaptureSession + AVCaptureMetadataOutput, QR);
  - **QR из файла** — `PHPickerViewController` + `Vision` (`VNDetectBarcodesRequest`);
  - **генерация QR** — `CoreImage` (`CIQRCodeGenerator`);
  - **сохранить QR** — `UIImageWriteToSavedPhotosAlbum` (нужно разрешение «Добавление в фото»).

## Требования

- macOS с Xcode 15+ (для iOS 27 — Xcode 26/27 и соответствующий SDK).
- Apple ID / сертификат разработчика (бесплатный Apple ID тоже подходит: срок 7 дней,
  до 3 приложений; чтобы ставить на устройство, оно должно быть зарегистрировано).

## Как подписать и запустить (Xcode)

1. Откройте `FreemanCoding.xcodeproj` в Xcode.
2. Выберите таргет **FreemanCoding** → вкладка **Signing & Capabilities**:
   - **Team** — ваша команда (Apple ID → Personal Team или платная);
   - **Bundle Identifier** — уникальный, например `ru.freemancoding.app`;
   - **Automatically manage signing** — включено.
3. Подключите iPhone (iOS 27) по кабелю, выберите его в схеме и нажмите **Run** (⌘R).
   На iPhone включите «Режим разработчика» (Настройки → Конфиденциальность и безопасность →
   Режим разработчика). Первый запуск: Настройки → Основные → VPN и управление устройством →
   доверять сертификату разработчика.

## Как собрать .ipa из командной строки

```bash
cd ios
./build_ipa.sh            # после: TEAM_ID=XXXXXXXXXX ./build_ipa.sh
```

или вручную:

```bash
cd ios

# development (на устройство)
xcodebuild -project FreemanCoding/FreemanCoding.xcodeproj \
  -scheme FreemanCoding -configuration Release \
  -archivePath build/FreemanCoding.xcarchive \
  DEVELOPMENT_TEAM=XXXXXXXXXX CODE_SIGN_STYLE=Automatic archive

# соберём .ipa (teamID в ExportOptions.plist замените на свой)
xcodebuild -exportArchive \
  -archivePath build/FreemanCoding.xcarchive \
  -exportPath build/ipa \
  -exportOptionsPlist ExportOptions.plist
```

Результат — `build/ipa/FreemanCoding.ipa`. Установка на устройство:
`xcrun devicectl device install app --device <UDID> build/ipa/FreemanCoding.ipa`
или через Apple Configurator / Xcode → Devices → «+».

Для подписи «явным» сертификатом/профилем: в Signing & Capabilities снимите
«Automatically manage signing» (Uncheck) и выберите свою **Provisioning Profile** и
**Signing Certificate**; в сборке — `CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="Apple Development"
PROVISIONING_PROFILE_SPECIFIER="<имя профиля>"`.

## Структура

```
ios/
  FreemanCoding/
    FreemanCoding.xcodeproj/
      project.pbxproj
      xcshareddata/xcschemes/FreemanCoding.xcscheme
    FreemanCoding/
      AppDelegate.swift        — точка входа, UISceneConfiguration → SceneDelegate
      SceneDelegate.swift      — окно + WebViewController
      WebViewController.swift  — WKWebView + мост JS↔native (QR, Vision, камера, фото)
      ScannerViewController.swift — сканер QR (AVFoundation)
      Resources/
        index.html             — весь UI и логика (CRC, правки, подпись, подсветка)
        Info.plist             — разрешения (камера/фото), сцена, ярлык запуска
        Assets.xcassets/       — иконка приложения (AppIcon 1024×1024)
  build_ipa.sh                 — сборка .ipa (xcodebuild archive + exportArchive)
  ExportOptions.plist          — шаблон для -exportArchive (замените teamID)
```

## Заметки

- `IPHONEOS_DEPLOYMENT_TARGET = 14.0` (WKWebView, PHPicker, Vision, CoreImage) — работает и на
  iOS 27; при желании поднимите в настройках таргета.
- Интернет не нужен: всё работает офлайн (HTML и логика внутри бандла).
- В `Info.plist` уже прописаны `NSCameraUsageDescription`, `NSPhotoLibraryAddUsageDescription`,
  `NSPhotoLibraryUsageDescription` — без них iOS завершит приложение при обращении к камере/фото.
