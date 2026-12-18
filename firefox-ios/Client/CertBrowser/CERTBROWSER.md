# CertBrowser для iPhone

Личная сборка 1.0.1 на базе [Firefox для iOS 162.1.1](https://github.com/mozilla-mobile/firefox-ios/tree/firefox-v162.1.1). Команды ниже запускайте из корня репозитория.

## Сборка и данные

1. Установите зависимости командой `npm ci`. Выполните `npm run build` при первой сборке и после изменений JavaScript.
2. Откройте `firefox-ios/Client.xcodeproj`, выберите схему `Fennec` и конфигурацию `Debug`. [Личная конфигурация](../Configuration/CertBrowserPersonal.xcconfig) рассчитана на бесплатную Personal Team без расширений iOS.
3. Для iPhone создайте рядом с ней локальный файл `CertBrowserPersonal.local.xcconfig`. При обновлении сохраните прежние значения и установите приложение поверх старого.

```xcconfig
CERTBROWSER_DEVELOPMENT_TEAM = YOUR_TEAM_ID
MOZ_BUNDLE_ID = YOUR_UNIQUE_BUNDLE_ID
```

Локальный файл настроек подписи исключён из Git. Настройки хранятся в стандартном хранилище приложения. Новые профили создаются в `Library/Application Support/profile.profile`. Если уже есть `Documents/profile.profile`, [браузер продолжает использовать его](../../../BrowserKit/Sources/Common/Utilities/AppInfo.swift).

## Отличия от Firefox

- [Политика функций](CertBrowserFeaturePolicy.swift) отключает VPN, Quick Answers, пересказ, Relay, Google Lens, Firefox Suggest, спонсорские ярлыки и рекомендации на главной. Также отключены вход в аккаунт Mozilla, Sync, удалённые эксперименты, отправка телеметрии и скрытое меню разработчика. Долгое нажатие на версию копирует обе версии.
- Сохранены локальный менеджер паролей и штатная загрузка общего [списка утечек Monitor](../Frontend/PasswordManagement/BreachAlertsManager.swift). При HTTP 429 без кэша список недоступен. По умолчанию выбран Google, если он доступен в регионе и пользователь ещё не выбрал поисковик.
- [ВТБ, Т-Банк и Сбер](../../Providers/TopSitesProvider.swift) добавляются один раз как обычные закрепления. Иконки загружает браузер, поэтому при пустом кэше возможны обращения к сайтам до нажатия.
- [Приветствие и уведомление о конфиденциальности](CertBrowserInfo.swift) открываются локально. Личная сборка пропускает видео Firefox, но сохраняет графику OnboardingKit для первого запуска. При изменении «Орбиты» обновите [иконку iOS](../Assets/LiquidGlassAppIcons/CertBrowser.icon) и [знак в интерфейсе](../Assets/Images.xcassets/OrbitMark.imageset).

## Сертификаты Минцифры

[Встроенный корень](../Assets/RussianTrustedRootCA.der) действует только в браузере. Доверие включено по умолчанию для всех сайтов. Изменения в разделе «Приватность → Сертификаты Минцифры» применяются после полного перезапуска.

[Проверка](MinistryCertificateTrust.swift) сначала использует системную политику TLS. Дополнительный корень применяется только при ошибках доверия или построения цепочки. Эту же настройку используют загрузки, временные документы и иконки закреплений. В настройках показан срок корня, в окне у адресной строки — срок сертификата сайта и [цепочка](MinistryCertificateView.swift).

При замене корня сверьте DER с сертификатом из [источника](https://gu-st.ru/content/lending/russian_trusted_root_ca_pem.crt) после преобразования PEM в DER, обновите ожидаемый SHA-256 в [check-root.sh](check-root.sh) и тест имени и срока. Скрипт проверяет файл перед подписью, предупреждает за 90 дней и останавливает сборку при несовпадении отпечатка или истечении срока.

## Обновление Firefox

1. Запустите `firefox-ios/Client/CertBrowser/check-update.sh`. Нужен remote `upstream` с репозиторием Mozilla. Для проверки без сети передайте локальный тег. Скрипт сравнивает только коммиты и выполняет пробное слияние.
2. В отдельной ветке от `main` объедините проверенный тег с проектом. Просмотрите общие файлы, новые флаги, обращения к отключённым службам, хранение профиля и обработку сертификатов. Скрипт находит лишь часть обращений.
3. В личной конфигурации задайте `APP_VERSION` точно по `version.txt` для миграций Firefox и `CERTBROWSER_VERSION` для отображения в iOS. Обновите версию в начале этого файла.
4. Выполните проверки ниже. Для сборки устройства запустите `firefox-ios/Client/CertBrowser/check-build.sh "/путь/к/Client.app"` и `codesign --verify --deep --strict "/путь/к/Client.app"`. Перед слиянием проверьте установку поверх старой версии на тестовом профиле.

## Проверки

`python3 firefox-ios/Client/CertBrowser/test_check_update.py` проверяет скрипт обновления без сети.

<details>
<summary>Выбранные модульные тесты и проверки интерфейса</summary>

Укажите в `UDID` идентификатор отдельного симулятора. Тесты сбрасывают его профиль браузера. Для банковских сценариев нужна сеть, для проверки паролей — английская клавиатура.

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

</details>
