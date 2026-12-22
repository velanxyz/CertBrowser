# CertBrowser для iPhone

CertBrowser открывает сайты с сертификатами Минцифры без установки корневого сертификата в iOS.

Это независимый проект на основе [Firefox для iOS](https://github.com/mozilla-mobile/firefox-ios). Он официально не связан с Mozilla.

## Сертификаты Минцифры

По умолчанию CertBrowser доверяет корневому сертификату Минцифры **для всех сайтов внутри браузера**.

Чтобы отключить доверие, откройте **Настройки → Приватность → Сертификаты Минцифры**, выключите переключатель и полностью перезапустите браузер.

## Данные и сеть

История, закладки и пароли хранятся на iPhone. Синхронизация с Mozilla и отправка телеметрии отключены.

Браузер загружает список утечек из Mozilla Monitor и сверяет с ним сайты, для которых вы сохранили пароли. Проверка проходит на iPhone.

## Сборка

Понадобятся Mac, Xcode, Node.js и npm. Для установки на свой iPhone подойдёт бесплатная Personal Team.

[Собрать для iPhone или симулятора](firefox-ios/Client/CertBrowser/CERTBROWSER.md#сборка-и-данные)

[Сообщить об ошибке или предложить функцию](https://github.com/velanxyz/CertBrowser/issues/new/choose) · [Сообщить об уязвимости](SECURITY.md) · [Участие в проекте](CONTRIBUTING.md)

## Лицензия

Исходный код Firefox и наши изменения распространяются на условиях [Mozilla Public License 2.0](LICENSE). Отдельно приведены [лицензии компонентов браузера](firefox-ios/Client/Assets/About/Licenses.html) и [лицензия Sentry CLI](THIRD_PARTY_NOTICES.md).

This Source Code Form is subject to the terms of the Mozilla Public
License, v. 2.0. If a copy of the MPL was not distributed with this
file, You can obtain one at https://mozilla.org/MPL/2.0/.
