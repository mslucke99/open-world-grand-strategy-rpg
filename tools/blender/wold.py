"""The great trees of the woods and the fallen wood: a beech (two forms, the second a copper beech), a larch, a poplar, a dead tree,
a fallen log and a stump. Into assets/parts/fine/wold.glb. See README.md, "Plants".

The beech and the larch are built here, from the tools of leafy.py (tube, twig, crown) with their own numbers. The poplar
and the dead tree are leafy.build on their measured pieces in data/trees.json (the settings for the poplar and the dead are
added to leafy's KINDS for this run only, leafy.py is not changed). The dead tree gets its cracks, hollow and fungus here.
The log and the stump are made here from nothing.

Paint slots: see wold.gd. A copper beech takes the petal slots for its leaves, so one kind can have two colours of leaf.
"""
import json
import math
import os
import random

import leafy
from kit import Part, add, sub, mul, cross, norm, lerp, length
from green import TAU, GOLDEN, UP, way, bend, leaf, blade, stem, bud

DATA = leafy.DATA

# the settings of the two that leafy.build makes from their data (a copy for this run; leafy.py is not changed)
leafy.KINDS.update({
    "poplar": dict(trunk=6, bough=5, root=5, lumps=(2, 3), per_m2=32.0, leaf=(0.16, 0.24), width=0.6,
                   trunk_slot="bark", twig_slot="bark", bough_slot="bark", root_slot="bark"),
    "dead": dict(trunk=8, bough=6, root=5, lumps=(3, 4), per_m2=1.0, leaf=(0.3, 0.4), width=0.5,
                 trunk_slot="bark", twig_slot="bark", bough_slot="bark", root_slot="bark"),
})

BEECH = dict(trunk=9, bough=7, root=7, lumps=(3, 3), per_m2=6.0, leaf=(0.26, 0.40), width=0.6,
             trunk_slot="bark", twig_slot="bark", bough_slot="bark", root_slot="bark", jitter=0.02, seg=0.006, bjit=0.03)


def out_of(a):
    """The level direction of an angle round the trunk."""
    return (math.cos(a), 0.0, math.sin(a))


def frame(n):
    """Two directions across n, for laying rings on it."""
    ref = (1.0, 0.0, 0.0) if abs(n[1]) > 0.9 else (0.0, 1.0, 0.0)
    u = norm(cross(n, ref))
    return u, cross(n, u)


def disc(p, c, n, radius, slots, rng, jag=0.0):
    """A flat face of concentric rings at c, facing n (out of the solid), the rings in turn of slots, the middle a fan."""
    u, v = frame(n)
    levels = [1.0, 0.66, 0.33]
    rings = []
    for lv in levels:
        ring = []
        for i in range(8):
            a = TAU * i / 8
            k = lv * radius * (1.0 + rng.uniform(-jag, jag))
            ring.append(add(c, add(mul(u, math.cos(a) * k), mul(v, math.sin(a) * k))))
        rings.append(ring)
    inside = sub(c, mul(n, 0.05))
    for j in range(len(rings) - 1):
        for i in range(8):
            k = (i + 1) % 8
            p.quad(rings[j][i], rings[j][k], rings[j + 1][k], rings[j + 1][i], slots[j % len(slots)], inside)
    p.fan(rings[-1], c, slots[-1], inside)


def trunk_knots(pieces):
    """The trunk as (point, radius) from the foot up, as leafy.build takes it."""
    trunk = [q for q in pieces if q["is"] == "trunk"]
    out = [(tuple(trunk[0]["from"]), trunk[0]["r0"]), (lerp(tuple(trunk[0]["from"]), tuple(trunk[0]["to"]), 0.25), trunk[0]["r0"] * 1.16)]
    out += [(tuple(q["to"]), q["r1"]) for q in trunk]
    return out


def at_height(knots, y):
    """The point and radius of the trunk at height y."""
    for (a, ra), (b, rb) in zip(knots, knots[1:]):
        if a[1] <= y <= b[1]:
            t = (y - a[1]) / max(b[1] - a[1], 1e-6)
            return lerp(a, b, t), ra + (rb - ra) * t
    return knots[-1]


# ----------------------------------------------------------------------------- the beech

def beech_pieces(seed, form):
    """The measured pieces of one beech, in the form leafy.build reads them: trunk, roots, boughs, twigs, crown masses."""
    rng = random.Random(seed)
    lean = (rng.uniform(-0.12, 0.12), rng.uniform(-0.12, 0.12))
    top = rng.uniform(2.7, 3.3)  # where it forks
    knots = [(0.0, -0.25, 0.0), (0.0, 0.75, 0.0), (lean[0] * 0.5, 1.75, lean[1] * 0.5), (lean[0] * 0.8, 2.6, lean[1] * 0.8), (lean[0], top, lean[1])]
    radii = [0.40, 0.38, 0.35, 0.33, 0.30]  # thick at the foot; the flare makes it about 0.46 at the ground
    pieces = []
    for i in range(len(knots) - 1):
        pieces.append({"is": "trunk", "from": knots[i], "to": knots[i + 1], "r0": radii[i], "r1": radii[i + 1]})
    n_roots = 7
    for k in range(n_roots):  # roots that grow out of the foot and lie over the ground, thinning to their ends
        a = TAU * k / n_roots + rng.uniform(-0.2, 0.2)
        d = rng.uniform(1.0, 1.4)
        o = out_of(a)
        pieces.append({"is": "root", "from": (o[0] * d, -0.10, o[2] * d), "to": (o[0] * 0.22, 0.45, o[2] * 0.22), "r0": 0.07, "r1": 0.20})
    # the crown: a great dome of overlapping masses, set out as the seeds of a sunflower are, so that no two stand in a row
    masses = []
    n_m = 15
    for k in range(n_m):
        t = (k + 0.5) / n_m
        up = 1.0 - 1.45 * t  # from the top of the dome down past its middle
        a = k * GOLDEN + rng.uniform(-0.25, 0.25)
        ring = math.sqrt(max(0.0, 1.0 - up * up))
        w = (1.05 + 0.55 * ring) * rng.uniform(0.85, 1.15)
        c = (lean[0] + math.cos(a) * 2.15 * ring, 5.35 + 2.5 * up + rng.uniform(-0.25, 0.25), lean[1] + math.sin(a) * 2.15 * ring)
        masses.append((c, (w, w * rng.uniform(0.62, 0.80), w)))
    masses.append(((lean[0], 5.4, lean[1]), (1.9, 1.9, 1.9)))  # the heart of it, in shade
    for c, s in masses:
        pieces.append({"is": "leaves", "at": c, "size": s, "fine": True})
    tips = []
    for k in range(3, n_m, 2):  # steep smooth boughs from the fork, each into a mass of its own
        c, s = masses[k]
        a = math.atan2(c[2] - lean[1], c[0] - lean[0])
        o = out_of(a)
        frm = (lean[0] + o[0] * 0.12, top - 0.30, lean[1] + o[2] * 0.12)
        to = add(c, (-o[0] * 0.25, -s[1] * 0.25, -o[2] * 0.25))
        pieces.append({"is": "bough", "from": frm, "to": to, "r0": 0.21, "r1": 0.05})
        tips.append((frm, to, a))

    def ratio(q, c, s):
        return length(((q[0] - c[0]) / s[0], (q[1] - c[1]) / s[1], (q[2] - c[2]) / s[2]))

    def inside_crown(q):  # a twig end that stands outside the crown is drawn back into its nearest mass
        best = min(masses, key=lambda m: ratio(q, m[0], m[1]))
        k = ratio(q, best[0], best[1])
        if k > 0.9:
            q = add(best[0], mul(sub(q, best[0]), 0.85 / k))
        return q

    for frm, to, a in tips:  # the twigs: sprays from two places along each bough, and three at its end
        for t, nsub in ((0.5, 2), (0.72, 2), (1.0, 3)):
            P = lerp(frm, to, t)
            for s in range(nsub):
                side = a + (s - (nsub - 1) / 2.0) * 0.9
                d = norm((math.cos(side) * 0.6, 0.55 + 0.2 * rng.random(), math.sin(side) * 0.6))
                end = inside_crown(add(P, mul(d, rng.uniform(0.9, 1.3))))
                pieces.append({"is": "twig", "from": P, "to": end, "r0": 0.05, "r1": 0.0})
    return pieces


def grow(name, cfg, pieces, seed):
    """leafy.build, with the numbers of this set: a smooth trunk, boughs and twigs, clumps of leaves."""
    rng = random.Random(seed)
    p = Part(name, seed)
    p.soft = {"bark", "scar", "fruit"}
    trunk = [q for q in pieces if q["is"] == "trunk"]
    t0 = trunk[0]
    P0, P1 = tuple(t0["from"]), tuple(t0["to"])
    pts = [P0, lerp(P0, P1, 0.25)] + [tuple(q["to"]) for q in trunk]
    radii = [t0["r0"], t0["r0"] * 1.16] + [q["r1"] for q in trunk]
    leafy.tube(p, pts, radii, cfg["trunk_slot"], cfg["trunk"], rng, sub_n=3, jitter=cfg["jitter"], cap0=False, cap1=True, seg_jitter=cfg["seg"])
    for q in [q for q in pieces if q["is"] == "root"]:
        a, b = tuple(q["from"]), tuple(q["to"])
        mid = add(lerp(a, b, 0.5), (0.0, -0.02, 0.0))
        leafy.tube(p, [a, mid, b], [q["r0"], (q["r0"] + q["r1"]) * 0.5, q["r1"]], cfg["root_slot"], cfg["root"], rng, sub_n=2, jitter=0.06, cap0=True, cap1=False)
    for q in [q for q in pieces if q["is"] == "bough"]:
        a, b = tuple(q["from"]), tuple(q["to"])
        d = norm(sub(b, a))
        L = length(sub(b, a))
        r0, r1 = q["r0"], q["r1"]
        start = sub(a, mul(d, 0.12))
        mid = add(lerp(a, b, 0.5), (0.0, 0.06 * L, 0.0))
        leafy.tube(p, [start, a, mid, b], [r0 * 1.25, r0 * 1.18, r0 * 0.7 + r1 * 0.3, r1], cfg["bough_slot"], cfg["bough"], rng,
                   sub_n=2, jitter=cfg["bjit"], cap0=False, cap1=True)
    for q in [q for q in pieces if q["is"] == "twig"]:
        leafy.twig(p, tuple(q["from"]), tuple(q["to"]), q["r0"], q["r1"], cfg["twig_slot"], rng)
    for q in [q for q in pieces if q["is"] == "leaves"]:
        leafy.crown(p, tuple(q["at"]), tuple(q["size"]), q.get("fine", True), cfg, rng)
    return p


def recolour(p, mapping):
    """The leaves of a copper beech: the same faces, in the petal slots."""
    out = []
    for a, b, c, slot in p.tris:
        base, _, rest = slot.partition("~")
        out.append((a, b, c, mapping.get(base, base) + ("~" + rest if rest else "")))
    p.tris = out
    return p


def beech(name, form):
    pieces = beech_pieces(71 + form * 13, form)
    p = grow(name, BEECH, pieces, 71 + form)
    if form == 1:  # the copper beech: dark red-purple leaves, in the petal slots
        recolour(p, {"leaf_low": "petal_low", "leaf": "petal", "leaf_high": "heart"})
    print("TRIS %s: %d" % (name, len(p.tris)))
    return p


# ----------------------------------------------------------------------------- the larch

def larch(name, seed=91):
    """A straight trunk with whorls of boughs that are level and dip at their ends. Each bough carries a closed fringe of soft
    needle sprays on both sides and below, light green, falling in autumn. One thin twig hangs from each bough (the winter
    wood), and small cones stand up on the top whorls."""
    rng = random.Random(seed)
    p = Part(name, seed)
    p.soft = {"bark", "seed"}
    H = 9.0
    ys = [-0.25, 0.75, 2.25, 3.75, 5.25, 6.75, 8.2]
    pts = [(0.04 * (y / H) ** 2, y, 0.0) for y in ys]
    radii = [0.28 - 0.21 * ((y + 0.25) / (H + 0.25)) ** 0.9 for y in ys]
    leafy.tube(p, pts, radii, "bark", 7, rng, sub_n=2, jitter=0.08, cap0=False, cap1=True, seg_jitter=0.02)
    leafy.tube(p, [(0.04 * (8.2 / H) ** 2, 8.2, 0.0), (0.0, 9.5, 0.0)], [0.08, 0.012], "bark", 5, rng, sub_n=2, jitter=0.03, cap0=False, cap1=True, seg_jitter=0.0)
    for k in range(4):  # roots, short and thick
        a = TAU * k / 4 + rng.uniform(-0.3, 0.3)
        o = out_of(a)
        leafy.tube(p, [(o[0] * 0.75, -0.2, o[2] * 0.75), (o[0] * 0.4, -0.08, o[2] * 0.4), (o[0] * 0.15, 0.3, o[2] * 0.15)],
                   [0.11, 0.12, 0.14], "bark", 5, rng, sub_n=2, jitter=0.06, cap0=True, cap1=False)
    whorls = 15
    cones = []
    for w in range(whorls):
        h = 1.6 + w * (7.3 / (whorls - 1)) + rng.uniform(-0.12, 0.12)
        many = 3 if w % 2 else 4
        for k in range(many):
            a = w * GOLDEN + TAU * k / many + rng.uniform(-0.35, 0.35)
            L = (2.5 * (1.0 - (h - 1.6) / 7.8) ** 0.85 + 0.35) * rng.uniform(0.72, 1.12)
            o = out_of(a)
            S = norm(cross(o, UP))
            lift = 0.05 + 0.05 * rng.random()
            base = (0.0, h, 0.0)

            def at(s, o=o, L=L, lift=lift, base=base):  # a level bough, lifting a little and dipping at its end
                return add(base, (o[0] * L * s, lift * L * math.sin(math.pi * s) - 0.17 * L * s * s + 0.07 * L * s ** 5, o[2] * L * s))

            bp = [at(s) for s in (0.0, 0.33, 0.66, 1.0)]
            leafy.tube(p, bp, [0.024, 0.017, 0.012, 0.007], "bark", 3, rng, sub_n=2, jitter=0.03, cap0=False, cap1=True, seg_jitter=0.0)
            for j in range(max(4, int(L * 3.4))):  # the closed fringe: sprays on both sides, above and below, overlapping along the bough
                s = 0.10 + 0.90 * j / max(3, int(L * 3.4) - 1)
                P = at(s)
                Ls = rng.uniform(0.34, 0.46) * (1.0 - 0.4 * s)
                for sg, vy in ((-1.0, -0.7), (1.0, -0.7), (-1.0, 0.6), (1.0, 0.6), (0.0, -0.95)):
                    dr = norm(add(add(mul(S, sg * 0.8), (0.0, vy, 0.0)), mul(o, 0.35)))
                    wv = mul(norm(cross(dr, o)), rng.uniform(0.17, 0.23) * 0.5)
                    tip = add(P, mul(dr, Ls * rng.uniform(0.9, 1.1)))
                    p.tri(sub(P, wv), add(P, wv), tip, "leaf_low" if vy < 0 else "leaf_high", P)
            leafy.twig(p, at(0.55), add(at(0.55), (0.0, -0.30, 0.0)), 0.012, 0.0, "bark", rng)  # the hanging twig, bare in winter
            if w >= whorls - 3 and k < 2:
                cones.append(add(at(0.5), (0.0, 0.05, 0.0)))
    for c in cones:  # small cones standing up on the top boughs
        bud(p, c, UP, 0.075, 0.022, "seed", sides=5, fat=0.45)
    print("TRIS %s: %d" % (name, len(p.tris)))
    return p


# ----------------------------------------------------------------------------- the poplar and the dead tree

def poplar(name):
    """The poplar: the trunk and boughs of its measured pieces, and the crown as twelve tall, narrow masses spiralling up the
    trunk, each smaller than the one under it, so that the outline is a flame and not a stack of balls."""
    tree = json.load(open(DATA, encoding="utf-8"))["poplar0"]
    pieces = [q for q in tree["pieces"] if q["is"] != "leaves"]
    for k in range(10):
        f = k / 9.0
        a = k * GOLDEN
        pieces.append({"is": "leaves", "at": (math.cos(a) * (0.34 - 0.24 * f), 2.9 + k * 0.62, math.sin(a) * (0.34 - 0.24 * f)),
                       "size": (1.0 - 0.52 * f, 1.35 - 0.25 * f, 1.0 - 0.52 * f), "fine": True})
    return leafy.build(name, dict(tree, pieces=pieces))


def dead(name):
    """The dead tree: leafy's trunk and boughs as they stand, then the marks of years: cracks, a hollow, a splintered top,
    snapped boughs, bark that still hangs, and two brackets of fungus."""
    tree = json.load(open(DATA, encoding="utf-8"))["dead0"]
    p = leafy.build(name, tree)
    rng = random.Random(33)
    knots = trunk_knots(tree["pieces"])
    top, r_top = knots[-1]
    # a splintered top: a ragged face of dark wood, and spikes standing round it
    for i in range(7):
        a = TAU * i / 7 + rng.uniform(-0.2, 0.2)
        rr = r_top * rng.uniform(0.55, 0.95)
        rim = (top[0] + math.cos(a) * rr, top[1] + rng.uniform(-0.05, 0.08), top[2] + math.sin(a) * rr)
        if i % 2 == 0:
            leafy.twig(p, rim, add(rim, (math.cos(a) * 0.05, rng.uniform(0.35, 0.7), math.sin(a) * 0.05)), 0.05, 0.0, "bark", rng)
    ring = [add(top, (math.cos(TAU * i / 8) * r_top * rng.uniform(0.6, 1.0), rng.uniform(-0.05, 0.05), math.sin(TAU * i / 8) * r_top * rng.uniform(0.6, 1.0))) for i in range(8)]
    p.fan(ring, add(top, (0.0, -0.08, 0.0)), "scar", add(top, (0.0, -0.5, 0.0)))  # the broken top is dark inside
    # cracks: long, split lines down the trunk
    for th in (0.5, 2.6, 4.3):
        prev = None
        for k in range(18):
            y = 0.1 + k * (top[1] - 0.6) / 17.0
            c, r = at_height(knots, y)
            o = out_of(th)
            t = norm(cross(o, UP))
            q = add(add(c, mul(o, r * 1.0 + 0.012)), mul(t, 0.012 * math.sin(y * 7.0 + th)))
            w = mul(t, 0.012 + 0.008 * rng.random())
            cur = (add(q, w), sub(q, w))
            if prev:
                p.quad(prev[0], prev[1], cur[1], cur[0], "scar", c)
            prev = cur
    # a hollow on the side, with a dark inside and a ragged rim
    th = 0.9
    c, r = at_height(knots, 1.25)
    o = out_of(th)
    t = norm(cross(o, UP))
    def face(i, w, h, lift):  # a point of the hollow, lifted off the bark by lift
        return add(add(c, mul(o, r + lift)), add(mul(t, math.cos(TAU * i / 10) * w), mul(UP, math.sin(TAU * i / 10) * h)))

    ell = [face(i, 0.08, 0.16, 0.008) for i in range(10)]  # the dark inside, just off the bark
    rim = [face(i, 0.11 * rng.uniform(0.9, 1.2), 0.22 * rng.uniform(0.9, 1.2), 0.02) for i in range(10)]  # a raised rim
    for i in range(10):
        k = (i + 1) % 10
        p.quad(ell[i], ell[k], rim[k], rim[i], "bark~-2", c)
    p.fan(ell, add(c, mul(o, r + 0.008)), "scar", c)
    # snapped boughs: a jagged cap on each end
    for q in [q for q in tree["pieces"] if q["is"] == "bough"]:
        b = tuple(q["to"])
        a = tuple(q["from"])
        d = norm(sub(b, a))
        u, v = frame(d)
        if q["r1"] <= 0:
            continue
        rr = q["r1"]
        jag = [add(b, add(mul(u, math.cos(TAU * i / 6) * rr * rng.uniform(0.6, 1.3)), mul(v, math.sin(TAU * i / 6) * rr * rng.uniform(0.6, 1.3)))) for i in range(6)]
        mid2 = add(b, mul(d, 0.03))
        p.fan(jag, mid2, "scar", add(b, mul(d, -0.1)))
    # bark that still hangs low on the trunk: a few long strips
    for th in (2.0, 3.5, 5.2):
        c0, r0 = at_height(knots, 0.35)
        o = out_of(th)
        t = norm(cross(o, UP))
        top_y = 1.7 + rng.uniform(-0.05, 0.05)
        prev = None
        for k in range(5):
            y = top_y - k * 0.13
            c, r = at_height(knots, y)
            q = add(c, mul(o, r + 0.012 + 0.012 * k))
            w = mul(t, 0.05)
            cur = (add(q, w), sub(q, w))
            if prev:
                p.quad(prev[0], prev[1], cur[1], cur[0], "bark~2", c)
            prev = cur
    # two brackets of fungus, standing out from the trunk like shelves
    for th, y in ((1.9, 1.8), (2.3, 2.35)):
        c, r = at_height(knots, y)
        o = out_of(th)
        t = norm(cross(o, UP))
        base = add(c, mul(o, r * 0.98))
        arc = [add(base, add(mul(o, math.cos(-math.pi / 2 + math.pi * i / 8) * 0.16), mul(t, math.sin(-math.pi / 2 + math.pi * i / 8) * 0.13))) for i in range(9)]
        p.fan(arc, base, "fruit", sub(base, mul(UP, 0.1)))
        underside = [add(x, (0.0, -0.02, 0.0)) for x in arc]
        p.fan(underside, add(base, (0.0, -0.02, 0.0)), "seed", add(base, (0.0, 0.1, 0.0)))
    print("TRIS %s: %d" % (name, len(p.tris)))
    return p


# ----------------------------------------------------------------------------- the log and the stump

def moss(p, rng, axis_of, n_of, s_count, t_count, lo, hi, ragged=1):
    """A blanket of moss over a surface: a grid of faces, the edges ragged, the three steps of leaf by where they lie."""
    grid = []
    for i in range(s_count + 1):
        s = i / s_count
        row = []
        for j in range(t_count + 1):
            wide = (1.35 - 1.05 * s) if ragged > 1 else 1.0  # moss that climbs: broad at the foot, thin where it ends
            th = (lo + hi) * 0.5 + (hi - lo) * (j / t_count - 0.5) * wide * (rng.uniform(0.75, 1.15) if j in (0, t_count) else 1.0)
            c, r, lift = axis_of(s)
            n = n_of(th)
            edge = i in (0, s_count) or j in (0, t_count)  # the border sinks into the bark, so that the edge melts in
            bump = (-0.01 - 0.02 * rng.random()) if edge else 0.012 + 0.045 * (0.5 + 0.5 * math.sin(s * 11.0 + th * 4.0)) * rng.uniform(0.5, 1.0)
            row.append((add(c, mul(n, r + lift + bump)), th, c))
        grid.append(row)
    for i in range(s_count):
        for j in range(t_count):
            a, b = grid[i][j], grid[i + 1][j]
            c2, d2 = grid[i + 1][j + 1], grid[i][j + 1]
            th = (a[1] + d2[1]) / 2.0
            slot = "leaf_low" if th < lo + (hi - lo) * 0.3 else ("leaf" if th < lo + (hi - lo) * 0.7 else "leaf_high")
            p.quad(a[0], b[0], c2[0], d2[0], slot, a[2])


def log(name, seed=81):
    """A fallen trunk, half rotten: ridged bark, a cut end with rings, a broken end, a stub of a bough, moss over the top, a row of
    mushrooms along one side and ferns at its foot."""
    rng = random.Random(seed)
    p = Part(name, seed)
    p.soft = {"scar", "fruit"}  # the bark is faceted, so its ridges show
    pts = [(-1.62, 0.22, 0.0), (-0.6, 0.25, 0.05), (0.4, 0.25, 0.16), (1.55, 0.27, 0.30)]
    radii = [0.26, 0.245, 0.225, 0.19]
    path, rs = leafy.tube(p, pts, radii, "bark", 9, rng, sub_n=3, jitter=0.12, cap0=True, cap1=True, seg_jitter=0.02)

    def axis_of(s):  # along the log: the point, its radius, and how much moss lies on it
        f = s * (len(path) - 1)
        i = min(int(f), len(path) - 2)
        t = f - i
        return lerp(path[i], path[i + 1], t), rs[i] + (rs[i + 1] - rs[i]) * t, 0.0

    def n_of(th):
        return (0.0, math.sin(th), math.cos(th))

    # the cut end with its rings, and the broken one, jagged
    n0 = norm(sub(path[0], path[1]))
    disc(p, add(path[0], mul(n0, 0.004)), n0, rs[0] * 0.85, ["seed~1", "seed~-2"], rng, jag=0.04)  # the annual rings, over the cut face
    end = path[-1]
    n_end = norm(sub(path[-1], path[-2]))
    u, v = frame(n_end)
    jag = [add(end, add(mul(u, math.cos(TAU * i / 9) * rs[-1] * rng.uniform(0.6, 1.15)), mul(v, math.sin(TAU * i / 9) * rs[-1] * rng.uniform(0.6, 1.15)))) for i in range(9)]
    p.fan(jag, add(end, mul(n_end, 0.03)), "seed", sub(end, mul(n_end, 0.1)))
    # a stub of a bough that was lopped, and its cut end
    stub_pts = [(0.3, 0.33, 0.1), (0.45, 0.66, 0.3), (0.6, 1.0, 0.5)]  # a lopped bough, standing up as in the plain drawing
    leafy.tube(p, stub_pts, [0.07, 0.04, 0.02], "bark", 5, rng, sub_n=2, jitter=0.05, cap0=False, cap1=True, seg_jitter=0.0)
    # the moss over the top, and a few tufts standing up in it
    moss(p, rng, axis_of, n_of, 14, 8, 0.45, 2.75, ragged=1)
    for k in range(10):
        s = rng.uniform(0.05, 0.95)
        c, r, _ = axis_of(s)
        th = rng.uniform(1.0, 2.2)
        at = add(c, mul(n_of(th), r + 0.03))
        bud(p, at, UP, 0.05, 0.022, "leaf_high", sides=5)
    # a row of button mushrooms down the side that faces us
    for k in range(5):
        s = 0.18 + k * 0.08
        c, r, _ = axis_of(s)
        base = add(c, mul(n_of(0.15), r * 0.92))
        h = 0.10 + (k % 3) * 0.03
        stem(p, [base, add(base, mul(UP, h * 0.8))], 0.016, 0.012, "heart", sides=5)
        top = add(base, mul(UP, h * 0.8))
        p.ball(add(top, mul(UP, 0.005)), 0.05 + (k % 2) * 0.01, "fruit", seg=5, squash=(1.0, 0.5, 1.0))
    # ferns at the foot of it, lying on the ground: a stalk with leaves along it
    for k in range(3):
        foot = (-0.7 + k * 0.45, 0.0, 0.46 + (k % 2) * 0.08)
        d = norm((math.cos(0.5 * k) * 0.6, 0.9, 0.8 + 0.3 * k))  # rising first, then arching over
        pts_f = bend(foot, d, 0.75, 0.5, 4)
        stem(p, pts_f, 0.010, 0.003, "stem", sides=3)
        for i, at in enumerate(pts_f[1:]):
            for side in (-1.0, 1.0):
                sd = (-d[2] * side, 0.0, d[0] * side)
                lf = norm(add(mul(sd, 0.9), (0.0, 0.3 - 0.05 * i, 0.0)))
                leaf(p, at, lf, 0.18 - 0.02 * i, 0.07, "leaf", droop=0.6, fold=0.15, steps=1)
    print("TRIS %s: %d" % (name, len(p.tris)))
    return p


def stump(name, seed=61):
    """A stump where a tree was cut or broke off: roots that grip the ground, ridged bark, a cut top with rings and a crack, a
    splinter standing where it broke, moss up one side and a few shoots with young leaves."""
    rng = random.Random(seed)
    p = Part(name, seed)
    p.soft = {"scar", "fruit"}  # the bark is faceted, so its ridges show
    pts = [(0.0, -0.2, 0.0), (0.0, 0.2, 0.0), (0.01, 0.62, 0.0)]
    radii = [0.42, 0.37, 0.31]
    leafy.tube(p, pts, radii, "bark", 9, rng, sub_n=2, jitter=0.12, cap0=True, cap1=True, seg_jitter=0.02)
    disc(p, (0.01, 0.626, 0.0), UP, 0.27, ["seed", "stem", "seed~-1"], rng, jag=0.03)  # the rings, over the cut top
    for th in (0.3, 1.5, 2.6, 3.7, 5.0):  # the roots gripping the ground: thin and buried at their ends, thick at the trunk
        o = out_of(th)
        leafy.tube(p, [(o[0] * 0.92, -0.16, o[2] * 0.92), (o[0] * 0.58, -0.02, o[2] * 0.58), (o[0] * 0.24, 0.20, o[2] * 0.24)],
                   [0.06, 0.10, 0.15], "bark", 5, rng, sub_n=2, jitter=0.06, cap0=True, cap1=False, seg_jitter=0.01)
    # a crack across the cut top
    a = (-0.3, 0.628, 0.05)
    b = (0.26, 0.632, -0.1)
    w = mul(norm(cross(sub(b, a), UP)), 0.018)
    p.quad(add(a, w), sub(a, w), sub(b, w), add(b, w), "scar", (0.0, 0.5, 0.0))
    # a splinter left standing where it broke off, and a shorter one beside it
    leafy.twig(p, (0.05, 0.62, 0.05), (0.07, 0.86, 0.0), 0.05, 0.0, "bark", rng)
    leafy.twig(p, (-0.09, 0.62, 0.02), (-0.11, 0.74, 0.07), 0.04, 0.0, "bark", rng)
    # moss up one side
    lo, hi = 0.7, 1.9

    def axis_of(s):
        y = -0.02 + s * 0.5
        r = 0.42 + (0.31 - 0.42) * ((y + 0.2) / 0.82)
        return (0.0, y, 0.0), r, 0.0

    def n_of(th):
        return (math.cos(th), 0.0, math.sin(th))

    moss(p, rng, axis_of, n_of, 10, 8, lo, hi, ragged=2)
    # shoots from the rim, and young leaves at their tips
    for k in range(4):
        th = 0.2 + k * 1.3 + rng.uniform(-0.2, 0.2)
        o = out_of(th)
        base = (o[0] * 0.22, 0.6, o[2] * 0.22)
        tip = (o[0] * (0.28 + 0.05 * rng.random()), 0.72 + 0.08 * rng.random(), o[2] * (0.28 + 0.05 * rng.random()))
        leafy.twig(p, base, tip, 0.022, 0.01, "bark~2", rng)
        for j in range(3):
            d = norm((o[0] * 0.5 + rng.uniform(-0.2, 0.2), 0.7, o[2] * 0.5 + rng.uniform(-0.2, 0.2)))
            leaf(p, add(tip, (0.0, -0.04 * j, 0.0)), d, 0.06 - 0.01 * j, 0.04, "petal", droop=0.5, fold=0.2, steps=2, tip="petal_low")
    print("TRIS %s: %d" % (name, len(p.tris)))
    return p


# ----------------------------------------------------------------------------- what is written

def pieces():
    out = [beech("beech0", 0), beech("beech1", 1), larch("larch0"), poplar("poplar0"), dead("dead0"), log("log0"), stump("stump0")]
    return out
