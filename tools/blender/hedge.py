"""The hedge and the heath: hawthorn, rowan, gorse, broom and juniper, the small trees and shrubs of hedges and heaths. Into
assets/parts/fine/hedge.glb. See README.md, "Plants". The plain drawings are in src/gfx/plants/hedge.gd (gorse: flora.gd)."""
import math
import random

from kit import Part, add, sub, mul, cross, norm, lerp
from green import TAU, GOLDEN, UP, way, bend, bud, bush, leaf, stem
from leafy import tube, twig


def pea(p, at, d, s, slot):
    """A pea flower s long, along d: a banner standing up, two wings and a keel under it. 5 triangles."""
    d = norm(d)
    u = norm(cross(d, UP if abs(d[1]) < 0.9 else (1.0, 0.0, 0.0)))
    v = norm(cross(u, d))
    if v[1] < 0.0:
        v = mul(v, -1.0)
    inside = sub(at, mul(v, s * 0.3))
    top = add(at, add(mul(d, s), mul(v, s * 0.6)))
    left = add(at, add(mul(d, s * 0.5), mul(u, s * 0.45)))
    right = add(at, add(mul(d, s * 0.5), mul(u, -s * 0.45)))
    p.tri(at, left, top, slot, inside)
    p.tri(at, top, right, slot, inside)
    p.tri(at, add(at, add(mul(d, s * 0.25), mul(u, s * 0.8))), left, slot, at)
    p.tri(at, right, add(at, add(mul(d, s * 0.25), mul(u, -s * 0.8))), slot, at)
    k = add(at, add(mul(d, s * 0.9), mul(v, -s * 0.4)))
    p.tri(at, add(k, mul(u, s * 0.25)), add(k, mul(u, -s * 0.25)), slot, add(at, mul(v, s * 0.5)))


def on_shell(rng, c, h, low=0.85):
    """A point on an ellipsoid (centre c, half-widths h) and the way out from it."""
    while True:
        u = (rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 1))
        n = math.sqrt(sum(x * x for x in u))
        if n > 1e-3:
            u = mul(u, 1.0 / n)
            break
    k = rng.uniform(low, 1.0)
    q = (c[0] + u[0] * h[0] * k, c[1] + u[1] * h[1] * k, c[2] + u[2] * h[2] * k)
    return q, norm((u[0] / h[0], u[1] / h[1], u[2] / h[2]))


def feather(p, root, d, far, rng, slot, pairs=6):
    """A feathery leaf: a midrib far long with `pairs` pairs of leaflets and one at the end. 3 + 2 * pairs + 1 triangles."""
    d = norm(d)
    tip = add(root, mul(d, far))
    twig(p, root, tip, 0.0045, 0.0, slot, rng)
    side = norm(cross(d, UP if abs(d[1]) < 0.9 else (1.0, 0.0, 0.0)))
    up = norm(cross(side, d))
    for k in range(pairs):
        t = 0.18 + k * (0.62 / max(pairs - 1, 1))
        at = lerp(root, tip, t)
        size = far * 0.36 * (1.0 - 0.4 * t)
        for sgn in (1.0, -1.0):
            ld = norm(add(mul(side, sgn), add(mul(d, 0.6), mul(up, 0.2))))
            nrm = norm(cross(d, ld))
            p.tri(sub(at, mul(d, 0.012)), add(at, mul(d, 0.012)), add(at, mul(ld, size)), slot, sub(at, mul(nrm, 0.02)))
    last = norm(add(d, mul(up, 0.25)))
    p.tri(sub(tip, mul(d, 0.012)), add(tip, mul(d, 0.012)), add(tip, mul(last, far * 0.3)), slot, sub(tip, mul(up, 0.02)))


def raft(p, q, out, r, slot, rng):
    """A flat little head of blossom, five petals' worth, lying on the outside of a leaf mass at q."""
    u = norm(cross(out, UP if abs(out[1]) < 0.95 else (1.0, 0.0, 0.0)))
    v = cross(out, u)
    m = add(q, mul(out, 0.03))
    a0 = rng.uniform(0, TAU)
    ring = [add(m, add(mul(u, math.cos(a0 + TAU * i / 5) * r), mul(v, math.sin(a0 + TAU * i / 5) * r))) for i in range(5)]
    p.fan(ring, add(m, mul(out, 0.02)), slot, q)


def bunch(p, q, out, rng, slot, n, r, span, drop):
    """Haws or berries hanging in a small bunch from q on a short stalk: n balls of radius r, round the end of it."""
    dd = norm(add(mul(out, 0.3), (0.0, -1.0, 0.0)))
    end = add(q, mul(dd, 0.06))
    twig(p, q, end, 0.004, 0.0, "seed", rng)
    for j in range(n):
        a = TAU * j / n + rng.uniform(-0.3, 0.3)
        at = add(end, (math.cos(a) * span, -drop * rng.uniform(0.0, 1.0), math.sin(a) * span))
        bud(p, at, (0.0, -1.0, 0.0), 2 * r, r, slot, sides=4)


def cluster(p, q, out, rng):
    """A flat-topped cluster of nine low-sided orange balls, 0.2 across, lying on the outside of a clump at q."""
    c = add(q, mul(out, 0.035))
    for j in range(9):
        if j == 0:
            at = c
        else:
            a = TAU * (j - 1) / 8 + rng.uniform(-0.2, 0.2)
            u = norm(cross(out, UP if abs(out[1]) < 0.95 else (1.0, 0.0, 0.0)))
            v = cross(out, u)
            at = add(c, add(mul(u, math.cos(a) * 0.07), mul(v, math.sin(a) * 0.07)))
        bud(p, sub(at, mul(out, 0.035)), out, 0.07, 0.035, "fruit", sides=4, fat=0.5)


def hawthorn(name, seed, form):
    """A thorn tree, low and twisted: its trunk forks at once into boughs that hold up one rounded, slightly flat-topped crown
    of five masses of leaves, shaped by the wind. Form 0 is snowed on with May blossom over the top; form 1 has red haws in
    bunches of five, many of them."""
    rng = random.Random(seed)
    p = Part(name, seed)
    p.soft = {"bark"}
    fork = (-0.02, 0.95, 0.0)
    tube(p, [(0.0, 0.0, 0.0), (0.05, 0.40, -0.03), (-0.03, 0.70, 0.04), fork], [0.20, 0.17, 0.15, 0.12], "bark", 6, rng,
         sub_n=2, jitter=0.05, cap0=False, cap1=True)
    masses = [((0.10, 2.35, 0.00), (1.19, 0.60, 1.00)), ((0.85, 2.75, 0.28), (1.06, 0.62, 0.88)),
              ((-0.80, 2.85, -0.38), (0.94, 0.56, 0.81)), ((0.33, 3.30, -0.38), (0.94, 0.62, 0.75)),
              ((-0.22, 3.35, 0.50), (0.88, 0.56, 0.69))]
    for c, h in masses:  # boughs from the fork up into the bottom of each mass, with a little bow
        target = (c[0] + rng.uniform(-0.2, 0.2), c[1] - h[1] * 0.7, c[2] + rng.uniform(-0.2, 0.2))
        mid = add(lerp(fork, target, 0.5), (0.0, 0.08, 0.0))
        tube(p, [fork, mid, target], [0.09, 0.06, 0.03], "bark", 4, rng, sub_n=2, jitter=0.03, cap0=False, cap1=True)
    for k in range(6):  # six thorns, 15 cm at most, out of the crown
        c, h = masses[k % 5]
        a = (c[0] + rng.uniform(-0.3, 0.3) * h[0], c[1] + rng.uniform(-0.3, 0.1) * h[1], c[2] + rng.uniform(-0.3, 0.3) * h[2])
        b = add(a, norm((rng.uniform(-1, 1), rng.uniform(0.0, 0.5), rng.uniform(-1, 1))))
        twig(p, a, add(a, mul(norm(sub(b, a)), 0.15)), 0.010, 0.0, "bark", rng)
    spots = []
    for c, h in masses:
        spots += bush(p, c, h, 110, 0.11, 0.07, rng, lumps=3, slots=("leaf_low", "leaf", "leaf_high"), lift=0.4, core=0.6, hang=0.4)
    if form == 0:
        top = [s for s in spots if s[1][1] > 0.05]
        for q, out in rng.choices(top, k=450):
            raft(p, q, out, 0.10, "petal" if rng.random() < 0.6 else "petal_low", rng)
    else:
        low = [s for s in spots if s[1][1] < 0.3]
        for q, out in rng.sample(low, min(95, len(low))):
            bunch(p, q, out, rng, "fruit", 5, 0.04, 0.03, 0.03)
    return p


def rowan(name, seed):
    """A slim tree, straight up with a grey trunk, and a crown that is one upright oval of seven overlapping clumps, leaves
    drooping as feathers off their surface, and hanging on their lower outside flat bunches of orange-red berries."""
    rng = random.Random(seed)
    p = Part(name, seed)
    p.soft = {"bark"}
    tube(p, [(0.0, 0.0, 0.0), (0.02, 1.2, -0.02), (-0.01, 2.0, 0.01), (0.0, 2.6, 0.0)], [0.14, 0.12, 0.11, 0.10], "bark", 6, rng,
         sub_n=2, jitter=0.03, cap0=False, cap1=True)
    clumps = []
    for i in range(7):
        t = i / 6.0
        c = (math.cos(i * GOLDEN) * 0.22, 3.0 + i * 0.26, math.sin(i * GOLDEN) * 0.22)
        hw = 0.9 - 0.15 * t
        h = (hw, rng.uniform(0.55, 0.70), hw)
        clumps.append((c, h))
        bush(p, c, h, 45, 0.10, 0.06, rng, lumps=2, core=0.6, hang=0.3)
    for c, h in clumps:
        for n in range(18):
            q, out = on_shell(rng, c, h, 0.9)
            d = add(mul(out, 0.5), (0.0, -0.9, 0.0))
            feather(p, sub(q, mul(out, 0.01)), d, rng.uniform(0.32, 0.38), rng, "leaf", pairs=5)
    for n in range(12):  # the berries, on the lower outside of the clumps
        c, h = clumps[n % 7]
        for _ in range(60):
            q, out = on_shell(rng, c, h, 0.95)
            if out[1] < -0.1:
                break
        cluster(p, q, out, rng)
    return p


def gorse(name, seed, form):
    """Four round cushions of spiny, dark evergreen, close covered in short shoots from their surface: the upper part of each
    shoot is a spike of pea flowers, the lower part leaves. Form 0 is yellow; form 1 is the heath's purple."""
    rng = random.Random(seed)
    p = Part(name, seed)
    base = "petal" if form == 0 else "petal_low"
    for k in range(4):
        a = k * TAU / 4 + rng.uniform(-0.3, 0.3)
        r = rng.uniform(0.26, 0.34)
        hy = rng.uniform(0.62, 0.70)
        hx = rng.uniform(0.68, 0.74)
        c = (math.cos(a) * r, hy - 0.05, math.sin(a) * r)  # sunk 5 cm into the ground
        h = (hx, hy, hx)
        bush(p, c, h, 0, 0.0, 0.0, rng, lumps=1, core=0.6, hang=0.0)  # the dark core
        for i in range(46):  # the shoots in sunflower order over the whole mass
            y = 1.0 - 2.0 * (i + 0.5) / 46.0
            th = i * GOLDEN + k
            rr = math.sqrt(max(0.0, 1.0 - y * y))
            d = (math.cos(th) * rr, y, math.sin(th) * rr)
            q = (c[0] + d[0] * hx, c[1] + d[1] * hy, c[2] + d[2] * hx)
            out = norm((d[0] / hx, d[1] / hy, d[2] / hx))
            foot = sub(q, mul(out, 0.03))
            dirn = norm(add(out, mul(UP, 0.4)))
            L = rng.uniform(0.18, 0.25)
            upper = (q[1] - (c[1] - hy)) / (2.0 * hy) > 0.33
            if upper:  # the shoot is itself the flower spike: three fat lumps up its length, touching
                for j in range(3):
                    slot = base if j < 2 else base + "~2"
                    bud(p, add(foot, mul(dirn, L * (0.25 + 0.25 * j))), dirn, 0.07, 0.035, slot, sides=3, fat=0.5)
            else:
                twig(p, foot, add(foot, mul(dirn, L)), 0.025, 0.0, "leaf_low" if rng.random() < 0.5 else "leaf", rng)
    return p


def broom(name, seed):
    """A fountain of many thin green whips from one foot, arching out at their ends, a third of them short, with tiny leaves and
    pea flowers strung along the upper two thirds of each, more towards the tips."""
    rng = random.Random(seed)
    p = Part(name, seed)
    for i in range(24):
        a = rng.uniform(0, TAU)
        r0 = rng.uniform(0.0, 0.04)
        foot = (math.cos(a) * r0, 0.0, math.sin(a) * r0)
        far = rng.uniform(0.5, 0.7) if i % 3 == 0 else rng.uniform(1.0, 1.3)
        lean = way(a + rng.uniform(-0.25, 0.25), rng.uniform(1.30, 1.45))
        pts = bend(foot, lean, far, rng.uniform(0.5, 0.9), 3)
        stem(p, pts, 0.009, 0.004, "stem", sides=3)
        for t in (0.15, 0.3):
            f = t * 3
            j = min(int(f), 2)
            if rng.random() < 0.6:
                leaf(p, lerp(pts[j], pts[j + 1], f - j), way(a + 1.2, 0.3), 0.022, 0.010, "leaf", droop=0.6, steps=1)
        out = (math.cos(a), 0.0, math.sin(a))
        for jj in range(10):
            if rng.random() < 0.1:
                continue
            t = 0.4 + 0.55 * (jj / 9.0) ** 0.6
            f = t * 3
            j = min(int(f), 2)
            q = lerp(pts[j], pts[j + 1], f - j)
            tangent = norm(sub(pts[j + 1], pts[j]))
            pea(p, q, add(tangent, mul(out, 0.5)), 0.05, "petal" if rng.random() < 0.7 else "petal_low")
    return p


def juniper(name, seed):
    """A dark blue-green column, ragged and pointed, of upright shoots in several flames that stand together, down to the ground,
    with a skirt of low shoots among them and small blue-black berries."""
    rng = random.Random(seed)
    p = Part(name, seed)
    flames = [((0.0, 0.98, 0.0), (0.24, 0.98, 0.24)), ((0.22, 0.68, 0.08), (0.16, 0.68, 0.16)),
              ((-0.18, 0.78, -0.12), (0.17, 0.78, 0.17)), ((0.05, 0.62, -0.22), (0.14, 0.62, 0.14)),
              ((-0.08, 0.90, 0.14), (0.16, 0.90, 0.15))]
    slots = ("leaf_low", "leaf", "leaf_high")
    for c, h in flames:
        bush(p, c, h, 0, 0.0, 0.0, rng, lumps=2, core=0.6, hang=0.0)
        for i in range(100):  # needle tufts, pointing up and out at 60 to 75 degrees, in three tones
            q, out = on_shell(rng, c, h, 0.9)
            e = math.radians(rng.uniform(60.0, 75.0))
            d = add(mul(out, math.cos(e)), mul(UP, math.sin(e)))
            leaf(p, sub(q, mul(out, 0.01)), d, 0.12, 0.035, rng.choice(slots), droop=0.15, fold=0.3, steps=1)
        for q, out in rng.sample([on_shell(rng, c, h, 0.95) for _ in range(30)], 6):
            bud(p, q, out, 0.014, 0.007, "seed", sides=4)
    for k in range(6):  # the skirt: low shoots leaning out from among the columns, near the ground
        a = k * TAU / 6 + 0.3
        foot = (math.cos(a) * 0.18, 0.02, math.sin(a) * 0.18)
        d = norm((math.cos(a) * 0.9, 0.45, math.sin(a) * 0.9))
        for j in range(3):
            at = add(foot, mul(d, 0.10 * j))
            leaf(p, at, d, 0.14, 0.04, slots[j % 3], droop=0.25, fold=0.3, steps=1)
    return p


def pieces():
    return [hawthorn("hawthorn0", 21, 0), hawthorn("hawthorn1", 22, 1), rowan("rowan0", 31),
            gorse("gorse0", 41, 0), gorse("gorse1", 42, 1), broom("broom0", 51), juniper("juniper0", 61)]
