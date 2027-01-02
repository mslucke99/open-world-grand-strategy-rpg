"""The flowers of the meadows: poppy, oxeye daisy, cornflower, buttercup, cow parsley and thistle. Into assets/parts/fine/blooms.glb.
See README.md here, "Plants". Each object is a clump: stalks standing close in a disc, with their flowers, and three tiers of
leaves round them, not one flower, because the game scatters hundreds of them.

Every plant here is over 25 cm tall, so all of it is REED (see flora.gd). The plain drawing of each kind is in blooms.gd, and
its stalks come from the same rule, stalks() below, with the same numbers there.
"""
import math
import random

from kit import Part, add, sub, mul, cross, norm, length
from green import TAU, GOLDEN, UP, way, across, bend, leaf, blade, stem, bud, umbel


def frac(x):
    return x % 1.0


def tone(k):
    """A tone from leaf~-3 to leaf~3, spread out over the leaves."""
    return -3 + (k * 5) % 7


def stalks(form, n, tall):
    """The stalks of one clump, as (angle, distance of the foot, length, rise): the feet lie over a disc of radius 0.16 in
    sunflower order, each stalk leans at most 0.15 rad outwards, and its height is 0.65 to 1.0 of the tallest. blooms.gd has the same rule."""
    out = []
    for k in range(n):
        a = form * 0.9 + k * GOLDEN
        rr = 0.16 * math.sqrt((k + 0.5) / n)
        lean = 0.15 * frac(k * 0.37 + form * 0.3)
        h = tall * (0.65 + 0.35 * frac(k * 0.61 + form * 0.5))
        out.append((a, rr, h, math.pi / 2 - lean))
    return out


def foot_xz(a, rr):
    return (math.cos(a) * rr, 0.0, math.sin(a) * rr)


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
    """One floret of a cornflower: a short tube, opening into three teeth at its end, the middle one longest. The outer
    florets spread nearly flat."""
    out = norm(out)
    e = norm(add(out, mul(d, 0.3)))
    side = norm(cross(e, d))
    p0 = add(at, mul(out, 0.003))
    b0, b1 = add(p0, mul(side, 0.003)), add(p0, mul(side, -0.003))
    m0 = add(p0, add(mul(e, L * 0.6), mul(side, 0.006)))
    m1 = add(p0, add(mul(e, L * 0.6), mul(side, -0.006)))
    tl = add(p0, add(mul(e, L), mul(side, 0.012)))
    tr = add(p0, add(mul(e, L), mul(side, -0.012)))
    tc = add(p0, mul(e, L * 1.10))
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
        floret(p, at, out, d, 0.051 * rng.uniform(0.85, 1.1), "petal", "petal_low")
    dome(p, at, d, 0.012, 6, "heart", rise=0.5)
    bud(p, at, mul(d, -1.0), 0.02, 0.008, "leaf", sides=5)


def parsley_head(p, at, d, rng):
    """One shallow closed dome, 0.17 m across: nine small umbels, one in the middle and eight round it, each a six-sided fan
    0.05 m across, touching, on thin rays from one point under them."""
    d, u, v = frame(d)
    spots = [(0.0, 0.0)] + [(0.06 * math.cos(TAU * i / 8), 0.06 * math.sin(TAU * i / 8)) for i in range(8)]
    for i, (x, y) in enumerate(spots):
        lift = 0.02 * (1.0 - (x * x + y * y) / 0.0085)
        c = add(at, add(add(mul(u, x), mul(v, y)), mul(d, lift)))
        p.tri(at, add(c, mul(u, 0.004)), sub(c, mul(u, 0.004)), "stem", sub(at, d))
        turn = i * 0.5
        ring = [add(c, add(mul(d, -0.014), add(mul(u, 0.030 * math.cos(TAU * k / 6 + turn)), mul(v, 0.030 * math.sin(TAU * k / 6 + turn))))) for k in range(6)]  # a little roof, seen from the side too
        p.fan(ring, c, "petal~%d" % (-2 + (i * 3) % 5), sub(c, d))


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


def spiny(p, foot, d, far, wide, spine, rng, slot="leaf", n=6, droop=0.8):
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
        p.quad(left[k], left[k + 1], right[k + 1], right[k], slot, inside)
        s = side_of[k]
        mid_l = mul(add(left[k], left[k + 1]), 0.5)
        mid_r = mul(add(right[k], right[k + 1]), 0.5)
        p.tri(left[k], add(mid_l, mul(s, spine)), left[k + 1], "leaf_low", inside)
        p.tri(right[k], right[k + 1], sub(mid_r, mul(s, spine)), "leaf_low", inside)
    end = pts[-1]
    t = norm(sub(pts[-1], pts[-2]))
    p.tri(left[n], right[n], add(end, mul(t, spine * 2.0)), "leaf_low", sub(end, UP))


def knob_egg(p, at, rng):
    """A thistle's knob: an egg of spiny green, 0.045 across and 0.06 tall, with three rows of spines lying along it."""
    w = 0.0225
    rows = [(-0.03, 0.55), (-0.01, 0.95), (0.01, 1.0), (0.03, 0.6)]  # (height from at, share of the half-width)
    n = 7
    turn = rng.uniform(0, TAU)
    rings = [[add(at, (math.cos(turn + TAU * i / n) * w * s, y, math.sin(turn + TAU * i / n) * w * s)) for i in range(n)] for y, s in rows]
    for j in range(len(rows) - 1):
        for i in range(n):
            k = (i + 1) % n
            p.quad(rings[j][i], rings[j][k], rings[j + 1][k], rings[j + 1][i], "seed", at)
    p.fan(rings[-1], add(at, (0.0, 0.045, 0.0)), "seed", at)
    p.fan(rings[0], add(at, (0.0, -0.035, 0.0)), "seed", at)
    for row_y, shift in ((-0.015, 0.0), (0.0, 0.5), (0.015, 0.0)):
        for i in range(8):
            a = turn + TAU * (i + shift) / 8
            base = add(at, (math.cos(a) * w * 0.95, row_y, math.sin(a) * w * 0.95))
            tip = add(at, (math.cos(a) * w * 1.25, row_y + 0.012, math.sin(a) * w * 1.25))
            side = (-math.sin(a) * 0.004, 0.0, math.cos(a) * 0.004)
            p.tri(add(base, side), sub(base, side), tip, "leaf_low", at)


def foliage(p, rng, form, tall, lf, mode):
    """Three tiers of leaves: 8 at the foot, rising 35 to 60 degrees and curving over; 8 standing nearly upright between
    the stalks, to lf of the height; and (in clasp()) 2 or 3 on each stalk."""
    for k in range(8):
        a = form * 0.7 + k * TAU / 8 + 0.3 * frac(k * 0.4)
        rise = math.radians(35 + 25 * frac(k * 0.37))
        foot = (math.cos(a) * 0.02, 0.0, math.sin(a) * 0.02)
        far = 0.20 + 0.08 * frac(k * 0.6)
        slot = "leaf~%d" % tone(k)
        d = way(a, rise)
        if mode == "fern":
            fern(p, foot, d, far, 0.06, slot, "leaf_high", rng, droop=0.9, nodes=4)
        elif mode == "spiny":
            spiny(p, foot, d, far, 0.07, 0.012, rng, slot=slot, n=6, droop=0.9)
        elif mode == "fingers":
            fingers(p, foot, a, far * 0.9, 0.024, rng, slot, "leaf_high")
        else:
            leaf(p, foot, d, far, 0.09 if mode == "spoon" else 0.05, slot, droop=0.9, fold=0.2,
                 widest=0.8 if mode == "spoon" else 0.4, steps=2)
    for k in range(8):
        a = form * 0.7 + (k + 0.5) * TAU / 8
        foot = (math.cos(a) * 0.09, 0.0, math.sin(a) * 0.09)
        far = lf * tall * (0.85 + 0.3 * frac(k * 0.5))
        slot = "leaf~%d" % tone(k + 1)
        d = way(a, 1.45)
        if mode == "fern":
            fern(p, foot, d, far, 0.05, slot, "leaf_high", rng, droop=0.4, nodes=4)
        elif mode == "spiny":
            spiny(p, foot, d, far, 0.06, 0.01, rng, slot=slot, n=6, droop=0.4)
        else:
            leaf(p, foot, d, far, 0.045, slot, droop=0.4, fold=0.2, widest=0.3, steps=2)


def clasp(p, pts, k, mode, rng):
    """2 or 3 small leaves on one stalk, at 0.25, 0.45 and 0.65 of its height, clasping it."""
    for j, f in enumerate((0.25, 0.45, 0.65)[:(3 if k % 2 == 0 else 2)]):
        last = len(pts) - 1
        i = min(int(f * last + 0.5), last)
        q = pts[i]
        t = norm(sub(pts[min(i + 1, last)], pts[max(i - 1, 0)]))
        outw = norm((q[0], 0.0, q[2])) if length((q[0], 0.0, q[2])) > 1e-6 else (1.0, 0.0, 0.0)
        d = norm(add(t, mul(outw, 0.6)))
        slot = "leaf~%d" % tone(k + j + 2)
        if mode == "spiny":
            spiny(p, q, d, 0.10, 0.03, 0.006, rng, slot=slot, n=3, droop=0.3)
        else:
            leaf(p, q, d, 0.09 + 0.02 * j, 0.04, slot, droop=0.5, fold=0.2, widest=0.4, steps=2)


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


def poppy(name, seed, form):
    rng = random.Random(seed)
    p = Part(name, seed)
    tall = 0.5
    foliage(p, rng, form, tall, 0.4, "fern")
    for k, (a, rr, h, rise) in enumerate(stalks(form, 8, tall)):
        kind = "bud" if k == 5 else "pod" if k == 7 else "flower"
        pts = bend(foot_xz(a, rr), way(a, rise), h, 1.6 if kind == "bud" else 0.3, 4)
        stem(p, pts, 0.0045, 0.0028, "stem", sides=3)
        clasp(p, pts, k, "fern", rng)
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
    tall = 0.6
    foliage(p, rng, form, tall, 0.4, "spoon")
    for k, (a, rr, h, rise) in enumerate(stalks(form, 8, tall)):
        pts = bend(foot_xz(a, rr), way(a, rise), h, 0.3, 3)
        stem(p, pts, 0.0035, 0.0024, "stem", sides=3)
        clasp(p, pts, k, "spoon", rng)
        daisy_head(p, pts[-1], add(UP, mul(way(a, 0.0), 0.8)), 0.045, rng)
    return p


def cornflower(name, seed):
    rng = random.Random(seed)
    p = Part(name, seed)
    tall = 0.62
    foliage(p, rng, 0, tall, 0.4, "blade")
    for k, (a, rr, h, rise) in enumerate(stalks(0, 9, tall)):
        pts = bend(foot_xz(a, rr), way(a, rise), h, 0.3, 3)
        stem(p, pts, 0.0035, 0.0025, "stem", sides=3)
        clasp(p, pts, k, "blade", rng)
        cornhead(p, pts[-1], add(UP, mul(way(a, 0.0), 0.4)), rng)
    return p


def buttercup(name, seed):
    rng = random.Random(seed)
    p = Part(name, seed)
    tall = 0.42
    foliage(p, rng, seed % 2, tall, 0.4, "fingers")
    for k, (a, rr, h, rise) in enumerate(stalks(0, 10, tall)):
        pts = bend(foot_xz(a, rr), way(a, rise), h, 0.3, 2)
        stem(p, pts, 0.0028, 0.0018, "stem", sides=3)
        clasp(p, pts, k, "blade", rng)
        cup_head(p, pts[-1], add(UP, mul(way(a, 0.0), 0.5)), 0.029, rng)
    return p


def parsley(name, seed, form):
    rng = random.Random(seed)
    p = Part(name, seed)
    tall = 0.9
    foliage(p, rng, form, tall, 0.45, "fern")
    for k, (a, rr, h, rise) in enumerate(stalks(form, 9, tall)):
        pts = bend(foot_xz(a, rr), way(a, rise), h, 0.2, 4)
        stem(p, pts, 0.0050, 0.0035, "stem", sides=4)
        clasp(p, pts, k, "fern", rng)
        tilt = 0.2 + 0.16 * frac(k * 0.3)  # up to 20 degrees off level
        parsley_head(p, pts[-1], add(UP, mul(way(a, 0.0), tilt)), rng)
    return p


def thistle(name, seed):
    rng = random.Random(seed)
    p = Part(name, seed)
    tall = 0.62
    foliage(p, rng, 0, tall, 0.4, "spiny")
    for k, (a, rr, h, rise) in enumerate(stalks(0, 5, tall)):
        pts = bend(foot_xz(a, rr), way(a, rise), h, 0.2, 3)
        stem(p, pts, 0.0090, 0.0050, "stem", sides=4)
        clasp(p, pts, k, "spiny", rng)
        top = add(pts[-1], (0.0, 0.0, 0.0))
        knob_egg(p, top, rng)
        for i in range(14):  # the brush: fourteen blades from the top, spreading like a shaving brush
            blade(p, add(top, (0.0, 0.03, 0.0)), way(i * GOLDEN + k, 0.9), 0.07, 0.014, "petal", droop=0.3, steps=2, tip="petal_low")
    return p


def pieces():
    return [poppy("poppy0", 11, 0), poppy("poppy1", 12, 1), oxeye("oxeye0", 21, 0), oxeye("oxeye1", 22, 1),
            cornflower("cornflower0", 31), buttercup("buttercup0", 41), parsley("parsley0", 51, 0), parsley("parsley1", 52, 1),
            thistle("thistle0", 61)]
