// ridedraw.h - a mount with its rider on it, for MiniMap's map. Everything about how someone rides comes from the game's own files:
//   the mount's file (index 102705 + its number): its model and motions ("chi" stands, "run", "wlk"); a "moun" part with, for each of
//   the eight races, how far the rider is turned (bytes 0-7, 256 = all the way round) and which way they ride (bytes 8-15: 6 astride,
//   3 sitting, 5 standing on it ...); and in its skeleton the seat for each race: attachment points 48 to 55.
//   the race's riding file (see action()): the rider's motions, "6un0" = way 6, moving; "6hi0" = way 6, standing.
// The rider's hips (bone 2) go on the seat. That the seat points and "moun" mean this was learned from the Xim project's notes.
#pragma once
#include "lookdraw.h"
#include <array>

namespace ridedraw {
using namespace lookdraw;
// What someone is on or using, as one number:
//   0 to 300     that mount (0: a plain yellow chocobo)
//   1000 + color * 8 + (1 big beak, 2 big feet, 4 long tail)     a chocobo: 0 yellow 1 black 2 blue 3 red 4 green 5 the white Noble Chocobo
//   2000 + 0 to 12     sitting on that chair
//   3000 + rod * 16 + what: 0 casting 1 waiting 2 bite 3 pulling it out 4 caught 5 rod broke 6 line broke 7 monster 9 gave up 11 middle 12 right 13 left
//   4000     nothing: only the person, standing or running
struct Scene { std::vector<int> bodies; int moves = 0; std::string stands = "chi", runs = "run"; int kind = 0; int n = 0; };
inline int fix(int n) { return n == 0 ? 1000 : n; }
inline Scene scene(int n, int race) {
    Scene s; s.n = n = fix(n);
    if (n < 1000) { s.bodies = {102705 + n}; s.moves = 102705 + n; return s; }
    if (n < 2000) {
        int const c = (n - 1000) / 8, b = (n - 1000) % 8, k = c > 4 ? 0 : c; bool const white = c > 4; s.kind = 1;
        int const at = 55295 + 34 * k;                       // (each color has its own bones, moves, and pieces: body, feet, head, tail)
        s.moves = at + (white ? 1 : 0); s.bodies = {s.moves, at + 2 + (white ? 3 : 0), at + 10 + (white ? 3 : b & 2 ? 1 : 0), at + 18 + (white ? 3 : b & 1), at + 26 + (white ? 3 : b & 4 ? 1 : 0), at + 30 + (white ? 3 : 1)};
        return s;
    }
    if (n < 3000) { s.kind = 2; s.bodies = {100507 + n - 2000}; s.moves = s.bodies[0]; s.stands = s.runs = "ci1"; return s; }
    if (n < 4000) {
        static int const rods[8] = {0x998b, 0x99ab, 0x99cb, 0x99eb, 0x9a0b, 0x9a0b, 0x9a2b, 0x9a4b}; static char const d[] = "0123456789abcdef";
        s.kind = 3; s.bodies = {rods[race - 1] + (n - 3000) / 16}; s.moves = s.bodies[0]; s.stands = s.runs = std::string("fh") + d[(n - 3000) % 16]; return s;
    }
    s.kind = 4; return s;
}
// where a race's riding, sitting and fishing motions are in the index (the game's own table of them, in FFXiMain.dll)
inline int action(int race) { static int const at[8] = {0x96CB, 0x972B, 0x978B, 0x97EB, 0x984B, 0x984B, 0x98AB, 0x990B}; return at[race - 1]; }      // (+ 1 fishing, 4 on a chair, 5 riding; + 64 the same for skirts and the like)

struct Rider { int race = 1, face = 0, piece[5] {}; bool hollow = false; };
struct Pt { float x, y, z, nx, ny, nz; };
struct Face { Pt c[3]; float uv[6]; Tex const* tex; int who; };
using Mat = std::array<float, 12>;

struct Saddle { int bone = 0; float at[3] {}; float turn = 0; int way = 6; bool ok = false; float size = 1; };      // (size: the game's own, for someone of middle size)
inline Saddle saddle(std::string const& path, int race) {
    Saddle s; FILE* h = std::fopen(path.c_str(), "rb");
    if (!h) return s;
    long at = 0; unsigned char b[16]; bool seat = false;
    for (int n = 0; n < 4000 && std::fseek(h, at, SEEK_SET) == 0 && std::fread(b, 1, 16, h) == 16; ++n) {
        std::uint32_t w; std::memcpy(&w, b + 4, 4); long const size = static_cast<long>(w >> 7 & 0x7ffff) * 16; unsigned const kind = w & 0x7f;
        if (size < 16) break;
        if (kind == 0x45 && std::memcmp(b, "info", 4) == 0 && size >= 32) { unsigned char v[16]; if (std::fread(v, 1, 16, h) == 16 && v[11] >= 20 && v[11] < 250) s.size = static_cast<float>(v[11]) / 100; }
        else if ((kind == 0x29 && !seat) || (kind != 1 && std::memcmp(b, "moun", 4) == 0 && size >= 32)) {
            Bytes d(static_cast<std::size_t>(size - 16)); d.resize(std::fread(d.data(), 1, d.size(), h)); View const v {d.data(), d.size()};
            if (kind == 0x29) {
                std::size_t const e = 4 + v.u16(2) * 30u, o = e + 4 + 26u * static_cast<unsigned>(48 + race - 1);
                if (v.u16(e) >= 56u && o + 26 <= d.size()) { s.bone = static_cast<int>(v.u16(o)); for (int i = 0; i < 3; ++i) s.at[i] = v.f(o + 14 + static_cast<unsigned>(i) * 4); seat = true; }
            } else { s.turn = static_cast<float>(v.u8(static_cast<unsigned>(race - 1))) / 256 * 6.2831853f; int const k = static_cast<int>(v.u8(static_cast<unsigned>(7 + race))); if (k >= 1 && k <= 7) s.way = k; }
        }
        at += size;
    }
    std::fclose(h); s.ok = seat;
    return s;
}
// the bones, moved. seat: bone 2 goes there instead
inline std::vector<Mat> bones(std::vector<Bone> const& bs, std::vector<File const*> const& moves, Mat const* seat) {
    std::vector<Track const*> tr(bs.size(), nullptr);
    for (File const* f : moves) for (Motion const& m : f->motions) if (m.name.size() < 4 || m.name[3] <= '2')
        for (Track const& t : m.tracks) if (t.bone >= 0 && t.bone < static_cast<int>(bs.size())) tr[static_cast<std::size_t>(t.bone)] = &t;
    std::vector<Mat> M(bs.size());
    for (std::size_t i = 0; i < bs.size(); ++i) {
        if (seat && i == 2) { M[i] = *seat; continue; }
        float q[4] = {bs[i].q[0], bs[i].q[1], bs[i].q[2], bs[i].q[3]}, t[3] = {bs[i].t[0], bs[i].t[1], bs[i].t[2]}, s[3] = {1, 1, 1};
        if (Track const* k = tr[i]) {
            float const* a = k->base; float const b[4] = {q[0], q[1], q[2], q[3]};
            q[0] = a[3] * b[0] + a[0] * b[3] + a[1] * b[2] - a[2] * b[1]; q[1] = a[3] * b[1] - a[0] * b[2] + a[1] * b[3] + a[2] * b[0];
            q[2] = a[3] * b[2] + a[0] * b[1] - a[1] * b[0] + a[2] * b[3]; q[3] = a[3] * b[3] - a[0] * b[0] - a[1] * b[1] - a[2] * b[2];
            for (int j = 0; j < 3; ++j) { t[j] += a[4 + j]; s[j] = a[7 + j]; }
            if (i == 0) s[0] = s[1] = s[2] = 1;               // (the game leaves the first bone's size out)
        }
        float n = std::sqrt(q[0] * q[0] + q[1] * q[1] + q[2] * q[2] + q[3] * q[3]); if (n < 1e-9f) n = 1;
        float const x = q[0] / n, y = q[1] / n, z = q[2] / n, w = q[3] / n;
        Mat const R = {(1 - 2 * (y * y + z * z)) * s[0], 2 * (x * y - z * w) * s[1], 2 * (x * z + y * w) * s[2], t[0],
            2 * (x * y + z * w) * s[0], (1 - 2 * (x * x + z * z)) * s[1], 2 * (y * z - x * w) * s[2], t[1],
            2 * (x * z - y * w) * s[0], 2 * (y * z + x * w) * s[1], (1 - 2 * (x * x + y * y)) * s[2], t[2]};
        if (i == 0 || bs[i].parent >= static_cast<int>(i)) { M[i] = R; continue; }
        Mat const& p = M[static_cast<std::size_t>(bs[i].parent)]; Mat& o = M[i];
        for (std::size_t r = 0; r < 3; ++r) for (std::size_t c = 0; c < 4; ++c)
            o[r * 4 + c] = p[r * 4] * R[c] + p[r * 4 + 1] * R[4 + c] + p[r * 4 + 2] * R[8 + c] + (c == 3 ? p[r * 4 + 3] : 0);
    }
    return M;
}
struct Part { std::shared_ptr<File> f; bool face; };
inline void skin(std::vector<Part> const& parts, std::vector<Mat> const& M, unsigned hidden, int who, std::vector<Face>& out) {
    std::vector<Pt> pts;
    for (Part const& part : parts) {
        if (!part.f) continue;
        for (Mesh const& m : part.f->meshes) for (int half = 0; half < (m.mirror ? 2 : 1); ++half) {
            pts.clear();
            for (Vert const& v : m.verts) {
                float p[3] {}, n[3] {};
                for (int h = 0; h < 2; ++h) {
                    if (h && v.w[1] == 0 && v.p[3] == 0 && v.p[4] == 0 && v.p[5] == 0) continue;
                    unsigned k = half ? v.ref[h] >> 7 & 0x7f : v.ref[h] & 0x7f;
                    if (m.flag & 0x80 && k < m.table.size()) k = m.table[k];
                    if (k >= M.size()) k = 0;
                    float q[3] = {v.p[h * 3], v.p[h * 3 + 1], v.p[h * 3 + 2]}, u[3] = {v.n[h * 3], v.n[h * 3 + 1], v.n[h * 3 + 2]};
                    unsigned const ax = half ? v.ref[h] >> 14 : 0;
                    if (ax) { q[ax - 1] = -q[ax - 1]; u[ax - 1] = -u[ax - 1]; }
                    Mat const& b = M[k];
                    for (std::size_t r = 0; r < 3; ++r) { p[r] += b[r * 4] * q[0] + b[r * 4 + 1] * q[1] + b[r * 4 + 2] * q[2] + v.w[h] * b[r * 4 + 3]; n[r] += b[r * 4] * u[0] + b[r * 4 + 1] * u[1] + b[r * 4 + 2] * u[2]; }
                }
                pts.push_back({p[0], p[1], p[2], n[0], n[1], n[2]});
            }
            std::vector<Tex const*> tx;
            for (std::string const& n : m.texs) {
                Tex const* t = nullptr; auto i = part.f->texs.find(n);
                if (i != part.f->texs.end()) t = &i->second;
                else for (Part const& o : parts) if (!t && o.f) { i = o.f->texs.find(n); if (i != o.f->texs.end()) t = &i->second; }
                tx.push_back(t);
            }
            for (Tri const& t : m.tris) {
                if (t.kind > 0 && t.kind < 32 && hidden >> t.kind & 1u) continue;
                Face f; f.who = who; f.tex = t.tex >= 0 && t.tex < static_cast<int>(tx.size()) ? tx[static_cast<std::size_t>(t.tex)] : nullptr;
                std::memcpy(f.uv, t.uv, sizeof f.uv); bool sane = true;
                for (int i = 0; i < 3; ++i) { Pt const& q = f.c[i] = pts[static_cast<std::size_t>(t.v[i])]; sane = sane && std::fabs(q.x) < 60 && std::fabs(q.y) < 60 && std::fabs(q.z) < 60; }
                if (sane) out.push_back(f);
            }
        }
    }
}

class Ride {
    Drawer& d_;
public:
    std::string error;
    struct Frame { float x = 0, z = 0, r = 1, y0 = 0, y1 = 0; };       // the axis it turns on, how far it reaches from there, and its top and bottom
private:
    std::map<std::string, Frame> frames_;
    static std::string key(int n, Rider const& r) { std::string s = std::to_string(n) + "/" + std::to_string(r.race) + "/" + std::to_string(r.face); for (int p : r.piece) s += "/" + std::to_string(p); return s; }
public:
    explicit Ride(Drawer& d) : d_(d) {}
    void forget() { frames_.clear(); }
    // how long one round of it takes: 1 stands, 3 runs
    std::string loop_in(std::string const& p, std::vector<std::string> const& names, float& secs) const {
        secs = 0; FILE* h = p.empty() ? nullptr : std::fopen((d_.root() + p).c_str(), "rb");
        if (!h) return {};
        std::map<std::string, float> has; long at = 0; unsigned char b[26];
        for (int i = 0; i < 4000 && std::fseek(h, at, SEEK_SET) == 0 && std::fread(b, 1, 26, h) >= 16; ++i) {
            std::uint32_t w; std::memcpy(&w, b + 4, 4); long const size = static_cast<long>(w >> 7 & 0x7ffff) * 16;
            if (size < 16) break;
            if ((w & 0x7f) == 0x2b && size > 32) { float sp; std::memcpy(&sp, b + 22, 4); int const fr = b[20] | b[21] << 8; float const s = sp > 0.001f && sp < 100 ? static_cast<float>(fr - 1) / (30 * sp) : 0; float& x = has[std::string(reinterpret_cast<char*>(b), 3)]; x = std::max(x, s); }
            at += size;
        }
        std::fclose(h);
        for (std::string const& k : names) if (has.count(k)) { secs = has[k]; return k; }
        return {};
    }
    std::string loop(int n, int which, float& secs, int race = 1) const {
        Scene const s = scene(n, race);
        if (s.kind == 4) return loop_in(d_.where(Drawer::head(race) - 39), {which == 3 ? "run" : "idl"}, secs);
        if (s.kind == 2) { float t = 0; loop_in(d_.where(action(race) + 4), {"ci1"}, secs); std::string const k = loop_in(d_.where(s.moves), {"ci1", "idl"}, t); return k; }
        return loop_in(d_.where(s.moves), which == 3 ? std::vector<std::string>{s.runs, "wlk"} : std::vector<std::string>{s.stands, "chi", "idl"}, secs);
    }
    static void grow(std::vector<Mat>& M, float k) { if (k != 1) for (Mat& m : M) for (float& v : m) v *= k; }
    // both of them at one moment (when: 0 to 1, all through the round)
    bool build(int n, Rider const& r, bool moving, float when, std::vector<Face>& out) {
        if (r.race < 1 || r.race > 8) { error = "not a race I know"; return false; }
        Scene const sc = scene(n, r.race); int const head = Drawer::head(r.race);
        std::vector<Mat> M; Saddle s;
        if (sc.kind != 4) {
            std::vector<Part> thing; for (int b : sc.bodies) { auto f = d_.file(b); if (f) thing.push_back({f, false}); }
            if (thing.empty() || thing[0].f->bones.empty()) { error = "there's nothing with that number"; return false; }
            s = saddle(d_.root() + d_.where(sc.bodies[0]), r.race); if (sc.kind != 0) s.size = 1;
            float no; std::string const k = loop(n, moving ? 3 : 1, no, r.race);
            File const mm = k.empty() ? File() : d_.pose(d_.where(sc.moves), k.c_str(), when);
            M = bones(thing[0].f->bones, {&mm}, nullptr); grow(M, s.size);
            std::size_t const before = out.size(); skin(thing, M, 0, 0, out);
            if (out.size() == before) { error = "there's nothing to draw of it"; return false; }
            if (sc.kind == 3 && s.size == 1) {}              // (a rod is made for its race: each race has its own)
        }
        auto const sk = d_.file(head - 40);
        if (!sk || sk->bones.size() < 3 || (sc.kind == 0 && !s.ok)) return sc.kind != 4;      // (the mount alone)
        float mine = 1; { Saddle const q = saddle(d_.root() + d_.where(head - 40), r.race); mine = q.size; }      // (someone of middle size of that race)
        Mat seat {}; bool const sits = sc.kind == 0;
        if (sits) {                                          // the seat, where the mount has it at this moment
            Mat const& b = M[static_cast<std::size_t>(s.bone) < M.size() ? static_cast<std::size_t>(s.bone) : 0];
            float const a = -1.5707963f + s.turn, c = std::cos(a), q = std::sin(a);
            seat = {c, 0, q, 0, 0, 1, 0, 0, -q, 0, c, 0};
            for (std::size_t i = 0; i < 3; ++i) seat[i * 4 + 3] = (b[i * 4] * s.at[0] + b[i * 4 + 1] * s.at[1] + b[i * 4 + 2] * s.at[2] + b[i * 4 + 3]) / mine;
            seat[7] -= 0.1f;
        }
        File const idle = d_.pose(d_.where(head - 39), "idl", 0), idle2 = d_.pose(d_.where(head - 36), "idl", 0);
        File ride, more, leg;
        if (sc.kind == 4) {
            char const* k = moving ? "run" : "idl"; ride = d_.pose(d_.where(head - 39), k, when); more = d_.pose(d_.where(head - 40), k, when); leg = d_.pose(d_.where(head - 37), k, when);
        } else {
            std::string const way = sc.kind == 1 ? std::string(moving ? "run" : "chi") : sc.kind == 2 ? "ci1" : sc.kind == 3 ? sc.stands : std::to_string(s.way) + (moving ? "un" : "hi");
            int const at = action(r.race) + (sc.kind == 2 ? 4 : sc.kind == 3 ? 1 : 5);
            ride = d_.pose(d_.where(at), way.c_str(), when); more = d_.pose(d_.where(at + 64), way.c_str(), when);
            if (ride.motions.empty()) ride = d_.pose(d_.where(at), "chi", when);
        }
        std::vector<Mat> R = bones(sk->bones, {&idle2, &idle, &more, &leg, &ride}, sits ? &seat : nullptr); grow(R, mine);
        std::vector<Part> parts; parts.push_back({d_.file((r.race == 6 && d_.tara() ? d_.tara() : head - 32) + r.face), true});
        for (int i = 0; i < 5; ++i) { auto f = d_.file(Drawer::armour(r.race, i, r.piece[i])); if (!f) f = d_.file(Drawer::armour(r.race, i, 0)); parts.push_back({f, false}); }
        unsigned hidden = 0; bool empty = false;
        for (Part const& p : parts) if (p.f) for (Mesh const& m : p.f->meshes) {
            if (r.hollow && !p.face && (m.cover == 4 || m.cover == 6)) empty = true;
            switch (m.cover) { case 2: hidden |= 2; break; case 4: hidden |= 14; break; case 5: hidden |= 30; break; case 18: hidden |= 32; break; case 34: hidden |= 128; break; case 50: hidden |= 64; break; default: break; }
        }
        if (empty) parts.erase(parts.begin());
        skin(parts, R, hidden, 1, out);
        return true;
    }
    // the room it takes, all through its moves and whichever way it faces, so it stays the same size and is never cut off
    Frame frame(int n, Rider const& r) {
        std::string const k = key(n, r); auto const i = frames_.find(k); if (i != frames_.end()) return i->second;
        std::vector<Face> f; std::vector<Face> all;
        for (int m = 0; m < 2; ++m) for (int j = 0; j < 4; ++j) { f.clear(); if (!build(n, r, m == 1, static_cast<float>(j) / 4, f)) return {}; all.insert(all.end(), f.begin(), f.end()); }
        float lo[3] = {1e9f, 1e9f, 1e9f}, hi[3] = {-1e9f, -1e9f, -1e9f};
        for (Face const& q : all) for (Pt const& p : q.c) { float const v[3] = {p.x, p.y, p.z}; for (int a = 0; a < 3; ++a) { lo[a] = std::fmin(lo[a], v[a]); hi[a] = std::fmax(hi[a], v[a]); } }
        Frame o; o.x = (lo[0] + hi[0]) / 2; o.z = (lo[2] + hi[2]) / 2; o.y0 = lo[1]; o.y1 = hi[1]; o.r = 0.1f;
        for (Face const& q : all) for (Pt const& p : q.c) o.r = std::fmax(o.r, std::hypot(p.x - o.x, p.z - o.z));
        return frames_[k] = o;
    }
    // how many yalms the picture is across
    static float span(Frame const& f, float tilt) {
        float const tall = (f.y1 - f.y0) * std::cos(tilt) + 2 * f.r * std::sin(tilt);
        return std::fmax(2 * f.r, tall) * 1.06f;
    }
    // the picture: size x size, blue green red alpha. turn: as in lookdraw (0 = facing you)
    bool draw(int n, Rider const& r, bool moving, float when, float turn, float tilt, int size, Bytes& out) {
        error.clear(); std::vector<Face> faces;
        if (!build(n, r, moving, when, faces)) return false;
        if (faces.empty()) { error = "nothing to draw"; return false; }
        Frame const fr = frame(n, r);
        int const Q = 3, W = size * Q; float const s = W / span(fr, tilt), ca = std::cos(turn - 1.5707963f), sa = std::sin(turn - 1.5707963f), ct = std::cos(tilt), st = std::sin(tilt), my = (fr.y0 + fr.y1) / 2;
        for (Face& f : faces) for (Pt& q : f.c) {
            float const x = q.x - fr.x, z = q.z - fr.z, y = q.y - my, nx = q.nx, nz = q.nz;
            float const X = ca * x + sa * z, Z = -sa * x + ca * z, NX = ca * nx + sa * nz, NZ = -sa * nx + ca * nz, NY = q.ny;
            q.x = X; q.y = ct * y + st * Z; q.z = ct * Z - st * y; q.nx = NX; q.ny = ct * NY + st * NZ; q.nz = ct * NZ - st * NY;
        }
        std::size_t const all = static_cast<std::size_t>(W) * static_cast<std::size_t>(W);
        std::vector<float> zb(all, -1e9f), im(all * 4, 0.0f); std::vector<signed char> who(all, -1);
        float const L[3] = {-0.35f, -0.72f, 0.60f};          // (from above, a little to the left)
        for (Face const& f : faces) {
            float x[3], y[3];
            for (int i = 0; i < 3; ++i) { x[i] = W / 2.0f + f.c[i].x * s; y[i] = W / 2.0f + f.c[i].y * s; }
            int const x0 = std::max(0, static_cast<int>(std::floor(std::min({x[0], x[1], x[2]})))), x1 = std::min(W - 1, static_cast<int>(std::ceil(std::max({x[0], x[1], x[2]}))));
            int const y0 = std::max(0, static_cast<int>(std::floor(std::min({y[0], y[1], y[2]})))), y1 = std::min(W - 1, static_cast<int>(std::ceil(std::max({y[0], y[1], y[2]}))));
            float const den = (y[1] - y[2]) * (x[0] - x[2]) + (x[2] - x[1]) * (y[0] - y[2]);
            if (std::fabs(den) < 1e-9f) continue;
            for (int py = y0; py <= y1; ++py) for (int px = x0; px <= x1; ++px) {
                float const gx = px + 0.5f, gy = py + 0.5f;
                float const a0 = ((y[1] - y[2]) * (gx - x[2]) + (x[2] - x[1]) * (gy - y[2])) / den, a1 = ((y[2] - y[0]) * (gx - x[2]) + (x[0] - x[2]) * (gy - y[2])) / den, a2 = 1 - a0 - a1;
                if (a0 < -1e-4f || a1 < -1e-4f || a2 < -1e-4f) continue;
                float const z = a0 * f.c[0].z + a1 * f.c[1].z + a2 * f.c[2].z; std::size_t const at = static_cast<std::size_t>(py) * static_cast<std::size_t>(W) + static_cast<std::size_t>(px);
                if (z <= zb[at]) continue;
                float col[4] = {128, 128, 128, 255};
                if (Tex const* t = f.tex) {
                    float u = a0 * f.uv[0] + a1 * f.uv[2] + a2 * f.uv[4], v = a0 * f.uv[1] + a1 * f.uv[3] + a2 * f.uv[5];
                    u -= std::floor(u); v -= std::floor(v); if (!(u >= 0 && u <= 1 && v >= 0 && v <= 1)) u = v = 0;
                    float fx = u * t->w - 0.5f, fy = v * t->h - 0.5f; int const ix = static_cast<int>(std::floor(fx)), iy = static_cast<int>(std::floor(fy)); fx -= ix; fy -= iy;
                    int const X0 = (ix + t->w) % t->w, X1 = (ix + 1) % t->w, Y0 = (iy + t->h) % t->h, Y1 = (iy + 1) % t->h; unsigned char const* q = t->px.data();
                    for (int c = 0; c < 4; ++c) col[c] = (q[(Y0 * t->w + X0) * 4 + c] * (1 - fx) + q[(Y0 * t->w + X1) * 4 + c] * fx) * (1 - fy) + (q[(Y1 * t->w + X0) * 4 + c] * (1 - fx) + q[(Y1 * t->w + X1) * 4 + c] * fx) * fy;
                }
                if (col[3] < 60) continue;
                float nx = a0 * f.c[0].nx + a1 * f.c[1].nx + a2 * f.c[2].nx, ny = a0 * f.c[0].ny + a1 * f.c[1].ny + a2 * f.c[2].ny, nz = a0 * f.c[0].nz + a1 * f.c[1].nz + a2 * f.c[2].nz;
                float const len = std::sqrt(nx * nx + ny * ny + nz * nz) + 1e-6f;
                float d = (nx * L[0] + ny * L[1] + nz * L[2]) / len; d = 0.5f + 0.5f * d;       // (soft: no side goes black)
                float const k = 1.0f + 1.15f * d * d;        // (the game's pictures are made to be shown twice as bright)
                for (int c = 0; c < 3; ++c) { float v = col[c] * k / 255; v = v < 0.7f ? v : 0.7f + 0.3f * (1 - std::exp(-(v - 0.7f) / 0.3f)); im[at * 4 + static_cast<std::size_t>(c)] = v * 255; }      // (bright parts bend instead of going white)
                im[at * 4 + 3] = 255; zb[at] = z; who[at] = static_cast<signed char>(f.who);
            }
        }
        // a thin dark line round it all, and a softer one where the rider is in front of the mount, so both can be made out when small
        std::vector<float> const plain = im; int const e = Q;
        for (int y = 0; y < W; ++y) for (int x = 0; x < W; ++x) {
            std::size_t const at = static_cast<std::size_t>(y) * static_cast<std::size_t>(W) + static_cast<std::size_t>(x);
            bool near_ = false, rim = false;
            for (int k = 0; k < 8 && !near_; ++k) {
                static int const dx[8] = {1, -1, 0, 0, 1, 1, -1, -1}, dy[8] = {0, 0, 1, -1, 1, -1, 1, -1};
                int const g = k < 4 ? e : e * 7 / 10, X = x + dx[k] * g, Y = y + dy[k] * g; if (X < 0 || Y < 0 || X >= W || Y >= W) continue;
                std::size_t const o = static_cast<std::size_t>(Y) * static_cast<std::size_t>(W) + static_cast<std::size_t>(X);
                if (who[at] < 0 && who[o] >= 0) near_ = true;
                if (who[at] == 0 && who[o] == 1 && zb[o] > zb[at]) rim = true;
            }
            if (near_) { im[at * 4] = im[at * 4 + 1] = im[at * 4 + 2] = 12; im[at * 4 + 3] = 205; }
            else if (rim) for (std::size_t c = 0; c < 3; ++c) im[at * 4 + c] = plain[at * 4 + c] * 0.4f;
        }
        out.assign(static_cast<std::size_t>(size) * static_cast<std::size_t>(size) * 4, 0);
        for (int y = 0; y < size; ++y) for (int x = 0; x < size; ++x) {
            float c[4] {};
            for (int k = 0; k < Q * Q; ++k) { float const* p = &im[(static_cast<std::size_t>(y * Q + k / Q) * static_cast<std::size_t>(W) + static_cast<std::size_t>(x * Q + k % Q)) * 4]; for (int j = 0; j < 3; ++j) c[j] += p[j] * p[3]; c[3] += p[3]; }
            unsigned char* o = &out[static_cast<std::size_t>(y * size + x) * 4];
            for (int j = 0; j < 3; ++j) o[2 - j] = static_cast<unsigned char>(c[3] > 0 ? std::fmin(255.0f, c[j] / c[3]) : 0);
            o[3] = static_cast<unsigned char>(c[3] / (Q * Q));
        }
        return true;
    }
};
}
