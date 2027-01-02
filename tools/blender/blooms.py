"""The flowers of the meadows: poppy, oxeye daisy, cornflower, buttercup, cow parsley and thistle. Into assets/parts/fine/blooms.glb.
See README.md here, "Plants". Each object is a clump: 7 to 10 flowers among 20 to 40 overlapping leaves, not one flower,
because the game scatters hundreds of them.

Every plant here is over 25 cm tall, so all of it is REED (see flora.gd). The plain drawing of each kind is in blooms.gd, and
its stalks come from the same rule, clump() below, with the same numbers there.
"""
import math
import random

from kit import Part, add, sub, mul, cross, norm
from green import TAU, GOLDEN, UP, way, across, bend, leaf, blade, stem, bud, umbel


def frac(x):
    return x % 1.0


def clump(form, n, far0, spread, rise0):
    """The stalks of one clump: (angle, distance of the foot from the middle, length, rise, droop) for each. blooms.gd has the same rule."""
    out = []
    for k in range(n):
        a = form * 0.9 + k * GOLDEN
        r = 0.02 + 0.05 * frac(k * 0.37 + form * 0.3)
        far = far0 + spread * frac(k * 0.61 + form * 0.5)
        rise = rise0 - 0.12 * frac(k * 0.53)
        droop = 0.25 + 0.3 * frac(k * 0.29)
        out.append((a, r, far, rise, droop))
    return out


def foot_of(k, a, spread=0.41):
    """Where leaf k stands: round the middle, a little out from the plant."""
    r = 0.01 + 0.05 * frac(k * spread)
    return (math.cos(a) * r, 0.0, math.sin(a) * r)


def frame(d):
    d = norm(d)
    u = norm(cross(d, UP if abs(d[1]) < 0.9 else (1.0, 0.0, 0.0)))
    return d, u, cross(d, u)


def petal(p, root, out, d, L, W, slot, low, rng, crumple=0.05):
    """One petal: a broad strip from root along out, L long and W across, 4 triangles. Its rim is crumpled a little; its foot is `low`."""
    out = norm(out)
    side = norm(cross(out, d))

    def j():
        return rng.uniform(-crumple, crumple)

    mid = add(root, mul(out, L * 0.55))
    ml = add(mid, mul(side, W * 0.5))
    mr = add(mid, mul(side, -W * 0.5))
    tl = add(add(root, mul(out, L * (0.9 + j()))), mul(side, W * (0.5 + j())))
    tr = add(add(root, mul(out, L * (0.9 + j()))), mul(side, -W * (0.5 + j())))
    tc = add(root, mul(out, L * (1.0 + j())))
    inside = sub(mid, mul(d, L))
    p.tri(root, ml, mr, low or slot, inside)
    p.tri(ml, tl, tc, slot, inside)
    p.tri(ml, tc, mr, slot, inside)
    p.tri(mr, tc, tr, slot, inside)


def dome(p, at, d, r, n, slot, rise=0.5):
    """A low round heart, a button of n triangles, at the middle of a flower that faces d."""
    d, u, v = frame(d)
    rim = [add(at, add(add(mul(u, math.cos(TAU * i / n) * r), mul(v, math.sin(TAU * i / n) * r)), mul(d, r * 0.02))) for i in range(n)]
    p.fan(rim, add(at, mul(d, r * rise)), slot, sub(at, d))


def flower(p, at, d, n, L, W, cup, turn, rng, slot, low=None):
    """n petals round at, facing d: each L long and W across, lifted by cup (0 flat, 1 a goblet)."""
    d, u, v = frame(d)
    for k in range(n):
        a = turn + TAU * k / n + rng.uniform(-0.08, 0.08)
        out = add(add(mul(u, math.cos(a)), mul(v, math.sin(a))), mul(d, cup))
        petal(p, at, out, d, L * rng.uniform(0.94, 1.06), W * rng.uniform(0.94, 1.06), slot, low, rng)


def poppy_head(p, at, d, R, rng, turn):
    """Four broad petals lying out, four smaller ones standing up between them, and a near-black heart."""
    flower(p, at, d, 4, R, R * 1.15, 0.9, turn, rng, "petal", "petal_low")
    flower(p, at, d, 4, R * 0.8, R * 0.95, 1.5, turn + math.pi / 4, rng, "petal", "petal_low")
    dome(p, add(at, mul(norm(d), R * 0.03)), d, R * 0.30, 6, "heart", rise=0.6)


def daisy_head(p, at, d, R, rng):
    """Twelve narrow white petals, and a domed yellow heart."""
    flower(p, at, d, 12, R, R * 0.26, 0.3, rng.uniform(0, TAU), rng, "petal", "petal_low")
    dome(p, at, d, R * 0.30, 6, "heart", rise=0.7)


def cup_head(p, at, d, R, rng):
    """Five round glossy petals cupped round a small heart."""
    flower(p, at, d, 5, R, R * 1.0, 0.8, rng.uniform(0, TAU), rng, "petal", "petal_low")
    dome(p, at, d, R * 0.35, 4, "heart", rise=0.6)


def floret(p, at, out, d, L, slot, low):
    """One floret of a cornflower: a short tube, flaring into three lobes with the middle one longest."""
    out = norm(out)
    e = norm(add(out, mul(d, 0.9)))
    side = norm(cross(e, d))
    p0 = add(at, mul(out, 0.003))
    b0, b1 = add(p0, mul(side, 0.003)), add(p0, mul(side, -0.003))
    m0 = add(p0, add(mul(e, L * 0.6), mul(side, 0.005)))
    m1 = add(p0, add(mul(e, L * 0.6), mul(side, -0.005)))
    tl = add(p0, add(mul(e, L), mul(side, 0.008)))
    tr = add(p0, add(mul(e, L), mul(side, -0.008)))
    tc = add(p0, mul(e, L * 1.08))
    inside = sub(p0, d)
    p.quad(b0, b1, m1, m0, low, inside)
    p.tri(m0, tl, tc, slot, inside)
    p.tri(m0, tc, m1, slot, inside)
    p.tri(m1, tc, tr, slot, inside)


def cornhead(p, at, d, rng):
    """Eleven ragged florets in strong blue round a purple middle, and a scaly green knob under the head."""
    d, u, v = frame(d)
    n = 11
    for k in range(n):
        a = k * TAU / n + rng.uniform(-0.12, 0.12)
        out = add(mul(u, math.cos(a)), mul(v, math.sin(a)))
        floret(p, at, out, d, 0.034 * rng.uniform(0.8, 1.12), "petal", "petal_low")
    dome(p, at, d, 0.010, 6, "heart", rise=0.5)
    bud(p, at, mul(d, -1.0), 0.015, 0.006, "leaf", sides=5)


def fingers(p, foot, a, far, wide, rng, slot, tip):
    """A buttercup leaf cut into three: three long narrow fingers from one foot."""
    for da in (-0.75, 0.0, 0.75):
        L = far * (0.8 if da else 1.0) * rng.uniform(0.9, 1.08)
        blade(p, foot, way(a + da, 0.3), L, wide, slot, droop=0.5, steps=2, tip=tip)


def fern(p, foot, d, far, leaflet, slot, rib, rng, droop=0.6, nodes=4):
    """A ferny leaf: a thin rib, and at each node two leaflets going out and forward, shorter towards the tip."""
    pts = bend(foot, d, far, droop, nodes + 1)
    blade(p, foot, d, far, 0.004, rib, droop=droop, steps=nodes + 1)
    for k in range(1, nodes + 1):
        c = pts[k]
        run = norm(sub(pts[k + 1], pts[k - 1]))
        s = across(run)
        L = leaflet * (1.0 - 0.14 * k) * rng.uniform(0.85, 1.1)
        for sg in (1.0, -1.0):
            e = norm(add(mul(s, sg * 0.9), mul(run, 0.5)))
            f = across(e)
            mid = add(c, mul(e, L * 0.5))
            p.quad(c, add(mid, mul(f, L * 0.2)), add(c, mul(e, L)), sub(mid, mul(f, L * 0.2)), slot, sub(c, UP))
    end = pts[-1]
    t = norm(sub(pts[-1], pts[-2]))
    p.tri(pts[-2], end, add(end, mul(t, leaflet * 0.3)), slot, sub(end, UP))


def urn(p, at):
    """A seed pod like a small urn with a flat lid, standing on at."""
    rows = [(0.0, 0.004), (0.010, 0.009), (0.020, 0.010), (0.026, 0.006), (0.028, 0.012)]
    sides = 5
    rings = [[add(at, (math.cos(TAU * i / sides) * rad, h, math.sin(TAU * i / sides) * rad)) for i in range(sides)] for h, rad in rows]
    for j in range(len(rows) - 1):
        mid = add(at, (0.0, (rows[j][0] + rows[j + 1][0]) * 0.5, 0.0))
        for i in range(sides):
            k = (i + 1) % sides
            p.quad(rings[j][i], rings[j][k], rings[j + 1][k], rings[j + 1][i], "seed", mid)
    p.fan(rings[-1], add(at, (0.0, 0.029, 0.0)), "seed", at)


def knob(p, at, r, rng):
    """A round spiny head of a thistle, with a brush of purple on top."""
    rows = [(-0.10, 0.90), (0.45, 1.00), (0.85, 0.70)]  # (height, radius), in units of r
    n = 7
    turn = rng.uniform(0, TAU)
    rings = [[add(at, (math.cos(turn + TAU * i / n) * rad * r, h * r, math.sin(turn + TAU * i / n) * rad * r)) for i in range(n)]
             for h, rad in rows]
    for j in range(2):
        mid = add(at, (0.0, (rows[j][0] + rows[j + 1][0]) * 0.5 * r, 0.0))
        for i in range(n):
            k = (i + 1) % n
            p.quad(rings[j][i], rings[j][k], rings[j + 1][k], rings[j + 1][i], "seed", mid)
    p.fan(rings[-1], add(at, (0.0, 1.05 * r, 0.0)), "seed", at)
    p.fan(rings[0], add(at, (0.0, -0.05 * r, 0.0)), "seed", add(at, (0.0, 0.4 * r, 0.0)))
    for i in range(12):  # spines on the round, lying out
        a = TAU * (i + 0.5) / 12
        base = add(at, (math.cos(a) * r, 0.45 * r, math.sin(a) * r))
        side = (-math.sin(a) * r * 0.10, 0.0, math.cos(a) * r * 0.10)
        tip = add(at, (math.cos(a) * r * 1.45, 0.62 * r, math.sin(a) * r * 1.45))
        p.tri(add(base, side), sub(base, side), tip, "leaf_low", at)
    ring = [add(at, (math.cos(TAU * i / 6) * 0.35 * r, 0.95 * r, math.sin(TAU * i / 6) * 0.35 * r)) for i in range(6)]
    for i in range(6):  # the purple brush: six short spikes round a little cone
        k = (i + 1) % 6
        tip = add(at, (math.cos(TAU * (i + 0.5) / 6) * 0.2 * r, 1.45 * r, math.sin(TAU * (i + 0.5) / 6) * 0.2 * r))
        p.tri(ring[i], ring[k], tip, "heart", at)


def lerp_pt(a, b):
    return mul(add(a, b), 0.5)


def spiny(p, foot, d, far, wide, spine, rng, n=6, droop=0.8):
    """A long wavy leaf with little spines along both edges, which point out and forward."""
    pts = bend(foot, d, far, droop, n)
    left, right, side_of = [], [], []
    for k in range(n + 1):
        t = k / n
        run = norm(sub(pts[min(k + 1, n)], pts[max(k - 1, 0)]))
        s = across(run)
        w = wide * 0.5 * math.sin(math.pi * (0.15 + 0.7 * (1.0 - t)))
        c = add(pts[k], mul(s, wide * 0.3 * math.sin(math.pi * 3.0 * t) * rng.uniform(0.9, 1.1)))
        left.append(add(c, mul(s, w)))
        right.append(sub(c, mul(s, w)))
        side_of.append(s)
    for k in range(n):
        inside = sub(pts[k], UP)
        p.quad(left[k], left[k + 1], right[k + 1], right[k], "leaf", inside)
        s = side_of[k]
        mid_l = lerp_pt(left[k], left[k + 1])
        mid_r = lerp_pt(right[k], right[k + 1])
        p.tri(left[k], add(mid_l, mul(s, spine)), left[k + 1], "leaf_low", inside)
        p.tri(right[k], right[k + 1], sub(mid_r, mul(s, spine)), "leaf_low", inside)
    end = pts[-1]
    t = norm(sub(pts[-1], pts[-2]))
    p.tri(left[n], right[n], add(end, mul(t, spine * 2.0)), "leaf_low", sub(end, UP))


def poppy(name, seed, form):
    rng = random.Random(seed)
    p = Part(name, seed)
    for k in range(24):  # 24 leaves lying out low down, overlapping so that no ground shows at the foot
        a = k * GOLDEN + 0.4 * form
        leaf(p, foot_of(k, a), way(a, 0.15 + 0.3 * frac(k * 0.7)), 0.12 + 0.08 * frac(k * 0.53), 0.05,
             "leaf", droop=0.7, fold=0.2, widest=0.45, steps=2, tip="leaf_high")
    for k, (a, r, far, rise, droop) in enumerate(clump(form, 8, 0.38, 0.14, 1.30)):
        kind = "bud" if k == 5 else "pod" if k == 7 else "flower"
        foot = (math.cos(a) * r, 0.0, math.sin(a) * r)
        pts = bend(foot, way(a, rise), far, 1.6 if kind == "bud" else droop, 4)
        stem(p, pts, 0.0045, 0.0028, "stem", sides=3)
        t = norm(sub(pts[-1], pts[-2]))
        if kind == "flower":
            poppy_head(p, pts[-1], add(t, mul(UP, 0.8)), 0.055, rng, rng.uniform(0, TAU))
        elif kind == "bud":  # the head hangs on its hook
            bud(p, pts[-1], t, 0.03, 0.009, "leaf", sides=5)
        else:
            urn(p, pts[-1])
    return p


def oxeye(name, seed, form):
    rng = random.Random(seed)
    p = Part(name, seed)
    for k in range(20):  # spoon-shaped leaves, overlapping, at the foot
        a = k * GOLDEN + 0.3 * form
        leaf(p, foot_of(k, a), way(a, 0.2 + 0.25 * frac(k * 0.7)), 0.07 + 0.03 * frac(k * 0.53), 0.04,
             "leaf", droop=0.35, fold=0.12, widest=0.8, steps=2, tip="leaf_high")
    for a, r, far, rise, droop in clump(form, 8, 0.42, 0.18, 1.32):
        foot = (math.cos(a) * r, 0.0, math.sin(a) * r)
        pts = bend(foot, way(a, rise), far, droop, 3)
        stem(p, pts, 0.0035, 0.0024, "stem", sides=3)
        daisy_head(p, pts[-1], add(UP, mul(way(a, 0.0), 0.8)), 0.045, rng)
    return p


def cornflower(name, seed):
    rng = random.Random(seed)
    p = Part(name, seed)
    for k in range(20):  # narrow grey-green leaves, low down
        a = k * GOLDEN
        leaf(p, foot_of(k, a), way(a, 0.25 + 0.3 * frac(k * 0.7)), 0.08 + 0.05 * frac(k * 0.53), 0.016,
             "leaf", droop=0.7, fold=0.1, steps=1, tip="leaf_high")
    for a, r, far, rise, droop in clump(0, 7, 0.45, 0.12, 1.25):
        foot = (math.cos(a) * r, 0.0, math.sin(a) * r)
        pts = bend(foot, way(a, rise), far, droop, 3)
        stem(p, pts, 0.0035, 0.0025, "stem", sides=3)
        cornhead(p, pts[-1], add(UP, mul(way(a, 0.0), 0.4)), rng)
    return p


def buttercup(name, seed):
    rng = random.Random(seed)
    p = Part(name, seed)
    for k in range(20):  # leaves cut in three, at the foot
        a = k * GOLDEN + seed * 0.1
        fingers(p, foot_of(k, a), a, 0.07 + 0.04 * frac(k * 0.53), 0.024, rng, "leaf", "leaf_high")
    for a, r, far, rise, droop in clump(0, 10, 0.34, 0.08, 1.25):
        foot = (math.cos(a) * r, 0.0, math.sin(a) * r)
        pts = bend(foot, way(a, rise), far, droop, 2)
        stem(p, pts, 0.0028, 0.0018, "stem", sides=3)
        cup_head(p, pts[-1], add(UP, mul(way(a, 0.0), 0.5)), 0.0225, rng)
    return p


def parsley(name, seed, form):
    rng = random.Random(seed)
    p = Part(name, seed)
    for k in range(20):  # ferny leaves, overlapping, at the foot
        a = k * GOLDEN + seed
        fern(p, foot_of(k, a), way(a, 0.15 + 0.3 * frac(k * 0.7)), 0.16 + 0.08 * frac(k * 0.53), 0.09, "leaf", "leaf_high", rng,
             droop=0.7, nodes=2)
    for a, r, far, rise, droop in clump(form, 4, 0.50, 0.08, 1.30):
        foot = (math.cos(a) * r, 0.0, math.sin(a) * r)
        pts = bend(foot, way(a, rise), far, droop, 3)
        stem(p, pts, 0.0065, 0.0040, "stem", sides=5)
        for sg in (1.0, -1.0):  # the stalk forks at its top, into two, and each arm carries a compound head
            ba = a + sg * 0.5
            fork = bend(pts[-1], way(ba, 1.0), 0.28, 0.3, 2)
            stem(p, fork, 0.0040, 0.0025, "stem", sides=3)
            face = add(UP, mul(way(ba, 0.0), 0.5))
            for k in range(3):  # three small umbels, each a little higher than the last
                sub_at = add(fork[-1], mul(UP, 0.012 * k))
                umbel(p, sub_at, face, 5, 0.06 * rng.uniform(0.85, 1.0), "petal", "stem", 0.03, rng, dome=0.3, deep=0.5)
    return p


def thistle(name, seed):
    rng = random.Random(seed)
    p = Part(name, seed)
    for k in range(20):  # long wavy leaves with spines, spreading low down
        a = k * GOLDEN
        spiny(p, foot_of(k, a), way(a, 0.25 + 0.2 * frac(k * 0.7)), 0.20 + 0.10 * frac(k * 0.53), 0.06, 0.010, rng, n=6, droop=0.9)
    for a, r, far, rise, droop in clump(0, 5, 0.50, 0.15, 1.35):
        foot = (math.cos(a) * r, 0.0, math.sin(a) * r)
        pts = bend(foot, way(a, rise), far, droop, 3)
        stem(p, pts, 0.0090, 0.0050, "stem", sides=4)
        knob(p, pts[-1], 0.03, rng)
    return p


def pieces():
    return [poppy("poppy0", 11, 0), poppy("poppy1", 12, 1), oxeye("oxeye0", 21, 0), oxeye("oxeye1", 22, 1),
            cornflower("cornflower0", 31), buttercup("buttercup0", 41), parsley("parsley0", 51, 0), parsley("parsley1", 52, 1),
            thistle("thistle0", 61)]
