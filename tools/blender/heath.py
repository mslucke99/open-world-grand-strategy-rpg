"""What grows on moors, mountains and the shore: heather, bilberry, thrift, marram, sea holly and the cushions of the high
ground. Into assets/parts/fine/heath.glb. See README.md, "Plants"."""
import math
import random

from kit import Part, add, sub, mul, norm, cross, lerp
from green import TAU, GOLDEN, UP, way, across, bend, blade, stem, bud, blossom, bush, leaf


def tone(name, n):
    return name if n == 0 else "%s~%d" % (name, n)


def dome(p, cx, cz, rx, h, slot, rng, sides=7, base=0.02):
    """A low mound, rounded from its rim at height base to its top at base + h. Its underside is never seen."""
    inner = (cx, base + h * 0.3, cz)
    rings = []
    for f, y in ((1.0, base), (0.86, base + h * 0.5), (0.5, base + h * 0.85)):
        ring = []
        for i in range(sides):
            a = TAU * i / sides
            k = (1.0 + rng.uniform(-0.08, 0.08)) * f
            ring.append((cx + math.cos(a) * rx * k, y, cz + math.sin(a) * rx * k))
        rings.append(ring)
    top = (cx, base + h, cz)
    for lvl in range(2):
        A, B = rings[lvl], rings[lvl + 1]
        for i in range(sides):
            j = (i + 1) % sides
            p.quad(A[i], A[j], B[j], B[i], slot, inner)
    for i in range(sides):
        j = (i + 1) % sides
        p.tri(rings[2][i], rings[2][j], top, slot, inner)


def mound_normal(t, h, rx, a):
    """Outward normal of a dome at radial fraction t (0 to 0.99) in direction a."""
    s = math.sqrt(max(1.0 - t * t, 0.01))
    u = (math.cos(a), 0.0, math.sin(a))
    return norm(add(mul(u, h * t / (rx * s)), UP))


def heather(name, seed, brown, v):
    """Heather: five low mounds where the plain drawing has its clumps (v turns them as that drawing does), and on every mound
    shoots of green blade with a fat spindle of flower on top, the rim ones leaning out to hide the edge."""
    rng = random.Random(seed)
    p = Part(name, seed)
    base = -0.03
    centres = []
    for i in range(4):
        a = i * 2.4 + v
        centres.append((math.cos(a) * i * 0.30, math.sin(a) * i * 0.30))
    a = 6.0 + v
    centres.append((math.cos(a) * 0.75, math.sin(a) * 0.75))
    sizes = [(0.60, 0.18), (0.45, 0.12), (0.50, 0.14), (0.35, 0.10), (0.40, 0.11)]
    total = sum(rx * rx for rx, _ in sizes)
    counts = [round(250 * rx * rx / total) for rx, _ in sizes]
    k = 0
    for (cx, cz), (rx, h), n in zip(centres, sizes, counts):
        dome(p, cx, cz, rx * 0.9, h * 0.9, "seed~-3" if brown else "scar", rng, sides=8, base=base)
        for j in range(n):
            r = rx * math.sqrt((j + 0.5) / n)
            ang = j * GOLDEN + rng.uniform(-0.2, 0.2)
            out = (math.cos(ang), 0.0, math.sin(ang))
            edge = (r / rx) ** 2
            foot_y = base + 0.02 + h * 0.7 * math.sqrt(max(0.0, 1.0 - edge))
            foot = (cx + out[0] * r, foot_y, cz + out[2] * r)
            lean = math.radians(rng.uniform(0, 16) + 62 * edge)
            d = norm(add(mul(out, math.sin(lean)), mul(UP, math.cos(lean))))
            green = brown and rng.random() < 0.25
            top = add(foot, mul(d, 0.01))
            if j % 3 == 0:  # green shows between
                blade(p, foot, d, 0.20, 0.028, "leaf" if j % 2 else "leaf_low", droop=0.2, steps=1)
            L = 0.15 + 0.08 * rng.random()
            if green:
                slot = tone("leaf", rng.randint(-2, 2))
            elif brown:
                slot = tone("seed", rng.randint(-2, 2))
            elif k % 4 == 3:
                slot = "petal_low"
            else:
                slot = tone("petal", rng.randint(-2, 2))
            bud(p, top, norm(d), L, 0.030, slot, sides=3, fat=0.5)
            k += 1
    return p


def bilberry(name, seed):
    """A low round shrub of thin green angled twigs, small light leaves, one in eight red, and blue-black berries under them."""
    rng = random.Random(seed)
    p = Part(name, seed)
    for k in range(6):
        a = k * GOLDEN
        c, s = math.cos(a), math.sin(a)
        pts = [(c * 0.05, 0.0, s * 0.05), (c * 0.16, 0.08, s * 0.16), (c * 0.26, 0.14 + rng.uniform(-0.02, 0.02), s * 0.26)]
        stem(p, pts, 0.008, 0.004, "stem", sides=3)
    spots = bush(p, (0.0, 0.17, 0.0), (0.36, 0.19, 0.36), 230, 0.065, 0.042, rng, lumps=4, core=0.5, lift=0.4, hang=0.3)
    for q, out in spots[::8]:
        leaf(p, add(q, mul(out, 0.004)), out, 0.065, 0.042, "petal", droop=0.3, steps=1)
    under = [s for s in spots if s[1][1] < 0.1]
    for q, out in rng.sample(under, 14):
        bud(p, add(q, mul(out, 0.004)), out, 0.03, 0.016, "fruit", sides=3, fat=0.5)
    return p


def thrift(name, seed):
    """Sea pink: a round cushion of narrow leaves, out of which stand bare stalks with round heads, each a pompon of petals."""
    rng = random.Random(seed)
    p = Part(name, seed)
    dome(p, 0.0, 0.0, 0.12, 0.07, "leaf~-3", rng, sides=7, base=0.0)
    for k in range(90):
        t = math.sqrt((k + 0.5) / 90)
        a = k * GOLDEN
        foot = (math.cos(a) * 0.12 * t, 0.07 * math.sqrt(max(0.0, 1.0 - t * t)) * 0.6, math.sin(a) * 0.12 * t)
        d = way(a, 0.1 + 1.1 * rng.random())
        blade(p, foot, d, 0.05 + 0.03 * rng.random(), 0.008, "leaf", droop=0.5, steps=2)
    for k in range(11):
        a = rng.uniform(0, TAU)
        rr = 0.10 * math.sqrt(rng.random())
        foot = (math.cos(a) * rr, 0.02, math.sin(a) * rr)
        d = (math.cos(a) * 0.2, 1.0, math.sin(a) * 0.2)
        pts = bend(foot, d, 0.12 + 0.14 * rng.random(), 0.5, 2)
        stem(p, pts, 0.0035, 0.0025, "stem", sides=3)
        top = pts[-1]
        bud(p, top, UP, 0.03, 0.020, "petal_low", sides=5, fat=0.5)
        for j in range(14):
            o = way(j * GOLDEN, 0.2 + 0.9 * (j + 0.5) / 14)
            side = across(o)
            root = add(top, mul(o, 0.012))
            tip = add(root, mul(o, 0.022))
            p.tri(sub(root, mul(side, 0.007)), add(root, mul(side, 0.007)), tip, "petal", top)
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
        bud(p, pts[-1], d, 0.195, 0.032, "seed", sides=4, fat=0.45)
    return p


def seaholly(name, seed):
    """Sea holly: stiff branching stems, broad spiny leaves with pale veins, and blue cones on stars of spiny bracts."""
    rng = random.Random(seed)
    p = Part(name, seed)

    def head(top, d):
        bud(p, top, d, 0.05, 0.022, "petal", sides=5, fat=0.3)
        root = sub(top, mul(d, 0.008))
        for j in range(9):
            o = way(j * TAU / 9 + rng.uniform(-0.2, 0.2), 0.05 - 0.25 * rng.random())
            side = across(o)
            tip = add(root, mul(o, 0.055))
            p.tri(sub(root, mul(side, 0.004)), add(root, mul(side, 0.004)), tip, "seed", sub(root, mul(d, 0.02)))

    def spiny(foot, d, far, wide):
        pts = bend(foot, d, far, 0.5, 4)
        n = len(pts) - 1
        side0 = across(d)
        rows = []
        for k, at in enumerate(pts):
            t = k / n
            w = wide * 0.5 * math.sin(math.pi * (0.08 + 0.9 * t))
            s = across(norm(sub(pts[min(k + 1, n)], pts[max(k - 1, 0)])))
            rows.append((at, s, w))
        for k in range(n):
            (A, sa, wa), (B, sb, wb) = rows[k], rows[k + 1]
            under = add(lerp(A, B, 0.5), mul(norm(cross(side0, sub(B, A))), -0.5))
            eL_a, vL_a, vR_a, eR_a = add(A, mul(sa, wa)), add(A, mul(sa, wa * 0.12)), sub(A, mul(sa, wa * 0.12)), sub(A, mul(sa, wa))
            eL_b, vL_b, vR_b, eR_b = add(B, mul(sb, wb)), add(B, mul(sb, wb * 0.12)), sub(B, mul(sb, wb * 0.12)), sub(B, mul(sb, wb))
            p.quad(eL_a, vL_a, vL_b, eL_b, "leaf", under)
            p.quad(vL_a, A, B, vL_b, "seed", under)
            p.quad(A, vR_a, vR_b, B, "seed", under)
            p.quad(vR_a, eR_a, eR_b, vR_b, "leaf", under)
        for k in range(1, n + 1):
            at, s, w = rows[k]
            run = norm(sub(pts[min(k + 1, n)], pts[max(k - 1, 0)]))
            for sg in (1.0, -1.0):
                e = add(at, mul(s, sg * w))
                tip = add(e, mul(s, sg * 0.018))
                p.tri(sub(e, mul(run, 0.006)), add(e, mul(run, 0.006)), tip, "leaf", at)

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
    """The high ground's cushions: 0 moss campion, a tight dome of green with pink flowers set on it; 1 edelweiss, grey leaves
    and woolly white stars round yellow buttons on stalks of different heights."""
    rng = random.Random(seed)
    p = Part(name, seed)
    if form == 0:
        rx, h, base = 0.25, 0.12, -0.02
        dome(p, 0.0, 0.0, rx, h, "leaf", rng, sides=10, base=base)
        for k in range(90):
            t = math.sqrt((k + 0.5) / 90) * 0.9
            a = k * GOLDEN
            foot = (math.cos(a) * rx * t, base + h * math.sqrt(max(0.0, 1.0 - t * t)), math.sin(a) * rx * t)
            blade(p, foot, way(a, 0.8 + 0.4 * rng.random()), 0.02, 0.008, "leaf", droop=0.2, steps=2, tip="leaf_high")
        for k in range(26):
            t = 0.85 * rng.random() ** 1.4
            a = rng.uniform(0, TAU)
            y = base + h * math.sqrt(max(0.0, 1.0 - t * t))
            N = mound_normal(t, h, rx, a)
            at = add((math.cos(a) * rx * t, y, math.sin(a) * rx * t), mul(N, 0.006))
            blossom(p, at, N, 5, 0.022, 0.020, "petal", heart="heart", heart_r=0.005, cup=0.2, turn=rng.uniform(0, TAU), blunt=0.7)
    else:
        for k in range(60):
            t = math.sqrt((k + 0.5) / 60)
            a = k * GOLDEN + rng.uniform(-0.2, 0.2)
            foot = (math.cos(a) * 0.10 * t, 0.0, math.sin(a) * 0.10 * t)
            blade(p, foot, way(a, 0.5 + 0.4 * rng.random()), 0.10 + 0.02 * rng.random(), 0.014, "seed", droop=0.5, steps=2)
        for k in range(8):
            a = rng.uniform(0, TAU)
            rr = 0.08 * math.sqrt(rng.random())
            foot = (math.cos(a) * rr, 0.0, math.sin(a) * rr)
            d = (math.cos(a) * 0.15, 1.0, math.sin(a) * 0.15)
            pts = bend(foot, d, 0.12 + 0.08 * rng.random(), 0.2, 2)
            stem(p, pts, 0.0035, 0.0025, "stem", sides=3)
            top = pts[-1]
            for j in range(rng.randint(7, 9)):
                ang = j * TAU / 8.0 + rng.uniform(-0.3, 0.3)
                o = way(ang, 0.1 + 0.1 * rng.random())
                side = across(o)
                L = 0.030 + 0.015 * rng.random()
                mid = add(top, mul(o, L * 0.5))
                tip = add(top, mul(o, L))
                p.tri(top, add(mid, mul(side, 0.006)), tip, "petal_low", sub(top, mul(UP, 0.01)))
                p.tri(top, tip, sub(mid, mul(side, 0.006)), "petal_low", sub(top, mul(UP, 0.01)))
            for j in range(5):
                ang = j * TAU / 5
                at = add(top, mul(way(ang, 0.0), 0.006))
                bud(p, at, UP, 0.012, 0.004, "heart", sides=3, fat=0.5)
    return p


def pieces():
    return [heather("heather0", 11, False, 0), heather("heather1", 12, True, 1), bilberry("bilberry0", 13), thrift("thrift0", 14),
            dune("dune0", 15), seaholly("seaholly0", 16), cushion("cushion0", 17, 0), cushion("cushion1", 18, 1)]
