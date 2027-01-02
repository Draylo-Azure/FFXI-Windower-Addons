// BuffHide.cpp - keeps the game's own status icons and their times off the screen while BuffBar shows yours. By Draylo.
//
// The game draws every window by one function. For the window with your status icons it's asked first here, and that one is left out of
// the drawing while wanted. What's in it goes on being worked out, so the buff menu and cancelling buffs work as before.
//
//   * The game's code is looked at first: when it isn't exactly what's expected (after an update of the game, say), nothing is touched.
//   * The addon says "still wanted" a few times a second. When it stops (unloaded, an error), the game's own come back by themselves.
//   * It stays in memory once used and only passes on, so reloading the addon never pulls it out from under the game.
//
// Where these places are and what the fields mean was learned from VanaCore's documentation (github.com/CatsAndBoats/VanaCore); the code is our own.
// Build: python3 -m ziglang c++ -target x86-windows-gnu -std=c++17 -O2 -shared -s -mno-sse -o _BuffHide1.dll BuffHide.cpp
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <initializer_list>
#include <type_traits>

namespace {
using lua_State = struct lua_State;
using lua_CFunction = int(__cdecl*)(lua_State*);
void(__cdecl* l_createtable)(lua_State*, int, int);
void(__cdecl* l_pushcclosure)(lua_State*, lua_CFunction, int);
void(__cdecl* l_setfield)(lua_State*, int, char const*);
void(__cdecl* l_pushstring)(lua_State*, char const*);
void(__cdecl* l_pushnumber)(lua_State*, double);
double(__cdecl* l_tonumber)(lua_State*, int);
char const*(__cdecl* l_tolstring)(lua_State*, int, std::size_t*) = nullptr;

std::uint32_t word(std::uintptr_t at) { std::uint32_t v; std::memcpy(&v, reinterpret_cast<void const*>(at), 4); return v; }
template <class T> T& at(void* p, int o) { return *reinterpret_cast<T*>(static_cast<char*>(p) + o); }
bool readable(std::uintptr_t p, std::size_t n) {
    MEMORY_BASIC_INFORMATION r {};
    if (!p || !VirtualQuery(reinterpret_cast<void const*>(p), &r, sizeof(r)) || r.State != MEM_COMMIT || (r.Protect & (PAGE_GUARD | PAGE_NOACCESS | PAGE_EXECUTE))) return false;
    return p + n <= reinterpret_cast<std::uintptr_t>(r.BaseAddress) + r.RegionSize;
}

HMODULE g_module = nullptr;                              // the game's code these places were found in
char const* g_why = nullptr;                             // why it can't be done, once that's known for good
struct { std::uintptr_t start = 0, size = 0; } g_code;
bool same(std::uintptr_t p, short const* q, int n) { auto const* b = reinterpret_cast<unsigned char const*>(p); for (int i = 0; i < n; ++i) if (q[i] >= 0 && b[i] != q[i]) return false; return true; }
// The one place with these bytes (-1: any). 0: none, or more than one. The first `skip` of them aren't looked at
std::uintptr_t only(short const* q, int n, int skip = 0) {
    std::uintptr_t found = 0;
    for (std::uintptr_t p = g_code.start; p + n <= g_code.start + g_code.size; ++p) if (same(p + skip, q + skip, n - skip)) { if (found) return 0; found = p; }
    return found;
}
#define COUNT(p) static_cast<int>(sizeof(p) / sizeof(p[0]))
bool in_game(std::uintptr_t p) { HMODULE of = nullptr; return GetModuleHandleExA(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT, reinterpret_cast<char const*>(p), &of) && of == g_module; }

DWORD g_told = 0;                                        // when the addon last said so
int g_want = 0;                                          // 1, 2, 4: which of them
unsigned g_line = 0;                                     // times the line that's typed in was there to be drawn, left out or not
unsigned g_left = 0;                                     // times something was left out
bool wanted(int which) { return (g_want & which) && GetTickCount() - g_told < 4000; }

// The start of a function (five bytes, whole instructions that don't care where they are) replaced by a jump to ours. `next`
// is what goes on with it: the bytes that were there and a jump behind them, or whoever sat there before us
struct Hook { std::uintptr_t site = 0, to = 0; void* next = nullptr; } g_hook;
bool code(std::uintptr_t p, void const* b, std::size_t n) {
    DWORD old = 0;
    if (!VirtualProtect(reinterpret_cast<void*>(p), n, PAGE_EXECUTE_READWRITE, &old)) return false;
    std::memcpy(reinterpret_cast<void*>(p), b, n);
    VirtualProtect(reinterpret_cast<void*>(p), n, old, &old); FlushInstructionCache(GetCurrentProcess(), reinterpret_cast<void*>(p), n);
    return true;
}
// (n: how many bytes of whole instructions make room for it, five or more)
bool put_in(Hook& h, std::uintptr_t site, void* ours, int n = 5) {
    if (h.site == site && h.next) return true;           // (ours, or somebody in front of ours who passes on)
    unsigned char b[8]; std::memcpy(b, reinterpret_cast<void*>(site), 8);
    void* next;
    if (b[0] == 0xE9) next = reinterpret_cast<void*>(site + 5 + word(site + 1));
    else {
        auto* t = static_cast<unsigned char*>(VirtualAlloc(nullptr, 32, MEM_COMMIT | MEM_RESERVE, PAGE_EXECUTE_READWRITE));
        if (!t) return false;
        std::memcpy(t, b, n); t[n] = 0xE9; std::int32_t const back = static_cast<std::int32_t>(site + n - (reinterpret_cast<std::uintptr_t>(t) + n + 5)); std::memcpy(t + n + 1, &back, 4);
        FlushInstructionCache(GetCurrentProcess(), t, 32);
        next = t;
    }
    HMODULE self = nullptr;                              // from here on the game calls us: never leave
    if (!GetModuleHandleExA(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_PIN, reinterpret_cast<char const*>(&word), &self)) return false;
    h = {site, reinterpret_cast<std::uintptr_t>(ours), next};
    unsigned char j[5] = {0xE9}; std::int32_t const rel = static_cast<std::int32_t>(h.to - (site + 5)); std::memcpy(j + 1, &rel, 4);
    if (!code(site, j, 5)) { h = {}; return false; }
    return true;
}

// void draw(), a window in ecx: its calc (timers, closing) first, then its pieces
using Draw = void(__fastcall*)(void*, void*);
using Calc = void(__fastcall*)(void*, void*);
Calc g_calc = nullptr;
std::uintptr_t g_site = 0;
constexpr int kLayout = 4, kOwner = 0xC, kState = 0x10, kDelay = 0x56, kName = 0x46, kGauge = 0x40, kClosing = 0xE;
void __fastcall draw(void* w, void* edx) {
    if (w && g_want) {
        void* const layout = at<void*>(w, kLayout);
        char const* const n = layout ? static_cast<char const*>(layout) + kName : "";
        if (layout && !std::memcmp(n, "menu    buff    ", 16) && wanted(1)) {
            g_calc(w, nullptr);
            if (at<short>(w, kDelay) > 0) --at<short>(w, kDelay);
            ++g_left;
            return;
        }
    }
    reinterpret_cast<Draw>(g_hook.next)(w, edx);
}
bool look() {
    static short const start[] = {0x83, 0xEC, 0x24, 0x53, 0x55, 0x56, 0x57, 0x8B, 0xE9, 0xE8, -1, -1, -1, -1, 0x66, 0x8B, 0x45, 0x56, 0x33, 0xFF, 0x66, 0x3B, 0xC7, 0x7E, 0x05, 0x48, 0x66, 0x89, 0x45, 0x56};
    g_site = only(start, COUNT(start), 5);
    if (!g_site || (!same(g_site, start, 5) && *reinterpret_cast<unsigned char*>(g_site) != 0xE9)) return false;
    std::uintptr_t const c = g_site + 14 + word(g_site + 10);
    if (!in_game(c)) return false;
    g_calc = reinterpret_cast<Calc>(c);
    return true;
}
bool start() { return put_in(g_hook, g_site, reinterpret_cast<void*>(&draw)); }
bool gone() { return g_hook.site && *reinterpret_cast<unsigned char*>(g_hook.site) != 0xE9; }
void forget() { g_hook = {}; }

bool find() {
    HMODULE const m = GetModuleHandleA("FFXiMain.dll");
    if (!m) { g_module = nullptr; return false; }
    if (m == g_module && !gone()) return g_why == nullptr;
    g_module = m; g_why = nullptr; forget();          // (a new game, or the same place filled again after a logout)
    auto const base = reinterpret_cast<std::uintptr_t>(m);
    auto const* const nt = reinterpret_cast<IMAGE_NT_HEADERS32 const*>(base + reinterpret_cast<IMAGE_DOS_HEADER const*>(base)->e_lfanew);
    auto const* s = IMAGE_FIRST_SECTION(nt); g_code = {};
    for (unsigned i = 0; i < nt->FileHeader.NumberOfSections; ++i, ++s) if ((s->Characteristics & IMAGE_SCN_MEM_EXECUTE) && s->Misc.VirtualSize > g_code.size) g_code = {base + s->VirtualAddress, s->Misc.VirtualSize};
    for (std::uintptr_t p = g_code.start; p < g_code.start + g_code.size;) {
        MEMORY_BASIC_INFORMATION r {}; if (!VirtualQuery(reinterpret_cast<void const*>(p), &r, sizeof(r)) || r.State != MEM_COMMIT || (r.Protect & (PAGE_GUARD | PAGE_NOACCESS | PAGE_EXECUTE))) { g_why = "the game's code can't be read"; return false; }
        p = reinterpret_cast<std::uintptr_t>(r.BaseAddress) + r.RegionSize;
    }
    if (g_code.size < 0x1000 || !look()) { g_why = "the game's code has changed"; return false; }
    return true;
}

// want(which): 0 none, 1 the status icons. To be said again at least every few seconds. -> "yes", "no", or why it can't be done
int __cdecl lua_want(lua_State* L) {
    int const n = static_cast<int>(l_tonumber(L, 1)) & 7;
    g_told = GetTickCount();
    if (!n) { g_want = 0; l_pushstring(L, "no"); return 1; }
    char const* r = "yes";
    if (!find()) r = g_why ? g_why : "the game isn't running yet";
    else if (!start()) r = "the game's code can't be changed";
    g_want = std::strcmp(r, "yes") ? 0 : n;
    l_pushstring(L, r); return 1;
}
int __cdecl lua_stop(lua_State*) { g_want = 0; return 0; }
int __cdecl lua_count(lua_State* L) { l_pushnumber(L, g_left); l_pushnumber(L, g_line); return 2; }
}

#define OPEN luaopen__BuffHide1
extern "C" __declspec(dllexport) int __cdecl OPEN(lua_State* L) {
    HMODULE m = GetModuleHandleA("LuaCore.dll"); if (!m || !GetProcAddress(m, "lua_createtable")) m = GetModuleHandleA("lua51.dll");
    if (!m) return 0;
    auto get = [&](auto& f, char const* n) { f = reinterpret_cast<std::remove_reference_t<decltype(f)>>(reinterpret_cast<void*>(GetProcAddress(m, n))); return f != nullptr; };
    if (!get(l_createtable, "lua_createtable") || !get(l_pushcclosure, "lua_pushcclosure") || !get(l_setfield, "lua_setfield") || !get(l_pushstring, "lua_pushstring") || !get(l_pushnumber, "lua_pushnumber") || !get(l_tonumber, "lua_tonumber")) return 0;
    get(l_tolstring, "lua_tolstring");
    l_createtable(L, 0, 28);
    struct { char const* n; lua_CFunction f; } const all[] = {{"want", lua_want}, {"stop", lua_stop}, {"count", lua_count},
    };
    for (auto const& q : all) { l_pushcclosure(L, q.f, 0); l_setfield(L, -2, q.n); }
    return 1;
}
BOOL WINAPI DllMain(HINSTANCE, DWORD, LPVOID) { return TRUE; }
