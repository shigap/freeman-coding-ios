# Freeman coding — iOS build (GitHub Actions)

Репозиторий для сборки `.ipa` в облаке на macOS-раннере GitHub Actions (Mac не нужен).

## Как собрать .ipa (вариант B)

1. Создайте репозиторий GitHub (можно пустой) или дайте токен — скрипт сделает всё сам.
2. Залейте содержимое этой папки в репозиторий (ветка `main`).
   - Вручную: GitHub → Add file → Upload files (перетащить всё, включая скрытую папку `.github`).
   - Или с Windows-машины: `powershell -File push_to_github.ps1 -Repo freeman-coding-ios`
     (нужен `GITHUB_TOKEN` — токен GitHub с правом `repo` / Contents+Aactions).
3. GitHub → вкладка **Actions** → **Build iOS IPA** → **Run workflow** (или оно запустится само
   при пуше в `main`).
4. Через ~5–10 минут в артефактах workflow появится `FreemanCoding-ipa`:
   - `FreemanCoding-unsigned.ipa` — если секреты подписи не заданы;
   - `FreemanCoding.ipa` — подписанный, если заданы секреты.
   Скачать: `powershell -File download_ipa.ps1 -Repo freeman-coding-ios` или вручную из Actions.

## Подпись (по желанию — чтобы получить подписанный .ipa)

Добавьте в Settings → Secrets and variables → Actions:

| Секрет | Что это |
|---|---|
| `DEV_CERT_P12_BASE64` | файл `cert.p12` с вашим Development-сертификатом Apple, в base64 |
| `DEV_CERT_PASSWORD` | пароль от `.p12` |
| `PROVISION_PROFILE_BASE64` | `.mobileprovision` (Development, с UDID вашего iPhone), в base64 |
| `APPLE_TEAM_ID` | Team ID (Xcode → Signing & Capabilities → Team) |
| `KEYCHAIN_PASSWORD` | любой пароль для временной связки ключей |

Как сделать base64 на Windows: `certutil -encode cert.p12 cert.b64` и вставить содержимое
без первых/последних строк в секрет.

Неподписанный `.ipa` можно подписать потом своим сертификатом сторонними инструментами
(Sideloadly, AltStore, iOS App Signer) с вашим Apple ID.

## Что внутри

- `ios/FreemanCoding/` — Xcode-проект (SwiftUI/UIKit обёртка WKWebView + нативные камера/Vision/CoreImage).
- `.github/workflows/build-ipa.yml` — сборка на `macos-15`.
- `ios/build_ipa.sh` — локальная сборка на Mac (альтернатива).
- `push_to_github.ps1` / `download_ipa.ps1` — загрузка в GitHub и скачивание артефакта с Windows.
