# Caelestia Torrent

## Что это

**Это вайбкод-проект**: интерфейс и логика написаны в паре с ИИ, без ручного
вылизывания каждой строки. Код открыт, ревью и правки приветствуются.

Caelestia Torrent — GUI-клиент, у которого **нет собственного торрент-движка**.
Это оболочка: интерфейс на QML/Quickshell управляет готовым qBittorrent
(`qbittorrent-nox`) через его официальный WebAPI, а движок работает отдельным
процессом с приватным профилем. Интерфейс повторяет элементы Material 3 на
общей с рабочим столом палитре Caelestia.

Коротко: **qBittorrent внутри, Caelestia снаружи.**

> **Только для Caelestia shell на Hyprland.** Приложение использует QML-модули
> Caelestia (`Caelestia.Config`, `Caelestia.Components`, `Caelestia.Blobs`),
> палитру из `~/.local/state/caelestia/scheme.json` и оконные соглашения
> Hyprland. В GNOME, KDE и других оболочках оно не поддерживается; без пакета
> `caelestia-shell` не запустится. Поддержка других оболочек не планируется:
> для неё пришлось бы заменить эти модули и палитру своим слоем темы.

## Чем это не является

- не форк и не модификация qBittorrent — движок ставится из репозиториев Arch как есть;
- не собственный торрент-движок и не обвязка над libtorrent;
- не часть Caelestia shell и не его плагин — отдельное приложение на общей палитре;
- не веб-приложение: ни Electron, ни WebView, ни встроенного WebUI;
- не поддерживает другие оболочки: рассчитано только на Caelestia + Hyprland;
- не полная замена официальному qBittorrent по функциям — набор MVP уже.

Версия 0.21.2 — MVP: список торрентов, добавление magnet/URL/.torrent,
пауза и возобновление, удаление с файлами и без, глобальные лимиты,
фильтры и поиск, панель деталей, настройки каталога загрузок, языка
(ru/en) и единиц измерения (по умолчанию как в Caelestia Shell), трей и уведомления. Если схема Caelestia
недоступна, приложение работает на встроенном снимке палитры, а не
остаётся без окна.

## Зависимости

Целевая система — Arch Linux x86_64 с Caelestia shell на Hyprland.

- `caelestia-palette>=1.0.1` — системный пакет из её
  [GitHub Release](https://github.com/ashuuya/caelestia-palette/releases);
  ставится первым и даёт QML-модуль `Caelestia.Palette` из
  `/usr/lib/qt6/qml` (не сабмодуль); тянет `caelestia-shell>=2.7.0`
  с `quickshell-git` (команда `qs`), `qt6-m3shapes-git` и шрифтами Caelestia;
- `qbittorrent-nox` — из official;
- `qt6-base` — из official;
- `libnotify` — из official;
- `base-devel`, `cmake`, `git` — только для сборки из исходников.

Python в рантайме не используется.

## Установка

Порядок важен: сначала палитра, потом клиент. Пакет клиента объявляет
зависимость `caelestia-palette>=1.0.1`, и pacman не даст поставить его раньше.

### 1. Палитра

Скачать `caelestia-palette-1.0.1-1-any.pkg.tar.zst` из
[GitHub Release палитры](https://github.com/ashuuya/caelestia-palette/releases)
и поставить:

```sh
sudo pacman -U caelestia-palette-1.0.1-1-any.pkg.tar.zst
```

### 2. Клиент

Скачать `caelestia-torrent-0.21.2-1-x86_64.pkg.tar.zst` из
[GitHub Release](https://github.com/ashuuya/caelestia-torrent/releases/tag/v0.21.2)
и поставить:

```sh
sudo pacman -U caelestia-torrent-0.21.2-1-x86_64.pkg.tar.zst
```

Пакет собран из тега `v0.21.2`; SHA-256 файла указан в описании релиза.

### Из исходников

```sh
git clone https://github.com/ashuuya/caelestia-torrent.git
cd caelestia-torrent
cmake -B build -DCMAKE_INSTALL_PREFIX=~/.local
cmake --build build
cmake --install build
```

Установка без прав root раскладывает:

- `~/.local/share/caelestia-torrent/` — QML-дерево;
- `~/.local/bin/caelestia-torrent` — wrapper;
- `~/.local/libexec/caelestia-torrent-tray` — tray-helper;
- `~/.local/share/applications/caelestia-torrent.desktop`;
- иконку hicolor.

Запуск: `caelestia-torrent` (или `.desktop`). Повторный запуск возвращает
уже работающее окно и не создаёт второй процесс.

## Устройство

| Файл | Назначение |
|---|---|
| `shell.qml` | точка входа, `IpcHandler`, жизненный цикл приложения |
| `Engine.qml` | профиль и процесс `qbittorrent-nox`, WebAPI, поллинг, лимиты |
| `Settings.qml` | `~/.config/caelestia-torrent/settings.json` |
| `MainWindow.qml` | окно, список, диалоги |
| `TorrentRow.qml`, `DetailPanel.qml` | строка списка и панель деталей |
| `CsButton.qml`, `CsTextField.qml`, `CsDialog.qml`, `CsSegmentedButtons.qml` | базовые элементы MD3 |
| `SettingsDialog.qml` | настройки |
| `i18n/` | строки интерфейса ru/en и singleton `I18n` |
| `js/Ini.js` | писатель/парсер `qBittorrent.conf` |
| `js/Maindata.js` | слияние `sync/maindata`, фильтры |
| `js/Format.js` | размеры, скорости, ETA, подписи состояний |
| `tray/main.cpp` | StatusNotifierItem + DBusMenu, портальный выбор `.torrent` и каталога |
| `caelestia-palette` | внешняя зависимость: пакет с модулем `Caelestia.Palette` |

### Движок

Профиль: `~/.local/share/caelestia-torrent/engine/`.
Конфиг: `engine/qBittorrent/config/qBittorrent.conf` (0600) — qBittorrent
сам создаёт каталог `qBittorrent/` внутри профиля.

При первом запуске приложение:

1. создаёт каталоги профиля (0700);
2. выбирает свободный порт, начиная с 18473, по таблице слушающих сокетов;
3. генерирует ключ `qbt_` + 28 буквенно-цифровых символов из `/dev/urandom`;
4. пишет конфиг с `WebUI\Address=127.0.0.1`, `WebUI\Port`, `WebUI\APIKey`,
   `WebUI\CSRFProtection=false`; файл получает права 0600;
5. запускает `qbittorrent-nox --profile=... --webui-port=... --confirm-legal-notice`
   под `umask 077`, чтобы все файлы движка оставались приватными.

Ключ живёт только в профиле движка и в памяти процесса: он не пишется в
настройки, не выводится в интерфейс и не передаётся через argv.

`qbittorrent-nox` 5.x переименовал `torrents/pause|resume` в
`torrents/stop|start`; приложение использует новые методы и откатывается на
старые при ответе 404.

### Окно и трей

Окно — `FloatingWindow` без декораций, фон прозрачный, поверхности через
`Caelestia.Palette.layer()`. Перемещение и размер — системные
`Super+ЛКМ`/`Super+ПКМ`.

- `Super+Q` (`killactive`) скрывает окно, движок продолжает работу;
  первое скрытие сопровождается уведомлением.
- Вернуть окно: иконка в трее, `Show / Hide` или повторный запуск.
- `Ctrl+Q` и `Quit Caelestia Torrent` в трее завершают всё: SIGTERM движку,
  через 5 с SIGKILL, затем выходят helper и приложение.

Трей-helper публикует `org.kde.StatusNotifierItem` и
`com.canonical.dbusmenu`; меню: Show / Hide, Pause all, Resume all,
Quit Caelestia Torrent. Команды идут в приложение через
`qs ipc call -- caelestia-torrent <команда>`.

IPC-функции: `show`, `hide`, `toggle`, `pauseAll`, `resumeAll`, `quit`.
Префикс `--` обязателен: `show` совпадает с именем подкоманды `qs ipc` и
без него разбирается как подкоманда.

### Настройки

`~/.config/caelestia-torrent/settings.json`: каталог загрузок, лимиты
скачивания/раздачи (байт/с, 0 — без лимита), выбранный порт, флаг
показанного уведомления, язык интерфейса (`ru`/`en`). Настройки применяются
к движку через `app/setPreferences`, `transfer/setDownloadLimit`,
`transfer/setUploadLimit`. Язык переключается в настройках сразу, без
перезапуска, и сохраняется.

### Язык

Строки лежат в `i18n/ru.js` и `i18n/en.js`; наборы ключей в обоих файлах
совпадают. Новый язык: скопировать `ru.js` в `<код>.js`, перевести значения,
импортировать файл и добавить код в `languages` в `i18n/I18n.qml`. Если
ключа нет в выбранном языке, показывается русский текст.

## Лицензия

GPL-3.0-or-later. Полный текст — `LICENSE`. SPDX-заголовок есть в каждом
исходнике. `qbittorrent-nox` (GPL-2.0+) не линкуется, а работает отдельным
процессом через HTTP на `127.0.0.1`.
