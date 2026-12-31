<img src="site/icon.png" alt="Значок TimeServe" width="96">

# TimeServe

Личный журнал служения Свидетелей Иеговы: часы, повторные посещения и участки в одном телефоне.

Неофициальное приложение, не связано с организацией Свидетелей Иеговы.

<p>
  <img src="site/img/1-home.webp" alt="Таймер и календарь часов" width="200">
  <img src="site/img/3-visits.webp" alt="Список посещений" width="200">
  <img src="site/img/5-territory-detail.webp" alt="Дома и квартиры участка" width="200">
  <img src="site/img/7-house-map.webp" alt="Дом на карте" width="200">
</p>

Карта на скриншоте: © OpenStreetMap contributors.

**[Скачать для Android](https://github.com/DCDie/timeserve/releases/latest/download/timeserve-arm64-v8a.apk)** (Android 7.0 и новее). **[Скачать для iPhone](https://apps.apple.com/app/id6777764723)** в App Store.

[Сайт](https://dcdie.github.io/timeserve/) · [Политика конфиденциальности](https://dcdie.github.io/timeserve/privacy.html) · [Поддержка](https://github.com/DCDie/timeserve/issues)

## Возможности

- Таймер и ручной ввод часов, календарь по дням.
- Месячная норма по типу служения, кредит часов (ДХД), статистика за месяц и служебный год, отправка отчёта за месяц.
- Повторные посещения и изучения с историей записей.
- Участки с домами и квартирами: язык, отказ, примечания, фото.
- Метки домов на карте OpenStreetMap и маршрут в приложении карт.
- Экспорт участка в CSV и XLSX.
- Просмотр своих записей на стенде из e-stand.md (по желанию).
- Виджеты на рабочем столе Android для быстрого добавления.
- Приложение для Android само предлагает новые версии и устанавливает их по нажатию «Обновить».

## Конфиденциальность

Данные хранятся на телефоне, рекламы и аналитики нет. Карты загружаются с серверов OpenStreetMap. К e-stand.md приложение обращается, только если вы сами вошли в стенд через Telegram: вход подтверждается в приложении Telegram, а без него — на странице в браузере (при нажатии «Войти» приложение обращается к серверу Telegram, и тот видит IP-адрес). Пароль и номер Telegram приложение не видит и хранит на телефоне ключ сессии и ваше имя. Кто входил по паролю в прежней версии, остаётся в аккаунте до выхода. Версия для Android спрашивает у GitHub номер последней версии и не отправляет данные из приложения; GitHub, как любой сайт, видит IP-адрес. Подробнее: [политика конфиденциальности](https://dcdie.github.io/timeserve/privacy.html).

## Сборка из исходников

Нужен Flutter 3.47 или новее.

```sh
flutter pub get
flutter run
```

Релизная сборка для Android:

```sh
KEYSTORE=путь/к/ключу.jks KEYSTORE_PASS=пароль flutter build apk --release --split-per-abi
```

Без `KEYSTORE` APK подписывается локальным debug-ключом. Путь считается от корня репозитория, подробности в [android/app/build.gradle.kts](android/app/build.gradle.kts).
