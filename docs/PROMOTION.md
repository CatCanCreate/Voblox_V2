# Promotion / announcement texts

Ready-to-post texts for public/open sources. Do not post personal contacts (Telegram/Discord/etc.); link only to the public GitHub repositories. Follow each community's rules and avoid spam. Use alt accounts in demos; do not show your main account, chat, or personal data.

Public links:
- https://github.com/CatCanCreate/Voblox_V2
- https://github.com/CatCanCreate/Voblox
- Releases: https://github.com/CatCanCreate/Voblox_V2/releases/latest

---

## GitHub Release (short, EN)

**Voblox_V2 v1.1.0 — user-mode Luau executor for Roblox 0.751 (`0.751.0.7511608`)**

- GUI injector + executor (`VobloxV2.exe`, `VobloxV2Loader.exe`, `VobloxV2Core.dll`), no kernel driver
- Hyperion bypass in user-mode: `.byfron` remap, external Guard hooks, 240 patches, PoolParty/IOCP module load
- Full Luau executor environment; token-protected local TCP script server; auto-restart on lobby/place change
- Ready scripts: Rocore (ESP, nearest-target aimbot, silent aim, no-spread, wall check, FFA/team) and VoxelWars (same + bots)
- Separate MIT project Voblox (v1): own Luau 0.751 compiler/signer + Insert-gate `ModuleScript` patch

Download: https://github.com/CatCanCreate/Voblox_V2/releases/latest
Source + architecture: https://github.com/CatCanCreate/Voblox_V2

> Only Roblox 0.751.0.7511608 is supported. This modifies client memory and violates Roblox rules; use alt accounts/private servers only. Not affiliated with Roblox Corporation.

---

## GitHub Release (short, RU)

**Voblox_V2 v1.1.0 — user-mode Luau-исполнитель для Roblox 0.751 (`0.751.0.7511608`)**

- GUI-инжектор + исполнитель (`VobloxV2.exe`, `VobloxV2Loader.exe`, `VobloxV2Core.dll`), без драйвера/ядра
- Обход Hyperion в user-mode: remap `.byfron`, внешние Guard-хуки, 240 патчей, загрузка модуля через PoolParty/IOCP
- Полное Luau-окружение исполнителя; локальный TCP-сервер скриптов с токеном; автоперезапуск при смене лобби/плейса
- Готовые скрипты: Rocore (ESP, ближайшая цель, silent aim, no-spread, проверка стен, FFA/команды) и VoxelWars (то же + боты)
- Отдельный MIT-проект Voblox (v1): свой компилятор/подписант Luau 0.751 + Insert-gate через патч `ModuleScript`

Скачать: https://github.com/CatCanCreate/Voblox_V2/releases/latest
Исходники и архитектура: https://github.com/CatCanCreate/Voblox_V2

> Поддерживается только Roblox 0.751.0.7511608. Проект меняет память клиента и нарушает правила Roblox — только альт-аккаунты/приватные серверы. Не связан с Roblox Corporation.

---

## Technical post / Habr / Reddit (EN)

**Bypassing Hyperion/Byfron in user-mode: PoolParty, SEC_IMAGE and Luau 0.751 bytecode signing**

A write-up of a user-mode Roblox 0.751 research project:
- loading a DLL into a protected process without `CreateRemoteThread` (PoolParty TP_DIRECT via native IOCP);
- dealing with `ClientBlockedImage` via `SEC_IMAGE`/MEM_IMAGE module mapping;
- patching Hyperion checks, `.byfron` remap and Guard hooks from an external loader;
- syncing the Luau `LuauSaltedInterningTable` fast flag for the executor environment;
- a separate MIT path: compiling Luau 0.751 bytecode (`op*227`), 24-byte bytecode signing (BLAKE3 + GF(2) model) and an Insert-gated `ModuleScript` source-node patch.

Code and architecture notes: https://github.com/CatCanCreate/Voblox_V2 and https://github.com/CatCanCreate/Voblox
Only for research/education on alt accounts; not affiliated with Roblox Corporation.

---

## Technical post / Habr (RU)

**Обход Hyperion/Byfron в user-mode: PoolParty, SEC_IMAGE и подпись байткода Luau 0.751**

Разбор user-mode проекта для Roblox 0.751:
- загрузка DLL в защищённый процесс без `CreateRemoteThread` (PoolParty TP_DIRECT через родной IOCP);
- обход `ClientBlockedImage` через `SEC_IMAGE`/MEM_IMAGE;
- патчи проверок Hyperion, remap `.byfron` и внешние Guard-хуки;
- синхронизация fast-флага `LuauSaltedInterningTable` для окружения исполнителя;
- отдельная MIT-ветка: компиляция байткода Luau 0.751 (`op*227`), 24-байтная подпись (BLAKE3 + квадратичная модель GF(2)) и Insert-gate патч source-узла `ModuleScript`.

Код и архитектура: https://github.com/CatCanCreate/Voblox_V2 и https://github.com/CatCanCreate/Voblox
Только для исследования/образования и альт-аккаунтов; проект не связан с Roblox Corporation.

---

## Short video captions

Vertical clip (15–25 s): GUI inject → match → ESP → silent aim → auto-restart on place change.
- RU: `Voblox_V2 — user-mode Luau executor для Roblox 0.751: GUI-инжект без ядра, 240 патчей Hyperion, ESP + silent aim + ближайшая цель. Исходники и релиз: github.com/CatCanCreate/Voblox_V2`
- EN: `Voblox_V2 — user-mode Luau executor for Roblox 0.751: GUI inject without kernel, 240 Hyperion patches, ESP + silent aim + nearest target. Source/releases: github.com/CatCanCreate/Voblox_V2`

Rocore clip:
- RU: `Rocore: ESP, silent aim, no-spread, ближайшая видимая цель, FFA/команды, респавны. Код: github.com/CatCanCreate/Voblox_V2`
- EN: `Rocore: ESP, silent aim, no-spread, nearest visible target, FFA/team, respawns. Code: github.com/CatCanCreate/Voblox_V2`

VoxelWars clip:
- RU: `VoxelWars: silent aim через хуки GunRecoil/Ballistics/HitPredict, no-spread, проверка стен, боты, HitConfirm. Код: github.com/CatCanCreate/Voblox_V2`
- EN: `VoxelWars: silent aim via GunRecoil/Ballistics/HitPredict hooks, no-spread, wall check, bots, HitConfirm. Code: github.com/CatCanCreate/Voblox_V2`

---

## Notes for posting

- Post in relevant communities only after reading their rules; no mass spam/DM.
- Use a separate showcase account; don't show main Roblox account, email, chat, or personal contacts.
- Do not claim "100% undetected"; state the exact supported version and alt-account warning.
- Link to Releases/GitHub; keep README screenshot/GIF and SHA-256 checksums up to date.
