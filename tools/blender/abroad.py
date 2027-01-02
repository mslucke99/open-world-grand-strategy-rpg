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
from green import TAU, GOLDEN, UP, bud, blossom, stem, blade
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


def palm_frond(p, foot, az, e0, kc, L, rng, pairs, slot_rib="leaf_low", slot_a="leaf", slot_b="leaf_high", lenf=0.46, w=0.026):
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


def olive_clump(p, c, s, rng, n_leaves, n_fruit):
    """A clump of narrow silver leaves round a dark core: each leaf two triangles, a quarter of them showing their pale backs."""
    blob(p, c, mul(s, 0.45), "leaf_low", seg=8, rows=4)  # a dark core, so the crown has depth
    for _ in range(n_leaves):
        u = norm((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 1)))
        rho = 0.95 * rng.random() ** (1.0 / 3.0)  # filled through, not only on the shell
        P = add(c, (u[0] * s[0] * rho, u[1] * s[1] * rho, u[2] * s[2] * rho))
        N = norm((u[0] / s[0], u[1] / s[1], u[2] / s[2]))
        T = norm(cross(N, (1.0, 0.0, 0.0) if abs(N[0]) < 0.9 else (0.0, 0.0, 1.0)))
        a = rng.uniform(0, TAU)
        side = add(mul(T, math.cos(a)), mul(cross(N, T), math.sin(a)))
        D = norm(add(mul(N, 0.6), mul(side, 0.8)))
        D = norm(add(D, mul(UP, -0.18)))
        L = rng.uniform(0.11, 0.15)
        r = rng.random()
        slot = "leaf_high" if r < 0.25 else ("leaf_low" if r < 0.45 else "leaf")
        leaf2(p, P, D, L, 0.012, slot, c, lift=0.0, N=N)
    for _ in range(n_fruit):  # a few dark olives
        u = norm((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 1)))
        P = add(c, (u[0] * s[0] * 1.02, u[1] * s[1] * 1.02, u[2] * s[2] * 1.02))
        bud(p, P, u, 0.035, 0.012, "fruit", sides=3)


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
        mid = add(lerp(a, b, 0.5), (0.0, -0.02, 0.0))
        ltube(p, [a, mid, b], [q["r0"], (q["r0"] + q["r1"]) * 0.5, q["r1"]], "bark", 6, rng, sub_n=2, jitter=0.05, cap0=True, cap1=False)

    boughs = [q for q in trunk_pieces if q["is"] == "bough"]
    for q in boughs:
        a, b = tuple(q["from"]), tuple(q["to"])
        mid = add(lerp(a, b, 0.5), (0.0, 0.08, 0.0))
        ltube(p, [a, mid, b], [q["r0"], (q["r0"] + q["r1"]) * 0.6, q["r1"]], "bark", 5, rng, sub_n=2, jitter=0.03, cap0=False, cap1=True)
        for _ in range(2):  # the fine twigs, into the clump
            tw_end = add(b, (rng.uniform(-0.15, 0.15), rng.uniform(-0.05, 0.1), rng.uniform(-0.15, 0.15)))
            ltwig(p, b, tw_end, 0.022, 0.008, "bark", rng)

    for q in [q for q in trunk_pieces if q["is"] == "leaves"]:
        olive_clump(p, tuple(q["at"]), tuple(q["size"]), rng, n_leaves=260, n_fruit=4)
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
    for k in range(80):  # the grey-green mound of narrow leaves
        a = rng.uniform(0, TAU)
        r = 0.03 + 0.13 * math.sqrt(rng.random())
        foot = (math.cos(a) * r, 0.01, math.sin(a) * r)
        blade(p, foot, (math.cos(a) * 0.8, 0.5, math.sin(a) * 0.8), 0.16 + rng.uniform(-0.02, 0.04), 0.022, "leaf" + rng.choice(["", "", "~-1"]),
              droop=0.6, steps=2)
    for k in range(60):  # the stalks, each with its spike
        a = rng.uniform(0, TAU)
        r = 0.03 + 0.17 * math.sqrt(rng.random())
        foot = (math.cos(a) * r, 0.0, math.sin(a) * r)
        H = rng.uniform(0.55, 0.65)
        lean = rng.uniform(0.02, 0.06)
        top = (foot[0] + math.cos(a) * lean, H, foot[2] + math.sin(a) * lean)
        stem(p, [foot, top], 0.004, 0.0025, "stem", sides=3)
        bud(p, top, UP, 0.07, 0.012, "petal", sides=3, fat=0.6)
    return [p]


def oleander_pieces():
    rng = random.Random(71)
    p = Part("oleander0", 71)
    H = [2.0 + 0.3 * rng.random() for _ in range(14)]
    for k in range(14):  # the stems, many upright from the ground
        a = k * GOLDEN
        base = (math.cos(a) * 0.18 * rng.uniform(0.2, 1.0), 0.0, math.sin(a) * 0.18 * rng.uniform(0.2, 1.0))
        lean = (math.cos(a + 0.5), 0.0, math.sin(a + 0.5))  # the stems splay out
        pts = [base]
        for j in range(1, 4):
            t = j / 3.0
            pts.append((base[0] + lean[0] * 0.25 * t * H[k], H[k] * t, base[2] + lean[2] * 0.25 * t * H[k]))
        stem(p, pts, 0.024, 0.010, "bark", sides=3)
        top = pts[-1]
        for node in range(7):  # whorls of three leaves on the stem
            h = 0.3 + 0.28 * node
            if h > H[k] - 0.25:
                break
            at = lerp(pts[max(0, min(2, int(h / H[k] * 3)))], pts[min(3, int(h / H[k] * 3) + 1)], rng.random())
            for j in range(3):
                b = a + node * 0.7 + j * TAU / 3.0
                d = norm((math.cos(b), 0.25, math.sin(b)))
                leaf2(p, at, d, rng.uniform(0.15, 0.19), 0.024, rng.choice(["leaf_low", "leaf", "leaf_high"]), at, lift=0.01)
        for f in range(8):  # loose bunches of blossom at the top
            b = a + f * 0.8
            at = add(top, (math.cos(b) * 0.07, rng.uniform(-0.05, 0.05), math.sin(b) * 0.07))
            d = norm((math.cos(b), 0.6, math.sin(b)))
            blossom(p, at, d, 5, 0.03, 0.034, "petal~%d" % rng.randint(0, 1), heart="heart", heart_r=0.008, cup=0.3, turn=rng.uniform(0, 1))
    return [p]


def pear_pieces():
    rng = random.Random(81)
    p = Part("pricklypear0", 81)
    pads = []  # [centre, u, v, n]

    def make_pad(c, n, rx, rz):
        u = norm(cross(n, UP if abs(n[1]) < 0.95 else (1.0, 0.0, 0.0)))
        v = cross(n, u)
        rings = []
        for h, s in ((0.015, 0.8), (0.0, 1.0), (-0.015, 0.8)):
            ring = []
            for k in range(9):
                a = TAU * k / 9
                ring.append(add(add(c, mul(n, h)), (u[0] * math.cos(a) * rx * s + v[0] * math.sin(a) * rz * s,
                                                    u[1] * math.cos(a) * rx * s + v[1] * math.sin(a) * rz * s,
                                                    u[2] * math.cos(a) * rx * s + v[2] * math.sin(a) * rz * s)))
            rings.append(ring)
        for j in range(2):
            for k in range(9):
                k1 = (k + 1) % 9
                p.quad(rings[j][k], rings[j][k1], rings[j + 1][k1], rings[j + 1][k], "leaf" + rng.choice(["", "~-1", "~1"]), c)
        for j, h in ((0, 1.0), (2, -1.0)):
            mid = add(c, mul(n, 0.02 * h))
            for k in range(9):
                p.tri(rings[j][k], rings[j][(k + 1) % 9], mid, "leaf_high" if h > 0 else "leaf_low", add(c, mul(n, -0.1 * h)))
        pads.append([c, u, v, n, rx, rz])

    root_n = norm((0.2, 1.0, 0.1))
    make_pad((0.0, 0.05, 0.0), root_n, 0.15, 0.11)
    for k in range(13):  # each new pad grows out of the edge of one of the ones before it
        par = pads[max(0, len(pads) - 1 - rng.randint(0, 2))]
        c0, u0, v0, n0, rx0, rz0 = par
        a = rng.uniform(0, TAU)
        d = norm(add(mul(u0, math.cos(a)), mul(v0, math.sin(a))))
        d = norm(add(d, (0.0, 0.6, 0.0)))  # the pads lean up, as the plant grows
        rx, rz = 0.14 * rng.uniform(0.9, 1.05), 0.10 * rng.uniform(0.95, 1.05)
        top_y = max(q[0][1] for q in pads)
        c = add(c0, (d[0] * 0.12, top_y - c0[1] + rng.uniform(0.08, 0.11), d[2] * 0.12))
        c = (max(-0.2, min(0.2, c[0])), c[1], max(-0.2, min(0.2, c[2])))
        n = norm(add(add(mul(d, rng.uniform(0.5, 0.9)), mul(n0, rng.uniform(0.2, 0.4))), (0.0, 0.6, 0.0)))
        make_pad(c, n, rx, rz)
        # spines: single triangles standing on the new pad's upper face
        _, u1, v1, n1, rx1, _rz1 = pads[-1]
        for _ in range(10):
            ang = rng.uniform(0, TAU)
            r = rng.uniform(0.3, 0.9) * rx1
            q = add(add(c, mul(n1, 0.03)), add(mul(u1, math.cos(ang) * r), mul(v1, math.sin(ang) * r)))
            tip = add(q, mul(add(n1, mul(u1, math.cos(ang) * 0.3)), 0.03))
            side = norm(cross(n1, u1))
            p.tri(add(q, mul(side, 0.006)), add(q, mul(side, -0.006)), tip, "seed", c)

    for k in range(4):  # a few yellow flowers and red fruits along the upper edges
        c, u, v, n = pads[k * 3 + 1][:4]
        at = add(c, mul(n, 0.03))
        blossom(p, at, norm(add(n, (0.0, 0.5, 0.0))), 5, 0.035, 0.04, "petal", heart="heart", heart_r=0.009, cup=0.2, turn=rng.uniform(0, 1))
        fr = add(add(c, mul(u, 0.12)), (0.0, 0.05, 0.0))
        bud(p, fr, (0.0, 1.0, 0.0), 0.05, 0.015, "fruit", sides=4)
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
