// walkpath.h - MiniMap's route finder: reads a walk file (see navpack.py: the ground of a zone as flat pieces, from the
// LandSandBoat navmeshes) and finds the shortest walk between two spots: A* over the pieces, then the corners pulled tight.
// Spots are Windower's: x east, y north, z height (FFXI's own height, so down is up; only differences matter here).
#pragma once
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <string>
#include <vector>
#include <unordered_map>
#include <algorithm>
#include <cstdlib>

namespace walkpath {

struct P3 { float x, y, z; };

class Walk {
public:
    std::string error;
    bool loaded() const { return !box_.empty(); }

    bool open(char const* path) {
        clear();
        FILE* f = std::fopen(path, "rb");
        if (!f) { error = "no walk file for this zone"; return false; }
        std::vector<unsigned char> d;
        unsigned char buf[65536]; size_t n;
        while ((n = std::fread(buf, 1, sizeof buf, f)) > 0) d.insert(d.end(), buf, buf + n);
        std::fclose(f);
        if (d.size() < 20 || d[0] != 'M' || d[1] != 'M' || d[2] != 'N' || d[3] != '1') { error = "not a walk file"; return false; }
        auto u32 = [&](size_t o) { return uint32_t(d[o]) | uint32_t(d[o + 1]) << 8 | uint32_t(d[o + 2]) << 16 | uint32_t(d[o + 3]) << 24; };
        uint32_t nv = u32(4), np = u32(8), nl = u32(12), nj = u32(16);
        size_t o = 20; bool bad = false;
        auto vint = [&]() -> uint32_t { uint32_t r = 0; int s = 0; while (o < d.size()) { unsigned char c = d[o++]; r |= uint32_t(c & 0x7f) << s; if (!(c & 0x80)) return r; s += 7; if (s > 28) break; } bad = true; return 0; };
        auto zz = [&]() -> int32_t { uint32_t u = vint(); return (u & 1) ? -int32_t(u >> 1) - 1 : int32_t(u >> 1); };
        if (nv > 4000000 || np > 4000000) { error = "walk file too big"; return false; }
        v_.resize(nv);
        int32_t lx = 0, ly = 0, lz = 0;
        for (uint32_t i = 0; i < nv && !bad; ++i) { lx += zz(); ly += zz(); lz += zz(); v_[i] = {lx / 2.f, ly / 2.f, lz / 2.f}; }
        start_.resize(np + 1); int32_t li = 0;
        for (uint32_t i = 0; i < np && !bad; ++i) {
            start_[i] = uint32_t(idx_.size());
            if (o >= d.size()) { bad = true; break; }
            unsigned c = d[o++];
            for (unsigned k = 0; k < c; ++k) { li += zz(); if (li < 0 || uint32_t(li) >= nv) { bad = true; break; } idx_.push_back(uint32_t(li)); }
        }
        start_[np] = uint32_t(idx_.size());
        if (bad) { error = "walk file is broken"; clear(); return false; }
        // the pieces' own edges: the same two corners the other way round
        std::unordered_map<uint64_t, uint32_t> edge; edge.reserve(idx_.size() * 2);
        for (uint32_t p = 0; p < np; ++p) for (uint32_t k = start_[p]; k < start_[p + 1]; ++k) edge[key(idx_[k], idx_[next(p, k)])] = p;
        std::vector<std::vector<Link>> L(np);
        for (uint32_t p = 0; p < np; ++p) for (uint32_t k = start_[p]; k < start_[p + 1]; ++k) {
            auto it = edge.find(key(idx_[next(p, k)], idx_[k]));
            if (it != edge.end() && it->second != p) L[p].push_back({it->second, idx_[k], idx_[next(p, k)], 0});
        }
        for (uint32_t i = 0; i < nl + nj && !bad; ++i) {
            uint32_t a = vint(), b = vint(), x = vint(), y = vint();
            if (a >= np || b >= np || x >= nv || y >= nv) { bad = true; break; }
            L[a].push_back({b, x, y, uint8_t(i >= nl)});
        }
        if (bad) { error = "walk file is broken"; clear(); return false; }
        first_.resize(np + 1);
        for (uint32_t p = 0; p < np; ++p) { first_[p] = uint32_t(links_.size()); links_.insert(links_.end(), L[p].begin(), L[p].end()); }
        first_[np] = uint32_t(links_.size());
        // boxes, and a grid of 8-yalm cells to find pieces by
        box_.resize(np); float x0 = 1e9f, y0 = 1e9f, x1 = -1e9f, y1 = -1e9f;
        for (uint32_t p = 0; p < np; ++p) {
            Box b {1e9f, 1e9f, -1e9f, -1e9f};
            for (uint32_t k = start_[p]; k < start_[p + 1]; ++k) { P3 const& q = v_[idx_[k]]; b.x0 = std::min(b.x0, q.x); b.y0 = std::min(b.y0, q.y); b.x1 = std::max(b.x1, q.x); b.y1 = std::max(b.y1, q.y); }
            box_[p] = b; x0 = std::min(x0, b.x0); y0 = std::min(y0, b.y0); x1 = std::max(x1, b.x1); y1 = std::max(y1, b.y1);
        }
        gx_ = x0; gy_ = y0; gw_ = int((x1 - x0) / CELL) + 1; gh_ = int((y1 - y0) / CELL) + 1;
        std::vector<uint32_t> cnt(size_t(gw_) * gh_ + 1, 0);
        for (int pass = 0; pass < 2; ++pass) {
            for (uint32_t p = 0; p < np; ++p) {
                Box const& b = box_[p];
                for (int cy = cell_y(b.y0); cy <= cell_y(b.y1); ++cy) for (int cx = cell_x(b.x0); cx <= cell_x(b.x1); ++cx) {
                    size_t c = size_t(cy) * gw_ + cx;
                    if (pass == 0) ++cnt[c + 1]; else cell_[cfill_[c]++] = p;
                }
            }
            if (pass == 0) { for (size_t c = 1; c < cnt.size(); ++c) cnt[c] += cnt[c - 1]; cfirst_ = cnt; cfill_ = cnt; cell_.resize(cnt.back()); }
        }
        g_.assign(np, 0); from_.assign(np, 0); at_.assign(np, {0, 0, 0}); seen_.assign(np, 0); shut_.assign(np, 0);
        return true;
    }

    // the ground under (or nearest to) a spot: the piece, and the spot put on it. -1: nothing near
    int locate(float x, float y, float z, P3& on, float reach = 12.f) const {
        int best = -1; float bd = 1e9f;
        for (int cy = cell_y(y - 0.01f); cy <= cell_y(y + 0.01f); ++cy) for (int cx = cell_x(x - 0.01f); cx <= cell_x(x + 0.01f); ++cx) {
            if (!in_grid(cx, cy)) continue;
            size_t c = size_t(cy) * gw_ + cx;
            for (uint32_t i = cfirst_[c]; i < cfirst_[c + 1]; ++i) {
                uint32_t p = cell_[i];
                if (!inside(p, x, y)) continue;
                float h = height(p, x, y), dd = std::fabs(h - z);
                if (dd < bd) { bd = dd; best = int(p); on = {x, y, h}; }
            }
        }
        if (best >= 0 && bd < 8.f) return best;
        // not standing on anything: the nearest edge close by
        int r = int(reach / CELL) + 1; float bd2 = 1e9f; int best2 = -1; P3 on2 {};
        for (int cy = cell_y(y) - r; cy <= cell_y(y) + r; ++cy) for (int cx = cell_x(x) - r; cx <= cell_x(x) + r; ++cx) {
            if (!in_grid(cx, cy)) continue;
            size_t c = size_t(cy) * gw_ + cx;
            for (uint32_t i = cfirst_[c]; i < cfirst_[c + 1]; ++i) {
                uint32_t p = cell_[i];
                for (uint32_t k = start_[p]; k < start_[p + 1]; ++k) {
                    P3 const& a = v_[idx_[k]]; P3 const& b = v_[idx_[next(p, k)]];
                    float ex = b.x - a.x, ey = b.y - a.y, l = ex * ex + ey * ey;
                    float t = l > 0 ? std::max(0.f, std::min(1.f, ((x - a.x) * ex + (y - a.y) * ey) / l)) : 0.f;
                    P3 q {a.x + ex * t, a.y + ey * t, a.z + (b.z - a.z) * t};
                    float dd = (q.x - x) * (q.x - x) + (q.y - y) * (q.y - y) + 0.25f * (q.z - z) * (q.z - z);
                    if (dd < bd2) { bd2 = dd; best2 = int(p); on2 = q; }
                }
            }
        }
        if (best2 >= 0 && bd2 <= reach * reach) {
            // a hair inside the piece, so the walk starts on it
            float cx = 0, cy2 = 0; uint32_t n = start_[best2 + 1] - start_[best2];
            for (uint32_t k = start_[best2]; k < start_[best2 + 1]; ++k) { cx += v_[idx_[k]].x; cy2 += v_[idx_[k]].y; }
            cx /= float(n); cy2 /= float(n);
            on2.x += (cx - on2.x) * 0.02f; on2.y += (cy2 - on2.y) * 0.02f; on2.z = height(uint32_t(best2), on2.x, on2.y);
            on = on2; return best2;
        }
        if (best >= 0) return best;
        return -1;
    }

    // a spot you got stuck at: walks avoid the ground around it from now on (until clear_avoid)
    int avoid(float x, float y, float z, float r) {
        if (!loaded()) return 0;
        if (pen_.size() != box_.size()) pen_.assign(box_.size(), 0.f);
        int n = 0;
        for (int cy = cell_y(y - r); cy <= cell_y(y + r); ++cy) for (int cx = cell_x(x - r); cx <= cell_x(x + r); ++cx) {
            size_t c = size_t(cy) * gw_ + cx;
            for (uint32_t i = cfirst_[c]; i < cfirst_[c + 1]; ++i) {
                uint32_t p = cell_[i];
                if (pen_[p] > 0) continue;
                P3 m = centre(p);
                bool close = (m.x - x) * (m.x - x) + (m.y - y) * (m.y - y) <= r * r || inside(p, x, y);
                if (close && std::fabs(m.z - z) < 6.f) { pen_[p] = 30.f; ++n; }
            }
        }
        return n;
    }
    void clear_avoid() { pen_.clear(); }

    // every height there's ground at (x, y), one per floor; near the spot if there's none right there
    std::vector<P3> spots(float x, float y) const {
        std::vector<P3> r;
        for (int cy = cell_y(y - 0.01f); cy <= cell_y(y + 0.01f); ++cy) for (int cx = cell_x(x - 0.01f); cx <= cell_x(x + 0.01f); ++cx) {
            if (!in_grid(cx, cy)) continue;
            size_t c = size_t(cy) * gw_ + cx;
            for (uint32_t i = cfirst_[c]; i < cfirst_[c + 1]; ++i) {
                uint32_t p = cell_[i];
                if (!inside(p, x, y)) continue;
                float h = height(p, x, y); bool dup = false;
                for (P3 const& q : r) if (std::fabs(q.z - h) < 3.f) dup = true;
                if (!dup) r.push_back({x, y, h});
            }
        }
        if (r.empty()) {
            // nearest ground, looking further out step by step
            for (float reach : {6.f, 16.f, 40.f}) {
                std::vector<P3> got;
                for (float z : {-200.f, -100.f, 0.f, 100.f, 200.f}) {
                    P3 on; if (locate_far(x, y, z, on, reach)) { bool dup = false; for (P3 const& q : got) if (std::fabs(q.z - on.z) < 3.f && std::fabs(q.x - on.x) + std::fabs(q.y - on.y) < 2.f) dup = true; if (!dup) got.push_back(on); }
                }
                if (!got.empty()) return got;
            }
        }
        return r;
    }

    // the walk from a to b: corners, a first. Empty: no way there (why says)
    std::vector<P3> route(P3 a, P3 b, std::string& why) {
        std::vector<P3> out;
        if (!loaded()) { why = error.empty() ? "no walk file" : error; return out; }
        P3 sa, sb;
        int pa = locate(a.x, a.y, a.z, sa), pb = locate(b.x, b.y, b.z, sb);
        if (pa < 0) { why = "you're not on any ground I know"; return out; }
        if (pb < 0) { why = "there's no ground there"; return out; }
        std::vector<uint32_t> polys; std::vector<uint32_t> via;      // via: the link taken into each piece after the first
        if (!search(uint32_t(pa), uint32_t(pb), sa, sb, polys, via)) { why = "no way to walk there from here"; return out; }
        // portals, left and right as you walk through them
        std::vector<P3> left, right; std::vector<uint8_t> jump;
        left.push_back(sa); right.push_back(sa); jump.push_back(0);
        for (size_t i = 1; i < polys.size(); ++i) {
            Link const& l = links_[via[i]];
            P3 p = v_[l.a], q = v_[l.b];
            if (l.jump) { left.push_back(p); right.push_back(p); jump.push_back(0); left.push_back(q); right.push_back(q); jump.push_back(1); continue; }
            P3 c = centre(polys[i - 1]), m {(p.x + q.x) / 2, (p.y + q.y) / 2, 0};
            if (cross(c, m, p) > 0) std::swap(p, q);            // p on the right, walking from the piece's middle through the gap
            // keep a little off the walls
            float ex = q.x - p.x, ey = q.y - p.y, el = std::sqrt(ex * ex + ey * ey);
            if (el > 1.2f) { float s = std::min(0.4f, el * 0.25f) / el; p.x += ex * s; p.y += ey * s; q.x -= ex * s; q.y -= ey * s; }
            right.push_back(p); left.push_back(q); jump.push_back(0);
        }
        left.push_back(sb); right.push_back(sb); jump.push_back(0);

        funnel(left, right, out);
        tighten(out, left, jump);
        return out;
    }

private:
    struct Link { uint32_t to, a, b; uint8_t jump; };
    struct Box { float x0, y0, x1, y1; };
    static constexpr float CELL = 8.f;
    std::vector<P3> v_; std::vector<uint32_t> idx_, start_, first_; std::vector<Link> links_; std::vector<Box> box_;
    float gx_ = 0, gy_ = 0; int gw_ = 0, gh_ = 0; std::vector<uint32_t> cfirst_, cfill_, cell_;
    std::vector<float> pen_;
    std::vector<float> g_; std::vector<uint32_t> from_; std::vector<P3> at_; std::vector<uint32_t> seen_; std::vector<uint32_t> shut_; uint32_t stamp_ = 0;

    void clear() { pen_.clear(); v_.clear(); idx_.clear(); start_.clear(); first_.clear(); links_.clear(); box_.clear(); cfirst_.clear(); cfill_.clear(); cell_.clear(); }
    static uint64_t key(uint32_t a, uint32_t b) { return uint64_t(a) << 32 | b; }
    uint32_t next(uint32_t p, uint32_t k) const { return k + 1 < start_[p + 1] ? k + 1 : start_[p]; }
    int cell_x(float x) const { return std::max(0, std::min(gw_ - 1, int((x - gx_) / CELL))); }
    int cell_y(float y) const { return std::max(0, std::min(gh_ - 1, int((y - gy_) / CELL))); }
    bool in_grid(int cx, int cy) const { return cx >= 0 && cy >= 0 && cx < gw_ && cy < gh_; }
    static float cross(P3 const& o, P3 const& a, P3 const& b) { return (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x); }
    static float dist(P3 const& a, P3 const& b) { float dx = a.x - b.x, dy = a.y - b.y, dz = a.z - b.z; return std::sqrt(dx * dx + dy * dy + dz * dz); }
    P3 centre(uint32_t p) const { P3 c {0, 0, 0}; float n = float(start_[p + 1] - start_[p]); for (uint32_t k = start_[p]; k < start_[p + 1]; ++k) { c.x += v_[idx_[k]].x; c.y += v_[idx_[k]].y; c.z += v_[idx_[k]].z; } c.x /= n; c.y /= n; c.z /= n; return c; }
    bool inside(uint32_t p, float x, float y) const {
        Box const& b = box_[p];
        if (x < b.x0 || x > b.x1 || y < b.y0 || y > b.y1) return false;
        bool in = false;
        for (uint32_t k = start_[p]; k < start_[p + 1]; ++k) {
            P3 const& a = v_[idx_[k]]; P3 const& c = v_[idx_[next(p, k)]];
            if ((a.y > y) != (c.y > y) && x < (c.x - a.x) * (y - a.y) / (c.y - a.y) + a.x) in = !in;
        }
        return in;
    }
    float height(uint32_t p, float x, float y) const {
        // the triangle of the fan that holds the spot
        P3 const& o = v_[idx_[start_[p]]];
        for (uint32_t k = start_[p] + 1; k + 1 < start_[p + 1]; ++k) {
            P3 const& a = v_[idx_[k]]; P3 const& b = v_[idx_[k + 1]];
            float d = (a.y - b.y) * (o.x - b.x) + (b.x - a.x) * (o.y - b.y);
            if (std::fabs(d) < 1e-6f) continue;
            float u = ((a.y - b.y) * (x - b.x) + (b.x - a.x) * (y - b.y)) / d, w = ((b.y - o.y) * (x - b.x) + (o.x - b.x) * (y - b.y)) / d, t = 1 - u - w;
            if (u >= -0.01f && w >= -0.01f && t >= -0.01f) return u * o.z + w * a.z + t * b.z;
        }
        return centre(p).z;
    }
    bool locate_far(float x, float y, float z, P3& on, float reach) const { return locate(x, y, z, on, reach) >= 0; }

    bool search(uint32_t pa, uint32_t pb, P3 sa, P3 sb, std::vector<uint32_t>& polys, std::vector<uint32_t>& via) {
        if (++stamp_ == 0) { std::fill(seen_.begin(), seen_.end(), 0); std::fill(shut_.begin(), shut_.end(), 0); stamp_ = 1; }
        struct H { float f; uint32_t p; };
        std::vector<H> heap; auto less = [](H const& x, H const& y) { return x.f > y.f; };
        seen_[pa] = stamp_; g_[pa] = 0; at_[pa] = sa; from_[pa] = UINT32_MAX;
        heap.push_back({dist(sa, sb), pa});
        std::vector<uint32_t> link_in(0);
        std::unordered_map<uint32_t, uint32_t> took;          // piece -> link used to get in
        bool found = false; size_t steps = 0;
        while (!heap.empty()) {
            std::pop_heap(heap.begin(), heap.end(), less); H h = heap.back(); heap.pop_back();
            uint32_t p = h.p;
            if (shut_[p] == stamp_) continue;
            shut_[p] = stamp_;
            if (p == pb) { found = true; break; }
            if (++steps > 400000) break;
            for (uint32_t i = first_[p]; i < first_[p + 1]; ++i) {
                Link const& l = links_[i]; uint32_t q = l.to;
                if (shut_[q] == stamp_) continue;
                P3 e;
                if (l.jump) e = v_[l.b];
                else {
                    // where to cross: the point of the gap nearest the straight line on, roughly
                    P3 const& a = v_[l.a]; P3 const& b = v_[l.b];
                    float ex = b.x - a.x, ey = b.y - a.y, ll = ex * ex + ey * ey;
                    P3 t = q == pb ? sb : P3 {(at_[p].x + sb.x) / 2, (at_[p].y + sb.y) / 2, 0};
                    float s = ll > 0 ? ((t.x - a.x) * ex + (t.y - a.y) * ey) / ll : 0.5f;
                    s = std::max(0.1f, std::min(0.9f, s));
                    e = {a.x + ex * s, a.y + ey * s, a.z + (b.z - a.z) * s};
                }
                float step = dist(at_[p], e);
                if (l.jump) step = step * 1.5f + 2.f + dist(at_[p], v_[l.a]);      // a drop: only when it saves a real walk
                if (!pen_.empty() && pen_[q] > 0) step += 4.f + step * pen_[q];         // somewhere you got stuck: only if there's no other way
                float g = g_[p] + step + (q == pb ? dist(e, sb) : 0.f);
                if (seen_[q] == stamp_ && g >= g_[q]) continue;
                seen_[q] = stamp_; g_[q] = g; at_[q] = e; from_[q] = p; took[q] = i;
                heap.push_back({g + (q == pb ? 0.f : dist(e, sb)), q}); std::push_heap(heap.begin(), heap.end(), less);
            }
        }
        if (!found) return false;
        for (uint32_t p = pb; p != UINT32_MAX; p = from_[p]) { polys.push_back(p); via.push_back(p == pa ? 0 : took[p]); }
        std::reverse(polys.begin(), polys.end()); std::reverse(via.begin(), via.end());
        return true;
    }

    // can you walk straight from a to b? follows the line from piece to piece; a wall (an edge with no way through) stops it
    bool straight(P3 a, P3 b) const {
        float dx = b.x - a.x, dy = b.y - a.y, len = std::sqrt(dx * dx + dy * dy);
        if (len < 0.05f) return true;
        P3 s {a.x + dx / len * 0.05f, a.y + dy / len * 0.05f, a.z}, on;
        int p = locate_on(s.x, s.y, a.z, on);
        if (p < 0) return false;
        float t = 0;
        for (int guard = 0; guard < 4000; ++guard) {
            // where the line leaves this piece
            float best = -1; uint32_t bk = 0;
            for (uint32_t k = start_[p]; k < start_[p + 1]; ++k) {
                P3 const& e0 = v_[idx_[k]]; P3 const& e1 = v_[idx_[next(uint32_t(p), k)]];
                float ex = e1.x - e0.x, ey = e1.y - e0.y, den = dx * ey - dy * ex;
                if (std::fabs(den) < 1e-9f) continue;
                float u = ((e0.x - a.x) * ey - (e0.y - a.y) * ex) / den, w = ((e0.x - a.x) * dy - (e0.y - a.y) * dx) / den;
                if (w < -0.001f || w > 1.001f || u <= t + 1e-6f) continue;
                if (best < 0 || u > best) { best = u; bk = k; }       // the far side of a convex piece: the largest crossing
            }
            if (best < 0 || best >= 1.f) {
                // b is in this piece: on the same floor?
                if (!inside(uint32_t(p), b.x, b.y) && seg_to_poly(uint32_t(p), b) > 0.1f) return false;
                return std::fabs(height(uint32_t(p), b.x, b.y) - b.z) < 4.f;
            }
            t = best;
            P3 x {a.x + dx * t, a.y + dy * t, 0};
            P3 const& e0 = v_[idx_[bk]]; P3 const& e1 = v_[idx_[next(uint32_t(p), bk)]];
            int to = -1;
            for (uint32_t i = first_[p]; i < first_[p + 1]; ++i) {
                Link const& l = links_[i];
                if (l.jump) continue;
                P3 const& q0 = v_[l.a]; P3 const& q1 = v_[l.b];
                // the gap lies along this edge and the line goes through it
                if (seg_dist(q0, e0, e1) > 0.3f || seg_dist(q1, e0, e1) > 0.3f) continue;
                if (seg_dist(x, q0, q1) > 0.05f) continue;
                to = int(l.to); break;
            }
            if (to < 0) return false;
            p = to;
        }
        return false;
    }
    float seg_to_poly(uint32_t p, P3 const& b) const {
        float d = 1e9f;
        for (uint32_t k = start_[p]; k < start_[p + 1]; ++k) d = std::min(d, seg_dist(b, v_[idx_[k]], v_[idx_[next(p, k)]]));
        return d;
    }
    static float seg_dist(P3 const& p, P3 const& a, P3 const& b) {
        float ex = b.x - a.x, ey = b.y - a.y, l = ex * ex + ey * ey;
        float t = l > 0 ? std::max(0.f, std::min(1.f, ((p.x - a.x) * ex + (p.y - a.y) * ey) / l)) : 0.f;
        float qx = a.x + ex * t - p.x, qy = a.y + ey * t - p.y; return std::sqrt(qx * qx + qy * qy);
    }
    int locate_on(float x, float y, float z, P3& on) const {
        int best = -1; float bd = 1e9f;
        int cx = cell_x(x), cy = cell_y(y); size_t c = size_t(cy) * gw_ + cx;
        for (uint32_t i = cfirst_[c]; i < cfirst_[c + 1]; ++i) {
            uint32_t p = cell_[i];
            if (!inside(p, x, y)) continue;
            float h = height(p, x, y), dd = std::fabs(h - z);
            if (dd < bd) { bd = dd; best = int(p); on = {x, y, h}; }
        }
        return bd < 4.f ? best : -1;
    }
    // drop the corners you could walk straight past (the pieces' path can bend more than it needs to); drops stay
    void tighten(std::vector<P3>& path, std::vector<P3> const& L, std::vector<uint8_t> const& jump) const {
        if (path.size() < 3) return;
        std::vector<uint8_t> fixed(path.size(), 0);
        for (size_t i = 0; i < path.size(); ++i) for (size_t k = 0; k < L.size(); ++k)
            if (jump[k] && std::fabs(L[k].x - path[i].x) < 0.01f && std::fabs(L[k].y - path[i].y) < 0.01f) { fixed[i] = 1; if (i) fixed[i - 1] = 1; }
        std::vector<P3> out; out.push_back(path[0]);
        size_t i = 0;
        while (i + 1 < path.size()) {
            size_t j = i + 1;
            if (!fixed[i]) for (size_t k = path.size() - 1; k > i + 1; --k) {
                bool ok = true; for (size_t m = i + 1; m < k; ++m) if (fixed[m]) { ok = false; break; }
                if (ok && straight(path[i], path[k])) { j = k; break; }
            }
            out.push_back(path[j]); i = j;
        }
        path.swap(out);
    }

    // pull the walk tight through the gaps (the "simple stupid funnel")
    static void funnel(std::vector<P3> const& L, std::vector<P3> const& R, std::vector<P3>& out) {
        auto area = [](P3 const& a, P3 const& b, P3 const& c) { return (c.x - a.x) * (b.y - a.y) - (b.x - a.x) * (c.y - a.y); };
        auto same = [](P3 const& a, P3 const& b) { return std::fabs(a.x - b.x) < 1e-3f && std::fabs(a.y - b.y) < 1e-3f; };
        P3 apex = L[0], fl = L[0], fr = R[0]; size_t ai = 0, li = 0, ri = 0;
        out.push_back(apex);
        size_t n = L.size();
        for (size_t i = 1; i < n; ++i) {
            P3 const& l = L[i]; P3 const& r = R[i];
            if (area(apex, fr, r) <= 0.f) {
                if (same(apex, fr) || area(apex, fl, r) > 0.f) { fr = r; ri = i; }
                else { apex = fl; ai = li; out.push_back(apex); fl = fr = apex; li = ri = ai; i = ai; continue; }
            }
            if (area(apex, fl, l) >= 0.f) {
                if (same(apex, fl) || area(apex, fr, l) < 0.f) { fl = l; li = i; }
                else { apex = fr; ai = ri; out.push_back(apex); fl = fr = apex; li = ri = ai; i = ai; continue; }
            }
        }
        P3 const& end = L[n - 1];
        if (!same(out.back(), end) || std::fabs(out.back().z - end.z) > 0.5f) out.push_back(end);
    }
};

}  // namespace walkpath
