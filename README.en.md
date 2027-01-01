# Voblox_V2

**User-mode GUI Lua injector/executor for Roblox `0.751.0.7511608` (`version-dad5a61e875c45b3`).**

[Русская версия](README.md)

> ⚠️ This project modifies the memory of the Roblox client. Use it only on an alt account / private server; it violates Roblox rules and may lead to a ban. Not affiliated with Roblox Corporation.

## What it does

- Finds the newest `RobloxPlayerBeta.exe` process and shows PID, `PlaceId` and player name.
- Injects the executor into the client if it is not loaded yet (no kernel driver, user-mode only).
- Sends the selected `.lua` script over a local token-protected TCP channel and runs it immediately.
- Survives lobby/mode/place changes: watches the instance ID and automatically resends the script.

## Voblox_V2 vs Voblox (v1)

**This repository is Voblox_V2** — a GUI injector with a loader and a vendored engine (`vendor/Engine`, `vendor/Loader`, GPL-3.0). It patches Hyperion in memory, loads the executor, exposes a full executor API and runs scripts at any time (no Insert key), with automatic script restart on place changes.

**Voblox (v1)** — a separate lightweight MIT project: [github.com/CatCanCreate/Voblox](https://github.com/CatCanCreate/Voblox). It compiles a whole Lua file, signs the Luau 0.751 bytecode with the 24-byte Roblox signature and injects it into the normal game Luau context via a `ModuleScript` source-node patch (triggered by **Insert**). No executor API and no third-party engine.

| | **Voblox_V2 (this repo)** | **Voblox (v1)** |
|---|---|---|
| Core | loader + vendored engine (GPL-3.0) | own Luau 0.751 compiler/signer + `ModuleScript` patch |
| Execution | any time, sent immediately | join lobby before target module loads, press **Insert** |
| Place change | automatic resend on PlaceId/instance change | manual re-inject |
| Lua context | full executor API (`getgenv`, `hookfunction`, `decompile`, `Drawing`, `newcclosure`, `gethui`, ...) | plain Roblox Luau |
| Size | ~100 MB + vendor | ~12 MB, MIT |
| Best for | universal executor, scripts like Rocore, silent aim/aimbot, auto-reload | simple/clean MIT tool, VoxelWars, Insert workflow |

## Quick start

Requirements: Windows 10/11 x64, Python 3 (standard library only, for CLI), administrator rights for the injector.

### GUI

Run `VobloxV2.exe` from the repository root.

1. Join a game in Roblox (supported version: `0.751.0.7511608`).
2. Click **Choose .lua...** or drag a `.lua` file into the window.
3. Click **Inject & Run**.
4. Keep **Auto-restart script on lobby/mode change** checked to resend the script after a PlaceId/instance change.

Command line:

```powershell
VobloxV2.exe script.lua --auto
```

### CLI

```powershell
# Roblox is already running: inject if needed and run a script
python inject_lua.py scripts\VoxelWars_78884249003161.lua

# Launch VoxelWars minimized, wait 13 s, inject and run
python inject_lua.py scripts\VoxelWars_78884249003161.lua --launch --minimized

# Kill old Roblox before launching
python inject_lua.py scripts\VoxelWars_78884249003161.lua --launch --minimized --kill

# Another place / PID / force re-inject
python inject_lua.py script.lua --launch --place-id 124079485347539 --minimized
python inject_lua.py script.lua --pid 12345
python inject_lua.py script.lua --force
```

CMD wrapper:

```bat
VobloxV2.bat scripts\VoxelWars_78884249003161.lua --launch --minimized
```

## How it works

1. `VobloxV2.exe` scans once per second for the newest `RobloxPlayerBeta.exe`, reads instance data from `%LOCALAPPDATA%\Voblox\instances` and checks whether the executor listens on `127.0.0.1:6969`.
2. If the executor is not injected, `bin\VobloxV2Loader.exe <PID> bin\VobloxV2Core.dll` is launched:
   - installs external hooks (Guard);
   - suspends client threads;
   - remaps `.byfron`;
   - applies 240 Hyperion patches in randomized order;
   - resumes threads;
   - loads `bin\VobloxV2Core.dll` via the thread pool and calls export `voblox_v2_attach(nullptr)`.
3. `VobloxV2Core.dll` creates the initialization thread, hooks a scheduler step, builds the Luau environment with executor libraries, starts the TCP server on `127.0.0.1:6969` and writes a 32-byte token to `%LOCALAPPDATA%\Voblox\port.token`.
4. The launcher reads the token and sends the script as: `32-byte token` + `uint32 big-endian length` + `UTF-8 script bytes`.
5. The script runs in Roblox; `print`/`warn`/errors appear in `%LOCALAPPDATA%\Roblox\logs\*_Player_*_last.log` (`[FLog::CreatorOutput]`).
6. If the executor is already loaded, repeated launch does not inject again and only sends the new script. On `PlaceId`/instance ID change the GUI waits ~2.5 s and resends the script.

More details: [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md).

## Repository layout

```text
Voblox_V2/
├─ VobloxV2.exe              — Win32 GUI launcher
├─ VobloxV2.bat              — CLI wrapper
├─ inject_lua.py             — CLI launcher
├─ bin/
│  ├─ VobloxV2Loader.exe     — loader / patcher
│  └─ VobloxV2Core.dll       — in-process executor
├─ vendor/
│  ├─ Engine/                — executor sources
│  └─ Loader/                — loader/patcher sources
├─ src/voblox_v2.cpp         — GUI source
├─ scripts/                  — example Lua scripts
├─ docs/ARCHITECTURE.md      — architecture and protocol
├─ NOTICE.md                 — third-party components
└─ LICENSE                   — GPL-3.0 (because of vendored Engine)
```

## Building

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

Engine build requires MSVC x64 (v143+) and Python 3 (watermark/embedded script generation at build time).

## Runtime data

- `%LOCALAPPDATA%\Voblox\port.token` — 32-byte TCP script server token;
- `%LOCALAPPDATA%\Voblox\instances\pid_<PID>_*.json` — PID, PlaceId, player, port, instance ID;
- `%LOCALAPPDATA%\Voblox\bridge-<PID>.json` — service data;
- `%LOCALAPPDATA%\Voblox\Crashlogs` — crash logs (if any);
- `%LOCALAPPDATA%\Roblox\logs\*_Player_*_last.log` — script output (`[FLog::CreatorOutput]`).

## Verified

- VoxelWars (`placeId=78884249003161`): fresh launch, minimized window — `VobloxV2Loader.exe`: `Patches 240/240`, `Guard 99–102 hooked`, `Module ...\bin\VobloxV2Core.dll`; script output: `[VW] spread/trace/fly hook installed`, `[VW] hooks ready`, `[VW] loaded ... wallcheck=true, nearest target, TEAM/FFA auto`, `[VW] silent aim active on ...`; ESP/targets visible in match, process alive.
- Rocore (`placeId=124079485347539`): inject and run, `Voblox Ready`, `[RX] silent aim hook installed`, `[RX] no-spread hook installed`, `[RX] passthrough restored (walls block bullets, no wallbang)`, `[RX] silent aim active on ...`; FFA/team auto-detection works including respawned/neutral players; UI remains responsive after non-blocking port check.
- GUI responsiveness: `SendMessageTimeout(WM_NULL)` returns while the port is closed (non-blocking connect with short `select()`).

## Limitations

- Only Roblox `0.751.0.7511608` (`version-dad5a61e875c45b3`) is supported; a Roblox update requires new patches/offsets.
- Administrator rights are required.
- Hyperion checks are bypassed with in-memory patches; this does not guarantee zero detection or no ban.
- Telemetry/analytics blocking is not included.
- `vendor/Engine` is GPL-3.0; comply with its license when redistributing.

## License

- GUI/launcher code in this repository is distributed as part of the project; `vendor/Engine` is GPL-3.0 (see `vendor/Engine/LICENSE` and `LICENSE`).
- Third-party components are listed in [`NOTICE.md`](NOTICE.md).

## VoxelWars script (ESP + nearest aimbot + silent aim)

Script: `scripts/VoxelWars_78884249003161.lua`, placeId `78884249003161`.
Port of the Rocore rage script to the VoxelWars engine (`ReplicatedStorage.Voxel`: `GunRecoil`, `Ballistics`, `HitPredict`).

- **ESP:** box, HP bar, name + distance, target line, head dot; bots orange, players red; all live/respawned targets are shown (spawn protection does not hide them).
- **Aimbot:** `Q` toggle, `V` hold — nearest visible target by 3D distance, instant camera snap (`Smooth = 1.0`), velocity/ping prediction.
- **Silent aim / no-spread:** hooks `GunRecoil.spreadDir`, `Ballistics.trace`, `HitPredict.fly`; shot direction is redirected to the nearest visible target; spread is zeroed (`NoSpread`).
- **Wall check:** `WallCheck = true` — `workspace:Raycast` ignores transparent/decorative parts and accessories; opaque map geometry blocks the shot even when `CanCollide = false`.
- **Modes:** auto `TEAM` / `FFA`; bots in `workspace.BotRigs` included, allies ignored.
- **Keys:** `RightShift` ESP, `Q` aimbot toggle, `V` hold aimbot, `F` FOV circle; `B` game shop is untouched.
- Config in `CFG`: `Fov`, `Smooth`, `MaxDist`, `BulletSpeed`, `Prediction`, `WallCheck`, `SilentAim`, `NoSpread`, `UseRmb`, `ForceFfa`, `IncludeBots`.

## Rocore script (ESP + aimbot + FFA)

Script: `scripts/Rocore_124079485347539.lua`, placeId `124079485347539`.

- **ESP:** box, HP bar, name + distance, target line, head dot.
- **Aimbot:** hold `V` or RMB — always selects the **nearest visible target by 3D distance** (no sticky/FOV lock) and snaps the camera to Head/Torso, with FOV circle indicator and movement prediction.
- **Silent aim / rage:** on LMB fire, `WeaponControlService.muzzleCFrame` hook replaces `muzzleCFrame` with `CFrame.lookAt(muzzle.Position, target)`, and `Ballistics.spread` returns `LookVector` — the bullet goes exactly to the target without spread and without visible camera movement.
- **Keys:** `RightShift` ESP, `V`/RMB aimbot (hold), `F` FOV circle.
- **FFA / team detection:** matches the game logic — `LocalPlayer.Neutral`, no `Team`, `GunGame`, or fewer than two teams disables team check; all live players including respawned/teamless are targets. In team mode same-`Team` allies are ignored.
- **Wall check:** `WallCheck = true` by default — line-of-sight raycast; no shooting through walls and no wall penetration (`Ballistics.passthrough` restored to the wall-blocking implementation).
- Config in `CFG`: `Fov`, `Smooth` (`1.0` = instant rage snap), `MaxDist`, `Prediction`, `BulletSpeed`, `WallCheck`, `SilentAim`, `SilentAimFov`, `NoSpread`, `ForceFfa`, `AimKey`.
