"""What grows on moors, mountains and the shore: heather, bilberry, thrift, marram, sea holly and the cushions of the high
ground. Into assets/parts/fine/heath.glb. See README.md, "Plants"."""
import math
import random

from kit import Part, add, sub, mul, norm, cross, lerp
from green import TAU, GOLDEN, UP, way, across, bend, blade, stem, bud, blossom, bush, leaf


def dome(p, cx, cz, rx, h, slot, rng, sides=7):
    """A low mound of a cushion, rounded from its rim to its top. Its underside is never seen."""
    inner = (cx, h * 0.3, cz)
    rings = []
    for f, y in ((1.0, 0.02), (0.86, h * 0.5), (0.5, h * 0.85)):
        ring = []
        for i in range(sides):
            a = TAU * i / sides
            k = (1.0 + rng.uniform(-0.08, 0.08)) * f
            ring.append((cx + math.cos(a) * rx * k, y, cz + math.sin(a) * rx * k))
        rings.append(ring)
    top = (cx, h, cz)
    for lvl in range(2):
        A, B = rings[lvl], rings[lvl + 1]
        for i in range(sides):
            j = (i + 1) % sides
            p.quad(A[i], A[j], B[j], B[i], slot, inner)
    for i in range(sides):
        j = (i + 1) % sides
        p.tri(rings[2][i], rings[2][j], top, slot, inner)


def spike(p, foot, d, far, wide, slots, rng, needles=1):
    """One shoot of heather: three pieces, each in its own slot, narrowing to a tip; tiny needles stand out from its upper part."""
    pts = bend(foot, d, far, 0.25, 3)
    side = across(d)
    for k in range(3):
        a, b = pts[k], pts[k + 1]
        w0 = wide * 0.5 * (1.0 - k / 3.0)
        w1 = wide * 0.5 * (1.0 - (k + 1) / 3.0)
        under = add(lerp(a, b, 0.5), mul(norm(cross(side, sub(b, a))), -0.5))
        if k < 2:
            p.quad(add(a, mul(side, w0)), add(a, mul(side, -w0)), add(b, mul(side, -w1)), add(b, mul(side, w1)), slots[k], under)
        else:
            p.tri(add(a, mul(side, w0)), add(a, mul(side, -w0)), b, slots[k], under)
    for j in range(needles):
        at = pts[1 + j]
        s = 1.0 if j % 2 == 0 else -1.0
        spray = norm(add(mul(side, s), mul(d, 0.5)))
        n = norm(cross(side, spray))
        tip = add(at, mul(spray, 0.018 + 0.010 * rng.random()))
        p.tri(add(at, mul(side, 0.002)), sub(at, mul(side, 0.002)), tip, slots[1 + j], sub(at, mul(n, 0.01)))


def heather(name, seed, brown):
    """Heather: a low cushion of many thin upright shoots, the outer ones leaning out, with a dark mass under them."""
    rng = random.Random(seed)
    p = Part(name, seed)
    # the cushion, and one low tuft out towards +z where the plain drawing has its far clump, so the two take the same room
    for cx, cz, rx, h, n, spread in ((0.0, 0.0, 0.40, 0.16, 110, 0.40), (-0.30, 0.80, 0.20, 0.10, 10, 0.20)):
        dome(p, cx, cz, rx, h, "leaf_low", rng)
        for k in range(n):
            r = spread * math.sqrt(rng.random())
            ang = k * GOLDEN + rng.uniform(-0.3, 0.3)
            out = (math.cos(ang), 0.0, math.sin(ang))
            top_y = h * math.sqrt(max(0.0, 1.0 - (r / spread) ** 2))
            foot = (cx + out[0] * r, 0.03 + top_y * 0.7, cz + out[2] * r)
            lean = 0.05 + 0.75 * (r / spread)
            d = norm(add(mul(out, lean), (0.0, 1.0, 0.0)))
            far = 0.22 + 0.12 * rng.random() + (0.04 if r < 0.15 * spread / 0.40 else 0.0)
            if not brown:
                slots = ("leaf_low", "petal", "petal_low")
            elif rng.random() < 0.15:
                slots = ("leaf_low", "leaf", "leaf_high")
            else:
                slots = ("leaf_low", "seed", "seed~-2")
            spike(p, foot, d, far, 0.036, slots, rng)
    return p


def bilberry(name, seed):
    """A low round shrub of thin green angled twigs, small light leaves, some of them red, and a few blue-black berries."""
    rng = random.Random(seed)
    p = Part(name, seed)
    for k in range(8):
        a = k * GOLDEN
        c, s = math.cos(a), math.sin(a)
        pts = [(c * 0.06, 0.0, s * 0.06), (c * 0.20, 0.10, s * 0.20), (c * 0.30, 0.20 + rng.uniform(-0.03, 0.04), s * 0.30)]
        stem(p, pts, 0.008, 0.004, "stem", sides=3)
    spots = bush(p, (0.0, 0.20, 0.0), (0.36, 0.20, 0.36), 170, 0.036, 0.024, rng, lumps=2, lift=0.4, hang=0.3)
    for q, out in rng.sample(spots, 6):
        leaf(p, add(q, mul(out, 0.01)), out, 0.03, 0.02, "petal", droop=0.3, steps=1)
    for q, out in rng.sample([s for s in spots if s[1][1] > -0.2], 12):
        bud(p, add(q, mul(out, 0.006)), out, 0.026, 0.014, "fruit", sides=4, fat=0.5)
    return p


def thrift(name, seed):
    """Sea pink: a tight round cushion of narrow leaves, and bare stalks with round heads, each a ball of small florets."""
    rng = random.Random(seed)
    p = Part(name, seed)
    for k in range(50):
        t = math.sqrt((k + 0.5) / 50)
        a = k * GOLDEN + rng.uniform(-0.2, 0.2)
        foot = (math.cos(a) * 0.04 * t, 0.0, math.sin(a) * 0.04 * t)
        d = way(a, 0.55 - 0.3 * t + rng.uniform(-0.05, 0.05))
        blade(p, foot, d, 0.11 + 0.02 * rng.random(), 0.008, "leaf", droop=0.7, steps=2)
    for k in range(11):
        a = k * TAU / 11 + rng.uniform(-0.3, 0.3)
        foot = (math.cos(a) * 0.08, 0.0, math.sin(a) * 0.08)
        d = (math.cos(a) * 0.25, 1.0, math.sin(a) * 0.25)
        pts = bend(foot, d, 0.20 + 0.05 * rng.random(), 0.2, 2)
        stem(p, pts, 0.0035, 0.0025, "stem", sides=3)
        top = pts[-1]
        bud(p, top, UP, 0.012, 0.010, "petal_low", sides=6, fat=0.5)
        for j in range(7):
            o = way(j * TAU / 7 + rng.random() * 0.5, 0.35 + 0.3 * rng.random())
            side = across(o)
            c = add(top, mul(UP, 0.006))
            tip = add(c, mul(o, 0.014))
            n = norm(cross(side, o))
            p.tri(add(c, mul(side, 0.005)), sub(c, mul(side, 0.005)), tip, "petal", sub(c, mul(n, 0.01)))
    return p


def dune(name, seed):
    """Marram grass: a dense tussock of stiff rolled blades that stand up and arch over, and pale seed spikes above."""
    rng = random.Random(seed)
    p = Part(name, seed)
    for k in range(80):
        t = math.sqrt((k + 0.5) / 80)
        a = k * GOLDEN + rng.uniform(-0.2, 0.2)
        foot = (math.cos(a) * 0.30 * t, 0.0, math.sin(a) * 0.30 * t)
        lean = 0.30 + 0.80 * t
        d = (math.cos(a) * lean, 1.0, math.sin(a) * lean)
        blade(p, foot, d, 0.70 + 0.35 * rng.random(), 0.030, "leaf", droop=0.9, steps=4, tip="leaf_high")
    for k in range(6):
        a = k * 2.0 + 0.7
        foot = (math.cos(a) * 0.12, 0.0, math.sin(a) * 0.12)
        d = norm((math.cos(a) * 0.3, 1.0, math.sin(a) * 0.3))
        pts = bend(foot, d, 0.75 + 0.15 * k / 5, 0.2, 2)
        stem(p, pts, 0.006, 0.005, "stem", sides=3)
        bud(p, pts[-1], d, 0.13, 0.016, "seed", sides=4, fat=0.45)
    return p


def seaholly(name, seed):
    """Sea holly: stiff branching stems, broad spiny leaves with pale veins, and blue cones on stars of spiny bracts."""
    rng = random.Random(seed)
    p = Part(name, seed)

    def head(top, d):
        bud(p, top, d, 0.035, 0.014, "petal", sides=5, fat=0.3)
        root = sub(top, mul(d, 0.008))
        for j in range(7):
            o = way(j * TAU / 7 + rng.uniform(-0.2, 0.2), 0.05 - 0.25 * rng.random())
            side = across(o)
            tip = add(root, mul(o, 0.030 + 0.006 * rng.random()))
            p.tri(add(root, mul(side, 0.004)), sub(root, mul(side, 0.004)), tip, "seed", sub(root, mul(d, 0.02)))

    def spiny(foot, d, far, wide):
        pts = bend(foot, d, far, 0.5, 3)
        n = len(pts) - 1
        side0 = across(d)
        rows = []
        for k, at in enumerate(pts):
            t = k / n
            w = wide * 0.5 * math.sin(math.pi * t ** 0.7)
            s = across(norm(sub(pts[min(k + 1, n)], pts[max(k - 1, 0)])))
            spine = 0.006 if (0 < k < n and k % 2 == 1) else 0.0
            rows.append((at, add(at, mul(s, w + spine)), add(at, mul(s, w * 0.5)), sub(at, mul(s, w * 0.5)), sub(at, mul(s, w + spine))))
        for k in range(n):
            A, B = rows[k], rows[k + 1]
            under = add(lerp(A[0], B[0], 0.5), mul(norm(cross(side0, sub(B[0], A[0]))), -0.5))
            p.quad(A[1], A[2], B[2], B[1], "leaf", under)
            p.quad(A[2], A[0], B[0], B[2], "seed", under)
            p.quad(A[0], A[3], B[3], B[0], "seed", under)
            p.quad(A[3], A[4], B[4], B[3], "leaf", under)

    for k in range(5):
        a = k * GOLDEN
        d = (math.cos(a) * 0.35, 1.0, math.sin(a) * 0.35)
        foot = (math.cos(a) * 0.03, 0.0, math.sin(a) * 0.03)
        pts = bend(foot, d, 0.30 + 0.08 * rng.random(), 0.35, 3)
        stem(p, pts, 0.010, 0.006, "stem", sides=3)
        for j in (-1.0, 1.0):
            b = a + j * 0.9
            dd = (math.cos(b) * 0.6, 0.7, math.sin(b) * 0.6)
            branch = bend(pts[2], dd, 0.14, 0.3, 2)
            stem(p, branch, 0.006, 0.004, "stem", sides=3)
            head(branch[-1], norm(dd))
        head(pts[-1], norm(sub(pts[-1], pts[-2])))
    for k in range(10):
        a = k * 2.4 + 0.3
        foot = (math.cos(a) * 0.05, 0.0, math.sin(a) * 0.05)
        spiny(foot, way(a, 0.35), 0.16 + 0.03 * rng.random(), 0.10)
    return p


def cushion(name, seed, form):
    """The high ground's cushions: 0 moss campion, a tight dome of green with pink flowers; 1 edelweiss, grey leaves and
    woolly white stars round yellow buttons on stalks."""
    rng = random.Random(seed)
    p = Part(name, seed)
    if form == 0:
        dome(p, 0.0, 0.0, 0.17, 0.07, "leaf", rng)
        for k in range(64):
            t = math.sqrt((k + 0.5) / 64)
            a = k * GOLDEN
            foot = (math.cos(a) * 0.15 * t, 0.04 * math.sqrt(1.0 - t * t), math.sin(a) * 0.15 * t)
            blade(p, foot, way(a, 1.25 * (1.0 - t) ** 0.7 + 0.35), 0.05 + 0.01 * rng.random(), 0.012, "leaf", droop=0.3, steps=2, tip="leaf_high")
        for k in range(16):
            t = math.sqrt((k + 0.7) / 16) * 0.85
            a = k * GOLDEN * 1.3
            at = (math.cos(a) * 0.15 * t, 0.07 * math.sqrt(1.0 - t * t) + 0.05, math.sin(a) * 0.15 * t)
            blossom(p, at, way(a, 0.9), 5, 0.012, 0.012, "petal", cup=0.3, turn=rng.uniform(0, 1))
    else:
        for k in range(30):
            t = math.sqrt((k + 0.5) / 30)
            a = k * GOLDEN + rng.uniform(-0.2, 0.2)
            foot = (math.cos(a) * 0.05 * t, 0.0, math.sin(a) * 0.05 * t)
            blade(p, foot, way(a, 0.6 + 0.4 * rng.random()), 0.05 + 0.02 * rng.random(), 0.006, "seed", droop=0.5, steps=2)
        for k in range(8):
            a = k * TAU / 8 + rng.uniform(-0.3, 0.3)
            foot = (math.cos(a) * 0.03, 0.0, math.sin(a) * 0.03)
            d = (math.cos(a) * 0.2, 1.0, math.sin(a) * 0.2)
            pts = bend(foot, d, 0.10 + 0.05 * rng.random(), 0.2, 2)
            stem(p, pts, 0.0035, 0.0025, "stem", sides=3)
            top = pts[-1]
            o_up = norm(d)
            for j in range(6):
                o = way(j * TAU / 6 + rng.uniform(-0.2, 0.2), 0.3)
                side = across(o)
                L = 0.016 + 0.010 * rng.random()
                tip = add(top, mul(o, L))
                n = norm(cross(side, o))
                p.tri(add(top, mul(side, 0.004)), sub(top, mul(side, 0.004)), tip, "petal_low", sub(top, mul(n, 0.01)))
            bud(p, top, o_up, 0.008, 0.006, "heart", sides=4, fat=0.5)
    return p


def pieces():
    return [heather("heather0", 11, False), heather("heather1", 12, True), bilberry("bilberry0", 13), thrift("thrift0", 14),
            dune("dune0", 15), seaholly("seaholly0", 16), cushion("cushion0", 17, 0), cushion("cushion1", 18, 1)]
