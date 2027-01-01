# Архитектура Voblox_V2

## Общая схема

```
VobloxV2.exe (GUI)
  │  находит RobloxPlayerBeta.exe, читает PlaceId/игрока,
  │  проверяет порт 127.0.0.1:6969
  ├─ если исполнитель не загружен:
  │    VobloxV2Loader.exe <PID> bin\VobloxV2Core.dll
  │      ├─ Guard: внешние хуки NtOpenProcess (блокировка сканеров)
  │      ├─ suspend потоков клиента
  │      ├─ remap .byfron
  │      ├─ 240 патчей Hyperion (случайный порядок)
  │      ├─ resume потоков
  │      └─ thread pool → LoadLibrary(VobloxV2Core.dll) → voblox_v2_attach(nullptr)
  │
  └─ TCP 127.0.0.1:6969
       token (32 байта) + uint32_be(len) + script(UTF-8)
         │
         ▼
VobloxV2Core.dll (внутри Roblox)
  ├─ main thread: хуки планировщика (WaitingHybridScriptsJob)
  ├─ Luau-среда: identity/capabilities, библиотеки, executor API
  ├─ TCP-сервер скриптов + токен %LOCALAPPDATA%\Voblox\port.token
  ├─ instance JSON: PID/PlaceId/игрок/порт
  └─ телепорт/смена DataModel: сброс и повторная инициализация среды
```

## Компоненты

### 1. GUI — `VobloxV2.exe` (`src/voblox_v2.cpp`)

Win32-приложение без сторонних GUI-зависимостей, манифест `requireAdministrator`.

- Раз в секунду обновляет статус:
  - находит самый свежий `RobloxPlayerBeta.exe` через Toolhelp32 + `GetProcessTimes`;
  - читает `%LOCALAPPDATA%\Voblox\instances\pid_<PID>_*.json` (PlaceId, username, id);
  - проверяет доступность TCP `127.0.0.1:6969`.
- Кнопка **«Внедрить и выполнить»**:
  - если порт не слушает — запускает `bin\VobloxV2Loader.exe <PID> bin\VobloxV2Core.dll` скрыто и ждёт до 60 с;
  - ждёт появления токена и сервера до 25 с;
  - читает `.lua` (UTF-8, BOM снимается, лимит 8 МБ) и отправляет по протоколу.
- **Автоперезапуск**: при смене `PlaceId`, `id` инстанса или PID, если скрипт уже отправлялся и галочка включена, через 2.5 с повторяет инъекцию/отправку.
- Поддержка drag-and-drop `.lua` и аргумента командной строки `script.lua --auto`.
- При повторном запуске при уже работающем исполнителе не переинжектит клиент, а сразу отправляет скрипт.

### 2. Loader — `VobloxV2Loader.exe` (`vendor/Loader`)

- Ищет `RobloxPlayerBeta.exe` (или берёт PID из аргумента), поднимает `SeDebugPrivilege`.
- Guard: внешние хуки (`NtOpenProcess`) перед изменением клиента.
- Приостанавливает потоки, делает remap `.byfron`, применяет 240 патч-сайтов Hyperion в случайном порядке:
  - CFG, remap-проверки, перехват `LoadLibrary`, блокировка `NtCreateSection`, whitelist/console/YARA/trampoline/process-scan/block-encrypt/sig/ret/nop/jmp-short.
- Загружает `VobloxV2Core.dll` через собственный thread-pool (`TP_DIRECT`/`IoCompletion`) и вызывает экспорт `voblox_v2_attach(nullptr)`, чтобы запустить главный поток исполнителя.
- Выходит с кодом 0 при успехе; ошибки печатает в консоль (при запуске из GUI — скрыто).

### 3. Engine — `VobloxV2Core.dll` (`vendor/Engine`)

- `voblox_v2_attach` — экспорт точки входа; создаёт главный поток.
- Хук шага `WaitingHybridScriptsJob`: после загрузки игры находит `DataModel` → `ScriptContext` → VM state и поднимает исполнитель.
- Строит Luau-среду: sandbox-поток, импорт клиентских глобальных имён, библиотеки (`http`, `closure`/хуки, `debug`, `filesystem`, `instances`, `signals`, `Drawing`, `raknet`, `WebSocket`, `net` и др.).
- Синхронизирует Luau fast-flags клиента (включая `LuauSaltedInterningTable`) — без этого ломаются строковые ключи в таблицах клиента (`task`, `Vector2` и т.п.).
- Открывает TCP-сервер `127.0.0.1:6969`, пишет 32-байтный токен в `%LOCALAPPDATA%\Voblox\port.token`.
- Ведёт реестр инстансов `%LOCALAPPDATA%\Voblox\instances`.
- Обрабатывает смену плейса/телепорт: сбрасывает среду и переинициализирует её на новом DataModel; поэтому GUI может перезапустить скрипт после смены лобби.

## Протокол скриптов

TCP `127.0.0.1:6969`:

1. 32 байта — токен из `%LOCALAPPDATA%\Voblox\port.token` (ASCII/hex без перевода строки).
2. 4 байта — длина скрипта в UTF-8, big-endian (`uint32`).
3. `N` байт — текст Lua-скрипта.

Ограничения: пустой скрипт и скрипт > 8 МБ отклоняются; неверный токен игнорируется; сервер слушает только loopback.

## Файлы и данные

| Путь | Назначение |
|---|---|
| `%LOCALAPPDATA%\Voblox\port.token` | токен TCP-сервера скриптов |
| `%LOCALAPPDATA%\Voblox\instances\pid_<PID>_*.json` | PID, PlaceId, игрок, порт, id инстанса |
| `%LOCALAPPDATA%\Voblox\bridge-<PID>.json` | служебная информация |
| `%LOCALAPPDATA%\Voblox\Crashlogs\` | крашлоги (при наличии) |
| `%LOCALAPPDATA%\Roblox\logs\*_Player_*_last.log` | лог Roblox/вывод скриптов |

## Ограничения и риски

- Привязка к `Roblox 0.751.0.7511608` (`version-dad5a61e875c45b3`): патчи и оффсеты обновляются под каждый новый билд.
- Инжектор патчит память клиента и обходит проверки Hyperion; это может нарушать правила Roblox и приводить к блокировке аккаунта.
- Отсутствие видимых киков не означает отсутствие детекта: Hyperion может отправлять телеметрию/применять санкции позже.
- `vendor/Engine` распространяется под GPL-3.0; см. `LICENSE` и `vendor/Engine/LICENSE`.
