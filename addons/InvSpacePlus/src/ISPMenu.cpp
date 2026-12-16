// _ISPMenu.dll - for InvSpacePlus: the open menu's name and the item under the game's cursor (same code as TimersPlus's helper).
// The game keeps that spell's number at a fixed place in FFXiMain.dll (found with Libra's //libra menuprobe,
// Dec 2026): FFXiMain + 0x668C00, two bytes. After a game update it may move; menu.offset(n) changes it.
#include <windows.h>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>

struct lua_State;
using fn_createtable = void(__cdecl*)(lua_State*, int, int);
using fn_pushcclosure = void(__cdecl*)(lua_State*, int(__cdecl*)(lua_State*), int);
using fn_setfield = void(__cdecl*)(lua_State*, int, char const*);
using fn_gettop = int(__cdecl*)(lua_State*);
using fn_tonumber = double(__cdecl*)(lua_State*, int);
using fn_pushnumber = void(__cdecl*)(lua_State*, double);
using fn_pushstring = void(__cdecl*)(lua_State*, char const*);
using fn_tolstring = char const*(__cdecl*)(lua_State*, int, size_t*);
static fn_createtable l_createtable;
static fn_pushcclosure l_pushcclosure;
static fn_setfield l_setfield;
static fn_gettop l_gettop;
static fn_tonumber l_tonumber;
static fn_pushnumber l_pushnumber;
static fn_pushstring l_pushstring;
static fn_tolstring l_tolstring;
static std::uintptr_t g_offset = 0x668C00;

static bool readable(std::uintptr_t a, std::size_t n) {
    MEMORY_BASIC_INFORMATION mbi;
    if (VirtualQuery(reinterpret_cast<void*>(a), &mbi, sizeof(mbi)) != sizeof(mbi)) return false;
    if (mbi.State != MEM_COMMIT || (mbi.Protect & (PAGE_GUARD | PAGE_NOACCESS))) return false;
    return a + n <= reinterpret_cast<std::uintptr_t>(mbi.BaseAddress) + mbi.RegionSize;
}
// menu.spell() -> the spell id under the magic menu cursor (the last one it was on), or nothing
static int __cdecl lua_spell(lua_State* L) {
    std::uintptr_t const mod = reinterpret_cast<std::uintptr_t>(GetModuleHandleA("FFXiMain.dll"));
    if (!mod || !readable(mod + g_offset, 2)) return 0;
    l_pushnumber(L, *reinterpret_cast<unsigned short const*>(mod + g_offset));
    return 1;
}
// menu.ws() -> the weapon skill under the weapon skill menu cursor (the last one it was on): FFXiMain + 0x668268
static std::uintptr_t g_ws_offset = 0x668268;
static int __cdecl lua_ws(lua_State* L) {
    std::uintptr_t const mod = reinterpret_cast<std::uintptr_t>(GetModuleHandleA("FFXiMain.dll"));
    if (!mod || !readable(mod + g_ws_offset, 2)) return 0;
    l_pushnumber(L, *reinterpret_cast<unsigned short const*>(mod + g_ws_offset));
    return 1;
}
// menu.read(offset_in_FFXiMain, size) -> a number (for places found later with XiProbe)
static int __cdecl lua_read(lua_State* L) {
    std::uintptr_t const mod = reinterpret_cast<std::uintptr_t>(GetModuleHandleA("FFXiMain.dll"));
    std::uintptr_t const off = static_cast<std::uintptr_t>(l_tonumber(L, 1));
    int const size = l_gettop(L) >= 2 ? static_cast<int>(l_tonumber(L, 2)) : 2;
    if (!mod || !readable(mod + off, size)) return 0;
    double v = size == 1 ? *reinterpret_cast<unsigned char const*>(mod + off) : size == 2 ? *reinterpret_cast<unsigned short const*>(mod + off)
        : *reinterpret_cast<unsigned int const*>(mod + off);
    l_pushnumber(L, v);
    return 1;
}
// menu.name() -> the open menu's name as the game calls it ("magic", "ability", "inventor", "bluequip"...), "" when
// none is open, or nothing if the place wasn't found. FFXiMain keeps a pointer to the top menu (found by the code
// pattern 8B480C85C974??8B510885D274??3B05, the address after it); the menu's header has the name at +0x46.
static std::uintptr_t g_menu_var = 0; static bool g_menu_tried = false;
static void find_menu_var() {
    if (g_menu_tried) return;
    g_menu_tried = true;
    std::uintptr_t const mod = reinterpret_cast<std::uintptr_t>(GetModuleHandleA("FFXiMain.dll"));
    if (!mod || !readable(mod + 0x3C, 4)) return;
    auto const nt = mod + *reinterpret_cast<DWORD const*>(mod + 0x3C);
    if (!readable(nt, sizeof(IMAGE_NT_HEADERS32))) return;
    std::size_t const size = reinterpret_cast<IMAGE_NT_HEADERS32 const*>(nt)->OptionalHeader.SizeOfImage;
    static int const pat[] = {0x8B,0x48,0x0C,0x85,0xC9,0x74,-1,0x8B,0x51,0x08,0x85,0xD2,0x74,-1,0x3B,0x05};
    std::size_t const n = sizeof(pat) / sizeof(pat[0]);
    for (std::size_t pg = 0; pg + 0x1000 + 32 <= size; pg += 0x1000) {
        if (!readable(mod + pg, 0x1000 + 32)) continue;
        unsigned char const* b = reinterpret_cast<unsigned char const*>(mod + pg);
        for (std::size_t o = 0; o < 0x1000; ++o) {
            std::size_t k = 0;
            while (k < n && (pat[k] < 0 || b[o + k] == pat[k])) ++k;
            if (k == n) { g_menu_var = *reinterpret_cast<std::uintptr_t const*>(b + o + n); return; }
        }
    }
}
static int __cdecl lua_name(lua_State* L) {
    find_menu_var();
    if (!g_menu_var || !readable(g_menu_var, 4)) return 0;
    std::uintptr_t const obj = *reinterpret_cast<std::uintptr_t const*>(g_menu_var);
    std::uintptr_t const head = obj && readable(obj + 4, 4) ? *reinterpret_cast<std::uintptr_t const*>(obj + 4) : 0;
    if (!head || !readable(head + 0x46, 16)) { l_pushstring(L, ""); return 1; }
    char name[17]; std::memcpy(name, reinterpret_cast<void const*>(head + 0x46), 16); name[16] = 0;
    // "menu    magic   " -> "magic"
    char const* p = name; if (std::strncmp(p, "menu", 4) == 0) p += 4;
    while (*p == ' ') ++p;
    char out[17]; int k = 0;
    for (; *p && k < 16; ++p) out[k++] = (*p < 32 || *p > 126) ? '.' : *p;
    while (k > 0 && out[k - 1] == ' ') --k;
    out[k] = 0;
    l_pushstring(L, out);
    return 1;
}
// menu.chain(offset, add) -> the 2-byte value at [FFXiMain+offset]+add (the item cursor: [0x579398]+0x5A4)
static int __cdecl lua_chain(lua_State* L) {
    std::uintptr_t const mod = reinterpret_cast<std::uintptr_t>(GetModuleHandleA("FFXiMain.dll"));
    std::uintptr_t const off = static_cast<std::uintptr_t>(l_tonumber(L, 1));
    std::uintptr_t const add = static_cast<std::uintptr_t>(l_tonumber(L, 2));
    if (!mod || !readable(mod + off, 4)) return 0;
    std::uintptr_t const p = *reinterpret_cast<std::uintptr_t const*>(mod + off);
    if (!p || !readable(p + add, 2)) return 0;
    l_pushnumber(L, *reinterpret_cast<unsigned short const*>(p + add));
    return 1;
}

// order("6,16,43,...") -> while a bag's menu is open, the game keeps that bag's menu order (its slot numbers,
// one every 8 bytes) in the menu's memory. Given the bag's slots (any order), finds that list - in what the
// game's menu slots at FFXiMain+0x579300..0x579700 point to - and returns it as "slot,slot,...", or nothing.
// The place found is remembered, so later calls only check it again.
static std::uintptr_t g_ord_slot = 0, g_ord_off = 0;
static bool ord_check(unsigned char const* b, std::size_t avail, std::vector<int> const& need, std::size_t n, std::string* out) {
    if (n * 8 + 1 > avail) return false;
    int cnt[256] = {0};
    for (std::size_t i = 0; i < n; ++i) {
        unsigned const v = b[i * 8];
        if (v == 0 || v > 80 || !need[v] || ++cnt[v] > need[v]) return false;
    }
    unsigned const end = b[n * 8];
    if (end != 0 && end <= 80 && need[end]) return false;          // the list goes on: not this one
    if (out) {
        out->clear();
        char num[8];
        for (std::size_t i = 0; i < n; ++i) { std::snprintf(num, sizeof(num), i ? ",%u" : "%u", b[i * 8]); *out += num; }
    }
    return true;
}
// is it just the slots in plain order (1, 2, 3 ...)? Lots of things in memory look like that, and with a full
// bag they all pass the check, so a plain list is only used when no other is found
static bool ord_plain(std::string const& csv) {
    unsigned prev = 0;
    for (char const* p = csv.c_str(); *p;) {
        unsigned v = static_cast<unsigned>(std::strtoul(p, const_cast<char**>(&p), 10));
        if (v < prev) return false;
        prev = v;
        if (*p == ',') ++p;
    }
    return true;
}
static int __cdecl lua_order(lua_State* L) {
    std::uintptr_t const mod = reinterpret_cast<std::uintptr_t>(GetModuleHandleA("FFXiMain.dll"));
    size_t len = 0;
    char const* csv = l_gettop(L) >= 1 ? l_tolstring(L, 1, &len) : nullptr;
    if (!mod || !csv) return 0;
    std::vector<int> need(256, 0); std::size_t n = 0;
    for (char const* p = csv; *p;) {
        unsigned v = static_cast<unsigned>(std::strtoul(p, const_cast<char**>(&p), 10));
        if (v > 0 && v <= 80) { ++need[v]; ++n; }
        while (*p == ',' || *p == ' ') ++p;
        if (*p && (*p < '0' || *p > '9')) ++p;
    }
    if (n < 4) return 0;
    std::string out;
    std::vector<unsigned char> buf;
    auto read = [&](std::uintptr_t a, std::size_t bytes) -> bool {
        buf.resize(bytes);
        SIZE_T got = 0;
        return ReadProcessMemory(GetCurrentProcess(), reinterpret_cast<void const*>(a), buf.data(), bytes, &got) && got == bytes;
    };
    if (g_ord_slot && readable(mod + g_ord_slot, 4)) {            // the place found before
        std::uintptr_t const p = *reinterpret_cast<std::uintptr_t const*>(mod + g_ord_slot);
        if (p && read(p + g_ord_off, n * 8 + 1) && ord_check(buf.data(), buf.size(), need, n, &out) && !ord_plain(out)) {
            l_pushstring(L, out.c_str()); return 1;
        }
    }
    std::string plain_fallback;
    for (std::uintptr_t slot = 0x579300; slot < 0x579700; slot += 4) {
        if (!readable(mod + slot, 4)) continue;
        std::uintptr_t const p = *reinterpret_cast<std::uintptr_t const*>(mod + slot);
        if (p < 0x10000) continue;
        std::size_t const span = 0x4000 + 0x288 + n * 8 + 1;
        if (!read(p, span)) continue;
        std::vector<unsigned char> const block = buf;
        for (std::size_t off = 0; off < 0x4000; off += 2) {
            if (!ord_check(block.data() + off, span - off, need, n, &out)) continue;
            // the menu keeps two such lists, 0x288 apart: the first is the order items went into their slots,
            // the second is what the menu shows. Take the second when it's there (and isn't just plain order).
            std::string shown;
            if (ord_check(block.data() + off + 0x288, span - off - 0x288, need, n, &shown) && !ord_plain(shown)) {
                g_ord_slot = slot; g_ord_off = off + 0x288;
                l_pushstring(L, shown.c_str()); return 1;
            }
            if (ord_plain(out)) { if (plain_fallback.empty()) plain_fallback = out; continue; }
            g_ord_slot = slot; g_ord_off = off;
            l_pushstring(L, out.c_str()); return 1;
        }
    }
    if (!plain_fallback.empty()) { l_pushstring(L, plain_fallback.c_str()); return 1; }
    return 0;
}

// orders("6,16,...") -> every list of these slots (one every 8 bytes) in what the menu slots point to, as
// "a,b,c;d,e,f;..." (at most 12, no repeats). InvSpacePlus picks the one that agrees best with the sort rules.
static int __cdecl lua_orders(lua_State* L) {
    std::uintptr_t const mod = reinterpret_cast<std::uintptr_t>(GetModuleHandleA("FFXiMain.dll"));
    size_t len = 0;
    char const* csv = l_gettop(L) >= 1 ? l_tolstring(L, 1, &len) : nullptr;
    if (!mod || !csv) return 0;
    std::vector<int> need(256, 0); std::size_t n = 0;
    for (char const* p = csv; *p;) {
        unsigned v = static_cast<unsigned>(std::strtoul(p, const_cast<char**>(&p), 10));
        if (v > 0 && v <= 80) { ++need[v]; ++n; }
        while (*p == ',' || *p == ' ') ++p;
        if (*p && (*p < '0' || *p > '9')) ++p;
    }
    if (n < 4) return 0;
    std::vector<unsigned char> buf;
    std::vector<std::string> found;
    std::string out;
    for (std::uintptr_t slot = 0x579300; slot < 0x579700 && found.size() < 12; slot += 4) {
        if (!readable(mod + slot, 4)) continue;
        std::uintptr_t const p = *reinterpret_cast<std::uintptr_t const*>(mod + slot);
        if (p < 0x10000) continue;
        std::size_t const span = 0x4000 + n * 8 + 1;
        buf.resize(span);
        SIZE_T got = 0;
        if (!ReadProcessMemory(GetCurrentProcess(), reinterpret_cast<void const*>(p), buf.data(), span, &got) || got != span) continue;
        for (std::size_t off = 0; off < 0x4000 && found.size() < 12; off += 2) {
            if (!ord_check(buf.data() + off, span - off, need, n, &out) || ord_plain(out)) continue;
            bool dup = false;
            for (auto const& f : found) if (f == out) dup = true;
            if (!dup) found.push_back(out);
        }
    }
    if (found.empty()) return 0;
    std::string all;
    for (std::size_t i = 0; i < found.size(); ++i) { if (i) all += ";"; all += found[i]; }
    l_pushstring(L, all.c_str());
    return 1;
}
static int __cdecl lua_offset(lua_State* L) {
    if (l_gettop(L) >= 1) g_offset = static_cast<std::uintptr_t>(l_tonumber(L, 1));
    l_pushnumber(L, static_cast<double>(g_offset));
    return 1;
}
static bool bind() {
    static char const* const hosts[] = {"LuaCore.dll", "lua51.dll", "lua5.1.dll"};
    for (char const* h : hosts) {
        HMODULE m = GetModuleHandleA(h);
        if (!m) continue;
        l_createtable = reinterpret_cast<fn_createtable>(reinterpret_cast<void*>(GetProcAddress(m, "lua_createtable")));
        l_pushcclosure = reinterpret_cast<fn_pushcclosure>(reinterpret_cast<void*>(GetProcAddress(m, "lua_pushcclosure")));
        l_setfield = reinterpret_cast<fn_setfield>(reinterpret_cast<void*>(GetProcAddress(m, "lua_setfield")));
        l_gettop = reinterpret_cast<fn_gettop>(reinterpret_cast<void*>(GetProcAddress(m, "lua_gettop")));
        l_tonumber = reinterpret_cast<fn_tonumber>(reinterpret_cast<void*>(GetProcAddress(m, "lua_tonumber")));
        l_pushnumber = reinterpret_cast<fn_pushnumber>(reinterpret_cast<void*>(GetProcAddress(m, "lua_pushnumber")));
        l_pushstring = reinterpret_cast<fn_pushstring>(reinterpret_cast<void*>(GetProcAddress(m, "lua_pushstring")));
        l_tolstring = reinterpret_cast<fn_tolstring>(reinterpret_cast<void*>(GetProcAddress(m, "lua_tolstring")));
        if (l_createtable && l_pushcclosure && l_setfield && l_gettop && l_tonumber && l_pushnumber && l_pushstring && l_tolstring) return true;
    }
    return false;
}
extern "C" __declspec(dllexport) int __cdecl luaopen__TimersMenu(lua_State* L) {
    if (!bind()) return 0;
    l_createtable(L, 0, 8);
    l_pushcclosure(L, lua_spell, 0);  l_setfield(L, -2, "spell");
    l_pushcclosure(L, lua_ws, 0);     l_setfield(L, -2, "ws");
    l_pushcclosure(L, lua_read, 0);   l_setfield(L, -2, "read");
    l_pushcclosure(L, lua_name, 0);   l_setfield(L, -2, "name");
    l_pushcclosure(L, lua_chain, 0);  l_setfield(L, -2, "chain");
    l_pushcclosure(L, lua_order, 0);  l_setfield(L, -2, "order");
    l_pushcclosure(L, lua_orders, 0); l_setfield(L, -2, "orders");
    l_pushcclosure(L, lua_offset, 0); l_setfield(L, -2, "offset");
    return 1;
}
// the game keeps a loaded DLL locked: newer builds get new names
extern "C" __declspec(dllexport) int __cdecl luaopen__TimersMenu2(lua_State* L) { return luaopen__TimersMenu(L); }
extern "C" __declspec(dllexport) int __cdecl luaopen__TimersMenu3(lua_State* L) { return luaopen__TimersMenu(L); }
extern "C" __declspec(dllexport) int __cdecl luaopen__ISPMenu(lua_State* L) { return luaopen__TimersMenu(L); }
extern "C" __declspec(dllexport) int __cdecl luaopen__ISPMenu2(lua_State* L) { return luaopen__TimersMenu(L); }
extern "C" __declspec(dllexport) int __cdecl luaopen__ISPMenu3(lua_State* L) { return luaopen__TimersMenu(L); }
extern "C" __declspec(dllexport) int __cdecl luaopen__ISPMenu4(lua_State* L) { return luaopen__TimersMenu(L); }
extern "C" __declspec(dllexport) int __cdecl luaopen__ISPMenu5(lua_State* L) { return luaopen__TimersMenu(L); }
