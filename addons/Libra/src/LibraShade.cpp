// Libra's shadows under monsters that wait in the air or under the ground. Built from TargetRing 3.0.0 and its SceneHook by Broguypal
// (BSD 3-Clause, see THIRD_PARTY_NOTICES.txt); the shadows themselves (draw_shadow, lua_shadow) are Draylo's.
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <d3d8.h>
#include <cstddef>
#include <initializer_list>

#include "SceneHook.h"

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <utility>
#ifdef BENCH_CLOCK
#include <cstdlib>
#endif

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

constexpr int kGlobalsIndex = -10002;

struct LuaApi {
    fn_createtable createtable = nullptr;
    fn_pushcclosure pushcclosure = nullptr;
    fn_setfield setfield = nullptr;
    fn_pushvalue pushvalue = nullptr;
    fn_pushstring pushstring = nullptr;
    fn_gettop gettop = nullptr;
    fn_tonumber tonumber = nullptr;
    char const*(__cdecl* tolstring)(lua_State*, int, std::size_t*) = nullptr;

    bool ready() const {
        return createtable && pushcclosure && setfield && pushvalue
            && pushstring && gettop && tonumber && tolstring;
    }
};

LuaApi g_lua {};

struct Position {
    float east = 0.0f;
    float north = 0.0f;
    float height = 0.0f;
};

struct DrawVertex {
    float x;
    float y;
    float z;
    float rhw;
    DWORD color;
};

struct MotionState {
    Position pos {};
    Position velocity {};
    DWORD last_ms = 0;
    bool initialized = false;
};

struct Ring {
    bool tinted = false;                                                // (creatures: in the colours given)
    float put_up = 0, put_side = 0;                                     // (moved from where it would be: up, and to the right as it's seen)
    DWORD other = 0;                                                    // (a body on its way: whom it goes to)
    float push = 1;                                                     // (shadow images: how much further out, when others stand where they'd be)
    float swing = 0;                                                    // (shadow images: which way they face, eased, so what's behind them swings round)
    DWORD index = 0;
    float heading = 0.0f;
    bool has_heading = false;
    Position centre;
    float radius = 0.0f;
    DWORD color = 0;
    bool active = false;
    bool shadow = false;      // a soft dark patch instead (monsters up in the air, or under the ground)
    float strength = 0.0f;
    // a themed ring: a moving picture, lying flat and turning (mode 1) or standing up all round its edge (mode 2)
    int mode = 0, frames = 0;
    bool upright = false;     // a flat seal on a door
    float lift = 0;           // how high its middle is
    float face = 1000;        // which way the door faces, in degrees (0 east, 90 north), so the seal lies on it; 1000: not known, it faces the camera
    float u0 = 0, v0 = 0, u1 = 1, v1 = 1, tall = 0, spin = 0;
    // (6) mode 6, a part of a circle: from this angle, this far on; mode 7, a still picture on the ground. In degrees, clockwise from north, or with
    // `seen` from straight away from the camera (180: right in front of you), so words can be read from any side
    float from = 0, sweep = 360, out = 0;
    bool seen = false;
    bool faces = false;      // (8) its angle counts from where its owner faces
    bool along = false;      // (8) an icon that turns with the ring: its top to the middle, so it lies in the band
    char file[200] {};
    char more[200] {};       // (9) the forcefield's other pictures: their folder
    int kind = 0, cols = 0;  // (10) holograms (mode 9): which, and their colours
    float part = 0, extra = 0, extra2 = 0;
    DWORD col[4] {};
};

constexpr int kMaxRings = 144;
constexpr int ring_slices_ = 48;
constexpr int max_batch_vertices_ = 8192;
constexpr float kGroundClearance = 0.05f;
constexpr float kTwoPi = 6.28318530718f;
constexpr std::uintptr_t kDisplayHeading = 0x048;

// Ring geometry is a fraction of the entity's footprint radius so it scales from
// a hare to a dragon without retuning. Thick bright ring outside, thin ring
// inside, and a wide low-alpha glow pass underneath at the same radius.
constexpr float kMainBand = 0.075f;
constexpr float kGlowBand = 0.900f;
constexpr float kGlowAlpha = 0.200f;
constexpr float kRearFade = 0.120f;
constexpr float kFadeCurve = 0.500f;
constexpr float kRuneSize = 0.120f;
constexpr float kPulseDepth = 0.080f;          // (5) was 0.2 every 0.8 seconds: it looked like stuttering
constexpr unsigned kPulsePeriodMs = 4000;
constexpr float kInnerScale = 0.680f;
constexpr float kInnerBand = 0.030f;
constexpr float kArrowTip = 0.960f;
constexpr float kArrowBase = 0.520f;
constexpr float kArrowHalf = 0.300f;
constexpr float kArrowNotch = 0.720f;
constexpr float kSmoothBlend = 0.72f;
constexpr DWORD kMaxIndex = 0x900;
// entity+0x004 is the client's *predicted* position and leads the mesh while a
// mob runs. The display object's nameplate base is where the model is actually
// drawn, so that is preferred and 0x004 is only a fallback for unrendered
// entities. Layout per Windower's libraries/memory/types.lua.
constexpr std::uintptr_t kEntityDisplayPos = 0x004;
constexpr std::uintptr_t kEntityDisplayPtr = 0x0A0;
constexpr std::uintptr_t kDisplayNameplateBase = 0x678;
constexpr std::uintptr_t kDisplayPosition = 0x034;
constexpr std::uintptr_t kEntityTargetType = 0x0EE;
// target_type 3 covers doors, lamps and similar fixed-model objects. Their
// entity record frequently sits at a staging position well away from where the
// mesh is drawn, so the display object's own position is used instead.
constexpr unsigned char kTargetTypeObject = 3;

// 0 = use the display position, 1 = skip objects entirely, 2 = old behaviour.
int g_object_mode = 0;
Ring g_rings[kMaxRings] {};
#ifdef BENCH_CLOCK
extern "C" __declspec(dllexport) DWORD g_bench_clock;
DWORD g_bench_clock = 0;
#endif
MotionState g_motion[kMaxIndex] {};
volatile bool g_samples_fresh = false;
volatile int g_ring_count = 0;

// (8) Lua makes its list while the game may be drawing: it writes a copy of its own (w_), hands it over whole with done() (f_), and the
// drawing takes it at its start. Otherwise a frame that fell in between had only some of the rings. The lock is only held while copying
Ring w_rings[kMaxRings] {}, f_rings[kMaxRings] {};
int w_ring_count = 0, f_ring_count = 0;
bool w_fresh = false, f_fresh = false;
DWORD f_seq = 0, g_seq = 0;
SRWLOCK g_lock = SRWLOCK_INIT;
void hand_over() {
    AcquireSRWLockExclusive(&g_lock);
    for (int i = 0; i < w_ring_count; ++i) f_rings[i] = w_rings[i];
    f_ring_count = w_ring_count;
    f_fresh = f_fresh || w_fresh;
    w_fresh = false;
    ++f_seq;
    ReleaseSRWLockExclusive(&g_lock);
}
void take() {
    AcquireSRWLockExclusive(&g_lock);
    if (g_seq != f_seq) {
        g_seq = f_seq;
        for (int i = 0; i < f_ring_count; ++i) g_rings[i] = f_rings[i];
        for (int i = f_ring_count; i < kMaxRings; ++i) g_rings[i].active = false;
        g_ring_count = f_ring_count;
        if (f_fresh) g_samples_fresh = true;
        f_fresh = false;
    }
    ReleaseSRWLockExclusive(&g_lock);
}

// The scene hook owns the draw_scene patch; this module only registers a
// callback with it. See ../SceneHook/SceneHook.md.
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

long dev_GetRenderState(DWORD state, DWORD* out) {
    auto f = reinterpret_cast<fn_get_render_state>(vtable_slot(g_device, 51));
    return f ? f(d3d_device_, state, out) : -1;
}

long dev_SetRenderState(DWORD state, DWORD value) {
    auto f = reinterpret_cast<fn_set_render_state>(vtable_slot(g_device, 50));
    return f ? f(d3d_device_, state, value) : -1;
}

long dev_GetVertexShader(DWORD* out) {
    auto f = reinterpret_cast<fn_get_vertex_shader>(vtable_slot(g_device, 77));
    return f ? f(d3d_device_, out) : -1;
}

long dev_SetVertexShader(DWORD value) {
    auto f = reinterpret_cast<fn_set_vertex_shader>(vtable_slot(g_device, 76));
    return f ? f(d3d_device_, value) : -1;
}

long dev_GetTexture(DWORD stage, IDirect3DBaseTexture8** out) {
    auto f = reinterpret_cast<fn_get_texture>(vtable_slot(g_device, 60));
    return f ? f(d3d_device_, stage, reinterpret_cast<void**>(out)) : -1;
}

long dev_SetTexture(DWORD stage, void* texture) {
    auto f = reinterpret_cast<fn_set_texture>(vtable_slot(g_device, 61));
    return f ? f(d3d_device_, stage, texture) : -1;
}

long dev_DrawPrimitiveUP(DWORD type, unsigned count, void const* data, unsigned stride) {
    auto f = reinterpret_cast<fn_draw_up>(vtable_slot(g_device, 72));
    return f ? f(d3d_device_, type, count, data, stride) : -1;
}

D3DMATRIX cached_view_ {};
D3DMATRIX cached_projection_ {};
D3DMATRIX cached_view_projection_ {};
bool projection_matrices_valid_ = false;

DWORD saved_shader_ = 0;
DWORD saved_alpha_ = 0;
DWORD saved_src_ = 0;
DWORD saved_dest_ = 0;
DWORD saved_z_ = 0;
DWORD saved_lighting_ = 0;
DWORD saved_cull_ = 0;
DWORD saved_zfunc_ = 0;
DWORD saved_zwrite_ = 0;
DWORD saved_fog_ = 0;
DWORD saved_alphatest_ = 0;

IDirect3DBaseTexture8* saved_texture_ = nullptr;
bool draw_state_active_ = false;

DrawVertex batch_vertices_[max_batch_vertices_] {};
int batch_vertex_count_ = 0;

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
float ring_cos_[ring_slices_ + 1] {};
float ring_sin_[ring_slices_ + 1] {};

void build_tables() {
    for (int i = 0; i <= ring_slices_; ++i) {
        float const angle = 6.28318530718f * static_cast<float>(i) / static_cast<float>(ring_slices_);
        ring_cos_[i] = std::cos(angle);
        ring_sin_[i] = std::sin(angle);
    }
}

void flush_batch();

#if !defined(TARGETRING_CAMERA_FADE)
#define TARGETRING_CAMERA_FADE 1
#endif

// Set once per ring so every element fades on the side away from the camera.
float g_fade_hub = 0.0f;
float g_fade_span = 1.0f;

float distance_fade(float distance) {
#if TARGETRING_CAMERA_FADE
    if (g_fade_span <= 0.0f) {
        return 1.0f;
    }

    float t = (distance - g_fade_hub) / g_fade_span;
    t = std::fmax(0.0f, std::fmin(1.0f, t));
    return 1.0f - (1.0f - kRearFade) * std::pow(t, kFadeCurve);
#else
    (void)distance;
    return 1.0f;
#endif
}

struct Segment {
    float u0;
    float v0;
    float u1;
    float v1;
};

void rune_stroke(const Position& centre, float seat, float at_angle, float face_angle, float scale,
    float u0, float v0, float u1, float v1, float thick,
    const D3DVIEWPORT8& viewport, DWORD color);

bool emit_quad(const Position& a, const Position& b, const Position& c, const Position& d,
    const D3DVIEWPORT8& viewport, DWORD color);

DWORD scale_alpha(DWORD color, float scale) {
    const float alpha = static_cast<float>((color >> 24) & 0xFF) * scale;
    const DWORD clamped = static_cast<DWORD>(std::fmax(0.0f, std::fmin(255.0f, alpha)) + 0.5f);
    return (clamped << 24) | (color & 0x00FFFFFF);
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

bool begin_draw_state() {
    if (draw_state_active_) {
        return true;
    }

    if (!d3d_device_) {
        return false;
    }

    saved_texture_ = nullptr;
    dev_GetVertexShader(&saved_shader_);
    dev_GetRenderState(D3DRS_ALPHABLENDENABLE, &saved_alpha_);
    dev_GetRenderState(D3DRS_SRCBLEND, &saved_src_);
    dev_GetRenderState(D3DRS_DESTBLEND, &saved_dest_);
    dev_GetRenderState(D3DRS_ZENABLE, &saved_z_);
    dev_GetRenderState(D3DRS_LIGHTING, &saved_lighting_);
    dev_GetRenderState(D3DRS_CULLMODE, &saved_cull_);
    dev_GetRenderState(D3DRS_ZFUNC, &saved_zfunc_);
    dev_GetRenderState(D3DRS_ZWRITEENABLE, &saved_zwrite_);
    dev_GetRenderState(D3DRS_FOGENABLE, &saved_fog_);
    dev_GetRenderState(D3DRS_ALPHATESTENABLE, &saved_alphatest_);
    dev_GetTexture(0, &saved_texture_);

    dev_SetRenderState(D3DRS_ALPHATESTENABLE, FALSE);      // (the game leaves it on at times: faint edges would be cut away)
    dev_SetTexture(0, nullptr);
    dev_SetRenderState(D3DRS_ALPHABLENDENABLE, TRUE);
    dev_SetRenderState(D3DRS_SRCBLEND, D3DBLEND_SRCALPHA);
    dev_SetRenderState(D3DRS_DESTBLEND, D3DBLEND_ONE);
    // Inside draw_scene the depth buffer is still bound, unlike PostRender, so
    // the ring can be occluded by real geometry. Depth writes stay off so we do
    // not disturb anything the game draws afterwards.
    dev_SetRenderState(D3DRS_ZENABLE, TRUE);
    dev_SetRenderState(D3DRS_ZFUNC, D3DCMP_LESSEQUAL);
    dev_SetRenderState(D3DRS_ZWRITEENABLE, FALSE);
    dev_SetRenderState(D3DRS_ZWRITEENABLE, FALSE);
    dev_SetRenderState(D3DRS_LIGHTING, FALSE);
    dev_SetRenderState(D3DRS_CULLMODE, D3DCULL_NONE);
    dev_SetRenderState(D3DRS_FOGENABLE, FALSE);
    dev_SetVertexShader(D3DFVF_XYZRHW | D3DFVF_DIFFUSE);

    draw_state_active_ = true;
    return true;
}

void end_draw_state() {
    if (!draw_state_active_ || !d3d_device_) {
        return;
    }

    dev_SetTexture(0, saved_texture_);
    if (saved_texture_) {
        saved_texture_->Release();
        saved_texture_ = nullptr;
    }
    dev_SetRenderState(D3DRS_ALPHABLENDENABLE, saved_alpha_);
    dev_SetRenderState(D3DRS_SRCBLEND, saved_src_);
    dev_SetRenderState(D3DRS_DESTBLEND, saved_dest_);
    dev_SetRenderState(D3DRS_ZENABLE, saved_z_);
    dev_SetRenderState(D3DRS_LIGHTING, saved_lighting_);
    dev_SetRenderState(D3DRS_CULLMODE, saved_cull_);
    dev_SetRenderState(D3DRS_ZFUNC, saved_zfunc_);
    dev_SetRenderState(D3DRS_ZWRITEENABLE, saved_zwrite_);
    dev_SetRenderState(D3DRS_FOGENABLE, saved_fog_);
    dev_SetRenderState(D3DRS_ALPHATESTENABLE, saved_alphatest_);
    dev_SetVertexShader(saved_shader_);
    draw_state_active_ = false;
}

// (55) the plain ring and its marks, which lie round somebody too (see nearer_round): while on, each corner's depth is set as it comes
struct Around { bool on; Position c; float radius, x, left, wide; } g_around {};
float nearer_round(float rhw, Position const& c, float east, float north, float radius, float by);
void around(Position const& c, float radius, D3DVIEWPORT8 const& view) {
    float y = 0, rhw = 1; g_around = {};
    float const across = std::fabs(cached_projection_.m[0][0]) * static_cast<float>(view.Width) * 0.5f, middle = static_cast<float>(view.X) + static_cast<float>(view.Width) * 0.5f;
    if (across < 1 || !world_to_screen(c, view, g_around.x, y, rhw) || rhw <= 0) return;
    g_around.c = c; g_around.radius = radius; g_around.left = middle; g_around.wide = across; g_around.x = (g_around.x - middle) / (across * rhw); g_around.on = true;
}
void append_batch(const DrawVertex* vertices, int count) {
    if (count <= 0 || count > max_batch_vertices_) {
        return;
    }

    if (batch_vertex_count_ + count > max_batch_vertices_) {
        flush_batch();
    }

    std::memcpy(batch_vertices_ + batch_vertex_count_, vertices,
        static_cast<std::size_t>(count) * sizeof(DrawVertex));
    if (g_around.on) {
        float x = cached_view_.m[0][0], z = cached_view_.m[2][0]; float const l = std::sqrt(x * x + z * z); if (l < 0.001f) { x = 1; z = 0; } else { x /= l; z /= l; }
        for (int i = batch_vertex_count_; i < batch_vertex_count_ + count; ++i) {
            DrawVertex& v = batch_vertices_[i]; if (v.rhw <= 0) continue;
            float const off = (v.x - g_around.left) / (g_around.wide * v.rhw) - g_around.x;      // (how far to the side of them it is, in yalms)
            v.z = nearer_round(v.rhw, g_around.c, g_around.c.east + x * off, g_around.c.north + z * off, g_around.radius, 0.4f);
        }
    }
    batch_vertex_count_ += count;
}

// (8) a ring lies flat at somebody's feet, so ground that rises before it hides a part. What's hidden is drawn first, weaker
float g_through = 0;         // 0: not at all, 1: as strong as the rest
bool g_shading = false;      // (not the shadows)
void flush_batch() {
    if (batch_vertex_count_ < 3 || !d3d_device_) {
        batch_vertex_count_ = 0;
        return;
    }
    if (g_through > 0.01f && !g_shading) {
        static DrawVertex weak[max_batch_vertices_];
        for (int i = 0; i < batch_vertex_count_; ++i) { weak[i] = batch_vertices_[i]; weak[i].color = scale_alpha(weak[i].color, g_through); }
        dev_SetRenderState(D3DRS_ZFUNC, D3DCMP_GREATER);
        dev_DrawPrimitiveUP(D3DPT_TRIANGLELIST, static_cast<UINT>(batch_vertex_count_ / 3), weak, sizeof(DrawVertex));
        dev_SetRenderState(D3DRS_ZFUNC, D3DCMP_LESSEQUAL);
    }

    dev_DrawPrimitiveUP(D3DPT_TRIANGLELIST,
        static_cast<UINT>(batch_vertex_count_ / 3), batch_vertices_, sizeof(DrawVertex));
    batch_vertex_count_ = 0;
}

// Ring vertices share one ground plane, so the caller folds the constant height
// row of the view-projection into const_x..const_w once instead of per point.
bool project_flat(float d3d_x, float d3d_z,
    float const_x, float const_y, float const_z, float const_w,
    const D3DVIEWPORT8& viewport,
    float& screen_x, float& screen_y, float& screen_rhw, float& screen_z) {
    const D3DMATRIX& vp = cached_view_projection_;

    const float clip_x = d3d_x * vp.m[0][0] + d3d_z * vp.m[2][0] + const_x;
    const float clip_y = d3d_x * vp.m[0][1] + d3d_z * vp.m[2][1] + const_y;
    const float clip_z = d3d_x * vp.m[0][2] + d3d_z * vp.m[2][2] + const_z;
    const float clip_w = d3d_x * vp.m[0][3] + d3d_z * vp.m[2][3] + const_w;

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
    screen_z = std::fmax(0.0f, std::fmin(1.0f, clip_z / clip_w));
    return true;
}

// (55) the same for what lies round somebody's feet, who stands in the middle of it: its near edge and its sides come nearer, where nobody stands. What's
// under them or behind them hardly does, so their feet and legs are in front of it, as they are of the ground
float nearer(float rhw, float by);
float nearer_round(float rhw, Position const& c, float east, float north, float radius, float by) {
    float const* const v = &cached_view_projection_.m[0][0];
    float const r = std::fmax(0.1f, radius), mid = c.east * v[3] + c.height * v[7] + c.north * v[11] + v[15], ahead = std::fmax(0.0f, std::fmin(1.0f, (mid - 1.0f / rhw) / r));
    float x = cached_view_.m[0][0], z = cached_view_.m[2][0]; float const l = std::sqrt(x * x + z * z); if (l < 0.001f) { x = 1; z = 0; } else { x /= l; z /= l; }
    float const side = std::fmax(0.0f, std::fmin(1.0f, (std::fabs((east - c.east) * x + (north - c.north) * z) / r - 0.45f) / 0.25f));
    return nearer(rhw, 0.05f + (by - 0.05f) * std::fmax(ahead * ahead, side * side * (3 - 2 * side)));
}

void draw_ground_ring(const Position& centre, float radius,
    float band_width, const D3DVIEWPORT8& viewport, DWORD color) {
    if (radius <= 0.0f) {
        return;
    }

    const float inner_radius = std::fmax(radius - band_width * 0.5f, 0.01f);
    const float outer_radius = radius + band_width * 0.5f;

    const Position hub {centre.east, centre.north, centre.height - kGroundClearance};

    float hub_x = 0.0f;
    float hub_y = 0.0f;
    float hub_rhw = 1.0f;
    if (!world_to_screen(hub, viewport, hub_x, hub_y, hub_rhw) || hub_rhw <= 0.0f) {
        return;
    }

    const D3DMATRIX& vp = cached_view_projection_;
    const float const_x = hub.height * vp.m[1][0] + vp.m[3][0];
    const float const_y = hub.height * vp.m[1][1] + vp.m[3][1];
    const float const_z = hub.height * vp.m[1][2] + vp.m[3][2];
    const float const_w = hub.height * vp.m[1][3] + vp.m[3][3];

    float inner_z[ring_slices_ + 1] {};
    float outer_z[ring_slices_ + 1] {};
    float inner_w[ring_slices_ + 1] {};
    float outer_w[ring_slices_ + 1] {};
    float inner_x[ring_slices_ + 1] {};
    float inner_y[ring_slices_ + 1] {};
    float outer_x[ring_slices_ + 1] {};
    float outer_y[ring_slices_ + 1] {};
    DWORD inner_color[ring_slices_ + 1] {};
    DWORD outer_color[ring_slices_ + 1] {};
    bool resolved[ring_slices_ + 1] {};

    for (int i = 0; i <= ring_slices_; ++i) {
        const float cos_a = ring_cos_[i];
        const float sin_a = ring_sin_[i];

        float inner_rhw = 1.0f;
        float outer_rhw = 1.0f;

        const bool inner_ok = project_flat(hub.east + inner_radius * cos_a,
            hub.north + inner_radius * sin_a, const_x, const_y, const_z, const_w,
            viewport, inner_x[i], inner_y[i], inner_rhw, inner_z[i]);
        const bool outer_ok = project_flat(hub.east + outer_radius * cos_a,
            hub.north + outer_radius * sin_a, const_x, const_y, const_z, const_w,
            viewport, outer_x[i], outer_y[i], outer_rhw, outer_z[i]);
        inner_w[i] = inner_rhw;
        outer_w[i] = outer_rhw;

        resolved[i] = inner_ok && outer_ok && inner_rhw > 0.0f && outer_rhw > 0.0f;
        if (!resolved[i]) {
            continue;
        }

        inner_color[i] = inner_rhw > 0.0f
            ? scale_alpha(color, distance_fade(1.0f / inner_rhw)) : color;
        outer_color[i] = outer_rhw > 0.0f
            ? scale_alpha(color, distance_fade(1.0f / outer_rhw)) : color;
    }

    DrawVertex quad[6] {};
    for (int i = 0; i < ring_slices_; ++i) {
        if (!resolved[i] || !resolved[i + 1]) {
            continue;
        }

        if (((inner_color[i] | outer_color[i] | inner_color[i + 1] | outer_color[i + 1])
            & 0xFF000000u) == 0) {
            continue;
        }

        quad[0] = {inner_x[i], inner_y[i], inner_z[i], inner_w[i], inner_color[i]};
        quad[1] = {outer_x[i], outer_y[i], outer_z[i], outer_w[i], outer_color[i]};
        quad[2] = {inner_x[i + 1], inner_y[i + 1], inner_z[i + 1], inner_w[i + 1], inner_color[i + 1]};
        quad[3] = {inner_x[i + 1], inner_y[i + 1], inner_z[i + 1], inner_w[i + 1], inner_color[i + 1]};
        quad[4] = {outer_x[i], outer_y[i], outer_z[i], outer_w[i], outer_color[i]};
        quad[5] = {outer_x[i + 1], outer_y[i + 1], outer_z[i + 1], outer_w[i + 1], outer_color[i + 1]};

        append_batch(quad, 6);
    }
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

bool live_position(DWORD index, Position& out, float* heading_out, bool shown_only = false) {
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
        if (shown_only) {
            return false;         // the game isn't drawing it: long gone, or too far
        }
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

// Only reached when the entity array cannot supply a live position. Lua's
// coordinates are the server-side value (~2 Hz), so they are extrapolated by
// velocity between samples rather than used raw.
Position smooth_ring_position(DWORD index, Position const& target) {
    if (index == 0 || index >= kMaxIndex) {
        return target;
    }

    MotionState& state = g_motion[index];
    DWORD const now = GetTickCount();

    float dt = 0.016f;
    if (state.initialized && state.last_ms != 0 && now > state.last_ms) {
        dt = static_cast<float>(now - state.last_ms) * 0.001f;
        dt = std::fmin(std::fmax(dt, 0.001f), 0.05f);
    }

    if (!state.initialized) {
        state.pos = target;
        state.initialized = true;
        state.last_ms = now;
        return state.pos;
    }

    if (g_samples_fresh) {
        if (dt > 0.0f) {
            state.velocity.east = (target.east - state.pos.east) / dt;
            state.velocity.north = (target.north - state.pos.north) / dt;
            state.velocity.height = (target.height - state.pos.height) / dt;
        }

        state.pos = target;
        state.last_ms = now;
        return state.pos;
    }

    Position predicted = state.pos;
    predicted.east += state.velocity.east * dt;
    predicted.north += state.velocity.north * dt;
    predicted.height += state.velocity.height * dt;

    state.pos.east = predicted.east + (target.east - predicted.east) * (1.0f - kSmoothBlend);
    state.pos.north = predicted.north + (target.north - predicted.north) * (1.0f - kSmoothBlend);
    state.pos.height = predicted.height + (target.height - predicted.height) * (1.0f - kSmoothBlend);
    state.last_ms = now;
    return state.pos;
}

// A flat triangle on the ground just outside the ring, pointing along the
// entity's heading. Built in world space so it foreshortens with the ring.
void draw_facing_arrow(const Position& centre, float radius, float heading,
    const D3DVIEWPORT8& viewport, DWORD color) {
    const float fx = std::cos(heading);
    const float fy = std::sin(heading);
    const float sx = -fy;
    const float sy = fx;
    const float height = centre.height - kGroundClearance;

    auto point = [&](float forward, float side) {
        return Position{
            centre.east + fx * radius * forward + sx * radius * side,
            centre.north + fy * radius * forward + sy * radius * side,
            height,
        };
    };

    const Position tip = point(kArrowTip, 0.0f);
    const Position left = point(kArrowBase, kArrowHalf);
    const Position right = point(kArrowBase, -kArrowHalf);
    const Position notch = point(kArrowNotch, 0.0f);

    emit_quad(tip, left, notch, notch, viewport, color);
    emit_quad(tip, notch, right, right, viewport, color);

}

bool emit_quad(const Position& a, const Position& b, const Position& c, const Position& d,
    const D3DVIEWPORT8& viewport, DWORD color) {
    const Position corners[4] = {a, b, c, d};
    DrawVertex screen[4] {};

    for (int i = 0; i < 4; ++i) {
        float rhw = 1.0f;
        float depth = 0.0f;
        if (!world_to_screen(corners[i], viewport, screen[i].x, screen[i].y, rhw, depth)) {
            return false;
        }

        screen[i].z = depth;
        screen[i].rhw = rhw;
        screen[i].color = rhw > 0.0f
            ? scale_alpha(color, distance_fade(1.0f / rhw))
            : color;
    }

    DrawVertex quad[6] = {
        screen[0], screen[1], screen[2],
        screen[0], screen[2], screen[3],
    };
    append_batch(quad, 6);
    return true;
}

// Runes are laid out in a local 2D frame: u runs radially outward from the
// channel centre, v runs tangentially. That keeps the glyph upright relative to
// the ring no matter where it sits, and lets the shape be written as plain
// line segments.
void rune_stroke(const Position& centre, float seat, float at_angle, float face_angle, float scale,
    float u0, float v0, float u1, float v1, float thick,
    const D3DVIEWPORT8& viewport, DWORD color) {
    const float px = std::cos(at_angle);
    const float py = std::sin(at_angle);
    const float ox = std::cos(face_angle);
    const float oy = std::sin(face_angle);
    const float tx = -oy;
    const float ty = ox;
    const float height = centre.height - kGroundClearance;

    const float du = (u1 - u0) * scale;
    const float dv = (v1 - v0) * scale;
    const float length = std::sqrt(du * du + dv * dv);
    if (length <= 0.0001f) {
        return;
    }

    const float nu = -dv / length * thick * scale * 0.5f;
    const float nv = du / length * thick * scale * 0.5f;

    auto point = [&](float u, float v) {
        return Position{
            centre.east + px * seat + ox * u + tx * v,
            centre.north + py * seat + oy * u + ty * v,
            height,
        };
    };

    emit_quad(
        point(u0 * scale + nu, v0 * scale + nv),
        point(u1 * scale + nu, v1 * scale + nv),
        point(u1 * scale - nu, v1 * scale - nv),
        point(u0 * scale - nu, v0 * scale - nv),
        viewport, color);
}

// Outlined diamond at the tail with a double chevron ahead of it, drawn in a
// frame aligned to the entity's facing rather than to its own position, so both
// flank runes point the same way.
void draw_ring_marker(const Position& centre, float radius, float at_angle, float face_angle,
    const D3DVIEWPORT8& viewport, DWORD color) {
    const float seat = radius * (1.0f + kInnerScale) * 0.5f;
    const float scale = radius * kRuneSize;
    const float thick = 0.20f;

    static const Segment glyph[] = {
        {-1.55f,  0.00f, -1.10f,  0.42f},
        {-1.10f,  0.42f, -0.65f,  0.00f},
        {-0.65f,  0.00f, -1.10f, -0.42f},
        {-1.10f, -0.42f, -1.55f,  0.00f},

        {-0.35f, -0.70f,  0.30f,  0.00f},
        { 0.30f,  0.00f, -0.35f,  0.70f},

        { 0.45f, -0.70f,  1.10f,  0.00f},
        { 1.10f,  0.00f,  0.45f,  0.70f},
    };

    for (Segment const& segment : glyph) {
        rune_stroke(centre, seat, at_angle, face_angle, scale,
            segment.u0, segment.v0, segment.u1, segment.v1, thick, viewport, color);
    }
}

// A soft dark disc on the ground, darkest in the middle and gone at its edge. It lies a little nearer the camera than the ground does,
// so small bumps don't cut into it, while anybody standing there still covers it.
void draw_shadow(const Position& centre, float radius, float strength, const D3DVIEWPORT8& viewport) {
    constexpr int kSteps = 6;
    static float const at[kSteps + 1] = {0.0f, 0.22f, 0.42f, 0.60f, 0.76f, 0.90f, 1.0f};
    static float const dark[kSteps + 1] = {1.0f, 0.96f, 0.86f, 0.66f, 0.38f, 0.12f, 0.0f};
    const D3DMATRIX& proj = cached_projection_;
    DrawVertex row[2][ring_slices_ + 1] {};
    bool fine[2][ring_slices_ + 1] {};
    for (int k = 0; k <= kSteps; ++k) {
        int const now = k & 1;
        DWORD const color = static_cast<DWORD>(strength * dark[k] * 255.0f + 0.5f) << 24;
        for (int i = 0; i <= ring_slices_; ++i) {
            Position const p {centre.east + radius * at[k] * ring_cos_[i], centre.north + radius * at[k] * ring_sin_[i], centre.height - kGroundClearance};
            DrawVertex& v = row[now][i];
            fine[now][i] = world_to_screen(p, viewport, v.x, v.y, v.rhw, v.z);
            if (!fine[now][i]) continue;
            v.color = color;
            if (std::fabs(proj.m[2][3]) > 0.0001f) {
                float const depth = std::fmax(0.3f, 1.0f / v.rhw - 0.5f);
                v.z = std::fmax(0.0f, std::fmin(1.0f, (proj.m[2][2] * depth / proj.m[2][3] + proj.m[3][2]) / depth));
            }
        }
        if (k == 0) continue;
        int const was = 1 - now;
        for (int i = 0; i < ring_slices_; ++i) {
            if (!fine[was][i] || !fine[was][i + 1] || !fine[now][i] || !fine[now][i + 1]) continue;
            DrawVertex const quad[6] = {row[was][i], row[now][i], row[was][i + 1], row[was][i + 1], row[now][i], row[now][i + 1]};
            append_batch(quad, 6);
        }
    }
}

DWORD g_frame = 0;
struct Picture { IDirect3DTexture8* tex = nullptr; char file[220] {}; float u = 1, v = 1, aspect = 1; DWORD used = 0, tried = 0; bool there = false; };
constexpr int kPictures = 320;     // (eight themes of twenty pictures each, and some to spare)
int g_loads = 0;                    // read in this frame: two at most, so a new theme never holds the game up
Picture g_pictures[kPictures];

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
    if (g_loads >= 2) return &none;
    ++g_loads;
    if (oldest->there && oldest->used == g_frame) return &none;             // (all of them are in this very frame)
    if (oldest->tex) oldest->tex->Release();
    *oldest = Picture {};
    std::strcpy(oldest->file, file);                         // (220 long; what comes in is never longer)
    oldest->there = true; oldest->used = oldest->tried = g_frame;
    picture_load(dev, *oldest);
    return oldest;
}


struct TexVertex { float x, y, z, rhw; DWORD color; float u, v; };
void pictures_out(IDirect3DDevice8* dev, TexVertex* out, int count) {
    dev->DrawPrimitiveUP(D3DPT_TRIANGLELIST, static_cast<UINT>(count / 3), out, sizeof(TexVertex));
    if (g_through <= 0.01f) return;
    DWORD const k = static_cast<DWORD>(std::fmin(1.0f, g_through) * 256.0f);
    for (int i = 0; i < count; ++i) {
        DWORD const c = out[i].color;
        out[i].color = ((c >> 24) * k >> 8) << 24 | ((c >> 16 & 255) * k >> 8) << 16 | ((c >> 8 & 255) * k >> 8) << 8 | (c & 255) * k >> 8;
    }
    dev->SetRenderState(D3DRS_ZFUNC, D3DCMP_GREATER);
    dev->DrawPrimitiveUP(D3DPT_TRIANGLELIST, static_cast<UINT>(count / 3), out, sizeof(TexVertex));
    dev->SetRenderState(D3DRS_ZFUNC, D3DCMP_LESSEQUAL);
}
constexpr int kThemeSlices = 48, kThemeRows = 4;
int ifloor(float v) { int const i = static_cast<int>(v); return v < i ? i - 1 : i; }
float nearer(float rhw, float by) {                        // the depth of a point pulled a little toward the camera, so bumps in the ground don't cut it
    const D3DMATRIX& proj = cached_projection_;
    float const depth = std::fmax(0.3f, 1.0f / rhw - by);
    return std::fmax(0.0f, std::fmin(1.0f, (proj.m[2][2] * depth / proj.m[2][3] + proj.m[3][2]) / depth));
}

// where a ring goes: right where the game draws its owner; a door, which it may not, where the game says it is
float seal_pull(Ring const& r) { return r.face < 999 ? 1.0f : 1.0f + 0.8f * r.radius; }      // (one that faces the camera needs more, or its edge sinks into the door)
bool where_at(Ring const& r, Position& out);
void put_at(Position& p, float up, float side) {
    if (up == 0 && side == 0) return;
    float x = cached_view_.m[0][0], z = cached_view_.m[2][0]; float const l = std::sqrt(x * x + z * z); if (l < 0.001f) { x = 1; z = 0; } else { x /= l; z /= l; }
    p.height -= up; p.east += x * side; p.north += z * side;
}
bool where_is(Ring const& r, Position& out) { if (!where_at(r, out)) return false; put_at(out, r.put_up, r.put_side); return true; }
bool where_at(Ring const& r, Position& out) {
    if (r.mode == 5) { out = r.centre; return std::isfinite(out.east + out.north + out.height); }
    if (live_position(r.index, out, nullptr, true)) return true;
    if (r.upright) { out = r.centre; return std::isfinite(out.east + out.north + out.height); }
    return live_position(r.index, out, nullptr);
}
// a point of a standing seal: its own right is the camera's, its up is up
Position on_seal(Position const& c, Ring const& r, float across, float up) {
    float const lift = r.lift;
    float x = cached_view_.m[0][0], z = cached_view_.m[2][0], l = std::sqrt(x * x + z * z);
    if (l < 0.001f) { x = 1; z = 0; l = 1; }
    if (r.face < 999) {                                    // along the door, going the way that's right for the camera
        float const a = r.face * 0.01745329252f, ax = -std::sin(a), az = std::cos(a), way = ax * x + az * z < 0 ? -1.0f : 1.0f;
        x = ax * way; z = az * way; l = 1;
    }
    return {c.east + x / l * across, c.north + z / l * across, c.height - lift - up};
}
// a point of the strip on the floor before a door: across it (the camera's right), and out from it. c is its middle
Position on_strip(Position const& c, Ring const& r, float across, float out) {
    float const a = r.face * 0.01745329252f, nx = std::cos(a), nz = std::sin(a);
    float const way = -nz * cached_view_.m[0][0] + nx * cached_view_.m[2][0] < 0 ? -1.0f : 1.0f;
    return {c.east - nz * way * across + nx * out, c.north + nx * way * across + nz * out, c.height - kGroundClearance};
}
void draw_strip_line(Position const& c, Ring const& r, const D3DVIEWPORT8& viewport) {
    float const w = r.radius, h = r.tall / 2, half = 0.03f;
    float const from[4][2] = {{-w, -h}, {w, -h}, {w, h}, {-w, h}};
    for (int e = 0; e < 4; ++e) {
        float const* const a = from[e]; float const* const b = from[(e + 1) % 4];
        float const l = std::fmax(0.01f, std::sqrt((b[0] - a[0]) * (b[0] - a[0]) + (b[1] - a[1]) * (b[1] - a[1]))), dx = (b[0] - a[0]) / l, dy = (b[1] - a[1]) / l;
        DrawVertex row[2] {}; bool fine[2] {};
        for (int i = 0; i <= 12; ++i) {
            float const at = -half + (l + 2 * half) * static_cast<float>(i) / 12;
            DrawVertex now[2] {}; bool ok[2] {};
            for (int s = 0; s < 2; ++s) {
                float const off = s ? half : -half;
                ok[s] = world_to_screen(on_strip(c, r, a[0] + dx * at - dy * off, a[1] + dy * at + dx * off), viewport, now[s].x, now[s].y, now[s].rhw, now[s].z);
                if (ok[s]) now[s].z = nearer(now[s].rhw, 0.4f);
                now[s].color = r.color;
            }
            if (i > 0 && ok[0] && ok[1] && fine[0] && fine[1]) {
                DrawVertex const q[6] = {row[0], row[1], now[0], now[0], row[1], now[1]};
                append_batch(q, 6);
            }
            row[0] = now[0]; row[1] = now[1]; fine[0] = ok[0]; fine[1] = ok[1];
        }
    }
}
void draw_seal_line(Position const& c, Ring const& r, const D3DVIEWPORT8& viewport) {
    float const half = std::fmax(0.02f, r.radius * 0.022f);
    DrawVertex row[2] {}; bool fine[2] {};
    for (int i = 0; i <= ring_slices_; ++i) {
        DrawVertex now[2] {}; bool ok[2] {};
        for (int s = 0; s < 2; ++s) {
            float const at = r.radius + (s ? half : -half);
            ok[s] = world_to_screen(on_seal(c, r, at * ring_cos_[i], at * ring_sin_[i]), viewport, now[s].x, now[s].y, now[s].rhw, now[s].z);
            if (ok[s]) now[s].z = nearer(now[s].rhw, seal_pull(r));
            now[s].color = r.color;
        }
        if (i > 0 && ok[0] && ok[1] && fine[0] && fine[1]) {
            DrawVertex const q[6] = {row[0], row[1], now[0], now[0], row[1], now[1]};
            append_batch(q, 6);
        }
        row[0] = now[0]; row[1] = now[1]; fine[0] = ok[0]; fine[1] = ok[1];
    }
}

// (6) where an angle round a ring is
void way_to(Ring const& r, float degrees, float& east, float& north) {
    float const a = degrees * 0.01745329252f, s = std::sin(a), c = std::cos(a);
    if (!r.seen) { east = s; north = c; return; }
    float rx = cached_view_.m[0][0], rz = cached_view_.m[2][0], l = std::sqrt(rx * rx + rz * rz);
    if (l < 0.001f) { rx = 1; rz = 0; l = 1; }
    rx /= l; rz /= l;
    float fx = cached_view_.m[0][2], fz = cached_view_.m[2][2];
    // which way is away, and which is right, goes by the projection: the game's camera looks down the other end of its own axis
    if (cached_projection_.m[2][3] < 0) { fx = -fx; fz = -fz; }
    if (cached_projection_.m[0][0] < 0) { rx = -rx; rz = -rz; }
    float fl = std::sqrt(fx * fx + fz * fz);
    if (fl < 0.001f) { fx = -rz; fz = rx; fl = 1; }                // (straight down: any way will do)
    east = rx * s + fx / fl * c; north = rz * s + fz / fl * c;
}
void draw_arc(Position const& c, Ring const& r, const D3DVIEWPORT8& viewport) {
    float const half = r.tall / 2;
    int const steps = static_cast<int>(std::fmax(2.0f, std::fmin(64.0f, std::fabs(r.sweep) / 5.6f)));
    DrawVertex row[2] {}; bool fine[2] {};
    for (int i = 0; i <= steps; ++i) {
        float e = 0, n = 0;
        way_to(r, r.from + r.sweep * static_cast<float>(i) / static_cast<float>(steps), e, n);
        DrawVertex now[2] {}; bool ok[2] {};
        for (int s = 0; s < 2; ++s) {
            float const at = std::fmax(0.01f, r.radius + (s ? half : -half));
            ok[s] = world_to_screen(Position {c.east + e * at, c.north + n * at, c.height - kGroundClearance}, viewport, now[s].x, now[s].y, now[s].rhw, now[s].z);
            if (ok[s]) now[s].z = nearer_round(now[s].rhw, c, c.east + e * at, c.north + n * at, r.radius, 0.4f);
            now[s].color = r.color;
        }
        if (i > 0 && ok[0] && ok[1] && fine[0] && fine[1]) {
            DrawVertex const q[6] = {row[0], row[1], now[0], now[0], row[1], now[1]};
            append_batch(q, 6);
        }
        row[0] = now[0]; row[1] = now[1]; fine[0] = ok[0]; fine[1] = ok[1];
    }
}
void draw_icon(IDirect3DDevice8* dev, Position const& c, Ring const& given, const D3DVIEWPORT8& viewport) {
    Picture const* const pic = picture(dev, given.file);
    if (!pic->tex) return;
    Ring r = given;
    if (r.faces) { Position at {}; float heading = 0; if (live_position(r.index, at, &heading)) r.from += 90.0f + heading * 57.29577951f; }
    float e = 0, n = 0, re = 0, rn = 0, fe = 0, fn = 0;
    way_to(r, r.from, e, n);
    Ring upright = r; upright.seen = true;                             // (always the right way up for the camera)
    way_to(upright, 90, re, rn); way_to(upright, 0, fe, fn);
    if (r.along) {                                                     // its top to the middle; its right the way that reads, not mirrored
        float const reads = re * fn - rn * fe;
        fe = -e; fn = -n; re = -n; rn = e;
        if ((re * fn - rn * fe) * reads < 0) { re = -re; rn = -rn; }
    }
    float const h = r.tall / 2, w = h * pic->aspect;
    constexpr int kCut = 4;                                            // (in pieces: a big one near the camera would bend otherwise)
    TexVertex v[kCut + 1][kCut + 1]; bool ok[kCut + 1][kCut + 1];
    DWORD const g = static_cast<DWORD>(std::fmin(1.0f, r.strength) * 255.0f + 0.5f), color = g << 24 | g << 16 | g << 8 | g;
    for (int y = 0; y <= kCut; ++y) for (int x = 0; x <= kCut; ++x) {
        float const a = static_cast<float>(x) / kCut, b = static_cast<float>(y) / kCut, side = (2 * a - 1) * w, far_ = (1 - 2 * b) * h;
        TexVertex& q = v[y][x];
        ok[y][x] = world_to_screen(Position {c.east + e * r.out + re * side + fe * far_, c.north + n * r.out + rn * side + fn * far_, c.height - kGroundClearance}, viewport, q.x, q.y, q.rhw, q.z);
        if (ok[y][x]) q.z = nearer_round(q.rhw, c, c.east + e * r.out + re * side + fe * far_, c.north + n * r.out + rn * side + fn * far_, r.out + h, 0.45f);
        q.color = color; q.u = a * pic->u; q.v = b * pic->v;
    }
    TexVertex out[kCut * kCut * 6]; int count = 0;
    for (int y = 0; y < kCut; ++y) for (int x = 0; x < kCut; ++x) {
        if (!ok[y][x] || !ok[y][x + 1] || !ok[y + 1][x] || !ok[y + 1][x + 1]) continue;
        TexVertex const six[6] = {v[y][x], v[y + 1][x], v[y][x + 1], v[y][x + 1], v[y + 1][x], v[y + 1][x + 1]};
        std::memcpy(out + count, six, sizeof(six)); count += 6;
    }
    if (count == 0) return;
    dev->SetTexture(0, pic->tex);
    pictures_out(dev, out, count);
}

// (9) a forcefield that comes up out of the ring, with one number on it, always on the side you see: hexes that light up as waves go through them, a line of
// light going up, a bright rim that's a gauge as well, and sparks. out: how far it's up (0-1, a little over as it springs), lift: how many seconds it's
// been there, sweep: how much of its rim is lit
struct Wall { IDirect3DDevice8* dev; Position c; D3DVIEWPORT8 const* view; Ring look; TexVertex out[6 * 48 * 10]; int n; };
void wall_out(Wall& w, IDirect3DTexture8* tex) {
    if (w.n > 0) { w.dev->SetTexture(0, tex); w.dev->DrawPrimitiveUP(D3DPT_TRIANGLELIST, static_cast<UINT>(w.n / 3), w.out, sizeof(TexVertex)); }
    w.n = 0;
}
bool wall_at(Wall const& w, float degrees, float radius, float up, TexVertex& q) {
    float e = 0, n = 0;
    way_to(w.look, degrees, e, n);
    if (!world_to_screen(Position {w.c.east + e * radius, w.c.north + n * radius, w.c.height - kGroundClearance - up}, *w.view, q.x, q.y, q.rhw, q.z)) return false;
    q.z = nearer(q.rhw, 0.05f);
    return true;
}
DWORD lit(DWORD color, float k, float cover) {                         // its colour as light; cover: how much of what's behind it takes away
    auto one = [&](int s) { return static_cast<DWORD>(std::fmin(255.0f, (color >> s & 255) * std::fmax(0.0f, k)) + 0.5f); };
    return static_cast<DWORD>(std::fmin(1.0f, std::fmax(0.0f, cover)) * 255.0f + 0.5f) << 24 | one(16) << 16 | one(8) << 8 | one(0);
}
DWORD paler(DWORD color, float k) {                                    // toward white
    auto one = [&](int s) { float const v = static_cast<float>(color >> s & 255); return static_cast<DWORD>(v + (255.0f - v) * k + 0.5f); };
    return (color & 0xFF000000u) | one(16) << 16 | one(8) << 8 | one(0);
}
void wall_quad(Wall& w, TexVertex const& a, TexVertex const& b, TexVertex const& d, TexVertex const& e) {
    if (w.n + 6 > static_cast<int>(sizeof(w.out) / sizeof(w.out[0]))) return;
    TexVertex const six[6] = {a, d, b, b, d, e};
    std::memcpy(w.out + w.n, six, sizeof(six)); w.n += 6;
}
void draw_field(IDirect3DDevice8* dev, Position const& c, Ring const& r, const D3DVIEWPORT8& viewport, float t) {
    char name[220];
    std::snprintf(name, sizeof(name), "%shex.png", r.more); Picture const* const hex = picture(dev, name);
    std::snprintf(name, sizeof(name), "%sdot.png", r.more); Picture const* const dot = picture(dev, name);
    Picture const* const number = picture(dev, r.file);
    if (!hex->tex || !dot->tex) return;
    float const up = r.out, high = r.tall * up, s = r.strength;
    if (high < 0.01f || s <= 0.004f) return;
    static Wall w; w.dev = dev; w.c = c; w.view = &viewport; w.look = Ring {}; w.look.seen = true; w.n = 0;
    constexpr int kRound = 48, kRows = 10;
    float const age = r.lift, half_u = dot->u * 0.5f, half_v = dot->v * 0.5f, spin = std::fmod(t * 7.0f, 360.0f);
    float const birth = std::exp(-age * 2.2f);                         // (brighter as it comes up)
    static TexVertex grid[kRows + 1][kRound + 1]; static bool ok[kRows + 1][kRound + 1]; static float shine[kRows + 1][kRound + 1], glow[kRows + 1];
    float const scan = std::fmod(t, 2.6f) / 1.5f * r.tall, wave = std::fmod(t, 4.0f) / 4.0f * 360.0f;
    for (int k = 0; k <= kRows; ++k) {
        float const h = high * static_cast<float>(k) / kRows, f = static_cast<float>(k) / kRows;
        glow[k] = 0.30f * (1 - f) * (1 - f) * (1 - f) + 0.05f;
        for (int i = 0; i <= kRound; ++i) {
            float const a = 360.0f * i / kRound + spin;
            ok[k][i] = wall_at(w, a, r.radius, h, grid[k][i]);
            float const rad = a * 0.01745329252f, off = std::fmod(a - wave + 1080.0f, 360.0f), ds = (h - scan) / (r.tall * 0.09f), de = (high - h) / (r.tall * 0.10f);
            float const spark = std::fmax(0.0f, std::sin(rad * 3 + t * 1.7f) * std::sin(rad * 5 - t * 1.1f + h * 7));
            float v = 0.26f + 0.30f * (1 - f) + 0.75f * std::exp(-ds * ds) + 0.70f * spark * spark + 0.55f * std::exp(-de) + 0.55f * std::exp(-(360.0f - off) / 38.0f) + 1.1f * birth;
            float const front = std::cos((a - 180.0f) * 0.01745329252f);        // (calmer behind the number)
            if (front > 0.5f) v *= 1.0f - 0.55f * std::fmin(1.0f, (front - 0.5f) / 0.3f);
            shine[k][i] = v * s;
        }
    }
    for (int pass = 0; pass < 2; ++pass) {                             // its light, then its hexes
        for (int k = 0; k < kRows; ++k) for (int i = 0; i < kRound; ++i) {
            if (!ok[k][i] || !ok[k][i + 1] || !ok[k + 1][i] || !ok[k + 1][i + 1]) continue;
            TexVertex q[4] = {grid[k + 1][i], grid[k + 1][i + 1], grid[k][i], grid[k][i + 1]};
            for (int j = 0; j < 4; ++j) {
                int const row = j < 2 ? k + 1 : k, col = i + (j & 1);
                if (pass == 0) { q[j].u = half_u; q[j].v = half_v; q[j].color = lit(r.color, glow[row] * s * (1 + birth), 0.10f * s); }
                else {
                    q[j].u = static_cast<float>(i + (j & 1)) / kRound * hex->u;
                    q[j].v = std::fmax(0.0f, 1.0f - high * row / kRows / (r.tall * 1.12f)) * hex->v;
                    q[j].color = lit(paler(r.color, std::fmin(0.6f, shine[row][col] * 0.35f)), shine[row][col], 0.30f * std::fmin(1.0f, shine[row][col]));
                }
            }
            wall_quad(w, q[0], q[1], q[2], q[3]);
        }
        wall_out(w, pass == 0 ? dot->tex : hex->tex);
    }
    // lines of light: its rim (the lit part of it from the front, both ways round), one at the foot, and the one that goes up
    auto line = [&](float at, float thick, float k_on, float k_off, float lit_part, float soft) {
        TexVertex was[2] {}; bool had = false;
        for (int i = 0; i <= 96; ++i) {
            float const a = -180.0f + 360.0f * i / 96 + 180.0f;         // 0-360, the front at 180
            float const from_front = std::fabs(a - 180.0f) / 180.0f;
            float const on = lit_part >= 1 ? 1.0f : std::fmin(1.0f, std::fmax(0.0f, (lit_part - from_front) * 24.0f + 0.5f));
            float const k = (k_off + (k_on - k_off) * on) * s;
            TexVertex now[2];
            bool const good = wall_at(w, a, r.radius, std::fmax(0.0f, at - thick), now[0]) && wall_at(w, a, r.radius, at + thick, now[1]);
            now[0].u = now[1].u = half_u; now[0].v = 0.02f * dot->v; now[1].v = 0.98f * dot->v;
            now[0].color = now[1].color = lit(paler(r.color, 0.45f * on), k, 0.35f * std::fmin(1.0f, k) * soft);
            if (had && good) wall_quad(w, was[1], now[1], was[0], now[0]);
            was[0] = now[0]; was[1] = now[1]; had = good;
        }
        wall_out(w, dot->tex);
    };
    line(high, r.tall * 0.030f, 1.25f + 0.8f * birth, 0.22f, r.sweep, 1);
    line(high, r.tall * 0.085f, 0.45f, 0.05f, r.sweep, 0);             // (its glow)
    line(0.02f, r.tall * 0.040f, 0.8f, 0.8f, 1, 0);
    if (scan < high) line(scan, r.tall * 0.014f, 0.75f, 0.75f, 1, 0);
    // as it comes up, a wave runs out over the ground
    if (age < 0.6f) {
        float const q = age / 0.6f, at = r.radius * (1.0f + 1.7f * (1 - (1 - q) * (1 - q))), thick = r.radius * 0.16f * (1 - q * 0.5f), k = (1 - q) * (1 - q) * 1.1f * s;
        TexVertex was[2] {}; bool had = false;
        for (int i = 0; i <= 64; ++i) {
            TexVertex now[2];
            bool const good = wall_at(w, 360.0f * i / 64, at - thick, 0, now[0]) && wall_at(w, 360.0f * i / 64, at + thick, 0, now[1]);
            now[0].u = now[1].u = half_u; now[0].v = 0.02f * dot->v; now[1].v = 0.98f * dot->v;
            for (TexVertex& v : now) { v.z = nearer(v.rhw, 0.4f); v.color = lit(paler(r.color, 0.3f), k, 0); }
            if (had && good) wall_quad(w, was[0], now[0], was[1], now[1]);
            was[0] = now[0]; was[1] = now[1]; had = good;
        }
        wall_out(w, dot->tex);
    }
    // sparks that go up in it
    float const across = cached_projection_.m[0][0] < 0 ? -cached_projection_.m[0][0] : cached_projection_.m[0][0];
    for (int i = 0; i < 26; ++i) {
        auto any = [&](int salt) { float const v = std::sin(static_cast<float>(i * 127 + salt * 311) * 0.713f) * 43758.55f; return v - std::floor(v); };
        float const life = std::fmod(t * (0.22f + 0.30f * any(1)) + any(2), 1.0f), a = any(3) * 360.0f + t * (any(4) - 0.5f) * 40.0f;
        TexVertex q;
        if (!wall_at(w, a, r.radius * (0.90f + 0.16f * any(5)), life * r.tall * 1.25f * up, q)) continue;
        float const size = (0.010f + 0.014f * any(6)) * r.tall * q.rhw * across * viewport.Width * 0.5f, k = std::sin(life * 3.14159f) * (0.5f + 0.5f * std::sin(t * 9 + i)) * 1.3f * s;
        TexVertex z[4] = {q, q, q, q};
        float const tall = size * (1.0f + 2.2f * any(7));              // (some are little streaks)
        z[0].x -= size; z[0].y -= tall; z[1].x += size; z[1].y -= tall; z[2].x -= size; z[2].y += tall; z[3].x += size; z[3].y += tall;
        for (int j = 0; j < 4; ++j) { z[j].u = (j & 1) * dot->u; z[j].v = (j >> 1) * dot->v; z[j].color = lit(paler(r.color, 0.5f), k, 0); }
        wall_quad(w, z[0], z[1], z[2], z[3]);
    }
    wall_out(w, dot->tex);
    // the number: it opens like a display once the field is nearly up, flickers as it does, and now and then once more
    if (!number->tex) return;
    float const open = std::fmin(1.0f, std::fmax(0.0f, (age - 0.28f) / 0.22f)), eased = 1 - (1 - open) * (1 - open);
    if (eased <= 0.01f) return;
    float const twitch = std::fmod(t, 5.3f);
    bool const jump = (age < 0.85f && std::sin(age * 71.0f) > 0.55f) || twitch < 0.05f || (twitch > 0.11f && twitch < 0.14f);
    float const tall = r.spin * eased * std::fmin(1.0f, up), wide = r.spin * number->aspect, reach = wide * 0.5f / (r.radius * 1.03f) * 57.29577951f;
    float const middle = high * 0.56f, k = s * (jump ? 0.45f : 0.94f + 0.06f * std::sin(t * 23.0f));
    constexpr int kPieces = 14, kBands = 6;
    static TexVertex face[kBands + 1][kPieces + 1]; static bool there[kBands + 1][kPieces + 1];
    for (int y = 0; y <= kBands; ++y) {
        float const shake = jump ? 2.2f * std::sin(static_cast<float>(y * 37) + t * 90.0f) : 0.0f;
        for (int x = 0; x <= kPieces; ++x) {
            float const a = static_cast<float>(x) / kPieces, b = static_cast<float>(y) / kBands;
            there[y][x] = wall_at(w, 180.0f + reach * (1 - 2 * a) + shake, r.radius * 1.03f, middle + tall * (0.5f - b), face[y][x]);
            if (there[y][x]) face[y][x].z = nearer(face[y][x].rhw, 0.12f);
            face[y][x].u = a * number->u; face[y][x].v = b * number->v;
            face[y][x].color = lit(paler(r.color, 0.62f), k * 1.2f, k);
        }
    }
    for (int y = 0; y < kBands; ++y) for (int x = 0; x < kPieces; ++x)
        if (there[y][x] && there[y][x + 1] && there[y + 1][x] && there[y + 1][x + 1]) wall_quad(w, face[y][x], face[y][x + 1], face[y + 1][x], face[y + 1][x + 1]);
    wall_out(w, number->tex);
}

// (10) holograms: hexes and lines of light in the shape of what they tell you
// kind 1 a dome over it: sweep/part: how much time is left, its light sinks with it; up to four colours go round it
// kind 2 a zone on the ground: as far as something reaches, all round or a wedge of it, with a low wall at its edge; part: how nearly it's done
// kind 3 a shell close round somebody: part: how whole it is; as it goes (up falls) it flies apart
// kind 4 a charge that rises in a ring: part: how full; its thirds are marked, each with its own colour
// kind 5 a panel standing on a part of a circle: part: how good that side is
// kind 6 an alarm: rings that beat out over the ground, a low glow and a beam you see from afar
// kind 7 a scan: up: how far it has gone, up over somebody and back
// kind 8 a burst of light, rising: age: since when
constexpr int kHoloRound = 72, kHoloRows = 14;
struct Sheet { TexVertex v[kHoloRows + 1][kHoloRound + 1]; bool ok[kHoloRows + 1][kHoloRound + 1]; };
TexVertex h_out[6 * kHoloRound * kHoloRows];
int h_n = 0;
struct Holo {
    IDirect3DDevice8* dev; Position c; D3DVIEWPORT8 const* view; Ring const* r; Ring north, front;
    float half_u, half_v, dot_u, dot_v; IDirect3DTexture8 *dot, *hex; float hex_u, hex_v;
    void out(IDirect3DTexture8* tex) { if (h_n > 0) { dev->SetTexture(0, tex); dev->DrawPrimitiveUP(D3DPT_TRIANGLELIST, static_cast<UINT>(h_n / 3), h_out, sizeof(TexVertex)); } h_n = 0; }
    void quad(TexVertex const& a, TexVertex const& b, TexVertex const& d, TexVertex const& e, IDirect3DTexture8* tex) {
        if (h_n + 6 > static_cast<int>(sizeof(h_out) / sizeof(h_out[0]))) out(tex);
        TexVertex const six[6] = {a, d, b, b, d, e}; std::memcpy(h_out + h_n, six, sizeof(six)); h_n += 6;
    }
    // degrees: from north, clockwise (front: from the camera, 180 nearest)
    bool at(float degrees, float radius, float up, TexVertex& q, float pull, bool facing = false) const {
        float e = 0, n = 0; way_to(facing ? front : north, degrees, e, n);
        if (!world_to_screen(Position {c.east + e * radius, c.north + n * radius, c.height - kGroundClearance - up}, *view, q.x, q.y, q.rhw, q.z)) return false;
        q.z = nearer(q.rhw, pull); return true;
    }
    DWORD color(float degrees, float t) const {                        // up to four, going round
        int const n = r->cols;
        if (n <= 1) return r->col[0];
        float p = (degrees + t * 24.0f) / 360.0f * n; p -= std::floor(p / n) * n;
        int const i = static_cast<int>(p) % n, j = (i + 1) % n; float k = p - std::floor(p); k = std::fmin(1.0f, std::fmax(0.0f, (k - 0.3f) / 0.4f));
        return mixed(r->col[i], r->col[j], k);
    }
    static DWORD mixed(DWORD a, DWORD b, float k) {
        auto one = [&](int s) { return static_cast<DWORD>((a >> s & 255) * (1 - k) + (b >> s & 255) * k + 0.5f) << s; };
        return 0xFF000000u | one(16) | one(8) | one(0);
    }
    // a line of light along a part of a circle, standing (how high it is) or lying (how wide). k(degrees) -> how bright
    template <class K, class C> void hoop(float radius, float up, float thick, float from, float sweep, bool lying, float cover, K k, C col, bool facing = false, float pull = 0.05f) {
        int const n = static_cast<int>(std::fmax(8.0f, 96 * std::fabs(sweep) / 360));
        TexVertex was[2] {}; bool had = false;
        for (int i = 0; i <= n; ++i) {
            float const a = from + sweep * i / n, b = k(a);
            TexVertex now[2];
            bool const good = lying ? at(a, std::fmax(0.01f, radius - thick), up, now[0], pull, facing) && at(a, radius + thick, up, now[1], pull, facing)
                : at(a, radius, std::fmax(0.0f, up - thick), now[0], pull, facing) && at(a, radius, up + thick, now[1], pull, facing);
            now[0].u = now[1].u = half_u; now[0].v = 0.02f * dot_v; now[1].v = 0.98f * dot_v;
            now[0].color = now[1].color = lit(col(a), b, cover * std::fmin(1.0f, b));
            if (had && good) quad(was[1], now[1], was[0], now[0], dot);
            was[0] = now[0]; was[1] = now[1]; had = good;
        }
        out(dot);
    }
    // a line of light from one place to another, both (degrees, radius, up)
    void beam(float a0, float r0, float u0, float a1, float r1, float u1, float thick, DWORD col, float k, float pull = 0.05f, float k_end = -1) {
        TexVertex p, q; if (!at(a0, r0, u0, p, pull) || !at(a1, r1, u1, q, pull)) return;
        float dx = q.x - p.x, dy = q.y - p.y, l = std::sqrt(dx * dx + dy * dy); if (l < 0.5f) return;
        float const across = std::fabs(cached_projection_.m[0][0]) * view->Width * 0.5f; dx /= l; dy /= l;
        TexVertex z[4] = {p, p, q, q}; float const w0 = thick * p.rhw * across, w1 = thick * q.rhw * across;
        z[0].x -= dy * w0; z[0].y += dx * w0; z[1].x += dy * w0; z[1].y -= dx * w0; z[2].x -= dy * w1; z[2].y += dx * w1; z[3].x += dy * w1; z[3].y -= dx * w1;
        for (int j = 0; j < 4; ++j) { z[j].u = half_u; z[j].v = (j & 1 ? 0.98f : 0.02f) * dot_v; z[j].color = lit(col, j > 1 && k_end >= 0 ? k_end : k, 0); }
        quad(z[0], z[1], z[2], z[3], dot);
    }
    void spark(float a, float radius, float up, float size, float tall, DWORD col, float k, float pull = 0.05f) {
        TexVertex q; if (k <= 0.01f || !at(a, radius, up, q, pull)) return;
        float const s = size * q.rhw * std::fabs(cached_projection_.m[0][0]) * view->Width * 0.5f, l = s * tall;
        TexVertex z[4] = {q, q, q, q};
        z[0].x -= s; z[0].y -= l; z[1].x += s; z[1].y -= l; z[2].x -= s; z[2].y += l; z[3].x += s; z[3].y += l;
        for (int j = 0; j < 4; ++j) { z[j].u = (j & 1) * dot_u; z[j].v = (j >> 1) * dot_v; z[j].color = lit(col, k, 0); }
        quad(z[0], z[1], z[2], z[3], dot);
    }
};
float some(int i, int salt) { float const v = std::sin(static_cast<float>(i * 127 + salt * 311) * 0.713f) * 43758.55f; return v - std::floor(v); }
float faces_you(float a) { float const c = std::cos((a - 180.0f) * 0.01745329252f); return c * c; }        // (a: seen from the camera)
float bell(float x) { return std::exp(-x * x); }
float upto(float x) { return std::fmin(1.0f, std::fmax(0.0f, x)); }

// one of the sixteen pictures of a sheet, facing you: size half as high as it is, wide: how wide of that (below 0: from behind), lean in radians
void sprite(Holo& h, Picture const& sheet, int cell, float a, float radius, float up, float size, float wide, float lean, DWORD col, float k, float cover, float pull = 0.03f) {
    TexVertex q; if (k <= 0.01f || !h.at(a, radius, up, q, pull)) return;
    float const w = size * wide * q.rhw * std::fabs(cached_projection_.m[0][0]) * h.view->Width * 0.5f, l = size * q.rhw * std::fabs(cached_projection_.m[1][1]) * h.view->Height * 0.5f, cs = std::cos(lean), sn = std::sin(lean);
    TexVertex z[4]; for (int i = 0; i < 4; ++i) { float const x = i & 1 ? 1.0f : -1.0f, y = i & 2 ? 1.0f : -1.0f; z[i] = q; z[i].x += x * cs * w - y * sn * l; z[i].y += x * sn * w + y * cs * l; z[i].u = ((cell & 3) + (i & 1)) * 0.25f * sheet.u; z[i].v = ((cell >> 2 & 3) + (i >> 1)) * 0.25f * sheet.v; z[i].color = lit(col, k, cover); }
    h.quad(z[0], z[1], z[2], z[3], sheet.tex); h.out(sheet.tex);
}
// a monster that can be magic bursted, in other ways than the dome. All of them run out with the time (part)
// 9: runes fly round it in three circles, and go out one by one. 10: a seal on the ground and one overhead that close in on it. 11: pillars of light that go out one by one
void dome_runes(IDirect3DDevice8* dev, Holo& h, Ring const& r, float t) {      // the dome's: two circles of them round it, and one that rides down on its edge as it drains
    char name[220]; std::snprintf(name, sizeof(name), "%sglyphs.png", r.more); Picture const* const g = picture(dev, name); if (!g->tex) return;
    float const R = r.radius, H = r.tall, part = upto(r.part), open = upto(r.out), birth = std::exp(-r.lift * 2.4f), s = r.strength * upto(r.out * 1.4f), hurry = part < 0.25f ? 0.65f + 0.55f * std::fabs(std::sin(t * 8)) : 1.0f;
    for (int ring = 0; ring < 3; ++ring) {
        bool const rides = ring == 2; float const f = rides ? std::fmin(part, 0.62f) : 0.14f + 0.30f * ring, left = rides ? 1.0f : upto((part - f) * 9 + 0.35f), gone = 1 - left; if (left <= 0) continue;
        int const many = rides ? 7 : 8 - ring; float const way = ring & 1 ? -1.0f : 1.0f, q = f * 1.5707963f * open, rad = R * (std::cos(q) + 0.16f + 0.25f * gone), high = H * std::sin(q) + (rides ? H * 0.02f : 0), size = std::fmax(0.11f, std::fmin(0.75f, R * 0.155f)) * (rides ? 1.15f : 0.95f);
        for (int i = 0; i < many; ++i) {
            float const a = 360.0f * i / many + ring * 17 + t * (rides ? 46.0f : 26.0f) * way, bob = H * 0.018f * std::sin(t * 2.0f + i * 1.9f + ring), pulse = 0.85f + 0.25f * std::sin(t * 3.3f + i * 2.1f + ring * 1.3f);
            DWORD const c2 = r.col[r.cols > 1 ? (i + ring) % r.cols : 0]; int const cell = (i * 5 + ring * 3) & 15;
            for (int e = 2; e >= 1; --e) sprite(h, *g, cell, a - e * 6.0f * way, rad, high + bob, size, 1, 0, c2, 0.24f / e * s * left, 0);
            h.spark(a, rad, high + bob, size * 1.6f, 1, c2, 0.34f * pulse * s * left); h.out(h.dot);
            sprite(h, *g, cell, a, rad, high + bob, size * (1 + 0.5f * birth + 0.6f * gone), 1, 0, paler(c2, 0.30f), ((rides ? 1.5f : 1.35f) + birth) * pulse * hurry * s * left, 0.62f * s * left);
        }
    }
}
void draw_burst(IDirect3DDevice8* dev, Holo& h, Ring const& r, float t) {
    char name[220]; int const kind = r.kind; float const R = r.radius, H = r.tall, up = r.out, age = r.lift, part = upto(r.part), birth = std::exp(-age * 2.4f), s = r.strength * upto(up * 1.4f), hurry = part < 0.25f ? 0.65f + 0.55f * std::fabs(std::sin(t * 8)) : 1.0f;
    auto one = [&](int i) { return r.col[r.cols > 1 ? i % r.cols : 0]; };
    // the ring on the ground, as with the dome: it empties from one side round to the other
    h.hoop(R, 0.03f, 0.07f, 0, 360, true, 0.3f, [&](float a) { float q = std::fmod(a + 360.0f, 360.0f); if (q > 180) q = 360 - q; return (q / 180 <= part ? 1.05f + 0.6f * birth : 0.05f) * s; }, [&](float a) { return paler(h.color(a + 180, t), 0.35f); }, true, 0.4f);
    if (kind == 9) {
        std::snprintf(name, sizeof(name), "%sglyphs.png", r.more); Picture const* const g = picture(dev, name); if (!g->tex) return;
        for (int ring = 0; ring < 3; ++ring) {
            int const many = 7 - ring; float const way = ring & 1 ? -1.0f : 1.0f, rad = R * (1.02f - 0.13f * ring) * (0.4f + 0.6f * upto(up)), high = H * (0.22f + 0.30f * ring), size = std::fmax(0.12f, std::fmin(0.55f, R * 0.13f)) * (1 - 0.08f * ring);
            for (int i = 0; i < many; ++i) {
                float const luck = std::fmod(i * 0.618f + ring * 0.37f, 1.0f), left = upto((part * 1.04f - luck * 0.96f) * 14), gone = 1 - left; if (gone >= 1) continue;
                float const a = 360.0f * i / many + t * (34.0f + 8 * ring) * way, bob = H * 0.03f * std::sin(t * 2.0f + i * 1.9f + ring), pulse = 0.85f + 0.25f * std::sin(t * 3.3f + i * 2.1f + ring * 1.3f);
                DWORD const c2 = one(i + ring);
                for (int e = 2; e >= 1; --e) sprite(h, *g, i * 5 + ring * 3, a - e * 7.0f * way, rad, high + bob, size, 1, 0, c2, 0.22f / e * s * left, 0);
                sprite(h, *g, i * 5 + ring * 3, a, rad, high + bob + gone * H * 0.25f, size * (1 + 0.5f * birth + 0.9f * gone), 1, 0, paler(c2, 0.35f), (1.25f + birth) * pulse * hurry * s * left, 0.30f * s * left);
                h.spark(a, rad, high + bob, size * 1.5f, 1, c2, 0.26f * pulse * s * left); h.out(h.dot);
            }
        }
    } else if (kind == 10) {
        std::snprintf(name, sizeof(name), "%sseal.png", r.more); Picture const* const g = picture(dev, name); if (!g->tex) return;
        for (int q = 0; q < 2; ++q) {
            float const size = R * (q ? 0.42f + 0.40f * part : 0.35f + 0.85f * part) * (0.3f + 0.7f * upto(up)) * (1 + 0.25f * birth), high = q ? H * (0.45f + 0.75f * part) : 0.05f, turn = (t * (q ? -26.0f : 18.0f) + 200 * (1 - part)) * 0.0174533f;
            constexpr int kN = 10; TexVertex v[kN + 1][kN + 1]; bool ok[kN + 1][kN + 1];
            for (int y = 0; y <= kN; ++y) for (int x = 0; x <= kN; ++x) { float const X = x * 2.0f / kN - 1, Y = y * 2.0f / kN - 1, a = std::atan2(X, Y) + turn; ok[y][x] = h.at(a * 57.29578f, std::sqrt(X * X + Y * Y) * size, high, v[y][x], 0.35f); v[y][x].u = x * g->u / kN; v[y][x].v = y * g->v / kN; v[y][x].color = lit(paler(h.color(a * 57.29578f, t), 0.25f), (1.15f + 1.2f * birth) * hurry * s, 0.28f * s); }
            for (int y = 0; y < kN; ++y) for (int x = 0; x < kN; ++x) if (ok[y][x] && ok[y][x + 1] && ok[y + 1][x] && ok[y + 1][x + 1]) h.quad(v[y][x], v[y][x + 1], v[y + 1][x], v[y + 1][x + 1], g->tex);
            h.out(g->tex);
        }
        float const low = R * (0.35f + 0.85f * part) * 0.78f, top2 = R * (0.42f + 0.40f * part) * 0.78f, high = H * (0.45f + 0.75f * part);
        for (int i = 0; i < 6; ++i) { float const a = i * 60.0f + t * 18 + 200 * (1 - part); h.beam(a, low, 0.05f, a + 40, top2, high, 0.018f * std::fmax(1.0f, R * 0.5f), one(i), 0.75f * hurry * s, 0.05f, 0.35f * hurry * s); }
        h.out(h.dot);
    } else {
        int const many = 12;
        for (int i = 0; i < many; ++i) {
            float const luck = std::fmod(i * 0.618f, 1.0f), left = upto((part * 1.04f - luck * 0.96f) * 12); if (left <= 0) continue;
            float const a = 360.0f * i / many + t * 9.0f, tall = H * (0.95f + 0.45f * some(i, 3)) * upto(up) * (1 + 0.4f * birth), k = (0.8f + 0.3f * std::sin(t * 3 + i * 1.7f)) * hurry * s * left; DWORD const c2 = one(i); float const wide = std::fmax(0.05f, R * 0.045f);
            h.beam(a, R, 0, a, R * 0.96f, tall, wide * 2.6f, c2, 0.34f * k, 0.05f, 0); h.beam(a, R, 0, a, R * 0.96f, tall * 0.92f, wide, paler(c2, 0.45f), 1.15f * k, 0.06f, 0);
            h.spark(a, R, 0.04f, wide * 5, 0.6f, c2, 0.8f * k); float const go = std::fmod(t * 0.6f + some(i, 8), 1.0f); h.spark(a, R, tall * go, wide * 1.6f, 2.0f, paler(c2, 0.6f), std::sin(go * 3.14159f) * 1.4f * k);
        }
        h.out(h.dot);
        for (int q = 0; q < 2; ++q) { float const go = std::fmod(t * 0.45f + q * 0.5f, 1.0f); h.hoop(R * (1.25f - 1.05f * go), 0.05f, 0.05f + 0.04f * R * go, 0, 360, true, 0, [&](float) { return std::sin(go * 3.14159f) * 0.8f * s; }, [&](float a) { return h.color(a, t); }, false, 0.4f); }
    }
    for (int i = 0; i < 30; ++i) { float const life = std::fmod(t * (0.22f + 0.30f * some(i, 1)) + some(i, 2), 1.0f), a = some(i, 3) * 360 + t * 24; h.spark(a, R * (1.0f - 0.55f * life), H * (0.05f + 1.0f * life), H * 0.008f, 1.7f, paler(one(i), 0.5f), std::sin(life * 3.14159f) * 1.1f * s * (i < 30 * part + 3)); }      // (light drawn in to it, and up)
    h.out(h.dot);
}
void draw_holo(IDirect3DDevice8* dev, Position const& c, Ring const& r, const D3DVIEWPORT8& viewport, float t) {
    char name[220];
    std::snprintf(name, sizeof(name), "%shex.png", r.more); Picture const* const hex = picture(dev, name);
    std::snprintf(name, sizeof(name), "%sdot.png", r.more); Picture const* const dot = picture(dev, name);
    if (!hex->tex || !dot->tex || r.strength <= 0.004f) return;
    static Holo h; h.dev = dev; h.c = c; h.view = &viewport; h.r = &r; h.north = Ring {}; h.front = Ring {}; h.front.seen = true;
    h.dot = dot->tex; h.hex = hex->tex; h.half_u = dot->u * 0.5f; h.half_v = dot->v * 0.5f; h.dot_u = dot->u; h.dot_v = dot->v; h.hex_u = hex->u; h.hex_v = hex->v; h_n = 0;
    int const kind = r.kind;
    float const s = r.strength, R = r.radius, H = r.tall, up = r.out, age = r.lift, part = upto(r.part), birth = std::exp(-age * 2.4f);
    bool const round = std::fabs(r.sweep) >= 359.5f;
    auto col = [&](float a) { return h.color(a, t); };
    dev->SetTextureStageState(0, D3DTSS_ADDRESSU, D3DTADDRESS_WRAP);   // (the hexes go round as often as it takes)

    if (kind >= 9) { draw_burst(dev, h, r, t); return; }
    if (kind == 1 || kind == 3 || kind == 4 || kind == 5) {            // a sheet of hexes
        int const kRound = kind == 1 ? 60 : kind == 5 ? 20 : 48;       // (no finer than it needs: six games at once)
        static Sheet g; static float shine[kHoloRows + 1][kHoloRound + 1], glow[kHoloRows + 1][kHoloRound + 1]; static DWORD tint[kHoloRound + 1];
        float const spin = kind == 5 ? 0 : std::fmod(t * (kind == 3 ? -14.0f : kind == 1 ? 5.0f : 9.0f), 360.0f), from = round ? 0 : r.from;
        float const open = kind == 3 ? 1 : upto(up), rise = kind == 3 ? 1 : up;
        float const tiles = kind == 5 ? std::fmax(0.12f, std::fabs(r.sweep) / 360) * (R > 2.4f ? 2.0f : 1.0f) : R > 3.4f ? 2.0f : 1.0f;
        float const scan = std::fmod(t, 2.8f) / 1.7f, wave = std::fmod(t, 4.4f) / 4.4f * 360.0f;
        auto place = [&](float f, float& rad, float& ht) {             // f: 0 at the ground, 1 at the top
            if (kind == 1) { float const q = f * 1.5707963f * open; rad = R * std::cos(q); ht = H * std::sin(q); }
            else if (kind == 3) { float const q = -0.72f + f * (1.5707963f + 0.72f); rad = R * std::cos(q) * (0.93f + 0.07f * std::sin(q)); ht = H * (std::sin(q) + 0.6594f) / 1.6594f; }
            else if (kind == 5) { rad = R + 0.12f * H * f * f; ht = H * rise * f; }
            else { rad = R; ht = H * rise * f; }
        };
        for (int k = 0; k <= kHoloRows; ++k) {
            float const f = static_cast<float>(k) / kHoloRows; float rad = 0, ht = 0; place(f, rad, ht);
            for (int i = 0; i <= kRound; ++i) {
                float const p = static_cast<float>(i) / kRound, a = from + (round ? 360.0f : r.sweep) * p + spin, ra = a * 0.01745329252f;
                if (k == 0) tint[i] = col(a);
                TexVertex& v = g.v[k][i];
                g.ok[k][i] = h.at(a, rad, ht, v, 0.05f);
                v.u = p * tiles * h.hex_u; v.v = std::fmax(0.0f, 1.0f - f * (kind == 1 ? 0.98f : kind == 3 ? 0.90f : 0.80f)) * h.hex_v;
                float const sp = std::fmax(0.0f, std::sin(ra * 3 + t * 1.6f) * std::sin(ra * 5 - t * 1.2f + f * 9)), off = std::fmod(a - wave + 1080.0f, 360.0f);
                float b = 0, gl = 0;
                if (kind == 1) {
                    float const left = upto((part - f) * 9 + 0.5f), edge = bell((f - part) / 0.05f);        // (its light sinks as the time goes)
                    b = left * (0.44f + 0.45f * bell((f - scan) / 0.10f) + 0.55f * sp * sp + 0.45f * std::exp(-(360.0f - off) / 34.0f)) + 1.1f * edge * (part < 0.985f) + 1.0f * birth;      // (over the line nothing's left of it: it drains with the time)
                    b *= 1 - 0.75f * f * f; gl = (0.26f * (1 - f) * (1 - f) * (1 - f) + 0.05f) * left + 0.12f * edge;
                    if (r.extra > 0.5f) { b *= 0.55f; gl *= 0.6f; }        // (quieter, for the runes round it)
                    if (part < 0.25f) b *= 0.7f + 0.5f * std::fabs(std::sin(t * 8));        // (nearly over: it flickers)
                } else if (kind == 3) {
                    float const face = std::fabs(std::sin(ra * 0.5f)); (void)face;
                    b = 0.24f + 0.60f * bell((f - scan) / 0.08f) + 0.75f * sp * sp + 0.40f * std::exp(-(360.0f - off) / 30.0f) + 1.4f * birth + 1.5f * r.extra;
                    gl = 0.05f + 0.07f * (1 - f) + 0.25f * r.extra;
                } else if (kind == 4) {
                    float const full = upto((part - f) * 16 + 0.5f), stream = std::pow(std::fmax(0.0f, std::sin(ra * 4 + f * 9 - t * 5.2f)), 6.0f);
                    b = full * (0.37f + 0.95f * stream + 0.5f * sp * sp) + 1.0f * bell((f - part) / 0.045f) * (part > 0.01f) + 1.6f * r.extra * full;
                    gl = full * (0.10f + 0.20f * stream + 0.35f * r.extra) + 0.03f * full;
                    int const third = f < 0.3334f ? 0 : f < 0.6667f ? 1 : 2;
                    (void)third;
                } else {
                    float const side = bell((p - 0.5f) * 1.7f);
                    b = (0.12f + 0.75f * part) * (0.45f + 0.55f * (1 - f)) + part * (0.6f * bell((f - scan) / 0.07f) + 0.55f * sp * sp) + 0.6f * birth;
                    b *= 0.55f + 0.45f * side; gl = (0.05f + 0.30f * part) * (1 - f) * (1 - f) + 0.02f;
                }
                shine[k][i] = b * s; glow[k][i] = gl * s;
            }
        }
        auto of = [&](int k, int i) -> DWORD {
            if (kind != 4 || r.cols < 3) return tint[i];
            float const f = static_cast<float>(k) / kHoloRows; return f < 0.30f ? r.col[0] : f < 0.64f ? r.col[1] : r.col[2];
        };
        bool const apart = kind == 3 && up < 0.995f; float const gone = kind == 3 ? 1 - upto(up) : 0, hurt = kind == 3 ? 1 - part : 0;
        for (int pass = 0; pass < 2; ++pass) {
            for (int k = 0; k < kHoloRows; ++k) for (int i = 0; i < kRound; ++i) {
                if (!g.ok[k][i] || !g.ok[k][i + 1] || !g.ok[k + 1][i] || !g.ok[k + 1][i + 1]) continue;
                TexVertex q[4] = {g.v[k + 1][i], g.v[k + 1][i + 1], g.v[k][i], g.v[k][i + 1]};
                float keep = 1, shell = 1;
                if (kind == 3) {                                       // in pieces three wide: some are gone when it's hurt, all of them fly off when it breaks
                    int const piece = (i / 3) * 31 + k / 2 * 7; float const luck = some(piece, 3);
                    if (hurt > 0.01f) { float const l = luck - hurt * 0.75f; keep = l < 0 ? 0.10f : 1; if (l >= 0 && l < 0.10f) shell = 1.7f; }
                    if (apart && r.extra2 > 0.5f) {                     // it breaks
                        float const a = 360.0f * (i / 3 * 3 + 1.5f) / kRound + spin, away = gone * (0.5f + 1.3f * luck) * R, drop = gone * gone * (0.2f + 0.9f * some(piece, 5)) * H * 0.5f;
                        for (int j = 0; j < 4; ++j) {
                            float rad = 0, ht = 0; place(static_cast<float>(j < 2 ? k + 1 : k) / kHoloRows, rad, ht);
                            float const b = 360.0f * (i + (j & 1)) / kRound + spin, small = 1 - 0.55f * gone;
                            TexVertex z; if (!h.at(a + (b - a) * small, rad + away, std::fmax(0.0f, ht - drop), z, 0.05f)) { keep = 0; break; }
                            q[j].x = z.x; q[j].y = z.y; q[j].z = z.z; q[j].rhw = z.rhw;
                        }
                        keep *= (1 - gone) * (1 - gone); shell = 1.8f;
                    } else if (apart) keep *= upto((up - luck * 0.75f) * 5);        // it comes together
                }
                if (keep <= 0.01f) continue;
                for (int j = 0; j < 4; ++j) {
                    int const row = j < 2 ? k + 1 : k, cl = i + (j & 1); float const b = shine[row][cl] * keep * shell;
                    if (pass == 0) { q[j].u = h.half_u; q[j].v = h.half_v; q[j].color = lit(of(row, cl), glow[row][cl] * keep * shell, 0.08f * s * keep * (kind == 1 ? upto((part - static_cast<float>(row) / kHoloRows) * 9 + 0.5f) : 1)); }
                    else q[j].color = lit(paler(of(row, cl), std::fmin(0.6f, b * 0.35f)), b, 0.26f * std::fmin(1.0f, b));
                }
                h.quad(q[0], q[1], q[2], q[3], pass == 0 ? h.dot : h.hex);
            }
            h.out(pass == 0 ? h.dot : h.hex);
        }
        if (kind == 1) {
            float const on = s * upto(up);
            h.hoop(R, 0.03f, 0.10f, 0, 360, true, 0.3f, [&](float a) { float q = std::fmod(a + 360.0f, 360.0f); if (q > 180) q = 360 - q; return (q / 180 <= part ? 1.15f + 0.6f * birth : 0.05f) * on; }, [&](float a) { return paler(col(a + 180), 0.35f); }, true, 0.4f);
            float rad = 0, ht = 0; place(std::fmax(0.02f, part), rad, ht);
            if (part < 0.985f && rad > 0.05f) h.hoop(rad, ht, H * 0.014f, 0, 360, false, 0.2f, [&](float) { return 1.1f * on; }, [&](float a) { return paler(col(a), 0.5f); });
        
        if (r.extra > 0.5f) { h.out(h.dot); dome_runes(dev, h, r, t); }
    } else if (kind == 3) {
            if (!apart) h.hoop(R * 0.76f, 0.03f, 0.05f, 0, 360, true, 0.2f, [&](float) { return (0.55f + 0.6f * r.extra) * s; }, col, false, 0.4f);
        } else if (kind == 4) {
            float const on = s * upto(up);
            h.hoop(R, 0.02f, 0.035f, 0, 360, true, 0.2f, [&](float) { return 0.7f * on; }, [&](float) { return r.col[0]; }, false, 0.4f);
            for (int m = 1; m <= 3; ++m) {
                float const there = upto((part * 3 - m + 0.02f) * 30); if (there <= 0) continue;      // (not before you have it)
                DWORD const cl = r.cols >= 3 ? r.col[m - 1] : r.col[0];
                h.hoop(R, H * rise * m / 3, 0.028f, 0, 360, false, 0.25f, [&](float) { return (1.15f + 0.8f * r.extra) * there * on; }, [&](float) { return paler(cl, 0.35f); });
            }
        } else {
            float const on = s * upto(up);
            h.hoop(R + 0.12f * H, H * rise, 0.022f + 0.02f * part, r.from, r.sweep, false, 0.25f, [&](float a) { return (0.25f + 1.1f * part) * on * (0.4f + 0.6f * bell((a - r.from - r.sweep / 2) / (r.sweep * 0.42f))); }, [&](float) { return paler(r.col[0], 0.35f * part); });
            h.hoop(R, 0.03f, 0.03f + 0.05f * part, r.from, r.sweep, true, 0.2f, [&](float) { return (0.35f + 0.8f * part) * on; }, [&](float) { return r.col[0]; }, false, 0.4f);
            for (int e = 0; e < 2; ++e) h.beam(r.from + r.sweep * e, R, 0, r.from + r.sweep * e, R + 0.12f * H, H * rise, 0.02f, paler(r.col[0], 0.3f), (0.25f + 0.7f * part) * on);
            h.out(h.dot);
            // the light goes along the ground, toward it
            if (part > 0.5f) for (int q = 0; q < 3; ++q) { float const g2 = std::fmod(t * 0.7f + q / 3.0f, 1.0f); h.hoop(R * (1.45f - 0.45f * g2), 0.03f, 0.045f, r.from + 14, r.sweep - 28, true, 0, [&](float) { return std::sin(g2 * 3.14159f) * 0.8f * on * part; }, [&](float) { return r.col[0]; }, false, 0.4f); }
        }
        float const on = s * upto(up) * (kind == 5 ? part : 1);        // sparks that go up in it
        if (kind != 3) for (int i = 0; i < (kind == 1 ? 40 : 26); ++i) {
            float const life = std::fmod(t * (0.20f + 0.30f * some(i, 1)) + some(i, 2), 1.0f), a = (round ? some(i, 3) * 360 : r.from + r.sweep * some(i, 3)) + t * (some(i, 4) - 0.5f) * 30, big = kind == 1 ? H * 0.007f : 0.013f;
            float const top = kind == 4 ? std::fmax(0.1f, part) * 1.15f : kind == 1 ? 0.15f + 0.65f * part : 1.1f;
            h.spark(a, R * (0.93f + 0.10f * some(i, 5)), life * H * top, big * (0.7f + some(i, 6)), 1 + 2 * some(i, 7), paler(kind == 4 && r.cols >= 3 ? r.col[life * top * 3 < 1 ? 0 : life * top * 3 < 2 ? 1 : 2] : col(a), 0.5f), std::sin(life * 3.14159f) * (0.5f + 0.5f * std::sin(t * 9 + i)) * 1.3f * on);
        }
        h.out(h.dot);
        if (age < 0.7f && kind != 5) { float const q = age / 0.7f; h.hoop(R * (1 + 0.9f * (1 - (1 - q) * (1 - q))), 0.02f, R * 0.09f, 0, 360, true, 0, [&](float) { return (1 - q) * (1 - q) * 1.1f * s; }, [&](float a) { return paler(col(a), 0.3f); }, false, 0.4f); }
    } else if (kind == 2) {                                            // a zone
        float const from = round ? 0 : r.from, sweep = round ? 360 : r.sweep, on = s * upto(up), beat = 0.75f + 0.25f * std::sin(t * (5 + 7 * part));
        constexpr int kFloor = 9;
        static Sheet g; static float b[kHoloRows + 1];
        for (int k = 0; k <= kFloor; ++k) {                         // its floor: faint, waves going out, brighter as far as it's got
            float const f = static_cast<float>(k) / kFloor, w = std::pow(std::fmax(0.0f, std::sin((f * 3.0f - t * 0.55f) * 6.28318f)), 5.0f);
            b[k] = (0.05f + 0.10f * f * f + 0.10f * w + (f <= part ? 0.10f : 0)) * on;
            for (int i = 0; i <= kHoloRound; ++i) g.ok[k][i] = h.at(from + sweep * i / kHoloRound, std::fmax(0.05f, f * R), 0.02f, g.v[k][i], 0.4f);
        }
        for (int k = 0; k < kFloor; ++k) for (int i = 0; i < kHoloRound; ++i) {
            if (!g.ok[k][i] || !g.ok[k][i + 1] || !g.ok[k + 1][i] || !g.ok[k + 1][i + 1]) continue;
            TexVertex q[4] = {g.v[k + 1][i], g.v[k + 1][i + 1], g.v[k][i], g.v[k][i + 1]};
            for (int j = 0; j < 4; ++j) { q[j].u = h.half_u; q[j].v = h.half_v; q[j].color = lit(r.col[0], b[j < 2 ? k + 1 : k], 0.05f * on); }
            h.quad(q[0], q[1], q[2], q[3], h.dot);
        }
        h.out(h.dot);
        static float const at[5] = {0, 0.12f, 0.35f, 0.7f, 1.0f}, gl[5] = {0.55f, 0.32f, 0.15f, 0.05f, 0};       // its wall
        static TexVertex w[5][kHoloRound + 1]; static bool ok[5][kHoloRound + 1];
        float const tiles = std::fmax(1.0f, std::floor(std::fabs(sweep) / 360 * R * 0.8f + 0.5f));
        for (int k = 0; k < 5; ++k) for (int i = 0; i <= kHoloRound; ++i) {
            ok[k][i] = h.at(from + sweep * i / kHoloRound, R, H * up * at[k], w[k][i], 0.05f);
            w[k][i].u = static_cast<float>(i) / kHoloRound * tiles * h.hex_u; w[k][i].v = (0.95f - 0.42f * at[k]) * h.hex_v;
        }
        for (int pass = 0; pass < 2; ++pass) {
            for (int k = 0; k < 4; ++k) for (int i = 0; i < kHoloRound; ++i) {
                if (!ok[k][i] || !ok[k][i + 1] || !ok[k + 1][i] || !ok[k + 1][i + 1]) continue;
                TexVertex q[4] = {w[k + 1][i], w[k + 1][i + 1], w[k][i], w[k][i + 1]};
                for (int j = 0; j < 4; ++j) {
                    int const row = j < 2 ? k + 1 : k; float const wave = 0.5f + 0.5f * std::sin((i + (j & 1)) * 6.28318f / kHoloRound * 6 - t * 3);
                    if (pass == 0) { q[j].u = h.half_u; q[j].v = h.half_v; q[j].color = lit(r.col[0], gl[row] * on * beat, 0.10f * on * (1 - at[row])); }
                    else q[j].color = lit(paler(r.col[0], 0.2f), (0.45f + 0.55f * wave) * (1 - at[row]) * on * 1.1f, 0.2f * on * (1 - at[row]));
                }
                h.quad(q[0], q[1], q[2], q[3], pass == 0 ? h.dot : h.hex);
            }
            h.out(pass == 0 ? h.dot : h.hex);
        }
        float const thick = std::fmin(0.16f, 0.05f + R * 0.008f);
        h.hoop(R, 0.03f, thick, from, sweep, true, 0.35f, [&](float) { return 1.25f * on * beat; }, [&](float) { return paler(r.col[0], 0.3f); }, false, 0.4f);
        if (part > 0.01f && part < 0.995f) h.hoop(R * part, 0.03f, thick, from, sweep, true, 0.1f, [&](float) { return 0.85f * on; }, [&](float) { return paler(r.col[0], 0.55f); }, false, 0.4f);
        if (!round) { for (int e = 0; e < 2; ++e) for (int q = 0; q < 8; ++q) h.beam(from + sweep * e, R * q / 8, 0.02f, from + sweep * e, R * (q + 1) / 8, 0.02f, thick * 0.7f, paler(r.col[0], 0.3f), 1.0f * on * beat, 0.4f); h.out(h.dot); }
    } else if (kind == 6) {                                            // an alarm
        float const beat = std::fmod(t * 1.25f, 1.0f), hit = std::exp(-beat * 5) + 0.6f * std::exp(-std::fmod(beat + 0.78f, 1.0f) * 7), on = s * upto(up);
        for (int q = 0; q < 2; ++q) { float const g2 = std::fmod(beat + q * 0.22f, 1.0f); h.hoop(R * (0.7f + 1.9f * g2), 0.02f, R * 0.10f, 0, 360, true, 0.15f, [&](float) { return (1 - g2) * (1 - g2) * (q ? 0.7f : 1.3f) * on; }, col, false, 0.4f); }
        h.hoop(R, 0.03f, 0.05f, 0, 360, true, 0.3f, [&](float) { return (0.55f + 0.9f * hit) * on; }, [&](float a) { return paler(col(a), 0.25f); }, false, 0.4f);
        {                                                              // a low glow, soft at its sides
            float const high = H * (0.75f + 0.25f * hit); TexVertex was[4] {}; bool had = false;
            for (int i = 0; i <= 48; ++i) {
                TexVertex now[4]; float const a = 7.5f * i; bool good = true;
                static float const at[4] = {0, 0.25f, 0.6f, 1}, fade[4] = {1, 0.55f, 0.18f, 0};
                for (int j = 0; j < 4; ++j) {
                    float const k0 = (0.42f + 0.45f * hit) * on * faces_you(a) * fade[j];
                    good = h.at(a, R, high * at[j], now[j], 0.05f, true) && good; now[j].u = h.half_u; now[j].v = h.half_v; now[j].color = lit(r.col[0], k0, k0 * 0.2f);
                }
                if (had && good) for (int j = 0; j < 3; ++j) h.quad(was[j + 1], now[j + 1], was[j], now[j], h.dot);
                for (int j = 0; j < 4; ++j) was[j] = now[j];
                had = good;
            }
            for (int q = 0; q < 2; ++q) for (int j = 0; j < 6; ++j) {      // and the beam
                float const f0 = j / 6.0f, f1 = (j + 1) / 6.0f, k0 = (q ? 0.55f : 0.40f + 0.35f * hit) * on;
                h.beam(0, 0, H * 3.6f * f0, 0, 0, H * 3.6f * f1, R * (q ? 0.10f : 0.42f), q ? paler(r.col[0], 0.4f) : r.col[0], k0 * (1 - f0), 0.05f, k0 * (1 - f1));
            }
            h.out(h.dot);
        }
    } else if (kind == 7) {                                            // a scan: up over it and down again
        float const q = upto(up), way = q < 0.55f ? q / 0.55f : 1 - (q - 0.55f) / 0.35f, there = upto(way), on = s * upto((1 - q) * 8) * upto(q * 14);
        auto one = [&](float) { return paler(r.col[0], 0.35f); };
        if (q < 0.92f) {
            float const y = there * H;
            h.hoop(R, y, H * 0.012f + 0.01f, 0, 360, false, 0.25f, [&](float) { return 1.5f * on; }, one);
            h.hoop(R, y, H * 0.05f + 0.03f, 0, 360, false, 0, [&](float) { return 0.45f * on; }, [&](float) { return r.col[0]; });
            static TexVertex w[7][kHoloRound + 1]; static bool ok[7][kHoloRound + 1]; float ks[7];        // the hexes light up where it passes
            for (int k = 0; k < 7; ++k) {
                float const d = (k - 3) / 3.0f, f = there + d * 0.26f; ks[k] = f < 0 || f > 1 ? 0 : (1 - std::fabs(d)) * 0.95f * on;
                for (int i = 0; i <= kHoloRound; ++i) { ok[k][i] = h.at(360.0f * i / kHoloRound, R, H * upto(f), w[k][i], 0.05f); w[k][i].u = static_cast<float>(i) / kHoloRound * (R > 3 ? 2 : 1) * h.hex_u; w[k][i].v = (1 - 0.95f * upto(f)) * h.hex_v; }
            }
            for (int k = 0; k < 6; ++k) for (int i = 0; i < kHoloRound; ++i) {
                if (!ok[k][i] || !ok[k][i + 1] || !ok[k + 1][i] || !ok[k + 1][i + 1]) continue;
                TexVertex z[4] = {w[k + 1][i], w[k + 1][i + 1], w[k][i], w[k][i + 1]};
                for (int j = 0; j < 4; ++j) z[j].color = lit(paler(r.col[0], 0.25f), ks[j < 2 ? k + 1 : k], 0.15f * ks[j < 2 ? k + 1 : k]);
                h.quad(z[0], z[1], z[2], z[3], h.hex);
            }
            h.out(h.hex);
        }
        float const close = 1 + 0.9f * (1 - upto(q * 3)) * (1 - upto(q * 3)), turn = 45 + 110 * (1 - upto(q * 3)) * (1 - upto(q * 3));       // brackets that close in on it, and lock
        for (int i = 0; i < 4; ++i) h.hoop(R * 1.12f * close, 0.03f, 0.05f + R * 0.015f, turn + i * 90 - 17, 34, true, 0.2f, [&](float) { return 1.2f * on; }, one, true, 0.4f);
    } else if (kind == 8) {                                            // a burst of light
        float const life = 3.2f, on = s * upto((life - age) / 0.9f) * upto(age * 12);
        if (on <= 0.004f) { dev->SetTextureStageState(0, D3DTSS_ADDRESSU, D3DTADDRESS_CLAMP); return; }
        float const grow = 1 - std::exp(-age * 5);
        for (int layer = 0; layer < 2; ++layer) {                      // the column, soft at its sides
            float const rad = R * (layer ? 0.66f : 1.0f) * (0.4f + 0.6f * grow), high = H * (layer ? 1.0f : 0.6f) * grow; TexVertex was[4] {}; bool had = false;
            for (int i = 0; i <= 60; ++i) {
                TexVertex now[4]; float const a = 6.0f * i, ray = 0.55f + 0.45f * std::sin(a * 0.01745329f * (9 - layer * 4) + t * (2.2f + layer)); bool good = true;
                static float const at[4] = {0, 0.25f, 0.6f, 1}, fade[4] = {1, 0.62f, 0.25f, 0};
                for (int j = 0; j < 4; ++j) {
                    float const k0 = (0.45f + 0.7f * std::exp(-age * 3)) * ray * on * faces_you(a) * fade[j];
                    good = h.at(a, rad * (1 + 0.12f * at[j]), high * at[j], now[j], 0.05f, true) && good; now[j].u = h.half_u; now[j].v = h.half_v; now[j].color = lit(r.col[0], k0, k0 * 0.12f);
                }
                if (had && good) for (int j = 0; j < 3; ++j) h.quad(was[j + 1], now[j + 1], was[j], now[j], h.dot);
                for (int j = 0; j < 4; ++j) was[j] = now[j];
                had = good;
            }
            h.out(h.dot);
        }
        for (int q = 0; q < 2; ++q) for (int j = 0; j < 6; ++j) {
            float const f0 = j / 6.0f, f1 = (j + 1) / 6.0f, k0 = (q ? 0.9f : 0.6f) * (0.35f + 0.65f * std::exp(-age * 2)) * on, y = H * 1.7f * grow;
            h.beam(0, 0, y * f0, 0, 0, y * f1, R * (q ? 0.12f : 0.55f), q ? paler(r.col[0], 0.5f) : r.col[0], k0 * (1 - f0), 0.05f, k0 * (1 - f1));
        }
        h.out(h.dot);
        for (int q = 0; q < 3; ++q) { float const g2 = (age - q * 0.28f) / 1.0f; if (g2 > 0 && g2 < 1) h.hoop(R * (0.6f + 2.9f * (1 - (1 - g2) * (1 - g2))), 0.02f, R * 0.13f * (1 - 0.5f * g2), 0, 360, true, 0, [&](float) { return (1 - g2) * (1 - g2) * 1.5f * on; }, [&](float) { return paler(r.col[q % r.cols], 0.2f); }, false, 0.4f); }
        for (int side = 0; side < 3; ++side) for (int i = 0; i < 26; ++i) {      // three ribbons winding up
            float const f0 = i / 26.0f, f1 = (i + 1) / 26.0f, head = age * 0.75f, k = upto((head - f0) * 8) * std::exp(-std::fmax(0.0f, head - f0) * 2.2f);
            if (k > 0.02f) h.beam(side * 120 + f0 * 520 + t * 60, R * (1.02f - 0.25f * f0), f0 * H * 0.95f, side * 120 + f1 * 520 + t * 60, R * (1.02f - 0.25f * f1), f1 * H * 0.95f, 0.035f, paler(r.col[side % r.cols], 0.25f), 1.2f * k * on);
        }
        h.out(h.dot);
        for (int i = 0; i < 60; ++i) {                                 // sparks thrown up, and falling
            float const at = age - some(i, 1) * 0.7f; if (at < 0 || at > 2.2f) continue;
            float const v = H * (0.75f + 0.75f * some(i, 2)), y = v * at - 0.55f * H * at * at, a = some(i, 3) * 360, rad = R * (0.3f + 1.5f * some(i, 4) * at);
            if (y > 0) h.spark(a, rad, y, 0.016f + 0.018f * some(i, 5), 1 + some(i, 6), paler(col(a), 0.55f), (1 - at / 2.2f) * (0.6f + 0.4f * std::sin(t * 13 + i)) * 1.6f * on);
        }
        h.out(h.dot);
    }
    dev->SetTextureStageState(0, D3DTSS_ADDRESSU, D3DTADDRESS_CLAMP);
}
// a picture that stands before somebody like a display, facing you: it opens, flickers as it does, and now and then once more.
// radius: how far toward you, from: how far to the right, out: how high its middle is, tall: its height, lift: seconds it's been there, extra: 1: in its own colours
void draw_sign(IDirect3DDevice8* dev, Position const& c, Ring const& r, const D3DVIEWPORT8& viewport, float t) {
    Picture const* const pic = picture(dev, r.file);
    if (!pic->tex || r.strength <= 0.004f) return;
    static Holo h; h.dev = dev; h.c = c; h.view = &viewport; h.r = &r; h.north = Ring {}; h.front = Ring {}; h.front.seen = true; h_n = 0;
    float const age = r.lift, open = upto(age / 0.22f), eased = 1 - (1 - open) * (1 - open);
    if (eased <= 0.01f) return;
    float const twitch = std::fmod(t, 5.3f); bool const own = r.extra > 0.5f, jump = (age < 0.55f && std::sin(age * 71.0f) > 0.55f) || (!own && (twitch < 0.05f || (twitch > 0.11f && twitch < 0.14f)));
    float const tall = r.tall * eased, wide = r.tall * pic->aspect, k = r.strength * (jump ? 0.45f : 0.95f + 0.05f * std::sin(t * 23.0f));
    float fe = 0, fn = 0, re = 0, rn = 0; way_to(h.front, 180, fe, fn); way_to(h.front, 90, re, rn);
    {                                                                  // toward where the camera is, not only against the way it looks
        D3DMATRIX const& m = cached_view_;
        float const ex = -(m.m[3][0] * m.m[0][0] + m.m[3][1] * m.m[0][1] + m.m[3][2] * m.m[0][2]) - c.east, en = -(m.m[3][0] * m.m[2][0] + m.m[3][1] * m.m[2][1] + m.m[3][2] * m.m[2][2]) - c.north, l = std::sqrt(ex * ex + en * en);
        if (std::isfinite(l) && l > 0.3f) { fe = ex / l; fn = en / l; float const way = -fn * re + fe * rn < 0 ? -1.0f : 1.0f; re = -fn * way; rn = fe * way; }
    }
    constexpr int kBands = 6; TexVertex v[kBands + 1][2]; bool ok[kBands + 1];
    for (int y = 0; y <= kBands; ++y) {
        float const b = static_cast<float>(y) / kBands, shake = jump ? r.tall * 0.08f * std::sin(static_cast<float>(y * 37) + t * 90.0f) : 0.0f; ok[y] = true;
        for (int x = 0; x < 2; ++x) {
            float const side = r.from + shake + (x ? 0.5f : -0.5f) * wide; TexVertex& q = v[y][x];
            Position const at {c.east + fe * r.radius + re * side, c.north + fn * r.radius + rn * side, c.height - r.out - tall * (0.5f - b)};
            ok[y] = ok[y] && world_to_screen(at, viewport, q.x, q.y, q.rhw, q.z);
            if (ok[y]) q.z = nearer(q.rhw, 0.15f);
            q.u = x * pic->u; q.v = b * pic->v;
            q.color = own ? static_cast<DWORD>(upto(k) * 255 + 0.5f) * 0x01010101u : lit(paler(r.color, 0.55f), k * 1.2f, k);
        }
    }
    for (int y = 0; y < kBands; ++y) if (ok[y] && ok[y + 1]) h.quad(v[y][0], v[y][1], v[y + 1][0], v[y + 1][1], pic->tex);
    h.out(pic->tex);
}

// (18) a line of words, facing you: rings/field/letters.png has them, 16 across and 6 down, each in a box of 64 by 80
constexpr float kLetters[95] = {13.0f, 9.7f, 17.4f, 35.1f, 34.7f, 42.5f, 41.3f, 11.0f, 12.9f, 13.1f, 22.7f, 20.0f, 10.7f, 22.8f, 10.2f, 22.9f, 36.7f, 17.2f, 36.5f, 36.3f, 32.1f, 36.5f, 36.1f, 29.0f, 36.7f, 36.4f, 10.9f, 11.7f, 20.8f, 28.1f, 20.9f, 29.8f, 35.9f, 36.8f, 36.6f, 36.2f, 36.7f, 33.7f, 31.8f, 36.5f, 37.4f, 9.4f, 34.3f, 35.1f, 34.3f, 40.8f, 36.6f, 36.4f, 34.8f, 38.9f, 36.3f, 36.4f, 33.4f, 36.4f, 44.1f, 50.0f, 35.7f, 35.5f, 36.1f, 12.1f, 22.9f, 12.1f, 22.0f, 36.4f, 12.0f, 30.5f, 29.3f, 30.6f, 29.3f, 30.4f, 19.4f, 30.1f, 29.4f, 10.1f, 10.5f, 28.4f, 14.8f, 43.0f, 30.6f, 30.4f, 29.2f, 29.2f, 23.1f, 30.2f, 19.8f, 30.6f, 34.8f, 46.3f, 30.4f, 30.1f, 30.7f, 12.7f, 9.4f, 12.7f, 17.8f};
constexpr float kLetterEm = 44, kLetterW = 64, kLetterH = 80, kLetterPad = 7;
float words_wide(char const* text) {                                   // for letters 1 high
    float w = 0; for (; *text; ++text) { int const i = static_cast<unsigned char>(*text) - 32; if (i >= 0 && i < 95) w += kLetters[i] + 1.5f; }
    return w / kLetterEm;
}
void draw_words(IDirect3DDevice8* dev, Position const& c, Ring const& r, const D3DVIEWPORT8& viewport, float t) {
    Picture const* const pic = picture(dev, r.file);
    if (!pic->tex || r.strength <= 0.004f || !r.more[0]) return;
    static Holo h; h.dev = dev; h.c = c; h.view = &viewport; h.r = &r; h.north = Ring {}; h.front = Ring {}; h.front.seen = true; h_n = 0;
    float const come = upto(r.lift / 0.22f), k = r.strength * (0.95f + 0.05f * std::sin(t * 23.0f)); if (come <= 0.01f) return;
    float fe = 0, fn = 0, re = 0, rn = 0; way_to(h.front, 180, fe, fn); way_to(h.front, 90, re, rn);
    {
        D3DMATRIX const& m = cached_view_;
        float const ex = -(m.m[3][0] * m.m[0][0] + m.m[3][1] * m.m[0][1] + m.m[3][2] * m.m[0][2]) - c.east, en = -(m.m[3][0] * m.m[2][0] + m.m[3][1] * m.m[2][1] + m.m[3][2] * m.m[2][2]) - c.north, l = std::sqrt(ex * ex + en * en);
        if (std::isfinite(l) && l > 0.3f) { fe = ex / l; fn = en / l; float const way = -fn * re + fe * rn < 0 ? -1.0f : 1.0f; re = -fn * way; rn = fe * way; }
    }
    float const unit = r.tall / kLetterEm; float x = r.from - (r.extra > 0.5f ? 0 : words_wide(r.more) * r.tall * 0.5f); DWORD const color = lit(paler(r.color, 0.35f), k * 1.15f, k);
    float shown = static_cast<float>(std::strlen(r.more)) * come;     // (they come one after another)
    for (char const* p = r.more; *p && shown > 0; ++p, shown -= 1) {
        int const i = static_cast<unsigned char>(*p) - 32; if (i < 0 || i >= 95) continue;
        TexVertex v[2][2]; bool ok = i != 0;
        for (int y = 0; y < 2 && ok; ++y) for (int q = 0; q < 2 && ok; ++q) {
            float const side = x + (q * kLetterW - kLetterPad) * unit, up = (0.72f * kLetterH - 16 - y * kLetterH) * unit; TexVertex& o = v[y][q];
            ok = world_to_screen(Position {c.east + fe * r.radius + re * side, c.north + fn * r.radius + rn * side, c.height - r.out - up}, viewport, o.x, o.y, o.rhw, o.z);
            o.z = nearer(o.rhw, 0.15f); o.u = (i % 16 + q) / 16.0f * pic->u; o.v = (i / 16 + y) / 6.0f * pic->v; o.color = color;
        }
        if (ok) h.quad(v[0][0], v[0][1], v[1][0], v[1][1], pic->tex);
        x += (kLetters[i] + 1.5f) * unit;
    }
    h.out(pic->tex);
}

// (11) shields (mode 11): a shape round somebody, with a surface of light on it. It comes together, stands, takes hits, cracks and ends
// kind: 1 shell 2 dome 3 bubble 4 column 5 plates that go round 6 a wall on one side 7 a cage of ribbons 8 a crystal 9 a pyramid 10 a cube
// 11 an hourglass 12 a whirlwind 13 petals 14 a helix 15 swords 16 a ball of rings 17 discs 18 a halo 19 wings 20 their own picture (above) 21 a phoenix 22 a turtle's shell 23 a dragon's wings
// motion of its surface: 0 stands 1 flows up 2 flows round 3 flickers 4 beats
// sweep, how it ends (out falls from 1 to 0 as it does): 0 it's coming, 1 shatters 2 burns away from the top 3 sinks 4 bursts outward 5 fades 6 falls in on itself 7 goes up 8 spins away 9 blinks out 10 melts
// part: how much is left (its light sinks to there, if `faces`), extra2: how cracked, from: which way it was hit from, extra: how long ago (over 9: not)
void draw_shield(IDirect3DDevice8* dev, Position const& c, Ring const& r, const D3DVIEWPORT8& viewport, float t) {
    char name[220];
    Picture const* const skin = picture(dev, r.file);
    std::snprintf(name, sizeof(name), "%sdot.png", r.more); Picture const* const dot = picture(dev, name);
    Picture const* crack = nullptr;
    if (r.extra2 > 0.01f || (r.sweep > 0.5f && r.sweep < 1.5f)) { std::snprintf(name, sizeof(name), "%scrack.png", r.more); crack = picture(dev, name); }
    if (!skin->tex || !dot->tex || r.strength <= 0.004f) return;
    static Holo h; h.dev = dev; h.c = c; h.view = &viewport; h.r = &r; h.north = Ring {}; h.front = Ring {}; h.front.seen = true;
    h.dot = dot->tex; h.hex = skin->tex; h.half_u = dot->u * 0.5f; h.half_v = dot->v * 0.5f; h.dot_u = dot->u; h.dot_v = dot->v; h.hex_u = skin->u; h.hex_v = skin->v; h_n = 0;
    int const shape = r.kind, ending = static_cast<int>(r.sweep + 0.5f), motion = r.frames;
    float const s = r.strength, R = r.radius, H = r.tall, age = r.lift, birth = std::exp(-age * 2.4f), up = r.out;
    float const gone = ending ? 1 - upto(up) : 0, come = ending ? 1 : upto(up), eased = 1 - (1 - gone) * (1 - gone);
    float ce = 0, cn = 0; way_to(h.front, 180, ce, cn);                // toward you
    float const turn = shape == 6 || shape == 19 || (shape >= 21 && shape <= 26) ? 0 : std::fmod(t * r.spin * 14.0f, 360.0f), span = 130.0f, start = shape == 6 ? r.from - span / 2 : shape == 19 || (shape >= 21 && shape <= 26) ? r.from : 0;
    bool const banded = (shape >= 16 && shape <= 18) || shape == 34;                     // three hoops, one from each five lines of the net: a ball of rings, discs, a halo
    float const hurt = r.extra2, beat = motion == 4 ? 0.72f + 0.28f * std::sin(t * 3.1f) : 1.0f;
    float const slide_u = motion == 2 ? t * 0.055f : motion == 3 ? 0.37f * std::floor(t * 11) : 0, slide_v = motion == 1 ? t * 0.42f : motion == 3 ? 0.21f * std::floor(t * 11 + 0.4f) : motion == 2 ? 0.03f * std::sin(t * 1.3f) : 0;
    float const flick = motion == 3 ? 0.45f + 0.75f * some(static_cast<int>(t * 11) % 997, 9) : 1.0f;
    auto col = [&](float a) { return h.color(a, t); };
    dev->SetTextureStageState(0, D3DTSS_ADDRESSU, D3DTADDRESS_WRAP); dev->SetTextureStageState(0, D3DTSS_ADDRESSV, D3DTADDRESS_WRAP);
    // f: 0 at its foot, 1 at its top; a: degrees. -> how far out and how high
    int const asked = static_cast<int>(r.color), strips = shape == 19 || shape == 23 ? 2 : shape == 22 ? 0 : shape != 5 && shape != 7 && !(shape >= 13 && shape <= 15) ? 0 : asked == 1 || asked == 2 || asked == 3 || asked == 4 || asked == 6 || asked == 8 ? asked : shape == 5 ? 6 : shape == 14 ? 3 : 8, per = strips ? kHoloRound / strips : 1;
    auto across = [&](int i) { return strips ? (i ? static_cast<float>((i - 1) % per) / (per - 1) : 1.0f) * 2 - 1 : 0.0f; };     // where on its own strip a line of the net is, -1 to 1 (the piece between two strips isn't drawn)
    auto line_at = [&](int i, float f) {                                // which way a line of the net is, that high up
        if (!strips) return (shape == 6 ? span : 360.0f) * i / kHoloRound;
        int const strip = i ? (i - 1) / per : strips - 1; float const mid = (strip + 0.5f) * 360.0f / strips - (i ? 0 : 360.0f), x = across(i);
        if (shape == 5) { float const low = (0.52f - f) / 0.52f, w = f < 0.52f ? std::sqrt(std::fmax(0.0f, 1 - low * low)) : 1 - 0.10f * std::sin((f - 0.52f) / 0.48f * 3.14159f); return mid + x * std::fmin(34.0f, 138.0f / strips) * w; }
        if (shape == 19 || shape == 23) return x + (strip ? 10.0f : -10.0f);           // (a wing: `place` makes one of it)
        if (shape == 13) return mid + x * std::fmin(34.0f, 190.0f / strips) * std::pow(std::fmax(0.0f, std::sin(std::pow(f, 0.75f) * 3.14159f)), 0.7f);
        if (shape == 14) return mid + x * std::fmin(20.0f, 50.0f / strips) + 250.0f * (f - 0.5f) + t * 26.0f;
        if (shape == 15) { float const w = f < 0.22f ? f / 0.22f : f < 0.66f ? 1.0f : f < 0.78f ? 2.6f : 0.45f; return mid + x * 5.2f * w; }
        return mid + x * std::fmin(12.0f, 60.0f / strips) + (strip & 1 ? -1 : 1) * 62.0f * (f - 0.5f);
    };
    auto put = [&](float& a, float& rad, float x, float y) { rad = std::sqrt(x * x + y * y); a = std::atan2(x, y) * 57.29578f; };
    auto place = [&](float f, float& a, float& rad, float& ht) {
        switch (shape) {
        case 1: case 7: { float const q = -0.72f + f * (1.5707963f + 0.72f); rad = R * std::cos(q) * (0.93f + 0.07f * std::sin(q)); ht = H * (std::sin(q) + 0.6594f) / 1.6594f; break; }
        case 2: { float const q = f * 1.5707963f; rad = R * 1.12f * std::cos(q); ht = H * std::sin(q); break; }
        case 3: { float const q = (f - 0.5f) * 3.1415927f; rad = R * 1.04f * std::cos(q); ht = H * 0.5f * (1 + std::sin(q)); break; }
        case 5: rad = R * 1.12f + 0.03f * R * std::sin(t * 1.7f + a * 0.0174533f * 2); ht = H * (0.12f + 0.74f * f) + H * 0.03f * std::sin(t * 1.3f + std::floor((a + 360.0f) * strips / 360.0f) * 1.9f); break;
        case 6: rad = R * 1.25f + 0.10f * H * f * f; ht = H * f; break;
        case 8: { float const l = std::fmod(a + 720.0f, 60.0f) - 30.0f, side = 0.8660254f / std::cos(l * 0.0174533f); rad = R * 1.12f * side * (f < 0.62f ? 0.94f + 0.10f * f : 1.0f - (f - 0.62f) / 0.38f * 0.97f); ht = H * 1.12f * f; break; }
        case 9: { float const l = std::fmod(a + 720.0f, 90.0f) - 45.0f; rad = R * 1.5f * 0.7071f / std::cos(l * 0.0174533f) * (1 - f * 0.985f); ht = H * 1.22f * f; break; }
        case 10: { float const l = std::fmod(a + 720.0f, 90.0f) - 45.0f, roof = upto((f - 0.79f) / 0.2f); rad = R * 1.24f * 0.7071f / std::cos(l * 0.0174533f) * (1 - roof * 0.985f); ht = H * (0.06f + upto(f / 0.79f)) + H * 0.02f * std::sin(t * 1.6f); break; }
        case 11: rad = R * 1.12f * (0.46f + 0.54f * std::pow(std::fabs(2 * f - 1), 1.25f)); ht = H * 1.12f * f; break;
        case 12: { float const q = R * (0.48f + 0.95f * std::pow(f, 1.3f)) * (1 + 0.05f * std::sin(a * 0.0523599f + t * 5 - f * 9)), w = a * 0.0174533f, off = 0.16f * R * f; put(a, rad, q * std::sin(w) + off * std::sin(t * 2.1f + f * 3.2f), q * std::cos(w) + off * std::cos(t * 1.7f + f * 2.6f)); ht = H * 1.18f * f; break; }
        case 13: { float const o = upto(ending ? 1 : up) * (0.93f + 0.07f * std::sin(t * 1.5f)); rad = R * (0.62f + (0.18f + 0.92f * o) * std::pow(f, 1.35f)); ht = H * (0.80f - 0.26f * o) * std::sin(f * (1.35f + 0.45f * o)); break; }
        case 14: rad = R * 1.06f * (0.90f + 0.10f * std::sin(f * 3.14159f)); ht = H * 1.10f * f; break;
        case 15: { float const n = std::floor((a + 360.0f) * strips / 360.0f); rad = R * 1.25f; ht = H * (0.14f + 0.78f * f) + H * 0.045f * std::sin(t * 1.6f + n * 2.1f); if (!ending && come < 1) ht += H * (1 - up) * (1 - up) * 1.5f; break; }
        case 16: case 17: case 18: {
            int const k = static_cast<int>(f * kHoloRows + 0.02f), g = k / 5; float const y = (f * kHoloRows - g * 5) / 4;
            if (shape == 17) { rad = R * (0.62f + 0.62f * y) * (g == 1 ? 1.08f : 0.94f); ht = H * (0.05f + 0.47f * g) + H * 0.02f * std::sin(t * 1.4f + g * 2); a += g == 1 ? -2 * turn : 0; }
            else if (shape == 16) {
                float const Q = std::fmax(R * 1.12f, H * 0.50f) * (1 - 0.09f * g), w = a * 0.0174533f, lean = 0.5f + g * 1.05f + t * (0.55f + 0.21f * g) * (g & 1 ? -1 : 1), way = g * 2.1f + t * 0.3f, band = (y - 0.5f) * H * 0.085f;
                float const x0 = Q * std::sin(w), y0 = Q * std::cos(w), x1 = x0, y1 = y0 * std::cos(lean) - band * std::sin(lean), z1 = y0 * std::sin(lean) + band * std::cos(lean);
                put(a, rad, x1 * std::cos(way) - y1 * std::sin(way), x1 * std::sin(way) + y1 * std::cos(way)); ht = H * 0.52f + z1;
            } else {                                                    // the halo: a hoop that stands, one that lies round it, and its rays; it leans a little and floats
                float const q = R * (g == 0 ? 0.52f + 0.02f * y : g == 1 ? 0.62f + 0.07f * y : 0.74f + 0.36f * y * (0.75f + 0.25f * std::sin(a * 0.2094395f + t * 1.2f))), w = a * 0.0174533f, x0 = q * std::sin(w), y0 = q * std::cos(w), tip = 0.12f * std::sin(t * 0.9f), tilt = std::atan2(ce, cn), z = (g == 0 ? (y - 0.5f) * H * 0.10f : 0) + (y0 * std::cos(tilt) + x0 * std::sin(tilt)) * 0.30f + x0 * tip * 0.6f;
                put(a, rad, x0, y0); ht = H * 0.97f + z + H * 0.018f * std::sin(t * 1.8f) + (!ending ? (1 - upto(up)) * H * 0.45f : 0);
            }
            break;
        }
        case 19: {                                                      // a wing: along its span from the back outward, and down its feathers
            bool const right = a > 0; float const x = right ? a - 10.0f : -(a + 10.0f), sp = (x + 1) / 2, open = ending ? 1 : upto(up), beat2 = 0.5f + 0.5f * std::sin(t * 1.7f);
            // (its edge goes up, over and down to a point, and the long flight feathers fan outward from it)
            float const each = std::fmod(sp * 9, 1.0f), point = 1 - std::fabs(2 * each - 1), top = 0.64f + (0.60f * std::sin(std::pow(sp, 0.85f) * 2.75f) + 0.02f) * (0.6f + 0.4f * open), chord = ((0.26f + 0.46f * std::sin(0.30f + sp * 2.2f)) + 0.10f * point) * (1 - std::pow(sp, 2.0f)) + 0.012f;
            float const out = (0.10f + 1.55f * sp + 0.65f * sp * sp * sp + (1 - f) * 0.34f * sp * (1 - sp * sp)) * R * (0.25f + 0.75f * open), back = R * (0.34f + sp * (0.22f + 0.38f * beat2) + (1 - f) * 0.10f);
            put(a, rad, right ? out : -out, -back); ht = H * (top - chord * (1 - f)); break;
        }
        case 22: {                                                      // a turtle's shell on their back: f from its middle to its edge
            float const g = f * (ending ? 1 : 0.25f + 0.75f * upto(up)), w = a * 0.0174533f, egg = 1 + 0.10f * std::cos(w);
            put(a, rad, std::sin(w) * g * R * 0.82f * (1 - 0.08f * std::cos(w)), -R * (0.30f + 0.46f * std::sqrt(std::fmax(0.0f, 1 - f * f * 0.97f)))); ht = H * 0.51f + std::cos(w) * g * H * 0.37f * egg; break;
        }
        case 23: {                                                      // a dragon's wings: skin between long bones
            bool const right = a > 0; float const x = right ? a - 10.0f : -(a + 10.0f), sp = (x + 1) / 2, o = ending ? 1 : upto(up), beat2 = 0.5f + 0.5f * std::sin(t * 1.9f), open = 0.22f + 0.78f * o;
            float const top = sp < 0.34f ? 0.70f + 0.62f * std::pow(sp / 0.34f, 0.85f) : 1.32f - 0.62f * std::pow((sp - 0.34f) / 0.66f, 1.35f), bay = std::fabs(std::sin(sp * 4 * 3.14159f)), low = 0.36f + 0.36f * sp * sp + 0.13f * bay * (1 - 0.4f * sp);
            float const out = (0.08f + 2.05f * sp) * R * open, back = R * (0.34f + sp * (0.15f + 0.45f * beat2) + 0.10f * (1 - f) + 0.12f * std::sin(f * 3.14159f));
            put(a, rad, right ? out : -out, -back); ht = H * (low + (std::fmax(top, low + 0.02f) - low) * f) * (0.94f + 0.06f * o); break;
        }
        case 27: { float const l = std::fabs(std::fmod(a + 720.0f, 60.0f) - 30.0f) / 30.0f; rad = R * 1.32f * (0.62f + 0.38f * l) * (1 - 0.10f * f); ht = H * 1.02f * f; break; }
        case 28: { float const l = std::fmod(a + 720.0f, 60.0f) - 30.0f; rad = R * 1.42f * 0.8660254f / std::cos(l * 0.0174533f) * std::fmax(0.015f, f < 0.42f ? f / 0.42f : (1 - f) / 0.58f); ht = H * (0.04f + 1.22f * f) + H * 0.02f * std::sin(t * 1.5f); break; }
        case 29: { float const q = (f - 0.5f) * 3.1415927f, n = std::sin(q); rad = R * 1.12f * std::cos(q) * (1 - 0.20f * n); ht = H * 0.55f * (1 + n); break; }
        case 30: { float const l = std::fabs(std::fmod(a + 720.0f, 45.0f) - 22.5f) / 22.5f; rad = R * 0.50f * (1 + 0.24f * f); ht = H * (0.98f + f * (0.09f + 0.20f * std::pow(1 - l, 1.4f))) + H * 0.015f * std::sin(t * 1.7f) + (!ending ? (1 - upto(up)) * H * 0.5f : 0); break; }
        case 31: { float const end = std::fmax(upto((0.09f - f) / 0.03f + 0.5f), upto((f - 0.91f) / 0.03f + 0.5f)); rad = R * 1.04f * (1 + 0.045f * std::cos(a * 0.0174533f * 12)) * (1 + 0.24f * end); ht = H * 1.12f * f; break; }
        case 32: { float const w = a * 0.0174533f; rad = R * 1.18f * (1 + 0.05f * std::sin(w * 6 + t * 3) * f); ht = H * f * (0.60f + 0.17f * std::sin(w * 3 + t * 2.2f) + 0.08f * std::sin(w * 5 - t * 3.1f)); break; }
        case 33: { float const w = a * 0.0174533f; rad = R * (0.30f + 1.02f * std::sin(std::pow(f, 0.8f) * 2.55f)) * (1 + 0.11f * std::cos(w * 6) * f); ht = H * (1.04f + 0.09f * std::cos(w * 6) * f) * f; break; }
        case 34: {                                                      // rings like a planet's
            int const k = static_cast<int>(f * kHoloRows + 0.02f), g = k / 5; float const y = (f * kHoloRows - g * 5) / 4, w = a * 0.0174533f, Q = R * (g == 0 ? 1.45f + 0.50f * y : g == 1 ? 1.12f + 0.20f * y : 0.88f + 0.10f * y), tilt = 0.42f + 0.05f * std::sin(t * 0.8f + g), way = t * 0.22f;
            float const x0 = Q * std::sin(w), y0 = Q * std::cos(w); put(a, rad, x0 * std::cos(way) - y0 * std::cos(tilt) * std::sin(way), x0 * std::sin(way) + y0 * std::cos(tilt) * std::cos(way)); ht = H * 0.52f + y0 * std::sin(tilt); break;
        }
        case 35: { a += 230.0f * f + t * 70.0f; rad = R * 1.32f * std::pow(std::fmax(0.0f, 1 - f), 0.75f) * (1 + 0.20f * std::cos((a - 230.0f * f - t * 70.0f) * 0.0174533f * 4)) + 0.01f; ht = H * 1.30f * f; break; }
        default: rad = R; ht = H * f; break;
        }
        if (!ending && come < 1 && (shape == 4 || (shape >= 27 && shape != 30 && shape != 34 && shape <= 35) || shape == 6 || shape == 8 || (shape >= 9 && shape <= 12) || shape == 14 || shape == 17)) ht *= up;          // (up out of the ground)
        if (!ending && come < 1 && (shape == 2 || shape == 3 || shape == 16 || shape == 18 || shape == 34)) { float const was = ht; rad *= 0.35f + 0.65f * up; ht = shape == 18 ? was : ht * (0.35f + 0.65f * up); }
        if (ending == 3) ht *= 1 - eased;
        if (ending == 4) { rad *= 1 + 1.5f * eased; ht *= 1 + 0.35f * eased; }
        if (ending == 7) ht += H * 1.7f * gone * gone;                   // up and away
        if (ending == 8) { a += 620.0f * gone * gone; rad *= 1 + 0.75f * gone * gone; ht += H * 0.25f * gone * gone; }
        if (ending == 9) a += (some(static_cast<int>(f * 7) + static_cast<int>(t * 14) % 311 * 9, 8) - 0.5f) * 46.0f * gone;
        if (ending == 10) ht *= std::fmax(0.0f, 1 - gone * gone * (0.9f + 1.4f * some(static_cast<int>((a + 720.0f) / 7.5f) % 48, 6)));
        if (ending == 6) { float const k = 1 - gone * gone; rad *= k; ht = H * 0.5f + (ht - H * 0.5f) * k; }
    };
    static TexVertex v[kHoloRows + 1][kHoloRound + 1]; static bool ok[kHoloRows + 1][kHoloRound + 1];
    static float shine[kHoloRows + 1][kHoloRound + 1], glow[kHoloRows + 1][kHoloRound + 1]; static DWORD tint[kHoloRound + 1];
    float const tiles = std::fmax(1.0f, std::floor(r.u0 * (shape == 6 ? 0.45f : 1.0f) * (R > 2.6f ? 2.0f : 1.0f) + 0.5f)), scan = std::fmod(t, 3.2f) / 1.8f, hit = r.extra < 9 ? r.extra : -1.0f, hot = hit >= 0 ? std::exp(-hit * 3.2f) : 0;
    for (int i = 0; i <= kHoloRound; ++i) tint[i] = col(start + line_at(i, 0.5f) + turn);
    float const rows = shape == 6 ? H / (R * 1.25f * span * 0.0174533f / tiles * 0.5f) : H / (R * 3.14159f / tiles);      // (as high as it's wide, whatever its size)
    for (int k = 0; k <= kHoloRows; ++k) {
        float const f = static_cast<float>(k) / kHoloRows;
        for (int i = 0; i <= kHoloRound; ++i) {
            float const p = static_cast<float>(i) / kHoloRound, base = line_at(i, f);
            float rad = 0, ht = 0, own = base; place(f, own, rad, ht);
            float const a = start + own + turn, ra = a * 0.0174533f, across_band = banded ? (f * kHoloRows - k / 5 * 5) / 4 : 0;
            TexVertex& q = v[k][i];
            ok[k][i] = h.at(a, rad, std::fmax(0.0f, ht), q, 0.05f);
            q.u = ((shape == 7 ? own / 360.0f : p) * tiles + slide_u) * h.hex_u; q.v = (banded ? 1.0f - across_band * (shape == 17 ? 0.5f : 0.22f) - k / 5 * 0.31f : 1.0f - f * rows + slide_v) * h.hex_v;
            if (shape == 23) { q.u = ((across(i) + 1) * 0.5f * 0.5f * tiles) * h.hex_u; q.v = ((1 - f) * 0.5f * tiles) * h.hex_v; }
            if (shape == 22) { float const w = base * 0.0174533f; q.u = (0.25f + std::sin(w) * f * 0.27f) * tiles * h.hex_u; q.v = (0.5f - std::cos(w) * f * 0.50f) * tiles * h.hex_v; }
            if (shape == 19) { q.u = ((across(i) + 1) * 0.5f * 0.44f * tiles) * h.hex_u; q.v = ((1 - f) * 0.46f * tiles + 0.02f) * h.hex_v; }
            float e = 0, n = 0; way_to(h.north, a, e, n);
            float const toward = e * ce + n * cn, rim = 1 - std::fabs(toward), sp = std::fmax(0.0f, std::sin(ra * 3 + t * 1.4f) * std::sin(ra * 5 - t * 1.1f + f * 9));
            float const cap = shape == 1 || shape == 2 || shape == 3 || shape == 7 || shape == 9 || shape == 28 || shape == 29 || shape == 35 ? f * f * f * f : 0;       // (all of it meets at the top: less there)
            float b = 0.30f + 0.62f * rim * rim * rim + 0.40f * bell((f - scan) / 0.09f) + 0.42f * sp * sp + 1.5f * birth, g = 0.045f + 0.24f * rim * rim * rim * rim + 0.10f * (1 - f) * (1 - f) + 0.25f * birth;
            if (shape == 4) { float const fade = 1 - f * f; b *= fade * 1.15f; g *= fade * fade; }
            if (strips && shape != 19 && shape != 23) { float const x = std::fabs(across(i)), edge = std::fmax(bell((x - 1) / 0.16f), shape == 5 ? bell((f - 1) / 0.05f) : 0.0f); b += 1.5f * edge; g += (shape == 5 ? 0.07f : 0.13f) + 0.22f * edge; }
            if (banded) { float const edge = bell((across_band - 1) / 0.22f) + bell(across_band / 0.22f); b += 0.9f * edge; g += 0.10f + 0.16f * edge; }
            if (shape == 18) { int const which = k / 5; float const mid = std::sin(across_band * 3.14159f); if (which == 2) { float const fade = 1 - across_band; b = 0.55f * fade * std::fmin(1.0f, across_band * 4); g = 0.20f * fade * fade * (0.8f + 0.2f * std::sin(t * 2)); } else if (which == 1) { b = 0.5f * mid; g = 0.85f * mid * mid * (0.75f + 0.25f * std::sin(ra * 3 - t * 2.2f)); } else { b = 0.85f + 0.5f * (bell((across_band - 1) / 0.3f) + bell(across_band / 0.3f)); g = 0.07f + 0.05f * mid; } if (toward > 0 && which == 0) b *= 1.25f; b += 1.2f * birth; }
            if (shape == 9) { float const l = std::fabs(std::fmod(base + 720.0f, 90.0f) - 45.0f) / 45.0f, edge = bell((l - 1) / 0.10f) + bell(f / 0.05f); b += 1.4f * edge; g += 0.25f * edge; }
            if (shape == 10) { float const l = std::fabs(std::fmod(base + 720.0f, 90.0f) - 45.0f) / 45.0f, edge = (f < 0.8f ? bell((l - 1) / 0.10f) : 0) + bell(f / 0.05f) + bell((f - 0.79f) / 0.05f); b += 1.4f * edge; g += 0.25f * edge; }
            if (shape == 12) { b *= 0.55f + 0.6f * std::fabs(std::sin(ra * 1.5f + f * 7 - t * 4)); }
            if (shape == 19) { float const sp = (across(i) + 1) / 2, tipf = bell(f / 0.10f); b = (0.40f + 0.35f * (1 - f) + 0.5f * bell((f - 1) / 0.10f) + 0.6f * tipf) * (1 - 0.25f * sp); g = 0.045f + 0.05f * (1 - f) + 0.10f * bell((f - 1) / 0.12f) + 0.6f * birth * 0.25f; }
            if (shape == 23) { float const sp = (across(i) + 1) / 2, bone = bell((std::fmod(sp * 4 + 0.001f, 1.0f) - (sp > 0.99f ? 1 : 0)) / 0.13f) + bell((std::fmod(sp * 4, 1.0f) - 1) / 0.13f), arm = bell((f - 1) / 0.09f), hem = bell(f / 0.07f); b = 0.34f + 0.95f * bone + 1.1f * arm + 0.45f * hem; g = 0.075f + 0.12f * bone + 0.14f * arm + 0.04f * (1 - f) + 0.15f * birth; }
            if (shape == 22) { float const rim2 = bell((f - 0.97f) / 0.09f), ridge = bell((f - 0.74f) / 0.04f); b = 1.0f + 0.3f * (1 - f) + 1.0f * rim2; g = 0.045f + 0.05f * (1 - f) + 0.20f * rim2 + 0.10f * ridge + 0.3f * birth; if (shape == 22 && toward < -0.2f) { b *= 0.35f; g *= 0.35f; } }
            if (shape == 6) { float const side = std::fmin(1.0f, std::sin(p * 3.14159f) * 2.2f); b = (b + 0.25f) * side; g = (g + 0.05f) * side; }
            if (shape == 8) { float const face = some(static_cast<int>(own / 60.01f), 4); b *= 0.7f + 0.6f * face; g += 0.10f * face; }
            if (toward > 0) b *= 0.66f + 0.34f * rim;                   // (you see whoever is in it through the near side)
            if (r.faces) { float const at = banded ? static_cast<float>(i) / kHoloRound : f, left = upto((r.part - at) * 10 + 0.5f), line = bell((at - r.part) / 0.035f) * (r.part < 0.985f); b = b * (0.22f + 0.78f * left) + 1.25f * line; g = g * (0.3f + 0.7f * left) + 0.18f * line; }
            if (hit >= 0 && hit < 1.4f) {                                // a wave from where it was hit
                float const d = std::fabs(std::fmod(a - r.from + 540.0f, 360.0f) - 180.0f) / 180.0f, w = std::sqrt(d * d * 1.4f + (f - 0.5f) * (f - 0.5f)), z = std::exp(-hit * 2.2f);
                b += (1.7f * bell((w - hit * 1.5f) / 0.13f) + 1.0f * bell(w / 0.22f) * hot) * z; g += (0.35f * bell((w - hit * 1.5f) / 0.16f) + 0.38f * bell(w / 0.26f) * hot) * z;
            }
            b *= 1 - 0.80f * cap; g *= 1 - 0.85f * cap;
            shine[k][i] = b * s * beat * flick; glow[k][i] = g * s * beat;
        }
    }
    auto held = [&](int, int i, float&) -> float {                      // is there anything of the shape here
        if (strips && i % per == 0) return 0;
        return 1;
    };
    for (int pass = 0; pass < 3; ++pass) {
        if (pass == 2 && (!crack || !crack->tex)) break;
        IDirect3DTexture8* const tex = pass == 0 ? h.dot : pass == 1 ? h.hex : crack->tex;
        if (ending == 1) {                                              // it's in shards, and each goes its own way
            float const wide = 3, high = 2;
            for (int k = 0; k + 2 <= kHoloRows; k += banded && k % 5 == 2 ? 3 : 2) for (int bl = 0; bl * 3 < kHoloRound; ++bl) {
                int const i0 = strips && (bl * 3) % per == 0 ? bl * 3 + 1 : bl * 3, i1 = bl * 3 + 3; int const ci[4] = {i0, i1, i0, i1}, ck[4] = {k + 2, k + 2, k, k};
                float pa[4], pr[4], ph[4], pu[4], pv[4], pb[4], pg[4];
                for (int j = 0; j < 4; ++j) {                             // (its corners are pushed about, so they aren't all alike: the same for every shard that meets there)
                    bool const inside = ck[j] > 0 && ck[j] < kHoloRows; int const who = (ci[j] % kHoloRound) * 17 + ck[j];
                    float const f = (ck[j] + (inside && !banded ? (some(who, 11) - 0.5f) * high * 0.9f : 0)) / kHoloRows, push = strips || banded ? 0 : (some(who, 12) - 0.5f) * wide * 0.9f * 360.0f / kHoloRound * (shape == 6 ? (ci[j] == 0 || ci[j] == kHoloRound ? 0 : span / 360.0f) : 1);
                    pa[j] = line_at(ci[j], f) + push; place(f, pa[j], pr[j], ph[j]); pa[j] += start + turn;
                    TexVertex const& q = v[ck[j]][ci[j]]; pu[j] = q.u; pv[j] = q.v; pb[j] = shine[ck[j]][ci[j]]; pg[j] = glow[ck[j]][ci[j]];
                }
                for (int j = 1; j < 4; ++j) { while (pa[j] - pa[0] > 180) pa[j] -= 360; while (pa[j] - pa[0] < -180) pa[j] += 360; }
                for (int side = 0; side < 2; ++side) {
                    int const pick[3] = {side ? 1 : 0, side ? 2 : 1, side ? 3 : 2}, id = (k * 40 + bl) * 2 + side; float const luck = some(id, 3), other = some(id, 5), third = some(id, 7);
                    float ma = 0, mr = 0, mh = 0; for (int j : pick) { ma += pa[j] / 3; mr += pr[j] / 3; mh += ph[j] / 3; }
                    float const out = eased * (0.25f + 1.15f * luck) * R, fall = gone * (0.30f * other) * H - gone * gone * (0.35f + 0.75f * third) * H, roll = gone * (other - 0.5f) * 7, flip = std::cos(gone * (2 + 9 * luck)), small = 1 - 0.35f * gone, cr = std::cos(roll), sr = std::sin(roll);
                    float const keep = (1 - gone * gone) * (1 - 0.4f * gone), more = 0.55f + 0.75f * std::fabs(flip) * std::fmin(1.0f, 0.35f + gone * 6); if (keep <= 0.01f) continue;
                    TexVertex q[4]; bool fine = true;
                    for (int n = 0; n < 3 && fine; ++n) {
                        int const j = pick[n]; float const dx = (pa[j] - ma) * 0.0174533f * std::fmax(0.05f, mr) * flip, dy = ph[j] - mh, x = (dx * cr - dy * sr) * small, y = (dx * sr + dy * cr) * small, rad = mr + out + (pr[j] - mr) * (1 - gone);
                        fine = h.at(ma + x / std::fmax(0.05f, rad) * 57.29578f, rad, std::fmax(0.01f, mh + fall + y), q[n], 0.05f);
                        DWORD const tc = tint[ci[j]]; float const b = pb[j] * keep * more;
                        if (pass == 0) { q[n].u = h.half_u; q[n].v = h.half_v; q[n].color = lit(tc, (pg[j] + 0.10f * s) * keep * more, 0.06f * s * keep); }
                        else if (pass == 1) { q[n].u = pu[j]; q[n].v = pv[j]; q[n].color = lit(paler(tc, std::fmin(0.6f, b * 0.35f)), b, 0.2f * std::fmin(1.0f, b)); }
                        else { q[n].u = static_cast<float>(ci[j]) / kHoloRound * tiles * crack->u; q[n].v = (1 - static_cast<float>(ck[j]) / kHoloRows) * rows * crack->v; q[n].color = lit(paler(tc, 0.75f), 0.8f * keep * s, 0); }
                    }
                    if (!fine) continue;
                    q[3] = q[2]; h.quad(q[0], q[1], q[2], q[3], tex);
                }
            }
            h.out(tex); continue;
        }
        for (int k = 0; k < kHoloRows; ++k) for (int i = 0; i < kHoloRound; ++i) {
            if (banded && k % 5 == 4) break;
            if (!ok[k][i] || !ok[k][i + 1] || !ok[k + 1][i] || !ok[k + 1][i + 1]) continue;
            float more = 1, keep = held(k, i, more);
            if (keep <= 0) continue;
            int const piece = (i / 3) * 31 + k / 2 * 7; float const luck = some(piece, 3), f = (k + 0.5f) / kHoloRows;
            TexVertex q[4] = {v[k + 1][i], v[k + 1][i + 1], v[k][i], v[k][i + 1]};
            if (!ending && come < 1 && (shape <= 3 || shape == 5 || shape == 7)) keep *= upto((come - luck * 0.55f - f * 0.25f) * 6);       // it comes together
            if (ending == 2) { float const at = (1 - f) * 0.72f + luck * 0.28f - gone * 1.25f; if (at < 0) continue; if (at < 0.10f) more *= 1 + 2.2f * (1 - at / 0.10f); }
            else if (ending == 4) { keep *= (1 - gone) * (1 - gone); more *= 1 + 1.4f * std::exp(-gone * 6); }
            else if (ending == 7) keep *= (1 - gone) * (1 - gone * 0.5f);
            else if (ending == 8) { keep *= 1 - gone; more *= 1 + 0.8f * gone; }
            else if (ending == 9) { if (some(piece + static_cast<int>(t * 17) % 251 * 13, 2) < gone * 1.1f) continue; more *= 0.7f + 1.3f * some(static_cast<int>(t * 23) % 509, 4); }
            else if (ending == 10) { keep *= 1 - gone * gone * gone; more *= 1 + 0.5f * gone; }
            else if (ending == 5) keep *= 1 - gone;
            else if (ending == 6) more *= 1 + 1.6f * gone;
            else if (ending == 3) more *= 1 + 0.6f * gone;
            float line = 0;
            if (pass == 2) { line = upto((hurt * 1.15f - luck) * 5); if (line <= 0.01f) continue; }
            if (keep <= 0.01f) continue;
            for (int j = 0; j < 4; ++j) {
                int const row = j < 2 ? k + 1 : k, cl = i + (j & 1); float const b = shine[row][cl] * keep * more;
                if (pass == 0) { q[j].u = h.half_u; q[j].v = h.half_v; q[j].color = lit(tint[cl], glow[row][cl] * keep * more, 0.07f * s * keep); }
                else if (pass == 1) q[j].color = lit(paler(tint[cl], std::fmin(0.55f, b * 0.30f)), b, 0.24f * std::fmin(1.0f, b));
                else { q[j].u = (static_cast<float>(cl) / kHoloRound * tiles) * crack->u; q[j].v = (1 - static_cast<float>(row) / kHoloRows) * rows * crack->v; q[j].color = lit(paler(tint[cl], 0.75f), (0.55f + 0.5f * b) * line * keep * s, 0); }
            }
            h.quad(q[0], q[1], q[2], q[3], tex);
        }
        h.out(tex);
    }
    dev->SetTextureStageState(0, D3DTSS_ADDRESSU, D3DTADDRESS_CLAMP); dev->SetTextureStageState(0, D3DTSS_ADDRESSV, D3DTADDRESS_CLAMP);
    // its foot on the ground, and what's thrown about
    float const on = s * (ending ? 1 - gone : upto(up)) * (ending == 1 ? std::exp(-gone * 25) : 1.0f), foot = shape == 1 || shape == 7 ? R * 0.76f : shape == 3 ? R * 0.35f : shape == 6 ? R * 1.25f : R * 1.06f;
    if (shape == 6) h.hoop(foot, 0.03f, 0.05f, start, span, true, 0.2f, [&](float) { return (0.7f + hot) * on; }, col, false, 0.4f);
    else if (shape != 5 && shape != 13 && shape < 15) h.hoop(foot * (ending == 4 ? 1 + 1.5f * eased : 1), 0.03f, 0.045f, 0, 360, true, 0.2f, [&](float) { return (0.5f + 0.7f * hot + birth) * on; }, col, false, 0.4f);
    if (age < 0.7f && !ending) { float const q = age / 0.7f; h.hoop(R * (1 + 0.9f * (1 - (1 - q) * (1 - q))), 0.02f, R * 0.09f, 0, 360, true, 0, [&](float) { return (1 - q) * (1 - q) * 1.1f * s; }, [&](float a) { return paler(col(a), 0.3f); }, false, 0.4f); }
    if ((ending == 1 && r.sweep > 1.1f) || ending == 4) h.hoop(R * (1 + 2.0f * eased), 0.02f, R * 0.12f * (1 - 0.6f * gone), 0, 360, true, 0, [&](float) { return (1 - gone) * (1 - gone) * 1.5f * s; }, [&](float a) { return paler(col(a), 0.4f); }, false, 0.4f);
    int const bits = ending == 1 || ending == 2 || ending == 4 || ending == 6 ? 44 : 14;
    for (int i = 0; i < bits; ++i) {
        float const a = some(i, 3) * 360 + (ending ? 0 : t * (some(i, 4) - 0.5f) * 30), size = 0.010f + 0.013f * some(i, 6);
        if (ending == 1 || ending == 4) h.spark(a, R * (1 + eased * (0.5f + 2.0f * some(i, 5))), std::fmax(0.02f, H * (some(i, 2) + 0.35f * gone - gone * gone * (0.5f + some(i, 1)))), size * 1.4f, 1 + some(i, 7), paler(col(a), 0.55f), (1 - gone) * 1.7f * s);
        else if (ending == 2) { float const f = 1 - gone * 1.1f + 0.12f * (some(i, 2) - 0.3f); float rad = 0, ht = 0, aa = a; place(upto(f), aa, rad, ht); h.spark(a, rad, ht + H * 0.12f * some(i, 1), size * 1.3f, 1.6f, paler(col(a), 0.5f), std::sin(upto(gone) * 3.14159f) * 1.5f * s); }
        else if (ending == 6) h.spark(a, R * (1.6f - 1.55f * gone) * (0.5f + some(i, 5)), H * (0.5f + (some(i, 2) - 0.5f) * (1 - gone)), size * 1.3f, 1, paler(col(a), 0.55f), std::sin(gone * 3.14159f) * 1.6f * s);
        else if (shape == 18) { float const life = std::fmod(t * (0.10f + 0.14f * some(i, 1)) + some(i, 2), 1.0f); h.spark(a, R * (0.30f + 0.40f * some(i, 5)), H * (0.95f - 0.80f * life), size, 1.8f, paler(col(a), 0.5f), std::sin(life * 3.14159f) * 0.8f * on); }
        else { float const life = std::fmod(t * (0.16f + 0.22f * some(i, 1)) + some(i, 2), 1.0f); h.spark(a, R * (0.98f + 0.12f * some(i, 5)), life * H, size, 1.8f, paler(col(a), 0.5f), std::sin(life * 3.14159f) * 0.75f * on); }
    }
    if (ending == 6 && gone > 0.55f) { float const q = (gone - 0.55f) / 0.45f; h.spark(0, 0.001f, H * 0.5f, H * 0.17f * std::sin(q * 3.14159f), 1, paler(col(0), 0.35f), 1.2f * s * (1 - q * 0.5f)); }
    h.out(h.dot);
}

// (12) shadow images (mode 12): the very picture of somebody, cut out of what the game has just drawn, shown again beside them. As their shadows go,
// so do these. The cutting: what's as far away as they are, in front of nothing nearer and above the ground, inside a frame round them. All of it is put back
// before anything is shown. If any of it can't be done (g_images.state -1), nothing is drawn, and the addon shows its floating shields instead
constexpr int kMost = 16, kImagePeople = 2; constexpr UINT kImageSize = 1024;
struct Images {
    IDirect3DTexture8* tex[1 + 2 * kImagePeople] {};                    // the frame as it was, then for each: where they are (white on black), and them alone
    D3DFORMAT format = D3DFMT_UNKNOWN; int state = 0; DWORD used = 0;
    struct { bool there; DWORD index; float x0, y0, x1, y1, fx, fy, rhw, ppy; bool own; } who[kImagePeople] {};      // (own: the picture is of nobody else, and still there)
    IDirect3DSurface8* read = nullptr;                                  // (where the feeling for the ground is read back)
    // the ground round somebody: how much lower it is than where they stand (metres, less than 0: higher), under each of the four beside them, and how it slopes
    struct { DWORD index, when, used; bool known, fresh; float e, n, fe, fn, low[kMost], shown[kMost], se, sn, was[8]; float to[kMost][2], off[kMost][2]; bool exact; int no; } land[kImagePeople] {};      // (to, off: how much farther right and back than they'd stand, where there's a wall or no floor)
    void drop() { if (read) read->Release(); read = nullptr; for (auto& t : tex) { if (t) t->Release(); t = nullptr; } for (auto& q : who) q.own = false; format = D3DFMT_UNKNOWN; }
} g_images;
void image_quad(IDirect3DDevice8* dev, float x0, float y0, float x1, float y1, float z, DWORD color, float u, float v) {
    TexVertex const q[4] = {{x0 - 0.5f, y0 - 0.5f, z, 1, color, 0, 0}, {x1 - 0.5f, y0 - 0.5f, z, 1, color, u, 0}, {x0 - 0.5f, y1 - 0.5f, z, 1, color, 0, v}, {x1 - 0.5f, y1 - 0.5f, z, 1, color, u, v}};
    dev->DrawPrimitiveUP(D3DPT_TRIANGLESTRIP, 2, q, sizeof(TexVertex));
}
// where the i-th of them stands, seen from the camera: to the right, and back
// one way to stand: 0 beside them, as you see it; the others by the way they face: 1 a V behind them (35 degrees to either side, two by two, the way Formation
// has it), 2 the same in front, 3 in a line behind, 4 all round, 5 shoulder to shoulder
void stand(Ring const& r, int how, int i, float ce, float cn, float& right, float& back) {
    bool const lines = r.kind == 24; float const k = r.radius / 0.88f * std::fmax(0.3f, std::fmin(3.0f, r.extra)) * r.push, sd = i & 1 ? -1.0f : 1.0f; int const row = i / 2 + 1;
    if (how < 1 || how > 5) {                                           // (from the fifth on: a second row, in the gaps of the first)
        static float const side[8] = {0.836f, 1.54f, 1.19f, 2.24f, 1.89f, 2.94f, 2.59f, 0.55f}, behind[8] = {0.30f, 0.65f, 1.35f, 1.00f, 1.70f, 1.35f, 2.05f, 1.90f};
        right = sd * (lines ? row < 3 ? 0.20f * row : 0.40f + 0.13f * (row - 2) : side[row - 1]) * k; back = lines ? 0 : behind[row - 1] * k; return;
    }
    float off = 0, turn = 0; float const far_row = row < 3 ? 1.40f * row : 2.80f + 0.95f * (row - 2), near_row = row < 3 ? 0.52f * row : 1.04f + 0.30f * (row - 2);
    if (how == 1) { off = lines ? near_row : far_row; turn = 3.14159265f - sd * 0.6109f; }
    if (how == 2) { off = lines ? near_row : far_row; turn = sd * 0.6109f; }
    if (how == 3) {                                                     // (files of four)
        float const back2 = (i % 4 + 1) * (lines ? 0.34f : 1.15f), aside = i < 4 ? 0 : (i < 8 ? 1.0f : i < 12 ? -1.0f : 2.0f) * (lines ? 0.30f : 0.95f);
        off = std::hypot(back2, aside); turn = 3.14159265f + std::atan2(aside, back2);
    }
    if (how == 4) { if (i < 4) { off = lines ? 0.42f : 1.40f; turn = sd * (row == 1 ? 2.35619f : 0.785398f); } else if (i < 12) { off = lines ? 0.70f : 2.45f; turn = (i - 4) * 0.785398f + 0.392699f; } else { off = lines ? 0.95f : 3.40f; turn = (i - 12) * 1.570796f; } }
    if (how == 5) { off = lines ? 0.24f * row : row < 4 ? 0.95f * row : 0; turn = sd * 1.5707963f; if (!lines && row >= 4) { float const a = 0.95f * (row - 3) - 0.475f; off = std::hypot(a, 1.0f); turn = 3.14159265f - sd * std::atan2(a, 1.0f); } }
    float const e = off * k * std::sin(r.swing + turn), n = off * k * std::cos(r.swing + turn);
    right = -cn * e + ce * n; back = -ce * e - cn * n;
}
// extra2: from which way (tens) to which (ones), in hundredths; part: how far along that they are; extra: how far out
void beside(Ring const& r, int i, float& right, float& back) {
    Ring you {}; you.seen = true; float ce = 0, cn = 0; way_to(you, 180, ce, cn);
    int const both = static_cast<int>(r.extra2 * 100 + 0.5f), a = both / 10, b = both % 10; float const v = upto(r.part), ease = v * v * (3 - 2 * v);
    stand(r, v < 1 ? a : b, i, ce, cn, right, back); if (v <= 0 || v >= 1 || a == b) return;
    float r2 = 0, b2 = 0; stand(r, b, i, ce, cn, r2, b2); right += (r2 - right) * ease; back += (b2 - back) * ease;
}
// who else is about, and how wide they are (crowd): the cutting stops between them and whoever the shadows are of. crush: somebody stands right in them, or between them and you
// ---- the real floor. The zone's own file in the game's folder has the floors and walls everybody walks on: a sheet of squares of 4 by 4, and for each which
// pieces reach into it. Read once for a zone, to the side; what's round somebody is taken out of it when they've moved. So everything of ours that stands
// beside them stands on the ground, whoever or whatever is in the way of seeing it. (Its up and down is the game's: more is lower)
namespace land_ {
using u8 = unsigned char;
struct Map { u8* b; unsigned size, W, H, grid; };                      // (b: the piece with the floors in it, made readable)
inline unsigned D(u8 const* p) { unsigned v; std::memcpy(&v, p, 4); return v; }
inline float F(u8 const* p) { float v; std::memcpy(&v, p, 4); return v; }
u8 const kKey[256] = {0xE2, 0xE5, 0x06, 0xA9, 0xED, 0x26, 0xF4, 0x42, 0x15, 0xF4, 0x81, 0x7F, 0xDE, 0x9A, 0xDE, 0xD0, 0x1A, 0x98, 0x20, 0x91, 0x39, 0x49, 0x48, 0xA4, 0x0A, 0x9F, 0x40, 0x69, 0xEC, 0xBD, 0x81, 0x81, 0x8D, 0xAD, 0x10, 0xB8, 0xC1, 0x88, 0x15, 0x05, 0x11, 0xB1, 0xAA, 0xF0, 0x0F, 0x1E, 0x34, 0xE6, 0x81, 0xAA, 0xCD, 0xAC, 0x02, 0x84, 0x33, 0x0A, 0x19, 0x38, 0x9E, 0xE6, 0x73, 0x4A, 0x11, 0x5D, 0xBF, 0x85, 0x77, 0x08, 0xCD, 0xD9, 0x96, 0x0D, 0x79, 0x78, 0xCC, 0x35, 0x06, 0x8E, 0xF9, 0xFE, 0x66, 0xB9, 0x21, 0x03, 0x20, 0x29, 0x1E, 0x27, 0xCA, 0x86, 0x82, 0xE6, 0x45, 0x07, 0xDD, 0xA9, 0xB6, 0xD5, 0xA2, 0x03, 0xEC, 0xAD, 0x62, 0x45, 0x2D, 0xCE, 0x79, 0xBD, 0x8F, 0x2D, 0x10, 0x18, 0xE6, 0x0A, 0x6F, 0xAA, 0x6F, 0x46, 0x84, 0x32, 0x9F, 0x29, 0x2C, 0xC2, 0xF0, 0xEB, 0x18, 0x6F, 0xF2, 0x3A, 0xDC, 0xEA, 0x7B, 0x0C, 0x81, 0x2D, 0xCC, 0xEB, 0xA1, 0x51, 0x77, 0x2C, 0xFB, 0x49, 0xE8, 0x90, 0xF7, 0x90, 0xCE, 0x5C, 0x01, 0xF3, 0x5C, 0xF4, 0x41, 0xAB, 0x04, 0xE7, 0x16, 0xCC, 0x3A, 0x05, 0x54, 0x55, 0xDC, 0xED, 0xA4, 0xD6, 0xBF, 0x3F, 0x9E, 0x08, 0x93, 0xB5, 0x63, 0x38, 0x90, 0xF7, 0x5A, 0xF0, 0xA2, 0x5F, 0x56, 0xC8, 0x08, 0x70, 0xCB, 0x24, 0x16, 0xDD, 0xD2, 0x74, 0x95, 0x3A, 0x1A, 0x2A, 0x74, 0xC4, 0x9D, 0xEB, 0xAF, 0x69, 0xAA, 0x51, 0x39, 0x65, 0x94, 0xA2, 0x4B, 0x1F, 0x1A, 0x60, 0x52, 0x39, 0xE8, 0x23, 0xEE, 0x58, 0x39, 0x06, 0x3D, 0x22, 0x6A, 0x2D, 0xD2, 0x91, 0x25, 0xA5, 0x2E, 0x71, 0x62, 0xA5, 0x0B, 0xC1, 0xE5, 0x6E, 0x43, 0x49, 0x7C, 0x58, 0x46, 0x19, 0x9F, 0x45, 0x49, 0xC6, 0x40, 0x09, 0xA2, 0x99, 0x5B, 0x7B, 0x98, 0x7F, 0xA0, 0xD0};
// p: the piece as it is in the file, n long. Made readable where it is; false if it isn't what it's taken for
inline bool open(u8* b, unsigned n, Map& m) {
    if (n < 64) return false;
    if (b[3] >= 0x1B) {
        unsigned const all = D(b) & 0xFFFFFF; unsigned key = kKey[b[7] ^ 0xFF], count = 0;
        for (unsigned p = 8; p < all && p < n;) { unsigned const l = ((key >> 4) & 7) + 16; if ((key & 1) && p + l < all) for (unsigned i = 0; i < l && p + i < n; ++i) b[p + i] ^= 0xFF; key += ++count; p += l; }
    }
    unsigned const at = D(b + 8), W = b[12] * 10u, H = b[13] * 10u; if (at > n - 32 || !W || !H || W > 2560 || H > 2560) return false;
    unsigned const grid = D(b + at + 16); if (grid < 32 || grid >= n || (n - grid) / 4 < W * H) return false;
    m.b = b; m.size = n; m.W = W; m.H = H; m.grid = grid; return true;
}
struct Tri { float p[3][3], lo[3], hi[3], ny; bool flat; float se, sn; };      // (flat: one can stand on it; se, sn: how it slopes)
constexpr int kTris2 = 5000, kBins = 14, kInBins = 24000; constexpr float kRound = 5.0f;
struct Round { bool ok; float e, n, h; int count, start[kBins * kBins + 1]; short in[kInBins]; Tri t[kTris2]; };      // (bins: a yalm each way)
inline bool gather(Map const& m, float e, float n, float h, Round& r) {
    r.ok = false; r.e = e; r.n = n; r.h = h; r.count = 0; static unsigned done[1500][2]; int pairs = 0; bool whole = true;
    int const x0 = static_cast<int>(std::floor((e - kRound) / 4 + m.W / 2.0f)), x1 = static_cast<int>(std::floor((e + kRound) / 4 + m.W / 2.0f)), z0 = static_cast<int>(std::floor((n - kRound) / 4 + m.H / 2.0f)), z1 = static_cast<int>(std::floor((n + kRound) / 4 + m.H / 2.0f));
    for (int z = z0; z <= z1; ++z) for (int x = x0; x <= x1; ++x) {
        if (x < 0 || z < 0 || x >= static_cast<int>(m.W) || z >= static_cast<int>(m.H)) continue;
        unsigned const a = D(m.b + m.grid + (z * m.W + x) * 4); if (!a) continue; if (a > m.size - 4) return false;
        unsigned const l = D(m.b + a) & 0x3FFF; if (l > (m.size - a - 4) / 8) return false;
        for (unsigned k = 0; k < l; ++k) {
            unsigned const place = D(m.b + a + 4 + k * 8), what = D(m.b + a + 8 + k * 8); bool had = false; for (int i = 0; i < pairs && !had; ++i) had = done[i][0] == place && done[i][1] == what; if (had) continue;
            if (pairs >= 1500) { whole = false; continue; } done[pairs][0] = place; done[pairs++][1] = what;
            if (place > m.size - 64 || what > m.size - 16) return false;
            unsigned const po = D(m.b + what), to = D(m.b + what + 8), c = D(m.b + what + 12) & 0xFFFF; if (to >= m.size || (m.size - to) / 8 < c || po >= m.size) return false;
            float M[16]; std::memcpy(M, m.b + place, 64);
            for (unsigned q = 0; q < c; ++q) {
                Tri t; bool in = true;
                for (int v = 0; v < 3 && in; ++v) {
                    unsigned const i = (m.b[to + q * 8 + v * 2] | m.b[to + q * 8 + v * 2 + 1] << 8) & 0x7FFF; if ((m.size - po) / 12 <= i) { in = false; break; }
                    float const X = F(m.b + po + i * 12), Y = F(m.b + po + i * 12 + 4), Z = F(m.b + po + i * 12 + 8);
                    for (int k2 = 0; k2 < 3; ++k2) t.p[v][k2] = X * M[k2] + Y * M[4 + k2] + Z * M[8 + k2] + M[12 + k2];
                }
                if (!in) continue;
                for (int k2 = 0; k2 < 3; ++k2) { t.lo[k2] = std::fmin(t.p[0][k2], std::fmin(t.p[1][k2], t.p[2][k2])); t.hi[k2] = std::fmax(t.p[0][k2], std::fmax(t.p[1][k2], t.p[2][k2])); }
                if (!(t.lo[0] < e + kRound && t.hi[0] > e - kRound && t.lo[2] < n + kRound && t.hi[2] > n - kRound && t.lo[1] < h + 7 && t.hi[1] > h - 7)) continue;
                float const a1[3] = {t.p[1][0] - t.p[0][0], t.p[1][1] - t.p[0][1], t.p[1][2] - t.p[0][2]}, a2[3] = {t.p[2][0] - t.p[0][0], t.p[2][1] - t.p[0][1], t.p[2][2] - t.p[0][2]};
                float const nx = a1[1] * a2[2] - a1[2] * a2[1], ny = a1[2] * a2[0] - a1[0] * a2[2], nz = a1[0] * a2[1] - a1[1] * a2[0], len = std::sqrt(nx * nx + ny * ny + nz * nz); if (!(len > 1e-6f)) continue;
                t.ny = std::fabs(ny / len); t.flat = t.ny > 0.5f; t.se = t.flat ? -nx / ny : 0; t.sn = t.flat ? -nz / ny : 0;
                if (r.count >= kTris2) { whole = false; break; } r.t[r.count++] = t;
            }
        }
    }
    int const half = kBins / 2; int sum = 0;
    for (int z = 0; z < kBins; ++z) for (int x = 0; x < kBins; ++x) {
        r.start[z * kBins + x] = sum; float const bx = e + x - half, bz = n + z - half;
        for (int i = 0; i < r.count; ++i) { Tri const& t = r.t[i]; if (t.lo[0] <= bx + 1 && t.hi[0] >= bx && t.lo[2] <= bz + 1 && t.hi[2] >= bz) { if (sum >= kInBins) { whole = false; break; } r.in[sum++] = static_cast<short>(i); } }
    }
    r.start[kBins * kBins] = sum; r.ok = whole && r.count > 0; return r.ok;
}
inline int bin(Round const& r, float e, float n) { int const x = static_cast<int>(std::floor(e - r.e)) + kBins / 2, z = static_cast<int>(std::floor(n - r.n)) + kBins / 2; return x < 0 || z < 0 || x >= kBins || z >= kBins ? -1 : z * kBins + x; }
// the floor there that's nearest to a height, up to so much higher and so much lower
inline bool floor_at(Round const& r, float e, float n, float from, float up, float down, float& y, Tri const** on = nullptr) {
    int const b = bin(r, e, n); if (b < 0) return false; bool have = false;
    for (int k = r.start[b]; k < r.start[b + 1]; ++k) {
        Tri const& t = r.t[r.in[k]]; if (!t.flat || e < t.lo[0] || e > t.hi[0] || n < t.lo[2] || n > t.hi[2]) continue;
        auto side = [&](int i, int j) { return (t.p[j][0] - t.p[i][0]) * (n - t.p[i][2]) - (t.p[j][2] - t.p[i][2]) * (e - t.p[i][0]); };
        float const a = side(0, 1), c = side(1, 2), d = side(2, 0), s = 1e-4f; if (!((a >= -s && c >= -s && d >= -s) || (a <= s && c <= s && d <= s))) continue;
        float const Y = t.p[0][1] + (e - t.p[0][0]) * t.se + (n - t.p[0][2]) * t.sn; if (Y < from - up || Y > from + down) continue;
        if (!have || std::fabs(Y - from) < std::fabs(y - from)) { y = Y; have = true; if (on) *on = &t; }
    }
    return have;
}
// is there a wall between two places near each other, at the height of a chest?
inline bool wall(Round const& r, float e0, float n0, float e1, float n1, float y) {
    int const b0 = bin(r, e0, n0), b1 = bin(r, e1, n1); float const de = e1 - e0, dn = n1 - n0;
    for (int go = 0; go < (b0 == b1 ? 1 : 2); ++go) {
        int const b = go ? b1 : b0; if (b < 0) continue;
        for (int k = r.start[b]; k < r.start[b + 1]; ++k) {
            Tri const& t = r.t[r.in[k]]; if (t.flat || y < t.lo[1] || y > t.hi[1]) continue;
            float q[2][2]; int c = 0;                                   // (the wall at that height: a line)
            for (int i = 0; i < 3 && c < 2; ++i) { float const *A = t.p[i], *B = t.p[(i + 1) % 3]; if ((A[1] < y) != (B[1] < y)) { float const f = (y - A[1]) / (B[1] - A[1]); q[c][0] = A[0] + (B[0] - A[0]) * f; q[c++][1] = A[2] + (B[2] - A[2]) * f; } }
            if (c < 2) continue;
            float const we = q[1][0] - q[0][0], wn = q[1][1] - q[0][1], det = de * wn - dn * we; if (std::fabs(det) < 1e-7f) continue;
            float const u = ((q[0][0] - e0) * wn - (q[0][1] - n0) * we) / det, v = ((q[0][0] - e0) * dn - (q[0][1] - n0) * de) / det; if (u >= 0 && u <= 1 && v >= -0.02f && v <= 1.02f) return true;
        }
    }
    return false;
}
// from here to there on foot. Returns how much of the way it goes (1: all of it), and how high the floor is there
inline float walk(Round const& r, float e0, float n0, float y0, float e1, float n1, float& y) {
    float const l = std::hypot(e1 - e0, n1 - n0); int const steps = static_cast<int>(l / 0.3f) + 1; y = y0; float at = 0, pe = e0, pn = n0;
    for (int i = 1; i <= steps; ++i) {
        float const f = static_cast<float>(i) / steps, e = e0 + (e1 - e0) * f, n = n0 + (n1 - n0) * f; float Y = y;
        if (!floor_at(r, e, n, y, 0.55f, 1.2f, Y) || wall(r, pe, pn, e, n, std::fmin(y, Y) - 1.1f)) return at;
        y = Y; at = f; pe = e; pn = n;
    }
    return 1;
}
}

struct MapJob { char path[260]; land_::Map map; bool good; } g_map_job {};
land_::Map g_map {}; HANDLE g_map_run = nullptr; char g_map_want[260] = "", g_map_have[260] = ""; int g_map_no = 0;      // (no: one more for each that was read)
DWORD WINAPI map_job(void*) {
    MapJob& j = g_map_job; j.good = false; HANDLE const h = CreateFileA(j.path, GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr, OPEN_EXISTING, 0, nullptr); if (h == INVALID_HANDLE_VALUE) return 0;
    DWORD const all = GetFileSize(h, nullptr); DWORD at = 0, got = 0;
    for (int i = 0; i < 20000 && at + 16 < all && all != INVALID_FILE_SIZE; ++i) {      // (piece by piece: only the one with the floors is read whole)
        unsigned char head[8]; if (SetFilePointer(h, static_cast<LONG>(at), nullptr, FILE_BEGIN) == INVALID_SET_FILE_POINTER || !ReadFile(h, head, 8, &got, nullptr) || got != 8) break;
        DWORD const w = land_::D(head + 4), size = ((w >> 7) & 0x7FFFF) * 16; if (size < 16 || size > all - at) break;
        if ((w & 0x7F) == 0x1C && size > 80 && size < 48000000) {
            unsigned char* const b = static_cast<unsigned char*>(VirtualAlloc(nullptr, size, MEM_COMMIT | MEM_RESERVE, PAGE_READWRITE)); if (!b) break;
            if (SetFilePointer(h, static_cast<LONG>(at + 16), nullptr, FILE_BEGIN) != INVALID_SET_FILE_POINTER && ReadFile(h, b, size - 16, &got, nullptr) && got == size - 16 && land_::open(b, size - 16, j.map)) j.good = true; else VirtualFree(b, 0, MEM_RELEASE);
            break;
        }
        at += size;
    }
    CloseHandle(h); return 0;
}
void map_drop() { if (g_map.b) VirtualFree(g_map.b, 0, MEM_RELEASE); g_map = {}; ++g_map_no; }
void map_step() {
    if (g_map_run) {
        if (WaitForSingleObject(g_map_run, 0) != WAIT_OBJECT_0) return;
        CloseHandle(g_map_run); g_map_run = nullptr; map_drop(); std::strcpy(g_map_have, g_map_job.path); if (g_map_job.good) g_map = g_map_job.map;
    }
    if (std::strcmp(g_map_want, g_map_have) == 0) return;
    if (!g_map_want[0]) { map_drop(); g_map_have[0] = 0; return; }
    std::strcpy(g_map_job.path, g_map_want); DWORD id = 0; g_map_run = CreateThread(nullptr, 0, map_job, nullptr, 0, &id);
    if (g_map_run) SetThreadPriority(g_map_run, THREAD_PRIORITY_BELOW_NORMAL); else std::strcpy(g_map_have, g_map_want);
}
void map_stop() { if (g_map_run) { WaitForSingleObject(g_map_run, 5000); CloseHandle(g_map_run); g_map_run = nullptr; if (g_map_job.good) { map_drop(); g_map = g_map_job.map; } } map_drop(); g_map_want[0] = g_map_have[0] = 0; }
bool map_here() { return g_map.b && std::strcmp(g_map_want, g_map_have) == 0; }
land_::Round* round_at(Position const& c, DWORD now) {      // what's round there, looked up again when they've gone a little way
    static land_::Round r[2]; static struct { int no; DWORD used; } of[2] {};
    if (!map_here()) return nullptr;
    int o = of[1].used < of[0].used ? 1 : 0;
    for (int i = 0; i < 2; ++i) if (of[i].no == g_map_no && of[i].used && std::hypot(c.east - r[i].e, c.north - r[i].n) < 0.8f && std::fabs(c.height - r[i].h) < 1.5f) { of[i].used = now ? now : 1; return r[i].ok ? &r[i] : nullptr; }
    land_::gather(g_map, c.east, c.north, c.height, r[o]); of[o].no = g_map_no; of[o].used = now ? now : 1; return r[o].ok ? &r[o] : nullptr;
}
struct Near1 { DWORD index; float wide; } g_crowd[24]; int g_crowd_n = 0;
bool g_watch_on = false; bool g_crowd_new = false; DWORD g_crowd_at = 0;                       // (told lately? before that nobody can say a picture is clean)
struct Crush { DWORD index, used; bool on; DWORD since, touch; bool solo; } g_crush[4] {};
// ---- somebody drawn alone. The game draws one character at a time, and while it does, whose turn it is stands on its stack (where `watch` found it: their
// display's address). So each piece of theirs is drawn once more, on a sheet of its own with its own depth: them and nobody else, whoever stands in them.
// One function of the device is led past here for as long as shadow images are up, and put back when they aren't
struct Solo {
    struct One { DWORD index, display; IDirect3DSurface8 *sheet, *depth; int pieces; bool fresh, failed; DWORD born, last; } one[2] {}; DWORD others[24] {}; int other_n = 0;      // (born, last: since when, and when there was something of them last)
   
    void** table = nullptr; void *was = nullptr, *was70 = nullptr; bool on = false, busy = false; int n = 0; DWORD used = 0; UINT w = 0, h = 0; D3DFORMAT format = D3DFMT_UNKNOWN, deep = D3DFMT_UNKNOWN;
    void drop() { for (One& q : one) { if (q.sheet) q.sheet->Release(); if (q.depth) q.depth->Release(); q = One {}; } n = 0; w = h = 0; }
} g_solo;
using SoloCall = HRESULT(__stdcall*)(IDirect3DDevice8*, D3DPRIMITIVETYPE, UINT, UINT, UINT, UINT);
// ---- on the body itself (mode 16). The game draws somebody in pieces; right after each, the same piece is drawn again, only where it has just been drawn
// (as deep as that exactly), in something else: stone, ice, gold, lines of fire running over it. Their shape, how they move and how they're lit is the game's own.
// Whose piece it is: as with somebody drawn alone, below. The little programs are made by ps.py
DWORD const kPs_base[] = {0xFFFF0101u, 0x00000042u, 0xB00F0000u, 0x00000008u, 0x801F0000u, 0xB0E40000u, 0xA0E40000u, 0x00000004u, 0x801F0000u, 0x80E40000u, 0xA0E40003u, 0xA0E40004u, 0x00000005u, 0x811F0000u, 0x80E40000u, 0x90E40000u, 0x00000005u, 0x801F0001u, 0x80E40000u, 0x80E40000u, 0x00000005u, 0x811F0001u, 0x80E40001u, 0x80E40000u, 0x00000005u, 0x801F0000u, 0x80E40000u, 0xA0E40001u, 0x00000004u, 0x80170000u, 0x80E40001u, 0xA0E40002u, 0x80E40000u, 0x40000001u, 0x80080000u, 0xA0E40001u, 0x0000FFFFu};
DWORD const kPs_detail[] = {0xFFFF0101u, 0x00000042u, 0xB00F0000u, 0x00000008u, 0x80170000u, 0xB0E40000u, 0xA0E40000u, 0x40000003u, 0x82180000u, 0xA0FF0003u, 0xB0AA0000u, 0x00000012u, 0x80170000u, 0x80FF0000u, 0x80E40000u, 0xA0E40004u, 0x40000001u, 0x80080000u, 0xA0FF0004u, 0x0000FFFFu};
DWORD const kPs_flow[] = {0xFFFF0101u, 0x00000042u, 0xB00F0000u, 0x00000003u, 0x800F0000u, 0xB0E40000u, 0xA0E40000u, 0x00000005u, 0x821F0000u, 0x80E40000u, 0x80E40000u, 0x00000005u, 0x821F0000u, 0x80E40000u, 0xA0E40003u, 0x00000005u, 0x821F0000u, 0x80E40000u, 0xA0E40004u, 0x00000005u, 0x821F0000u, 0x80E40000u, 0xA0E40004u, 0x00000008u, 0x80170000u, 0x86E40000u, 0xA0E40001u, 0x40000001u, 0x80080000u, 0xB0AA0000u, 0x00000005u, 0x81170000u, 0x80E40000u, 0xA0E40002u, 0x00000005u, 0x80070000u, 0x80E40000u, 0x80FF0000u, 0x0000FFFFu};
DWORD const kPs_flat[] = {0xFFFF0101u, 0x00000042u, 0xB00F0000u, 0x00000005u, 0x801F0000u, 0xB0E40000u, 0xA0E40002u, 0x0000FFFFu};
DWORD const kPs_glow[] = {0xFFFF0101u, 0x00000042u, 0xB00F0000u, 0x00000008u, 0x801F0000u, 0xB0E40000u, 0xA0E40000u, 0x00000005u, 0x811F0000u, 0x80E40000u, 0x90E40000u, 0x00000005u, 0x811F0000u, 0x80E40000u, 0xA0E40002u, 0x0000FFFFu};
constexpr int kSkins = 32, kSteps = 4; enum { kBase, kDetail, kFlow, kFlat, kGlow, kPrograms };
struct Step { int program; IDirect3DTexture8* tex; float c[5][4]; };      // (tex null: the piece's own)
float nap_tall(float w);
struct Skins {
    struct One { DWORD display; int steps; Step step[kSteps]; float gone; int go; float way, tall, cut_an, cut_up; Position at, to; DWORD edge, tip; IDirect3DTexture8* noise; int part; } one[kSkins] {};      // (gone: how much of them has melted away, 0-1)
    int n = 0, said = 0; DWORD pieces = 0, used = 0;
    DWORD program[kPrograms] {}; IDirect3DDevice8* of = nullptr; bool bad = false;
    void clear() { for (int i = 0; i < n; ++i) { if (one[i].noise) one[i].noise->Release(); one[i].noise = nullptr; one[i].gone = 0; one[i].go = 0; one[i].part = 0; } for (int i = 0; i < n; ++i) for (int k = 0; k < one[i].steps; ++k) if (one[i].step[k].tex) { one[i].step[k].tex->Release(); one[i].step[k].tex = nullptr; } n = 0; }
    void drop() { clear(); if (of) for (DWORD& p : program) { if (p) of->DeletePixelShader(p); p = 0; } of = nullptr; bad = false; }
    int cuts = -1;                                                      // (whether the card can leave out what's on one side of a line)
    bool planes(IDirect3DDevice8* d) { if (cuts < 0) { D3DCAPS8 k {}; cuts = SUCCEEDED(d->GetDeviceCaps(&k)) && k.MaxUserClipPlanes > 0; } return cuts > 0; }
    bool ready(IDirect3DDevice8* d) {
        if (of == d) return !bad;
        clear(); for (DWORD& p : program) p = 0; of = d; bad = false; DWORD const* const code[kPrograms] = {kPs_base, kPs_detail, kPs_flow, kPs_flat, kPs_glow};
        for (int i = 0; i < kPrograms; ++i) if (FAILED(d->CreatePixelShader(code[i], &program[i])) || !program[i]) { program[i] = 0; bad = true; }
        return !bad;
    }
} g_skin;
void skin_piece(IDirect3DDevice8* d, SoloCall call, Skins::One const& q, D3DPRIMITIVETYPE t, UINT a, UINT b, UINT s2, UINT c) {
    DWORD write = 0, z = 0, blend = 0, src = 0, dst = 0, op = 0; d->GetRenderState(D3DRS_ZENABLE, &z); d->GetRenderState(D3DRS_ZWRITEENABLE, &write); d->GetRenderState(D3DRS_ALPHABLENDENABLE, &blend); d->GetRenderState(D3DRS_SRCBLEND, &src); d->GetRenderState(D3DRS_DESTBLEND, &dst);
    if (!z || !write || (blend && dst == D3DBLEND_ONE)) return;         // (a glow, or something see-through: not their body)
    d->GetTextureStageState(0, D3DTSS_COLOROP, &op); float const lit2 = op == D3DTOP_MODULATE4X ? 2.0f : op == D3DTOP_MODULATE2X ? 1.0f : 0.5f;
    static D3DRENDERSTATETYPE const rs[] = {D3DRS_ZFUNC, D3DRS_ZWRITEENABLE, D3DRS_ALPHATESTENABLE, D3DRS_ALPHABLENDENABLE, D3DRS_SRCBLEND, D3DRS_DESTBLEND, D3DRS_FOGCOLOR};
    static D3DTEXTURESTAGESTATETYPE const ts[] = {D3DTSS_ADDRESSU, D3DTSS_ADDRESSV, D3DTSS_MINFILTER, D3DTSS_MAGFILTER, D3DTSS_MIPFILTER, D3DTSS_TEXCOORDINDEX, D3DTSS_TEXTURETRANSFORMFLAGS};
    DWORD rw[7] {}, tw[7] {}, shader = 0; float cw[5][4] {}; IDirect3DBaseTexture8* tex = nullptr;
    for (int i = 0; i < 7; ++i) d->GetRenderState(rs[i], &rw[i]);
    for (int i = 0; i < 7; ++i) d->GetTextureStageState(0, ts[i], &tw[i]);
    d->GetPixelShader(&shader); d->GetPixelShaderConstant(0, cw, 5); d->GetTexture(0, &tex);
    d->SetRenderState(D3DRS_ZFUNC, D3DCMP_EQUAL); d->SetRenderState(D3DRS_ZWRITEENABLE, FALSE); d->SetRenderState(D3DRS_ALPHATESTENABLE, FALSE); d->SetRenderState(D3DRS_ALPHABLENDENABLE, TRUE);
    for (int k = 0; k < q.steps; ++k) {
        Step const& p = q.step[k]; if (!p.tex && !tex) continue;
        float cc[5][4]; std::memcpy(cc, p.c, sizeof(cc)); if (p.program == kBase || p.program == kGlow) for (int j = 0; j < 3; ++j) { cc[0][j] = std::fmin(1.0f, cc[0][j] * lit2); if (p.program == kBase) cc[4][j] = std::fmin(1.0f, cc[4][j] * 0.5f * std::fmax(1.0f, lit2)); }
        d->SetPixelShader(g_skin.program[p.program]); d->SetPixelShaderConstant(0, cc, 5); d->SetTexture(0, p.tex ? p.tex : tex);
        for (int i = 0; i < 2; ++i) d->SetTextureStageState(0, ts[i], p.tex ? D3DTADDRESS_WRAP : tw[i]);
        for (int i = 2; i < 5; ++i) d->SetTextureStageState(0, ts[i], D3DTEXF_LINEAR);
        d->SetTextureStageState(0, D3DTSS_TEXCOORDINDEX, tw[5]);
        d->SetRenderState(D3DRS_SRCBLEND, p.program == kBase ? D3DBLEND_SRCALPHA : p.program == kDetail ? D3DBLEND_DESTCOLOR : D3DBLEND_ONE);
        d->SetRenderState(D3DRS_DESTBLEND, p.program == kBase ? D3DBLEND_INVSRCALPHA : p.program == kDetail ? D3DBLEND_SRCCOLOR : D3DBLEND_ONE);
        d->SetRenderState(D3DRS_FOGCOLOR, p.program == kBase ? rw[6] : p.program == kDetail ? 0xFF808080 : 0xFF000000);      // (so far away it goes into the mist with them)
        call(d, t, a, b, s2, c);
    }
    for (int i = 0; i < 7; ++i) d->SetRenderState(rs[i], rw[i]);
    for (int i = 0; i < 7; ++i) d->SetTextureStageState(0, ts[i], tw[i]);
    d->SetPixelShader(shader); d->SetPixelShaderConstant(0, cw, 5); d->SetTexture(0, tex); if (tex) tex->Release();
    ++g_skin.pieces;
}
// (19) melting away: the piece is laid down first as depth alone, through a cloud with holes in it, then the game's own drawing of it goes only where that is; last its edges, glowing.
// -> false: draw it as always
bool melt_piece(IDirect3DDevice8* d, SoloCall call, Skins::One const& q, bool edges, D3DPRIMITIVETYPE t, UINT a, UINT b, UINT s2, UINT c) {
    if (!q.noise || !g_skin.program[kFlat]) return false;
    DWORD z = 0, write = 0, blend = 0, dst = 0; d->GetRenderState(D3DRS_ZENABLE, &z); d->GetRenderState(D3DRS_ZWRITEENABLE, &write); d->GetRenderState(D3DRS_ALPHABLENDENABLE, &blend); d->GetRenderState(D3DRS_DESTBLEND, &dst);
    if (q.gone >= 0.995f) return true;                                  // (nothing left)
    if (!z || !write || (blend && dst == D3DBLEND_ONE)) return q.gone > 0.45f;      // (a glow of theirs goes half way)
    static D3DRENDERSTATETYPE const rs[] = {D3DRS_ZFUNC, D3DRS_ZWRITEENABLE, D3DRS_ALPHATESTENABLE, D3DRS_ALPHAREF, D3DRS_ALPHAFUNC, D3DRS_ALPHABLENDENABLE, D3DRS_SRCBLEND, D3DRS_DESTBLEND, D3DRS_FOGCOLOR, D3DRS_COLORWRITEENABLE};
    static D3DTEXTURESTAGESTATETYPE const ts[] = {D3DTSS_ADDRESSU, D3DTSS_ADDRESSV, D3DTSS_MINFILTER, D3DTSS_MAGFILTER, D3DTSS_MIPFILTER};
    DWORD rw[10] {}, tw[5] {}, shader = 0; float cw[5][4] {}; IDirect3DBaseTexture8* tex = nullptr;
    for (int i = 0; i < 10; ++i) d->GetRenderState(rs[i], &rw[i]);
    for (int i = 0; i < 5; ++i) d->GetTextureStageState(0, ts[i], &tw[i]);
    d->GetPixelShader(&shader); d->GetPixelShaderConstant(0, cw, 5); d->GetTexture(0, &tex);
    auto cloud = [&](bool on) {
        if (on) { d->SetTexture(0, q.noise); d->SetPixelShader(g_skin.program[kFlat]); for (int i = 0; i < 2; ++i) d->SetTextureStageState(0, ts[i], D3DTADDRESS_WRAP); for (int i = 2; i < 5; ++i) d->SetTextureStageState(0, ts[i], D3DTEXF_LINEAR); }
        else { d->SetTexture(0, tex); d->SetPixelShader(shader); d->SetPixelShaderConstant(0, cw, 5); for (int i = 0; i < 5; ++i) d->SetTextureStageState(0, ts[i], tw[i]); for (int i = 0; i < 10; ++i) d->SetRenderState(rs[i], rw[i]); }
    };
    auto deep = [](float g) { float const v = (0.35f + 0.64f * g) * 255; return static_cast<DWORD>(v < 1 ? 1 : v > 254 ? 254 : v); };
    float cc[5][4] {}; for (float& v : cc[2]) v = 1;
    if (!edges) {
    cloud(true); d->SetPixelShaderConstant(0, cc, 5);
    d->SetRenderState(D3DRS_ALPHABLENDENABLE, FALSE); d->SetRenderState(D3DRS_COLORWRITEENABLE, 0); d->SetRenderState(D3DRS_ALPHATESTENABLE, TRUE); d->SetRenderState(D3DRS_ALPHAFUNC, D3DCMP_GREATEREQUAL); d->SetRenderState(D3DRS_ALPHAREF, deep(q.gone));
    call(d, t, a, b, s2, c);
    cloud(false); d->SetRenderState(D3DRS_ZFUNC, D3DCMP_EQUAL); call(d, t, a, b, s2, c); cloud(false); if (tex) tex->Release(); return true;
    }
    cloud(true); d->SetRenderState(D3DRS_ZFUNC, D3DCMP_EQUAL); d->SetRenderState(D3DRS_ZWRITEENABLE, FALSE); d->SetRenderState(D3DRS_ALPHABLENDENABLE, TRUE); d->SetRenderState(D3DRS_SRCBLEND, D3DBLEND_ONE); d->SetRenderState(D3DRS_DESTBLEND, D3DBLEND_ONE); d->SetRenderState(D3DRS_FOGCOLOR, 0xFF000000);
    d->SetRenderState(D3DRS_COLORWRITEENABLE, rw[9]); d->SetRenderState(D3DRS_ALPHATESTENABLE, TRUE); d->SetRenderState(D3DRS_ALPHAFUNC, D3DCMP_LESS);
    float const start = std::fmin(1.0f, q.gone * 12);                   // (no edges before there are holes)
    for (int k = 0; k < 4; ++k) {
        static float const wide[4] = {0.13f, 0.080f, 0.045f, 0.022f}, much[4] = {0.45f, 0.75f, 1, 1}; DWORD const col = k < 2 ? q.edge : q.tip;
        for (int j = 0; j < 3; ++j) cc[2][j] = (col >> (16 - 8 * j) & 255) / 255.0f * much[k] * start;
        d->SetPixelShaderConstant(0, cc, 5); d->SetRenderState(D3DRS_ALPHAREF, deep(q.gone + wide[k])); call(d, t, a, b, s2, c);
    }
    cloud(false); if (tex) tex->Release(); ++g_skin.pieces;
    return true;
}
// (19, on its way) the body itself shrinks, is flattened, flies off ...: everything of it is drawn into a smaller part of the picture, about a point in the world. Its depth stays, so
// what's before it still hides it. -> true: `was` is to be put back
// Somebody cut in two. The game's own drawing of them goes onto a sheet of its own instead (as with somebody drawn alone), and that picture is what's cut: its halves are then laid
// down wherever they are to be. (Seen Dec 28: asked to leave out what's on one side of a line, the game's drawing doesn't.) Two at a time; anybody else comes apart whole
struct Halves {
    struct One { DWORD index, used; IDirect3DTexture8* sheet; IDirect3DSurface8 *face, *depth; int pieces; bool fresh, ready, failed; } one[2] {};
    UINT w = 0, h = 0; bool bad = false; DWORD caught = 0, shown = 0, busy = 0; long why = 0;
    void let(One& q) { if (q.face) q.face->Release(); if (q.sheet) q.sheet->Release(); if (q.depth) q.depth->Release(); q = One {}; }
    void drop() { for (One& q : one) let(q); w = h = 0; }
    One* of(DWORD index) { for (One& q : one) if (q.used && q.index == index) return &q; return nullptr; }
    // -> 1 or 2: which one is theirs. 0: none free, or it can't be done
    int take(IDirect3DDevice8* d, DWORD index, DWORD now, UINT W, UINT H, D3DFORMAT deep) {
        if (bad || W < 64 || H < 64) return 0;
        UINT tw = W, th = H; D3DCAPS8 k {}; if (FAILED(d->GetDeviceCaps(&k))) return 0;
        if (k.TextureCaps & D3DPTEXTURECAPS_POW2) { tw = th = 1; while (tw < W) tw *= 2; while (th < H) th *= 2; }
        if (tw > k.MaxTextureWidth || th > k.MaxTextureHeight) { bad = true; why = 1; return 0; }
        if (tw != w || th != h) { drop(); w = tw; h = th; }
        One* q = of(index);
        if (!q) for (One& o : one) if (!o.used || now - o.used > 400) { q = &o; break; }
        if (!q) { ++busy; return 0; }
        if (q->index != index) { q->index = index; q->fresh = q->ready = false; q->pieces = 0; }
        q->used = now ? now : 1; if (q->failed) return 0;
        if (!q->sheet) {
            HRESULT r = d->CreateTexture(w, h, 1, D3DUSAGE_RENDERTARGET, D3DFMT_A8R8G8B8, D3DPOOL_DEFAULT, &q->sheet);
            if (SUCCEEDED(r)) r = q->sheet->GetSurfaceLevel(0, &q->face);
            if (SUCCEEDED(r)) r = d->CreateDepthStencilSurface(w, h, deep, D3DMULTISAMPLE_NONE, &q->depth);
            if (FAILED(r)) { why = r; let(*q); bad = true; return 0; }
        }
        return static_cast<int>(q - one) + 1;
    }
} g_halves;
// what came of a cut, piece by piece, since it was last asked (cutinfo): to find out why one doesn't show
struct Cuts { DWORD drawn, other, tried, done, shader, plain, lost, plane_no, view_no; float way, gone, mx, my, big, an, up, dx, dy, s; HRESULT hr; D3DVIEWPORT8 port; } g_cuts {};
bool smaller(IDirect3DDevice8* d, Skins::One const& q, D3DVIEWPORT8& was, int half = 0) {
    if (!q.go || FAILED(d->GetViewport(&was)) || was.Width < 64 || was.Height < 64) return false;
    D3DMATRIX V, P; if (FAILED(d->GetTransform(D3DTS_VIEW, &V)) || FAILED(d->GetTransform(D3DTS_PROJECTION, &P)) || std::fabs(P.m[2][3]) < 0.5f) { if (!projection_matrices_valid_) return false; V = cached_view_; P = cached_projection_; }
    auto spot = [&](Position const& p, float up, float& x, float& y) {
        float const w[3] = {p.east, p.height - up, p.north}; float e[4], k[4];
        for (int j = 0; j < 4; ++j) e[j] = w[0] * V.m[0][j] + w[1] * V.m[1][j] + w[2] * V.m[2][j] + V.m[3][j];
        for (int j = 0; j < 4; ++j) k[j] = e[0] * P.m[0][j] + e[1] * P.m[1][j] + e[2] * P.m[2][j] + e[3] * P.m[3][j];
        if (!(k[3] > 0.05f)) return false;
        x = (k[0] / k[3] + 1) * 0.5f * was.Width; y = (1 - k[1] / k[3]) * 0.5f * was.Height; return std::isfinite(x) && std::isfinite(y);
    };
    float fx, fy, mx, my, tx, ty; if (!spot(q.at, 0, fx, fy) || !spot(q.at, q.tall * 0.45f, mx, my)) return false;
    if (!spot(q.to, 0, tx, ty)) { tx = fx; ty = fy; }
    float const w = q.way; float sx = 1, sy = 1, px = fx, py = fy;
    switch (q.go) {
    case 1: sx = sy = 1 - w * w; break;                                 // into the ground, to nothing
    case 2: { float const u = std::fmax(0.0f, (w - 0.18f) / 0.82f); if (u <= 0) { sy = 1 - 0.22f * std::sin(w / 0.18f * 1.5708f); break; }      // crouched, then off
        float const k = std::pow(1 - u, 1.6f); sy = std::fmax(0.015f, k) * (1 - 0.22f * std::fmax(0.0f, 1 - u * 6)); sx = std::fmax(0.015f, k * (0.55f + 0.45f * std::cos(u * 16))); px = tx; py = ty; break; }
    case 3: { float const u = std::fmin(1.0f, w / 0.16f), v = std::fmin(1.0f, std::fmax(0.0f, (w - 0.16f) / 0.25f)); sy = 1 - 0.94f * u * u + 0.10f * std::sin(v * 3.14159f) * (1 - v); break; }      // flattened, and a small bounce
    case 4: { float const u = std::fmin(1.0f, w / 0.5f), v = std::fmax(0.0f, (w - 0.5f) / 0.5f); sx = 1 - 0.95f * u * u * (3 - 2 * u); px = mx; if (v > 0) { float a, b; if (spot(q.at, q.tall * 2.6f, a, b)) py = b; sy = 1 - 0.97f * v * v; } break; }      // thin as a ray, and up
    case 5: sx = sy = 1 - w * w * (3 - 2 * w); px = tx; py = ty; break;  // into somebody
    case 6: { float const u = std::fmin(1.0f, w / 0.45f), v = std::fmax(0.0f, (w - 0.55f) / 0.45f); sy = 1 - 0.975f * u * u; sx = 1 - 0.98f * v * v; px = mx; py = my; break; }      // an old television
    case 7: { float const k = 1 - w * w * w; sx = k * std::fmax(0.05f, std::fabs(std::cos(w * w * 22))); sy = k; px = mx; break; }      // round and round
    case 8: { float const k = 0.5f - 0.5f * std::cos(w * w * 44); sx = 1 - (0.05f + 0.20f * w) * k; sy = 1 - (0.05f + 0.20f * w) * (1 - k) * std::fmin(1.0f, w * 8); break; }      // it swells, and pops
    case 9: {                                                           // (cut in two along a line: this half of it, and the upper one slides off)
        if (!spot(q.at, q.tall * q.cut_up, mx, my)) { ++g_cuts.lost; return false; }
        float const an = q.cut_an, si = std::sin(an), co = std::cos(an), W = static_cast<float>(was.Width), H = static_cast<float>(was.Height), way = half ? 1.0f : -1.0f;
        float clip[4] = {way * W * 0.5f * si, -way * H * 0.5f * co, 0, way * ((W * 0.5f - mx) * si + (H * 0.5f - my) * co)}, plane[4] {};
        DWORD made = 0; d->GetVertexShader(&made); if (made & 1) ++g_cuts.shader; else ++g_cuts.plain; g_cuts.mx = mx; g_cuts.my = my; g_cuts.an = an; g_cuts.up = q.cut_up; g_cuts.port = was;
        if (made & 1) std::memcpy(plane, clip, sizeof(plane));          // (with a program of the game's: in the picture's own space. Without: in the world's)
        else { float e[4]; for (int i = 0; i < 4; ++i) e[i] = P.m[i][0] * clip[0] + P.m[i][1] * clip[1] + P.m[i][2] * clip[2] + P.m[i][3] * clip[3]; for (int i = 0; i < 4; ++i) plane[i] = V.m[i][0] * e[0] + V.m[i][1] * e[1] + V.m[i][2] * e[2] + V.m[i][3] * e[3]; }
        float const l = std::sqrt(plane[0] * plane[0] + plane[1] * plane[1] + plane[2] * plane[2]); if (!(l > 1e-9f)) return false;
        for (float& v : plane) v /= l;
        { HRESULT const h = d->SetClipPlane(0, plane); if (FAILED(h) || FAILED(d->SetRenderState(D3DRS_CLIPPLANEENABLE, 1))) { g_cuts.hr = h; ++g_cuts.plane_no; return false; } }
        float const e0 = std::fmin(1.0f, std::fmax(0.0f, (w - 0.16f) / 0.32f)), v = 1 - (1 - e0) * (1 - e0) * (1 - 0.35f * e0), big = std::fabs(fy - my) / std::fmax(0.1f, q.cut_up) * 0.9f, side = an < 0 ? -1.0f : 1.0f, steep = upto((std::fabs(an) - 0.75f) / 0.2f), low = half ? 1.0f : 0.0f, s = 1 - (half ? 0.05f + 0.13f * steep : 0.24f) * v;
        sx = sy = s; if (s > 0.999f) return true;
        {   // (a slant: the top half slides down along it, and what's under it gives a little. Steep: they fall away from each other)
            float const slide = big * (half ? -0.10f : 0.62f) * v, aside = big * (half ? -0.34f : 0.46f) * v, dx = -side * (slide * co * (1 - steep) + aside * steep), dy = side * slide * si * (1 - steep) * (1 - low) + big * 0.10f * v * steep * (1 - low); px = mx + dx / (1 - s); py = (half ? fy : my) + dy / (1 - s); if (!half) { g_cuts.dx = dx; g_cuts.dy = dy; g_cuts.s = s; g_cuts.big = big; } break; } }
    case 12: { float const k = w * w * (3 - 2 * w); sy = nap_tall(w); sx = 1 + k * 0.012f; break; }      // (asleep: down a little on its feet, a little wider for it, and slow breaths)
    case 10: case 11: {
        float const far_ = std::fmin(was.Width * 0.0070f, std::fabs(fy - my) * 0.11f) * std::fmin(1.0f, w * 9), s = 1 - 0.016f * std::fmin(1.0f, w * 9); int const beat = static_cast<int>(GetTickCount() / 33 % 9973);
        if (q.go == 11 && w > 0.25f && g_skin.planes(d)) {              // (only what's under a line that comes down)
            float const W = static_cast<float>(was.Width), H = static_cast<float>(was.Height), at_ = fy - std::fabs(fy - my) * 2.6f * (1 - (w - 0.25f) / 0.75f), step_ = 5, line = std::floor(at_ / step_) * step_; (void)W;
            float clip[4] = {0, -H * 0.5f, 0, H * 0.5f - line}, plane[4] {}; DWORD made = 0; d->GetVertexShader(&made);
            if (made & 1) std::memcpy(plane, clip, sizeof(plane));
            else { float e[4]; for (int i = 0; i < 4; ++i) e[i] = P.m[i][1] * clip[1] + P.m[i][3] * clip[3]; for (int i = 0; i < 4; ++i) plane[i] = V.m[i][0] * e[0] + V.m[i][1] * e[1] + V.m[i][2] * e[2] + V.m[i][3] * e[3]; }
            float const l = std::sqrt(plane[0] * plane[0] + plane[1] * plane[1] + plane[2] * plane[2]); if (l > 1e-9f) { for (float& v : plane) v /= l; if (SUCCEEDED(d->SetClipPlane(0, plane))) d->SetRenderState(D3DRS_CLIPPLANEENABLE, 1); }
        }
        if (s > 0.9999f) return true;
        sx = sy = s; px = mx + far_ * ((beat & 1) ? 1.0f : -1.0f) * (0.6f + 0.4f * some(beat, 3)) / (1 - s); py = my + far_ * 0.25f * (some(beat, 5) - 0.5f) / (1 - s); break; }
    default: return false;
    }
    sx = std::fmax(0.01f, std::fmin(1.0f, sx)); sy = std::fmax(0.01f, std::fmin(1.0f, sy)); px = std::fmax(0.0f, std::fmin(static_cast<float>(was.Width), px)); py = std::fmax(0.0f, std::fmin(static_cast<float>(was.Height), py));
    D3DVIEWPORT8 now = was; now.Width = static_cast<DWORD>(was.Width * sx + 0.5f); now.Height = static_cast<DWORD>(was.Height * sy + 0.5f); if (now.Width < 2) now.Width = 2; if (now.Height < 2) now.Height = 2;
    DWORD const left = static_cast<DWORD>(px * (1 - sx) + 0.5f), top = static_cast<DWORD>(py * (1 - sy) + 0.5f); now.X = was.X + (left + now.Width > was.Width ? was.Width - now.Width : left); now.Y = was.Y + (top + now.Height > was.Height ? was.Height - now.Height : top);
    if (FAILED(d->SetViewport(&now))) { d->SetViewport(&was); return false; }
    return true;
}
#ifdef BENCH_CLOCK
extern "C" __declspec(dllexport) DWORD g_bench_game = 0;
#endif
// is it the game's code for people and monsters that draws? The game goes through one small function of its own for each of the device's two; who called that one stands
// `at` places up (what they were handed, 3 of its own, then that). People: 22D44-22F55 (cloth) and 2E74B-2F073. Rooms, the ground and effects: from 44002 on. (FFXiMain, Dec 2026;
// with room on both sides, an update moves them a little.) 1 yes, 0 no, -1 it wasn't the game that called
int by_people(DWORD const* sp, int at) {
    static std::uintptr_t game = 0, size = 0; if (!game && !module_range("FFXiMain.dll", game, size)) return -1;
#ifdef BENCH_CLOCK
    if (g_bench_game) { game = g_bench_game; size = 0x1C0000; }
#endif
    if (sp[1] < game || sp[1] >= game + size) return -1;
    DWORD const from = sp[at]; return from >= game + 0x18000 && from < game + 0x3A000 ? 1 : 0;
}
HRESULT solo_any(SoloCall call, DWORD const* sp, int low, IDirect3DDevice8* d, D3DPRIMITIVETYPE t, UINT a, UINT b, UINT s2, UINT c) {
    HRESULT back = 0; DWORD const top = __readfsdword(4); int who = -1;
    if (reinterpret_cast<DWORD>(sp + 64) > top) return call(d, t, a, b, s2, c);
    // (two of them stand there: the one being drawn, near by, and further up the one that's next. Seen in game: 47 and 122 from where `watch` looks, about 10 less from here.
    // Cloth: its function keeps 16 less for itself and is handed fewer things, so about 21 nearer: 16 or so)
    int skin = -1;
    for (int i = low; i < 62 && who < 0 && skin < 0; ++i) {
        for (int p = 0; p < g_solo.n; ++p) if (sp[i] == g_solo.one[p].display) { who = p; break; }
        for (int p = 0; p < g_skin.n; ++p) if (sp[i] == g_skin.one[p].display) { skin = p; break; }
        if (who < 0 && skin < 0) continue;
        // (somebody else stands nearer: then it's that one's piece, and this is only who comes next, or was before)
        bool theirs = false; for (int j = low; j < i && !theirs; ++j) for (int k = 0; k < g_solo.other_n; ++k) if (sp[j] == g_solo.others[k] && sp[j] != sp[i]) { theirs = true; break; }
        if (theirs) { who = skin = -1; break; }
    }
    if (skin < 0) back = call(d, t, a, b, s2, c);
    else {
        IDirect3DSurface8* target = nullptr; D3DSURFACE_DESC desc {};
        if (SUCCEEDED(d->GetRenderTarget(&target)) && target) { target->GetDesc(&desc); target->Release(); }
        bool const seen = desc.Width == g_solo.w && desc.Height == g_solo.h; Skins::One const& q = g_skin.one[skin];
        bool const own = seen && q.go == 9 && q.part > 0 && q.gone < 0.995f; IDirect3DSurface8 *was_t = nullptr, *was_d = nullptr; D3DVIEWPORT8 was_v {}; bool on_sheet = false;
        g_solo.busy = true; bool const two = false;
        if (own && SUCCEEDED(d->GetRenderTarget(&was_t)) && was_t && SUCCEEDED(d->GetDepthStencilSurface(&was_d)) && was_d && SUCCEEDED(d->GetViewport(&was_v))) {
            Halves::One& p = g_halves.one[q.part - 1];
            if (p.face && p.depth && SUCCEEDED(d->SetRenderTarget(p.face, p.depth))) {
                on_sheet = true; if (!p.fresh) { p.fresh = true; p.ready = false; p.pieces = 0; d->Clear(0, nullptr, D3DCLEAR_TARGET | D3DCLEAR_ZBUFFER, 0, 1.0f, 0); }
                d->SetViewport(&was_v); ++p.pieces; ++g_halves.caught;
            } else { d->SetRenderTarget(was_t, was_d); d->SetViewport(&was_v); }
        }
        if (q.go == 9) { if (seen) ++g_cuts.drawn; else ++g_cuts.other; if (two) ++g_cuts.tried; g_cuts.way = q.way; g_cuts.gone = q.gone; }
        DWORD planes = 0; bool const lines = seen && q.go == 11; if (two || lines) d->GetRenderState(D3DRS_CLIPPLANEENABLE, &planes);
        for (int half = 0; half < (two ? 2 : 1); ++half) {
            D3DVIEWPORT8 whole {}; bool const less = seen && (two || (q.go && q.go != 9)) && q.gone < 0.995f && smaller(d, q, whole, half); bool const cut_ = two && less; if (cut_) ++g_cuts.done; if (two && !less && half) break;
            if (seen && (q.go == 10 || q.go == 11) && q.gone < 0.995f && q.steps > 0 && q.step[0].program == kBase) {      // (red comes and goes, then stays; then all of it thins out)
                static Skins::One z; z = q; float const w = q.way, red = w < 0.35f ? (0.45f + 0.55f * std::sin(w / 0.35f * 40)) * std::fmin(1.0f, w * 8) : 1, left = q.go == 10 ? std::fmax(0.0f, 1 - std::fmax(0.0f, w - 0.35f) / 0.63f) : 1; z.step[0].c[1][3] = q.step[0].c[1][3] * std::fmax(0.0f, red) * left;
                DWORD see = 15; bool const thin = q.go == 10 && w > 0.35f; if (thin) { d->GetRenderState(D3DRS_COLORWRITEENABLE, &see); d->SetRenderState(D3DRS_COLORWRITEENABLE, 0); }
                DWORD zw = 1, ab = 0, dst = 0; d->GetRenderState(D3DRS_ZWRITEENABLE, &zw); d->GetRenderState(D3DRS_ALPHABLENDENABLE, &ab); d->GetRenderState(D3DRS_DESTBLEND, &dst);
                back = 0; if (!thin || (zw && !(ab && dst == D3DBLEND_ONE))) back = call(d, t, a, b, s2, c);
                if (thin) d->SetRenderState(D3DRS_COLORWRITEENABLE, see);
                skin_piece(d, call, z, t, a, b, s2, c); if (less) d->SetViewport(&whole); if (lines) d->SetRenderState(D3DRS_CLIPPLANEENABLE, planes); break;
            }
            bool const melted = seen && q.gone > 0.001f && melt_piece(d, call, q, false, t, a, b, s2, c); if (!melted) back = call(d, t, a, b, s2, c);
            if (seen && q.steps > 0 && q.gone < 0.995f) skin_piece(d, call, q, t, a, b, s2, c);
            if (melted) melt_piece(d, call, q, true, t, a, b, s2, c);
            if (less) d->SetViewport(&whole);
            if (two || lines) d->SetRenderState(D3DRS_CLIPPLANEENABLE, planes);
            if (two && !cut_) break;                                    // (it couldn't: whole, once)
        }
        if (on_sheet) { d->SetRenderTarget(was_t, was_d); d->SetViewport(&was_v); }
        if (was_t) was_t->Release();
        if (was_d) was_d->Release();
        g_solo.busy = false;
    }
    if (who < 0) return back;
    Solo::One& q = g_solo.one[who]; if (q.failed || !q.sheet || !q.depth) return back;
    IDirect3DSurface8 *target = nullptr, *depth = nullptr; D3DVIEWPORT8 view {};
    if (SUCCEEDED(d->GetRenderTarget(&target)) && target && SUCCEEDED(d->GetDepthStencilSurface(&depth)) && depth && SUCCEEDED(d->GetViewport(&view))) {
        D3DSURFACE_DESC desc {}; target->GetDesc(&desc);
        if (desc.Width == g_solo.w && desc.Height == g_solo.h) {        // (the game's own picture, not a mirror or a shadow of theirs)
            g_solo.busy = true;
            if (SUCCEEDED(d->SetRenderTarget(q.sheet, q.depth))) {
                if (!q.fresh) { q.fresh = true; q.pieces = 0; d->Clear(0, nullptr, D3DCLEAR_TARGET | D3DCLEAR_ZBUFFER, 0xFF000000, 1.0f, 0); }
                d->SetViewport(&view); call(d, t, a, b, s2, c); ++q.pieces;
            } else q.failed = true;
            d->SetRenderTarget(target, depth); d->SetViewport(&view);
            g_solo.busy = false;
        }
    }
    if (target) target->Release(); if (depth) depth->Release();
    return back;
}
HRESULT __stdcall solo_dip(IDirect3DDevice8* d, D3DPRIMITIVETYPE t, UINT a, UINT b, UINT s2, UINT c) {
    SoloCall const call = reinterpret_cast<SoloCall>(g_solo.was); if ((!g_solo.n && !g_skin.n) || g_solo.busy) return call(d, t, a, b, s2, c);
    DWORD const* const sp = static_cast<DWORD const*>(__builtin_frame_address(0)); if (by_people(sp, 11) == 0) return call(d, t, a, b, s2, c);
    return solo_any(call, sp, 22, d, t, a, b, s2, c);
}
using PlainCall = HRESULT(__stdcall*)(IDirect3DDevice8*, D3DPRIMITIVETYPE, UINT, UINT);
HRESULT __stdcall plain_as(IDirect3DDevice8* d, D3DPRIMITIVETYPE t, UINT a, UINT, UINT, UINT c) { return reinterpret_cast<PlainCall>(g_solo.was70)(d, t, a, c); }
HRESULT __stdcall solo_dp(IDirect3DDevice8* d, D3DPRIMITIVETYPE t, UINT a, UINT c) {
    PlainCall const call = reinterpret_cast<PlainCall>(g_solo.was70); if ((!g_solo.n && !g_skin.n) || g_solo.busy) return call(d, t, a, c);
    DWORD made = 0; if (FAILED(d->GetVertexShader(&made)) || made != (D3DFVF_XYZ | D3DFVF_NORMAL | D3DFVF_DIFFUSE | D3DFVF_TEX1)) return call(d, t, a, c);
    DWORD const* const sp = static_cast<DWORD const*>(__builtin_frame_address(0)); if (by_people(sp, 9) != 1) return call(d, t, a, c);      // (the ground and the houses are made so too)
    return solo_any(&plain_as, sp, 6, d, t, a, 0, 0, c);
}
bool solo_lead(bool in) {
    if (in == g_solo.on) return true;
    DWORD old = 0; if (!g_solo.table || !VirtualProtect(g_solo.table + 70, 8, PAGE_EXECUTE_READWRITE, &old)) return false;
    bool good = true;
    if (in) { g_solo.was = g_solo.table[71]; g_solo.was70 = g_solo.table[70]; g_solo.table[71] = reinterpret_cast<void*>(&solo_dip); g_solo.table[70] = reinterpret_cast<void*>(&solo_dp); g_solo.on = true; }
    else if (g_solo.table[71] == reinterpret_cast<void*>(&solo_dip) && g_solo.table[70] == reinterpret_cast<void*>(&solo_dp)) { g_solo.table[71] = g_solo.was; g_solo.table[70] = g_solo.was70; g_solo.on = false; }
    else good = false;                                                  // (somebody else is in front of it now: left alone)
    VirtualProtect(g_solo.table + 70, 8, old, &old); return good;
}
void solo_stop() {
    g_solo.n = 0; g_skin.clear();
    if (g_solo.on && !solo_lead(false)) { HMODULE self = nullptr; GetModuleHandleExA(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_PIN, reinterpret_cast<char const*>(&solo_dip), &self); }      // (then this must stay in memory)
    g_solo.drop(); g_halves.drop();
}
Solo::One* solo_of(DWORD index) { for (int i = 0; i < g_solo.n; ++i) if (g_solo.one[i].index == index && g_solo.one[i].fresh && g_solo.one[i].pieces > 0) return &g_solo.one[i]; return nullptr; }
// clean enough to keep: nobody touches them, or did a moment ago
bool spotless(DWORD index, DWORD now) { for (auto const& q : g_crush) if (q.used && q.index == index && q.solo) return true; if (!g_crowd_at || now - g_crowd_at > 1200) return false; for (auto const& q : g_crush) if (q.used && q.index == index) return !q.on && (!q.touch || now - q.touch > 200); return false; }
bool crowded(DWORD index) { for (auto const& q : g_crush) if (q.used && q.index == index) return q.on; return false; }
bool crushed(DWORD index) { for (auto const& q : g_crush) if (q.used && q.index == index) return q.on && !q.solo; return false; }      // (their picture can't be had)
// can it be waited for that they're drawn by themselves? (always, once they were. If that never comes, the old way is taken after three seconds)
bool solo_waits(DWORD index, DWORD now) {
    static bool ever = false; static DWORD seen = 0, from = 0; bool here = false; for (int i = 0; i < g_solo.n; ++i) { ever = ever || g_solo.one[i].last; here = here || g_solo.one[i].index == index; }
    if (!g_solo.on || !here) { if (now - seen > 300) from = now; seen = now; return ever && now - from < 600; }      // (it's only just begun)
    for (int i = 0; i < g_solo.n; ++i) if (g_solo.one[i].index == index && g_solo.one[i].sheet && !g_solo.one[i].failed) return g_solo.one[i].last || now - g_solo.one[i].born < 3000; return false; }
int land_of(DWORD index, bool make) {
    int oldest = 0;
    for (int i = 0; i < kImagePeople; ++i) { if (g_images.land[i].used && g_images.land[i].index == index) return i; if (g_images.land[i].used < g_images.land[oldest].used) oldest = i; }
    if (!make) return -1;
    g_images.land[oldest] = {}; g_images.land[oldest].index = index; return oldest;
}
// How high is the ground beside them? The game doesn't say, but its picture knows how far away everything is: a row of dots up and down is held against it,
// and the lowest one that isn't behind anything is where the ground is. Read back only when they or the camera have moved, ten times a second at most
bool place_ground(Ring const& r, Position const& c, DWORD now) {
    auto& g = g_images.land[land_of(r.index, true)]; g.used = now ? now : 1;
    Ring you {}; you.seen = true; float ce = 0, cn = 0; way_to(you, 180, ce, cn);
    int const many = static_cast<int>(r.color) > kMost ? kMost : r.color < 1 ? 1 : static_cast<int>(r.color);
    float spot[kMost][2], turned = 0; for (int i = 0; i < kMost; ++i) { beside(r, i, spot[i][0], spot[i][1]); if (i < 4) turned = std::fmax(turned, std::hypot(spot[i][0] - g.was[i * 2], spot[i][1] - g.was[i * 2 + 1])); }
    float const moved = std::hypot(c.east - g.e, c.north - g.n) + std::hypot(ce - g.fe, cn - g.fn) * 1.2f;
    if (g.exact && g.fresh && map_here() && g.no == g_map_no && (now - g.when < 60 || moved + turned < 0.05f)) return true;
    land_::Round* const R = round_at(c, now); float y0 = 0; land_::Tri const* on = nullptr;
    if (!R || !land_::floor_at(*R, c.east, c.north, c.height, 0.7f, 0.7f, y0, &on)) { if (g.exact) { g.exact = false; g.fresh = false; std::memset(g.to, 0, sizeof(g.to)); } return false; }      // (no floor of the zone's: a lift, a house)
    bool const first = !g.exact || !g.fresh; bool good[kMost]; float y[kMost], part[kMost], at[kMost][2]; bool any = false;
    auto go = [&](float right, float back, float& Y) { return land_::walk(*R, c.east, c.north, y0, c.east - cn * right - ce * back, c.north + ce * right - cn * back, Y); };
    for (int i = 0; i < kMost; ++i) { part[i] = go(spot[i][0], spot[i][1], y[i]); good[i] = part[i] >= 1; at[i][0] = spot[i][0]; at[i][1] = spot[i][1]; if (!good[i] && i < many) any = true; }
    if (any) {                                                          // some can't stand where they would: the nearest free place each, behind you sooner than in front
        constexpr int kWays = 24, kOut = 6; static float const out[kOut] = {0.95f, 1.4f, 1.9f, 2.45f, 3.0f, 3.6f}; static float p[kWays * kOut][3]; int n = 0;
        if (r.kind != 24) for (int a = 0; a < kWays; ++a) for (int o = 0; o < kOut; ++o) { float const an = (a + (o & 1) * 0.5f) * kTwoPi / kWays, x = std::sin(an) * out[o], b = std::cos(an) * out[o]; float Y = 0; if (go(x, b, Y) >= 1) { p[n][0] = x; p[n][1] = b; p[n++][2] = Y; } }
        for (int i = 0; i < many; ++i) if (!good[i]) {
            int best = -1; float least = 1e9f;
            for (int k = 0; k < n; ++k) {
                float d = std::hypot(p[k][0] - spot[i][0], p[k][1] - spot[i][1]) + (p[k][1] < -0.2f ? 2.5f : 0);
                for (int j = 0; j < many; ++j) if (j != i && good[j]) { float const q = std::hypot(p[k][0] - at[j][0], p[k][1] - at[j][1]); if (q < 0.55f) d += (0.55f - q) * 12; }
                if (d < least) { least = d; best = k; }
            }
            if (best >= 0) { at[i][0] = p[best][0]; at[i][1] = p[best][1]; y[i] = p[best][2]; } else { at[i][0] *= part[i]; at[i][1] *= part[i]; }
            good[i] = true;
        }
    }
    for (int i = 0; i < kMost; ++i) {
        if (!good[i]) { at[i][0] *= part[i]; at[i][1] *= part[i]; }
        g.low[i] = y[i] - y0; g.to[i][0] = at[i][0] - spot[i][0]; g.to[i][1] = at[i][1] - spot[i][1]; if (first) { g.shown[i] = g.low[i]; g.off[i][0] = g.to[i][0]; g.off[i][1] = g.to[i][1]; }
    }
    auto less = [](float v) { return v < -1.1f ? -1.1f : v > 1.1f ? 1.1f : v; };
    g.se = on ? less(on->se) : 0; g.sn = on ? less(on->sn) : 0; g.known = g.fresh = g.exact = true; g.no = g_map_no; g.e = c.east; g.n = c.north; g.fe = ce; g.fn = cn; g.when = now; for (int i = 0; i < 4; ++i) { g.was[i * 2] = spot[i][0]; g.was[i * 2 + 1] = spot[i][1]; }
#ifdef BENCH_CLOCK
    if (std::getenv("FEEL")) { std::fprintf(stderr, "place y0 %.3f slope %.3f %.3f", y0, g.se, g.sn); for (int i = 0; i < many; ++i) std::fprintf(stderr, " %d:%.2f,%.2f%s%.2f", i, at[i][0], at[i][1], part[i] < 1 ? "*" : " ", g.low[i]); std::fprintf(stderr, "\n"); }
#endif
    return true;
}
void feel_ground(IDirect3DDevice8* dev, IDirect3DSurface8* target, D3DSURFACE_DESC const& desc, Ring const& r, Position const& c, const D3DVIEWPORT8& view, DWORD now) {
    int const bytes = desc.Format == D3DFMT_X8R8G8B8 || desc.Format == D3DFMT_A8R8G8B8 ? 4 : desc.Format == D3DFMT_R5G6B5 || desc.Format == D3DFMT_X1R5G5B5 || desc.Format == D3DFMT_A1R5G5B5 ? 2 : 0;
    auto& g = g_images.land[land_of(r.index, true)];
    g.used = now ? now : 1;
    if (!bytes) return;
    Ring you {}; you.seen = true; float ce = 0, cn = 0; way_to(you, 180, ce, cn);
    float const moved = std::hypot(c.east - g.e, c.north - g.n) + std::hypot(ce - g.fe, cn - g.fn) * 1.2f;
    float spot[8]; float turned2 = 0; for (int i = 0; i < 4; ++i) { beside(r, i, spot[i * 2], spot[i * 2 + 1]); turned2 = std::fmax(turned2, std::hypot(spot[i * 2] - g.was[i * 2], spot[i * 2 + 1] - g.was[i * 2 + 1])); }
    if (crowded(r.index)) {                                             // (they'd be felt instead of it: by how it sloped before)
        if (g.fresh) for (int i = 0; i < kMost; ++i) { float a = 0, b = 0; beside(r, i, a, b); float const e = -cn * a - ce * b, n = ce * a - cn * b; g.low[i] = std::fmax(-0.9f, std::fmin(0.9f, e * g.se + n * g.sn)); }
        return;
    }
    if (g.fresh && (now - g.when < 100 || (moved + turned2 < 0.06f && now - g.when < 1500))) return;
    constexpr int kSpots = 8, kDots = 60, kWide = 64, kTall = 1024; constexpr float kReach = 0.90f, kRound = 0.50f;
    if (!g_images.read && FAILED(dev->CreateImageSurface(kSpots * kWide, kTall, desc.Format, &g_images.read))) { g_images.read = nullptr; return; }
    IDirect3DTexture8*& t = g_images.tex[0]; IDirect3DSurface8* keep = nullptr;
    if (!t && FAILED(dev->CreateTexture(kImageSize, kImageSize, 1, D3DUSAGE_RENDERTARGET, desc.Format, D3DPOOL_DEFAULT, &t))) { t = nullptr; return; }
    if (FAILED(t->GetSurfaceLevel(0, &keep))) return;
    float const left = static_cast<float>(view.X), top = static_cast<float>(view.Y), right = std::fmin(left + view.Width, static_cast<float>(desc.Width)), bottom = std::fmin(top + view.Height, static_cast<float>(desc.Height));
    static short at[kSpots][kDots][2]; bool asked[kSpots] {}, any = false;
    dev->SetTexture(0, nullptr); dev->SetTextureStageState(0, D3DTSS_COLOROP, D3DTOP_SELECTARG2);
    dev->SetRenderState(D3DRS_SRCBLEND, D3DBLEND_ONE); dev->SetRenderState(D3DRS_DESTBLEND, D3DBLEND_ZERO);
    for (int i = 0; i < kSpots; ++i) {
        float a = 0, b = 0;
        if (i < 4) beside(r, i, a, b); else { a = i == 4 ? kRound : i == 5 ? -kRound : 0; b = i == 6 ? -kRound : i == 7 ? kRound : 0; }
        Position const p {c.east - cn * a - ce * b, c.north + ce * a - cn * b, c.height};
        float x[kDots], y[kDots], z[kDots], x0 = 1e9f, y0 = 1e9f, x1 = -1e9f, y1 = -1e9f; bool in[kDots];
        for (int k = 0; k < kDots; ++k) {
            float w = 0; at[i][k][0] = -1;
            in[k] = world_to_screen(Position {p.east, p.north, p.height + kReach * (2.0f * k / (kDots - 1) - 1)}, view, x[k], y[k], w, z[k]);
            if (in[k]) { x[k] = std::floor(x[k]); y[k] = std::floor(y[k]); in[k] = x[k] >= left && y[k] >= top && x[k] < right && y[k] < bottom; }
            if (in[k]) { x0 = std::fmin(x0, x[k]); y0 = std::fmin(y0, y[k]); x1 = std::fmax(x1, x[k] + 1); y1 = std::fmax(y1, y[k] + 1); }
        }
        if (x1 <= x0 || x1 - x0 > kWide || y1 - y0 > kTall) continue;
        RECT const from = {static_cast<LONG>(x0), static_cast<LONG>(y0), static_cast<LONG>(x1), static_cast<LONG>(y1)}, back = {0, 0, from.right - from.left, from.bottom - from.top};
        POINT const zero = {0, 0}, home = {from.left, from.top}, put = {i * kWide, 0};
        if (FAILED(dev->CopyRects(target, &from, 1, keep, &zero))) continue;
        dev->SetRenderState(D3DRS_ZFUNC, D3DCMP_ALWAYS); image_quad(dev, x0, y0, x1, y1, 0, 0xFF000000, 0, 0);
        static TexVertex dot[kDots * 6]; int count = 0;
        for (int k = 0; k < kDots; ++k) if (in[k]) {
            TexVertex const q[4] = {{x[k] - 0.5f, y[k] - 0.5f, z[k], 1, 0xFFFFFFFF, 0, 0}, {x[k] + 0.5f, y[k] - 0.5f, z[k], 1, 0xFFFFFFFF, 0, 0}, {x[k] - 0.5f, y[k] + 0.5f, z[k], 1, 0xFFFFFFFF, 0, 0}, {x[k] + 0.5f, y[k] + 0.5f, z[k], 1, 0xFFFFFFFF, 0, 0}};
            for (int o : {0, 1, 2, 2, 1, 3}) dot[count++] = q[o];
            at[i][k][0] = static_cast<short>(x[k] - x0 + i * kWide); at[i][k][1] = static_cast<short>(y[k] - y0);
        }
        dev->SetRenderState(D3DRS_ZFUNC, D3DCMP_LESSEQUAL); dev->DrawPrimitiveUP(D3DPT_TRIANGLELIST, count / 3, dot, sizeof(TexVertex));
        asked[i] = SUCCEEDED(dev->CopyRects(target, &from, 1, g_images.read, &put)); any = any || asked[i];
        if (FAILED(dev->CopyRects(keep, &back, 1, target, &home))) {
            dev->SetRenderState(D3DRS_ZFUNC, D3DCMP_ALWAYS); dev->SetTextureStageState(0, D3DTSS_COLOROP, D3DTOP_MODULATE); dev->SetTexture(0, t);
            image_quad(dev, x0, y0, x1, y1, 0, 0xFFFFFFFF, back.right / static_cast<float>(kImageSize), back.bottom / static_cast<float>(kImageSize)); dev->SetTexture(0, nullptr); dev->SetTextureStageState(0, D3DTSS_COLOROP, D3DTOP_SELECTARG2);
        }
    }
    keep->Release(); dev->SetRenderState(D3DRS_ZFUNC, D3DCMP_LESSEQUAL);
    D3DLOCKED_RECT lock {};
    if (!any || FAILED(g_images.read->LockRect(&lock, nullptr, D3DLOCK_READONLY))) return;
    float low[kSpots] {}; bool ok[kSpots] {};
    for (int i = 0; i < kSpots; ++i) if (asked[i]) {
        int last = -1, first = -1;                                      // (the lowest dot in sight; the lowest one asked about)
        for (int k = kDots - 1; k >= 0 && last < 0; --k) if (at[i][k][0] >= 0) {
            if (first < 0) first = k;
            unsigned char const* const px = static_cast<unsigned char const*>(lock.pBits) + at[i][k][1] * lock.Pitch + at[i][k][0] * bytes;
            if (px[0] > 127 || (bytes == 2 && px[1] > 0)) last = k;
        }
        ok[i] = last >= 0 && last < first && last > 1; low[i] = kReach * (2.0f * (last + 0.5f) / (kDots - 1) - 1);
    }
    g_images.read->UnlockRect();
    // how it slopes where they stand: from both sides, and where they don't agree (something stands there) the one that says less
    auto slope = [&](int plus, int minus) { float const a = low[plus] / kRound, b = -low[minus] / kRound; float s = ok[plus] && ok[minus] ? (std::fabs(a - b) < 0.35f ? (a + b) / 2 : std::fabs(a) < std::fabs(b) ? a : b) : ok[plus] ? a : ok[minus] ? b : 0; return s < -1.1f ? -1.1f : s > 1.1f ? 1.1f : s; };
    float const sr = slope(4, 5), sb = slope(7, 6);
    g.known = ok[4] || ok[5] || ok[6] || ok[7]; g.se = -cn * sr - ce * sb; g.sn = ce * sr - cn * sb;
    for (int i = 0; i < kMost; ++i) { float a = 0, b = 0; beside(r, i, a, b); g.low[i] = i < 4 && ok[i] ? low[i] : std::fmax(-0.5f, std::fmin(0.5f, a * sr + b * sb)); if (!g.fresh) g.shown[i] = g.low[i]; }
    g.e = c.east; g.n = c.north; g.fe = ce; g.fn = cn; g.when = now; g.fresh = true; std::memcpy(g.was, spot, sizeof(spot));
#ifdef BENCH_CLOCK
    if (std::getenv("FEEL")) { std::fprintf(stderr, "feel"); for (int i = 0; i < kSpots; ++i) std::fprintf(stderr, " %d:%.3f", ok[i], low[i]); std::fprintf(stderr, " slope %.3f %.3f\n", sr, sb); }
#endif
}
// ---- what else they can do than the same as you (frames: 0 the same, 1 the same a beat later, 2 jump in turn, 3 dance, 4 emotes they were taught).
// Small pictures of somebody are kept, ten by three to a sheet: of their last second, on the card; of an emote, four seconds, in a file (data/emotes/*.lem)
constexpr int kCellW = 204, kCellH = 340, kSheetW = 2048, kSheetH = 1024, kPerSheet = 30, kClipFrames = 60, kClips = 3; constexpr DWORD kClipEach = 67;
DWORD g_now = 0;
struct Shot { float x0, y0, x1, y1; };                                 // where it goes, from their feet, in metres (down: more)
struct Past {
    float view[30] {};                                                  // (from which side each was seen)
    IDirect3DTexture8 *mask = nullptr, *cut = nullptr; bool failed = false; DWORD index = 0, last = 0, used = 0; int next = 0; DWORD at[kPerSheet] {}; Shot shot[kPerSheet] {};
    void drop() { if (mask) mask->Release(); if (cut) cut->Release(); mask = cut = nullptr; failed = false; last = 0; next = 0; for (auto& a : at) a = 0; }
} g_past;
struct Clip {
    char path[260] {}; bool tried = false; int frames = 0; IDirect3DTexture8* sheet[2] {}; Shot shot[kClipFrames] {};
    void drop() { for (auto& p : sheet) { if (p) p->Release(); p = nullptr; } frames = 0; tried = false; }
    bool load(IDirect3DDevice8* dev) {
        if (tried) return frames > 0;
        tried = true;
        HANDLE const f = CreateFileA(path, GENERIC_READ, FILE_SHARE_READ, nullptr, OPEN_EXISTING, 0, nullptr); if (f == INVALID_HANDLE_VALUE) return false;
        DWORD const size = GetFileSize(f, nullptr), head = 16 + sizeof(shot); DWORD got = 0;
        unsigned char* const b = size > head && size < 12000000 ? static_cast<unsigned char*>(HeapAlloc(GetProcessHeap(), 0, size)) : nullptr;
        bool ok = b && ReadFile(f, b, size, &got, nullptr) && got == size && std::memcmp(b, "LEMO1\n", 6) == 0; CloseHandle(f);
        int n = 0; if (ok) { std::uint16_t v[3]; std::memcpy(v, b + 8, 6); n = v[0]; ok = n >= 8 && n <= kClipFrames && v[1] == kCellW && v[2] == kCellH; }
        if (ok) { std::memcpy(shot, b + 16, sizeof(shot)); for (int i = 0; i < n; ++i) { Shot const& q = shot[i]; ok = ok && q.x0 > -4 && q.x0 < q.x1 && q.x1 < 4 && q.y0 > -9 && q.y0 < q.y1 && q.y1 < 4; } }
        D3DLOCKED_RECT lock[2] {}; int locked = 0;
        for (int p = 0; ok && p < 2; ++p) {
            ok = SUCCEEDED(dev->CreateTexture(kSheetW, kSheetH, 1, 0, D3DFMT_A4R4G4B4, D3DPOOL_MANAGED, &sheet[p])); if (!ok) { sheet[p] = nullptr; break; }
            ok = SUCCEEDED(sheet[p]->LockRect(0, &lock[p], nullptr, 0)); if (ok) { ++locked; for (int y = 0; y < kSheetH; ++y) std::memset(static_cast<char*>(lock[p].pBits) + y * lock[p].Pitch, 0, kSheetW * 2); }
        }
        // dots: how many empty ones, how many of a picture, those; again and again
        DWORD at = head, dot = 0; DWORD const all = static_cast<DWORD>(n) * kCellW * kCellH;
        while (ok && dot < all) {
            if (at + 4 > size) { ok = false; break; }
            std::uint16_t k[2]; std::memcpy(k, b + at, 4); at += 4; dot += k[0];
            if (dot + k[1] > all || at + k[1] * 2u > size || (k[0] == 0 && k[1] == 0)) { ok = false; break; }
            for (int j = 0; j < k[1]; ++j, ++dot, at += 2) {
                int const cell = static_cast<int>(dot / (kCellW * kCellH)), in = static_cast<int>(dot % (kCellW * kCellH)), p = cell / kPerSheet, c = cell % kPerSheet;
                std::memcpy(static_cast<char*>(lock[p].pBits) + (c / 10 * kCellH + in / kCellW) * lock[p].Pitch + (c % 10 * kCellW + in % kCellW) * 2, b + at, 2);
            }
        }
        for (int p = 0; p < locked; ++p) sheet[p]->UnlockRect(0);
        if (b) HeapFree(GetProcessHeap(), 0, b);
        if (!ok) { for (auto& p : sheet) { if (p) p->Release(); p = nullptr; } return false; }
        frames = n; return true;
    }
} g_clips[kClips];
Clip g_own[2]; int g_own_now = 0; DWORD g_own_index = 0; DWORD g_own_used = 0;               // themselves, standing and fighting: for when the picture can't be had
DWORD g_clips_used = 0;
struct Teach {
    int state = 0, frames = 0, want = kClipFrames; char path[260] {}, why[80] {}; DWORD index = 0, start = 0; std::uint16_t* dots = nullptr; Shot shot[kClipFrames] {}; IDirect3DSurface8* read = nullptr;      // state: 0 nothing, 1 waiting, 2 at it, 3 done, 4 it couldn't
    void drop() { if (dots) HeapFree(GetProcessHeap(), 0, dots); dots = nullptr; if (read) read->Release(); read = nullptr; }
    void stop(char const* reason) { std::strncpy(why, reason, sizeof(why) - 1); state = 4; drop(); }
    void write() {
        HANDLE const f = CreateFileA(path, GENERIC_WRITE, 0, nullptr, CREATE_ALWAYS, 0, nullptr); if (f == INVALID_HANDLE_VALUE) { stop("the file couldn't be written"); return; }
        DWORD const all = static_cast<DWORD>(frames) * kCellW * kCellH, most = all * 2 + all / 8 + 64; unsigned char* const b = static_cast<unsigned char*>(HeapAlloc(GetProcessHeap(), 0, 16 + sizeof(shot) + most)); DWORD at = 16 + sizeof(shot), got = 0; bool ok = b != nullptr;
        if (ok) {
            std::memset(b, 0, at); std::memcpy(b, "LEMO1\n", 6); std::uint16_t const v[3] = {static_cast<std::uint16_t>(frames), kCellW, kCellH}; std::memcpy(b + 8, v, 6); std::memcpy(b + 16, shot, sizeof(shot));
            for (DWORD d = 0; d < all;) {
                std::uint16_t k[2] {}; while (d < all && dots[d] == 0 && k[0] < 65000) { ++k[0]; ++d; }
                DWORD const from = d; while (d < all && k[1] < 65000 && (dots[d] != 0 || (d + 3 < all && (dots[d + 1] || dots[d + 2] || dots[d + 3])))) { ++k[1]; ++d; }
                std::memcpy(b + at, k, 4); at += 4; std::memcpy(b + at, dots + from, k[1] * 2u); at += k[1] * 2u;
            }
            ok = WriteFile(f, b, at, &got, nullptr) && got == at; HeapFree(GetProcessHeap(), 0, b);
        }
        CloseHandle(f); if (!ok) { DeleteFileA(path); stop("the file couldn't be written"); return; }
        for (Clip& c : g_clips) if (std::strcmp(c.path, path) == 0) c.drop();
        for (Clip& c : g_own) if (std::strcmp(c.path, path) == 0) c.drop();
        state = 3; drop();
    }
} g_teach;
// a small copy of what's in that texture, by way of the game's picture (which is put back after this)
bool shrink(IDirect3DDevice8* dev, IDirect3DSurface8* target, IDirect3DTexture8* from, float x, float y, float u, float v, IDirect3DSurface8* to, int tx, int ty) {
    dev->SetTexture(0, from); image_quad(dev, x, y, x + kCellW, y + kCellH, 0, 0xFFFFFFFF, u, v); dev->SetTexture(0, nullptr);
    RECT const a = {static_cast<LONG>(x), static_cast<LONG>(y), static_cast<LONG>(x) + kCellW, static_cast<LONG>(y) + kCellH}; POINT const p = {tx, ty};
    return SUCCEEDED(dev->CopyRects(target, &a, 1, to, &p));
}
float side_of(Ring const& r) { Ring you {}; you.seen = true; float ce = 0, cn = 0; way_to(you, 180, ce, cn); return r.swing - std::atan2(ce, cn); }      // (which side of them you see)
void keep_small(IDirect3DDevice8* dev, IDirect3DSurface8* target, D3DSURFACE_DESC const& desc, Ring const& r, int n, float u, float v, DWORD now) {
    auto const& w = g_images.who[n]; bool const roomy = w.x1 - w.x0 >= kCellW && w.y1 - w.y0 >= kCellH;
    bool const full = !spotless(r.index, now), echo = r.frames == 1 && r.kind != 25, teach = (g_teach.state == 1 || g_teach.state == 2) && g_teach.index == r.index, past = !g_past.failed && (g_past.index == r.index || now - g_past.used > 1500);
    if (!teach && !past) return;
    IDirect3DTexture8 *const mask = g_images.tex[1 + n * 2], *const cut = g_images.tex[2 + n * 2];
    Shot const shot = {(w.x0 - w.fx) / w.ppy, (w.y0 - w.fy) / w.ppy, (w.x1 - w.fx) / w.ppy, (w.y1 - w.fy) / w.ppy};
    dev->SetRenderState(D3DRS_ZFUNC, D3DCMP_ALWAYS); dev->SetRenderState(D3DRS_SRCBLEND, D3DBLEND_ONE); dev->SetRenderState(D3DRS_DESTBLEND, D3DBLEND_ZERO); dev->SetTextureStageState(0, D3DTSS_COLOROP, D3DTOP_MODULATE);
    dev->SetTextureStageState(0, D3DTSS_MINFILTER, D3DTEXF_LINEAR); dev->SetTextureStageState(0, D3DTSS_MAGFILTER, D3DTEXF_LINEAR);
    if (teach) {
        if (g_teach.state == 1) { g_teach.state = 2; g_teach.start = now; g_teach.frames = 0; }
        if (full && g_teach.state == 2 && g_teach.frames == 0 && now - g_teach.start < 500) g_teach.start = now - (now - g_teach.start);      // (just begun: who's about isn't known yet)
        else if (full) g_teach.stop("somebody is too close to you, or in the way");
        else if (!roomy) g_teach.stop("the camera is too far away: come closer");
        else if (desc.Format != D3DFMT_X8R8G8B8 && desc.Format != D3DFMT_A8R8G8B8) g_teach.stop("it needs 32-bit color");
        else if (now - g_teach.start >= g_teach.frames * kClipEach) {
            if (!g_teach.frames) g_teach.start = now;
            if (!g_teach.dots) g_teach.dots = static_cast<std::uint16_t*>(HeapAlloc(GetProcessHeap(), HEAP_ZERO_MEMORY, kClipFrames * kCellW * kCellH * 2));
            if (!g_teach.read && FAILED(dev->CreateImageSurface(kCellW * 2, kCellH, desc.Format, &g_teach.read))) g_teach.read = nullptr;
            D3DLOCKED_RECT lock {};
            if (!g_teach.dots || !g_teach.read || !shrink(dev, target, mask, w.x0, w.y0, u, v, g_teach.read, 0, 0) || !shrink(dev, target, cut, w.x0, w.y0, u, v, g_teach.read, kCellW, 0) || FAILED(g_teach.read->LockRect(&lock, nullptr, D3DLOCK_READONLY))) g_teach.stop("the picture couldn't be read");
            else {
                static int const grain[4][4] = {{0, 8, 2, 10}, {12, 4, 14, 6}, {3, 11, 1, 9}, {15, 7, 13, 5}};
                std::uint16_t* o = g_teach.dots + static_cast<DWORD>(g_teach.frames) * kCellW * kCellH;
                for (int y = 0; y < kCellH; ++y) {
                    unsigned char const *const m = static_cast<unsigned char const*>(lock.pBits) + y * lock.Pitch, *const c = m + kCellW * 4;
                    for (int x = 0; x < kCellW; ++x) {
                        auto four = [&](int q) { int const z = (q + grain[y & 3][x & 3]) >> 4; return z > 15 ? 15 : z; };
                        int const a = m[x * 4 + 1] < 20 || x == 0 || y == 0 || x == kCellW - 1 || y == kCellH - 1 ? 0 : four(m[x * 4 + 1]);
                        *o++ = static_cast<std::uint16_t>(a ? a << 12 | four(c[x * 4 + 2]) << 8 | four(c[x * 4 + 1]) << 4 | four(c[x * 4]) : 0);
                    }
                }
                g_teach.read->UnlockRect(); g_teach.shot[g_teach.frames++] = shot;
                if (g_teach.frames >= g_teach.want) g_teach.write();
            }
        }
    }
    if (past) {
        if (g_past.index != r.index) { g_past.index = r.index; g_past.next = 0; for (auto& a : g_past.at) a = 0; }
        g_past.used = now;
        if (roomy && !full && now - g_past.last >= (echo ? 30u : 66u)) {
            if (!g_past.mask && FAILED(dev->CreateTexture(kSheetW, kSheetH, 1, D3DUSAGE_RENDERTARGET, desc.Format, D3DPOOL_DEFAULT, &g_past.mask))) g_past.mask = nullptr;
            if (g_past.mask && !g_past.cut && FAILED(dev->CreateTexture(kSheetW, kSheetH, 1, D3DUSAGE_RENDERTARGET, desc.Format, D3DPOOL_DEFAULT, &g_past.cut))) g_past.cut = nullptr;
            IDirect3DSurface8 *a = nullptr, *b = nullptr; int const c = g_past.next, tx = c % 10 * kCellW, ty = c / 10 * kCellH;
            if (!g_past.mask || !g_past.cut || FAILED(g_past.mask->GetSurfaceLevel(0, &a)) || FAILED(g_past.cut->GetSurfaceLevel(0, &b))) { if (a) a->Release(); a = nullptr; g_past.drop(); g_past.failed = true; }
            else if (shrink(dev, target, mask, w.x0, w.y0, u, v, a, tx, ty) && shrink(dev, target, cut, w.x0, w.y0, u, v, b, tx, ty)) { g_past.at[c] = now ? now : 1; g_past.shot[c] = shot; g_past.view[c] = side_of(r); g_past.next = (c + 1) % kPerSheet; g_past.last = now; }
            if (a) a->Release(); if (b) b->Release();
        }
    }
    dev->SetTextureStageState(0, D3DTSS_MINFILTER, D3DTEXF_POINT); dev->SetTextureStageState(0, D3DTSS_MAGFILTER, D3DTEXF_POINT);
}
// one picture of somebody to show: from which texture, which part of it, and where it goes. packed: where they are is in its alpha
struct Look { IDirect3DTexture8 *mask, *cut; bool packed; float u0, v0, u1, v1; Shot s; float share; };
struct Act { Look look[2]; int looks; float hop, flip, lean, slide; };
Look small_look(IDirect3DTexture8* mask, IDirect3DTexture8* cut, bool packed, int cell, Shot const& s, float share) {
    float const cx = (s.x1 - s.x0) / kCellW, cy = (s.y1 - s.y0) / kCellH, u = static_cast<float>(cell % 10 * kCellW), v = static_cast<float>(cell / 10 * kCellH);      // (one dot in from its edge)
    return {mask, cut, packed, (u + 1.5f) / kSheetW, (v + 1.5f) / kSheetH, (u + kCellW - 1.5f) / kSheetW, (v + kCellH - 1.5f) / kSheetH, {s.x0 + cx, s.y0 + cy, s.x1 - cx, s.y1 - cy}, share};
}
void clip_looks(Act& a, Clip const& c, float at) {
    float const f = std::fmod(at / (kClipEach * 0.001f), static_cast<float>(c.frames)); int const k0 = static_cast<int>(f) % c.frames, k1 = (k0 + 1) % c.frames; float const p = f - std::floor(f);
    a.looks = 2; a.look[0] = small_look(c.sheet[k0 / kPerSheet], c.sheet[k0 / kPerSheet], true, k0 % kPerSheet, c.shot[k0], 1 - p); a.look[1] = small_look(c.sheet[k1 / kPerSheet], c.sheet[k1 / kPerSheet], true, k1 % kPerSheet, c.shot[k1], p);
}
Act act_of(IDirect3DDevice8* dev, Ring const& r, int n, int i, float t, DWORD now) {
    auto const& w = g_images.who[n]; float const px = 1.0f / kImageSize;
    Act a {}; a.looks = 1; a.flip = 1;
    a.look[0] = {g_images.tex[1 + n * 2], g_images.tex[2 + n * 2], false, 1.5f * px, 1.5f * px, 1.5f * px + (w.x1 - w.x0 - 3) * px, 1.5f * px + (w.y1 - w.y0 - 3) * px, {(w.x0 + 1 - w.fx) / w.ppy, (w.y0 + 1 - w.fy) / w.ppy, (w.x1 - 2 - w.fx) / w.ppy, (w.y1 - 2 - w.fy) / w.ppy}, 1};
    if (crushed(r.index)) {                                             // somebody stands in them: the last clean two seconds, to and fro, those seen most like this
        int l[kPerSheet], m = 0; float best = 99;                       // (none kept yet: what's cut out close round them)
        if (g_past.mask && g_past.cut && g_past.index == r.index) for (int pass = 0; pass < 2; ++pass) for (int k = 0; k < kPerSheet; ++k) { int const c = (g_past.next + k) % kPerSheet; if (g_past.at[c]) { float const d = std::fabs(std::remainder(g_past.view[c] - side_of(r), kTwoPi)); if (!pass) best = std::fmin(best, d); else if (d < best + 0.25f) l[m++] = c; } }
        if (m) { int const round = m > 1 ? 2 * m - 2 : 1, at = static_cast<int>((t + 50) * 15 + i * 2) % round, k = at < m ? at : round - at; a.look[0] = small_look(g_past.mask, g_past.cut, false, l[k], g_past.shot[l[k]], 1); }
        if (r.index == g_own_index && (!m || best > 0.9f)) { Clip& c = g_own[g_own_now].path[0] && g_own[g_own_now].load(dev) ? g_own[g_own_now] : g_own[1 - g_own_now]; g_own_used = now; if (c.path[0] && c.load(dev)) clip_looks(a, c, t + 100 + i * 0.4f); }
    } else if (r.frames == 1 && g_past.mask && g_past.cut && g_past.index == r.index) {
        DWORD const late = 210u * (i % 4 + 1); int best = -1; DWORD diff = 0xFFFFFFFF;
        for (int k = 0; k < kPerSheet; ++k) if (g_past.at[k]) { DWORD const age = now - g_past.at[k]; if (age > 1600) continue; DWORD const d = age > late ? age - late : late - age; if (d < diff) { diff = d; best = k; } }
        if (best >= 0) a.look[0] = small_look(g_past.mask, g_past.cut, false, best, g_past.shot[best], 1);
    }
    if (r.frames == 2) {                                                // one after another; every other time with a turn in the air
        float const round = 2.6f, at = t - i * 0.24f + 10, p = std::fmod(at, round) / 0.62f; bool const spin = static_cast<int>(at / round) & 1;
        if (p < 1) { a.hop = 0.85f * 4 * p * (1 - p); if (spin) a.flip = std::cos(p * kTwoPi); }
    } else if (r.frames == 3) {                                         // two beats a second: a step to each side, a bounce on every beat, and a turn every fourth
        float const beat = t * 2.0f, q = beat - std::floor(beat); int const b = static_cast<int>(beat) + (i & 1) * 2, side = b & 1 ? 1 : -1; float const go = upto(q * 2.2f), step = go * go * (3 - 2 * go);
        a.slide = 0.13f * side * (2 * step - 1); a.lean = 0.15f * side * (2 * step - 1); a.hop = 0.09f * std::sin(q * 3.14159f);
        int const four = b / 4; float const face = four & 1 ? -1.0f : 1.0f; a.flip = b % 4 == 0 ? -face * std::cos(step * 3.14159f) : face;
    }
    if (r.frames == 4) {
        g_clips_used = now; int have[kClips], many = 0;
        for (int k = 0; k < kClips; ++k) if (g_clips[k].path[0] && g_clips[k].load(dev)) have[many++] = k;
        if (many) {
            float const at = t + 100 - i * 0.12f; int const turn = static_cast<int>(at / (kClipFrames * kClipEach * 0.002f)); Clip const& c = g_clips[have[(turn + (many > 1 && (i & 2) ? 1 : 0)) % many]];
            clip_looks(a, c, at);
        }
    }
    return a;
}
// how one of them is laid on: 0 what's behind it gets darker, 1 its picture, 2 its shape as light
void lay(IDirect3DDevice8* dev, Look const& l, int pass) {
    dev->SetTexture(0, pass == 1 ? l.cut : l.mask);
    dev->SetTextureStageState(0, D3DTSS_COLORARG1, l.packed && pass == 2 ? D3DTA_TEXTURE | D3DTA_ALPHAREPLICATE : D3DTA_TEXTURE);
    dev->SetRenderState(D3DRS_SRCBLEND, pass == 0 ? D3DBLEND_ZERO : D3DBLEND_ONE); dev->SetRenderState(D3DRS_DESTBLEND, pass == 0 ? l.packed ? D3DBLEND_INVSRCALPHA : D3DBLEND_INVSRCCOLOR : D3DBLEND_ONE);
}
struct Alpha {                                                         // (the picture's alpha counts while these are drawn; as it was afterwards)
    IDirect3DDevice8* dev; DWORD op, a1, a2, c1;
    explicit Alpha(IDirect3DDevice8* d) : dev(d), op(0), a1(0), a2(0), c1(0) {
        dev->GetTextureStageState(0, D3DTSS_ALPHAOP, &op); dev->GetTextureStageState(0, D3DTSS_ALPHAARG1, &a1); dev->GetTextureStageState(0, D3DTSS_ALPHAARG2, &a2); dev->GetTextureStageState(0, D3DTSS_COLORARG1, &c1);
        dev->SetTextureStageState(0, D3DTSS_ALPHAOP, D3DTOP_MODULATE); dev->SetTextureStageState(0, D3DTSS_ALPHAARG1, D3DTA_TEXTURE); dev->SetTextureStageState(0, D3DTSS_ALPHAARG2, D3DTA_DIFFUSE);
    }
    ~Alpha() { dev->SetTextureStageState(0, D3DTSS_ALPHAOP, op); dev->SetTextureStageState(0, D3DTSS_ALPHAARG1, a1); dev->SetTextureStageState(0, D3DTSS_ALPHAARG2, a2); dev->SetTextureStageState(0, D3DTSS_COLORARG1, c1); }
};
bool cut_out(IDirect3DDevice8* dev, IDirect3DSurface8* target, D3DSURFACE_DESC const& desc, Ring const& r, Position const& c, const D3DVIEWPORT8& view, int n, DWORD now) {
    auto& w = g_images.who[n];
    if (!solo_of(r.index) && solo_waits(r.index, now)) { w.there = w.own && w.index == r.index && g_images.tex[1 + n * 2] && g_images.tex[2 + n * 2]; return true; }
    if (w.index != r.index) w.own = false;
    bool const stays = w.own && solo_waits(r.index, now);               // (too near the camera for a new one: the last one stays, too)
    float x = 0, y = 0, rhw = 0, z = 0, tx = 0, ty = 0, trhw = 0, tz = 0;
    struct { float x0, y0, x1, y1; } const was = {w.x0, w.y0, w.x1, w.y1};
    if (!world_to_screen(c, view, x, y, rhw, z) || !world_to_screen(Position {c.east, c.north, c.height - r.tall}, view, tx, ty, trhw, tz)) { w.there = stays; return true; }
    float const ppy = std::fabs(cached_projection_.m[1][1]) * rhw * view.Height * 0.5f;
    float const left = static_cast<float>(view.X), top = static_cast<float>(view.Y), right = std::fmin(left + view.Width, static_cast<float>(desc.Width)), bottom = std::fmin(top + view.Height, static_cast<float>(desc.Height));
    w.x0 = std::floor(std::fmax(left, x - 1.0f * ppy)); w.x1 = std::floor(std::fmin(right, x + 1.0f * ppy)); w.y0 = std::floor(std::fmax(top, ty - (solo_of(r.index) ? 0.45f : 0.02f) * ppy)); w.y1 = std::floor(std::fmin(bottom, y + 0.40f * ppy));
    if (w.x1 - w.x0 < 8 || w.y1 - w.y0 < 8 || w.x1 - w.x0 > kImageSize || w.y1 - w.y0 > kImageSize) { w.x0 = was.x0; w.y0 = was.y0; w.x1 = was.x1; w.y1 = was.y1; w.there = stays; return true; }      // (too close to the camera, or out of sight: none this time)
    RECT const from = {static_cast<LONG>(w.x0), static_cast<LONG>(w.y0), static_cast<LONG>(w.x1), static_cast<LONG>(w.y1)}, back = {0, 0, from.right - from.left, from.bottom - from.top};
    POINT const zero = {0, 0}, home = {from.left, from.top};
    IDirect3DSurface8* s[3] {};
    int const id[3] = {0, 1 + n * 2, 2 + n * 2};
    bool ok = true;
    for (int i = 0; i < 3; ++i) {
        IDirect3DTexture8*& t = g_images.tex[id[i]];
        if (!t && FAILED(dev->CreateTexture(kImageSize, kImageSize, 1, D3DUSAGE_RENDERTARGET, desc.Format, D3DPOOL_DEFAULT, &t))) { t = nullptr; ok = false; break; }
        if (FAILED(t->GetSurfaceLevel(0, &s[i]))) { s[i] = nullptr; ok = false; break; }
    }
    ok = ok && SUCCEEDED(dev->CopyRects(target, &from, 1, s[0], &zero)); Solo::One* const solo = solo_of(r.index);
    if (ok) {
        float const u = back.right / static_cast<float>(kImageSize), v = back.bottom / static_cast<float>(kImageSize);
        dev->SetTextureStageState(0, D3DTSS_COLOROP, D3DTOP_SELECTARG2);
        dev->SetRenderState(D3DRS_SRCBLEND, D3DBLEND_ONE); dev->SetRenderState(D3DRS_DESTBLEND, D3DBLEND_ZERO);
        dev->SetRenderState(D3DRS_ZFUNC, D3DCMP_ALWAYS); image_quad(dev, w.x0, w.y0, w.x1, w.y1, 0, 0xFF000000, 0, 0);
        // a closed shape round the body, a little narrower at the feet and wide from the waist up. Its underside lies just above the ground, sloping as that does
        // White where the game's picture is in front of its far side, then black again where it's in front of its near side: what's left is inside it
        int const li = land_of(r.index, false); bool const known = li >= 0 && g_images.land[li].known; float const se = known ? g_images.land[li].se : 0, sn = known ? g_images.land[li].sn : 0;
        constexpr int kSides = 20, kLines = 5; float const wide = std::fmax(0.70f, r.radius * 0.92f), up[kLines] = {known ? 0.035f / r.tall : 0.05f, 0.18f, 0.45f, 0.95f, 1.0f}, out[kLines] = {known ? 0.60f : 0.30f, known ? 0.66f : 0.52f, 0.82f, 1.0f, 0.55f};
        static TexVertex e[kLines + 2][kSides + 1]; bool all = true;
        float room[kSides + 1]; for (float& q : room) q = 99;
        {
            float least = 99;
            for (int k = 0; k < g_crowd_n; ++k) if (g_crowd[k].index != r.index) {
                Ring other {}; other.index = g_crowd[k].index; Position p {}; if (!where_is(other, p)) continue;
                float const de = p.east - c.east, dn = p.north - c.north, d = std::hypot(de, dn); if (d > 9 || std::fabs(p.height - c.height) > 2.5f) continue;
                float const half = d * 0.45f / (0.45f + g_crowd[k].wide); least = std::fmin(least, half);
                float sx = 0, sy = 0, srhw = 0, sz = 0;
                if (srhw = 0, world_to_screen(p, view, sx, sy, srhw, sz) && srhw > rhw * 1.02f) {      // (nearer to you than they are: is it in the way?)
                    float const its = std::fabs(cached_projection_.m[1][1]) * srhw * view.Height * 0.5f, across = std::fabs(sx - x), body = 0.24f * ppy + g_crowd[k].wide * 0.62f * its, up2 = sy - std::fmax(1.7f, g_crowd[k].wide * 2) * its;
                    if (across < body && up2 < y - 0.25f * ppy) least = 0;
                }
                if (d > 0.01f) for (int i = 0; i <= kSides; ++i) { float const an = i * kTwoPi / kSides, co = (de * std::sin(an) + dn * std::cos(an)) / d; if (co > 0.05f) room[i] = std::fmin(room[i], half / co); }
            }
            int o = 0; bool have = false; for (int k = 0; k < 4 && !have; ++k) { if (g_crush[k].used && g_crush[k].index == r.index) { o = k; have = true; } else if (g_crush[k].used < g_crush[o].used) o = k; }
            if (!have) g_crush[o] = {r.index, 0, false, 0, 0, false};
            g_crush[o].solo = solo != nullptr;
            g_crush[o].used = now ? now : 1; if (least < 0.47f) g_crush[o].touch = now ? now : 1; bool const tight = least < (g_crush[o].on ? 0.33f : 0.27f); if (tight) { g_crush[o].on = true; g_crush[o].since = now; } else if (now - g_crush[o].since > 250) g_crush[o].on = false;
        }
        for (int k = 0; k < kLines + 2; ++k) for (int i = 0; i <= kSides; ++i) {
            float const q = k == 0 || k == kLines + 1 ? 0 : std::fmin(std::fmax(0.27f, room[i]), wide * out[k - 1]), hi = r.tall * (k == 0 ? up[0] : k == kLines + 1 ? 1.0f : up[k - 1]), an = i * kTwoPi / kSides;
            all = all && world_to_screen(Position {c.east + q * std::sin(an), c.north + q * std::cos(an), c.height - hi + (k < 3 ? q * (se * std::sin(an) + sn * std::cos(an)) : 0)}, view, e[k][i].x, e[k][i].y, e[k][i].rhw, e[k][i].z); e[k][i].u = e[k][i].v = 0;
        }
        D3DVIEWPORT8 only = view; only.X = from.left; only.Y = from.top; only.Width = back.right; only.Height = back.bottom;
        if (all && SUCCEEDED(dev->SetViewport(&only))) {
            dev->SetRenderState(D3DRS_ZFUNC, D3DCMP_GREATER);
            auto turned = [](TexVertex const& p, TexVertex const& q2, TexVertex const& s2) { return (q2.x - p.x) * (s2.y - p.y) - (q2.y - p.y) * (s2.x - p.x); };
            Ring you {}; you.seen = true; float te = 0, tn = 0; way_to(you, 180, te, tn); int near_side = static_cast<int>((std::atan2(te, tn) + kTwoPi) / kTwoPi * kSides) % kSides; float const sign = turned(e[3][near_side], e[3][near_side + 1], e[4][near_side]);      // (which way round the side toward you goes)
            for (int pass = 0; pass < 2; ++pass) {
                static TexVertex tri[(kLines + 1) * kSides * 6]; int count = 0; DWORD const tone = pass ? 0xFF000000u : 0xFFFFFFFFu;
                for (int k = 0; k <= kLines; ++k) for (int i = 0; i < kSides; ++i) for (int half = 0; half < 2; ++half) {
                    TexVertex const p = e[k][i], q2 = half ? e[k + 1][i + 1] : e[k][i + 1], s2 = half ? e[k + 1][i] : e[k + 1][i + 1]; TexVertex const t3[3] = {p, q2, s2}; float const area = turned(p, q2, s2);
                    if (std::fabs(area) < 0.01f || (area * sign > 0) != (pass == 1)) continue;
                    for (auto const& z2 : t3) { tri[count] = z2; tri[count++].color = tone; }
                }
                if (count) dev->DrawPrimitiveUP(D3DPT_TRIANGLELIST, count / 3, tri, sizeof(TexVertex));
            }
            dev->SetViewport(&view);
        }
        float nx = 0, ny = 0, nw = 0, nz = 0;
        if (r.spin > 0.2f && world_to_screen(Position {c.east, c.north, c.height - r.spin}, view, nx, ny, nw, nz)) {      // (the stars the game puts over a name are as far away as they are)
            float const wide2 = std::fmax(56.0f, view.Height * 0.042f), side2 = wide2 * 2.2f, l = std::fmax(w.x0, std::floor(nx - side2)), e2 = std::fmin(w.x1, std::floor(nx + side2)), u2 = std::fmax(w.y0, std::floor(ny - wide2 * 1.6f)), d2 = std::fmin(w.y1, std::floor(ny));
            dev->SetRenderState(D3DRS_ZFUNC, D3DCMP_ALWAYS); if (e2 > l && d2 > u2) image_quad(dev, l, u2, e2, d2, 0, 0xFF000000, 0, 0);
        }
        if (solo) {                                                     // (their sheet as it is; and white wherever something of them is, by its depth)
            IDirect3DSurface8* depth = nullptr; ok = SUCCEEDED(dev->GetDepthStencilSurface(&depth)) && depth && SUCCEEDED(dev->CopyRects(solo->sheet, &from, 1, s[2], &zero));
            if (ok && SUCCEEDED(dev->SetRenderTarget(solo->sheet, solo->depth))) {
                dev->SetViewport(&view); dev->SetTexture(0, nullptr); dev->SetTextureStageState(0, D3DTSS_COLOROP, D3DTOP_SELECTARG2); dev->SetRenderState(D3DRS_SRCBLEND, D3DBLEND_ONE); dev->SetRenderState(D3DRS_DESTBLEND, D3DBLEND_ZERO);
                dev->SetRenderState(D3DRS_ZFUNC, D3DCMP_ALWAYS); image_quad(dev, w.x0, w.y0, w.x1, w.y1, 0, 0xFF000000, 0, 0);
                dev->SetRenderState(D3DRS_ZFUNC, D3DCMP_GREATER); image_quad(dev, w.x0, w.y0, w.x1, w.y1, 0.99999f, 0xFFFFFFFF, 0, 0);
                ok = SUCCEEDED(dev->CopyRects(solo->sheet, &from, 1, s[1], &zero));
            } else ok = false;
            dev->SetRenderTarget(target, depth); dev->SetViewport(&view); if (depth) depth->Release();
        } else ok = SUCCEEDED(dev->CopyRects(target, &from, 1, s[1], &zero));
        dev->SetRenderState(D3DRS_ZFUNC, D3DCMP_ALWAYS);
        dev->SetTextureStageState(0, D3DTSS_COLOROP, D3DTOP_MODULATE); dev->SetTexture(0, g_images.tex[0]);
        dev->SetRenderState(D3DRS_SRCBLEND, D3DBLEND_DESTCOLOR); image_quad(dev, w.x0, w.y0, w.x1, w.y1, 0, 0xFFFFFFFF, u, v);
        dev->SetTexture(0, nullptr);
        if (!solo) ok = SUCCEEDED(dev->CopyRects(target, &from, 1, s[2], &zero)) && ok;
        w.index = r.index; w.fx = x; w.fy = y; w.rhw = rhw; w.ppy = ppy; if (ok) keep_small(dev, target, desc, r, n, u, v, now);
        if (FAILED(dev->CopyRects(s[0], &back, 1, target, &home))) {     // (as it was: drawn back if it can't be copied back)
            dev->SetTexture(0, g_images.tex[0]); dev->SetRenderState(D3DRS_SRCBLEND, D3DBLEND_ONE); image_quad(dev, w.x0, w.y0, w.x1, w.y1, 0, 0xFFFFFFFF, u, v); dev->SetTexture(0, nullptr);
        }
        dev->SetRenderState(D3DRS_ZFUNC, D3DCMP_LESSEQUAL);
        w.there = ok; w.own = ok && solo; w.index = r.index; w.fx = x; w.fy = y; w.rhw = rhw; w.ppy = ppy;
    }
    for (auto q : s) if (q) q->Release();
    return ok;
}
// what each of them is made of now
// where a cut goes through, and how it's turned: up to steep, either way, high or low
// (seed over 4096: whoever it is lies on the ground by then, or is on its way there. Steep, and low: a line at a height would go over them)
void cut_at(DWORD seed, float& an, float& up) {
    int const q = static_cast<int>(seed % 4096); bool const down = seed >= 4096; float const lean = down ? 0.95f + 0.45f * some(q, 11) : 0.12f + 1.05f * some(q, 11); an = some(q, 12) < 0.5f ? -lean : lean; up = down ? 0.07f + 0.12f * some(q, 13) : 0.30f + 0.36f * some(q, 13);
}
// where somebody sent flying ends up: high, and far beyond, as the camera sees it
Position up_there(Position const& c, float tall) {
    float x = cached_view_.m[0][2], z = cached_view_.m[2][2]; float const l = std::sqrt(x * x + z * z); if (l < 0.001f) { x = 0; z = 1; } else { x /= l; z /= l; }
    float const far_ = 14 + tall; return {c.east + x * far_, c.north + z * far_, c.height - 5.5f - tall * 1.1f};
}
void skin_next(IDirect3DDevice8* dev, int count, std::uintptr_t base, DWORD now) {
    float const t = static_cast<float>(now % 3600000u) / 1000.0f;
    for (int i = 0; i < count && i < kMaxRings && g_skin.n < kSkins; ++i) {
        Ring const& r = g_rings[i]; if (!r.active || r.mode != 16 || r.strength <= 0.01f) continue;
        std::uintptr_t const slot = base + r.index * sizeof(DWORD); DWORD e = 0, dp = 0;
        if (base && r.index < kMaxIndex && span_readable(slot, 4)) e = *reinterpret_cast<DWORD const*>(slot);
        if (e && span_readable(e + kEntityDisplayPtr, 4)) dp = *reinterpret_cast<DWORD const*>(e + kEntityDisplayPtr);
        if (!dp) continue;
        Skins::One& o = g_skin.one[g_skin.n]; o.display = dp; o.steps = 0; o.gone = 0; o.go = 0; o.noise = nullptr; bool fine = true;
        float const come = upto(r.out), k = upto(r.strength) * upto(come * 2.2f), fresh = std::exp(-r.lift * 3.0f), speed = r.spin; bool const own = r.cols == 0;
        struct Rgb { float r, g, b; }; auto col = [&](int n, float R2, float G2, float B2) { if (own) return Rgb {R2, G2, B2}; DWORD const c = r.col[n % r.cols]; return Rgb {(c >> 16 & 255) / 255.0f, (c >> 8 & 255) / 255.0f, (c & 255) / 255.0f}; };
        auto step = [&](int program, char const* pic) -> Step* {
            if (o.steps >= kSteps) return nullptr;
            Step& p = o.step[o.steps]; std::memset(&p, 0, sizeof(p)); p.program = program;
            if (pic) { char name[220]; std::snprintf(name, sizeof(name), "%s%s.png", r.more, pic); Picture const* const q = picture(dev, pic[0] == '*' ? r.file : name); if (!q->tex) { fine = false; return nullptr; } p.tex = q->tex; p.tex->AddRef(); }
            ++o.steps; return &p;
        };
        // their picture gone over in one colour: how light, how much of it, how it shines
        auto over = [&](Rgb c, float light, float much, Rgb shine, float gleam, float lift = 0) { if (Step* p = step(kBase, nullptr)) { float const w[3] = {0.36f, 0.48f, 0.26f}; for (int j = 0; j < 3; ++j) p->c[0][j] = w[j] * light; p->c[1][0] = c.r; p->c[1][1] = c.g; p->c[1][2] = c.b; p->c[1][3] = much * k; p->c[2][0] = shine.r * gleam; p->c[2][1] = shine.g * gleam; p->c[2][2] = shine.b * gleam; for (int j = 0; j < 4; ++j) { p->c[3][j] = 1 - lift; p->c[4][j] = lift; } } };
        auto made = [&](char const* pic, float much) { if (Step* p = step(kDetail, pic)) { p->c[0][0] = 1; p->c[3][3] = upto(come * 1.35f) * upto(much * k * 1.2f); for (float& q : p->c[4]) q = 0.5f; } };
        // thin: 1 broad bands, 0 hair lines
        auto runs = [&](char const* pic, Rgb c, float much, float rate, float thin, float start) {
            Step* const p = step(kFlow, pic); if (!p) return;
            float const a = std::fmod(t * rate * speed + start, 1.0f), a2 = std::fmod(a + 0.5f, 1.0f), half = 0.0625f + 0.22f * thin, sharp = std::cbrt(1 / (half * half * 256)); p->c[0][0] = a; p->c[0][1] = a2;
            p->c[1][0] = std::sin(a * 3.14159f); p->c[1][1] = std::sin(a2 * 3.14159f); for (int j = 0; j < 4; ++j) { p->c[3][j] = sharp; p->c[4][j] = sharp; }
            float const m = much * k * (1 + 0.8f * fresh); p->c[2][0] = std::fmin(1.0f, c.r * m); p->c[2][1] = std::fmin(1.0f, c.g * m); p->c[2][2] = std::fmin(1.0f, c.b * m);
        };
        auto white = [&](Rgb c) { return Rgb {0.5f + 0.5f * c.r, 0.5f + 0.5f * c.g, 0.5f + 0.5f * c.b}; };
        auto glow = [&](Rgb c, float much) { if (Step* p = step(kGlow, nullptr)) { p->c[0][0] = 0.36f; p->c[0][1] = 0.48f; p->c[0][2] = 0.26f; float const m = upto(much * k); p->c[2][0] = c.r * m; p->c[2][1] = c.g * m; p->c[2][2] = c.b * m; } };
        float const flick = 0.55f + 0.45f * std::sin(t * 23 * speed) * std::sin(t * 7.3f * speed + 1), breath = 0.5f + 0.5f * std::sin(t * 2.6f * speed);
        switch (r.kind) {
        case 1: { Rgb const c = col(0, 0.86f, 0.83f, 0.77f); over(c, 1.1f, 1, c, 0.10f, 0.62f); made("stone", 1); break; }
        case 2: { Rgb const c = col(0, 0.50f, 0.78f, 1.0f); over(c, 1.3f, 0.92f, {0.85f, 0.95f, 1}, 0.8f, 0.34f); made("ice", 1); runs("soft", {0.75f, 0.92f, 1}, 0.30f, 0.16f, 0.55f, 0); break; }
        case 3: { over({0.42f, 0.24f, 0.17f}, 1.1f, 0.85f, {0, 0, 0}, 0); runs("fire", col(0, 1, 0.28f, 0.04f), 0.85f, 0.30f, 0.80f, 0); runs("fire", col(1, 1, 0.72f, 0.18f), 0.85f, 0.30f, 0.22f, 0.94f); break; }
        case 4: { over({0.55f, 0.55f, 0.68f}, 1.1f, 0.55f, {0, 0, 0}, 0); runs("veins", col(0, 0.72f, 0.55f, 1), 0.65f + 0.35f * flick, 0.45f, 0.14f, 0); runs("veins", white(col(1, 0.9f, 0.9f, 1)), 0.12f + 0.40f * flick, 0.45f, 0.0f, 0); break; }
        case 5: { Rgb const c = col(0, 1, 0.74f, 0.26f); over(c, 1.35f, 0.95f, {1, 0.93f, 0.72f}, 0.95f, 0.22f); runs("soft", {1, 0.90f, 0.62f}, 0.45f, 0.20f, 0.45f, 0); break; }
        case 6: { Rgb const c = col(0, 0.25f, 0.85f, 1); over({c.r * 0.55f, c.g * 0.55f, c.b * 0.55f}, 1.4f, 0.88f, c, 0.7f); if (r.file[0]) if (Step* p = step(kFlat, "*")) { float const m = 0.38f * k * (0.8f + 0.2f * flick); p->c[2][0] = c.r * m; p->c[2][1] = c.g * m; p->c[2][2] = c.b * m; } runs("soft", c, 0.45f, 0.45f, 0.15f, 0); break; }
        case 7: { over({0.17f, 0.13f, 0.24f}, 1.2f, 0.92f, {0, 0, 0}, 0); runs("fire", col(0, 0.45f, 0.10f, 0.85f), 0.45f, 0.14f, 0.55f, 0); break; }
        case 8: { Rgb const c = col(0, 0.42f, 0.92f, 0.34f); over(c, 1.25f, 0.78f, {0.8f, 1, 0.7f}, 0.5f, 0.20f); runs("bubbles", c, 0.45f, 0.24f, 0.15f, 0); break; }
        case 9: glow(col(0, 1, 0.85f, 0.45f), 0.30f + 0.55f * breath); break;
        case 10: { Rgb const c = col(0, 0.45f, 0.75f, 1); over(c, 1.35f, 0.55f, {0.8f, 0.95f, 1}, 0.4f); runs("water", col(1, 0.75f, 0.93f, 1), 0.55f, 0.22f, 0.35f, 0); break; }
        case 11: { Rgb const c = col(0, 0.35f, 0.75f, 1); if (r.file[0]) if (Step* p = step(kFlat, "*")) { float const m = k * (0.70f + 0.45f * breath + 0.5f * fresh); p->c[2][0] = c.r * m; p->c[2][1] = c.g * m; p->c[2][2] = c.b * m; } glow(c, 0.20f); break; }
        // static: a television with no signal: other specks each moment, and a line that jumps
        case 12: { float const z = std::floor(t * 24 * speed), z1 = some(static_cast<int>(z) % 997, 3), z2 = some(static_cast<int>(z) % 991, 5); Rgb const c = col(0, 0.90f, 0.92f, 1); over({0.62f, 0.62f, 0.70f}, 1.0f, 0.55f, {0, 0, 0}, 0);
            runs("static", c, 0.45f + 0.30f * z1, 0, 0.40f, z1); runs("static", white(c), 0.45f + 0.35f * z2, 0, 0.30f, z2 * 0.98f); runs("veins", c, 0.75f * flick, 0.9f, 0.05f, 0); break; }
        case 13: { over({0.30f, 0.20f, 0.17f}, 1.2f, 0.95f, {0, 0, 0}, 0, 0.12f); made("stone", 1); if (Step* p = step(kFlat, "cracks")) { Rgb const c = col(0, 1, 0.36f, 0.05f); float const m = k * (0.75f + 0.35f * breath); p->c[2][0] = std::fmin(1.0f, c.r * m); p->c[2][1] = std::fmin(1.0f, c.g * m); p->c[2][2] = std::fmin(1.0f, c.b * m); } runs("soft", col(1, 1, 0.5f, 0.1f), 0.35f, 0.22f, 0.5f, 0); break; }      // magma
        case 14: { Rgb const c = col(0, 0.80f, 0.84f, 0.90f); over(c, 1.35f, 0.96f, {1, 1, 1}, 1.0f, 0.16f); runs("soft", {0.9f, 0.95f, 1}, 0.55f, 0.24f, 0.35f, 0); break; }      // silver
        case 15: { Rgb const c = col(0, 0.72f, 0.42f, 1); over(c, 1.35f, 0.90f, {1, 0.85f, 1}, 0.9f, 0.24f); made("facets", 1); runs("soft", {1, 0.8f, 1}, 0.45f, 0.30f, 0.30f, 0); break; }      // crystal
        case 16: { over({0.10f, 0.09f, 0.22f}, 1.2f, 0.95f, {0, 0, 0}, 0); runs("soft", col(0, 0.42f, 0.20f, 0.85f), 0.45f, 0.10f, 1.0f, 0); if (Step* p = step(kFlat, "stars")) { float const m = k * 0.75f; p->c[2][0] = p->c[2][1] = p->c[2][2] = m; } runs("glitter", {1, 0.95f, 0.85f}, 0.95f, 0.30f, 0.5f, 0); break; }      // the night sky
        case 17: { Rgb const c = col(0, 1, 0.92f, 0.62f); over(c, 1.7f, 0.65f, {1, 1, 0.9f}, 0.7f, 0.22f); glow(c, 0.25f + 0.25f * breath); runs("soft", {1, 0.97f, 0.8f}, 0.55f, 0.35f, 0.45f, 0); break; }      // holy light
        case 18: { over({0.45f, 0.45f, 0.5f}, 1.1f, 0.5f, {0, 0, 0}, 0); for (int q = 0; q < 3; ++q) { float const a = t * 1.1f * speed + q * 2.094f; runs(q == 1 ? "water" : "soft", own ? Rgb {0.5f + 0.5f * std::sin(a), 0.5f + 0.5f * std::sin(a + 2.094f), 0.5f + 0.5f * std::sin(a + 4.189f)} : col(q, 1, 1, 1), 0.60f, 0.30f + 0.07f * q, 0.8f, q * 0.33f); } break; }      // every colour
        case 19: { Rgb const c = col(0, 1, 0.75f, 0.25f); over({0.70f, 0.70f, 0.75f}, 1.0f, 0.40f, {0, 0, 0}, 0); if (Step* p = step(kFlat, "../shield/runes")) { float const m = k * (0.35f + 0.65f * breath); p->c[2][0] = c.r * m; p->c[2][1] = c.g * m; p->c[2][2] = c.b * m; } runs("fire", c, 0.35f, 0.25f, 0.3f, 0); break; }      // written on
        case 20: { over({0.05f, 0.16f, 0.07f}, 1.2f, 0.94f, {0, 0, 0}, 0); runs("code", col(0, 0.25f, 1, 0.40f), 1, 0.42f, 1.0f, 0); runs("code", {0.8f, 1, 0.85f}, 0.9f, 0.42f, 0.12f, 0.04f); break; }      // code
        case 21: { Rgb const c = col(0, 0.35f, 0.62f, 0.40f); over(c, 1.35f, 0.92f, {0.8f, 1, 0.85f}, 0.6f, 0.22f); made("scales", 1); runs("soft", {0.7f, 1, 0.8f}, 0.25f, 0.18f, 0.4f, 0); break; }      // scales
        case 22: { Rgb const c = col(0, 0.55f, 0.38f, 0.22f); over(c, 1.1f, 1, c, 0.1f, 0.50f); made("bark", 1); break; }      // wood
        case 23: { Rgb const c = col(0, 0.75f, 0.04f, 0.05f); over({0.70f, 0.55f, 0.55f}, 1.0f, 0.45f, {0, 0, 0}, 0); runs("drips", c, 0.85f, 0.16f, 1.0f, 0); runs("drips", c, 0.6f, 0.16f, 0.4f, 0.07f); break; }      // blood
        case 24: { if (Step* p = step(kBase, nullptr)) { p->c[0][0] = 0.36f; p->c[0][1] = 0.48f; p->c[0][2] = 0.26f; for (int j = 0; j < 3; ++j) p->c[3][j] = -1; for (int j = 0; j < 3; ++j) p->c[4][j] = 1; Rgb const c = col(0, 0.75f, 0.85f, 1); p->c[1][0] = c.r; p->c[1][1] = c.g; p->c[1][2] = c.b; p->c[1][3] = 0.92f * k; } break; }      // a negative
        case 25: { Rgb const c = col(0, 1, 0.92f, 0.65f); runs("glitter", c, 1, 0.55f, 0.55f, 0); runs("glitter", white(c), 0.9f, 0.80f, 0.35f, 0.4f); glow(c, 0.18f); break; }      // glitter
        case 26: { Rgb const c = col(0, 1, 0.35f, 0.60f); over({1, 0.72f, 0.82f}, 1.2f, 0.40f, {0, 0, 0}, 0); if (Step* p = step(kFlat, "hearts")) { float const m = k * (0.55f + 0.45f * breath); p->c[2][0] = c.r * m; p->c[2][1] = c.g * m; p->c[2][2] = c.b * m; } glow(c, 0.15f + 0.2f * breath); break; }      // hearts
        case 27: { over({0.92f, 0.92f, 0.95f}, 1.1f, 0.95f, {0, 0, 0}, 0); break; }                                    // its colour gone
        case 28: { over({0.96f, 0.98f, 1}, 1.0f, 0.55f, {0, 0, 0}, 0, 0.55f); made("snow", 1); runs("glitter", {0.9f, 0.96f, 1}, 0.6f, 0.35f, 0.3f, 0); break; }      // snowed on
        case 29: { Rgb const c = col(0, 0.30f, 0.85f, 1); over({0.16f, 0.19f, 0.26f}, 1.3f, 0.92f, c, 0.3f); if (Step* p = step(kFlat, "../shield/circuit")) { float const m = k * (0.5f + 0.2f * breath); p->c[2][0] = c.r * m; p->c[2][1] = c.g * m; p->c[2][2] = c.b * m; } runs("fire", c, 0.8f, 0.35f, 0.15f, 0); break; }      // a machine
        case 30: { Rgb const c = col(0, 1, 0.10f, 0.08f); over(c, 1.7f, 1, {0, 0, 0}, 0, 0.26f); break; }      // one colour, their shape still in it
        default: break;
        }
        ++g_skin.n; (void)fine;
    }
    for (int i = 0; i < count && i < kMaxRings; ++i) {                  // those melting away: what they're made of already, or as they are
        Ring const& r = g_rings[i]; if (!r.active || r.mode != 19 || (r.part <= 0.001f && !r.kind)) continue;
        std::uintptr_t const slot = base + r.index * sizeof(DWORD); DWORD e = 0, dp = 0;
        if (base && r.index < kMaxIndex && span_readable(slot, 4)) e = *reinterpret_cast<DWORD const*>(slot);
        if (e && span_readable(e + kEntityDisplayPtr, 4)) dp = *reinterpret_cast<DWORD const*>(e + kEntityDisplayPtr);
        if (!dp) continue;
        char name[220]; std::snprintf(name, sizeof(name), "%smelt.png", r.file); Picture const* const cloud = picture(dev, name); if (!cloud->tex) continue;
        Skins::One* o = nullptr; for (int k = 0; k < g_skin.n; ++k) if (g_skin.one[k].display == dp) o = &g_skin.one[k];
        if (!o) { if (g_skin.n >= kSkins) continue; o = &g_skin.one[g_skin.n++]; o->display = dp; o->steps = 0; o->noise = nullptr; o->go = 0; }
        if (o->noise) continue;
        o->noise = cloud->tex; o->noise->AddRef(); o->gone = upto(r.part); o->edge = r.cols > 0 ? r.col[0] : 0xFFFF8030u; o->tip = r.cols > 1 ? r.col[1] : o->edge;
        o->go = 0; if (r.kind && where_is(r, o->at)) {
            o->go = r.kind; o->way = upto(r.out); o->tall = r.tall; o->to = o->at;
            if (r.kind == 2) o->to = up_there(o->at, r.tall);
            else if (r.kind == 9) { cut_at(r.other, o->cut_an, o->cut_up); o->part = upto(r.out) > 0.12f && upto(r.out) < 0.99f && upto(r.part) < 0.995f ? g_halves.take(dev, r.index, now, g_solo.w, g_solo.h, g_solo.deep) : 0; }
            else if (r.kind == 5) { Ring w {}; w.index = r.other; Position p; if (r.other && r.other != r.index && where_is(w, p)) { o->to = p; o->to.height -= 1.1f; } }
            if (o->way >= 0.99f && o->go != 3 && o->go != 12) o->gone = 1;             // (there, and gone)
        }
    }
}
void solo_next(IDirect3DDevice8* dev, int count, DWORD now) {           // after this frame's have been used
    Solo& g = g_solo; int want = 0; DWORD index[2] {};
    for (int i = 0; i < count && i < kMaxRings && want < 2; ++i) if (g_rings[i].active && g_rings[i].mode == 12 && (want == 0 || index[0] != g_rings[i].index)) index[want++] = g_rings[i].index;
    if (g_teach.state && want == 0) {}
    int bodies = 0; for (int i = 0; i < count && i < kMaxRings; ++i) if (g_rings[i].active && (g_rings[i].mode == 16 || g_rings[i].mode == 19)) ++bodies;
    if (g_images.state < 0) want = 0;
    g_skin.clear();
    if ((!want && !bodies) || g_watch_on) { g.n = 0; if (g.on && (g_watch_on || now - g.used > 1500)) solo_stop(); return; }
    g.used = now; if (!g.table) g.table = *reinterpret_cast<void***>(dev);
    IDirect3DSurface8 *target = nullptr, *depth = nullptr; D3DSURFACE_DESC a {}, b {};
    bool ok = SUCCEEDED(dev->GetRenderTarget(&target)) && target && SUCCEEDED(target->GetDesc(&a)) && SUCCEEDED(dev->GetDepthStencilSurface(&depth)) && depth && SUCCEEDED(depth->GetDesc(&b));
    if (target) target->Release(); if (depth) depth->Release();
    if (!ok || a.MultiSampleType != D3DMULTISAMPLE_NONE || !solo_lead(true)) { g.n = 0; return; }
    if (a.Width != g.w || a.Height != g.h || a.Format != g.format || b.Format != g.deep) { g.drop(); g.w = a.Width; g.h = a.Height; g.format = a.Format; g.deep = b.Format; }
    std::uintptr_t const base = entity_array(); int n = 0;
    for (int i = 0; i < want; ++i) {
        std::uintptr_t const slot = base + index[i] * sizeof(DWORD); DWORD e = 0, d = 0;
        if (base && index[i] < kMaxIndex && span_readable(slot, 4)) e = *reinterpret_cast<DWORD const*>(slot);
        if (e && span_readable(e + kEntityDisplayPtr, 4)) d = *reinterpret_cast<DWORD const*>(e + kEntityDisplayPtr);
        if (!d) continue;
        Solo::One& q = g.one[n]; if (q.index != index[i] || !q.born) { q.born = now ? now : 1; q.last = 0; } else if (q.fresh && q.pieces > 0) q.last = now ? now : 1; q.index = index[i]; q.display = d; q.fresh = false; q.pieces = 0;
        if (!q.sheet && !q.failed && (FAILED(dev->CreateRenderTarget(g.w, g.h, g.format, D3DMULTISAMPLE_NONE, FALSE, &q.sheet)) || FAILED(dev->CreateDepthStencilSurface(g.w, g.h, g.deep, D3DMULTISAMPLE_NONE, &q.depth)))) { if (q.sheet) q.sheet->Release(); q.sheet = nullptr; q.depth = nullptr; q.failed = true; }
        ++n;
    }
    g.n = n; g.other_n = 0;
    for (int k = 0; k < g_crowd_n && base; ++k) {
        std::uintptr_t const slot = base + g_crowd[k].index * sizeof(DWORD); DWORD e = 0;
        if (g_crowd[k].index < kMaxIndex && span_readable(slot, 4)) e = *reinterpret_cast<DWORD const*>(slot);
        if (e && span_readable(e + kEntityDisplayPtr, 4)) { DWORD const d = *reinterpret_cast<DWORD const*>(e + kEntityDisplayPtr); if (d) g.others[g.other_n++] = d; }
    }
    if (bodies && g_skin.ready(dev)) skin_next(dev, count, base, now);
}
void cut_images(IDirect3DDevice8* dev, int count, const D3DVIEWPORT8& view, DWORD now) {      // before anything of ours is drawn
    for (auto& w : g_images.who) w.there = false;
    if (g_past.mask && now - g_past.used > 1500) g_past.drop();
    if (g_own_used && now - g_own_used > 60000) { g_own_used = 0; for (Clip& k : g_own) k.drop(); }
    if (g_clips_used && now - g_clips_used > 60000) { g_clips_used = 0; for (Clip& k : g_clips) k.drop(); }
    int todo = 0;
    static struct { DWORD index, used; float a, push; } turn[4] {};
    for (int i = 0; i < count && i < kMaxRings; ++i) if (g_rings[i].active && g_rings[i].mode == 12) {
        ++todo; Ring& r = g_rings[i]; int o = 0; bool known = false; float const want = r.u0 - 1;
        for (int j = 0; j < 4 && !known; ++j) { if (turn[j].used && turn[j].index == r.index) { o = j; known = true; } else if (turn[j].used < turn[o].used) o = j; }
        if (!known || now - turn[o].used > 1000) { turn[o].a = want; turn[o].push = 1; }
        else { float d = std::fmod(want - turn[o].a, kTwoPi); if (d > 3.14159265f) d -= kTwoPi; if (d < -3.14159265f) d += kTwoPi; turn[o].a = std::fmod(turn[o].a + d * std::fmin(1.0f, (now - turn[o].used) * 0.008f), kTwoPi); }
        r.swing = turn[o].a; r.push = 1; Position c {};
        if (r.kind != 25 && where_is(r, c)) {
            Ring you {}; you.seen = true; float ce = 0, cn = 0; way_to(you, 180, ce, cn);
            Position who[24]; float wide[24]; int m = 0; bool close = false;
            for (int k = 0; k < g_crowd_n; ++k) if (g_crowd[k].index != r.index) { Ring q {}; q.index = g_crowd[k].index; Position p {}; if (where_is(q, p) && std::fabs(p.height - c.height) < 2.5f) { wide[m] = g_crowd[k].wide; close = close || std::hypot(p.east - c.east, p.north - c.north) < 0.9f + wide[m] * 0.5f; who[m++] = p; } }
            float go = 1; int const many = r.color > kMost ? kMost : r.color < 1 ? 1 : static_cast<int>(r.color);
            // (drawn by themselves, nobody can get into their picture: then it's enough not to stand inside anybody)
            bool alone = false; for (auto const& q : g_crush) if (q.used && q.index == r.index && q.solo) alone = true;
            float const room = alone ? 0.22f : 0.75f, most = alone ? 1.45f : 2.65f;
            if (m && r.kind == 24) go = close ? alone ? 1.25f : 2.4f : 1;
            else if (m) { float least = 1e9f; for (float f = 1; f < most; f += alone ? 0.1f : 0.2f) {      // (the nearest at which nobody stands where they'd be; if there's none, the best there is)
                r.push = f; float bad = 0;
                for (int j = 0; j < many; ++j) { float a = 0, b = 0; beside(r, j, a, b); float const e = c.east - cn * a - ce * b, n = c.north + ce * a - cn * b; for (int k = 0; k < m; ++k) bad += std::fmax(0.0f, room + wide[k] - std::hypot(e - who[k].east, n - who[k].north)); }
                if (bad < least - 0.02f) { least = bad; go = f; } if (bad < 0.02f) break;
            } }
            turn[o].push += (go - turn[o].push) * std::fmin(1.0f, (known ? now - turn[o].used : 1000) * 0.0035f); r.push = turn[o].push;
        }
        turn[o].index = r.index; turn[o].used = now ? now : 1;
    }
    if (!todo) { if (g_images.tex[0] && now - g_images.used > 1500) g_images.drop(); return; }      // (not kept: a game that changes its screen can't while somebody holds these)
    g_images.used = now; g_now = now; if (g_crowd_new) { g_crowd_new = false; g_crowd_at = now ? now : 1; }
    if (g_images.state < 0) return;
    D3DDEVICE_CREATION_PARAMETERS how {};
    if (dev->TestCooperativeLevel() != D3D_OK || FAILED(dev->GetCreationParameters(&how)) || (how.hFocusWindow && (GetWindowLongA(how.hFocusWindow, GWL_EXSTYLE) & WS_EX_TOPMOST))) { g_images.drop(); g_images.state = -1; return; }      // (the whole screen its own: it's lost and made again when you leave it)
    IDirect3DSurface8* target = nullptr;
    if (FAILED(dev->GetRenderTarget(&target)) || !target) { g_images.state = -1; return; }
    D3DSURFACE_DESC desc {};
    bool ok = SUCCEEDED(target->GetDesc(&desc)) && desc.MultiSampleType == D3DMULTISAMPLE_NONE;
    if (ok && desc.Format != g_images.format) { g_images.drop(); g_images.format = desc.Format; }
    if (ok) {
        static struct { D3DTEXTURESTAGESTATETYPE what; DWORD want; } const set[] = {
            {D3DTSS_COLOROP, D3DTOP_MODULATE}, {D3DTSS_COLORARG1, D3DTA_TEXTURE}, {D3DTSS_COLORARG2, D3DTA_DIFFUSE}, {D3DTSS_ALPHAOP, D3DTOP_SELECTARG2}, {D3DTSS_ALPHAARG2, D3DTA_DIFFUSE}, {D3DTSS_TEXCOORDINDEX, 0},
            {D3DTSS_TEXTURETRANSFORMFLAGS, D3DTTFF_DISABLE}, {D3DTSS_ADDRESSU, D3DTADDRESS_CLAMP}, {D3DTSS_ADDRESSV, D3DTADDRESS_CLAMP}, {D3DTSS_MINFILTER, D3DTEXF_POINT}, {D3DTSS_MAGFILTER, D3DTEXF_POINT}, {D3DTSS_MIPFILTER, D3DTEXF_NONE}};
        constexpr int kSet = sizeof(set) / sizeof(set[0]);
        DWORD was[kSet] {}, next = 0, src = 0, dst = 0, shader = 0, z = 0;
        for (int i = 0; i < kSet; ++i) { dev->GetTextureStageState(0, set[i].what, &was[i]); dev->SetTextureStageState(0, set[i].what, set[i].want); }
        dev->GetTextureStageState(1, D3DTSS_COLOROP, &next); dev->SetTextureStageState(1, D3DTSS_COLOROP, D3DTOP_DISABLE);
        dev->GetRenderState(D3DRS_SRCBLEND, &src); dev->GetRenderState(D3DRS_DESTBLEND, &dst); dev->GetRenderState(D3DRS_ZFUNC, &z); dev->GetVertexShader(&shader);
        dev->SetVertexShader(D3DFVF_XYZRHW | D3DFVF_DIFFUSE | D3DFVF_TEX1);
        int n = 0;
        for (int i = 0; i < count && i < kMaxRings && n < kImagePeople && ok; ++i) {
            Position c {};
            if (g_rings[i].active && g_rings[i].mode == 12 && where_is(g_rings[i], c)) { if ((g_rings[i].kind == 20 || g_rings[i].kind == 24) && !place_ground(g_rings[i], c, now) && g_rings[i].kind == 20) feel_ground(dev, target, desc, g_rings[i], c, view, now); ok = cut_out(dev, target, desc, g_rings[i], c, view, n++, now); }
        }
        dev->SetTexture(0, nullptr);
        for (int i = 0; i < kSet; ++i) dev->SetTextureStageState(0, set[i].what, was[i]);
        dev->SetTextureStageState(1, D3DTSS_COLOROP, next);
        dev->SetRenderState(D3DRS_SRCBLEND, src); dev->SetRenderState(D3DRS_DESTBLEND, dst); dev->SetRenderState(D3DRS_ZFUNC, z); dev->SetVertexShader(shader);
    }
    target->Release();
    g_images.state = ok ? 1 : -1;
    if (!ok) g_images.drop();
}
// the light way to show them (kind 24: their outline a few times over, close behind them; 25: a glow round them, one band for each). The same cutting, but only
// its shape is used, in plain light, and the ground isn't felt for
void draw_outlines(IDirect3DDevice8* dev, Position const& c, Ring const& r, const D3DVIEWPORT8& view, float t) {
    int n = -1;
    for (int i = 0; i < kImagePeople; ++i) if (g_images.who[i].there && g_images.who[i].index == r.index) n = i;
    if (n < 0 || r.strength <= 0.004f) return;
    auto const& w = g_images.who[n];
    Ring you {}; you.seen = true; float ce = 0, cn = 0; way_to(you, 180, ce, cn);
    bool const ends = r.sweep > 0, glow = r.kind == 25; float const come = ends ? 1 : upto(r.out), gone = ends ? 1 - upto(r.out) : 0;
    int const many = static_cast<int>(r.color) > kMost ? kMost : r.color < 1 ? 1 : static_cast<int>(r.color);
    constexpr int kRows = 24, kSteps = 4; static TexVertex out[kRows * 6];
    int const li = land_of(r.index, false); auto* const land = li >= 0 && g_images.land[li].fresh && g_images.land[li].exact ? &g_images.land[li] : nullptr;
    Alpha const alpha(dev); Act act {}; DWORD const now = static_cast<DWORD>(g_now);
    float lift = 0;                                                     // (how much higher on the screen than they stand)
    auto sheet = [&](float x, float s, float z, float rhw, float sx, float sy, float wave, float rise, float k, DWORD col, int pass, float seed) {
        for (int q = 0; q < act.looks; ++q) {
            Look const& L = act.look[q]; float const unit = w.ppy * s, tall2 = r.tall * w.ppy * s; int count = 0;
            for (int row = 0; row < kRows; ++row) {
                float Y[2], O[2]; DWORD tone[2];
                for (int e = 0; e < 2; ++e) {
                    float const up = -(L.s.y0 + (L.s.y1 - L.s.y0) * (row + e) / kRows) * unit, f = up / tall2;      // (how far over the feet, on the screen)
                    Y[e] = w.fy - lift - up * sy - rise - act.hop * unit;
                    O[e] = wave * unit * (0.6f * std::sin(f * 9 - t * 3.1f + seed) + 0.4f * std::sin(f * 17 - t * 4.7f + seed * 2)) * upto(f * 1.4f + 0.1f) + (act.slide + act.lean * std::fmax(0.0f, f)) * unit;
                    float const b = k * L.share * upto(f * 3.2f + 0.10f + act.hop * 3);      // (it fades into the ground)
                    DWORD const g = static_cast<DWORD>(upto(b) * 255); tone[e] = pass == 0 ? g << 24 | g << 16 | g << 8 | g : lit(col, b, 0) & 0xFFFFFF;
                }
                float const va = L.v0 + (L.v1 - L.v0) * row / kRows, vb = L.v0 + (L.v1 - L.v0) * (row + 1) / kRows, l = L.s.x0 * unit * sx * act.flip, e2 = L.s.x1 * unit * sx * act.flip;
                TexVertex const v[4] = {{x + l + O[0], Y[0], z, rhw, tone[0], L.u0, va}, {x + e2 + O[0], Y[0], z, rhw, tone[0], L.u1, va}, {x + l + O[1], Y[1], z, rhw, tone[1], L.u0, vb}, {x + e2 + O[1], Y[1], z, rhw, tone[1], L.u1, vb}};
                for (int o : {0, 2, 1, 1, 2, 3}) out[count++] = v[o];
            }
            lay(dev, L, pass == 0 ? 0 : 2);
            dev->DrawPrimitiveUP(D3DPT_TRIANGLELIST, count / 3, out, sizeof(TexVertex));
        }
    };
    for (int i = many; i >= 0; --i) {                                   // (the farthest out first; `many`: the one that's just gone)
        float q = gone; if (i == many) { if (r.from >= 1 || ends || many >= kMost) continue; q = r.from; }
        float const on = r.strength * (1 - q) * come; if (on <= 0.004f) continue;
        act = act_of(dev, r, n, i, t, now);
        DWORD const col = r.col[r.cols > 1 ? i % r.cols : 0];
        float const z = nearer(w.rhw, -0.35f);                           // (behind them: they stand in front of it)
        if (glow) for (int j = kSteps - 1; j >= 0; --j) {
            float const far_out = (0.02f + (i + (j + 1.0f) / kSteps) * (many > 4 ? 0.34f / many : 0.07f)) * come * (1 + 0.10f * std::sin(t * 2.3f + i)) + q * 0.30f;      // (metres past their outline)
            float const sx = 1 + far_out / 0.42f, sy = 1 + far_out / std::fmax(0.5f, r.tall);
float const wave = 0.010f + 0.012f * std::fmin(3.0f, static_cast<float>(i)), up2 = q * q * 0.3f * w.ppy, seed = i * 1.7f; bool const edge = j == kSteps - 1;      // (each band covers what's under it, so it never burns out: a bright rim, and its color inside)
            sheet(w.fx, 1, z, w.rhw, sx, sy, wave, up2, on * (edge ? 0.55f : 0.42f), col, 0, seed);
            sheet(w.fx, 1, z, w.rhw, sx, sy, wave, up2, on * (edge ? 0.62f - std::fmin(0.30f, 0.09f * i) : 0.16f), col, 1, seed);
        } else {
            float away = 0, behind = 0, low = 0; beside(r, i, away, behind); if (land && i < kMost) { for (int k = 0; k < 2; ++k) land->off[i][k] += (land->to[i][k] - land->off[i][k]) * 0.14f; land->shown[i] += (land->low[i] - land->shown[i]) * 0.18f; away += land->off[i][0]; behind += land->off[i][1]; low = land->shown[i] * come; } float const sd = i & 1 ? -1.0f : 1.0f, right = away * come + sd * (0.025f * std::sin(t * 1.4f + i * 1.9f) + q * 0.35f), back = behind * come;
            float x = 0, y = 0, rhw = 0, zz = 0; if (!world_to_screen(Position {c.east - cn * right - ce * back, c.north + ce * right - cn * back, c.height + low}, view, x, y, rhw, zz) || rhw > 0.77f) continue;
            float const s2 = rhw / w.rhw, big = s2 * (i < 2 ? 1.02f : 1.0f), dim = i < 2 ? 1.0f : 0.72f, z = nearer(std::fmin(rhw, w.rhw), -0.35f); lift = w.fy - y;      // (behind them even where the V comes toward you, so it never covers them)
            sheet(x, 1, z, w.rhw, big, big, 0.008f, q * q * 0.4f * w.ppy, on * 0.55f * dim, col, 0, i * 2.1f);
            sheet(x, 1, z, w.rhw, big * 1.09f, big * 1.02f, 0.016f, q * q * 0.4f * w.ppy, on * 0.22f * dim, col, 1, i * 2.1f);
            sheet(x, 1, z, w.rhw, big, big, 0.008f, q * q * 0.4f * w.ppy, on * 0.42f * dim * (0.88f + 0.12f * std::sin(t * 5 + i * 2)), col, 1, i * 2.1f);
        }
    }
    dev->SetTexture(0, nullptr);
    dev->SetRenderState(D3DRS_SRCBLEND, D3DBLEND_ONE); dev->SetRenderState(D3DRS_DESTBLEND, D3DBLEND_INVSRCALPHA);
}
// color: how many, from: how long ago one more went (over 1: none), out: 0-1 they step out of them; sweep: how they end (out falls)
void draw_images(IDirect3DDevice8* dev, Position const& c, Ring const& r, const D3DVIEWPORT8& view, float t) {
    int n = -1;
    for (int i = 0; i < kImagePeople; ++i) if (g_images.who[i].there && g_images.who[i].index == r.index) n = i;
    if (n < 0 || r.strength <= 0.004f) return;
    auto const& w = g_images.who[n];
    static Holo h; h.dev = dev; h.c = c; h.view = &view; h.r = &r; h.north = Ring {}; h.front = Ring {}; h.front.seen = true;
    float ce = 0, cn = 0; way_to(h.front, 180, ce, cn);
    bool const ends = r.sweep > 0; float const come = ends ? 1 : upto(r.out), gone = ends ? 1 - upto(r.out) : 0;
    int const many = static_cast<int>(r.color) > kMost ? kMost : r.color < 1 ? 1 : static_cast<int>(r.color);
    constexpr int kRows = 28; static TexVertex out[kRows * 6];
    Alpha const alpha(dev); DWORD const now = static_cast<DWORD>(g_now);
    int const li = land_of(r.index, false); auto* const land = li >= 0 && g_images.land[li].fresh ? &g_images.land[li] : nullptr;
    int order[kMost + 1]; float deep2[kMost + 1]; for (int i = 0; i <= many; ++i) { float ra = 0; beside(r, i < kMost ? i : kMost - 1, ra, deep2[i]); if (land && i < kMost) deep2[i] += land->off[i][1]; int k = i; while (k > 0 && deep2[order[k - 1]] < deep2[i]) { order[k] = order[k - 1]; --k; } order[k] = i; }
    for (int o2 = 0; o2 <= many; ++o2) {                                // (the farthest from you first; `many`: the one that's just gone)
        int const i = order[o2];
        float q = gone; if (i == many) { if (r.from >= 1 || ends || many >= kMost) continue; q = r.from; }
        float away = 0, behind = 0; beside(r, i, away, behind); if (land && i < kMost) { for (int k = 0; k < 2; ++k) land->off[i][k] += (land->to[i][k] - land->off[i][k]) * 0.14f; away += land->off[i][0]; behind += land->off[i][1]; } float const sd = i & 1 ? -1.0f : 1.0f, sway = 0.07f * std::sin(t * 1.3f + i * 1.7f);
        float const right = away * (1 - (1 - come) * (1 - come)) + sway + sd * 0.5f * q, back = (behind + 0.05f * std::sin(t * 0.9f + i)) * come;
        Position const p {c.east + (-cn) * right - ce * back, c.north + ce * right - cn * back, c.height + (land && i < kMost ? land->shown[i] * come : 0)};
        float x = 0, y = 0, rhw = 0, z = 0;
        if (land && i < kMost) land->shown[i] += (land->low[i] - land->shown[i]) * 0.18f;
        if (!world_to_screen(p, view, x, y, rhw, z) || rhw > 0.77f) continue;
        // (what's below its middle reaches toward you, over ground that's nearer than that)
        float fx = 0, fy = 0, frhw = 0, fz = 0; float const step = land ? 0.6f * (land->se * ce + land->sn * cn) : 0;
        bool const front = world_to_screen(Position {p.east + 0.6f * ce, p.north + 0.6f * cn, p.height + step}, view, fx, fy, frhw, fz) && fy > y + 2;
        auto deep = [&](float Y) { float const f = front ? std::fmax(0.0f, std::fmin(1.6f, (Y - y) / (fy - y))) : 0; return nearer(rhw + (frhw - rhw) * f, 0.14f); };
        float const s = rhw / w.rhw, unit = w.ppy * s;
        float const light = r.strength * (1 - q) * std::fmin(1.0f, come * 1.5f) * (0.86f + 0.14f * std::sin(t * 7 + i * 2.3f)) * (i < 2 ? 1.0f : 0.8f) * upto((1 / rhw - 1.3f) / 0.9f);
        Act const act = act_of(dev, r, n, i, t, now);
        for (int pass = 0; pass < 3; ++pass) for (int lk = 0; lk < act.looks; ++lk) {
            Look const& L = act.look[lk]; float const vh = L.v1 - L.v0, tall2 = r.tall * unit; int count = 0;
            for (int k = 0; k < kRows; ++k) {
                float const a = static_cast<float>(k) / kRows, b = static_cast<float>(k + 1) / kRows;
                auto off = [&](float f) { return unit * ((0.006f + 0.02f * (1 - come)) * std::sin(f * 21 + t * 5 + i) + q * (0.35f * std::sin(f * 9 + i * 2 + q * 5) + 0.22f * (some(static_cast<int>(f * kRows) + i * 40, 6) - 0.5f))); };
                float const rise = q * q * unit * 0.8f, k1 = light * L.share * (q > 0 ? upto((some(k + i * 31, 9) + 0.55f - q) * 3) : 1.0f);
                DWORD tone;
                if (pass == 0) { DWORD const g = static_cast<DWORD>(upto(k1 * 0.80f) * 255); tone = g << 24 | g << 16 | g << 8 | g; }
                else if (pass == 1) tone = lit(paler(r.col[0], 0.62f), upto(k1 * 0.86f), 0) & 0xFFFFFF;
                else tone = lit(r.col[0], (0.16f + 0.05f * (k & 1) + 0.5f * bell((a - std::fmod(t * 0.45f + i * 0.3f, 1.3f)) / 0.06f) + 0.6f * q) * k1, 0) & 0xFFFFFF;
                float const ya = L.s.y0 + (L.s.y1 - L.s.y0) * a, yb = L.s.y0 + (L.s.y1 - L.s.y0) * b, X0 = x + (act.slide + L.s.x0 * act.flip) * unit, X1 = x + (act.slide + L.s.x1 * act.flip) * unit, Y0 = y + ya * unit - rise, Y1 = y + yb * unit - rise, z0 = deep(Y0), z1 = deep(Y1), up = act.hop * unit;
                float const o0 = off(a) + act.lean * unit * std::fmax(0.0f, -ya * unit / tall2), o1 = off(b) + act.lean * unit * std::fmax(0.0f, -yb * unit / tall2);
                TexVertex const v[4] = {{X0 + o0, Y0 - up, z0, rhw, tone, L.u0, L.v0 + vh * a}, {X1 + o0, Y0 - up, z0, rhw, tone, L.u1, L.v0 + vh * a}, {X0 + o1, Y1 - up, z1, rhw, tone, L.u0, L.v0 + vh * b}, {X1 + o1, Y1 - up, z1, rhw, tone, L.u1, L.v0 + vh * b}};
                TexVertex const six[6] = {v[0], v[2], v[1], v[1], v[2], v[3]};
                std::memcpy(out + count, six, sizeof(six)); count += 6;
            }
            lay(dev, L, pass);
            dev->DrawPrimitiveUP(D3DPT_TRIANGLELIST, count / 3, out, sizeof(TexVertex));
        }
    }
    dev->SetRenderState(D3DRS_SRCBLEND, D3DBLEND_ONE); dev->SetRenderState(D3DRS_DESTBLEND, D3DBLEND_INVSRCALPHA);
}

// (14) the game's avatars (mode 13), as shapes with their motions (rings/shield/avatars/<name>.msh, made by bake2.mjs: corners, triangles, poses of its idle and of one move). It comes up
// out of the ground beyond whoever it's for and faces you over them. Read once, checked, and let go with the pictures
// fire that wraps whoever she comes up for: it climbs from their feet with her, burns down once she's up, and flares once more as she goes
void draw_fire(IDirect3DDevice8* dev, Holo& h, Ring const& r, float t, DWORD warm, DWORD hot, float gone) {
    char name[220]; std::snprintf(name, sizeof(name), "%s%s.png", r.more, r.frames == 1 ? "frost" : r.frames == 2 ? "lightning" : r.frames == 3 ? "water" : r.frames == 4 ? "nebula" : "flame");
    Picture const* const pic = picture(dev, name); if (!pic->tex) return;
    float const age = r.lift, s = r.strength, H = r.tall, R = r.radius, climb = gone > 0 ? 1 : upto(age / 0.95f), front = 0.05f + 1.25f * climb * (2 - climb);
    float const burn = gone > 0 ? (0.22f + 1.5f * gone) * (1 - gone) * (1 - gone) * 1.6f : std::fmin(1.0f, age * 6) * (age < 1.5f ? 1.0f : 0.20f + 0.80f * std::exp(-(age - 1.5f) * 1.9f));
    if (burn * s < 0.01f) return;
    float ce = 0, cn = 0; way_to(h.front, 180, ce, cn);
    constexpr int kAround = 48, kUp = 14; static TexVertex v[kUp + 1][kAround + 1]; static bool ok[kUp + 1][kAround + 1];
    dev->SetTextureStageState(0, D3DTSS_ADDRESSU, D3DTADDRESS_WRAP); dev->SetTextureStageState(0, D3DTSS_ADDRESSV, D3DTADDRESS_WRAP); dev->SetRenderState(D3DRS_DESTBLEND, D3DBLEND_ONE);
    for (int layer = 0; layer < 3; ++layer) {
        float const wide = R * (layer == 0 ? 0.52f : layer == 1 ? 0.70f : 0.92f), high = H * (layer == 0 ? 1.18f : layer == 1 ? 0.95f : 0.58f), way = layer & 1 ? -1.0f : 1.0f;
        for (int k = 0; k <= kUp; ++k) for (int i = 0; i <= kAround; ++i) {
            float const f = static_cast<float>(k) / kUp, p = static_cast<float>(i) / kAround, a = p * 360, ra = a * 0.0174533f;
            float const tongue = 0.62f + 0.22f * std::sin(ra * 5 + t * 6.3f * way + layer) + 0.16f * std::sin(ra * 9 - t * 8.7f + layer * 2), lean = 0.07f * R * f * std::sin(t * 7 + f * 8 + ra * 3);
            TexVertex& q = v[k][i];
            ok[k][i] = h.at(a + 38 * f * way, wide * (1 - 0.34f * f * f) + lean, std::fmax(0.01f, high * f * (0.75f + 0.45f * tongue)), q, 0.03f);
            q.u = (p * 2 + layer * 0.37f + 0.05f * std::sin(f * 9 + t * 5)) * pic->u; q.v = (1 - f * 0.85f + t * (0.95f + 0.25f * layer)) * pic->v;
            float e = 0, n = 0; way_to(h.north, a + 38 * f * way, e, n); float const toward = e * ce + n * cn;
            float const tip = upto((tongue + 0.25f - f) * 2.2f), lead = upto((front - f) * 5), edge = bell((f - front) / 0.10f), b = burn * s * 0.52f * (tip * tip * lead * (1.10f - 0.45f * f) + 0.8f * edge * (climb < 1)) * (toward > 0 ? 0.55f : 1.0f);
            q.color = lit(Holo::mixed(hot, warm, upto(0.25f + f * 1.7f)), b * upto(f * 9 + 0.12f), 0) & 0xFFFFFF;
        }
        for (int pass = 0; pass < 2; ++pass) {                          // a soft glow, and the tongues in it
            for (int k = 0; k < kUp; ++k) for (int i = 0; i < kAround; ++i) {
                if (!ok[k][i] || !ok[k][i + 1] || !ok[k + 1][i] || !ok[k + 1][i + 1]) continue;
                TexVertex q[4] = {v[k + 1][i], v[k + 1][i + 1], v[k][i], v[k][i + 1]};
                if (pass == 0) for (auto& z : q) { z.u = h.half_u; z.v = h.half_v; DWORD const c = z.color; z.color = (c >> 18 & 0x3F) << 16 | (c >> 10 & 0x3F) << 8 | (c >> 2 & 0x3F); }
                h.quad(q[0], q[1], q[2], q[3], pass ? pic->tex : h.dot);
            }
            h.out(pass ? pic->tex : h.dot);
        }
    }
    dev->SetTextureStageState(0, D3DTSS_ADDRESSU, D3DTADDRESS_CLAMP); dev->SetTextureStageState(0, D3DTSS_ADDRESSV, D3DTADDRESS_CLAMP);
    // two streams of it that wind up round them
    if (age < 2.2f && gone <= 0) for (int w = 0; w < 2; ++w) for (int i = 0; i < 44; ++i) {
        float const q = static_cast<float>(i) / 43, head = age / 1.25f, f = head - q * 0.55f; if (f < 0 || f > 1.25f) continue;
        float const fade = (1 - q) * (1 - q) * upto((1.25f - f) * 4);
        h.spark(w * 180.0f + 620 * f, R * (0.98f - 0.30f * f) + 0.02f * std::sin(i * 2.3f + t * 9), H * 1.15f * f, (0.035f + 0.060f * (1 - q)) * (0.8f + 0.4f * some(i, 4)), 1.1f, Holo::mixed(warm, hot, (1 - q) * 0.8f), fade * 0.42f * s);
    }
    for (int i = 0; i < 40; ++i) {                                      // sparks off it
        float const life = std::fmod(t * (0.55f + 0.6f * some(i, 1)) + some(i, 2), 1.0f), a = some(i, 3) * 360 + t * 60 * (some(i, 4) - 0.5f);
        h.spark(a, R * (0.45f + 0.55f * some(i, 5) + 0.25f * life), H * (0.05f + 1.35f * life * front), 0.010f + 0.016f * some(i, 6), 1.9f, Holo::mixed(warm, hot, 1 - life), std::sin(life * 3.14159f) * 1.6f * burn * s);
    }
    h.out(h.dot); dev->SetRenderState(D3DRS_DESTBLEND, D3DBLEND_INVSRCALPHA);
}
// (LMSH3, made by bake3.mjs) a model of the game's with its skeleton: corners hung on one or two bones each, and for each of its motions where the bones are, a few times a
// second. Motions: 0 stands (over and over), 1-3 attacks, 4 casts (over and over), 5 lets go, 6 and 7 its Astral Flow, 8 how it stays after that
struct Beast {
    struct Move { int id, loop, first, count; float secs; } moves[10] {}; int count = 0;
    int corners = 0, bones = 0, poses = 0, subs = 0, total = 0, tris[8] {}, pic[8] {}; float lo = 0, hi = 1, span = 1, by_p = 0, by_t = 0, by_r = 0; bool tried = false; char name[200] {}; DWORD used = 0;
    unsigned char* file = nullptr; std::uint16_t const* index = nullptr; float const* uv = nullptr; unsigned char const* hung = nullptr; std::int16_t const* where = nullptr; signed char const* normal = nullptr; std::int16_t const* frames = nullptr;
    float now[130][12] {};                                              // each bone, as it is this moment
    void drop() { if (file) HeapFree(GetProcessHeap(), 0, file); *this = Beast {}; }
    Move const* move(int id) const { for (int i = 0; i < count; ++i) if (moves[i].id == id) return &moves[i]; return nullptr; }
    bool load(char const* path) {
        if (tried) return file != nullptr;
        tried = true;
        HANDLE const f = CreateFileA(path, GENERIC_READ, FILE_SHARE_READ, nullptr, OPEN_EXISTING, 0, nullptr);
        if (f == INVALID_HANDLE_VALUE) return false;
        DWORD const size = GetFileSize(f, nullptr); DWORD got = 0;
        unsigned char* const b = size > 64 && size < 4000000 ? static_cast<unsigned char*>(HeapAlloc(GetProcessHeap(), 0, size)) : nullptr;
        bool ok = b && ReadFile(f, b, size, &got, nullptr) && got == size && std::memcmp(b, "LMSH3\n", 6) == 0;
        CloseHandle(f);
        if (ok) {
            auto u16 = [&](DWORD o) { return static_cast<int>(b[o] | b[o + 1] << 8); };
            corners = u16(8); bones = u16(10); subs = u16(12); count = u16(14); poses = u16(16); float* const into[6] = {&lo, &hi, &span, &by_p, &by_t, &by_r}; for (int i = 0; i < 6; ++i) std::memcpy(into[i], b + 20 + i * 4, 4);
            auto fair = [](float v, float a, float z) { return v >= a && v <= z; };
            ok = corners > 2 && corners <= 7000 && bones > 0 && bones <= 130 && subs > 0 && subs <= 8 && count > 0 && count <= 10 && poses > 0 && poses <= 600 && fair(lo, -60, 60) && hi > lo && fair(hi, -60, 80) && fair(span, 0.1f, 60) && fair(by_p, 0, 1) && fair(by_t, 0, 1) && fair(by_r, 0, 1);
            DWORD o = 44; ok = ok && size > o + count * 12u + subs * 4u;
            for (int i = 0; ok && i < count; ++i, o += 12) { Move& m = moves[i]; m.id = u16(o); m.loop = u16(o + 2); m.first = u16(o + 4); m.count = u16(o + 6); std::memcpy(&m.secs, b + o + 8, 4); ok = m.count > 0 && m.first + m.count <= poses && fair(m.secs, 0.01f, 60); }
            for (int i = 0; ok && i < subs; ++i, o += 4) { tris[i] = u16(o); pic[i] = u16(o + 2); total += tris[i]; ok = pic[i] < 8 && total <= 9000; }
            ok = ok && size == o + total * 6u + corners * 32u + static_cast<DWORD>(poses) * bones * 24u && move(0);
            if (ok) {
                index = reinterpret_cast<std::uint16_t const*>(b + o); for (int i = 0; ok && i < total * 3; ++i) ok = index[i] < corners; o += total * 6u;
                uv = reinterpret_cast<float const*>(b + o); o += corners * 8u; hung = b + o; for (int i = 0; ok && i < corners * 2; ++i) ok = hung[i] < bones; o += corners * 2u;
                where = reinterpret_cast<std::int16_t const*>(b + o); o += corners * 16u; normal = reinterpret_cast<signed char const*>(b + o); o += corners * 6u; frames = reinterpret_cast<std::int16_t const*>(b + o);
            }
        }
        if (!ok) { if (b) HeapFree(GetProcessHeap(), 0, b); corners = bones = poses = subs = total = count = 0; return false; }
        file = b; return true;
    }
    // where the bones are: `at` seconds into a move, this much of it (all that's added comes to 1). A corner on them then goes from one to the other in a straight line
    void clear() { std::memset(now, 0, sizeof(float) * 12 * bones); }
    void add(Move const* m, float at, float much) {
        if (!m || much <= 0.001f) return;
        float f = 0; int a = 0, z = 0;
        if (m->loop) { f = std::fmod(at / m->secs, 1.0f) * m->count; if (f < 0) f += m->count; a = static_cast<int>(f) % m->count; z = (a + 1) % m->count; }
        else { f = upto(at / m->secs) * (m->count - 1); a = static_cast<int>(f); z = a + 1 < m->count ? a + 1 : a; }
        float const w = f - std::floor(f), wa = much * (1 - w), wz = much * w;
        std::int16_t const *A = frames + (m->first + a) * bones * 12, *Z = frames + (m->first + z) * bones * 12;
        for (int b = 0; b < bones; ++b) for (int k = 0; k < 12; ++k) now[b][k] += (A[b * 12 + k] * wa + Z[b * 12 + k] * wz) * ((k & 3) == 3 ? by_t : by_r);
    }
    void corner(int i, float g[3], float l[3]) const {
        g[0] = g[1] = g[2] = l[0] = l[1] = l[2] = 0;
        for (int h = 0; h < 2; ++h) {
            std::int16_t const* const p = where + i * 8 + h * 3; float const w = where[i * 8 + 6 + h] / 32000.0f; if (h && w == 0 && !p[0] && !p[1] && !p[2]) continue;
            float const* const m = now[hung[i * 2 + h]]; signed char const* const n = normal + i * 6 + h * 3; float const x = p[0] * by_p, y = p[1] * by_p, z = p[2] * by_p;
            for (int j = 0; j < 3; ++j) { g[j] += m[j * 4] * x + m[j * 4 + 1] * y + m[j * 4 + 2] * z + m[j * 4 + 3] * w; l[j] += m[j * 4] * n[0] + m[j * 4 + 1] * n[1] + m[j * 4 + 2] * n[2]; }
        }
        float const d = std::sqrt(l[0] * l[0] + l[1] * l[1] + l[2] * l[2]); if (d > 0.01f) for (int j = 0; j < 3; ++j) l[j] /= d;
    }
} g_beasts[6];
Beast* beast(char const* name) {                             // (six kept: the one not used for longest makes room)
    Beast* oldest = &g_beasts[0];
    for (Beast& b : g_beasts) { if (b.tried && std::strcmp(b.name, name) == 0) { b.used = g_frame; return b.file ? &b : nullptr; } if (!b.tried || b.used < oldest->used) oldest = &b; if (!oldest->tried) break; }
    oldest->drop();
    char path[220]; std::snprintf(path, sizeof(path), "%s.msh", name);
    bool const ok = oldest->load(path); std::strncpy(oldest->name, name, sizeof(oldest->name) - 1); oldest->used = g_frame;
    return ok ? oldest : nullptr;
}
// (73) one of the game's own spells, just as it goes in the game (game/<name>.lfx: its shapes, and where each of them is, thirty times a second). Made by bakefx.mjs
struct Spell {
    struct Shape { DWORD pic, count; }; struct Frame { DWORD first, count; }; struct Corner { float x, y, z, u, v; DWORD color; };
    struct One { std::uint16_t shape; unsigned char how, bright; DWORD color; float u, v, w[12], l[9]; };
    unsigned char* file = nullptr; bool tried = false; char name[200] {}; DWORD used = 0, pics = 0, shapes = 0, frames = 0, round_from = 0, round_to = 0, ones = 0, corners = 0; float fps = 30; Shape const* shape = nullptr; Frame const* frame = nullptr; Corner const* corner = nullptr; One const* one = nullptr; DWORD first[64] {}; float reach = 6;
    void drop() { if (file) HeapFree(GetProcessHeap(), 0, file); *this = Spell {}; }
    bool load(char const* path) {
        tried = true; HANDLE const f = CreateFileA(path, GENERIC_READ, FILE_SHARE_READ, nullptr, OPEN_EXISTING, 0, nullptr); if (f == INVALID_HANDLE_VALUE) return false;
        DWORD const size = GetFileSize(f, nullptr); DWORD got = 0; unsigned char* const b = size > 64 && size < 6000000 ? static_cast<unsigned char*>(HeapAlloc(GetProcessHeap(), 0, size)) : nullptr;
        bool ok = b && ReadFile(f, b, size, &got, nullptr) && got == size && std::memcmp(b, "LFX1", 4) == 0; CloseHandle(f);
        if (ok) {
            DWORD const* const d = reinterpret_cast<DWORD const*>(b + 4); pics = d[0] & 0xFFFF; reach = (d[0] >> 16) > 0 ? static_cast<float>(d[0] >> 16) / 10.0f : 6.0f; shapes = d[1] & 0xFFFF; round_from = d[1] >> 16; frames = d[2] & 0xFFFF; round_to = d[2] >> 16; if (round_to > frames || round_from >= round_to) round_from = round_to = 0; ones = d[3]; corners = d[4]; std::memcpy(&fps, d + 5, 4);
            ok = pics <= 16 && shapes > 0 && shapes <= 64 && frames > 0 && frames <= 1200 && ones > 0 && ones <= 40000 && corners > 0 && corners <= 40000 && fps >= 5 && fps <= 60 && size == 28 + shapes * 8 + frames * 8 + corners * sizeof(Corner) + ones * sizeof(One);
            if (ok) {
                shape = reinterpret_cast<Shape const*>(b + 28); frame = reinterpret_cast<Frame const*>(shape + shapes); corner = reinterpret_cast<Corner const*>(frame + frames); one = reinterpret_cast<One const*>(corner + corners); DWORD at = 0;
                for (DWORD i = 0; ok && i < shapes; ++i) { first[i] = at; ok = shape[i].count % 3 == 0 && shape[i].count <= corners - at && (shape[i].pic < pics || shape[i].pic == 99); at += shape[i].count; }
                for (DWORD i = 0; ok && i < frames; ++i) ok = frame[i].first <= ones && frame[i].count <= ones - frame[i].first;
                for (DWORD i = 0; ok && i < ones; ++i) ok = one[i].shape < shapes;
            }
        }
        if (!ok) { if (b) HeapFree(GetProcessHeap(), 0, b); return false; }
        file = b; return true;
    }
} g_spells[4];
static_assert(sizeof(Spell::Corner) == 24 && sizeof(Spell::One) == 100, "as they're written");
// how far Zantetsuken is by then: the ride in goes by quicker. The game takes a body away about 5.4 seconds after the blow (seen Dec 28), and it has to be in two well before that
float odin_at(float age) { return age <= 0 ? age : age < 1.82f ? age * 1.7f : 3.094f + (age - 1.82f) * 1.25f; }
// (how it lies there: nothing, for a spell as it is; or in front of whoever does it: which way they look, how far off they are, and where their feet are)
struct Lies { bool on = false; float ge = 1, gn = 0, away = 0, feet = 0, pull = 0, hold = 0, high = 1;  float ice = 0; };      // (hold: so much of the way is still in their hands.)       // (pull: what's at the other end comes that much nearer, before whoever it hits)
Spell* spell_of(char const* file) {
    Spell* q = nullptr; Spell* oldest = &g_spells[0];
    for (Spell& p : g_spells) { if (p.tried && std::strcmp(p.name, file) == 0) { q = &p; break; } if (!p.tried) { oldest = &p; break; } if (p.used < oldest->used) oldest = &p; }
    if (!q) { q = oldest; q->drop(); char path[230]; std::snprintf(path, sizeof(path), "%s.lfx", file); q->load(path); std::strncpy(q->name, file, sizeof(q->name) - 1); }
    q->used = g_frame; return q->file ? q : nullptr;
}
void play_spell(IDirect3DDevice8* dev, Position const& c, Spell* q, char const* file, DWORD now, float s, float size, Lies const& lies, const D3DVIEWPORT8& viewport) {
    if (now >= q->frames || s <= 0.004f) return;
    IDirect3DTexture8* tex[16] {}; float us[16], vs[16]; for (DWORD i = 0; i < q->pics; ++i) { char name[230]; std::snprintf(name, sizeof(name), "%s_%lu.png", file, i); if (std::strlen(name) >= 220) return; Picture const* const p = picture(dev, name); if (!p->tex) return; tex[i] = p->tex; us[i] = p->u; vs[i] = p->v; }
    // which way the camera looks, and two turned to face it: one all the way, one only round
    float d[3] = {cached_view_.m[0][2], cached_view_.m[1][2], cached_view_.m[2][2]}; if (cached_projection_.m[2][3] < 0) for (float& v : d) v = -v;
    if (lies.on) { float const e = d[0], n = d[2]; d[0] = lies.ge * e + lies.gn * n; d[2] = lies.gn * e - lies.ge * n; }
    auto face = [](float x, float y, float z, float m[9]) {
        float const l = std::fmax(1e-6f, std::sqrt(x * x + y * y + z * z)); x /= l; y /= l; z /= l; float rx = z, rz = -x; float const k = std::sqrt(rx * rx + rz * rz); if (std::fabs(y) > 0.999f || k < 1e-5f) { rx = 1; rz = 0; } else { rx /= k; rz /= k; }
        float const ux = y * rz, uy = z * rx - x * rz, uz = -y * rx; float const o[9] = {rx, ux, x, 0, uy, y, rz, uz, z}; std::memcpy(m, o, sizeof(o));
    };
    float all[9], round[9]; face(d[0], d[1], d[2], all); face(d[0], 0, d[2] + 1e-6f, round);
    DWORD op = 0, bop = 0, au = 0, av = 0; dev->GetTextureStageState(0, D3DTSS_COLOROP, &op); dev->GetTextureStageState(0, D3DTSS_ALPHAOP, &bop); dev->GetTextureStageState(0, D3DTSS_ADDRESSU, &au); dev->GetTextureStageState(0, D3DTSS_ADDRESSV, &av);
    DWORD src = 0, dst = 0, how = 0; dev->GetRenderState(D3DRS_SRCBLEND, &src); dev->GetRenderState(D3DRS_DESTBLEND, &dst); dev->GetRenderState(D3DRS_BLENDOP, &how);
    dev->SetTextureStageState(0, D3DTSS_COLOROP, D3DTOP_MODULATE4X); dev->SetTextureStageState(0, D3DTSS_ALPHAOP, D3DTOP_MODULATE4X); dev->SetTextureStageState(0, D3DTSS_ADDRESSU, D3DTADDRESS_WRAP); dev->SetTextureStageState(0, D3DTSS_ADDRESSV, D3DTADDRESS_WRAP);
    static TexVertex out[3 * 1400]; int n = 0; IDirect3DTexture8* on = nullptr; int blend = -1;
    auto flush = [&] {
        if (n && on) {
            dev->SetRenderState(D3DRS_BLENDOP, blend == 2 ? D3DBLENDOP_REVSUBTRACT : D3DBLENDOP_ADD); dev->SetRenderState(D3DRS_SRCBLEND, blend == 3 ? D3DBLEND_ZERO : D3DBLEND_ONE); dev->SetRenderState(D3DRS_DESTBLEND, blend == 0 || blend == 2 ? D3DBLEND_ONE : D3DBLEND_INVSRCALPHA);
            dev->SetTexture(0, on); dev->DrawPrimitiveUP(D3DPT_TRIANGLELIST, n / 3, out, sizeof(TexVertex));
        }
        n = 0;
    };
    for (DWORD i = 0; i < q->frame[now].count; ++i) {
        Spell::One const& o = q->one[q->frame[now].first + i]; Spell::Shape const& sh = q->shape[o.shape]; if (sh.pic >= q->pics) continue;
        int const b = o.how & 15, turned = o.how >> 4; if (tex[sh.pic] != on || b != blend) { flush(); on = tex[sh.pic]; blend = b; }
        // corner -> its own size and turn -> toward the camera -> where it is
        float m[12]; float const* const l = o.l; float f[9]; if (turned) { float const* const p = turned == 2 ? round : all; for (int y = 0; y < 3; ++y) for (int x = 0; x < 3; ++x) f[y * 3 + x] = p[y * 3] * l[x] + p[y * 3 + 1] * l[3 + x] + p[y * 3 + 2] * l[6 + x]; } else std::memcpy(f, l, sizeof(f));
        for (int y = 0; y < 3; ++y) { for (int x = 0; x < 3; ++x) m[y * 4 + x] = o.w[y * 4] * f[x] + o.w[y * 4 + 1] * f[3 + x] + o.w[y * 4 + 2] * f[6 + x]; m[y * 4 + 3] = o.w[y * 4 + 3]; }
        // (it was made for them so far apart; they may be further, or nearer: what's between them goes along)
        float const along = lies.on ? upto(((m[3] + q->reach) / q->reach - lies.hold) / (1 - lies.hold)) : 1, move = lies.on ? (1 - along) * (q->reach * size - lies.away) : 0, sink = lies.on ? (1 - along) * lies.feet : 0;
        bool const clear = lies.ice > 0 && b == 1; float const ca = static_cast<float>(o.color >> 24) * o.bright / 4.0f * s / 255.0f, cr = static_cast<float>(o.color >> 16 & 255) / 255.0f, cg = static_cast<float>(o.color >> 8 & 255) / 255.0f, cb = static_cast<float>(o.color & 255) / 255.0f;
        Spell::Corner const* const cs = q->corner + q->first[o.shape];
        for (DWORD k = 0; k + 2 < sh.count; k += 3) {
            if (n + 3 > static_cast<int>(sizeof(out) / sizeof(out[0]))) flush();
            bool ok = true;
            for (int j = 0; j < 3 && ok; ++j) {
                Spell::Corner const& p = cs[k + j]; TexVertex& z = out[n + j]; float const x = m[0] * p.x + m[1] * p.y + m[2] * p.z + m[3], y = m[4] * p.x + m[5] * p.y + m[6] * p.z + m[7], w = m[8] * p.x + m[9] * p.y + m[10] * p.z + m[11];
                if (lies.on) { float const f = x * size + move, g = w * size; ok = world_to_screen(Position {c.east + lies.ge * f + lies.gn * g, c.north + lies.gn * f - lies.ge * g, c.height + y * size - sink}, viewport, z.x, z.y, z.rhw, z.z); if (ok && lies.pull * along > 0.02f) z.z = nearer(z.rhw, lies.pull * along); } else
                { ok = world_to_screen(Position {c.east + x * size, c.north + w * size, c.height + y * size * lies.high}, viewport, z.x, z.y, z.rhw, z.z); if (ok && lies.pull > 0) z.z = nearer(z.rhw, lies.pull); }
                float const a = std::fmin(255.0f, static_cast<float>(p.color >> 24) * ca), k2 = std::fmin(1.0f, a * 4 / 255.0f); z.color = static_cast<DWORD>(a) << 24 | static_cast<DWORD>(static_cast<float>(p.color >> 16 & 255) * cr * k2) << 16 | static_cast<DWORD>(static_cast<float>(p.color >> 8 & 255) * cg * k2) << 8 | static_cast<DWORD>(static_cast<float>(p.color & 255) * cb * k2); if (clear) { DWORD const w = z.color; auto more = [&](int at, float by) { float const x = static_cast<float>(w >> at & 255) * by; return static_cast<DWORD>(x > 255 ? 255 : x) << at; }; z.color = static_cast<DWORD>(static_cast<float>(w >> 24) * (1 - 0.42f * lies.ice)) << 24 | more(16, 1 - 0.12f * lies.ice) | more(8, 1 + 0.12f * lies.ice) | more(0, 1 + 0.40f * lies.ice); }      // (the pictures have their own see-through in their colours already)
                z.u = (p.u + o.u) * us[sh.pic]; z.v = (p.v + o.v) * vs[sh.pic];
            }
            if (ok) n += 3;
        }
    }
    flush();
    dev->SetTextureStageState(0, D3DTSS_COLOROP, op); dev->SetTextureStageState(0, D3DTSS_ALPHAOP, bop); dev->SetTextureStageState(0, D3DTSS_ADDRESSU, au); dev->SetTextureStageState(0, D3DTSS_ADDRESSV, av);
    dev->SetRenderState(D3DRS_SRCBLEND, src); dev->SetRenderState(D3DRS_DESTBLEND, dst); dev->SetRenderState(D3DRS_BLENDOP, how);
}
// Where a monster's eyes are, out of its own model file: the game hangs its Blind on point 6 of the skeleton, between the eyes. That, and point 21 (its middle), as it stands (idl) and as it
// fights (btl); and on its head, to both sides of that point, a little patch of its skin over each eye. The file is only read: numbers, nothing else
struct Face {
    enum { kAcross = 9, kUp = 7 };
    struct Lid { bool on, hit[kUp][kAcross]; float at[kUp][kAcross][3], brow[3], out[3], color[3], size; };      // (forward, up, side)
    struct Way { bool on; float eye[3], middle[3], high, wide, sure; Lid lid[2]; } way[2];
    // its body: places all over its skin, each on the bone it goes with, and round each leg some rings, one over the other. (at: as it is on that bone. stands: as it stands, for when the bones can't be had)
    struct Spot { short bone; float at[3], out[3], stands[3], away[3]; };
    struct Band { short bone; float at[3], ax[3], az[3], stands[3], r; };      // (ax, az: ahead and to its side, as long as the ring is wide)
    struct Leg { int bands; Band band[12]; };
    enum { kSpots = 220, kLegs = 8 };
    int spots, legs, most; Spot spot[kSpots]; Leg leg[kLegs]; float tall;
    int bone; float eye[3]; Lid lid[2];      // (the same as they are on the bone they hang on: down is more there, as in the file)
};
namespace face_ {
typedef unsigned char u8; typedef unsigned short u16_; typedef unsigned int u32_;
inline u16_ U(u8 const* p) { u16_ v; std::memcpy(&v, p, 2); return v; }
inline u32_ W(u8 const* p) { u32_ v; std::memcpy(&v, p, 4); return v; }
inline float F(u8 const* p) { float v; std::memcpy(&v, p, 4); return v == v && v > -1e6f && v < 1e6f ? v : 0; }
struct Chunk { u8 const* p; u32_ n; char name[5]; };
constexpr int kBones = 256, kTris = 24000;
struct Pic { char name[17]; int w, h, kind; u8 const* p; u8 const* end; u8 const* pal; };      // (kind: 1 and 3 are the packed ones, 8 has a list of colours, 32 is plain)
struct Work { float m[kBones][12]; float (*tri)[9]; float (*uv)[6]; short* of; int tris; short (*by)[3]; Pic pic[48]; int pics; };
// one dot of a picture: how light it is and how colourful, -1 where there's nothing
inline bool dot(Pic const& t, float u, float v, float c[3]) {
    int x = static_cast<int>(std::floor(u * t.w)) % t.w, y = static_cast<int>(std::floor(v * t.h)) % t.h; if (x < 0) x += t.w; if (y < 0) y += t.h;
    if (t.kind == 8 || t.kind == 32) {
        u8 const* q = t.kind == 8 ? t.p + (t.h - 1 - y) * t.w + x : t.p + ((t.h - 1 - y) * t.w + x) * 4; if (q + (t.kind == 8 ? 1 : 4) > t.end) return false; if (t.kind == 8) q = t.pal + *q * 4;
        c[0] = q[2] / 255.0f; c[1] = q[1] / 255.0f; c[2] = q[0] / 255.0f; return q[3] > 20;
    }
    int const bs = t.kind == 1 ? 8 : 16; u8 const* q = t.p + ((y >> 2) * ((t.w + 3) >> 2) + (x >> 2)) * bs; if (q + bs > t.end) return false; if (t.kind != 1) q += 8;
    u16_ const a = U(q), b = U(q + 2); int const i = (W(q + 4) >> (((y & 3) * 4 + (x & 3)) * 2)) & 3; float const A[3] = {(a >> 11) / 31.0f, (a >> 5 & 63) / 63.0f, (a & 31) / 31.0f}, B[3] = {(b >> 11) / 31.0f, (b >> 5 & 63) / 63.0f, (b & 31) / 31.0f};
    if (t.kind == 1 && a <= b) { if (i == 3) return false; float const k = i == 0 ? 0 : i == 1 ? 1 : 0.5f; for (int j = 0; j < 3; ++j) c[j] = A[j] + (B[j] - A[j]) * k; return true; }
    float const k = i == 0 ? 0 : i == 1 ? 1 : i == 2 ? 1 / 3.0f : 2 / 3.0f; for (int j = 0; j < 3; ++j) c[j] = A[j] + (B[j] - A[j]) * k; return true;
}
inline bool picture_in(Chunk const& c, Pic& t) {
    if (c.n < 80) return false; std::memcpy(t.name, c.p + 1, 16); t.name[16] = 0; u8 const* const h = c.p + 17; t.w = static_cast<int>(W(h + 4)); t.h = static_cast<int>(W(h + 8)); if (t.w < 1 || t.h < 1 || t.w > 2048 || t.h > 2048) return false;
    t.end = c.p + c.n; char const f[4] = {static_cast<char>(h[43]), static_cast<char>(h[42]), static_cast<char>(h[41]), static_cast<char>(h[40])}; int const bpp = U(h + 14);
    if (std::memcmp(f, "DXT", 3) == 0) { t.kind = f[3] == '1' ? 1 : 3; t.p = h + 52; } else if (bpp == 8) { t.kind = 8; t.pal = h + 44; t.p = t.pal + 1024; } else if (bpp == 32) { t.kind = 32; t.p = h + 40; } else return false;
    return t.p < t.end;
}
// the bones at the start of a motion
inline void pose(Chunk const& sk, Chunk const* mo, int motions, char const* name, int bones, float (*M)[12]) {
    static float add[kBones][10]; static bool has[kBones]; std::memset(has, 0, sizeof(has));
    for (int c = 0; c < motions; ++c) {
        if (std::memcmp(mo[c].name, name, 3) != 0) continue;
        u8 const* const p = mo[c].p; u32_ const n = mo[c].n; if (n < 10) continue; u32_ const els = U(p + 2);
        for (u32_ k = 0; k < els && 10 + (k + 1) * 84 <= n; ++k) {
            u8 const* const e = p + 10 + k * 84; if (W(e + 4) & 0x80000000u) continue; u32_ const bone = W(e); if (bone >= static_cast<u32_>(bones)) continue;
            static int const from[3][3] = {{1, 5, 4}, {9, 12, 3}, {15, 18, 3}}; int o = 0; has[bone] = true;
            for (auto const& q : from) for (int i = 0; i < q[2]; ++i) { u32_ const ix = W(e + (q[0] + i) * 4); float v = F(e + (q[1] + i) * 4); if (ix && ix < 4000000u && 10 + ix * 4 + 4 <= n) v = F(p + 10 + ix * 4); add[bone][o++] = v; }
        }
    }
    for (int i = 0; i < bones; ++i) {
        u8 const* const b = sk.p + 4 + i * 30; int const par = b[0]; float q[4], t[3], s[3] = {1, 1, 1}; for (int k = 0; k < 4; ++k) q[k] = F(b + 2 + k * 4); for (int k = 0; k < 3; ++k) t[k] = F(b + 18 + k * 4);
        if (has[i]) {
            float const* const a = add[i]; float const r[4] = {a[3] * q[0] + a[0] * q[3] + a[1] * q[2] - a[2] * q[1], a[3] * q[1] - a[0] * q[2] + a[1] * q[3] + a[2] * q[0], a[3] * q[2] + a[0] * q[1] - a[1] * q[0] + a[2] * q[3], a[3] * q[3] - a[0] * q[0] - a[1] * q[1] - a[2] * q[2]};
            std::memcpy(q, r, sizeof(q)); for (int k = 0; k < 3; ++k) { t[k] += a[4 + k]; s[k] = a[7 + k]; }
        }
        float const l = std::sqrt(q[0] * q[0] + q[1] * q[1] + q[2] * q[2] + q[3] * q[3]); float const x = l > 0 ? q[0] / l : 0, y = l > 0 ? q[1] / l : 0, z = l > 0 ? q[2] / l : 0, w = l > 0 ? q[3] / l : 1;
        float const R[12] = {(1 - 2 * (y * y + z * z)) * s[0], 2 * (x * y - z * w) * s[1], 2 * (x * z + y * w) * s[2], t[0], 2 * (x * y + z * w) * s[0], (1 - 2 * (x * x + z * z)) * s[1], 2 * (y * z - x * w) * s[2], t[1], 2 * (x * z - y * w) * s[0], 2 * (y * z + x * w) * s[1], (1 - 2 * (x * x + y * y)) * s[2], t[2]};
        if (i == 0 || par >= i) std::memcpy(M[i], R, sizeof(R));
        else for (int r = 0; r < 3; ++r) for (int c = 0; c < 4; ++c) M[i][r * 4 + c] = M[par][r * 4] * R[c] + M[par][r * 4 + 1] * R[4 + c] + M[par][r * 4 + 2] * R[8 + c] + (c == 3 ? M[par][r * 4 + 3] : 0);
    }
}
inline bool point(Chunk const& sk, int bones, float (*M)[12], int which, float out[3]) {
    u32_ const e = 4 + bones * 30; if (sk.n < e + 4) return false; int const m = U(sk.p + e); u32_ const o = e + 4 + 26 * which; if (which >= m || o + 26 > sk.n) return false;
    int const b = U(sk.p + o); if (b >= bones) return false; float const t[3] = {F(sk.p + o + 14), F(sk.p + o + 18), F(sk.p + o + 22)};
    for (int r = 0; r < 3; ++r) out[r] = M[b][r * 4] * t[0] + M[b][r * 4 + 1] * t[1] + M[b][r * 4 + 2] * t[2] + M[b][r * 4 + 3];
    return true;
}
// its skin, triangle by triangle, near its head only (mid, reach)
inline void skin(Chunk const& c, Work& w, int bones, float const mid[3], float reach) {
    u8 const* const d = c.p; u32_ const n = c.n; if (n < 40) return; int const flag = U(d + 2); bool const mirror = U(d + 4) != 0, cloth = (flag & 0x7f) == 1;
    u32_ off[5], cnt[5]; for (int k = 0; k < 5; ++k) { off[k] = W(d + 6 + k * 6) * 2; cnt[k] = U(d + 10 + k * 6); if (off[k] >= n) return; }
    if (off[2] + 4 > n) return; u32_ const w1 = U(d + off[2]), w2 = U(d + off[2] + 2), all = w1 + w2; if (!all || all > 20000 || off[3] + all * 4 > n) return;
    u32_ const one = cloth ? 12 : 24, two = cloth ? 32 : 56; if (off[4] + w1 * one + w2 * two > n) return;
    static float P[20000][3]; static short B[20000]; int const nb = bones; u32_ const table = cnt[1]; if (off[1] + table * 2 > n) return;
    for (int fl = 0; fl < (mirror ? 2 : 1); ++fl) {
        for (u32_ i = 0; i < all; ++i) {
            float v[3] = {}, p[2][3] = {}, ww[2] = {1, 0};
            if (i < w1) { u8 const* const q = d + off[4] + i * one; for (int k = 0; k < 3; ++k) p[0][k] = F(q + k * 4); }
            else { u8 const* const q = d + off[4] + w1 * one + (i - w1) * two; for (int k = 0; k < 3; ++k) { p[0][k] = F(q + k * 8); p[1][k] = F(q + k * 8 + 4); } ww[0] = F(q + 24); ww[1] = F(q + 28); }
            B[i] = 0; for (int h = 0; h < 2; ++h) {
                if (h && ww[1] == 0 && p[1][0] == 0 && p[1][1] == 0 && p[1][2] == 0) continue;
                int const g = U(d + off[3] + (i * 2 + h) * 2); int b = fl ? (g >> 7) & 0x7f : g & 0x7f; if (flag & 0x80 && static_cast<u32_>(b) < table) b = U(d + off[1] + b * 2); if (b >= nb) b = 0; if (!h || ww[1] > ww[0]) B[i] = static_cast<short>(b);
                int const ax = fl ? g >> 14 : 0; if (ax) p[h][ax - 1] = -p[h][ax - 1]; float const* const m = w.m[b];
                for (int r = 0; r < 3; ++r) v[r] += m[r * 4] * p[h][0] + m[r * 4 + 1] * p[h][1] + m[r * 4 + 2] * p[h][2] + ww[h] * m[r * 4 + 3];
            }
            std::memcpy(P[i], v, sizeof(v));
        }
        short now = -1; float uv[6] = {};
        auto add = [&](u32_ a, u32_ b, u32_ e, float const* t6) {
            if (a == b || b == e || a == e || a >= all || b >= all || e >= all || w.tris >= kTris) return;
            float lo = 0; for (int k = 0; k < 3; ++k) { float const l = std::fmin(P[a][k], std::fmin(P[b][k], P[e][k])), h = std::fmax(P[a][k], std::fmax(P[b][k], P[e][k])); lo = std::fmax(lo, std::fmax(l - mid[k], mid[k] - h)); } if (lo > reach) return;
            std::memcpy(w.uv[w.tris], t6, 24); w.of[w.tris] = now; if (w.by) { w.by[w.tris][0] = B[a]; w.by[w.tris][1] = B[b]; w.by[w.tris][2] = B[e]; } float* const t = w.tri[w.tris++]; std::memcpy(t, P[a], 12); std::memcpy(t + 3, P[b], 12); std::memcpy(t + 6, P[e], 12);
        };
        u32_ q = off[0]; u32_ const end = off[0] + cnt[0] * 2 < n ? off[0] + cnt[0] * 2 : n;
        while (q + 4 <= end) {
            int const cmd = U(d + q);
            if ((cmd & 0x80f0) == 0x8010) q += 46; else if ((cmd & 0x80f0) == 0x8000) { now = -1; if (q + 18 <= n) for (int k = 0; k < w.pics; ++k) if (std::memcmp(w.pic[k].name, d + q + 2, 16) == 0) now = static_cast<short>(k); q += 18; }
            else if (cmd == 0x54 || cmd == 0x43) { int const m = U(d + q + 2); u32_ const step = cmd == 0x54 ? 30 : 10; q += 4; for (int k = 0; k < m && q + step <= n; ++k) { for (int j = 0; j < 6; ++j) uv[j] = step == 30 ? F(d + q + 6 + j * 4) : 0; add(U(d + q), U(d + q + 2), U(d + q + 4), uv); q += step; } }
            else if (cmd == 0x5453 || cmd == 0x4353) {
                int const m = U(d + q + 2); u32_ const more = cmd == 0x5453 ? 8 : 0; q += 4; if (q + 6 + (more ? 24 : 4) > n) break; u32_ a = U(d + q), b = U(d + q + 2), e = U(d + q + 4); for (int j = 0; j < 6; ++j) uv[j] = more ? F(d + q + 6 + j * 4) : 0; q += 6 + (more ? 24 : 4); add(a, b, e, uv);
                for (int k = 0; k < m - 1 && q + 2 + more <= n; ++k) { u32_ const z = U(d + q); for (int j = 0; j < 4; ++j) uv[j] = uv[j + 2]; for (int j = 0; j < 2; ++j) uv[4 + j] = more ? F(d + q + 2 + j * 4) : 0; q += 2 + more; a = b; b = e; e = z; add(a, b, e, uv); }
            } else break;
        }
    }
}
// the first of its skin a line meets (o + d * t), and which way it looks there
inline float meet(Work const& w, float const o[3], float const d[3], float normal[3], float* color = nullptr) {
    float best = 1e9f; if (color) color[0] = -1;
    for (int i = 0; i < w.tris; ++i) {
        float const* const t = w.tri[i]; float const e1[3] = {t[3] - t[0], t[4] - t[1], t[5] - t[2]}, e2[3] = {t[6] - t[0], t[7] - t[1], t[8] - t[2]};
        float const p[3] = {d[1] * e2[2] - d[2] * e2[1], d[2] * e2[0] - d[0] * e2[2], d[0] * e2[1] - d[1] * e2[0]}, det = e1[0] * p[0] + e1[1] * p[1] + e1[2] * p[2]; if (std::fabs(det) < 1e-9f) continue;
        float const s[3] = {o[0] - t[0], o[1] - t[1], o[2] - t[2]}, u = (s[0] * p[0] + s[1] * p[1] + s[2] * p[2]) / det; if (u < 0 || u > 1) continue;
        float const q[3] = {s[1] * e1[2] - s[2] * e1[1], s[2] * e1[0] - s[0] * e1[2], s[0] * e1[1] - s[1] * e1[0]}, v = (d[0] * q[0] + d[1] * q[1] + d[2] * q[2]) / det; if (v < 0 || u + v > 1) continue;
        float const at = (e2[0] * q[0] + e2[1] * q[1] + e2[2] * q[2]) / det; if (at < 0 || at >= best) continue;
        best = at; if (color) { float const* const z = w.uv[i]; float const k = 1 - u - v; if (w.of[i] < 0 || !dot(w.pic[w.of[i]], z[0] * k + z[2] * u + z[4] * v, z[1] * k + z[3] * u + z[5] * v, color)) color[0] = -1; }
        if (normal) { float n[3] = {e1[1] * e2[2] - e1[2] * e2[1], e1[2] * e2[0] - e1[0] * e2[2], e1[0] * e2[1] - e1[1] * e2[0]}; float const l = std::sqrt(n[0] * n[0] + n[1] * n[1] + n[2] * n[2]), k = (n[0] * d[0] + n[1] * d[1] + n[2] * d[2] > 0 ? -1.0f : 1.0f) / (l > 0 ? l : 1); for (int j = 0; j < 3; ++j) normal[j] = n[j] * k; }
    }
    return best;
}
// a few whose eyes can't be found that way, from looking at them: how far behind the spot between them, above it, and to the side of it, and how big its head is there
struct Told { char const* file; float back, up, side, big; };
Told const kTold[] = {{"ROM/310/113.DAT", 0.063f, -0.061f, 0.124f, 0.145f} /* raaz */, {"ROM/156/41.DAT", 0.27f, 0.06f, 0.285f, 0.36f} /* buffalo */, {"ROM/302/85.DAT", 0.097f, 0.067f, 0.087f, 0.11f} /* gnole */};
Told const* g_told = nullptr;      // (whose file is being read)
void told(char const* path) { g_told = nullptr; std::size_t const n = std::strlen(path); for (Told const& t : kTold) { std::size_t const m = std::strlen(t.file); if (n >= m && std::strcmp(path + n - m, t.file) == 0) g_told = &t; } }
inline bool eyes(Work& w, float const eye[3], float high, float& wide, float& sure, Face::Lid lid[2], bool one) {
    // half as wide as its head is there: going back from between its eyes until it's as far to the side as back
    float hw = 0; float const most = std::fmax(0.25f, high * 0.45f);
    for (float b = 0.02f; b < most; b += 0.02f) {
        float side[2]; for (int s = 0; s < 2; ++s) { float const o[3] = {eye[0] - b, eye[1], eye[2] + (s ? -2 * most : 2 * most)}, d[3] = {0, 0, s ? 1.0f : -1.0f}; float const t = meet(w, o, d, nullptr); side[s] = t < 1e8f ? 2 * most - t : 0; }
        float const m = std::fmin(side[0], side[1]); if (m > hw && m <= most) hw = m; if (hw > 0.02f && b >= hw && b >= std::fmin(0.15f, high * 0.045f)) break;
    }
    // (tusks, horns and ears stand out beside it: from the middle outward its own side comes first. Much nearer than the outermost, then that's how wide it is, and the way out is what's looked at)
    bool within = false; if (g_told) { hw = g_told->big; within = true; } else if (!one) {
        float in = 0;
        for (float b = 0.02f; b < most; b += 0.02f) {
            float side[2]; for (int s = 0; s < 2; ++s) { float const o[3] = {eye[0] - b, eye[1], eye[2]}, d[3] = {0, 0, s ? -1.0f : 1.0f}; float const t = meet(w, o, d, nullptr); side[s] = t < 1e8f ? t : 0; }
            float const m = std::fmin(side[0], side[1]); if (m > in && m <= most) in = m; if (in > 0.02f && b >= in && b >= std::fmin(0.15f, high * 0.045f)) break;
        }
        if (in > 0.03f && hw > in * 1.7f && hw > high * 0.16f) { hw = in; within = true; }
    }
    if (hw < 0.03f) return false;
    wide = hw; bool any = false;
    // looked for on its skin, out from the middle of its head: what's darker, lighter or more colourful than what's round it, about as big as an eye, the same on both sides, and not far from where one would be
    float turn = 0.62f, lean = 0, seen_ = 0; float mid[3] = {eye[0] - hw * 0.9f, eye[1], eye[2]};
    auto look = [&](float side, float yaw, float up, float* c, float* n, float* color) {
        float const d[3] = {std::cos(yaw) * std::cos(up), -std::sin(up), std::sin(yaw) * std::cos(up) * side}, o[3] = {mid[0] + d[0] * hw * 3, mid[1] + d[1] * hw * 3, mid[2] + d[2] * hw * 3}, in[3] = {-d[0], -d[1], -d[2]};
        if (within) { float const t = meet(w, mid, d, n, color); if (t > hw * 3) return false; if (c) for (int j = 0; j < 3; ++j) c[j] = mid[j] + d[j] * t; if (n && n[0] * d[0] + n[1] * d[1] + n[2] * d[2] < 0) for (int j = 0; j < 3; ++j) n[j] = -n[j]; return true; }
        float const t = meet(w, o, in, n, color); if (t > hw * 3) return false; if (c) for (int j = 0; j < 3; ++j) c[j] = o[j] + in[j] * t; return true;
    };
    // (not much to be seen: its head may be wider than that)
    if (g_told) seen_ = 1;
    float const first = hw; if (!one && !g_told) for (int go = 0; go < 3 && (go == 0 || (seen_ < 0.30f && first * (1 + 0.8f * go) < most)); ++go) {
        float const was = hw, wasmid = mid[0]; hw = first * (1 + 0.8f * go); mid[0] = eye[0] - hw * 0.9f; int const all = w.tris;
        // (only what's near its head is looked at: put to the front, the rest is still there for the next)
        { int kept = 0; for (int i = 0; i < w.tris; ++i) { float* const t = w.tri[i]; bool in = true; for (int k = 0; k < 3 && in; ++k) { float const l = std::fmin(t[k], std::fmin(t[3 + k], t[6 + k])), h = std::fmax(t[k], std::fmax(t[3 + k], t[6 + k])); in = l <= mid[k] + hw * (k == 1 ? 1.9f : 2.3f) && h >= mid[k] - hw * (k == 1 ? 1.9f : k ? 2.3f : 0.6f); }
            if (in) { if (kept != i) { for (int j = 0; j < 9; ++j) std::swap(t[j], w.tri[kept][j]); for (int j = 0; j < 6; ++j) std::swap(w.uv[i][j], w.uv[kept][j]); std::swap(w.of[i], w.of[kept]); } ++kept; } } w.tris = kept; }
        enum { kY = 25, kX = 41 }; static float map[2][kY][kX][3]; float const x0 = 0.05f, dx = 0.045f, y0 = -0.54f, dy = 0.045f;
        for (int s = 0; s < 2; ++s) for (int y = 0; y < kY; ++y) for (int x = 0; x < kX; ++x) if (!look(s ? -1.0f : 1.0f, x0 + x * dx, y0 + y * dy, nullptr, nullptr, map[s][y][x])) map[s][y][x][0] = -1;
        float best = seen_ * (go ? 1.25f : 1.0f); bool better = false;
        for (int y = 5; y < kY - 5; ++y) for (int x = 4; x < kX - 5; ++x) for (int R = 2; R <= 3; ++R) {
            float score[2] = {}; bool ok = true;
            for (int s = 0; s < 2 && ok; ++s) {
                float in[3] = {}, out[3] = {}, in2 = 0; int ni = 0, no = 0;
                for (int j = -R - 2; j <= R + 2; ++j) for (int i = -R - 2; i <= R + 2; ++i) {
                    int const xx = x + i < 0 ? 0 : x + i; float const* const q = map[s][y + j][xx]; if (q[0] < 0) continue; int const r2 = i * i + j * j; float const l = (q[0] + q[1] + q[2]) / 3;
                    if (r2 <= R * R) { for (int k = 0; k < 3; ++k) in[k] += q[k]; in2 += l * l; ++ni; } else if (r2 >= (R + 1) * (R + 1) && r2 <= (R + 2) * (R + 2)) { for (int k = 0; k < 3; ++k) out[k] += q[k]; ++no; }
                }
                if (ni < R * R * 2 || no < R * 5) { ok = false; break; }
                float far_ = 0; for (int k = 0; k < 3; ++k) { in[k] /= ni; out[k] /= no; far_ += std::fabs(in[k] - out[k]); } float const l = (in[0] + in[1] + in[2]) / 3, spread = std::sqrt(std::fmax(0.0f, in2 / ni - l * l));
                score[s] = (far_ / 3 + spread * 0.8f) / ((l + (out[0] + out[1] + out[2]) / 3) * 0.5f + 0.12f);
            }
            if (!ok) continue;
            float const yaw = x0 + x * dx, up = y0 + y * dy, a1 = (yaw - 0.74f) / (yaw < 0.74f ? 0.42f : 0.40f), b1 = (up - 0.03f) / 0.17f, v = std::fmin(score[0], score[1]) * std::exp(-0.5f * (a1 * a1 + b1 * b1)); if (v > best) { best = v; turn = yaw; lean = up; better = true; }
        }
        if (better) seen_ = best; else { hw = was; mid[0] = wasmid; }
        w.tris = all;
    }
    wide = hw; if (!one && seen_ < 0.27f) { sure = seen_; return false; }
    sure = one ? 1 : seen_;
    for (int s = 0; s < (one ? 1 : 2); ++s) {
        Face::Lid& l = lid[s]; float n[3], c[3];
        if (g_told) {                            // (its skin nearest to there, of what looks out and ahead)
            float const g = s ? -1.0f : 1.0f, p[3] = {eye[0] - g_told->back, eye[1] - g_told->up, eye[2] + g_told->side * g}; float near_ = 1e9f;
            for (int i = 0; i < w.tris; ++i) {
                float const* const t = w.tri[i]; float const e1[3] = {t[3] - t[0], t[4] - t[1], t[5] - t[2]}, e2[3] = {t[6] - t[0], t[7] - t[1], t[8] - t[2]}; float m[3] = {e1[1] * e2[2] - e1[2] * e2[1], e1[2] * e2[0] - e1[0] * e2[2], e1[0] * e2[1] - e1[1] * e2[0]}; float const len = std::sqrt(m[0] * m[0] + m[1] * m[1] + m[2] * m[2]); if (len < 1e-9f) continue;
                float const to = m[0] * 0.5f + m[2] * g, k = (to < 0 ? -1.0f : 1.0f) / len; if (std::fabs(to) < len * 0.3f) continue;
                for (int u = 0; u <= 8; ++u) for (int v = 0; u + v <= 8; ++v) { float q[3], d = 0; for (int j = 0; j < 3; ++j) { q[j] = t[j] + (e1[j] * u + e2[j] * v) / 8; d += (q[j] - p[j]) * (q[j] - p[j]); } if (d < near_) { near_ = d; for (int j = 0; j < 3; ++j) { c[j] = q[j]; n[j] = m[j] * k; } } }
            }
            if (near_ > hw * hw) continue;
        } else if (!look(s ? -1.0f : 1.0f, one ? 0 : turn, one ? 0 : lean, c, n, nullptr)) continue;
        // across it and up it, on the skin
        n[1] *= 0.5f; { float const k = std::sqrt(n[0] * n[0] + n[1] * n[1] + n[2] * n[2]); for (float& v : n) v /= k; }
        float a[3] = {-n[2], 0, n[0]}; { float const k = std::sqrt(a[0] * a[0] + a[2] * a[2]); if (k < 0.05f) continue; a[0] /= k; a[2] /= k; } float const u[3] = {a[1] * n[2] - a[2] * n[1], a[2] * n[0] - a[0] * n[2], a[0] * n[1] - a[1] * n[0]};
        l.size = hw * (one ? 0.62f : 0.45f); float const upward = u[1] > 0 ? -1.0f : 1.0f;      // (down is more, in the file)
        auto put = [&](float x, float y, float out[3], float* color) -> bool {
            float const q[3] = {c[0] + a[0] * x + u[0] * y * upward + n[0] * hw, c[1] + a[1] * x + u[1] * y * upward + n[1] * hw, c[2] + a[2] * x + u[2] * y * upward + n[2] * hw}, dn[3] = {-n[0], -n[1], -n[2]}; float f = meet(w, q, dn, nullptr, color); bool const hit = std::fabs(f - hw) < hw * 0.55f; if (!hit) f = hw;
            f -= 0.012f + hw * 0.03f; for (int j = 0; j < 3; ++j) out[j] = q[j] + dn[j] * f; out[1] = -out[1]; return hit;
        };
        for (int y = 0; y < Face::kUp; ++y) for (int x = 0; x < Face::kAcross; ++x) l.hit[y][x] = put((2.0f * x / (Face::kAcross - 1) - 1) * l.size, (2.0f * y / (Face::kUp - 1) - 1) * l.size * 0.78f, l.at[y][x], nullptr);
        // whose colour it takes: of the skin round it, the spot most like all of it together
        float at[14][3], col[14][3]; int spots = 0;
        for (int go = 0; go < 2 && spots < 2; ++go) for (int i = 0; i < 14 && spots < 14; ++i) { float const t = i * 0.4488f, x = std::cos(t) * l.size * 1.3f, y = std::sin(t) * l.size * 1.15f; float q[3]; if (!go && !one && a[0] * x < -0.75f * l.size) continue; if (!go && y < -0.4f * l.size) continue; if (!go && one && std::fabs(y) > 0.55f * l.size) continue; if (put(x, y, at[spots], q) && q[0] >= 0) { std::memcpy(col[spots], q, sizeof(q)); ++spots; } }
        if (spots < 1) continue;
        float light[14], half = 0; for (int i = 0; i < spots; ++i) light[i] = col[i][0] + col[i][1] + col[i][2];
        for (int i = 0; i < spots; ++i) { int under = 0; for (int j = 0; j < spots; ++j) under += light[j] < light[i] || (light[j] == light[i] && j < i); if (under == spots / 2) half = light[i]; }      // (of the lighter ones)
        float least = 1e9f; for (int i = 0; i < spots; ++i) { if (light[i] < half) continue; float far_ = 0; for (int j = 0; j < spots; ++j) for (int k = 0; k < 3; ++k) far_ += std::fabs(col[i][k] - col[j][k]); if (far_ < least) { least = far_; std::memcpy(l.brow, at[i], 12); std::memcpy(l.color, col[i], 12); } }
        l.out[0] = n[0]; l.out[1] = -n[1]; l.out[2] = n[2]; l.on = any = true;
    }
    return any;
}
// its body, as it stands
inline void body(Work const& w, Face& f) {
    f.spots = f.legs = f.most = 0; if (w.tris < 8) return;
    float lo[3] = {1e9f, 1e9f, 1e9f}, hi[3] = {-1e9f, -1e9f, -1e9f}; for (int i = 0; i < w.tris; ++i) for (int k = 0; k < 9; ++k) { lo[k % 3] = std::fmin(lo[k % 3], w.tri[i][k]); hi[k % 3] = std::fmax(hi[k % 3], w.tri[i][k]); }
    float const tall = hi[1] - lo[1]; if (!(tall > 0.05f) || tall > 200) return; f.tall = tall;
    static float inv[kBones][9], mid[kBones][4]; std::memset(mid, 0, sizeof(mid));
    for (int b = 0; b < kBones; ++b) {
        float const* const m = w.m[b]; float const c0 = m[5] * m[10] - m[6] * m[9], c1 = m[6] * m[8] - m[4] * m[10], c2 = m[4] * m[9] - m[5] * m[8], d = m[0] * c0 + m[1] * c1 + m[2] * c2, k = std::fabs(d) > 1e-9f ? 1 / d : 0;
        float const q[9] = {c0 * k, (m[2] * m[9] - m[1] * m[10]) * k, (m[1] * m[6] - m[2] * m[5]) * k, c1 * k, (m[0] * m[10] - m[2] * m[8]) * k, (m[2] * m[4] - m[0] * m[6]) * k, c2 * k, (m[1] * m[8] - m[0] * m[9]) * k, (m[0] * m[5] - m[1] * m[4]) * k}; std::memcpy(inv[b], q, sizeof(q));
    }
    auto down = [&](int b, float const p[3], float out[3], bool place) { float q[3]; for (int k = 0; k < 3; ++k) q[k] = p[k] - (place ? w.m[b][k * 4 + 3] : 0); for (int k = 0; k < 3; ++k) out[k] = inv[b][k * 3] * q[0] + inv[b][k * 3 + 1] * q[1] + inv[b][k * 3 + 2] * q[2]; if (b > f.most) f.most = b; };
    static float upto_[kTris]; float all = 0;
    for (int i = 0; i < w.tris; ++i) {
        float const* const t = w.tri[i]; float const a[3] = {t[3] - t[0], t[4] - t[1], t[5] - t[2]}, b[3] = {t[6] - t[0], t[7] - t[1], t[8] - t[2]}, n[3] = {a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]}, big = std::sqrt(n[0] * n[0] + n[1] * n[1] + n[2] * n[2]);
        all += big; upto_[i] = all; for (int k = 0; k < 3; ++k) { float* const q = mid[w.by[i][k]]; for (int j = 0; j < 3; ++j) q[j] += t[k * 3 + j]; q[3] += 1; }
    }
    u32_ seed = 0x9E3779B9u; auto dice = [&] { seed ^= seed << 13; seed ^= seed >> 17; seed ^= seed << 5; return (seed >> 8) / 16777216.0f; };
    for (int i = 0; i < Face::kSpots && all > 0; ++i) {
        float const at = (i + dice()) / Face::kSpots * all; int a = 0, z = w.tris - 1; while (a < z) { int const m = (a + z) / 2; if (upto_[m] < at) a = m + 1; else z = m; }
        float const* const t = w.tri[a]; float u = dice(), v = dice(); if (u + v > 1) { u = 1 - u; v = 1 - v; } Face::Spot& s = f.spot[f.spots]; int const b = w.by[a][0]; s.bone = static_cast<short>(b); float p[3], n[3]; for (int k = 0; k < 3; ++k) p[k] = t[k] + (t[3 + k] - t[k]) * u + (t[6 + k] - t[k]) * v;
        float const e1[3] = {t[3] - t[0], t[4] - t[1], t[5] - t[2]}, e2[3] = {t[6] - t[0], t[7] - t[1], t[8] - t[2]}; n[0] = e1[1] * e2[2] - e1[2] * e2[1]; n[1] = e1[2] * e2[0] - e1[0] * e2[2]; n[2] = e1[0] * e2[1] - e1[1] * e2[0]; float const l = std::sqrt(n[0] * n[0] + n[1] * n[1] + n[2] * n[2]); if (l <= 0) continue;
        float in = 0; for (int k = 0; k < 3; ++k) in += n[k] * (p[k] - mid[b][k] / mid[b][3]); for (float& q : n) q *= (in < 0 ? -1 : 1) / l;
        down(b, p, s.at, true); down(b, n, s.out, false); std::memcpy(s.stands, p, 12); std::memcpy(s.away, n, 12); s.stands[1] = -p[1]; s.away[1] = -n[1]; ++f.spots;
    }
    // its legs: cut through, level by level from the ground up. What's cut there and hangs together is one of them, until it's part of the body
    enum { kSegs = 1500, kIn = 40, kLevels = 26 }; struct Part { float c[3], r; short bone; bool used; }; static Part part[kLevels][kIn]; static int parts[kLevels]; static float seg[kSegs][6]; static short segb[kSegs], root[kSegs];
    float const floor_ = hi[1];
    for (int l = 0; l < kLevels; ++l) {
        float const y = floor_ - tall * (0.035f + 0.62f * l / kLevels); int n = 0; parts[l] = 0;
        for (int i = 0; i < w.tris && n < kSegs; ++i) {
            float const* const t = w.tri[i]; int got = 0; float q[2][3];
            for (int k = 0; k < 3 && got < 2; ++k) { float const *A = t + k * 3, *B = t + (k + 1) % 3 * 3; if ((A[1] < y) == (B[1] < y)) continue; float const u = (y - A[1]) / (B[1] - A[1]); for (int j = 0; j < 3; ++j) q[got][j] = A[j] + (B[j] - A[j]) * u; ++got; }
            if (got == 2) { std::memcpy(seg[n], q, 24); segb[n] = w.by[i][0]; root[n] = static_cast<short>(n); ++n; }
        }
        auto top = [&](int i) { while (root[i] != i) i = root[i] = root[root[i]]; return i; }; float const e = tall * 0.004f;
        for (int i = 0; i < n; ++i) for (int j = 0; j < i; ++j) { bool on = false; for (int a = 0; a < 6 && !on; a += 3) for (int b = 0; b < 6 && !on; b += 3) on = std::fabs(seg[i][a] - seg[j][b]) < e && std::fabs(seg[i][a + 2] - seg[j][b + 2]) < e; if (on) { int const x = top(i), z = top(j); if (x != z) root[x] = static_cast<short>(z); } }
        static float box[kIn][4]; static short who[kIn]; int m = 0;
        for (int i = 0; i < n; ++i) { int const r = top(i); int k = 0; while (k < m && who[k] != r) ++k; if (k == m) { if (m == kIn) continue; who[m] = static_cast<short>(r); box[m][0] = box[m][2] = 1e9f; box[m][1] = box[m][3] = -1e9f; ++m; } for (int a = 0; a < 6; a += 3) { box[k][0] = std::fmin(box[k][0], seg[i][a]); box[k][1] = std::fmax(box[k][1], seg[i][a]); box[k][2] = std::fmin(box[k][2], seg[i][a + 2]); box[k][3] = std::fmax(box[k][3], seg[i][a + 2]); } }
        // (what's over each other is one: the fur on it, the claws at it)
        for (bool more = true; more;) { more = false; for (int i = 0; i < m && !more; ++i) for (int j = 0; j < i && !more; ++j) { float const x = std::fmin(box[i][1], box[j][1]) - std::fmax(box[i][0], box[j][0]), z = std::fmin(box[i][3], box[j][3]) - std::fmax(box[i][2], box[j][2]); if (x > -tall * 0.006f && z > -tall * 0.006f) { box[j][0] = std::fmin(box[i][0], box[j][0]); box[j][1] = std::fmax(box[i][1], box[j][1]); box[j][2] = std::fmin(box[i][2], box[j][2]); box[j][3] = std::fmax(box[i][3], box[j][3]); for (int k = 0; k < 4; ++k) box[i][k] = box[m - 1][k]; --m; more = true; } } }
        for (int i = 0; i < m; ++i) {
            Part& p = part[l][parts[l]]; p.c[0] = (box[i][0] + box[i][1]) / 2; p.c[1] = y; p.c[2] = (box[i][2] + box[i][3]) / 2; p.r = std::sqrt((box[i][1] - box[i][0]) * (box[i][3] - box[i][2])) / 2; p.r = std::fmax(p.r, std::fmax(box[i][1] - box[i][0], box[i][3] - box[i][2]) * 0.36f); if (p.r < tall * 0.008f) continue; p.used = false;
            static float len[kBones]; std::memset(len, 0, sizeof(len)); int best = 0; for (int j = 0; j < n; ++j) { float const x = (seg[j][0] + seg[j][3]) / 2, z = (seg[j][2] + seg[j][5]) / 2; if (x < box[i][0] || x > box[i][1] || z < box[i][2] || z > box[i][3]) continue; int const b = segb[j]; len[b] += std::fabs(seg[j][0] - seg[j][3]) + std::fabs(seg[j][2] - seg[j][5]); if (len[b] > len[best]) best = b; } p.bone = static_cast<short>(best); ++parts[l];
        }
    }
    auto band = [&](Face::Leg& g, Part const& p) { if (g.bands >= 12) return; Face::Band& b = g.band[g.bands++]; b.bone = p.bone; b.r = p.r; float const x[3] = {p.r, 0, 0}, z[3] = {0, 0, p.r}; down(p.bone, p.c, b.at, true); down(p.bone, x, b.ax, false); down(p.bone, z, b.az, false); std::memcpy(b.stands, p.c, 12); b.stands[1] = -p.c[1]; };
    for (int from = 0; from < 7 && f.legs < Face::kLegs; ++from) for (int i = 0; i < parts[from] && f.legs < Face::kLegs; ++i) {
        Part& p = part[from][i]; if (p.used || p.r > tall * 0.17f) continue; int path[kLevels], n = 0; path[n++] = i; float r = p.r; Part const* at = &p;
        for (int l = from + 1; l < kLevels; ++l) { int best = -1; float near_ = 1e9f; for (int j = 0; j < parts[l]; ++j) { Part const& q = part[l][j]; float const d = std::sqrt((q.c[0] - at->c[0]) * (q.c[0] - at->c[0]) + (q.c[2] - at->c[2]) * (q.c[2] - at->c[2])); if (d < near_) { near_ = d; best = j; } } if (best < 0 || part[l][best].used || near_ > at->r * 1.2f + tall * 0.02f || part[l][best].r > std::fmax(r * 1.9f, tall * 0.05f) || part[l][best].r > tall * 0.2f) break; path[n++] = best; at = &part[l][best]; r = r * 0.7f + at->r * 0.3f; }
        if (n < 4) continue; Face::Leg& g = f.leg[f.legs]; g.bands = 0; for (int k = 0; k < n; ++k) part[from + k][path[k]].used = true; int const want = n < 12 ? n : 12; for (int k = 0; k < want; ++k) band(g, part[from + k * (n - 1) / (want - 1)][path[k * (n - 1) / (want - 1)]]); ++f.legs;
    }
    // (what doesn't come down as far as the others isn't one it stands on: a tail, a hand)
    { float low = 1e9f; for (int i = 0; i < f.legs; ++i) low = std::fmin(low, f.leg[i].band[0].stands[1]); int kept = 0; for (int i = 0; i < f.legs; ++i) if (f.leg[i].band[0].stands[1] < low + tall * 0.043f) { if (kept != i) f.leg[kept] = f.leg[i]; ++kept; } f.legs = kept; }
    // (none: round all of it then)
    if (!f.legs) { Face::Leg& g = f.leg[0]; g.bands = 0; for (int l = 0; l < kLevels; l += 2) { Part p {}; float b[4] = {1e9f, -1e9f, 1e9f, -1e9f}; float big = 0; for (int i = 0; i < parts[l]; ++i) { Part const& q = part[l][i]; b[0] = std::fmin(b[0], q.c[0] - q.r); b[1] = std::fmax(b[1], q.c[0] + q.r); b[2] = std::fmin(b[2], q.c[2] - q.r); b[3] = std::fmax(b[3], q.c[2] + q.r); if (q.r > big) { big = q.r; p.bone = q.bone; } } if (big <= 0) continue; p.c[0] = (b[0] + b[1]) / 2; p.c[1] = floor_ - tall * (0.035f + 0.62f * l / kLevels); p.c[2] = (b[2] + b[3]) / 2; p.r = std::sqrt((b[1] - b[0]) * (b[3] - b[2])) / 2; band(g, p); } if (g.bands >= 3) f.legs = 1; }
}
inline bool read(u8 const* b, u32_ size, Face& f, bool one) {
    std::memset(&f, 0, sizeof(f)); static Chunk mo[64], me[64], pi[48]; int pics = 0; Chunk sk {}; int motions = 0, meshes = 0;
    for (u32_ o = 0; o + 16 <= size;) {
        u32_ const w = W(b + o + 4), sz = ((w >> 7) & 0x7ffff) * 16; if (sz < 16) break; Chunk c {}; c.p = b + o + 16; c.n = (sz < size - o ? sz : size - o) - 16; std::memcpy(c.name, b + o, 4);
        u32_ const t = w & 0x7f; if (t == 0x29 && !sk.p) sk = c; else if (t == 0x2b && motions < 64 && (std::memcmp(c.name, "idl", 3) == 0 || std::memcmp(c.name, "btl", 3) == 0)) mo[motions++] = c; else if (t == 0x2a && meshes < 64) me[meshes++] = c; else if (t == 0x20 && pics < 48) pi[pics++] = c;
        o += sz;
    }
    if (!sk.p || sk.n < 40) return false; int bones = U(sk.p + 2); if (bones < 1 || bones > kBones || 4 + bones * 30u > sk.n) return false;
    static Work w; float turn[2][12] {}; bool two = false;  static float room[kTris][9], room2[kTris][6]; static short room3[kTris]; static short room4[kTris][3]; w.by = room4; w.tri = room; w.uv = room2; w.of = room3; w.pics = 0; for (int i = 0; i < pics; ++i) if (picture_in(pi[i], w.pic[w.pics])) ++w.pics; bool any = false;
    for (int k = 0; k < 2; ++k) {
        bool there = false; for (int i = 0; i < motions; ++i) there = there || std::memcmp(mo[i].name, k ? "btl" : "idl", 3) == 0; if (k && !there) { f.way[1] = f.way[0]; break; }
        Face::Way& y = f.way[k]; pose(sk, mo, motions, k ? "btl" : "idl", bones, w.m); float e[3], m[3], top[3];
        if (!point(sk, bones, w.m, 6, e)) continue; if (!point(sk, bones, w.m, 21, m)) std::memcpy(m, e, 12); y.high = point(sk, bones, w.m, 2, top) ? -top[1] : -e[1] * 1.2f; if (y.high < 0.2f) y.high = 0.2f;
        std::memcpy(turn[k], w.m[U(sk.p + 4 + bones * 30 + 4 + 26 * 6)], sizeof(turn[k])); two = k == 1; w.tris = 0; for (int i = 0; i < meshes; ++i) skin(me[i], w, bones, e, std::fmax(0.5f, y.high * 0.5f));
        if (k && g_told && f.way[0].on) { y.wide = f.way[0].wide; y.sure = 0; } else eyes(w, e, y.high, y.wide, y.sure, y.lid, one); e[1] = -e[1]; m[1] = -m[1]; std::memcpy(y.eye, e, 12); std::memcpy(y.middle, m, 12); y.on = any = true;
    }
    // standing or fighting, it's the same head: where they were seen better goes for both, turned as the head is
    if (two && f.way[0].on && f.way[1].on && !one) {
        int const best = f.way[1].sure > f.way[0].sure * 1.4f || !(f.way[0].lid[0].on || f.way[0].lid[1].on) ? 1 : 0; Face::Way const& a = f.way[best]; Face::Way& b = f.way[1 - best]; float const *A = turn[best], *B = turn[1 - best]; float const k = 1 / std::fmax(1e-6f, A[0] * A[0] + A[4] * A[4] + A[8] * A[8]);
        auto over = [&](float p[3], bool place) { float const q[3] = {p[0] - (place ? A[3] : 0), -p[1] - (place ? A[7] : 0), p[2] - (place ? A[11] : 0)}; float l[3]; for (int c = 0; c < 3; ++c) l[c] = (A[c] * q[0] + A[4 + c] * q[1] + A[8 + c] * q[2]) * k; for (int r = 0; r < 3; ++r) p[r] = B[r * 4] * l[0] + B[r * 4 + 1] * l[1] + B[r * 4 + 2] * l[2] + (place ? B[r * 4 + 3] : 0); p[1] = -p[1]; };
        b.wide = a.wide; b.sure = a.sure; for (int s = 0; s < 2; ++s) { b.lid[s] = a.lid[s]; if (a.lid[s].on) { over(b.lid[s].brow, true); over(b.lid[s].out, false); for (auto& row : b.lid[s].at) for (auto& p : row) over(p, true); } }
    }
    // and all of it as it is on that bone: wherever that goes, they go along
    {
        int const best = two && f.way[1].on && (!f.way[0].on || f.way[1].sure > f.way[0].sure * 1.4f) && !one ? 1 : 0; Face::Way const& a = f.way[best]; float const* const A = turn[best]; f.bone = -1; if (!a.on) return any;
        float const k = 1 / std::fmax(1e-6f, A[0] * A[0] + A[4] * A[4] + A[8] * A[8]); f.bone = U(sk.p + 4 + bones * 30 + 4 + 26 * 6);
        auto down = [&](float const p[3], float l[3], bool place) { float const q[3] = {p[0] - (place ? A[3] : 0), -p[1] - (place ? A[7] : 0), p[2] - (place ? A[11] : 0)}; for (int c = 0; c < 3; ++c) l[c] = (A[c] * q[0] + A[4 + c] * q[1] + A[8 + c] * q[2]) * k; };
        { bool idl = false; for (int i = 0; i < motions; ++i) idl = idl || std::memcmp(mo[i].name, "idl", 3) == 0; float const none[3] {}; for (int i = bones; i < kBones; ++i) for (int c = 0; c < 12; ++c) w.m[i][c] = c % 5 == 0; pose(sk, mo, motions, idl ? "idl" : "btl", bones, w.m); w.tris = 0; for (int i = 0; i < meshes; ++i) skin(me[i], w, bones, none, 1e9f); body(w, f); }
        down(a.eye, f.eye, true); for (int s = 0; s < 2; ++s) { f.lid[s] = a.lid[s]; if (!a.lid[s].on) continue; down(a.lid[s].brow, f.lid[s].brow, true); down(a.lid[s].out, f.lid[s].out, false); for (int y = 0; y < Face::kUp; ++y) for (int x = 0; x < Face::kAcross; ++x) down(a.lid[s].at[y][x], f.lid[s].at[y][x], true); }
    }
    return any;
}
}

// the models looked into so far. That's done to the side, one at a time: it takes a moment
struct FaceFile { char path[260]; volatile LONG state; bool one; DWORD used; Face face; } g_faces[24] {};      // (state: 1 to do, 2 on it, 3 known, 4 nothing to be known)
HANDLE g_face_job = nullptr;
DWORD WINAPI face_job(void* p) {
    FaceFile& f = *static_cast<FaceFile*>(p); LONG end = 4; HANDLE const h = CreateFileA(f.path, GENERIC_READ, FILE_SHARE_READ, nullptr, OPEN_EXISTING, 0, nullptr);
    if (h != INVALID_HANDLE_VALUE) {
        DWORD const size = GetFileSize(h, nullptr); DWORD got = 0; unsigned char* const b = size > 64 && size < 24000000 ? static_cast<unsigned char*>(HeapAlloc(GetProcessHeap(), 0, size)) : nullptr;
        face_::told(f.path);
        if (b && ReadFile(h, b, size, &got, nullptr) && got == size && face_::read(b, size, f.face, f.one)) end = 3;
        if (b) HeapFree(GetProcessHeap(), 0, b); CloseHandle(h);
    }
    InterlockedExchange(&f.state, end); return 0;
}
void faces_step() {
    if (g_face_job) { if (WaitForSingleObject(g_face_job, 0) != WAIT_OBJECT_0) return; CloseHandle(g_face_job); g_face_job = nullptr; }
    for (FaceFile& f : g_faces) if (f.state == 1) { f.state = 2; DWORD id = 0; g_face_job = CreateThread(nullptr, 0, face_job, &f, 0, &id); if (g_face_job) SetThreadPriority(g_face_job, THREAD_PRIORITY_BELOW_NORMAL); else f.state = 4; break; }
}
void faces_stop() { if (g_face_job) { WaitForSingleObject(g_face_job, 5000); CloseHandle(g_face_job); g_face_job = nullptr; } }
FaceFile* face_file(char const* path, bool one) {
    FaceFile* oldest = nullptr; DWORD const now = GetTickCount();
    for (FaceFile& f : g_faces) { if (f.state && std::strcmp(f.path, path) == 0) { f.used = now; return &f; } if (f.state != 2 && (!oldest || !f.state || (oldest->state && now - f.used > now - oldest->used))) oldest = &f; }
    if (!oldest || std::strlen(path) >= sizeof(oldest->path)) return nullptr;
    std::strcpy(oldest->path, path); oldest->one = one; oldest->used = now; oldest->state = 1; return oldest;
}
// whose head it is, this moment: which model, standing or fighting, how big, which way it looks, and how far asleep
struct Head { DWORD index, when; char path[260]; int way; float scale, from, nap; } g_heads[24] {};
Face const* head_of(DWORD index, Head const** who) {
    DWORD const now = GetTickCount();
    for (Head const& h : g_heads) if (h.when && h.index == index && now - h.when < 300) for (FaceFile const& f : g_faces) if (f.state == 3 && std::strcmp(f.path, h.path) == 0) { if (!f.face.way[h.way].on) return nullptr; *who = &h; return &f.face; }
    return nullptr;
}
// where one of its bones is this very moment, in the world: the game works them all out before it draws somebody, and hangs its own spells on them. Read only, and only when all of it is
// as it should be: display -> its model (0x674) -> the first of its parts (0x44) -> its skeleton (8) -> a 4 by 4 for each bone (0xC). (FFXiMain, Dec 2026.) How it went: g_bone_why
int g_bone_why = 0;
bool live_bone(DWORD index, int bone, Position const& c, float reach, float out[16]) {
    auto word = [](std::uintptr_t at) { std::uintptr_t v = 0; if (span_readable(at, 4)) std::memcpy(&v, reinterpret_cast<void const*>(at), 4); return v; };
    static std::uintptr_t game = 0, size = 0; if (!game) module_range("FFXiMain.dll", game, size);
    std::uintptr_t const base = entity_array(); g_bone_why = 1; if (!base || !index || index >= kMaxIndex || bone < 0 || bone >= 256 || !game) return false;
    std::uintptr_t const entity = word(base + index * 4u), display = entity ? word(entity + kEntityDisplayPtr) : 0; g_bone_why = 2; if (!display) return false;
    std::uintptr_t const part = word(display + 0x674 + 0x44); g_bone_why = 3; if (!part || (part & 3)) return false;
    std::uintptr_t const kind = word(part + 8), all = word(part + 0x14), raw = word(part + 0x10); g_bone_why = 4;
    if (kind < game || kind >= game + size || !all || (all & 15) || all < raw || all - raw > 15) return false;
    g_bone_why = 5; if (!span_readable(all, (bone + 1) * 64u)) return false;
    float root[16]; std::memcpy(root, reinterpret_cast<void const*>(all), 64); std::memcpy(out, reinterpret_cast<void const*>(all + bone * 64u), 64); g_bone_why = 6;
    for (int i = 0; i < 16; ++i) if (!std::isfinite(out[i]) || std::fabs(out[i]) > 20000) return false;
    if (std::fabs(out[3]) > 0.01f || std::fabs(out[7]) > 0.01f || std::fabs(out[11]) > 0.01f || std::fabs(out[15] - 1) > 0.01f) return false;
    g_bone_why = 7; for (int r = 0; r < 3; ++r) { float const l = out[r * 4] * out[r * 4] + out[r * 4 + 1] * out[r * 4 + 1] + out[r * 4 + 2] * out[r * 4 + 2]; if (l < 0.0004f || l > 900) return false; }
    g_bone_why = 8; if (std::fabs(out[12] - c.east) > reach || std::fabs(out[13] - c.height) > reach * 1.6f || std::fabs(out[14] - c.north) > reach) return false;
    g_bone_why = 0; return true;
}
float nap_tall(float w) { float const k = w * w * (3 - 2 * w); return 1 - k * (0.085f + 0.014f * std::sin(GetTickCount() % 3600000u / 1000.0f * 1.75f)); }
// what's on its head, wherever that is: by its bone; or, that not to be had, as it stands
struct Seat {
    Head const* h; Face const* f; Position c; float m[16]; bool live;
    Seat(Head const& head, Face const& face, Position const& at) : h(&head), f(&face), c(at) { live = face.bone >= 0 && live_bone(head.index, face.bone, at, std::fmax(4.0f, face.way[head.way].high * head.scale * 2.2f + 2), m); }
    Position put(float const on_bone[3], float const stands[3], bool sunk, bool place = true) const {
        if (live) { float o[3]; for (int k = 0; k < 3; ++k) o[k] = on_bone[0] * m[k] + on_bone[1] * m[4 + k] + on_bone[2] * m[8 + k] + (place ? m[12 + k] : 0); return Position {o[0], o[2], sunk ? c.height + (o[1] - c.height) * nap_tall(h->nap) : o[1]}; }
        float const a = h->from * 0.01745329252f, ge = std::sin(a), gn = std::cos(a), f_ = stands[0] * h->scale, g = stands[2] * h->scale;
        Position const z = place ? c : Position {0, 0, 0}; return Position {z.east + ge * f_ - gn * g, z.north + gn * f_ + ge * g, z.height - stands[1] * h->scale * (sunk ? nap_tall(h->nap) : 1)};
    }
};
// all of its body that way: every bone, as it is this moment
struct Limbs {
    bool ok = false, live = false; Head const* h = nullptr; Face const* f = nullptr; Position c; float (*m)[16] = nullptr;
    Limbs(DWORD index, Position const& at) : c(at) {
        f = head_of(index, &h); if (!f || (!f->spots && !f->legs)) return; ok = true; static float room[256][16]; m = room; float const reach = std::fmax(5.0f, std::fmax(f->way[h->way].high, f->tall) * h->scale * 2.6f + 3);
        if (f->most < 0 || f->most >= 256 || !live_bone(index, f->most, at, reach, room[0])) return;
        std::uintptr_t const entity = *reinterpret_cast<std::uintptr_t const*>(entity_array() + index * 4u), display = *reinterpret_cast<std::uintptr_t const*>(entity + kEntityDisplayPtr), part = *reinterpret_cast<std::uintptr_t const*>(display + 0x674 + 0x44), all = *reinterpret_cast<std::uintptr_t const*>(part + 0x14);
        std::memcpy(room, reinterpret_cast<void const*>(all), (f->most + 1) * 64u); live = true;
        for (int i = 0; i <= f->most; ++i) for (int k = 0; k < 16; ++k) if (!std::isfinite(room[i][k]) || std::fabs(room[i][k]) > 20000) { live = false; return; }
    }
    Position put(int bone, float const on[3], float const stands[3], bool place = true) const {
        if (live) { float const* const q = m[bone]; float o[3]; for (int k = 0; k < 3; ++k) o[k] = on[0] * q[k] + on[1] * q[4 + k] + on[2] * q[8 + k] + (place ? q[12 + k] : 0); return Position {o[0], o[2], place && h->nap > 0 ? c.height + (o[1] - c.height) * nap_tall(h->nap) : o[1]}; }
        float const a = h->from * 0.01745329252f, ge = std::sin(a), gn = std::cos(a), f_ = stands[0] * h->scale, g = stands[2] * h->scale; Position const z = place ? c : Position {0, 0, 0};
        return Position {z.east + ge * f_ - gn * g, z.north + gn * f_ + ge * g, z.height - stands[1] * h->scale * (place && h->nap > 0 ? nap_tall(h->nap) : 1)};
    }
    // a place on its skin (0-1: which), that far off it: as degrees, how far out, and how high up
    bool on(float which, float off, float& a, float& rad, float& up, float* away = nullptr) const {
        if (!ok || !f->spots) return false; Face::Spot const& q = f->spot[static_cast<int>(which * f->spots) % f->spots]; Position p = put(q.bone, q.at, q.stands), n = put(q.bone, q.out, q.away, false); float const l = std::sqrt(n.east * n.east + n.north * n.north + n.height * n.height); if (l > 0) { p.east += n.east / l * off; p.north += n.north / l * off; p.height += n.height / l * off; }
        float const e = p.east - c.east, o = p.north - c.north; a = std::atan2(e, o) * 57.29578f; rad = std::sqrt(e * e + o * o); up = c.height - kGroundClearance - p.height; if (away) { away[0] = l > 0 ? n.east / l : 0; away[1] = l > 0 ? n.north / l : 0; away[2] = l > 0 ? n.height / l : 0; } return true;
    }
};
// vines out of the ground, round each of their legs and up it. They're on the bones of that leg: it moves, and they go along
void draw_vines(IDirect3DDevice8* dev, Position const& c, Ring const& r, const D3DVIEWPORT8& viewport) {
    char name[220]; std::snprintf(name, sizeof(name), "%sdot.png", r.more); Picture const* const dot = picture(dev, name); if (!dot->tex) return;
    static Holo h; h.dev = dev; h.c = c; h.view = &viewport; h.r = &r; h.north = Ring {}; h.front = Ring {}; h.front.seen = true; h.dot = dot->tex; h.half_u = dot->u * 0.5f; h.half_v = dot->v * 0.5f; h.dot_u = dot->u; h.dot_v = dot->v; h_n = 0;
    bool const ends = r.sweep > 0; float const quick = std::fmax(0.2f, r.spin / 0.4f), t = r.lift, R = r.radius, H = r.tall, x = ends ? upto(r.out) : upto((t * quick - 0.25f) / 1.25f), come = ends ? x : 1 - (1 - x) * (1 - x), s = r.strength * (ends ? upto(r.out * 2.2f) : 1); if (come <= 0.01f || s <= 0.004f) return;
    Limbs const body(r.index, c); bool const known = body.ok && body.f->legs > 0; int const legs = known ? body.f->legs : 2; float const across = std::fabs(cached_projection_.m[0][0]) * viewport.Width * 0.5f, thick = std::fmax(0.022f, std::fmin(0.13f, H * 0.017f)), fa = r.from * 0.01745329252f;
    DWORD const own = r.tinted && r.cols > 0 ? r.col[0] : 0; DWORD const bright = own ? own : 0xFF58D8A4u, glow = own ? own : 0xFF24C890u, dark = own ? Holo::mixed(own, 0xFF000000u, 0.74f) : 0xFF0A3426u, leaf = own ? Holo::mixed(own, 0xFF000000u, 0.30f) : 0xFF2F9A6Cu;
    // (where the ring is that's this far up the leg, and that far round it)
    auto round = [&](int l, float up, float a, float out, Position& p) {
        float const cs = std::cos(a) * out, sn = std::sin(a) * out;
        if (known) {
            Face::Leg const& g = body.f->leg[l]; float const q = upto(up) * (g.bands - 1.001f); int const i = static_cast<int>(q); float const k = q - i; Position z[2]; float const wide = 1 + thick * 0.7f / std::fmax(0.01f, g.band[i].r * body.h->scale);
            for (int j = 0; j < 2; ++j) { Face::Band const& b = g.band[i + j]; float o[3], w[3]; for (int n = 0; n < 3; ++n) o[n] = b.at[n] + (b.ax[n] * cs + b.az[n] * sn) * wide; w[0] = b.stands[0] + b.r * cs * wide; w[1] = b.stands[1]; w[2] = b.stands[2] + b.r * sn * wide; z[j] = body.put(b.bone, o, w); }
            p = Position {z[0].east + (z[1].east - z[0].east) * k, z[0].north + (z[1].north - z[0].north) * k, z[0].height + (z[1].height - z[0].height) * k};
        } else { float const side = (l ? 1.0f : -1.0f) * std::fmin(0.20f, R * 0.22f), rr = std::fmin(0.12f, R * 0.14f) * (1 + 0.35f * up); p = Position {c.east - std::cos(fa) * side + cs * rr, c.north + std::sin(fa) * side + sn * rr, c.height - 0.04f - up * H * 0.44f}; }
    };
    for (int l = 0; l < legs; ++l) {
        float turns = 2.2f, wide = 0.1f; if (known) { Face::Leg const& g = body.f->leg[l]; wide = g.band[g.bands / 2].r * body.h->scale; float const high = (g.band[g.bands - 1].stands[1] - g.band[0].stands[1]) * body.h->scale; turns = std::fmax(1.1f, std::fmin(3.0f, high / (wide * 1.9f))); }
        Position foot, a_, b_; round(l, 0, 0, 1, a_); round(l, 0, 3.14159f, 1, b_); foot = Position {(a_.east + b_.east) / 2, (a_.north + b_.north) / 2, (a_.height + b_.height) / 2};
        float const lean = std::atan2(foot.north - c.north, foot.east - c.east); int const strands = wide > H * 0.14f ? 3 : 2;
        for (int v = 0; v < strands; ++v) {
            int const id = l * 7 + v; float const dir = v & 1 ? -1.0f : 1.0f, a0 = lean + v * 6.2832f / strands + 0.5f * some(id, 41), gap = std::fmax(0.35f, std::fmin(R * 0.7f, wide * 2.2f + 0.25f)), sa = lean + (some(id, 42) - 0.5f) * 2.3f + (v == 2 ? 3.1f : 0);
            Position const start {foot.east + std::cos(sa) * gap, foot.north + std::sin(sa) * gap, c.height - 0.01f}; Position on; round(l, 0, a0, 1, on);
            constexpr int kOut = 9, kUp = 34, kAll = kOut + kUp; static Position p[kAll + 1]; static float fat[kAll + 1]; int n = 0; float const lift_ = std::fmax(0.0f, c.height - on.height), reach = (kOut + kUp * upto(some(id, 43) * 0.25f + 0.78f)) * come;
            for (int i = 0; i <= kAll && i <= reach + 1; ++i, ++n) {
                float const at = std::fmin(static_cast<float>(i), reach);
                if (at < kOut) { float const k = at / kOut, w = std::sin(k * 9.0f + id) * 0.10f * gap * (1 - k); p[n] = Position {start.east + (on.east - start.east) * k - std::sin(sa) * w, start.north + (on.north - start.north) * k + std::cos(sa) * w, start.height + (on.height - start.height) * (lift_ > 0.25f ? std::sqrt(k) : k * k) - std::sin(k * 3.14159f) * 0.05f * H * (0.3f + some(id, 44))}; }
                else { float const k = (at - kOut) / kUp, squeeze = 1 + 0.035f * std::sin(t * 2.6f - k * 5 + id); round(l, k, a0 + dir * 6.2832f * turns * k, squeeze, p[n]); }
                fat[n] = thick * (0.55f + 0.45f * std::fmin(1.0f, at * 0.35f)) * upto((reach - at) / 5 + 0.10f) * (1 - 0.35f * at / kAll) * std::fmin(1.6f, 0.75f + wide * 1.1f);
            }
            for (int pass = 0; pass < 2; ++pass) {                      // its light first, and then itself
                TexVertex was[3] {}; bool had = false;
                for (int i = 0; i < n; ++i) {
                    TexVertex q, a, b; int const i0 = i ? i - 1 : 0, i1 = i + 1 < n ? i + 1 : i; if (!world_to_screen(p[i], viewport, q.x, q.y, q.rhw, q.z) || !world_to_screen(p[i0], viewport, a.x, a.y, a.rhw, a.z) || !world_to_screen(p[i1], viewport, b.x, b.y, b.rhw, b.z)) { had = false; continue; }
                    q.z = nearer(q.rhw, 0.05f); float dx = b.x - a.x, dy = b.y - a.y; float const m = std::sqrt(dx * dx + dy * dy); if (m < 0.01f) { dx = 1; dy = 0; } else { dx /= m; dy /= m; }
                    float const w = std::fmax(pass ? 0.7f : 2.0f, fat[i] * (pass ? 1.0f : 3.4f) * q.rhw * across), run = std::pow(0.5f + 0.5f * std::sin(i * 0.42f - t * 4.2f * quick + id), 6.0f); TexVertex now[3] = {q, q, q}; now[0].x -= dy * w; now[0].y += dx * w; now[2].x += dy * w; now[2].y -= dx * w;
                    if (pass) { now[1].x -= dy * w * 0.25f; now[1].y += dx * w * 0.25f; for (auto& z : now) { z.u = h.half_u; z.v = h.half_v; } now[0].color = now[2].color = lit(dark, s, s); now[1].color = lit(bright, (0.62f + 0.75f * run) * s, s); }
                    else { float const k = (0.11f + 0.42f * run) * s; for (int j = 0; j < 3; ++j) { now[j].u = h.half_u; now[j].v = (0.02f + 0.48f * j) * h.dot_v; now[j].color = lit(glow, k, 0); } }
                    if (had) for (int j = 0; j < 2; ++j) h.quad(was[j], now[j], was[j + 1], now[j + 1], h.dot);
                    if (pass && i > 3 && i + 2 < n && (i + id) % 5 == 0) {      // a thorn, or a leaf
                        float const side = i % 2 ? 1.0f : -1.0f, big = w * (3.0f + 1.8f * some(id * 50 + i, 45)), ex = -dy * side * 0.85f + dx * 0.55f, ey = dx * side * 0.85f + dy * 0.55f; TexVertex z[4] = {q, q, q, q}; z[1].x += ex * big * 0.5f - ey * big * 0.26f; z[1].y += ey * big * 0.5f + ex * big * 0.26f; z[2].x += ex * big * 0.5f + ey * big * 0.26f; z[2].y += ey * big * 0.5f - ex * big * 0.26f; z[3].x += ex * big; z[3].y += ey * big;
                        for (int j = 0; j < 4; ++j) { z[j].u = h.half_u; z[j].v = h.half_v; z[j].color = lit(j == 1 ? bright : j == 2 ? dark : leaf, 0.9f * s, s); } h.quad(z[0], z[1], z[2], z[3], h.dot);
                    }
                    std::memcpy(was, now, sizeof(was)); had = true;
                }
                h.out(h.dot);
            }
        }
    }
}
void draw_sparks(IDirect3DDevice8* dev, Position const& c, Ring const& r, const D3DVIEWPORT8& viewport, float t);
// what pulls at them: it's a little behind as they move, so it drags at them
Position dragged(DWORD index, Position const& c, float most) {
    static struct { DWORD index, when; Position p; } all[32] {}; DWORD const now = GetTickCount(); int at = 0; for (int i = 0; i < 32; ++i) { if (all[i].when && all[i].index == index) { at = i; break; } if (now - all[i].when > now - all[at].when) at = i; }
    auto& q = all[at]; float const dt = (now - q.when) / 1000.0f; if (!q.when || q.index != index || dt > 0.5f) { q.index = index; q.p = c; } else { float const k = 1 - std::exp(-dt / 0.30f); q.p.east += (c.east - q.p.east) * k; q.p.north += (c.north - q.p.north) * k; }
    q.when = now ? now : 1; float const e = q.p.east - c.east, n = q.p.north - c.north, d = std::sqrt(e * e + n * n); if (d > most) { q.p.east = c.east + e * most / d; q.p.north = c.north + n * most / d; } q.p.height = c.height; return q.p;
}
// where it is in one that has a middle of its own: that goes on till it's over, and then its end
DWORD round_at(Spell const& q, Ring const& r) {
    float const quick = std::fmax(0.1f, r.spin / 0.4f), at = r.lift * quick * q.fps, a = static_cast<float>(q.round_from), b = static_cast<float>(q.round_to), n = static_cast<float>(q.frames);
    if (r.sweep > 0) return static_cast<DWORD>(std::fmin(n - 1, b + (1 - upto(r.out)) * (n - b)));
    return static_cast<DWORD>(at < b ? at : a + std::fmod(at - a, b - a));
}
// (75) the hold the game puts on somebody in its stories: golden rings, one after the other, up round them; and they burst (ROM2/23/109: its own name for it is 'sibari', to bind)
void draw_hold(IDirect3DDevice8* dev, Position const& c, Ring const& r, const D3DVIEWPORT8& viewport, float t) {
    if (r.strength <= 0.004f) return;
    // (76: Zeid's, from the Throne Room, ROM/16/93. 77: 'sibire', to go numb, ROM/98/21. 78: a needle's, ROM/155/109.) How wide each was made, how high it goes, and how far up it sits
    static struct { char const* name; float wide, high, sits; } const all[] = {{"hold", 2.4f, 2.75f, 0}, {"circle", 1.55f, 1.9f, 0}, {"numb", 1.0f, 0, 0.42f}, {"needle", 1.38f, 0, 0.42f}, {"pull", 3.4f, 0, 0}, {"needle", 1.75f, 0, 0.46f}};      // (79: Subduction's, ROM/312/121. 80: a needle's bands, and sparks all over)
    int const which = r.kind - 75; if (which < 0 || which > 5) return; auto const& a = all[which];
    if (which == 5) draw_sparks(dev, c, r, viewport, t);
    char file[220]; std::snprintf(file, sizeof(file), "%sgame/%s", r.more, a.name); Spell* const q = spell_of(file); if (!q || !q->round_to) return;
    float const size = std::fmax(0.12f, r.radius * 1.06f / a.wide); Lies lies; Position p = c;
    if (a.high > 0) lies.high = std::fmax(0.45f, std::fmin(2.4f, r.tall * 0.98f / (a.high * size))); else { lies.high = std::fmax(0.6f, std::fmin(1.3f, r.tall * 0.55f / size)); p.height -= r.tall * a.sits - (which == 2 ? 0.55f * size * lies.high : 0); }
    if (which == 4) { p = dragged(r.index, c, r.radius * 0.8f); lies.high = std::fmax(0.5f, std::fmin(1.5f, r.tall * 0.36f / size)); }
    play_spell(dev, p, q, file, round_at(*q, r), r.strength, size, lies, viewport);
    if (which == 1) draw_vines(dev, c, r, viewport);
}
// (74) Blind: the dark orbs the spell leaves at their eyes, for as long as it lasts. The eyes are where the game itself hangs the spell; not known, about where they should be
void draw_blind(IDirect3DDevice8* dev, Position const& c, Ring const& r, const D3DVIEWPORT8& viewport) {
    if (r.strength <= 0.004f) return;
    char file[220]; std::snprintf(file, sizeof(file), "%sgame/blinded", r.more); Spell* const q = spell_of(file); if (!q || !q->round_to) return;
    Head const* h = nullptr; Face const* const f = head_of(r.index, &h); Face::Way const* const w = f ? &f->way[h->way] : nullptr; Position p; float size;
    if (w) { p = Seat(*h, *f, c).put(f->eye, w->eye, true); size = std::fmax(0.85f, std::fmin(3.2f, (w->wide > 0 ? w->wide : 0.16f) * h->scale / 0.17f)); }
    else { float const a = r.from * 0.01745329252f; p = Position {c.east + std::sin(a) * r.radius * 0.40f, c.north + std::cos(a) * r.radius * 0.40f, c.height - r.tall * 0.90f}; size = std::fmax(0.85f, std::fmin(3.0f, r.tall * 0.5f)); }
    Lies lies; lies.pull = 0.22f * size; play_spell(dev, p, q, file, round_at(*q, r), r.strength, size, lies, viewport);
}
// where the Z's of somebody asleep come from: its head. How big that is, and which way is to the right on the screen
float zs_from(Ring const& r, Position const& c, Position& at, float& right) {
    right = std::atan2(cached_view_.m[0][0], cached_view_.m[2][0]) * 57.29578f; Head const* h = nullptr; Face const* const f = head_of(r.index, &h);
    if (f) { at = Seat(*h, *f, c).put(f->eye, f->way[h->way].eye, true); return std::fmax(0.30f, std::fmin(1.6f, std::fmax(f->way[h->way].wide, 0.10f * f->way[h->way].high) * h->scale * 1.7f)); }
    float const a = r.from * 0.01745329252f; at = Position {c.east + std::sin(a) * r.radius * 0.45f, c.north + std::cos(a) * r.radius * 0.45f, c.height - r.tall * 0.72f}; return std::fmax(0.30f, std::fmin(1.6f, r.tall * 0.22f));
}
// their eyes shut: over each a patch of the skin beside it, taken from the game's own picture as it is there (so it's as light as they are), and the line of the closed lid
IDirect3DTexture8* g_lid_keep = nullptr; D3DFORMAT g_lid_as = D3DFMT_UNKNOWN; DWORD g_lid_at = 0;
void lid_drop() { if (g_lid_keep) g_lid_keep->Release(); g_lid_keep = nullptr; g_lid_as = D3DFMT_UNKNOWN; g_lid_at = 0; }
void draw_lids(IDirect3DDevice8* dev, const D3DVIEWPORT8& view) {
    DWORD const now = GetTickCount(); constexpr int kKeep = 32, kX = Face::kAcross, kY = Face::kUp; IDirect3DSurface8* target = nullptr; D3DSURFACE_DESC desc {}; bool asked = false, able = false;
    for (Head const& h : g_heads) {
        if (!h.when || now - h.when > 300 || h.nap < 0.05f) continue;
        Head const* me = nullptr; Face const* const f = head_of(h.index, &me); if (!f || me != &h) continue; Face::Way const* const w = &f->way[h.way];
        Position c {}; if (!live_position(h.index, c, nullptr, true) && !live_position(h.index, c, nullptr)) continue;
        // (the body goes down on the screen, toward its feet: what's on it goes along)
        float px = 0, fy = 0, frhw = 0, fz = 0; if (!world_to_screen(c, view, px, fy, frhw, fz)) continue;
        float const down = nap_tall(h.nap), nk = h.nap * h.nap * (3 - 2 * h.nap), across = 1 + nk * 0.012f;
        auto on_it = [&](Position const& p, float& x, float& y, float& rhw, float& z) { if (!world_to_screen(p, view, x, y, rhw, z)) return false; x = px + (x - px) * across; y = fy + (y - fy) * down; return true; };
        Seat const seat(h, *f, c);
        float const shut = upto((h.nap - 0.05f) / 0.5f);
        // (the one that's turned to us more comes first: the other may have to do with its skin)
        auto toward = [&](int k) { if (!w->lid[k].on) return -9.0f; Position z = seat.put(f->lid[k].out, w->lid[k].out, false, false); { float const n = std::sqrt(z.east * z.east + z.north * z.north + z.height * z.height); if (n > 0) { z.east /= n; z.north /= n; z.height /= n; } } float const e = z.east * cached_view_.m[0][2] + z.north * cached_view_.m[2][2] + z.height * cached_view_.m[1][2]; return cached_projection_.m[2][3] < 0 ? e : -e; };
        float const t0 = toward(0), t1 = toward(1); bool have = false; int e = 1;
        for (int side = 0; side < 2; ++side) {
            int const which = (t1 > t0) != (side == 1); Face::Lid const& l = w->lid[which]; Face::Lid const& on = f->lid[which]; float const turned = (t1 > t0) != (side == 1) ? t1 : t0; if (!l.on || turned < -0.25f) continue;
            TexVertex v[kY][kX]; bool ok = true; float x0 = 1e9f, x1 = -1e9f, y0 = 1e9f, y1 = -1e9f;
            for (int y = 0; y < kY && ok; ++y) for (int x = 0; x < kX && ok; ++x) {
                ok = on_it(seat.put(on.at[y][x], l.at[y][x], false), v[y][x].x, v[y][x].y, v[y][x].rhw, v[y][x].z); if (ok) v[y][x].z = nearer(v[y][x].rhw, 0.03f + 0.40f * l.size * h.scale); x0 = std::fmin(x0, v[y][x].x); x1 = std::fmax(x1, v[y][x].x); y0 = std::fmin(y0, v[y][x].y); y1 = std::fmax(y1, v[y][x].y);
            }
            if (!ok || x1 - x0 < 1 || y1 < view.Y || x1 < view.X || y0 > static_cast<float>(view.Y + view.Height) || x0 > static_cast<float>(view.X + view.Width)) continue;
            if (!asked) {
                asked = true; able = SUCCEEDED(dev->GetRenderTarget(&target)) && target && SUCCEEDED(target->GetDesc(&desc)) && desc.MultiSampleType == D3DMULTISAMPLE_NONE;
                if (able && g_lid_as != desc.Format) { lid_drop(); g_lid_as = desc.Format; }
                if (able && !g_lid_keep && FAILED(dev->CreateTexture(kKeep, kKeep, 1, D3DUSAGE_RENDERTARGET, desc.Format, D3DPOOL_DEFAULT, &g_lid_keep))) { g_lid_keep = nullptr; able = false; }
                if (able) g_lid_at = now ? now : 1;
            }
            // the skin beside it, off the screen
            bool took = false; float bx = 0, by = 0, br = 0, bz = 0;
            if (able && !have && turned > 0.1f && on_it(seat.put(on.brow, l.brow, false), bx, by, br, bz)) {
                int const e_ = e; e = static_cast<int>(std::fmax(2.0f, std::fmin(static_cast<float>(kKeep), (x1 - x0) * 0.22f))); LONG const px = static_cast<LONG>(bx) - e / 2, py = static_cast<LONG>(by) - e / 2;
                if (px >= 0 && py >= 0 && px + e <= static_cast<LONG>(desc.Width) && py + e <= static_cast<LONG>(desc.Height)) {
                    RECT const from = {px, py, px + e, py + e}; POINT const zero = {0, 0}; IDirect3DSurface8* top = nullptr;
                    if (SUCCEEDED(g_lid_keep->GetSurfaceLevel(0, &top))) { took = SUCCEEDED(dev->CopyRects(target, &from, 1, top, &zero)); top->Release(); }
                }
                if (!took) e = e_;
            }
            took = took || have; have = took;
            DWORD const cover = took ? 0x00FFFFFFu : static_cast<DWORD>(l.color[0] * 140) << 16 | static_cast<DWORD>(l.color[1] * 140) << 8 | static_cast<DWORD>(l.color[2] * 140);
            auto shade = [](DWORD col, float a) { a = upto(a); return static_cast<DWORD>(a * 255 + 0.5f) << 24 | static_cast<DWORD>((col >> 16 & 255) * a) << 16 | static_cast<DWORD>((col >> 8 & 255) * a) << 8 | static_cast<DWORD>((col & 255) * a); };
            float const edge = 1 - 2 * shut, uv = (e - 1.0f) / kKeep, half = 0.5f / kKeep;
            for (int y = 0; y < kY; ++y) for (int x = 0; x < kX; ++x) {
                float const X = 2.0f * x / (kX - 1) - 1, Y = 2.0f * y / (kY - 1) - 1; v[y][x].u = half + uv * x / (kX - 1); v[y][x].v = half + uv * (1 - static_cast<float>(y) / (kY - 1));
                v[y][x].color = shade(cover, l.hit[y][x] ? upto((1 - (X * X + Y * Y * 0.92f)) * 2.6f) * upto((Y - edge) * 3 + 1) : 0);
            }
            static TexVertex out[(kX - 1) * (kY - 1) * 6 + 400]; int n = 0;
            for (int y = 0; y + 1 < kY; ++y) for (int x = 0; x + 1 < kX; ++x) for (int k : {0, 1, 2, 2, 1, 3}) out[n++] = v[y + (k >> 1)][x + (k & 1)];
            dev->SetTextureStageState(0, D3DTSS_COLOROP, took ? D3DTOP_MODULATE : D3DTOP_SELECTARG2); dev->SetTextureStageState(0, D3DTSS_ALPHAOP, D3DTOP_SELECTARG2); dev->SetTexture(0, took ? g_lid_keep : nullptr);
            dev->DrawPrimitiveUP(D3DPT_TRIANGLELIST, n / 3, out, sizeof(TexVertex)); n = 0;
            // the line where it closes, and a faint fold over it
            auto at = [&](float X, float Y) {
                float const fx = std::fmax(0.0f, std::fmin(kX - 1.001f, (X + 1) * 0.5f * (kX - 1))), fy = std::fmax(0.0f, std::fmin(kY - 1.001f, (Y + 1) * 0.5f * (kY - 1))); int const i = static_cast<int>(fx), j = static_cast<int>(fy); float const a = fx - i, b = fy - j;
                TexVertex q = v[j][i]; auto mix = [&](float TexVertex::*m) { return (v[j][i].*m * (1 - a) + v[j][i + 1].*m * a) * (1 - b) + (v[j + 1][i].*m * (1 - a) + v[j + 1][i + 1].*m * a) * b; }; q.x = mix(&TexVertex::x); q.y = mix(&TexVertex::y); q.z = mix(&TexVertex::z); q.rhw = mix(&TexVertex::rhw); return q;
            };
            for (int line = 0; line < 2; ++line) {
                float const deep = line ? 0.055f : 0.12f, dark = line ? 0.30f * shut : 0.94f * upto(shut * 2), low = line ? 0.42f : -0.42f + (1 - shut) * 1.1f, bow = line ? -0.40f : 0.46f, wide = line ? 0.66f : 0.80f; TexVertex was[3] {};
                for (int i = 0; i <= 14; ++i) {
                    float const X = (i / 7.0f - 1) * wide, t = X / wide, Y = low + bow * t * t * (line ? 1 : shut), thin = deep * std::sqrt(std::fmax(0.0f, 1.02f - t * t)); TexVertex q[3];
                    for (int k = 0; k < 3; ++k) { q[k] = at(X, Y + (k - 1) * thin); q[k].color = shade(0x140E0Eu, k == 1 ? dark : 0); }
                    if (i) for (int k = 0; k < 2; ++k) for (TexVertex const& z : {was[k], was[k + 1], q[k], q[k], was[k + 1], q[k + 1]}) out[n++] = z;
                    std::memcpy(was, q, sizeof(q));
                }
            }
            dev->SetTexture(0, nullptr); dev->SetTextureStageState(0, D3DTSS_COLOROP, D3DTOP_SELECTARG2); dev->DrawPrimitiveUP(D3DPT_TRIANGLELIST, n / 3, out, sizeof(TexVertex));
            dev->SetTextureStageState(0, D3DTSS_COLOROP, D3DTOP_MODULATE); dev->SetTextureStageState(0, D3DTSS_ALPHAOP, D3DTOP_MODULATE);
        }
    }
    if (target) target->Release();
    if (g_lid_at && now - g_lid_at > 2500) lid_drop();
}
void draw_spell(IDirect3DDevice8* dev, Position const& c, Ring const& r, const D3DVIEWPORT8& viewport) {
    if (r.strength <= 0.004f) return;
    Spell* const q = spell_of(r.file); if (!q) return;
    // how far it is. Kept up for long (color 2): its middle goes on and on
    float const quick = std::fmax(0.1f, r.spin / 0.4f), last = q->frames / q->fps; float at = r.lift * quick; if (r.color >= 2) { float const a = last * 0.27f, b = last * 0.70f; if (at > b) at = a + std::fmod(at - a, b - a); }
    DWORD const now = static_cast<DWORD>(at * q->fps); if (now >= q->frames) return;
    float seam = 1; if (r.color >= 2) { float const a = last * 0.27f, b = last * 0.70f; if (r.lift * quick > a) { float const e = std::fmin(at - a, b - at); seam = 0.35f + 0.65f * upto(e / 0.25f); } }
    float const s = r.strength * seam * (r.sweep > 0 ? upto(r.out) : 1);
    play_spell(dev, c, q, r.file, now, s, r.radius, Lies {}, viewport);
}
// where a guard stands: on the far side as you see it when it comes, and there it stays
struct Post { DWORD index; float e, n; DWORD used; } g_posts[8];
// how much higher (or lower) the ground is where one of them comes up than where whoever it's for stands. Felt for as the ground beside somebody is: dots, up and down, held against how far
// off the game's own picture is there. A few columns side by side: what stands in the way only ever makes the ground look higher, so the lowest answer is the one
struct Floor { DWORD index, used, when; float e, n, up, shown; bool known; } g_floor[8] {};
IDirect3DSurface8* g_floor_read = nullptr; IDirect3DTexture8* g_floor_keep = nullptr; D3DFORMAT g_floor_as = D3DFMT_UNKNOWN; DWORD g_floor_at = 0;
void floor_drop() { if (g_floor_read) g_floor_read->Release(); if (g_floor_keep) g_floor_keep->Release(); g_floor_read = nullptr; g_floor_keep = nullptr; g_floor_as = D3DFMT_UNKNOWN; for (Floor& f : g_floor) f = Floor {}; }
float floor_up(DWORD index) { for (Floor const& f : g_floor) if (f.used && f.index == index) return f.shown; return 0; }
void feel_floor(IDirect3DDevice8* dev, IDirect3DSurface8* target, D3DSURFACE_DESC const& desc, Floor& f, Position const& c, float e, float n, float broad, const D3DVIEWPORT8& view, DWORD now) {
    int const bytes = desc.Format == D3DFMT_X8R8G8B8 || desc.Format == D3DFMT_A8R8G8B8 ? 4 : desc.Format == D3DFMT_R5G6B5 || desc.Format == D3DFMT_X1R5G5B5 || desc.Format == D3DFMT_A1R5G5B5 ? 2 : 0;
    f.when = now; f.e = e; f.n = n;
    if (map_here() && std::hypot(e, n) < 30) {                          // (the zone's own floor there, if it's near as high as they stand)
        static land_::Round there; float y0 = 0, y1 = 0; land_::Round* const R = round_at(c, now); float const most = std::fmin(5.0f, 0.95f * std::hypot(e, n) + 0.5f);
        if (R && land_::floor_at(*R, c.east, c.north, c.height, 0.7f, 0.7f, y0) && land_::gather(g_map, c.east + e, c.north + n, c.height, there) && land_::floor_at(there, c.east + e, c.north + n, y0, most, most, y1)) { f.up = y0 - y1; if (!f.known) f.shown = f.up; f.known = true; return; }
    }
    if (!bytes) return;
    constexpr int kSpots = 5, kDots = 72, kWide = 64, kTall = 1024;
    if (g_floor_as != desc.Format) { if (g_floor_read) g_floor_read->Release(); if (g_floor_keep) g_floor_keep->Release(); g_floor_read = nullptr; g_floor_keep = nullptr; g_floor_as = desc.Format; }
    if (!g_floor_read && FAILED(dev->CreateImageSurface(kSpots * kWide, kTall, desc.Format, &g_floor_read))) { g_floor_read = nullptr; return; }
    if (!g_floor_keep && FAILED(dev->CreateTexture(kWide, kTall, 1, D3DUSAGE_RENDERTARGET, desc.Format, D3DPOOL_DEFAULT, &g_floor_keep))) { g_floor_keep = nullptr; return; }
    IDirect3DSurface8* keep = nullptr; if (FAILED(g_floor_keep->GetSurfaceLevel(0, &keep))) return;
    Ring you {}; you.seen = true; float ce = 0, cn = 0; way_to(you, 180, ce, cn); float const away = std::hypot(e, n), all_reach = std::fmax(1.0f, std::fmin(5.0f, 0.95f * away + 0.5f));
    float const left = static_cast<float>(view.X), top = static_cast<float>(view.Y), right = std::fmin(left + view.Width, static_cast<float>(desc.Width)), bottom = std::fmin(top + view.Height, static_cast<float>(desc.Height));
    static short at[kSpots][kDots][2]; bool asked[kSpots] {}, any = false; float reach[kSpots]; float const across[kSpots] = {0, 0.9f * broad, -0.9f * broad, 1.6f * broad, -1.6f * broad};
    for (int i = 0; i < kSpots; ++i) {
        float x[kDots], y[kDots], z[kDots], x0 = 0, y0 = 0, x1 = 0, y1 = 0; bool in[kDots]; bool fits = false; reach[i] = all_reach;
        for (int go = 0; go < 4 && !fits; ++go, reach[i] *= fits ? 1.0f : 0.6f) {
            x0 = y0 = 1e9f; x1 = y1 = -1e9f;
            for (int k = 0; k < kDots; ++k) {
                float w = 0; at[i][k][0] = -1;
                in[k] = world_to_screen(Position {c.east + e - cn * across[i], c.north + n + ce * across[i], c.height + reach[i] * (2.0f * k / (kDots - 1) - 1)}, view, x[k], y[k], w, z[k]);
                if (in[k]) { x[k] = std::floor(x[k]); y[k] = std::floor(y[k]); in[k] = x[k] >= left && y[k] >= top && x[k] < right && y[k] < bottom; }
                if (in[k]) { x0 = std::fmin(x0, x[k]); y0 = std::fmin(y0, y[k]); x1 = std::fmax(x1, x[k] + 1); y1 = std::fmax(y1, y[k] + 1); }
            }
            fits = x1 > x0 && x1 - x0 <= kWide && y1 - y0 <= kTall; if (x1 <= x0) break;
        }
        if (!fits) continue;
        RECT const from = {static_cast<LONG>(x0), static_cast<LONG>(y0), static_cast<LONG>(x1), static_cast<LONG>(y1)}, back = {0, 0, from.right - from.left, from.bottom - from.top};
        POINT const zero = {0, 0}, home = {from.left, from.top}, put = {i * kWide, 0};
        if (FAILED(dev->CopyRects(target, &from, 1, keep, &zero))) continue;
        dev->SetRenderState(D3DRS_ZFUNC, D3DCMP_ALWAYS); image_quad(dev, x0, y0, x1, y1, 0, 0xFF000000, 0, 0);
        static TexVertex dot[kDots * 6]; int count = 0;
        for (int k = 0; k < kDots; ++k) if (in[k]) {
            TexVertex const q[4] = {{x[k] - 0.5f, y[k] - 0.5f, z[k], 1, 0xFFFFFFFF, 0, 0}, {x[k] + 0.5f, y[k] - 0.5f, z[k], 1, 0xFFFFFFFF, 0, 0}, {x[k] - 0.5f, y[k] + 0.5f, z[k], 1, 0xFFFFFFFF, 0, 0}, {x[k] + 0.5f, y[k] + 0.5f, z[k], 1, 0xFFFFFFFF, 0, 0}};
            for (int o : {0, 1, 2, 2, 1, 3}) dot[count++] = q[o];
            at[i][k][0] = static_cast<short>(x[k] - x0 + i * kWide); at[i][k][1] = static_cast<short>(y[k] - y0);
        }
        dev->SetRenderState(D3DRS_ZFUNC, D3DCMP_LESSEQUAL); if (count) dev->DrawPrimitiveUP(D3DPT_TRIANGLELIST, count / 3, dot, sizeof(TexVertex));
        asked[i] = SUCCEEDED(dev->CopyRects(target, &from, 1, g_floor_read, &put)); any = any || asked[i];
        if (FAILED(dev->CopyRects(keep, &back, 1, target, &home))) {
            dev->SetRenderState(D3DRS_ZFUNC, D3DCMP_ALWAYS); dev->SetTextureStageState(0, D3DTSS_COLOROP, D3DTOP_MODULATE); dev->SetTexture(0, g_floor_keep);
            image_quad(dev, x0, y0, x1, y1, 0, 0xFFFFFFFF, back.right / static_cast<float>(kWide), back.bottom / static_cast<float>(kTall)); dev->SetTexture(0, nullptr); dev->SetTextureStageState(0, D3DTSS_COLOROP, D3DTOP_SELECTARG2);
        }
    }
    keep->Release(); D3DLOCKED_RECT lock {};
    if (!any || FAILED(g_floor_read->LockRect(&lock, nullptr, D3DLOCK_READONLY))) return;
    float low[kSpots] {}; bool ok[kSpots] {};
    for (int i = 0; i < kSpots; ++i) if (asked[i]) {
        int last = -1, first = -1;                                      // (the lowest dot in sight; the lowest one asked about)
        for (int k = kDots - 1; k >= 0 && last < 0; --k) if (at[i][k][0] >= 0) {
            if (first < 0) first = k;
            unsigned char const* const px = static_cast<unsigned char const*>(lock.pBits) + at[i][k][1] * lock.Pitch + at[i][k][0] * bytes;
            if (px[0] > 127 || (bytes == 2 && px[1] > 0)) last = k;
        }
        ok[i] = last >= 0 && last < first && last > 1; low[i] = reach[i] * (2.0f * (last + 0.5f) / (kDots - 1) - 1);
    }
    g_floor_read->UnlockRect();
    float best = -99; if (ok[0]) best = low[0];
    for (int i = 1; i < kSpots; i += 2) if (ok[i] && ok[i + 1]) best = std::fmax(best, (low[i] + low[i + 1]) * 0.5f);
    if (best < -90) for (int i = 1; i < kSpots; ++i) if (ok[i]) best = std::fmax(best, low[i]);
    if (best > -90 && std::fabs(best) < 1.0f * away + 0.4f) { f.up = -best; if (!f.known) f.shown = f.up; f.known = true; }
#ifdef BENCH_CLOCK
    if (std::getenv("FEEL")) { std::fprintf(stderr, "floor away %.2f reach %.2f", away, all_reach); for (int i = 0; i < kSpots; ++i) std::fprintf(stderr, " %d:%.3f", ok[i], low[i]); std::fprintf(stderr, " -> up %.3f\n", f.up); }
#endif
}
// all who are to come up now, before anything of ours is drawn. Each once as it comes, and again when its place has moved
void feel_floors(IDirect3DDevice8* dev, int count, const D3DVIEWPORT8& view, DWORD now) {
    IDirect3DSurface8* target = nullptr; D3DSURFACE_DESC desc {}; bool set_ = false, able = true;
    static struct { D3DRENDERSTATETYPE what; DWORD want; } const rs[] = {{D3DRS_ZENABLE, D3DZB_TRUE}, {D3DRS_ZWRITEENABLE, FALSE}, {D3DRS_ZFUNC, D3DCMP_LESSEQUAL}, {D3DRS_ALPHABLENDENABLE, FALSE}, {D3DRS_ALPHATESTENABLE, FALSE}, {D3DRS_COLORWRITEENABLE, 15}, {D3DRS_FOGENABLE, FALSE}, {D3DRS_CULLMODE, D3DCULL_NONE}, {D3DRS_STENCILENABLE, FALSE}, {D3DRS_LIGHTING, FALSE}};
    static struct { D3DTEXTURESTAGESTATETYPE what; DWORD want; } const ts[] = {{D3DTSS_COLOROP, D3DTOP_SELECTARG2}, {D3DTSS_COLORARG1, D3DTA_TEXTURE}, {D3DTSS_COLORARG2, D3DTA_DIFFUSE}, {D3DTSS_ALPHAOP, D3DTOP_SELECTARG2}, {D3DTSS_ALPHAARG2, D3DTA_DIFFUSE}, {D3DTSS_TEXCOORDINDEX, 0}, {D3DTSS_TEXTURETRANSFORMFLAGS, D3DTTFF_DISABLE}, {D3DTSS_MINFILTER, D3DTEXF_POINT}, {D3DTSS_MAGFILTER, D3DTEXF_POINT}, {D3DTSS_MIPFILTER, D3DTEXF_NONE}};
    constexpr int kR = sizeof(rs) / sizeof(rs[0]), kT = sizeof(ts) / sizeof(ts[0]); DWORD rw[kR] {}, tw[kT] {}, next = 0, shader = 0, pixel = 0; IDirect3DBaseTexture8* tex = nullptr;
    for (int i = 0; i < count && i < kMaxRings && able; ++i) {
        Ring const& r = g_rings[i]; bool const beast_ = r.active && r.mode == 13 && r.kind != 68, toss = r.active && r.mode == 17 && r.kind == 69; Position c {};
        if ((!beast_ && !toss) || !where_is(r, c)) continue;
        float const far_ = r.extra > 0.05f && r.extra < 9.9f ? r.extra : 1.0f; float pe = 0, pn = 0; DWORD const id = r.index | (toss ? 0x20000u : 0x10000u);
        if (toss) { float const big = std::fmax(1.0f, std::fmin(2.6f, r.radius / 0.8f)), away = (r.radius + 1.1f + 0.45f * big) * far_, ra = r.from * 0.0174533f; pe = std::sin(ra) * away; pn = std::cos(ra) * away; }
        else {
            Ring you {}; you.seen = true; float fe = 0, fn = 0; way_to(you, 180, fe, fn); float const away = r.radius * 1.25f * far_;
            if (std::fabs(r.from) > 1) { for (Post const& p : g_posts) if (p.index == id && p.used && g_frame - p.used < 20) { fe = p.e; fn = p.n; } float const a = r.from * 0.0174533f, ca = std::cos(a), sa = std::sin(a); pe = (-fe * ca - fn * sa) * away; pn = (-fn * ca + fe * sa) * away; }
            else { pe = -fe * away; pn = -fn * away; }
        }
        Floor* f = nullptr; Floor* oldest = &g_floor[0]; for (Floor& q : g_floor) { if (q.used && q.index == id) f = &q; if (q.used < oldest->used) oldest = &q; }
        if (!f || g_frame - f->used > 60) { if (!f) f = oldest; *f = Floor {}; f->index = id; }
        f->used = g_frame ? g_frame : 1; f->shown += (f->up - f->shown) * 0.2f;
        if (f->known && std::hypot(pe - f->e, pn - f->n) < 0.4f && now - f->when < 900) continue;
        if (f->when && now - f->when < (f->known ? 200u : 120u)) continue;
        if (!set_) {
            if (dev->TestCooperativeLevel() != D3D_OK || FAILED(dev->GetRenderTarget(&target)) || !target || FAILED(target->GetDesc(&desc)) || desc.MultiSampleType != D3DMULTISAMPLE_NONE) { able = false; continue; }
            set_ = true; for (int k = 0; k < kR; ++k) { dev->GetRenderState(rs[k].what, &rw[k]); dev->SetRenderState(rs[k].what, rs[k].want); }
            for (int k = 0; k < kT; ++k) { dev->GetTextureStageState(0, ts[k].what, &tw[k]); dev->SetTextureStageState(0, ts[k].what, ts[k].want); }
            dev->GetTextureStageState(1, D3DTSS_COLOROP, &next); dev->SetTextureStageState(1, D3DTSS_COLOROP, D3DTOP_DISABLE); dev->GetTexture(0, &tex); dev->SetTexture(0, nullptr);
            dev->GetVertexShader(&shader); dev->GetPixelShader(&pixel); dev->SetPixelShader(0); dev->SetVertexShader(D3DFVF_XYZRHW | D3DFVF_DIFFUSE | D3DFVF_TEX1);
        }
        feel_floor(dev, target, desc, *f, c, pe, pn, std::fmax(0.8f, r.radius), view, now); g_floor_at = now ? now : 1;
    }
    if (set_) {
        dev->SetVertexShader(shader); dev->SetPixelShader(pixel); dev->SetTexture(0, tex); if (tex) tex->Release(); dev->SetTextureStageState(1, D3DTSS_COLOROP, next);
        for (int k = 0; k < kT; ++k) dev->SetTextureStageState(0, ts[k].what, tw[k]);
        for (int k = 0; k < kR; ++k) dev->SetRenderState(rs[k].what, rw[k]);
    }
    if (target) target->Release();
    if (g_floor_at && now - g_floor_at > 2500) { floor_drop(); g_floor_at = 0; }      // (nothing kept that a change of screen would trip over)
}
bool has_scene(char const* file) { char const* const a = std::strrchr(file, '/'); return a && (!std::strcmp(a, "/odin") || !std::strcmp(a, "/bahamut") || !std::strcmp(a, "/shivadd")); }
// a tall block of clear ice round something: jagged on top, wider at its foot, smaller ones leaning out round it, and light that wanders through it (the pictures are the ones of
// the game's own Diamond Dust). grow: how far it's out of the ground. broken: seconds since it flew apart, below 0: it stands. Every flat of it is a piece then
void draw_berg(IDirect3DDevice8* dev, Position const& c, char const* pics, float R, float H, float age, float grow, float broken, float s, int seed, float t, const D3DVIEWPORT8& viewport, DWORD tint = 0) {
    auto own = [&](DWORD col) { if (!tint) return col; DWORD o = 0xFF000000u; for (int at = 0; at < 24; at += 8) { float const a = static_cast<float>(col >> at & 255) / 255, b = static_cast<float>(tint >> at & 255); o |= static_cast<DWORD>(std::fmin(255.0f, b * 0.85f + 255 * 0.15f * a)) << at; } return o; };
    if (s <= 0.004f || broken > 1.5f || grow <= 0) return;
    char name[230]; auto get = [&](char const* n) { std::snprintf(name, sizeof(name), "%s%s", pics, n); return picture(dev, name); };
    Picture const* const ice = get("game/s_shivadd_5.png"); Picture const* const vein = get("game/s_shivadd_1.png"); Picture const* const star = get("game/freeze2_1.png"); Picture const* const dot = get("dot.png");
    if (!ice->tex || !vein->tex || !star->tex || !dot->tex) return;
    struct Flat { float p[3][3], uv[3][2], shine; }; static Flat f[1150]; int n = 0; constexpr int kPieces = 1150;
    auto rnd = [&](int i, int k) { return some(i + seed * 131, k); };
    auto put = [&](float const* a, float const* b, float const* d, float ua, float ub, float ud, float shine) { if (n >= kPieces) return; Flat& q = f[n++]; std::memcpy(q.p[0], a, 12); std::memcpy(q.p[1], b, 12); std::memcpy(q.p[2], d, 12); q.uv[0][0] = ua; q.uv[1][0] = ub; q.uv[2][0] = ud; q.uv[0][1] = a[1]; q.uv[1][1] = b[1]; q.uv[2][1] = d[1]; q.shine = shine; };
    float const out = 0.55f + 0.45f * grow;
    static float line_[64][2][3]; int lines = 0; auto edge = [&](float const* a, float const* b) { if (lines < 64) { std::memcpy(line_[lines][0], a, 12); std::memcpy(line_[lines++][1], b, 12); } };
    // one pillar: four-sided with its corners off, nearly straight, and cut slantwise on top
    auto pillar = [&](int id, float x0, float z0, float w, float d, float h, float turn, float lean, float leans, float ledge, bool rims) {
        constexpr int kS = 8, kR = 5; static float const hs[kR] = {0, 0.09f, 0.38f, 0.62f, 0.76f}, ws[kR] = {1.16f, 1.04f, 1.0f, 0.96f, 0.88f}; float g[kR][kS + 1][3]; float const ct = std::cos(turn), st = std::sin(turn), lx = std::cos(leans) * lean, lz = std::sin(leans) * lean, cut = rnd(id, 11) * 6.283f;
        for (int k = 0; k < kR; ++k) for (int i = 0; i <= kS; ++i) {
            int const n8 = i % kS; float const a = (n8 / 2 * 90 + 45 + ((n8 & 1) ? 10.0f : -10.0f)) * 0.0174533f, ca = std::cos(a), sa = std::sin(a), sq = 1 / std::fmax(std::fabs(ca), std::fabs(sa)), rough = 1 + 0.09f * (rnd(id * 31 + n8 * 5 + k, 12) - 0.5f);
            float const px = ca * sq * w * ws[k] * rough, pz = sa * sq * d * ws[k] * rough, y = h * (hs[k] + (k == kR - 1 ? ledge * std::cos(a - cut) : k > 0 ? 0.05f * (rnd(id * 17 + n8 + k * 9, 13) - 0.5f) : 0));
            g[k][i][0] = x0 + px * ct - pz * st + lx * y; g[k][i][1] = y; g[k][i][2] = z0 + px * st + pz * ct + lz * y;
        }
        for (int k = 0; k + 1 < kR; ++k) for (int i = 0; i < kS; ++i) { float const u0 = i * 0.31f + id * 0.27f, u1 = u0 + 0.31f, sh = rnd(id * 19 + i * 11 + k / 2, 14), s2 = upto(sh + 0.3f * (rnd(id + i * 13 + k, 15) - 0.5f)); put(g[k][i], g[k][i + 1], g[k + 1][i], u0, u1, u0, sh); put(g[k + 1][i], g[k][i + 1], g[k + 1][i + 1], u0, u1, u1, s2); }
        float const ty = h * (1.08f + 0.14f * rnd(id, 16)), tip[3] = {x0 + lx * ty + std::cos(cut + turn) * w * 0.62f, ty, z0 + lz * ty + std::sin(cut + turn) * d * 0.62f};
        for (int i = 0; i < kS; ++i) { put(g[kR - 1][i], g[kR - 1][i + 1], tip, i * 0.31f, i * 0.31f + 0.31f, i * 0.31f + 0.1f, rnd(id * 23 + i, 17)); if (rims) { if (i & 1) edge(g[kR - 1][i], tip); edge(g[kR - 1][i], g[kR - 1][i + 1]); if (i % 2 == 0) for (int k = 1; k + 1 < kR; ++k) edge(g[k][i], g[k + 1][i]); } }
    };
    { float const turn = rnd(3, 9) * 6.283f, r1 = R * out; pillar(0, 0, 0, r1 * 0.92f, r1 * 0.84f, H * grow, turn, 0.03f, turn, 0.13f, true);
      for (int i = 1; i < 6; ++i) { float const a = turn + (i + 0.5f * (rnd(i, 21) - 0.5f)) * 1.2566f, w = r1 * (0.30f + 0.20f * rnd(i, 22)), at = r1 * 0.86f; pillar(i, std::cos(a) * at, std::sin(a) * at, w, w * (0.7f + 0.3f * rnd(i, 23)), H * grow * (i == 2 ? 1.02f : 0.40f + 0.50f * rnd(i * 3, 24)), a + rnd(i, 25), 0.05f + 0.09f * rnd(i, 26), a, 0.12f, i < 4); } }
    for (int i = 0; i < 9; ++i) {      // and little ones that lean out at its foot
        float const a = (i + 0.7f * rnd(i, 21)) * 6.2832f / 9, ca = std::cos(a), sa = std::sin(a), l = H * (0.10f + 0.20f * rnd(i, 27)) * grow, w = R * (0.07f + 0.09f * rnd(i, 23)), lean = 0.35f + 0.45f * rnd(i, 24), at = R * out * (1.05f + 0.22f * rnd(i, 25)); float b[4][3], m[4][3];
        float const tip[3] = {ca * (at + l * lean), l, sa * (at + l * lean)};
        for (int k = 0; k < 4; ++k) { float const q = k * 1.5708f + rnd(i, 26) * 3, x = std::cos(q) * w, z = std::sin(q) * w; b[k][0] = ca * at + x; b[k][1] = 0; b[k][2] = sa * at + z; m[k][0] = ca * (at + l * lean * 0.66f) + x * 0.8f; m[k][1] = l * 0.66f; m[k][2] = sa * (at + l * lean * 0.66f) + z * 0.8f; }
        for (int k = 0; k < 4; ++k) { int const o = (k + 1) & 3; float const u = i * 0.3f + k * 0.2f, sh = rnd(i * 5 + k, 27); put(b[k], b[o], m[k], u, u + 0.2f, u, sh); put(m[k], b[o], m[o], u, u + 0.2f, u + 0.2f, sh); put(m[k], m[o], tip, u, u + 0.2f, u + 0.1f, 1 - sh); }
    }
    bool const flies = broken >= 0; float const b = std::fmax(0.0f, broken), left = flies ? upto((1.5f - b) / 0.75f) : 1, first = flies ? std::exp(-b * 6) : 0, fresh = std::exp(-age * 3.2f);
    if (flies) {        // smaller pieces between the big ones
        for (int i = 0; i < 150; ++i) { float const a = rnd(i, 31) * 6.2832f, q = R * std::sqrt(rnd(i, 32)), y = H * rnd(i, 33) * grow, w = H * (0.018f + 0.045f * rnd(i, 34) * rnd(i, 35)); float const p[3][3] = {{std::cos(a) * q, y, std::sin(a) * q}, {std::cos(a) * q + w, y + w * 0.4f, std::sin(a) * q + w * 0.3f}, {std::cos(a) * q + w * 0.2f, y + w * (1.2f + rnd(i, 36)), std::sin(a) * q - w * 0.3f}}; put(p[0], p[1], p[2], rnd(i, 37), rnd(i, 37) + 0.2f, rnd(i, 38), rnd(i, 39)); }
        for (int i = 0; i < n; ++i) {
            Flat& q = f[i]; float m[3] = {(q.p[0][0] + q.p[1][0] + q.p[2][0]) / 3, (q.p[0][1] + q.p[1][1] + q.p[2][1]) / 3, (q.p[0][2] + q.p[1][2] + q.p[2][2]) / 3}, l = std::fmax(0.05f, std::hypot(m[0], m[2]));
            float const go = (1 - std::exp(-b * 2.6f)) / 2.6f, v = H * (0.55f + 1.25f * rnd(i, 41)), x = m[0] / l * v * go + (rnd(i, 42) - 0.5f) * H * 0.5f * go, z = m[2] / l * v * go + (rnd(i, 43) - 0.5f) * H * 0.5f * go; float y = H * (0.25f + 0.95f * rnd(i, 44)) * go * 1.6f - H * 0.62f * b * b;
            float ax[3] = {rnd(i, 45) - 0.5f, rnd(i, 46) - 0.5f, rnd(i, 47) - 0.5f}; float const al = std::fmax(0.05f, std::sqrt(ax[0] * ax[0] + ax[1] * ax[1] + ax[2] * ax[2])), g = b * (2 + 7 * rnd(i, 48)), cg = std::cos(g), sg = std::sin(g), small = 1 - 0.35f * upto(b / 1.6f); for (float& k : ax) k /= al;
            for (auto& p : q.p) { float const d[3] = {(p[0] - m[0]) * small, (p[1] - m[1]) * small, (p[2] - m[2]) * small}, dd = (d[0] * ax[0] + d[1] * ax[1] + d[2] * ax[2]) * (1 - cg); p[0] = m[0] + x + d[0] * cg + (ax[1] * d[2] - ax[2] * d[1]) * sg + ax[0] * dd; p[1] = std::fmax(0.0f, m[1] + y + d[1] * cg + (ax[2] * d[0] - ax[0] * d[2]) * sg + ax[1] * dd); p[2] = m[2] + z + d[2] * cg + (ax[0] * d[1] - ax[1] * d[0]) * sg + ax[2] * dd; }
        }
        lines = 0;
    }
    // each flat as it's seen
    static TexVertex v[1150 * 3]; static float lights[1150]; static bool ok[1150]; float eye[3] = {cached_view_.m[0][2], cached_view_.m[1][2], cached_view_.m[2][2]};
    for (int i = 0; i < n; ++i) {
        Flat const& q = f[i]; float const A[3] = {q.p[1][0] - q.p[0][0], q.p[1][1] - q.p[0][1], q.p[1][2] - q.p[0][2]}, B[3] = {q.p[2][0] - q.p[0][0], q.p[2][1] - q.p[0][1], q.p[2][2] - q.p[0][2]}; float N[3] = {A[1] * B[2] - A[2] * B[1], A[2] * B[0] - A[0] * B[2], A[0] * B[1] - A[1] * B[0]}; float const nl = std::fmax(1e-6f, std::sqrt(N[0] * N[0] + N[1] * N[1] + N[2] * N[2]));
        float const face = std::fabs(N[0] * eye[0] - N[1] * eye[1] + N[2] * eye[2]) / nl, wink = std::pow(0.5f + 0.5f * std::sin(t * (flies ? 7.0f : 1.3f) + q.shine * 6.283f), 14.0f); lights[i] = 0.35f + 0.65f * q.shine + 1.1f * (1 - face) * (1 - face) + 1.5f * wink * (0.4f + 0.6f * q.shine);
        ok[i] = true; for (int k = 0; k < 3 && ok[i]; ++k) { TexVertex& z = v[i * 3 + k]; ok[i] = world_to_screen(Position {c.east + q.p[k][0], c.north + q.p[k][2], c.height - q.p[k][1]}, viewport, z.x, z.y, z.rhw, z.z); }
    }
    static TexVertex w[1150 * 3]; DWORD au = 0, av = 0, op = 0; dev->GetTextureStageState(0, D3DTSS_ADDRESSU, &au); dev->GetTextureStageState(0, D3DTSS_ADDRESSV, &av); dev->GetTextureStageState(0, D3DTSS_COLOROP, &op); dev->SetTextureStageState(0, D3DTSS_ADDRESSU, D3DTADDRESS_WRAP); dev->SetTextureStageState(0, D3DTSS_ADDRESSV, D3DTADDRESS_WRAP);
    float const all = s * left * (flies ? 1 + 0.7f * upto(b * 3) - 0.25f * first : 1);
    for (int pass = 0; pass < 3; ++pass) {      // its body, the ice in it, and the light that wanders
        Picture const* const pic = pass == 0 ? dot : pass == 1 ? ice : vein; int count = 0;
        for (int i = 0; i < n; ++i) if (ok[i]) for (int k = 0; k < 3; ++k) {
            TexVertex& z = w[count++]; z = v[i * 3 + k]; float const y = upto(f[i].p[k][1] / H), u = f[i].uv[k][0], q = f[i].uv[k][1] / H, white = 0.62f + 0.55f * y * y * y + 0.30f * (1 - upto(y * 7)) + 1.3f * fresh + 0.8f * first;
            if (pass == 0) { z.u = 0.5f * dot->u; z.v = 0.5f * dot->v; z.color = lit(own(0xFF5C9CFFu), (0.022f + 0.036f * lights[i]) * white * all, 0.085f * all); }
            else if (pass == 1) { z.u = u + 0.03f * t; z.v = q * 1.4f - 0.02f * t; z.color = lit(own(0xFFA8D4FFu), std::fmin(1.0f, (0.12f + 0.165f * lights[i]) * white * all), 0); }
            else { z.u = u * 1.3f - 0.05f * t; z.v = q * 1.1f + 0.09f * t; z.color = lit(own(0xFFA0CEFFu), std::fmin(1.0f, (0.13f + 0.13f * lights[i]) * white * all), 0); }
        }
        dev->SetTextureStageState(0, D3DTSS_COLOROP, pass ? D3DTOP_MODULATE2X : D3DTOP_MODULATE); dev->SetTexture(0, pic->tex); if (count) dev->DrawPrimitiveUP(D3DPT_TRIANGLELIST, count / 3, w, sizeof(TexVertex));
    }
    dev->SetTextureStageState(0, D3DTSS_COLOROP, op); dev->SetTextureStageState(0, D3DTSS_ADDRESSU, au); dev->SetTextureStageState(0, D3DTSS_ADDRESSV, av);
    static Holo h; Ring ring {}; ring.radius = R; ring.tall = H; h.dev = dev; h.c = c; h.view = &viewport; h.r = &ring; h.north = Ring {}; h.front = Ring {}; h.front.seen = true; h.dot = dot->tex; h.half_u = dot->u * 0.5f; h.half_v = dot->v * 0.5f; h.dot_u = dot->u; h.dot_v = dot->v; h_n = 0;
    auto way = [](float x, float z) { return std::atan2(x, z) * 57.29578f; };
    for (int i = 0; i < lines; ++i) { float const *a = line_[i][0], *d = line_[i][1]; h.beam(way(a[0], a[2]), std::hypot(a[0], a[2]), std::fmax(0.01f, a[1]), way(d[0], d[2]), std::hypot(d[0], d[2]), std::fmax(0.01f, d[1]), 0.0038f * H, own(0xFFBFE2FFu), (0.10f + 0.22f * rnd(i, 51) + 0.12f * std::sin(t * 1.7f + i) + 0.5f * fresh) * all, 0.03f); }
    // cold mist at its foot, and as it breaks
    for (int i = 0; i < 26; ++i) { float const life = std::fmod(t * (0.16f + 0.14f * rnd(i, 61)) + rnd(i, 62), 1.0f), a = rnd(i, 63) * 360 + t * 9; float const o = R * (1.0f + (0.5f + 0.8f * fresh) * life + (flies ? 1.6f * upto(b * 2) : 0)); h.spark(a, o, H * (0.02f + 0.05f * rnd(i, 64)), H * (0.07f + 0.06f * rnd(i, 65)), 0.7f, own(0xFFC8E4FFu), std::sin(life * 3.14159f) * (0.16f + 0.55f * fresh + 0.5f * first) * all * grow, 0.1f); }
    if (first > 0.02f) { h.spark(0, 0.01f, H * 0.5f, H * (0.7f + 1.1f * b), 1.1f, 0xFFFFFFFFu, 0.55f * first * s, R); h.hoop(R * (0.6f + 5.5f * b), 0.04f, R * 0.35f * first + 0.02f, 0, 360, true, 0.1f, [&](float) { return 1.5f * first * s; }, [&](float) { return 0xFFD8EEFFu; }, false, 0.4f); }
    h.out(h.dot);
    // glints: stars that come and go on it
    int stars = 0; float const tall = std::fabs(cached_projection_.m[1][1]) * viewport.Height * 0.5f;
    for (int i = 0; i < 16; ++i) {
        float const beat = t * (0.7f + 0.6f * rnd(i, 71)) + rnd(i, 72); int const go = static_cast<int>(beat); float const life = beat - go, l = std::sin(life * 3.14159f); int const on = static_cast<int>(rnd(i + go * 17, 73) * n) % (n ? n : 1); if (!ok[on]) continue; TexVertex m = v[on * 3];
        float const size = H * (0.05f + 0.08f * rnd(i + go, 74)) * (0.4f + 0.6f * l) * m.rhw * tall, k = std::fmin(1.0f, l * l * (flies ? 1.0f : 0.8f) * all); DWORD const col = lit(0xFFFFFFFFu, k, 0); m.z = nearer(m.rhw, 0.15f); TexVertex q[4]; for (int e = 0; e < 4; ++e) { q[e] = m; q[e].x += (e & 1 ? 1 : -1) * size; q[e].y += (e & 2 ? 1 : -1) * size; q[e].u = (e & 1) * star->u; q[e].v = (e >> 1) * star->v; q[e].color = col; }
        for (int e : {0, 1, 2, 2, 1, 3}) w[stars++] = q[e];
    }
    if (stars) { dev->SetTexture(0, star->tex); dev->DrawPrimitiveUP(D3DPT_TRIANGLELIST, stars / 3, w, sizeof(TexVertex)); }
}
// round somebody (the 81st shape). As it ends: Freeze II's blast, from where it goes off (game/freeze2, made by bakefx2.mjs)
void draw_iced(IDirect3DDevice8* dev, Position const& c, Ring const& r, const D3DVIEWPORT8& viewport, float t) {
    bool const ends = r.sweep > 0; float const f = ends ? 1 - upto(r.out) : 0, over = 1.5f * f, H = std::fmax(r.tall * 1.42f, r.radius * 2.3f), up = ends ? 1 : std::fmin(1.12f, r.out);
    draw_berg(dev, c, r.more, std::fmax(r.radius * 1.25f, H * 0.27f), H, ends ? 9 : r.lift, up, ends ? over : -1, r.strength, static_cast<int>(r.index % 97), t, viewport, r.tinted && r.cols > 0 ? r.col[0] : 0);
    if (!ends) return;
    char name[220]; std::snprintf(name, sizeof(name), "%sgame/freeze2", r.more); Spell* const q = spell_of(name); if (!q) return;
    Lies lies; lies.pull = r.radius; lies.ice = 1.8f; float const size = r.tall / 2.1f < 0.7f ? 0.7f : r.tall / 2.1f > 3.2f ? 3.2f : r.tall / 2.1f; play_spell(dev, c, q, name, 24 + static_cast<DWORD>(over * 40), r.strength, size, lies, viewport);
}
constexpr float kOpens = 0.95f;      // (Shiva: when the ice she comes in flies apart)
void draw_beast(IDirect3DDevice8* dev, Position const& c, Ring const& r, const D3DVIEWPORT8& viewport, float t) {
    if (r.strength <= 0.004f) return;
    Beast* const it = beast(r.file); if (!it) return;
    Beast& m = *it; char name[220];
    std::snprintf(name, sizeof(name), "%sdot.png", r.more); Picture const* const dot = picture(dev, name);
    IDirect3DTexture8* skin[8] {}; float us[8] {}, vs[8] {};
    for (int i = 0; i < m.subs; ++i) { std::snprintf(name, sizeof(name), "%s_%d.png", r.file, m.pic[i]); Picture const* const p = picture(dev, name); skin[i] = p->tex; us[i] = p->u; vs[i] = p->v; if (!p->tex) return; }
    if (!dot->tex) return;
    static Holo h; h.dev = dev; h.c = c; h.view = &viewport; h.r = &r; h.north = Ring {}; h.front = Ring {}; h.front.seen = true; h.dot = dot->tex; h.half_u = dot->u * 0.5f; h.half_v = dot->v * 0.5f; h.dot_u = dot->u; h.dot_v = dot->v; h_n = 0;
    int const ending = static_cast<int>(r.sweep + 0.5f); float const up = upto(r.out), gone = ending ? 1 - up : 0, H = r.tall, age = r.lift, s = r.strength;
    float const come = ending ? 1 : upto(age / 1.1f), o = 1 - (1 - come) * (1 - come) * (1 - come);
    float fe = 0, fn = 0; way_to(h.front, 180, fe, fn); bool const guard = r.kind == 68, beside = !guard && std::fabs(r.from) > 1;
    if (beside) {                                                       // (it stays where it came up, however the camera turns)
        Post* mine = nullptr; Post* oldest = &g_posts[0]; DWORD const id = r.index | 0x10000u;
        for (Post& p : g_posts) { if (p.index == id && p.used && g_frame - p.used < 20) mine = &p; if (p.used < oldest->used) oldest = &p; }
        if (!mine) { *oldest = {id, fe, fn, g_frame}; mine = oldest; }
        mine->used = g_frame ? g_frame : 1; fe = mine->e; fn = mine->n;
    }
    if (guard) {
        Post* mine = nullptr; Post* oldest = &g_posts[0];
        for (Post& p : g_posts) { if (p.index == r.index && p.used && g_frame - p.used < 90) mine = &p; if (p.used < oldest->used) oldest = &p; }
        if (!mine) { *oldest = {r.index, fe, fn, g_frame}; mine = oldest; }
        mine->used = g_frame ? g_frame : 1; fe = mine->e; fn = mine->n;
    }
    // toward you: it faces that way, and stands on the far side of them
    float const raised = guard ? 0 : floor_up(r.index | 0x10000u);              // (the ground there)
    float const k = H * 1.63f / m.span * (ending == 4 ? 1 + 0.5f * gone : ending == 6 ? 1 - gone * gone : 1), leans = guard ? r.from * 0.0174533f * (0.35f + 0.65f * o) * (1 + 0.05f * std::sin(t * 0.9f)) : 0, lc = std::cos(leans), ls = std::sin(leans), far_ = r.extra > 0.05f && r.extra < 9.9f ? r.extra : 1.0f, lift = -0.14f * H * ls * ls + H * (0.03f - (0.12f + (m.hi - m.lo) / m.span * 1.63f) * (1 - o) + (ending == 7 || ending == 5 || ending == 1 ? 1.5f * gone * gone : ending == 3 ? -1.6f * gone * gone : 0)) + 0.02f * H * (1 + std::sin(t * 1.9f)) + raised;
    float away = (guard ? 0.10f * r.radius + (m.hi - m.lo) * k * ls * 0.44f + 0.18f * r.radius : r.radius * 1.25f) * far_;
    char scene[230]; { char const* slash = std::strrchr(r.file, '/'); std::snprintf(scene, sizeof(scene), "%sgame/s_%s", r.more, slash ? slash + 1 : r.file); }
    bool const kiss = static_cast<int>(r.color) == 8; if (kiss) std::snprintf(scene, sizeof(scene), "%sgame/s_shivadd", r.more);
    Spell* const acts = kiss && !guard && m.move(9) ? spell_of(scene) : static_cast<int>(r.color) == 7 && !guard && m.move(9) && has_scene(r.file) ? spell_of(scene) : nullptr;      // (Zantetsuken, Megaflare: the game's own effects go with it)
    if (acts) away = std::fmax(r.radius * 1.15f, acts->reach * k) * far_;
    bool const iced = acts && (kiss || std::strstr(r.file, "shivadd") != nullptr);
    if (iced) away = std::fmax(r.radius * 1.3f + H * 0.55f, acts->reach * k * 0.45f) * far_;
    float const spin = ending == 8 ? 6.0f * gone * gone : acts ? 0 : 0.10f * std::sin(t * 0.8f), cs = std::cos(spin), ss = std::sin(spin), ae = fe * cs - fn * ss, an = fe * ss + fn * cs, light = s * (1 - gone * gone) * std::fmin(1.0f, come * 3), fold = 0.45f + 0.55f * o;
    // what it does (color: 0 stands, 1-3 attacks, 4 casts, 5 its Astral Flow), once it's up. extra2: for how long it stays, in twentieths of its seconds
    float pe = -fe * away, pn = -fn * away;                             // (where: beyond them)
    float ge = ae, gn = an;                                             // (and which way it looks)
    if (beside) {
        float const a = r.from * 0.0174533f, ca = std::cos(a), sa = std::sin(a); pe = (-fe * ca - fn * sa) * away; pn = (-fn * ca + fe * sa) * away;
        float const l = std::fmax(0.01f, std::sqrt(pe * pe + pn * pn)); float qe = -pe / l + (acts ? 0 : fe * 0.22f), qn = -pn / l + (acts ? 0 : fn * 0.22f); float const l2 = std::fmax(0.01f, std::sqrt(qe * qe + qn * qn)); qe /= l2; qn /= l2; ge = qe * cs - qn * ss; gn = qe * ss + qn * cs;      // (at them, and a little toward you)
    }
    int const does = kiss ? 7 : static_cast<int>(r.color); float const stays = r.extra2 > 0.01f ? r.extra2 * 20 : 4, since = acts && std::strstr(r.file, "odin") ? odin_at(age - 0.35f) : kiss ? age - 0.5f : iced ? (age - kOpens) * 1.2f : age - (acts ? 0.45f : 0.8f);
    m.clear();
    {
        struct Part { Beast::Move const* move; float from, until; } part[3] {}; int parts = 0; float at = 0;
        auto then = [&](int id, float secs) { if (Beast::Move const* const q = m.move(id)) { float const last = secs > 0 ? secs : q->secs; part[parts++] = {q, at, at + last}; at += last; } };
        if (does >= 1 && does <= 3) then(m.move(does) ? does : 1, 0);
        else if (does == 4) { Beast::Move const* const go = m.move(5); then(4, std::fmax(0.5f, stays - 0.9f - (go ? go->secs : 0))); then(5, 0); at = 1e6f; }
        else if (does == 5 && m.move(6)) { then(6, 0); then(7, 0); then(8, 1000); at = 1e6f; }
        else if (does == 7 && m.move(9)) then(9, 0);                    // (its own, made for it: a kiss and a snap)
        else if (does == 5 || does == 7) then(1, 0);
        float const into2 = parts && since > 0 ? upto(since / 0.22f) * upto((at - since) / 0.30f) : 0;
        m.add(m.move(0), t, 1 - into2);
        if (into2 > 0) {
            int k = 0; while (k + 1 < parts && since >= part[k].until) ++k;
            float const mix = k > 0 ? upto((since - part[k].from) / 0.18f) : 1;      // (one goes over into the next)
            m.add(part[k].move, since - part[k].from, into2 * mix); if (mix < 1) m.add(part[k - 1].move, since - part[k - 1].from, into2 * (1 - mix));
        }
    }
    static TexVertex v[7000]; static bool fine[7000]; static float rim[7000], shade[7000], tall[7000];
    for (int i = 0; i < m.corners; ++i) {
        float g[3] {}, l[3] {};
        m.corner(i, g, l);
        float const x0 = g[0] * k, y0 = -g[1] * k - m.lo * k, x = x0 * lc + y0 * ls, y = y0 * lc - x0 * ls + m.lo * k, z = g[2] * k * fold, nx = l[0] * lc - l[1] * ls, ny = -l[1] * lc - l[0] * ls, nz = l[2], high = y - m.lo * k + lift;
        float const e = ge * x + gn * z + pe, n = gn * x - ge * z + pn;
        float const along = raised != 0 ? raised * (std::fmax(0.0f, std::fmin(2.6f, (e * pe + n * pn) / std::fmax(0.05f, pe * pe + pn * pn))) - 1) : 0;      // (and as it goes on rising, or falling, under the length of them)
        fine[i] = world_to_screen(Position {c.east + e, c.north + n, c.height - high - along}, viewport, v[i].x, v[i].y, v[i].rhw, v[i].z) && high > raised - 0.04f;
        float const facing = std::fabs((ge * nx + gn * nz) * fe + (gn * nx - ge * nz) * fn);
        rim[i] = (1 - facing) * (1 - facing); shade[i] = 0.78f + 0.22f * ny + 0.20f * facing; tall[i] = upto((y / k - m.lo) / (m.hi - m.lo));
    }
    DWORD const warm = r.cols > 0 ? r.col[0] : 0xFFFF3C28u, hot = r.cols > 0 ? r.col[r.cols - 1] : 0xFFFFD75Au;
    bool const own = r.cols > 1;                                        // (a colour of one's own colours it; the fiery ones leave it as it is)
    static TexVertex out[9000 * 3];
    auto paint = [&](int part, int pass) {
        int const from = [&] { int q = 0; for (int i = 0; i < part; ++i) q += m.tris[i]; return q; }(); int count = 0;
        for (int i = from * 3; i < (from + m.tris[part]) * 3; i += 3) {
            int const id[3] = {m.index[i], m.index[i + 1], m.index[i + 2]};
            if (!fine[id[0]] || !fine[id[1]] || !fine[id[2]]) continue;
            for (int j : id) {
                TexVertex& q = out[count++]; q = v[j]; q.u = m.uv[j * 2] * us[part]; q.v = m.uv[j * 2 + 1] * vs[part];
                float const lick = 0.5f + 0.5f * std::sin(t * 5 + tall[j] * 16 + v[j].x * 0.012f);
                if (pass == 0) q.color = 0xFFFFFFFFu;
                else if (pass == 1) { float const g = std::fmin(1.0f, shade[j]) * light; DWORD const base = own ? 0xFFFFFFFFu : paler(warm, 0.35f); q.color = (static_cast<DWORD>(light * 0.93f * 255) << 24) | (lit(base, g, 0) & 0xFFFFFF); }
                else if (pass == 2) q.color = lit(paler(own ? hot : warm, 0.45f), (0.55f + 0.45f * lick * (1 - tall[j]) + 0.35f * tall[j] + 1.6f * gone) * light, 0) & 0xFFFFFF;       // its own light
                else { float const e2 = rim[j] * (0.55f + 0.35f * lick) * light + 0.10f * light * (1 - come) * 4; q.u = h.half_u; q.v = h.half_v; q.color = lit(Holo::mixed(warm, hot, upto(tall[j] * 1.1f)), e2, 0) & 0xFFFFFF; }      // fire along its edges
            }
        }
        if (count) { dev->SetTexture(0, pass == 3 ? h.dot : skin[part]); dev->DrawPrimitiveUP(D3DPT_TRIANGLELIST, count / 3, out, sizeof(TexVertex)); }
    };
    // a glow behind it
    float const mid = lift + 0.57f * (m.hi - m.lo) * k; float const back = std::atan2(pe, pn) * 57.29578f;
    if (!guard) h.spark(back, away + 0.25f, mid, H * 1.05f, 1.15f, warm, 0.42f * light); if (!guard) h.spark(back, away + 0.2f, mid, H * 0.55f, 1.2f, hot, 0.40f * light); else h.spark(back, away * 0.55f, mid * 0.75f, H * 0.80f, 1.0f, warm, 0.34f * light); h.out(h.dot);
    // where it is first, so one feather hides the next; then it
    DWORD mask = 0xF, zw = 0, test = 0, ref = 0, func = 0;
    dev->GetRenderState(D3DRS_COLORWRITEENABLE, &mask); dev->GetRenderState(D3DRS_ZWRITEENABLE, &zw); dev->GetRenderState(D3DRS_ALPHATESTENABLE, &test); dev->GetRenderState(D3DRS_ALPHAREF, &ref); dev->GetRenderState(D3DRS_ALPHAFUNC, &func);
    dev->SetRenderState(D3DRS_ALPHATESTENABLE, TRUE); dev->SetRenderState(D3DRS_ALPHAREF, 100); dev->SetRenderState(D3DRS_ALPHAFUNC, D3DCMP_GREATEREQUAL);
    if (light > 0.35f) { dev->SetRenderState(D3DRS_COLORWRITEENABLE, 0); dev->SetRenderState(D3DRS_ZWRITEENABLE, TRUE); for (int i = 0; i < m.subs; ++i) paint(i, 0); dev->SetRenderState(D3DRS_COLORWRITEENABLE, mask); dev->SetRenderState(D3DRS_ZWRITEENABLE, FALSE); }
    dev->SetRenderState(D3DRS_ALPHAREF, 1);
    for (int i = 0; i < m.subs; ++i) paint(i, 1);
    dev->SetRenderState(D3DRS_ALPHATESTENABLE, FALSE); dev->SetRenderState(D3DRS_DESTBLEND, D3DBLEND_ONE);
    for (int i = 0; i < m.subs; ++i) paint(i, 2);
    for (int i = 0; i < m.subs; ++i) paint(i, 3);
    dev->SetRenderState(D3DRS_DESTBLEND, D3DBLEND_INVSRCALPHA);
    dev->SetRenderState(D3DRS_ZWRITEENABLE, zw); dev->SetRenderState(D3DRS_ALPHATESTENABLE, test); dev->SetRenderState(D3DRS_ALPHAREF, ref); dev->SetRenderState(D3DRS_ALPHAFUNC, func);
    if (r.faces) draw_fire(dev, h, r, t, warm, hot, gone);
    if (acts && since > 0 && !ending) { Lies lies; if (iced) lies.ice = 1; lies.on = true; lies.ge = ge; lies.gn = gn; lies.away = std::sqrt(pe * pe + pn * pn); lies.feet = lift - m.lo * k; lies.pull = r.radius * 1.1f; play_spell(dev, c, acts, scene, static_cast<DWORD>((!kiss ? since : since < 3.1f ? since * 0.82f : 2.54f + (since - 3.1f) * 1.2f) * acts->fps), s, k, lies, viewport); }
    if (float const opens = kiss ? 0.72f : kOpens; iced && age < opens + 1.5f) { Position p = c; p.east += pe; p.north += pn; p.height -= lift; float const q = upto(age / (kiss ? 0.28f : 0.34f)), g = 1 - (1 - q) * (1 - q) * (1 - q); draw_berg(dev, p, r.more, H * 0.62f, H * 1.95f, age, g, age < opens ? -1 : age - opens, s, 11, t, viewport); }
    // Shiva's Diamond Dust: her breath, the ball of frost she gathers and throws, the blizzard it becomes, and the light as she snaps her fingers (moments: kiss.mjs)
    if ((!acts || kiss) && does == 7 && m.move(9) && m.bones > 33 && !ending && since > 0 && since < m.move(9)->secs + 0.6f) {
        constexpr float kBlow = 0.80f, kGather = 1.62f, kThrow = 2.90f, kHit = 3.10f, kSnap = 4.47f;
        struct Spot { float x, y, z; };                                 // (east, north and up from whoever it's for)
        auto bone = [&](int b) { return Spot {m.now[b][3], m.now[b][7], m.now[b][11]}; };
        auto world = [&](Spot p) { float const x0 = p.x * k, y0 = -p.y * k - m.lo * k, x = x0 * lc + y0 * ls, y = y0 * lc - x0 * ls, z = p.z * k * fold; return Spot {ge * x + gn * z + pe, gn * x - ge * z + pn, y + lift}; };
        auto mix = [](Spot a, Spot b, float f) { return Spot {a.x + (b.x - a.x) * f, a.y + (b.y - a.y) * f, a.z + (b.z - a.z) * f}; };
        auto dot_at = [&](Spot p, float size, DWORD col, float much, float pull = 0.12f) { h.spark(std::atan2(p.x, p.y) * 57.29578f, std::sqrt(p.x * p.x + p.y * p.y), std::fmax(0.01f, p.z), size, 1, col, much, pull); };
        auto line = [&](Spot a, Spot b, float thick, DWORD col, float k0, float k1, float pull = 0.12f) { h.beam(std::atan2(a.x, a.y) * 57.29578f, std::sqrt(a.x * a.x + a.y * a.y), std::fmax(0.01f, a.z), std::atan2(b.x, b.y) * 57.29578f, std::sqrt(b.x * b.x + b.y * b.y), std::fmax(0.01f, b.z), thick, col, k0, pull, k1); };
        Spot const wr = bone(10), wl = bone(27), fr = bone(16), fl = bone(33), target {0, 0, H * 0.55f}; DWORD const white = 0xFFFFFFFFu, icy = paler(warm, 0.45f);
        Spot const tip = world({fr.x + (fr.x - wr.x) * 0.9f, fr.y + (fr.y - wr.y) * 0.9f, fr.z + (fr.z - wr.z) * 0.9f});
        // between her hands, a little beyond them
        Spot dir {fr.x + fl.x - wr.x - wl.x, fr.y + fl.y - wr.y - wl.y, fr.z + fl.z - wr.z - wl.z}; float const dl = std::fmax(0.01f, std::sqrt(dir.x * dir.x + dir.y * dir.y + dir.z * dir.z)), on = 0.30f + 0.12f * upto((since - kGather) / 1.2f);
        Spot const hold = world({(fr.x + fl.x) * 0.5f + dir.x / dl * on, (fr.y + fl.y) * 0.5f + dir.y / dl * on, (fr.z + fl.z) * 0.5f + dir.z / dl * on});
        if (since > kBlow && since < kBlow + 1.0f) for (int i = 0; i < 44; ++i) {      // her breath: it opens as it goes, and doesn't get all the way
            float const f = (since - kBlow - 0.30f * some(i, 1)) / 0.62f; if (f <= 0 || f >= 1) continue;
            Spot p = mix(tip, target, 0.06f + 0.80f * (1 - (1 - f) * (1 - f))); float const w = 0.42f * f * H / 2.4f, a = some(i, 2) * 6.283f + f * 2; p.x += std::cos(a) * w * some(i, 3); p.y += std::sin(a * 1.3f) * w * some(i, 4); p.z += std::sin(a) * w * some(i, 5) + 0.05f * std::sin(t * 6 + i);
            if (i < 12) dot_at(p, H * (0.06f + 0.16f * f), icy, 0.24f * std::sin(f * 3.14159f) * s, 0.5f); else dot_at(p, 0.020f + 0.032f * some(i, 6), white, 1.9f * std::sin(f * 3.14159f) * s, 0.5f);
        }
        if (since > 1.02f && since < 1.95f) for (int w = 0; w < 2; ++w) for (int i = 0; i < 9; ++i) {      // what her hands leave behind as she goes round
            Spot const p = world(w ? fl : fr); float const a = some(i + w * 9, 1) * 6.283f, q = 0.13f * some(i, 2); dot_at({p.x + std::cos(a) * q, p.y + std::sin(a) * q, p.z + (some(i, 3) - 0.5f) * 0.25f}, 0.020f + 0.05f * some(i, 4), i & 1 ? white : icy, 0.9f * upto((1.95f - since) * 4) * s);
        }
        if (since > kGather && since < kThrow) {                        // the ball: it draws the cold in and grows
            float const g = upto((since - kGather) / 1.05f), beat = 1 + 0.07f * std::sin(t * 23), size = H * (0.05f + 0.13f * g) * beat;
            dot_at(hold, size * 3.4f, warm, 0.40f * g * s); dot_at(hold, size * 1.7f, icy, 0.85f * g * s); dot_at(hold, size, white, 1.5f * g * s); dot_at(hold, size * 0.6f, white, 1.6f * g * s);
            for (int i = 0; i < 46; ++i) {
                float const f = std::fmod((since - kGather) * (0.9f + 0.6f * some(i, 1)) + some(i, 2), 1.0f), far2 = H * 0.75f * (1 - f) * (1 - f) + size * 0.7f, a = some(i, 3) * 6.283f + f * 5, b = (some(i, 4) - 0.5f) * 2.6f;
                Spot const p {hold.x + std::cos(a) * std::cos(b) * far2, hold.y + std::sin(a) * std::cos(b) * far2, hold.z + std::sin(b) * far2}; dot_at(p, 0.014f + 0.026f * some(i, 5), i % 3 ? icy : white, 1.5f * upto(f * 3) * g * s);
                if (i < 14) { float const a2 = a - 0.5f, f2 = far2 + H * 0.10f; line({hold.x + std::cos(a2) * std::cos(b) * f2, hold.y + std::sin(a2) * std::cos(b) * f2, hold.z + std::sin(b) * f2}, p, 0.012f, icy, 0.0f, 0.9f * upto(f * 3) * g * s); }
            }
        }
        if (since >= kThrow && since < kHit + 0.12f) {                  // thrown
            float const f = upto((since - kThrow) / (kHit - kThrow)), size = H * 0.18f * (1 + 0.5f * f), left = upto((kHit + 0.12f - since) / 0.12f); Spot const p = mix(hold, target, f);
            line(mix(hold, target, std::fmax(0.0f, f - 0.5f)), p, size * 0.9f, icy, 0, 1.0f * left * s); dot_at(p, size * 3.2f, warm, 0.55f * left * s); dot_at(p, size * 1.6f, icy, 1.0f * left * s); dot_at(p, size, white, 1.8f * left * s);
        }
        if (since >= kThrow + 0.06f && since < kHit + 1.25f) {           // the blizzard: from her hands, over them and past them
            float const k2 = upto((since - kThrow - 0.06f) * 9) * upto((kHit + 1.25f - since) / 0.55f); Spot const beyond {target.x * 2.0f - hold.x * 1.0f, target.y * 2.0f - hold.y * 1.0f, target.z * 0.9f};
            for (int i = 0; i < 84; ++i) {
                float const f = std::fmod(since * (2.1f + 1.4f * some(i, 1)) + some(i, 2), 1.0f), len = 0.10f + 0.16f * some(i, 3), w = (0.12f + 0.95f * upto(f * 1.6f)) * H * 0.42f, a = some(i, 4) * 6.283f + f * 1.2f, q = std::sqrt(some(i, 5));
                Spot p = mix(hold, beyond, f), z = mix(hold, beyond, std::fmin(1.0f, f + len)); float const ox = std::cos(a) * w * q * 0.75f, oz = std::sin(a) * w * q; p.x += ox; z.x += ox; p.z += oz; z.z += oz; p.y += ox * 0.4f; z.y += ox * 0.4f;
                float const b = std::sin(f * 3.14159f) * k2 * s;
                float const before = i % 3 ? r.radius * 1.5f : 0.12f;      // (most of it this side of them)
                if (i < 60) { Spot const q2 = mix(p, z, 0.7f); float const th = 0.014f + 0.028f * some(i, 6); DWORD const co = i & 1 ? white : icy; line(p, q2, th, co, 0, 1.15f * b, before); line(q2, z, th, co, 1.15f * b, 0, before); } else dot_at(z, H * (0.14f + 0.20f * some(i, 7)), icy, 0.26f * b, before);
            }
        }
        if (since >= kHit && since < kHit + 0.9f) {                     // where it lands
            float const f = (since - kHit) / 0.9f, l = (1 - f) * (1 - f); dot_at(target, H * (0.55f + 0.7f * f), white, 1.2f * l * l * s * (kiss ? 0.22f : 1.0f), r.radius); dot_at(target, H * (1.0f + 0.8f * f), warm, 0.6f * l * s * (kiss ? 0.22f : 1.0f), r.radius);
            for (int w = 0; w < 2; ++w) { float const f2 = upto(f * 1.4f - 0.18f * w); if (f2 > 0) h.hoop(r.radius * (0.4f + 2.3f * f2), 0.04f, r.radius * 0.22f * (1 - f2) + 0.03f, 0, 360, true, 0.1f, [&](float) { return (1 - f2) * 1.3f * s; }, [&](float) { return Holo::mixed(white, warm, f2); }, false, 0.4f); }
        }
        if (since >= kSnap && since < kSnap + 0.75f) { Spot const tip = world({fr.x + (fr.x - wr.x) * 0.35f, fr.y + (fr.y - wr.y) * 0.35f, fr.z + (fr.z - wr.z) * 0.35f});                  // the snap: a star at her fingers, and light all over them
            float const f = (since - kSnap) / 0.75f, l = (1 - f) * (1 - f) * (1 - f), big = H * (0.06f + 0.13f * f);      // (small: the glare hid the hand)
            dot_at(tip, big, white, 2.2f * l * s); dot_at(tip, big * 2.6f, icy, 0.8f * l * s);
            float const a0 = std::atan2(tip.x, tip.y); float const se = -std::cos(a0), sn = std::sin(a0);
            for (int i = 0; i < 8; ++i) { float const a = i * 0.7854f + 0.2f, q = (i & 1 ? 0.16f : 0.36f) * H * (0.35f + f), ca = std::cos(a) * q, sa = std::sin(a) * q; line(tip, {tip.x + se * ca * 0.5f + fn * ca * 0.8f, tip.y + sn * ca * 0.5f - fe * ca * 0.8f, tip.z + sa}, 0.022f, white, 2.0f * l * s, 0); }
            float const burst = f < 0.06f ? f / 0.06f : std::pow(1 - (f - 0.06f) / 0.94f, 2.4f); dot_at(target, H * (0.9f + 1.1f * f), white, 1.5f * burst * s * (kiss ? 0.22f : 1.0f), r.radius); dot_at(target, H * (1.7f + 1.2f * f), icy, 0.7f * burst * s * (kiss ? 0.22f : 1.0f), 0.6f);
        }
        h.out(h.dot);
    }
    // embers, and a ring of fire where it came up
    for (int i = 0; i < 46; ++i) {
        float const life = std::fmod(t * (0.25f + 0.35f * some(i, 1)) + some(i, 2), 1.0f), side = (some(i, 3) - 0.5f) * 2, a = back + side * 55 + std::sin(t * 2 + i) * 6;
        h.spark(a, away + (some(i, 5) - 0.3f) * H * 0.5f + 0.1f, std::fmax(0.02f, lift + H * (0.1f + 1.6f * life)), 0.014f + 0.022f * some(i, 6), 1.3f, Holo::mixed(warm, hot, some(i, 7)), std::sin(life * 3.14159f) * 1.3f * light * (1 + gone));
    }
    if (age < 1.3f && !ending) { float const q = age / 1.3f; h.hoop(r.radius * (0.4f + 1.9f * q), 0.03f, r.radius * 0.16f, 0, 360, true, 0.2f, [&](float) { return (1 - q) * 1.6f * s; }, [&](float) { return Holo::mixed(hot, warm, q); }, false, 0.4f); }
    h.out(h.dot);
}

// clocks (mode 14): old clock faces that float round somebody, their hands racing. spin: how fast (below 0.1 they crawl), faces: backwards.
// Each leaves two fainter ones behind it, so you see it hurry
void draw_clocks(IDirect3DDevice8* dev, Position const& c, Ring const& r, const D3DVIEWPORT8& view, float t) {
    char name[220]; std::snprintf(name, sizeof(name), "%sclock.png", r.more); Picture const* const face = picture(dev, name);
    std::snprintf(name, sizeof(name), "%sdot.png", r.more); Picture const* const dot = picture(dev, name);
    if (!face->tex || !dot->tex || r.strength <= 0.004f) return;
    static Holo h; h.dev = dev; h.c = c; h.view = &view; h.r = &r; h.north = Ring {}; h.front = Ring {}; h.front.seen = true;
    h.dot = dot->tex; h.half_u = dot->u * 0.5f; h.half_v = dot->v * 0.5f; h.dot_u = dot->u; h.dot_v = dot->v; h_n = 0;
    bool const ends = r.sweep > 0; float const come = ends ? 1 : upto(r.out), gone = ends ? 1 - upto(r.out) : 0, s = r.strength * (1 - gone) * upto(come * 1.6f), H = r.tall, age = r.lift, birth = std::exp(-age * 1.8f);
    int const many = r.color < 1 ? 4 : r.color > 8 ? 8 : static_cast<int>(r.color); float const way = r.faces ? -1.0f : 1.0f, speed = r.spin / 0.4f * way;
    float const across = std::fabs(cached_projection_.m[0][0]) * view.Width * 0.5f, tall = std::fabs(cached_projection_.m[1][1]) * view.Height * 0.5f;
    for (int j = 0; j < many; ++j) {
        DWORD const col = r.col[r.cols > 1 ? j % r.cols : 0];
        float const own = some(j, 3), level = 0.24f + 0.62f * std::fmod(j * 0.618f + 0.2f, 1.0f), size = H * (0.085f + 0.045f * some(j, 5)) * (0.35f + 0.65f * come) * (1 + 0.35f * birth + 0.5f * gone);
        float const minute = std::fmod(t * speed * (0.75f + 0.5f * own) + own, 1.0f) * kTwoPi * (1 + 0), hour = std::fmod((t * speed * (0.75f + 0.5f * own)) / 12 + own * 3, 1.0f) * kTwoPi;
        for (int g = 2; g >= 0; --g) {                                  // (g: the ones it leaves behind)
            float const a = 360.0f * j / many + std::fmod(t * (16.0f + 20.0f * speed * way) * way, 360.0f) + 300 * (1 - come) * way + 200 * gone * way - g * 9.0f * way * std::fmin(1.5f, std::fabs(speed));
            float const R = r.radius * (1.12f + 0.16f * some(j, 7)) * (0.5f + 0.5f * come) + gone * 0.5f, up = H * level + 0.05f * H * std::sin(t * 1.6f + j * 2.1f) + gone * 0.8f - (1 - come) * H * 0.3f;
            TexVertex q; if (!h.at(a, R, up, q, 0.02f)) continue;
            float const lean = 0.30f * std::sin(t * 0.9f + j * 1.7f), flat = 0.80f + 0.20f * std::cos(t * 1.1f + j), w = size * q.rhw * across * flat, l = size * q.rhw * tall, fade = s * (g == 0 ? 1.0f : g == 1 ? 0.26f : 0.12f), cs = std::cos(lean), sn = std::sin(lean);
            auto spot = [&](float x, float y, TexVertex& o) { o = q; o.x += (x * cs - y * sn) * w; o.y += (x * sn + y * cs) * l; };
            TexVertex z[4]; for (int k = 0; k < 4; ++k) { spot(k & 1 ? 1.0f : -1.0f, k & 2 ? 1.0f : -1.0f, z[k]); z[k].u = (k & 1) * face->u; z[k].v = (k >> 1) * face->v; }
            if (g == 0) { for (auto& o : z) o.color = lit(col, 0.10f * fade, 0.72f * fade); h.quad(z[0], z[1], z[2], z[3], face->tex); }      // (its lines darken what's behind them first, so it reads by day)
            for (auto& o : z) o.color = lit(paler(col, 0.35f), (1.05f + 0.7f * birth) * fade, 0.10f * fade);
            h.quad(z[0], z[1], z[2], z[3], face->tex); h.out(face->tex);
            if (g) continue;
            auto hand = [&](float turn, float len, float wide, float k) {
                float const dx = std::sin(turn), dy = -std::cos(turn); TexVertex v[4];
                spot(-dx * 0.12f - dy * wide, -dy * 0.12f + dx * wide, v[0]); spot(-dx * 0.12f + dy * wide, -dy * 0.12f - dx * wide, v[1]); spot(dx * len - dy * wide * 0.4f, dy * len + dx * wide * 0.4f, v[2]); spot(dx * len + dy * wide * 0.4f, dy * len - dx * wide * 0.4f, v[3]);
                for (int n = 0; n < 4; ++n) { v[n].u = h.half_u; v[n].v = (n & 1 ? 0.75f : 0.25f) * h.dot_v; v[n].color = lit(paler(col, 0.65f), k * fade, 0.5f * std::fmin(1.0f, k) * fade); }
                h.quad(v[0], v[1], v[2], v[3], h.dot);
            };
            float const blur = std::fmin(1.0f, std::fabs(speed)) * 0.16f * way;
            for (int n = 4; n >= 1; --n) hand(minute - n * blur, 0.74f, 0.05f, 0.34f / n);      // (the minute hand goes too fast to see it whole)
            hand(minute, 0.76f, 0.07f, 1.5f); hand(hour, 0.46f, 0.10f, 1.5f); h.out(h.dot);
            h.spark(a, R, up, size * 0.16f, 1, paler(col, 0.6f), 0.9f * fade, 0.03f); h.out(h.dot);
        }
    }
    for (int i = 0; i < 14; ++i) { float const life = std::fmod(t * (0.35f + 0.3f * some(i, 1)) + some(i, 2), 1.0f), a = some(i, 3) * 360 + t * 40 * way; h.spark(a, r.radius * (0.9f + 0.3f * some(i, 4)), H * (0.1f + 0.9f * life), 0.012f, 1.6f, paler(r.col[r.cols > 1 ? i % r.cols : 0], 0.4f), std::sin(life * 3.14159f) * 0.8f * s); }
    h.out(h.dot);
}

// little things round somebody (mode 15): pictures out of a sheet (motes.png, glyphs.png). way: 0 they go round, 1 they rise, 2 they fall, 3 they race up round them
float zs_from(Ring const& r, Position const& c, Position& at, float& right);
void draw_motes(IDirect3DDevice8* dev, Position const& c, Ring const& r, const D3DVIEWPORT8& view, float t) {
    //                               which pictures   way  how many  size  flips  sways  its own colour
    static struct { int cell[4]; int cells, way, many; float size, flip, sway; bool white; } const kThing[12] = {
        {{0, 0, 0, 0}, 16, 0, 9, 0.17f, 0, 0.0f, false},      // 36 runes
        {{0, 1, 0, 1}, 4, 1, 10, 0.15f, 0, 0.45f, false},     // 37 notes
        {{2, 3, 2, 3}, 4, 0, 7, 0.19f, 1, 0.25f, true},       // 38 cards
        {{4, 4, 4, 4}, 4, 0, 5, 0.17f, 0, 1.0f, true},        // 39 dice
        {{5, 5, 5, 5}, 4, 1, 10, 0.12f, 0, 0.25f, false},     // 40 hearts
        {{6, 14, 6, 6}, 4, 2, 14, 0.12f, 1, 0.9f, false},     // 41 leaves
        {{7, 7, 7, 7}, 4, 2, 18, 0.10f, 0, 0.8f, false},      // 42 snow
        {{8, 8, 8, 8}, 4, 1, 14, 0.13f, 0, 0.0f, false},      // 43 bubbles
        {{9, 9, 9, 9}, 4, 1, 5, 0.15f, 0, 0.25f, false},      // 44 sleep
        {{10, 10, 10, 10}, 4, 0, 4, 0.17f, 0, 0.18f, false},  // 45 skulls
        {{11, 11, 11, 11}, 4, 0, 6, 0.20f, 0, 0.0f, false},   // 46 orbs
        {{12, 12, 12, 12}, 4, 3, 9, 0.13f, 0, 0.6f, false},   // 47 shooting stars
    };
    int const at = r.kind - 36; if (at < 0 || at > 11 || r.strength <= 0.004f) return;
    auto const& th = kThing[at]; char name[220];
    std::snprintf(name, sizeof(name), "%s%s.png", r.more, at == 0 ? "glyphs" : "motes"); Picture const* const sheet = picture(dev, name);
    std::snprintf(name, sizeof(name), "%sdot.png", r.more); Picture const* const dot = picture(dev, name);
    if (!sheet->tex || !dot->tex) return;
    static Holo h; h.dev = dev; h.c = c; h.view = &view; h.r = &r; h.north = Ring {}; h.front = Ring {}; h.front.seen = true;
    float head = 0, right = 0; if (at == 8) head = zs_from(r, c, h.c, right);
    h.dot = dot->tex; h.half_u = dot->u * 0.5f; h.half_v = dot->v * 0.5f; h.dot_u = dot->u; h.dot_v = dot->v; h_n = 0;
    bool const ends = r.sweep > 0; float const come = ends ? 1 : upto(r.out), gone = ends ? 1 - upto(r.out) : 0, s = r.strength * (1 - gone) * upto(come * 1.6f), H = r.tall, R = r.radius, age = r.lift, birth = std::exp(-age * 1.8f), quick = r.spin / 0.4f;
    int const many = std::max(2, th.many * (r.color < 1 ? 6 : static_cast<int>(r.color > 8 ? 8 : r.color)) / 6);
    for (int i = 0; i < many; ++i) {
        DWORD const col = r.col[r.cols > 1 ? i % r.cols : 0]; int const cell = th.cells == 16 ? (i * 5 + static_cast<int>(t * 0.35f + i * 0.4f)) & 15 : th.cell[i & 3];
        float a = 0, rad = 0, up = 0, k = 1, size = H * th.size * 0.46f * (0.82f + 0.36f * some(i, 4)) * (1 + 0.4f * birth) * (1 - 0.4f * gone), lean = th.sway * std::sin(t * (1.0f + some(i, 5)) + i * 2.3f), wide = th.flip ? std::cos(t * (1.3f + 0.9f * some(i, 6)) * (0.4f + 0.6f * quick) + i) : 1; bool trail = false;
        if (th.way == 0) { a = 360.0f * i / many + t * 38.0f * quick; rad = R * (1.10f + 0.10f * some(i, 7)) * (0.4f + 0.6f * come); up = H * (0.28f + 0.50f * std::fmod(i * 0.618f + 0.1f, 1.0f)) + H * 0.045f * std::sin(t * 1.7f + i * 2); if (at == 3) lean = t * (0.8f + some(i, 5)) * (i & 1 ? 1 : -1); trail = at == 0 || at == 10; }
        else {
            float const life = std::fmod(t * (th.way == 3 ? 0.55f : 0.20f + 0.10f * some(i, 1)) * (0.4f + 0.6f * quick) + some(i, 2) * 0.35f + static_cast<float>(i) / many, 1.0f);
            k = std::fmin(1.0f, std::sin(life * 3.14159f) * 1.8f);
            if (th.way == 1) { a = some(i, 3) * 360 + 40 * std::sin(t * 0.7f + i); rad = R * (0.62f + 0.50f * some(i, 7)); up = H * (0.10f + 1.10f * life); if (at == 8) { a = right; rad = head * (0.25f + 1.5f * life); up = head * (0.55f + 2.3f * life); size = head * (0.30f + 0.62f * life); } }
            if (th.way == 2) { a = some(i, 3) * 360 + t * 14 * quick; rad = R * (0.35f + 0.85f * some(i, 7)) + 0.12f * R * std::sin(t * 1.5f + i * 1.3f); up = H * 1.18f * (1 - life); }
            if (th.way == 3) { a = 360.0f * i / many + 420 * life; rad = R * (1.15f - 0.35f * life); up = H * 1.25f * life; trail = true; lean = 0; }
        }
        up += gone * H * 0.35f; rad += gone * R * 0.5f;
        if (trail) for (int e = 3; e >= 1; --e) { if (th.way == 3) h.spark(a - e * 9.0f, rad, up - e * 0.026f * H, size * (0.75f - 0.15f * e), 1.4f, col, 0.75f / e * k * s); else sprite(h, *sheet, cell, a - e * 6.0f * (quick < 0 ? -1 : 1), rad, up, size * (1 - 0.1f * e), wide, lean, col, 0.24f / e * k * s, 0); }
        if (h_n) h.out(h.dot);
        if (th.white) { sprite(h, *sheet, cell, a, rad, up, size, wide, lean, 0xFFFFFFFF, 0.95f * k * s, 0.95f * k * s); h.spark(a, rad, up, size * 1.5f, 1, col, 0.30f * k * s); h.out(h.dot); }
        else { h.spark(a, rad, up, size * 1.4f, 1, col, 0.24f * k * s); h.out(h.dot); sprite(h, *sheet, cell, a, rad, up, size, wide, lean, paler(col, 0.30f), (1.05f + 0.7f * birth) * k * s, 0.45f * k * s); }
    }
}

// a themed ring's moving picture. The same one plays twice over, half a turn apart, so it never jumps when it starts again
void draw_theme(IDirect3DDevice8* dev, Ring const& r, Position const& c, const D3DVIEWPORT8& viewport, float t) {
    struct Shot { Picture const* p; float weight; } shots[4] {};
    int n = 0;
    for (int k = 0; k < 2; ++k) {
        float p = t * 13.0f / r.frames + k * 0.5f;
        p -= static_cast<float>(ifloor(p));
        float const w = std::sin(p * 3.14159265f), at = p * (r.frames - 1);
        int const i = static_cast<int>(at);
        for (int j = 0; j < 2; ++j) {
            float const weight = w * w * (j ? at - i : 1 - (at - i));
            if (weight < 0.01f) continue;
            char file[220];
            std::snprintf(file, sizeof(file), "%s/%02d.png", r.file, i + j < r.frames ? i + j : i);
            Picture const* const pic = picture(dev, file);
            if (pic->tex) shots[n++] = {pic, weight};
        }
    }
    if (n == 0) return;
    static TexVertex grid[2][kThemeRows][kThemeSlices + 1];
    static bool fine[2][kThemeRows][kThemeSlices + 1];
    static float lit[2][kThemeRows];
    // mode 1: flat. 2: standing round its edge, with its light on the ground. 3: flat, and small ones of it standing all round. 4: a standing one laid flat
    bool const disc = r.mode == 1 || r.mode == 3;
    int const sheets = r.mode == 2 ? 2 : 1;
    float const turn = t * r.spin;
    if (r.mode == 5) {                                       // a strip on the floor before a door: whole pictures side by side, all along it
        static float const at[kThemeRows] = {-0.5f, -0.3f, 0.3f, 0.5f}, bright[kThemeRows] = {0.7f, 1.0f, 1.0f, 0.7f};
        float const wide = std::fmax(0.3f, (r.u1 - r.u0) / std::fmax(0.05f, std::fabs(r.v1 - r.v0)) * shots[0].p->aspect * r.tall);
        int const times = static_cast<int>(std::fmax(1.0f, std::fmin(12.0f, 2 * r.radius / wide + 0.5f)));
        for (int k = 0; k < kThemeRows; ++k) {
            lit[0][k] = bright[k];
            for (int i = 0; i <= kThemeSlices; ++i) {
                float const f = static_cast<float>(i) / kThemeSlices;
                float a = f * times;
                a -= 2.0f * static_cast<float>(ifloor(a / 2));
                TexVertex& v = grid[0][k][i];
                fine[0][k][i] = world_to_screen(on_strip(c, r, (2 * f - 1) * r.radius, at[k] * r.tall), viewport, v.x, v.y, v.rhw, v.z);
                if (fine[0][k][i]) v.z = nearer(v.rhw, 0.4f);
                v.u = r.u0 + (r.u1 - r.u0) * (a > 1 ? 2 - a : a); v.v = r.v0 + (r.v1 - r.v0) * (at[k] + 0.5f);
            }
        }
    } else if (disc) {                                       // flat: the picture from above, turning, fading out just inside its edge
        static float const at[kThemeRows] = {0.0f, 0.45f, 0.86f, 1.0f};
        float const cu = (r.u0 + r.u1) / 2, cv = (r.v0 + r.v1) / 2, hu = (r.u1 - r.u0) / 2, hv = (r.v1 - r.v0) / 2;
        lit[0][0] = 0.55f; lit[0][1] = 0.8f; lit[0][2] = 1; lit[0][3] = 0;
        for (int k = 0; k < kThemeRows; ++k) for (int i = 0; i <= kThemeSlices; ++i) {
            float const a = turn + i * kTwoPi / kThemeSlices;
            TexVertex& v = grid[0][k][i];
            Position const p = r.upright ? on_seal(c, r, r.radius * at[k] * ring_cos_[i], -r.radius * at[k] * ring_sin_[i])
                : Position {c.east + r.radius * at[k] * ring_cos_[i], c.north + r.radius * at[k] * ring_sin_[i], c.height - kGroundClearance};
            fine[0][k][i] = world_to_screen(p, viewport, v.x, v.y, v.rhw, v.z);
            if (fine[0][k][i]) v.z = r.upright ? nearer(v.rhw, seal_pull(r)) : nearer_round(v.rhw, c, p.east, p.north, r.radius, 0.4f);
            v.u = cu + hu * at[k] * std::cos(a); v.v = cv + hv * at[k] * std::sin(a);
        }
    } else {
        // standing round the edge: mirrored from one stretch to the next, so there's no seam; and its light on the ground inside
        float const wide = std::fmax(0.2f, (r.u1 - r.u0) / std::fmax(0.05f, std::fabs(r.v1 - r.v0)) * shots[0].p->aspect * (r.upright ? r.radius * 0.5f : r.tall));
        int const times = 2 * static_cast<int>(std::fmax(1.0f, std::fmin(12.0f, kTwoPi * r.radius / wide / 2 + 0.5f)));
        static float const up[kThemeRows] = {0.0f, 0.35f, 0.7f, 1.0f}, glow[kThemeRows] = {1.0f, 0.95f, 0.6f, 0.0f};
        static float const in[kThemeRows] = {1.0f, 0.88f, 0.7f, 0.45f}, floor[kThemeRows] = {0.55f, 0.45f, 0.2f, 0.0f}, laid[kThemeRows] = {1.0f, 0.95f, 0.6f, 0.0f};
        for (int k = 0; k < kThemeRows; ++k) {
            lit[0][k] = r.mode == 4 ? laid[k] : floor[k]; lit[1][k] = glow[k];
            for (int i = 0; i <= kThemeSlices; ++i) {
                float a = static_cast<float>(i) / kThemeSlices * times + turn;
                a -= 2.0f * static_cast<float>(ifloor(a / 2));
                float const u = r.u0 + (r.u1 - r.u0) * (a > 1 ? 2 - a : a);
                for (int s = 0; s < 2; ++s) {
                    float const away = s ? r.radius * (1 + (r.upright ? 0.5f : 0.10f) * up[k]) : r.radius * in[k];
                    TexVertex& v = grid[s][k][i];
                    Position const p = r.upright ? on_seal(c, r, away * ring_cos_[i], away * ring_sin_[i])
                        : Position {c.east + away * ring_cos_[i], c.north + away * ring_sin_[i], c.height - (s ? r.tall * up[k] : kGroundClearance)};
                    fine[s][k][i] = world_to_screen(p, viewport, v.x, v.y, v.rhw, v.z);
                    if (fine[s][k][i]) v.z = r.upright ? nearer(v.rhw, seal_pull(r)) : s ? nearer(v.rhw, 0.05f) : nearer_round(v.rhw, c, p.east, p.north, r.radius, 0.4f);
                    v.u = u; v.v = r.v1 + (r.v0 - r.v1) * (s ? up[k] : up[k] * 0.7f);
                }
            }
        }
    }
    // the small ones standing round it (Hastega's clocks): each whole, side by side, as wide as they're high
    constexpr int kPanels = 16, kSub = 8, kUp = 4;
    static TexVertex stand[kUp][kPanels][kSub + 1];
    static bool stands[kUp][kPanels][kSub + 1];
    static float const rise[kUp] = {0.0f, 0.33f, 0.67f, 1.0f}, shine[kUp] = {0.7f, 1.0f, 1.0f, 0.85f};
    int panels = 0;
    if (r.mode == 3) {
        panels = static_cast<int>(std::fmax(3.0f, std::fmin(static_cast<float>(kPanels), kTwoPi * r.radius / std::fmax(0.2f, r.tall) + 0.5f)));
        for (int k = 0; k < kUp; ++k) for (int q = 0; q < panels; ++q) for (int i = 0; i <= kSub; ++i) {
            float const a = turn * 0.5f + (q + static_cast<float>(i) / kSub) * kTwoPi / panels, away = r.radius * (1 + 0.06f * rise[k]);
            TexVertex& v = stand[k][q][i];
            Position const p {c.east + away * std::cos(a), c.north + away * std::sin(a), c.height - r.tall * rise[k] - kGroundClearance};
            stands[k][q][i] = world_to_screen(p, viewport, v.x, v.y, v.rhw, v.z);
            if (stands[k][q][i]) v.z = nearer(v.rhw, 0.05f);
            v.u = r.u0 + (r.u1 - r.u0) * i / kSub; v.v = r.v1 + (r.v0 - r.v1) * rise[k];
        }
    }
    static TexVertex out[2 * (kThemeRows - 1) * kThemeSlices * 6 + (kUp - 1) * kPanels * kSub * 6];
    for (int q = 0; q < n; ++q) {
        int count = 0;
        Picture const& pic = *shots[q].p;
        for (int s = 0; s < sheets; ++s) {
            DWORD color[kThemeRows];
            for (int k = 0; k < kThemeRows; ++k) {
                DWORD const g = static_cast<DWORD>(std::fmin(1.0f, lit[s][k] * shots[q].weight * r.strength) * 255.0f + 0.5f);
                color[k] = g << 24 | g << 16 | g << 8 | g;
            }
            for (int k = 0; k + 1 < kThemeRows; ++k) for (int i = 0; i < kThemeSlices; ++i) {
                if (!fine[s][k][i] || !fine[s][k][i + 1] || !fine[s][k + 1][i] || !fine[s][k + 1][i + 1]) continue;
                TexVertex a = grid[s][k][i], b = grid[s][k][i + 1], d = grid[s][k + 1][i], e = grid[s][k + 1][i + 1];
                a.color = b.color = color[k]; d.color = e.color = color[k + 1];
                for (TexVertex* v : {&a, &b, &d, &e}) { v->u *= pic.u; v->v *= pic.v; }
                TexVertex const six[6] = {a, d, b, b, d, e};
                std::memcpy(out + count, six, sizeof(six)); count += 6;
            }
        }
        for (int k = 0; k + 1 < kUp && panels; ++k) {
            DWORD tint[2];
            for (int j = 0; j < 2; ++j) {
                DWORD const g = static_cast<DWORD>(std::fmin(1.0f, shine[k + j] * shots[q].weight * r.strength) * 255.0f + 0.5f);
                tint[j] = g << 24 | g << 16 | g << 8 | g;
            }
            for (int w = 0; w < panels; ++w) for (int i = 0; i < kSub; ++i) {
                if (!stands[k][w][i] || !stands[k][w][i + 1] || !stands[k + 1][w][i] || !stands[k + 1][w][i + 1]) continue;
                TexVertex a = stand[k][w][i], b = stand[k][w][i + 1], d = stand[k + 1][w][i], e = stand[k + 1][w][i + 1];
                a.color = i == 0 ? tint[0] >> 3 & 0x1F1F1F1Fu : tint[0]; b.color = i + 1 == kSub ? tint[0] >> 3 & 0x1F1F1F1Fu : tint[0];      // (soft at its sides, so there's no seam)
                d.color = i == 0 ? tint[1] >> 3 & 0x1F1F1F1Fu : tint[1]; e.color = i + 1 == kSub ? tint[1] >> 3 & 0x1F1F1F1Fu : tint[1];
                for (TexVertex* v : {&a, &b, &d, &e}) { v->u *= pic.u; v->v *= pic.v; }
                TexVertex const six[6] = {a, d, b, b, d, e};
                std::memcpy(out + count, six, sizeof(six)); count += 6;
            }
        }
        if (count == 0) continue;
        dev->SetTexture(0, pic.tex);
        pictures_out(dev, out, count);
    }
}

// which way the camera looks from, over the ground
float h_view_e(Holo& h) { float e = 0, n = 0; way_to(h.front, 180, e, n); return -e; }
float h_view_n(Holo& h) { float e = 0, n = 0; way_to(h.front, 180, e, n); return -n; }
float looks(Holo& h, int i, float t, float spin) { return spin > 0.45f ? t * spin * 2.0f + i * 1.3f : std::atan2(-h_view_e(h), -h_view_n(h)) + 0.75f * std::sin(t * (0.25f + spin) + i * 1.9f); }      // (it looks about, toward you; faster, and it goes round)
constexpr float EYE_X = 0.058f, EYE_Y = 0.010f, EYE_Z = 0.036f;
// the game's own small ones running (or flying) round somebody: chicks, sheep, bats ... file: which. color: how many. Solid, lit from above, natural in colour
DWORD toned(DWORD c, int tone) { DWORD out = 0xFF000000u; for (int s = 0; s < 24; s += 8) { int const v = static_cast<int>(c >> s & 255) * tone * 5 / (255 * 4); out |= static_cast<DWORD>(v > 255 ? 255 : v) << s; } return out; }
void draw_pets(IDirect3DDevice8* dev, Position const& c, Ring const& r, const D3DVIEWPORT8& viewport, float t) {
    if (r.strength <= 0.004f) return;
    Beast* const it = beast(r.file); if (!it) return;
    Beast& m = *it; char name[220]; IDirect3DTexture8* skin[8] {}; float us[8] {}, vs[8] {};
    for (int i = 0; i < m.subs; ++i) { std::snprintf(name, sizeof(name), r.tinted ? "%s_%dg.png" : "%s_%d.png", r.file, m.pic[i]); Picture const* const p = picture(dev, name); skin[i] = p->tex; us[i] = p->u; vs[i] = p->v; if (!p->tex) return; }
    std::snprintf(name, sizeof(name), "%sdot.png", r.more); Picture const* const dot = picture(dev, name); if (!dot->tex) return;
    static Holo h; h.dev = dev; h.c = c; h.view = &viewport; h.r = &r; h.north = Ring {}; h.front = Ring {}; h.front.seen = true; h.dot = dot->tex; h.half_u = dot->u * 0.5f; h.half_v = dot->v * 0.5f; h.dot_u = dot->u; h.dot_v = dot->v; h_n = 0;
    //                     as tall (metres), how high it flies (of their height), hops, how fast round (metres a second)
    static struct { float tall, high, hop, pace; } const kPet[20] = {{0.40f, 0, 0.05f, 1.35f}, {0.50f, 0, 0.42f, 1.10f}, {0.42f, 0, 0.12f, 1.8f}, {0.44f, 0.66f, 0, 1.9f}, {0.36f, 0.35f, 0, 0.9f}, {0.52f, 0, 0, 0.55f}, {0.55f, 0.70f, 0, 1.5f}, {0.48f, 0.60f, 0, 1.0f},
        {0.50f, 0, 0.04f, 0.9f}, {0.46f, 0, 0.05f, 1.2f}, {0.62f, 0, 0.05f, 1.6f}, {0.50f, 0.30f, 0, 0.7f}, {0.34f, 0.55f, 0, 2.0f}, {0.36f, 0.45f, 0, 1.1f}, {0.36f, 0, 0, 1.0f}, {0.60f, 0, 0.10f, 1.4f},
        {0.56f, 0.5f, 0, 0.5f}, {1.25f, 0.5f, 0, 0.3f}, {0.95f, 0, 0, 0.7f}, {0.72f, 0, 0, 1.5f}};      // 64 a skull 65 butterflies 66 vultures 67 hounds
    auto const& w = kPet[r.kind >= 48 && r.kind < 68 ? r.kind - 48 : 0]; bool const skull = r.kind == 64, still = r.spin <= 0.045f && w.high <= 0;      // (still: they stand round, and look at whoever it is)
    bool const down = r.u0 < 1.5f;      // (lying on the ground: lower)
    float const big = std::fmax(1.0f, std::fmin(3.5f, r.radius / 0.88f)), quick = r.spin / 0.4f; bool const ends = r.sweep > 0;
    float const come = ends ? 1 : upto(r.out), gone = ends ? 1 - upto(r.out) : 0, k = w.tall * big * (0.3f + 0.7f * upto(come * 1.5f)) * (1 - 0.6f * gone) / std::fmax(0.05f, m.hi - m.lo), around = r.radius * 1.38f * (r.extra > 0.05f && r.extra < 9.9f ? r.extra : 1.0f) * (1 + 1.3f * (1 - come) + 2.2f * gone), pace = w.pace * big * quick / std::fmax(0.3f, r.radius * 1.38f);
    int const many = std::max(1, std::min(8, static_cast<int>(r.color))); bool const alone = r.kind >= 64 && r.kind <= 65 && many == 1; float const over = r.kind < 64 ? w.high * r.tall : alone ? (skull ? (down ? 0.95f : 2.35f) : (down ? 0.75f : 1.1f)) * std::sqrt(big) + (ends ? 1.2f * gone * gone : -0.5f * (1 - come)) : (down ? 0.75f : 1.25f);
    static struct Put { TexVertex v; bool fine; } put[7000]; static TexVertex out[9000 * 3];
    static D3DRENDERSTATETYPE const kState[] = {D3DRS_ZWRITEENABLE, D3DRS_ALPHATESTENABLE, D3DRS_ALPHAREF, D3DRS_ALPHAFUNC}; DWORD was[4]; for (int i = 0; i < 4; ++i) dev->GetRenderState(kState[i], &was[i]);
    // a soft shadow under each, and dust where they run
    auto spot = [&](int i, float& a, float& up) { float const own = some(i, 3); a = still ? 360.0f * (i + 0.18f) / many + 9 * (own - 0.5f) : (360.0f * i / many + t * pace * 57.29578f + 7 * std::sin(t * 0.9f + i * 2.1f)); up = (w.high > 0 ? over : 0) + (alone ? 0.05f * std::sin(t * 1.5f) : 0) + (w.high > 0 && !alone ? 0.10f * r.tall * std::sin(t * 1.7f + i * 1.9f) + 0.16f * r.tall * (own - 0.5f) : 0) + (still ? 0 : w.hop) * big * std::fabs(std::sin(t * (w.hop > 0.3f ? 2.6f : 6.5f) * std::fmin(1.6f, std::fmax(0.5f, std::fabs(quick))) + i * 1.3f)); };
    for (int i = 0; i < many; ++i) { float a = 0, up = 0; spot(i, a, up); float const rr = around * (1 + 0.10f * (some(i, 5) - 0.5f)); if (w.high <= 0 && !still) for (int d = 0; d < 3; ++d) { float const life = std::fmod(t * 1.6f + d / 3.0f + some(i, 8), 1.0f); h.spark(a - (6 + 20 * life) * (quick < 0 ? -1 : 1), rr, 0.03f + 0.10f * life, (0.03f + 0.05f * life) * big, 1.0f, 0xFFD8C8A8u, 0.22f * (1 - life) * r.strength); } }
    DWORD const lit_by = r.cols > 0 ? r.col[0] : 0xFF78B4FFu, lit_tip = r.cols > 0 ? r.col[r.cols - 1] : lit_by;
    float const glows = r.strength * (ends ? 1 - gone : upto(come));
    if (skull || r.kind == 65) for (int i = 0; i < many; ++i) {          // cold fire behind it, and sparks that go up
        float a = 0, up = 0; spot(i, a, up); float const rr = alone ? 0 : around * (1 + 0.10f * (some(i, 5) - 0.5f)), z = w.tall * big; float const beat = 0.85f + 0.15f * std::sin(t * 7 + i) * std::sin(t * 11.3f);
        if (skull) { h.spark(a, rr, up + 0.02f * z, z * 1.25f, 1.1f, lit_by, 0.42f * glows * beat, -0.12f); h.spark(a, rr, up + 0.10f * z, z * 0.75f, 1.35f, lit_tip, 0.40f * glows * beat, -0.12f); }
        for (int d = 0; d < (skull ? 9 : 12); ++d) {
            float const life = std::fmod(t * (0.45f + 0.25f * some(d, 2)) + some(d, 6) + i * 0.13f, 1.0f), out = (skull ? 0.42f : 0.9f) * z * (0.35f + 0.65f * some(d, 4)) * (1 - 0.35f * life), side = 360.0f * some(d, 7) + t * 40;
            float const e = std::sin(a * 0.0174533f) * rr + std::sin(side * 0.0174533f) * out, n = std::cos(a * 0.0174533f) * rr + std::cos(side * 0.0174533f) * out;
            h.spark(std::atan2(e, n) * 57.29578f, std::sqrt(e * e + n * n), up + (skull ? -0.35f + 1.7f * life : -0.7f + 1.5f * life) * z, (0.030f + 0.030f * some(d, 9)) * std::sqrt(big), 1.6f, Holo::mixed(lit_by, lit_tip, life), 0.9f * std::sin(life * 3.14159f) * glows, 0.02f);
        }
    }
    h.out(h.dot);
    float mid_x = 0, mid_z = 0;
    dev->SetRenderState(D3DRS_ZWRITEENABLE, TRUE); dev->SetRenderState(D3DRS_ALPHATESTENABLE, TRUE); dev->SetRenderState(D3DRS_ALPHAREF, 110); dev->SetRenderState(D3DRS_ALPHAFUNC, D3DCMP_GREATEREQUAL);
    Beast::Move const* const runs = m.move(4) ? m.move(4) : m.move(0);
    for (int i = 0; i < many; ++i) {
        float a = 0, up = 0; spot(i, a, up); float const rr = alone ? 0 : around * (still ? 1.12f : 1.0f) * (1 + 0.10f * (some(i, 5) - 0.5f)), ra = a * 0.0174533f, e0 = std::sin(ra) * rr, n0 = std::cos(ra) * rr, turn = still ? ra + 3.1415927f + 0.25f * (some(i, 6) - 0.5f) : skull ? looks(h, i, t, r.spin) : alone ? t * r.spin * 0.6f : ra + (quick < 0 ? -1.5707963f : 1.5707963f), fe = std::sin(turn), fn = std::cos(turn);      // (the way it runs)
        m.clear();
        if (still) {                                                     // (now and then one of them does something: a peck, a snap)
            Beast::Move const* const does = r.kind >= 66 ? m.move(1) : nullptr; float const beat = 6.5f, at = std::fmod(t + i * beat / many + some(i, 2) * 2, beat), much = does ? upto(at / 0.25f) * upto((does->secs - at) / 0.30f) : 0;
            m.add(m.move(0), t * (0.9f + 0.2f * some(i, 3)) + i * 0.71f, 1 - much); if (much > 0) m.add(does, at, much);
        } else if (skull) m.add(m.move(0), 0, 1); else m.add(runs, t * std::fmin(2.0f, std::fmax(0.6f, std::fabs(quick))) + i * 0.37f, 1);
        if (skull || r.kind == 65) { mid_x = mid_z = 0; for (int q = 0; q < m.corners; ++q) { float g[3], l[3]; m.corner(q, g, l); mid_x += g[0] / m.corners; mid_z += g[2] / m.corners; } }
        float const own = 0.92f + 0.16f * some(i, 9);
        for (int q = 0; q < m.corners; ++q) {
            float g[3], l[3]; m.corner(q, g, l); float const x = (g[0] - mid_x) * k * own, y = (-g[1] - (w.high > 0 ? (m.hi + m.lo) * 0.5f : m.lo)) * k * own, z = (g[2] - mid_z) * k * own;
            Put& p = put[q]; p.fine = world_to_screen(Position {c.east + e0 + fe * x + fn * z, c.north + n0 + fn * x - fe * z, c.height - std::fmax(0.0f, y + up)}, viewport, p.v.x, p.v.y, p.v.rhw, p.v.z);
            float const light = std::fmin(1.0f, 0.66f + 0.30f * -l[1] + 0.10f * l[0]); int const tone = r.kind == 65 ? 255 : static_cast<int>(std::fmin(1.0f, std::fmax(0.2f, light) * (r.kind == 67 ? 1.5f : 1.0f)) * 255); p.v.color = r.tinted ? toned(r.col[i % std::max(1, r.cols)], tone) : 0xFF000000u | tone * 0x010101u; p.v.u = m.uv[q * 2]; p.v.v = m.uv[q * 2 + 1];
        }
        int from = 0;
        for (int part = 0; part < m.subs; ++part) {
            int count = 0;
            for (int j = from * 3; j < (from + m.tris[part]) * 3; j += 3) { Put const *A = &put[m.index[j]], *B = &put[m.index[j + 1]], *C = &put[m.index[j + 2]]; if (!A->fine || !B->fine || !C->fine) continue; for (Put const* p : {A, B, C}) { out[count] = p->v; out[count].u *= us[part]; out[count++].v *= vs[part]; } }
            from += m.tris[part]; if (count) { dev->SetTexture(0, skin[part]); dev->DrawPrimitiveUP(D3DPT_TRIANGLELIST, count / 3, out, sizeof(TexVertex));
                if (r.kind == 65) { DWORD dst = 0; dev->GetRenderState(D3DRS_DESTBLEND, &dst); dev->SetRenderState(D3DRS_DESTBLEND, D3DBLEND_ONE); dev->SetRenderState(D3DRS_ZWRITEENABLE, FALSE); for (int j = 0; j < count; ++j) out[j].color = lit(Holo::mixed(lit_by, lit_tip, 0.5f + 0.5f * std::sin(t * 2 + j * 0.02f)), 0.9f * glows, 0) & 0xFFFFFF; dev->SetRenderState(D3DRS_ALPHATESTENABLE, FALSE); for (int twice = 0; twice < 2; ++twice) dev->DrawPrimitiveUP(D3DPT_TRIANGLELIST, count / 3, out, sizeof(TexVertex)); dev->SetRenderState(D3DRS_ALPHATESTENABLE, TRUE); dev->SetRenderState(D3DRS_ZWRITEENABLE, TRUE); dev->SetRenderState(D3DRS_DESTBLEND, dst); }      // (they shine)
            }
        }
    }
    for (int i = 0; i < 4; ++i) dev->SetRenderState(kState[i], was[i]);
    if (skull && glows > 0.05f) for (int i = 0; i < many; ++i) {        // light in its eyes (they're in front of the middle of it, a little over half way up)
        float a = 0, up = 0; spot(i, a, up); float const rr = alone ? 0 : around * (1 + 0.10f * (some(i, 5) - 0.5f)), ra = a * 0.0174533f, turn = looks(h, i, t, r.spin), own = 0.92f + 0.16f * some(i, 9), fe = std::sin(turn), fn = std::cos(turn);
        for (int e = -1; e <= 1; e += 2) {
            float const x = EYE_X * k * own, z = e * EYE_Z * k * own, ee = std::sin(ra) * rr + fe * x + fn * z, nn = std::cos(ra) * rr + fn * x - fe * z;
            float const sees = -(fe * h_view_e(h) + fn * h_view_n(h));
            if (sees <= 0.05f) continue;
            float const beat = 0.8f + 0.2f * std::sin(t * 9 + i * 2.0f);
            h.spark(std::atan2(ee, nn) * 57.29578f, std::sqrt(ee * ee + nn * nn), up + EYE_Y * k * own, 0.055f * k * own, 0.9f, lit_by, 1.0f * glows * beat * upto(sees * 2), 0.10f); h.spark(std::atan2(ee, nn) * 57.29578f, std::sqrt(ee * ee + nn * nn), up + EYE_Y * k * own, 0.024f * k * own, 0.9f, 0xFFFFFFFFu, 0.9f * glows * beat * upto(sees * 2), 0.10f);
        }
    }
    h.out(h.dot);
}
// one creature, there: its feet (or its middle) at p, turned that way, so tall
void one_beast(IDirect3DDevice8* dev, char const* file, Position const& p, float turn, float tall, float at, bool runs, bool middle, const D3DVIEWPORT8& viewport, DWORD col, bool tinted, float own = -1) {      // (own: so far into the move that was made for it)
    Beast* const it = beast(file); if (!it || tall <= 0.01f) return;
    Beast& m = *it; char name[220]; static struct Put { TexVertex v; bool fine; } put[7000]; static TexVertex out[9000 * 3];
    static D3DRENDERSTATETYPE const kState[] = {D3DRS_ZWRITEENABLE, D3DRS_ALPHATESTENABLE, D3DRS_ALPHAREF, D3DRS_ALPHAFUNC}; DWORD was[4]; for (int i = 0; i < 4; ++i) dev->GetRenderState(kState[i], &was[i]);
    dev->SetRenderState(D3DRS_ZWRITEENABLE, TRUE); dev->SetRenderState(D3DRS_ALPHATESTENABLE, TRUE); dev->SetRenderState(D3DRS_ALPHAREF, 110); dev->SetRenderState(D3DRS_ALPHAFUNC, D3DCMP_GREATEREQUAL);
    m.clear(); { Beast::Move const* const o = m.move(9); float const in = o && own >= 0 ? upto(own / 0.2f) * upto((o->secs + 0.3f - own) / 0.3f) : 0; m.add(runs && m.move(4) ? m.move(4) : m.move(0), at, 1 - in); m.add(o, own, in); } float const k = tall / std::fmax(0.05f, m.hi - m.lo), fe = std::sin(turn), fn = std::cos(turn);
    for (int q = 0; q < m.corners; ++q) {
        float g[3], l[3]; m.corner(q, g, l); float const x = g[0] * k, y = (-g[1] - (middle ? (m.hi + m.lo) * 0.5f : m.lo)) * k, z = g[2] * k; Put& o = put[q];
        o.fine = world_to_screen(Position {p.east + fe * x + fn * z, p.north + fn * x - fe * z, p.height - y}, viewport, o.v.x, o.v.y, o.v.rhw, o.v.z);
        int const tone = static_cast<int>(std::fmin(1.0f, std::fmax(0.2f, 0.66f + 0.30f * -l[1] + 0.10f * l[0])) * 255); o.v.color = tinted ? toned(col, tone) : 0xFF000000u | tone * 0x010101u; o.v.u = m.uv[q * 2]; o.v.v = m.uv[q * 2 + 1];
    }
    int from = 0;
    for (int part = 0; part < m.subs; ++part) {
        std::snprintf(name, sizeof(name), tinted ? "%s_%dg.png" : "%s_%d.png", file, m.pic[part]); Picture const* const skin = picture(dev, name); int count = 0;
        if (skin->tex) for (int j = from * 3; j < (from + m.tris[part]) * 3; j += 3) { Put const *A = &put[m.index[j]], *B = &put[m.index[j + 1]], *C = &put[m.index[j + 2]]; if (!A->fine || !B->fine || !C->fine) continue; for (Put const* w : {A, B, C}) { out[count] = w->v; out[count].u *= skin->u; out[count++].v *= skin->v; } }
        from += m.tris[part]; if (count) { dev->SetTexture(0, skin->tex); dev->DrawPrimitiveUP(D3DPT_TRIANGLELIST, count / 3, out, sizeof(TexVertex)); }
    }
    for (int i = 0; i < 4; ++i) dev->SetRenderState(kState[i], was[i]);
}
// a Moogle Henchman turns up beside them, and throws his Mog Bomb: the move he has in the game, and its effects
void draw_toss(IDirect3DDevice8* dev, Position const& c, Ring const& r, const D3DVIEWPORT8& viewport, float t) {
    if (r.strength <= 0.004f) return;
    char moogle[200], bomb[200]; std::snprintf(moogle, sizeof(moogle), "%savatars/henchmog", r.more); std::snprintf(bomb, sizeof(bomb), "%sgame/s_henchmog", r.more);
    Beast* const m = beast(moogle); Spell* const q = spell_of(bomb); if (!m || !q) return;
    Beast::Move const* const throws = m->move(9); if (!throws) return;
    float const since = r.lift - 0.30f, big = std::fmax(1.0f, std::fmin(2.6f, r.radius / 0.8f)), ra = r.from * 0.0174533f, come = r.sweep > 0 ? upto(r.out) : upto(r.lift / 0.25f), tall = 0.95f * big, k = tall / std::fmax(0.05f, m->hi - m->lo),
        away = (r.radius + 1.1f + 0.45f * big) * (r.extra > 0.05f && r.extra < 9.9f ? r.extra : 1.0f), se = std::sin(ra), sn = std::cos(ra), hop = r.sweep > 0 ? (1 - come) * 1.2f : 0.35f * big * std::sin(come * 3.14159f);
    float const raised = floor_up(r.index | 0x20000u);
    one_beast(dev, moogle, Position {c.east + se * away, c.north + sn * away, c.height - hop - raised}, ra + 3.1415927f, tall * (0.2f + 0.8f * come), t, false, false, viewport, r.cols ? r.col[0] : 0xFFFFFFFFu, r.tinted, since);
    if (since > 0) { Lies lies; lies.on = true; lies.ge = -se; lies.gn = -sn; lies.away = away; lies.feet = -m->lo * k + raised; lies.pull = r.radius * 1.1f; lies.hold = 0.14f; play_spell(dev, c, q, bomb, static_cast<DWORD>(since * q->fps), r.strength * come, k, lies, viewport); }
}
// lights that leave them: each curls away upward, with a tail, and goes out. New ones for as long as it's there
void draw_pyre(IDirect3DDevice8* dev, Position const& c, Ring const& r, const D3DVIEWPORT8& viewport) {
    if (r.strength <= 0.004f) return;
    char name[220]; std::snprintf(name, sizeof(name), "%sdot.png", r.more); Picture const* const dot = picture(dev, name); if (!dot->tex) return;
    static Holo h; h.dev = dev; h.c = c; h.view = &viewport; h.r = &r; h.north = Ring {}; h.front = Ring {}; h.front.seen = true; h.dot = dot->tex; h.half_u = dot->u * 0.5f; h.half_v = dot->v * 0.5f; h.dot_u = dot->u; h.dot_v = dot->v; h_n = 0;
    float const big = std::fmax(1.0f, std::fmin(3.0f, r.radius / 0.8f)), quick = std::fmax(0.1f, r.spin / 0.4f), still = r.strength * (r.sweep > 0 ? upto(r.out) : 1); int const many = 6 * std::max(1, std::min(8, static_cast<int>(r.color)));
    bool const down = r.u0 < 1.5f; float const tall = down ? 0.7f : r.tall;
    for (int i = 0; i < many; ++i) {
        float const secs = (2.6f + 1.8f * some(i, 1)) / quick, on = r.lift - 1.3f * some(i, 2); if (on < 0) continue;
        int const turn_ = static_cast<int>(on / secs); float const life = on / secs - turn_; int const id = i + 61 * (turn_ % 13); DWORD const col = r.cols > 0 ? r.col[(i + turn_) % r.cols] : 0xFF9CE8FFu;
        float const way = some(id, 3) < 0.5f ? -1.0f : 1.0f, from = 360 * some(id, 4), high = tall * (0.10f + 0.70f * some(id, 5)), climb = (1.1f + 1.7f * some(id, 6)) * std::sqrt(big), out = r.radius * (0.15f + 0.65f * some(id, 7)), curl = 0.22f * std::sqrt(big), beat = 6 + 5 * some(id, 8), k = std::sin(std::fmin(1.0f, life * 1.02f) * 3.14159f) * still;
        for (int j = 11; j >= 0; --j) {
            float const l = life - j * 0.016f; if (l < 0) continue;
            float const a = from + way * (70 + 130 * some(id, 9)) * l + way * 14 * std::sin(l * beat + id), rad = out * (1 + 1.1f * l) + curl * std::sin(l * beat * 1.3f + id * 2.1f), up = high + climb * std::pow(l, 1.25f) + curl * 0.7f * std::cos(l * beat * 1.3f + id * 2.1f), f = 1 - j / 12.0f, size = 0.040f * std::sqrt(big) * (0.8f + 0.6f * some(id, 10));
            if (j) h.spark(a, rad, std::fmax(0.05f, up), size * 1.5f * f, 1.0f, col, 0.50f * k * f * f, 0.05f);
            else { h.spark(a, rad, std::fmax(0.05f, up), size * 5.5f, 1.0f, col, 0.40f * k, 0.05f); h.spark(a, rad, std::fmax(0.05f, up), size * 2.3f, 1.0f, col, 0.95f * k, 0.05f); h.spark(a, rad, std::fmax(0.05f, up), size * 1.1f, 1.0f, 0xFFFFFFFFu, 0.8f * k, 0.05f); }
        }
        if (h_n > 9000) h.out(h.dot);
    }
    h.out(h.dot);
}
// (71) sparks of lightning that crackle all over somebody, and arcs that jump across them: Shock's own pictures (sparks.png: sixteen of one going off, bolt.png)
void draw_sparks(IDirect3DDevice8* dev, Position const& c, Ring const& r, const D3DVIEWPORT8& viewport, float t) {
    if (r.strength <= 0.004f) return;
    char name[220]; std::snprintf(name, sizeof(name), "%sdot.png", r.more); Picture const* const dot = picture(dev, name);
    char const* const g = r.tinted ? "_g" : ""; std::snprintf(name, sizeof(name), "%sgame/sparks%s.png", r.more, g); Picture const* const sheet = picture(dev, name); std::snprintf(name, sizeof(name), "%sgame/bolt%s.png", r.more, g); Picture const* const bolt = picture(dev, name);
    if (!dot->tex || !sheet->tex || !bolt->tex) return;
    static Holo h; h.dev = dev; h.c = c; h.view = &viewport; h.r = &r; h.north = Ring {}; h.front = Ring {}; h.front.seen = true; h.dot = dot->tex; h.half_u = dot->u * 0.5f; h.half_v = dot->v * 0.5f; h.dot_u = dot->u; h.dot_v = dot->v; h_n = 0;
    bool const ends = r.sweep > 0; float const s = r.strength * (ends ? upto(r.out) : upto(r.lift * 4)), H = r.tall, R = r.radius, quick = std::fmax(0.15f, r.spin / 0.4f), birth = ends ? 0 : std::exp(-r.lift * 2.5f); int const n = std::max(1, std::min(12, static_cast<int>(r.color)));
    float const across = std::fabs(cached_projection_.m[0][0]) * viewport.Width * 0.5f, high = std::fabs(cached_projection_.m[1][1]) * viewport.Height * 0.5f, big = std::fmax(0.55f, std::fmin(2.6f, H * 0.36f));
    DWORD const own = 0xFFFFFFFFu; auto col = [&](int i) { return r.tinted && r.cols > 0 ? r.col[i % r.cols] : own; }; DWORD const glow = r.tinted && r.cols > 0 ? r.col[0] : 0xFF5AA0FFu;
    Limbs const body(r.index, c);
    for (int i = 0; i < n * 7; ++i) {                                   // the sparks: each goes off somewhere on them, drifts round a little, and the next is somewhere else
        float const secs = (0.34f + 0.30f * some(i, 1)) / std::sqrt(quick), at = t / secs + some(i, 2); int const turn_ = ifloor(at) % 997; float const life = at - std::floor(at); int const id = i + 53 * turn_; if (some(id, 3) < 0.12f) continue;
        float const way = some(i, 4) < 0.5f ? -1.0f : 1.0f; float a = 360 * some(id, 5) + way * 70 * quick * life, rad = R * (0.62f + 0.42f * some(id, 6)), up = H * (0.08f + 0.88f * some(id, 7)); bool const skin = body.on(some(id, 5), 0.03f + 0.03f * big, a, rad, up); float const size = (skin ? 0.80f : 1.0f) * big * (0.17f + 0.20f * some(id, 8)) * (1 + 0.5f * birth), lean = 6.283f * some(id, 9), k = (1.25f + 0.6f * birth) * s;
        int const cell = std::min(14, static_cast<int>(life * 15)); sprite(h, *sheet, cell, a, rad, std::fmax(0.05f, up), size, some(id, 10) < 0.5f ? 1.0f : -1.0f, lean, col(i), k, 0, 0.12f);
        if (life < 0.45f) { h.spark(a, rad, std::fmax(0.05f, up), size * 0.9f, 1, glow, 0.55f * std::sin(life / 0.45f * 3.14159f) * s, 0.12f); h.out(h.dot); }
    }
    for (int i = 0; i < n * 2; ++i) {                                   // the arcs: from one place on them to another, there for a blink
        float const secs = (0.42f + 0.40f * some(i, 21)) / std::sqrt(quick), at = t / secs + some(i, 22); int const turn_ = ifloor(at) % 991; float const life = at - std::floor(at); int const id = i + 37 * turn_; if (life > 0.5f) continue;
        float a0 = 360 * some(id, 24), a1 = a0 + (some(id, 25) - 0.5f) * 190, u0 = H * (0.12f + 0.75f * some(id, 26)), u1 = std::fmax(0.05f, u0 + H * (some(id, 27) - 0.5f) * 0.60f), r0 = R * 0.92f, r1 = r0; float const k = (std::fmod(life * 14, 1.0f) < 0.72f ? 1.7f : 0.5f) * (1 - life) * 1.35f * s;
        float am = 0, rm = 0, um = 0; bool skin = false; float w0[3];
        if (body.on(some(id, 24), 0.05f, a0, r0, u0, w0)) {             // (from one place on their skin to the next that's about as far as it should be, out over what's between)
            float const want = H * 0.34f; float best = 1e9f, w1[3] {}; float const x0 = std::sin(a0 * 0.01745329252f) * r0, y0 = std::cos(a0 * 0.01745329252f) * r0;
            for (int j = 0; j < 14; ++j) { float a, rad, up, w[3]; if (!body.on(some(id * 14 + j, 25), 0.05f, a, rad, up, w)) break; float const x = std::sin(a * 0.01745329252f) * rad - x0, y = std::cos(a * 0.01745329252f) * rad - y0, z = up - u0, d = std::fabs(std::sqrt(x * x + y * y + z * z) - want) + (w[0] * w0[0] + w[1] * w0[1] + w[2] * w0[2] < 0.1f ? want * 2 : 0); if (d < best) { best = d; a1 = a; r1 = rad; u1 = up; std::memcpy(w1, w, 12); } }
            float const x1 = std::sin(a1 * 0.01745329252f) * r1, y1 = std::cos(a1 * 0.01745329252f) * r1, bow = 0.10f * want, x = (x0 + x1) / 2 + (w0[0] + w1[0]) * bow, y = (y0 + y1) / 2 + (w0[1] + w1[1]) * bow; am = std::atan2(x, y) * 57.29578f; rm = std::sqrt(x * x + y * y); um = (u0 + u1) / 2 - (w0[2] + w1[2]) * bow; skin = true;
        }
        float const wide = (skin ? 0.12f : 0.17f) * big * across * (some(id, 28) < 0.5f ? 1 : -1);
        auto piece = [&](float aa, float ra, float ua, float ab, float rb, float ub, float from, float to) {
            TexVertex p, q; if (!h.at(aa, ra, ua, p, 0.10f) || !h.at(ab, rb, ub, q, 0.10f)) return; float dx = q.x - p.x, dy = q.y - p.y; float const l = std::sqrt(dx * dx + dy * dy); if (l < 3) return; dx /= l; dy /= l; float const w = wide * p.rhw;
            TexVertex z[4] = {p, q, p, q}; for (int j = 0; j < 4; ++j) { float const side = j < 2 ? 1.0f : -1.0f; z[j].x += -dy * w * side; z[j].y += dx * w * side; z[j].u = (j & 1 ? to : from) * bolt->u; z[j].v = (j >> 1) * bolt->v; z[j].color = lit(col(i), k, 0); }
            h.quad(z[0], z[1], z[2], z[3], bolt->tex);
        };
        if (skin) { piece(a0, r0, u0, am, rm, um, 0, 0.5f); piece(am, rm, um, a1, r1, u1, 0.5f, 1); } else piece(a0, r0, u0, a1, r1, u1, 0, 1);
        h.out(bolt->tex);
        h.spark(a0, r0, u0, 0.10f * big, 1, 0xFFFFFFFFu, 0.9f * k, 0.12f); h.spark(a1, r1, u1, 0.08f * big, 1, 0xFFFFFFFFu, 0.8f * k, 0.12f); h.out(h.dot);
    }
    for (int i = 0; i < n * 5; ++i) {                                   // and what flies off
        float const at = t * (1.3f + 0.9f * some(i, 31)) * std::sqrt(quick) + some(i, 32), life = at - std::floor(at); int const id = i + 29 * (ifloor(at) % 983); float a = 360 * some(id, 33), rr = R * 0.75f, u0 = H * (0.2f + 0.7f * some(id, 35)); body.on(some(id, 33), 0.04f, a, rr, u0);
        h.spark(a, rr + R * 0.55f * life * some(id, 34), std::fmax(0.03f, u0 + 0.35f * life - 1.3f * life * life), 0.014f + 0.018f * some(id, 36), 1.5f, i & 1 ? 0xFFFFFFFFu : glow, 1.5f * (1 - life) * (std::fmod(at * 9, 1.0f) < 0.7f ? 1.0f : 0.3f) * s, 0.12f);
    }
    h.out(h.dot); (void)high;
}
// (72) the yellow rings of the spell Stun, a few of them, tipping and turning round somebody
void draw_stun(IDirect3DDevice8* dev, Position const& c, Ring const& r, const D3DVIEWPORT8& viewport, float t) {
    if (r.strength <= 0.004f) return;
    char name[220]; std::snprintf(name, sizeof(name), "%sdot.png", r.more); Picture const* const dot = picture(dev, name); std::snprintf(name, sizeof(name), "%sgame/stunring%s.png", r.more, r.tinted ? "_g" : ""); Picture const* const pic = picture(dev, name); if (!dot->tex || !pic->tex) return;
    static Holo h; h.dev = dev; h.c = c; h.view = &viewport; h.r = &r; h.north = Ring {}; h.front = Ring {}; h.front.seen = true; h.dot = dot->tex; h.half_u = dot->u * 0.5f; h.half_v = dot->v * 0.5f; h.dot_u = dot->u; h.dot_v = dot->v; h_n = 0;
    bool const ends = r.sweep > 0; float const come = ends ? 1 : upto(r.lift / 0.55f), gone = ends ? 1 - upto(r.out) : 0, o = 1 - (1 - come) * (1 - come), s = r.strength * (1 - gone) * upto(come * 3), H = r.tall, quick = r.spin / 0.4f; int const n = std::max(1, std::min(8, static_cast<int>(r.color)));
    constexpr int kCut = 4;                                             // (each in sixteen pieces, so what's near is big and what's far is small)
    for (int i = 0; i < n; ++i) {
        float const way = i & 1 ? -1.0f : 1.0f, turn_ = t * (1.9f + 0.35f * some(i, 1)) * quick * way + i * 2.4f, tip = (0.30f + 0.16f * some(i, 2)) + 0.10f * std::sin(t * 2.1f * quick + i * 1.7f), half = r.radius * (1.10f + 0.16f * some(i, 3)) * (1 + 1.6f * (1 - o) + 0.7f * gone) * (1 + 0.03f * std::sin(t * 9 + i * 2)) / 0.86f;
        float const mid = H * (n == 1 ? 0.55f : 0.22f + 0.62f * i / (n - 1)) + 0.05f * H * std::sin(t * 1.7f * quick + i * 2.2f), ca = std::cos(turn_), sa = std::sin(turn_), ct = std::cos(tip), st = std::sin(tip); DWORD const tint = r.tinted && r.cols > 0 ? r.col[i % r.cols] : 0xFFFFFFFFu;
        // the ring's own plane: one way along the ground, the other tipped up
        TexVertex v[kCut + 1][kCut + 1]; bool ok[kCut + 1][kCut + 1];
        for (int y = 0; y <= kCut; ++y) for (int x = 0; x <= kCut; ++x) {
            float const p = (2.0f * x / kCut - 1) * half, q = (2.0f * y / kCut - 1) * half, e = ca * p - sa * ct * q, nn = sa * p + ca * ct * q, up = mid + st * q;
            TexVertex& z = v[y][x]; ok[y][x] = h.at(std::atan2(e, nn) * 57.29578f, std::sqrt(e * e + nn * nn), up, z, 0.02f); z.u = pic->u * x / kCut; z.v = pic->v * y / kCut; z.color = lit(tint, (1.05f + 0.30f * std::sin(t * 13 + i * 2.1f) + 1.2f * (1 - o)) * s, 0);
        }
        for (int y = 0; y < kCut; ++y) for (int x = 0; x < kCut; ++x) if (ok[y][x] && ok[y][x + 1] && ok[y + 1][x] && ok[y + 1][x + 1]) h.quad(v[y][x], v[y][x + 1], v[y + 1][x], v[y + 1][x + 1], pic->tex);
        h.out(pic->tex);
        DWORD const warm = r.tinted && r.cols > 0 ? r.col[0] : 0xFFFFD850u;
        for (int j = 0; j < 7; ++j) {                                   // sparks that run round it
            float const b = t * 3.1f * quick * way + j * 0.9f + some(j + i * 7, 4), p = std::cos(b) * half * 0.86f, q = std::sin(b) * half * 0.86f, e = ca * p - sa * ct * q, nn = sa * p + ca * ct * q, k = 0.5f + 0.5f * std::sin(t * 17 + j * 2.6f + i);
            h.spark(std::atan2(e, nn) * 57.29578f, std::sqrt(e * e + nn * nn), mid + st * q, 0.030f + 0.045f * some(j, 5) * k, 1, j % 3 ? warm : 0xFFFFFFFFu, 1.3f * k * s, 0.05f);
        }
        h.out(h.dot);
    }
}
// what comes off somebody who's melting away: sparks from all over them, going up
// each sheet that something was drawn on: see-through wherever nothing of them is (that's as far off as it was wiped)
void halves_done(IDirect3DDevice8* dev, const D3DVIEWPORT8& view) {
    bool any = false; for (auto& q : g_halves.one) { if (!q.fresh) q.ready = false; any = any || q.fresh; }
    if (!any) return;
    IDirect3DSurface8 *target = nullptr, *depth = nullptr;
    if (SUCCEEDED(dev->GetRenderTarget(&target)) && target && SUCCEEDED(dev->GetDepthStencilSurface(&depth)) && depth) {
        static struct { D3DRENDERSTATETYPE what; DWORD want; } const set[] = {{D3DRS_ZENABLE, D3DZB_TRUE}, {D3DRS_ZWRITEENABLE, FALSE}, {D3DRS_ZFUNC, D3DCMP_GREATER}, {D3DRS_ALPHABLENDENABLE, FALSE}, {D3DRS_ALPHATESTENABLE, FALSE}, {D3DRS_COLORWRITEENABLE, 8}, {D3DRS_FOGENABLE, FALSE}, {D3DRS_CULLMODE, D3DCULL_NONE}, {D3DRS_STENCILENABLE, FALSE}, {D3DRS_LIGHTING, FALSE}};
        constexpr int kSet = sizeof(set) / sizeof(set[0]); DWORD was[kSet] {}, shader = 0, pixel = 0; D3DTEXTURESTAGESTATETYPE const ts[2] = {D3DTSS_COLOROP, D3DTSS_ALPHAOP}; DWORD tw[2] {}, ta[2] {}, next = 0;
        for (int i = 0; i < kSet; ++i) { dev->GetRenderState(set[i].what, &was[i]); dev->SetRenderState(set[i].what, set[i].want); }
        for (int i = 0; i < 2; ++i) { dev->GetTextureStageState(0, ts[i], &tw[i]); dev->SetTextureStageState(0, ts[i], D3DTOP_SELECTARG2); }
        dev->GetTextureStageState(0, D3DTSS_COLORARG2, &ta[0]); dev->GetTextureStageState(0, D3DTSS_ALPHAARG2, &ta[1]); dev->SetTextureStageState(0, D3DTSS_COLORARG2, D3DTA_DIFFUSE); dev->SetTextureStageState(0, D3DTSS_ALPHAARG2, D3DTA_DIFFUSE);
        dev->GetTextureStageState(1, D3DTSS_COLOROP, &next); dev->SetTextureStageState(1, D3DTSS_COLOROP, D3DTOP_DISABLE);
        IDirect3DBaseTexture8* tex = nullptr; dev->GetTexture(0, &tex); dev->SetTexture(0, nullptr);
        dev->GetVertexShader(&shader); dev->GetPixelShader(&pixel); dev->SetPixelShader(0); dev->SetVertexShader(D3DFVF_XYZRHW | D3DFVF_DIFFUSE | D3DFVF_TEX1);
        for (auto& q : g_halves.one) if (q.fresh) {
            q.fresh = false; if (FAILED(dev->SetRenderTarget(q.face, q.depth))) continue;
            float const W = static_cast<float>(view.X + view.Width), H = static_cast<float>(view.Y + view.Height); dev->SetViewport(&view);
            dev->SetRenderState(D3DRS_ZFUNC, D3DCMP_ALWAYS); image_quad(dev, 0, 0, W, H, 0, 0x00000000u, 0, 0);
            dev->SetRenderState(D3DRS_ZFUNC, D3DCMP_GREATER); image_quad(dev, 0, 0, W, H, 0.999999f, 0xFFFFFFFFu, 0, 0); q.ready = q.pieces > 0;
        }
        dev->SetRenderTarget(target, depth); dev->SetViewport(&view);
        dev->SetVertexShader(shader); dev->SetPixelShader(pixel); dev->SetTexture(0, tex); if (tex) tex->Release();
        dev->SetTextureStageState(1, D3DTSS_COLOROP, next); dev->SetTextureStageState(0, D3DTSS_COLORARG2, ta[0]); dev->SetTextureStageState(0, D3DTSS_ALPHAARG2, ta[1]);
        for (int i = 0; i < 2; ++i) dev->SetTextureStageState(0, ts[i], tw[i]);
        for (int i = 0; i < kSet; ++i) dev->SetRenderState(set[i].what, was[i]);
    }
    if (target) target->Release();
    if (depth) depth->Release();
}
// the two halves of somebody, each as a piece of that picture: turned, and moved apart
void draw_halves(IDirect3DDevice8* dev, Position const& c, Ring const& r, const D3DVIEWPORT8& view) {
    Halves::One* const q = g_halves.of(r.index); if (!q || !q->ready || !q->sheet) return;
    float an = 0, up = 0; cut_at(r.other, an, up);
    float mx = 0, my = 0, rhw = 0, z = 0, fx = 0, fy = 0, fw = 0, fz = 0;
    if (!world_to_screen(Position {c.east, c.north, c.height - r.tall * up}, view, mx, my, rhw, z) || !world_to_screen(c, view, fx, fy, fw, fz)) return;
    float const yalm = std::fabs(cached_projection_.m[1][1]) * rhw * view.Height * 0.5f, big = yalm * std::fmax(1.0f, std::fmin(r.tall, 6.0f));
    float const w = upto(r.out), e0 = upto((w - 0.16f) / 0.34f), v = 1 - (1 - e0) * (1 - e0) * (1 - 0.35f * e0), steep = upto((std::fabs(an) - 0.75f) / 0.2f), side = an < 0 ? -1.0f : 1.0f, si = std::sin(an), co = std::cos(an);
    float const X0 = static_cast<float>(view.X), Y0 = static_cast<float>(view.Y), X1 = X0 + view.Width, Y1 = Y0 + view.Height, deep = nearer(rhw, std::fmax(0.4f, r.radius * 1.2f));
    dev->SetTexture(0, q->sheet);
    for (int half = 0; half < 2; ++half) {
        float const way = half ? 1.0f : -1.0f; float in[4][2] = {{X0, Y0}, {X1, Y0}, {X1, Y1}, {X0, Y1}}, out[8][2]; int n = 0;
        // (this side of the line: half 1 is what's under it)
        auto of = [&](float const* p) { return way * ((p[0] - mx) * si + (p[1] - my) * co); };
        for (int i = 0; i < 4; ++i) { float const *A = in[i], *B = in[(i + 1) & 3]; float const a = of(A), b = of(B); if (a >= 0) { out[n][0] = A[0]; out[n++][1] = A[1]; } if ((a >= 0) != (b >= 0)) { float const k = a / (a - b); out[n][0] = A[0] + (B[0] - A[0]) * k; out[n++][1] = A[1] + (B[1] - A[1]) * k; } }
        if (n < 3) continue;
        // (a slant: the top slides down along it, tipping over, and what's under it gives a little. Steep: they fall away from each other)
        float const slide = big * (half ? -0.10f : 0.60f) * v, aside = big * (half ? -0.32f : 0.32f) * v, dx = -side * (slide * co * (1 - steep) + aside * steep), dy = side * slide * si * (1 - steep) * (half ? 0.0f : 1.0f);
        float const turn = (half ? 1.0f : -1.0f) * side * v * (steep * 0.42f + (1 - steep) * (half ? 0.03f : 0.30f)), ct = std::cos(turn), st = std::sin(turn), px = mx, py = steep > 0.5f || half ? fy : my;
        TexVertex fan[8];
        for (int i = 0; i < n; ++i) { float const x = out[i][0] - px, y = out[i][1] - py; fan[i] = {px + x * ct - y * st + dx - 0.5f, py + x * st + y * ct + dy - 0.5f, deep, 1, 0xFFFFFFFFu, out[i][0] / g_halves.w, out[i][1] / g_halves.h}; }
        dev->DrawPrimitiveUP(D3DPT_TRIANGLEFAN, n - 2, fan, sizeof(TexVertex));
    }
    dev->SetTexture(0, nullptr); ++g_halves.shown;
}
void draw_ash(IDirect3DDevice8* dev, Position const& c, Ring const& r, const D3DVIEWPORT8& viewport, float t) {
    char name[220]; std::snprintf(name, sizeof(name), "%sdot.png", r.more); Picture const* const dot = picture(dev, name); if (!dot->tex) return;
    static Holo h; h.dev = dev; h.c = c; h.view = &viewport; h.r = &r; h.north = Ring {}; h.front = Ring {}; h.front.seen = true; h.dot = dot->tex; h.half_u = dot->u * 0.5f; h.half_v = dot->v * 0.5f; h.dot_u = dot->u; h.dot_v = dot->v; h_n = 0;
    float const age = r.lift, last = r.spin; DWORD const a = r.cols > 0 ? r.col[0] : 0xFFFF8030u, b = r.cols > 1 ? r.col[1] : a;      // (last: how long the melting takes)
    int const many = 110; float const big = std::fmax(0.6f, std::fmin(4.0f, r.tall * 0.45f));
    for (int i = 0; i < many; ++i) {
        float const born = last * (0.05f + 0.95f * some(i, 1)), lives = 0.9f + 1.1f * some(i, 2), life = (age - born) / lives; if (life <= 0 || life >= 1) continue;
        float const turn = 360 * some(i, 3) + 50 * life * (some(i, 4) - 0.5f) + 12 * std::sin(t * 2 + i), rad = r.radius * (0.15f + 0.75f * std::sqrt(some(i, 5))) * (1 + 0.35f * life), up = r.tall * (0.05f + 0.75f * some(i, 6)) + (0.5f + 1.1f * some(i, 7)) * big * life * (0.5f + 0.5f * life);
        h.spark(turn, rad, up, (0.028f + 0.042f * some(i, 8)) * big * (1 - 0.5f * life), 1.0f + 0.6f * some(i, 9), Holo::mixed(b, a, life), std::sin(std::fmin(1.0f, life * 3) * 1.5708f) * (1 - life * life) * 1.1f * r.strength, 0.06f);
    }
    if (r.kind == 9 && age < last * 0.34f) {                            // (the cut itself: a line of light, drawn across them)
        float const q = age / (last * 0.34f), rx = cached_view_.m[0][0], rz = cached_view_.m[2][0], side = std::atan2(rx, rz) * 57.29578f, long_ = std::fmax(r.tall * 0.95f, r.radius * 1.2f), run = std::fmin(1.0f, q / 0.28f), k = q < 0.28f ? 1.0f : std::pow(1 - (q - 0.28f) / 0.72f, 1.5f);
        float an = 0, mid = 0; cut_at(r.other, an, mid); float const before = std::fmax(0.6f, r.radius * 1.5f);      // (before the body, however thick it is)
        float const cx = std::cos(an), cy = std::sin(an); h.out(h.dot); h_n = 0;
        for (int i = 0; i <= 60; ++i) { float const f = i / 60.0f; if (f > run) break; float const x = (0.5f - f) * 2 * long_ * cx, y = r.tall * mid + (0.5f - f) * 2 * long_ * cy, thin = std::sin(f * 3.14159f);
            h.spark(x >= 0 ? side : side + 180, std::fabs(x), y, 0.10f * thin * big * (0.4f + 0.6f * k), 0.8f, 0xFFFFFFFFu, k, before); h.spark(x >= 0 ? side : side + 180, std::fabs(x), y, 0.30f * thin * big, 0.7f, b, 0.40f * k, before); }
    }
    if (r.kind == 2 && age > last * 0.9f && age < last * 0.9f + 0.8f) {      // (a twinkle, where they went)
        float const q = (age - last * 0.9f) / 0.8f, k = std::sin(q * 3.14159f); h.out(h.dot); h_n = 0; h.c = up_there(c, r.tall);
        h.spark(0, 0, 0, 1.5f * k, 1.0f, 0xFFFFFFFFu, k, 0); h.spark(0, 0, 0, 0.45f * k, 9.0f, Holo::mixed(b, 0xFFFFFFFFu, 0.5f), k, 0); h.spark(0, 0, 0, 3.4f * k, 0.10f, Holo::mixed(b, 0xFFFFFFFFu, 0.5f), k, 0);
    }
    h.out(h.dot);
}
D3DVIEWPORT8 g_seen_view {}; float g_put_up = 0, g_put_side = 0;
void draw_themes(IDirect3DDevice8* dev, int count, const D3DVIEWPORT8& viewport, DWORD now, bool icons) {
    g_seen_view = viewport;      // icons: only the still pictures, over everything else
    bool any = false;
    for (int i = 0; i < count && i < kMaxRings; ++i) any = any || (g_rings[i].active && g_rings[i].mode && (icons ? g_rings[i].mode >= 7 : g_rings[i].mode < 6));
    if (!any) return;
    static struct { D3DTEXTURESTAGESTATETYPE what; DWORD want; } const set[] = {
        {D3DTSS_COLOROP, D3DTOP_MODULATE}, {D3DTSS_COLORARG1, D3DTA_TEXTURE}, {D3DTSS_COLORARG2, D3DTA_DIFFUSE},
        {D3DTSS_ALPHAOP, D3DTOP_MODULATE}, {D3DTSS_ALPHAARG1, D3DTA_TEXTURE}, {D3DTSS_ALPHAARG2, D3DTA_DIFFUSE},
        {D3DTSS_TEXCOORDINDEX, 0}, {D3DTSS_TEXTURETRANSFORMFLAGS, D3DTTFF_DISABLE}, {D3DTSS_ADDRESSU, D3DTADDRESS_CLAMP}, {D3DTSS_ADDRESSV, D3DTADDRESS_CLAMP},
        {D3DTSS_MINFILTER, D3DTEXF_LINEAR}, {D3DTSS_MAGFILTER, D3DTEXF_LINEAR}, {D3DTSS_MIPFILTER, D3DTEXF_LINEAR}};
    constexpr int kSet = sizeof(set) / sizeof(set[0]);
    DWORD was[kSet] {}, next = 0, src = 0, dst = 0, shader = 0;
    for (int i = 0; i < kSet; ++i) { dev->GetTextureStageState(0, set[i].what, &was[i]); dev->SetTextureStageState(0, set[i].what, set[i].want); }
    dev->GetTextureStageState(1, D3DTSS_COLOROP, &next); dev->SetTextureStageState(1, D3DTSS_COLOROP, D3DTOP_DISABLE);
    dev->GetRenderState(D3DRS_SRCBLEND, &src); dev->GetRenderState(D3DRS_DESTBLEND, &dst); dev->GetVertexShader(&shader);
    dev->SetRenderState(D3DRS_SRCBLEND, D3DBLEND_ONE); dev->SetRenderState(D3DRS_DESTBLEND, D3DBLEND_INVSRCALPHA);      // (as the pictures were made: their own colours, on any ground)
    dev->SetVertexShader(D3DFVF_XYZRHW | D3DFVF_DIFFUSE | D3DFVF_TEX1);
    float const t = static_cast<float>(now % 3600000u) / 1000.0f;
    if (icons) draw_lids(dev, viewport);
    for (int i = 0; i < count && i < kMaxRings; ++i) {
        Ring const& ring = g_rings[i];
        Position c {};
        if (icons) {
            if (ring.active && ring.mode == 7 && where_is(ring, c)) draw_icon(dev, c, ring, viewport);
            if (ring.active && ring.mode == 8 && where_is(ring, c)) draw_field(dev, c, ring, viewport, t);
            if (ring.active && ring.mode == 9 && where_is(ring, c)) draw_holo(dev, c, ring, viewport, t);
            if (ring.active && ring.mode == 11 && where_is(ring, c)) draw_shield(dev, c, ring, viewport, t);
            if (ring.active && ring.mode == 17 && where_is(ring, c)) { if (ring.kind == 69) draw_toss(dev, c, ring, viewport, t); else if (ring.kind == 70) draw_pyre(dev, c, ring, viewport); else if (ring.kind == 71) draw_sparks(dev, c, ring, viewport, t); else if (ring.kind == 72) draw_stun(dev, c, ring, viewport, t); else if (ring.kind == 73) draw_spell(dev, c, ring, viewport); else if (ring.kind == 74) draw_blind(dev, c, ring, viewport); else if (ring.kind == 81) draw_iced(dev, c, ring, viewport, t); else if (ring.kind >= 75) draw_hold(dev, c, ring, viewport, t); else draw_pets(dev, c, ring, viewport, t); }
            if (ring.active && ring.mode == 15 && where_is(ring, c)) draw_motes(dev, c, ring, viewport, t);
            if (ring.active && ring.mode == 14 && where_is(ring, c)) draw_clocks(dev, c, ring, viewport, t);
            if (ring.active && ring.mode == 13 && where_is(ring, c)) draw_beast(dev, c, ring, viewport, t);
            if (ring.active && ring.mode == 12 && where_is(ring, c)) { if (ring.kind == 20) draw_images(dev, c, ring, viewport, t); else draw_outlines(dev, c, ring, viewport, t); }
            if (ring.active && ring.mode == 10 && where_is(ring, c)) draw_sign(dev, c, ring, viewport, t);
            if (ring.active && ring.mode == 19 && ring.kind == 9 && where_is(ring, c)) draw_halves(dev, c, ring, viewport);
            if (ring.active && ring.mode == 19 && ring.kind != 12 && where_is(ring, c)) draw_ash(dev, c, ring, viewport, t);
            if (ring.active && ring.mode == 18 && where_is(ring, c)) draw_words(dev, c, ring, viewport, t);
            continue;
        }
        if (ring.active && ring.mode && ring.mode < 6 && ring.frames > 1 && where_is(ring, c)) draw_theme(dev, ring, c, viewport, t + (ring.index % 7) * 0.37f);
    }
    dev->SetTexture(0, nullptr);
    for (int i = 0; i < kSet; ++i) dev->SetTextureStageState(0, set[i].what, was[i]);
    dev->SetTextureStageState(1, D3DTSS_COLOROP, next);
    dev->SetRenderState(D3DRS_SRCBLEND, src); dev->SetRenderState(D3DRS_DESTBLEND, dst); dev->SetVertexShader(shader);
}

void draw_all_rings() {
    if (!d3d_device_) {
        return;
    }

    take();
    int const count = g_ring_count;
    static int quiet = 0; if (count > 0) quiet = 0; else { g_solo.n = 0; g_skin.clear(); if (++quiet > 90) { if (g_solo.on) solo_stop(); if (g_floor_at) { floor_drop(); g_floor_at = 0; } if (g_lid_at) lid_drop(); } }
    if (count <= 0) {
        return;
    }

    D3DVIEWPORT8 viewport {};
    if (dev_GetViewport(&viewport) < 0 || viewport.Width == 0 || viewport.Height == 0) {
        return;
    }

    if (!refresh_projection_matrices()) {
        return;
    }

    if (!begin_draw_state()) {
        return;
    }

    batch_vertex_count_ = 0;

    // (5) GetTickCount only moves every 16 ms or so, as long as a frame: some frames then stand still and others jump. This one is even
    LARGE_INTEGER counted {}, each {};
    QueryPerformanceCounter(&counted);
    QueryPerformanceFrequency(&each);
    DWORD const tick_count = each.QuadPart > 0 ? static_cast<DWORD>(counted.QuadPart / each.QuadPart * 1000 + counted.QuadPart % each.QuadPart * 1000 / each.QuadPart) : GetTickCount();
    ++g_frame;
    g_loads = 0;
#ifdef BENCH_CLOCK
    if (g_bench_clock) *const_cast<DWORD*>(&tick_count) = g_bench_clock;
    g_loads = -500;
#endif

    // drawing this way empties the game's first vertex stream: put back afterwards
    IDirect3DDevice8* const whole = reinterpret_cast<IDirect3DDevice8*>(g_device);
    IDirect3DVertexBuffer8* stream = nullptr;
    UINT stride = 0;
    bool const had_stream = SUCCEEDED(whole->GetStreamSource(0, &stream, &stride));
    cut_images(whole, count, viewport, tick_count); halves_done(whole, viewport); feel_floors(whole, count, viewport, tick_count); solo_next(whole, count, tick_count);

    // the shadows first: they darken, where the rings add light. Their colour is the corners' own, whatever the game last mixed
    static D3DTEXTURESTAGESTATETYPE const stage[4] = {D3DTSS_COLOROP, D3DTSS_COLORARG2, D3DTSS_ALPHAOP, D3DTSS_ALPHAARG2};
    static DWORD const plain[4] = {D3DTOP_SELECTARG2, D3DTA_DIFFUSE, D3DTOP_SELECTARG2, D3DTA_DIFFUSE};
    DWORD was[4] {}, was_next = 0;
    g_shading = true;
    for (int i = 0; i < 4; ++i) { whole->GetTextureStageState(0, stage[i], &was[i]); whole->SetTextureStageState(0, stage[i], plain[i]); }
    whole->GetTextureStageState(1, D3DTSS_COLOROP, &was_next);
    whole->SetTextureStageState(1, D3DTSS_COLOROP, D3DTOP_DISABLE);
    dev_SetRenderState(D3DRS_DESTBLEND, D3DBLEND_INVSRCALPHA);
    for (int i = 0; i < count && i < kMaxRings; ++i) {
        Ring const& ring = g_rings[i];
        Position centre {};
        if (!ring.active || !ring.shadow || ring.radius <= 0.0f || !live_position(ring.index, centre, nullptr, true)) continue;
        draw_shadow(centre, ring.radius, ring.strength, viewport);
    }
    flush_batch();
    g_shading = false;
    for (int i = 0; i < 4; ++i) whole->SetTextureStageState(0, stage[i], was[i]);
    whole->SetTextureStageState(1, D3DTSS_COLOROP, was_next);
    dev_SetRenderState(D3DRS_DESTBLEND, D3DBLEND_ONE);
    for (int i = 0; i < count && i < kMaxRings; ++i) {               // and a thin line of light round them
        Ring const& ring = g_rings[i];
        Position centre {};
        if (!ring.active || !ring.shadow || (ring.color >> 24) == 0 || ring.radius <= 0.0f || !live_position(ring.index, centre, nullptr, true)) continue;
        g_fade_span = 0.0f;
        float const beat = 0.75f + 0.25f * std::sin(static_cast<float>(tick_count % 2400u) / 2400.0f * kTwoPi);
        draw_ground_ring(centre, ring.radius * 0.86f, ring.radius * 0.03f, viewport, scale_alpha(ring.color, beat));
    }
    flush_batch();
    draw_themes(whole, count, viewport, tick_count, false);
    for (int i = 0; i < count && i < kMaxRings; ++i) {               // the line round a themed one, in its owner's colour
        Ring const& ring = g_rings[i];
        Position centre {};
        if (!ring.active || !ring.mode || ring.mode > 5 || (ring.color >> 24) == 0 || !where_is(ring, centre)) continue;
        g_fade_span = 0.0f;
        if (ring.mode == 5) { draw_strip_line(centre, ring, viewport); continue; }
        if (ring.upright) { draw_seal_line(centre, ring, viewport); continue; }
        around(centre, ring.radius, viewport);
        draw_ground_ring(centre, ring.radius, std::fmax(0.05f, ring.radius * 0.025f), viewport, ring.color);
        g_around.on = false;
    }

    for (int i = 0; i < count && i < kMaxRings; ++i) {
        Ring const& ring = g_rings[i];
        if (!ring.active || ring.shadow || ring.mode || ring.radius <= 0.0f) {
            continue;
        }

        Position centre {};
        Ring& live = g_rings[i];
        float heading = live.heading;
        if (live_position(ring.index, centre, &heading)) {
            live.heading = heading;
            live.has_heading = true;
        } else {
            centre = smooth_ring_position(ring.index, ring.centre);
        }

        const bool marked = live.has_heading;
        // FFXI's third ground coordinate increases southward, so a heading taken
        // from the game mirrors across the east/west axis in our (east, north)
        // ring space. Negating it corrects north/south and leaves east/west alone.
        const float aim = -live.heading;

        // Shallow pulse; one cycle every few seconds.
        const float phase = static_cast<float>(tick_count % kPulsePeriodMs)
            / static_cast<float>(kPulsePeriodMs);
        const float pulse = 1.0f - kPulseDepth * 0.5f
            * (1.0f - std::cos(phase * kTwoPi));

        {
            const Position hub {centre.east, centre.north, centre.height - kGroundClearance};
            float hx = 0.0f;
            float hy = 0.0f;
            float hrhw = 1.0f;
            if (world_to_screen(hub, viewport, hx, hy, hrhw) && hrhw > 0.0f) {
                g_fade_hub = 1.0f / hrhw;
                g_fade_span = ring.radius;
            } else {
                g_fade_span = 0.0f;
            }
        }

        around(centre, ring.radius, viewport);
        const DWORD bright = scale_alpha(ring.color, 0.95f * pulse);
        const DWORD soft = scale_alpha(ring.color, 0.55f * pulse);

        // Glow sits in the channel between the two rings, not on the bright one.
        const float band_inner = ring.radius * kInnerScale;
        const float band_outer = ring.radius;
        const float band_mid = (band_inner + band_outer) * 0.5f;
        draw_ground_ring(centre, band_mid, (band_outer - band_inner) * kGlowBand,
            viewport, scale_alpha(ring.color, kGlowAlpha * pulse));
        draw_ground_ring(centre, ring.radius, ring.radius * kMainBand, viewport, bright);
        draw_ground_ring(centre, ring.radius * kInnerScale, ring.radius * kInnerBand,
            viewport, soft);

        if (marked) {
            draw_facing_arrow(centre, ring.radius, aim, viewport, bright);
            draw_ring_marker(centre, ring.radius, aim + 1.57079632679f, aim, viewport, bright);
            draw_ring_marker(centre, ring.radius, aim - 1.57079632679f, aim, viewport, bright);
        }
        g_around.on = false;
    }

    flush_batch();
    bool still = false;
    for (int i = 0; i < count && i < kMaxRings; ++i) still = still || (g_rings[i].active && g_rings[i].mode > 5);
    if (still) {                                                       // (6) the indicators: in their own colours, not as light
        DWORD src = 0, dst = 0;
        whole->GetRenderState(D3DRS_SRCBLEND, &src); whole->GetRenderState(D3DRS_DESTBLEND, &dst);
        dev_SetRenderState(D3DRS_SRCBLEND, D3DBLEND_SRCALPHA); dev_SetRenderState(D3DRS_DESTBLEND, D3DBLEND_INVSRCALPHA);
        for (int i = 0; i < count && i < kMaxRings; ++i) {
            Position centre {};
            if (g_rings[i].active && g_rings[i].mode == 6 && where_is(g_rings[i], centre)) { g_fade_span = 0.0f; draw_arc(centre, g_rings[i], viewport); }
        }
        flush_batch();
        dev_SetRenderState(D3DRS_SRCBLEND, src); dev_SetRenderState(D3DRS_DESTBLEND, dst);
        draw_themes(whole, count, viewport, tick_count, true);
    }
    if (had_stream) whole->SetStreamSource(0, stream, stride);
    if (stream) stream->Release();
    end_draw_state();
    g_samples_fresh = false;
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

// Called from inside draw_scene, depth buffer still bound.
// ---- a look at how the game draws one frame, once, when asked for (watch): every call it makes to draw something, where in the game that came from, and
// which characters it was busy with then (their places in memory turn up on the stack). Written to a file. Nothing of the game is changed: the device's four
// drawing functions are led past here for that one frame, and put back
struct Seen { unsigned char fn, own; unsigned short prims, stride; DWORD shader, tex, vb, first[3]; float at[3]; DWORD chain[12]; unsigned char on[8]; short off[8]; unsigned char in[8]; };
struct Watch {
    int state = 0, n = 0, actors = 0; char path[260] {}; DWORD index[8] {}, entity[8] {}, display[8] {}; Seen* seen = nullptr; void* was[4] {}; void** table = nullptr; std::uintptr_t game = 0, size = 0; bool ours = false; DWORD cost = 0;
    struct Known { DWORD v; unsigned char who[2]; } known[4096] {};     // (what's been looked at already: which of them it leads to)
} g_watch;
constexpr int kSeen = 6000;
void watch_note(IDirect3DDevice8* dev, int fn, UINT prims, UINT stride, void const* data) {
    Watch& w = g_watch; if (w.state != 2 || w.ours || w.n >= kSeen || !w.seen) return;
    Seen& q = w.seen[w.n++]; std::memset(&q, 0, sizeof(q)); q.fn = static_cast<unsigned char>(fn); q.own = w.ours; q.prims = static_cast<unsigned short>(prims > 65535 ? 65535 : prims); q.stride = static_cast<unsigned short>(stride);
    dev->GetVertexShader(&q.shader); IDirect3DBaseTexture8* t = nullptr; if (SUCCEEDED(dev->GetTexture(0, &t)) && t) { q.tex = reinterpret_cast<DWORD>(t); t->Release(); }
    IDirect3DVertexBuffer8* v = nullptr; UINT st = 0; if (!data && SUCCEEDED(dev->GetStreamSource(0, &v, &st)) && v) { q.vb = reinterpret_cast<DWORD>(v); q.stride = static_cast<unsigned short>(st); v->Release(); }
    if (data) std::memcpy(q.first, data, 12);
    D3DMATRIX m; if (SUCCEEDED(dev->GetTransform(D3DTS_WORLD, &m))) { q.at[0] = m.m[3][0]; q.at[1] = m.m[3][1]; q.at[2] = m.m[3][2]; }
    DWORD const* sp = static_cast<DWORD const*>(__builtin_frame_address(0)); DWORD const top = __readfsdword(4); int chain = 0;
    for (int i = 0; i < 1500 && reinterpret_cast<DWORD>(sp + i) + 4 <= top; ++i) {
        DWORD const x = sp[i];
        if (chain < 12 && x > w.game + 0x1000 && x < w.game + w.size) {   // (after a call? the byte five, two, three or six before)
            unsigned char const* const c = reinterpret_cast<unsigned char const*>(x); if (c[-5] == 0xE8 || (c[-2] == 0xFF && (c[-1] & 0x38) == 0x10) || (c[-3] == 0xFF && (c[-2] & 0x38) == 0x10) || (c[-6] == 0xFF && (c[-5] & 0x38) == 0x10)) q.chain[chain++] = x - static_cast<DWORD>(w.game);
        }
        if (x < 0x10000 || (x & 3)) continue;
        for (int a = 0; a < w.actors; ++a) if (!q.on[a] && ((x == w.entity[a]) || (x >= w.display[a] && x < w.display[a] + 16 && w.display[a]))) { q.on[a] = x == w.entity[a] ? 1 : 2; q.off[a] = static_cast<short>(i); }
        Watch::Known& k = w.known[(x >> 2) * 2654435761u >> 20];
        if (k.v != x) {                                                 // (one step on: does it point at something that points at them?)
            k.v = x; k.who[0] = k.who[1] = 0;
            if (span_readable(x, 256)) { DWORD const* const p = reinterpret_cast<DWORD const*>(x); for (int j = 0; j < 64; ++j) for (int a = 0; a < w.actors; ++a) { if (p[j] == w.entity[a]) k.who[0] |= 1 << a; if (w.display[a] && p[j] == w.display[a]) k.who[1] |= 1 << a; } }
        }
        for (int a = 0; a < w.actors; ++a) if ((k.who[0] | k.who[1]) >> a & 1 && !q.in[a]) q.in[a] = static_cast<unsigned char>(i < 254 ? i + 1 : 255);
    }
}
HRESULT __stdcall watch_dp(IDirect3DDevice8* d, D3DPRIMITIVETYPE t, UINT a, UINT c) { watch_note(d, 0, c, 0, nullptr); return reinterpret_cast<HRESULT(__stdcall*)(IDirect3DDevice8*, D3DPRIMITIVETYPE, UINT, UINT)>(g_watch.was[0])(d, t, a, c); }
HRESULT __stdcall watch_dip(IDirect3DDevice8* d, D3DPRIMITIVETYPE t, UINT a, UINT b, UINT s2, UINT c) { watch_note(d, 1, c, 0, nullptr); return reinterpret_cast<HRESULT(__stdcall*)(IDirect3DDevice8*, D3DPRIMITIVETYPE, UINT, UINT, UINT, UINT)>(g_watch.was[1])(d, t, a, b, s2, c); }
HRESULT __stdcall watch_dpup(IDirect3DDevice8* d, D3DPRIMITIVETYPE t, UINT c, void const* v, UINT st) { watch_note(d, 2, c, st, v); return reinterpret_cast<HRESULT(__stdcall*)(IDirect3DDevice8*, D3DPRIMITIVETYPE, UINT, void const*, UINT)>(g_watch.was[2])(d, t, c, v, st); }
HRESULT __stdcall watch_dipup(IDirect3DDevice8* d, D3DPRIMITIVETYPE t, UINT a, UINT b, UINT c, void const* i, D3DFORMAT f, void const* v, UINT st) { watch_note(d, 3, c, st, v); return reinterpret_cast<HRESULT(__stdcall*)(IDirect3DDevice8*, D3DPRIMITIVETYPE, UINT, UINT, UINT, void const*, D3DFORMAT, void const*, UINT)>(g_watch.was[3])(d, t, a, b, c, i, f, v, st); }
void* const kWatchFn[4] = {reinterpret_cast<void*>(&watch_dp), reinterpret_cast<void*>(&watch_dip), reinterpret_cast<void*>(&watch_dpup), reinterpret_cast<void*>(&watch_dipup)};
constexpr int kWatchSlot = 70;                                          // DrawPrimitive, DrawIndexedPrimitive, DrawPrimitiveUP, DrawIndexedPrimitiveUP
bool watch_lead(bool in) {
    Watch& w = g_watch; DWORD old = 0; if (!w.table || !VirtualProtect(w.table + kWatchSlot, 16, PAGE_EXECUTE_READWRITE, &old)) return false;
    bool good = true;
    for (int i = 0; i < 4; ++i) { if (in) { w.was[i] = w.table[kWatchSlot + i]; w.table[kWatchSlot + i] = kWatchFn[i]; } else if (w.table[kWatchSlot + i] == kWatchFn[i]) w.table[kWatchSlot + i] = w.was[i]; else good = false; }
    VirtualProtect(w.table + kWatchSlot, 16, old, &old); return good;
}
void watch_stop() { Watch& w = g_watch; if (w.state == 2) watch_lead(false); w.state = 0; if (w.seen) HeapFree(GetProcessHeap(), 0, w.seen); w.seen = nullptr; }
void watch_step(IDirect3DDevice8* dev) {                                // once a frame, when the game has drawn it
    Watch& w = g_watch;
    if (w.state == 1) {
        module_range("FFXiMain.dll", w.game, w.size);
        w.actors = 0; std::uintptr_t const base = entity_array();
        for (int i = 0; i < 8 && w.index[i]; ++i) { std::uintptr_t const slot = base + w.index[i] * 4; DWORD e = 0, d = 0; if (base && span_readable(slot, 4)) e = *reinterpret_cast<DWORD const*>(slot); if (e && span_readable(e + kEntityDisplayPtr, 4)) d = *reinterpret_cast<DWORD const*>(e + kEntityDisplayPtr); w.entity[i] = e ? e : 0xDEADBEE1u; w.display[i] = d; w.actors = i + 1; }
        w.seen = static_cast<Seen*>(HeapAlloc(GetProcessHeap(), HEAP_ZERO_MEMORY, sizeof(Seen) * kSeen)); w.n = 0; for (auto& k : w.known) k = {};
        w.table = *reinterpret_cast<void***>(dev); w.cost = GetTickCount();
        w.state = w.seen && w.actors && watch_lead(true) ? 2 : 4; return;
    }
    if (w.state != 2) return;
    bool const good = watch_lead(false); w.cost = GetTickCount() - w.cost; w.state = 4;
    HANDLE const f = CreateFileA(w.path, GENERIC_WRITE, 0, nullptr, CREATE_ALWAYS, 0, nullptr);
    if (f != INVALID_HANDLE_VALUE) {
        char b[700]; DWORD got = 0; int l = std::snprintf(b, sizeof(b), "draws %d, put back %d, %lu ms, game %08lX size %lX\r\n", w.n, good, w.cost, static_cast<DWORD>(w.game), static_cast<DWORD>(w.size)); WriteFile(f, b, l, &got, nullptr);
        for (int a = 0; a < w.actors; ++a) { Position p {}; live_position(w.index[a], p, nullptr); l = std::snprintf(b, sizeof(b), "actor %d index %lu entity %08lX display %08lX at %.3f %.3f %.3f\r\n", a, w.index[a], w.entity[a], w.display[a], p.east, p.height, p.north); WriteFile(f, b, l, &got, nullptr); }
        for (int i = 0; i < w.n; ++i) {
            Seen const& q = w.seen[i]; float v[3]; std::memcpy(v, q.first, 12);
            l = std::snprintf(b, sizeof(b), "%d f%d%s p%u s%u sh%lX t%lX vb%lX w %.2f %.2f %.2f v %.2f %.2f %.2f |", i, q.fn, q.own ? " own" : "", q.prims, q.stride, q.shader, q.tex, q.vb, q.at[0], q.at[1], q.at[2], v[0], v[1], v[2]);
            for (int a = 0; a < w.actors; ++a) if (q.on[a]) l += std::snprintf(b + l, sizeof(b) - l, " %c%d@%d", q.on[a] == 1 ? 'E' : 'D', a, q.off[a]);
            l += std::snprintf(b + l, sizeof(b) - l, " |"); for (int a = 0; a < w.actors; ++a) if (q.in[a]) l += std::snprintf(b + l, sizeof(b) - l, " %d@%d", a, q.in[a] - 1);
            l += std::snprintf(b + l, sizeof(b) - l, " |"); for (DWORD c : q.chain) if (c) l += std::snprintf(b + l, sizeof(b) - l, " %lX", c);
            l += std::snprintf(b + l, sizeof(b) - l, "\r\n"); WriteFile(f, b, l, &got, nullptr);
        }
        CloseHandle(f); w.state = 3;
    }
    HeapFree(GetProcessHeap(), 0, w.seen); w.seen = nullptr;
}
void SCENEHOOK_ALIGN_STACK __cdecl scene_draw(void* user, void* renderer, void* device) {
    (void)user;
    (void)device;

    g_renderer = reinterpret_cast<std::uintptr_t>(renderer);

    acquire_device(g_renderer);
    if (g_watch.state == 1) solo_stop();
    g_watch_on = g_watch.state == 1 || g_watch.state == 2;
    if (g_device && g_watch.state) watch_step(reinterpret_cast<IDirect3DDevice8*>(g_device));
    g_watch.ours = true; draw_all_rings(); g_watch.ours = false;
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

// The patch is shared and is never removed. The slot is released in DllMain.
bool remove_hook() {
    scenehook_set_enabled(g_bus, g_bus_slot, false);
    for (int i = 0; g_bus && i < 50 && InterlockedCompareExchange(&g_bus->in_flight, 0, 0) != 0; ++i) Sleep(1);      // (one being drawn is let finish)
    w_ring_count = 0;
    hand_over();
    std::snprintf(g_status, sizeof(g_status), "stopped");
    return true;
}

int __cdecl lua_start(lua_State* L) {
    install_hook();
    g_lua.pushstring(L, g_status);
    return 1;
}

int __cdecl lua_stop(lua_State* L) {
    remove_hook();
    for (Spell& q : g_spells) q.drop();
    watch_stop(); solo_stop(); floor_drop(); lid_drop(); faces_stop(); map_stop(); g_skin.drop(); g_images.drop(); g_images.state = 0; g_past.drop(); g_teach.drop(); g_teach.state = 0; for (Clip& k : g_clips) k.drop(); for (Clip& k : g_own) k.drop(); for (Beast& b : g_beasts) b.drop();
    for (Picture& p : g_pictures) { if (p.tex) p.tex->Release(); p = Picture {}; }
    g_gdiplus.stop();
    g_lua.pushstring(L, g_status);
    return 1;
}

int __cdecl lua_objects(lua_State* L) {
    g_object_mode = (g_object_mode + 1) % 3;

    static char const* const names[] = {
        "objects: display position",
        "objects: no ring",
        "objects: nameplate base",
    };

    g_lua.pushstring(L, names[g_object_mode]);
    return 1;
}

int __cdecl lua_status(lua_State* L) {
    char bus[224] {};
    scenehook_describe(g_bus, g_bus_slot, bus, sizeof(bus));

    char report[384] {};
    std::snprintf(report, sizeof(report), "%s, drawing %d ring(s) | %s",
        g_status, g_ring_count, bus);
    g_lua.pushstring(L, report);
    return 1;
}

// done(how much shows through hills 0-1): the rings are all there: from the next scene on these are drawn
int __cdecl lua_done(lua_State* L) {
    float const v = g_lua.gettop(L) >= 1 ? static_cast<float>(g_lua.tonumber(L, 1)) : 0.0f;
    g_through = v >= 0.0f && v <= 1.0f ? v : 0.0f;
    hand_over();
    return 0;
}

int __cdecl lua_clear(lua_State* L) {
    w_ring_count = 0;
    for (int i = 0; i < kMaxRings; ++i) {
        w_rings[i].active = false;
    }

    (void)L;
    return 0;
}

int __cdecl lua_add(lua_State* L) {
    if (g_lua.gettop(L) < 6) {
        return 0;
    }

    int const slot = w_ring_count;
    if (slot >= kMaxRings) {
        return 0;
    }

    Ring ring {};
    ring.index = static_cast<DWORD>(g_lua.tonumber(L, 1));
    ring.centre.east = static_cast<float>(g_lua.tonumber(L, 2));
    ring.centre.north = static_cast<float>(g_lua.tonumber(L, 3));
    ring.centre.height = static_cast<float>(g_lua.tonumber(L, 4));
    ring.radius = static_cast<float>(g_lua.tonumber(L, 5));
    ring.color = static_cast<DWORD>(g_lua.tonumber(L, 6));
    ring.active = true;
    w_fresh = true;

    w_rings[slot] = ring;
    w_ring_count = slot + 1;
    return 0;
}

// shadow(index, radius, strength 0-1, colour of the thin line round it or 0)
int __cdecl lua_shadow(lua_State* L) {
    int const slot = w_ring_count;
    if (g_lua.gettop(L) < 4 || slot >= kMaxRings - 4) {               // (always room left for the target's own)
        return 0;
    }
    Ring ring {};
    ring.index = static_cast<DWORD>(g_lua.tonumber(L, 1));
    ring.radius = std::fmax(0.3f, std::fmin(20.0f, static_cast<float>(g_lua.tonumber(L, 2))));
    ring.strength = std::fmax(0.0f, std::fmin(1.0f, static_cast<float>(g_lua.tonumber(L, 3))));
    ring.color = static_cast<DWORD>(g_lua.tonumber(L, 4));
    ring.active = ring.shadow = std::isfinite(ring.radius) && std::isfinite(ring.strength);
    w_rings[slot] = ring;
    w_ring_count = slot + 1;
    return 0;
}

// theme(index, radius, strength, colour of its line or 0, mode 1 flat / 2 standing / 3 flat with standing ones / 4 a standing one laid flat / 5 a strip on the floor before a door (radius: half its width, height: how deep, x y z: its middle), folder, pictures, u0, v0, u1, v1, height, turning,
//       and for a seal on a door: how high its middle is, x, y, z, and the way the door faces if that's known). A seal with no pictures (0) is only its line
int __cdecl lua_theme(lua_State* L) {
    int const slot = w_ring_count;
    if (g_lua.gettop(L) < 13 || slot >= kMaxRings) return 0;
    auto num = [&](int at, float lo, float hi) { float const v = static_cast<float>(g_lua.tonumber(L, at)); return v >= lo && v <= hi ? v : v > hi ? hi : lo; };
    Ring ring {};
    ring.index = static_cast<DWORD>(g_lua.tonumber(L, 1));
    ring.radius = num(2, 0.3f, 20); ring.strength = num(3, 0, 3);
    ring.color = static_cast<DWORD>(g_lua.tonumber(L, 4));
    ring.mode = static_cast<int>(num(5, 1, 5)); ring.frames = static_cast<int>(num(7, 0, 60));
    char const* const file = g_lua.tolstring(L, 6, nullptr);
    if (g_lua.gettop(L) >= 17) {
        ring.upright = true;
        ring.lift = num(14, 0, 20);
        if (g_lua.gettop(L) >= 18) ring.face = num(18, -360, 1000);
        ring.centre.east = static_cast<float>(g_lua.tonumber(L, 15)); ring.centre.north = static_cast<float>(g_lua.tonumber(L, 16)); ring.centre.height = static_cast<float>(g_lua.tonumber(L, 17));
    }
    if (ring.mode == 5 && ring.face > 999) return 0;
    if (!file || std::strlen(file) >= sizeof(ring.file) || (ring.frames < 2 && !ring.upright)) return 0;
    std::strcpy(ring.file, file);
    ring.u0 = num(8, 0, 1); ring.v0 = num(9, 0, 1); ring.u1 = num(10, 0, 1); ring.v1 = num(11, 0, 1);
    ring.tall = num(12, 0.1f, 8); ring.spin = num(13, -5, 5);
    ring.active = true;
    w_rings[slot] = ring;
    w_ring_count = slot + 1;
    return 0;
}

// arc(index, radius, width, from, sweep, colour, seen from the camera 0/1): a part of a circle on the ground (sweep 360: all of it)
int __cdecl lua_arc(lua_State* L) {
    int const slot = w_ring_count;
    if (g_lua.gettop(L) < 7 || slot >= kMaxRings) return 0;
    auto num = [&](int at, float lo, float hi) { float const v = static_cast<float>(g_lua.tonumber(L, at)); return v >= lo && v <= hi ? v : v > hi ? hi : lo; };
    Ring ring {};
    ring.index = static_cast<DWORD>(g_lua.tonumber(L, 1));
    ring.mode = 6; ring.radius = num(2, 0.1f, 40); ring.tall = num(3, 0.01f, 5); ring.from = num(4, -720, 720); ring.sweep = num(5, -360, 360);
    ring.color = static_cast<DWORD>(g_lua.tonumber(L, 6)); ring.seen = g_lua.tonumber(L, 7) > 0;
    ring.active = true;
    w_rings[slot] = ring;
    w_ring_count = slot + 1;
    return 0;
}
// icon(index, picture, height, how far from the middle, angle, strength 0-1, seen from the camera 0/1): a still picture on the ground, the right way up for the camera (2: along the ring instead; 3: that, and the angle counts from where they face)
int __cdecl lua_icon(lua_State* L) {
    int const slot = w_ring_count;
    if (g_lua.gettop(L) < 7 || slot >= kMaxRings) return 0;
    auto num = [&](int at, float lo, float hi) { float const v = static_cast<float>(g_lua.tonumber(L, at)); return v >= lo && v <= hi ? v : v > hi ? hi : lo; };
    Ring ring {};
    ring.index = static_cast<DWORD>(g_lua.tonumber(L, 1));
    char const* const file = g_lua.tolstring(L, 2, nullptr);
    if (!file || std::strlen(file) >= sizeof(ring.file)) return 0;
    std::strcpy(ring.file, file);
    ring.mode = 7; ring.tall = num(3, 0.05f, 10); ring.out = num(4, 0, 40); ring.from = num(5, -720, 720); ring.strength = num(6, 0, 1); ring.seen = g_lua.tonumber(L, 7) > 0; ring.along = g_lua.tonumber(L, 7) > 1; ring.faces = g_lua.tonumber(L, 7) > 2;
    if (ring.along) ring.seen = !ring.faces;
    ring.active = true;
    w_rings[slot] = ring;
    w_ring_count = slot + 1;
    return 0;
}

// field(index, radius, height, colour, picture of the number, its height, the other pictures' folder, how far it's up 0-1.2, seconds it's been there, part of the rim lit 0-1, strength 0-1)
int __cdecl lua_field(lua_State* L) {
    int const slot = w_ring_count;
    if (g_lua.gettop(L) < 11 || slot >= kMaxRings) return 0;
    auto num = [&](int at, float lo, float hi) { float const v = static_cast<float>(g_lua.tonumber(L, at)); return v >= lo && v <= hi ? v : v > hi ? hi : lo; };
    Ring ring {};
    ring.index = static_cast<DWORD>(g_lua.tonumber(L, 1));
    char const* const file = g_lua.tolstring(L, 5, nullptr);
    if (!file || std::strlen(file) >= sizeof(ring.file)) return 0;
    std::strcpy(ring.file, file);
    char const* const more = g_lua.tolstring(L, 7, nullptr);
    if (!more || std::strlen(more) >= sizeof(ring.more)) return 0;
    std::strcpy(ring.more, more);
    ring.mode = 8; ring.radius = num(2, 0.2f, 20); ring.tall = num(3, 0.1f, 10); ring.color = static_cast<DWORD>(g_lua.tonumber(L, 4)); ring.spin = num(6, 0.02f, 5);
    ring.out = num(8, 0, 1.2f); ring.lift = num(9, 0, 1000); ring.sweep = num(10, 0, 1); ring.strength = num(11, 0, 1);
    ring.active = true;
    w_rings[slot] = ring;
    w_ring_count = slot + 1;
    return 0;
}

// holo(index, kind 1-8, radius, height, how far it's up 0-1.2, seconds it's been there, part 0-1, strength 0-1, from, sweep in degrees from north, extra, extra 2, folder, up to four colours)
int __cdecl lua_holo(lua_State* L) {
    int const slot = w_ring_count, top = g_lua.gettop(L);
    if (top < 14 || slot >= kMaxRings) return 0;
    auto num = [&](int at, float lo, float hi) { float const v = static_cast<float>(g_lua.tonumber(L, at)); return v >= lo && v <= hi ? v : v > hi ? hi : lo; };
    Ring ring {};
    ring.index = static_cast<DWORD>(g_lua.tonumber(L, 1));
    ring.mode = 9; ring.kind = static_cast<int>(num(2, 1, 11)); ring.radius = num(3, 0.2f, 50); ring.tall = num(4, 0.1f, 30); ring.out = num(5, 0, 1.2f); ring.lift = num(6, 0, 1000);
    ring.part = num(7, 0, 1); ring.strength = num(8, 0, 1); ring.from = num(9, -720, 720); ring.sweep = num(10, -360, 360); ring.extra = num(11, 0, 1); ring.extra2 = num(12, 0, 1);
    char const* const more = g_lua.tolstring(L, 13, nullptr);
    if (!more || std::strlen(more) >= sizeof(ring.more)) return 0;
    std::strcpy(ring.more, more);
    for (int i = 14; i <= top && ring.cols < 4; ++i) ring.col[ring.cols++] = static_cast<DWORD>(g_lua.tonumber(L, i));
    ring.active = true;
    w_rings[slot] = ring;
    w_ring_count = slot + 1;
    return 0;
}
// skin(index, what 1-29, how much 0-1, how far it has come 0-1, seconds it's been there, how fast, the folder, a picture for the ones that use one, up to four colours): on the body itself. -> how many pieces were done since last asked, or 'no'
int __cdecl lua_skin(lua_State* L) {
    int const slot = w_ring_count, top = g_lua.gettop(L);
    if (top == 0) { if (g_skin.bad) g_lua.pushstring(L, "no"); else { char b[24]; std::snprintf(b, sizeof(b), "%lu", g_skin.pieces); g_lua.pushstring(L, b); } g_skin.pieces = 0; return 1; }
    if (top < 8 || slot >= kMaxRings) return 0;
    auto num = [&](int at, float lo, float hi) { float const v = static_cast<float>(g_lua.tonumber(L, at)); return v >= lo && v <= hi ? v : v > hi ? hi : lo; };
    Ring ring {}; ring.index = static_cast<DWORD>(g_lua.tonumber(L, 1)); ring.mode = 16; ring.kind = static_cast<int>(num(2, 1, 30)); ring.strength = num(3, 0, 1); ring.out = num(4, 0, 1); ring.lift = num(5, 0, 1000); ring.spin = num(6, 0, 4);
    char const* const more = g_lua.tolstring(L, 7, nullptr); if (!more || std::strlen(more) >= sizeof(ring.more)) return 0; std::strcpy(ring.more, more);
    char const* const file = g_lua.tolstring(L, 8, nullptr); if (file && std::strlen(file) < sizeof(ring.file)) std::strcpy(ring.file, file);
    for (int i = 9; i <= top && ring.cols < 4; ++i) ring.col[ring.cols++] = static_cast<DWORD>(g_lua.tonumber(L, i));
    ring.active = true; w_rings[slot] = ring; w_ring_count = slot + 1; return 0;
}
// shield(index, shape 1-23, picture of its surface, how that moves 0-4, radius, height, how far it's up 0-1.2, seconds it's been there, how much is left 0-1, 1: its light sinks to there,
//        strength 0-1, how cracked 0-1, hit from (degrees from north), how long ago (10: not), how it ends 0-10, turning, how often the picture goes round, how many plates or ribbons (0: as usual), folder, up to four colours)
int __cdecl lua_shield(lua_State* L) {
    int const slot = w_ring_count, top = g_lua.gettop(L);
    if (top < 20 || slot >= kMaxRings) return 0;
    auto num = [&](int at, float lo, float hi) { float const v = static_cast<float>(g_lua.tonumber(L, at)); return v >= lo && v <= hi ? v : v > hi ? hi : lo; };
    Ring ring {};
    ring.index = static_cast<DWORD>(g_lua.tonumber(L, 1));
    ring.mode = 11; ring.kind = static_cast<int>(num(2, 1, 81)); if (ring.kind == 26) ring.mode = 14; if (ring.kind >= 36) ring.mode = 15; if (ring.kind >= 48) ring.mode = 17; if (ring.kind == 20 || ring.kind == 24 || ring.kind == 25) ring.mode = 12; if (ring.kind == 21 || ring.kind == 68) ring.mode = 13; ring.frames = static_cast<int>(num(4, 0, 4));
    ring.radius = num(5, 0.2f, 30); ring.tall = num(6, 0.1f, 30); ring.out = num(7, 0, 1.2f); ring.lift = num(8, 0, 100000); ring.part = num(9, 0, 1); ring.faces = g_lua.tonumber(L, 10) > 0;
    ring.strength = num(11, 0, 1); ring.extra2 = num(12, 0, 1); ring.from = num(13, -720, 720); ring.extra = num(14, 0, 10); ring.sweep = num(15, 0, 10); ring.spin = num(16, -5, 5); ring.u0 = num(17, 0.25f, 12); if (ring.kind >= 48 && ring.u0 >= 10) { ring.u0 -= 10; ring.tinted = true; }
    char const* const file = g_lua.tolstring(L, 3, nullptr);
    if (!file || std::strlen(file) >= sizeof(ring.file)) return 0;
    std::strcpy(ring.file, file);
    ring.color = static_cast<DWORD>(num(18, 0, kMost));
    char const* const more = g_lua.tolstring(L, 19, nullptr);
    if (!more || std::strlen(more) >= sizeof(ring.more)) return 0;
    std::strcpy(ring.more, more);
    ring.put_up = g_put_up; ring.put_side = g_put_side; g_put_up = g_put_side = 0;
    for (int i = 20; i <= top && ring.cols < 4; ++i) ring.col[ring.cols++] = static_cast<DWORD>(g_lua.tonumber(L, i));
    ring.active = true;
    w_rings[slot] = ring;
    w_ring_count = slot + 1;
    return 0;
}
// teach(index, file): keep the next four seconds of them there. teach('stop'). teach() -> how it's going: idle, wait, rec <0-60>, done, or bad <why>
int __cdecl lua_teach(lua_State* L) {
    int const top = g_lua.gettop(L);
    if (top == 1) { g_teach.drop(); g_teach.state = 0; }
    if (top >= 2) {
        char const* const p = g_lua.tolstring(L, 2, nullptr); g_teach.drop(); g_teach.state = 0;
        if (p && std::strlen(p) < sizeof(g_teach.path)) { std::strcpy(g_teach.path, p); g_teach.index = static_cast<DWORD>(g_lua.tonumber(L, 1)); g_teach.frames = 0; g_teach.want = kClipFrames; if (top >= 3) { double const w = g_lua.tonumber(L, 3); if (w >= 8 && w < kClipFrames) g_teach.want = static_cast<int>(w); } g_teach.state = 1; }
    }
    char b[100]; if (g_teach.state == 2) std::snprintf(b, sizeof(b), "rec %d", g_teach.frames); else if (g_teach.state == 4) std::snprintf(b, sizeof(b), "bad %s", g_teach.why);
    g_lua.pushstring(L, g_teach.state == 2 || g_teach.state == 4 ? b : g_teach.state == 1 ? "wait" : g_teach.state == 3 ? "done" : "idle"); return 1;
}
int __cdecl lua_floor(lua_State* L) {
    if (g_lua.gettop(L) >= 1) { char const* const p = g_lua.tolstring(L, 1, nullptr); if (p && std::strlen(p) < sizeof(g_map_want)) std::strcpy(g_map_want, p); map_step(); }
    g_lua.pushstring(L, map_here() ? "known" : g_map_run ? "reading" : g_map_have[0] ? "unknown" : "none"); return 1;
}
// crowd(index, how wide, index, how wide ...): everybody close to those with shadows
int __cdecl lua_crowd(lua_State* L) {
    int const top = g_lua.gettop(L); g_crowd_n = 0; g_crowd_new = true;
    for (int i = 1; i + 1 <= top && g_crowd_n < 24; i += 2) { float const w = static_cast<float>(g_lua.tonumber(L, i + 1)); g_crowd[g_crowd_n++] = {static_cast<DWORD>(g_lua.tonumber(L, i)), w > 0.1f && w < 8 ? w : 0.45f}; }
    return 0;
}
// own(index, standing, fighting, which: 0 or 1): what's shown of you when others are in the way
int __cdecl lua_own(lua_State* L) {
    if (g_lua.gettop(L) < 4) return 0;
    g_own_index = static_cast<DWORD>(g_lua.tonumber(L, 1)); g_own_now = g_lua.tonumber(L, 4) > 0.5 ? 1 : 0;
    for (int i = 0; i < 2; ++i) { char const* p = g_lua.tolstring(L, i + 2, nullptr); if (!p || std::strlen(p) >= sizeof(g_own[i].path)) p = ""; if (std::strcmp(p, g_own[i].path) != 0) { g_own[i].drop(); std::strcpy(g_own[i].path, p); } }
    return 0;
}
// clear(index): is what's shown of them a picture of only them? live, kept (from a moment ago), or none
int __cdecl lua_clear_view(lua_State* L) {
    DWORD const index = static_cast<DWORD>(g_lua.tonumber(L, 1)); bool kept = false;
    if (g_past.mask && g_past.index == index) for (DWORD a : g_past.at) kept = kept || a;
    bool by_itself = false; for (auto const& q : g_crush) if (q.used && q.index == index && q.solo) by_itself = true;
    g_lua.pushstring(L, !crushed(index) ? (by_itself ? "alone" : "live") : kept ? "kept" : "none"); return 1;
}
// watch(file, index, index ...): one frame of the game's drawing, written there. watch() -> 0 nothing, 1 or 2 at it, 3 written, 4 it couldn't
int __cdecl lua_watch(lua_State* L) {
    int const top = g_lua.gettop(L); char const* const p = top >= 2 ? g_lua.tolstring(L, 1, nullptr) : nullptr;
    if (p && std::strlen(p) < sizeof(g_watch.path) && g_watch.state != 2) { std::strcpy(g_watch.path, p); for (int i = 0; i < 8; ++i) g_watch.index[i] = i + 2 <= top ? static_cast<DWORD>(g_lua.tonumber(L, i + 2)) : 0; g_watch.state = 1; }
    char b[2] = {static_cast<char>('0' + g_watch.state), 0}; g_lua.pushstring(L, b); return 1;
}
// clips(file, file, file): the emotes they know, for act 4
int __cdecl lua_clips(lua_State* L) {
    int const top = g_lua.gettop(L);
    for (int i = 0; i < kClips; ++i) { char const* p = i < top ? g_lua.tolstring(L, i + 1, nullptr) : ""; if (!p || std::strlen(p) >= sizeof(g_clips[i].path)) p = ""; if (std::strcmp(p, g_clips[i].path) != 0) { g_clips[i].drop(); std::strcpy(g_clips[i].path, p); } }
    return 0;
}
// images(): can somebody's own picture be shown beside them? 1 yes, -1 no, 0 not tried yet
int __cdecl lua_images(lua_State* L) { g_lua.pushstring(L, g_images.state > 0 ? "yes" : g_images.state < 0 ? "no" : "?"); return 1; }
// sign(index, picture, height, how far toward you, how far to the right, how high, strength 0-1, seconds it's been there, colour, 1: in its own colours)
int __cdecl lua_sign(lua_State* L) {
    int const slot = w_ring_count;
    if (g_lua.gettop(L) < 10 || slot >= kMaxRings) return 0;
    auto num = [&](int at, float lo, float hi) { float const v = static_cast<float>(g_lua.tonumber(L, at)); return v >= lo && v <= hi ? v : v > hi ? hi : lo; };
    Ring ring {};
    ring.index = static_cast<DWORD>(g_lua.tonumber(L, 1));
    char const* const file = g_lua.tolstring(L, 2, nullptr);
    if (!file || std::strlen(file) >= sizeof(ring.file)) return 0;
    std::strcpy(ring.file, file);
    ring.mode = 10; ring.tall = num(3, 0.02f, 10); ring.radius = num(4, -20, 20); ring.from = num(5, -20, 20); ring.out = num(6, 0, 40); ring.strength = num(7, 0, 1); ring.lift = num(8, 0, 1000);
    ring.color = static_cast<DWORD>(g_lua.tonumber(L, 9)); ring.extra = num(10, 0, 1);
    ring.active = true;
    w_rings[slot] = ring;
    w_ring_count = slot + 1;
    return 0;
}

// words(index, letters picture, text, height, how far toward you, how far to the right, how high, strength 0-1, seconds they've been there, colour, 1: they start there instead of their middle being there)
int __cdecl lua_words(lua_State* L) {
    int const slot = w_ring_count;
    if (g_lua.gettop(L) < 11 || slot >= kMaxRings) return 0;
    auto num = [&](int at, float lo, float hi) { float const v = static_cast<float>(g_lua.tonumber(L, at)); return v >= lo && v <= hi ? v : v > hi ? hi : lo; };
    Ring ring {}; ring.index = static_cast<DWORD>(g_lua.tonumber(L, 1));
    char const *const file = g_lua.tolstring(L, 2, nullptr), *const text = g_lua.tolstring(L, 3, nullptr);
    if (!file || !text || std::strlen(file) >= sizeof(ring.file)) return 0;
    std::strcpy(ring.file, file); std::strncpy(ring.more, text, 63); ring.more[63] = 0;
    ring.mode = 18; ring.tall = num(4, 0.02f, 10); ring.radius = num(5, -20, 20); ring.from = num(6, -20, 20); ring.out = num(7, 0, 40); ring.strength = num(8, 0, 1); ring.lift = num(9, 0, 1000);
    ring.color = static_cast<DWORD>(g_lua.tonumber(L, 10)); ring.extra = num(11, 0, 1);
    ring.active = true; w_rings[slot] = ring; w_ring_count = slot + 1;
    return 0;
}
// melt(index, how much of them is gone 0-1, folder of rings/skin, folder of the dot, how wide, how tall, seconds since it began, how long it takes, strength of the sparks, its edges' colour, the brightest of them)
int __cdecl lua_melt(lua_State* L) {
    int const slot = w_ring_count, top = g_lua.gettop(L);
    if (top < 11 || slot >= kMaxRings) return 0;
    auto num = [&](int at, float lo, float hi) { float const v = static_cast<float>(g_lua.tonumber(L, at)); return v >= lo && v <= hi ? v : v > hi ? hi : lo; };
    Ring ring {}; ring.index = static_cast<DWORD>(g_lua.tonumber(L, 1));
    char const *const file = g_lua.tolstring(L, 3, nullptr), *const more = g_lua.tolstring(L, 4, nullptr);
    if (!file || !more || std::strlen(file) >= sizeof(ring.file) || std::strlen(more) >= sizeof(ring.more)) return 0;
    std::strcpy(ring.file, file); std::strcpy(ring.more, more);
    ring.mode = 19; ring.part = num(2, 0, 1); ring.radius = num(5, 0.2f, 30); ring.tall = num(6, 0.1f, 30); ring.lift = num(7, 0, 1000); ring.spin = num(8, 0.1f, 20); ring.strength = num(9, 0, 1);
    ring.col[0] = static_cast<DWORD>(g_lua.tonumber(L, 10)); ring.col[1] = static_cast<DWORD>(g_lua.tonumber(L, 11)); ring.cols = 2;
    if (top >= 14) { ring.kind = static_cast<int>(num(12, 0, 12)); ring.out = num(13, 0, 1); ring.other = static_cast<DWORD>(num(14, 0, 8191)); }      // (how the body goes: smaller(); how far along; to whom)
    ring.active = true; w_rings[slot] = ring; w_ring_count = slot + 1;
    return 0;
}
// place(up, side): the next shield goes there: that many metres up from where it would be, and to the right
int __cdecl lua_place(lua_State* L) {
    if (g_lua.gettop(L) < 2) return 0;
    float const u = static_cast<float>(g_lua.tonumber(L, 1)), s = static_cast<float>(g_lua.tonumber(L, 2));
    g_put_up = u >= -10 && u <= 20 ? u : 0; g_put_side = s >= -15 && s <= 15 ? s : 0; return 0;
}
// spot(index, up, side) -> "x y m": where that is on the screen (0-1 across and down), and how much of its height a metre is there. Nothing when it isn't in the picture
int __cdecl lua_spot(lua_State* L) {
    if (g_lua.gettop(L) < 3 || !projection_matrices_valid_ || g_seen_view.Width < 64) return 0;
    Ring r {}; r.index = static_cast<DWORD>(g_lua.tonumber(L, 1)); Position c, d; if (!where_at(r, c)) return 0;
    put_at(c, static_cast<float>(g_lua.tonumber(L, 2)), static_cast<float>(g_lua.tonumber(L, 3))); d = c; d.height -= 1;
    float x = 0, y = 0, w = 0, z = 0, x2 = 0, y2 = 0; if (!world_to_screen(c, g_seen_view, x, y, w, z) || !world_to_screen(d, g_seen_view, x2, y2, w, z)) return 0;
    char b[72]; std::snprintf(b, sizeof(b), "%.5f %.5f %.5f", x / g_seen_view.Width, y / g_seen_view.Height, std::fabs(y - y2) / g_seen_view.Height); g_lua.pushstring(L, b); return 1;
}
// cutinfo() -> what the cuts did since it was last asked, in numbers
int __cdecl lua_cutinfo(lua_State* L) {
    Cuts const& c = g_cuts; char b[560];
    std::snprintf(b, sizeof(b), "pieces %lu elsewhere %lu tried %lu done %lu program %lu plain %lu lost %lu noplane %lu hr %lx caps %d way %.2f gone %.2f at %.0f,%.0f tall %.0f turn %.2f up %.2f apart %.0f,%.0f size %.2f view %lu,%lu %lux%lu solo %lux%lu on %d skins %d | halves: caught %lu shown %lu busy %lu bad %d why %lx sheet %ux%u",
        c.drawn, c.other, c.tried, c.done, c.shader, c.plain, c.lost, c.plane_no, static_cast<unsigned long>(c.hr), g_skin.cuts, c.way, c.gone, c.mx, c.my, c.big, c.an, c.up, c.dx, c.dy, c.s, c.port.X, c.port.Y, c.port.Width, c.port.Height, static_cast<unsigned long>(g_solo.w), static_cast<unsigned long>(g_solo.h), g_solo.on ? 1 : 0, g_skin.n, g_halves.caught, g_halves.shown, g_halves.busy, g_halves.bad ? 1 : 0, static_cast<unsigned long>(g_halves.why), g_halves.w, g_halves.h); g_halves.caught = g_halves.shown = g_halves.busy = 0;
    g_cuts = Cuts {}; g_lua.pushstring(L, b); return 1;
}
// head(index, model file, fighting, how big, which way it looks, how far asleep, one eye) -> 'yes' where its eyes are is known, 'no' it can't be, 'wait'
int __cdecl lua_head(lua_State* L) {
    int const top = g_lua.gettop(L); char const* const path = top >= 6 ? g_lua.tolstring(L, 2, nullptr) : nullptr; if (!path || std::strlen(path) >= sizeof(Head::path)) return 0;
    auto num = [&](int at, float lo, float hi) { float const v = static_cast<float>(g_lua.tonumber(L, at)); return v >= lo && v <= hi ? v : v > hi ? hi : lo; };
    FaceFile* const f = face_file(path, top >= 7 && g_lua.tonumber(L, 7) > 0); faces_step(); DWORD const index = static_cast<DWORD>(g_lua.tonumber(L, 1)), now = GetTickCount(); Head* to = nullptr;
    for (Head& h : g_heads) if (h.when && h.index == index) to = &h;
    if (!to) for (Head& h : g_heads) if (!h.when || now - h.when > 300) { to = &h; break; }
    if (to) { to->index = index; to->when = now ? now : 1; std::strcpy(to->path, path); to->way = g_lua.tonumber(L, 3) > 0 ? 1 : 0; to->scale = num(4, 0.05f, 20); to->from = num(5, -720, 720); to->nap = num(6, 0, 1); }
    char b[48]; if (f && f->state == 3) { Face::Way const& w = f->face.way[g_lua.tonumber(L, 3) > 0 ? 1 : 0]; std::snprintf(b, sizeof(b), "yes %.2f %.2f %d bone %d", w.eye[0], w.eye[1], w.lid[0].on + w.lid[1].on, g_bone_why); } else std::strcpy(b, f && f->state == 4 ? "no" : "wait");
    g_lua.pushstring(L, b); return 1;
}
// wide(text) -> how wide words are, for letters 1 high
int __cdecl lua_wide(lua_State* L) { char const* const p = g_lua.gettop(L) > 0 ? g_lua.tolstring(L, 1, nullptr) : nullptr; char b[24]; std::snprintf(b, sizeof(b), "%.4f", p ? words_wide(p) : 0.0f); g_lua.pushstring(L, b); return 1; }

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

        g_lua.createtable = reinterpret_cast<fn_createtable>(
            reinterpret_cast<void*>(GetProcAddress(module, "lua_createtable")));
        g_lua.pushcclosure = reinterpret_cast<fn_pushcclosure>(
            reinterpret_cast<void*>(GetProcAddress(module, "lua_pushcclosure")));
        g_lua.setfield = reinterpret_cast<fn_setfield>(
            reinterpret_cast<void*>(GetProcAddress(module, "lua_setfield")));
        g_lua.pushvalue = reinterpret_cast<fn_pushvalue>(
            reinterpret_cast<void*>(GetProcAddress(module, "lua_pushvalue")));
        g_lua.pushstring = reinterpret_cast<fn_pushstring>(
            reinterpret_cast<void*>(GetProcAddress(module, "lua_pushstring")));
        g_lua.gettop = reinterpret_cast<fn_gettop>(
            reinterpret_cast<void*>(GetProcAddress(module, "lua_gettop")));
        g_lua.tonumber = reinterpret_cast<fn_tonumber>(
            reinterpret_cast<void*>(GetProcAddress(module, "lua_tonumber")));        
    g_lua.tolstring = reinterpret_cast<decltype(g_lua.tolstring)>(
            reinterpret_cast<void*>(GetProcAddress(module, "lua_tolstring")));

        if (g_lua.ready()) {
            return true;
        }
    }

    return false;
}

}

extern "C" __declspec(dllexport) int __cdecl luaopen__LibraShade58(lua_State* L) {
    if (!bind_lua()) {
        return 0;
    }

    build_tables();

    g_ring_count = 0;
    g_samples_fresh = false;

    g_lua.createtable(L, 0, 6);

    g_lua.pushcclosure(L, lua_start, 0);
    g_lua.setfield(L, -2, "start");

    g_lua.pushcclosure(L, lua_stop, 0);
    g_lua.setfield(L, -2, "stop");

    g_lua.pushcclosure(L, lua_objects, 0);
    g_lua.setfield(L, -2, "objects");

    g_lua.pushcclosure(L, lua_status, 0);
    g_lua.setfield(L, -2, "status");

    g_lua.pushcclosure(L, lua_clear, 0);
    g_lua.setfield(L, -2, "clear");

    g_lua.pushcclosure(L, lua_done, 0);
    g_lua.setfield(L, -2, "done");

    g_lua.pushcclosure(L, lua_add, 0);
    g_lua.setfield(L, -2, "add");

    g_lua.pushcclosure(L, lua_theme, 0);
    g_lua.setfield(L, -2, "theme");

    g_lua.pushcclosure(L, lua_arc, 0);
    g_lua.setfield(L, -2, "arc");

    g_lua.pushcclosure(L, lua_field, 0);
    g_lua.setfield(L, -2, "field");
    g_lua.pushcclosure(L, lua_holo, 0);
    g_lua.setfield(L, -2, "holo");
    g_lua.pushcclosure(L, lua_shield, 0);
    g_lua.setfield(L, -2, "shield");
    g_lua.pushcclosure(L, lua_skin, 0);
    g_lua.setfield(L, -2, "skin");
    g_lua.pushcclosure(L, lua_watch, 0);
    g_lua.setfield(L, -2, "watch");
    g_lua.pushcclosure(L, lua_clear_view, 0);
    g_lua.setfield(L, -2, "view");
    g_lua.pushcclosure(L, lua_own, 0);
    g_lua.setfield(L, -2, "own");
    g_lua.pushcclosure(L, lua_floor, 0);
    g_lua.setfield(L, -2, "floor");
    g_lua.pushcclosure(L, lua_crowd, 0);
    g_lua.setfield(L, -2, "crowd");
    g_lua.pushcclosure(L, lua_teach, 0);
    g_lua.setfield(L, -2, "teach");
    g_lua.pushcclosure(L, lua_clips, 0);
    g_lua.setfield(L, -2, "clips");
    g_lua.pushcclosure(L, lua_images, 0);
    g_lua.setfield(L, -2, "images");
    g_lua.pushcclosure(L, lua_sign, 0);
    g_lua.setfield(L, -2, "sign");
    g_lua.pushcclosure(L, lua_words, 0);
    g_lua.setfield(L, -2, "words");
    g_lua.pushcclosure(L, lua_wide, 0);
    g_lua.setfield(L, -2, "wide");
    g_lua.pushcclosure(L, lua_place, 0);
    g_lua.setfield(L, -2, "place");
    g_lua.pushcclosure(L, lua_head, 0);
    g_lua.setfield(L, -2, "head");
    g_lua.pushcclosure(L, lua_cutinfo, 0);
    g_lua.setfield(L, -2, "cutinfo");
    g_lua.pushcclosure(L, lua_spot, 0);
    g_lua.setfield(L, -2, "spot");
    g_lua.pushcclosure(L, lua_melt, 0);
    g_lua.setfield(L, -2, "melt");

    g_lua.pushcclosure(L, lua_icon, 0);
    g_lua.setfield(L, -2, "icon");

    g_lua.pushcclosure(L, lua_shadow, 0);
    g_lua.setfield(L, -2, "shadow");

    g_lua.pushvalue(L, -1);
    g_lua.setfield(L, kGlobalsIndex, "_LibraShade58");
    return 1;
}

BOOL WINAPI DllMain(HINSTANCE, DWORD reason, LPVOID) {
    if (reason == DLL_PROCESS_DETACH) {
        // Runs however the addon goes away, and before the image is
        // unmapped. Hands the frame to a surviving client if we own it.
        // may_wait is false: the loader lock is held here.
        scenehook_unregister(g_bus, g_bus_slot, false);
        g_bus_slot = -1;
    }

    return TRUE;
}
