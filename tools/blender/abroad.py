"""The plants of the far shore: a date palm, an old olive, a cypress, an agave, a lavender, an oleander and a prickly pear.
Into assets/parts/fine/abroad.glb. See README.md here, "Plants".

The palm, the olive, the cypress and the agave are drawn in code in flora.gd mesh() when you are further off; these are the
same things close to you, with the same trunk, size and outline. The lavender, the oleander and the prickly pear are new.
"""
import json
import math
import os
import random

from kit import Part, spline, add, sub, mul, dot, cross, length, norm, lerp
from green import TAU, GOLDEN, UP, bud, blossom, stem, blade, bush
from leafy import tube as ltube, twig as ltwig

DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "data", "trees.json")


# ---------------------------------------------------------------- shared helpers

def side_of(t):
    """A level direction at right angles to the tangent t (a fallback for a tangent that is upright)."""
    s = cross(t, UP)
    if length(s) < 1e-4:
        s = cross(t, (1.0, 0.0, 0.0))
    return norm(s)


def frames(path):
    """Unit tangents, and normals carried along the path with no twist."""
    n = len(path)
    tans = [norm(sub(path[min(i + 1, n - 1)], path[max(i - 1, 0)])) for i in range(n)]
    ns = [norm(cross(side_of(tans[0]), tans[0]))]
    for i in range(1, n):
        prev = ns[-1]
        ns.append(norm(sub(prev, mul(tans[i], dot(prev, tans[i])))))
    return tans, ns


def ring_at(path, tans, ns, i, a, r):
    """A point on the ring of radius r round path[i], at angle a."""
    B = cross(tans[i], ns[i])
    return add(path[i], mul(add(mul(ns[i], math.cos(a)), mul(B, math.sin(a))), r))


def arc(foot, az, e0, kc, L, n):
    """Points from foot out at azimuth az, leaving at elevation e0 (radians up) and bending down by kc over the length L."""
    d0 = (math.cos(az), 0.0, math.sin(az))
    pts, p = [foot], foot
    for k in range(n):
        e = e0 - kc * (k + 0.5) / n
        step = add(mul(d0, math.cos(e)), mul(UP, math.sin(e)))
        p = add(p, mul(step, L / n))
        pts.append(p)
    return pts


def blob(p, c, r, slot, seg=6, rows=3):
    """A small ellipsoid of half-widths r: a few rows round, few enough triangles for many of them."""
    def at(i, j):
        th, ph = math.pi * j / rows, TAU * (i % seg) / seg
        return add(c, (math.sin(th) * math.cos(ph) * r[0], math.cos(th) * r[1], math.sin(th) * math.sin(ph) * r[2]))
    for j in range(rows):
        for i in range(seg):
            if j > 0:
                p.tri(at(i, j), at(i + 1, j), at(i + 1, j + 1), slot, c)
            if j < rows - 1:
                p.tri(at(i, j), at(i + 1, j + 1), at(i, j + 1), slot, c)


def leaf2(p, base, d, L, w, slot, inside, lift=0.0, N=UP):
    """A narrow leaf of two triangles from base along d, L long and w across at its middle."""
    perp = norm(cross(d, N))
    tip = add(add(base, mul(d, L)), mul(N, -0.3 * lift))
    mid = add(base, mul(d, L * 0.5))
    mid_up = add(mid, mul(N, lift))
    p.tri(base, add(mid_up, mul(perp, w)), tip, slot, inside)
    p.tri(base, tip, add(mid_up, mul(perp, -w)), slot, inside)


# ---------------------------------------------------------------- the palm

def palm_trunk(p, pts, radii, rng, sides=10, cuts=3):
    """The trunk, wrapped in old leaf bases: rows of overlapping scales, each row set half a scale round from the one below,
    so that they run in spirals. Each scale is one cell of two triangles whose lower edge stands out a little."""
    path = spline(pts, cuts)
    rs = [q[0] for q in spline([(r,) for r in radii], cuts)]
    tans, ns = frames(path)
    step = TAU / sides
    for i in range(len(path) - 1):
        mid = lerp(path[i], path[i + 1], 0.5)
        off = 0.5 * step if (i + 1) % 2 else 0.0
        lip = rs[i + 1] * 0.07
        for k in range(sides):
            a0, a1 = k * step, (k + 1) * step
            A = ring_at(path, tans, ns, i, a0, rs[i])
            B = ring_at(path, tans, ns, i, a1, rs[i])
            C = ring_at(path, tans, ns, i + 1, a1 + off, rs[i + 1] + lip)
            D = ring_at(path, tans, ns, i + 1, a0 + off, rs[i + 1] + lip)
            slot = ("bark~-1" if i % 2 else "bark~1") if rng.random() < 0.7 else "bark"
            p.quad(A, B, C, D, slot, mid)
    return path[-1]


def palm_frond(p, foot, az, e0, kc, L, rng, pairs, slot_rib="leaf_low", slot_a="leaf", slot_b="leaf_high", lenf=0.46, w=0.036):
    """One frond: a rib that rises, arches over and hangs, and 2 by 2 pairs of narrow leaflets in a V along it."""
    n = 6
    pts = arc(foot, az, e0, kc, L, n)
    radii = [0.022 * (1.0 - k / n) + 0.006 for k in range(n + 1)]
    ltube(p, pts, radii, slot_rib, 3, rng, sub_n=1, jitter=0.0, cap0=False, cap1=True, seg_jitter=0.0)
    for j in range(pairs):
        s = 0.12 + (0.95 - 0.12) * j / max(pairs - 1, 1)
        f = s * n
        i = min(int(f), n - 1)
        t = f - i
        P = lerp(pts[i], pts[i + 1], t)
        T = norm(sub(pts[i + 1], pts[i]))
        S = side_of(T)
        N = norm(cross(S, T))
        for sigma in (1.0, -1.0):
            d = norm(add(add(mul(T, 0.45), mul(S, sigma * 0.85)), mul(N, -0.55)))
            Lf = lenf * (0.35 + 0.65 * math.sin(math.pi * s)) * rng.uniform(0.85, 1.1)
            slot = slot_b if sigma > 0 else slot_a
            leaf2(p, P, d, Lf, w, slot, P, lift=0.012, N=N)


def palm_form(name, seed, trunk_pieces, fronds, bunches_n):
    rng = random.Random(seed)
    p = Part(name, seed)
    p.soft = {"bark", "scar", "fruit"}
    trunk = [q for q in trunk_pieces if q["is"] == "trunk"]
    roots = [q for q in trunk_pieces if q["is"] == "root"]
    pts = [tuple(trunk[0]["from"])] + [tuple(q["to"]) for q in trunk]
    radii = [trunk[0]["r0"]] + [q["r1"] for q in trunk]
    top = palm_trunk(p, pts, radii, rng, sides=10, cuts=3)

    # the foot: roots from the ground into the trunk
    for q in roots:
        a, b = tuple(q["from"]), tuple(q["to"])
        mid = add(lerp(a, b, 0.5), (0.0, -0.02, 0.0))
        ltube(p, [a, mid, b], [q["r0"], (q["r0"] + q["r1"]) * 0.5, q["r1"]], "bark", 6, rng, sub_n=2, jitter=0.04, cap0=True, cap1=False)

    # the bulge under the crown, and the cut stubs of old fronds round it
    ltube(p, [add(top, (0.0, -0.75, 0.0)), add(top, (0.0, -0.3, 0.0)), add(top, (0.0, 0.03, 0.0))], [0.17, 0.27, 0.24],
          "bark~-1", 9, rng, sub_n=2, jitter=0.03, cap0=True, cap1=False)
    for k in range(10):
        az = TAU * k / 10 + 0.2 * rng.uniform(-1, 1)
        out = (math.cos(az), 0.0, math.sin(az))
        base = add(add(top, (0.0, -0.22, 0.0)), mul(out, 0.20))
        ltube(p, [base, add(add(base, mul(out, 0.11)), (0.0, 0.03, 0.0))], [0.05, 0.03], "bark", 4, rng, sub_n=1, jitter=0.0,
              cap0=True, cap1=True, seg_jitter=0.0)

    foot = add(top, (0.0, 0.12, 0.0))
    for k in range(fronds):
        az = k * GOLDEN + rng.uniform(-0.15, 0.15)
        up = k < fronds // 3
        e0 = rng.uniform(0.9, 1.25) if up else rng.uniform(0.45, 0.9)
        kc = rng.uniform(1.3, 1.9)
        L = rng.uniform(2.7, 3.5)
        palm_frond(p, foot, az, e0, kc, L, rng, pairs=18)

    # old brown fronds, dead, hanging against the trunk
    for k in range(5):
        az = k * 2.1 + 0.7
        palm_frond(p, foot, az, rng.uniform(-0.25, 0.1), 1.6, rng.uniform(1.9, 2.3), rng, pairs=6,
                   slot_rib="stem", slot_a="stem", slot_b="stem~-1", lenf=0.45, w=0.014)

    # hanging bunches of dates under the fronds
    for k in range(bunches_n):
        az = k * 2.3 + 0.4
        out = (math.cos(az), 0.0, math.sin(az))
        a = add(add(top, (0.0, -0.05, 0.0)), mul(out, 0.08))
        b = add(add(a, mul(out, 0.30)), (0.0, -0.30, 0.0))
        c = add(add(b, mul(out, 0.20)), (0.0, -0.40, 0.0))
        ltube(p, [a, b, c], [0.022, 0.018, 0.012], "stem", 3, rng, sub_n=1, jitter=0.0, cap0=False, cap1=False, seg_jitter=0.0)
        for j in range(9):
            t = j / 8.0
            at = lerp(b, c, 0.3 + 0.7 * t)
            at = add(at, (rng.uniform(-0.03, 0.03), rng.uniform(-0.02, 0.01), rng.uniform(-0.03, 0.03)))
            bud(p, at, (0.0, -1.0, 0.0), 0.07, 0.018, "fruit", sides=4)
    return p


def palm_pieces(trees):
    out = []
    out.append(palm_form("palm0", 21, trees["palm0"]["pieces"], 24, 3))
    out.append(palm_form("palm1", 22, trees["palm1"]["pieces"], 22, 2))
    return out


# ---------------------------------------------------------------- the olive

def olive_trunk(p, pts, radii, rng, phase, holes, sides=10, cuts=3):
    """One trunk of the olive: round at the foot, wandering, furrowed along its length and twisted; holes where the wood is gone
    are painted dark."""
    path = spline(pts, cuts)
    rs = [q[0] for q in spline([(r,) for r in radii], cuts)]
    tans, ns = frames(path)
    n = len(path)
    rings = []
    for i in range(n):
        t = i / (n - 1)
        ring = []
        for k in range(sides):
            a = TAU * k / sides
            g = math.cos(3.0 * a + 3.2 * t + phase)
            f = 1.0 + 0.11 * g - 0.16 * max(0.0, g) ** 6 + 0.05 * math.cos(5.0 * a - 2.0 * t)
            ring.append(ring_at(path, tans, ns, i, a, rs[i] * f))
        rings.append(ring)
    for i in range(n - 1):
        mid = lerp(path[i], path[i + 1], 0.5)
        t = (i + 0.5) / (n - 1)
        for k in range(sides):
            k1 = (k + 1) % sides
            a = TAU * (k + 0.5) / sides
            slot = "bark"
            for (t0, t1, a0, a1) in holes:
                if t0 <= t <= t1 and (a0 <= a <= a1 or (a1 < a0 and (a >= a0 or a <= a1))):
                    slot = "scar"
            p.quad(rings[i][k], rings[i][k1], rings[i + 1][k1], rings[i + 1][k], slot, mid)
    for k in range(sides):  # the top, closed
        p.tri(rings[-1][k], rings[-1][(k + 1) % sides], path[-1], "bark", sub(path[-1], mul(tans[-1], 0.05)))
    return path[-1]


def olive_clump(p, c, s, rng):
    """A crown: a bush of narrow silver sprays, ragged, with a few dark olives on its outside."""
    spots = bush(p, c, s, 190, 0.30, 0.10, rng, lumps=4, core=0.72, lift=0.45, hang=0.2)
    for _ in range(4):
        at, out = spots[rng.randrange(len(spots))]
        bud(p, at, out, 0.05, 0.02, "fruit", sides=4)


def olive_form(name, seed, trunk_pieces, clumps):
    rng = random.Random(seed)
    p = Part(name, seed)
    p.soft = {"bark", "scar", "fruit"}
    chains = []
    for q in trunk_pieces:
        if q["is"] != "trunk":
            continue
        if tuple(q["from"]) == (0.0, -0.25, 0.0) or not chains:
            chains.append([])
        chains[-1].append(q)
    ends = []
    for n_chain, chain in enumerate(chains):
        pts = [tuple(chain[0]["from"])] + [tuple(q["to"]) for q in chain]
        radii = [chain[0]["r0"]] + [q["r1"] for q in chain]
        holes = [(0.35, 0.5, 0.8, 1.9)] if n_chain == 0 else [(0.6, 0.75, 3.3, 4.2)]
        ends.append(olive_trunk(p, pts, radii, rng, phase=1.4 * n_chain, holes=holes))

    for q in [q for q in trunk_pieces if q["is"] == "root"]:
        a, b = tuple(q["from"]), tuple(q["to"])
        a = add(lerp(a, b, 0.35), (0.0, -0.04, 0.0))  # shorter and thinner: it starts near the foot, not out on the sand
        mid = add(lerp(a, b, 0.5), (0.0, -0.01, 0.0))
        ltube(p, [a, mid, b], [q["r0"] * 0.6, (q["r0"] + q["r1"]) * 0.3, q["r1"] * 0.6], "bark", 6, rng, sub_n=2, jitter=0.05, cap0=True, cap1=False)

    boughs = [q for q in trunk_pieces if q["is"] == "bough"]
    for q in boughs:
        a, b = tuple(q["from"]), tuple(q["to"])
        mid = add(lerp(a, b, 0.5), (0.0, 0.08, 0.0))
        ltube(p, [a, mid, b], [q["r0"], (q["r0"] + q["r1"]) * 0.6, q["r1"]], "bark", 5, rng, sub_n=2, jitter=0.03, cap0=False, cap1=True)
        for _ in range(2):  # the fine twigs, into the clump
            tw_end = add(b, (rng.uniform(-0.15, 0.15), rng.uniform(-0.05, 0.1), rng.uniform(-0.15, 0.15)))
            ltwig(p, b, tw_end, 0.022, 0.008, "bark", rng)

    for q in [q for q in trunk_pieces if q["is"] == "leaves"]:
        olive_clump(p, tuple(q["at"]), tuple(q["size"]), rng)
    return p


def olive_pieces(trees):
    out = []
    out.append(olive_form("olive0", 31, trees["olive0"]["pieces"], None))
    out.append(olive_form("olive1", 32, trees["olive1"]["pieces"], None))
    return out


# ---------------------------------------------------------------- the cypress

CYPRESS_LEVELS = [(0.9, 0.42), (1.3, 0.6), (2.42, 0.7), (3.54, 0.8), (4.66, 0.7), (5.78, 0.6), (6.9, 0.5), (8.02, 0.4), (8.6, 0.12)]


def cypress_radius(y):
    """How far out the flame reaches at the height y (the drawing's own sizes)."""
    if y <= CYPRESS_LEVELS[0][0]:
        return CYPRESS_LEVELS[0][1]
    for (y0, r0), (y1, r1) in zip(CYPRESS_LEVELS, CYPRESS_LEVELS[1:]):
        if y <= y1:
            return r0 + (r1 - r0) * (y - y0) / (y1 - y0)
    return CYPRESS_LEVELS[-1][1]


def cypress_form(name, seed, trunk_pieces):
    rng = random.Random(seed)
    p = Part(name, seed)
    p.soft = {"bark", "scar", "fruit"}
    bough = [q for q in trunk_pieces if q["is"] == "bough"][0]
    a, b = tuple(bough["from"]), tuple(bough["to"])
    ltube(p, [a, lerp(a, b, 0.5), b], [bough["r0"], (bough["r0"] + bough["r1"]) * 0.5, bough["r1"]], "bark", 6, rng,
          sub_n=2, jitter=0.03, cap0=True, cap1=True)

    # the dark core: a spindle that follows the drawing's outline at 70 per cent, closed at both ends
    ys = [0.9 + (8.57 - 0.9) * k / 7 for k in range(8)]
    sides = 8
    rings = []
    for y in ys:
        r = cypress_radius(y) * 0.35 * rng.uniform(0.95, 1.05)
        a0 = rng.uniform(0, TAU)
        rings.append([(math.cos(a0 + TAU * k / sides) * r, y, math.sin(a0 + TAU * k / sides) * r) for k in range(sides)])
    for i in range(len(ys) - 1):
        mid = (0.0, (ys[i] + ys[i + 1]) * 0.5, 0.0)
        for k in range(sides):
            k1 = (k + 1) % sides
            p.quad(rings[i][k], rings[i][k1], rings[i + 1][k1], rings[i + 1][k], "leaf_low", mid)
    for k in range(sides):
        p.tri(rings[0][k], rings[0][(k + 1) % sides], (0.0, 0.9, 0.0), "leaf_low", (0.0, 1.0, 0.0))
        p.tri(rings[-1][k], rings[-1][(k + 1) % sides], (0.0, ys[-1] + 0.2, 0.0), "leaf_low", (0.0, 1.0, 0.0))

    # the feathers: upright sprays, rooted inside the core, lying close along it
    for _ in range(700):
        y0 = rng.uniform(0.5, 8.3)
        R = cypress_radius(y0)
        az = rng.uniform(0, TAU)
        theta = rng.uniform(0.2, 0.32)
        L = rng.uniform(1.0, 1.3) * (0.55 + 0.45 * R / 0.8)
        L = min(L, (8.55 - y0) / max(math.cos(theta), 0.2))
        O = (math.cos(az) * R * 0.55, y0, math.sin(az) * R * 0.55)
        D = norm((math.cos(az) * math.sin(theta), math.cos(theta), math.sin(az) * math.sin(theta)))
        S = side_of(D)
        w = 0.035 + 0.02 * rng.random()
        M = add(O, mul(D, L * 0.5))
        T = add(O, mul(D, L))
        Lm, Rm = add(M, mul(S, w * 2.0)), add(M, mul(S, -w * 2.0))
        Lo, Ro = add(O, mul(S, w)), add(O, mul(S, -w))
        slot = "leaf_low" if y0 < 3.0 else ("leaf" if y0 < 6.0 else "leaf_high")
        slot += rng.choice(["", "", "~1", "~-1"])
        inside = (0.0, y0, 0.0)
        p.quad(Lo, Lm, Rm, Ro, slot, inside)
        p.tri(Lm, T, Rm, slot, inside)

    for _ in range(8):  # a few small round cones
        y0 = rng.uniform(2.0, 7.5)
        az = rng.uniform(0, TAU)
        at = (math.cos(az) * cypress_radius(y0) * 0.9, y0, math.sin(az) * cypress_radius(y0) * 0.9)
        bud(p, at, (math.cos(az), 0.3, math.sin(az)), 0.07, 0.03, "fruit", sides=5)
    return p


def cypress_pieces(trees):
    return [cypress_form("cypress0", 41, trees["cypress0"]["pieces"]), cypress_form("cypress1", 42, trees["cypress1"]["pieces"])]


# ---------------------------------------------------------------- the agave

def agave_leaf(p, foot, az, e0, kc, L, rng):
    """One leaf of the rosette: a trough that curves up and out, with small dark teeth down both edges and a spine at the tip."""
    n = 5
    pts = arc(foot, az, e0, kc, L, n)
    T = []
    for k in range(n + 1):
        t = pts[min(k + 1, n)], pts[max(k - 1, 0)]
        T.append(norm(sub(t[0], t[1])))
    S = [side_of(t) for t in T]
    N = [norm(cross(S[k], T[k])) for k in range(n + 1)]
    w = [0.055 * (1.0 - k / n) ** 0.6 + 0.003 for k in range(n + 1)]
    EL = [add(pts[k], mul(S[k], w[k])) for k in range(n + 1)]
    ER = [add(pts[k], mul(S[k], -w[k])) for k in range(n + 1)]
    M = [sub(pts[k], mul(N[k], 0.4 * w[k])) for k in range(n + 1)]
    for k in range(n):
        slot = "leaf" + rng.choice(["", "~1", "~-1"])
        ins = sub(pts[k], mul(N[k], 0.05))
        p.quad(EL[k], M[k], M[k + 1], EL[k + 1], slot, ins)
        p.quad(M[k], ER[k], ER[k + 1], M[k + 1], slot, ins)
    for k in range(1, n):  # the teeth, one each side of each station
        for side, E in ((1.0, EL[k]), (-1.0, ER[k])):
            tip = add(add(E, mul(S[k], side * 0.012)), mul(T[k], 0.02))
            p.tri(sub(E, mul(T[k], 0.006)), add(E, mul(T[k], 0.006)), tip, "seed", sub(pts[k], mul(N[k], 0.05)))
    tip = add(pts[n], mul(T[n], 0.05))
    p.tri(EL[n], ER[n], tip, "seed", sub(pts[n], mul(N[n], 0.05)))


def agave_pieces():
    rng = random.Random(51)
    p = Part("agave0", 51)
    blob(p, (0.0, 0.03, 0.0), (0.07, 0.05, 0.07), "leaf_low", seg=6, rows=3)
    for k in range(22):
        az = k * GOLDEN + rng.uniform(-0.1, 0.1)
        foot = (math.cos(az) * 0.08, 0.01, math.sin(az) * 0.08)
        if k < 2:  # one or two bent over
            e0, kc = rng.uniform(0.2, 0.35), 0.3
        else:
            e0, kc = rng.uniform(0.95, 1.25), rng.uniform(0.35, 0.55)
        agave_leaf(p, foot, az, e0, kc, rng.uniform(0.66, 0.78), rng)
    return [p]


# ---------------------------------------------------------------- the lavender, the oleander, the prickly pear

def lavender_pieces():
    rng = random.Random(61)
    p = Part("lavender0", 61)

    def dome(r):  # the height of the mound at the distance r from its middle
        return 0.16 * math.sqrt(max(0.0, 1.0 - (r / 0.27) ** 2))

    for k in range(40):  # the grey-green mound: 40 upright blades
        r = 0.27 * math.sqrt((k + 0.5) / 40)
        a = k * GOLDEN
        foot = (math.cos(a) * r, 0.0, math.sin(a) * r)
        blade(p, foot, (math.cos(a) * 0.12, 1.0, math.sin(a) * 0.12), 0.16, 0.024, "leaf" + rng.choice(["", "", "~-1", "~1"]), droop=0.3, steps=2)
    for k in range(70):  # 70 stalks rise from the mound in sunflower order, leaning out, and end in one even dome of violet
        r = 0.24 * math.sqrt((k + 0.5) / 70)
        a = k * GOLDEN
        lean = 0.75 * min(1.0, r / 0.24)  # nothing leans down
        foot = (math.cos(a) * r, 0.02 + dome(r), math.sin(a) * r)
        d = norm((math.cos(a) * math.sin(lean), math.cos(lean), math.sin(a) * math.sin(lean)))
        L = rng.uniform(0.20, 0.26)
        base = add(foot, mul(d, L - 0.14))
        stem(p, [foot, base], 0.004, 0.0035, "stem", sides=3)
        for n in range(4):  # a spike of four fat buds, one on the other, in petal and petal_low in turns
            bud(p, add(base, mul(d, 0.035 * n)), d, 0.035, 0.020, "petal" if n % 2 == 0 else "petal_low", sides=3)
    return [p]


def oleander_pieces():
    rng = random.Random(71)
    p = Part("oleander0", 71)
    masses = [((0.0, 1.35, 0.0), (0.65, 0.60, 0.60)), ((0.35, 0.85, 0.2), (0.5, 0.5, 0.45)),
              ((-0.35, 0.80, -0.15), (0.5, 0.5, 0.45)), ((0.05, 0.55, -0.35), (0.5, 0.5, 0.45))]
    spots = []
    for at, size in masses:
        spots += bush(p, at, size, 130, 0.20, 0.05, rng, lumps=3, core=0.6, lift=0.6, hang=-0.2)
    for k in range(8):  # eight thin stems below: only the bottom 0.4 m shows
        a = k * GOLDEN
        r = 0.25 * rng.uniform(0.4, 1.0)
        base = (math.cos(a) * r, 0.0, math.sin(a) * r)
        stem(p, [base, (base[0] * 1.1, 0.2, base[2] * 1.1), (base[0] * 1.2, 0.4, base[2] * 1.2)], 0.02, 0.012, "bark", sides=3)
    high = [q for q in spots if q[0][1] > 0.8]
    for _ in range(16):  # bunches of six blossoms on the upper two thirds, pushed out from the surface
        at, out = high[rng.randrange(len(high))]
        for _j in range(6):
            o = norm(add(out, (rng.uniform(-0.3, 0.3), rng.uniform(-0.2, 0.2), rng.uniform(-0.3, 0.3))))
            q = add(add(at, (rng.uniform(-0.06, 0.06), rng.uniform(-0.04, 0.04), rng.uniform(-0.06, 0.06))), mul(o, 0.04))
            blossom(p, q, o, 5, 0.035, 0.04, "petal~%d" % rng.randint(0, 1), blunt=0.6, cup=0.3, turn=rng.uniform(0, 1))
    return [p]


def pear_pieces():
    rng = random.Random(81)
    p = Part("pricklypear0", 81)
    pads = []  # (centre, up, face, side) of every pad standing

    def make_pad(foot, up, level):
        """An egg-shaped paddle standing on foot, its long axis up, its flat side towards the face from level."""
        f = norm(cross(up, level))
        s = cross(f, up)
        c = add(foot, mul(up, 0.13))
        ring = []
        for k in range(12):
            t = TAU * k / 12
            y = 0.14 * math.cos(t)
            x = 0.095 * math.sin(t) * (1.0 + 0.25 * math.cos(t))
            ring.append(add(c, add(mul(up, y), mul(s, x))))
        front = [add(q, mul(f, 0.0175)) for q in ring]
        back = [add(q, mul(f, -0.0175)) for q in ring]
        fc, bc = add(c, mul(f, 0.0175)), add(c, mul(f, -0.0175))
        for k in range(12):
            k1 = (k + 1) % 12
            p.tri(fc, front[k], front[k1], "leaf_high", c)
            p.tri(bc, back[k1], back[k], "leaf_low", c)
            p.quad(front[k], front[k1], back[k1], back[k], "leaf", c)
        for sgn in (1.0, -1.0):  # spines in rows on both flat faces
            for _ in range(8):
                y, x = rng.uniform(-0.11, 0.11), rng.uniform(-0.06, 0.06)
                q = add(add(c, mul(f, sgn * 0.0175)), add(mul(up, y), mul(s, x)))
                dd = norm(add(mul(f, sgn), mul(up, 0.2)))
                tip = add(q, mul(dd, 0.02))
                p.tri(add(q, mul(s, 0.003)), add(q, mul(s, -0.003)), tip, "seed", c)
        pads.append((c, up, f, s))
        return pads[-1]

    def child(par):
        c, up, f, s = par
        a = rng.uniform(-0.9, 0.9)
        foot = add(add(c, mul(up, 0.13 * math.cos(a))), mul(s, 0.09 * math.sin(a)))
        o = norm(sub(foot, c))
        up2 = norm(add(add(mul(up, 0.6), mul(o, 0.7)), (0.0, 0.3, 0.0)))
        psi = rng.uniform(0, TAU)
        return make_pad(foot, up2, (math.cos(psi), 0.0, math.sin(psi)))

    grounds = []
    for i in range(3):  # three on the ground, leaning apart
        phi = i * TAU / 3 + 0.4
        o = (math.cos(phi), 0.0, math.sin(phi))
        th = rng.uniform(0.2, 0.6)
        up = norm(add(mul(o, math.sin(th)), mul(UP, math.cos(th))))
        psi = rng.uniform(0, TAU)
        grounds.append(make_pad(mul(o, 0.04), up, (math.cos(psi), 0.0, math.sin(psi))))
    kids = []
    for g, n in zip(grounds, (3, 2, 3)):
        for _ in range(n):
            kids.append(child(g))
    for idx in (0, 2, 4, 5, 7):  # five grandchildren
        child(kids[idx])

    tops = sorted(pads, key=lambda q: -q[0][1])[:3]
    for q in tops[:2]:  # flowers on the upper edge of the top pads
        edge = add(q[0], mul(q[1], 0.14))
        blossom(p, edge, q[1], 5, 0.035, 0.04, "petal", heart="heart", heart_r=0.009, cup=0.2, turn=rng.uniform(0, 1))
    edge = add(tops[2][0], mul(tops[2][1], 0.14))
    bud(p, edge, tops[2][1], 0.05, 0.014, "fruit", sides=4)
    for c, up, f, _s in pads:  # the list the plain drawing copies: foot, long axis, face
        foot = sub(c, mul(up, 0.13))
        print("PEARPAD [Vector3%s, Vector3%s, Vector3%s]," % (tuple(round(v, 4) for v in foot), tuple(round(v, 4) for v in up), tuple(round(v, 4) for v in f)))
    return [p]


def pieces():
    with open(DATA) as f:
        trees = json.load(f)
    out = []
    out += palm_pieces(trees)
    out += olive_pieces(trees)
    out += cypress_pieces(trees)
    out += agave_pieces()
    out += lavender_pieces()
    out += oleander_pieces()
    out += pear_pieces()
    for p in out:
        print("TRIS %s: %d" % (p.name, len(p.tris)))
    return out
