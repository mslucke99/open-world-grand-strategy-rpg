"""The fittings of a room and a hall that Furnish draws in code: an armchair and the table beside it, a lectern, a poor box,
the block and anvil of a forge, the door of a vault, and a bale. Written to assets/parts/fine/home.glb.

Each object is made in the drawing's own coordinates: the floor under its middle at y 0, its front towards +z, as
src/gfx/furnish.gd draws it. The hook there places each one (see the "home" entries). The bale is made at 1 x 1 x 1 m and
stretched by the hook to the size of its drawing.
"""
import math

import kit
from kit import Part, add, sub, mul, cross, length, norm, turn

TAU = math.tau


def part(name, seed, soft=()):
    p = Part(name, seed=seed)
    p.fine = False  # every curve here is drawn with the sides it is given
    p.soft = set(soft)
    return p


def sgn_pow(v, e):
    return math.copysign(abs(v) ** e, v)


def out_quad(p, a, b, c, d, slot, n):
    """A quad whose outside faces the way n points (n is a unit vector)."""
    mid = mul(add(add(a, b), add(c, d)), 0.25)
    p.quad(a, b, c, d, slot, sub(mid, n))


def fan_out(p, ring, centre, slot, n):
    for i in range(len(ring)):
        p.tri(ring[i], ring[(i + 1) % len(ring)], centre, slot, sub(centre, n))


def revolve(p, profile, slot, sides=8, at=(0.0, 0.0, 0.0), axis="y"):
    """Turned about an axis through `at`. profile: (radius, height) pairs, from the axis out along the bottom, up the
    side and back in over the top, so that the solid is always on the left of the way it goes."""
    def point(r, h, a):
        c, s = math.cos(a), math.sin(a)
        if axis == "y":
            return (at[0] + r * c, at[1] + h, at[2] + r * s)
        if axis == "z":
            return (at[0] + r * c, at[1] + r * s, at[2] + h)
        return (at[0] + h, at[1] + r * c, at[2] + r * s)

    def normal(nr, nh, a):
        c, s = math.cos(a), math.sin(a)
        if axis == "y":
            return (nr * c, nh, nr * s)
        if axis == "z":
            return (nr * c, nr * s, nh)
        return (nh, nr * c, nr * s)

    for (r0, h0), (r1, h1) in zip(profile, profile[1:]):
        dr, dh = r1 - r0, h1 - h0
        L = math.hypot(dr, dh)
        if L < 1e-9:
            continue
        nr, nh = dh / L, -dr / L  # outwards, across the way it goes
        for i in range(sides):
            a0, a1 = TAU * i / sides, TAU * (i + 1) / sides
            out_quad(p, point(r0, h0, a0), point(r0, h0, a1), point(r1, h1, a1), point(r1, h1, a0), slot, normal(nr, nh, (a0 + a1) / 2))


def blob(p, c, half, slot, eps=0.3, seg=(6, 10), rot=(0.0, 0.0, 0.0), bulge=0.0, axis=None):
    """A rounded block: a superellipsoid about c, half-sizes `half`, boxier the smaller eps. Its top (axis 'y') or its
    front (axis 'z') can be puffed out by `bulge`."""
    hx, hy, hz = half
    U, V = seg
    grid = []
    for j in range(U + 1):
        eta = -math.pi / 2 + math.pi * j / U
        row = []
        for i in range(V):
            om = -math.pi + TAU * i / V
            x = hx * sgn_pow(math.cos(eta), eps) * sgn_pow(math.cos(om), eps)
            y = hy * sgn_pow(math.sin(eta), eps)
            z = hz * sgn_pow(math.cos(eta), eps) * sgn_pow(math.sin(om), eps)
            if bulge and axis == "y" and y > 0:
                y *= 1 + bulge * max(0.0, 1 - (x / hx) ** 2) * max(0.0, 1 - (z / hz) ** 2)
            if bulge and axis == "z" and z > 0:
                z *= 1 + bulge * max(0.0, 1 - (x / hx) ** 2) * max(0.0, 1 - (y / hy) ** 2)
            row.append(add(c, turn((x, y, z), *rot)))
        grid.append(row)
    for j in range(U):
        for i in range(V):
            k = (i + 1) % V
            p.quad(grid[j][i], grid[j][k], grid[j + 1][k], grid[j + 1][i], slot, c)


def tube(p, path, radius, slot, sides=6, closed=False, caps=True):
    """A rope of round section along a path, with its ends capped unless it is closed."""
    n = len(path)
    tangents = []
    for i in range(n):
        if closed:
            prev, nxt = path[(i - 1) % n], path[(i + 1) % n]
        else:
            prev, nxt = path[max(i - 1, 0)], path[min(i + 1, n - 1)]
        tangents.append(norm(sub(nxt, prev)))
    rings = []
    for i in range(n):
        t = tangents[i]
        u = cross(t, (1.0, 0.0, 0.0))
        if length(u) < 0.3:
            u = cross(t, (0.0, 1.0, 0.0))
        u = norm(u)
        v = cross(t, u)
        rings.append([add(path[i], add(mul(u, math.cos(TAU * k / sides) * radius), mul(v, math.sin(TAU * k / sides) * radius)))
                      for k in range(sides)])
    for j in range(n if closed else n - 1):
        a, b = rings[j], rings[(j + 1) % n]
        axis = mul(add(path[j], path[(j + 1) % n]), 0.5)
        for k in range(sides):
            kk = (k + 1) % sides
            p.quad(a[k], a[kk], b[kk], b[k], slot, axis)
    if caps and not closed:
        fan_out(p, rings[0], path[0], slot, mul(tangents[0], -1.0))
        fan_out(p, rings[-1], path[-1], slot, tangents[-1])


def strip(p, path, half, slot, thick=0.0006):
    """A band along a path, `half` wide across the x axis and `thick` thick, so that it is closed all round: each
    edge is shared by exactly two faces, which keeps the mesh valid where the band bends."""
    for i in range(len(path) - 1):
        a, b = path[i], path[i + 1]
        t = norm(sub(b, a))
        n = norm(cross(t, (1.0, 0.0, 0.0)))
        w = (half, 0.0, 0.0)
        o = mul(n, thick)
        # the two faces, one either side of the path
        A1, B1, C1, D1 = add(sub(a, w), o), add(add(a, w), o), add(add(b, w), o), add(sub(b, w), o)
        A2, B2, C2, D2 = sub(sub(a, w), o), sub(add(a, w), o), sub(add(b, w), o), sub(sub(b, w), o)
        out_quad(p, A1, B1, C1, D1, slot, n)
        out_quad(p, A2, D2, C2, B2, slot, mul(n, -1.0))
        # the two edges
        out_quad(p, A1, D1, D2, A2, slot, sub((0.0, 0.0, 0.0), w))
        out_quad(p, B1, C1, C2, B2, slot, w)


# ---------------------------------------------------------------- the armchair and the table beside it

def armchair():
    """About 1 m wide; its back towards -z, its front towards +z. The seat is at 0.44, the arms at 0.63."""
    p = part("armchair", 71, soft=("wood", "dye", "brass"))
    for sx in (-1, 1):
        for sz in (-1, 1):  # the turned feet
            revolve(p, [(0, 0.0), (0.030, 0.0), (0.034, 0.012), (0.020, 0.036), (0.024, 0.070), (0.020, 0.100), (0, 0.112)], "wood~-2", 8,
                    at=(sx * 0.27, 0.0, sz * 0.25))
    p.box((0, 0.125, -0.01), (0.60, 0.03, 0.58), "wood~-1", chamfer=0.008)  # the frame the seat sits on, under the back too
    blob(p, (0, 0.28, 0.03), (0.265, 0.15, 0.26), "dye", eps=0.3, seg=(6, 12), bulge=0.18, axis="y")  # the seat cushion
    for sx in (-1, 1):
        blob(p, (sx * 0.33, 0.355, 0.02), (0.065, 0.22, 0.28), "dye", eps=0.35, seg=(6, 10))  # the arm
        revolve(p, [(0, -0.265), (0.050, -0.265), (0.060, -0.250), (0.060, 0.285), (0.050, 0.300), (0, 0.300)], "dye", 10,
                at=(sx * 0.33, 0.575, 0.0), axis="z")  # the roll on top of it
        for k in range(4):  # brass nails along the outside of the arm
            p.ball((sx * 0.392, 0.45, -0.17 + k * 0.13), 0.009, "brass", 5)
    # the back leans: its cushion, its two posts and its top rail, all tilted the same
    # the back is upholstered all the way: a cushion that fills the frame and overlaps it at the front, a flat padded
    # panel closing it behind, and the wood only a crest on top and a slim edge at each side
    lean = (-0.12, 0.0, 0.0)
    blob(p, (0, 0.62, -0.23), (0.335, 0.50, 0.10), "dye", eps=0.3, seg=(6, 12), rot=lean, bulge=0.25, axis="z")
    blob(p, (0, 0.62, -0.335), (0.335, 0.49, 0.012), "dye~-2", eps=0.15, seg=(4, 12), rot=lean)  # the panel at the back
    for sx in (-1, 1):
        p.box((sx * 0.345, 0.62, -0.25), (0.03, 1.00, 0.18), "wood~-1", rot=lean, chamfer=0.01)  # the slim edges
    p.box((0, 1.10, -0.25), (0.68, 0.05, 0.18), "wood", rot=lean, chamfer=0.014)  # the crest
    return p


def side_table():
    """Round, about 0.64 high, on three turned feet; its top at 0.64, where the candle stands."""
    p = part("side_table", 73, soft=("wood",))
    revolve(p, [(0, 0.04), (0.036, 0.04), (0.030, 0.06), (0.024, 0.11), (0.028, 0.18), (0.038, 0.21), (0.022, 0.25), (0.022, 0.33),
                (0.028, 0.39), (0.038, 0.42), (0.024, 0.46), (0.026, 0.54), (0.034, 0.57), (0.028, 0.60), (0, 0.61)], "wood", 12)
    revolve(p, [(0.20, 0.60), (0.230, 0.605), (0.240, 0.616), (0.238, 0.630), (0.226, 0.640), (0, 0.640)], "wood~1", 16)  # the top, with its edge
    for k in range(3):
        a = math.pi / 2 + k * TAU / 3
        fx, fz = math.cos(a) * 0.14, math.sin(a) * 0.14
        revolve(p, [(0, 0.0), (0.050, 0.0), (0.056, 0.012), (0.044, 0.026), (0.022, 0.036), (0, 0.040)], "wood~-2", 8, at=(fx, 0.0, fz))
        tube(p, [(fx * 0.95, 0.036, fz * 0.95), (math.cos(a) * 0.08, 0.10, math.sin(a) * 0.08), (math.cos(a) * 0.02, 0.10, math.sin(a) * 0.02)],
             0.013, "wood~-1", sides=6)
    return p


# ---------------------------------------------------------------- the lectern

def lectern():
    """Stands on the floor at its middle. Its desk slopes down towards +z, where the reader stands. The book lies open
    on a leather board: its leaves are about 4 cm thick at the spine, curve up from the gutter and fall to the edge."""
    p = part("lectern", 75, soft=("wood", "linen", "leather"))
    revolve(p, [(0, 0), (0.26, 0), (0.26, 0.03), (0.23, 0.03), (0.23, 0.05), (0.19, 0.05), (0.19, 0.07), (0.11, 0.08), (0.065, 0.09), (0, 0.09)],
            "wood", 12)  # the stepped foot
    revolve(p, [(0, 0.08), (0.060, 0.08), (0.060, 0.10), (0.046, 0.13), (0.050, 0.17), (0.040, 0.21), (0.040, 0.30), (0.052, 0.34),
                (0.034, 0.40), (0.034, 0.78), (0.050, 0.82), (0.040, 0.86), (0.036, 0.90), (0.048, 0.94), (0.040, 0.98), (0.030, 1.02),
                (0.040, 1.05), (0, 1.07)], "wood", 12)  # the turned column
    p.box((0, 1.06, 0), (0.13, 0.07, 0.12), "wood", rot=(0.4, 0.0, 0.0), chamfer=0.01)  # the yoke that carries the desk, under it
    p.box((0, 1.12, 0), (0.62, 0.05, 0.46), "oak", rot=(0.4, 0.0, 0.0), chamfer=0.008)  # the sloping desk

    def lec(x, y, z):  # a point in the desk's own frame, turned into the room
        return add((0.0, 1.12, 0.0), turn((x, y, z), 0.4, 0.0, 0.0))

    def nl(v):  # a direction in the desk's frame, turned into the room
        return turn(v, 0.4, 0.0, 0.0)

    up = nl((0.0, 1.0, 0.0))
    p.box(lec(0, -0.01, 0.245), (0.62, 0.035, 0.03), "oak", rot=(0.4, 0.0, 0.0), chamfer=0.006)  # the ledge at the front edge

    board = 0.033  # the top of the leather board the leaves lie on
    def x_of(s, u):
        return s * (0.012 + 0.258 * u)
    def top(u):  # a leaf: 4 cm thick at the spine, 1.2 cm at the edge
        return board + 0.012 + 0.028 * (1 - u) ** 2
    def on(s, u, z):
        return lec(x_of(s, u), top(u), z)
    def under(s, u, z):
        return lec(x_of(s, u), board, z)
    def ink(s, u, z):  # a line of writing sits just above the leaf
        return add(on(s, u, z), mul(up, 0.0012))

    for s in (-1, 1):
        p.box(lec(s * 0.1475, board - 0.0045, 0), (0.285, 0.009, 0.39), "leather", rot=(0.4, 0.0, 0.0), chamfer=0.003)  # the board, kept off the gutter
        for i in range(5):  # the leaf, curved
            for k in range(3):
                u0, u1 = i / 5, (i + 1) / 5
                z0, z1 = -0.18 + 0.12 * k, -0.18 + 0.12 * (k + 1)
                out_quad(p, on(s, u0, z0), on(s, u1, z0), on(s, u1, z1), on(s, u0, z1), "linen", up)
        for zz, n in ((-0.18, (0.0, 0.0, -1.0)), (0.18, (0.0, 0.0, 1.0))):  # the fore-edge and the tail
            for i in range(5):
                u0, u1 = i / 5, (i + 1) / 5
                out_quad(p, under(s, u0, zz), under(s, u1, zz), on(s, u1, zz), on(s, u0, zz), "linen", nl(n))
        for z0, z1 in ((-0.18, -0.06), (-0.06, 0.06), (0.06, 0.18)):  # the outer edge, and the spine in the gutter
            out_quad(p, under(s, 1, z0), under(s, 1, z1), on(s, 1, z1), on(s, 1, z0), "linen", nl((s, 0.0, 0.0)))
            out_quad(p, under(s, 0, z0), under(s, 0, z1), on(s, 0, z1), on(s, 0, z0), "linen", nl((-s, 0.0, 0.0)))
        for k in range(5):  # lines of writing, thin and grey, broken into words
            z = -0.14 + 0.07 * k
            cuts = ((0.10, 0.27), (0.31, 0.46), (0.50, 0.68), (0.72, 0.90)) if k % 2 == 0 else \
                ((0.10, 0.22), (0.26, 0.41), (0.46, 0.60), (0.66, 0.78), (0.84, 0.92))
            for u0, u1 in cuts:
                a, b = ink(s, u0, z - 0.0022), ink(s, u0, z + 0.0022)
                c, d = ink(s, u1, z + 0.0022), ink(s, u1, z - 0.0022)
                out_quad(p, a, d, c, b, "ink~6", up)

    # the ribbon: it lies on the leaves, goes over the board and the front edge, and hangs straight down from there
    path = [lec(0, top(0) + 0.003, z) for z in (-0.13, -0.05, 0.03, 0.11, 0.16)]
    path += [lec(0, 0.052, 0.186), lec(0, 0.039, 0.21)]
    P = path[-1]
    d = norm(nl((0.0, 0.0, 1.0)))  # along the desk, down towards the reader
    remaining = math.acos(max(-1.0, min(1.0, -d[1])))  # the turn to straight down
    r = 0.010  # the bend over the edge: equal steps, so no sliver is left at the end
    n_bend = max(2, round(remaining * r / 0.0015))
    for _ in range(n_bend):
        step = remaining / n_bend
        c, s = math.cos(step), math.sin(step)
        d = (0.0, d[1] * c - d[2] * s, d[1] * s + d[2] * c)
        P = add(P, mul(d, r * step))
        path.append(P)
    for k in range(1, 14):
        path.append(add(P, (0.0, -0.02 * k, 0.0)))
    strip(p, path, 0.009, "dye")
    return p


# ---------------------------------------------------------------- the poor box

def poorbox():
    """A post with a foot, and on it an oak box bound with iron: its slot in the lid, a hasp and a small padlock."""
    p = part("poorbox", 95, soft=("bark", "wood", "iron"))
    revolve(p, [(0, 0), (0.12, 0), (0.12, 0.025), (0.095, 0.05), (0.085, 0.08), (0.09, 0.14), (0.080, 0.22), (0.084, 0.30), (0.076, 0.36),
                (0.076, 0.86), (0.088, 0.92), (0.092, 0.95), (0, 0.97)], "wood", 10)
    p.box((0, 1.025, 0), (0.30, 0.19, 0.26), "bark", chamfer=0.012)  # the box
    blob(p, (0, 1.12, 0), (0.158, 0.055, 0.138), "bark", eps=0.25, seg=(5, 12))  # its lid
    for sx in (-0.09, 0.09):
        for sz in (-1, 1):  # iron bands down the front and the back
            p.box((sx, 1.03, sz * 0.136), (0.04, 0.19, 0.012), "iron")
        p.box((sx, 1.172, 0), (0.04, 0.012, 0.28), "iron")  # and across the lid
    for sx in (-0.09, 0.09):
        for y in (0.99, 1.07):
            p.ball((sx, y, 0.143), 0.008, "iron~3", 5)
            p.ball((sx, y, -0.143), 0.008, "iron~3", 5)
    p.box((0, 1.172, 0), (0.12, 0.012, 0.03), "ink")  # the slot
    p.box((0, 1.11, 0.146), (0.07, 0.05, 0.01), "iron")  # the hasp
    p.box((0, 1.075, 0.160), (0.05, 0.05, 0.03), "iron~2", chamfer=0.004)  # the padlock
    tube(p, [(-0.014, 1.10, 0.155), (-0.014, 1.118, 0.155), (0.014, 1.118, 0.155), (0.014, 1.10, 0.155)], 0.006, "iron", 5)
    return p


# ---------------------------------------------------------------- the anvil (its block and the anvil only)

def anvil():
    """On the floor, its middle at the origin: a sawn trunk 0.5 high, and the anvil on its top, horn towards +x."""
    p = part("anvil", 97, soft=("bark", "wood", "iron"))
    revolve(p, [(0, 0), (0.195, 0), (0.200, 0.05), (0.208, 0.15), (0.214, 0.25), (0.220, 0.36), (0.232, 0.44), (0.238, 0.47), (0.242, 0.50)],
            "bark", 16)  # the bark
    revolve(p, [(0.05, 0.5), (0, 0.5)], "wood~-1", 16)  # the sawn top, in rings of heartwood
    revolve(p, [(0.11, 0.5), (0.05, 0.5)], "wood", 16)
    revolve(p, [(0.17, 0.5), (0.11, 0.5)], "wood~-2", 16)
    revolve(p, [(0.242, 0.5), (0.17, 0.5)], "wood~1", 16)
    revolve(p, [(0.210, 0.29), (0.232, 0.294), (0.232, 0.336), (0.210, 0.34)], "iron", 16)  # the hoop
    p.box((0, 0.505, 0), (0.34, 0.040, 0.22), "iron", chamfer=0.008)  # the foot, spread wide on the trunk
    blob(p, (0, 0.56, 0), (0.12, 0.035, 0.06), "iron", eps=0.3, seg=(5, 10))  # the waist, narrow
    blob(p, (0, 0.635, 0), (0.24, 0.045, 0.085), "iron", eps=0.15, seg=(6, 12))  # the body, its face on top
    rings = []
    for x, cy, ry, rz in ((0.18, 0.635, 0.045, 0.07), (0.24, 0.635, 0.044, 0.065), (0.30, 0.633, 0.030, 0.045), (0.35, 0.631, 0.016, 0.024),
                          (0.39, 0.630, 0.005, 0.008)):  # the horn, tapering to its point
        rings.append([(x, cy + ry * math.sin(TAU * k / 8), rz * math.cos(TAU * k / 8)) for k in range(8)])
    for j in range(1, len(rings)):
        for k in range(8):
            kk = (k + 1) % 8
            p.quad(rings[j - 1][k], rings[j - 1][kk], rings[j][kk], rings[j][k], "iron", (0.25, 0.635, 0.0))
    fan_out(p, rings[-1], (0.39, 0.630, 0.0), "iron", (1.0, 0.0, 0.0))
    p.box((-0.18, 0.6790, 0), (0.05, 0.002, 0.05), "ink")  # the hardy hole: a flat dark square, its top flush with the face
    p.box((-0.075, 0.70, -0.02), (0.035, 0.04, 0.09), "iron~2", chamfer=0.006)  # a hammer left on the face
    tube(p, [(-0.075, 0.694, -0.02), (0.14, 0.694, -0.02)], 0.014, "wood~1", 6)
    return p


# ---------------------------------------------------------------- the vault door (its origin on the door's axis, at 1.15)

def vault_door():
    """The round iron door on the front of the stone: z is out of the wall, so the door's back is at 0 and its face at 0.16."""
    p = part("vault_door", 99, soft=("iron", "brass"))
    revolve(p, [(0, 0), (0.80, 0), (0.84, 0.01), (0.86, 0.03), (0.86, 0.09), (0.84, 0.11), (0.78, 0.12), (0.74, 0.14), (0.66, 0.16), (0, 0.16)],
            "iron", 24, axis="z")  # the thick stepped disc
    revolve(p, [(0, 0.14), (0.60, 0.14), (0.60, 0.17), (0.57, 0.19), (0, 0.19)], "iron~2", 20, axis="z")  # the boss in its middle
    revolve(p, [(0, 0.18), (0.09, 0.18), (0.10, 0.21), (0.09, 0.25), (0.07, 0.27), (0, 0.27)], "brass", 12, axis="z")  # the hub
    for i in range(3):  # three spokes through the hub
        p.box((0, 0, 0.24), (0.72, 0.05, 0.05), "brass", rot=(0.0, 0.0, i * math.pi / 3), chamfer=0.008)
    rim = [(0.36 * math.cos(TAU * k / 20), 0.36 * math.sin(TAU * k / 20), 0.24) for k in range(20)]
    tube(p, rim, 0.022, "brass", 6, closed=True)  # the wheel's rim
    for k in range(8):  # a ring of bolts
        a = TAU * k / 8
        p.ball((0.72 * math.cos(a), 0.72 * math.sin(a), 0.175), 0.05, "brass", 6)
    p.box((0, -0.50, 0.168), (0.16, 0.16, 0.02), "iron~-1", chamfer=0.008)  # the lock plate
    p.box((0, -0.50, 0.18), (0.03, 0.05, 0.01), "ink")
    for y0, y1 in ((-0.47, -0.25), (-0.11, 0.11), (0.25, 0.47)):  # three hinge knuckles on the left, on the wall
        revolve(p, [(0, y0), (0.035, y0), (0.035, y1), (0, y1)], "iron", 8, at=(-0.87, 0.0, 0.06))
    p.box((-0.95, 0, 0.05), (0.14, 1.0, 0.04), "iron", chamfer=0.006)  # the hinge plate on the wall
    return p


# ---------------------------------------------------------------- a bale of cloth or wool

def bale():
    """1 x 1 x 1: bulging sides, ends folded in, and two ropes that bite into it; its seam runs over the top. The
    sack colour is its one paint. The hook stretches it to the size of the drawing."""
    p = part("bale", 91, soft=("sack", "leather"))

    def half(x):  # half the height and the depth at x: fullest at the middle
        k = (2 * x) ** 2
        return 0.44 + 0.09 * max(0.0, 1 - k), 0.44 + 0.06 * max(0.0, 1 - k)

    sides = 24
    rings = []
    for t in range(9):
        x = -0.5 + t / 8
        hy, hz = half(x)
        rings.append([(x, hy * sgn_pow(math.sin(TAU * i / sides), 0.12), hz * sgn_pow(math.cos(TAU * i / sides), 0.12)) for i in range(sides)])
    for j in range(1, len(rings)):
        for i in range(sides):
            k = (i + 1) % sides
            p.quad(rings[j - 1][i], rings[j - 1][k], rings[j][k], rings[j][i], "sack", (0.0, 0.0, 0.0))
    fan_out(p, rings[0], (-0.46, 0.0, 0.0), "sack", (-1.0, 0.0, 0.0))  # the folded ends, gathered to a tuck
    fan_out(p, rings[-1], (0.46, 0.0, 0.0), "sack", (1.0, 0.0, 0.0))
    for xs in (-0.28, 0.28):  # two ropes, round the bale and into it
        hy, hz = half(xs)
        loop = []
        for i in range(16):
            th = TAU * i / 16
            loop.append((xs, 0.985 * hy * sgn_pow(math.sin(th), 0.12), 0.985 * hz * sgn_pow(math.cos(th), 0.12)))
        tube(p, loop, 0.028, "leather~2", 5, closed=True)
    for j in range(8):  # the seam over the top
        x0, x1 = -0.5 + j / 8, -0.5 + (j + 1) / 8
        h0, h1 = half(x0)[0] + 0.002, half(x1)[0] + 0.002
        out_quad(p, (x0, h0, -0.03), (x1, h1, -0.03), (x1, h1, 0.03), (x0, h0, 0.03), "sack~-2", (0.0, 1.0, 0.0))
    return p


def pieces():
    kit.STANDS.update({"armchair", "side_table", "lectern", "poorbox", "anvil"})  # these stand on a floor, which darkens their feet
    return [armchair(), side_table(), lectern(), poorbox(), anvil(), vault_door(), bale()]
