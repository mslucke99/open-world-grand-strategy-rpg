"""The mere: what grows by rivers and in marshes. Into assets/parts/fine/mere.glb. See README.md, "Plants".

Reeds, bulrush, yellow flag, kingcup, bog cotton, alder and willow: each one object, named kind + form (reeds0, willow0...).
The plain drawings are in src/gfx/plants/mere.gd (and flora.gd mesh() for the four it already had).
"""
import json
import math
import os
import random

from kit import Part, add, sub, mul, dot, cross, length, norm, lerp
from green import TAU, GOLDEN, UP, way, bend, stem, blossom, bud
import leafy

TREES = os.path.join(os.path.dirname(os.path.abspath(__file__)), "data", "trees.json")
DOWN = (0.0, -1.0, 0.0)


def side_of(t, roll=0.0):
    """A sideways direction across the way t runs, turned by roll about t, so that a flat leaf is not seen edge on."""
    t = norm(t)
    s = cross(t, UP)
    if length(s) < 1e-6:
        s = (1.0, 0.0, 0.0)
    s = norm(s)
    f = cross(t, s)
    return add(mul(s, math.cos(roll)), mul(f, math.sin(roll)))


def along(pts, f):
    """The point a fraction f (0 to 1) of the way along a polyline."""
    f = min(max(f, 0.0), 0.9999) * (len(pts) - 1)
    i = int(f)
    t = f - i
    a, b = pts[i], pts[i + 1]
    return tuple(a[k] + (b[k] - a[k]) * t for k in range(3))


def strap(p, pts, widths, slot, tip=None, roll=0.0, side=None):
    """A flat leaf, blade or petal along pts (one sheet: both faces show). widths are half widths, one to each point. side, if
    given, is the one sideways direction for all of it (a row of leaves: the width runs along the row)."""
    n = len(pts) - 1
    sides = [side] * (n + 1) if side is not None else [side_of(sub(pts[min(k + 1, n)], pts[max(k - 1, 0)]), roll) for k in range(n + 1)]
    left = [add(pts[k], mul(sides[k], widths[k])) for k in range(n + 1)]
    right = [sub(pts[k], mul(sides[k], widths[k])) for k in range(n + 1)]
    for k in range(n):
        mid = lerp(pts[k], pts[k + 1], 0.5)
        face = norm(cross(sub(pts[k + 1], pts[k]), sides[k]))
        inside = sub(mid, mul(face, 0.3 * max(widths[k], 0.004) + 0.002))
        s = tip if tip and k == n - 1 else slot
        p.quad(left[k], left[k + 1], right[k + 1], right[k], s, inside)
    return pts[-1]


def cigar(p, base, d, size, r, slot, sides=6):
    """A velvety cigar of bulrush: a round tube that swells in the middle, with a flat top. Returns its top."""
    d = norm(d)
    u = norm(cross(d, (1.0, 0.0, 0.0) if abs(d[0]) < 0.8 else (0.0, 0.0, 1.0)))
    v = cross(d, u)
    rows = [(0.0, 0.75), (0.16, 1.0), (0.84, 1.0), (1.0, 0.6)]
    rings = []
    for t, k in rows:
        o = add(base, mul(d, t * size))
        rings.append([add(o, add(mul(u, math.cos(TAU * i / sides) * r * k), mul(v, math.sin(TAU * i / sides) * r * k))) for i in range(sides)])
    for j in range(len(rows) - 1):
        mid = add(base, mul(d, (rows[j][0] + rows[j + 1][0]) * 0.5 * size))
        for i in range(sides):
            k1 = (i + 1) % sides
            p.quad(rings[j][i], rings[j][k1], rings[j + 1][k1], rings[j + 1][i], slot, mid)
    top = add(base, mul(d, size))
    p.fan(rings[-1], top, slot, sub(top, mul(d, 0.05)))
    return top


# ---------------------------------------------------------------- reeds (redo: flora.gd has the plain one)
def reeds(name, seed):
    rng = random.Random(seed)
    p = Part(name, seed)
    W = 3.84  # the wind: every leaf and plume leans to the same side
    wd = (math.cos(W), 0.0, math.sin(W))
    centres = [(0.3, 0.45), (2.2, 0.55), (3.6, 0.35), (5.1, 0.6)]  # four uneven groups: (angle, distance from the middle)
    canes = []
    for ga, gr in centres:
        for k in range(5):
            canes.append((ga + rng.uniform(-0.35, 0.35), gr * rng.uniform(0.6, 1.2)))
    dead = set(rng.sample(range(20), 2))  # two straw canes among them
    for i, (a, rr) in enumerate(canes):
        foot = (math.cos(a) * rr, -0.02, math.sin(a) * rr)
        is_dead = i in dead
        h = rng.uniform(0.9, 1.25) if is_dead else rng.uniform(1.2, 2.1)
        lean = rng.uniform(0.06, 0.2)
        d = norm(add(mul(wd, math.sin(lean)), mul(UP, math.cos(lean))))
        cane = bend(foot, d, h, rng.uniform(0.3, 0.6) if is_dead else rng.uniform(0.05, 0.3), 3)
        stem(p, cane, 0.014, 0.008, "bark" if is_dead else "stem", sides=3)
        if is_dead:
            continue
        for t in sorted(rng.sample([0.16, 0.3, 0.44, 0.58, 0.72], 5)):  # five long leaves to a cane, from its joints
            az = W + rng.uniform(-0.3, 0.3)
            ld = norm((math.cos(az), rng.uniform(0.25, 0.45), math.sin(az)))
            lp = bend(along(cane, t), ld, rng.uniform(0.55, 0.8), rng.uniform(1.0, 1.6), 3)
            slot = rng.choice(["leaf~-3", "leaf~-1", "leaf", "leaf~1", "leaf~3"])
            strap(p, lp, [0.016, 0.034, 0.024, 0.0], slot, roll=rng.uniform(0.4, 0.8))
        if rng.random() < 0.2:  # most canes have a plume
            continue
        spike = bend(cane[-1], norm(add(mul(wd, 0.9), mul(UP, 0.35))), 0.34, 1.8, 3)
        for k in range(14):  # a soft closed brush: 14 overlapping flat diamonds, straw at the top
            f = k / 13.0 * 0.95
            q = along(spike, f)
            t = sub(along(spike, min(f + 0.04, 1.0)), along(spike, max(f - 0.04, 0.0)))
            s = side_of(t)
            dd = norm(add(add(t, mul(s, rng.uniform(-0.4, 0.4))), mul(DOWN, 0.2)))
            left = add(add(q, mul(dd, 0.06)), mul(s, 0.015))
            right = sub(add(q, mul(dd, 0.06)), mul(s, 0.015))
            tip = add(q, mul(dd, 0.14))
            p.quad(q, left, tip, right, "bark" if k >= 11 else "seed", sub(q, mul(UP, 0.02)))
    for k in range(40):  # upright blades at the foot, between the canes, so that it is full and dark there
        g = rng.choice(centres)
        a = g[0] + rng.uniform(-0.6, 0.6)
        rr = rng.uniform(0.05, 0.6)
        foot = (math.cos(a) * rr, -0.03, math.sin(a) * rr)
        pts = bend(foot, way(rng.uniform(0, TAU), rng.uniform(1.0, 1.4)), rng.uniform(0.5, 0.9), rng.uniform(0.2, 0.7), 3)
        strap(p, pts, [0.012, 0.018, 0.016, 0.0], rng.choice(["leaf_low", "leaf~-2", "leaf_low"]), tip="leaf", roll=0.5)
    return p


# ---------------------------------------------------------------- bulrush
def bulrush(name, seed):
    rng = random.Random(seed)
    p = Part(name, seed)
    for k in range(30):  # the fan of straps, upright, and a few bent over sharply
        az = k * GOLDEN + rng.uniform(-0.2, 0.2)
        rr = rng.uniform(0.0, 0.07)
        foot = (math.cos(az) * rr, -0.02, math.sin(az) * rr)
        bent = k % 6 == 0
        d = way(az + rng.uniform(-0.25, 0.25), rng.uniform(1.35, 1.5))
        pts = bend(foot, d, rng.uniform(1.3, 1.8), rng.uniform(1.3, 1.9) if bent else rng.uniform(0.08, 0.3), 4)
        w = rng.uniform(0.0175, 0.022)
        strap(p, pts, [0.007, w, w * 1.1, w * 0.8, 0.0], "leaf", tip="leaf_high", roll=rng.uniform(0.0, 0.5))
    for k in range(5):  # the stalks, each with its cigar on top and a thin spike above
        az = k * 2.3 + rng.uniform(-0.3, 0.3)
        rr = rng.uniform(0.01, 0.05)
        foot = (math.cos(az) * rr, -0.02, math.sin(az) * rr)
        top_h = rng.uniform(1.2, 1.55)
        stalk = bend(foot, add(UP, (math.cos(az) * 0.06, 0.0, math.sin(az) * 0.06)), top_h, 0.05, 2)
        stem(p, stalk, 0.0095, 0.0075, "stem", sides=3)
        base = stalk[-1]
        size = rng.uniform(0.18, 0.22)
        top = cigar(p, base, UP, size, 0.022, "seed")
        if k == 2:  # one cigar has burst into pale fluff
            for j in range(12):
                a = rng.uniform(0, TAU)
                o = add(top, (math.cos(a) * 0.012, 0.0, math.sin(a) * 0.012))
                dd = norm(add(mul(UP, 0.6), (math.cos(a), rng.uniform(-0.1, 0.2), math.sin(a))))
                s = side_of(dd)
                L = rng.uniform(0.05, 0.09)
                p.tri(sub(o, mul(s, 0.004)), add(o, mul(s, 0.004)), add(o, mul(dd, L)), "petal", sub(top, mul(UP, 0.03)))
        else:
            spike_pts = [top, add(top, (0.0, 0.05, 0.0)), add(top, (0.0, 0.1, 0.0))]
            stem(p, spike_pts, 0.0042, 0.0015, "stem", sides=3)
    return p


# ---------------------------------------------------------------- irises (redo: flora.gd has the plain one)
def irises(name, seed):
    rng = random.Random(seed)
    p = Part(name, seed)
    for f in range(4):  # four fans of sword leaves, each a flat row
        row = f * 1.3 + 0.4
        R = (math.cos(row), 0.0, math.sin(row))  # the width of every leaf runs along the row
        N = (-R[2], 0.0, R[0])  # and they lean out of its plane, a little
        c = (math.cos(f * 2.2) * 0.09, 0.0, math.sin(f * 2.2) * 0.09) if f else (0.0, 0.0, 0.0)
        for k in range(7):
            off = (k - 3) * 0.028
            foot = (c[0] + R[0] * off, -0.02, c[2] + R[2] * off)
            h = 0.6 + 0.3 * (1.0 - abs(k - 3) / 3.0) * rng.uniform(0.85, 1.05)
            d = norm(add(UP, mul(N, rng.uniform(-0.1, 0.15))))
            pts = bend(foot, d, h, rng.uniform(0.3, 0.7), 4)
            w = rng.uniform(0.02, 0.028) * (1.0 - 0.2 * abs(k - 3) / 3.0)
            strap(p, pts, [w * 0.9, w, w * 0.8, w * 0.5, 0.0], "leaf", tip="leaf_high", side=R)
    flowers = []
    for j in range(5):  # the flowers: three falls that hang, three standards that stand
        az = j * 2.1 + rng.uniform(-0.2, 0.2)
        rr = rng.uniform(0.02, 0.12)
        foot = (math.cos(az) * rr, -0.02, math.sin(az) * rr)
        hf = rng.uniform(0.6, 0.85)
        lean = (math.cos(az + 1.0) * 0.05, 0.0, math.sin(az + 1.0) * 0.05)
        stalk = bend(foot, add(UP, lean), hf, 0.15, 3)
        stem(p, stalk, 0.008, 0.005, "stem", sides=3)
        T = stalk[-1]
        flowers.append(stalk)
        turn = rng.uniform(0, TAU)
        for m in range(3):
            fa = turn + m * TAU / 3
            hz = (math.cos(fa), 0.0, math.sin(fa))
            fall = bend(T, add(mul(hz, 0.9), mul(UP, 0.1)), 0.075, 1.0, 2)
            strap(p, fall, [0.012, 0.055, 0.025], "petal", tip="petal_low", roll=0.6)
            q = along(fall, 0.25)
            ft = sub(along(fall, 0.4), q)
            s = side_of(ft)
            nrm = norm(cross(ft, s))
            q = add(q, mul(nrm, 0.002))
            p.tri(add(q, mul(s, 0.016)), sub(q, mul(s, 0.016)), add(q, mul(norm(ft), 0.03)), "heart", sub(q, mul(nrm, 0.05)))
            ta = fa + TAU / 6
            sd = norm(add(mul((math.cos(ta), 0.0, math.sin(ta)), 0.5), mul(UP, 0.9)))
            std = bend(T, sd, 0.06, 0.3, 2)
            strap(p, std, [0.004, 0.022, 0.0], "petal_low", side=side_of(sd))
    bud(p, along(flowers[0], 0.9), add(UP, (0.12, 0.0, 0.0)), 0.05, 0.01, "stem", sides=4)  # a pointed bud beside one
    return p


# ---------------------------------------------------------------- kingcup (BLADE leaves, PETAL flowers)
def kingcup(name, seed):
    rng = random.Random(seed)
    p = Part(name, seed)
    hub = (0.0, 0.02, 0.0)
    for j in range(12):  # a dark base under the mound, so that no ground shows through
        a0, a1 = TAU * j / 12, TAU * (j + 1) / 12
        p.tri(hub, (math.cos(a0) * 0.22, 0.015, math.sin(a0) * 0.22), (math.cos(a1) * 0.22, 0.015, math.sin(a1) * 0.22), "leaf_low", (0.0, -0.05, 0.0))
    for k in range(24):  # kidney leaves, lying out from the hub and tilted up to it
        a = k * GOLDEN + rng.uniform(-0.15, 0.15)
        e1 = (math.cos(a), 0.0, math.sin(a))
        e2 = (-math.sin(a), 0.0, math.cos(a))
        rr = rng.uniform(0.03, 0.2)
        e1t = norm(add(e1, mul(UP, -0.35)))
        C = (e1[0] * rr, 0.03 + 0.05 * (0.2 - rr), e1[2] * rr)
        A, B = 0.05 * rng.uniform(0.95, 1.05), 0.056 * rng.uniform(0.95, 1.05)
        ring = []
        for j in range(10):
            th = TAU * j / 10 + 0.2
            ca = A * math.cos(th) + (0.45 * A if math.cos(th) < -0.6 else 0.0)  # a notch where the stalk comes in
            ring.append(add(C, add(mul(e1t, ca), mul(e2, B * math.sin(th)))))
        notch = add(C, mul(e1t, -0.55 * A))
        slot = "leaf_high" if k % 3 == 0 else ("leaf_low" if rr < 0.12 else "leaf")
        for j in range(10):
            p.tri(C, ring[j], ring[(j + 1) % 10], slot, sub(C, mul(UP, 0.05)))
        stem(p, [hub, notch], 0.003, 0.0025, "stem", sides=3)
    for k in range(8):  # the cups on their stalks, above the mound
        a = k * 2.4 + rng.uniform(-0.2, 0.2)
        rr = rng.uniform(0.03, 0.14)
        foot = (math.cos(a) * rr, 0.02, math.sin(a) * rr)
        top_h = rng.uniform(0.24, 0.32)
        radial = (math.cos(a), 0.0, math.sin(a))
        stalk = bend(foot, add(UP, mul(radial, 0.1)), top_h, 0.25, 2)
        stem(p, stalk, 0.0065, 0.0045, "stem", sides=3)
        T = stalk[-1]
        d = norm(add(mul(UP, 0.9), mul(radial, 0.35)))
        blossom(p, T, d, 5, 0.035, 0.045, "petal", heart="heart", heart_r=0.014, cup=0.35, turn=rng.uniform(0, 1), blunt=0.75, tip="petal_low")
    return p


# ---------------------------------------------------------------- bog cotton (redo)
def cotton(name, seed):
    rng = random.Random(seed)
    p = Part(name, seed)
    wd = (math.cos(0.9), 0.0, math.sin(0.9))  # the wind, that blows every tuft to the lee side
    for k in range(7):
        a = k * 2.4 + rng.uniform(-0.2, 0.2)
        rr = 0.05 + k * 0.07
        foot = (math.cos(a) * rr, -0.03, math.sin(a) * rr)
        h = 0.42 + (k % 3) * 0.12 + rng.uniform(0, 0.08)
        stalk = [add(foot, mul(UP, h * f)) for f in (0.0, 0.27, 0.53, 0.8)]  # straight up, and nodding only in the last fifth
        stalk += bend(stalk[-1], add(UP, mul(wd, 0.3)), h * 0.2, 1.3, 2)[1:]
        stem(p, stalk, 0.0035, 0.0022, "stem", sides=3)
        T = stalk[-1]
        bud(p, add(T, mul(UP, -0.03)), UP, 0.07, 0.03, "petal~-2", sides=6, fat=0.5)  # the core of the ball of silk
        M = add(T, mul(UP, 0.03))
        for j in range(22):  # 22 flat silky petals, over it in all directions, bent down and to the lee
            v = (rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 1))
            dd = norm(add(add(norm(v), mul(wd, 0.8)), mul(DOWN, 0.4)))
            petal = bend(add(M, mul(dd, 0.02)), dd, 0.085, 0.6, 2)
            strap(p, petal, [0.002, 0.015, 0.0], "petal", tip="petal_low", roll=rng.uniform(0.3, 0.9))
    for j in range(40):  # at the foot a full tuft of dark thin leaves, reddish at the tips
        a = rng.uniform(0, TAU)
        rr = rng.uniform(0.0, 0.08)
        foot = (math.cos(a) * rr, -0.03, math.sin(a) * rr)
        lp = bend(foot, way(a + rng.uniform(-0.3, 0.3), rng.uniform(0.8, 1.2)), rng.uniform(0.25, 0.4), 0.6, 2)
        strap(p, lp, [0.002, 0.006, 0.0], "leaf", tip="leaf_high", roll=0.3)
    return p


# ---------------------------------------------------------------- alder (a tree: LEAF for leaves, NEEDLE for cones, wood with no alpha)
def alder(name, seed):
    rng = random.Random(seed)
    p = Part(name, seed)
    cfg = dict(lumps=(3, 4), per_m2=14.0, leaf=(0.2, 0.3), width=0.6)
    leafy.tube(p, [(0.0, -0.12, 0.0), (0.0, 1.5, 0.0), (0.0, 3.5, 0.0), (0.03, 6.0, 0.0)], [0.20, 0.15, 0.09, 0.04], "bark", 7, rng,
               sub_n=3, jitter=0.04, cap0=False, cap1=True)  # one clear leader to the top
    leafy.tube(p, [(0.0, -0.12, 0.0), (0.08, 1.4, 0.05), (0.2, 3.0, 0.1), (0.28, 4.5, 0.12)], [0.17, 0.11, 0.07, 0.04], "bark", 6, rng,
               sub_n=2, jitter=0.04, cap0=False, cap1=True)  # a second trunk from the same foot
    for j in range(4):  # four roots that lie over the ground
        az = j * TAU / 4 + 0.5
        a = (math.cos(az) * 0.1, -0.06, math.sin(az) * 0.1)
        mid = (math.cos(az) * 0.3, -0.03, math.sin(az) * 0.3)
        b = (math.cos(az) * 0.6, -0.02, math.sin(az) * 0.6)
        leafy.tube(p, [a, mid, b], [0.07, 0.05, 0.03], "bark", 5, rng, sub_n=2, jitter=0.05, cap0=True, cap1=True)
    clumps = []
    for k in range(11):  # the crown: an egg of 11 clumps on a spiral round the leader
        a = k * GOLDEN
        dist = 1.0 - 0.9 * (k / 10.0)
        h = 2.3 + k * 0.38
        c = (math.cos(a) * dist, h, math.sin(a) * dist)
        hw = 0.85 - 0.35 * (k / 10.0)
        leafy.tube(p, [(0.0, h - 0.3, 0.0), c], [0.06, 0.025], "bark", 5, rng, sub_n=1, jitter=0.03, cap0=False, cap1=True)  # a bough into it
        leafy.crown(p, c, (hw, 0.6, hw), True, cfg, rng)
        clumps.append((c, hw))
    for k in (1, 3, 5, 6, 8, 9):  # cones and catkins hang in threes from the lower side of six clumps
        c, hw = clumps[k]
        for j in range(3):
            ang = rng.uniform(0, TAU)
            out = (math.cos(ang), 0.0, math.sin(ang))
            at = add(c, (out[0] * hw * 0.75, -0.27, out[2] * hw * 0.75))
            bud(p, at, norm(add(mul(DOWN, 0.8), mul(out, 0.3))), 0.07, 0.022, "fruit", sides=5, fat=0.45)
            bud(p, add(at, mul(out, 0.02)), DOWN, 0.12, 0.018, "petal", sides=4, fat=0.35)
    for j in range(4):  # a few rising twigs on the top, so that the crown is not a bare leader
        a = rng.uniform(0, TAU)
        leafy.twig(p, (0.0, 5.2, 0.0), (math.cos(a) * 0.3, 5.9, math.sin(a) * 0.3), 0.012, 0.0, "bark", rng)
    return p


# ---------------------------------------------------------------- willow (redo: flora.gd has the plain one)
def willow(name, seed):
    with open(TREES) as f:
        tree = json.load(f)["willow0"]
    rng = random.Random(seed)
    p = Part(name, seed)
    cfg = dict(lumps=(4, 5), per_m2=7.5, leaf=(0.16, 0.22), width=0.5)
    pieces = tree["pieces"]
    trunk = [q for q in pieces if q["is"] == "trunk"]
    t0 = trunk[0]
    P0, P1 = tuple(t0["from"]), tuple(t0["to"])
    pts = [P0, lerp(P0, P1, 0.25)] + [tuple(q["to"]) for q in trunk]
    radii = [t0["r0"], t0["r0"] * 1.16] + [q["r1"] for q in trunk]
    leafy.tube(p, pts, radii, "bark", 7, rng, sub_n=3, jitter=0.05, cap0=False, cap1=True)
    for q in [q for q in pieces if q["is"] == "root"]:
        a, b = tuple(q["from"]), tuple(q["to"])
        mid = add(lerp(a, b, 0.5), (0.0, -0.02, 0.0))
        leafy.tube(p, [a, mid, b], [q["r0"], (q["r0"] + q["r1"]) * 0.5, q["r1"]], "bark", 5, rng, sub_n=2, jitter=0.06, cap0=True, cap1=False)
    top = pts[-1]
    CROWN = (0.4, 4.0, 0.0)  # the head, about 1.9 m across and 0.95 m high, as the plain one
    offs = [(0.95, 0.0, 0.35), (-0.95, -0.1, -0.35), (0.1, 0.15, -0.95), (-0.2, 0.05, 1.0)]
    crown = [add(CROWN, o) for o in offs]
    for c in crown:  # six boughs from the trunk's top up and out into the clumps
        leafy.crown(p, c, (1.35, 1.0, 1.35), True, cfg, rng)
    for c in crown + [crown[0], crown[1]]:
        mid = add(lerp(top, c, 0.5), (0.0, 0.2, 0.0))
        leafy.tube(p, [top, mid, c], [0.16, 0.11, 0.05], "bark", 6, rng, sub_n=2, jitter=0.04, cap0=False, cap1=True)
    # the curtain: 60 strands in tresses of 4 or 5, with gaps, each a row of 9 overlapping hanging leaves
    sizes = []
    while sum(sizes) < 60:
        sizes.append(min(rng.choice([4, 5]), 60 - sum(sizes)))
    strand_no = 0
    for ti, m in enumerate(sizes):
        ta = ti * TAU / len(sizes) + rng.uniform(-0.1, 0.1)
        for j in range(m):
            a = ta + rng.uniform(-0.12, 0.12)
            f = rng.uniform(0.55, 1.0)
            out = (math.cos(a), 0.0, math.sin(a))
            sd = norm(cross(UP, out))
            start_y = rng.uniform(3.3, 3.9)  # inside the crown's rim, and ending 2.4 m lower (0.9 to 1.5 m up)
            S = (CROWN[0] + out[0] * 1.9 * f, start_y, CROWN[2] + out[2] * 1.9 * f)
            nodes = [(S[0] + out[0] * 0.05 * k / 8.0, start_y - 0.30 * k, S[2] + out[2] * 0.05 * k / 8.0) for k in range(9)]
            low = strand_no % 3 == 2
            for k in range(0, 8, 2):  # the thin wood, 0.008 m thick
                leafy.twig(p, nodes[k], nodes[k + 2], 0.008, 0.008, "bark", rng)
            for k in range(9):
                node = nodes[k]
                for sgn in (1.0, -1.0):
                    side = mul(sd, sgn)
                    d = norm(add(add(DOWN, mul(side, 0.22)), mul(out, 0.1)))
                    left = add(add(node, mul(d, 0.21)), mul(sd, 0.035))
                    right = sub(add(node, mul(d, 0.21)), mul(sd, 0.035))
                    tip = add(node, mul(d, 0.42))
                    if low:
                        slot = "leaf_low"
                    elif k <= 2:
                        slot = "leaf_high"
                    else:
                        slot = "leaf"
                    p.quad(node, left, tip, right, slot, sub(node, mul(out, 0.1)))
            strand_no += 1
    return p


def pieces():
    out = []
    for make, name, seed in [(reeds, "reeds0", 11), (bulrush, "bulrush0", 12), (irises, "irises0", 13), (kingcup, "kingcup0", 14),
                             (cotton, "cotton0", 15), (alder, "alder0", 16), (willow, "willow0", 17)]:
        part = make(name, seed)
        print("TRIS %s: %d" % (name, len(part.tris)))
        out.append(part)
    return out
