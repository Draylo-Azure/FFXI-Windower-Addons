// _MiniMove1.dll - for MiniMap (Windower 4): how the zone's doors, lifts and ships stand right now. It only ever reads, and every
// read goes through ReadProcessMemory, which answers "no" where a plain read would crash the game. It changes nothing, hooks nothing,
// sends nothing and has no thread. When the game's code isn't what's expected (after an update), it says so and reads nothing.
// What to look for in the game comes from Remapster's addon (Copyright 2020-2027 Akaden and the Remapster project, Apache License 2.0).
#include "luaapi.hpp"
#include <cmath>
#include <cstdint>
#include <cstdlib>
#include <cstring>
#include <vector>
using nui::lua;
namespace {
typedef uint32_t u32;
const int PLACES = 0x900;
struct Found { bool tried, ok; u32 table, lift, ship; const char* why; } F = {};
bool get(u32 at, void* to, size_t n) { SIZE_T r = 0; return at > 0x10000 && ReadProcessMemory(GetCurrentProcess(), (void*)(uintptr_t)at, to, n, &r) && r == n; }

// the one place where these bytes stand in the code, or -1 (none, or more than one). ?? = any
long only(std::vector<uint8_t> const& c, const char* sig) {
    std::vector<int> p;
    for (const char* s = sig; *s;) { if (*s == ' ') { ++s; continue; } p.push_back(*s == '?' ? -1 : (int)strtol(s, nullptr, 16)); s += 2; }
    long at = -1; const size_t m = p.size();
    for (size_t i = 0; i + m <= c.size(); ++i) {
        size_t k = 0;
        while (k < m && (p[k] < 0 || p[k] == c[i + k])) ++k;
        if (k == m) { if (at >= 0) return -1; at = (long)i; }
    }
    return at;
}
u32 num(std::vector<uint8_t> const& c, long at) { u32 v = 0; if (at >= 0 && (size_t)at + 4 <= c.size()) memcpy(&v, &c[at], 4); return v; }
void find() {
    F.tried = true; F.why = "the game isn't there";
    HMODULE m = GetModuleHandleA("FFXiMain.dll");
    if (!m) return;
    const u32 base = (u32)(uintptr_t)m;
    IMAGE_DOS_HEADER d; IMAGE_NT_HEADERS32 nt;
    F.why = "the game's file can't be read";
    if (!get(base, &d, sizeof d) || d.e_magic != IMAGE_DOS_SIGNATURE || !get(base + d.e_lfanew, &nt, sizeof nt) || nt.Signature != IMAGE_NT_SIGNATURE) return;
    const u32 end = base + nt.OptionalHeader.SizeOfImage;
    // the first part of it, .text (the file has it packed, with no size in the header that could be used)
    IMAGE_SECTION_HEADER sec;
    if (!get(base + d.e_lfanew + 24 + nt.FileHeader.SizeOfOptionalHeader, &sec, sizeof sec) || memcmp(sec.Name, ".text", 6)) return;
    if (sec.Misc.VirtualSize > 0x2000000 || sec.VirtualAddress + sec.Misc.VirtualSize > nt.OptionalHeader.SizeOfImage) return;
    std::vector<uint8_t> c(sec.Misc.VirtualSize);
    const u32 code = base + sec.VirtualAddress;
    for (size_t i = 0; i < c.size(); i += 4096) { size_t n = c.size() - i < 4096 ? c.size() - i : 4096; if (!get(code + (u32)i, &c[i], n)) memset(&c[i], 0, n); }
    F.why = "this version of the game keeps them somewhere else";
    const long who = only(c, "0F BF 0D ?? ?? ?? ?? 3B C1 0F 84 ?? ?? ?? ?? 8B 2C 85 ?? ?? ?? ?? 85 ED 89 6C 24 2C 0F 84 ?? ?? ?? ?? 6A 00 8B CD E8 ?? ?? ?? ?? 84 C0 0F 84 ?? ?? ?? ?? 8B 85 A0 00 00 00 85 C0 74 1F 8A 88 B2 00 00 00 84 C9");
    if (who < 0) return;
    const u32 t = num(c, who + 18);
    if (t < base || t + PLACES * 4 > end) return;
    F.table = t;
    const long l = only(c, "33 C0 68 00 00 80 3F 8B CE C7 06 ?? ?? ?? ?? 89 86 C4 05 00 00 88 86 CC 05 00 00 89 86 C8 05 00 00 89 86 F0 05 00 00");
    if (l >= 0 && only(c, "8B 44 24 04 D9 84 81 D0 05 00 00 C2 04 00 90 90 D9 81 EC 05 00 00 C3") >= 0) F.lift = num(c, l + 11);
    const long s = only(c, "8B F1 E8 ?? ?? ?? ?? 8D 8E 7C 07 00 00 E8 ?? ?? ?? ?? 8B 44 24 08 8B CE 50 C7 06 ?? ?? ?? ?? C7 86 C4 05 00 00 00 00 00 00");
    if (s >= 0 && only(c, "8D 81 34 07 00 00 C3 90 90 90 90 90 90 90 90 90 8D 81 44 07 00 00 C3") >= 0) F.ship = num(c, s + 27);
    F.ok = true; F.why = "";
}
bool fine(float v) { return std::isfinite(v) && std::fabs(v) < 10000.f; }
std::vector<int> list;                     // where in the game's table they are
struct Thing { u32 status, flags[2], actor; uint8_t made; char door[5]; float at[3]; };
bool thing(int i, Thing& t) {
    u32 p; uint8_t b[0x174];
    if (!get(F.table + 4 * i, &p, 4) || !p || !get(p, b, sizeof b)) return false;
    memcpy(t.at, b + 4, 12); memcpy(&t.actor, b + 0xA0, 4); t.made = b[0xEE]; memcpy(t.door, b + 0xF8, 4); t.door[4] = 0;
    for (char* q = t.door; *q; ++q) if (*q < 32 || *q > 126) *q = '?';
    memcpy(t.flags, b + 0x120, 8); memcpy(&t.status, b + 0x170, 4);
    return true;
}
void n(lua_State* L, const char* k, double v) { lua().pushnumber(L, v); lua().setfield(L, -2, k); }
// look(all): a list of {i, made = 3 door, 4 lift, 5 ship, door, status, x, y, z ...}, or nil and why. all: go through the whole table again
int look(lua_State* L) {
    if (!F.tried) find();
    if (!F.ok) { lua().pushnil(L); lua().pushstring(L, F.why); return 2; }
    Thing t;
    if (lua().toboolean(L, 1)) {
        list.clear();
        u32 all[PLACES];
        if (get(F.table, all, sizeof all)) for (int i = 0; i < PLACES && list.size() < 300; ++i) { uint8_t m; if (all[i] && get(all[i] + 0xEE, &m, 1) && m >= 3 && m <= 5) list.push_back(i); }
    }
    lua().createtable(L, 0, 0);
    int k = 0;
    for (int i : list) {
        if (!thing(i, t) || t.made < 3 || t.made > 5) continue;
        if (!t.actor || !(t.flags[0] & 0x200) || (t.flags[1] & 0x1000)) continue;      // (the game doesn't know it now: too far away)
        float v[5] = {t.at[0], t.at[2], -t.at[1], 0, 0}; u32 cls = 0;
        if (t.made != 3 && !get(t.actor, &cls, 4)) continue;
        if (t.made == 4) { float h, e[2]; if (!F.lift || cls != F.lift || !get(t.actor + 0x5EC, &h, 4) || !get(t.actor + 0x5D0, e, 8)) continue; v[2] = -h; v[3] = -e[0]; v[4] = -e[1]; }
        if (t.made == 5) { float s[3], a; if (!F.ship || cls != F.ship || (t.flags[0] & 0x4000) || !get(t.actor + 0x734, s, 12) || !get(t.actor + 0x748, &a, 4)) continue; v[0] = s[0]; v[1] = s[2]; v[2] = -s[1]; v[3] = a; }
        if (!fine(v[0]) || !fine(v[1]) || !fine(v[2]) || !fine(v[3]) || !fine(v[4])) continue;
        lua().createtable(L, 0, 9);
        n(L, "i", i); n(L, "made", t.made); n(L, "status", t.status); n(L, "x", v[0]); n(L, "y", v[1]); n(L, "h", v[2]);
        if (t.made == 4) { n(L, "a", v[3]); n(L, "b", v[4]); }
        if (t.made == 5) n(L, "turn", v[3]);
        lua().pushstring(L, t.door); lua().setfield(L, -2, "door");
        lua().rawseti(L, -2, ++k);
    }
    return 1;
}
int has(lua_State* L) {                    // what this version of the game lets it see
    if (!F.tried) find();
    lua().pushboolean(L, F.ok); lua().pushboolean(L, F.ok && F.lift); lua().pushboolean(L, F.ok && F.ship); lua().pushstring(L, F.ok ? "" : F.why);
    return 4;
}
}
extern "C" __declspec(dllexport) int __cdecl luaopen__MiniMove1(lua_State* L) {
    if (!nui::bind_lua()) return 0;
    lua().createtable(L, 0, 2);
    lua().pushcclosure(L, look, 0); lua().setfield(L, -2, "look");
    lua().pushcclosure(L, has, 0); lua().setfield(L, -2, "has");
    return 1;
}
