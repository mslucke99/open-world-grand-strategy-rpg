"""The hedge and the heath: hawthorn, rowan, gorse, broom and juniper, the small trees and shrubs of hedges and heaths. Into
assets/parts/fine/hedge.glb. See README.md, "Plants". The plain drawings are in src/gfx/plants/hedge.gd (gorse: flora.gd)."""
import math
import random

from kit import Part, add, sub, mul, cross, length, norm, lerp
from green import TAU, UP, way, bend, bud, bush, leaf, stem
from leafy import tube, twig


def pea(p, at, d, s, slot):
    """A pea flower s long, pointing along d: a banner standing up over a keel. 3 triangles."""
    d = norm(d)
    u = norm(cross(d, UP if abs(d[1]) < 0.9 else (1.0, 0.0, 0.0)))
    v = norm(cross(u, d))
    if v[1] < 0.0:
        v = mul(v, -1.0)
    top = add(at, add(mul(d, s * 1.1), mul(v, s * 0.5)))
    left = add(at, add(mul(d, s * 0.5), mul(u, s * 0.45)))
    right = add(at, add(mul(d, s * 0.5), mul(u, -s * 0.45)))
    p.tri(at, left, top, slot, sub(at, mul(v, s * 0.3)))
    p.tri(at, top, right, slot, sub(at, mul(v, s * 0.3)))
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


def feather(p, root, d, far, rng, slot):
    """A feathery leaf: a rib far long with six pairs of leaflets and one at the end. 16 triangles."""
    d = norm(d)
    tip = add(root, mul(d, far))
    twig(p, root, tip, 0.0045, 0.0, slot, rng)
    side = norm(cross(d, UP if abs(d[1]) < 0.9 else (1.0, 0.0, 0.0)))
    up = norm(cross(side, d))
    for k in range(6):
        t = 0.14 + k * 0.13
        at = lerp(root, tip, t)
        size = far * 0.36 * (1.0 - 0.4 * t)
        for sgn in (1.0, -1.0):
            ld = norm(add(mul(side, sgn), add(mul(d, 0.6), mul(up, 0.2))))
            nrm = norm(cross(d, ld))
            p.tri(sub(at, mul(d, 0.012)), add(at, mul(d, 0.012)), add(at, mul(ld, size)), slot, sub(at, mul(nrm, 0.02)))
    last = norm(add(d, mul(up, 0.25)))
    p.tri(sub(tip, mul(d, 0.012)), add(tip, mul(d, 0.012)), add(tip, mul(last, far * 0.36)), slot, sub(tip, mul(up, 0.02)))


def raft(p, q, out, r, slot, rng):
    """A flat little head of blossom, five petals' worth, lying on the outside of a leaf mass at q."""
    u = norm(cross(out, UP if abs(out[1]) < 0.95 else (1.0, 0.0, 0.0)))
    v = cross(out, u)
    m = add(q, mul(out, 0.03))
    a0 = rng.uniform(0, TAU)
    ring = [add(m, add(mul(u, math.cos(a0 + TAU * i / 5) * r), mul(v, math.sin(a0 + TAU * i / 5) * r))) for i in range(5)]
    p.fan(ring, add(m, mul(out, 0.02)), slot, q)


def berries(p, q, out, rng, slot, n, big=1.0):
    """A small bunch of berries hanging from q on a short stalk, drooping, out and down."""
    dd = norm(add(mul(out, 0.3), (0.0, -1.0, 0.0)))
    end = add(q, mul(dd, 0.06 * big))
    twig(p, q, end, 0.004, 0.0, "seed", rng)
    for j in range(n):
        a = rng.uniform(0, TAU)
        at = add(end, (math.cos(a) * 0.018 * big, -0.012 * big * j, math.sin(a) * 0.018 * big))
        bud(p, at, (0.0, -1.0, 0.0), 0.04 * big, 0.016 * big, slot, sides=4)


def hawthorn(name, seed, form):
    """A thorn tree, low and twisted: its trunk forks at once into boughs that hold up a flat crown of five masses of leaves,
    shaped by the wind. Form 0 is snowed on with May blossom over the top; form 1 has red haws in small bunches."""
    rng = random.Random(seed)
    p = Part(name, seed)
    p.soft = {"bark"}
    fork = (-0.02, 0.95, 0.0)
    tube(p, [(0.0, 0.0, 0.0), (0.05, 0.40, -0.03), (-0.03, 0.70, 0.04), fork], [0.20, 0.17, 0.15, 0.12], "bark", 6, rng,
         sub_n=2, jitter=0.05, cap0=False, cap1=True)
    masses = [((0.10, 2.35, 0.00), (0.95, 0.48, 0.80)), ((0.75, 2.75, 0.25), (0.85, 0.50, 0.70)),
              ((-0.70, 2.85, -0.35), (0.75, 0.45, 0.65)), ((0.30, 3.30, -0.35), (0.75, 0.50, 0.60)),
              ((-0.20, 3.35, 0.45), (0.70, 0.45, 0.55))]
    for c, h in masses:  # boughs from the fork up into the bottom of each mass, with a little bow
        target = (c[0] + rng.uniform(-0.2, 0.2), c[1] - h[1] * 0.7, c[2] + rng.uniform(-0.2, 0.2))
        mid = add(lerp(fork, target, 0.5), (0.0, 0.08, 0.0))
        tube(p, [fork, mid, target], [0.09, 0.06, 0.03], "bark", 4, rng, sub_n=2, jitter=0.03, cap0=False, cap1=True)
    for c, h in masses:  # thorny twigs in and out of each mass
        for k in range(5):
            a = (c[0] + rng.uniform(-0.3, 0.3) * h[0], c[1] + rng.uniform(-0.3, 0.1) * h[1], c[2] + rng.uniform(-0.3, 0.3) * h[2])
            b = add(a, norm((rng.uniform(-1, 1), rng.uniform(0.0, 0.5), rng.uniform(-1, 1))))
            twig(p, a, add(a, mul(norm(sub(b, a)), 0.15)), 0.010, 0.0, "bark", rng)
    spots = []
    for c, h in masses:
        spots += bush(p, c, h, 90, 0.11, 0.07, rng, lumps=3, slots=("leaf_low", "leaf", "leaf_high"), lift=0.4, core=0.6, hang=0.4)
    if form == 0:
        top = [s for s in spots if s[1][1] > 0.05]
        for q, out in rng.choices(top, k=450):
            raft(p, q, out, 0.10, "petal" if rng.random() < 0.6 else "petal_low", rng)
    else:
        low = [s for s in spots if s[1][1] < 0.3]
        for q, out in rng.sample(low, min(40, len(low))):
            berries(p, q, out, rng, "fruit", 5, big=1.6)
    return p


def rowan(name, seed):
    """A slim tree, straight up with a grey trunk, and a crown of six small clusters of feathery leaves, with the light showing
    through; hanging from the lower side of the clusters, bunches of orange-red berries."""
    rng = random.Random(seed)
    p = Part(name, seed)
    p.soft = {"bark"}
    fork = (0.0, 2.3, 0.0)
    tube(p, [(0.0, 0.0, 0.0), (0.02, 1.1, -0.02), (-0.02, 1.8, 0.01), fork], [0.14, 0.12, 0.10, 0.08], "bark", 6, rng,
         sub_n=2, jitter=0.03, cap0=False, cap1=True)
    clusters = [((0.35, 3.70, -0.10), (0.45, 0.45, 0.42)), ((-0.55, 3.35, 0.20), (0.40, 0.40, 0.38)),
                ((0.10, 4.45, 0.30), (0.35, 0.38, 0.35)), ((-0.05, 4.60, -0.35), (0.32, 0.36, 0.32)),
                ((0.75, 3.05, 0.35), (0.38, 0.36, 0.36)), ((-0.45, 2.80, -0.45), (0.36, 0.36, 0.36))]
    for c, h in clusters:
        target = (c[0] * 0.8, c[1] - h[1] * 0.6, c[2] * 0.8)
        mid = add(lerp(fork, target, 0.5), (0.0, 0.05, 0.0))
        tube(p, [fork, mid, target], [0.07, 0.05, 0.025], "bark", 5, rng, sub_n=2, jitter=0.03, cap0=False, cap1=True)
    for c, h in clusters:  # a small dark core inside each, so the leaves read as a mass with the light in the gaps
        bush(p, c, h, 60, 0.10, 0.06, rng, lumps=1, core=0.6, hang=0.4)
    for c, h in clusters:
        for n in range(18):
            q, out = on_shell(rng, c, h, 0.75)
            d = add(mul(out, 0.8), add((0.0, -0.35, 0.0), (rng.gauss(0, 0.2), 0.0, rng.gauss(0, 0.2))))
            feather(p, q, d, rng.uniform(0.26, 0.34), rng, "leaf")
    for c, h in clusters:  # a big hanging bunch of berries under each cluster, on its lower side
        q, out = on_shell(rng, c, h, 0.95)
        berries(p, q, (out[0], min(out[1], -0.3), out[2]), rng, "fruit", 7, big=1.25)
    return p


def bloom(p, at, out, s, slot, rng):
    """One small bloom on the outside of a cushion at at: a single triangle standing out, tilted a little at random."""
    u = norm(cross(out, UP if abs(out[1]) < 0.95 else (1.0, 0.0, 0.0)))
    w = norm(add(out, (0.0, 0.6, 0.0)))
    turn = rng.uniform(-0.4, 0.4)
    side = add(mul(u, math.cos(turn)), mul(cross(out, u), math.sin(turn)))
    p.tri(sub(at, mul(side, s * 0.6)), add(at, mul(side, s * 0.6)), add(at, mul(w, s * 1.1)), slot, sub(at, mul(out, s * 0.4)))


def gorse(name, seed, form):
    """Four round cushions of spiny, dark evergreen, with many short upright shoots all over them, each a spike set with
    needles. Form 0 has the bright yellow pea flowers at the tips of the shoots; form 1 has the heath's purple ones."""
    rng = random.Random(seed)
    p = Part(name, seed)
    slot = "petal" if form == 0 else "petal_low"
    for k in range(4):
        a = k * TAU / 4 + rng.uniform(-0.3, 0.3)
        r = rng.uniform(0.38, 0.48)
        c = (math.cos(a) * r, 0.36 + rng.uniform(-0.03, 0.03), math.sin(a) * r)
        h = (rng.uniform(0.52, 0.58), rng.uniform(0.40, 0.44), rng.uniform(0.52, 0.58))
        spots = bush(p, c, h, 30, 0.10, 0.05, rng, lumps=2, slots=("leaf_low", "leaf", "leaf_high"), lift=0.6, core=0.6, hang=0.6)
        for q, out in rng.sample(spots, 12):
            d = norm(add(mul(out, 0.5), UP))
            L = rng.uniform(0.08, 0.14)
            tip = add(q, mul(d, L))
            twig(p, q, tip, 0.006, 0.0, "leaf", rng)
            m = add(q, mul(d, L * 0.5))
            s = norm(cross(d, out))
            p.tri(sub(m, mul(s, 0.012)), add(m, mul(s, 0.012)), add(m, mul(d, 0.03)), "leaf_high", m)
            for j in range(2):
                pea(p, add(tip, mul(d, -0.012 * j)), norm(add(d, mul(out, 0.6))), 0.035, slot)
        for _ in range(240):  # the flowers over the cushion itself, spread over its top: one triangle each
            q, out = on_shell(rng, c, h, 0.95)
            if out[1] > -0.3:
                bloom(p, add(q, mul(out, 0.01)), out, 0.055, slot, rng)
    return p


def broom(name, seed):
    """A fountain of many thin, straight green whips from one foot, arching out, with tiny leaves and pea flowers strung
    along the upper half of each."""
    rng = random.Random(seed)
    p = Part(name, seed)
    for _ in range(24):
        a = rng.uniform(0, TAU)
        r0 = rng.uniform(0.0, 0.04)
        foot = (math.cos(a) * r0, 0.0, math.sin(a) * r0)
        lean = way(a + rng.uniform(-0.25, 0.25), rng.uniform(1.40, 1.52))
        pts = bend(foot, lean, rng.uniform(1.0, 1.3), rng.uniform(0.15, 0.3), 3)
        stem(p, pts, 0.009, 0.004, "stem", sides=3)
        for t in (0.1, 0.25, 0.4, 0.6, 0.8):
            f = t * 3
            i = min(int(f), 2)
            if rng.random() < 0.7:
                leaf(p, lerp(pts[i], pts[i + 1], f - i), way(a + 1.2, 0.3), 0.022, 0.010, "leaf", droop=0.6, steps=1)
        for t in (0.45, 0.55, 0.65, 0.75, 0.85, 0.95):
            f = t * 3
            i = min(int(f), 2)
            q = lerp(pts[i], pts[i + 1], f - i)
            tangent = norm(sub(pts[i + 1], pts[i]))
            out = (math.cos(a), 0.0, math.sin(a))
            if rng.random() < 0.85:
                pea(p, q, norm(add(tangent, mul(out, 0.5))), 0.036, "petal" if rng.random() < 0.7 else "petal_low")
    return p


def juniper(name, seed):
    """A dark blue-green column, ragged and pointed, of upright shoots in several flames that stand together, with small
    blue-black berries among them."""
    rng = random.Random(seed)
    p = Part(name, seed)
    flames = [((0.0, 0.98, 0.0), (0.24, 0.98, 0.24)), ((0.22, 0.70, 0.08), (0.16, 0.68, 0.16)),
              ((-0.18, 0.78, -0.12), (0.17, 0.78, 0.17)), ((0.05, 0.62, -0.22), (0.14, 0.62, 0.14)),
              ((-0.08, 0.90, 0.14), (0.16, 0.90, 0.15))]
    for c, h in flames:
        spots = bush(p, c, h, 80, 0.12, 0.05, rng, lumps=2, slots=("leaf_low", "leaf", "leaf_high"), lift=1.0, core=0.6, hang=-0.7)
        for q, out in rng.sample(spots, 6):
            bud(p, q, out, 0.014, 0.007, "seed", sides=4)
    skirt = bush(p, (0.0, 0.16, 0.0), (0.30, 0.16, 0.30), 40, 0.12, 0.05, rng, lumps=2, slots=("leaf_low", "leaf", "leaf_high"),
                 lift=0.3, core=0.6, hang=0.4)  # the lowest leaves, near the ground, and spread out
    for q, out in rng.sample(skirt, 4):
        bud(p, q, out, 0.014, 0.007, "seed", sides=4)
    return p


def pieces():
    return [hawthorn("hawthorn0", 21, 0), hawthorn("hawthorn1", 22, 1), rowan("rowan0", 31),
            gorse("gorse0", 41, 0), gorse("gorse1", 42, 1), broom("broom0", 51), juniper("juniper0", 61)]
