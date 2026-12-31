/*
    _LibraEyes - tells Libra where characters' heads are on screen.
    Copyright (c) 2026, Draylo. BSD 3-Clause.

    The device lookup, camera projection and entity positions are taken from TargetRing
    (Copyright (c) 2026, Broguypal, BSD 3-Clause), and it draws through Broguypal's SceneHook,
    so it shares the game's 3D hook with TargetRing and other SceneHook addons.
    It draws nothing itself: each frame, inside the game's scene, it works out where the
    characters Libra asked about are on screen, and Libra reads that back from Lua.
*/
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <d3d8.h>

#include "SceneHook.h"

#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <string>
#include <vector>
#include <cstdio>

namespace {

using lua_State = struct lua_State;
using lua_CFunction = int(__cdecl*)(lua_State*);

using fn_createtable = void(__cdecl*)(lua_State*, int, int);
using fn_pushcclosure = void(__cdecl*)(lua_State*, lua_CFunction, int);
using fn_setfield = void(__cdecl*)(lua_State*, int, char const*);
using fn_pushvalue = void(__cdecl*)(lua_State*, int);
using fn_pushstring = void(__cdecl*)(lua_State*, char const*);
using fn_gettop = int(__cdecl*)(lua_State*);
using fn_tonumber = double(__cdecl*)(lua_State*, int);
using fn_pushnumber = void(__cdecl*)(lua_State*, double);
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

    bool ready() const {
        return createtable && pushcclosure && setfield && pushvalue
            && pushstring && gettop && tonumber && pushnumber && pushnil;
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
constexpr std::uintptr_t kEntityDisplayPos = 0x004;
constexpr std::uintptr_t kEntityDisplayPtr = 0x0A0;
constexpr std::uintptr_t kDisplayNameplateBase = 0x678;
constexpr std::uintptr_t kDisplayPosition = 0x034;
constexpr std::uintptr_t kEntityTargetType = 0x0EE;
constexpr unsigned char kTargetTypeObject = 3;
int g_object_mode = 0;

// what Libra asked about: an entity index and how far above its feet to look (yalms)
struct Watch {
    DWORD index = 0;
    float up = 0.0f;
};
constexpr int kMaxWatch = 64;
Watch g_watch[kMaxWatch] {};
volatile int g_watch_count = 0;

// what the last frame found: screen position per entity index, and the frame it was seen in
struct Seen {
    float x = 0.0f;
    float y = 0.0f;
    float depth = 0.0f;
    DWORD frame = 0;
};
Seen g_seen[kMaxIndex] {};
volatile DWORD g_frame = 0;
float g_view_w = 0.0f;
float g_view_h = 0.0f;

SceneBus* g_bus = nullptr;
int g_bus_slot = -1;
std::uintptr_t g_renderer = 0;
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
using fn_get_transform = long(__stdcall*)(void*, DWORD, D3DMATRIX*);
using fn_get_viewport = long(__stdcall*)(void*, D3DVIEWPORT8*);
using fn_get_render_state = long(__stdcall*)(void*, DWORD, DWORD*);
using fn_set_render_state = long(__stdcall*)(void*, DWORD, DWORD);
using fn_get_vertex_shader = long(__stdcall*)(void*, DWORD*);
using fn_set_vertex_shader = long(__stdcall*)(void*, DWORD);
using fn_get_texture = long(__stdcall*)(void*, DWORD, void**);
using fn_set_texture = long(__stdcall*)(void*, DWORD, void*);
using fn_draw_up = long(__stdcall*)(void*, DWORD, unsigned, void const*, unsigned);

void* d3d_device_ = nullptr;

long dev_GetTransform(DWORD state, D3DMATRIX* out) {
    auto f = reinterpret_cast<fn_get_transform>(vtable_slot(g_device, 38));
    return f ? f(d3d_device_, state, out) : -1;
}

long dev_GetViewport(D3DVIEWPORT8* out) {
    auto f = reinterpret_cast<fn_get_viewport>(vtable_slot(g_device, 41));
    return f ? f(d3d_device_, out) : -1;
}

D3DMATRIX cached_view_ {};
D3DMATRIX cached_projection_ {};
D3DMATRIX cached_view_projection_ {};
bool projection_matrices_valid_ = false;

bool refresh_projection_matrices() {
    if (!d3d_device_) {
        return false;
    }

    if (dev_GetTransform(2, &cached_view_) < 0 || dev_GetTransform(3, &cached_projection_) < 0) {
        projection_matrices_valid_ = false;
        return false;
    }

    for (int row = 0; row < 4; ++row) {
        for (int column = 0; column < 4; ++column) {
            cached_view_projection_.m[row][column] =
                cached_view_.m[row][0] * cached_projection_.m[0][column]
                + cached_view_.m[row][1] * cached_projection_.m[1][column]
                + cached_view_.m[row][2] * cached_projection_.m[2][column]
                + cached_view_.m[row][3] * cached_projection_.m[3][column];
        }
    }

    projection_matrices_valid_ = true;
    return true;
}

// FFXI world coordinates are x/y on the ground plane with z as height; D3D wants
// x/z on the ground with y up.
bool world_to_screen(const Position& point, const D3DVIEWPORT8& viewport,
    float& screen_x, float& screen_y, float& screen_rhw, float& screen_z) {
    if (!projection_matrices_valid_) {
        return false;
    }

    const D3DMATRIX& vp = cached_view_projection_;
    const float d3d_x = point.east;
    const float d3d_y = point.height;
    const float d3d_z = point.north;

    const float clip_x = d3d_x * vp.m[0][0] + d3d_y * vp.m[1][0]
        + d3d_z * vp.m[2][0] + vp.m[3][0];
    const float clip_y = d3d_x * vp.m[0][1] + d3d_y * vp.m[1][1]
        + d3d_z * vp.m[2][1] + vp.m[3][1];
    const float clip_z = d3d_x * vp.m[0][2] + d3d_y * vp.m[1][2]
        + d3d_z * vp.m[2][2] + vp.m[3][2];
    const float clip_w = d3d_x * vp.m[0][3] + d3d_y * vp.m[1][3]
        + d3d_z * vp.m[2][3] + vp.m[3][3];

    if (std::fabs(clip_w) <= 0.0001f) {
        return false;
    }

    const float ndc_x = clip_x / clip_w;
    const float ndc_y = clip_y / clip_w;
    if (clip_w < 0.0f || ndc_x < -4.0f || ndc_x > 4.0f || ndc_y < -4.0f || ndc_y > 4.0f) {
        return false;
    }

    screen_x = static_cast<float>(viewport.X) + (ndc_x + 1.0f) * static_cast<float>(viewport.Width) * 0.5f;
    screen_y = static_cast<float>(viewport.Y) + (1.0f - ndc_y) * static_cast<float>(viewport.Height) * 0.5f;
    screen_rhw = 1.0f / clip_w;
    // Pre-transformed vertices carry their own depth; leaving this at 0 puts
    // every vertex on the near plane and the ring passes the depth test
    // against the entire world.
    screen_z = std::fmax(0.0f, std::fmin(1.0f, clip_z / clip_w));
    return true;
}

bool world_to_screen(const Position& point, const D3DVIEWPORT8& viewport,
    float& screen_x, float& screen_y, float& screen_rhw) {
    float discarded = 0.0f;
    return world_to_screen(point, viewport, screen_x, screen_y, screen_rhw, discarded);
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

bool live_position(DWORD index, Position& out, float* heading_out) {
    std::uintptr_t const base = entity_array();
    if (base == 0 || index == 0 || index >= kMaxIndex) {
        return false;
    }

    std::uintptr_t const slot = base + static_cast<std::uintptr_t>(index) * sizeof(std::uintptr_t);
    if (!span_readable(slot, sizeof(std::uintptr_t))) {
        return false;
    }

    std::uintptr_t entity = 0;
    std::memcpy(&entity, reinterpret_cast<void const*>(slot), sizeof(entity));
    if (entity == 0) {
        return false;
    }

    float coords[3] {};
    bool have = false;

    unsigned char target_type = 0;
    if (span_readable(entity + kEntityTargetType, sizeof(target_type))) {
        std::memcpy(&target_type, reinterpret_cast<void const*>(entity + kEntityTargetType),
            sizeof(target_type));
    }

    const bool is_object = target_type == kTargetTypeObject;
    if (is_object && g_object_mode == 1) {
        return false;
    }

    const std::uintptr_t position_field = (is_object && g_object_mode == 0)
        ? kDisplayPosition : kDisplayNameplateBase;

    if (span_readable(entity + kEntityDisplayPtr, sizeof(std::uintptr_t))) {
        std::uintptr_t display = 0;
        std::memcpy(&display, reinterpret_cast<void const*>(entity + kEntityDisplayPtr), sizeof(display));
        if (display != 0 && span_readable(display + position_field, sizeof(float) * 3)) {
            std::memcpy(coords, reinterpret_cast<void const*>(display + position_field),
                sizeof(coords));
            have = true;

            if (heading_out && span_readable(display + kDisplayHeading, sizeof(float))) {
                float heading = 0.0f;
                std::memcpy(&heading, reinterpret_cast<void const*>(display + kDisplayHeading),
                    sizeof(heading));
                if (std::isfinite(heading)) {
                    *heading_out = heading;
                }
            }
        }
    }

    if (!have) {
        if (!span_readable(entity + kEntityDisplayPos, sizeof(float) * 3)) {
            return false;
        }

        std::memcpy(coords, reinterpret_cast<void const*>(entity + kEntityDisplayPos), sizeof(coords));
    }

    if (!std::isfinite(coords[0]) || !std::isfinite(coords[1]) || !std::isfinite(coords[2])
        || std::fabs(coords[0]) > 10000.0f || std::fabs(coords[1]) > 10000.0f
        || std::fabs(coords[2]) > 10000.0f) {
        return false;
    }

    out.east = coords[0];
    out.height = coords[1];
    out.north = coords[2];
    return true;
}
// FFXI does not keep the D3D8 device anywhere reachable by signature, but the
// renderer holds d3d8 resources, and every IDirect3DResource8 can hand back its
// creator via GetDevice at vtable slot 3. Scanning for a resource and asking it
// is far more reliable than trying to recognise the device by its vtable.
// A wrapper chain can leave the resources in d3d8.dll while the device object
// itself lives in another module, so same-module is treated as confirmation
// rather than a requirement. Anything else has to look structurally like a
// device: the four slots we actually call must resolve to real code.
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

// Inside the game's scene: where each watched head is on screen this frame.
void find_heads() {
    if (!d3d_device_) {
        return;
    }

    D3DVIEWPORT8 viewport {};
    if (dev_GetViewport(&viewport) < 0 || viewport.Width == 0 || viewport.Height == 0) {
        return;
    }

    if (!refresh_projection_matrices()) {
        return;
    }

    g_view_w = static_cast<float>(viewport.Width);
    g_view_h = static_cast<float>(viewport.Height);
    DWORD const frame = g_frame + 1;

    int const count = g_watch_count;
    for (int i = 0; i < count && i < kMaxWatch; ++i) {
        Watch const w = g_watch[i];
        if (w.index == 0 || w.index >= kMaxIndex) {
            continue;
        }

        Position feet {};
        if (!live_position(w.index, feet, nullptr)) {
            continue;
        }

        // the game's up is negative on this axis (TargetRing lifts its ring by subtracting)
        Position head {feet.east, feet.north, feet.height - w.up};
        float sx = 0.0f, sy = 0.0f, rhw = 0.0f, depth = 0.0f;
        if (!world_to_screen(head, viewport, sx, sy, rhw, depth) || rhw <= 0.0f) {
            continue;
        }

        Seen& s = g_seen[w.index];
        s.x = sx;
        s.y = sy;
        s.depth = 1.0f / rhw;
        s.frame = frame;
    }

    g_frame = frame;
}

void SCENEHOOK_ALIGN_STACK __cdecl scene_draw(void* user, void* renderer, void* device) {
    (void)user;
    (void)device;
    g_renderer = reinterpret_cast<std::uintptr_t>(renderer);
    acquire_device(g_renderer);
    find_heads();
}

bool install_hook() {
    if (!g_bus) {
        g_bus = scenehook_attach();
    }
    if (!g_bus) {
        std::snprintf(g_status, sizeof(g_status),
            "scene hook unavailable (another addon may be built against a different ABI)");
        return false;
    }
    if (!scenehook_ensure_hook(g_bus)) {
        std::snprintf(g_status, sizeof(g_status), "%s", g_bus->status);
        return false;
    }
    if (g_bus_slot < 0) {
        g_bus_slot = scenehook_register(g_bus, &scene_draw, nullptr);
        if (g_bus_slot < 0) {
            std::snprintf(g_status, sizeof(g_status), "scene hook is full");
            return false;
        }
    }
    scenehook_set_enabled(g_bus, g_bus_slot, true);
    std::snprintf(g_status, sizeof(g_status), "running");
    return true;
}

bool remove_hook() {
    g_watch_count = 0;
    scenehook_set_enabled(g_bus, g_bus_slot, false);
    std::snprintf(g_status, sizeof(g_status), "stopped");
    return true;
}

int __cdecl lua_start(lua_State* L) { install_hook(); g_lua.pushstring(L, g_status); return 1; }
int __cdecl lua_stop(lua_State* L) { remove_hook(); g_lua.pushstring(L, g_status); return 1; }

int __cdecl lua_status(lua_State* L) {
    char bus[224] {};
    scenehook_describe(g_bus, g_bus_slot, bus, sizeof(bus));
    char report[384] {};
    std::snprintf(report, sizeof(report), "%s, watching %d | %s", g_status, g_watch_count, bus);
    g_lua.pushstring(L, report);
    return 1;
}

// eyes.clear(): forget the list
int __cdecl lua_clear(lua_State* L) { (void)L; g_watch_count = 0; return 0; }

// eyes.watch(index, up): look for this entity's head (up = yalms above its feet)
int __cdecl lua_watch(lua_State* L) {
    if (g_lua.gettop(L) < 2) {
        return 0;
    }
    int const slot = g_watch_count;
    if (slot >= kMaxWatch) {
        return 0;
    }
    Watch w {};
    w.index = static_cast<DWORD>(g_lua.tonumber(L, 1));
    w.up = static_cast<float>(g_lua.tonumber(L, 2));
    g_watch[slot] = w;
    g_watch_count = slot + 1;
    return 0;
}

// eyes.get(index) -> x, y, depth, view_width, view_height (screen pixels of the game's view),
// or nothing when it wasn't on screen in the last couple of frames
int __cdecl lua_get(lua_State* L) {
    if (g_lua.gettop(L) < 1) {
        return 0;
    }
    DWORD const index = static_cast<DWORD>(g_lua.tonumber(L, 1));
    if (index == 0 || index >= kMaxIndex) {
        return 0;
    }
    Seen const s = g_seen[index];
    if (s.frame == 0 || g_frame - s.frame > 2) {
        return 0;
    }
    g_lua.pushnumber(L, s.x);
    g_lua.pushnumber(L, s.y);
    g_lua.pushnumber(L, s.depth);
    g_lua.pushnumber(L, g_view_w);
    g_lua.pushnumber(L, g_view_h);
    return 5;
}


// eyes.probe(index) -> text: where the game might keep this entity's head height. Its feet are at
// display + 0x678; this looks for other points straight above them (in the display struct, the entity,
// and one pointer deep from the display struct) and lists how far up each one is, in yalms.
std::string g_probe;
void probe_block(char const* tag, std::uintptr_t base, std::size_t len, float fx, float fy, float fz, int& n) {
    for (std::size_t off = 0; off + 12 <= len && n < 120; off += 4) {
        if (!span_readable(base + off, 12)) continue;
        float v[3];
        std::memcpy(v, reinterpret_cast<void const*>(base + off), 12);
        if (!std::isfinite(v[0]) || !std::isfinite(v[1]) || !std::isfinite(v[2])) continue;
        float const up = fy - v[1];                       // the game's up is negative
        if (std::fabs(v[0] - fx) < 3.0f && std::fabs(v[2] - fz) < 3.0f && up > 0.2f && up < 25.0f) {
            char line[96];
            std::snprintf(line, sizeof(line), "%s+0x%X up %.2f (dx %.2f dz %.2f)\n", tag,
                static_cast<unsigned>(off), up, v[0] - fx, v[2] - fz);
            g_probe += line;
            ++n;
        }
    }
    // single floats that could be a height on their own (model height, name height...)
    for (std::size_t off = 0; off + 4 <= len && n < 160; off += 4) {
        if (!span_readable(base + off, 4)) continue;
        float h;
        std::memcpy(&h, reinterpret_cast<void const*>(base + off), 4);
        if (std::isfinite(h) && h > 0.3f && h < 20.0f && std::fabs(h - std::round(h)) > 0.001f) {
            char line[64];
            std::snprintf(line, sizeof(line), "%s+0x%X = %.3f\n", tag, static_cast<unsigned>(off), h);
            g_probe += line;
            ++n;
        }
    }
}
int __cdecl lua_probe(lua_State* L) {
    g_probe.clear();
    if (g_lua.gettop(L) < 1) return 0;
    DWORD const index = static_cast<DWORD>(g_lua.tonumber(L, 1));
    std::uintptr_t const arr = entity_array();
    if (arr == 0 || index == 0 || index >= kMaxIndex) { g_lua.pushstring(L, "no entity array"); return 1; }
    std::uintptr_t entity = 0;
    if (!span_readable(arr + index * sizeof(std::uintptr_t), sizeof(entity))) { g_lua.pushstring(L, "no slot"); return 1; }
    std::memcpy(&entity, reinterpret_cast<void const*>(arr + index * sizeof(std::uintptr_t)), sizeof(entity));
    std::uintptr_t display = 0;
    if (entity == 0 || !span_readable(entity + kEntityDisplayPtr, sizeof(display))) { g_lua.pushstring(L, "no entity"); return 1; }
    std::memcpy(&display, reinterpret_cast<void const*>(entity + kEntityDisplayPtr), sizeof(display));
    if (display == 0 || !span_readable(display + kDisplayNameplateBase, 12)) { g_lua.pushstring(L, "no display"); return 1; }
    float f[3];
    std::memcpy(f, reinterpret_cast<void const*>(display + kDisplayNameplateBase), 12);
    char head[96];
    std::snprintf(head, sizeof(head), "feet %.2f %.2f %.2f\n", f[0], f[1], f[2]);
    g_probe = head;
    int n = 0;
    probe_block("E", entity, 0x300, f[0], f[1], f[2], n);
    probe_block("D", display, 0x1000, f[0], f[1], f[2], n);
    for (std::size_t off = 0; off < 0x1000 && n < 300; off += 4) {   // one pointer deep, vectors only
        std::uintptr_t p = 0;
        if (!span_readable(display + off, 4)) continue;
        std::memcpy(&p, reinterpret_cast<void const*>(display + off), 4);
        if (p < 0x10000 || p == display || !span_readable(p, 0x200)) continue;
        for (std::size_t o2 = 0; o2 + 12 <= 0x200 && n < 300; o2 += 4) {
            float v[3];
            if (!span_readable(p + o2, 12)) break;
            std::memcpy(v, reinterpret_cast<void const*>(p + o2), 12);
            if (!std::isfinite(v[0]) || !std::isfinite(v[1]) || !std::isfinite(v[2])) continue;
            float const up = f[1] - v[1];
            if (std::fabs(v[0] - f[0]) < 3.0f && std::fabs(v[2] - f[2]) < 3.0f && up > 0.2f && up < 25.0f) {
                char line[96];
                std::snprintf(line, sizeof(line), "D+0x%X->+0x%X up %.2f\n", static_cast<unsigned>(off),
                    static_cast<unsigned>(o2), up);
                g_probe += line;
                ++n;
            }
        }
    }
    g_lua.pushstring(L, g_probe.c_str());
    return 1;
}


// eyes.height(index) -> how tall the game has this entity, in yalms (the top of the box it keeps
// around the model, the same for players and monsters), or nothing when it can't be read
constexpr std::uintptr_t kDisplayBoxTop = 0x958;   // four corners from here, 16 bytes apart: x, y, z
int __cdecl lua_height(lua_State* L) {
    if (g_lua.gettop(L) < 1) return 0;
    DWORD const index = static_cast<DWORD>(g_lua.tonumber(L, 1));
    std::uintptr_t const arr = entity_array();
    if (arr == 0 || index == 0 || index >= kMaxIndex) return 0;
    std::uintptr_t entity = 0, display = 0;
    if (!span_readable(arr + index * sizeof(std::uintptr_t), sizeof(entity))) return 0;
    std::memcpy(&entity, reinterpret_cast<void const*>(arr + index * sizeof(std::uintptr_t)), sizeof(entity));
    if (entity == 0 || !span_readable(entity + kEntityDisplayPtr, sizeof(display))) return 0;
    std::memcpy(&display, reinterpret_cast<void const*>(entity + kEntityDisplayPtr), sizeof(display));
    if (display == 0 || !span_readable(display + kDisplayNameplateBase, 12)
        || !span_readable(display + kDisplayBoxTop, 0x40)) return 0;
    float feet[3], top = 0.0f;
    std::memcpy(feet, reinterpret_cast<void const*>(display + kDisplayNameplateBase), 12);
    // the box turns and tilts with the model (a tiger crouching or lunging lifts one corner well above
    // its back), so the middle of its four top corners is what stays over the mob
    float sum = 0.0f, corner[4] {};
    for (int c = 0; c < 4; ++c) {
        std::memcpy(&top, reinterpret_cast<void const*>(display + kDisplayBoxTop + c * 16 + 4), 4);
        if (!std::isfinite(top)) return 0;
        corner[c] = feet[1] - top;                    // the game's up is negative
        sum += corner[c];
    }
    float const best = sum / 4.0f;
    if (!(best > 0.2f && best < 40.0f)) return 0;
    g_lua.pushnumber(L, best);                        // then the four corners, for checking
    for (int c = 0; c < 4; ++c) g_lua.pushnumber(L, corner[c]);
    return 5;
}


// ---- menu probe: find where the game keeps the spell your cursor is on in a menu ----
// memscan_start(v): every 2-byte value v in the game's writable memory becomes a candidate; memscan_next(v)
// keeps the candidates that now hold v. memscan_list(n) describes up to n of them, and for each one in the
// heap the places in FFXiMain's own memory that point near it (so it can be found again next session).
std::vector<std::uintptr_t> g_cand;
template <typename F> void each_region(F f) {
    MEMORY_BASIC_INFORMATION mbi;
    std::uintptr_t a = 0x10000;
    while (a < 0x7FFF0000 && VirtualQuery(reinterpret_cast<void*>(a), &mbi, sizeof(mbi)) == sizeof(mbi)) {
        std::uintptr_t const base = reinterpret_cast<std::uintptr_t>(mbi.BaseAddress);
        std::size_t const size = mbi.RegionSize;
        DWORD const pr = mbi.Protect & 0xFF;
        bool const rw = mbi.State == MEM_COMMIT && !(mbi.Protect & PAGE_GUARD) &&
            (pr == PAGE_READWRITE || pr == PAGE_EXECUTE_READWRITE || pr == PAGE_WRITECOPY);
        if (rw && size < 0x8000000) f(base, size);
        a = base + size;
        if (size == 0) break;
    }
}
int __cdecl lua_memscan_start(lua_State* L) {
    unsigned const v = static_cast<unsigned>(g_lua.tonumber(L, 1));
    g_cand.clear();
    each_region([&](std::uintptr_t base, std::size_t size) {
        for (std::size_t pg = 0; pg < size; pg += 0x1000) {        // a page at a time, each checked first
            std::size_t const len = (size - pg) < 0x1000 ? (size - pg) : 0x1000;
            if (!span_readable(base + pg, len)) continue;
            unsigned short const* w = reinterpret_cast<unsigned short const*>(base + pg);
            for (std::size_t i = 0; i < len / 2; ++i) {
                if (w[i] == v && g_cand.size() < 4000000) g_cand.push_back(base + pg + i * 2);
            }
        }
    });
    g_lua.pushnumber(L, static_cast<double>(g_cand.size()));
    return 1;
}
int __cdecl lua_memscan_next(lua_State* L) {
    unsigned const v = static_cast<unsigned>(g_lua.tonumber(L, 1));
    std::vector<std::uintptr_t> keep;
    for (std::uintptr_t a : g_cand) {
        if (span_readable(a, 2) && *reinterpret_cast<unsigned short const*>(a) == v) keep.push_back(a);
    }
    g_cand.swap(keep);
    g_lua.pushnumber(L, static_cast<double>(g_cand.size()));
    return 1;
}
int __cdecl lua_memscan_list(lua_State* L) {
    int const n = g_lua.gettop(L) >= 1 ? static_cast<int>(g_lua.tonumber(L, 1)) : 20;
    std::uintptr_t const mod = reinterpret_cast<std::uintptr_t>(GetModuleHandleA("FFXiMain.dll"));
    std::size_t modsize = 0;
    if (mod && span_readable(mod + 0x3C, 4)) {
        auto const nt = mod + *reinterpret_cast<DWORD const*>(mod + 0x3C);
        if (span_readable(nt, sizeof(IMAGE_NT_HEADERS32)))
            modsize = reinterpret_cast<IMAGE_NT_HEADERS32 const*>(nt)->OptionalHeader.SizeOfImage;
    }
    std::string out;
    char line[160];
    int shown = 0;
    for (std::uintptr_t a : g_cand) {
        if (shown >= n) break;
        ++shown;
        if (mod && a >= mod && a < mod + modsize) {
            std::snprintf(line, sizeof(line), "0x%08X  FFXiMain+0x%X (fixed)\n", static_cast<unsigned>(a), static_cast<unsigned>(a - mod));
            out += line;
            continue;
        }
        std::snprintf(line, sizeof(line), "0x%08X  heap; pointed to from:", static_cast<unsigned>(a));
        out += line;
        int found = 0;
        if (mod && modsize) {                           // FFXiMain words pointing within 0x400 before it
            for (std::size_t pg = 0; pg < modsize && found < 6; pg += 0x1000) {
                if (!span_readable(mod + pg, 0x1000)) continue;
                for (std::size_t o = pg; o < pg + 0x1000 && found < 6; o += 4) {
                    std::uintptr_t const p = *reinterpret_cast<std::uintptr_t const*>(mod + o);
                    if (p <= a && a - p < 0x400) {
                        std::snprintf(line, sizeof(line), " [FFXiMain+0x%X]+0x%X", static_cast<unsigned>(o), static_cast<unsigned>(a - p));
                        out += line;
                        ++found;
                    }
                }
            }
        }
        out += found ? "\n" : " (nothing in FFXiMain)\n";
    }
    g_lua.pushstring(L, out.c_str());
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
#undef BIND
        if (g_lua.ready()) {
            return true;
        }
    }
    return false;
}

}

extern "C" __declspec(dllexport) int __cdecl luaopen__LibraEyes(lua_State* L) {
    if (!bind_lua()) {
        return 0;
    }
    g_watch_count = 0;
    g_lua.createtable(L, 0, 12);
    g_lua.pushcclosure(L, lua_start, 0);  g_lua.setfield(L, -2, "start");
    g_lua.pushcclosure(L, lua_stop, 0);   g_lua.setfield(L, -2, "stop");
    g_lua.pushcclosure(L, lua_status, 0); g_lua.setfield(L, -2, "status");
    g_lua.pushcclosure(L, lua_clear, 0);  g_lua.setfield(L, -2, "clear");
    g_lua.pushcclosure(L, lua_watch, 0);  g_lua.setfield(L, -2, "watch");
    g_lua.pushcclosure(L, lua_get, 0);    g_lua.setfield(L, -2, "get");
    g_lua.pushcclosure(L, lua_probe, 0);  g_lua.setfield(L, -2, "probe");
    g_lua.pushcclosure(L, lua_height, 0); g_lua.setfield(L, -2, "height");
    g_lua.pushcclosure(L, lua_memscan_start, 0); g_lua.setfield(L, -2, "memscan_start");
    g_lua.pushcclosure(L, lua_memscan_next, 0);  g_lua.setfield(L, -2, "memscan_next");
    g_lua.pushcclosure(L, lua_memscan_list, 0);  g_lua.setfield(L, -2, "memscan_list");
    g_lua.pushvalue(L, -1);
    g_lua.setfield(L, kGlobalsIndex, "_LibraEyes");
    return 1;
}

BOOL WINAPI DllMain(HINSTANCE, DWORD reason, LPVOID) {
    if (reason == DLL_PROCESS_DETACH) {
        // must run however the addon goes away: hands the frame on if we own it
        scenehook_unregister(g_bus, g_bus_slot, false);
        g_bus_slot = -1;
    }
    return TRUE;
}

// the same helper under a second name, so a new build can sit beside one the game still has loaded
extern "C" __declspec(dllexport) int __cdecl luaopen__LibraEyes2(lua_State* L) {
    return luaopen__LibraEyes(L);
}
extern "C" __declspec(dllexport) int __cdecl luaopen__LibraEyes3(lua_State* L) {
    return luaopen__LibraEyes(L);
}
extern "C" __declspec(dllexport) int __cdecl luaopen__LibraEyes4(lua_State* L) {
    return luaopen__LibraEyes(L);
}
extern "C" __declspec(dllexport) int __cdecl luaopen__LibraEyes5(lua_State* L) {
    return luaopen__LibraEyes(L);
}
extern "C" __declspec(dllexport) int __cdecl luaopen__LibraEyes6(lua_State* L) {
    return luaopen__LibraEyes(L);
}

extern "C" __declspec(dllexport) int __cdecl luaopen__LibraEyes7(lua_State* L) {
    return luaopen__LibraEyes(L);
}
