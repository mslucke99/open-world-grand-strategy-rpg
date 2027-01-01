"""The spruces and the pine that are drawn close to you, written to match what the game measured in data/trees.json.

Each tree keeps the trunk, the tiers (spruce) or cushions (pine), and the places of both, so that the near tree and the far
one swap without a jump. The spruce is a trunk with a leader at the top, and for each tier a closed dark skirt from the tip
down to 0.8 of the tier's width (so that no trunk or sky shows through), with broad feathers of needles laid over it: each
bough is pairs of wide needle blades, longest in the middle, drooping, and one at the tip. The pine is one crooked trunk
with plates of bark and boughs that bend, and for each cushion four flat lumps that fill its room, with tufts of long needles
on their surfaces. Into assets/parts/fine/needled.glb. See README.md here.

Paint slots: `bark` (trunk, boughs, roots), and `leaf_low`, `leaf`, `leaf_high` with steps of them: dark underneath and inside,
light at the tips and at the top (the code's own colours lie between the low and the high one).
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
MAINS = [11, 11, 10, 10, 9, 8, 7, 6]  # boughs of each tier, bottom to top
PAIRS = [7, 7, 7, 6, 6, 6, 5, 5]  # pairs of blades on each bough
SKIRT = 10  # points round the ragged lower edge of a tier's skirt
LUMPS = [((0.0, 0.0, 0.0), (0.62, 0.90, 0.62)),  # the pine's lumps: offsets and radii as fractions of the cushion's size
         ((0.48, 0.05, 0.18), (0.46, 0.80, 0.46)),
         ((-0.42, 0.05, -0.28), (0.46, 0.80, 0.46)),
         ((0.05, 0.00, -0.50), (0.42, 0.75, 0.42))]
TUFTS = 18  # tufts on each lump, five needles to a tuft


def clamp(x, a=0.0, b=1.0):
    return max(a, min(b, x))


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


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


def skirt(p, rnd, tip, at, wide, dark):
    """The closed dark skirt of a tier: from the tip down to 0.8 of its width, its lower edge ragged. About 20 triangles."""
    ring = []
    for i in range(SKIRT):
        a = TAU * i / SKIRT + rnd.uniform(-0.12, 0.12)
        r = 0.72 * wide * rnd.uniform(0.9, 1.04)
        ring.append((math.cos(a) * r, at[1] - 0.25 + rnd.uniform(-0.10, 0.05), math.sin(a) * r))
    body = leaf_slot(0.35 + 0.35 * dark, SPRUCE_C0, SPRUCE_C1)
    cap = (0.0, sum(q[1] for q in ring) / SKIRT, 0.0)
    for i in range(SKIRT):
        a, b = ring[i], ring[(i + 1) % SKIRT]
        p.tri(tip, a, b, body, (0.0, (tip[1] + cap[1]) / 2.0, 0.0))  # the side, from the tip
        p.tri(cap, b, a, "leaf_low", (0.0, cap[1] + 0.4, 0.0))  # the underside is the darkest


def blade_bough(p, rnd, axis, a, at, wide, dark, pairs):
    """One bough of a tier: pairs of wide needle blades along it, longest in the middle, and one at its tip."""
    T, H = [0.0, 0.6, 1.0], [0.30, -0.05, 0.05]  # the root is inside the skirt; it droops, then lifts a little at the tip
    H = [h + rnd.uniform(-0.03, 0.03) for h in H]
    rho = lambda t: 0.08 + (0.92 * wide - 0.08) * t  # out to the tier's width, less what the blades add
    c = axis(at[1] + H[0])
    cx, cz = c[0], c[2]

    def P(t):
        r = rho(t)
        return (cx + math.cos(a) * r, at[1] + piecewise(t, T, H), cz + math.sin(a) * r)

    side = (-math.sin(a), 0.0, math.cos(a))
    t0, t1 = 0.12, 0.96
    spacing = (t1 - t0) * (rho(1.0) - rho(0.0)) / pairs
    w = max(0.10, 1.05 * spacing)  # a base as wide as the gap to the next pair, so that no sky shows between them
    for k in range(pairs):
        u = (k + 0.5) / pairs
        t = t0 + (t1 - t0) * u
        q = P(t)
        tg = norm(sub(P(min(t + 0.01, 1.0)), P(max(t - 0.01, 0.0))))
        for sg in (-1.0, 1.0):
            d = norm(add(add(mul(side, sg * 0.6), mul(tg, 0.7)), (0.0, -0.45, 0.0)))  # sideways, outward, and drooping past the skirt
            L = 0.38 * wide * math.sin(math.pi * u) ** 0.6 * rnd.uniform(0.9, 1.1)  # longest in the middle
            ts = 0.46 + 0.42 * dark + 0.12 * u + rnd.uniform(-0.04, 0.04) - (0.07 if d[1] < -0.3 else 0.0)
            p.tri(sub(q, mul(tg, w / 2)), add(q, mul(tg, w / 2)), add(q, mul(d, L)),
                  leaf_slot(ts, SPRUCE_C0, SPRUCE_C1), (q[0], q[1] - 0.8, q[2]))
    e = P(1.0)
    tg = norm(sub(P(1.0), P(0.98)))
    tip_d = norm(add(tg, (0.0, -0.15, 0.0)))
    p.tri(sub(e, mul(tg, w / 2)), add(e, mul(tg, w / 2)), add(e, mul(tip_d, 0.14 * wide)),
          leaf_slot(0.75 + 0.2 * dark, SPRUCE_C0, SPRUCE_C1), (e[0], e[1] - 0.8, e[2]))  # the blade at the tip is the lightest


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
    tube(p, [top, lerp(top, tip_top, 0.5), tip_top], [0.07, 0.035, 0.006], 5, "leaf_high")  # the slim green leading shoot

    for ti, tier in enumerate(tiers):
        at, wide, spin, dark, tip = tier["at"], tier["wide"], tier["spin"], tier["dark"], tier["tip"]
        skirt(p, rnd, tip, at, wide, dark)
        n = MAINS[ti]
        for j in range(n):
            a = spin + TAU * j / n + rnd.uniform(-0.04, 0.04)
            blade_bough(p, rnd, axis, a, at, wide, dark, PAIRS[ti])
    return p


def pine_lump(p, rnd, c, r):
    """One flat lump of a cushion, flatter underneath."""
    R, S = 4, 10
    ring = []
    for j in range(R + 1):
        th = math.pi * j / R
        down = 0.75 if math.cos(th) < 0 else 1.0
        row = []
        for i in range(S):
            ph = TAU * i / S
            k = 1.0 if j in (0, R) else rnd.uniform(0.92, 1.06)  # the poles stay single points
            row.append((c[0] + math.sin(th) * math.cos(ph) * r[0] * k,
                        c[1] + math.cos(th) * r[1] * k * down,
                        c[2] + math.sin(th) * math.sin(ph) * r[2] * k))
        ring.append(row)
    for j in range(R):
        for i in range(S):
            i2 = (i + 1) % S
            a, b, e, f = ring[j][i], ring[j][i2], ring[j + 1][i2], ring[j + 1][i]
            y = (a[1] + e[1]) / 2.0
            t = 0.2 + 0.6 * clamp((y - c[1] + 0.75 * r[1]) / (1.75 * r[1]))
            p.quad(a, b, e, f, leaf_slot(t + rnd.uniform(-0.05, 0.05), PINE_C0, PINE_C1), c)


def pine_tufts(p, rnd, c, r, n):
    """Tufts on the surface of a lump: the base 4.5 cm inside it, the tips 8 to 20 cm outside, needles 0.3 to 0.45 m long."""
    for i in range(n):
        y = 1.0 - 2.0 * (i + 0.5) / n
        rr = math.sqrt(max(0.0, 1.0 - y * y))
        ph = i * 2.39996323 + rnd.uniform(0.0, 0.5)  # golden angle: spread over the lump
        down = 0.75 if y < 0 else 1.0
        sp = (c[0] + rr * math.cos(ph) * r[0], c[1] + y * r[1] * down, c[2] + rr * math.sin(ph) * r[2])
        nrm = norm((rr * math.cos(ph) / r[0], y / (r[1] * down), rr * math.sin(ph) / r[2]))
        for _ in range(5):
            tv = norm(cross(nrm, (rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1))))
            dr = norm(add(mul(nrm, 0.75), mul(tv, rnd.uniform(-0.6, 0.6))))  # mostly out, sideways a little
            dn = max(dot(dr, nrm), 0.3)
            out = rnd.uniform(0.08, 0.20)
            L = clamp((out + 0.045) / dn, 0.30, 0.45)
            base = sub(sp, mul(nrm, 0.045))
            tip = add(base, mul(dr, L))
            across = mul(frame(dr)[0], 0.02)
            slot = leaf_slot(0.35 + 0.35 * dr[1] + rnd.uniform(-0.08, 0.08), PINE_C0, PINE_C1)
            p.tri(sub(base, across), add(base, across), tip, slot, c)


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
            for off, rad in LUMPS:
                lc = (c[0] + off[0] * s[0], c[1] + off[1] * s[1], c[2] + off[2] * s[2])
                lr = (rad[0] * s[0], rad[1] * s[1], rad[2] * s[2])
                pine_lump(p, rnd, lc, lr)
                pine_tufts(p, rnd, lc, lr, TUFTS)
    return p


def pieces():
    with open(DATA, encoding="utf-8") as f:
        trees = json.load(f)
    return [spruce("spruce0", trees["spruce0"], 41), spruce("spruce1", trees["spruce1"], 42), pine("pine0", trees["pine0"], 43)]
