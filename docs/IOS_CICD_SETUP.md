# Автозалив в TestFlight через GitHub Actions

Workflow: [`.github/workflows/ios-testflight.yml`](../.github/workflows/ios-testflight.yml)

Запускается только вручную: **Actions → iOS TestFlight → Run workflow**. На macOS-раннере
собирается подписанный `.ipa` и заливается в TestFlight. Подпись — **ручная**, материалы берутся
из GitHub Secrets. Номер сборки (CFBundleVersion) — это `date +%s`, поэтому всегда уникален и растёт.

---

## Нужные GitHub Secrets

Settings репозитория → **Secrets and variables → Actions → New repository secret**:

| Secret | Что это |
|---|---|
| `IOS_DIST_CERT_P12_BASE64` | Apple Distribution сертификат (.p12, с приватным ключом) в base64 |
| `IOS_DIST_CERT_PASSWORD` | Пароль, которым вы защитили .p12 при экспорте |
| `IOS_KEYCHAIN_PASSWORD` | Любая строка — временный пароль для keychain в CI (напр. сгенерируйте случайную) |
| `IOS_PROVISIONING_PROFILE_BASE64` | App Store provisioning profile (.mobileprovision) в base64 |
| `ASC_API_KEY_BASE64` | App Store Connect API ключ (.p8) в base64 |
| `ASC_KEY_ID` | Key ID этого ключа (напр. `ABC123XYZ`) |
| `ASC_ISSUER_ID` | Issuer ID (UUID) из раздела API ключей |

---

## 1. App Store Connect API Key (для заливки без 2FA)

1. [App Store Connect → Users and Access → Integrations → App Store Connect API](https://appstoreconnect.apple.com/access/integrations/api)
2. Вкладка **Team Keys** → **+** (Generate API Key)
3. Name: `GitHub CI`, Access: **App Manager** → **Generate**
4. Скопируйте **Issuer ID** (вверху) → это `ASC_ISSUER_ID`
5. Скопируйте **Key ID** строки → это `ASC_KEY_ID`
6. Скачайте **`AuthKey_XXXXXX.p8`** (скачать можно один раз!)
7. Превратите в base64 для секрета:
   ```bash
   base64 -i AuthKey_XXXXXX.p8 | pbcopy   # вставьте в ASC_API_KEY_BASE64
   ```

## 2. Apple Distribution сертификат (.p12)

Локально его сейчас нет (Xcode подписал через облако), создадим:

1. Xcode → **Settings → Accounts** → выберите команду **Daniel Cuznetov (5DPC939L5C)** → **Manage Certificates…**
2. Нажмите **+** внизу слева → **Apple Distribution** → дождитесь создания
3. Откройте **Keychain Access** (Связка ключей) → категория **My Certificates**
4. Найдите **Apple Distribution: Daniel Cuznetov (…)** → разверните стрелку — под ним должен быть приватный ключ
5. ПКМ по сертификату → **Export "Apple Distribution…"** → формат **.p12** → задайте пароль (это `IOS_DIST_CERT_PASSWORD`)
6. В base64:
   ```bash
   base64 -i Certificates.p12 | pbcopy   # вставьте в IOS_DIST_CERT_P12_BASE64
   ```

## 3. App Store provisioning profile (.mobileprovision)

1. [developer.apple.com → Profiles](https://developer.apple.com/account/resources/profiles/list) → **+**
2. Distribution → **App Store Connect** → **Continue**
3. App ID: **com.timeserve.app** → Continue
4. Certificate: выберите **Apple Distribution** (тот, что создали в шаге 2) → Continue
5. **Provisioning Profile Name: `TimeServe App Store`** ← важно, имя должно быть ровно таким (оно прописано в workflow и ExportOptions.plist) → **Generate**
6. **Download** → получите `TimeServe_App_Store.mobileprovision`
7. В base64:
   ```bash
   base64 -i TimeServe_App_Store.mobileprovision | pbcopy   # вставьте в IOS_PROVISIONING_PROFILE_BASE64
   ```

## 4. Keychain password (произвольный)

```bash
openssl rand -base64 24 | pbcopy   # вставьте в IOS_KEYCHAIN_PASSWORD
```

---

## Проверка

После добавления всех 7 секретов: **Actions → iOS TestFlight → Run workflow** (ветка `main`).
Сборка ~10–15 мин, затем билд появится в TestFlight (после обработки Apple).

## Если что-то падает
- **Export: «exportOptionsPlist error … method»** — на старом Xcode (до 15.3) поменяйте в
  `ios/ExportOptions.plist` `app-store-connect` → `app-store`.
- **«No profiles … / doesn't match»** — имя профиля в портале должно быть ровно `TimeServe App Store`,
  и он должен быть привязан к тому же Apple Distribution сертификату, что в .p12.
- **altool upload error** — проверьте `ASC_KEY_ID` / `ASC_ISSUER_ID` и что .p8 свежий.
- **Срок действия**: provisioning profile живёт ~1 год, сертификат — несколько лет. По истечении
  пересоздайте (шаги 2–3) и обновите секреты.
