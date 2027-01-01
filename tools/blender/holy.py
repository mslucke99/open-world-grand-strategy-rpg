"""The holy things: a robed figure at a wayside shrine, the offering bowl beside it, one vertebra of the great back, and the
great skull at its head. Written to match src/gfx/marvels.gd figure(), offering(), vertebra() and great_skull(); every size and
position is the code's. The origin of each is the point the hook places it at. Into assets/parts/fine/holy.glb.

The figure and the skull face +z, as the code does. Paint slots: stone (the figure), bone (the bones), glaze and its steps (the
bowl), dye and straw (the fruit and the flowers, painted by the hook), ink (the dark holes). See README.md here.
"""
import math
import random

from kit import Part, spline, add, sub, mul, cross, norm, lerp

TAU = math.tau
FOLDS = 12  # pleats round the robe


def _ring(c, u, v, ru, rv, n):
    return [add(c, add(mul(u, math.cos(TAU * i / n) * ru), mul(v, math.sin(TAU * i / n) * rv))) for i in range(n)]


def _frame(t):
    ref = (0.0, 0.0, 1.0) if abs(t[2]) < 0.9 else (1.0, 0.0, 0.0)
    u = norm(cross(t, ref))
    return u, norm(cross(t, u))


def sweep(p, path, radii, slot, n=8):
    """A tube along a path, radii (across, along) at each point. The path is inside it."""
    rings = []
    for i, c in enumerate(path):
        t = norm(sub(path[min(i + 1, len(path) - 1)], path[max(i - 1, 0)]))
        u, v = _frame(t)
        rings.append(_ring(c, u, v, radii[i][0], radii[i][1], n))
    for j in range(1, len(path)):
        mid = lerp(path[j - 1], path[j], 0.5)
        a, b = rings[j - 1], rings[j]
        for i in range(n):
            k = (i + 1) % n
            p.quad(a[i], a[k], b[k], b[i], slot, mid)
    p.fan(rings[0], path[0], slot, lerp(path[0], path[1], 0.2))
    p.fan(rings[-1], path[-1], slot, lerp(path[-1], path[-2], 0.2))


def blob(p, c, r, slot, nseg=10, nrow=4):
    """An ellipsoid about c, radii r: the middle is inside it."""
    rings = []
    for j in range(1, nrow):
        th = math.pi * j / nrow
        rings.append([(c[0] + r[0] * math.sin(th) * math.cos(TAU * i / nseg), c[1] + r[1] * math.cos(th),
                       c[2] + r[2] * math.sin(th) * math.sin(TAU * i / nseg)) for i in range(nseg)])
    p.fan(rings[0], (c[0], c[1] + r[1], c[2]), slot, c)
    p.fan(rings[-1], (c[0], c[1] - r[1], c[2]), slot, c)
    for j in range(1, len(rings)):
        a, b = rings[j - 1], rings[j]
        for i in range(nseg):
            k = (i + 1) % nseg
            p.quad(a[i], a[k], b[k], b[i], slot, c)


def lathe(p, rings, slot_of, inside_of):
    """Bands joining rings of points, one ring after another."""
    for j in range(1, len(rings)):
        a, b = rings[j - 1], rings[j]
        n = len(a)
        for i in range(n):
            k = (i + 1) % n
            p.quad(a[i], a[k], b[k], b[i], slot_of(j, i), inside_of(j))


def _interp(vals, t):
    idx = t * (len(vals) - 1)
    i = int(min(idx, len(vals) - 2))
    f = idx - i
    return vals[i] * (1 - f) + vals[i + 1] * f


# ---------------------------------------------------------------- the figure

def _robe(y, rx, rz, amp, n):
    out = []
    for i in range(n):
        a = TAU * i / n
        k = 0.5 + 0.5 * math.cos(FOLDS * a)
        f = 1.0 - amp * k * k  # a pleat: deep where k is 1, narrow
        out.append((rx * f * math.cos(a), y, rz * f * math.sin(a)))
    return out


def figure_part():
    p = Part("figure", seed=1)
    p.soft |= {"stone"}
    n = 40
    # the robe: from the steps up to the shoulders, wider at the hem
    rows = [(0.46, 0.66, 0.61, 0.10), (0.56, 0.62, 0.58, 0.09), (0.75, 0.58, 0.54, 0.08), (0.98, 0.54, 0.50, 0.07),
            (1.20, 0.49, 0.46, 0.06), (1.46, 0.45, 0.42, 0.05), (1.70, 0.42, 0.39, 0.04), (1.92, 0.40, 0.38, 0.03),
            (2.02, 0.42, 0.40, 0.02), (2.12, 0.40, 0.38, 0.0), (2.20, 0.33, 0.31, 0.0), (2.28, 0.24, 0.24, 0.0)]
    rings = [_robe(y, rx, rz, amp, n) for y, rx, rz, amp in rows]

    def robe_slot(j, i):
        k = 0.5 + 0.5 * math.cos(FOLDS * TAU * (i + 0.5) / n)
        return "stone~-1" if k > 0.75 else ("stone~1" if k < 0.25 else "stone")

    lathe(p, rings, robe_slot, lambda j: (0.0, (rows[j - 1][0] + rows[j][0]) / 2, 0.0))
    p.fan(rings[0], (0.0, 0.46, 0.0), "stone", (0.0, 0.52, 0.0))
    p.fan(rings[-1], (0.0, 2.28, 0.0), "stone", (0.0, 2.20, 0.0))

    # the girdle, a band proud of the robe
    belt = [(1.13, 0.52, 0.49), (1.18, 0.525, 0.495), (1.25, 0.525, 0.495), (1.30, 0.52, 0.49)]
    brings = [_robe(y, rx, rz, 0.0, n) for y, rx, rz in belt]
    lathe(p, brings, lambda j, i: "stone~-2", lambda j: (0.0, (belt[j - 1][0] + belt[j][0]) / 2, 0.0))
    p.fan(brings[0], (0.0, 1.13, 0.0), "stone~-2", (0.0, 1.18, 0.0))
    p.fan(brings[-1], (0.0, 1.30, 0.0), "stone~-2", (0.0, 1.25, 0.0))

    # the sash, hanging from the girdle to the hem at the front
    p.box((0.0, 0.86, 0.49), (0.11, 0.76, 0.05), "stone~-1", chamfer=0.01)

    # the hood: its front opening is the shadowed ink, and a pale face sits in it
    hood = [(2.14, 0.33, 0.31), (2.20, 0.31, 0.29), (2.30, 0.28, 0.27), (2.42, 0.29, 0.28), (2.54, 0.25, 0.24),
            (2.63, 0.17, 0.16), (2.70, 0.07, 0.07)]
    hr = [_robe(y, rx, rz, 0.0, 32) for y, rx, rz in hood]
    lathe(p, hr, lambda j, i: "stone~1", lambda j: (0.0, (hood[j - 1][0] + hood[j][0]) / 2, 0.0))
    p.fan(hr[0], (0.0, 2.14, 0.0), "stone~1", (0.0, 2.20, 0.0))
    p.fan(hr[-1], (0.0, 2.70, 0.0), "stone~1", (0.0, 2.63, 0.0))
    blob(p, (0.0, 2.42, 0.24), (0.15, 0.17, 0.08), "ink", nseg=12, nrow=5)
    blob(p, (0.0, 2.41, 0.25), (0.10, 0.12, 0.09), "stone~-1", nseg=12, nrow=5)
    for s in (-1, 1):
        blob(p, (s * 0.045, 2.46, 0.335), (0.02, 0.02, 0.02), "ink", nseg=6, nrow=3)

    # the arms, raised to hold the light: the upper arm, the forearm, a wide sleeve falling from the elbow, a cupped hand
    for s in (-1, 1):
        sweep(p, [(s * 0.38, 2.20, 0.0), (s * 0.42, 2.62, 0.05)], [(0.12, 0.12), (0.10, 0.10)], "stone", n=12)
        sweep(p, [(s * 0.42, 2.62, 0.05), (s * 0.24, 3.00, 0.12)], [(0.10, 0.10), (0.075, 0.07)], "stone~1", n=12)
        sweep(p, [(s * 0.42, 2.58, 0.04), (s * 0.47, 2.28, -0.02), (s * 0.48, 1.98, -0.10)],
              [(0.11, 0.11), (0.15, 0.14), (0.22, 0.20)], "stone~-1", n=16)
        blob(p, (s * 0.20, 3.05, 0.11), (0.085, 0.05, 0.095), "stone", nseg=10, nrow=4)
    return p


# ---------------------------------------------------------------- the offering

def offering_part():
    p = Part("offering", seed=2)
    p.soft |= {"glaze"}
    n = 16
    # the bowl, as (radius, height) round its outline, solid on the left as it goes: foot, outside, rim, inside, floor
    prof = [(0.0, 0.0), (0.08, 0.0), (0.10, 0.008), (0.105, 0.02), (0.10, 0.032), (0.07, 0.038), (0.10, 0.05),
            (0.135, 0.07), (0.18, 0.095), (0.22, 0.118), (0.238, 0.132), (0.246, 0.14), (0.222, 0.14), (0.222, 0.128),
            (0.20, 0.095), (0.155, 0.07), (0.11, 0.058), (0.0, 0.052)]

    def ring(r, y):
        return [(r * math.cos(TAU * i / n), y, r * math.sin(TAU * i / n)) for i in range(n)]

    def slot(idx):
        if idx <= 9 or idx == 0: return "glaze"
        if idx in (10, 11): return "glaze~1"
        if idx == 16: return "glaze~-1"
        return "glaze~-2"

    for idx in range(len(prof)):
        P, Q = prof[idx], prof[(idx + 1) % len(prof)]
        if P[0] == 0 and Q[0] == 0:
            continue
        dr, dy = Q[0] - P[0], Q[1] - P[1]
        L = math.hypot(dr, dy)
        lr, ly = -dy / L, dr / L  # the solid is on this side
        a, b = ring(P[0], P[1]), ring(Q[0], Q[1])
        mr, my = (P[0] + Q[0]) / 2 + lr * 0.02, (P[1] + Q[1]) / 2 + ly * 0.02
        for i in range(n):
            k = (i + 1) % n
            am = TAU * (i + 0.5) / n
            p.quad(a[i], a[k], b[k], b[i], slot(idx), (mr * math.cos(am), my, mr * math.sin(am)))
    # fruit heaped in the bowl, and a few flowers on top
    for c, r in [((0.0, 0.115, 0.0), 0.08), ((0.09, 0.11, 0.03), 0.075), ((-0.07, 0.11, 0.07), 0.07),
                 ((-0.05, 0.11, -0.09), 0.075), ((0.07, 0.11, -0.08), 0.07)]:
        blob(p, c, (r, r, r), "dye", nseg=8, nrow=4)
    for c, r in [((0.02, 0.17, 0.02), 0.045), ((-0.06, 0.16, -0.02), 0.045), ((0.10, 0.13, -0.03), 0.04)]:
        blob(p, c, (r, r, r), "straw", nseg=6, nrow=3)
    return p


# ---------------------------------------------------------------- one vertebra

def vertebra_part():
    p = Part("vertebra", seed=3)
    p.soft |= {"bone"}
    n = 18
    # the body: round about the back's length (z), waisted, with flared rims
    body = [(-1.05, 0.80, 0.68), (-0.95, 0.98, 0.83), (-0.75, 0.86, 0.73), (-0.40, 0.74, 0.63), (0.0, 0.70, 0.60),
            (0.40, 0.74, 0.63), (0.75, 0.86, 0.73), (0.95, 0.98, 0.83), (1.05, 0.80, 0.68)]
    rings = [[(rx * math.cos(TAU * i / n), ry * math.sin(TAU * i / n), z) for i in range(n)] for z, rx, ry in body]
    lathe(p, rings, lambda j, i: "bone", lambda j: (0.0, 0.0, (body[j - 1][0] + body[j][0]) / 2))
    p.fan(rings[0], (0.0, 0.0, -1.05), "bone", (0.0, 0.0, -0.9))
    p.fan(rings[-1], (0.0, 0.0, 1.05), "bone", (0.0, 0.0, 0.9))
    # the hollow arch over it, from one side to the other
    arch = [(-0.80, 0.05, 0.0)]
    for deg in (180, 150, 120, 90, 60, 30, 0):
        t = math.radians(deg)
        arch.append((0.74 * math.cos(t), 0.62 + 0.74 * math.sin(t), 0.0))
    arch.append((0.80, 0.05, 0.0))
    sweep(p, arch, [(0.18, 0.26)] * len(arch), "bone~-2", n=8)
    # the spine, leaning back to the tail, thick at the tip
    spine = [(0.0, 0.45, 0.30), (0.0, 1.25, 0.02), (0.0, 1.85, -0.18), (0.0, 2.14, -0.33)]
    sweep(p, spine, [(0.15, 0.36), (0.16, 0.38), (0.18, 0.40), (0.26, 0.46)], "bone~-2", n=8)
    # two short wings at the sides
    for s in (-1, 1):
        wing = [(s * 0.50, 0.18, 0.0), (s * 0.92, 0.36, -0.12), (s * 1.08, 0.42, -0.22)]
        sweep(p, wing, [(0.20, 0.24), (0.12, 0.22), (0.05, 0.14)], "bone", n=8)
    return p


# ---------------------------------------------------------------- the great skull

# the cross-sections, from the back of the skull to the end of the snout: z, half width, half height, centre height
SECT = [(-4.0, 2.0, 2.3, 3.6), (-3.2, 2.9, 2.9, 3.6), (-2.4, 3.4, 3.1, 3.5), (-1.6, 3.6, 3.2, 3.4), (-0.8, 3.6, 3.2, 3.3),
        (0.0, 3.5, 3.1, 3.2), (0.7, 3.3, 2.8, 3.1), (1.2, 3.1, 2.6, 3.0), (1.6, 3.0, 2.5, 2.9), (2.0, 2.9, 2.4, 2.9),
        (2.4, 2.7, 2.3, 2.8), (2.8, 2.5, 2.2, 2.7), (3.3, 2.3, 2.0, 2.6), (3.9, 2.2, 1.9, 2.5), (4.7, 2.0, 1.8, 2.4),
        (5.7, 1.8, 1.6, 2.3), (6.9, 1.6, 1.45, 2.3), (8.1, 1.35, 1.25, 2.3), (9.0, 1.0, 1.0, 2.3), (9.6, 0.35, 0.35, 2.3)]
SOCKET_R, SOCKET_DEPTH = 1.15, 0.85
EXP = 2.0 / 2.6  # the outline is a little squarer than round


def _sg(v):
    return 1.0 if v >= 0 else -1.0


def _disp(P, cy):
    """The sculpting: sockets sunk in, a brow over each, a sagittal crest, all pushed along the outline."""
    x, y, z = P
    out = inn = 0.0
    for s in (-1, 1):
        if x * s <= 0.0:
            continue
        d = math.dist(P, (s * 2.75, 3.6, 2.2))
        if d < SOCKET_R:
            inn += SOCKET_DEPTH * (1 - (d / SOCKET_R) ** 2) ** 2
        brow_side = min(1.0, max(0.0, (abs(x) - 1.5) / 0.5))
        out += 0.40 * math.exp(-((y - 4.75) / 0.45) ** 2) * math.exp(-((z - 2.2) / 0.9) ** 2) * brow_side
    if abs(x) < 1.2 and y > cy:
        ramp = min(1.0, max(0.0, (2.0 - z) / 1.5)) * min(1.0, max(0.0, (z + 4.0) / 1.0))
        out += 0.35 * math.exp(-(x / 0.4) ** 2) * ramp
    n = norm((x, y - cy, 0.0))
    return add(P, mul(n, out - inn))


def _section(z):
    for a, b in zip(SECT, SECT[1:]):
        if a[0] <= z <= b[0]:
            f = (z - a[0]) / (b[0] - a[0])
            return tuple(a[i] * (1 - f) + b[i] * f for i in (1, 2, 3))
    return SECT[-1][1:]


def _bottom(z):
    w, hh, cy = _section(z)
    return cy - hh


def _skull_slot(c, rng):
    x, y, z = c
    for s in (-1, 1):
        if x * s > 0 and math.dist(c, (s * 2.75, 3.6, 2.2)) < 0.95:
            return "ink"
    if abs(x) > 2.75 and 2.1 < y < 3.2 and -0.7 < z < 1.3:
        return "ink"  # the gap behind the cheek
    if abs(x) > 1.8 and y > 4.2:
        return "bone~1"  # the brows
    if y < 1.3:
        return "bone~-2"
    if rng.random() < 0.03:
        return "bone~-4"  # a crack
    return "bone"


def _horn(p, s):
    pts = spline([(s * 2.9, 5.0, -1.6), (s * 5.4, 6.6, -3.4), (s * 7.0, 9.4, -3.6), (s * 6.7, 12.2, -1.8)], cuts=12)
    radii = []
    for i in range(len(pts)):
        t = i / (len(pts) - 1)
        r = _interp([0.85, 0.6, 0.3, 0.05], t) * (1 + 0.10 * math.cos(TAU * 9 * t))  # the rings of the horn
        radii.append((r, r))
    sweep(p, pts, radii, "bone~-6", n=12)


def _jaw(p, s):
    pts = spline([(s * 2.2, 0.95, -1.2), (s * 1.9, 0.35, 2.5), (s * 1.0, 0.22, 6.0), (s * 0.45, 0.14, 8.9)], cuts=3)
    radii = [(_interp([0.5, 0.4, 0.32, 0.24], i / (len(pts) - 1)),) * 2 for i in range(len(pts))]
    sweep(p, pts, radii, "bone~-3", n=8)


def _tooth(p, x, z, base, length, fang):
    tip = base - length
    path = [(x, base, z), (x * 0.97, base - 0.5 * length, z + 0.05), (x * 0.94, tip, z + 0.12)]
    radii = [(0.20, 0.20), (0.13, 0.13), (0.03, 0.03)]
    sweep(p, path, radii, "bone~1", n=6)


def great_skull_part():
    p = Part("great_skull", seed=4)
    p.soft |= {"bone"}
    rng = random.Random(11)
    n = 56
    rings = []
    for z, w, hh, cy in SECT:
        ring = []
        for i in range(n):
            a = TAU * i / n
            c, s = math.cos(a), math.sin(a)
            ring.append(_disp((w * _sg(c) * abs(c) ** EXP, cy + hh * _sg(s) * abs(s) ** EXP, z), cy))
        rings.append(ring)
    cys = [cy for _, _, _, cy in SECT]
    zs = [z for z, _, _, _ in SECT]

    def slot_of(j, i):
        k = (i + 1) % n
        quad = [rings[j - 1][i], rings[j - 1][k], rings[j][k], rings[j][i]]
        c = tuple(sum(q[m] for q in quad) / 4.0 for m in range(3))
        return _skull_slot(c, rng)

    lathe(p, rings, slot_of, lambda j: (0.0, (cys[j - 1] + cys[j]) / 2, (zs[j - 1] + zs[j]) / 2))
    p.fan(rings[0], (0.0, cys[0], zs[0]), "bone", (0.0, cys[0], zs[0] + 0.3))
    p.fan(rings[-1], (0.0, cys[-1], zs[-1]), "bone", (0.0, cys[-1], zs[-1] - 0.3))

    for s in (-1, 1):
        # the nostrils, dark ovals on the front of the snout
        blob(p, (s * 0.8, 2.9, 9.05), (0.36, 0.34, 0.26), "ink", nseg=10, nrow=4)
        # the cheekbone, out at the side under the gap
        sweep(p, [(s * 2.75, 2.0, 2.7), (s * 3.35, 1.75, 1.2), (s * 3.3, 1.7, -0.3)],
              [(0.22, 0.22), (0.26, 0.26), (0.24, 0.24)], "bone", n=8)
        _jaw(p, s)
        _horn(p, s)
        # seven teeth a side, the fang the longest
        for i in range(7):
            x, z = s * (2.0 - i * 0.08), 2.6 + i * 0.95
            fang = i == 5
            length = 1.0 if fang else 0.6
            base = _bottom(z) + 0.3
            _tooth(p, x, z, base, length, fang)
    return p


def pieces():
    return [figure_part(), offering_part(), vertebra_part(), great_skull_part()]
