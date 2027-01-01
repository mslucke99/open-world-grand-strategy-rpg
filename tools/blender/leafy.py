"""The trees that stand close to you, written to match src/gfx/flora.gd mesh() and its data in data/trees.json.

Each tree is one object (oak0, oak1, birch0, birch1, apple0), on the same places as the plain drawing: the trunk and
its roots, the boughs and twigs, and the clumps of leaves (or the apples). Into assets/parts/fine/leafy.glb.

The trunk is one tube through all its points, swelling at the foot into the roots. The boughs start inside the trunk and
bend a little. The leaves are clumps with a lumpy core (leaf_low inside), and over it many small leaves in tufts that lie
on the surface like shingles and stick out at the edge. The colour of a leaf is picked from its height in the clump.
A leaf is one triangle (birch, oak) or two (apple), with a fixed seed, so each build gives the same tree.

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

# What each kind is like. Leaves are counted by the area of their clump: dens is leaves to the square metre of surface.
KINDS = {
    "oak": dict(trunk=8, bough=7, root=7, leaf=(0.15, 0.35), tris=1, dens=6.8, core=0.72, tuft=(1, 1, 2, 3), soft_leaf=False,
                trunk_slot="bark", twig_slot="bark", bough_slot="bark", root_slot="bark"),
    "birch": dict(trunk=8, bough=6, root=6, leaf=(0.10, 0.16), tris=1, dens=15.0, core=0.72, tuft=(1, 2, 3), soft_leaf=False,
                  trunk_slot="bark", twig_slot="bark~-15", bough_slot="bark~-10", root_slot="bark~-2"),
    "apple": dict(trunk=7, bough=6, root=6, leaf=(0.14, 0.22), tris=2, dens=12.0, core=0.72, tuft=(1, 2), soft_leaf=False,
                  trunk_slot="bark~2", twig_slot="bark", bough_slot="bark", root_slot="bark~-2"),
}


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


def ball(p: Part, c, s, slot, rng: random.Random, rows: int = 4, seg: int = 8, jitter: float = 0.08) -> None:
    """A lumpy ellipsoid: rows of rings, the interior rings pushed in and out a little."""
    f = [[1.0] * seg for _ in range(rows + 1)]
    for j in range(1, rows):
        for i in range(seg):
            f[j][i] = 1.0 + rng.uniform(-jitter, jitter)

    def at(i, j):
        th = math.pi * j / rows
        ph = TAU * (i % seg) / seg
        k = f[j][i % seg]
        return add(c, (math.sin(th) * math.cos(ph) * s[0] * k, math.cos(th) * s[1] * k, math.sin(th) * math.sin(ph) * s[2] * k))

    for j in range(rows):
        for i in range(seg):
            for t in ((at(i, j), at(i + 1, j), at(i + 1, j + 1)), (at(i, j), at(i + 1, j + 1), at(i, j + 1))):
                sl = slot(mul(add(add(t[0], t[1]), t[2]), 1.0 / 3.0)) if callable(slot) else slot
                p.tri(t[0], t[1], t[2], sl, c)


def leaves(p: Part, c, s, cfg: dict, rng: random.Random, dens: float) -> None:
    """A clump: a lumpy core, and over it leaf tufts that lie on the surface like shingles and stick out at the edge."""
    def core_slot(q):  # the core is darker inside and lower down, with some of the leaf colour breaking through
        h = (q[1] - c[1]) / s[1]
        if h < -0.2: return "leaf_low"
        if h > 0.35 and rng.random() < 0.6: return "leaf_high"
        return "leaf"
    ball(p, c, mul(s, cfg["core"]), core_slot, rng, rows=4, seg=8, jitter=0.14)
    n = max(1, round(_area(s) * dens))
    for _ in range(n):
        u = _unit(rng)
        k = 0.92 + rng.uniform(0.0, 0.06)
        P = add(c, (u[0] * s[0] * k, u[1] * s[1] * k, u[2] * s[2] * k))
        N = norm((u[0] / s[0], u[1] / s[1], u[2] / s[2]))
        h = (P[1] - c[1]) / s[1]
        slot = "leaf_low" if h < -0.25 else ("leaf_high" if h > 0.45 else "leaf")
        if rng.random() < 0.35:
            slot += rng.choice(["~1", "~-1", "~2", "~-2"])
        B = sub(P, mul(N, 0.012))
        ref = (1.0, 0.0, 0.0) if abs(N[0]) < 0.9 else (0.0, 0.0, 1.0)
        T1 = norm(cross(N, ref))
        T2 = cross(N, T1)
        a0 = rng.uniform(0, TAU)
        for _j in range(rng.choice(cfg["tuft"])):
            a = a0 + rng.uniform(-0.5, 0.5)
            tang = add(mul(T1, math.cos(a)), mul(T2, math.sin(a)))
            # lying over the surface, tips lifted a little outward and hanging down a little
            D = norm(add(add(tang, mul(N, 0.15)), (0.0, -0.30, 0.0)))
            L = rng.uniform(*cfg["leaf"])
            Perp = norm(cross(D, N))
            if cfg["tris"] == 1:
                w = L * 0.28
                p.tri(add(B, mul(Perp, -w)), add(B, mul(Perp, w)), add(B, mul(D, L)), slot, c)
            else:
                mid = add(B, mul(D, L * 0.45))
                w = L * 0.30
                sm, sp = add(mid, mul(Perp, -w)), add(mid, mul(Perp, w))
                tip = add(B, mul(D, L))
                p.tri(B, sm, sp, slot, c)
                p.tri(sm, tip, sp, slot, c)


def fruit(p: Part, c, r: float, rng: random.Random) -> None:
    ball(p, c, (r, r, r), "fruit", rng, rows=3, seg=6, jitter=0.0)


def build(name: str, tree: dict) -> Part:
    kind = name.rstrip("0123456789")
    cfg = KINDS[kind]
    rng = _rng(name)
    p = Part(name)
    p.soft = {"bark", "scar", "fruit", "leaf_low", "leaf", "leaf_high"} if cfg["soft_leaf"] else {"bark", "scar", "fruit"}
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
    for q in [q for q in pieces if q["is"] == "twig"]:
        twig(p, tuple(q["from"]), tuple(q["to"]), q["r0"], q["r1"], cfg["twig_slot"], rng)

    mark.append(len(p.tris))  # the twigs
    # leaves and apples
    for q in [q for q in pieces if q["is"] == "leaves"]:
        c, s = tuple(q["at"]), tuple(q["size"])
        if max(s) <= 0.15:
            fruit(p, c, s[0], rng)
            continue
        dens = cfg["dens"] * (1.0 if q.get("fine", True) else 0.35)

        leaves(p, c, s, cfg, rng, dens)
    mark.append(len(p.tris))
    print("TRIS %s: trunk+roots %d, boughs %d, twigs %d, leaves %d, total %d" % (name, mark[1] - mark[0], mark[2] - mark[1], mark[3] - mark[2], mark[4] - mark[3], mark[4]))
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
