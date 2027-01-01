#!/usr/bin/env python3
"""Inject Roblox (0.751.0.7511608 / version-dad5a61e875c45b3) and run any Lua script.

Usage:
  python inject_lua.py script.lua                 # inject into already running Roblox, then send script
  python inject_lua.py script.lua --pid 12345     # target specific process
  python inject_lua.py script.lua --launch        # launch VoxelWars minimized, wait, inject, send
  python inject_lua.py script.lua --launch --place-id 78884249003161 --minimized
  python inject_lua.py script.lua --force         # re-inject even if port 6969 is already listening

If Roblox is already injected (port 6969 + token exist), the script is sent directly
without re-running the injector. Use --force to inject again.
"""

from __future__ import annotations

import argparse
import ctypes
import ctypes.wintypes as wintypes
import os
from pathlib import Path
import socket
import struct
import subprocess
import sys
import time

BASE = Path(__file__).resolve().parent
BIN = BASE / "bin"
LOADER = BIN / "VobloxV2Loader.exe"
MODULE = BIN / "VobloxV2Core.dll"
TOKEN_PATH = Path(os.environ.get("LOCALAPPDATA", str(Path.home() / "AppData" / "Local"))) / "Voblox" / "port.token"
PORT = 6969


def run_ps(command: str) -> str:
    completed = subprocess.run(
        ["powershell", "-NoProfile", "-Command", command],
        stdout=subprocess.PIPE,
        stderr=subprocess.DEVNULL,
        text=True,
        encoding="utf-8",
        errors="ignore",
        timeout=20,
    )
    return completed.stdout.strip()


def find_roblox_pid() -> int | None:
    out = run_ps(
        "(Get-Process RobloxPlayerBeta -ErrorAction SilentlyContinue "
        "| Sort-Object StartTime -Descending | Select-Object -First 1).Id"
    )
    return int(out) if out.isdigit() else None


def port_ready() -> bool:
    try:
        with socket.create_connection(("127.0.0.1", PORT), timeout=0.25):
            pass
        return True
    except OSError:
        return False


def read_token(timeout: float = 0.0) -> bytes:
    deadline = time.time() + timeout
    while True:
        try:
            token = TOKEN_PATH.read_bytes().strip()
            if len(token) == 32:
                return token
        except OSError:
            pass
        if time.time() >= deadline:
            raise RuntimeError(f"no valid 32-byte token at {TOKEN_PATH}")
        time.sleep(0.1)


def wait_server(timeout: float = 20.0) -> bytes:
    deadline = time.time() + timeout
    last_error = "server not ready"
    while time.time() < deadline:
        try:
            token = read_token()
            with socket.create_connection(("127.0.0.1", PORT), timeout=0.5):
                pass
            return token
        except Exception as error:  # noqa: BLE001
            last_error = str(error)
            time.sleep(0.25)
    raise RuntimeError(f"module server did not become ready: {last_error}")


def minimize_pid(pid: int) -> int:
    user32 = ctypes.WinDLL("user32", use_last_error=True)
    EnumWindowsProc = ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)

    user32.EnumWindows.argtypes = [EnumWindowsProc, wintypes.LPARAM]
    user32.EnumWindows.restype = wintypes.BOOL
    user32.GetWindowThreadProcessId.argtypes = [wintypes.HWND, ctypes.POINTER(wintypes.DWORD)]
    user32.GetWindowThreadProcessId.restype = wintypes.DWORD
    user32.IsWindowVisible.argtypes = [wintypes.HWND]
    user32.IsWindowVisible.restype = wintypes.BOOL
    user32.ShowWindow.argtypes = [wintypes.HWND, ctypes.c_int]
    user32.ShowWindow.restype = wintypes.BOOL

    hidden = 0

    def callback(hwnd, _lparam):
        nonlocal hidden
        owner = wintypes.DWORD()
        user32.GetWindowThreadProcessId(hwnd, ctypes.byref(owner))
        if owner.value == pid and user32.IsWindowVisible(hwnd):
            user32.ShowWindow(hwnd, 6)  # SW_MINIMIZE
            hidden += 1
        return True

    user32.EnumWindows(EnumWindowsProc(callback), 0)
    return hidden


def launch_roblox(place_id: str, wait: int, minimized: bool, kill: bool) -> int:
    if kill:
        subprocess.run(
            ["powershell", "-NoProfile", "-Command",
             "Get-Process RobloxPlayerBeta -ErrorAction SilentlyContinue | Stop-Process -Force"],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=20,
        )
        time.sleep(2)

    url = f"roblox://experiences/start?placeId={place_id}"
    os.startfile(url)  # noqa: S606 - Windows protocol handler

    deadline = time.time() + wait
    if wait > 0:
        print(f"[*] waiting {wait}s for Roblox to load...")
        time.sleep(wait)

    pid = None
    while time.time() < deadline + 10:
        pid = find_roblox_pid()
        if pid:
            break
        time.sleep(0.5)
    if not pid:
        raise RuntimeError("RobloxPlayerBeta.exe did not appear")

    if minimized:
        for _ in range(25):
            if minimize_pid(pid):
                break
            time.sleep(0.2)
    return pid


def run_injector(pid: int) -> None:
    if not LOADER.is_file():
        raise RuntimeError(f"missing loader: {LOADER}")
    if not MODULE.is_file():
        raise RuntimeError(f"missing module: {MODULE}")
    print(f"[*] injecting pid={pid} via {LOADER.name} ...")
    process = subprocess.run(
        [str(LOADER), str(pid), str(MODULE)],
        cwd=str(BIN),
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        encoding="utf-8",
        errors="replace",
        timeout=90,
    )
    output = process.stdout or ""
    print(output.rstrip())
    if process.returncode != 0:
        raise RuntimeError(f"injector exited with code {process.returncode}")


def send_script(token: bytes, script: str) -> int:
    data = script.encode("utf-8")
    if not data:
        raise RuntimeError("script is empty")
    if len(data) > 8 * 1024 * 1024:
        raise RuntimeError("script too large (>8 MiB)")
    with socket.create_connection(("127.0.0.1", PORT), timeout=5.0) as connection:
        connection.sendall(token)
        connection.sendall(struct.pack("!I", len(data)))
        connection.sendall(data)
    return len(data)


def main() -> int:
    parser = argparse.ArgumentParser(description="Inject Roblox and execute a Lua script")
    parser.add_argument("script", help="path to .lua/.luau/.txt script")
    parser.add_argument("--pid", type=int, help="RobloxPlayerBeta.exe PID (default: newest process)")
    parser.add_argument("--launch", action="store_true", help="launch Roblox via roblox:// before injecting")
    parser.add_argument("--place-id", default="78884249003161", help="placeId for --launch (default: VoxelWars 78884249003161)")
    parser.add_argument("--wait", type=int, default=13, help="seconds to wait after launching Roblox (default: 13)")
    parser.add_argument("--minimized", action="store_true", help="minimize Roblox window after launch")
    parser.add_argument("--kill", action="store_true", help="with --launch: kill existing Roblox first")
    parser.add_argument("--force", action="store_true", help="run injector even if module server is already ready")

    args = parser.parse_args()
    script_path = Path(args.script)
    if not script_path.is_file():
        print(f"[-] script not found: {script_path}", file=sys.stderr)
        return 1
    script = script_path.read_text(encoding="utf-8-sig")

    try:
        pid = args.pid
        if args.launch:
            pid = launch_roblox(args.place_id, args.wait, args.minimized, args.kill)
            # New process: stale token belongs to a previous injection.
            try:
                TOKEN_PATH.unlink()
            except OSError:
                pass
            run_injector(pid)
        else:
            if not pid:
                pid = find_roblox_pid()
            if not pid:
                print("[-] RobloxPlayerBeta.exe is not running (use --launch)", file=sys.stderr)
                return 1
            if args.force or not port_ready():
                if not port_ready():
                    try:
                        TOKEN_PATH.unlink()
                    except OSError:
                        pass
                run_injector(pid)
            else:
                print(f"[*] module server already listening; reusing pid={pid}")

        token = wait_server(25.0)
        sent = send_script(token, script)
        print(f"[+] sent {sent} bytes from {script_path} to Roblox pid={pid}")
        print("[+] смотри вывод скрипта в Roblox-логе: %LOCALAPPDATA%\\Roblox\\logs\\*_Player_*_last.log")
        return 0
    except Exception as error:  # noqa: BLE001
        print(f"[-] error: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
