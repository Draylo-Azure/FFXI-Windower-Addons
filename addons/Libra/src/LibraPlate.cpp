// LibraPlate.cpp - draws your target's name and HP bar inside FFXI's 3D scene, over the monster itself. For Libra, a test.
// Copyright (c) 2026, Draylo. BSD 3-Clause.
// The device lookup, the projection and the entity position reading are LibraEyes.cpp's, from TargetRing and SceneHook
// (Copyright (c) 2026, Broguypal, BSD 3-Clause, see SceneHook/SceneHook.md). Nothing of the game's is changed here: it only draws, after the scene and before the menus,
// and leaves every device setting as it found it. If one of them can't be read, it draws nothing and says so.
#include <windows.h>
#include <d3d8.h>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <initializer_list>
#include "SceneHook/SceneHook.h"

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

struct Position {
    float east = 0.0f;
    float north = 0.0f;
    float height = 0.0f;
};

constexpr DWORD kMaxIndex = 0x900;
constexpr std::uintptr_t kDisplayHeading = 0x048;
constexpr std::uintptr_t kEntityId = 0x078;
constexpr std::uintptr_t kEntityDisplayPtr = 0x0A0;
constexpr std::uintptr_t kDisplayNameplateBase = 0x678;

SceneBus* g_bus = nullptr;
int g_bus_slot = -1;
std::uintptr_t g_device = 0;
constexpr std::size_t kRendererScanWindow = 0x8000;
constexpr std::size_t kDeviceVtableEntries = 90;
constexpr unsigned long kDeviceRetryFrames = 30;
constexpr unsigned long kMaxDeviceAttempts = 240;
unsigned long g_device_frames = 0;
unsigned long g_device_attempts = 0;
char g_status[192] = "idle";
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

bool page_executable(DWORD protect) {
    if (protect & (PAGE_GUARD | PAGE_NOACCESS)) {
        return false;
    }

    switch (protect & 0xFF) {
    case PAGE_EXECUTE:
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

void* vtable_slot(std::uintptr_t object, int index) {
    if (!span_readable(object, sizeof(std::uintptr_t))) {
        return nullptr;
    }

    std::uintptr_t vtable = 0;
    std::memcpy(&vtable, reinterpret_cast<void const*>(object), sizeof(vtable));

    std::uintptr_t const entry = vtable + static_cast<std::uintptr_t>(index) * sizeof(std::uintptr_t);
    if (!span_readable(entry, sizeof(std::uintptr_t))) {
        return nullptr;
    }

    std::uintptr_t address = 0;
    std::memcpy(&address, reinterpret_cast<void const*>(entry), sizeof(address));
    return reinterpret_cast<void*>(address);
}

using fn_get_device = long(__stdcall*)(void*, void**);
using fn_release = unsigned long(__stdcall*)(void*);
void* d3d_device_ = nullptr;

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

bool plausible_device_vtable(std::uintptr_t vtable) {
    if (!span_readable(vtable, sizeof(std::uintptr_t) * kDeviceVtableEntries)) {
        return false;
    }

    static int const probes[] = { 2, 35, 41, 72 };
    for (int slot : probes) {
        std::uintptr_t entry = 0;
        std::memcpy(&entry,
            reinterpret_cast<void const*>(vtable + static_cast<std::uintptr_t>(slot) * sizeof(std::uintptr_t)),
            sizeof(entry));
        if (entry == 0) {
            return false;
        }

        MEMORY_BASIC_INFORMATION region {};
        if (!VirtualQuery(reinterpret_cast<void const*>(entry), &region, sizeof(region))
            || region.State != MEM_COMMIT
            || !page_executable(region.Protect)) {
            return false;
        }
    }

    return true;
}

// Is this a real object, safe to call? The scan below meets plain numbers that happen to point somewhere inside d3d8.dll; calling one of those
// crashed the game (Dec 31 2026, right after a reload). A real one sits on a 4-byte boundary, and its first slots all lead to code.
bool callable_object(std::uintptr_t object, int slots) {
    if (object == 0 || (object & 3) != 0 || !span_readable(object, sizeof(std::uintptr_t))) {
        return false;
    }

    std::uintptr_t vtable = 0;
    std::memcpy(&vtable, reinterpret_cast<void const*>(object), sizeof(vtable));
    if (vtable == 0 || (vtable & 3) != 0
        || !span_readable(vtable, sizeof(std::uintptr_t) * static_cast<std::size_t>(slots))) {
        return false;
    }

    for (int slot = 0; slot < slots; ++slot) {
        std::uintptr_t entry = 0;
        std::memcpy(&entry,
            reinterpret_cast<void const*>(vtable + static_cast<std::uintptr_t>(slot) * sizeof(std::uintptr_t)),
            sizeof(entry));

        MEMORY_BASIC_INFORMATION region {};
        if (entry == 0
            || !VirtualQuery(reinterpret_cast<void const*>(entry), &region, sizeof(region))
            || region.State != MEM_COMMIT
            || !page_executable(region.Protect)) {
            return false;
        }
    }

    return true;
}

void acquire_device(std::uintptr_t renderer) {
    if (d3d_device_ || renderer == 0 || g_device_attempts >= kMaxDeviceAttempts) {
        return;
    }

    ++g_device_frames;
    if (g_device_attempts != 0 && (g_device_frames % kDeviceRetryFrames) != 0) {
        return;
    }

    ++g_device_attempts;

    std::uintptr_t d3d_base = 0;
    std::size_t d3d_size = 0;
    if (!module_range("d3d8.dll", d3d_base, d3d_size)) {
        std::snprintf(g_status, sizeof(g_status), "d3d8.dll not found");
        return;
    }

    // An unreadable slot is skipped rather than ending the scan; the renderer
    // has gaps and the device resource can sit past them.
    for (std::size_t offset = 0; offset + 4 <= kRendererScanWindow; offset += 4) {
        std::uintptr_t const slot = renderer + offset;
        if (!span_readable(slot, sizeof(std::uintptr_t))) {
            continue;
        }

        std::uintptr_t resource = 0;
        std::memcpy(&resource, reinterpret_cast<void const*>(slot), sizeof(resource));
        if (resource == 0 || !span_readable(resource, sizeof(std::uintptr_t))) {
            continue;
        }

        std::uintptr_t vtable = 0;
        std::memcpy(&vtable, reinterpret_cast<void const*>(resource), sizeof(vtable));
        if (vtable < d3d_base || vtable >= d3d_base + d3d_size) {
            continue;
        }

        if (!callable_object(resource, 4)) {
            continue;
        }

        auto get_device = reinterpret_cast<fn_get_device>(vtable_slot(resource, 3));
        if (!get_device) {
            continue;
        }

        void* device = nullptr;
        if (get_device(reinterpret_cast<void*>(resource), &device) < 0 || !device) {
            continue;
        }

        std::uintptr_t const address = reinterpret_cast<std::uintptr_t>(device);
        if (!callable_object(address, 4)) {
            continue;
        }

        auto release = reinterpret_cast<fn_release>(vtable_slot(address, 2));

        if (!span_readable(address, sizeof(std::uintptr_t))) {
            if (release) {
                release(device);
            }
            continue;
        }

        std::uintptr_t device_vtable = 0;
        std::memcpy(&device_vtable, device, sizeof(device_vtable));

        bool const same_module = device_vtable >= d3d_base
            && device_vtable < d3d_base + d3d_size;
        if (!same_module && !plausible_device_vtable(device_vtable)) {
            if (release) {
                release(device);
            }
            continue;
        }

        g_device = address;
        d3d_device_ = device;

        if (release) {
            release(device);
        }

        std::snprintf(g_status, sizeof(g_status),
            same_module ? "running" : "running (wrapped device)");
        return;
    }

    std::snprintf(g_status, sizeof(g_status), "device not found in renderer (try %lu)",
        g_device_attempts);
}

// ---------------------------------------------------------------- what to draw (set by Libra, on the same thread the game draws on)
struct Rgb { float r = 1, g = 1, b = 1; };
struct Plate {
    DWORD index = 0;         // 0: nothing
    DWORD id = 0;
    float up = 0;            // yalms from its feet to where its name goes
    char name[64] {};
    char font[32] {};
    float em = 15;           // letter size at 12 yalms, on a 1080-line screen
    float bar_w = 84, bar_h = 7;
    Rgb text, fill, edge;
    float hp = 1, lag = 1;
    float behind = 0.35f;    // how much of it shows through walls and people in front (0: none, 1: all)
    bool stands = false;     // its letters stand on the point (people, whose bars Libra hangs under it), instead of hanging from it (monsters)
};
Plate g_plate;               // your target: the big one, with the background
constexpr int kOthers = 64;
Plate g_others[kOthers];     // everyone else with a name of Libra's
int g_other_n = 0;
// the living background: up to four layers, one over the other: a place or a moving picture, worked-out light, a magic circle, small things flying about
struct Recipe {
    int fx = 0, parts = 0, ring = 0, mode = 0, frames = 0;               // mode 1: one picture of a place, 2: a moving picture (<file>/00.png on), 3: one that's cut off at its left
    char file[200] {};
    bool same(Recipe const& o) const { return fx == o.fx && parts == o.parts && ring == o.ring && mode == o.mode && frames == o.frames && std::strcmp(file, o.file) == 0; }
    bool any() const { return fx || parts || ring || mode; }
};
struct Back { Recipe is; float power = 1, size = 1; } g_back;       // which, how strong, how big

// Libra's own target arrow: a sheet of pictures that loop (their shine in the lower half, added on top). 0: over your target, 1: over the one you're picking
struct Arrow { char file[200] {}; int cols = 1, rows = 1, frames = 1; float fps = 0, size = 46, bob = 1; bool shine = false; float dx = 0, dy = 0, seen = 1; } g_arrow;
struct Pointer { Plate at; float rise = 0; bool locked = false; float up_now = 0, born = 0, turn = 0, pull = 0; DWORD was = 0, there = 0; float l = 0, t = 0, r = 0, b = 0, k = 0, vw = 0, vh = 0; DWORD at_frame = 0; } g_pointer[2];
double g_arrow_t = 0;

struct Shown { float ax = 0, ay = 0, bx = 0, by = 0, bw = 0, bh = 0, s = 0, x = 0, top = 0, bottom = 0, w = 0, depth = 0, vw = 0, vh = 0; DWORD frame = 0, id = 0; double when = -10; Position at {}; double at_when = -10; DWORD at_id = 0; } g_shown;
Shown g_shown_others[kOthers];
DWORD g_frame = 0;           // times the scene came by
DWORD g_drawn = 0;           // times it was drawn
bool g_bad = false;          // something isn't as expected: nothing is drawn until it's started again

double seconds();
// (10) A frame can come by in which the camera or somebody's place can't be read, or the camera isn't the scene's. The names were then gone for that
// frame, and their icons for the one after it. What was good a moment ago is used instead, for up to this long
constexpr double kMoment = 0.15;
struct Camera { D3DMATRIX view {}, proj {}; D3DVIEWPORT8 vp {}; double when = -10; } g_camera;
DWORD g_missed[5] {};        // frames helped out or lost: 0 the device wasn't ready, 1 the camera was off (the last good one was used), 2 the same but none was good,
                             // 3 somebody's place couldn't be read (the last one was used), 4 nobody to draw though somebody just was

// somebody whose name goes elsewhere than the game has it: a door's, over the door itself
struct Fixed { DWORD id = 0; float east = 0, height = 0, north = 0; };
constexpr int kFixed = 32;
Fixed g_fixed[kFixed];
int g_fixed_n = 0;

bool target_point(Plate const& g_plate, Position& out) {       // (this one's, not the target's)
    std::uintptr_t const base = entity_array();
    if (base == 0 || g_plate.index == 0 || g_plate.index >= kMaxIndex) return false;
    std::uintptr_t entity = 0, display = 0;
    std::uintptr_t const slot = base + g_plate.index * sizeof(std::uintptr_t);
    if (!span_readable(slot, 4)) return false;
    std::memcpy(&entity, reinterpret_cast<void const*>(slot), 4);
    DWORD id = 0;
    if (!span_readable(entity + kEntityId, 4)) return false;
    std::memcpy(&id, reinterpret_cast<void const*>(entity + kEntityId), 4);
    if (id != g_plate.id) return false;                       // someone else has that place now
    for (int i = 0; i < g_fixed_n; ++i) if (g_fixed[i].id == id) { out.east = g_fixed[i].east; out.height = g_fixed[i].height; out.north = g_fixed[i].north; return true; }
    if (!span_readable(entity + kEntityDisplayPtr, 4)) return false;
    std::memcpy(&display, reinterpret_cast<void const*>(entity + kEntityDisplayPtr), 4);
    float c[3] {};
    if (!span_readable(display + kDisplayNameplateBase, sizeof(c))) return false;
    std::memcpy(c, reinterpret_cast<void const*>(display + kDisplayNameplateBase), sizeof(c));
    for (float v : c) if (!std::isfinite(v) || std::fabs(v) > 10000.0f) return false;
    out.east = c[0]; out.height = c[1] - g_plate.up; out.north = c[2];      // (the game's up is negative)
    return true;
}

// ---------------------------------------------------------------- the letters, white with a dark edge, made once per size
struct Letters { IDirect3DTexture8* tex = nullptr; int em = 0, len = 0, w = 0, h = 0, tw = 0, th = 0, pad = 0, cap = 0, base = 0; DWORD used = 0; };
bool letters_make(IDirect3DDevice8* dev, Letters& l, int em, char const* text, char const* face, bool bold, float rad) {
    HDC dc = CreateCompatibleDC(nullptr);
    if (!dc) return false;
    HFONT font = CreateFontA(-em, 0, 0, 0, bold ? FW_BOLD : FW_NORMAL, FALSE, FALSE, FALSE, ANSI_CHARSET, OUT_TT_PRECIS, CLIP_DEFAULT_PRECIS,
        ANTIALIASED_QUALITY, DEFAULT_PITCH | FF_SWISS, face);
    HGDIOBJ old_font = font ? SelectObject(dc, font) : nullptr;
    int const len = static_cast<int>(std::strlen(text));
    SIZE sz {};
    TEXTMETRICA tm {};
    bool ok = font && len > 0 && GetTextExtentPoint32A(dc, text, len, &sz) && GetTextMetricsA(dc, &tm) && sz.cx > 0 && sz.cy > 0;
    int const r = static_cast<int>(std::ceil(rad)) + 1, pad = r + 1;
    int const w = sz.cx + pad * 2, h = sz.cy + pad * 2;
    int tw = 16, th = 16;
    while (tw < w) tw *= 2;
    while (th < h) th *= 2;
    ok = ok && tw <= 2048 && th <= 256;
    BITMAPINFO bi {};
    bi.bmiHeader.biSize = sizeof(bi.bmiHeader);
    bi.bmiHeader.biWidth = w;
    bi.bmiHeader.biHeight = -h;
    bi.bmiHeader.biPlanes = 1;
    bi.bmiHeader.biBitCount = 32;
    void* bits = nullptr;
    HBITMAP bmp = ok ? CreateDIBSection(dc, &bi, DIB_RGB_COLORS, &bits, nullptr, 0) : nullptr;
    IDirect3DTexture8* tex = nullptr;
    ok = bmp && bits;
    if (ok) {
        HGDIOBJ old_bmp = SelectObject(dc, bmp);
        std::memset(bits, 0, static_cast<std::size_t>(w) * h * 4);
        SetBkMode(dc, TRANSPARENT);
        SetTextColor(dc, RGB(255, 255, 255));
        ok = TextOutA(dc, pad, pad, text, len) != 0;
        GdiFlush();
        auto const* src = static_cast<unsigned char const*>(bits);
        // the edge: how near each point is to a letter, within a soft round brush
        int ox[256], oy[256]; unsigned short of[256]; int n = 0;
        for (int y = -r; y <= r; ++y) for (int x = -r; x <= r; ++x) {
            float const f = std::fmin(1.0f, rad + 0.5f - std::sqrt(static_cast<float>(x * x + y * y)));
            if (f > 0 && n < 256) { ox[n] = x; oy[n] = y; of[n] = static_cast<unsigned short>(f * 256 + 0.5f); ++n; }
        }
        static unsigned short solid[2048 * 256], edge[2048];            // (how solid each point of the letters is; and one line of their edge)
        bool lit[256] {};
        for (int y = 0; y < h; ++y) {
            unsigned char const* row = src + static_cast<std::size_t>(y) * w * 4;
            unsigned short* o = solid + static_cast<std::size_t>(y) * w;
            for (int x = 0; x < w; ++x) { o[x] = row[x * 4 + 1]; if (o[x]) lit[y] = true; }
        }
        // managed: the game's own window changes don't lose it, and don't fail because of it
        ok = ok && SUCCEEDED(dev->CreateTexture(tw, th, 1, 0, D3DFMT_A8R8G8B8, D3DPOOL_MANAGED, &tex)) && tex;
        D3DLOCKED_RECT lr {};
        ok = ok && SUCCEEDED(tex->LockRect(0, &lr, nullptr, 0)) && lr.pBits;
        if (ok) {
            for (int y = 0; y < th; ++y) {
                auto* out = reinterpret_cast<DWORD*>(static_cast<unsigned char*>(lr.pBits) + y * lr.Pitch);
                std::memset(out, 0, static_cast<std::size_t>(tw) * 4);
                if (y >= h) continue;
                std::memset(edge, 0, sizeof(edge[0]) * static_cast<std::size_t>(w));
                bool any = false;
                for (int i = 0; i < n; ++i) {
                    int const yy = y + oy[i];
                    if (yy < 0 || yy >= h || !lit[yy]) continue;
                    any = true;
                    int const a = ox[i] < 0 ? -ox[i] : 0, m = (ox[i] > 0 ? w - ox[i] : w) - a;
                    short const* __restrict in = reinterpret_cast<short const*>(solid + static_cast<std::size_t>(yy) * w + a + ox[i]);
                    short* __restrict e = reinterpret_cast<short*>(edge) + a;
                    short const f = static_cast<short>(of[i] >> 1);              // (0-128: 255 * 128 still fits)
                    for (int x = 0; x < m; ++x) { short const v = static_cast<short>(in[x] * f); if (v > e[x]) e[x] = v; }
                }
                if (!any) continue;
                unsigned short const* row = solid + static_cast<std::size_t>(y) * w;
                for (int x = 0; x < w; ++x) {
                    if (!edge[x] && !row[x]) continue;
                    float const c = row[x] / 255.0f, e = edge[x] * (0.9f / 32640.0f);
                    float const a = c + e * (1 - c);
                    out[x] = (static_cast<DWORD>(a * 255 + 0.5f) << 24) | (static_cast<DWORD>(row[x]) * 0x010101u);
                }
            }
            tex->UnlockRect(0);
        }
        SelectObject(dc, old_bmp);
    }
    if (bmp) DeleteObject(bmp);
    if (old_font) SelectObject(dc, old_font);
    if (font) DeleteObject(font);
    DeleteDC(dc);
    if (!ok) { if (tex) tex->Release(); return false; }
    l.tex = tex; l.em = em; l.w = w; l.h = h; l.tw = tw; l.th = th; l.pad = pad;
    l.base = pad + tm.tmAscent;
    l.cap = static_cast<int>(em * 0.72f + 0.5f);
    return true;
}

// the letters at (or just over) the size wanted, in steps of a tenth, so walking about doesn't make them again each frame
int a_step(float em) {
    int want = 8;
    while (want < em && want < 44) { int const n = static_cast<int>(want * 1.1f + 0.5f); want = n > want ? n : want + 1; }
    return want;
}

// ---------------------------------------------------------------- living backgrounds, worked out as they play (no pictures to load)
// each gives light (r, g, b) and how much it covers what's behind (a), for a point: u -1..1 across, v -1..1 down, t in seconds
constexpr int kFxW = 128, kFxH = 64, kNoise = 128;
float g_noise[kNoise][kNoise];
bool g_noise_made = false;

unsigned hash2(unsigned x, unsigned y) {
    unsigned h = x * 374761393u + y * 668265263u;
    h = (h ^ (h >> 13)) * 1274126177u;
    return h ^ (h >> 16);
}
float rnd(unsigned x, unsigned y) { return static_cast<float>(hash2(x, y) & 0xFFFFFF) / 16777215.0f; }

void noise_make() {                                          // soft clouds that repeat without a seam, 0..1
    if (g_noise_made) return;
    float lo = 9, hi = -9;
    for (int y = 0; y < kNoise; ++y) for (int x = 0; x < kNoise; ++x) {
        float sum = 0, amp = 0.5f;
        for (int cells = 8, o = 0; o < 4; cells *= 2, ++o, amp *= 0.5f) {
            float const fx = static_cast<float>(x) * cells / kNoise, fy = static_cast<float>(y) * cells / kNoise;
            int const ix = static_cast<int>(fx), iy = static_cast<int>(fy);
            float a = fx - ix, b = fy - iy;
            a = a * a * (3 - 2 * a); b = b * b * (3 - 2 * b);
            auto r = [&](int i, int j) { return rnd(static_cast<unsigned>((ix + i) % cells + o * 100), static_cast<unsigned>((iy + j) % cells + 7)); };
            sum += amp * ((r(0, 0) * (1 - a) + r(1, 0) * a) * (1 - b) + (r(0, 1) * (1 - a) + r(1, 1) * a) * b);
        }
        g_noise[y][x] = sum;
        lo = std::fmin(lo, sum); hi = std::fmax(hi, sum);
    }
    for (auto& row : g_noise) for (float& v : row) v = (v - lo) / (hi - lo);
    g_noise_made = true;
}

int ifloor(float v) { int const i = static_cast<int>(v); return v < i ? i - 1 : i; }
float N(float x, float y) {                                  // one unit: one repeat
    x *= kNoise; y *= kNoise;
    int const ix = ifloor(x), iy = ifloor(y);
    float const a = x - ix, b = y - iy;
    int const x0 = ix & (kNoise - 1), x1 = (ix + 1) & (kNoise - 1), y0 = iy & (kNoise - 1), y1 = (iy + 1) & (kNoise - 1);
    return (g_noise[y0][x0] * (1 - a) + g_noise[y0][x1] * a) * (1 - b) + (g_noise[y1][x0] * (1 - a) + g_noise[y1][x1] * a) * b;
}
float sat(float v) { return v < 0 ? 0 : v > 1 ? 1 : v; }
float step2(float a, float b, float v) { v = sat((v - a) / (b - a)); return v * v * (3 - 2 * v); }
struct Light { float r, g, b, a; };

// small lights that twinkle, one to a cell at most
float motes(float x, float y, float t, float cells, float size, float often) {
    x *= cells; y *= cells;
    int const ix = ifloor(x), iy = ifloor(y);
    unsigned const cx = static_cast<unsigned>(ix + 4096), cy = static_cast<unsigned>(iy + 4096);
    if (rnd(cx, cy) > often) return 0;
    float const px = ix + 0.3f + 0.4f * rnd(cx + 9, cy), py = iy + 0.3f + 0.4f * rnd(cx, cy + 9);
    float const d2 = (x - px) * (x - px) + (y - py) * (y - py);
    if (d2 > 0.09f) return 0;                                 // (each stays inside its own cell)
    float const tw = 0.5f + 0.5f * std::sin(t * (1.5f + 3 * rnd(cx + 3, cy)) + 6.28f * rnd(cx, cy + 3));
    return tw * tw * (size / (d2 + size * 0.7f) - size / (0.09f + size * 0.7f));
}

enum { FX_NONE, FX_FLAMES, FX_FROST, FX_STORM, FX_TIDE, FX_GALE, FX_SAND, FX_LIGHT, FX_SHADOW, FX_AZURE, FX_STARS, FX_AURORA,
    FX_CRYSTAL, FX_ABYSSEA, FX_RIFT, FX_MIST, FX_MEMORY, FX_DREAM, FX_MOON, FX_MAGMA, FX_DEEP, FX_VENOM, FX_RAGE, FX_COUNT };

struct Bolts { float y[3][kFxW]; float power[3]; };          // the storm's lightning, worked out once a picture
void bolts_make(Bolts& b, float t) {
    for (int k = 0; k < 3; ++k) {
        float const every = 0.55f + 0.23f * k, at = t / every + k * 0.37f;
        unsigned const n = static_cast<unsigned>(at);
        float const p = at - n;
        b.power[k] = rnd(n, k + 50u) < 0.72f ? std::exp(-p * 5) * (p < 0.12f || std::sin(p * 90) > -0.3f ? 1.0f : 0.35f) : 0;
        float const y0 = rnd(n, k + 60u) * 1.1f - 0.55f, y1 = rnd(n, k + 70u) * 1.1f - 0.55f, s = rnd(n, k + 80u) * 9;
        for (int x = 0; x < kFxW; ++x) {
            float const f = static_cast<float>(x) / (kFxW - 1);
            b.y[k][x] = y0 + (y1 - y0) * f + (N(f * 0.55f + s, s) - 0.5f) * 1.1f + (N(f * 2.4f + s, s + 3) - 0.5f) * 0.4f;
        }
    }
}

Light fx_at(int fx, float u, float v, float t, Bolts const& bolts, int px) {
    float const d = std::sqrt(u * u + v * v), m = 1 - step2(0.30f, 0.98f, d), side = 1 - step2(0.55f, 1.0f, std::fabs(u));
    Light o {0, 0, 0, 0};
    if (m <= 0 && fx != FX_FLAMES && fx != FX_STORM) return o;
    auto add = [&](float k, float r, float g, float b) { o.r += k * r; o.g += k * g; o.b += k * b; };
    switch (fx) {
    case FX_FLAMES: {
        float const w = N(u * 0.25f + 0.3f, v * 0.20f + t * 0.16f) - 0.5f;
        float const n = 0.60f * N(u * 0.42f + w * 0.18f, v * 0.24f + t * 0.36f) + 0.45f * N(u * 0.85f + 0.4f, v * 0.42f + t * 0.62f);
        float const f = sat((n + v * 0.42f - 0.42f - 0.30f * u * u) * 2.3f) * side * (1 - step2(0.72f, 1.0f, v)) * step2(-1, -0.55f, v);
        add(1, sat(f * 1.9f), sat(f * f * 1.25f), f * f * f * f * 0.55f);
        float const e = motes(u * 1.6f + w * 0.3f, v * 0.8f + t * 0.45f, t, 4, 0.010f, 0.55f) * m;
        add(sat(e), 1, 0.55f, 0.15f);
        o.a = sat(0.24f * m + f * 0.75f);
        break; }
    case FX_FROST: {
        float const n = N(u * 0.30f + t * 0.012f, v * 0.20f - t * 0.010f), r1 = 1 - std::fabs(2 * N(u * 0.55f - t * 0.006f, v * 0.30f + 0.2f) - 1);
        float const ice = std::pow(r1, 14.0f), mist = step2(0.25f, 0.85f, n);
        add(m * mist * 0.42f, 0.45f, 0.72f, 1); add(m * ice * 0.75f, 0.75f, 0.93f, 1);
        add(sat(motes(u * 2, v + t * -0.05f, t, 4, 0.012f, 0.6f)) * m, 0.9f, 0.98f, 1);
        o.a = m * (0.38f + 0.25f * mist);
        break; }
    case FX_STORM: {
        float const n = 0.65f * N(u * 0.32f + t * 0.03f, v * 0.24f) + 0.35f * N(u * 0.7f - t * 0.05f, v * 0.5f + t * 0.02f);
        float flash = 0;
        for (int k = 0; k < 3; ++k) {
            float const p = bolts.power[k];
            if (p < 0.02f) continue;
            float const q = std::fabs(v - bolts.y[k][px]), core = sat(0.030f / (q + 0.012f) - 0.05f);
            add(p * side * core * (1 - step2(0.75f, 1, std::fabs(v))), 0.78f, 0.80f, 1);
            flash += p * sat(1 - q * 1.6f);
        }
        float const c = m * step2(0.2f, 0.9f, n);
        add(c * (0.28f + 0.55f * flash), 0.50f, 0.42f, 0.95f);
        o.a = m * (0.45f + 0.25f * n);
        break; }
    case FX_TIDE: {
        float const w1 = N(u * 0.3f + t * 0.04f, v * 0.22f) - 0.5f, w2 = N(u * 0.28f - t * 0.035f, v * 0.22f + 0.5f) - 0.5f;
        float const c1 = 1 - std::fabs(2 * N(u * 0.42f + w2 * 0.35f, v * 0.27f + t * 0.05f + w1 * 0.3f) - 1);
        float const c2 = 1 - std::fabs(2 * N(u * 0.36f + w1 * 0.3f + 0.4f, v * 0.24f - t * 0.045f) - 1);
        float const c = std::pow(c1 * 0.55f + c2 * 0.5f, 5.0f);
        add(m * 0.50f, 0.03f, 0.22f, 0.55f); add(m * sat(c * 1.1f), 0.42f, 0.85f, 1);
        o.a = m * 0.55f;
        break; }
    case FX_GALE: {
        float const bend = 0.22f * std::sin(u * 2.6f - t * 1.3f) + 0.10f * std::sin(u * 5.1f - t * 2.1f);
        float const y = v + bend;
        float const s1 = N(u * 0.16f - t * 0.30f, y * 0.62f), s2 = N(u * 0.24f - t * 0.48f + 0.3f, y * 1.15f + 0.4f);
        float const s = step2(0.52f, 0.95f, s1) * 0.8f + step2(0.62f, 1, s2) * 0.8f;
        add(m * 0.20f, 0.10f, 0.50f, 0.28f); add(m * sat(s), 0.55f, 1, 0.66f);
        o.a = m * 0.42f;
        break; }
    case FX_SAND: {
        float const y = v + 0.10f * std::sin(u * 3 + t);
        float const s = N(u * 0.22f - t * 0.22f, y * 0.55f), n = N(u * 0.35f - t * 0.10f, v * 0.25f + t * 0.01f);
        add(m * (0.22f + 0.50f * step2(0.35f, 0.95f, s) + 0.25f * n), 0.86f, 0.62f, 0.30f);
        add(sat(motes(u * 2 - t * 0.9f, v + 0.1f * std::sin(t + u * 4), t * 2, 5, 0.007f, 0.75f)) * m * 0.9f, 1, 0.86f, 0.55f);
        o.a = m * (0.42f + 0.25f * n);
        break; }
    case FX_LIGHT: {
        float const a = std::atan2(v * 0.62f, u) / 6.2831853f, r = std::sqrt(u * u + v * v * 0.5f);
        float const ray = N(a * 1.0f + t * 0.012f, t * 0.05f + 0.1f) * 0.6f + N(a * 2.0f - t * 0.02f, t * 0.07f + 0.6f) * 0.5f;
        add(m * step2(0.42f, 0.95f, ray) * (0.95f - 0.45f * r), 1, 0.90f, 0.58f); add(m * m * 0.32f, 1, 0.80f, 0.42f);
        add(sat(motes(u * 2, v + t * 0.16f, t, 4, 0.010f, 0.5f)) * m, 1, 0.97f, 0.80f);
        o.a = m * 0.34f;
        break; }
    case FX_SHADOW: {
        float const w = N(u * 0.25f - t * 0.02f, v * 0.2f + t * 0.05f) - 0.5f;
        float const n = N(u * 0.34f + w * 0.4f, v * 0.24f + t * 0.07f + w * 0.3f), r1 = 1 - std::fabs(2 * N(u * 0.40f - w * 0.3f + 0.5f, v * 0.28f + t * 0.05f) - 1);
        add(m * step2(0.35f, 0.95f, n) * 0.55f, 0.36f, 0.08f, 0.55f); add(m * std::pow(r1, 10.0f) * (0.55f + 0.25f * std::sin(t * 2.2f)), 0.95f, 0.22f, 0.80f);
        o.a = sat(m * (0.55f + 0.55f * n));
        break; }
    case FX_AZURE: {
        float const x = u, y = v * 0.62f, r = std::sqrt(x * x + y * y) + 0.02f, a = std::atan2(y, x) / 6.2831853f, lg = std::log(r);
        float const s1 = N(a + lg * 0.34f + t * 0.10f, r * 0.30f - t * 0.05f), s2 = N(a * 2 + lg * 0.62f + t * 0.17f, r * 0.2f + 0.5f);
        float const s = step2(0.42f, 0.90f, s1 * 0.62f + s2 * 0.45f);
        add(m * s, 0.22f, 0.60f, 1); add(m * s * s * s * 0.7f, 0.6f, 0.9f, 1); add(m * 0.22f, 0.03f, 0.16f, 0.60f);
        float const ca = std::cos(t * 0.5f), sa = std::sin(t * 0.5f);
        add(sat(motes((x * ca - y * sa) * 1.7f, (x * sa + y * ca) * 1.7f, t, 4, 0.010f, 0.55f)) * m, 0.65f, 0.9f, 1);
        o.a = m * 0.52f;
        break; }
    case FX_STARS: {
        float const n = N(u * 0.26f + t * 0.010f, v * 0.18f), k = N(u * 0.30f - t * 0.008f + 0.4f, v * 0.2f + 0.3f), c = step2(0.30f, 0.90f, n), c2 = step2(0.40f, 0.95f, k);
        add(m * c * 0.80f, 0.42f, 0.16f, 0.80f); add(m * c2 * 0.70f, 0.10f, 0.38f, 0.90f); add(m * c * c2 * 0.9f, 0.95f, 0.45f, 0.70f);
        add(sat(motes(u * 2 + t * 0.02f, v, t, 5, 0.006f, 0.65f) + motes(u * 2 + t * 0.035f + 7, v + 3, t * 0.8f, 3, 0.006f, 0.6f) * 1.2f) * m, 1, 0.97f, 0.92f);
        o.a = m * 0.66f;
        break; }
    case FX_AURORA: {
        float const wave = 0.22f * std::sin(u * 2.3f + t * 0.55f) + 0.16f * (N(u * 0.35f + t * 0.03f, 0.2f) - 0.5f) * 2;
        float const base = v - 0.42f - wave, fall = base < 0 ? std::exp(base * 1.55f) : std::exp(-base * 9);
        float const rays = 0.35f + 0.85f * N(u * 1.0f + wave * 0.3f + t * 0.025f, t * 0.03f), h = sat(-base * 0.8f);
        float const k = fall * rays * m;
        add(k * 1.05f, 0.22f + 0.45f * h, 1 - 0.65f * h, 0.62f + 0.35f * h);
        add(sat(motes(u * 2, v, t, 5, 0.004f, 0.4f)) * m * 0.7f, 0.9f, 1, 1);
        o.a = m * 0.46f;
        break; }
    case FX_CRYSTAL: {                                       // the Mothercrystals: shafts of blue light
        float const x = u + v * 0.22f;
        float const s1 = N(x * 0.55f + t * 0.008f, t * 0.03f), s2 = N(x * 1.30f - t * 0.012f, t * 0.05f + 0.5f);
        float const k = step2(0.40f, 0.95f, s1 * 0.6f + s2 * 0.45f) * (0.65f + 0.35f * (1 - v));
        add(m * 0.28f, 0.10f, 0.28f, 0.80f); add(m * k, 0.35f, 0.75f, 1); add(m * k * k * 0.6f, 0.9f, 0.85f, 1);
        o.a = m * 0.50f;
        break; }
    case FX_ABYSSEA: {                                       // a red sky, and pillars of light far off
        float const n = N(u * 0.30f + t * 0.018f, v * 0.22f - t * 0.006f), n2 = N(u * 0.55f - t * 0.022f, v * 0.40f + 0.4f);
        float const pil = std::pow(N(u * 0.9f, 0.3f), 5.0f) * (0.6f + 0.4f * std::sin(t * 0.8f + u * 9));
        add(m * step2(0.25f, 0.9f, n * 0.65f + n2 * 0.4f) * (1.05f - 0.35f * v), 0.80f, 0.13f, 0.16f); add(m * sat(pil * 2.6f), 1, 0.55f, 0.40f);
        o.a = sat(m * (0.55f + 0.30f * n));
        break; }
    case FX_RIFT: {                                          // a tear in the air, dark inside, burning at the edge
        float const wob = (N(u * 0.7f + 0.2f, t * 0.10f) - 0.5f) * 0.55f + (N(u * 2.1f, t * 0.22f) - 0.5f) * 0.22f;
        float const open = 0.34f * std::sqrt(sat(1 - u * u * 1.25f)) * (0.88f + 0.12f * std::sin(t * 1.4f)), q = std::fabs(v - wob * 0.6f) - open;
        float const rim = std::exp(-std::fabs(q) * 11) * side, in = sat(-q * 9), glow = std::exp(-std::fmax(q, 0.0f) * 3.2f) * m;
        float const sw = N(u * 0.5f - t * 0.05f, v * 0.5f + t * 0.03f);
        add(rim, 0.95f, 0.45f, 1); add(glow * 0.35f, 0.45f, 0.10f, 0.75f); add(in * step2(0.55f, 0.95f, sw) * 0.6f, 0.30f, 0.20f, 0.85f);
        o.a = sat(in * 0.92f + glow * 0.45f);
        break; }
    case FX_MIST: {
        float const n = 0.6f * N(u * 0.28f + t * 0.030f, v * 0.24f) + 0.4f * N(u * 0.52f - t * 0.020f, v * 0.45f + 0.3f);
        float const k = m * step2(0.25f, 0.85f, n);
        add(k * 0.55f, 0.78f, 0.86f, 0.95f);
        o.a = sat(m * 0.25f + k * 0.35f);
        break; }
    case FX_MEMORY: {                                        // Promyvion: pale nothing, slowly turning in on itself
        float const y = v * 0.62f, r = std::sqrt(u * u + y * y) + 0.02f, a = std::atan2(y, u) / 6.2831853f, lg = std::log(r);
        float const n = N(a - lg * 0.22f - t * 0.035f, lg * 0.20f + t * 0.060f), k = step2(0.38f, 0.92f, n), hole = step2(0.05f, 0.42f, r);
        add(m * hole * (0.22f + 0.70f * k), 0.72f, 0.90f, 0.88f); add(m * hole * k * k * 0.35f, 1, 0.92f, 0.96f);
        o.a = sat(m * (0.70f - 0.30f * hole));
        break; }
    case FX_DREAM: {                                         // Dynamis: somebody else's bad dream
        float const w = N(u * 0.22f + t * 0.014f, v * 0.2f) - 0.5f;
        float const n = N(u * 0.34f + w * 0.7f, v * 0.28f - t * 0.03f + w), n2 = N(u * 0.30f - w * 0.6f + 0.5f, v * 0.25f + t * 0.02f);
        add(m * step2(0.35f, 0.9f, n) * 0.75f, 0.55f, 0.08f, 0.32f); add(m * step2(0.45f, 0.95f, n2) * 0.65f, 0.16f, 0.12f, 0.60f);
        add(m * std::pow(1 - std::fabs(2 * n - 1), 9.0f) * (0.45f + 0.3f * std::sin(t * 1.1f)), 1, 0.62f, 0.40f);
        o.a = sat(m * 0.72f);
        break; }
    case FX_MOON: {
        float const dx = u * 2 - 0.92f, dy = v + 0.12f, r = std::sqrt(dx * dx + dy * dy), disc = 1 - step2(0.46f, 0.50f, r);
        float const cr = N(dx * 0.42f + 0.2f, dy * 0.42f + 0.6f), c = N(u * 0.34f + t * 0.028f, v * 0.45f + 0.1f), cl = step2(0.48f, 0.85f, c);
        add(m * 0.32f, 0.10f, 0.16f, 0.42f); add(m * std::exp(-std::fmax(r - 0.46f, 0.0f) * 3.4f) * 0.42f, 0.62f, 0.72f, 1);
        add(sat(m * 1.6f) * disc * (1 - cl * 0.65f) * (0.62f + 0.45f * cr), 1, 0.97f, 0.86f); add(m * cl * 0.30f, 0.50f, 0.58f, 0.85f);
        o.a = sat(m * 0.62f + disc * m);
        break; }
    case FX_MAGMA: {
        float const w = N(u * 0.3f, v * 0.25f + t * 0.012f) - 0.5f;
        float const r1 = 1 - std::fabs(2 * N(u * 0.46f + w * 0.3f + t * 0.010f, v * 0.34f + w * 0.2f) - 1), r2 = 1 - std::fabs(2 * N(u * 0.80f - t * 0.008f, v * 0.62f + 0.4f) - 1);
        float const crack = std::pow(r1, 7.0f) + 0.45f * std::pow(r2, 11.0f), heat = 0.65f + 0.35f * std::sin(t * 1.3f + u * 4 + w * 9);
        add(m * sat(crack * 1.3f) * heat, 1, 0.42f, 0.08f); add(m * sat(crack * crack * 0.9f) * heat, 1, 0.85f, 0.35f); add(m * 0.20f, 0.55f, 0.10f, 0.04f);
        o.a = m * 0.78f;
        break; }
    case FX_DEEP: {                                          // under the sea: light coming down through it
        float const x = u + (v + 1) * 0.30f, s1 = N(x * 0.50f + t * 0.012f, t * 0.05f), s2 = N(x * 1.05f - t * 0.016f, t * 0.06f + 0.3f);
        float const k = step2(0.45f, 0.95f, s1 * 0.6f + s2 * 0.45f) * sat(0.95f - 0.60f * (v + 1) * 0.7f);
        add(m * 0.42f, 0.02f, 0.26f, 0.42f); add(m * k * 0.95f, 0.30f, 0.85f, 0.88f);
        o.a = m * 0.66f;
        break; }
    case FX_VENOM: {
        float const w = N(u * 0.3f + t * 0.02f, v * 0.25f + t * 0.05f) - 0.5f, n = N(u * 0.38f + w * 0.5f, v * 0.30f + t * 0.06f), r1 = 1 - std::fabs(2 * N(u * 0.6f - w * 0.4f, v * 0.45f + t * 0.09f) - 1);
        add(m * step2(0.3f, 0.9f, n) * 0.70f, 0.28f, 0.72f, 0.14f); add(m * std::pow(r1, 9.0f) * 0.70f, 0.78f, 1, 0.35f); add(m * 0.18f, 0.25f, 0.05f, 0.35f);
        o.a = sat(m * (0.50f + 0.25f * n));
        break; }
    case FX_RAGE: {                                          // blood up: it beats, and streaks out from the middle
        float const a = std::atan2(v * 0.62f, u) / 6.2831853f, r = std::sqrt(u * u + v * v * 0.4f), b1 = std::fmod(t * 1.15f, 1.0f);
        float const beat = std::exp(-b1 * 5) + 0.6f * std::exp(-std::fabs(b1 - 0.22f) * 14);
        float const ray = N(a * 3, t * 0.25f - r * 0.35f) * 0.6f + N(a * 7, t * 0.4f - r * 0.5f) * 0.45f, k = step2(0.50f, 0.95f, ray) * step2(0.15f, 0.75f, r);
        add(m * (0.28f + 0.42f * beat), 0.62f, 0.02f, 0.05f); add(m * k * (0.65f + 0.5f * beat), 1, 0.22f, 0.14f); add(m * k * k * 0.4f, 1, 0.75f, 0.45f);
        o.a = m * 0.55f;
        break; }
    default: break;
    }
    return o;
}

// one picture, ready to lay over the scene: light already weighed, then what it covers
void fx_draw(int fx, float t, float power, DWORD* out, int pitch) {
    noise_make();
    static Bolts bolts;
    if (fx == FX_STORM) bolts_make(bolts, t);
    for (int y = 0; y < kFxH; ++y) {
        DWORD* row = out + y * pitch;
        for (int x = 0; x < kFxW; ++x) {
            float const u = (x + 0.5f) / kFxW * 2 - 1, v = (y + 0.5f) / kFxH * 2 - 1;
            if (u * u * u * u + v * v * v * v > 1.0f) { row[x] = 0; continue; }
            Light const l = fx_at(fx, u, v, t, bolts, x);
            auto b = [&](float c) { return static_cast<DWORD>(sat(c * power) * 255 + 0.5f); };
            row[x] = (b(l.a) << 24) | (b(l.r) << 16) | (b(l.g) << 8) | b(l.b);
        }
    }
}

// the background's picture: worked out about 30 times a second, stretched softly behind the name and bar
IDirect3DTexture8* g_fx_tex = nullptr;
IDirect3DTexture8* g_parts_tex = nullptr;    // the small things: 16 little pictures in one
IDirect3DTexture8* g_ring_tex = nullptr;     // the magic circle
Recipe g_fx_now;             // the one on show
DWORD g_fx_id = 0;           // whose it is
float g_fx_in = 0, g_fx_power = 0;    // fading in; how strong, easing to what's asked
double g_fx_t = 0, g_fx_made = -1;

double seconds() {
    static LARGE_INTEGER f {}, first {};
    LARGE_INTEGER n {};
    if (!f.QuadPart) { QueryPerformanceFrequency(&f); QueryPerformanceCounter(&first); }
    QueryPerformanceCounter(&n);
    return static_cast<double>(n.QuadPart - first.QuadPart) / static_cast<double>(f.QuadPart);
}
void fx_free() { if (g_fx_tex) g_fx_tex->Release(); g_fx_tex = nullptr; if (g_parts_tex) g_parts_tex->Release(); g_parts_tex = nullptr; if (g_ring_tex) g_ring_tex->Release(); g_ring_tex = nullptr; g_fx_now = Recipe {}; g_fx_in = g_fx_power = 0; }


// a picture made here, from a function of x, y (0..1) giving premultiplied light; fine enough to stay clean when it's drawn small
template <typename F> DWORD* worked_out(int size, F f) {
    auto* px = static_cast<DWORD*>(HeapAlloc(GetProcessHeap(), 0, static_cast<SIZE_T>(size) * size * 4));
    if (!px) return nullptr;
    for (int y = 0; y < size; ++y) for (int x = 0; x < size; ++x) {
        Light const l = f((x + 0.5f) / size, (y + 0.5f) / size);
        auto b = [](float c) { return static_cast<DWORD>(sat(c) * 255 + 0.5f); };
        px[y * size + x] = b(l.a) << 24 | b(l.r) << 16 | b(l.g) << 8 | b(l.b);
    }
    return px;
}
bool made(IDirect3DDevice8* dev, int size, IDirect3DTexture8*& out, DWORD*& from) {        // (from is used up)
    DWORD* const px = from;
    if (!px) return false;
    from = nullptr;
    int levels = 1;
    for (int a = size; a > 8; a /= 2) ++levels;
    IDirect3DTexture8* tex = nullptr;
    bool ok = SUCCEEDED(dev->CreateTexture(size, size, levels, 0, D3DFMT_A8R8G8B8, D3DPOOL_MANAGED, &tex)) && tex;
    for (int l = 0; l < levels && ok; ++l, size /= 2) {
        D3DLOCKED_RECT lr {};
        ok = SUCCEEDED(tex->LockRect(l, &lr, nullptr, 0)) && lr.pBits;
        if (!ok) break;
        for (int y = 0; y < size; ++y) std::memcpy(static_cast<unsigned char*>(lr.pBits) + y * lr.Pitch, px + y * size, size * 4);
        tex->UnlockRect(l);
        int const h = size / 2;
        for (int y = 0; y < h; ++y) for (int x = 0; x < h; ++x) {
            DWORD const q[4] = {px[y * 2 * size + x * 2], px[y * 2 * size + x * 2 + 1], px[(y * 2 + 1) * size + x * 2], px[(y * 2 + 1) * size + x * 2 + 1]};
            DWORD r = 0;
            for (int s2 = 0; s2 < 32; s2 += 8) r |= ((q[0] >> s2 & 255) + (q[1] >> s2 & 255) + (q[2] >> s2 & 255) + (q[3] >> s2 & 255) + 2) / 4 << s2;
            px[y * h + x] = r;
        }
    }
    HeapFree(GetProcessHeap(), 0, px);
    if (!ok) { if (tex) tex->Release(); return false; }
    out = tex;
    return true;
}

// how solid a small thing is at x, y (-1..1), and its own light and shade; it's coloured when it's drawn
enum { IS_DOT, IS_FLAKE, IS_PETAL, IS_LEAF, IS_STREAK, IS_BUBBLE, IS_COIN, IS_SHARD, IS_STAR, IS_FEATHER, IS_KINDS };
void small_thing(int kind, float x, float y, float& a, float& light) {
    float const r = std::sqrt(x * x + y * y);
    a = 0; light = 1;
    auto line = [](float d, float w) { return sat((w - std::fabs(d)) * 14 + 0.5f); };
    switch (kind) {
    case IS_DOT: a = std::pow(sat(1 - r), 2.2f); break;
    case IS_FLAKE: {
        float const an = std::fmod(std::atan2(y, x) + 6.2831853f, 1.0471976f) - 0.5235988f, px = r * std::cos(an), py = std::fabs(r * std::sin(an));
        a = px < 0.90f ? line(py, 0.055f) : 0;
        for (float at : {0.38f, 0.64f}) { float const bx = px - at; if (bx > 0 && bx < 0.26f) a = std::fmax(a, line(py - bx * 0.9f, 0.05f)); }
        a = std::fmax(a, sat((0.16f - r) * 14)); break; }
    case IS_PETAL: {
        float const w = 0.58f * std::sqrt(sat(1 - y * y)) * (0.75f - 0.35f * y), notch = y < -0.62f ? sat((0.16f - std::fabs(x)) * 6) * sat((-0.62f - y) * 5) : 0;
        a = sat((w - std::fabs(x)) * 12 + 0.5f) * sat((0.94f - std::fabs(y)) * 12) * (1 - notch); light = 0.80f + 0.20f * -y + 0.06f * std::cos(x * 12); break; }
    case IS_LEAF: {
        float const w = 0.46f * std::pow(sat(1 - y * y), 0.75f) * (1 + 0.10f * std::sin(y * 16));
        a = std::fmax(sat((w - std::fabs(x)) * 12 + 0.5f) * sat((0.92f - std::fabs(y)) * 12), y > 0.6f ? line(x, 0.045f) * sat((0.98f - y) * 12) : 0);
        light = 0.72f + 0.28f * sat(1 - std::fabs(x) * 1.2f) - 0.35f * line(x, 0.02f) - 0.12f * line(std::fmod(std::fabs(x) * 0.8f + y + 4, 0.34f) - 0.17f, 0.02f); break; }
    case IS_STREAK: a = std::pow(sat(1 - std::fabs(x) * 5), 1.5f) * std::pow(sat(1 - std::fabs(y)), 0.8f) * (0.35f + 0.65f * sat(y * 0.5f + 0.5f)); break;
    case IS_BUBBLE: a = std::exp(-std::fabs(r - 0.78f) * 16) * 0.85f + sat(0.78f - r) * 0.16f; a = std::fmax(a, sat((0.17f - std::sqrt((x + 0.32f) * (x + 0.32f) + (y + 0.36f) * (y + 0.36f))) * 9)); break;
    case IS_COIN: a = sat((0.86f - r) * 14 + 0.5f); light = (r > 0.68f ? 1.0f : 0.78f) + 0.25f * std::exp(-std::pow((x + y) * 1.6f + 0.5f, 2.0f)); break;
    case IS_SHARD: { float const w = y < -0.25f ? (y + 0.95f) * 0.55f : (0.95f - y) * 0.32f; a = sat((w - std::fabs(x)) * 14 + 0.5f) * 0.92f; light = x < -0.04f ? 1.0f : x < 0.12f ? 0.78f : 0.55f; break; }
    case IS_STAR: a = sat(0.030f / (std::fabs(x * y) * 9 + 0.018f) - 0.35f) * std::pow(sat(1 - r), 1.4f) + std::pow(sat(1 - r * 1.8f), 2.0f); break;
    case IS_FEATHER: { float const c = 0.22f * y * y - 0.08f, w = 0.34f * std::pow(sat(1 - y * y), 0.6f) * (1 + 0.12f * std::sin(y * 26 + x * 9));
        a = sat((w - std::fabs(x - c)) * 9 + 0.4f) * sat((0.95f - std::fabs(y)) * 10) * 0.92f; light = 0.86f + 0.14f * line(x - c, 0.03f) - 0.10f * sat(std::fabs(x - c) * 2); break; }
    default: break;
    }
    a = sat(a); light = sat(light);
}
DWORD* g_parts_px = nullptr;
DWORD* g_ring_px = nullptr;
DWORD* parts_out() {
    return worked_out(256, [](float x, float y) {
        int const c = static_cast<int>(x * 4) + static_cast<int>(y * 4) * 4;
        float a = 0, l = 1;
        if (c < IS_KINDS) small_thing(c, (std::fmod(x * 4, 1.0f) * 2 - 1) * 1.12f, (std::fmod(y * 4, 1.0f) * 2 - 1) * 1.12f, a, l);
        return Light {a * l, a * l, a * l, a};
    });
}
DWORD* ring_out() {
    return worked_out(512, [](float px, float py) {
        float const x = px * 2 - 1, y = py * 2 - 1, r = std::sqrt(x * x + y * y), an = std::atan2(y, x);
        auto line = [](float d, float w) { return sat((w - std::fabs(d)) * 150 + 0.5f); };
        float a = std::fmax(line(r - 0.95f, 0.012f), std::fmax(line(r - 0.90f, 0.004f), std::fmax(line(r - 0.70f, 0.007f), line(r - 0.33f, 0.006f))));
        for (int k = 0; k < 2; ++k) {                                            // two squares or triangles, one over the other
            float const n = 3, turn = k * 3.14159265f / n, q = std::fmod(an + turn + 12.566371f, 6.2831853f / n) - 3.14159265f / n;
            a = std::fmax(a, line(r * std::cos(q) - 0.70f * std::cos(3.14159265f / n), 0.006f));
        }
        float const cell = std::fmod(an + 6.2831853f, 6.2831853f) / 6.2831853f * 24;       // signs between the two outer rings, made up of strokes
        int const ci = static_cast<int>(cell);
        float const cx = (cell - ci - 0.5f) * 2, cy = (r - 0.80f) / 0.075f;
        if (std::fabs(cx) < 0.62f && std::fabs(cy) < 1) {
            unsigned const h = hash2(static_cast<unsigned>(ci) + 5u, 77u);
            auto stroke = [](float d2, float w2) { return sat((w2 - std::fabs(d2)) * 9 + 0.5f); };
            float g = 0;
            if (h & 1) g = std::fmax(g, stroke(cx + 0.45f, 0.10f));
            if (h & 2) g = std::fmax(g, stroke(cx - 0.45f, 0.10f));
            if (h & 4) g = std::fmax(g, stroke(cy - 0.80f, 0.14f));
            if (h & 8) g = std::fmax(g, stroke(cy + 0.80f, 0.14f));
            if (h & 16) g = std::fmax(g, stroke(cx - cy * 0.5f, 0.12f)); else g = std::fmax(g, stroke(cy, 0.14f));
            if (h & 32) g = std::fmax(g, stroke(cx, 0.10f));
            a = std::fmax(a, g * 0.95f);
        }
        float const glow = 0.20f * std::exp(-std::fabs(r - 0.93f) * 22) + 0.12f * std::exp(-std::fabs(r - 0.70f) * 24) + 0.10f * std::exp(-r * 5);
        float const l = sat(a + glow) * sat((1 - r) * 40);
        return Light {l, l, l, l * 0.55f};
    });
}
bool parts_make(IDirect3DDevice8* dev) { if (!g_parts_px) g_parts_px = parts_out(); return made(dev, 256, g_parts_tex, g_parts_px); }
bool ring_make(IDirect3DDevice8* dev) { if (!g_ring_px) g_ring_px = ring_out(); return made(dev, 512, g_ring_tex, g_ring_px); }
void made_ahead() {                                      // when it's switched on, so nothing has to wait in the middle of a fight
    noise_make();
    if (!g_parts_tex && !g_parts_px) g_parts_px = parts_out();
    if (!g_ring_tex && !g_ring_px) g_ring_px = ring_out();
}
void made_free() {
    for (DWORD** p : {&g_parts_px, &g_ring_px}) { if (*p) HeapFree(GetProcessHeap(), 0, *p); *p = nullptr; }
}

// ready for this frame? (nothing is touched on the device here but the picture itself)
bool fx_ready(IDirect3DDevice8* dev) {
    double const now = seconds();
    float const dt = static_cast<float>(std::fmin(0.1, std::fmax(0.0, now - g_fx_t)));
    g_fx_t = now;
    if (g_fx_id != g_plate.id) { g_fx_id = g_plate.id; g_fx_in = 0; }
    if (!g_back.is.same(g_fx_now)) {                         // another one: the old goes, then the new comes
        g_fx_in -= dt * 6;
        if (g_fx_in <= 0 || !g_fx_now.any()) { g_fx_in = 0; g_fx_now = g_back.is; g_fx_made = -1; }
    } else g_fx_in = std::fmin(1.0f, g_fx_in + dt * 3);
    g_fx_power += (g_back.power - g_fx_power) * std::fmin(1.0f, dt * 5);
    if (!g_fx_now.any()) return false;
    if ((g_fx_now.parts && !g_parts_tex && !parts_make(dev)) || (g_fx_now.ring && !g_ring_tex && !ring_make(dev))) return false;
    bool const seen = g_fx_in > 0.004f && g_fx_power > 0.004f;
    if (g_fx_now.fx <= 0 || g_fx_now.fx >= FX_COUNT) return seen;
    if (!g_fx_tex && FAILED(dev->CreateTexture(kFxW, kFxH, 1, 0, D3DFMT_A8R8G8B8, D3DPOOL_MANAGED, &g_fx_tex))) { g_fx_tex = nullptr; return false; }
    if (g_fx_made < 0 || now - g_fx_made > 0.030) {
        D3DLOCKED_RECT lr {};
        if (FAILED(g_fx_tex->LockRect(0, &lr, nullptr, 0)) || !lr.pBits) return false;
        static DWORD picture[kFxW * kFxH];                   // (made in ordinary memory: reading and writing the device's is slow)
        fx_draw(g_fx_now.fx, static_cast<float>(std::fmod(now, 3600.0)) + 20, 1, picture, kFxW);
        for (int y = 0; y < kFxH; ++y) std::memcpy(static_cast<unsigned char*>(lr.pBits) + y * lr.Pitch, picture + y * kFxW, kFxW * 4);
        g_fx_tex->UnlockRect(0);
        g_fx_made = now;
    }
    return seen;
}

// ---------------------------------------------------------------- pictures and words Libra puts by the name (its bar, effects, icons, numbers)
struct Item {
    DWORD id = 0;            // whose it is
    bool words = false, bold = false;
    char text[200] {};       // a picture's file ("": a plain box), or the words
    char font[32] {};
    float x = 0, y = 0, w = 0, h = 0, em = 0, edge = 0, a = 1;       // from the name's point, in screen pixels
    Rgb c;
    IDirect3DTexture8* tex = nullptr;
    float u = 1, v = 1;
};
constexpr int kMaxItems = 1200;
DWORD g_item_id = 0;
Item g_items[kMaxItems];
int g_item_count = 0;
bool g_own_bar = true;       // false: Libra's list has the HP bar

struct Picture { IDirect3DTexture8* tex = nullptr; char file[220] {}; float u = 1, v = 1, aspect = 1; DWORD used = 0, tried = 0; bool there = false; };
constexpr int kPictures = 160;
Picture g_pictures[kPictures];
struct Words { Letters l; char text[200] {}; char font[32] {}; bool bold = false; float edge = 0; bool there = false; };
constexpr int kWords = 320;
Words g_words[kWords];

// GDI+ reads the PNG files (it comes with Windows)
struct GdiPlus {
    using Startup = int(__stdcall*)(ULONG_PTR*, void const*, void*);
    using FromFile = int(__stdcall*)(wchar_t const*, void**);
    using Size = int(__stdcall*)(void*, UINT*);
    using Lock = int(__stdcall*)(void*, void const*, UINT, int, void*);
    using Unlock = int(__stdcall*)(void*, void*);
    using Dispose = int(__stdcall*)(void*);
    using Shutdown = void(__stdcall*)(ULONG_PTR);
    FromFile from_file = nullptr; Size width = nullptr, height = nullptr; Lock lock = nullptr; Unlock unlock = nullptr;
    Dispose dispose = nullptr; Shutdown shutdown = nullptr;
    ULONG_PTR token = 0;
    bool tried = false;
    bool ready() {
        if (tried) return token != 0;
        tried = true;
        HMODULE const m = LoadLibraryA("gdiplus.dll");
        if (!m) return false;
        auto get = [&](char const* n) { return reinterpret_cast<void*>(GetProcAddress(m, n)); };
        auto const start = reinterpret_cast<Startup>(get("GdiplusStartup"));
        from_file = reinterpret_cast<FromFile>(get("GdipCreateBitmapFromFile"));
        width = reinterpret_cast<Size>(get("GdipGetImageWidth")); height = reinterpret_cast<Size>(get("GdipGetImageHeight"));
        lock = reinterpret_cast<Lock>(get("GdipBitmapLockBits")); unlock = reinterpret_cast<Unlock>(get("GdipBitmapUnlockBits"));
        dispose = reinterpret_cast<Dispose>(get("GdipDisposeImage")); shutdown = reinterpret_cast<Shutdown>(get("GdiplusShutdown"));
        if (!start || !from_file || !width || !height || !lock || !unlock || !dispose || !shutdown) return false;
        struct { UINT32 version; void* debug; BOOL no_thread, no_codecs; } const in {1, nullptr, FALSE, FALSE};
        if (start(&token, &in, nullptr) != 0) token = 0;
        return token != 0;
    }
    void stop() { if (token) shutdown(token); token = 0; tried = false; }
} g_gdiplus;

constexpr UINT kMaxPicture = 1024;
// a picture file as plain BGRA rows; the caller frees it
DWORD* read_picture(char const* file, UINT& w, UINT& h) {
    wchar_t wide[220] {};
    if (!MultiByteToWideChar(CP_ACP, 0, file, -1, wide, 219)) return nullptr;
    DWORD* out = nullptr;
    auto room = [&]() { return static_cast<DWORD*>(HeapAlloc(GetProcessHeap(), HEAP_ZERO_MEMORY, static_cast<SIZE_T>(w) * h * 4)); };
    // the game's icons are 32-bit BMP files with see-through parts, which GDI+ would leave out: read here
    HANDLE const f = CreateFileW(wide, GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr, OPEN_EXISTING, 0, nullptr);
    if (f == INVALID_HANDLE_VALUE) return nullptr;
    unsigned char head[54] {};
    DWORD got = 0;
    if (ReadFile(f, head, sizeof(head), &got, nullptr) && got == sizeof(head) && head[0] == 'B' && head[1] == 'M') {
        auto at32 = [&](int o) { std::uint32_t v; std::memcpy(&v, head + o, 4); return v; };
        std::int32_t const bw = static_cast<std::int32_t>(at32(18)), bh = static_cast<std::int32_t>(at32(22));
        std::uint16_t bits = 0; std::memcpy(&bits, head + 28, 2);
        std::uint32_t const how = at32(30), start = at32(10);
        std::int64_t const tall = bh < 0 ? -static_cast<std::int64_t>(bh) : bh;
        if (bits == 32 && (how == 0 || how == 3) && bw > 0 && bw <= static_cast<int>(kMaxPicture) && tall > 0 && tall <= kMaxPicture) {
            w = static_cast<UINT>(bw); h = static_cast<UINT>(tall);
            out = room();
            bool ok = out && SetFilePointer(f, static_cast<LONG>(start), nullptr, FILE_BEGIN) == start;
            for (UINT y = 0; ok && y < h; ++y) {
                DWORD* const row = out + (bh > 0 ? h - 1 - y : y) * w;
                ok = ReadFile(f, row, w * 4, &got, nullptr) && got == w * 4;
            }
            if (out && !ok) { HeapFree(GetProcessHeap(), 0, out); out = nullptr; }
            if (out) {
                bool any = false;
                for (UINT i = 0; i < w * h && !any; ++i) any = (out[i] >> 24) != 0;
                if (!any) for (UINT i = 0; i < w * h; ++i) out[i] |= 0xFF000000u;
            }
            CloseHandle(f);
            return out;
        }
    }
    CloseHandle(f);
    if (!g_gdiplus.ready()) return nullptr;
    void* bmp = nullptr;
    if (g_gdiplus.from_file(wide, &bmp) != 0 || !bmp) return nullptr;
    struct { UINT width, height; INT stride; INT format; void* scan0; UINT_PTR reserved; } data {};
    if (g_gdiplus.width(bmp, &w) == 0 && g_gdiplus.height(bmp, &h) == 0 && w > 0 && h > 0 && w <= kMaxPicture && h <= kMaxPicture) {
        INT const all[4] = {0, 0, static_cast<INT>(w), static_cast<INT>(h)};
        if (g_gdiplus.lock(bmp, all, 1, 0x26200A, &data) == 0) {                 // reading, 32-bit ARGB
            out = room();
            if (out) for (UINT y = 0; y < h; ++y) std::memcpy(out + y * w, static_cast<unsigned char*>(data.scan0) + static_cast<std::ptrdiff_t>(y) * data.stride, w * 4);
            g_gdiplus.unlock(bmp, &data);
        }
    }
    g_gdiplus.dispose(bmp);
    return out;
}

void picture_load(IDirect3DDevice8* dev, Picture& p) {
    UINT w = 0, h = 0;
    DWORD* px = read_picture(p.file, w, h);
    if (!px) return;
    UINT tw = 1, th = 1, levels = 1;
    while (tw < w) tw *= 2;
    while (th < h) th *= 2;
    for (UINT a = tw > th ? tw : th; a > 1; a /= 2) ++levels;
    auto* now = static_cast<DWORD*>(HeapAlloc(GetProcessHeap(), 0, static_cast<SIZE_T>(tw) * th * 4));
    IDirect3DTexture8* tex = nullptr;
    bool ok = now && SUCCEEDED(dev->CreateTexture(tw, th, levels, 0, D3DFMT_A8R8G8B8, D3DPOOL_MANAGED, &tex)) && tex;
    if (ok) {
        for (UINT y = 0; y < th; ++y) for (UINT x = 0; x < tw; ++x) {            // (its last row and column carried on, so its edge stays clean)
            DWORD const c = px[(y < h ? y : h - 1) * w + (x < w ? x : w - 1)], a = c >> 24;
            auto m = [&](int s2) { return ((c >> s2 & 255) * a + 127) / 255 << s2; };
            now[y * tw + x] = a << 24 | m(16) | m(8) | m(0);
        }
        UINT cw = tw, ch = th;
        for (UINT l = 0; l < levels && ok; ++l) {                                // smaller and smaller copies, so far away it stays smooth
            D3DLOCKED_RECT lr {};
            ok = SUCCEEDED(tex->LockRect(l, &lr, nullptr, 0)) && lr.pBits;
            if (!ok) break;
            for (UINT y = 0; y < ch; ++y) std::memcpy(static_cast<unsigned char*>(lr.pBits) + y * lr.Pitch, now + y * cw, cw * 4);
            tex->UnlockRect(l);
            UINT const nw = cw > 1 ? cw / 2 : 1, nh = ch > 1 ? ch / 2 : 1;
            for (UINT y = 0; y < nh; ++y) for (UINT x = 0; x < nw; ++x) {
                UINT const x0 = cw > 1 ? x * 2 : 0, x1 = cw > 1 ? x0 + 1 : 0, y0 = ch > 1 ? y * 2 : 0, y1 = ch > 1 ? y0 + 1 : 0;
                DWORD const q[4] = {now[y0 * cw + x0], now[y0 * cw + x1], now[y1 * cw + x0], now[y1 * cw + x1]};
                DWORD r = 0;
                for (int s2 = 0; s2 < 32; s2 += 8) r |= ((q[0] >> s2 & 255) + (q[1] >> s2 & 255) + (q[2] >> s2 & 255) + (q[3] >> s2 & 255) + 2) / 4 << s2;
                now[y * nw + x] = r;
            }
            cw = nw; ch = nh;
        }
    }
    if (now) HeapFree(GetProcessHeap(), 0, now);
    HeapFree(GetProcessHeap(), 0, px);
    if (!ok) { if (tex) tex->Release(); return; }
    p.tex = tex; p.u = static_cast<float>(w) / tw; p.v = static_cast<float>(h) / th; p.aspect = static_cast<float>(w) / h;
}

Picture* picture(IDirect3DDevice8* dev, char const* file) {
    Picture* oldest = &g_pictures[0];
    for (Picture& p : g_pictures) {
        if (p.there && std::strcmp(p.file, file) == 0) {
            p.used = g_frame;
            if (!p.tex && g_frame - p.tried > 120) { p.tried = g_frame; picture_load(dev, p); }     // (not there before: looked for again later)
            return &p;
        }
        if (!p.there || (oldest->there && p.used < oldest->used)) oldest = &p;
    }
    static Picture none;
    if (oldest->there && oldest->used == g_frame) return &none;             // (all of them are in this very frame)
    if (oldest->tex) oldest->tex->Release();
    *oldest = Picture {};
    std::strcpy(oldest->file, file);                         // (220 long; what comes in is never longer)
    oldest->there = true; oldest->used = oldest->tried = g_frame;
    picture_load(dev, *oldest);
    return oldest;
}

// a name, in steps of a tenth of its size, with an edge to match
void named(Item& i, Plate const& p, float em) {
    i.words = i.bold = true;
    std::memset(i.text, 0, sizeof(i.text));
    std::memcpy(i.text, p.name, sizeof(p.name));
    std::memcpy(i.font, p.font, sizeof(i.font));
    i.em = static_cast<float>(a_step(em));
    i.edge = (std::fmax(1.3f, i.em * 0.10f) - 0.3f) / 0.55f;
}
int g_new_names = 0;         // made in this frame
// soft: a name in the crowd. Only a few new ones a frame; until its turn comes, the same name in another size does
Letters* words(IDirect3DDevice8* dev, Item const& i, bool soft = false) {
    int const em = static_cast<int>(i.em + 0.5f);
    Words* oldest = &g_words[0];
    for (Words& w : g_words) {
        if (w.there && w.l.em == em && w.bold == i.bold && w.edge == i.edge && std::strcmp(w.text, i.text) == 0 && std::strcmp(w.font, i.font) == 0) { w.l.used = g_frame; return &w.l; }
        if (!w.there || (oldest->there && w.l.used < oldest->l.used)) oldest = &w;
    }
    if (soft && ++g_new_names > 3) {
        for (Words& w : g_words) if (w.there && w.bold == i.bold && std::strcmp(w.text, i.text) == 0 && std::strcmp(w.font, i.font) == 0) { w.l.used = g_frame; return &w.l; }
        return nullptr;
    }
    if (oldest->there && oldest->l.used == g_frame) return nullptr;
    if (oldest->l.tex) oldest->l.tex->Release();
    *oldest = Words {};
    if (!letters_make(dev, oldest->l, em, i.text, i.font, i.bold, i.edge > 0 ? i.edge * 0.55f + 0.3f : 0.01f)) return nullptr;
    std::memcpy(oldest->text, i.text, sizeof(i.text)); std::memcpy(oldest->font, i.font, sizeof(i.font));
    oldest->bold = i.bold; oldest->edge = i.edge; oldest->there = true; oldest->l.used = g_frame;
    return &oldest->l;
}

void items_free() {
    for (Picture& p : g_pictures) { if (p.tex) p.tex->Release(); p = Picture {}; }
    for (Words& w : g_words) { if (w.l.tex) w.l.tex->Release(); w = Words {}; }
    g_item_count = 0;
}

void items_ready(IDirect3DDevice8* dev) {
    for (int n = 0; n < g_item_count; ++n) {
        Item& i = g_items[n];
        i.tex = nullptr;
        if (i.words) {
            Letters* l = words(dev, i);
            if (!l) { i.a = 0; continue; }
            i.tex = l->tex;
            i.u = static_cast<float>(l->w) / l->tw; i.v = static_cast<float>(l->h) / l->th;
            i.w = static_cast<float>(l->w); i.h = static_cast<float>(l->h);
        } else if (i.text[0]) {
            Picture* p = picture(dev, i.text);
            if (!p->tex) { i.a = 0; continue; }
            i.tex = p->tex; i.u = p->u; i.v = p->v;
        }
    }
}

// ---------------------------------------------------------------- the device's settings: every one touched is read first, then put back
struct Setting { DWORD what; DWORD want; DWORD was; };
Setting g_rs[] = {
    {D3DRS_ZENABLE, D3DZB_TRUE, 0}, {D3DRS_ZWRITEENABLE, FALSE, 0}, {D3DRS_ZFUNC, D3DCMP_LESSEQUAL, 0}, {D3DRS_ALPHATESTENABLE, FALSE, 0},
    {D3DRS_ALPHABLENDENABLE, TRUE, 0}, {D3DRS_SRCBLEND, D3DBLEND_SRCALPHA, 0}, {D3DRS_DESTBLEND, D3DBLEND_INVSRCALPHA, 0},
    {D3DRS_BLENDOP, D3DBLENDOP_ADD, 0}, {D3DRS_CULLMODE, D3DCULL_NONE, 0}, {D3DRS_FOGENABLE, FALSE, 0}, {D3DRS_LIGHTING, FALSE, 0},
    {D3DRS_STENCILENABLE, FALSE, 0}, {D3DRS_SHADEMODE, D3DSHADE_GOURAUD, 0}, {D3DRS_FILLMODE, D3DFILL_SOLID, 0},
    {D3DRS_SPECULARENABLE, FALSE, 0}, {D3DRS_COLORWRITEENABLE, 7, 0}, {D3DRS_ZBIAS, 0, 0}, {D3DRS_WRAP0, 0, 0}, {D3DRS_CLIPPING, TRUE, 0},
};
struct Stage { DWORD stage; D3DTEXTURESTAGESTATETYPE what; DWORD want; DWORD was; };
Stage g_ts[] = {
    {0, D3DTSS_COLOROP, D3DTOP_MODULATE, 0}, {0, D3DTSS_COLORARG1, D3DTA_TEXTURE, 0}, {0, D3DTSS_COLORARG2, D3DTA_DIFFUSE, 0},
    {0, D3DTSS_ALPHAOP, D3DTOP_MODULATE, 0}, {0, D3DTSS_ALPHAARG1, D3DTA_TEXTURE, 0}, {0, D3DTSS_ALPHAARG2, D3DTA_DIFFUSE, 0},
    {0, D3DTSS_MAGFILTER, D3DTEXF_LINEAR, 0}, {0, D3DTSS_MINFILTER, D3DTEXF_LINEAR, 0}, {0, D3DTSS_MIPFILTER, D3DTEXF_LINEAR, 0},
    {0, D3DTSS_ADDRESSU, D3DTADDRESS_CLAMP, 0}, {0, D3DTSS_ADDRESSV, D3DTADDRESS_CLAMP, 0}, {0, D3DTSS_TEXCOORDINDEX, 0, 0},
    {0, D3DTSS_TEXTURETRANSFORMFLAGS, D3DTTFF_DISABLE, 0}, {0, D3DTSS_RESULTARG, D3DTA_CURRENT, 0},
    {1, D3DTSS_COLOROP, D3DTOP_DISABLE, 0}, {1, D3DTSS_ALPHAOP, D3DTOP_DISABLE, 0},
};

struct Vertex { float x, y, z, rhw; DWORD color; float u, v; };
constexpr DWORD kVertex = D3DFVF_XYZRHW | D3DFVF_DIFFUSE | D3DFVF_TEX1;
constexpr int kMaxQuads = 420;
Vertex g_quads[kMaxQuads * 6];
int g_quad_count = 0;
float g_z = 0, g_rhw = 1;

DWORD pack(Rgb c, float a, float light = 1) {
    auto b = [](float v) { return static_cast<DWORD>(std::fmin(1.0f, std::fmax(0.0f, v)) * 255 + 0.5f); };
    return (b(a) << 24) | (b(c.r * light) << 16) | (b(c.g * light) << 8) | b(c.b * light);
}

DWORD weighed(Rgb c, float a, float light = 1) { return pack(Rgb {c.r * a, c.g * a, c.b * a}, a, light); }

void quad(float x, float y, float w, float h, DWORD top, DWORD bottom, float u = 0, float v = 0) {
    if (g_quad_count >= kMaxQuads || w <= 0 || h <= 0) return;
    float const l = x - 0.5f, t = y - 0.5f, r = l + w, b = t + h;       // (this Direct3D counts from the middle of a pixel)
    Vertex const a {l, t, g_z, g_rhw, top, 0, 0}, c {r, t, g_z, g_rhw, top, u, 0}, d {l, b, g_z, g_rhw, bottom, 0, v}, e {r, b, g_z, g_rhw, bottom, u, v};
    Vertex* o = g_quads + g_quad_count++ * 6;
    o[0] = a; o[1] = c; o[2] = d; o[3] = d; o[4] = c; o[5] = e;
}

void build(Plate const& p, Shown& g_shown, Letters const& l, float cx, float cy, float s, float k, float a) {
    g_quad_count = 0;
    // the name: the top of its capitals just over the point, as the game has it
    float const em = p.em * s * k, f = em / l.em;
    float const w = l.w * f, h = l.h * f, base = p.stands ? cy + k : cy - 3 * k + l.cap * f, cap_top = base - l.cap * f;
    quad(cx - w / 2, base - l.base * f, w, h, weighed(p.text, a), weighed(p.text, a, 0.90f), static_cast<float>(l.w) / l.tw, static_cast<float>(l.h) / l.th);
    // its HP bar: whole pixels high, so its lines stay clean
    float const e = std::fmax(1.0f, std::floor(s * k + 0.5f)), bh = std::fmax(3.0f, std::floor(p.bar_h * s * k + 0.5f));
    float const bw = std::floor(p.bar_w * s * k + 0.5f), bx = std::floor(cx - bw / 2 + 0.5f), by = std::floor(base + em * 0.34f + e + 0.5f);
    quad(bx - e, by - e, bw + 2 * e, bh + 2 * e, pack(p.edge, a * 0.92f), pack(p.edge, a * 0.92f, 0.7f));
    quad(bx, by, bw, bh, pack(Rgb {0.07f, 0.07f, 0.09f}, a * 0.9f), pack(Rgb {0.13f, 0.13f, 0.16f}, a * 0.9f));
    float const fw = p.hp > 0 ? std::fmax(1.0f, bw * p.hp) : 0, lw = bw * p.lag;
    if (lw > fw) quad(bx + fw, by, lw - fw, bh, pack(Rgb {1, 0.92f, 0.88f}, a * 0.9f), pack(Rgb {1, 0.92f, 0.88f}, a * 0.9f, 0.85f));
    float const up = std::floor(bh * 0.45f + 0.5f);
    Rgb const hi {p.fill.r + (1 - p.fill.r) * 0.35f, p.fill.g + (1 - p.fill.g) * 0.35f, p.fill.b + (1 - p.fill.b) * 0.35f};
    quad(bx, by, fw, up, pack(hi, a), pack(p.fill, a));
    quad(bx, by + up, fw, bh - up, pack(p.fill, a), pack(p.fill, a, 0.72f));
    g_shown.ax = cx; g_shown.ay = cy; g_shown.bx = bx; g_shown.by = by; g_shown.bw = bw; g_shown.bh = bh; g_shown.s = s;
    g_shown.x = cx; g_shown.top = cap_top; g_shown.bottom = by + bh + e;
    g_shown.w = std::fmax(w - 2 * l.pad * f, bw + 2 * e);
}

// the list, drawn in order: boxes that follow each other go together
bool items_draw(IDirect3DDevice8* dev, DWORD id, float cx, float cy, float a) {
    bool ok = true;
    int n = 0;
    while (n < g_item_count) {
        if (g_items[n].id != id) { ++n; continue; }
        g_quad_count = 0;
        IDirect3DTexture8* const tex = g_items[n].tex;
        while (n < g_item_count && g_items[n].tex == tex && g_items[n].id == id && g_quad_count < kMaxQuads) {
            Item const& i = g_items[n++];
            if (i.a <= 0) continue;
            DWORD const c = weighed(i.c, i.a * a);
            float const x = cx + i.x, y = cy + i.y;
            if (std::fabs(x) > 8000 || std::fabs(y) > 8000) continue;
            quad(std::floor(x + 0.5f), std::floor(y + 0.5f), i.w, i.h, c, c, i.u, i.v);
        }
        if (g_quad_count == 0) continue;
        dev->SetTexture(0, tex);
        dev->SetTextureStageState(0, D3DTSS_COLOROP, tex ? D3DTOP_MODULATE : D3DTOP_SELECTARG2);
        dev->SetTextureStageState(0, D3DTSS_ALPHAOP, tex ? D3DTOP_MODULATE : D3DTOP_SELECTARG2);
        ok = SUCCEEDED(dev->DrawPrimitiveUP(D3DPT_TRIANGLELIST, g_quad_count * 2, g_quads, sizeof(Vertex))) && ok;
    }
    return ok;
}

// a picture laid over the background's oval, fading out to its edge. uv: the part of it to show
void oval(float x, float y, float w, float h, float u0, float v0, float u1, float v1, Rgb c, float cover, bool square) {
    constexpr int X = 12, Y = 8;
    static float mask[Y + 1][X + 1][2];
    static bool ready = false;
    if (!ready) {
        for (int j = 0; j <= Y; ++j) for (int i = 0; i <= X; ++i) {
            float const a = std::fabs(i * 2.0f / X - 1), b = std::fabs(j * 2.0f / Y - 1);
            mask[j][i][0] = 1 - step2(0.42f, 1.0f, std::sqrt(a * a + b * b));
            mask[j][i][1] = 1 - step2(0.58f, 1.0f, std::pow(a * a * a + b * b * b, 1.0f / 3));
        }
        ready = true;
    }
    g_quad_count = 0;
    auto point = [&](int i, int j) {
        float const fx = static_cast<float>(i) / X, fy = static_cast<float>(j) / Y, m = mask[j][i][square ? 1 : 0];
        return Vertex {x + w * fx - 0.5f, y + h * fy - 0.5f, g_z, g_rhw, pack(Rgb {c.r * m, c.g * m, c.b * m}, cover * m), u0 + (u1 - u0) * fx, v0 + (v1 - v0) * fy};
    };
    for (int j = 0; j < Y; ++j) for (int i = 0; i < X; ++i) {
        Vertex* o = g_quads + g_quad_count++ * 6;
        o[0] = point(i, j); o[1] = point(i + 1, j); o[2] = point(i, j + 1); o[3] = o[2]; o[4] = o[1]; o[5] = point(i + 1, j + 1);
    }
}

// one turned picture: middle, half its width and height, angle, and a flattening (the magic circle lies down)
void turned(float x, float y, float hw, float hh, float an, float flat, int cell, DWORD c) {
    if (g_quad_count >= kMaxQuads) return;
    float const ca = std::cos(an), sa = std::sin(an);
    float const u0 = cell < 0 ? 0 : (cell % 4) * 0.25f, v0 = cell < 0 ? 0 : (cell / 4) * 0.25f, du = cell < 0 ? 1.0f : 0.25f;
    auto p = [&](float i, float j) { float const a = i * hw, b = j * hh; return Vertex {x + a * ca - b * sa - 0.5f, y + (a * sa + b * ca) * flat - 0.5f, g_z, g_rhw, c, u0 + (i * 0.5f + 0.5f) * du, v0 + (j * 0.5f + 0.5f) * du}; };
    Vertex* o = g_quads + g_quad_count++ * 6;
    o[0] = p(-1, -1); o[1] = p(1, -1); o[2] = p(-1, 1); o[3] = o[2]; o[4] = o[1]; o[5] = p(1, 1);
}

struct Flying { int is, count; float size, vary, vx, vy, sway, spin, flutter, twinkle, bright, cover; Rgb a, b; };
Flying const kFlying[] = {
    {},
    {IS_FLAKE, 34, 0.050f, 0.6f, 0.05f, 0.20f, 0.05f, 0.6f, 0, 0, 0.95f, 0.6f, {0.86f, 0.94f, 1}, {1, 1, 1}},                         // 1 snow
    {IS_PETAL, 26, 0.060f, 0.5f, 0.13f, 0.13f, 0.08f, 1.2f, 1.7f, 0, 1, 1, {1, 0.72f, 0.82f}, {1, 0.90f, 0.94f}},                       // 2 petals
    {IS_LEAF, 20, 0.078f, 0.5f, 0.11f, 0.17f, 0.10f, 1.0f, 1.4f, 0, 1, 1, {0.93f, 0.50f, 0.13f}, {0.80f, 0.20f, 0.10f}},                 // 3 leaves
    {IS_STREAK, 46, 0.120f, 0.5f, 0.16f, 1.55f, 0, 0, 0, 0, 0.55f, 0.2f, {0.62f, 0.76f, 0.95f}, {0.80f, 0.90f, 1}},                       // 4 rain
    {IS_BUBBLE, 24, 0.055f, 0.8f, 0, -0.17f, 0.06f, 0, 0, 0, 0.85f, 0.25f, {0.70f, 0.95f, 1}, {0.90f, 1, 1}},                               // 5 bubbles
    {IS_DOT, 34, 0.034f, 0.8f, 0.05f, -0.28f, 0.10f, 0, 0, 2.6f, 1.2f, 0.1f, {1, 0.50f, 0.12f}, {1, 0.82f, 0.38f}},                          // 6 embers
    {IS_DOT, 18, 0.062f, 0.5f, 0.02f, -0.02f, 0.22f, 0, 0, 1.5f, 1.2f, 0.1f, {0.72f, 1, 0.32f}, {1, 0.95f, 0.45f}},                          // 7 fireflies
    {IS_COIN, 20, 0.056f, 0.35f, 0, 0.34f, 0.02f, 0.3f, 3.4f, 0, 1, 1, {1, 0.80f, 0.28f}, {1, 0.90f, 0.52f}},                             // 8 gil
    {IS_SHARD, 16, 0.095f, 0.8f, 0.01f, -0.05f, 0.04f, 0.25f, 0, 0.7f, 0.95f, 0.7f, {0.45f, 0.78f, 1}, {0.88f, 0.70f, 1}},                 // 9 crystals
    {IS_STREAK, 9, 0.260f, 0.5f, 1.05f, 0.75f, 0, 0, 0, 0, 1.1f, 0.1f, {0.80f, 0.88f, 1}, {1, 0.92f, 0.78f}},                              // 10 shooting stars
    {IS_DOT, 26, 0.034f, 0.7f, 0.03f, -0.045f, 0.09f, 0, 0, 1.3f, 0.9f, 0.05f, {1, 0.94f, 0.76f}, {1, 1, 0.94f}},                          // 11 motes
    {IS_FEATHER, 13, 0.095f, 0.4f, 0.04f, 0.10f, 0.13f, 0.8f, 0.8f, 0, 1, 1, {0.96f, 0.97f, 1}, {1, 0.96f, 0.86f}},                        // 12 feathers
    {IS_DOT, 34, 0.030f, 0.9f, 0.02f, -0.12f, 0.08f, 0, 0, 2.0f, 1.1f, 0.1f, {1, 0.22f, 0.20f}, {1, 0.60f, 0.42f}},                          // 13 red motes
    {IS_STAR, 22, 0.080f, 0.8f, 0.01f, -0.02f, 0.03f, 0.2f, 0, 1.9f, 1.1f, 0.05f, {0.86f, 0.94f, 1}, {1, 0.95f, 0.85f}},                    // 14 glitter
    {IS_DOT, 30, 0.026f, 0.8f, 0.42f, 0.03f, 0.05f, 0, 0, 1.2f, 0.9f, 0.3f, {0.95f, 0.80f, 0.52f}, {1, 0.92f, 0.70f}},                       // 15 blown sand
};
constexpr int kFlyingCount = static_cast<int>(sizeof(kFlying) / sizeof(kFlying[0]));

void flying(Flying const& f, float x, float y, float w, float h, float t, float e) {
    g_quad_count = 0;
    float const lean = f.vx != 0 || f.vy != 0 ? std::atan2(-f.vx * w, f.vy * h) : 0;
    for (int n = 0; n < f.count; ++n) {
        unsigned const i = static_cast<unsigned>(n);
        float const r1 = rnd(i, 11), r2 = rnd(i, 23), r3 = rnd(i, 37), r4 = rnd(i, 41), near_ = 1 - f.vary * r3;       // near ones are bigger and quicker
        auto wrap = [](float v) { return v - static_cast<float>(ifloor(v)); };
        float const px = wrap(r1 + f.vx * t * 0.5f * near_) * 2 - 1 + f.sway * std::sin(t * (0.7f + r4) + r2 * 6.28f), py = wrap(r2 + f.vy * t * 0.5f * near_) * 2 - 1 + f.sway * 0.6f * std::cos(t * (0.5f + r3) + r1 * 6.28f);
        float const d = std::sqrt(px * px + py * py);
        float a = (1 - step2(0.55f, 1.0f, d)) * e * (0.55f + 0.45f * near_);
        if (f.twinkle > 0) { float const tw = 0.5f + 0.5f * std::sin(t * f.twinkle * (0.7f + r4) + r3 * 40); a *= 0.15f + 0.85f * tw * tw; }
        if (a < 0.01f) continue;
        float const s = f.size * near_ * h, an = f.is == IS_STREAK ? lean : f.spin * t * (r4 - 0.3f) * 2 + r1 * 6.28f;
        float const flip = f.flutter > 0 ? 0.25f + 0.75f * std::fabs(std::cos(t * f.flutter * (0.7f + 0.6f * r3) + r2 * 6.28f)) : 1;
        Rgb const c {f.a.r + (f.b.r - f.a.r) * r4, f.a.g + (f.b.g - f.a.g) * r4, f.a.b + (f.b.b - f.a.b) * r4};
        float const l = a * f.bright;
        turned(x + (px * 0.5f + 0.5f) * w, y + (py * 0.5f + 0.5f) * h, s * flip, s, an, 1, f.is, pack(Rgb {c.r * l, c.g * l, c.b * l}, a * f.cover));
    }
}

Rgb const kRing[] = {{}, {0.35f, 0.70f, 1}, {1, 0.80f, 0.35f}, {1, 0.28f, 0.25f}, {0.45f, 1, 0.55f}, {0.80f, 0.45f, 1}};
constexpr int kRingCount = static_cast<int>(sizeof(kRing) / sizeof(kRing[0]));

// the pictures this frame needs, got ready before the device is touched
struct Shot { IDirect3DTexture8* tex = nullptr; float u = 1, v = 1, aspect = 1, weight = 0; } g_shots[4];
void shots_ready(IDirect3DDevice8* dev, float t) {
    for (Shot& s : g_shots) s = Shot {};
    Recipe const& r = g_fx_now;
    auto take = [&](Shot& s, char const* file, float weight) {
        if (weight < 0.004f) return;
        Picture const* p = picture(dev, file);
        if (p->tex) { s.tex = p->tex; s.u = p->u; s.v = p->v; s.aspect = p->aspect; s.weight = weight; }
    };
    if (r.mode == 1) take(g_shots[0], r.file, 1);
    else if (r.mode >= 2 && r.frames > 1) {                  // twice over, half a turn apart, so one is always at its best as the other starts again
        for (int k = 0; k < 2; ++k) {
            float p = t * 13.0f / r.frames + k * 0.5f;
            p -= static_cast<float>(ifloor(p));
            float const w = std::sin(p * 3.14159265f), at = p * (r.frames - 1);
            int const i = static_cast<int>(at);
            char file[220];
            std::snprintf(file, sizeof(file), "%s/%02d.png", r.file, i);
            take(g_shots[k * 2], file, w * w * (1 - (at - i)));
            std::snprintf(file, sizeof(file), "%s/%02d.png", r.file, i + 1 < r.frames ? i + 1 : i);
            take(g_shots[k * 2 + 1], file, w * w * (at - i));
        }
    }
}

bool back_draw(IDirect3DDevice8* dev, float cx, float mid, float bw, float bh, float e) {
    bool ok = true;
    Recipe const& r = g_fx_now;
    float const t = static_cast<float>(std::fmod(g_fx_t, 3600.0)) + 20, x = cx - bw / 2, y = mid - bh / 2;
    auto put = [&](IDirect3DTexture8* tex) {
        if (g_quad_count == 0) return;
        dev->SetTexture(0, tex);
        dev->SetTextureStageState(0, D3DTSS_COLOROP, tex ? D3DTOP_MODULATE : D3DTOP_SELECTARG2);
        dev->SetTextureStageState(0, D3DTSS_ALPHAOP, tex ? D3DTOP_MODULATE : D3DTOP_SELECTARG2);
        ok = SUCCEEDED(dev->DrawPrimitiveUP(D3DPT_TRIANGLELIST, g_quad_count * 2, g_quads, sizeof(Vertex))) && ok;
    };
    if (r.mode == 1 && g_shots[0].tex) {                     // a place: the view drifts over it slowly
        Shot const& s = g_shots[0];
        float const uw = 0.84f + 0.05f * std::sin(t * 0.09f), vh = std::fmin(0.9f, uw * s.aspect * bh / bw);
        float const u0 = 0.5f - uw / 2 + (0.5f - uw / 2) * 0.9f * std::sin(t * 0.13f), v0 = sat(0.42f - vh / 2 + 0.03f * std::sin(t * 0.17f));
        float const l = e * 0.86f;
        oval(x, y, bw, bh, u0 * s.u, v0 * s.v, (u0 + uw) * s.u, std::fmin(1.0f, v0 + vh) * s.v, Rgb {l, l, l}, e * 0.94f, true);
        put(s.tex);
    } else if (r.mode >= 2) {
        oval(x, y, bw, bh, 0, 0, 1, 1, Rgb {0, 0, 0}, e * 0.34f, false);
        put(nullptr);
        for (Shot const& s : g_shots) if (s.tex) {
            float const most = r.mode == 3 ? 0.68f : 1.0f, uc = r.mode == 3 ? 0.61f : 0.5f;       // 3: the picture is cut off at its left, so only the rest of it
            float const uw = std::fmin(most, bw / bh / s.aspect), vh = std::fmin(1.0f, uw * s.aspect * bh / bw), l = e * s.weight;
            oval(x, y, bw, bh, (uc - uw / 2) * s.u, (0.5f - vh / 2) * s.v, (uc + uw / 2) * s.u, (0.5f + vh / 2) * s.v, Rgb {l, l, l}, l, true);
            put(s.tex);
        }
    }
    if (r.fx && g_fx_tex) {
        g_quad_count = 0;
        DWORD const c = pack(Rgb {e, e, e}, r.mode ? e * 0.45f : e);
        quad(x, y, bw, bh, c, c, 1, 1);
        put(g_fx_tex);
    }
    if (r.ring > 0 && r.ring < kRingCount && g_ring_tex) {
        Rgb const c = kRing[r.ring];
        float const pulse = 0.80f + 0.20f * std::sin(t * 1.7f), l = e * pulse, l2 = e * 0.75f;
        g_quad_count = 0;
        turned(cx, mid + bh * 0.05f, bw * 0.47f, bw * 0.47f, t * 0.30f, bh / bw * 0.92f, -1, pack(Rgb {c.r * l, c.g * l, c.b * l}, l));
        turned(cx, mid + bh * 0.05f, bw * 0.27f, bw * 0.27f, -t * 0.55f, bh / bw * 0.92f, -1, pack(Rgb {c.r * l2, c.g * l2, c.b * l2}, l2));
        put(g_ring_tex);
    }
    if (r.parts > 0 && r.parts < kFlyingCount && g_parts_tex) { flying(kFlying[r.parts], x, y, bw, bh, t, e); put(g_parts_tex); }
    return ok;
}

bool refuse(char const* why) {
    g_bad = true;
    std::snprintf(g_status, sizeof(g_status), "%s", why);
    return false;
}

struct Spot { Plate const* p = nullptr; Shown* sh = nullptr; Letters* l = nullptr; float cx = 0, cy = 0, s = 1, z = 0, rhw = 1, depth = 0; };

// The game's own camera, for the scenes that come by with another one set (or none). Where it's kept, and that it's what the world is drawn with, is from Genoxd's ffxi_world_draw
// (Copyright (c) 2026 Genoxd, https://github.com/genoxd/ffxi_world_draw). Only read. Anything that doesn't look like a camera there: it's left alone, and all is as it was without.
struct GameCamera { bool looked = false; std::uintptr_t at = 0; DWORD read = 0, same = 0, other = 0, used = 0; } g_cam;
bool a_camera(D3DMATRIX const& v, D3DMATRIX const& p) {
    for (int i = 0; i < 4; ++i) for (int j = 0; j < 4; ++j) if (!std::isfinite(v.m[i][j]) || !std::isfinite(p.m[i][j])) return false;
    for (int i = 0; i < 3; ++i) { float const l = v.m[i][0] * v.m[i][0] + v.m[i][1] * v.m[i][1] + v.m[i][2] * v.m[i][2]; if (std::fabs(l - 1) > 0.02f || std::fabs(v.m[i][3]) > 0.001f) return false; }
    float const far_ = std::fabs(v.m[3][0]) + std::fabs(v.m[3][1]) + std::fabs(v.m[3][2]);
    return far_ > 0.001f && far_ < 1e5f && std::fabs(v.m[3][3] - 1) < 0.001f && std::fabs(p.m[3][3]) < 0.0001f && std::fabs(std::fabs(p.m[2][3]) - 1) < 0.01f && std::fabs(p.m[0][0]) > 0.05f && std::fabs(p.m[1][1]) > 0.05f && std::fabs(p.m[1][1]) < 100;
}
bool game_camera(D3DMATRIX& v, D3DMATRIX& p) {
    if (!g_cam.looked) {
        g_cam.looked = true;
        static unsigned char const pattern[] = {0xA1, 0, 0, 0, 0, 0x85, 0xC0, 0x74, 0x0C, 0x8B, 0x88, 0xF8, 0x02, 0, 0, 0x89, 0x88, 0xF4, 0x02, 0, 0, 0xE8, 0, 0, 0, 0, 0xE8, 0, 0, 0, 0, 0x8B, 0x0D, 0, 0, 0, 0, 0x50, 0x6A, 0x03, 0xE8};
        std::uintptr_t const hit = scan_module("FFXiMain.dll", pattern, "x????xxxxxxxxxxxxxxxxx????x????xx????xxxx", sizeof(pattern));
        std::uint32_t at = 0; if (hit) std::memcpy(&at, reinterpret_cast<void const*>(hit + 1), sizeof(at));
        if (at && span_readable(at, sizeof(at))) g_cam.at = at;
    }
    if (!g_cam.at) return false;
    std::uint32_t c = 0; std::memcpy(&c, reinterpret_cast<void const*>(g_cam.at), sizeof(c));
    if (!c || !span_readable(c + 0x94, 0x100)) return false;
    std::memcpy(&v, reinterpret_cast<void const*>(static_cast<std::uintptr_t>(c) + 0x94), sizeof(v)); std::memcpy(&p, reinterpret_cast<void const*>(static_cast<std::uintptr_t>(c) + 0x154), sizeof(p));
    if (!a_camera(v, p)) return false;
    ++g_cam.read; return true;
}
bool alike(D3DMATRIX const& a, D3DMATRIX const& b) { for (int i = 0; i < 4; ++i) for (int j = 0; j < 4; ++j) if (!(std::fabs(a.m[i][j] - b.m[i][j]) < 0.002f + 0.00001f * std::fabs(b.m[i][j]))) return false; return true; }

bool draw_plates(IDirect3DDevice8* dev) {
    if (dev->TestCooperativeLevel() != D3D_OK) { ++g_missed[0]; return false; }          // the window is being changed: next time
    D3DVIEWPORT8 vp {};
    D3DMATRIX view {}, proj {};
    if (FAILED(dev->GetViewport(&vp)) || FAILED(dev->GetTransform(D3DTS_VIEW, &view)) || FAILED(dev->GetTransform(D3DTS_PROJECTION, &proj)))
        return refuse("the camera can't be read");
    if (vp.Width < 64 || vp.Height < 64) return false;
    double const now_s = seconds();
    D3DVIEWPORT8 const vp_was = vp;
    D3DMATRIX own_view {}, own_proj {}; bool const own = game_camera(own_view, own_proj);
    bool const flat = std::fabs(proj.m[2][3]) < 0.0001f || (own && !a_camera(view, proj));      // (none, or one that's only for a model or the sky)
    if (own && !flat) { if (alike(view, own_view) && alike(proj, own_proj)) ++g_cam.same; else ++g_cam.other; }
    // (only for the same view: a picture the game makes on the side has another size)
    bool const lately = (now_s - g_camera.when < kMoment || (own && g_camera.when > 0)) && g_camera.vp.Width == vp.Width && g_camera.vp.Height == vp.Height;
    bool lent = false;
    auto lend = [&]() { view = own ? own_view : g_camera.view; proj = own ? own_proj : g_camera.proj; vp = g_camera.vp; lent = true; };
    if (flat) { if (!lately) { ++g_missed[2]; return false; } lend(); }
    float const k = vp.Height / 1080.0f;

    // where each one is; the far ones are drawn first, your target last
    static Spot spots[kOthers + 3];
    static Shown nowhere;                                            // (an arrow isn't asked where it is)
    int n = 0;
    auto place = [&](Plate const& p, Shown& sh) {
        Position at {};
        if (p.index == 0) return false;
        bool const kept = &sh != &nowhere;
        if (target_point(p, at)) { if (kept) { sh.at = at; sh.at_when = now_s; sh.at_id = p.id; } }
        else if (kept && sh.at_id == p.id && now_s - sh.at_when < kMoment) { at = sh.at; ++g_missed[3]; }
        else return false;
        float const world[4] = {at.east, at.height, at.north, 1};
        float eye[4] {}, clip[4] {};
        for (int c = 0; c < 4; ++c) for (int r = 0; r < 4; ++r) eye[c] += world[r] * view.m[r][c];
        for (int c = 0; c < 4; ++c) for (int r = 0; r < 4; ++r) clip[c] += eye[r] * proj.m[r][c];
        float const depth = clip[3];
        if (!std::isfinite(depth) || depth < 0.3f) return false;                                        // behind the camera
        float const nx = clip[0] / depth, ny = clip[1] / depth;
        if (!(std::fabs(nx) < 1.6f && std::fabs(ny) < 1.6f)) return false;                              // well off the screen
        // a little nearer than its middle, so its own horns and shoulders don't cover it, but walls do
        float const near_d = std::fmax(0.3f, depth - 0.8f - std::fmax(0.0f, p.up) * 0.75f);
        float const z = std::fmax(0.0f, std::fmin(1.0f, (proj.m[2][2] * near_d / proj.m[2][3] + proj.m[3][2]) / near_d));
        Spot& o = spots[n++];
        o.p = &p; o.sh = &sh; o.l = nullptr; o.depth = depth; o.rhw = 1.0f / depth;
        o.z = vp.MinZ + z * (vp.MaxZ - vp.MinZ);
        o.s = std::fmax(0.6f, std::fmin(3.0f, 12.0f / std::fmax(depth, 1.0f)));
        o.cx = vp.X + (nx + 1) * vp.Width * 0.5f; o.cy = vp.Y + (1 - ny) * vp.Height * 0.5f;
        return true;
    };
    for (int i = 0; i < g_other_n; ++i) place(g_others[i], g_shown_others[i]);
    if (n == 0 && !lent && lately && g_other_n > 0) {                 // nobody at all, and a moment ago there was: not this scene's camera
        D3DMATRIX const v = view, q = proj; D3DVIEWPORT8 const w = vp;
        lend();
        for (int i = 0; i < g_other_n; ++i) place(g_others[i], g_shown_others[i]);
        if (n == 0) { view = v; proj = q; vp = w; lent = false; }
    }
    for (int i = 1; i < n; ++i) for (int j = i; j > 0 && spots[j].depth > spots[j - 1].depth; --j) { Spot const t = spots[j]; spots[j] = spots[j - 1]; spots[j - 1] = t; }
    bool mine = place(g_plate, g_shown);
    if (n == 0 && !lent && lately && g_other_n == 0 && g_plate.index != 0) {
        D3DMATRIX const v = view, q = proj; D3DVIEWPORT8 const w = vp;
        lend();
        mine = place(g_plate, g_shown);
        if (n == 0) { view = v; proj = q; vp = w; lent = false; }
    }
    if (lent) { if (own) ++g_cam.used; else ++g_missed[1]; }
    else if (n > 0) { g_camera.view = view; g_camera.proj = proj; g_camera.vp = vp; g_camera.when = now_s; }
    int const names = n;
    for (Pointer& q : g_pointer) {
        Position at {};
        if (q.at.index == 0) { q.was = 0; continue; }
        if (g_arrow.file[0] && target_point(q.at, at)) q.there = g_frame;                                 // (off the screen counts as there)
        if (g_arrow.file[0]) place(q.at, nowhere);
    }
    if (n == 0) return false;

    // read everything first; if anything can't be, nothing is touched
    for (Setting& r : g_rs) if (FAILED(dev->GetRenderState(static_cast<D3DRENDERSTATETYPE>(r.what), &r.was))) return refuse("the device's settings can't be read");
    for (Stage& t : g_ts) if (FAILED(dev->GetTextureStageState(t.stage, t.what, &t.was))) return refuse("the device's texture settings can't be read");
    DWORD vs = 0, ps = 0;
    if (FAILED(dev->GetVertexShader(&vs)) || FAILED(dev->GetPixelShader(&ps))) return refuse("the device's shaders can't be read");
    bool const back = mine && fx_ready(dev);
    g_new_names = 0;
    for (int i = 0; i < names; ++i) {
        Spot& o = spots[i];
        float const em = o.p->em * o.s * k;
        if (o.p == &g_plate) {
            static Item mine_;
            named(mine_, *o.p, em);
            o.l = words(dev, mine_);
            if (!o.l) return refuse("the letters can't be made");
        } else {
            static Item i2;
            named(i2, *o.p, em);
            o.l = words(dev, i2, true);                                   // (none: left out this time)
        }
    }
    items_ready(dev);
    Picture const* sheet = g_arrow.file[0] ? picture(dev, g_arrow.file) : nullptr;
    if (sheet && !sheet->tex) { sheet = nullptr; for (Pointer& q : g_pointer) q.there = 0; }
    if (back) shots_ready(dev, static_cast<float>(std::fmod(g_fx_t, 3600.0)) + 20);
    IDirect3DBaseTexture8* tex = nullptr;
    IDirect3DVertexBuffer8* stream = nullptr;
    UINT stride = 0;
    if (FAILED(dev->GetTexture(0, &tex))) return refuse("the device's texture can't be read");
    if (FAILED(dev->GetStreamSource(0, &stream, &stride))) { if (tex) tex->Release(); return refuse("the device's stream can't be read"); }

    for (Setting const& r : g_rs) dev->SetRenderState(static_cast<D3DRENDERSTATETYPE>(r.what), r.want);
    for (Stage const& t : g_ts) dev->SetTextureStageState(t.stage, t.what, t.want);
    dev->SetPixelShader(0);
    dev->SetVertexShader(kVertex);
    if (lent) dev->SetViewport(&vp);

    bool ok = true;
    auto pass = [&](Spot const& o, float a, DWORD zfunc) {
        Plate const& p = *o.p;
        Shown& sh = *o.sh;
        bool const big = &p == &g_plate;
        build(p, sh, *o.l, o.cx, o.cy, o.s, k, a);
        dev->SetRenderState(D3DRS_ZFUNC, zfunc);
        if (big && back) {                                              // the living background: light added, what's behind covered a little
            float const e = g_fx_in * g_fx_in * (3 - 2 * g_fx_in) * g_fx_power * a;
            float const bw = std::fmax(sh.w, 60 * o.s * k) * 1.95f * g_back.size, bh = std::fmin(bw * 0.5f, (sh.bottom - sh.top) * 5.0f * g_back.size);
            float const mid = (sh.top + sh.bottom) * 0.5f - (g_fx_now.fx == FX_FLAMES && !g_fx_now.mode ? bh * 0.16f : 0);
            dev->SetRenderState(D3DRS_SRCBLEND, D3DBLEND_ONE);
            ok = back_draw(dev, o.cx, mid, bw, bh, e) && ok;
            build(p, sh, *o.l, o.cx, o.cy, o.s, k, a);                  // (the name and bar again: the layers used their room)
            dev->SetRenderState(D3DRS_SRCBLEND, D3DBLEND_SRCALPHA);
        }
        if (big && g_own_bar) {
            dev->SetTexture(0, nullptr);                                // the bar: plain colour
            dev->SetTextureStageState(0, D3DTSS_COLOROP, D3DTOP_SELECTARG2);
            dev->SetTextureStageState(0, D3DTSS_ALPHAOP, D3DTOP_SELECTARG2);
            ok = SUCCEEDED(dev->DrawPrimitiveUP(D3DPT_TRIANGLELIST, (g_quad_count - 1) * 2, g_quads + 6, sizeof(Vertex))) && ok;
        }
        dev->SetTexture(0, o.l->tex);                                   // the name
        dev->SetTextureStageState(0, D3DTSS_COLOROP, D3DTOP_MODULATE);
        dev->SetTextureStageState(0, D3DTSS_ALPHAOP, D3DTOP_MODULATE);
        dev->SetRenderState(D3DRS_SRCBLEND, D3DBLEND_ONE);
        ok = SUCCEEDED(dev->DrawPrimitiveUP(D3DPT_TRIANGLELIST, 2, g_quads, sizeof(Vertex))) && ok;
        ok = items_draw(dev, p.id, o.cx, o.cy, a) && ok;
        dev->SetRenderState(D3DRS_SRCBLEND, D3DBLEND_SRCALPHA);
    };
    for (int i = 0; i < names; ++i) {
        Spot const& o = spots[i];
        if (!o.l) continue;
        g_z = o.z; g_rhw = o.rhw;
        if (o.p->behind > 0.99f) pass(o, 1, D3DCMP_ALWAYS);
        else {
            if (o.p->behind > 0.01f) pass(o, o.p->behind, D3DCMP_GREATER);
            pass(o, 1, D3DCMP_LESSEQUAL);
        }
        Shown& sh = *o.sh;
        sh.depth = o.depth; sh.vw = static_cast<float>(vp.Width); sh.vh = static_cast<float>(vp.Height);
        sh.id = o.p->id; sh.frame = g_frame; sh.when = now_s;
    }

    // the arrows, over it all
    double const t_now = seconds();
    float const dt = static_cast<float>(std::fmin(0.1, std::fmax(0.0, t_now - g_arrow_t)));
    g_arrow_t = t_now;
    for (int i = names; sheet && i < n; ++i) {
        Spot const& o = spots[i];
        Pointer& q = o.p == &g_pointer[0].at ? g_pointer[0] : g_pointer[1];
        if (q.was != o.p->id) { q.was = o.p->id; q.born = 0; q.up_now = q.rise; q.pull = q.locked ? 1.0f : 0.0f; }
        q.born += dt;
        q.up_now += (q.rise - q.up_now) * std::fmin(1.0f, dt * 12);
        q.pull += ((q.locked ? 1.0f : 0.0f) - q.pull) * std::fmin(1.0f, dt * 8);
        q.turn += dt * g_arrow.fps * (1 + 1.2f * q.pull);                // locked on: it turns quicker, and sits closer
        if (q.turn > 100000) q.turn = 0;
        float const in = sat(q.born / 0.22f), ease = 1 - (1 - in) * (1 - in);
        float const near_ = std::fmin(o.s, 2.2f) * k, sz = g_arrow.size * near_ * (1 + 0.35f * (1 - ease));
        float const bob = g_arrow.bob * (1 - 0.55f * q.pull) * 3.2f * near_ * (1 + std::sin(static_cast<float>(std::fmod(t_now, 1000.0)) * (4.0f + 0.0f * q.pull)));
        float const y1 = o.cy - q.up_now - (5 - 2 * q.pull) * near_ - bob - (1 - ease) * 26 * near_ - g_arrow.dy * near_, xm = o.cx + g_arrow.dx * near_;
        int const f = static_cast<int>(q.turn) % g_arrow.frames;
        int const down = g_arrow.shine ? g_arrow.rows * 2 : g_arrow.rows;
        float const tall = sz * (sheet->aspect > 0 ? (static_cast<float>(g_arrow.cols) / down) / sheet->aspect : 1), hw = sz / 2;      // (a picture of your own keeps its shape)
        q.l = xm - hw; q.r = q.l + sz; q.b = y1; q.t = y1 - tall; q.k = near_; q.vw = static_cast<float>(vp.Width); q.vh = static_cast<float>(vp.Height); q.at_frame = g_frame;
        auto cell = [&](int row, DWORD c) {
            float const du = sheet->u / g_arrow.cols, dv = sheet->v / down, m = 0.004f;
            float const u0 = (f % g_arrow.cols + m) * du, u1 = (f % g_arrow.cols + 1 - m) * du, v0 = (row + m) * dv, v1 = (row + 1 - m) * dv;
            float const l = xm - hw - 0.5f, r = l + sz, b = y1 - 0.5f, tp = b - tall;
            Vertex const p0 {l, tp, o.z, o.rhw, c, u0, v0}, p1 {r, tp, o.z, o.rhw, c, u1, v0}, p2 {l, b, o.z, o.rhw, c, u0, v1}, p3 {r, b, o.z, o.rhw, c, u1, v1};
            g_quads[0] = p0; g_quads[1] = p1; g_quads[2] = p2; g_quads[3] = p2; g_quads[4] = p1; g_quads[5] = p3;
            ok = SUCCEEDED(dev->DrawPrimitiveUP(D3DPT_TRIANGLELIST, 2, g_quads, sizeof(Vertex))) && ok;
        };
        dev->SetTexture(0, sheet->tex);
        dev->SetTextureStageState(0, D3DTSS_COLOROP, D3DTOP_MODULATE);
        dev->SetTextureStageState(0, D3DTSS_ALPHAOP, D3DTOP_MODULATE);
        dev->SetRenderState(D3DRS_SRCBLEND, D3DBLEND_ONE);
        auto both = [&](float a, DWORD zfunc) {
            dev->SetRenderState(D3DRS_ZFUNC, zfunc);
            cell(f / g_arrow.cols, weighed(o.p->text, a * g_arrow.seen));
            if (g_arrow.shine) cell(f / g_arrow.cols + g_arrow.rows, pack(Rgb {a, a, a}, 0));      // (no cover of its own: light only)
        };
        if (o.p->behind > 0.99f) both(ease, D3DCMP_ALWAYS);
        else {
            if (o.p->behind > 0.01f) both(ease * o.p->behind, D3DCMP_GREATER);
            both(ease, D3DCMP_LESSEQUAL);
        }
    }

    dev->SetTexture(0, tex);
    if (tex) tex->Release();
    dev->SetStreamSource(0, stream, stride);                            // (drawing from memory empties it)
    if (stream) stream->Release();
    dev->SetVertexShader(vs);
    dev->SetPixelShader(ps);
    if (lent) dev->SetViewport(&vp_was);
    for (Stage const& t : g_ts) dev->SetTextureStageState(t.stage, t.what, t.was);
    for (Setting const& r : g_rs) dev->SetRenderState(static_cast<D3DRENDERSTATETYPE>(r.what), r.was);
    if (!ok) return refuse("the device won't draw it");
    return true;
}

void take();
void tell_back();
DWORD g_lua_thread = 0, g_other_thread = 0;      // (scenes drawn by another thread than Lua's)
volatile LONG g_filling = 0, g_between = 0;        // (scenes that came by while Lua was in the middle of its lists)
void SCENEHOOK_ALIGN_STACK __cdecl scene_draw(void* user, void* renderer, void* device) {
    (void)user;
    (void)device;
    ++g_frame;
    if (GetCurrentThreadId() != g_lua_thread) ++g_other_thread;
    if (g_filling) ++g_between;
    take();
    static bool some = false;
    bool const any = g_plate.index != 0 || g_other_n != 0;
    if (some && !any) ++g_missed[4];
    some = any;
    if (g_bad || (g_plate.index == 0 && g_other_n == 0 && g_pointer[0].at.index == 0 && g_pointer[1].at.index == 0)) return;
    acquire_device(reinterpret_cast<std::uintptr_t>(renderer));
    if (!d3d_device_) return;
    if (draw_plates(static_cast<IDirect3DDevice8*>(d3d_device_))) ++g_drawn;
    tell_back();
}

void forget();
bool start() {
    forget();
    g_bad = false;
    g_camera.when = -10;
    for (Shown& o : g_shown_others) o.at_when = -10;
    g_shown.at_when = -10;
    g_plate = Plate {};
    g_other_n = 0;
    g_arrow = Arrow {};
    for (Pointer& q : g_pointer) q = Pointer {};
    g_back = Back {};
    g_item_count = 0; g_own_bar = true; g_fixed_n = 0;
    made_ahead();
    g_gdiplus.ready();
    if (!g_bus) g_bus = scenehook_attach();
    if (!g_bus) { std::snprintf(g_status, sizeof(g_status), "the scene hook is another version's"); return false; }
    if (!scenehook_ensure_hook(g_bus)) { std::snprintf(g_status, sizeof(g_status), "%s", g_bus->status); return false; }
    if (g_bus_slot < 0) g_bus_slot = scenehook_register(g_bus, &scene_draw, nullptr);
    if (g_bus_slot < 0) { std::snprintf(g_status, sizeof(g_status), "the scene hook is full"); return false; }
    scenehook_set_enabled(g_bus, g_bus_slot, true);
    std::snprintf(g_status, sizeof(g_status), "running");
    return true;
}

void quiet();
void stop() {
    quiet();                                                            // (one that's being drawn just now is let finish: its pictures go next)
    forget();
    g_plate = Plate {};
    g_other_n = 0;
    g_arrow = Arrow {};
    for (Pointer& q : g_pointer) q = Pointer {};
    fx_free();
    made_free();
    items_free();
    g_gdiplus.stop();
    std::snprintf(g_status, sizeof(g_status), "stopped");
}

// ---------------------------------------------------------------- (12) two sides: Lua makes its lists while the game may be drawing. Names, icons and
// arrows used to be written straight into what's drawn, so a frame that fell in between had half of them (a name without its icon). Now Lua
// writes copies of its own (w_), hands them over whole with plate.done() (f_), and the drawing takes them at its start. What the drawing
// found out goes back the same way (s_). The lock is only held while copying, never while drawing or in a call to anything else
Plate w_plate, f_plate, w_others[kOthers], f_others[kOthers];
int w_other_n = 0, f_other_n = 0;
Item w_items[kMaxItems], f_items[kMaxItems];
int w_item_count = 0, f_item_count = 0;
bool w_own_bar = true, f_own_bar = true;
Fixed w_fixed[kFixed], f_fixed[kFixed];
int w_fixed_n = 0, f_fixed_n = 0;
Back w_back, f_back;
Arrow w_arrow, f_arrow;
Pointer w_pointer[2], f_pointer[2], s_pointer[2];
Shown s_shown, s_shown_others[kOthers];
DWORD f_seq = 0, g_seq = 0;
SRWLOCK g_lock = SRWLOCK_INIT;
struct Held { Held() { AcquireSRWLockExclusive(&g_lock); } ~Held() { ReleaseSRWLockExclusive(&g_lock); } Held(Held const&) = delete; };

void hand_over() {
    Held const h;
    f_plate = w_plate;
    f_other_n = w_other_n; for (int i = 0; i < w_other_n; ++i) f_others[i] = w_others[i];
    f_item_count = w_item_count; for (int i = 0; i < w_item_count; ++i) f_items[i] = w_items[i];
    f_own_bar = w_own_bar;
    f_fixed_n = w_fixed_n; for (int i = 0; i < w_fixed_n; ++i) f_fixed[i] = w_fixed[i];
    f_back = w_back; f_arrow = w_arrow;
    for (int i = 0; i < 2; ++i) f_pointer[i] = w_pointer[i];
    ++f_seq;
}
void take() {
    Held const h;
    if (g_seq == f_seq) return;
    g_seq = f_seq;
    g_plate = f_plate;
    g_other_n = f_other_n;
    for (int i = 0; i < f_other_n; ++i) {
        g_others[i] = f_others[i];
        if (g_shown_others[i].id != g_others[i].id) {                   // (another one had this place: what's known of this one moves here)
            Shown const was = g_shown_others[i];
            Shown moved {};
            for (Shown& o : g_shown_others) if (o.id == g_others[i].id) { moved = o; o = was; break; }
            g_shown_others[i] = moved;
            g_shown_others[i].id = g_others[i].id;
        }
    }
    g_item_count = f_item_count; for (int i = 0; i < f_item_count; ++i) g_items[i] = f_items[i];
    g_own_bar = f_own_bar;
    g_fixed_n = f_fixed_n; for (int i = 0; i < f_fixed_n; ++i) g_fixed[i] = f_fixed[i];
    g_back = f_back; g_arrow = f_arrow;
    for (int i = 0; i < 2; ++i) {
        Pointer const& n = f_pointer[i];
        Pointer& q = g_pointer[i];
        if (n.at.index == 0) { q = Pointer {}; continue; }
        if (q.at.id != n.at.id) q.there = 0;
        q.at = n.at; q.rise = n.rise; q.locked = n.locked;
    }
}
void tell_back() {
    Held const h;
    s_shown = g_shown;
    for (int i = 0; i < kOthers; ++i) s_shown_others[i] = g_shown_others[i];
    for (int i = 0; i < 2; ++i) s_pointer[i] = g_pointer[i];
}

float num(lua_State* L, int i, float lo, float hi, float other) {
    float const v = static_cast<float>(g_lua.tonumber(L, i));
    return std::isfinite(v) ? std::fmin(hi, std::fmax(lo, v)) : other;
}

void copy_text(char* out, std::size_t size, char const* in) {
    std::size_t n = in ? std::strlen(in) : 0;
    if (n > size - 1) n = size - 1;
    std::memset(out, 0, size);
    for (std::size_t i = 0; i < n; ++i) out[i] = static_cast<unsigned char>(in[i]) < 32 ? ' ' : in[i];
}

void forget() {
    w_plate = Plate {}; w_other_n = 0; w_item_count = 0; w_own_bar = true; w_fixed_n = 0; w_back = Back {}; w_arrow = Arrow {};
    for (Pointer& q : w_pointer) q = Pointer {};
    { Held const h; s_shown = Shown {}; for (Shown& o : s_shown_others) o = Shown {}; for (Pointer& q : s_pointer) q = Pointer {}; }
    hand_over();
}
void quiet() {
    if (!g_bus || g_bus_slot < 0) return;
    scenehook_set_enabled(g_bus, g_bus_slot, false);
    for (int i = 0; i < 50 && InterlockedCompareExchange(&g_bus->in_flight, 0, 0) != 0; ++i) Sleep(1);
}
// plate.done(): the lists are finished: from the next scene on these are drawn
int __cdecl lua_done(lua_State* L) { (void)L; hand_over(); g_filling = 0; return 0; }
int __cdecl lua_start(lua_State* L) { bool const ok = start(); g_lua.pushstring(L, ok ? "running" : g_status); return 1; }
int __cdecl lua_stop(lua_State* L) { (void)L; stop(); return 0; }
int __cdecl lua_clear(lua_State* L) { (void)L; w_plate.index = 0; w_item_count = 0; g_item_id = 0; return 0; }     // (your target's; the others stay)

// plate.list(own bar 1/0): a new list of pictures and words starts (the old one is gone)
int __cdecl lua_list(lua_State* L) { g_lua_thread = GetCurrentThreadId(); g_filling = 1; w_item_count = 0; g_item_id = 0; w_own_bar = g_lua.gettop(L) < 1 || g_lua.tonumber(L, 1) != 0; return 0; }

// plate.box(file or "", x, y, w, h, r, g, b, alpha 0-255): from the name's point, in the game view's own pixels
int __cdecl lua_box(lua_State* L) {
    if (g_lua.gettop(L) < 9 || w_item_count >= kMaxItems) return 0;
    Item& i = w_items[w_item_count];
    i = Item {};
    i.id = g_item_id ? g_item_id : w_plate.id;
    copy_text(i.text, sizeof(i.text), g_lua.tolstring(L, 1, nullptr));
    i.x = num(L, 2, -4000, 4000, 0); i.y = num(L, 3, -4000, 4000, 0);
    i.w = num(L, 4, 0, 4000, 0); i.h = num(L, 5, 0, 4000, 0);
    i.c = {num(L, 6, 0, 255, 255) / 255, num(L, 7, 0, 255, 255) / 255, num(L, 8, 0, 255, 255) / 255};
    i.a = num(L, 9, 0, 255, 0) / 255;
    if (i.w > 0 && i.h > 0 && i.a > 0) ++w_item_count;
    return 0;
}

// plate.words(words, font, letter size, bold 1/0, x, y, r, g, b, alpha 0-255, edge): x, y: the top left of the line
int __cdecl lua_words(lua_State* L) {
    if (g_lua.gettop(L) < 11 || w_item_count >= kMaxItems) return 0;
    Item& i = w_items[w_item_count];
    i = Item {};
    i.id = g_item_id ? g_item_id : w_plate.id;
    i.words = true;
    copy_text(i.text, sizeof(i.text), g_lua.tolstring(L, 1, nullptr));
    copy_text(i.font, sizeof(i.font), g_lua.tolstring(L, 2, nullptr));
    i.em = std::floor(num(L, 3, 5, 96, 12) + 0.5f);
    i.bold = g_lua.tonumber(L, 4) != 0;
    i.edge = num(L, 11, 0, 6, 0);
    int const pad = static_cast<int>(std::ceil(i.edge > 0 ? i.edge * 0.55f + 0.3f : 0.01f)) + 2;        // (as letters_make leaves round them)
    i.x = num(L, 5, -4000, 4000, 0) - pad; i.y = num(L, 6, -4000, 4000, 0) - pad;
    i.c = {num(L, 7, 0, 255, 255) / 255, num(L, 8, 0, 255, 255) / 255, num(L, 9, 0, 255, 255) / 255};
    i.a = num(L, 10, 0, 255, 0) / 255;
    if (i.text[0] && i.a > 0) ++w_item_count;
    return 0;
}

// plate.width(words, font, letter size, bold 1/0) -> how wide they are, in pixels
int __cdecl lua_width(lua_State* L) {
    char text[200], face[32];
    copy_text(text, sizeof(text), g_lua.tolstring(L, 1, nullptr));
    copy_text(face, sizeof(face), g_lua.tolstring(L, 2, nullptr));
    int const em = static_cast<int>(num(L, 3, 5, 96, 12) + 0.5f);
    SIZE sz {};
    HDC const dc = CreateCompatibleDC(nullptr);
    HFONT const font = CreateFontA(-em, 0, 0, 0, g_lua.tonumber(L, 4) != 0 ? FW_BOLD : FW_NORMAL, FALSE, FALSE, FALSE, ANSI_CHARSET,
        OUT_TT_PRECIS, CLIP_DEFAULT_PRECIS, ANTIALIASED_QUALITY, DEFAULT_PITCH | FF_SWISS, face);
    if (dc && font) {
        HGDIOBJ const old = SelectObject(dc, font);
        GetTextExtentPoint32A(dc, text, static_cast<int>(std::strlen(text)), &sz);
        SelectObject(dc, old);
    }
    if (font) DeleteObject(font);
    if (dc) DeleteDC(dc);
    g_lua.pushnumber(L, sz.cx);
    return 1;
}

// plate.set(index, id, up, name, font, letter size, bar width, bar height, hp 0-1, lag 0-1, r, g, b (name), r, g, b (bar), r, g, b (edge), behind 0-1)
int __cdecl lua_set(lua_State* L) {
    if (g_lua.gettop(L) < 20) { w_plate.index = 0; return 0; }
    double const index = g_lua.tonumber(L, 1), id = g_lua.tonumber(L, 2);
    if (!(index >= 1 && index < kMaxIndex) || !(id >= 1 && id <= 4294967295.0)) { w_plate.index = 0; return 0; }
    Plate p;
    p.index = static_cast<DWORD>(index);
    p.id = static_cast<DWORD>(id);
    p.up = num(L, 3, -5, 60, 2);
    copy_text(p.name, sizeof(p.name), g_lua.tolstring(L, 4, nullptr));
    copy_text(p.font, sizeof(p.font), g_lua.tolstring(L, 5, nullptr));
    if (!p.name[0]) { w_plate.index = 0; return 0; }
    p.em = num(L, 6, 6, 90, 15);
    p.bar_w = num(L, 7, 10, 400, 84);
    p.bar_h = num(L, 8, 2, 40, 7);
    p.hp = num(L, 9, 0, 1, 1);
    p.lag = num(L, 10, 0, 1, p.hp);
    p.text = {num(L, 11, 0, 255, 255) / 255, num(L, 12, 0, 255, 255) / 255, num(L, 13, 0, 255, 255) / 255};
    p.fill = {num(L, 14, 0, 255, 255) / 255, num(L, 15, 0, 255, 90) / 255, num(L, 16, 0, 255, 90) / 255};
    p.edge = {num(L, 17, 0, 255, 20) / 255, num(L, 18, 0, 255, 20) / 255, num(L, 19, 0, 255, 25) / 255};
    p.behind = num(L, 20, 0, 1, 0.35f);
    p.stands = g_lua.gettop(L) >= 21 && g_lua.tonumber(L, 21) != 0;
    w_plate = p;
    return 0;
}

// plate.others(): the list of everyone else starts again.   plate.other(index, id, up, name, font, letter size, r, g, b, behind 0-1, stands 1/0)
int __cdecl lua_others(lua_State* L) { (void)L; w_other_n = 0; return 0; }
int __cdecl lua_other(lua_State* L) {
    if (g_lua.gettop(L) < 11 || w_other_n >= kOthers) return 0;
    double const index = g_lua.tonumber(L, 1), id = g_lua.tonumber(L, 2);
    if (!(index >= 1 && index < kMaxIndex) || !(id >= 1 && id <= 4294967295.0)) return 0;
    Plate p;
    p.index = static_cast<DWORD>(index);
    p.id = static_cast<DWORD>(id);
    p.up = num(L, 3, -5, 60, 2);
    copy_text(p.name, sizeof(p.name), g_lua.tolstring(L, 4, nullptr));
    copy_text(p.font, sizeof(p.font), g_lua.tolstring(L, 5, nullptr));
    if (!p.name[0]) return 0;
    p.em = num(L, 6, 6, 60, 15);
    p.bar_w = 64; p.bar_h = 6;
    p.text = {num(L, 7, 0, 255, 255) / 255, num(L, 8, 0, 255, 255) / 255, num(L, 9, 0, 255, 255) / 255};
    p.behind = num(L, 10, 0, 1, 0.35f);
    p.stands = g_lua.tonumber(L, 11) != 0;
    w_others[w_other_n++] = p;
    return 0;
}
// plate.fixed(): none any more.   plate.fixed(id, east, north, height): its name goes just there
int __cdecl lua_fixed(lua_State* L) {
    if (g_lua.gettop(L) < 4) { w_fixed_n = 0; return 0; }
    double const id = g_lua.tonumber(L, 1), e = g_lua.tonumber(L, 2), n = g_lua.tonumber(L, 3), h = g_lua.tonumber(L, 4);
    if (w_fixed_n >= kFixed || !(id >= 1 && id <= 4294967295.0) || !(std::fabs(e) < 10000) || !(std::fabs(n) < 10000) || !(std::fabs(h) < 10000)) return 0;
    Fixed& f = w_fixed[w_fixed_n++];
    f.id = static_cast<DWORD>(id); f.east = static_cast<float>(e); f.height = static_cast<float>(h); f.north = static_cast<float>(n);
    return 0;
}
// plate.owner(id): the boxes and words that follow are this one's (after list(): your target's)
int __cdecl lua_owner(lua_State* L) {
    double const id = g_lua.tonumber(L, 1);
    g_item_id = id >= 1 && id <= 4294967295.0 ? static_cast<DWORD>(id) : 0;
    return 0;
}

// plate.back(light, strength 0-1, size 0.5-2, flying things, circle, mode, file, frames): the numbers are kept in overname.lua's list
int __cdecl lua_back(lua_State* L) {
    Recipe r;
    r.fx = static_cast<int>(num(L, 1, 0, FX_COUNT - 1, 0));
    w_back.power = num(L, 2, 0, 1, 1);
    w_back.size = num(L, 3, 0.5f, 2, 1);
    r.parts = static_cast<int>(num(L, 4, 0, kFlyingCount - 1, 0));
    r.ring = static_cast<int>(num(L, 5, 0, kRingCount - 1, 0));
    r.mode = static_cast<int>(num(L, 6, 0, 3, 0));
    copy_text(r.file, sizeof(r.file), r.mode ? g_lua.tolstring(L, 7, nullptr) : "");
    r.frames = r.mode >= 2 ? static_cast<int>(num(L, 8, 0, 60, 0)) : 0;
    if (!r.file[0] || (r.mode >= 2 && r.frames < 2)) { r.mode = 0; r.frames = 0; r.file[0] = 0; }
    w_back.is = r;
    return 0;
}

// plate.arrow(file, columns, rows, pictures, a second, size, floats 0-1, shine 1/0, right, up, how solid 0-1): how it looks ('' for none), and how far from its usual place (it grows and shrinks with the arrow)
int __cdecl lua_arrow(lua_State* L) {
    Arrow a;
    copy_text(a.file, sizeof(a.file), g_lua.tolstring(L, 1, nullptr));
    a.cols = static_cast<int>(num(L, 2, 1, 32, 1));
    a.rows = static_cast<int>(num(L, 3, 1, 32, 1));
    a.frames = static_cast<int>(num(L, 4, 1, 1024, 1));
    if (a.frames > a.cols * a.rows) a.frames = a.cols * a.rows;
    a.fps = num(L, 5, 0, 60, 0);
    a.size = num(L, 6, 4, 1500, 46);
    a.bob = num(L, 7, 0, 4, 1);
    a.shine = g_lua.tonumber(L, 8) != 0;
    a.dx = num(L, 9, -400, 400, 0);
    a.dy = num(L, 10, -400, 400, 0);
    a.seen = g_lua.gettop(L) >= 11 ? num(L, 11, 0, 1, 1) : 1;
    w_arrow = a;
    return 0;
}
// plate.point(0 or 1, index, id, up, rise, r, g, b, behind, locked 1/0): who it points at, and how far over that point (in the game's pixels) it stays.
// plate.point(0 or 1): nobody.   -> 1 while it's there (off the screen too)
int __cdecl lua_point(lua_State* L) {
    Pointer& q = w_pointer[g_lua.tonumber(L, 1) >= 0.5 ? 1 : 0];
    double const index = g_lua.tonumber(L, 2), id = g_lua.tonumber(L, 3);
    if (g_lua.gettop(L) < 10 || !(index >= 1 && index < kMaxIndex) || !(id >= 1 && id <= 4294967295.0)) { q = Pointer {}; return 0; }
    q.at.index = static_cast<DWORD>(index);
    q.at.id = static_cast<DWORD>(id);
    q.at.up = num(L, 4, -5, 60, 2);
    q.rise = num(L, 5, -50, 600, 0);
    q.at.text = {num(L, 6, 0, 255, 255) / 255, num(L, 7, 0, 255, 255) / 255, num(L, 8, 0, 255, 255) / 255};
    q.at.behind = num(L, 9, 0, 1, 0.35f);
    q.locked = g_lua.tonumber(L, 10) != 0;
    Held const h;
    Pointer const& s = s_pointer[g_lua.tonumber(L, 1) >= 0.5 ? 1 : 0];
    if (s.at.id != q.at.id || s.there == 0 || g_frame - s.there > 2) return 0;
    g_lua.pushnumber(L, 1);
    return 1;
}

// plate.spot(0 or 1) -> where that arrow is on the screen: left, top, right, bottom, its scale, the view's width and height; nothing when it isn't there
int __cdecl lua_spot(lua_State* L) {
    int const k = g_lua.tonumber(L, 1) >= 0.5 ? 1 : 0;
    Pointer q;
    { Held const h; q = s_pointer[k]; }
    if (w_pointer[k].at.index == 0 || q.at.id != w_pointer[k].at.id || q.at.index == 0 || q.at_frame == 0 || g_frame - q.at_frame > 2) return 0;
    for (float v : {q.l, q.t, q.r, q.b, q.k, q.vw, q.vh}) g_lua.pushnumber(L, v);
    return 7;
}

// plate.colors(file) -> its colours in three bands (top, middle, bottom: r, g, b each), for its card; nothing if it can't be read
int __cdecl lua_colors(lua_State* L) {
    char file[200];
    copy_text(file, sizeof(file), g_lua.tolstring(L, 1, nullptr));
    UINT w = 0, h = 0;
    DWORD* const px = file[0] ? read_picture(file, w, h) : nullptr;
    if (!px) return 0;
    double sum[3][4] {};
    for (UINT y = 0; y < h; ++y) for (UINT x = 0; x < w; ++x) {
        DWORD const c = px[y * w + x];
        double const a = c >> 24, b = (c >> 16 & 255) + (c >> 8 & 255) + (c & 255);
        double* const o = sum[y * 3 / h];
        double const k = a * (a > 250 ? 1 : b * b);          // (an effect: its bright parts are what you see)
        o[0] += k * (c >> 16 & 255); o[1] += k * (c >> 8 & 255); o[2] += k * (c & 255); o[3] += k;
    }
    HeapFree(GetProcessHeap(), 0, px);
    for (auto& o : sum) for (int i = 0; i < 3; ++i) g_lua.pushnumber(L, o[3] > 0 ? static_cast<int>(o[i] / o[3]) : 24);
    return 9;
}

// plate.state() -> what it's doing, times the scene came by, times it drew, and the five counts of g_missed
int __cdecl lua_state(lua_State* L) {
    g_lua.pushstring(L, g_status);
    g_lua.pushnumber(L, g_frame);
    g_lua.pushnumber(L, g_drawn);
    for (DWORD v : g_missed) g_lua.pushnumber(L, v);
    g_lua.pushnumber(L, g_other_thread);
    g_lua.pushnumber(L, g_between);
    for (DWORD v : {g_cam.at ? 1ul : 0ul, g_cam.read, g_cam.same, g_cam.other, g_cam.used}) g_lua.pushnumber(L, v);      // (the game's camera: found, read, the same as the device's, another, used)
    return 15;
}

// plate.where() -> middle, top, bottom, width, depth, view width, view height, then its point (x, y), its bar (x, y, w, h) and how near it is;
// nothing if it wasn't drawn just now
int __cdecl lua_where(lua_State* L) {
    Shown now;
    {
        Held const h;
        Shown const* sh = &s_shown;
        if (g_lua.gettop(L) >= 1) {                                     // where(id): one of the others, or your target
            double const id = g_lua.tonumber(L, 1);
            if (static_cast<double>(s_shown.id) != id || w_plate.index == 0) {
                sh = nullptr;
                for (Shown const& o : s_shown_others) if (static_cast<double>(o.id) == id && id >= 1) { sh = &o; break; }
            }
        }
        if (!sh) return 0;
        now = *sh;
    }
    Shown const* const sh = &now;
    if (sh->frame == 0 || (g_frame - sh->frame > 2 && seconds() - sh->when > kMoment)) return 0;      // (some frames have more than one scene)
    for (float v : {sh->x, sh->top, sh->bottom, sh->w, sh->depth, sh->vw, sh->vh, sh->ax, sh->ay, sh->bx, sh->by, sh->bw, sh->bh, sh->s}) g_lua.pushnumber(L, v);
    return 14;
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

extern "C" __declspec(dllexport) int __cdecl luaopen__LibraPlate14(lua_State* L) {
    if (!bind_lua()) return 0;
    g_lua.createtable(L, 0, 17);
    g_lua.pushcclosure(L, lua_start, 0); g_lua.setfield(L, -2, "start");
    g_lua.pushcclosure(L, lua_stop, 0);  g_lua.setfield(L, -2, "stop");
    g_lua.pushcclosure(L, lua_clear, 0); g_lua.setfield(L, -2, "clear");
    g_lua.pushcclosure(L, lua_set, 0);   g_lua.setfield(L, -2, "set");
    g_lua.pushcclosure(L, lua_back, 0);  g_lua.setfield(L, -2, "back");
    g_lua.pushcclosure(L, lua_colors, 0); g_lua.setfield(L, -2, "colors");
    g_lua.pushcclosure(L, lua_others, 0); g_lua.setfield(L, -2, "others");
    g_lua.pushcclosure(L, lua_other, 0); g_lua.setfield(L, -2, "other");
    g_lua.pushcclosure(L, lua_done, 0); g_lua.setfield(L, -2, "done");
    g_lua.pushcclosure(L, lua_fixed, 0); g_lua.setfield(L, -2, "fixed");
    g_lua.pushcclosure(L, lua_owner, 0); g_lua.setfield(L, -2, "owner");
    g_lua.pushcclosure(L, lua_list, 0);  g_lua.setfield(L, -2, "list");
    g_lua.pushcclosure(L, lua_box, 0);   g_lua.setfield(L, -2, "box");
    g_lua.pushcclosure(L, lua_words, 0); g_lua.setfield(L, -2, "words");
    g_lua.pushcclosure(L, lua_width, 0); g_lua.setfield(L, -2, "width");
    g_lua.pushcclosure(L, lua_state, 0); g_lua.setfield(L, -2, "state");
    g_lua.pushcclosure(L, lua_where, 0); g_lua.setfield(L, -2, "where");
    g_lua.pushcclosure(L, lua_arrow, 0); g_lua.setfield(L, -2, "arrow");
    g_lua.pushcclosure(L, lua_point, 0); g_lua.setfield(L, -2, "point");
    g_lua.pushcclosure(L, lua_spot, 0); g_lua.setfield(L, -2, "spot");
    return 1;
}

BOOL WINAPI DllMain(HINSTANCE, DWORD reason, LPVOID closing) {
    if (reason == DLL_PROCESS_DETACH) {
        scenehook_unregister(g_bus, g_bus_slot, false);      // however the addon goes away: hands the frame on if it's ours
        g_bus_slot = -1;
        if (!closing) { fx_free(); made_free(); items_free(); }                     // (the whole game closing: Direct3D may be gone already)
    }
    return TRUE;
}
