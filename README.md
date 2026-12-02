# Caelestia Torrent

## Что это

Caelestia Torrent — GUI-клиент, у которого **нет собственного торрент-движка**.
Это оболочка: интерфейс на QML/Quickshell управляет готовым qBittorrent
(`qbittorrent-nox`) через его официальный WebAPI, а движок работает отдельным
процессом с приватным профилем. Интерфейс повторяет элементы Material 3 на
общей с рабочим столом палитре Caelestia.

Коротко: **qBittorrent внутри, Caelestia снаружи.**

## Чем это не является

- не форк и не модификация qBittorrent — движок ставится из репозиториев Arch как есть;
- не собственный торрент-движок и не обвязка над libtorrent;
- не часть Caelestia shell и не его плагин — отдельное приложение на общей палитре;
- не веб-приложение: ни Electron, ни WebView, ни встроенного WebUI;
- не работает вне Caelestia + Hyprland: другие системы не поддерживаются;
- не полная замена официальному qBittorrent по функциям — набор MVP уже.

Версия 0.10.1 — MVP: список торрентов, добавление magnet/URL/.torrent,
пауза и возобновление, удаление с файлами и без, глобальные лимиты,
фильтры и поиск, панель деталей, настройки каталога загрузок, трей и
уведомления.

## Зависимости

Все пакеты есть в репозиториях Arch Linux:

- `quickshell` (команда `qs`)
- `qbittorrent-nox`
- `caelestia-shell`
- `qt6-base`
- `libnotify`
- `zenity` (системный диалог выбора файла и каталога)

Python в рантайме не используется. Для `qs ipc` нужен `quickshell`.

## Сборка и установка

```sh
git clone --recurse-submodules https://github.com/ashuuya/caelestia-torrent.git
cd caelestia-torrent
cmake -B build -DCMAKE_INSTALL_PREFIX=~/.local
cmake --build build
cmake --install build
```

Установка без прав root раскладывает:

- `~/.local/share/caelestia-torrent/` — QML-дерево и палитровый модуль;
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
| `js/Ini.js` | писатель/парсер `qBittorrent.conf` |
| `js/Maindata.js` | слияние `sync/maindata`, фильтры |
| `js/Format.js` | размеры, скорости, ETA, подписи состояний |
| `tray/main.cpp` | StatusNotifierItem + DBusMenu |
| `extern/caelestia-palette` | git-сабмодуль с палитрой |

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
показанного уведомления. Настройки применяются к движку через
`app/setPreferences`, `transfer/setDownloadLimit`, `transfer/setUploadLimit`.

## Тесты

```sh
./tests/run.sh
```

Юнит-тесты (Quickshell, `qs -p tests/run`): писатель и парсер
`qBittorrent.conf`, слияние полных и частичных ответов `sync/maindata`,
сортировка, фильтры, удаление. 28 проверок.

Живая проверка 2026-11-30 на Arch + Hyprland:

- предзаписанный Bearer-ключ принимается (`app/version` → 200);
- окно строится на палитре без предупреждений QML;
- `os`-close (аналог `Super+Q`) скрывает окно, процесс и движок живы;
- `qs ipc call -- ... show/hide/quit` работают, второй экземпляр не стартует;
- SNI регистрируется в `org.kde.StatusNotifierWatcher`, меню отдаёт
  корректный `GetLayout`, пункты Pause all/Resume all/Quit выполняются;
- добавление magnet, отображение строки, пауза/возобновление, лимиты,
  смена каталога и удаление проверены через WebAPI движка;
- конфиг движка после запуска остаётся 0600.

Не проверялось вживую: уведомление о завершении загрузки (нужна реальная
закачка до 100%), удаление с реальными файлами, светлая тема на живой
системе, Ctrl+Q через синтетическое нажатие (использует тот же
`quitApp`, что и проверенный IPC `quit`).

## Лицензия

GPL-3.0-or-later. Полный текст — `LICENSE`. SPDX-заголовок есть в каждом
исходнике. `qbittorrent-nox` (GPL-2.0+) не линкуется, а работает отдельным
процессом через HTTP на `127.0.0.1`.
