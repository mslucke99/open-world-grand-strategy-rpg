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
    W = 3.84  # one wind for the whole stand: the leaves and plumes all lean the same way
    wd = (math.cos(W), 0.0, math.sin(W))
    dead = (2, 7, 12)  # three straw canes among them
    for i in range(16):
        a = i * 2.4 + rng.uniform(-0.25, 0.25)
        rad = 0.06 + i * 0.07
        foot = (math.cos(a) * rad, -0.02, math.sin(a) * rad)
        is_dead = i in dead
        h = rng.uniform(0.9, 1.25) if is_dead else rng.uniform(1.2, 2.1)
        lean = rng.uniform(0.06, 0.22)
        d = norm(add(mul(wd, math.sin(lean)), mul(UP, math.cos(lean))))
        cane = bend(foot, d, h, rng.uniform(0.3, 0.6) if is_dead else rng.uniform(0.05, 0.35), 2)
        stem(p, cane, 0.014, 0.008, "bark" if is_dead else "stem", sides=3)
        if is_dead:
            continue
        for t in sorted(rng.sample([0.14, 0.26, 0.38, 0.5, 0.62, 0.74], rng.choice([5, 6]))):  # the leaves come from the joints
            foot_l = along(cane, t + rng.uniform(-0.04, 0.04))
            az = W + rng.uniform(-0.3, 0.3)
            ld = norm((math.cos(az), rng.uniform(0.3, 0.6), math.sin(az)))
            lp = bend(foot_l, ld, rng.uniform(0.5, 0.7), rng.uniform(0.9, 1.3), 2)
            strap(p, lp, [0.008, rng.uniform(0.015, 0.02), 0.0], "leaf", tip="leaf_high", roll=rng.uniform(0.5, 0.9))
        if i in (1, 10):  # two canes have lost their plumes
            continue
        top = cane[-1]
        pd = norm(add(mul(wd, 0.8), mul(UP, 0.5)))
        spike = bend(top, pd, rng.uniform(0.28, 0.32), 1.5, 3)
        for k in range(8):  # the soft plume: four thin spikelets at each node, drooping with the wind
            f = 0.08 + k * 0.125
            q = along(spike, f)
            t = sub(along(spike, f + 0.03), along(spike, f - 0.03))
            s = side_of(t)
            L = (0.14 - 0.04 * f) * rng.uniform(0.85, 1.1)
            for dd in (add(add(s, mul(t, 0.6)), mul(UP, 0.2)), add(add(mul(s, -1.0), mul(t, 0.6)), mul(UP, 0.2)), add(t, mul(UP, 0.35)), add(add(mul(s, 0.5), mul(t, 0.9)), mul(UP, 0.1))):
                dd = norm(dd)
                p.tri(add(q, mul(s, 0.0035)), sub(q, mul(s, 0.0035)), add(q, mul(dd, L)), "seed", sub(q, mul(UP, 0.02)))
    for k in range(28):  # the short blades at the foot, so that it is full there
        a = rng.uniform(0, TAU)
        rr = rng.uniform(0.05, 0.5)
        foot = (math.cos(a) * rr, -0.03, math.sin(a) * rr)
        d = way(rng.uniform(0, TAU), rng.uniform(0.9, 1.35))
        pts = bend(foot, d, rng.uniform(0.14, 0.3), rng.uniform(0.4, 0.9), 2)
        strap(p, pts, [0.005, 0.013, 0.0], "leaf_low", tip="leaf", roll=0.5)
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
    wd = (math.cos(0.9), 0.0, math.sin(0.9))  # the wind, that blows every tuft to one side
    for k in range(9):
        a = k * 2.4 + rng.uniform(-0.2, 0.2)
        rr = 0.04 + k * 0.05
        foot = (math.cos(a) * rr, -0.03, math.sin(a) * rr)
        h = 0.42 + (k % 3) * 0.12 + rng.uniform(0, 0.08)
        stalk = bend(foot, add(UP, mul(wd, 0.2)), h, 0.7, 3)  # nodding
        stem(p, stalk, 0.0035, 0.0022, "stem", sides=3)
        T = stalk[-1]
        for j in range(20):  # the hair: thin triangles from one point, blown to one side
            blow = add(add(mul(wd, 1.0), mul(UP, rng.uniform(-0.5, 0.2))), mul(side_of(wd), rng.gauss(0.0, 0.35)))
            dd = norm(blow)
            s = side_of(dd)
            L = rng.uniform(0.09, 0.14)
            p.tri(T, add(add(T, mul(dd, L)), mul(s, 0.003)), sub(add(T, mul(dd, L)), mul(s, 0.003)), "petal" if j % 3 else "petal_low", sub(T, mul(UP, 0.03)))
        for j in range(3):  # the thin dark leaves at the foot
            az = a + j * 2.1
            lp = bend(foot, way(az, 1.0), rng.uniform(0.15, 0.2), 0.6, 2)
            strap(p, lp, [0.004, 0.006, 0.0], "leaf", tip="leaf_high", roll=0.3)
    return p


# ---------------------------------------------------------------- alder (a tree: LEAF, NEEDLE cones, wood with no alpha)
def alder(name, seed):
    rng = random.Random(seed)
    p = Part(name, seed)
    cfg = dict(lumps=(3, 4), per_m2=16.0, leaf=(0.14, 0.2), width=0.6)
    tops = []
    for i in range(rng.choice([2, 3])):  # two or three trunks from one foot
        az = 0.6 + i * 2.3 + rng.uniform(-0.3, 0.3)
        f = (math.cos(az) * 0.07, 0.0, math.sin(az) * 0.07)
        lean = rng.uniform(0.1, 0.3)
        top_h = rng.uniform(5.0, 5.6)
        pts = [(f[0], -0.12, f[2]), (f[0] * 1.2, 0.8, f[2] * 1.2), (f[0] + math.cos(az) * lean * 2.0, 2.6, f[2] + math.sin(az) * lean * 2.0),
               (f[0] + math.cos(az) * lean * 3.0, top_h, f[2] + math.sin(az) * lean * 3.0)]
        leafy.tube(p, pts, [0.14, 0.12, 0.09, 0.05], "bark", 6, rng, sub_n=2, jitter=0.05, cap0=False, cap1=True)
        tops.append(pts)
        for j in range(2):  # a rising bough off each trunk, out to its crown
            start = along(pts, 0.62 + j * 0.14)
            dirb = way(az + rng.uniform(-0.8, 0.8) + j * 2.0, rng.uniform(0.35, 0.55))
            end = add(start, mul(dirb, rng.uniform(1.4, 1.9)))
            mid = add(lerp(start, end, 0.5), (0.0, 0.08, 0.0))
            leafy.tube(p, [start, mid, end], [0.07, 0.045, 0.02], "bark", 5, rng, sub_n=1, jitter=0.03, cap0=False, cap1=True)
            for q in (end, mid):  # clumps at the end of the bough and halfway along it
                c = add(q, (0.0, 0.1, 0.0)) if q is end else add(q, (0.0, 0.05, 0.0))
                s = (rng.uniform(0.7, 0.85), rng.uniform(0.55, 0.68), rng.uniform(0.7, 0.85))
                leafy.crown(p, c, s, True, cfg, rng)
            for _ in range(2):  # the twigs beyond the end, and a cone on each
                tw_a = add(end, (rng.uniform(-0.05, 0.05), 0.0, rng.uniform(-0.05, 0.05)))
                tw_b = add(tw_a, mul(way(rng.uniform(0, TAU), rng.uniform(0.2, 0.7)), rng.uniform(0.25, 0.4)))
                leafy.twig(p, tw_a, tw_b, 0.012, 0.0, "bark", rng)
                bud(p, add(tw_b, (0.0, -0.02, 0.0)), way(rng.uniform(0, TAU), 0.2), 0.035, 0.011, "fruit", sides=5, fat=0.45)
            bud(p, add(end, (0.0, -0.05, 0.0)), DOWN, 0.06, 0.008, "petal", sides=4, fat=0.35)  # the catkins hang
    return p


# ---------------------------------------------------------------- willow (redo: flora.gd has the plain one)
def willow(name, seed):
    with open(TREES) as f:
        tree = json.load(f)["willow0"]
    rng = random.Random(seed)
    p = Part(name, seed)
    cfg = dict(lumps=(4, 5), per_m2=7.0, leaf=(0.16, 0.22), width=0.5)
    pieces = tree["pieces"]
    trunk = [q for q in pieces if q["is"] == "trunk"]
    t0 = trunk[0]
    P0, P1 = tuple(t0["from"]), tuple(t0["to"])
    pts = [P0, lerp(P0, P1, 0.25)] + [tuple(q["to"]) for q in trunk]
    radii = [t0["r0"], t0["r0"] * 1.16] + [q["r1"] for q in trunk]
    axis, axis_r = leafy.tube(p, pts, radii, "bark", 7, rng, sub_n=3, jitter=0.05, cap0=False, cap1=True)
    for q in [q for q in pieces if q["is"] == "root"]:
        a, b = tuple(q["from"]), tuple(q["to"])
        mid = add(lerp(a, b, 0.5), (0.0, -0.02, 0.0))
        leafy.tube(p, [a, mid, b], [q["r0"], (q["r0"] + q["r1"]) * 0.5, q["r1"]], "bark", 5, rng, sub_n=2, jitter=0.06, cap0=True, cap1=False)
    for q in [q for q in pieces if q["is"] == "bough"]:
        a, b = tuple(q["from"]), tuple(q["to"])
        d = norm(sub(b, a))
        L = length(sub(b, a))
        r0, r1 = q["r0"], q["r1"]
        start = sub(a, mul(d, 0.12))
        mid = add(lerp(a, b, 0.5), (0.0, 0.06 * L, 0.0))
        leafy.tube(p, [start, a, mid, b], [r0 * 1.25, r0 * 1.18, r0 * 0.7 + r1 * 0.3, r1], "bark", 6, rng, sub_n=2, jitter=0.05, cap0=False, cap1=True)
    clumps = [(tuple(q["at"]), tuple(q["size"])) for q in pieces if q["is"] == "leaves" and max(q["size"]) > 0.15]
    for c, s in clumps:
        leafy.crown(p, c, s, True, cfg, rng)
    for c, s in clumps[:1]:  # two more clumps, so that the head is a dome, as the plain one is
        for off in ((0.75, -0.1, 0.35), (-0.6, -0.15, -0.45)):
            leafy.crown(p, add(c, off), mul(s, 0.8), True, cfg, rng)
    # the curtain: long thin twigs that hang from the rim of the crown almost to the ground, with pairs of narrow leaves
    for n in range(56):
        c, s = clumps[n % len(clumps)]
        a = rng.uniform(0, TAU)
        out = (math.cos(a), 0.0, math.sin(a))
        S = (c[0] + out[0] * s[0] * 0.9, c[1] - s[1] * rng.uniform(0.2, 0.45), c[2] + out[2] * s[2] * 0.9)
        drop = rng.uniform(2.3, 3.5)
        reach = rng.uniform(0.35, 0.8)
        sway = rng.uniform(0, TAU)
        strand = []
        for j in range(5):
            t = j / 4.0
            sw = math.sin(t * 2.4 + sway) * 0.06
            strand.append((S[0] + out[0] * reach * t ** 0.8 + sw, S[1] - drop * t, S[2] + out[2] * reach * t ** 0.8 - sw))
        for j in range(4):
            a0, b0 = strand[j], strand[j + 1]
            stem_r = 0.018 * (1.0 - 0.3 * j / 4.0)
            leafy.twig(p, a0, b0, stem_r, stem_r * 0.8, "bark", rng) if j < 3 else leafy.twig(p, a0, b0, stem_r * 0.8, 0.0, "bark", rng)
        for j in range(8):  # pairs of narrow leaves at the nodes and between them, some missing so that the curtain is airy
            seg = j // 2
            node = strand[seg + 1] if j % 2 == 0 else lerp(strand[seg], strand[seg + 1], 0.5)
            tang = norm(sub(strand[seg + 1], strand[seg]))
            perp = side_of(tang)
            for sgn in (1.0, -1.0):
                if rng.random() < 0.15:
                    continue
                d = norm(add(add(mul(tang, 0.35), mul(perp, sgn * 0.9)), add(mul(DOWN, 0.6), mul(out, 0.25))))
                L = rng.uniform(0.11, 0.13)
                slot = "leaf_high" if node[1] > c[1] else ("leaf_low" if node[1] < c[1] - s[1] * 0.3 else "leaf")
                slot += rng.choice(["", "", "~1", "~-1"])
                q = norm(cross(d, tang))
                p.tri(add(node, mul(q, 0.012)), sub(node, mul(q, 0.012)), add(node, mul(d, L)), slot, sub(node, mul(UP, 0.05)))
    return p


def pieces():
    out = []
    for make, name, seed in [(reeds, "reeds0", 11), (bulrush, "bulrush0", 12), (irises, "irises0", 13), (kingcup, "kingcup0", 14),
                             (cotton, "cotton0", 15), (alder, "alder0", 16), (willow, "willow0", 17)]:
        part = make(name, seed)
        print("TRIS %s: %d" % (name, len(part.tris)))
        out.append(part)
    return out
