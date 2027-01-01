"""The trees that stand close to you, written to match src/gfx/flora.gd mesh() and its data in data/trees.json.

Each tree is one object (oak0, oak1, birch0, birch1, apple0), on the same places as the plain drawing: the trunk and
its roots, the boughs and twigs, and the clumps of leaves (or the apples). Into assets/parts/fine/leafy.glb.

The trunk is one tube through all its points, swelling at the foot into the roots. The boughs start inside the trunk and
bend a little. Each clump is a cauliflower of 5 to 7 overlapping lumps (3 to 4 for birch). Over the lumps, leaves grow
out of them like roof tiles: each leaf is one triangle standing for a small bunch, its base a few centimetres inside a
lump and its tip lifted outside it. The lumps are darker than the leaves, so the gaps read as shade.
A fixed seed gives the same tree every build.

Paint slots: bark, scar, leaf_low, leaf, leaf_high, fruit. See README.md here.
"""
import json
import math
import os
import random
import zlib

import kit
from kit import Part, add, sub, mul, dot, cross, length, norm, lerp, spline

TAU = math.tau
DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "data", "trees.json")

# lumps: how many to a clump. per_m2: leaf bunches to the square metre of a clump's surface. leaf: length of a bunch (m).
KINDS = {
    "oak": dict(trunk=8, bough=7, root=7, lumps=(5, 7), per_m2=10.5, leaf=(0.35, 0.50), width=0.55,
                trunk_slot="bark", twig_slot="bark", bough_slot="bark", root_slot="bark"),
    "birch": dict(trunk=8, bough=6, root=6, lumps=(3, 4), per_m2=40.0, leaf=(0.22, 0.32), width=0.55,
                  trunk_slot="bark", twig_slot="bark~-15", bough_slot="bark~-10", root_slot="bark~-2"),
    "apple": dict(trunk=7, bough=6, root=6, lumps=(5, 7), per_m2=70.0, leaf=(0.35, 0.50), width=0.55,
                  trunk_slot="bark~2", twig_slot="bark", bough_slot="bark", root_slot="bark~-2"),
}
LIFT = (0.095, 0.195)  # how far a bunch's tip stands off the lump under it (m): 5 to 15 cm, as the brief asks
UNDER = 0.045          # how far a bunch's base lies inside its lump (m)


def _rng(name: str) -> random.Random:
    return random.Random(zlib.crc32(name.encode()))


def _unit(rng: random.Random):
    while True:
        v = (rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 1))
        n = length(v)
        if n > 1e-3:
            return mul(v, 1.0 / n)


def _area(s) -> float:
    """About the surface of an ellipsoid with these half-widths (Knud Thomsen)."""
    p = 1.6075
    a, b, c = (abs(x) ** p for x in s)
    return 4 * math.pi * ((a * b + a * c + b * c) / 3.0) ** (1.0 / p)


def _frames(path):
    """Unit tangents and normals along a path, carried along with no twist."""
    n = len(path)
    tans = []
    for i in range(n):
        a = path[max(i - 1, 0)]
        b = path[min(i + 1, n - 1)]
        tans.append(norm(sub(b, a)))
    ref = (1.0, 0.0, 0.0) if abs(tans[0][0]) < 0.8 else (0.0, 0.0, 1.0)
    normals = [norm(cross(tans[0], ref))]
    for i in range(1, n):
        prev = normals[-1]
        nn = sub(prev, mul(tans[i], dot(prev, tans[i])))
        normals.append(norm(nn))
    return tans, normals


def tube(p: Part, pts, radii, slot, sides, rng, sub_n=3, jitter=0.05, cap0=True, cap1=True, seg_jitter=0.018):
    """A round limb through pts, sub_n rings to each step, with a bark that is a little uneven. Written here, not by kit.tube,
    so the sides are exactly as asked."""
    if len(pts) > 2 or sub_n > 1:
        path = spline(pts, sub_n) if sub_n > 1 else list(pts)
        rs = [t[0] for t in spline([(r,) for r in radii], sub_n)] if sub_n > 1 else list(radii)
    else:
        path, rs = list(pts), list(radii)
    rs = [max(r, 0.0) for r in rs]
    tans, normals = _frames(path)
    bit = [(normals[i], cross(tans[i], normals[i])) for i in range(len(path))]
    lump = [rng.uniform(-jitter, jitter) for _ in range(sides)]  # the same bumps all the way along, so the bark runs
    rings = []
    for i, c in enumerate(path):
        nrm, bn = bit[i]
        ring = []
        for k in range(sides):
            a = TAU * k / sides
            f = 1.0 + lump[k] + rng.uniform(-seg_jitter, seg_jitter)
            d = add(mul(nrm, math.cos(a)), mul(bn, math.sin(a)))
            ring.append(add(c, mul(d, rs[i] * f)))
        rings.append(ring)
    for j in range(1, len(path)):
        mid = lerp(path[j - 1], path[j], 0.5)
        for k in range(sides):
            k1 = (k + 1) % sides
            p.quad(rings[j - 1][k], rings[j - 1][k1], rings[j][k1], rings[j][k], slot, mid)
    if cap0 and rs[0] > 0:
        for k in range(sides):
            p.tri(rings[0][k], rings[0][(k + 1) % sides], path[0], slot, add(path[0], mul(tans[0], 0.05)))
    if cap1 and rs[-1] > 0:
        for k in range(sides):
            p.tri(rings[-1][k], rings[-1][(k + 1) % sides], path[-1], slot, sub(path[-1], mul(tans[-1], 0.05)))
    return path, rs


def twig(p: Part, a, b, r0: float, r1: float, slot: str, rng: random.Random) -> None:
    """A thin bough with three sides, no smoothing. Ends in a point if r1 is 0."""
    d = norm(sub(b, a))
    ref = (1.0, 0.0, 0.0) if abs(d[0]) < 0.8 else (0.0, 0.0, 1.0)
    u = norm(cross(d, ref))
    v = cross(d, u)
    off = rng.uniform(0, TAU)
    ring0 = [add(a, mul(add(mul(u, math.cos(off + TAU * k / 3)), mul(v, math.sin(off + TAU * k / 3))), r0)) for k in range(3)]
    mid = lerp(a, b, 0.5)
    if r1 > 0.0:
        ring1 = [add(b, mul(add(mul(u, math.cos(off + TAU * k / 3)), mul(v, math.sin(off + TAU * k / 3))), r1)) for k in range(3)]
        for k in range(3):
            k1 = (k + 1) % 3
            p.quad(ring0[k], ring0[k1], ring1[k1], ring1[k], slot, mid)
    else:
        for k in range(3):
            p.tri(ring0[k], ring0[(k + 1) % 3], b, slot, mid)


def _inside(q, lump) -> float:
    """How far inside an ellipsoid lump (centre, half-widths) the point is: below 1 is inside."""
    c, r = lump
    return math.sqrt(sum(((q[i] - c[i]) / r[i]) ** 2 for i in range(3)))


def fruit(p: Part, c, r: float, rng: random.Random) -> None:
    """An apple: a small lumpy ball, round enough."""
    rows, seg = 3, 6
    f = [[1.0] * seg for _ in range(rows + 1)]
    for j in range(1, rows):
        for i in range(seg):
            f[j][i] = 1.0 + rng.uniform(-0.04, 0.04)

    def at(i, j):
        th = math.pi * j / rows
        ph = TAU * (i % seg) / seg
        k = f[j][i % seg]
        return add(c, (math.sin(th) * math.cos(ph) * r * k, math.cos(th) * r * k, math.sin(th) * math.sin(ph) * r * k))

    for j in range(rows):
        for i in range(seg):
            for t in ((at(i, j), at(i + 1, j), at(i + 1, j + 1)), (at(i, j), at(i + 1, j + 1), at(i, j + 1))):
                p.tri(t[0], t[1], t[2], "fruit", c)


def lumps_of(c, s, rng: random.Random, cfg: dict):
    """The lumps of a clump: one in the middle at 0.75 of its size, the rest at 0.5 of it, out at 0.45 of the way,
    mostly up and to the sides, so that the outline is a cauliflower over about 0.92 of the room."""
    out = [(c, mul(s, 0.75))]
    for _ in range(rng.randint(*cfg["lumps"]) - 1):
        u = _unit(rng)
        u = norm((u[0], u[1] + 0.35, u[2]))
        centre = add(c, (u[0] * s[0] * 0.45, u[1] * s[1] * 0.45, u[2] * s[2] * 0.45))
        k = 0.5 * rng.uniform(0.9, 1.1)
        out.append((centre, mul(s, k)))
    return out


def lump_mesh(p: Part, lump, others, rng: random.Random, clump_c, s) -> None:
    """One lump, low-poly, with the triangles that lie wholly inside another lump of the clump left out."""
    c, r = lump
    rows, seg = 3, 6
    f = [[1.0] * seg for _ in range(rows + 1)]
    for j in range(1, rows):
        for i in range(seg):
            f[j][i] = 1.0 + rng.uniform(-0.07, 0.07)

    def at(i, j):
        th = math.pi * j / rows
        ph = TAU * (i % seg) / seg
        k = f[j][i % seg]
        return add(c, (math.sin(th) * math.cos(ph) * r[0] * k, math.cos(th) * r[1] * k, math.sin(th) * math.sin(ph) * r[2] * k))

    def hidden(t):
        return any(all(_inside(v, o) < 1.0 for v in t) for o in others)

    def band(q):
        h = (q[1] - clump_c[1]) / s[1]
        return "leaf_low" if h < -0.2 else ("leaf_high" if h > 0.5 else "leaf")

    for j in range(rows):
        for i in range(seg):
            for t in ((at(i, j), at(i + 1, j), at(i + 1, j + 1)), (at(i, j), at(i + 1, j + 1), at(i, j + 1))):
                if hidden(t):
                    continue
                cen = mul(add(add(t[0], t[1]), t[2]), 1.0 / 3.0)
                p.tri(t[0], t[1], t[2], band(cen) + "~-1", c)  # one step under the bunches on it


def bunches(p: Part, lumps, clump_c, s, n: int, cfg: dict, rng: random.Random) -> None:
    """Leaves growing out of the lumps, like roof tiles: base inside a lump, tip lifted 5 to 15 cm off it."""
    weights = [_area(r) for _, r in lumps]
    for _ in range(n):
        pick = rng.uniform(0, sum(weights))
        idx = 0
        while idx < len(weights) - 1 and pick > weights[idx]:
            pick -= weights[idx]
            idx += 1
        c, r = lumps[idx]
        P = None
        for _try in range(6):  # a point on the lump's surface that no other lump covers
            u = _unit(rng)
            q = add(c, (u[0] * r[0], u[1] * r[1], u[2] * r[2]))
            if all(_inside(q, o) >= 1.0 for j, o in enumerate(lumps) if j != idx):
                P = q
                break
        if P is None:
            continue
        N = norm((u[0] / r[0], u[1] / r[1], u[2] / r[2]))
        # downhill along the surface, so the bunches hang like tiles; any tangent where the surface is level
        down = (0.0, -1.0, 0.0)
        g = sub(down, mul(N, dot(down, N)))
        ref = (1.0, 0.0, 0.0) if abs(N[0]) < 0.9 else (0.0, 0.0, 1.0)
        T1 = norm(cross(N, ref))
        T2 = cross(N, T1)
        a = rng.uniform(0, TAU)
        side = add(mul(T1, math.cos(a)), mul(T2, math.sin(a)))
        if length(g) < 0.25:
            g = side
        T = norm(add(g, mul(side, 0.35)))
        L = rng.uniform(*cfg["leaf"])
        h = rng.uniform(*LIFT)
        sin_t = min(h / L, 0.9)
        cos_t = math.sqrt(1.0 - sin_t * sin_t)
        D = norm(add(mul(T, cos_t), mul(N, sin_t)))
        B = sub(P, mul(N, UNDER))
        Perp = norm(cross(D, N))
        w = L * cfg["width"] * 0.5
        hgt = (P[1] - clump_c[1]) / s[1]
        slot = "leaf_low" if hgt < -0.25 else ("leaf_high" if hgt > 0.45 else "leaf")
        slot += rng.choice(["", "", "~1"])
        p.tri(add(B, mul(Perp, -w)), add(B, mul(Perp, w)), add(B, mul(D, L)), slot, clump_c)


def crown(p: Part, c, s, fine: bool, cfg: dict, rng: random.Random) -> list:
    """One clump: its lumps, then its bunches. Returns the lumps (so that apples can find them)."""
    lumps = lumps_of(c, s, rng, cfg)
    for i, lump in enumerate(lumps):
        others = [o for j, o in enumerate(lumps) if j != i]
        lump_mesh(p, lump, others, rng, c, s)
    n = round(cfg["per_m2"] * _area(s) * (1.0 if fine else 0.5))
    bunches(p, lumps, c, s, n, cfg, rng)
    return lumps


def build(name: str, tree: dict) -> Part:
    kind = name.rstrip("0123456789")
    cfg = KINDS[kind]
    rng = _rng(name)
    p = Part(name)
    p.soft = {"bark", "scar", "fruit"}
    pieces = tree["pieces"]

    # the trunk: one tube through all its points, with a flare at the foot
    trunk = [q for q in pieces if q["is"] == "trunk"]
    t0 = trunk[0]
    P0 = tuple(t0["from"])
    P1 = tuple(t0["to"])
    pts = [P0, lerp(P0, P1, 0.25)] + [tuple(q["to"]) for q in trunk]
    radii = [t0["r0"], t0["r0"] * 1.16] + [q["r1"] for q in trunk]
    axis, axis_r = tube(p, pts, radii, cfg["trunk_slot"], cfg["trunk"], rng, sub_n=3, jitter=0.05, cap0=False, cap1=True)
    mark = [len(p.tris)]

    # roots: from the ground up into the foot of the trunk, arched a little
    for q in [q for q in pieces if q["is"] == "root"]:
        a, b = tuple(q["from"]), tuple(q["to"])
        mid = add(lerp(a, b, 0.5), (0.0, -0.02, 0.0))
        tube(p, [a, mid, b], [q["r0"], (q["r0"] + q["r1"]) * 0.5, q["r1"]], cfg["root_slot"], cfg["root"], rng, sub_n=2,
             jitter=0.06, cap0=True, cap1=False)

    mark.append(len(p.tris))  # the trunk and the roots
    # scars (birch): short rings of black round the bark, and boughs (start inside the trunk, swell at the base, bend)
    for q in [q for q in pieces if q["is"] == "bough"]:
        a, b = tuple(q["from"]), tuple(q["to"])
        if abs(b[1] - a[1]) < 0.1:  # a scar ring
            tube(p, [a, b], [q["r0"], q["r1"]], "scar", 8, rng, sub_n=1, jitter=0.0, cap0=False, cap1=False, seg_jitter=0.0)
            continue
        d = norm(sub(b, a))
        L = length(sub(b, a))
        r0, r1 = q["r0"], q["r1"]
        # a bough that starts off the trunk (birch, above its top) gets a leader from the nearest point of the axis
        i_near = min(range(len(axis)), key=lambda i: length(sub(axis[i], a)))
        near, near_r = axis[i_near], axis_r[i_near]
        gap = length(sub(near, a)) - near_r
        if gap > 0.06:
            tube(p, [near, a], [r0 * 0.9, r0], cfg["bough_slot"], cfg["bough"], rng, sub_n=2, jitter=0.03, cap0=True, cap1=False)
        start = sub(a, mul(d, 0.12))
        mid = add(lerp(a, b, 0.5), (0.0, 0.06 * L, 0.0))
        tube(p, [start, a, mid, b], [r0 * 1.25, r0 * 1.18, r0 * 0.7 + r1 * 0.3, r1], cfg["bough_slot"], cfg["bough"], rng,
             sub_n=2, jitter=0.05, cap0=False, cap1=True)

    mark.append(len(p.tris))  # the boughs

    # the clumps (and for the apple, the apples): found first, as the apple twigs and apples are placed by them
    clumps = [(tuple(q["at"]), tuple(q["size"]), q.get("fine", True)) for q in pieces if q["is"] == "leaves" and max(q["size"]) > 0.15]
    apples = [tuple(q["at"]) for q in pieces if q["is"] == "leaves" and max(q["size"]) <= 0.15]

    def ratio(pt, c, s):
        return length(((pt[0] - c[0]) / s[0], (pt[1] - c[1]) / s[1], (pt[2] - c[2]) / s[2]))

    def nearest(pt):
        return min(clumps, key=lambda k: ratio(pt, k[0], k[1]))

    for q in [q for q in pieces if q["is"] == "twig"]:
        a, b = tuple(q["from"]), tuple(q["to"])
        if kind == "apple" and clumps:  # the apple's twigs end inside its clump, not sticking out of the top like thorns
            c, s, _ = nearest(b)
            k = ratio(b, c, s)
            if k > 0.8:
                b = add(c, mul(sub(b, c), 0.75 / k))
        twig(p, a, b, q["r0"], q["r1"], cfg["twig_slot"], rng)

    mark.append(len(p.tris))  # the twigs
    lumps_made = []
    for c, s, fine in clumps:
        lumps_made.append((c, s, crown(p, c, s, fine, cfg, rng)))
    for a in apples:
        if clumps:  # an apple touches the nearest clump, with its top 5 cm into the leaves
            c, s, _ = nearest(a)
            k = ratio(a, c, s)
            surf = add(c, mul(sub(a, c), 1.0 / max(k, 1e-6)))
            nrm = norm((sub(surf, c)[0] / (s[0] * s[0]), sub(surf, c)[1] / (s[1] * s[1]), sub(surf, c)[2] / (s[2] * s[2])))
            a = add(surf, mul(nrm, 0.05))
        fruit(p, a, 0.1, rng)
    mark.append(len(p.tris))
    print("TRIS %s: trunk+roots %d, boughs %d, twigs %d, crowns %d, total %d" % (name, mark[1] - mark[0], mark[2] - mark[1], mark[3] - mark[2], mark[4] - mark[3], mark[4]))
    return p


def check(p: Part, tree: dict) -> None:
    """Prints how far the leaves and the wood reach beyond the room the tree is given."""
    lo = [1e9] * 3
    hi = [-1e9] * 3
    for a, b, c, _s in p.tris:
        for v in (a, b, c):
            for i in range(3):
                lo[i] = min(lo[i], v[i])
                hi[i] = max(hi[i], v[i])
    want_lo, want_hi = tree["low"], tree["high"]
    off = max(max(abs(lo[i] - want_lo[i]), abs(hi[i] - want_hi[i])) for i in range(3))
    print("BOX %s: %s..%s, room %s..%s, worst edge %.2f m" % (p.name, [round(x, 2) for x in lo], [round(x, 2) for x in hi],
                                                       want_lo, want_hi, off))


def pieces():
    with open(DATA) as f:
        trees = json.load(f)
    out = []
    for name in ["oak0", "oak1", "birch0", "birch1", "apple0"]:
        p = build(name, trees[name])
        check(p, trees[name])
        out.append(p)
    return out
