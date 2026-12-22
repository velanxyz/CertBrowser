# CertBrowser для iPhone

Личная сборка 1.0.1 на базе [Firefox для iOS 162.1.1](https://github.com/mozilla-mobile/firefox-ios/tree/firefox-v162.1.1). Команды ниже запускайте из корня репозитория.

## Сборка и данные

Понадобятся Xcode (проверено на 27.3), Node.js и npm. В **Xcode → Settings → Locations → Command Line Tools** выберите Xcode.

В свежем клоне выполните обе команды. [Скрипт подготовки](../../../bootstrap.sh) устанавливает зависимости и Git-хуки, а также удаляет папки `.venv` внутри проекта.

```sh
bash ./bootstrap.sh firefox
open firefox-ios/Client.xcodeproj
```

В Xcode выберите схему **Fennec** и конфигурацию **Debug**.

**Симулятор.** Выберите модель iPhone и нажмите **⌘R**.

**Свой iPhone.** Войдите в **Xcode → Settings → Apple Accounts**. Создайте файл `firefox-ios/Client/Configuration/CertBrowserPersonal.local.xcconfig` и укажите свой Team ID и уникальный Bundle ID.

```xcconfig
CERTBROWSER_DEVELOPMENT_TEAM = YOUR_TEAM_ID
MOZ_BUNDLE_ID = YOUR_UNIQUE_BUNDLE_ID
```

Выберите подключённый iPhone и нажмите **⌘R**. При обновлении сохраните оба идентификатора и установите приложение поверх старой версии.

Файл подписи исключён из Git. [Профиль](../../../BrowserKit/Sources/Common/Utilities/AppInfo.swift) хранится в `Library/Application Support/profile.profile` или, для старых установок, в `Documents/profile.profile`.

## Сертификаты Минцифры

[CertBrowser](MinistryCertificateTrust.swift) сначала проверяет соединение средствами iOS. При ошибке доверия или построения цепочки браузер повторяет проверку с [Russian Trusted Root CA](../Assets/RussianTrustedRootCA.der). Эта настройка также действует для загрузок, временных документов и значков сайтов.

Чтобы сверить SHA-256 и срок действия встроенного сертификата, запустите [скрипт проверки](check-root.sh).

```sh
firefox-ios/Client/CertBrowser/check-root.sh
```

При замене корня сверьте DER с [исходным сертификатом](https://gu-st.ru/content/lending/russian_trusted_root_ca_pem.crt), обновите отпечаток в скрипте и тест имени и срока. Скрипт предупреждает за 90 дней до истечения срока.

## Обновление Firefox

Один раз добавьте репозиторий Mozilla и загрузите тег текущей версии. Если `upstream` уже настроен, пропустите первую команду.

```sh
git remote add upstream https://github.com/mozilla-mobile/firefox-ios.git
git fetch upstream tag "firefox-v$(cat version.txt)"
```

1. Запустите [пробное слияние](check-update.sh) командой `firefox-ios/Client/CertBrowser/check-update.sh`. Для проверки без сети передайте локальный тег.
2. Объедините выбранный тег с проектом во временной ветке. Сверьте изменения с [политикой функций](CertBrowserFeaturePolicy.swift). Проверьте запуск служб, хранение профиля и обработку сертификатов.
3. В [конфигурации](../Configuration/CertBrowserPersonal.xcconfig) задайте `APP_VERSION` по `version.txt` и обновите `CERTBROWSER_VERSION`. Исправьте версии в начале этого файла.
4. Выполните проверки ниже. Для iPhone дополнительно запустите `firefox-ios/Client/CertBrowser/check-build.sh "/путь/к/Client.app"` и `codesign --verify --deep --strict "/путь/к/Client.app"`. Проверьте обновление поверх старой версии на тестовом профиле.

## Проверки

```sh
python3 firefox-ios/Client/CertBrowser/test_check_update.py
python3 firefox-ios/Client/CertBrowser/run-tests.py
```

Первая команда проверяет обновление без сети. Вторая создаёт временный симулятор iPhone 16 и удаляет его после тестов. Нужны среда симулятора iOS и доступ к сайтам банков.

[Набор тестов](run-tests.py) проверяет сертификаты, загрузку банковского PDF, профиль, настройки и главную страницу. При добавлении сценариев обновите список. Скрипт сверяет его с отчётом Xcode и сообщает о пропусках.

[План UnitTest](../../firefox-ios-tests/Tests/UnitTest.xctestplan) исключает три проверки ещё до формирования отчёта. Это снимок выбранной вкладки, событие входа по почте и событие ошибки CPU. Они не входят в число выполненных тестов.
