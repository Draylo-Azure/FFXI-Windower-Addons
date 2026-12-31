// LibraBody.cpp - Libra's body effects with XIris. Part of Libra (Draylo).
//
// XIris (KraturLabs' renderer) draws people and monsters itself and leaves the game's own drawing of them out, and that drawing is what Libra changes when it turns a body
// to stone or lets it melt. The game draws each body by one function of its own, called from two places, and XIris sits in those two calls. This goes in front of it there:
// a body Libra is changing right now goes straight to the game's function, everybody else goes on to XIris.
//
//   * Nothing is changed without XIris, or when the game's code isn't exactly what's expected (after an update of the game, say).
//   * It's only in place while a body needs it, and taken out again a few seconds later, when you log out, and when Libra goes.
//   * If something else has put itself in front of this one meanwhile, that is left alone, and this DLL stays in memory for it.
//
// Build: i686-w64-mingw32-g++ -std=c++17 -O2 -mno-sse -shared -static -o _LibraBody1.dll LibraBody.cpp
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <type_traits>

namespace {
using lua_State = struct lua_State;
using lua_CFunction = int(__cdecl*)(lua_State*);
void(__cdecl* l_createtable)(lua_State*, int, int);
void(__cdecl* l_pushcclosure)(lua_State*, lua_CFunction, int);
void(__cdecl* l_setfield)(lua_State*, int, char const*);
void(__cdecl* l_pushstring)(lua_State*, char const*);
double(__cdecl* l_tonumber)(lua_State*, int);

bool readable(std::uintptr_t at, std::size_t n) {
    MEMORY_BASIC_INFORMATION r {};
    if (!at || !VirtualQuery(reinterpret_cast<void const*>(at), &r, sizeof(r)) || r.State != MEM_COMMIT || (r.Protect & (PAGE_GUARD | PAGE_NOACCESS | PAGE_EXECUTE))) return false;
    return at + n <= reinterpret_cast<std::uintptr_t>(r.BaseAddress) + r.RegionSize;
}
std::uint32_t word(std::uintptr_t at) { std::uint32_t v; std::memcpy(&v, reinterpret_cast<void const*>(at), 4); return v; }

// The one place in the game's code with these bytes (-1: any). 0: none, or more than one
struct Code { std::uintptr_t start = 0, size = 0; } g_code;
bool same(std::uintptr_t at, short const* p, int n) { auto const* b = reinterpret_cast<unsigned char const*>(at); for (int i = 0; i < n; ++i) if (p[i] >= 0 && b[i] != p[i]) return false; return true; }
std::uintptr_t only(short const* p, int n) {
    std::uintptr_t found = 0;
    auto const* b = reinterpret_cast<unsigned char const*>(g_code.start); auto const* const end = b + g_code.size - n;
    while (b <= end && (b = static_cast<unsigned char const*>(std::memchr(b, p[0], static_cast<std::size_t>(end - b) + 1)))) {
        if (same(reinterpret_cast<std::uintptr_t>(b), p, n)) { if (found) return 0; found = reinterpret_cast<std::uintptr_t>(b); }
        ++b;
    }
    return found;
}
#define ONLY(p) only(p, static_cast<int>(sizeof(p) / sizeof(p[0])))

// self in ecx, seven more on the stack, which the one called takes off
using Draw = void(__fastcall*)(std::uint32_t self, std::uint32_t, std::uint32_t actor, std::uint32_t, std::uint32_t, std::uint32_t, std::uint32_t, std::uint32_t, std::uint32_t);
std::uintptr_t g_site[2] {}, g_list = 0;
Draw g_game = nullptr, g_next = nullptr;                  // the game's own; whoever sat in the calls before (XIris)
bool g_in = false, g_pinned = false;
char const* g_why = nullptr;                             // why it can't be done, once that's known for good
unsigned g_given = 0;                                    // bodies handed to the game so far

constexpr int kMost = 24;
constexpr DWORD kKeep = 400, kIdle = 3000;               // ms: a body stays the game's that long after it was last asked for; then all of this goes
struct One { std::uint32_t actor; DWORD at; } g_one[kMost] {};
DWORD g_asked = 0;

void __fastcall draw(std::uint32_t self, std::uint32_t edx, std::uint32_t actor, std::uint32_t a, std::uint32_t b, std::uint32_t c, std::uint32_t d, std::uint32_t e, std::uint32_t f) {
    for (One const& o : g_one) if (o.actor && o.actor == actor) {
        if (GetTickCount() - o.at < kKeep) { ++g_given; return g_game(self, edx, actor, a, b, c, d, e, f); }
        break;
    }
    g_next(self, edx, actor, a, b, c, d, e, f);
}

std::uintptr_t target(std::uintptr_t site) { return site + 5 + word(site + 1); }
bool point(std::uintptr_t site, std::uintptr_t to) {
    DWORD old = 0; void* const at = reinterpret_cast<void*>(site + 1);
    if (!VirtualProtect(at, 4, PAGE_EXECUTE_READWRITE, &old)) return false;
    InterlockedExchange(reinterpret_cast<LONG volatile*>(at), static_cast<LONG>(to - site - 5));
    VirtualProtect(at, 4, old, &old); FlushInstructionCache(GetCurrentProcess(), at, 4);
    return true;
}
HMODULE xiris() { HMODULE const m = GetModuleHandleA("d3d8.dll"); return m && GetProcAddress(m, "xi12_look_command") ? m : nullptr; }
bool inside(HMODULE m, std::uintptr_t at) { HMODULE of = nullptr; return GetModuleHandleExA(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT, reinterpret_cast<char const*>(at), &of) && of == m; }

HMODULE g_module = nullptr;                              // the game's code these places were found in
bool find() {
    HMODULE const m = GetModuleHandleA("FFXiMain.dll");
    if (!m) return false;
    if (m == g_module) return g_why == nullptr;
    g_module = m; g_why = nullptr; g_site[0] = g_site[1] = g_list = 0; g_game = nullptr;
    auto const base = reinterpret_cast<std::uintptr_t>(m);
    auto const* const nt = reinterpret_cast<IMAGE_NT_HEADERS32 const*>(base + reinterpret_cast<IMAGE_DOS_HEADER const*>(base)->e_lfanew);
    auto const* s = IMAGE_FIRST_SECTION(nt); g_code = {};
    for (unsigned i = 0; i < nt->FileHeader.NumberOfSections; ++i, ++s) if ((s->Characteristics & IMAGE_SCN_MEM_EXECUTE) && s->Misc.VirtualSize > g_code.size) g_code = {base + s->VirtualAddress, s->Misc.VirtualSize};
    for (std::uintptr_t at = g_code.start; at < g_code.start + g_code.size;) {      // (all of it can be read? else none of it is)
        MEMORY_BASIC_INFORMATION r {}; if (!VirtualQuery(reinterpret_cast<void const*>(at), &r, sizeof(r)) || r.State != MEM_COMMIT || (r.Protect & (PAGE_GUARD | PAGE_NOACCESS | PAGE_EXECUTE))) { g_why = "the game's code can't be read"; return false; }
        at = reinterpret_cast<std::uintptr_t>(r.BaseAddress) + r.RegionSize;
    }
    if (g_code.size < 0x1000) { g_why = "the game's code can't be read"; return false; }
    static short const model[] = {0x83, 0xEC, 0x7C, 0x8B, 0x84, 0x24, 0x8C, 0, 0, 0, 0x53, 0x55, 0x56, 0x8B, 0xE9, 0x57, 0x8D, 0x4C, 0x24, 0x3C};
    static short const leaves[] = {0x5E, 0x5D, 0x5B, 0x83, 0xC4, 0x7C, 0xC2, 0x1C, 0x00};
    static short const first[] = {0x8D, 0x8E, 0x74, 0x06, 0, 0, 0xE8, -1, -1, -1, -1, 0xEB, 0x38, 0x8B, 0x54, 0x24, 0x20, 0x8D, 0x44, 0x24, 0x24, 0x52};
    static short const second[] = {0x8D, 0x8E, 0x74, 0x06, 0, 0, 0xE8, -1, -1, -1, -1, 0xFF, 0x05, -1, -1, -1, -1, 0x8B, 0xCE, 0xC6, 0x86, 0xB0, 0, 0, 0, 0};
    static short const list[] = {0x8B, 0x56, 0x0C, 0x8B, 0x04, 0x2A, 0x8B, 0x04, 0x85};      // (the game's list of everybody: its address follows)
    std::uintptr_t const f = ONLY(model), a = ONLY(first), b = ONLY(second);
    std::uintptr_t l = 0; for (std::uintptr_t at = g_code.start; at + 13 <= g_code.start + g_code.size && !l; ++at) if (same(at, list, 9)) l = at;      // (the first one, as LibraShade takes it)
    if (!f || !a || !b || b != a + 0x34 || !same(f + 0xDC, leaves, 9) || !l || !readable(word(l + 9), 0x900 * 4)) { g_why = "the game's code has changed"; return false; }
    g_game = reinterpret_cast<Draw>(f); g_site[0] = a + 6; g_site[1] = b + 6; g_list = word(l + 9);
    return true;
}

// what's to be said of it: "none" (no XIris), "ready", "free" (XIris leaves bodies to the game already), or why not
char const* state() {
    HMODULE const x = xiris(); if (!x) return "none";
    if (!find()) return g_why ? g_why : "the game isn't running yet";
    if (g_in) return "ready";
    std::uintptr_t const a = target(g_site[0]), b = target(g_site[1]);
    if (a != b) return "something else is in the way";
    if (a == reinterpret_cast<std::uintptr_t>(g_game)) return "free";
    return inside(x, a) ? "ready" : "something else is in the way";
}
bool put_in() {
    if (g_in) return true;
    if (std::strcmp(state(), "ready") != 0) return false;
    g_next = reinterpret_cast<Draw>(target(g_site[0]));
    auto const me = reinterpret_cast<std::uintptr_t>(&draw), was = reinterpret_cast<std::uintptr_t>(g_next);
    if (!point(g_site[0], me)) return false;
    if (!point(g_site[1], me)) { point(g_site[0], was); return false; }
    return g_in = true;
}
void take_out() {
    std::memset(g_one, 0, sizeof(g_one));
    if (!g_in) return;
    if (GetModuleHandleA("FFXiMain.dll") != g_module) { g_in = false; g_module = nullptr; return; }      // (the game has gone, and these places with it)
    auto const me = reinterpret_cast<std::uintptr_t>(&draw), was = reinterpret_cast<std::uintptr_t>(g_next); bool all = true;
    for (std::uintptr_t s : g_site) if (target(s) == me) all = point(s, was) && all; else if (target(s) != was) all = false;
    if (all) { g_in = false; return; }
    if (!g_pinned) { HMODULE self = nullptr; g_pinned = GetModuleHandleExA(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_PIN, reinterpret_cast<char const*>(&draw), &self) != 0; }      // (somebody calls this one still: it only passes on)
}

int __cdecl lua_state(lua_State* L) { l_pushstring(L, state()); return 1; }
// give(index): that one is the game's to draw, for a moment. -> "yes" or "no"
int __cdecl lua_give(lua_State* L) {
    double const n = l_tonumber(L, 1); bool ok = false;
    if (n >= 1 && n < 0x900 && put_in()) {
        std::uintptr_t const slot = g_list + static_cast<std::uint32_t>(n) * 4; std::uint32_t const e = readable(slot, 4) ? word(slot) : 0, actor = e && readable(e + 0xA0, 4) ? word(e + 0xA0) : 0;
        if (actor) {
            DWORD const now = GetTickCount(); One* to = nullptr;
            for (One& o : g_one) if (o.actor == actor) to = &o;
            for (One& o : g_one) if (!to && (!o.actor || now - o.at >= kKeep)) to = &o;
            if (to) { *to = {actor, now}; ok = true; }
        }
        g_asked = GetTickCount();
    }
    l_pushstring(L, ok ? "yes" : "no"); return 1;
}
int __cdecl lua_tick(lua_State*) { if (g_in && GetTickCount() - g_asked > kIdle) take_out(); return 0; }
int __cdecl lua_stop(lua_State*) { take_out(); return 0; }
int __cdecl lua_info(lua_State* L) { char b[96]; std::snprintf(b, sizeof(b), "%s, %u drawn", g_in ? "in" : "out", g_given); l_pushstring(L, b); return 1; }
}

extern "C" __declspec(dllexport) int __cdecl luaopen__LibraBody1(lua_State* L) {
    HMODULE m = GetModuleHandleA("LuaCore.dll"); if (!m || !GetProcAddress(m, "lua_createtable")) m = GetModuleHandleA("lua51.dll");
    if (!m) return 0;
    auto get = [&](auto& f, char const* n) { f = reinterpret_cast<std::remove_reference_t<decltype(f)>>(reinterpret_cast<void*>(GetProcAddress(m, n))); return f != nullptr; };
    if (!get(l_createtable, "lua_createtable") || !get(l_pushcclosure, "lua_pushcclosure") || !get(l_setfield, "lua_setfield") || !get(l_pushstring, "lua_pushstring") || !get(l_tonumber, "lua_tonumber")) return 0;
    l_createtable(L, 0, 5);
    struct { char const* n; lua_CFunction f; } const all[] = {{"state", lua_state}, {"give", lua_give}, {"tick", lua_tick}, {"stop", lua_stop}, {"info", lua_info}};
    for (auto const& q : all) { l_pushcclosure(L, q.f, 0); l_setfield(L, -2, q.n); }
    return 1;
}
BOOL WINAPI DllMain(HINSTANCE, DWORD reason, LPVOID ending) { if (reason == DLL_PROCESS_DETACH && !ending) take_out(); return TRUE; }
