# CertBrowser для iPhone

Личная сборка 1.0.1 на базе Firefox для iOS 162.1.1 (тег `firefox-v162.1.1`, коммит `0d5a8872b1`).

## Основа и первая сборка

- Исходная версия — тег Mozilla `firefox-v162.0`, коммит `3aa6b9aad1`. Сохраняем историю Mozilla, чтобы обновляться слиянием следующих релизных тегов.
- Приложение предназначено для двух человек. Используем бесплатную Personal Team в Xcode. Публикацию в App Store обсудим отдельно.
- Для разработки используем схему `Fennec` и конфигурацию `Debug`. Параметры подписи храним локально.
- За прежней реализацией можно обращаться к веткам `upgrade/firefox-161.1-base` и `velanxyz/archive-certbrowser-160`. Это справочные материалы. Сборку и тесты запускаем на новой базе.

## Что видит пользователь

| Область | Решение |
|---|---|
| Название | CertBrowser. В личной сборке имя задано для iOS и текстов с подстановкой названия приложения. Системная иконка «Орбита» поддерживает светлый, тёмный, тонированный и прозрачный режимы. |
| Интерфейс | Сохраняем главную страницу, вкладки, адресную строку, меню и темы Firefox. Шапка главной страницы показывает название CertBrowser рядом со знаком «Орбита». Приветствие и уведомление о конфиденциальности используют [локальный экран](CertBrowserInfo.swift). В разделе «Приватность» находятся настройки сертификатов, а в разделе «О браузере» — уведомление о конфиденциальности, приветствие, версия и лицензии. |
| Тексты | Заменяем Firefox там, где так называется само приложение. Сохраняем имена сторонних продуктов, авторство и лицензии. Для собственных экранов есть русский и английский тексты. В личной сборке [скрипт](permission-prompts.py) подставляет имя из приложения в системные запросы разрешений перед подписью. Исходные переводы Mozilla не меняются. В настройках убраны отправка отзывов и переход в справку Mozilla. Убраны ссылки на неё в приватных вкладках, подсказках менеджера паролей, защите от отслеживания, блокировке рекламы и предупреждении о сертификате. |
| Поиск | Google по умолчанию, если он входит в список региона и у профиля нет сохранённого порядка. Сохраняем стандартный выбор поисковиков и выбор пользователя после обновления. |
| Языки | Пока оставляем все локализации. Избегаем ручной правки каждого перевода. |
| Личные данные | Сохраняем локальный менеджер паролей, автозаполнение, карты и адреса. Отключаем вход в аккаунт Mozilla и облачную синхронизацию. |
| Браузер | Сохраняем приватные вкладки, закладки, историю, загрузки, защиту от отслеживания, блокировку рекламы, переводы и режим чтения. |

### Версия и оформление

- Версию приложения задаёт `CERTBROWSER_VERSION` в [личной конфигурации](../Configuration/CertBrowserPersonal.xcconfig). iOS показывает её из `CFBundleShortVersionString`. Для миграций данных и совместимости сайтов `AppInfo.appVersion` использует версию Firefox из `FirefoxBaseVersion`.
- [Системная иконка](../Assets/LiquidGlassAppIcons/CertBrowser.icon) редактируется в Icon Composer. Слои сгиба, ленты и стрелки имеют отдельные SVG для белого и чёрного фонов. При изменении формы обновите и [знак в интерфейсе](../Assets/Images.xcassets/OrbitMark.imageset). Он используется на [экране запуска](../Application/CertBrowserLaunch.xib), в приветствии, на главной и в меню.
- В личной сборке исключены каталог альтернативных иконок, три системные иконки Firefox и старый экран запуска. При обновлении проверяйте параметры цели Client и список ресурсов. Для остальных целей сохранены исходные настройки иконок.

### Стартовые ярлыки

В личной сборке [TopSitesProvider](../../Providers/TopSitesProvider.swift) один раз добавляет в обычные закрепления Firefox [ВТБ](https://online.vtb.ru/), [Т-Банк](https://www.tbank.ru/auth/login/) и [Сбербанк](https://online.sberbank.ru/). Адреса сверяли со справкой [ВТБ](https://www.vtb.ru/personal/karty/debetovye/) и [Сбера](https://www.sberbank.ru/retail/ru/person/help/dist_services_faq/1602). Региональная подборка отключена. Поиск и отдельная плитка Google управляются Firefox независимо.

[Хранилище закреплений](../../Storage/SQL/SQLitePinnedSites.swift) добавляет недостающие сайты одной транзакцией после закреплений пользователя. Если на том же нормализованном хосте уже есть закрепление, сохраняются его адрес и подпись. Учитываются ранее удалённые предложения. После успешной записи в настройках профиля появляется ключ `certBrowser.initialBankPins.v1`. При последующих запусках пользователь может откреплять и удалять ярлыки без повторного закрепления. Как и другие посещённые сайты, они могут появиться в истории.

Иконки загружает Firefox. При пустом кэше он может обратиться к странице банка и серверу иконки ещё до нажатия. Для закреплений на главной [проверка сертификата](../../../BrowserKit/Sources/SiteImageView/FaviconServerTrust.swift) при получении HTML и картинки использует тот же переключатель доверия, что и браузер. Иконки не встроены в приложение. При ошибке загрузки действует штатная замена Firefox. Вид иконки не подтверждает подлинность сайта.

На симуляторе iPhone 16 с iOS 27.2 проверили обычный запуск с пустым кэшем. На главной показались три разных иконки банков. В отдельной проверке на тестовом профиле после перезапуска иконки сохранились без новых запросов к банкам в течение 13 секунд. UI-тесты открыли все три сайта и проверили значок сертификата.

## Доверие к сертификатам Минцифры

В сборку входит [Russian Trusted Root CA](../Assets/RussianTrustedRootCA.der). 12 декабря 2026 года сверили его байты с [сертификатом Госуслуг](https://gu-st.ru/content/lending/russian_trusted_root_ca_pem.crt) после преобразования PEM в DER. Срок действия с 1 марта 2022 по 27 февраля 2032 года, 21:04:15 UTC. Отпечаток SHA-256 `D2:6D:2D:02:31:B7:C3:9F:92:CC:73:85:12:BA:54:10:35:19:E4:40:5D:68:B5:BD:70:3E:97:88:CA:8E:CF:31`.

В настройках откройте «Приватность» → «Сертификаты Минцифры». В списке показано действующее состояние доверия, внутри — выбранное значение и срок действия корня. Если значения различаются, под переключателем появляется напоминание о полном перезапуске приложения. Проверку выполняет [MinistryCertificateTrust](MinistryCertificateTrust.swift).

[Загрузчик файлов](../Frontend/Browser/DownloadHelper/Download.swift) и [временные документы](../TabManagement/Document/TemporaryDocument.swift) используют тот же переключатель при запросе доверия серверу. Для временных документов выделена отдельная сессия URLSession, чтобы соединения с дополнительным доверием не использовались другими службами приложения. Правила доверия iOS за пределами браузера не меняются.

- Корневой сертификат поставляется с приложением. Устанавливать профиль доверия на iPhone не требуется.
- По умолчанию доверие включено. В настройках есть переключатель. Дополнительное доверие действует для любого домена, если его цепочка корректно проверяется до встроенного корня.
- Сначала используем системную проверку. Дополнительный корень пробуем только при ошибках доверия к корню или построения цепочки. Сохраняем проверки имени хоста и срока действия. Точка интеграции — [handleServerTrust](../Frontend/Browser/BrowserViewController/Extensions/BrowserViewController+WebViewDelegates.swift).
- Значок у адреса отражает проверенную цепочку текущей страницы. Нажатие показывает домен и срок действия сертификата сайта. Нажмите «Цепочка сертификатов», чтобы увидеть всю проверенную цепочку. При переходах и смене вкладки проверяем, что старый значок не остаётся.
- В тестах покрываем корректную цепочку, обычный системный сертификат, чужой корень с тем же именем, неверный домен, истёкший срок и отключение доверия. Перед включением корня в сборку фиксируем источник, отпечаток и срок действия.

### Как проверить встроенный корень

Срок в настройках относится к встроенному корню, срок в окне у адресной строки — к сертификату открытого сайта. Даты показаны в часовом поясе устройства. Для сверки отпечатка используйте команду `openssl x509 -inform DER -in firefox-ios/Client/Assets/RussianTrustedRootCA.der -noout -fingerprint -sha256` из корня репозитория.

При включённом доверии [напоминание на главной](RootExpiryBanner.swift) появляется за 90 дней до окончания срока. Если его закрыть, оно вернётся за 30 дней. После истечения срока сообщение остаётся видимым. Для нового сертификата отсчёт начинается заново. Дата отображается в часовом поясе устройства. Для замены сертификата требуется обновление приложения.

[Проверка корня](check-root.sh) сверяет SHA-256 файла DER в пакете приложения перед подписью личной сборки. Несовпадение или истечение срока останавливает сборку. За 90 дней до окончания срока Xcode выдаёт предупреждение. При замене корня сверьте новый сертификат с официальным источником, затем обновите DER, ожидаемый отпечаток, тест и этот документ. Проверка исходного DER без сборки запускается командой `firefox-ios/Client/CertBrowser/check-root.sh`.

## Что отключаем и где проверяем

Собственный код держим в этой папке. Оригинальные файлы Firefox меняем в точках подключения. Не удаляем целые модули ради скрытия функций.

| Компонент | Реализация |
|---|---|
| VPN, Quick Answers, пересказ, Relay, Google Lens, FoxDash | [Политика функций](CertBrowserFeaturePolicy.swift) проверяется до чтения флагов и сохранённых предпочтений. При запуске и возврате в приложение пропускаем проверку модели Apple Intelligence для пересказа. Настройку языка пересказа не переносим. В меню разработчика скрыты инструменты VPN, Quick Answers и Firefox Suggest. |
| Firefox Suggest, популярные запросы, спонсорские ярлыки, рекомендованные статьи, опросы | Отключены в личной сборке. Подсказки выбранного поисковика, история и закладки остаются. |
| Удалённые эксперименты | [Experiments](../Experiments/Experiments.swift) использует NimbusDisabled с локальными значениями. |
| Mozilla Account и Sync | [AppLaunchUtil](../Application/AppLaunchUtil.swift) завершает этап запуска без входа. [Profile](../../Providers/Profile.swift) открывает локальные хранилища без RustSyncManager. Поиск пропускает чтение и фильтрацию вкладок с других устройств. |
| Телеметрия и маркетинг | В личной сборке не запускаем Glean, отправку ежедневных отчётов, автоматические отчёты о сбоях и отслеживание конверсий. Отдельные вызовы метрик в исходниках Firefox остаются. |

## Сеть и фоновые задачи

- При запуске [браузер](../Frontend/Browser/BrowserViewController/Views/BrowserViewController.swift) сохраняет штатную загрузку общего списка утечек Mozilla Monitor. В личной сборке для этого не собираем статистику о паролях, картах, адресах и закладках.
- [Клиент Monitor](../Frontend/PasswordManagement/BreachAlertsClient.swift) обращается к `/hibp/breaches` без логинов и паролей. [Менеджер](../Frontend/PasswordManagement/BreachAlertsManager.swift) использует локальный файл `breaches.json` в течение трёх дней, затем сверяет ETag. При отсутствии пригодного кэша список может понадобиться раньше. Сравнение домена и даты смены пароля с записями об утечках выполняется на устройстве.
- [AppDelegate](../Application/AppDelegate.swift) пропускает подготовку данных для отсутствующего виджета и отменяет запланированное обновление сообщений Mozilla. Обычные запросы сайтов, настройки поиска, списки защиты, обновление обоев и загрузка ресурсов переводчика остаются доступны.

12 декабря 2026 года на отдельном симуляторе iOS 27.2 проверили запуск, уход в фон и возврат в приложение. На экране приветствия в системном журнале видны обращения к сетевой подсистеме для `firefox.settings.services.mozilla.com` и `firefox-settings-attachments.cdn.mozilla.net`.

На главной странице запрос к `monitor.firefox.com/hibp/breaches` получил перенаправление HTTP 301 на `monitor.mozilla.org`. Сервер вернул HTTP 429 при первом и повторном запуске. Файл списка на чистом профиле не появился. В такой ситуации нельзя рассчитывать на предупреждения об утечках.

После изменения фоновых задач журнал показывает отмену запланированного обновления сообщений без новой заявки. Одно упоминание домена не подтверждает передачу данных. В Instruments использовали журнал процесса Client. Экспорт HAR оказался пустым, отдельные процессы WebKit и трафик реального iPhone полностью не проверены.

В личной сборке меню ярлыков больше не создаёт провайдер рекламных плиток и обработчик статистики их показов и кликов. До изменения в контейнере тестовой установки присутствовала база `ads-client-staging.db`. Само наличие файла не доказывает отправку данных. На чистом симуляторе после четырёх запусков главной страницы база не появилась. Старые файлы в профилях пользователей не удаляем.

## Обновление Firefox

1. Запустить `firefox-ios/Client/CertBrowser/check-update.sh` из корня проекта. Базовая версия берётся из файла `version.txt` в HEAD. Команда находит последний числовой тег Firefox в `upstream`, загружает его при отсутствии и сравнивает идентификаторы тегов. Локальные теги не перезаписываются.
2. Для проверки конкретного локального тега без сети передать имя аргументом, например `firefox-ios/Client/CertBrowser/check-update.sh firefox-v162.1.1`. [Скрипт](check-update.sh) сначала перечисляет файлы, которые меняли и мы, и Mozilla с момента базового релиза. Сверяем поведение в этих файлах даже при автоматическом слиянии. Далее скрипт показывает изменения важных файлов и флагов и вызывает `git merge-tree` для пробного слияния. Он учитывает только коммиты. Ветка, индекс и рабочие файлы не меняются. При конфликте код возврата равен 1.
3. Просмотреть новые службы, подпись, настройки и обработку сертификатов. В ветке обновления объединить проверенный тег с текущей базой и повторить проверки ниже. Скрипт подсвечивает новые обращения к сервисам по характерным строкам в Swift. Проверять нужно и обращения до проверки флага, например при создании индикатора VPN. После изменений JavaScript выполнить `npm run build`.
4. В `CertBrowserPersonal.xcconfig` указать полную версию Firefox из `version.txt` в `APP_VERSION` и номер личной сборки в `CERTBROWSER_VERSION`. В теге 162.1.1 исходный `version.xcconfig` содержит только 162.1. Скрипт сверяет закоммиченную конфигурацию с версией базы.
5. Если после обновления MozillaRustComponents компилятор сообщает об устаревшем модуле для `loginsFFI.h`, повторить сборку в отдельном каталоге `-derivedDataPath`. Переустанавливать Xcode для этого не нужно.
6. Перед установкой выполнить `firefox-ios/Client/CertBrowser/check-build.sh "/путь/к/Client.app"`. Скрипт проверяет имя и версии, параметры иконки и запуска и фактический файл корневого сертификата. Обновить этот документ. Для проверки логики `check-update.sh` без сети запустить `python3 firefox-ios/Client/CertBrowser/test_check_update.py`. GitHub Actions отключены в настройках репозитория.

## Проверка исходной сборки

12 декабря 2026 года на коммите `9cfeb21ab3` исходники приложения совпадали с `firefox-v162.0`. Xcode 27.2 собрал схему `Fennec`. На чистом симуляторе iPhone 18 Pro с iOS 27.2 открылся первый экран приветствия Firefox на русском языке.

Для повторения на подготовленном рабочем месте из корня репозитория укажите UDID загруженного симулятора в переменной `UDID`.

```sh
npm ci
npm run build
xcodebuild build -project firefox-ios/Client.xcodeproj -scheme Fennec \
  -destination "platform=iOS Simulator,id=$UDID"
```

Запустите схему в Xcode на том же симуляторе. При проверке первого запуска используйте отдельный симулятор, чтобы сохранить данные предыдущей установки.

## Личная сборка

В Xcode откройте `firefox-ios/Client.xcodeproj` и выберите схему `Fennec`. Конфигурация Debug использует [CertBrowserPersonal.xcconfig](../Configuration/CertBrowserPersonal.xcconfig). Она наследует настройки Firefox и исключает расширения из сборки. Менеджер паролей внутри браузера остаётся, системное расширение автозаполнения в других приложениях в эту сборку не входит.

Для запуска на iPhone укажите команду и свой идентификатор приложения в `firefox-ios/Client/Configuration/CertBrowserPersonal.local.xcconfig`. Этот файл исключён из Git. Для обновления уже установленной личной сборки сохраните оба прежних значения.

```xcconfig
CERTBROWSER_DEVELOPMENT_TEAM = YOUR_TEAM_ID
MOZ_BUNDLE_ID = YOUR_UNIQUE_BUNDLE_ID
```

В личной сборке настройки хранятся в стандартном хранилище приложения. Новые профили, вкладки и окна находятся в `Library/Application Support/profile.profile`. Если уже существует `Documents/profile.profile` от предыдущей личной сборки, продолжаем использовать его без переноса файлов.

### Объём и повторный запуск

12 декабря 2026 года в Debug для iPhone обнаружили 18,28 МиБ тестовых данных. Для личной сборки под `iphoneos` этап Populate test-fixtures теперь пропускает их и очищает остатки предыдущей сборки в каталоге продукта. Для запуска тестов с этими данными на устройстве задайте `CERTBROWSER_INCLUDE_TEST_FIXTURES=YES`. Для симулятора они по-прежнему копируются.

До замены иконок в универсальной сборке для `generic/platform=iOS` сумма размеров файлов составила 407,79 МиБ. Из них 178,13 МиБ занимает Assets.car, 110,39 МиБ — Frameworks и 93,08 МиБ — Client.debug.dylib. Состав ресурсов зависит от целевого устройства. Для прямого сравнения размеров выбирайте одинаковый destination. В этом замере присутствовали все локализации и альтернативные иконки.

13 декабря 2026 года после замены иконок повторили замер для `generic/platform=iOS` в Debug. Сумма размеров файлов в Client.app составила 249,16 МиБ, из них Assets.car занимает 19,18 МиБ, Frameworks — 110,42 МиБ, Client.debug.dylib — 93,40 МиБ. Экономия относительно предыдущего замера составила 158,63 МиБ. На устройстве размер зависит от модели. Если после обновления Xcode копирует старые PNG AppIcon_Developer из кэша, очистите папку сборки через Product → Clean Build Folder.

13 декабря 2026 года по карте линковки `Client.debug.dylib` для arm64 суммарный размер символов QuickAnswersKit, VPNKit и LLMKit составил около 0,99 МиБ (677 629, 201 599 и 160 750 байт соответственно). Эта оценка охватывает символы трёх объектных файлов. Реальную экономию места можно измерить только сравнением двух сборок. Зависимости оставляем для совместимости с обновлениями Firefox.

На симуляторе iPhone SE 3 с iOS 27.2 в Debug замерили время от команды запуска до обнаружения обоих банковских ярлыков на снимке экрана. Первый запуск с пропуском приветствия занял 3,74 с. После завершения процесса повторные запуски заняли 5,16, 3,59 и 4,02 с. Через 4 с после появления ярлыков RSS основного процесса при повторных запусках был в пределах 484–486 МиБ. В замер времени вошли расходы на simctl и снимки экрана. Для оценки на физическом iPhone нужны отдельные замеры, включая WebKit и расход энергии.

## Проверка личной сборки

При переходе на 162.1.1 проверили обновление поверх 162.0 на отдельном симуляторе iPhone 14 Pro с iOS 27.3. В старом тестовом профиле задали `profile.trustMinistryCertificates = false`. После обновления и запуска версия профиля стала `162.1.1`, значение доверия осталось `false`. На физический iPhone эту версию не устанавливали.

19 декабря 2026 года на iOS 27.3 прошли 707 выбранных модульных тестов по сводке Xcode. В плане UnitTest снова включили обе проверки VersionSettingTests. Проверили все 17 сценариев интерфейса ниже. В первом прогоне тест обычного ярлыка остановился на приветствии, а тест приватной истории не смог открыть меню истории. При отдельном повторе оба прошли без изменений кода. Для проверки менеджера паролей использовали английскую клавиатуру симулятора.

Проверили переходы в ВТБ, Сбер и Т-Банк, индикатор сертификата и поведение после отключения доверия. При включённом доверии браузер скачал PDF ВТБ размером 401 825 байт с заголовком `%PDF-1.5` и маркером конца `%%EOF`. При отключённом доверии после перезапуска появилось предупреждение без кнопки загрузки. У сборки для iPhone проверили подпись, версии, ресурсы и встроенный корневой сертификат.

Для повторного прогона используйте чистый симулятор. Модульные тесты `HTTPDownloadTests` проверяют создание сессии и освобождение объектов. Им не нужен реальный ответ сервера. Запросы этих тестов ограничены кэшем, чтобы до UI-теста загрузки не появлялись посторонние файлы.

13 декабря 2026 года на симуляторе прошли 120 выбранных модульных тестов и 6 проверок интерфейса. Проверили приветствие, переход в Т-Банк, настройки в тёмной теме, карточку сертификата, приватность, раздел с версией и отключение доверия после перезапуска. Для сроков в 90 и 30 дней и после окончания действия использовали тестовые даты. В подписанной сборке под iOS сверили версии, отпечаток корня, ресурс запуска и системную иконку для iPhone и iPad.

На отдельном симуляторе iPhone SE 3 с iOS 27.2 проверили личную сборку. В наборе до изменения ярлыков прошли 278 модульных тестов. В тесте паролей использовали английскую системную клавиатуру симулятора, которую ожидает штатная проверка Firefox. Профиль изолирован. Временная тестовая запись для `profile.example` сохранилась после перезапуска. При установке поверх предыдущей сборки без удаления приложения сравнили SHA-256 всех 24 файлов профиля `profile.testProfile` до и после установки. Содержимое совпало. После повторного запуска запись была видна в менеджере паролей. Перенос между разными командами подписи и удаление приложения не проверяли.

Тест кэша Monitor использует локальные данные. Через 71 час запросов нет, через 73 часа браузер проверяет ETag и скачивает список при его изменении. Для интерфейсных тестов нужны сеть и доступные страницы ВТБ, Т-Банка, Сбера и example.com. Тесты сбрасывают профиль на выбранном симуляторе. Платёжные и личные данные не вводятся.

```sh
xcodebuild test -project firefox-ios/Client.xcodeproj -scheme Fennec \
  -destination "platform=iOS Simulator,id=$UDID" -testPlan UnitTest \
  -only-testing:ClientTests/BrowserViewControllerTests/testPersonalStartupUpdatesBreachesWithoutUsageCounts \
  -only-testing:ClientTests/BreachAlertsTests \
  -only-testing:ClientTests/StringExtensionsTests \
  -only-testing:ClientTests/SearchSettingsTableViewControllerTests \
  -only-testing:ClientTests/SearchViewControllerTest \
  -only-testing:ClientTests/SearchViewModelTests \
  -only-testing:ClientTests/TopSitesMiddlewareTests \
  -only-testing:ClientTests/TopSitesManagerTests \
  -only-testing:ClientTests/NotificationSurfaceManagerTests \
  -only-testing:ClientTests/VPNStatusPillPresenterTests \
  -only-testing:ClientTests/VPNMiddlewareTests \
  -only-testing:ClientTests/ToolbarStateTests \
  -only-testing:ClientTests/AddressBarStateTests \
  -only-testing:ClientTests/AddressToolbarContainerLensTests \
  -only-testing:ClientTests/TrailingPageActionsBuilderTests \
  -only-testing:ClientTests/ToolbarMiddlewareTests \
  -only-testing:ClientTests/HomepageViewControllerTests \
  -only-testing:ClientTests/VersionSettingTests \
  -only-testing:ClientTests/TelemetryWrapperTests \
  -only-testing:ClientTests/FeatureFlagsProviderTests \
  -only-testing:ClientTests/UserFeaturePreferenceManagerTests \
  -only-testing:ClientTests/AppLaunchUtilTests \
  -only-testing:ClientTests/ExperimentsTests \
  -only-testing:ClientTests/GleanLifecycleObserverTests \
  -only-testing:ClientTests/LaunchCoordinatorTests \
  -only-testing:ClientTests/AppSettingsTableViewControllerTests \
  -only-testing:ClientTests/SearchEnginesManagerTests \
  -only-testing:ClientTests/PasswordManagerViewModelTests \
  -only-testing:ClientTests/TopSitesHelperTests \
  -only-testing:ClientTests/BrowserViewControllerWebViewDelegateTests/testFailedDownloadClearsOnlyItsOwnTabBeforeLoadingErrorPage \
  -only-testing:ClientTests/HTTPDownloadTests \
  -only-testing:ClientTests/DownloadTests \
  -only-testing:ClientTests/DownloadHelperTests \
  -only-testing:ClientTests/TemporaryDocumentTests \
  -only-testing:ClientTests/AppleIntelligenceUtilTests \
  -only-testing:ClientTests/SummarizerPrefsMigrationTests \
  -only-testing:ClientTests/AdBlockerSettingTests \
  -only-testing:ClientTests/BlockedTrackersTableViewControllerTests \
  -only-testing:ClientTests/BlockedTrackersFooterViewTests \
  -only-testing:ClientTests/MinistryCertificateTrustTests

xcodebuild test -project firefox-ios/Client.xcodeproj -scheme Fennec \
  -destination "platform=iOS Simulator,id=$UDID" -testPlan FullFunctionalTestPlan \
  -parallel-testing-enabled NO \
  -only-testing:XCUITests/BookmarksTests/testPersonalBookmarkAndTabSurviveRelaunch \
  -only-testing:XCUITests/ActivityStreamTest/testAddToShortcutsOpensSavedWebsite \
  -only-testing:XCUITests/LoginTest/testPersonalLoginSurvivesRelaunch \
  -only-testing:XCUITests/NavigationTest/testDownloadLink \
  -only-testing:XCUITests/PrivateBrowsingTest/testPrivateTabDoesNotTrackHistory \
  -only-testing:XCUITests/SettingsTests/testPersonalCertificateSettings \
  -only-testing:XCUITests/SettingsTests/testPersonalPrivacyExplainsTrust \
  -only-testing:XCUITests/SettingsTests/testHelpOpensSUMOInTab \
  -only-testing:XCUITests/PrivateBrowsingTest/testWhoMightSeeMyActivityLink \
  -only-testing:XCUITests/TrackingProtectionTests/testPersonalDownloadWithBundledRoot \
  -only-testing:XCUITests/TrackingProtectionTests/testPersonalDownloadWithDisabledRoot \
  -only-testing:XCUITests/TrackingProtectionTests/testPersonalPrivateBankNavigation \
  -only-testing:XCUITests/TrackingProtectionTests/testVTBShortcutUsesVerifiedCertificate \
  -only-testing:XCUITests/TrackingProtectionTests/testSberShortcutUsesVerifiedCertificate \
  -only-testing:XCUITests/TrackingProtectionTests/testPersonalWelcomeAndCertificateShortcut \
  -only-testing:XCUITests/TrackingProtectionTests/testMinistryCertificateSealOpensDetailsAndClearsAfterNavigation \
  -only-testing:XCUITests/TrackingProtectionTests/testMinistryCertificateTrustCanBeDisabledOnRelaunch
```

После полного завершения приложения восстановилась вкладка с локальной страницей Example Domain, в библиотеке сохранилась закладка. Для этого сценария в UI-тестах Firefox включаем `LaunchArguments.EnableSessionRestore` с первого запуска, иначе тестовое приложение пропускает сохранение вкладок. Отдельно проверили открытие сайта по закреплённому ярлыку. В светлом и тёмном режиме проверили доступ к отпечатку из настроек, в том числе с увеличенным размером текста.

Скачали локальную тестовую HTML-страницу через контекстное меню и открыли её из списка загрузок. После посещения страницы в приватной вкладке число записей в истории не изменилось. На симуляторе iPhone 16 с iOS 27.2 [общедоступный PDF ВТБ](https://www.vtb.ru/media-files/vtb.ru/sitepages/personal/karty/debetovye/multikarta/spisok-gorodov-dostavka.pdf) открылся во вкладке. 13 декабря 2026 года после исправления ошибки доверия `-1202` этот файл сохранился через Download Link и появился в списке загрузок. Проверили размер 401 825 байт, заголовок `%PDF-1.5` и маркер `%%EOF`. При отключённом доверии после перезапуска тот же пункт меню вызвал предупреждение о сертификате до подтверждения загрузки. [Обработчик ошибки](../Frontend/Browser/BrowserViewController/Extensions/BrowserViewController+WebViewDelegates.swift) сбрасывает признак принудительной загрузки для затронутой вкладки перед открытием страницы ошибки.

На локальном HTTP-сервере проверили оба способа загрузки временных документов. При возобновлении загрузки файла размером 3 МиБ сервер вернул HTTP 206 со смещения 65 536 байт. Содержимое совпало с исходным файлом побайтно.

В приватной вкладке проверили переход из Сбера в Т-Банк и на example.com. Домен в карточке обновился, на example.com значок исчез. В обычной вкладке проверили открытие обеих страниц входа, сведения о цепочке и исчезновение значка при переходе на обычный HTTPS-сайт. После выключения доверия и перезапуска оба банка показали предупреждение TLS. Проверка на физическом iPhone и анализ трафика за полный сеанс остаются отдельными задачами.

Сборку для устройства проверили командой `xcodebuild build -project firefox-ios/Client.xcodeproj -scheme Fennec -destination 'generic/platform=iOS'`. Подпись прошла `codesign --verify --deep --strict`. Файл корневого сертификата в собранном приложении совпал с проверенным DER. Для повторной подписи используйте тот же локальный идентификатор приложения.
