"""The copse: what grows on the floor of a wood. Into assets/parts/fine/copse.glb. See README.md, "Plants"."""
import math
import random

from kit import Part, add, sub, mul, norm, cross
from green import TAU, GOLDEN, UP, way, across, bend, leaf, blade, stem, bell, bud, blossom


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
    """A pointed lobe of a cut leaf, two triangles: a V from foot to its tip, widest halfway."""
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
        p.tri(foot, m, tip, slot, under) if s > 0 else p.tri(foot, tip, m, slot, under)
        p.tri(m, spine, tip, slot, under)


def fern(name, seed):
    """A shuttlecock: long fronds from one crown, rising steeply and arching over, each a rib with pairs of narrow pointed
    leaflets, longest a third of the way along. Two young fronds in the middle are still rolled up like a crozier."""
    rng = random.Random(seed)
    p = Part(name, seed)
    for k in range(11):
        a = k * GOLDEN + rng.uniform(-0.15, 0.15)
        young = k in (3, 7)
        foot = (math.cos(a) * 0.02, 0.01, math.sin(a) * 0.02)
        if young:
            pts = bend(foot, way(a, 1.3), 0.26, 5.0, 6)
            lmax, pairs = 0.05, 6
        else:
            pts = bend(foot, way(a + rng.uniform(-0.1, 0.1), rng.uniform(1.1, 1.25)), rng.uniform(1.0, 1.1), rng.uniform(0.85, 0.95), 4)
            lmax, pairs = 0.14, 10
        stem(p, pts, 0.0045, 0.0018, "stem", sides=3)
        for j in range(pairs):
            t = 0.08 + 0.9 * j / (pairs - 1)
            at = along(pts, t)
            run = tangent(pts, t)
            side = across(run)
            shape = t / 0.33 if t < 0.33 else 1.0 - 0.85 * (t - 0.33) / 0.67
            ln = lmax * max(0.12, shape)
            for s in (-1.0, 1.0):
                dr = norm(add(add(mul(run, 0.8), mul(side, s * 0.7)), mul(UP, 0.12 if young else 0.15)))
                base = "leaf_low" if t < 0.3 else "leaf_high" if t > 0.82 else "leaf"
                k2 = rng.randint(-1, 1)
                slot = base + ("~%d" % k2 if k2 else "")
                leaf(p, at, dr, ln, ln * 0.5, slot, droop=0.7, fold=0.18, widest=0.3, steps=1)
    return p


def bracken(name, seed):
    """Four upright stalks, each dividing near the top into three fronds that lie nearly level, in a triangle. The fronds are
    finely cut: pairs of small pinnules along each rib. One frond on one stalk is turning brown."""
    rng = random.Random(seed)
    p = Part(name, seed)
    for k in range(4):
        a = k * GOLDEN * 1.3 + rng.uniform(-0.15, 0.15)
        foot = (math.cos(a) * 0.06, 0.0, math.sin(a) * 0.06)
        stalk = bend(foot, way(a, 1.45), rng.uniform(0.8, 1.1), 0.25, 3)
        stem(p, stalk, 0.012, 0.006, "stem", sides=3)
        top = stalk[-1]
        for j in range(3):
            phi = a + (j - 1) * 1.05 + rng.uniform(-0.12, 0.12)
            ln = rng.uniform(0.28, 0.32) if j == 1 else rng.uniform(0.22, 0.26)
            rib = bend(top, way(phi, rng.uniform(-0.05, 0.05)), ln, 0.3, 2)
            stem(p, rib, 0.006, 0.002, "stem", sides=3)
            brown = k == 2 and j == 0
            for q in range(8):
                t = 0.14 + 0.84 * q / 7
                at = along(rib, t)
                run = tangent(rib, t)
                side = across(run)
                size = 0.11 * max(0.45, math.sin(math.pi * min(t * 0.9 + 0.1, 1.0)))
                for s in (-1.0, 1.0):
                    dr = norm(add(add(mul(run, 0.6), mul(side, s)), mul(UP, 0.3)))
                    if brown and q > 2:
                        base = "scar"
                    else:
                        base = "leaf_low" if t < 0.35 else "leaf_high" if t > 0.8 else "leaf"
                    k2 = rng.randint(-1, 1)
                    slot = base + ("~%d" % k2 if k2 else "")
                    leaf(p, at, dr, size, size * 0.42, slot, droop=0.3, fold=0.2, widest=0.35, steps=1)
    return p


def bluebells(name, seed):
    """Six stalks that droop at the top to one side, each with four open bells hanging from the bend and a bud at the tip,
    over a tuft of long strap leaves."""
    rng = random.Random(seed)
    p = Part(name, seed)
    for k in range(6):
        a = k * GOLDEN + rng.uniform(-0.2, 0.2)
        r = 0.03 + 0.10 * math.sqrt((k + 0.5) / 6)
        foot = (math.cos(a) * r, 0.0, math.sin(a) * r)
        pts = bend(foot, way(a, 1.5), rng.uniform(0.55, 0.62), 1.2, 2)
        stem(p, pts, 0.0085, 0.0045, "stem", sides=3)
        lean = a + rng.uniform(-0.3, 0.3)
        for j in range(4):
            t = 0.42 + 0.17 * j
            ang = lean + rng.uniform(-0.4, 0.4)
            d = norm((math.cos(ang) * 0.45, -1.0, math.sin(ang) * 0.45))
            bell(p, along(pts, t), d, 0.026, 0.0055, 0.0125, "petal~%d" % rng.randint(0, 1), lip="petal_low", sides=3)
        bud(p, pts[-1], way(lean, 0.6), 0.028, 0.006, "petal", sides=3)
    for k in range(5):
        a = k * 1.3 + rng.uniform(-0.3, 0.3)
        blade(p, (math.cos(a) * 0.02, 0.0, math.sin(a) * 0.02), way(a, 0.25), 0.30, 0.035, "leaf" if k % 2 else "leaf_high", droop=0.9, steps=2)
    return p


def anemone(name, seed):
    """Wood anemone: eight stalks, each with a collar of three deeply cut leaves two thirds of the way up, and one white flower
    of six pointed petals and a yellow heart, over a carpet of leaves at the foot."""
    rng = random.Random(seed)
    p = Part(name, seed)
    for k in range(8):
        a = k * GOLDEN + rng.uniform(-0.2, 0.2)
        r = 0.05 + 0.18 * math.sqrt((k + 0.5) / 8)
        foot = (math.cos(a) * r, 0.0, math.sin(a) * r)
        pts = bend(foot, way(a + rng.uniform(-0.3, 0.3), 1.4), rng.uniform(0.12, 0.17), 0.15, 2)
        stem(p, pts, 0.0032, 0.0022, "stem", sides=3)
        c = along(pts, 0.62)
        for j in range(3):  # the collar: three leaves, each cut into two lobes
            psi = a + rng.uniform(-0.3, 0.3) + j * TAU / 3
            for s in (-0.3, 0.3):
                lobe(p, c, way(psi + s, 0.05), 0.06, 0.014, "leaf" if j != 1 else "leaf_high", add(c, (0.0, -1.0, 0.0)))
        for s in (-0.5, 0.0, 0.5):  # a basal leaf, cut in three, lying on the ground
            lobe(p, foot, way(a + s, 0.08), 0.06, 0.014, "leaf_low", add(foot, (0.0, -1.0, 0.0)))
        top = pts[-1]
        d = norm((math.cos(a) * 0.3, 1.0, math.sin(a) * 0.3))
        blossom(p, top, d, 6, 0.024, 0.020, "petal", heart="heart", heart_r=0.0055, cup=0.2, turn=rng.uniform(0, 1), blunt=0.0)
    return p


def bramble(name, seed):
    """Seven long thorny canes (wood) that leap up and arch over to the ground, with leaves in threes all along them, a few white
    five-petalled flowers, and clusters of berries, red and black."""
    rng = random.Random(seed)
    p = Part(name, seed)
    for k in range(7):
        a = k * GOLDEN + rng.uniform(-0.3, 0.3)
        foot = (math.cos(a) * 0.05, 0.0, math.sin(a) * 0.05)
        pts = bend(foot, way(a + rng.uniform(-0.25, 0.25), rng.uniform(1.3, 1.4)), rng.uniform(1.7, 1.85), rng.uniform(2.6, 2.8), 6)
        pts = [(q[0], max(q[1], 0.0), q[2]) for q in pts]
        stem(p, pts, 0.014, 0.005, "bark", sides=3)
        for j in range(7):
            t = 0.1 + 0.85 * j / 6 + rng.uniform(-0.03, 0.03)
            at = along(pts, t)
            run = tangent(pts, t)
            side = across(run)
            up = norm(cross(side, run))
            turn = rng.uniform(0, TAU)
            for n in range(3):
                th = turn + n * TAU / 3
                d = norm(add(mul(run, 0.25), add(mul(side, math.cos(th)), mul(up, math.sin(th)))))
                base = ("leaf_low", "leaf", "leaf", "leaf_high")[rng.randint(0, 3)]
                k2 = rng.randint(-1, 1)
                leaf(p, at, d, 0.1, 0.07, base + ("~%d" % k2 if k2 else ""), droop=0.6, fold=0.2, widest=0.45, steps=1)
        for j in range(2):
            t = 0.3 + 0.5 * j + rng.uniform(-0.05, 0.05)
            at = along(pts, t)
            d = norm((math.cos(a + j) * 0.5, 1.0, math.sin(a + j) * 0.5))
            blossom(p, add(at, mul(d, 0.01)), d, 5, 0.022, 0.02, "petal", cup=0.2, turn=rng.uniform(0, 1), blunt=0.0)
        for j in range(2):
            t = 0.5 + 0.35 * rng.random()
            at = along(pts, t)
            hang = norm((math.cos(a + 2.0 * j) * 0.4, -1.0, math.sin(a + 2.0 * j) * 0.4))
            for q in range(3):
                off = (rng.uniform(-0.02, 0.02), -0.024 * q, rng.uniform(-0.02, 0.02))
                bud(p, add(at, off), hang, 0.026, 0.012, "fruit" if (k + j) % 2 else "seed", sides=4)
    return p


def shell(p, at, size, slot, n=8):
    """A dark lump inside the leaves: two bands of an ellipsoid between two poles. 40 triangles."""
    def ring(lat):
        c, s = math.cos(lat), math.sin(lat)
        return [(at[0] + math.cos(TAU * i / n) * c * size[0], at[1] + s * size[1], at[2] + math.sin(TAU * i / n) * c * size[2]) for i in range(n)]
    hi, lo = ring(math.radians(45)), ring(math.radians(-45))
    top = (at[0], at[1] + size[1] * 0.95, at[2])
    bot = (at[0], at[1] - size[1] * 0.95, at[2])
    for i in range(n):
        j = (i + 1) % n
        p.tri(top, hi[i], hi[j], slot, at)
        p.quad(hi[i], hi[j], lo[j], lo[i], slot, at)
        p.tri(bot, lo[j], lo[i], slot, at)


def holly(name, seed):
    """A dense dark cone of four tiers of glossy leaves with spiny edges, and clusters of red berries."""
    rng = random.Random(seed)
    p = Part(name, seed)
    tiers = [(0.30, 0.62, 0.44), (0.72, 0.50, 0.40), (1.12, 0.38, 0.36), (1.48, 0.24, 0.30)]
    for y, w, hgt in tiers:
        at = (0.0, y, 0.0)
        size = (w, hgt, w)
        shell(p, at, (w * 0.8, hgt * 0.8, w * 0.8), "leaf_low")
        for _ in range(80):  # leaves on the outside and well inside, so the dark core does not show as a column
            a = rng.uniform(0, TAU)
            yy = rng.uniform(-0.5, 0.95)
            o = (math.cos(a) * math.sqrt(1 - yy * yy), yy, math.sin(a) * math.sqrt(1 - yy * yy))
            s = rng.uniform(0.55, 1.0)
            q = (at[0] + o[0] * size[0] * s, at[1] + o[1] * size[1] * s, at[2] + o[2] * size[2] * s)
            out = norm((o[0] / size[0], o[1] / size[1], o[2] / size[2]))
            d = norm(add(mul(out, 0.9), (rng.uniform(-0.4, 0.4), rng.uniform(-0.35, 0.2), rng.uniform(-0.4, 0.4))))
            ln = rng.uniform(0.14, 0.17)
            base = "leaf_high" if out[1] > 0.3 else "leaf_low" if out[1] < -0.2 else "leaf"
            k2 = rng.randint(-1, 1)
            spiny(p, add(q, mul(out, 0.01)), d, ln, ln * 0.45, base + ("~%d" % k2 if k2 else ""), add(q, mul(out, -0.5)))
        for _ in range(4):
            a = rng.uniform(0, TAU)
            yy = rng.uniform(-0.1, 0.8)
            o = (math.cos(a) * math.sqrt(1 - yy * yy), yy, math.sin(a) * math.sqrt(1 - yy * yy))
            q = (at[0] + o[0] * size[0], at[1] + o[1] * size[1], at[2] + o[2] * size[2])
            out = norm((o[0] / size[0], o[1] / size[1], o[2] / size[2]))
            bud(p, add(q, mul(out, 0.03)), out, 0.034, 0.016, "fruit", sides=4)
    return p


def toadstool(p, at, h, cap, rng, stalk_slot, under_slot, tilt=0.0, fat=1.0, skirt=False, warts=False, button=False):
    """A toadstool or bolete of height h at `at`: a stalk thick at the foot, a rounded cap with a rim, an underside (unless it is
    still a button), and on a fly agaric a skirt and white warts. Five sides to the stalk and cap."""
    n = 5

    def pos(x, y, z):
        return (at[0] + x + tilt * y, at[1] + y, at[2] + z)

    def ring(y, r, phase=0.0):
        return [pos(math.cos(TAU * i / n + phase) * r, y, math.sin(TAU * i / n + phase) * r) for i in range(n)]

    inside_stalk = pos(0.0, 0.4 * h, 0.0)
    rows = [ring(0.0, 0.16 * h * fat), ring(0.5 * h, 0.11 * h * fat), ring(0.86 * h, 0.12 * h * fat)]
    for k in range(2):
        for i in range(n):
            j = (i + 1) % n
            p.quad(rows[k][i], rows[k][j], rows[k + 1][j], rows[k + 1][i], stalk_slot, inside_stalk)
    if skirt:
        inner, outer = ring(0.6 * h, 0.12 * h * fat), ring(0.52 * h, 0.24 * h)
        for i in range(n):
            j = (i + 1) % n
            p.quad(inner[i], inner[j], outer[j], outer[i], "petal_low", pos(0.0, 0.3 * h, 0.0))
    if button:
        caprows = [ring(0.84 * h, 0.46 * h), ring(0.93 * h, 0.44 * h), ring(1.0 * h, 0.30 * h), ring(1.05 * h, 0.12 * h)]
    else:
        caprows = [ring(0.84 * h, 0.60 * h), ring(0.90 * h, 0.62 * h), ring(0.97 * h, 0.52 * h), ring(1.04 * h, 0.30 * h)]
    for k in range(3):
        for i in range(n):
            j = (i + 1) % n
            p.quad(caprows[k][i], caprows[k][j], caprows[k + 1][j], caprows[k + 1][i], cap, pos(0.0, 0.7 * h, 0.0))
    apex = pos(0.0, 1.08 * h if not button else 1.1 * h, 0.0)
    p.fan(caprows[3], apex, cap, pos(0.0, 0.7 * h, 0.0))
    if not button:
        under = ring(0.84 * h, 0.60 * h)
        p.fan(under, pos(0.0, 0.80 * h, 0.0), under_slot, pos(0.0, 1.2 * h, 0.0))
    if warts:
        for _ in range(3):
            a = rng.uniform(0, TAU)
            rr = 0.36 * h
            w = pos(math.cos(a) * rr, 0.99 * h, math.sin(a) * rr)
            ws = [pos(math.cos(a) * rr + math.cos(TAU * i / 3) * 0.05 * h, 0.99 * h, math.sin(a) * rr + math.sin(TAU * i / 3) * 0.05 * h) for i in range(3)]
            p.fan(ws, add(w, (0.0, 0.05 * h, 0.0)), under_slot, sub(w, (0.0, 1.0, 0.0)))


def moss(p, at, r, rng):
    ring = [add(at, (math.cos(TAU * i / 6) * r * rng.uniform(0.8, 1.2), 0.004, math.sin(TAU * i / 6) * r * rng.uniform(0.8, 1.2))) for i in range(6)]
    p.fan(ring, add(at, (0.0, 0.006, 0.0)), "leaf", sub(at, (0.0, 1.0, 0.0)))


def mushrooms(name, seed, kind):
    """A troop of eight at different ages. kind 0: red fly agarics with white warts and a skirt, some still buttons. kind 1:
    brown boletes with fat stalks and round cushioned caps, pale pores under."""
    rng = random.Random(seed)
    p = Part(name, seed)
    if kind == 0:
        heights = [0.20, 0.17, 0.13, 0.22, 0.10, 0.16, 0.19, 0.08]
        buttons = {4, 7}
        tilts = {1: 0.25, 5: -0.3}
    else:
        heights = [0.16, 0.20, 0.14, 0.22, 0.18, 0.12, 0.20, 0.09]
        buttons = {5}
        tilts = {2: 0.2, 6: -0.25}
    for i in range(8):
        a = i * GOLDEN + rng.uniform(-0.3, 0.3)
        r = 0.05 + 0.2 * math.sqrt((i + 0.5) / 8)
        at = (math.cos(a) * r, 0.0, math.sin(a) * r)
        h = heights[i]
        if kind == 0:
            toadstool(p, at, h, "petal", rng, "stem", "petal_low", tilt=tilts.get(i, 0.0), skirt=i not in buttons, warts=i not in buttons, button=i in buttons)
        else:
            toadstool(p, at, h, "seed", rng, "stem", "petal_low", tilt=tilts.get(i, 0.0), fat=1.25, button=i in buttons)
    moss(p, (0.0, 0.0, 0.0), 0.06, rng)
    return p


def pieces():
    return [fern("fern0", 7), bracken("bracken0", 9), bluebells("bluebells0", 11), anemone("anemone0", 13), bramble("bramble0", 15),
            holly("holly0", 17), mushrooms("mushrooms0", 19, 0), mushrooms("mushrooms1", 21, 1)]
