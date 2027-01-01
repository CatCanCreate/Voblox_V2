// Voblox V2 - GUI injector/launcher for Lua scripts in Roblox 0.751.0.7511608.
#define _WINSOCK_DEPRECATED_NO_WARNINGS
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <winsock2.h>
#include <windows.h>
#include <commdlg.h>
#include <shellapi.h>
#include <tlhelp32.h>
#include <ws2tcpip.h>

#include <algorithm>
#include <cstdarg>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <string>
#include <vector>


namespace
{
constexpr wchar_t kClassName[] = L"VobloxV2Window";
constexpr UINT_PTR kTimerId = 1;

HWND g_hwnd = nullptr;
HWND g_lblRoblox = nullptr;
HWND g_lblPlace = nullptr;
HWND g_lblModule = nullptr;
HWND g_edtScript = nullptr;
HWND g_btnBrowse = nullptr;
HWND g_btnInject = nullptr;
HWND g_chkAuto = nullptr;
HWND g_edtLog = nullptr;
HFONT g_font = nullptr;

std::wstring g_exeDir;
std::wstring g_scriptPath;
bool g_injectedOnce = false;
std::string g_prevInstanceId;
std::string g_prevPlaceId;
DWORD g_prevPid = 0;
ULONGLONG g_resendAt = 0;
bool g_socketReady = false;
bool g_autoInject = false;

std::wstring JoinPath(const std::wstring& a, const std::wstring& b)
{
    if (a.empty())
        return b;
    if (a.back() == L'\\' || a.back() == L'/')
        return a + b;
    return a + L"\\" + b;
}

std::wstring GetExeDirectory()
{
    wchar_t buf[MAX_PATH]{};
    const DWORD n = GetModuleFileNameW(nullptr, buf, MAX_PATH);
    std::wstring path(buf, n);
    const size_t slash = path.find_last_of(L"\\/");
    return slash == std::wstring::npos ? L"." : path.substr(0, slash);
}

std::wstring GetLocalAppData()
{
    wchar_t buf[MAX_PATH]{};
    const DWORD n = GetEnvironmentVariableW(L"LOCALAPPDATA", buf, MAX_PATH);
    return n ? std::wstring(buf, n) : std::wstring();
}

std::wstring TokenPath()
{
    return JoinPath(JoinPath(GetLocalAppData(), L"Voblox"), L"port.token");
}

std::wstring InstancesDir()
{
    return JoinPath(JoinPath(GetLocalAppData(), L"Voblox"), L"instances");
}

std::wstring LoaderPath() { return JoinPath(JoinPath(g_exeDir, L"bin"), L"VobloxV2Loader.exe"); }
std::wstring ModulePath() { return JoinPath(JoinPath(g_exeDir, L"bin"), L"VobloxV2Core.dll"); }

void AppendLog(const wchar_t* fmt, ...)
{
    if (!g_edtLog)
        return;
    wchar_t msg[2048]{};
    va_list args;
    va_start(args, fmt);
    _vsnwprintf_s(msg, _TRUNCATE, fmt, args);
    va_end(args);
    SYSTEMTIME st{};
    GetLocalTime(&st);
    wchar_t line[2304]{};
    _snwprintf_s(line, _TRUNCATE, L"[%02u:%02u:%02u] %s\r\n", st.wHour, st.wMinute, st.wSecond, msg);
    const int len = GetWindowTextLengthW(g_edtLog);
    SendMessageW(g_edtLog, EM_SETSEL, len, len);
    SendMessageW(g_edtLog, EM_REPLACESEL, FALSE, reinterpret_cast<LPARAM>(line));
    SendMessageW(g_edtLog, EM_SCROLLCARET, 0, 0);
}

bool ReadFileBytes(const std::wstring& path, std::vector<char>& out)
{
    HANDLE file = CreateFileW(path.c_str(), GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr, OPEN_EXISTING,
                              FILE_ATTRIBUTE_NORMAL, nullptr);
    if (file == INVALID_HANDLE_VALUE)
        return false;
    LARGE_INTEGER size{};
    if (!GetFileSizeEx(file, &size) || size.QuadPart < 0 || size.QuadPart > 64 * 1024 * 1024)
    {
        CloseHandle(file);
        return false;
    }
    out.resize(static_cast<size_t>(size.QuadPart));
    DWORD total = 0;
    while (total < out.size())
    {
        DWORD got = 0;
        if (!ReadFile(file, out.data() + total, static_cast<DWORD>(std::min<size_t>(out.size() - total, 1u << 20)), &got, nullptr) ||
            got == 0)
            break;
        total += got;
    }
    CloseHandle(file);
    out.resize(total);
    return true;
}

bool WriteAll(SOCKET s, const void* data, size_t size)
{
    const char* p = static_cast<const char*>(data);
    while (size)
    {
        const int sent = send(s, p, static_cast<int>(std::min<size_t>(size, 1u << 20)), 0);
        if (sent <= 0)
            return false;
        p += sent;
        size -= static_cast<size_t>(sent);
    }
    return true;
}

bool PortReady(int timeoutMs = 20)
{
    if (!g_socketReady)
        return false;
    SOCKET s = socket(AF_INET, SOCK_STREAM, IPPROTO_TCP);
    if (s == INVALID_SOCKET)
        return false;

    // Never block the UI thread on a dead localhost port: non-blocking connect + short select().
    u_long nonBlock = 1;
    ioctlsocket(s, FIONBIO, &nonBlock);
    sockaddr_in addr{};
    addr.sin_family = AF_INET;
    addr.sin_port = htons(6969);
    addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    int rc = connect(s, reinterpret_cast<sockaddr*>(&addr), sizeof(addr));
    bool ok = false;
    if (rc == 0)
    {
        ok = true;
    }
    else
    {
        const int err = WSAGetLastError();
        if (err == WSAEWOULDBLOCK || err == WSAEINPROGRESS)
        {
            fd_set writeSet;
            FD_ZERO(&writeSet);
            FD_SET(s, &writeSet);
            timeval tv{};
            tv.tv_sec = 0;
            tv.tv_usec = timeoutMs * 1000;
            if (select(0, nullptr, &writeSet, nullptr, &tv) > 0 && FD_ISSET(s, &writeSet))
            {
                int soError = 0;
                int soLen = sizeof(soError);
                if (getsockopt(s, SOL_SOCKET, SO_ERROR, reinterpret_cast<char*>(&soError), &soLen) == 0)
                    ok = (soError == 0);
            }
        }
    }
    closesocket(s);
    return ok;
}

DWORD FindRobloxPid()
{
    HANDLE snap = CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
    if (snap == INVALID_HANDLE_VALUE)
        return 0;
    PROCESSENTRY32W pe{};
    pe.dwSize = sizeof(pe);
    DWORD bestPid = 0;
    ULARGE_INTEGER bestTime{};
    if (Process32FirstW(snap, &pe))
    {
        do
        {
            if (_wcsicmp(pe.szExeFile, L"RobloxPlayerBeta.exe") != 0)
                continue;
            HANDLE proc = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, pe.th32ProcessID);
            if (!proc)
                continue;
            FILETIME creation{}, exit{}, kernel{}, user{};
            if (GetProcessTimes(proc, &creation, &exit, &kernel, &user))
            {
                ULARGE_INTEGER t{};
                t.LowPart = creation.dwLowDateTime;
                t.HighPart = creation.dwHighDateTime;
                if (!bestPid || t.QuadPart > bestTime.QuadPart)
                {
                    bestPid = pe.th32ProcessID;
                    bestTime = t;
                }
            }
            CloseHandle(proc);
        } while (Process32NextW(snap, &pe));
    }
    CloseHandle(snap);
    return bestPid;
}

std::string ExtractJsonString(const std::string& json, const char* key)
{
    const std::string needle = std::string("\"") + key + "\"";
    size_t pos = json.find(needle);
    if (pos == std::string::npos)
        return {};
    pos = json.find(':', pos + needle.size());
    if (pos == std::string::npos)
        return {};
    ++pos;
    while (pos < json.size() && (json[pos] == ' ' || json[pos] == '\t' || json[pos] == '\r' || json[pos] == '\n'))
        ++pos;
    if (pos >= json.size() || json[pos] != '"')
        return {};
    ++pos;
    std::string out;
    while (pos < json.size() && json[pos] != '"')
    {
        if (json[pos] == '\\' && pos + 1 < json.size())
            ++pos;
        out.push_back(json[pos++]);
    }
    return out;
}

struct InstanceInfo
{
    std::string id;
    std::string placeId;
    std::string username;
};

InstanceInfo GetInstanceInfo(DWORD pid)
{
    InstanceInfo result;
    if (!pid)
        return result;
    std::wstring pattern = JoinPath(InstancesDir(), L"pid_" + std::to_wstring(pid) + L"_*.json");
    WIN32_FIND_DATAW fd{};
    HANDLE find = FindFirstFileW(pattern.c_str(), &fd);
    if (find == INVALID_HANDLE_VALUE)
        return result;
    ULARGE_INTEGER bestTime{};
    std::wstring bestPath;
    do
    {
        ULARGE_INTEGER t{};
        t.LowPart = fd.ftLastWriteTime.dwLowDateTime;
        t.HighPart = fd.ftLastWriteTime.dwHighDateTime;
        if (bestPath.empty() || t.QuadPart > bestTime.QuadPart)
        {
            bestTime = t;
            bestPath = JoinPath(InstancesDir(), fd.cFileName);
        }
    } while (FindNextFileW(find, &fd));
    FindClose(find);
    if (bestPath.empty())
        return result;
    std::vector<char> bytes;
    if (!ReadFileBytes(bestPath, bytes))
        return result;
    const std::string json(bytes.begin(), bytes.end());
    result.id = ExtractJsonString(json, "id");
    result.placeId = ExtractJsonString(json, "place_id");
    result.username = ExtractJsonString(json, "username");
    return result;
}

std::wstring Utf8ToWide(const std::string& s)
{
    if (s.empty())
        return {};
    int n = MultiByteToWideChar(CP_UTF8, 0, s.data(), static_cast<int>(s.size()), nullptr, 0);
    if (n <= 0)
        return {};
    std::wstring w(static_cast<size_t>(n), L'\0');
    MultiByteToWideChar(CP_UTF8, 0, s.data(), static_cast<int>(s.size()), w.data(), n);
    return w;
}

void SetLabel(HWND label, const std::wstring& text)
{
    if (!label)
        return;
    wchar_t current[1024]{};
    const int len = GetWindowTextW(label, current, 1024);
    if (len >= 0 && std::wstring(current, static_cast<size_t>(len)) == text)
        return;
    SetWindowTextW(label, text.c_str());
}

bool ReadToken(std::vector<char>& token)
{
    std::vector<char> bytes;
    if (!ReadFileBytes(TokenPath(), bytes))
        return false;
    size_t begin = 0, end = bytes.size();
    while (begin < end && (bytes[begin] == ' ' || bytes[begin] == '\r' || bytes[begin] == '\n' || bytes[begin] == '\t'))
        ++begin;
    while (end > begin && (bytes[end - 1] == ' ' || bytes[end - 1] == '\r' || bytes[end - 1] == '\n' || bytes[end - 1] == '\t'))
        --end;
    if (end - begin != 32)
        return false;
    token.assign(bytes.begin() + begin, bytes.begin() + end);
    return true;
}

bool SendScript(const std::wstring& path, size_t& sentBytes, std::wstring& error)
{
    std::vector<char> data;
    if (!ReadFileBytes(path, data))
    {
        error = L"Не удалось прочитать файл скрипта";
        return false;
    }
    if (data.size() >= 3 && static_cast<unsigned char>(data[0]) == 0xEF &&
        static_cast<unsigned char>(data[1]) == 0xBB && static_cast<unsigned char>(data[2]) == 0xBF)
        data.erase(data.begin(), data.begin() + 3);
    if (data.empty())
    {
        error = L"Скрипт пустой";
        return false;
    }
    if (data.size() > 8 * 1024 * 1024)
    {
        error = L"Скрипт больше 8 МБ";
        return false;
    }
    std::vector<char> token;
    if (!ReadToken(token))
    {
        error = L"Нет валидного токена %LOCALAPPDATA%\\Voblox\\port.token";
        return false;
    }
    SOCKET s = socket(AF_INET, SOCK_STREAM, IPPROTO_TCP);
    if (s == INVALID_SOCKET)
    {
        error = L"socket() failed";
        return false;
    }
    DWORD timeout = 5000;
    setsockopt(s, SOL_SOCKET, SO_RCVTIMEO, reinterpret_cast<const char*>(&timeout), sizeof(timeout));
    setsockopt(s, SOL_SOCKET, SO_SNDTIMEO, reinterpret_cast<const char*>(&timeout), sizeof(timeout));
    sockaddr_in addr{};
    addr.sin_family = AF_INET;
    addr.sin_port = htons(6969);
    addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    if (connect(s, reinterpret_cast<sockaddr*>(&addr), sizeof(addr)) != 0)
    {
        closesocket(s);
        error = L"Не удалось подключиться к 127.0.0.1:6969";
        return false;
    }
    const uint32_t len = static_cast<uint32_t>(data.size());
    const unsigned char lenBytes[4] = {
        static_cast<unsigned char>((len >> 24) & 0xFF),
        static_cast<unsigned char>((len >> 16) & 0xFF),
        static_cast<unsigned char>((len >> 8) & 0xFF),
        static_cast<unsigned char>(len & 0xFF),
    };
    bool ok = WriteAll(s, token.data(), token.size()) && WriteAll(s, lenBytes, 4) && WriteAll(s, data.data(), data.size());
    closesocket(s);
    if (!ok)
    {
        error = L"Ошибка отправки скрипта";
        return false;
    }
    sentBytes = data.size();
    return true;
}

bool RunProcessAndWait(const std::wstring& application, std::wstring commandLine, const std::wstring& cwd,
                       DWORD timeoutMs, DWORD& exitCode)
{
    STARTUPINFOW si{};
    si.cb = sizeof(si);
    PROCESS_INFORMATION pi{};
    std::vector<wchar_t> cmd(commandLine.begin(), commandLine.end());
    cmd.push_back(L'\0');
    const BOOL ok = CreateProcessW(application.c_str(), cmd.data(), nullptr, nullptr, FALSE, CREATE_NO_WINDOW, nullptr,
                                   cwd.c_str(), &si, &pi);
    if (!ok)
        return false;
    const DWORD wait = WaitForSingleObject(pi.hProcess, timeoutMs);
    if (wait != WAIT_OBJECT_0)
        TerminateProcess(pi.hProcess, 1);
    GetExitCodeProcess(pi.hProcess, &exitCode);
    CloseHandle(pi.hThread);
    CloseHandle(pi.hProcess);
    return wait == WAIT_OBJECT_0;
}

bool WaitModuleServer(DWORD timeoutMs)
{
    const ULONGLONG deadline = GetTickCount64() + timeoutMs;
    while (GetTickCount64() < deadline)
    {
        std::vector<char> token;
        if (ReadToken(token) && PortReady())
            return true;
        Sleep(200);
    }
    return false;
}

void BrowseScript()
{
    wchar_t buf[MAX_PATH]{};
    if (!g_scriptPath.empty())
        wcsncpy_s(buf, g_scriptPath.c_str(), _TRUNCATE);
    OPENFILENAMEW ofn{};
    ofn.lStructSize = sizeof(ofn);
    ofn.hwndOwner = g_hwnd;
    ofn.lpstrFilter = L"Lua scripts\0*.lua;*.luau;*.txt\0All files\0*.*\0\0";
    ofn.lpstrFile = buf;
    ofn.nMaxFile = MAX_PATH;
    ofn.Flags = OFN_FILEMUSTEXIST | OFN_PATHMUSTEXIST | OFN_NOCHANGEDIR;
    ofn.lpstrTitle = L"Выберите Lua-скрипт";
    if (GetOpenFileNameW(&ofn))
    {
        g_scriptPath = buf;
        SetWindowTextW(g_edtScript, g_scriptPath.c_str());
        SetWindowTextW(g_btnInject, L"Внедрить и выполнить");
        AppendLog(L"Выбран скрипт: %s", g_scriptPath.c_str());
    }
}

void UpdateStatusLabels()
{
    const DWORD pid = FindRobloxPid();
    if (!pid)
    {
        SetLabel(g_lblRoblox, L"Roblox: НЕ ЗАПУЩЕН");
        SetLabel(g_lblPlace, L"Режим/лобби: —");
        SetLabel(g_lblModule, L"Module: —");
        g_prevPid = 0;
        g_prevInstanceId.clear();
        g_prevPlaceId.clear();
        return;
    }

    std::wstring roblox = L"Roblox: PID " + std::to_wstring(pid);
    InstanceInfo info = GetInstanceInfo(pid);
    std::wstring place = L"Режим/лобби: ";
    if (!info.placeId.empty())
    {
        place += L"PlaceId " + Utf8ToWide(info.placeId);
        if (!info.username.empty())
            place += L"  |  игрок " + Utf8ToWide(info.username);
    }
    else
    {
        place += L"ожидание данных...";
    }
    const bool ready = PortReady();
    std::wstring module = ready ? L"Module: активен (порт 6969)" : L"Module: не внедрён";
    SetLabel(g_lblRoblox, roblox);
    SetLabel(g_lblPlace, place);
    SetLabel(g_lblModule, module);

    // Auto-resend when Roblox/place/instance changes and autoload is enabled.
    const bool hasPrev = g_prevPid != 0 && (!g_prevInstanceId.empty() || !g_prevPlaceId.empty());
    const bool changed = hasPrev &&
                         (pid != g_prevPid ||
                          (!info.id.empty() && info.id != g_prevInstanceId) ||
                          (!info.placeId.empty() && info.placeId != g_prevPlaceId));
    if (pid != g_prevPid || !info.id.empty())
    {
        g_prevPid = pid;
        if (!info.id.empty())
            g_prevInstanceId = info.id;
        if (!info.placeId.empty())
            g_prevPlaceId = info.placeId;
    }
    const bool autoResend = g_chkAuto && SendMessageW(g_chkAuto, BM_GETCHECK, 0, 0) == BST_CHECKED;
    if (changed && autoResend && g_injectedOnce && !g_scriptPath.empty())
    {
        g_resendAt = GetTickCount64() + 2500;
        AppendLog(L"Обнаружена смена режима/лобби (PlaceId %s) — скрипт будет перезапущен", Utf8ToWide(info.placeId).c_str());
    }
}

void InjectNow()
{
    if (g_scriptPath.empty())
    {
        BrowseScript();
        if (g_scriptPath.empty())
            return;
    }
    const DWORD pid = FindRobloxPid();
    if (!pid)
    {
        AppendLog(L"Ошибка: RobloxPlayerBeta.exe не запущен");
        MessageBoxW(g_hwnd, L"Roblox не запущен. Сначала зайди в игру.", L"Voblox V2", MB_ICONWARNING);
        return;
    }

    if (!PortReady())
    {
        std::wstring voblox = LoaderPath();
        std::wstring module = ModulePath();
        if (GetFileAttributesW(voblox.c_str()) == INVALID_FILE_ATTRIBUTES ||
            GetFileAttributesW(module.c_str()) == INVALID_FILE_ATTRIBUTES)
        {
            AppendLog(L"Ошибка: не найдены bin\\VobloxV2Loader.exe или bin\\VobloxV2Core.dll");
            return;
        }
        AppendLog(L"Внедрение в Roblox PID %lu ...", static_cast<unsigned long>(pid));
        std::wstring cmd = L"\"" + voblox + L"\" " + std::to_wstring(pid) + L" \"" + module + L"\"";
        DWORD exitCode = 0;
        if (!RunProcessAndWait(voblox, cmd, JoinPath(g_exeDir, L"bin"), 60000, exitCode))
        {
            AppendLog(L"VobloxV2Loader.exe не завершился (timeout)");
            return;
        }
        AppendLog(L"VobloxV2Loader.exe завершён, код %lu; ожидание Module...", static_cast<unsigned long>(exitCode));
        if (!WaitModuleServer(25000))
        {
            AppendLog(L"Ошибка: Module не поднял сервер 127.0.0.1:6969");
            return;
        }
    }
    else
    {
        AppendLog(L"Module уже активен, повторный инжект не нужен");
    }

    size_t sent = 0;
    std::wstring error;
    if (!SendScript(g_scriptPath, sent, error))
    {
        AppendLog(L"Ошибка отправки скрипта: %s", error.c_str());
        return;
    }
    g_injectedOnce = true;
    AppendLog(L"Скрипт отправлен (%zu байт) в Roblox PID %lu", sent, static_cast<unsigned long>(pid));
    UpdateStatusLabels();
}

void CreateControls(HWND hwnd)
{
    g_font = CreateFontW(-15, 0, 0, 0, FW_NORMAL, FALSE, FALSE, FALSE, DEFAULT_CHARSET, OUT_DEFAULT_PRECIS,
                         CLIP_DEFAULT_PRECIS, CLEARTYPE_QUALITY, DEFAULT_PITCH | FF_DONTCARE, L"Segoe UI");

    auto make = [&](const wchar_t* cls, const wchar_t* text, DWORD style, int x, int y, int w, int h, int id) {
        HWND c = CreateWindowExW(0, cls, text, WS_CHILD | WS_VISIBLE | style, x, y, w, h, hwnd,
                                 reinterpret_cast<HMENU>(static_cast<INT_PTR>(id)), nullptr, nullptr);
        SendMessageW(c, WM_SETFONT, reinterpret_cast<WPARAM>(g_font), TRUE);
        return c;
    };

    g_lblRoblox = make(L"STATIC", L"Roblox: проверка...", 0, 16, 14, 600, 22, 0);
    g_lblPlace = make(L"STATIC", L"Режим/лобби: —", 0, 16, 38, 600, 22, 0);
    g_lblModule = make(L"STATIC", L"Module: —", 0, 16, 62, 600, 22, 0);

    make(L"STATIC", L"Lua-скрипт:", 0, 16, 98, 200, 20, 0);
    g_edtScript = make(L"EDIT", L"", ES_AUTOHSCROLL | WS_BORDER, 16, 120, 470, 24, 101);
    g_btnBrowse = make(L"BUTTON", L"Выбрать .lua...", BS_PUSHBUTTON, 496, 119, 100, 26, 102);
    g_btnInject = make(L"BUTTON", L"Внедрить и выполнить", BS_DEFPUSHBUTTON, 16, 156, 190, 30, 103);
    g_chkAuto = make(L"BUTTON", L"Автоперезапуск скрипта при смене лобби/режима", BS_AUTOCHECKBOX, 220, 160, 380, 24, 104);
    SendMessageW(g_chkAuto, BM_SETCHECK, BST_CHECKED, 0);

    g_edtLog = CreateWindowExW(WS_EX_CLIENTEDGE, L"EDIT", L"", WS_CHILD | WS_VISIBLE | WS_VSCROLL | ES_MULTILINE |
                                                                ES_READONLY | ES_AUTOVSCROLL, 16, 200, 580, 190, hwnd,
                               reinterpret_cast<HMENU>(105), nullptr, nullptr);
    SendMessageW(g_edtLog, WM_SETFONT, reinterpret_cast<WPARAM>(g_font), TRUE);
    SendMessageW(g_edtLog, EM_SETLIMITTEXT, 0, 0);
}

LRESULT CALLBACK WindowProc(HWND hwnd, UINT msg, WPARAM wParam, LPARAM lParam)
{
    switch (msg)
    {
    case WM_CREATE:
        CreateControls(hwnd);
        DragAcceptFiles(hwnd, TRUE);
        if (!g_scriptPath.empty())
        {
            SetWindowTextW(g_edtScript, g_scriptPath.c_str());
            AppendLog(L"Скрипт из командной строки: %s", g_scriptPath.c_str());
        }
        AppendLog(L"Voblox V2 готов. Запусти Roblox (Rocore/VoxelWars), выбери .lua и нажми «Внедрить и выполнить».");
        SetTimer(hwnd, kTimerId, 1000, nullptr);
        UpdateStatusLabels();
        if (g_autoInject && !g_scriptPath.empty())
            PostMessageW(hwnd, WM_COMMAND, 103, 0);
        return 0;
    case WM_TIMER:
        if (wParam == kTimerId)
        {
            if (g_resendAt && GetTickCount64() >= g_resendAt)
            {
                g_resendAt = 0;
                if (g_injectedOnce && !g_scriptPath.empty())
                {
                    AppendLog(L"Перезапуск скрипта после смены режима/лобби...");
                    InjectNow();
                }
            }
            UpdateStatusLabels();
        }
        return 0;
    case WM_COMMAND:
        if (LOWORD(wParam) == 102)
            BrowseScript();
        else if (LOWORD(wParam) == 103)
            InjectNow();
        return 0;
    case WM_DROPFILES:
    {
        HDROP drop = reinterpret_cast<HDROP>(wParam);
        wchar_t buf[MAX_PATH]{};
        if (DragQueryFileW(drop, 0, buf, MAX_PATH))
        {
            g_scriptPath = buf;
            SetWindowTextW(g_edtScript, g_scriptPath.c_str());
            AppendLog(L"Перетащен скрипт: %s", g_scriptPath.c_str());
        }
        DragFinish(drop);
        return 0;
    }
    case WM_DESTROY:
        KillTimer(hwnd, kTimerId);
        if (g_font)
            DeleteObject(g_font);
        PostQuitMessage(0);
        return 0;
    }
    return DefWindowProcW(hwnd, msg, wParam, lParam);
}
} // namespace

int WINAPI wWinMain(HINSTANCE instance, HINSTANCE, PWSTR, int show)
{
    g_exeDir = GetExeDirectory();

    int argc = 0;
    LPWSTR* argv = CommandLineToArgvW(GetCommandLineW(), &argc);
    if (argv)
    {
        for (int i = 1; i < argc; ++i)
        {
            const std::wstring arg = argv[i];
            if (_wcsicmp(arg.c_str(), L"--auto") == 0)
                g_autoInject = true;
            else if (!arg.empty() && arg[0] != L'-' && g_scriptPath.empty())
                g_scriptPath = arg;
        }
        LocalFree(argv);
    }

    WSADATA wsa{};
    g_socketReady = WSAStartup(MAKEWORD(2, 2), &wsa) == 0;

    WNDCLASSEXW wc{};
    wc.cbSize = sizeof(wc);
    wc.lpfnWndProc = WindowProc;
    wc.hInstance = instance;
    wc.hCursor = LoadCursorW(nullptr, IDC_ARROW);
    wc.hbrBackground = reinterpret_cast<HBRUSH>(COLOR_WINDOW + 1);
    wc.lpszClassName = kClassName;
    wc.hIcon = LoadIconW(nullptr, IDI_APPLICATION);
    RegisterClassExW(&wc);

    const int width = 630;
    const int height = 450;
    const int screenW = GetSystemMetrics(SM_CXSCREEN);
    const int screenH = GetSystemMetrics(SM_CYSCREEN);
    g_hwnd = CreateWindowExW(WS_EX_ACCEPTFILES, kClassName, L"Voblox V2 — Lua Injector (Roblox 0.751.1608)",
                             WS_OVERLAPPED | WS_CAPTION | WS_SYSMENU | WS_MINIMIZEBOX | WS_VISIBLE,
                             (screenW - width) / 2, (screenH - height) / 2, width, height, nullptr, nullptr, instance,
                             nullptr);
    if (!g_hwnd)
        return 1;

    MSG msg{};
    while (GetMessageW(&msg, nullptr, 0, 0) > 0)
    {
        TranslateMessage(&msg);
        DispatchMessageW(&msg);
    }
    if (g_socketReady)
        WSACleanup();
    return 0;
}
