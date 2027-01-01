# Release notes — draft for v1.1.0

> Draft for the next GitHub Release. Attach `Voblox_V2-v1.1.0.zip` (VobloxV2.exe, VobloxV2.bat, inject_lua.py, bin/, scripts/, README.md, LICENSE, NOTICE.md) and publish SHA-256 checksums.

## Voblox_V2 v1.1.0

User-mode Luau executor/GUI injector for Roblox `0.751.0.7511608` (`version-dad5a61e875c45b3`).

### Highlights

- **Hyperion bypass (user-mode, no kernel):** `VobloxV2Loader.exe` — Guard external hooks, `.byfron` remap, 240 patches in randomized order, PoolParty/IOCP module load (`voblox_v2_attach`).
- **Full executor environment:** Luau 0.751 with executor libraries (`getgenv`, `hookfunction`, `newcclosure`, `decompile`, `Drawing`, `gethui`, etc.).
- **GUI (`VobloxV2.exe`):** PID/PlaceId/player detection, script picker + drag-and-drop, log output, auto-restart on PlaceId/instance change.
- **CLI (`inject_lua.py`):** launch/wait/inject/run, token-protected TCP protocol on `127.0.0.1:6969`.
- **Rocore script:** ESP, nearest-visible-target aimbot, silent aim (`muzzleCFrame`), no-spread, wall check (no wallbang), FFA/team detection matching game logic (`Neutral` / no `Team` / `GunGame`), respawned/teamless players included.
- **VoxelWars script:** ESP (incl. respawned/protected players), nearest-visible-target aimbot, silent aim via `GunRecoil.spreadDir` / `Ballistics.trace` / `HitPredict.fly`, no-spread, wall check, bots, TEAM/FFA auto-detect.

### Fixes

- V2 GUI no longer freezes every second while the module port is closed: `PortReady()` is non-blocking (`FIONBIO` + short `select()`), labels are redrawn only when changed.
- Fixed hook-closure bug where `origSpread`/`origPass` were captured as `nil` (`attempt to call a nil value` on every shot).
- Rocore: removed wallbang; `Ballistics.passthrough` restored to original wall-blocking behavior.
- Rocore: fixed false TEAM detection for `Neutral`/`TeamColor` players — respawned/teamless players are now included in ESP/aim.
- VoxelWars: fixed VoxelWars script hook origin (camera instead of stale `LastOrigin`), aim/ESP render priority, target visibility and nearest-target selection.
- V2 GUI binary rebuilt with the non-blocking status check.

### Known limitations

- Supported Roblox version only: `0.751.0.7511608` (`version-dad5a61e875c45b3`). Roblox updates require new offsets/patches.
- Administrator rights required.
- Client-side bypass only; server-side validation and account bans still apply. Use alt accounts/private servers.
- Telemetry/analytics blocking is not included.
- `vendor/Engine` is GPL-3.0; keep `NOTICE.md` and `LICENSE` with redistributions.
- The injection itself still waits synchronously for the loader (the window can freeze during injection; normal idle UI is smooth).

### SHA-256 (fill after building the release archive)

```text
Voblox_V2-v1.1.0.zip  <sha256>
VobloxV2.exe          <sha256>
VobloxV2Loader.exe    <sha256>
VobloxV2Core.dll      <sha256>
```

### Links

- Repository: https://github.com/CatCanCreate/Voblox_V2
- V1 (MIT compiler/signer + Insert-gate): https://github.com/CatCanCreate/Voblox
