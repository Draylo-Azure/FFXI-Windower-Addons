// _AnonTitle2.dll - the game window's title (and taskbar name) with the shown name in place of yours, for the Anon addon.
// Only this game's own windows, only where your name stands as a whole word; restore() puts back exactly what was there.
// Part of Anon (Draylo), BSD 3-Clause.
//   swap(real, shown) -> how many titles were changed now        restore() -> how many were put back
//   mend(real, shown names) -> how many still had one of them
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <string>
#include <vector>

using lua_State = struct lua_State;
using lua_CFunction = int(__cdecl*)(lua_State*);
#define ALIGN __attribute__((force_align_arg_pointer))
namespace {
struct LuaApi {
    void(__cdecl* createtable)(lua_State*, int, int);
    void(__cdecl* pushcclosure)(lua_State*, lua_CFunction, int);
    void(__cdecl* setfield)(lua_State*, int, char const*);
    void(__cdecl* pushinteger)(lua_State*, int);
    int(__cdecl* gettop)(lua_State*);
    char const*(__cdecl* tolstring)(lua_State*, int, std::size_t*);
} L_ {};
struct Kept { HWND w; std::wstring was, now; };
std::vector<Kept> g_kept;

std::wstring wide(char const* s) { std::wstring r; for (; s && *s; ++s) r += static_cast<wchar_t>(static_cast<unsigned char>(*s)); return r; }
bool letter(wchar_t c) { return (c >= L'A' && c <= L'Z') || (c >= L'a' && c <= L'z'); }
std::wstring title(HWND w) {                     // (InternalGetWindowText sends no message: safe from any thread)
    wchar_t b[512] {};
    int const n = InternalGetWindowText(w, b, 511);
    return std::wstring(b, n > 0 ? static_cast<std::size_t>(n) : 0);
}
bool put(HWND w, std::wstring const& s) {        // (a window that doesn't answer is left alone, never waited on)
    DWORD_PTR r = 0;
    return SendMessageTimeoutW(w, WM_SETTEXT, 0, reinterpret_cast<LPARAM>(s.c_str()), SMTO_ABORTIFHUNG | SMTO_BLOCK, 200, &r) != 0;
}
std::wstring replaced(std::wstring s, std::wstring const& a, std::wstring const& b, bool* any) {
    for (std::size_t at = s.find(a); at != std::wstring::npos; at = s.find(a, at)) {
        bool const whole = (at == 0 || !letter(s[at - 1])) && (at + a.size() >= s.size() || !letter(s[at + a.size()]));
        if (whole) { s.replace(at, a.size(), b); at += b.size(); *any = true; } else at += a.size();
    }
    return s;
}
BOOL CALLBACK each(HWND w, LPARAM p) {
    DWORD pid = 0; GetWindowThreadProcessId(w, &pid);
    if (pid == GetCurrentProcessId() && !GetWindow(w, GW_OWNER)) reinterpret_cast<std::vector<HWND>*>(p)->push_back(w);
    return TRUE;
}
std::vector<HWND> mine() { std::vector<HWND> r; EnumWindows(each, reinterpret_cast<LPARAM>(&r)); return r; }
char const* text(lua_State* L, int i) { char const* s = L_.gettop(L) >= i ? L_.tolstring(L, i, nullptr) : nullptr; return s ? s : ""; }

int ALIGN __cdecl lua_swap(lua_State* L) {
    std::wstring const real = wide(text(L, 1)), shown = wide(text(L, 2));
    int n = 0;
    if (real.size() >= 3 && shown.size() >= 3 && real != shown) for (HWND w : mine()) {
        std::wstring const now = title(w);
        bool any = false;
        std::wstring const to = replaced(now, real, shown, &any);
        if (!any) continue;
        Kept* k = nullptr;
        for (Kept& x : g_kept) if (x.w == w) k = &x;
        if (!k) { g_kept.push_back({w, now, L""}); k = &g_kept.back(); }
        else k->was = replaced(now, shown, real, &any);   // (the game wrote a new title since: that's the one to give back)
        if (put(w, to)) { k->now = to; ++n; }
    }
    L_.pushinteger(L, n); return 1;
}
int ALIGN __cdecl lua_restore(lua_State* L) {
    int n = 0;
    for (Kept const& k : g_kept) if (IsWindow(k.w) && title(k.w) == k.now && put(k.w, k.was)) ++n;
    g_kept.clear();
    L_.pushinteger(L, n); return 1;
}
// Your name back in place of any of these shown names (words with spaces between), whatever is remembered here: also after a
// reload, or when a window was too busy to take it. -> how many had one; 0 = all right now
int ALIGN __cdecl lua_mend(lua_State* L) {
    std::wstring const real = wide(text(L, 1)), all = wide(text(L, 2));
    std::vector<std::wstring> names;
    for (std::size_t at = 0; at < all.size();) {
        std::size_t end = all.find(L' ', at);
        if (end == std::wstring::npos) end = all.size();
        if (end - at >= 3) names.push_back(all.substr(at, end - at));
        at = end + 1;
    }
    int n = 0;
    if (real.size() >= 3) for (HWND w : mine()) {
        std::wstring to = title(w);
        bool any = false;
        for (std::wstring const& x : names) if (x != real) to = replaced(to, x, real, &any);
        if (any) { ++n; put(w, to); }
    }
    g_kept.clear();
    L_.pushinteger(L, n); return 1;
}
}
extern "C" __declspec(dllexport) int ALIGN __cdecl luaopen__AnonTitle2(lua_State* L) {
    for (char const* host : {"LuaCore.dll", "lua51.dll", "lua5.1.dll"}) {
        HMODULE const m = GetModuleHandleA(host);
        if (!m) continue;
#define BIND(f) L_.f = reinterpret_cast<decltype(L_.f)>(reinterpret_cast<void*>(GetProcAddress(m, "lua_" #f)))
        BIND(createtable); BIND(pushcclosure); BIND(setfield); BIND(pushinteger); BIND(gettop); BIND(tolstring);
#undef BIND
        if (!L_.createtable || !L_.pushcclosure || !L_.setfield || !L_.pushinteger || !L_.gettop || !L_.tolstring) continue;
        L_.createtable(L, 0, 2);
        L_.pushcclosure(L, lua_swap, 0); L_.setfield(L, -2, "swap");
        L_.pushcclosure(L, lua_restore, 0); L_.setfield(L, -2, "restore");
        L_.pushcclosure(L, lua_mend, 0); L_.setfield(L, -2, "mend");
        return 1;
    }
    return 0;
}
BOOL WINAPI DllMain(HINSTANCE, DWORD, LPVOID) { return TRUE; }
