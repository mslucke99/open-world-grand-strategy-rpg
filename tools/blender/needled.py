"""The spruces and the pine that are drawn close to you, written to match what the game measured in data/trees.json.

Each tree keeps the trunk, the tiers (spruce) or cushions (pine), and the places of both, so that the near tree and the far
one swap without a jump. The spruce is a trunk with a leader at the top and tiers of boughs, each tier turned against the one
below; every bough is a thin woody rib with flat sprays of needles along both sides, and filler boughs between them near the
trunk. The pine is one crooked trunk with plates of bark, boughs that bend, and for each cushion a lumpy core with tufts of
long needles. Into assets/parts/fine/needled.glb. See README.md here.

Paint slots: `bark` (trunk, ribs, boughs, roots), and `leaf_low`, `leaf`, `leaf_high` with steps of them, dark underneath and
inside, light at the tips and at the top (the code's own colours lie between the low and the high one).
"""
import json
import math
import os
import random

from kit import Part, add, sub, mul, cross, norm, lerp, spline

DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "data", "trees.json")
TAU = math.tau
SPRUCE_C0, SPRUCE_C1 = (0.10, 0.20, 0.15), (0.24, 0.40, 0.25)  # the code's leaf_low and leaf_high for the spruce
PINE_C0, PINE_C1 = (0.15, 0.25, 0.16), (0.34, 0.46, 0.27)  # and for the pine
MAINS = [10, 10, 9, 9, 8, 7, 6, 5]  # main boughs of each tier, bottom to top
SPRAYS = [15, 14, 13, 12, 10, 9, 8, 7]  # sprays a side on each main bough
FILLERS = [6, 6, 6, 6, 5, 5, 5, 5]  # the shorter boughs between the main ones
FILLER_SPRAYS = 5  # a side, on each of those
INNER = 22  # sprays a tier that come straight from the trunk
CUSHION_TUFTS = 140


def clamp(x, a=0.0, b=1.0):
    return max(a, min(b, x))


def piecewise(t, xs, ys):
    for i in range(len(xs) - 1):
        if t <= xs[i + 1]:
            k = (t - xs[i]) / (xs[i + 1] - xs[i])
            return ys[i] + (ys[i + 1] - ys[i]) * k
    return ys[-1]


def frame(d):
    """Two directions across d, so that a ring can be laid round it."""
    ref = (1.0, 0.0, 0.0) if abs(d[1]) > 0.9 else (0.0, 1.0, 0.0)
    u = norm(cross(d, ref))
    return u, cross(d, u)


def leaf_slot(t, c0, c1):
    """The leaf paint at t (0 is the code's darkest, 1 its lightest), as the nearest step of leaf or leaf_high."""
    t = clamp(t)
    want = c0[1] + (c1[1] - c0[1]) * t  # the green sets the step; the paint keeps its own hue
    mid = (c0[1] + c1[1]) / 2.0
    if want <= mid:
        base, ratio = "leaf", want / mid
    else:
        base, ratio = "leaf_high", want / c1[1]
    step = int(clamp(round((ratio - 1.0) / 0.03), -30, 0))
    return base if step == 0 else "%s~%d" % (base, step)


def tube(p, pts, rads, sides, slot):
    """Rings of `sides` round each point, joined into faces; slot is a name or a function of (segment, side)."""
    n = len(pts)
    rings = []
    for i in range(n):
        u, v = frame(norm(sub(pts[min(i + 1, n - 1)], pts[max(i - 1, 0)])))
        rings.append([add(pts[i], add(mul(u, math.cos(TAU * k / sides) * rads[i]), mul(v, math.sin(TAU * k / sides) * rads[i])))
                      for k in range(sides)])
    for j in range(1, n):
        inside = lerp(pts[j - 1], pts[j], 0.5)
        for k in range(sides):
            k2 = (k + 1) % sides
            s = slot(j - 1, k) if callable(slot) else slot
            p.quad(rings[j - 1][k], rings[j - 1][k2], rings[j][k2], rings[j][k], s, inside)
    return rings


def spruce_bough(p, rnd, axis, a, at, wide, dark, main, m, lmax):
    """One bough of a tier: a rib from the trunk out and down, and m sprays a side along it."""
    if main:
        T, H = [0.0, 0.5, 0.85, 1.0], [0.62, 0.05, -0.30, -0.18]
        rho = lambda t: 0.05 + (0.98 * wide - 0.05) * t
        t0, t1 = 0.12, 0.97
    else:
        T, H = [0.0, 0.5, 1.0], [1.1, 0.9, 0.7]
        rho = lambda t: 0.05 + 0.55 * wide * t
        t0, t1 = 0.10, 1.0
    H = [h + rnd.uniform(-0.03, 0.03) for h in H]
    c = axis(at[1] + H[0])
    cx, cz = c[0], c[2]

    def P(t):
        r = rho(t)
        return (cx + math.cos(a) * r, at[1] + piecewise(t, T, H), cz + math.sin(a) * r)

    tube(p, [P(t) for t in T], [0.024 * (1.0 - 0.75 * t) + 0.004 for t in T], 3, "bark")
    side = (-math.sin(a), 0.0, math.cos(a))
    w = 1.6 * (rho(t1) - rho(t0)) / m  # a base wider than the gap, so that the sprays close up into a skirt
    for k in range(m):
        u = (k + 0.5) / m
        t = t0 + (t1 - t0) * u
        q = P(t)
        tg = norm(sub(P(min(t + 0.01, 1.0)), P(max(t - 0.01, 0.0))))
        for sg in (-1.0, 1.0):
            d = norm(add(add(mul(side, sg * 0.95), mul(tg, 0.45)), (0.0, -0.50, 0.0)))  # sideways, forward, and hanging
            L = lmax * math.sin(math.pi * u) ** 0.7 * rnd.uniform(0.85, 1.15)  # longest in the middle of the bough
            ts = 0.34 + 0.50 * dark + 0.10 * rnd.random() + 0.12 * u - (0.07 if d[1] < -0.3 else 0.0)
            p.tri(sub(q, mul(tg, w / 2)), add(q, mul(tg, w / 2)), add(q, mul(d, L)),
                  leaf_slot(ts, SPRUCE_C0, SPRUCE_C1), (q[0], q[1] - 0.8, q[2]))


def spruce(name, tree, seed):
    rnd = random.Random(seed)
    p = Part(name, seed)
    p.soft = {"bark"}
    trunk = [q for q in tree["pieces"] if q["is"] == "bough"][0]  # the spruce's trunk is filed as a bough
    tiers = sorted((q for q in tree["pieces"] if q["is"] == "tier"), key=lambda q: q["at"][1])
    base, top, tip_top = trunk["from"], trunk["to"], tiers[-1]["tip"]

    def axis(h):  # the trunk, and past its top the leader that runs up to the last tier
        if h <= top[1]:
            return lerp(base, top, (h - base[1]) / (top[1] - base[1]))
        return lerp(top, tip_top, clamp((h - top[1]) / (tip_top[1] - top[1])))

    bark_of = {}

    def bark(j, k):  # plates of bark: a patch keeps one step
        key = (j, k // 2)
        if key not in bark_of:
            bark_of[key] = rnd.choice(["bark~-2", "bark~-1", "bark", "bark", "bark~1"])
        return bark_of[key]

    n_tr = 4
    tube(p, [lerp(base, top, k / n_tr) for k in range(n_tr + 1)],
         [trunk["r0"] + (trunk["r1"] - trunk["r0"]) * k / n_tr for k in range(n_tr + 1)], 9, bark)
    tube(p, [top, lerp(top, tip_top, 0.5), tip_top], [0.07, 0.035, 0.006], 5, "bark")  # the slim leading shoot

    for ti, tier in enumerate(tiers):
        at, wide, spin, dark = tier["at"], tier["wide"], tier["spin"], tier["dark"]
        n = MAINS[ti]
        gap = TAU * (0.5 * wide) / n  # the gap between boughs, half way out
        lmax = 0.7 * gap  # sprays reach most of the way across it
        for j in range(n):
            a = spin + TAU * j / n + rnd.uniform(-0.04, 0.04)
            spruce_bough(p, rnd, axis, a, at, wide, dark, True, SPRAYS[ti], lmax)
        nf = FILLERS[ti]
        for j in range(nf):
            a = spin + TAU * (j + 0.5) / nf + rnd.uniform(-0.05, 0.05)
            spruce_bough(p, rnd, axis, a, at, wide, dark, False, FILLER_SPRAYS, 0.6 * lmax)
        for j in range(INNER):  # sprays straight from the trunk, so that no bare wood shows through a tier
            a = spin + TAU * (j + rnd.random()) / INNER
            h = at[1] + 0.2 + 1.0 * rnd.random()
            c = axis(h)
            b = (c[0] + math.cos(a) * 0.04, h, c[2] + math.sin(a) * 0.04)
            d = norm((math.cos(a), -0.25, math.sin(a)))
            L = wide * (0.45 + 0.2 * rnd.random())
            across = mul(cross(d, (0.0, 1.0, 0.0)), 0.05)
            ts = 0.28 + 0.40 * dark + 0.10 * rnd.random()
            p.tri(sub(b, across), add(b, across), add(b, mul(d, L)), leaf_slot(ts, SPRUCE_C0, SPRUCE_C1), (c[0], h - 0.8, c[2]))
    return p


def pine_core(p, rnd, c, s):
    """The lumpy heart of a cushion, 0.7 of its size, dark underneath."""
    R, S = 4, 10
    ring = []
    for j in range(R + 1):
        th = math.pi * j / R
        row = []
        for i in range(S):
            ph = TAU * i / S
            k = 1.0 if j in (0, R) else rnd.uniform(0.9, 1.08)  # the poles stay single points
            row.append((c[0] + math.sin(th) * math.cos(ph) * 0.7 * s[0] * k,
                        c[1] + math.cos(th) * 0.7 * s[1] * k,
                        c[2] + math.sin(th) * math.sin(ph) * 0.7 * s[2] * k))
        ring.append(row)
    for j in range(R):
        for i in range(S):
            i2 = (i + 1) % S
            a, b, e, f = ring[j][i], ring[j][i2], ring[j + 1][i2], ring[j + 1][i]
            y = (a[1] + e[1]) / 2.0
            t = 0.2 + 0.6 * clamp((y - c[1] + 0.7 * s[1]) / (1.4 * s[1]))
            p.quad(a, b, e, f, leaf_slot(t + rnd.uniform(-0.05, 0.05), PINE_C0, PINE_C1), c)


def pine_tufts(p, rnd, c, s, n):
    """Tufts of long needles from the core, bristling up and out, some of the rim drooping."""
    for i in range(n):
        y = 1.0 - 2.0 * (i + 0.5) / n
        rr = math.sqrt(max(0.0, 1.0 - y * y))
        ph = i * 2.39996323 + 0.5  # golden angle: spread evenly over the ball
        nn = norm((rr * math.cos(ph) / s[0], y / s[1], rr * math.sin(ph) / s[2]))  # the normal of the cushion there
        if abs(nn[1]) < 0.35 and rnd.random() < 0.4:
            dd = add(nn, (0.0, -0.3, 0.0))
        else:
            dd = add(nn, (0.0, 0.45, 0.0))
        b = (c[0] + rr * math.cos(ph) * 0.68 * s[0], c[1] + y * 0.68 * s[1], c[2] + rr * math.sin(ph) * 0.68 * s[2])
        for _ in range(4):
            dq = norm(add(dd, (rnd.uniform(-0.4, 0.4), rnd.uniform(-0.2, 0.2), rnd.uniform(-0.4, 0.4))))
            tip = add(b, mul(dq, 0.31 * rnd.uniform(0.85, 1.15)))  # a needle 0.25 to 0.35 m long
            across = mul(frame(dq)[0], 0.02)  # 4 cm across at its foot
            p.tri(sub(b, across), add(b, across), tip, leaf_slot(0.5 + 0.35 * dq[1] + rnd.uniform(-0.08, 0.08), PINE_C0, PINE_C1), c)


def axis_at(path, h):
    for i in range(len(path) - 1):
        if path[i][1] <= h <= path[i + 1][1]:
            return lerp(path[i], path[i + 1], (h - path[i][1]) / (path[i + 1][1] - path[i][1]))
    return path[-1] if h > path[-1][1] else path[0]


def bezier(a, b, c, t):
    return add(add(mul(a, (1 - t) ** 2), mul(b, 2 * (1 - t) * t)), mul(c, t * t))


def pine(name, tree, seed):
    rnd = random.Random(seed)
    p = Part(name, seed)
    p.soft = {"bark", "leaf", "leaf_high", "leaf_low"}
    pieces = tree["pieces"]
    tr = [q for q in pieces if q["is"] == "trunk"]
    knots = [tr[0]["from"]] + [q["to"] for q in tr]
    radii = [tr[0]["r0"]] + [q["r1"] for q in tr]
    smooth = spline([(x, y, z, r) for (x, y, z), r in zip(knots, radii)], cuts=2)
    path = [q[:3] for q in smooth]
    rads = [q[3] for q in smooth]
    rads[-1] = 0.05  # it closes at the top, inside the crown

    plates = {}

    def bark(j, k):  # plates of bark, each a patch with its own step
        key = (j // 2, k // 2)
        if key not in plates:
            plates[key] = rnd.choice(["bark~-3", "bark~-2", "bark~-1", "bark", "bark", "bark~1", "bark~2"])
        return plates[key]

    rings = tube(p, path, rads, 9, bark)
    p.fan(rings[-1], path[-1], "bark", (path[-1][0], path[-1][1] - 0.3, path[-1][2]))

    for q in pieces:
        if q["is"] == "root":
            mid = lerp(q["from"], q["to"], 0.5)
            tube(p, [q["from"], mid, q["to"]], [q["r0"], (q["r0"] + q["r1"]) / 2, q["r1"]], 5, "bark~-2")
    for q in pieces:
        if q["is"] != "bough":
            continue
        s = axis_at(path, q["from"][1] - 0.05)  # starts on the trunk axis, just below where it is given
        e = q["to"]
        ctrl = add(lerp(s, e, 0.4), (0.0, 0.18, 0.0))  # it bends up first
        pts = [bezier(s, ctrl, e, t) for t in (0.0, 1 / 3, 2 / 3, 1.0)]
        tube(p, pts, [q["r0"] + (q["r1"] - q["r0"]) * k / 3 for k in range(4)], 5,
             "bark~-7" if e[1] < 4.0 else "bark~-1")  # the bare stub is darker

    for q in pieces:
        if q["is"] == "leaves":
            c, s = q["at"], q["size"]
            pine_core(p, rnd, c, s)
            pine_tufts(p, rnd, c, s, CUSHION_TUFTS)
    return p


def pieces():
    with open(DATA, encoding="utf-8") as f:
        trees = json.load(f)
    return [spruce("spruce0", trees["spruce0"], 41), spruce("spruce1", trees["spruce1"], 42), pine("pine0", trees["pine0"], 43)]
