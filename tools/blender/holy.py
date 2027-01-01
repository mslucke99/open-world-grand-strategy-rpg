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
FOLDS = 10  # pleats round the robe


def _ring(c, u, v, ru, rv, n):
    return [add(c, add(mul(u, math.cos(TAU * i / n) * ru), mul(v, math.sin(TAU * i / n) * rv))) for i in range(n)]


def _frame(t):
    ref = (0.0, 0.0, 1.0) if abs(t[2]) < 0.9 else (1.0, 0.0, 0.0)
    u = norm(cross(t, ref))
    return u, norm(cross(t, u))


def sweep(p, path, radii, slot, n=8, cap0=None, cap1=None):
    """A tube along a path, radii (across, along) at each point. The path is inside it. cap0 and cap1 paint its ends."""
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
    p.fan(rings[0], path[0], cap0 or slot, lerp(path[0], path[1], 0.2))
    p.fan(rings[-1], path[-1], cap1 or slot, lerp(path[-1], path[-2], 0.2))


def loop_tube(p, path, radii, slot, n=8):
    """A closed tube round a loop of points (no ends), radii (across, along) at each point."""
    rings = []
    m = len(path)
    for i, c in enumerate(path):
        t = norm(sub(path[(i + 1) % m], path[(i - 1) % m]))
        u, v = _frame(t)
        rings.append(_ring(c, u, v, radii[i][0], radii[i][1], n))
    for j in range(m):
        a, b = rings[j], rings[(j + 1) % m]
        mid = lerp(path[j], path[(j + 1) % m], 0.5)
        for i in range(n):
            k = (i + 1) % n
            p.quad(a[i], a[k], b[k], b[i], slot, mid)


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


def lathe(p, rings, slot_of, inside_of, skip=None):
    """Bands joining rings of points, one ring after another. skip(j, i) leaves a band out."""
    for j in range(1, len(rings)):
        a, b = rings[j - 1], rings[j]
        n = len(a)
        for i in range(n):
            if skip and skip(j, i):
                continue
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


# the robe from the steps to the shoulders: y, half width, half depth, depth of the pleats
FIG_ROWS = [(0.46, 0.66, 0.61, 0.10), (0.56, 0.62, 0.58, 0.09), (0.75, 0.58, 0.54, 0.08), (0.98, 0.54, 0.50, 0.07),
            (1.20, 0.49, 0.46, 0.06), (1.46, 0.45, 0.42, 0.05), (2.00, 0.46, 0.38, 0.02), (2.08, 0.50, 0.37, 0.0),
            (2.15, 0.44, 0.34, 0.0), (2.22, 0.30, 0.28, 0.0), (2.28, 0.22, 0.22, 0.0)]


def _row_at(rows, y):
    """Half width, half depth and pleat depth of the robe at height y."""
    for a, b in zip(rows, rows[1:]):
        if a[0] <= y <= b[0]:
            f = (y - a[0]) / (b[0] - a[0])
            return tuple(a[i] * (1 - f) + b[i] * f for i in (1, 2, 3))
    return tuple(rows[-1][1:])


def figure_part():
    p = Part("figure", seed=1)
    p.soft |= {"stone"}
    n = 48
    rows = FIG_ROWS
    rings = [_robe(y, rx, rz, amp, n) for y, rx, rz, amp in rows]

    def robe_slot(j, i):
        k = 0.5 + 0.5 * math.cos(FOLDS * TAU * (i + 0.5) / n)
        return "stone~-1" if k > 0.75 else ("stone~1" if k < 0.25 else "stone")

    lathe(p, rings, robe_slot, lambda j: (0.0, (rows[j - 1][0] + rows[j][0]) / 2, 0.0))
    p.fan(rings[0], (0.0, 0.46, 0.0), "stone", (0.0, 0.52, 0.0))
    p.fan(rings[-1], (0.0, 2.28, 0.0), "stone", (0.0, 2.20, 0.0))

    # the girdle, lying close on the robe's own folds
    belt_rows = []
    for y in (1.13, 1.18, 1.25, 1.30):
        rx, rz, amp = _row_at(rows, y)
        belt_rows.append((y, rx + 0.014, rz + 0.014, amp))
    brings = [_robe(y, rx, rz, amp, n) for y, rx, rz, amp in belt_rows]
    lathe(p, brings, lambda j, i: "stone~-2", lambda j: (0.0, (belt_rows[j - 1][0] + belt_rows[j][0]) / 2, 0.0))
    p.fan(brings[0], (0.0, 1.13, 0.0), "stone~-2", (0.0, 1.18, 0.0))
    p.fan(brings[-1], (0.0, 1.30, 0.0), "stone~-2", (0.0, 1.25, 0.0))
    # the knot in front, and two ends hanging from it, lying on the robe and tilted with its flare
    rz_knot = _row_at(rows, 1.215)[1]
    blob(p, (0.0, 1.215, rz_knot + 0.016), (0.05, 0.045, 0.03), "stone~-1", nseg=8, nrow=4)
    rz_mid = _row_at(rows, 1.0)[1]
    for x in (-0.035, 0.035):
        p.box((x, 1.00, rz_mid + 0.004), (0.05, 0.40, 0.022), "stone~-1", rot=(-0.15, 0.0, 0.0), chamfer=0.004)

    # the hood: a shell with an opening in front, its rim rolled forward, and the dark set well back inside it
    hood = [(2.12, 0.36, 0.34), (2.20, 0.32, 0.31), (2.30, 0.295, 0.30), (2.42, 0.29, 0.31), (2.52, 0.265, 0.285),
            (2.61, 0.205, 0.22), (2.68, 0.12, 0.12), (2.71, 0.04, 0.04)]
    hr = [_robe(y, rx, rz, 0.0, 24) for y, rx, rz in hood]
    for j, k, dx, dy in ((4, 4, -0.055, -0.055), (4, 5, -0.01, 0.005), (4, 6, 0.0, 0.03), (4, 7, 0.01, 0.005), (4, 8, 0.055, -0.055),
                         (1, 4, -0.05, 0.0), (1, 8, 0.05, 0.0), (2, 4, -0.02, 0.0), (2, 8, 0.02, 0.0)):  # the opening is an arch
        x, y, z = hr[j][k]
        hr[j][k] = (x + dx, y + dy, z + abs(dx) * 0.45)
    lathe(p, hr, lambda j, i: "stone~1", lambda j: (0.0, (hood[j - 1][0] + hood[j][0]) / 2, 0.0),
          skip=lambda j, i: 4 <= i <= 7 and 2 <= j <= 4)
    p.fan(hr[-1], (0.0, 2.715, 0.0), "stone~1", (0.0, 2.63, 0.0))
    edge = [hr[1][8], hr[2][8], hr[3][8]] + [hr[4][i] for i in range(8, 3, -1)] + [hr[3][4], hr[2][4], hr[1][4]]
    sweep(p, [(x, y, z + 0.008) for x, y, z in edge], [(0.021, 0.021)] * len(edge), "stone~1", n=6)
    blob(p, (0.0, 2.36, 0.02), (0.235, 0.21, 0.20), "ink", nseg=12, nrow=5)

    # the shoulders and arms: one sweep from the shoulder by the elbow to the finger tips, which cup the light
    for s in (-1, 1):
        sweep(p, [(s * 0.30, 2.10, 0.0), (s * 0.45, 2.24, 0.02), (s * 0.475, 2.50, 0.05), (s * 0.40, 2.78, 0.08), (s * 0.27, 2.95, 0.09)],
              [(0.15, 0.17), (0.165, 0.17), (0.145, 0.15), (0.125, 0.13), (0.125, 0.13)], "stone", n=12, cap1="ink")
        sweep(p, [(s * 0.34, 2.84, 0.085), (s * 0.24, 2.98, 0.09), (s * 0.195, 3.06, 0.09), (s * 0.185, 3.09, 0.09), (s * 0.155, 3.135, 0.09)],
              [(0.06, 0.06), (0.052, 0.052), (0.045, 0.06), (0.036, 0.085), (0.022, 0.075)], "stone~1", n=10)
        for z in (0.035, 0.09, 0.145):  # the fingers go on from the palm
            sweep(p, [(s * 0.165, 3.115, z), (s * 0.135, 3.14, z), (s * 0.10, 3.15, z)],
                  [(0.02, 0.022), (0.018, 0.02), (0.012, 0.014)], "stone~1", n=5)
        sweep(p, [(s * 0.46, 2.66, 0.05), (s * 0.50, 2.42, 0.0), (s * 0.55, 2.16, -0.03), (s * 0.57, 1.86, -0.04)],
              [(0.09, 0.12), (0.12, 0.15), (0.075, 0.12), (0.012, 0.03)], "stone~-1", n=10)  # the sleeve hangs from the forearm
    return p


# ---------------------------------------------------------------- the offering

def offering_part():
    p = Part("offering", seed=2)
    p.soft |= {"glaze", "dye", "straw"}
    n = 14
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
    # fruit heaped in the bowl (resting on the floor at 0.052), and a flower on top
    for c, r in [((0.0, 0.135, 0.0), 0.08), ((0.09, 0.125, 0.03), 0.075), ((-0.07, 0.125, 0.07), 0.07),
                 ((-0.05, 0.125, -0.09), 0.075), ((0.07, 0.125, -0.08), 0.07)]:
        blob(p, c, (r, r, r), "dye", nseg=5, nrow=3)
    for c, r in [((-0.06, 0.16, -0.02), 0.045), ((0.10, 0.13, -0.03), 0.04)]:
        blob(p, c, (r, r, r), "straw", nseg=5, nrow=3)
    cx, cy, cz = 0.02, 0.215, 0.02
    for k in range(5):
        a = TAU * k / 5
        blob(p, (cx + math.cos(a) * 0.04, cy, cz + math.sin(a) * 0.04), (0.03, 0.012, 0.03), "dye", nseg=5, nrow=3)
    blob(p, (cx, cy + 0.005, cz), (0.022, 0.022, 0.022), "straw", nseg=5, nrow=3)
    return p


# ---------------------------------------------------------------- one vertebra

def vertebra_part():
    p = Part("vertebra", seed=3)
    p.soft |= {"bone"}
    n = 18
    # the body: round about the back's length (z), waisted, with flared rims; its ends dished a little
    body = [(-1.05, 0.80, 0.68), (-0.95, 0.98, 0.83), (-0.75, 0.86, 0.73), (-0.40, 0.74, 0.63), (0.0, 0.70, 0.60),
            (0.40, 0.74, 0.63), (0.75, 0.86, 0.73), (0.95, 0.98, 0.83), (1.05, 0.80, 0.68)]
    rings = [[(rx * math.cos(TAU * i / n), ry * math.sin(TAU * i / n), z) for i in range(n)] for z, rx, ry in body]
    lathe(p, rings, lambda j, i: "bone", lambda j: (0.0, 0.0, (body[j - 1][0] + body[j][0]) / 2))
    p.fan(rings[0], (0.0, 0.0, -0.93), "bone", (0.0, 0.0, -0.8))
    p.fan(rings[-1], (0.0, 0.0, 0.93), "bone", (0.0, 0.0, 0.8))
    # the hollow arch over the body: its legs on the body's top, its crown 0.45 above the middle
    arch = [(-0.45, 0.35, 0.0)]
    for deg in (180, 150, 120, 90, 60, 30, 0):
        t = math.radians(deg)
        arch.append((0.45 * math.cos(t), 0.75 + 0.45 * math.sin(t), 0.0))
    arch.append((0.45, 0.35, 0.0))
    sweep(p, arch, [(0.12, 0.40)] * len(arch), "bone~-2", n=8)
    # the spine from the crown of the arch, leaning back to the tail, thick at the tip
    spine = [(0.0, 1.15, 0.0), (0.0, 1.55, -0.06), (0.0, 1.88, -0.18), (0.0, 2.14, -0.33)]
    sweep(p, spine, [(0.15, 0.34), (0.16, 0.37), (0.18, 0.40), (0.26, 0.46)], "bone~-2", n=8)
    # two flat wings at the sides
    for s in (-1, 1):
        wing = [(s * 0.55, 0.12, 0.0), (s * 0.82, 0.30, -0.10), (s * 1.03, 0.36, -0.20)]
        sweep(p, wing, [(0.10, 0.24), (0.07, 0.24), (0.035, 0.18)], "bone", n=8)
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


def _section(z):
    for a, b in zip(SECT, SECT[1:]):
        if a[0] <= z <= b[0]:
            f = (z - a[0]) / (b[0] - a[0])
            return tuple(a[i] * (1 - f) + b[i] * f for i in (1, 2, 3))
    return SECT[-1][1:]


def _bottom(z):
    w, hh, cy = _section(z)
    return cy - hh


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
        out += 0.30 * math.exp(-((y - 4.75) / 0.5) ** 2) * math.exp(-((z - 2.2) / 0.9) ** 2) * brow_side
    if abs(x) < 1.2 and y > cy:
        ramp = min(1.0, max(0.0, (2.0 - z) / 1.5)) * min(1.0, max(0.0, (z + 4.0) / 1.0))
        out += 0.35 * math.exp(-(x / 0.4) ** 2) * ramp
    n = norm((x, y - cy, 0.0))
    return add(P, mul(n, out - inn))


def _skull_slot(c, rng):
    """Paint by where the point was before it was sculpted."""
    x, y, z = c
    for s in (-1, 1):
        if x * s > 0 and math.dist(c, (s * 2.75, 3.6, 2.2)) < 1.0:
            return "ink"  # the socket
    if abs(x) > 1.8 and y > 4.2:
        return "bone~1"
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
    sweep(p, pts, radii, "bone~-6", n=10)


def _jaw(p, s):
    pts = spline([(s * 2.2, 0.95, -1.2), (s * 1.9, 0.35, 2.5), (s * 1.0, 0.22, 6.0), (s * 0.45, 0.14, 8.9)], cuts=3)
    radii = [(_interp([0.5, 0.4, 0.32, 0.24], i / (len(pts) - 1)),) * 2 for i in range(len(pts))]
    sweep(p, pts, radii, "bone~-3", n=8)


def _brow(p, s):
    """A closed ridge of bone round each socket, thickest over the top: the brow."""
    centre = (s * 2.75, 3.6, 2.2)
    nv = norm((s * 1.0, 0.0, 0.3))
    u = norm(cross((0.0, 1.0, 0.0), nv))
    v = norm(cross(nv, u))
    m = 16
    path, radii = [], []
    for i in range(m):
        th = TAU * i / m
        path.append(add(centre, add(mul(u, math.cos(th) * 1.12), mul(v, math.sin(th) * 1.12))))
        r = 0.12 + 0.12 * max(0.0, math.sin(th))
        radii.append((r, r))
    loop_tube(p, path, radii, "bone~1", n=8)


def great_skull_part():
    p = Part("great_skull", seed=4)
    p.soft |= {"bone"}
    rng = random.Random(11)
    n = 48
    # the sections: the ones above, and more between the back of the brow and the end of the snout
    extra = [1.0, 1.4, 1.8, 2.2, 2.6, 3.0, 3.6]
    sect = sorted(SECT + [(z,) + _section(z) for z in extra])
    raw, rings = [], []
    for z, w, hh, cy in sect:
        rr, ring = [], []
        for i in range(n):
            a = TAU * i / n
            c, s = math.cos(a), math.sin(a)
            q = (w * _sg(c) * abs(c) ** EXP, cy + hh * _sg(s) * abs(s) ** EXP, z)
            rr.append(q)
            ring.append(_disp(q, cy))
        raw.append(rr)
        rings.append(ring)
    cys = [cy for _, _, _, cy in sect]
    zs = [z for z, _, _, _ in sect]

    def slot_of(j, i):
        k = (i + 1) % n
        quad = [raw[j - 1][i], raw[j - 1][k], raw[j][k], raw[j][i]]
        c = tuple(sum(q[m] for q in quad) / 4.0 for m in range(3))
        return _skull_slot(c, rng)

    lathe(p, rings, slot_of, lambda j: (0.0, (cys[j - 1] + cys[j]) / 2, (zs[j - 1] + zs[j]) / 2))
    p.fan(rings[0], (0.0, cys[0], zs[0]), "bone", (0.0, cys[0], zs[0] + 0.3))
    p.fan(rings[-1], (0.0, cys[-1], zs[-1]), "bone", (0.0, cys[-1], zs[-1] - 0.3))

    for s in (-1, 1):
        _brow(p, s)
        # the nostrils: dark holes sunk in the front of the snout, with the code's positions
        blob(p, (s * 0.8, 3.1, 8.5), (0.30, 0.28, 0.30), "ink", nseg=10, nrow=4)
        # the cheekbone, standing off the skull with room behind it, both ends sunk in
        sweep(p, [(s * 2.55, 2.0, 2.9), (s * 3.45, 1.8, 1.3), (s * 3.4, 1.75, -0.4)],
              [(0.24, 0.24), (0.26, 0.26), (0.24, 0.24)], "bone", n=8)
        _jaw(p, s)
        _horn(p, s)
        # seven curved teeth a side, the fang the longest, rooted at the code's height and kept inside the jaw
        for i in range(7):
            z = 2.6 + i * 0.95
            x = s * min(2.0 - i * 0.08, _section(z)[0] * 0.8 - 0.05)
            fang = i == 5
            length = 1.9 if fang else 1.1
            path = [(x, 1.5, z), (x * 0.98, 1.5 - 0.5 * length, z + 0.06), (x * 0.9, 1.5 - length, z + 0.2)]
            sweep(p, path, [(0.20, 0.20), (0.13, 0.13), (0.03, 0.03)], "bone~1", n=6)
    return p


def pieces():
    return [figure_part(), offering_part(), vertebra_part(), great_skull_part()]
