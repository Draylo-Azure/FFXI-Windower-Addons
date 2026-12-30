// _LibraSound.dll - plays a sound now and then for Libra: one of the game's own (read from your game folder, nothing of it is kept), a .wav or an .mp3. Several can sound at once.
// It never touches the running game. Part of Libra (Draylo), GPL-3.0. The ATRAC3 decoder in atrac3/ is FFmpeg's, by way of PPSSPP (LGPL 2.1 or later); dr_mp3 is David Reid's (public domain).
//   play(file, how loud 0-1, where it starts in seconds, how long at most (0: all of it)) -> 'yes', or 'busy'
//   stop()     quiet() -> how many are playing
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <mmsystem.h>
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <vector>
#include "atrac3/at3_decoders.h"
#define DR_MP3_IMPLEMENTATION
#define DR_MP3_NO_STDIO
#define DR_MP3_NO_SIMD
#include "dr_mp3.h"

using lua_State = struct lua_State;
using lua_CFunction = int(__cdecl*)(lua_State*);
#define ALIGN __attribute__((force_align_arg_pointer))       // (the game is 32-bit: its stack isn't lined up for SSE)
namespace {
struct LuaApi {
    void(__cdecl* createtable)(lua_State*, int, int);
    void(__cdecl* pushcclosure)(lua_State*, lua_CFunction, int);
    void(__cdecl* setfield)(lua_State*, int, char const*);
    void(__cdecl* pushstring)(lua_State*, char const*);
    int(__cdecl* gettop)(lua_State*);
    double(__cdecl* tonumber)(lua_State*, int);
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
bool game_sound(std::vector<unsigned char>& d, std::vector<std::int16_t>& pcm, std::uint32_t& rate_, std::uint32_t& ch_) {
    if (d.size() < 48) return false;
    auto const u = [&](std::size_t o) { std::uint32_t v; std::memcpy(&v, d.data() + o, 4); return v; };
    std::uint32_t const kind = u(12), n = u(20), start = u(36); std::uint32_t rate = (u(28) + u(32)) & 0x7FFFFFFF;
    std::size_t const ch = d[42] ? d[42] : 1, align = d[44] ? d[44] : 16;
    if (!rate) rate = 44100;
    if (rate > 192000 || ch > 2 || start >= d.size() || (kind == 0 && align < 2)) return false;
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
        if (!unscramble(d.data() + start, d.size() - start, static_cast<int>(ch), pcm)) return false;
        std::size_t const skip = std::min<std::size_t>(2186 * ch, pcm.size()), keep = n > 2186 ? std::size_t(n - 2186) * ch : 0;      // (the first bit is only for the decoder)
        pcm.erase(pcm.begin(), pcm.begin() + static_cast<std::ptrdiff_t>(skip)); if (pcm.size() > keep) pcm.resize(keep);
    } else return false;
    rate_ = rate; ch_ = static_cast<std::uint32_t>(ch); return !pcm.empty();
}
bool wav_sound(std::vector<unsigned char> const& d, std::vector<std::int16_t>& pcm, std::uint32_t& rate, std::uint32_t& ch) {
    std::size_t o = 12; std::uint32_t kind = 0, bits = 0; rate = ch = 0;
    while (o + 8 <= d.size()) {
        std::uint32_t n; std::memcpy(&n, d.data() + o + 4, 4); unsigned char const* const p = d.data() + o + 8; std::size_t const left = d.size() - o - 8; std::size_t const m = std::min<std::size_t>(n, left);
        if (std::memcmp(d.data() + o, "fmt ", 4) == 0 && m >= 16) { kind = p[0] | p[1] << 8; ch = p[2] | p[3] << 8; std::memcpy(&rate, p + 4, 4); bits = p[14] | p[15] << 8; if (kind == 0xFFFE && m >= 26) kind = p[24] | p[25] << 8; }
        else if (std::memcmp(d.data() + o, "data", 4) == 0) {
            if (ch < 1 || ch > 2 || rate < 4000 || rate > 192000) return false;
            std::size_t const w = bits / 8; if (!w) return false; std::size_t const c = m / w; pcm.resize(c);
            for (std::size_t i = 0; i < c; ++i) {
                unsigned char const* const q = p + i * w;
                if (kind == 1 && bits == 16) std::memcpy(&pcm[i], q, 2); else if (kind == 1 && bits == 8) pcm[i] = static_cast<std::int16_t>((q[0] - 128) * 256); else if (kind == 1 && bits == 24) pcm[i] = static_cast<std::int16_t>(q[1] | q[2] << 8); else if (kind == 1 && bits == 32) pcm[i] = static_cast<std::int16_t>(q[2] | q[3] << 8);
                else if (kind == 3 && bits == 32) { float f; std::memcpy(&f, q, 4); f = f > 1 ? 1 : f < -1 ? -1 : f == f ? f : 0; pcm[i] = static_cast<std::int16_t>(f * 32767); } else return false;
            }
            return c > 0;
        }
        o += 8 + static_cast<std::size_t>(n) + (n & 1); if (n > d.size()) break;
    }
    return false;
}
struct Job { wchar_t file[520]; float loud, from, most; };
LONG g_playing = 0, g_stop = 0; HMODULE g_self = nullptr; CRITICAL_SECTION g_one;
constexpr LONG kMost = 6;
void sound(Job const& j) {
    std::vector<unsigned char> d; std::vector<std::int16_t> pcm; std::uint32_t rate = 0, ch = 0;
    {
        HANDLE const f = CreateFileW(j.file, GENERIC_READ, FILE_SHARE_READ, nullptr, OPEN_EXISTING, 0, nullptr); if (f == INVALID_HANDLE_VALUE) return;
        DWORD const n = GetFileSize(f, nullptr); DWORD got = 0; if (n < 16 || n > 30000000) { CloseHandle(f); return; }
        d.resize(n); bool const ok = ReadFile(f, d.data(), n, &got, nullptr) && got == n; CloseHandle(f); if (!ok) return;
    }
    bool ok = false;
    if (std::memcmp(d.data(), "SeWave", 6) == 0) { EnterCriticalSection(&g_one); ok = game_sound(d, pcm, rate, ch); LeaveCriticalSection(&g_one); }
    else if (std::memcmp(d.data(), "RIFF", 4) == 0 && std::memcmp(d.data() + 8, "WAVE", 4) == 0) ok = wav_sound(d, pcm, rate, ch);
    else {
        static thread_local int dummy; (void)dummy; drmp3* const m = new drmp3;
        if (drmp3_init_memory(m, d.data(), d.size(), nullptr)) {
            ch = m->channels; rate = m->sampleRate; std::size_t const top = static_cast<std::size_t>(rate) * 30 * ch;      // (half a minute is plenty)
            if (ch >= 1 && ch <= 2) { std::vector<drmp3_int16> b(4096 * ch); for (;;) { drmp3_uint64 const got = drmp3_read_pcm_frames_s16(m, 4096, b.data()); if (!got) break; pcm.insert(pcm.end(), b.begin(), b.begin() + static_cast<std::ptrdiff_t>(got * ch)); if (pcm.size() > top) break; } }
            drmp3_uninit(m); ok = !pcm.empty();
        }
        delete m;
    }
    if (!ok || !rate || ch < 1 || ch > 2 || g_stop) return;
    std::size_t const skip = std::min<std::size_t>(static_cast<std::size_t>(j.from * rate) * ch, pcm.size()); pcm.erase(pcm.begin(), pcm.begin() + static_cast<std::ptrdiff_t>(skip));
    if (j.most > 0) { std::size_t const keep = static_cast<std::size_t>(j.most * rate) * ch; if (pcm.size() > keep) pcm.resize(keep); }
    if (pcm.size() < 64) return;
    // all of them about as loud as each other: by their loudest moment
    double best = 0, now = 0; std::size_t const win = std::max<std::size_t>(64, rate / 40 * ch); int peak = 1; for (std::size_t i = 0; i < pcm.size(); ++i) { double const v = pcm[i]; now += v * v; if (i >= win) { double const w = pcm[i - win]; now -= w * w; } if (now > best) best = now; peak = std::max(peak, std::abs(static_cast<int>(pcm[i]))); }
    double const level = std::sqrt(best / static_cast<double>(win)) / 32768, gain = std::min(8.0, std::min(0.42 / std::max(0.002, level), 32000.0 / peak)) * j.loud;
    std::size_t const frames = pcm.size() / ch, in = std::min<std::size_t>(frames, rate / 200), out = std::min<std::size_t>(frames, (j.most > 0 ? rate / 6 : rate / 50));
    for (std::size_t i = 0; i < frames; ++i) { double k = gain; if (i < in && j.from > 0) k *= static_cast<double>(i) / static_cast<double>(in); if (i >= frames - out) k *= static_cast<double>(frames - 1 - i) / static_cast<double>(out); for (std::size_t c = 0; c < ch; ++c) { double const v = pcm[i * ch + c] * k; pcm[i * ch + c] = static_cast<std::int16_t>(v > 32767 ? 32767 : v < -32768 ? -32768 : v); } }
    WAVEFORMATEX w {}; w.wFormatTag = WAVE_FORMAT_PCM; w.nChannels = static_cast<WORD>(ch); w.nSamplesPerSec = rate; w.wBitsPerSample = 16; w.nBlockAlign = static_cast<WORD>(ch * 2); w.nAvgBytesPerSec = rate * ch * 2;
    HWAVEOUT o = nullptr; if (waveOutOpen(&o, WAVE_MAPPER, &w, 0, 0, CALLBACK_NULL) != MMSYSERR_NOERROR) return;
    WAVEHDR h {}; h.lpData = reinterpret_cast<LPSTR>(pcm.data()); h.dwBufferLength = static_cast<DWORD>(frames * ch * 2);
    if (waveOutPrepareHeader(o, &h, sizeof(h)) == MMSYSERR_NOERROR) {
        if (waveOutWrite(o, &h, sizeof(h)) == MMSYSERR_NOERROR) { DWORD const until = GetTickCount() + static_cast<DWORD>(frames * 1000 / rate) + 1500; while (!(h.dwFlags & WHDR_DONE) && !g_stop && static_cast<LONG>(until - GetTickCount()) > 0) Sleep(15); }
        waveOutReset(o); waveOutUnprepareHeader(o, &h, sizeof(h));
    }
    waveOutClose(o);
}
DWORD WINAPI ALIGN run(LPVOID p) {                                      // (it holds on to this file until it's done, so unloading Libra in the middle is safe)
    { Job* const j = static_cast<Job*>(p); sound(*j); delete j; }
    InterlockedDecrement(&g_playing); FreeLibraryAndExitThread(g_self, 0); return 0;
}
int ALIGN __cdecl lua_play(lua_State* L) {
    int const top = L_.gettop(L); char const* const f = top >= 2 ? L_.tolstring(L, 1, nullptr) : nullptr;
    auto num = [&](int at, double lo, double hi, double or_) { if (top < at) return or_; double const v = L_.tonumber(L, at); return v >= lo && v <= hi ? v : v > hi ? hi : lo; };
    if (!f || InterlockedCompareExchange(&g_playing, 0, 0) >= kMost) { L_.pushstring(L, "busy"); return 1; }
    Job* const j = new Job {}; if (!MultiByteToWideChar(CP_UTF8, 0, f, -1, j->file, 519) && !MultiByteToWideChar(CP_ACP, 0, f, -1, j->file, 519)) { delete j; L_.pushstring(L, "busy"); return 1; }
    j->loud = static_cast<float>(num(2, 0, 1, 0.5)); j->from = static_cast<float>(num(3, 0, 20, 0)); j->most = static_cast<float>(num(4, 0, 30, 0));
    HMODULE hold = nullptr; if (!GetModuleHandleExA(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS, reinterpret_cast<char const*>(&lua_play), &hold)) { delete j; L_.pushstring(L, "busy"); return 1; }
    g_stop = 0; InterlockedIncrement(&g_playing);
    HANDLE const t = CreateThread(nullptr, 256 * 1024, run, j, STACK_SIZE_PARAM_IS_A_RESERVATION, nullptr);
    if (!t) { InterlockedDecrement(&g_playing); FreeLibrary(hold); delete j; L_.pushstring(L, "busy"); return 1; }
    CloseHandle(t); L_.pushstring(L, "yes"); return 1;
}
int ALIGN __cdecl lua_stop(lua_State*) { g_stop = 1; return 0; }
int ALIGN __cdecl lua_quiet(lua_State* L) { char b[16]; std::snprintf(b, sizeof b, "%ld", g_playing); L_.pushstring(L, b); return 1; }
}
extern "C" __declspec(dllexport) int ALIGN __cdecl luaopen__LibraSound(lua_State* L) {
    for (char const* host : {"LuaCore.dll", "lua51.dll", "lua5.1.dll"}) {
        HMODULE const m = GetModuleHandleA(host);
        if (!m) continue;
#define BIND(f) L_.f = reinterpret_cast<decltype(L_.f)>(reinterpret_cast<void*>(GetProcAddress(m, "lua_" #f)))
        BIND(createtable); BIND(pushcclosure); BIND(setfield); BIND(pushstring); BIND(gettop); BIND(tonumber); BIND(tolstring);
#undef BIND
        if (!L_.createtable || !L_.pushcclosure || !L_.setfield || !L_.pushstring || !L_.gettop || !L_.tonumber || !L_.tolstring) continue;
        L_.createtable(L, 0, 3);
        L_.pushcclosure(L, lua_play, 0); L_.setfield(L, -2, "play"); L_.pushcclosure(L, lua_stop, 0); L_.setfield(L, -2, "stop"); L_.pushcclosure(L, lua_quiet, 0); L_.setfield(L, -2, "quiet");
        return 1;
    }
    return 0;
}
BOOL WINAPI DllMain(HINSTANCE self, DWORD why, LPVOID) { if (why == DLL_PROCESS_ATTACH) { g_self = self; InitializeCriticalSection(&g_one); DisableThreadLibraryCalls(self); } return TRUE; }
