"""The copse: what grows on the floor of a wood. Into assets/parts/fine/copse.glb. See README.md, "Plants"."""
import math
import random

from kit import Part, add, sub, mul, norm, cross
from green import TAU, GOLDEN, UP, way, across, bend, leaf, blade, stem, bell, bud, blossom, bush


def along(pts, t):
    """The point a part of the way (t from 0 to 1) along a run of points."""
    f = min(max(t, 0.0), 0.9999) * (len(pts) - 1)
    i = int(f)
    a, b = pts[i], pts[i + 1]
    k = f - i
    return tuple(a[j] + (b[j] - a[j]) * k for j in range(3))


def tangent(pts, t):
    """The direction a run of points goes at t."""
    return norm(sub(along(pts, min(t + 0.04, 1.0)), along(pts, max(t - 0.04, 0.0))))


def lobe(p, foot, d, far, wide, slot, under):
    """A pointed lobe, two triangles: a V from foot to its tip, widest halfway. wide is the half width."""
    d = norm(d)
    side = across(d)
    tip = add(foot, mul(d, far))
    mid = add(foot, mul(d, far * 0.5))
    l, r = add(mid, mul(side, wide)), add(mid, mul(side, -wide))
    p.tri(foot, l, tip, slot, under)
    p.tri(foot, tip, r, slot, under)


def spiny(p, foot, d, far, wide, slot, under):
    """A holly leaf, four triangles: a pointed blade with a spine standing out from each edge."""
    d = norm(d)
    side = across(d)
    tip = add(foot, mul(d, far))
    for s in (-1.0, 1.0):
        m = add(add(foot, mul(d, far * 0.45)), mul(side, s * wide))
        spine = add(add(foot, mul(d, far * 0.72)), mul(side, s * wide * 1.45))
        p.tri(foot, m, tip, slot, under)
        p.tri(m, spine, tip, slot, under)


def feather(p, rib, pairs, lmax, wide, rng, base, side_only=True):
    """Leaflets down both sides of a rib, evenly spaced, each standing out sideways and a little forward: a closed feather."""
    for j in range(pairs):
        t = 0.06 + 0.9 * j / (pairs - 1)
        at = along(rib, t)
        run = tangent(rib, t)
        side = across(run)
        ln = lmax * math.sin(math.pi * t ** 0.75) + 0.02
        for s in (-1.0, 1.0):
            dr = norm(add(add(mul(side, s), mul(run, 0.35)), mul(UP, 0.1)))
            k2 = rng.randint(-1, 1) + (1 if t > 0.8 else 0)
            slot = base + ("~%d" % k2 if k2 else "")
            yield at, dr, ln, slot


def arch(foot, a, rise, L1, L2, end, nsteep, narch):
    """A frond: steep for L1 (rising at rise radians), then arching over for L2, its last piece going down to about end."""
    pts = [foot]
    pos = foot
    for _ in range(nsteep):
        pos = add(pos, mul(way(a, rise), L1 / nsteep))
        pts.append(pos)
    a0 = rise - 0.5
    for k in range(narch):
        ang = a0 + (end - a0) * (k + 0.5) / narch
        pos = add(pos, mul(way(a, ang), L2 / narch))
        pts.append(pos)
    return pts


def fern(name, seed):
    """A shuttlecock: eleven long fronds in an outer ring, rising at 65 to 75 degrees, arching over with their tips down, and five
    shorter, steeper ones inside. Each is a closed feather: leaflets on both sides, longest two fifths of the way along."""
    rng = random.Random(seed)
    p = Part(name, seed)
    for k in range(16):
        a = k * GOLDEN + rng.uniform(-0.12, 0.12)
        foot = (math.cos(a) * 0.03, 0.01, math.sin(a) * 0.03)
        if k < 11:
            rib = arch(foot, a + rng.uniform(-0.08, 0.08), rng.uniform(1.2, 1.3), 0.55, 0.62, -0.35, 1, 3)
            stem(p, rib, 0.0045, 0.0018, "stem", sides=3)
            base = "leaf_low" if k % 2 else "leaf"
            for at, dr, ln, slot in feather(p, rib, 14, 0.17, 0.055, rng, base):
                leaf(p, at, dr, ln, 0.055, slot, droop=0.3, fold=0.15, widest=0.4, steps=1)
        else:
            rib = arch(foot, a, rng.uniform(1.35, 1.45), 0.4, 0.35, -0.2, 1, 2)
            stem(p, rib, 0.0045, 0.0018, "stem", sides=3)
            for at, dr, ln, slot in feather(p, rib, 9, 0.15, 0.05, rng, "leaf_high"):
                leaf(p, at, dr, ln, 0.05, slot, droop=0.3, fold=0.15, widest=0.4, steps=1)
    return p


def bracken(name, seed):
    """Five stalks, 0.7 to 1.1 m, from feet 0.15 m apart. Each carries three pairs of side fronds, and one at the end, from half
    its height up. The fronds lie nearly level, longest lowest, each a closed feather of seven pairs of small leaflets. Together
    they make a layered roof. Leaflets are two triangles each, so that the whole plant stays within its budget."""
    rng = random.Random(seed)
    p = Part(name, seed)
    for k in range(5):
        foot = ((k - 2) * 0.15, 0.0, rng.uniform(-0.04, 0.04))
        a = rng.uniform(0.0, TAU)
        H = rng.uniform(0.7, 1.1)
        lean = rng.uniform(0.05, 0.11)  # the stalk leans at most about 0.11 rad, so the sideways shift is lean times its height
        stalk = [(foot[0] + math.cos(a) * lean * H * f, foot[1] + H * f, foot[2] + math.sin(a) * lean * H * f) for f in (0.0, 0.25, 0.5, 0.75, 1.0)]
        stem(p, stalk, 0.017, 0.009, "stem", sides=3)
        top = stalk[-1]
        fronds = []
        for t, ln in ((0.35, 0.42), (0.55, 0.38), (0.75, 0.32), (0.9, 0.26)):
            for s in (-1.0, 1.0):  # opposite pairs, the upper ones shorter
                fronds.append((t, a + s * 1.3, ln))
        fronds.append((1.0, a, 0.24))  # the top frond starts at the end of the stalk and goes on with its curve
        for n, (t, phi, ln) in enumerate(fronds):
            if t < 1.0:
                rib = bend(along(stalk, t), way(phi, rng.uniform(0.08, 0.15)), ln, 0.6, 2)
            else:
                rib = bend(top, way(phi, 0.3), ln, 0.9, 2)
            stem(p, rib, 0.004, 0.002, "stem", sides=3)
            brown = k == 2 and n == 0
            for at2, dr, lf, slot in feather(p, rib, 7, 0.17 * ln / 0.4, 0.05, rng, "leaf"):
                base = "scar" if brown else ("leaf_low" if t < 0.45 else "leaf_high" if t > 0.8 else "leaf")
                slot = base + slot[len("leaf"):]
                lobe(p, at2, dr, lf, lf * 0.5, slot, add(at2, (0.0, -1.0, 0.0)))
    return p


def bluebells(name, seed):
    """Seven stalks, 0.40 to 0.50 m, standing upright and bending over only in the last third. Six narrow bells hang from each,
    all on the side it bends to. Fourteen strap leaves, blue-green, rise and bend over."""
    rng = random.Random(seed)
    p = Part(name, seed)
    for k in range(8):
        a = k * GOLDEN + rng.uniform(-0.2, 0.2)
        r = 0.04 + 0.24 * math.sqrt((k + 0.5) / 8)
        foot = (math.cos(a) * r, 0.0, math.sin(a) * r)
        H = rng.uniform(0.50, 0.62)
        m = (foot[0], foot[1] + H * 0.75, foot[2])
        bent = bend(m, way(a, 1.3), H * 0.25, 1.1, 2)  # upright for three quarters, then arching over
        pts = [foot, (foot[0], foot[1] + H * 0.375, foot[2]), m] + bent[1:]
        stem(p, pts, 0.0085, 0.0045, "stem", sides=3)
        for j in range(5):  # five bells hanging separately, each 0.075 long
            t = 0.4 + 0.15 * j
            d = norm((math.cos(a) * 0.2, -1.0, math.sin(a) * 0.2))
            bell(p, along(pts, t), d, 0.075, 0.010, 0.022, "petal~%d" % rng.randint(0, 1), lip="petal_low", sides=3)
        bud(p, pts[-1], way(a, 0.4), 0.03, 0.008, "petal", sides=3)
    for k in range(14):
        a = k * 2.4 + rng.uniform(-0.3, 0.3)
        blade(p, (math.cos(a) * 0.02, 0.0, math.sin(a) * 0.02), way(a, 0.9), rng.uniform(0.35, 0.45), 0.022,
              "leaf" if k % 2 else "leaf_low", droop=1.2, steps=2)
    return p


def anemone(name, seed):
    """Wood anemone: thirteen stalks, each with a collar of three deeply cut leaves two thirds of the way up, and one white flower
    of six pointed petals and a yellow heart. Two basal leaves at each foot make the carpet."""
    rng = random.Random(seed)
    p = Part(name, seed)
    for k in range(13):
        a = k * GOLDEN + rng.uniform(-0.2, 0.2)
        r = 0.03 + 0.10 * math.sqrt((k + 0.5) / 13)
        foot = (math.cos(a) * r, 0.0, math.sin(a) * r)
        pts = bend(foot, way(a + rng.uniform(-0.3, 0.3), 1.4), rng.uniform(0.12, 0.17), 0.15, 2)
        stem(p, pts, 0.0032, 0.0022, "stem", sides=3)
        c = along(pts, 0.62)
        for j in range(3):
            psi = a + rng.uniform(-0.3, 0.3) + j * TAU / 3
            for s in (-0.3, 0.3):
                lobe(p, c, way(psi + s, 0.05), 0.06, 0.014, "leaf" if j != 1 else "leaf_high", add(c, (0.0, -1.0, 0.0)))
        for lf in (0.0, 2.1):
            for s in (-0.4, 0.0, 0.4):
                lobe(p, foot, way(a + lf + s, 0.08), 0.07, 0.016, "leaf_low", add(foot, (0.0, -1.0, 0.0)))
        top = pts[-1]
        d = norm((math.cos(a) * 0.3, 1.0, math.sin(a) * 0.3))
        blossom(p, top, d, 6, 0.034, 0.028, "petal", heart="heart", heart_r=0.008, cup=0.2, turn=rng.uniform(0, 1), blunt=0.0)
    return p


def bramble(name, seed):
    """A low thicket, 1.6 m across and 0.8 m high, that you cannot see through: a dense bush of leaves with nine long canes leaping
    out of it and touching the ground, each with leaves in threes, twelve white blossoms and nine bunches of berries outside."""
    rng = random.Random(seed)
    p = Part(name, seed)
    spots = bush(p, (0.0, 0.32, 0.0), (0.65, 0.36, 0.60), 260, 0.11, 0.075, rng, core=0.5)
    for k in range(9):
        a = k * GOLDEN + rng.uniform(-0.3, 0.3)
        foot = (math.cos(a) * 0.08, 0.02, math.sin(a) * 0.08)
        pts = bend(foot, way(a + rng.uniform(-0.25, 0.25), rng.uniform(1.3, 1.4)), rng.uniform(1.35, 1.5), rng.uniform(2.6, 2.8), 6)
        pts = [(q[0], max(q[1], 0.0), q[2]) for q in pts]
        stem(p, pts, 0.024, 0.008, "bark", sides=3)
        for j in range(9):
            t = 0.12 + 0.85 * j / 8 + rng.uniform(-0.02, 0.02)
            at = along(pts, t)
            run = tangent(pts, t)
            side = across(run)
            up = norm(cross(side, run))
            turn = rng.uniform(0, TAU)
            for n in range(3):
                th = turn + n * TAU / 3
                d = norm(add(mul(run, 0.25), add(mul(side, math.cos(th)), mul(up, math.sin(th)))))
                base = ("leaf_low", "leaf", "leaf", "leaf_high")[rng.randint(0, 3)]
                leaf(p, at, d, 0.12, 0.08, base, droop=0.6, fold=0.2, widest=0.45, steps=1)
    for q, out in rng.sample(spots, 12):
        blossom(p, add(q, mul(out, 0.02)), out, 5, 0.03, 0.03, "petal", cup=0.2, turn=rng.uniform(0, 1), blunt=0.7)
    for q, out in rng.sample(spots, 9):
        for n in range(5):
            off = (rng.uniform(-0.02, 0.02), rng.uniform(-0.02, 0.02), rng.uniform(-0.02, 0.02))
            bud(p, add(add(q, mul(out, 0.02)), off), norm(add(out, (0.0, -0.6, 0.0))), 0.03, 0.016, "fruit" if n % 2 else "seed", sides=4)
    return p


def spines_and_berries_on(p, spots, rng, slots):
    """Holly: spiny leaves and berry bunches on the outside, at the places green.bush returns."""
    for q, out in rng.sample(spots, 120):
        d = norm(add(out, (rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.1), rng.uniform(-0.3, 0.3))))
        spiny(p, add(q, mul(out, 0.01)), d, 0.13, 0.05, slots(out), add(q, mul(out, -0.5)))
    for q, out in rng.sample(spots, 12):
        for n in range(5):
            off = (rng.uniform(-0.03, 0.03), rng.uniform(-0.03, 0.03), rng.uniform(-0.03, 0.03))
            bud(p, add(add(q, mul(out, 0.03)), off), out, 0.04, 0.02, "fruit", sides=4)


def holly(name, seed):
    """A dark bush shaped like an egg with a pointed top, two metres high and 1.4 m wide: four overlapping masses of uneven size
    and place, leaves down to 0.15 m, spiny leaves over the outside, and bunches of red berries. Two thin trunks below."""
    rng = random.Random(seed)
    p = Part(name, seed)
    for x, z in ((0.05, 0.0), (-0.04, 0.04)):
        stem(p, [(x, 0.0, z), (x + 0.01, 0.35, z), (x + 0.02, 0.7, z)], 0.018, 0.010, "bark", sides=3)
    spots = []
    masses = [((0.08, 0.62, -0.05), (0.66, 0.50, 0.62), 150), ((-0.10, 1.05, 0.06), (0.58, 0.50, 0.56), 120),
              ((0.05, 1.45, 0.08), (0.44, 0.42, 0.44), 100), ((0.00, 1.80, 0.00), (0.26, 0.28, 0.26), 50)]
    for at, size, n in masses:
        spots += bush(p, at, size, n, 0.13, 0.07, rng, lumps=4, core=0.72)
    spines_and_berries_on(p, spots, rng, lambda out: "leaf_high" if out[1] > 0.3 else "leaf")
    return p


def toadstool(p, at, h, cap, rng, under_slot, radii, tilt=0.0, skirt=False, warts=False, button=False, bolete=False, n=8):
    """A toadstool or bolete of height h at `at`. radii: the stalk at its foot, its belly and its top, in units of h. A fly agaric
    has a dome cap with a rim, an underside, a skirt and seven warts; a bolete a half ball, pale pores under. Eight sides."""
    def pos(x, y, z):
        return (at[0] + x + tilt * y, at[1] + y, at[2] + z)

    def ring(y, r, phase=0.0):
        return [pos(math.cos(TAU * i / n + phase) * r, y, math.sin(TAU * i / n + phase) * r) for i in range(n)]

    stalk_rows = [ring(0.0, radii[0] * h), ring(0.45 * h, radii[1] * h), ring(0.86 * h, radii[2] * h)]
    inside_stalk = pos(0.0, 0.4 * h, 0.0)
    for k in range(2):
        for i in range(n):
            j = (i + 1) % n
            p.quad(stalk_rows[k][i], stalk_rows[k][j], stalk_rows[k + 1][j], stalk_rows[k + 1][i], "stem", inside_stalk)
    if skirt:
        inner, outer = ring(0.62 * h, 0.10 * h), ring(0.56 * h, 0.20 * h)
        for i in range(n):
            j = (i + 1) % n
            p.quad(inner[i], inner[j], outer[j], outer[i], "petal_low", pos(0.0, 0.4 * h, 0.0))
    inside_cap = pos(0.0, 0.7 * h, 0.0)
    if button:
        caprows = [ring(0.80 * h, 0.30 * h), ring(0.93 * h, 0.34 * h), ring(1.04 * h, 0.24 * h)]
        apex = pos(0.0, 1.10 * h, 0.0)
    elif bolete:
        caprows = [ring(0.86 * h, 0.50 * h), ring(1.04 * h, 0.45 * h), ring(1.22 * h, 0.30 * h)]
        apex = pos(0.0, 1.36 * h, 0.0)
    else:
        caprows = [ring(0.80 * h, 0.50 * h), ring(0.88 * h, 0.52 * h), ring(1.00 * h, 0.44 * h), ring(1.10 * h, 0.26 * h)]
        apex = pos(0.0, 1.15 * h, 0.0)
    for k in range(len(caprows) - 1):
        for i in range(n):
            j = (i + 1) % n
            p.quad(caprows[k][i], caprows[k][j], caprows[k + 1][j], caprows[k + 1][i], cap, inside_cap)
    p.fan(caprows[-1], apex, cap, inside_cap)
    if not button:
        under = ring(0.80 * h if not bolete else 0.86 * h, 0.50 * h)
        p.fan(under, pos(0.0, (0.76 if not bolete else 0.84) * h, 0.0), under_slot, pos(0.0, 1.3 * h, 0.0))
    if warts:  # seven white warts: flat four-sided patches 0.018 across, lying on the cap
        for i in range(7):
            a = TAU * i / 7 + rng.uniform(-0.25, 0.25)
            cx, cz = math.cos(a) * 0.34 * h, math.sin(a) * 0.34 * h
            y, hw = 1.05 * h + 0.002, 0.009
            corners = [pos(cx - hw, y, cz - hw), pos(cx + hw, y, cz - hw), pos(cx + hw, y, cz + hw), pos(cx - hw, y, cz + hw)]
            p.quad(corners[0], corners[1], corners[2], corners[3], under_slot, pos(cx, 0.5 * h, cz))


def moss(p, at, r, rng):
    ring = [add(at, (math.cos(TAU * i / 6) * r * rng.uniform(0.8, 1.2), 0.004, math.sin(TAU * i / 6) * r * rng.uniform(0.8, 1.2))) for i in range(6)]
    p.fan(ring, add(at, (0.0, 0.006, 0.0)), "leaf", sub(at, (0.0, 1.0, 0.0)))


def mushrooms(name, seed, kind):
    """A troop of eight at different ages, the tallest about 0.30 m. kind 0: red fly agarics with white warts and a skirt, two of
    them still buttons. kind 1: dark chestnut boletes, half-ball caps and fat pale stalks."""
    rng = random.Random(seed)
    p = Part(name, seed)
    if kind == 0:
        heights = [0.26, 0.22, 0.14, 0.24, 0.12, 0.19, 0.23, 0.10]
        buttons = {4, 7}
        tilts = {1: 0.2, 5: -0.25}
    else:
        heights = [0.20, 0.17, 0.13, 0.19, 0.15, 0.11, 0.18, 0.10]
        buttons = set()
        tilts = {2: 0.2, 6: -0.25}
    for i in range(8):
        a = i * GOLDEN + rng.uniform(-0.3, 0.3)
        r = 0.05 + 0.2 * math.sqrt((i + 0.5) / 8)
        at = (math.cos(a) * r, 0.0, math.sin(a) * r)
        h = heights[i]
        if kind == 0:
            toadstool(p, at, h, "petal", rng, "petal_low", (0.11, 0.09, 0.07), tilt=tilts.get(i, 0.0),
                      skirt=i not in buttons, warts=i not in buttons, button=i in buttons)
        else:
            toadstool(p, at, h, "seed", rng, "petal_low", (0.14, 0.16, 0.11), tilt=tilts.get(i, 0.0), bolete=True)
    moss(p, (0.0, 0.0, 0.0), 0.06, rng)
    return p


def pieces():
    return [fern("fern0", 7), bracken("bracken0", 9), bluebells("bluebells0", 11), anemone("anemone0", 13), bramble("bramble0", 15),
            holly("holly0", 17), mushrooms("mushrooms0", 19, 0), mushrooms("mushrooms1", 21, 1)]
