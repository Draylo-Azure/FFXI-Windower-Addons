// _DressSound.dll - makes a .wav of one of the game's own sounds, so Windower can play it. Reads a file, writes a file; it never touches
// the running game. Part of DressUpPlus (Draylo), GPL-3.0. The ATRAC3 decoder in atrac3/ is FFmpeg's, by way of PPSSPP (LGPL 2.1 or later).
//   wav(from, to) -> how long it is, in seconds | nil, why not
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <algorithm>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <vector>
#include "atrac3/at3_decoders.h"

using lua_State = struct lua_State;
using lua_CFunction = int(__cdecl*)(lua_State*);
#define ALIGN __attribute__((force_align_arg_pointer))       // (the game is 32-bit: its stack isn't lined up for SSE)
namespace {
struct LuaApi {
    void(__cdecl* createtable)(lua_State*, int, int);
    void(__cdecl* pushcclosure)(lua_State*, lua_CFunction, int);
    void(__cdecl* setfield)(lua_State*, int, char const*);
    void(__cdecl* pushstring)(lua_State*, char const*);
    void(__cdecl* pushnil)(lua_State*);
    char const*(__cdecl* tolstring)(lua_State*, int, std::size_t*);
} L_ {};
bool unscramble(unsigned char* b, std::size_t len, int ch, std::vector<std::int16_t>& out) {
    std::size_t const fr = 0xC0u * static_cast<std::size_t>(ch);
    if (ch < 1 || ch > 2 || len < fr) return false;
    unsigned char key[0xC0 * 2]; std::memcpy(key, b, fr);
    static unsigned char const begins[4] = {0xA0, 0x02, 0x4E, 0x9F};
    for (int c = 0; c < ch; ++c) for (int i = 0; i < 4; ++i) key[0xC0 * c + i] ^= begins[i];
    for (std::size_t i = 0; i < len; ++i) b[i] ^= key[i % fr];
    std::uint8_t const extra[14] = {1, 0, 0, static_cast<std::uint8_t>(8 * ch), 0, 0, 0, 0, 0, 0, 1, 0, 0, 0};
    int align = static_cast<int>(fr); ATRAC3Context* const q = atrac3_alloc(ch, &align, extra, 14);
    if (!q) return false;
    std::vector<float> left(4096), right(4096); float* o[2] = {left.data(), right.data()};
    std::size_t bad = 0, all = 0; out.clear(); out.reserve((len / fr) * 1024 * static_cast<std::size_t>(ch));
    for (std::size_t p = 0; p + fr <= len; p += fr, ++all) {
        unsigned char one[0xC0 * 2 + 64] {}; std::memcpy(one, b + p, fr); int got = 0;
        if (atrac3_decode_frame(q, o, &got, one, static_cast<int>(fr)) < 0) { ++bad; std::fill(left.begin(), left.end(), 0.f); std::fill(right.begin(), right.end(), 0.f); }
        for (std::size_t i = 0; i < 1024; ++i) for (int c = 0; c < ch; ++c) {
            float const v = -o[c][i] * 32768.f; int const x = static_cast<int>(v < 0 ? v - .5f : v + .5f);
            out.push_back(static_cast<std::int16_t>(x > 32767 ? 32767 : x < -32768 ? -32768 : x));
        }
    }
    atrac3_free(q); return bad * 4 <= all;
}
// The game's sounds (.spw, "SeWave"): kind 0 is ADPCM, 1 is plain, 3 is ATRAC3, scrambled with its own first frame. (As in the FFXI Sound Browser.)
int ALIGN __cdecl lua_wav(lua_State* L) {
    auto no = [&](char const* why) { L_.pushnil(L); L_.pushstring(L, why); return 2; };
    char const *from = L_.tolstring(L, 1, nullptr), *to = L_.tolstring(L, 2, nullptr);
    if (!from || !to) return no("no file");
    FILE* f = std::fopen(from, "rb");
    if (!f) return no("there's no such sound");
    std::fseek(f, 0, SEEK_END); long const all = std::ftell(f); std::fseek(f, 0, SEEK_SET);
    std::vector<unsigned char> d(all > 0 && all < 40000000 ? static_cast<std::size_t>(all) : 0);
    std::size_t const got = d.empty() ? 0 : std::fread(d.data(), 1, d.size(), f); std::fclose(f);
    if (got < 48 || got != d.size() || std::memcmp(d.data(), "SeWave", 6) != 0) return no("that isn't a sound");
    auto const u = [&](std::size_t o) { std::uint32_t v; std::memcpy(&v, d.data() + o, 4); return v; };
    std::uint32_t const kind = u(12), n = u(20), start = u(36); std::uint32_t rate = (u(28) + u(32)) & 0x7FFFFFFF;
    std::size_t const ch = d[42] ? d[42] : 1, align = d[44] ? d[44] : 16;
    if (!rate) rate = 44100;
    if (rate > 192000 || ch > 2 || start >= d.size() || (kind == 0 && align < 2)) return no("that sound can't be read");
    std::vector<std::int16_t> pcm;
    if (kind == 1) { std::size_t const c = std::min<std::size_t>(std::size_t(n) * ch, (d.size() - start) / 2); pcm.resize(c); std::memcpy(pcm.data(), d.data() + start, c * 2); }
    else if (kind == 0) {
        static int const coef[5][2] = {{0, 0}, {60, 0}, {115, -52}, {98, -55}, {122, -60}};
        std::size_t const fs = align / 2 + 1, blocks = std::min<std::size_t>(n, (d.size() - start) / (fs * ch));
        pcm.assign(blocks * (fs - 1) * 2 * ch, 0);
        for (std::size_t c = 0; c < ch; ++c) {
            int h1 = 0, h2 = 0; std::size_t k = c;
            for (std::size_t b = 0; b < blocks; ++b) {
                unsigned char const* o = d.data() + start + (b * ch + c) * fs; int const* q = coef[o[0] >> 4 < 5 ? o[0] >> 4 : 0]; int const sh = o[0] & 15;
                for (std::size_t i = 1; i < fs; ++i) for (int z = 0; z < 8; z += 4) {
                    int x = o[i] >> z & 15; if (x > 7) x -= 16;
                    int v = ((x * 4096) >> sh) + (h1 * q[0] + h2 * q[1]) / 64; v = v > 32767 ? 32767 : v < -32768 ? -32768 : v;
                    pcm[k] = static_cast<std::int16_t>(v); k += ch; h2 = h1; h1 = v;
                }
            }
        }
    } else if (kind == 3) {
        if (!unscramble(d.data() + start, d.size() - start, static_cast<int>(ch), pcm)) return no("that one can't be unscrambled");
        std::size_t const skip = std::min<std::size_t>(2186 * ch, pcm.size()), keep = n > 2186 ? std::size_t(n - 2186) * ch : 0;      // (the first bit is only for the decoder)
        pcm.erase(pcm.begin(), pcm.begin() + static_cast<std::ptrdiff_t>(skip)); if (pcm.size() > keep) pcm.resize(keep);
    } else return no("that kind of sound isn't known");
    if (pcm.empty()) return no("that sound is empty");
    std::uint32_t const bytes = static_cast<std::uint32_t>(pcm.size() * 2); unsigned char h[44]; std::memcpy(h, "RIFF....WAVEfmt ....................data....", 44);
    auto const w = [&](int o, std::uint32_t v, int c) { std::memcpy(h + o, &v, static_cast<std::size_t>(c)); };
    w(4, 36 + bytes, 4); w(16, 16, 4); w(20, 1, 2); w(22, static_cast<std::uint32_t>(ch), 2); w(24, rate, 4); w(28, rate * static_cast<std::uint32_t>(ch) * 2, 4); w(32, static_cast<std::uint32_t>(ch) * 2, 2); w(34, 16, 2); w(40, bytes, 4);
    FILE* g = std::fopen(to, "wb");
    if (!g) return no("the file can't be written");
    bool const fine = std::fwrite(h, 1, 44, g) == 44 && std::fwrite(pcm.data(), 1, bytes, g) == bytes;
    if (std::fclose(g) != 0 || !fine) { std::remove(to); return no("the file can't be written"); }
    char t[24]; std::snprintf(t, sizeof t, "%.1f", static_cast<double>(pcm.size() / ch) / rate); L_.pushstring(L, t); return 1;
}
}
extern "C" __declspec(dllexport) int ALIGN __cdecl luaopen__DressSound(lua_State* L) {
    for (char const* host : {"LuaCore.dll", "lua51.dll", "lua5.1.dll"}) {
        HMODULE const m = GetModuleHandleA(host);
        if (!m) continue;
#define BIND(f) L_.f = reinterpret_cast<decltype(L_.f)>(reinterpret_cast<void*>(GetProcAddress(m, "lua_" #f)))
        BIND(createtable); BIND(pushcclosure); BIND(setfield); BIND(pushstring); BIND(pushnil); BIND(tolstring);
#undef BIND
        if (!L_.createtable || !L_.pushcclosure || !L_.setfield || !L_.pushstring || !L_.pushnil || !L_.tolstring) continue;
        L_.createtable(L, 0, 1);
        L_.pushcclosure(L, lua_wav, 0); L_.setfield(L, -2, "wav");
        return 1;
    }
    return 0;
}
BOOL WINAPI DllMain(HINSTANCE, DWORD, LPVOID) { return TRUE; }
