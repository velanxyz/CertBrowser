# CertBrowser для iPhone

Личная сборка от 12 декабря 2026 года на базе Firefox для iOS 162.0.

## Основа и первая сборка

- Исходная версия — тег Mozilla `firefox-v162.0`, коммит `3aa6b9aad1`. Сохраняем историю Mozilla, чтобы обновляться слиянием следующих релизных тегов.
- Приложение предназначено для двух человек. Используем бесплатную Personal Team в Xcode. Публикацию в App Store обсудим отдельно.
- Для разработки используем схему `Fennec` и конфигурацию `Debug`. Параметры подписи храним локально.
- За прежней реализацией можно обращаться к веткам `upgrade/firefox-161.1-base` и `velanxyz/archive-certbrowser-160`. Это справочные материалы. Сборку и тесты запускаем на новой базе.

## Что видит пользователь

| Область | Решение |
|---|---|
| Название | CertBrowser. В личной сборке имя задано для iOS и текстов с подстановкой названия приложения. Иконка пока исходная. |
| Интерфейс | Сохраняем главную страницу, вкладки, адресную строку, меню и темы Firefox. Шапка главной страницы показывает название CertBrowser рядом с исходной иконкой. Приветствие и уведомление о конфиденциальности используют [локальный экран](CertBrowserInfo.swift). В разделе «О приложении» оставлены версия и лицензии. |
| Тексты | Заменяем Firefox там, где так называется само приложение. Сохраняем имена сторонних продуктов, авторство и лицензии. Для собственных экранов есть русский и английский тексты. В личной сборке [скрипт](permission-prompts.py) подставляет имя из приложения в системные запросы разрешений перед подписью. Исходные переводы Mozilla не меняются. Внешняя справка остаётся справкой Mozilla. |
| Поиск | Google по умолчанию, если он входит в список региона и у профиля нет сохранённого порядка. Сохраняем стандартный выбор поисковиков и выбор пользователя после обновления. |
| Языки | Пока оставляем все локализации. Избегаем ручной правки каждого перевода. |
| Личные данные | Сохраняем локальный менеджер паролей, автозаполнение, карты и адреса. Отключаем вход в аккаунт Mozilla и облачную синхронизацию. |
| Браузер | Сохраняем приватные вкладки, закладки, историю, загрузки, защиту от отслеживания, блокировку рекламы, переводы и режим чтения. |

### Стартовые ярлыки

[TopSitesProvider](../../Providers/TopSitesProvider.swift) предлагает [Т-Банк](https://www.tbank.ru/auth/login/) и [Сбер](https://online.sberbank.ru/) вместо региональной подборки сайтов. Оба ярлыка используют локальный символ банка. На симуляторе страницы входа открылись на `id.tbank.ru` и `online.sberbank.ru`. Адрес Сбера указан в [справке банка](https://www.sberbank.ru/retail/ru/person/help/dist_services_faq/1602). Для следующих сайтов сначала проверяем официальный адрес, перенаправления и работу с включённым и выключенным доверием.

Закреплённые сайты имеют приоритет. Удалённый ярлык исключается из списка предложенных сайтов. Сайт может появиться в истории посещений. Ярлыки не влияют на доверие к сертификатам.

## Доверие к сертификатам Минцифры

В сборку входит [Russian Trusted Root CA](../Assets/RussianTrustedRootCA.der). 12 декабря 2026 года сверили его байты с [сертификатом Госуслуг](https://gu-st.ru/content/lending/russian_trusted_root_ca_pem.crt) после преобразования PEM в DER. Срок действия с 1 марта 2022 по 27 февраля 2032 года, 21:04:15 UTC. Отпечаток SHA-256 `D2:6D:2D:02:31:B7:C3:9F:92:CC:73:85:12:BA:54:10:35:19:E4:40:5D:68:B5:BD:70:3E:97:88:CA:8E:CF:31`.

Переключатель «Доверять сертификатам Минцифры» находится в настройках в разделе «Просмотр сайтов». Изменение вступает в силу после полного перезапуска приложения. Проверку выполняет [MinistryCertificateTrust](MinistryCertificateTrust.swift).

- Корневой сертификат поставляется с приложением. Устанавливать профиль доверия на iPhone не требуется.
- По умолчанию доверие включено. В настройках есть переключатель. Дополнительное доверие действует для любого домена, если его цепочка корректно проверяется до встроенного корня.
- Сначала используем системную проверку. Дополнительный корень пробуем только при ошибках доверия к корню или построения цепочки. Сохраняем проверки имени хоста и срока действия. Точка интеграции — [handleServerTrust](../Frontend/Browser/BrowserViewController/Extensions/BrowserViewController+WebViewDelegates.swift).
- Значок у адреса отражает проверенную цепочку текущей страницы. Нажатие открывает сведения об издателе и сроке действия. При переходах и смене вкладки проверяем, что старый значок не остаётся.
- В тестах покрываем корректную цепочку, обычный системный сертификат, чужой корень с тем же именем, неверный домен, истёкший срок и отключение доверия. Перед включением корня в сборку фиксируем источник, отпечаток и срок действия.

## Что отключаем и где проверяем

Собственный код держим в этой папке. Оригинальные файлы Firefox меняем в точках подключения. Не удаляем целые модули ради скрытия функций.

| Компонент | Реализация |
|---|---|
| VPN, Quick Answers, пересказ, Relay, Google Lens, FoxDash | [Политика функций](CertBrowserFeaturePolicy.swift) проверяется до чтения флагов и сохранённых предпочтений. Отдельно ограничены прямые пути запуска. |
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

## Обновление Firefox

1. Запустить `firefox-ios/Client/CertBrowser/check-update.sh` из корня проекта. Базовая версия берётся из файла `version.txt` в HEAD. Команда находит последний числовой тег Firefox в `upstream`, загружает его при отсутствии и сравнивает идентификаторы тегов. Локальные теги не перезаписываются.
2. Для проверки конкретного локального тега без сети передать имя аргументом, например `firefox-ios/Client/CertBrowser/check-update.sh firefox-v162.0`. [Скрипт](check-update.sh) сначала перечисляет файлы, которые меняли и мы, и Mozilla с момента базового релиза. Сверяем поведение в этих файлах даже при автоматическом слиянии. Далее скрипт показывает изменения важных файлов и флагов и вызывает `git merge-tree` для пробного слияния. Он учитывает только коммиты. Ветка, индекс и рабочие файлы не меняются. При конфликте код возврата равен 1.
3. Просмотреть новые службы, подпись, настройки и обработку сертификатов. На чистом `main` слить проверенный тег, сохранить исправления Mozilla и повторить проверки ниже. После изменений JavaScript выполнить `npm run build`.
4. Сверить версию в `version.txt` с тегом и обновить этот документ. Тест скрипта запускается командой `python3 firefox-ios/Client/CertBrowser/test_check_update.py` без доступа к сети. GitHub Actions отключены в настройках репозитория.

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

## Проверка личной сборки

На отдельном симуляторе iPhone с iOS 27.2 проверили обычный запуск на русском языке. В предыдущем расширенном прогоне прошли 755 модульных тестов. После изменений запуска, поиска и ярлыков прошли 250 модульных и 4 интерфейсных теста из набора ниже. Тест кэша Monitor использует локальные данные. Через 71 час запросов нет, через 73 часа браузер проверяет ETag и скачивает список при его изменении. Для интерфейсных тестов нужны сеть и доступные страницы Т-Банка, Сбера и example.com. Тесты сбрасывают профиль на выбранном симуляторе. Платёжные и личные данные не вводятся.

```sh
xcodebuild test -project firefox-ios/Client.xcodeproj -scheme Fennec \
  -destination "platform=iOS Simulator,id=$UDID" -testPlan UnitTest \
  -only-testing:ClientTests/BrowserViewControllerTests/testPersonalStartupUpdatesBreachesWithoutUsageCounts \
  -only-testing:ClientTests/BreachAlertsTests \
  -only-testing:ClientTests/StringExtensionsTests \
  -only-testing:ClientTests/SearchSettingsTableViewControllerTests \
  -only-testing:ClientTests/SearchViewControllerTest \
  -only-testing:ClientTests/SearchViewModelTests \
  -only-testing:ClientTests/TopSitesManagerTests \
  -only-testing:ClientTests/NotificationSurfaceManagerTests \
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
  -only-testing:ClientTests/MinistryCertificateTrustTests

xcodebuild test -project firefox-ios/Client.xcodeproj -scheme Fennec \
  -destination "platform=iOS Simulator,id=$UDID" -testPlan FullFunctionalTestPlan \
  -parallel-testing-enabled NO \
  -only-testing:XCUITests/TrackingProtectionTests/testSberShortcutUsesVerifiedCertificate \
  -only-testing:XCUITests/TrackingProtectionTests/testPersonalWelcomeAndCertificateShortcut \
  -only-testing:XCUITests/TrackingProtectionTests/testMinistryCertificateSealOpensDetailsAndClearsAfterNavigation \
  -only-testing:XCUITests/TrackingProtectionTests/testMinistryCertificateTrustCanBeDisabledOnRelaunch
```

Проверили открытие обеих страниц входа, сведения о цепочке и исчезновение значка при переходе на обычный HTTPS-сайт. После выключения доверия и перезапуска оба банка показали предупреждение TLS. Проверка на физическом iPhone и анализ трафика за полный сеанс остаются отдельными задачами.

Сборку для устройства проверили командой `xcodebuild build -project firefox-ios/Client.xcodeproj -scheme Fennec -destination 'generic/platform=iOS'`. Подпись прошла `codesign --verify --deep --strict`. Файл корневого сертификата в собранном приложении совпал с проверенным DER. Для повторной подписи используйте тот же локальный идентификатор приложения.
