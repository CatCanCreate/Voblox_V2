# Voblox_V2

GUI-инжектор Lua-скриптов для Roblox `0.751.0.7511608` (`version-dad5a61e875c45b3`).

Проект состоит из собственного Win32-лаунчера, собранного из исходников загрузчика и исполнителя, и умеет:
- находить запущенный `RobloxPlayerBeta.exe` и показывать PID, `PlaceId` и игрока;
- внедрять исполнитель в клиент, если он ещё не внедрён;
- отправлять выбранный `.lua` скрипт в Roblox и выполнять его;
- переживать смену лобби/режима/плейса: отслеживать смену инстанса и автоматически перезапускать скрипт.

> Проект изменяет память клиента Roblox. Используйте только на альт-аккаунте/приватном сервере; это нарушает правила Roblox и может привести к блокировке. Проект не связан с Roblox Corporation.


## Voblox_V2 vs Voblox (v1) — в чём разница

**Это Voblox_V2** — универсальный GUI-инжектор с загрузчиком и vendored-движком (`vendor/Engine`, `vendor/Loader`, GPL-3.0). Патчит Hyperion, загружает исполнитель в процесс Roblox, даёт полный executor-API, запускает скрипт сразу (без Insert) и переживает смену лобби/режима/плейса с авто-перезапуском.

**Voblox (v1)** — отдельный лёгкий MIT-проект: [github.com/CatCanCreate/Voblox](https://github.com/CatCanCreate/Voblox). Компилирует Lua-файл целиком, подписывает его и запускает в обычном игровом Luau-контексте по **Insert** через патч source-узла `ModuleScript`. Без executor-API, без автоперезапуска и без стороннего движка.

| | **Voblox_V2 (этот репо)** | **Voblox (v1)** |
|---|---|---|
| Основа | загрузчик + vendored-движок (GPL-3.0) | свой компилятор/подписант Luau 0.751 + патч `ModuleScript` |
| Запуск | в любой момент, скрипт отправляется сразу | зайти в лобби до загрузки модуля, затем **Insert** |
| Смена лобби | авто-перезапуск по смене PlaceId/инстанса | нужен повторный инжект |
| Lua-контекст | полный executor-API (`getgenv`, `hookfunction`, `decompile`, `Drawing` и т.д.) | обычный Roblox Luau |
| Размер | ~100 МБ + vendor | ~12 МБ, MIT |
| Когда выбирать | универсальный инжектор, Rocore, silent aim/aimbot, смена лобби | простой/чистый MIT-инструмент, VoxelWars, Insert-режим |

## Быстрый старт

Требования: Windows 10/11 x64, Python 3 (только стандартная библиотека, для CLI), права администратора для инжектора.

### GUI

Запусти `VobloxV2.exe` из корня `Voblox_V2`.

1. Войди в игру в Roblox (поддерживается `0.751.0.7511608`).
2. Нажми **«Выбрать .lua...»** или перетащи `.lua` в окно.
3. Нажми **«Внедрить и выполнить»**.
4. При смене лобби/режима/плейса включённая галочка **«Автоперезапуск скрипта...»** повторно отправит выбранный скрипт.

Также можно запустить из командной строки:

```powershell
VobloxV2.exe script.lua --auto
```

### CLI

```powershell
# Roblox уже запущен: внедрить при необходимости и выполнить скрипт
python inject_lua.py scripts\VoxelWars_78884249003161.lua

# Запустить VoxelWars, свернуть окно, подождать 13 секунд, внедрить и выполнить
python inject_lua.py scripts\VoxelWars_78884249003161.lua --launch --minimized

# Убить старый Roblox перед запуском
python inject_lua.py scripts\VoxelWars_78884249003161.lua --launch --minimized --kill

# Другой плейс / PID / принудительный переинжект
python inject_lua.py script.lua --launch --place-id 124079485347539 --minimized
python inject_lua.py script.lua --pid 12345
python inject_lua.py script.lua --force
```

Обёртка для cmd:

```bat
VobloxV2.bat scripts\VoxelWars_78884249003161.lua --launch --minimized
```

## Как это работает

1. `VobloxV2.exe` раз в секунду ищет самый свежий процесс `RobloxPlayerBeta.exe`, читает данные инстанса из `%LOCALAPPDATA%\Voblox\instances` и проверяет, слушает ли исполнитель порт `127.0.0.1:6969`.
2. Если исполнитель не внедрён, запускается `bin\VobloxV2Loader.exe <PID> bin\VobloxV2Core.dll`:
   - устанавливает внешние хуки (Guard);
   - приостанавливает потоки клиента;
   - делает remap `.byfron`;
   - применяет 240 патчей Hyperion в случайном порядке;
   - возобновляет потоки;
   - загружает `bin\VobloxV2Core.dll` через thread pool и вызывает экспорт `voblox_v2_attach(nullptr)`.
3. `VobloxV2Core.dll` поднимает поток инициализации, перехватывает шаг планировщика, создаёт Luau-среду с executor-библиотеками, открывает TCP-сервер `127.0.0.1:6969` и пишет 32-байтный токен в `%LOCALAPPDATA%\Voblox\port.token`.
4. Лаунчер читает токен и отправляет скрипт по протоколу: `32 байта токена` + `uint32 длина (big-endian)` + `UTF-8 байты скрипта`.
5. Скрипт исполняется в Roblox; вывод `print`/`warn`/ошибки идут в `%LOCALAPPDATA%\Roblox\logs\*_Player_*_last.log` (`[FLog::CreatorOutput]`).
6. Если исполнитель уже загружен, повторный запуск не переинжектит клиент, а только отправит новый скрипт. При смене `PlaceId`/id инстанса GUI ждёт ~2.5 с и повторно отправляет скрипт.

Подробнее — в [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md).

## Состав репозитория

```text
Voblox_V2/
├─ VobloxV2.exe              — GUI-лаунчер (Win32)
├─ VobloxV2.bat              — обёртка для CLI
├─ inject_lua.py             — CLI-лаунчер
├─ bin/
│  ├─ VobloxV2Loader.exe     — загрузчик/патчер
│  └─ VobloxV2Core.dll       — исполнитель внутри Roblox
├─ vendor/
│  ├─ Engine/                — исходники исполнителя
│  └─ Loader/                — исходники загрузчика/патчера
├─ src/voblox_v2.cpp         — исходник GUI
├─ scripts/                  — примеры скриптов
├─ docs/ARCHITECTURE.md      — архитектура и протоколы
├─ NOTICE.md                 — сторонние компоненты
└─ LICENSE                   — GPL-3.0 (из-за vendored Engine)
```

## Сборка

### GUI (`VobloxV2.exe`)

```powershell
cmake -S . -B build -A x64
cmake --build build --config Release --target VobloxV2 --parallel
copy /Y build\Release\VobloxV2.exe VobloxV2.exe
```

### Loader (`bin\VobloxV2Loader.exe`)

```powershell
cd vendor\Loader
msbuild src\Integ.vcxproj -p:Configuration=Release -p:Platform=x64
copy /Y build\Release\VobloxV2Loader.exe ..\..\bin\VobloxV2Loader.exe
```

### Engine (`bin\VobloxV2Core.dll`)

```powershell
cd vendor\Engine
python tools\gen_build_watermark.py
msbuild VobloxV2Engine.vcxproj -p:Configuration=Release -p:Platform=x64
copy /Y build\bin\x64\Release\VobloxV2Core.dll ..\..\bin\VobloxV2Core.dll
```

Для сборки Engine нужен MSVC x64 (v143+) и Python 3 (генерация watermark/embedded-скриптов при сборке).

## Данные

- `%LOCALAPPDATA%\Voblox\port.token` — 32-байтный токен TCP-сервера скриптов;
- `%LOCALAPPDATA%\Voblox\instances\pid_<PID>_*.json` — PID, PlaceId, игрок, порт, id инстанса;
- `%LOCALAPPDATA%\Voblox\bridge-<PID>.json` — служебные данные;
- `%LOCALAPPDATA%\Voblox\Crashlogs` — крашлоги (при наличии);
- `%LOCALAPPDATA%\Roblox\logs\*_Player_*_last.log` — вывод скриптов (`[FLog::CreatorOutput]`).

## Проверено

- VoxelWars (`placeId=78884249003161`): свежий запуск, окно свёрнуто — `VobloxV2Loader.exe`: `Patches 240/240`, `Guard 102 hooked`, `Module ...\bin\VobloxV2Core.dll`; `VoxelWars_78884249003161.lua` → `[VW] spread/trace/fly hook installed`, `[VW] hooks ready`, `[VW] loaded ... wallcheck=true, nearest target, TEAM/FFA auto`, `[VW] silent aim active on ...`; ESP/цели видны в матче, процесс жив.
- Rocore (`placeId=124079485347539`): инжект и выполнение скрипта, `Voblox Ready`, `[base] script loaded`, `[base] alive ...`; смена `place_id` вызывает автоперезапуск скрипта, процесс остаётся жив.

## Ограничения

- Поддерживается только Roblox `0.751.0.7511608` (`version-dad5a61e875c45b3`); после обновления клиента нужны новые патчи/оффсеты.
- Нужны права администратора.
- Отключение проверок Hyperion выполняется патчами в памяти клиента; это не гарантирует отсутствие детекта/бана.
- В `vendor/Engine` используется GPL-3.0; при распространении соблюдайте условия лицензии.

## Лицензия

- Код GUI/лаунчеров в этом репозитории распространяется в рамках проекта; `vendor/Engine` — GPL-3.0 (см. `vendor/Engine/LICENSE` и `LICENSE`).
- Сторонние компоненты перечислены в [`NOTICE.md`](NOTICE.md).


## VoxelWars — чит (ESP + ближайший aimbot + silent aim)

Скрипт: `scripts/VoxelWars_78884249003161.lua`, placeId `78884249003161`.
Порт rage-чита Rocore на движок VoxelWars (`ReplicatedStorage.Voxel`: `GunRecoil`, `Ballistics`, `HitPredict`).

- **ESP:** рамка, HP-бар, имя + дистанция, линия к цели, точка головы; боты оранжевые, игроки красные.
- **Aimbot:** `Q` — переключить, `V` (удерживать) — ближайшая по 3D-дистанции видимая цель, мгновенный снап камеры (`Smooth = 1.0`), предсказание скорости и пинга.
- **Silent aim / rage:** хуки `GunRecoil.spreadDir`, `Ballistics.trace`, `HitPredict.fly` — направление выстрела перенаправляется в ближайшую видимую цель; без разброса (`NoSpread`).
- **Проверка стен:** `WallCheck = true` — `workspace:Raycast` с игнором прозрачных/декоративных частей и аксессуаров; непрозрачная геометрия карты блокирует выстрел даже при `CanCollide = false`.
- **Режимы:** авто-детект `TEAM` / `FFA` (если команд меньше двух или у игрока нет команды — все враги); боты из `workspace.BotRigs` учитываются, союзники игнорируются.
- **Клавиши:** `RightShift` — ESP, `Q` — aimbot вкл/выкл, `V` — aimbot (удерживать), `F` — FOV-круг. `B` — магазин игры, не затрагивается.
- Настройки в `CFG`: `Fov`, `Smooth`, `MaxDist`, `BulletSpeed`, `Prediction`, `WallCheck`, `SilentAim`, `NoSpread`, `UseRmb`, `ForceFfa`, `IncludeBots`.

## Rocore — чит (ESP + aimbot + FFA)

Скрипт: `scripts/Rocore_124079485347539.lua`, placeId `124079485347539`.

- ESP: рамка, HP-бар, имя + дистанция, линия к цели, точка головы, цвет по команде.
- Aimbot: удержание `V` или `ПКМ` — всегда выбирает **ближайшую по дистанции видимую цель** (без sticky/FOV-привязки) и мгновенно наводит камеру (Head/Torso), FOV-круг-индикатор и предсказание движения.
- **Silent aim / rage:** на выстреле (ЛКМ) хук `WeaponControlService.muzzleCFrame` подменяет `muzzleCFrame` на `CFrame.lookAt(muzzle.Position, цель)`, а `Ballistics.spread` возвращает `LookVector` — пуля летит точно в цель без разброса и без видимого движения камеры.
- **Wallbang (`IgnoreWalls = true`):** ближайшая цель берётся через стены; `Ballistics.passthrough` пропускает клиентскую пулю сквозь геометрию/укрытия до живого тела врага.
- Клавиши: `RightShift` — ESP, `V`/`ПКМ` — aimbot (удерживать), `F` — FOV-круг.
- **Все против всех (FFA):** определяется автоматически — если команд нет, все игроки в одной команде или у LocalPlayer нет команды, team-check отключается, целями становятся все, кроме себя. В командном режиме (ALPHA/BRAVO) союзники игнорируются.
- Настройки в `CFG`: `Fov`, `Smooth` (по умолчанию `1.0` — мгновенный rage-снап), `MaxDist`, `Prediction`, `BulletSpeed`, `WallCheck` (по умолчанию `true`), `IgnoreWalls` (по умолчанию `true` — игнорировать стены и стрелять через них), `SilentAim`, `SilentAimFov`, `NoSpread`, `ForceFfa`, `AimKey`.
