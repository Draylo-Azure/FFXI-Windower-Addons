// _LibraMe.dll - reads a stretch of what the game keeps about one character (its flags), for Libra's GM icon on you. (c) 2026 Draylo, BSD 3-Clause.
// It only reads: nothing of the game's is changed, and nothing is hooked. The memory checks and the entity list are LibraPlate.cpp's
// (from TargetRing, Copyright (c) 2026, Broguypal, BSD 3-Clause).
//   me.words(index, id) -> 64 numbers of 32 bits from 0x100 on, as 8 letters each, one after the other; nothing when it isn't that character
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <cstdint>
#include <cstddef>
#include <cstring>
namespace {

struct lua_State;
using lua_CFunction = int(__cdecl*)(lua_State*);

using fn_createtable = void(__cdecl*)(lua_State*, int, int);
using fn_pushcclosure = void(__cdecl*)(lua_State*, lua_CFunction, int);
using fn_setfield = void(__cdecl*)(lua_State*, int, char const*);
using fn_pushvalue = void(__cdecl*)(lua_State*, int);
using fn_pushstring = void(__cdecl*)(lua_State*, char const*);
using fn_gettop = int(__cdecl*)(lua_State*);
using fn_tonumber = double(__cdecl*)(lua_State*, int);
using fn_pushnumber = void(__cdecl*)(lua_State*, double);
using fn_tolstring = char const*(__cdecl*)(lua_State*, int, std::size_t*);
using fn_pushnil = void(__cdecl*)(lua_State*);

constexpr int kGlobalsIndex = -10002;

struct LuaApi {
    fn_createtable createtable = nullptr;
    fn_pushcclosure pushcclosure = nullptr;
    fn_setfield setfield = nullptr;
    fn_pushvalue pushvalue = nullptr;
    fn_pushstring pushstring = nullptr;
    fn_gettop gettop = nullptr;
    fn_tonumber tonumber = nullptr;
    fn_pushnumber pushnumber = nullptr;
    fn_pushnil pushnil = nullptr;
    fn_tolstring tolstring = nullptr;

    bool ready() const {
        return createtable && pushcclosure && setfield && pushvalue
            && pushstring && gettop && tonumber && pushnumber && pushnil && tolstring;
    }
};

LuaApi g_lua {};

constexpr DWORD kMaxIndex = 0x900;
constexpr std::uintptr_t kEntityId = 0x078, kFrom = 0x100;
constexpr int kWords = 64;

bool page_readable(DWORD protect) {
    if (protect & (PAGE_GUARD | PAGE_NOACCESS)) {
        return false;
    }

    switch (protect & 0xFF) {
    case PAGE_READONLY:
    case PAGE_READWRITE:
    case PAGE_WRITECOPY:
    case PAGE_EXECUTE_READ:
    case PAGE_EXECUTE_READWRITE:
    case PAGE_EXECUTE_WRITECOPY:
        return true;
    default:
        return false;
    }
}

bool span_readable(std::uintptr_t address, std::size_t size) {
    if (address == 0 || size == 0) {
        return false;
    }

    MEMORY_BASIC_INFORMATION region {};
    if (!VirtualQuery(reinterpret_cast<void const*>(address), &region, sizeof(region))) {
        return false;
    }

    if (region.State != MEM_COMMIT || !page_readable(region.Protect)) {
        return false;
    }

    std::uintptr_t const low = reinterpret_cast<std::uintptr_t>(region.BaseAddress);
    return address >= low && address + size <= low + region.RegionSize;
}

bool module_range(char const* name, std::uintptr_t& base, std::size_t& size) {
    base = 0;
    size = 0;

    HMODULE module = GetModuleHandleA(name);
    if (!module) {
        return false;
    }

    base = reinterpret_cast<std::uintptr_t>(module);
    if (!span_readable(base, sizeof(IMAGE_DOS_HEADER))) {
        return false;
    }

    auto const* dos = reinterpret_cast<IMAGE_DOS_HEADER const*>(base);
    if (dos->e_magic != IMAGE_DOS_SIGNATURE) {
        return false;
    }

    std::uintptr_t const nt_address = base + static_cast<std::uintptr_t>(dos->e_lfanew);
    if (!span_readable(nt_address, sizeof(IMAGE_NT_HEADERS32))) {
        return false;
    }

    auto const* nt = reinterpret_cast<IMAGE_NT_HEADERS32 const*>(nt_address);
    if (nt->Signature != IMAGE_NT_SIGNATURE) {
        return false;
    }

    size = nt->OptionalHeader.SizeOfImage;
    return size != 0;
}

std::uintptr_t scan_module(char const* name, unsigned char const* pattern,
    char const* mask, std::size_t length) {
    std::uintptr_t base = 0;
    std::size_t image = 0;
    if (!module_range(name, base, image)) {
        return 0;
    }

    auto const* dos = reinterpret_cast<IMAGE_DOS_HEADER const*>(base);
    auto const* nt = reinterpret_cast<IMAGE_NT_HEADERS32 const*>(
        base + static_cast<std::uintptr_t>(dos->e_lfanew));

    auto const* section = IMAGE_FIRST_SECTION(nt);
    for (unsigned i = 0; i < nt->FileHeader.NumberOfSections; ++i, ++section) {
        if ((section->Characteristics & IMAGE_SCN_MEM_EXECUTE) == 0) {
            continue;
        }

        std::uintptr_t const start = base + section->VirtualAddress;
        std::size_t const span = section->Misc.VirtualSize;
        if (span <= length || !span_readable(start, span)) {
            continue;
        }

        auto const* bytes = reinterpret_cast<unsigned char const*>(start);
        for (std::size_t offset = 0; offset + length <= span; ++offset) {
            bool hit = true;
            for (std::size_t j = 0; j < length; ++j) {
                if (mask[j] != '?' && bytes[offset + j] != pattern[j]) {
                    hit = false;
                    break;
                }
            }

            if (hit) {
                return start + offset;
            }
        }
    }

    return 0;
}

std::uintptr_t g_entity_array = 0;
bool g_entity_array_resolved = false;

// mov edx,[esi+0xC] / mov eax,[edx+ebp] / mov eax,[eax*4+imm32] -- the trailing
// imm32 is the array base itself, not a pointer to it.
std::uintptr_t entity_array() {
    if (g_entity_array_resolved) {
        return g_entity_array;
    }

    g_entity_array_resolved = true;

    static unsigned char const pattern[] = {
        0x8B, 0x56, 0x0C, 0x8B, 0x04, 0x2A, 0x8B, 0x04, 0x85,
    };
    static char const mask[] = "xxxxxxxxx";

    std::uintptr_t const match = scan_module("FFXiMain.dll", pattern, mask, sizeof(pattern));
    if (match == 0) {
        return 0;
    }

    std::uint32_t base = 0;
    if (!span_readable(match + sizeof(pattern), sizeof(base))) {
        return 0;
    }

    std::memcpy(&base, reinterpret_cast<void const*>(match + sizeof(pattern)), sizeof(base));
    if (!span_readable(base, sizeof(std::uintptr_t) * kMaxIndex)) {
        return 0;
    }

    g_entity_array = base;
    return g_entity_array;
}

int __cdecl lua_words(lua_State* L) {
    if (g_lua.gettop(L) < 2) return 0;
    double const index = g_lua.tonumber(L, 1), id = g_lua.tonumber(L, 2);
    std::uintptr_t const list = entity_array();
    if (list == 0 || !(index >= 1 && index < kMaxIndex) || !(id >= 1 && id <= 4294967295.0)) return 0;
    std::uintptr_t const slot = list + static_cast<DWORD>(index) * sizeof(std::uintptr_t);
    std::uintptr_t entity = 0;
    if (!span_readable(slot, 4)) return 0;
    std::memcpy(&entity, reinterpret_cast<void const*>(slot), 4);
    if (!span_readable(entity + kEntityId, 4) || !span_readable(entity + kFrom, kWords * 4)) return 0;
    DWORD is = 0;
    std::memcpy(&is, reinterpret_cast<void const*>(entity + kEntityId), 4);
    if (static_cast<double>(is) != id) return 0;
    std::uint32_t w[kWords];
    std::memcpy(w, reinterpret_cast<void const*>(entity + kFrom), sizeof(w));
    char out[kWords * 8 + 1];
    static char const hex[] = "0123456789ABCDEF";
    for (int i = 0; i < kWords; ++i) for (int k = 0; k < 8; ++k) out[i * 8 + k] = hex[w[i] >> (28 - 4 * k) & 15];
    out[kWords * 8] = 0;
    g_lua.pushstring(L, out);
    return 1;
}

bool bind_lua() {
    if (g_lua.ready()) {
        return true;
    }
    static char const* const hosts[] = {"LuaCore.dll", "lua51.dll", "lua5.1.dll"};
    for (char const* host : hosts) {
        HMODULE module = GetModuleHandleA(host);
        if (!module) {
            continue;
        }
#define BIND(field, type, name) g_lua.field = reinterpret_cast<type>(reinterpret_cast<void*>(GetProcAddress(module, name)))
        BIND(createtable, fn_createtable, "lua_createtable");
        BIND(pushcclosure, fn_pushcclosure, "lua_pushcclosure");
        BIND(setfield, fn_setfield, "lua_setfield");
        BIND(pushvalue, fn_pushvalue, "lua_pushvalue");
        BIND(pushstring, fn_pushstring, "lua_pushstring");
        BIND(gettop, fn_gettop, "lua_gettop");
        BIND(tonumber, fn_tonumber, "lua_tonumber");
        BIND(pushnumber, fn_pushnumber, "lua_pushnumber");
        BIND(pushnil, fn_pushnil, "lua_pushnil");
        BIND(tolstring, fn_tolstring, "lua_tolstring");
#undef BIND
        if (g_lua.ready()) {
            return true;
        }
    }
    return false;
}

}
extern "C" __declspec(dllexport) int __cdecl luaopen__LibraMe(lua_State* L) {
    if (!bind_lua()) return 0;
    g_lua.createtable(L, 0, 1);
    g_lua.pushcclosure(L, lua_words, 0); g_lua.setfield(L, -2, "words");
    return 1;
}
