# Тексты и ответы для App Store Connect

Копируйте значения как есть. В скобках: длина и лимит Apple.

## Русская локализация

### Название (9/30)

```
TimeServe
```

### Подзаголовок (25/30)

```
Часы, посещения и участки
```

### Промотекст (128/170)

```
Таймер и календарь часов, повторные посещения, участки с домами и квартирами на карте. Данные хранятся на телефоне. Без рекламы.
```

### Ключевые слова (99/100)

```
служение,возвещатель,пионер,изучения,повторные,таймер,календарь,журнал,дневник,карта,квартиры,стенд
```

### Описание (1008/4000)

```
TimeServe — личный журнал служения Свидетелей Иеговы. Часы, посещения и участки собраны в одном приложении.

ЧАСЫ
• Таймер и ручной ввод.
• Календарь с часами по дням.
• Месячная норма по типу служения и кредит часов (ДХД).
• Статистика за месяц и за служебный год.
• Отправка отчёта за месяц через меню «Поделиться».

ПОСЕЩЕНИЯ
• Повторные посещения и изучения.
• История записей и примечания по каждому человеку.
• Посещение можно завести прямо из карточки дома.

УЧАСТКИ
• Дома и квартиры, квартиры можно создать диапазоном.
• Язык, отметка об отказе, примечания и фото.
• Метка дома на карте и маршрут в приложении карт.
• Экспорт участка в CSV и XLSX.

СТЕНД
По желанию можно войти в e-stand.md и видеть свои записи на стенде. Всё остальное работает без входа.

ДАННЫЕ
Записи хранятся на вашем устройстве. Рекламы и аналитики нет. Карты загружаются из OpenStreetMap.
• Копию всех записей можно сохранить в файл и загрузить обратно.

Неофициальное приложение, не связано с организацией Свидетелей Иеговы.
```

### Что нового (70/4000)

```
Первая версия TimeServe в App Store: часы, посещения, участки и карта.
```

(Для самой первой версии App Store Connect это поле не показывает.)

## English localisation

The interface is Russian only, and the description says so.

### Name (9/30)

```
TimeServe
```

### Subtitle (26/30)

```
Hours, visits, territories
```

### Description (919/4000)

```
TimeServe is a personal ministry journal for Jehovah's Witnesses. Please note: the app interface is in Russian only.

HOURS
• Timer and manual entry.
• Calendar with hours for each day.
• Monthly goal by type of service and credit hours.
• Statistics for the month and the service year.

VISITS
• Return visits and Bible studies.
• History of records and notes for each person.

TERRITORIES
• Houses and apartments with language, refusal flag, notes and photos.
• A map pin for each address and directions in a maps app.
• Export of a territory to CSV and XLSX.

Optionally, sign in to e-stand.md to see your stand bookings. Everything else works without an account.

Your records are stored on your device. No ads, no analytics. Maps are loaded from OpenStreetMap.
• You can save a copy of all records to a file and load it back.

This is an unofficial app, not affiliated with the organization of Jehovah's Witnesses.
```

## Категория

- Основная: Productivity (Производительность).
- Дополнительная: Lifestyle (Образ жизни).

## Ссылки

- Support URL: `https://dcdie.github.io/timeserve/#support`
- Marketing URL: `https://dcdie.github.io/timeserve/`
- Privacy Policy URL: `https://dcdie.github.io/timeserve/privacy.html`

## App Review Information: Notes

```
TimeServe is an unofficial personal journal for the ministry of Jehovah's Witnesses: hours (timer and calendar), return visits and Bible studies, territories with houses/apartments on a map, photos, and export to CSV/XLSX. The interface is in Russian.

All features work without any login. The app does not create accounts.

The only optional login is in the last tab (Настройки / Settings), section "Стенд", button "Войти через Telegram". The sign-in is confirmed in the Telegram app; without it, on a sign-in page of e-stand.md (a service run by the same developer) in the browser inside the app. It works only for people whose Telegram is already linked to a stand account by an administrator, and only shows the user's own stand bookings on the hours screen (middle tab). There is no username or password to give; we can provide a screen recording of the sign-in on request.

Permissions: location is used only to put a house or apartment pin on the map (current position button and map picker). Camera and photo library are used only to attach photos to territories and houses. Photos and coordinates stay on the device.

Maps are OpenStreetMap tiles.
```

Вход только через Telegram: логина и пароля для проверяющего нет. Если даёте демо-доступ, нужен тестовый Telegram, связанный с тестовым аккаунтом стенда; данные для него впишите в поля Sign-In Information, не в репозиторий.

## App Privacy

Ответ на «Do you or your third-party partners collect data from this app?»: **Yes** (из-за необязательного входа в e-stand.md).

| Вопрос | Ответ |
| --- | --- |
| Тип данных | Identifiers → User ID (аккаунт e-stand.md: имя и ключ сессии) |
| Назначение | App Functionality |
| Связано с личностью пользователя | Да |
| Используется для отслеживания (tracking) | Нет |

Других данных не отмечать: часы, посещения, участки, фото и координаты остаются на устройстве, аналитики и рекламы нет.

## Age Rating

- Все темы (насилие, сексуальный контент, брань, алкоголь и наркотики, ужасы, медицина, оружие): **None**.
- Азартные игры, симуляция азартных игр, конкурсы, лутбоксы: **No / None**.
- Неограниченный доступ в интернет, пользовательский контент, переписка, реклама: **No**.
- Родительский контроль и проверка возраста: **No**.

Ожидаемый результат: 4+.

## Export Compliance

Приложение использует только стандартный HTTPS системы и своего шифрования не содержит. Это освобождённый случай: на вопрос о неосвобождённом шифровании отвечайте **No**. В `ios/Runner/Info.plist` уже стоит `ITSAppUsesNonExemptEncryption = false`.

## Что владелец делает сам

- [ ] Принять актуальные соглашения в App Store Connect (Business / Agreements).
- [ ] Указать статус трейдера для ЕС (Digital Services Act). У трейдера контакты видны в App Store.
- [ ] Открыть приложение в App Store Connect: оно создано в июне 2026 года (Apple ID 6777764723, Bundle ID `com.timeserve.app`).
- [ ] Создать демо-доступ для проверяющего: тестовый Telegram, связанный с тестовым аккаунтом e-stand.md, с записями без настоящих людей.
- [ ] Указать контакт для App Review: имя, телефон, email.
- [ ] Заполнить App Privacy и Age Rating по разделам выше.
- [ ] Проверить права на контент (Content Rights): карты OpenStreetMap используются по их лицензии с указанием авторства.
- [ ] Загрузить скриншоты iPhone 6.9" и iPad 13" (приложение поддерживает iPad).
- [ ] Выбрать страны распространения.
- [ ] Выбрать цену (например, Free).
- [ ] Выбрать сборку и нажать Submit for Review.

## Автовыпуск в App Store

`.github/workflows/appstore.yml` сам прогоняет тесты, собирает, подписывает, загружает и отправляет версию на проверку; после одобрения она публикуется автоматически.

- **Когда запускается:** успешная сборка «Android Build» после пуша в main; раз в день по расписанию; вручную.
- **Выпускает, только если** с последнего тега `appstore-v*` менялся код приложения (всё, кроме `site/`, `docs/`, `.github/`, `fastlane/`, `test/`, `*.md` и смены одной строки `version` в `pubspec.yaml`). Пока тега нет, код считается изменённым. Версия берётся из `pubspec.yaml` и должна быть больше опубликованной. Номер билда — дата и время UTC.
- **Идёт проверка** (или ждёт выпуска, обрабатывается): ничего не трогает, ежедневный запуск повторит.
- **Отклонено** (или у черновика уже выбран билд): останавливается с предупреждением. Разберитесь и запустите вручную с `force` — пойдёт та же версия. Если App Store Connect всё ещё держит прошлую заявку («Unresolved Issues»), сначала отмените её там.
- **Вручную:** Actions → App Store → Run workflow. `dry_run` (включён по умолчанию) собирает и проверяет ipa без загрузки; `force` — выпустить без изменений в коде; `dry_run` + `force` работает и во время проверки.
- **Замена версии на проверке:** ручной запуск с `replace` (и `dry_run` выключен) загружает новый билд, затем снимает с проверки версию в `WAITING_FOR_REVIEW`, переименовывает её в версию из `pubspec.yaml` и отправляет заново. Версию в `IN_REVIEW` не трогает. Если запуск упал после отмены, повторите с `replace`.
- **«Что нового»:** «Исправления ошибок и улучшения.» / «Bug fixes and improvements.» Свой текст — `fastlane/release_notes/<locale>.txt` (`ru.txt`, `en-US.txt`), берётся, если файл менялся после последнего тега.
- **Снимки:** `fastlane/screenshots/*.png` (`iphone-1.png`…, 1320×2868; `ipad-1.png`…, 2064×2752), один набор на все локали, порядок по имени. Загружаются, только если менялись после последнего тега, и заменяют все снимки этих локалей, включая другие размеры экранов. Сама смена снимков выпуск не запускает: нужен запуск с `force`.
- **Секреты** (окружение `appstore` в настройках GitHub): `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8` (весь текст файла .p8). Ключ App Store Connect API нужен с ролью **Admin**: без неё облачная подпись не работает. Без секретов запуск зелёный и ничего не делает.
