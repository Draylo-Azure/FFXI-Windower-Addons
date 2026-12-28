// FrontHook.h - draws after Windower instead of before it. Part of Easel (Draylo).
//
// The game's EndScene goes: game -> (nui's hook) -> Windower's device (Hook.dll: draws every addon's pictures and texts, then
// the plugins) -> the real device. nui's own place is before Windower, so everything Windower draws lies over it. This adds a
// second place, after Windower: the EndScene entry in the real device's function table points to a small piece of code that
// calls whoever wants to draw, and then the real function.
//
//   * Fails closed: it is only put in when the game's device is Windower's and its EndScene ends in exactly the known
//     instructions. Anything else: nothing is changed, and drawing stays where nui does it.
//   * The piece of code and its list live in memory that belongs to no DLL and is never freed, so addons can come and go in
//     any order. It is shared by every DLL in the game window built with this file (a named block, by process), and with
//     nobody on the list it only passes the call on.
//   * The list is kept in order: the one with the highest number is drawn last, on top.
#pragma once
#include <windows.h>

#include <cstdint>
#include <cstdio>
#include <cstring>
#include <initializer_list>

namespace front {

using draw_fn = void(__cdecl*)(void* real_device);
struct Slot { draw_fn volatile fn; LONG volatile order; };
constexpr int kSlots = 16;
constexpr DWORD kMagic = 0x31545246;                     // "FRT1": the layout below never changes under this name
struct Block {
    unsigned char code[128];
    DWORD magic;
    LONG volatile inside;                                // threads in the piece of code right now
    LONG volatile lock;
    void* volatile next;                                 // the real EndScene
    void** volatile table;                               // whose function table it was put in
    LONG spare[11];
    Slot slot[kSlots];
};

struct State {
    HANDLE map = nullptr;
    Block* b = nullptr;
    draw_fn fn = nullptr;
    LONG order = 0;
    char why[96] = "not asked for";
};
inline State& st() { static State s; return s; }
inline void say(char const* w) { std::snprintf(st().why, sizeof(st().why), "%s", w); }

inline bool readable(void const* p, std::size_t n) {
    MEMORY_BASIC_INFORMATION r {};
    if (!p || !VirtualQuery(p, &r, sizeof(r)) || r.State != MEM_COMMIT || (r.Protect & (PAGE_GUARD | PAGE_NOACCESS))) return false;
    return (std::uintptr_t)p + n <= (std::uintptr_t)r.BaseAddress + r.RegionSize;
}

inline Block* block() {
    State& s = st();
    if (s.b) return s.b;
    char name[64];
    std::snprintf(name, sizeof(name), "Local\\DrayloFront1_%lu", GetCurrentProcessId());
    HANDLE m = CreateFileMappingA(INVALID_HANDLE_VALUE, nullptr, PAGE_READWRITE, 0, 64, name);
    if (!m) { say("no shared memory"); return nullptr; }
    auto* p = static_cast<Block* volatile*>(MapViewOfFile(m, FILE_MAP_WRITE, 0, 0, 64));
    if (!p) { CloseHandle(m); say("no shared memory"); return nullptr; }
    if (!*p) {
        auto* b = static_cast<Block*>(VirtualAlloc(nullptr, sizeof(Block), MEM_COMMIT | MEM_RESERVE, PAGE_EXECUTE_READWRITE));
        if (b) {
            unsigned char* c = b->code;
            auto u8 = [&](std::initializer_list<int> l) { for (int v : l) *c++ = (unsigned char)v; };
            auto u32 = [&](void const volatile* v) { auto const x = (std::uint32_t)(std::uintptr_t)v; std::memcpy(c, &x, 4); c += 4; };
            u8({0xF0, 0xFF, 0x05}); u32(&b->inside);      // lock inc inside
            u8({0x56, 0x57, 0x8B, 0x7C, 0x24, 0x0C});     // push esi; push edi; mov edi, [esp+12]   (the device)
            u8({0xBE}); u32(&b->slot[0]);                 // mov esi, the list
            u8({0x8B, 0x06, 0x85, 0xC0, 0x74, 0x06});     // each: mov eax, [esi]; test eax, eax; jz over
            u8({0x57, 0xFF, 0xD0, 0x83, 0xC4, 0x04});     //   push edi; call eax; add esp, 4
            u8({0x83, 0xC6, 0x08, 0x81, 0xFE}); u32(&b->slot[kSlots]);      // over: add esi, 8; cmp esi, its end
            u8({0x75, 0xE9});                             // jne each
            u8({0x5F, 0x5E, 0xF0, 0xFF, 0x0D}); u32(&b->inside);            // pop edi; pop esi; lock dec inside
            u8({0xFF, 0x25}); u32(&b->next);              // jmp [next]
            FlushInstructionCache(GetCurrentProcess(), b, sizeof(b->code));
            b->magic = kMagic;
            if (InterlockedCompareExchangePointer(reinterpret_cast<void* volatile*>(p), b, nullptr)) VirtualFree(b, 0, MEM_RELEASE);
        }
    }
    s.b = *p;
    UnmapViewOfFile((void const*)p);
    if (!s.b || s.b->magic != kMagic) { s.b = nullptr; CloseHandle(m); say("no shared memory"); return nullptr; }
    s.map = m;                                           // (held on to: the name lives as long as one of us does)
    HANDLE keep = nullptr;                               // and one handle that's never closed, so it outlives us all
    DuplicateHandle(GetCurrentProcess(), m, GetCurrentProcess(), &keep, 0, FALSE, DUPLICATE_SAME_ACCESS);
    return s.b;
}
struct Lock {
    Block* b;
    explicit Lock(Block* x) : b(x) { for (int i = 0; InterlockedCompareExchange(&b->lock, 1, 0) && i < 2000; ++i) Sleep(i < 50 ? 0 : 1); }
    ~Lock() { InterlockedExchange(&b->lock, 0); }
};

// the real device behind Windower's, or null when this isn't Windower's as we know it
inline void* real_of(void* device) {
    if (!readable(device, 8)) { say("no device"); return nullptr; }
    void** const vt = *static_cast<void***>(device);
    if (!readable(vt, 97 * 4)) { say("no device"); return nullptr; }
    auto* const end = static_cast<unsigned char*>(vt[35]);
    HMODULE const hook = GetModuleHandleA("Hook.dll");
    MEMORY_BASIC_INFORMATION r {};
    if (!hook || !VirtualQuery(end, &r, sizeof(r)) || r.AllocationBase != (void*)hook) { say("the game's device isn't Windower's"); return nullptr; }
    static unsigned char const head[] = {0x55, 0x8B, 0xEC, 0x56, 0x8B, 0x75, 0x08, 0x8B, 0x46, 0x04, 0x50, 0x8B, 0x00, 0xFF, 0x50, 0x0C};
    static unsigned char const tail[] = {0x8B, 0x46, 0x04, 0x89, 0x45, 0x08, 0x5E, 0x8B, 0x00, 0x5D, 0xFF, 0xA0, 0x8C, 0x00, 0x00, 0x00};
    bool ok = readable(end, 0x80) && !std::memcmp(end, head, sizeof(head));
    if (ok) {
        ok = false;
        for (int i = sizeof(head); i < 0x60; ++i) ok = ok || !std::memcmp(end + i, tail, sizeof(tail));
    }
    if (!ok) { say("Windower's EndScene has changed"); return nullptr; }
    void* const real = static_cast<void**>(device)[1];
    if (!readable(real, 4) || !readable(*static_cast<void**>(real), 97 * 4)) { say("no real device"); return nullptr; }
    return real;
}

// render thread: puts the piece of code in, once in a game window's life
inline bool install(void* device) {
    void* const real = real_of(device);
    Block* const b = real ? block() : nullptr;
    if (!b) return false;
    void** const vt = *static_cast<void***>(real);
    Lock l(b);
    if (b->table) {
        if (b->table == vt) return true;
        say("another device than before");
        return false;
    }
    DWORD old = 0;
    if (!VirtualProtect(&vt[35], 4, PAGE_EXECUTE_READWRITE, &old)) { say("the device's table can't be written"); return false; }
    b->next = vt[35];
    InterlockedExchangePointer(&vt[35], b->code);
    b->table = vt;
    VirtualProtect(&vt[35], 4, old, &old);
    return true;
}

inline void sort(Block* b) {                             // (held: lock) lowest first, empty ones last
    for (int i = 1; i < kSlots; ++i)
        for (int j = i; j > 0; --j) {
            Slot &x = b->slot[j - 1], &y = b->slot[j];
            if (!y.fn || (x.fn && x.order <= y.order)) break;
            draw_fn const f = x.fn; LONG const o = x.order;
            x.fn = y.fn; x.order = y.order; y.fn = f; y.order = o;
        }
}
inline bool join(draw_fn fn, LONG order) {
    Block* const b = block();
    if (!b) return false;
    State& s = st();
    Lock l(b);
    Slot* mine = nullptr;
    for (Slot& q : b->slot) if (q.fn == fn) mine = &q;
    if (!mine) for (Slot& q : b->slot) if (!q.fn) { mine = &q; break; }
    if (!mine) { say("the list is full"); return false; }
    mine->order = order;
    mine->fn = fn;
    s.fn = fn; s.order = order;
    sort(b);
    return true;
}
// off the list; waits until no thread is inside, so the DLL can go
inline void leave(DWORD ms) {
    State& s = st();
    if (!s.b || !s.fn) return;
    {
        Lock l(s.b);
        for (Slot& q : s.b->slot) if (q.fn == s.fn) q.fn = nullptr;
        sort(s.b);
    }
    s.fn = nullptr;
    for (DWORD t = GetTickCount(); s.b->inside > 0 && GetTickCount() - t < ms;) Sleep(1);
}
}  // namespace front
