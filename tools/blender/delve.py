"""The things of the barrow and the cellars in src/gfx/deeps.gd: a skull, a long bone, an urn, a bandit's bed, the warden
of the barrow, the fire basket and the torch sconce. Written to match the drawing of each in the code, in the game's
coordinates (y up, the front of a thing towards +z, as Deeps draws them). Into assets/parts/fine/delve.glb.

Paint slots: `bone` (and `bone~-3` for the jaw, `bone~-1` for the upper face) and `pupil` for the dark of the sockets and
the nose; `glaze` for the urn, `ink` for its dark inside; `cord` for the straw pallet, `linen` for the pillow and ticking,
`dye` for the blanket, `straw` for the straw; `stone` and `ink` for the warden; `iron`, `wood` and `ink` for the sconce
and the basket. See README.md here.
"""
import math

from kit import Part, add, sub, mul, dot, norm, length

TAU = math.tau


def _centre(pts):
    n = float(len(pts))
    return (sum(q[0] for q in pts) / n, sum(q[1] for q in pts) / n, sum(q[2] for q in pts) / n)


def _ring_y(cx, y, cz, r, n=12):
    """A circle lying flat at height y, about the vertical axis through (cx, y, cz)."""
    return [(cx + r[0] * math.cos(TAU * i / n), y, cz + r[1] * math.sin(TAU * i / n)) for i in range(n)]


def _ring_z(cx, cy, z, r, n=12):
    """A circle lying in a plane of z, about the axis through (cx, cy, z)."""
    return [(cx + r[0] * math.cos(TAU * i / n), cy + r[1] * math.sin(TAU * i / n), z) for i in range(n)]


def _profile(rows, y):
    """The radius of a profile at height y, from (height, radius) rows."""
    for (y0, r0), (y1, r1) in zip(rows, rows[1:]):
        if y0 <= y <= y1:
            return r0 + (r1 - r0) * (y - y0) / (y1 - y0)
    return rows[-1][1]


def disc(p, ring, slot, normal):
    """A flat face closing a ring, looking along `normal`."""
    c = _centre(ring)
    for i in range(len(ring)):
        p.tri(ring[i], ring[(i + 1) % len(ring)], c, slot, sub(c, mul(normal, 0.3)))


def shell(p, rings, slot, inward=False, slot_of=None):
    """Joins rings, each a circle about one axis. Faces point outwards, or inwards (a cup, a hollow) if `inward`."""
    for j in range(len(rings) - 1):
        a, b = rings[j], rings[j + 1]
        ca, cb = _centre(a), _centre(b)
        axis = norm(sub(cb, ca)) if length(sub(cb, ca)) > 1e-9 else (0.0, 1.0, 0.0)
        mid = mul(add(ca, cb), 0.5)
        n = len(a)
        for i in range(n):
            k = (i + 1) % n
            cen = _centre([a[i], a[k], b[k], b[i]])
            if inward:
                radial = sub(cen, mid)
                radial = sub(radial, mul(axis, radial[0] * axis[0] + radial[1] * axis[1] + radial[2] * axis[2]))
                inside = add(cen, mul(norm(radial), 0.3))
            else:
                inside = mid
            p.quad(a[i], a[k], b[k], b[i], slot_of(i, j) if slot_of else slot, inside)


def ellipsoid(p, c, r, slot, n, m, warp=None, slot_of=None):
    """An ellipsoid about c with radii r: n round, m from top to bottom. warp moves each corner; slot_of(centre) names the
    slot of a quad. Every quad is kept, so the surface stays closed."""
    grid = []
    for j in range(m + 1):
        th = math.pi * j / m
        row = []
        for i in range(n):
            ph = TAU * i / n
            q = (c[0] + r[0] * math.sin(th) * math.cos(ph), c[1] + r[1] * math.cos(th), c[2] + r[2] * math.sin(th) * math.sin(ph))
            row.append(warp(q) if warp else q)
        grid.append(row)
    for j in range(m):
        for i in range(n):
            k = (i + 1) % n
            q = [grid[j][i], grid[j][k], grid[j + 1][k], grid[j + 1][i]]
            p.quad(q[0], q[1], q[2], q[3], slot_of(_centre(q)) if slot_of else slot, c)


def torus(p, c, big, small, slot, n=12, m=3):
    """A hoop about the vertical axis through c, `big` across to the middle of its ring, `small` thick."""
    def at(u, v):
        return (c[0] + (big + small * math.cos(v)) * math.cos(u), c[1] + small * math.sin(v), c[2] + (big + small * math.cos(v)) * math.sin(u))
    for i in range(n):
        for j in range(m):
            u0, u1 = TAU * i / n, TAU * (i + 1) / n
            v0, v1 = TAU * j / m, TAU * (j + 1) / m
            inside = (c[0] + big * math.cos((u0 + u1) / 2), c[1], c[2] + big * math.sin((u0 + u1) / 2))
            p.quad(at(u0, v0), at(u1, v0), at(u1, v1), at(u0, v1), slot, inside)


# ---- the skull: one skin. A grid of rings is the cranium and the face together; the sockets are cut into it and pressed in,
# the nose is pressed in and dark, the upper teeth follow the curve of the jaw, and the lower jaw is a U-shaped band.

SKULL_C = (0.0, 0.125, -0.005)  # the centre of the cranium
SKULL_ROWS = 12  # rings from the top of the head down to the bottom of the skin
SKULL_COLS = [0, 10, 20, 30, 45, 67.5, 90, 112.5, 135, 157.5, 180, -157.5, -135, -112.5, -90, -67.5, -45, -30, -20, -10]  # degrees: dense at the front
SOCKET_COLS = (2, 18)  # the columns of the centres of the two sockets: 20 degrees either side of the front
SOCKET_ROW = 6  # the ring on the level of the eyes


def _skull_point(j, i):
    """A point on the skin: ring j from the top, column i. Front is +z, x across, y up, in metres."""
    th = math.pi * j / SKULL_ROWS
    ph = math.radians(SKULL_COLS[i])
    y = 0.125 + 0.125 * math.cos(th)
    s = math.sin(th)
    sp, cp = math.sin(ph), math.cos(ph)
    x = 0.115 * s * sp  # half as wide as 1.25 times its length, which is 0.29
    z = 0.145 * s * cp - 0.005
    x *= 1.0 - 0.05 * cp  # the back of the head is a little wider than the front
    x *= 1.0 - 0.10 * math.exp(-((y - 0.175) / 0.05) ** 2) * sp * sp  # the temples, pressed in above the ears
    x *= 1.0 + 0.05 * math.exp(-((y - 0.095) / 0.03) ** 2) * max(cp, 0.0) * sp * sp  # the cheekbones, pulled out
    k = min(max((0.085 - y) / 0.05, 0.0), 1.0)
    x *= 1.0 - 0.22 * k  # below the nose the upper jaw narrows
    kf = min(max((0.16 - y) / 0.08, 0.0), 1.0)
    z += 0.018 * kf * max(cp, 0.0)  # the forehead goes over into the face, with no step
    kb = min(max((0.04 - y) / 0.04, 0.0), 1.0)
    x *= 1.0 - 0.3 * kb  # the bottom of the face goes in behind the lower jaw
    z *= 1.0 - 0.3 * kb
    if j == SOCKET_ROW - 1 and i in (1, 2, 3, 17, 18, 19):
        z += 0.005  # the brow: the top of each socket's ring pulled forward
    if i == 0 and j in (7, 8):
        z -= 0.012 if j == 7 else 0.008  # the nose, pressed in
    return (x, y, z)


def _band(path, k, t, h):
    """The four corners of a band's cross-section at path point k: outer and inner, top and bottom (o_top, o_bot, i_top, i_bot)."""
    a = path[max(k - 1, 0)]
    b = path[min(k + 1, len(path) - 1)]
    T = norm(sub(b, a))
    N = norm((-T[2], 0.0, T[0]))
    P = path[k]

    def at(side, dy):
        return add(add(P, mul(N, side * t / 2.0)), (0.0, dy * h / 2.0, 0.0))

    return at(1, 1), at(1, -1), at(-1, 1), at(-1, -1)


def skull_part():
    p = Part("skull")
    p.soft |= {"bone"}
    ncol = len(SKULL_COLS)
    V = [[_skull_point(j, i) for i in range(ncol)] for j in range(SKULL_ROWS + 1)]
    # the sockets: a block of four quads, three rings by three columns, is left out of the skin. Its eight corners on the
    # skin are the rim of the socket, and the centre vertex goes
    cut = set()
    for c in SOCKET_COLS:
        for i in (c - 1, c):
            for j in (SOCKET_ROW - 1, SOCKET_ROW):
                cut.add((j, i % ncol))
    nose = {(7, 0), (7, ncol - 1)}  # the two quads under the sockets, between them, for the nose
    for j in range(SKULL_ROWS):
        for i in range(ncol):
            if (j, i) in cut:
                continue
            k = (i + 1) % ncol
            slot = "pupil" if (j, i) in nose else "bone"
            p.quad(V[j][i], V[j][k], V[j + 1][k], V[j + 1][i], slot, SKULL_C)
    for c in SOCKET_COLS:
        ring = [(SOCKET_ROW - 1, c - 1), (SOCKET_ROW - 1, c), (SOCKET_ROW - 1, c + 1), (SOCKET_ROW, c + 1),
                (SOCKET_ROW + 1, c + 1), (SOCKET_ROW + 1, c), (SOCKET_ROW + 1, c - 1), (SOCKET_ROW, c - 1)]
        outer = [V[j][i % ncol] for j, i in ring]
        pc = V[SOCKET_ROW][c]
        nc = norm(sub(pc, SKULL_C))  # out of the skin at the socket
        floor = sub(pc, mul(nc, 0.045))  # the dark bottom, 4.5 cm in
        inner = [sub(add(pc, mul(sub(o, pc), 0.75)), mul(nc, 0.03)) for o in outer]  # a ring three quarters the size, 3 cm in
        for k in range(8):
            k2 = (k + 1) % 8
            cen = _centre([outer[k], outer[k2], inner[k2], inner[k]])
            v = sub(cen, pc)
            radial = sub(v, mul(nc, dot(v, nc)))
            p.quad(outer[k], outer[k2], inner[k2], inner[k], "bone~-1", add(cen, mul(norm(radial), 0.2)))  # the walls face in
            p.tri(inner[k], inner[k2], floor, "pupil", sub(floor, mul(nc, 0.3)))  # the dark bottom
    # the upper teeth: nine, following the curve of the jaw, hanging from the skin
    for k in range(9):
        x = -0.05 + 0.0125 * k
        z = 0.126 - 8.0 * x * x
        p.box((x, 0.055, z), (0.0115, 0.014, 0.012), "bone~2", rot=(0.0, -math.atan(-16.0 * x), 0.0))
    # the lower jaw: a U-shaped band, about 2.5 times as high as it is thick, with its two branches up under the ears
    path = [(-0.104, 0.10, -0.06), (-0.10, 0.05, -0.05), (-0.08, 0.025, 0.03), (-0.04, 0.02, 0.11), (0.0, 0.02, 0.125),
            (0.04, 0.02, 0.11), (0.08, 0.025, 0.03), (0.10, 0.05, -0.05), (0.104, 0.10, -0.06)]
    t, h = 0.014, 0.034
    cs = [_band(path, k, t, h) for k in range(len(path))]
    for k in range(len(path) - 1):
        ot0, ob0, it0, ib0 = cs[k]
        ot1, ob1, it1, ib1 = cs[k + 1]
        mid = mul(add(path[k], path[k + 1]), 0.5)
        p.quad(ob0, ob1, ot1, ot0, "bone~-3", mid)  # outside
        p.quad(ot0, ot1, it1, it0, "bone~-3", mid)  # top
        p.quad(it0, it1, ib1, ib0, "bone~-3", mid)  # inside
        p.quad(ib0, ib1, ob1, ob0, "bone~-3", mid)  # bottom
    for k, ahead in ((0, 1), (len(path) - 1, len(path) - 2)):
        ot, ob, it, ib = cs[k]
        T = norm(sub(path[ahead], path[k]))
        p.quad(ob, ib, it, ot, "bone~-3", add(path[k], mul(T, 0.02)))  # the ends of the band
    return p


# ---- the long bone: a shaft along x with two knuckles of two knobs at each end

def bone_part():
    p = Part("bone")
    p.soft |= {"bone"}
    p.tube([(-0.27, 0.0, 0.0), (0.27, 0.0, 0.0)], [0.030, 0.026], "bone", sides=6)
    for x in (-0.27, 0.27):
        for z in (-0.028, 0.028):
            ellipsoid(p, (x, 0.0, z), (0.04, 0.04, 0.04), "bone", 6, 3)
    return p


# ---- the urn: a foot, a belly with bands, a shoulder, a neck, a thick lip, dark inside, two loop handles

URN = [(0.00, 0.12), (0.03, 0.13), (0.07, 0.18), (0.16, 0.235), (0.26, 0.25), (0.36, 0.20), (0.44, 0.12), (0.50, 0.105), (0.55, 0.125), (0.60, 0.15)]
URN_IN = [(0.60, 0.125), (0.50, 0.095), (0.42, 0.090), (0.40, 0.090)]


def urn_part():
    p = Part("urn")
    p.soft |= {"glaze"}
    outer = [_ring_y(0.0, y, 0.0, (r, r), 12) for y, r in URN]
    shell(p, outer, "glaze")
    disc(p, outer[0], "glaze", (0.0, -1.0, 0.0))
    # the top of the lip, an annulus between the outside and the mouth
    inner_top = _ring_y(0.0, 0.60, 0.0, (0.125, 0.125), 12)
    for i in range(12):
        k = (i + 1) % 12
        p.quad(outer[-1][i], outer[-1][k], inner_top[k], inner_top[i], "glaze", (0.0, 0.0, 0.0))  # looks up, from below
    # the inside of the mouth, going down into the dark
    inner = [_ring_y(0.0, y, 0.0, (r, r), 12) for y, r in URN_IN]
    shell(p, inner, "ink", inward=True)
    disc(p, inner[-1], "ink", (0.0, 1.0, 0.0))
    # two bands round the belly
    for y0 in (0.11, 0.22):
        band = [_ring_y(0.0, y0, 0.0, (_profile(URN, y0) + 0.01,) * 2, 12), _ring_y(0.0, y0 + 0.03, 0.0, (_profile(URN, y0 + 0.03) + 0.01,) * 2, 12)]
        shell(p, band, "glaze~-3")
    # two loop handles, from the neck out and down to the shoulder, one each side
    for s in (1.0, -1.0):
        p.tube([(s * 0.10, 0.50, 0.0), (s * 0.20, 0.48, 0.0), (s * 0.22, 0.42, 0.0), (s * 0.19, 0.37, 0.0)], 0.018, "glaze", sides=4)
    return p


# ---- the bandit's bed: a pallet, ticking, a blanket rumpled over the near edge, a dented pillow

def bed_part():
    p = Part("bandit_bed")
    p.soft |= {"linen", "dye"}
    p.box((0.0, 0.07, 0.0), (1.9, 0.12, 0.8), "cord", chamfer=0.012)
    p.box((0.0, 0.135, 0.0), (1.76, 0.03, 0.72), "linen~-2", chamfer=0.01)
    for z in (-0.24, 0.24):  # the seams of the ticking, where the blanket does not cover them
        p.box((-0.68, 0.154, z), (0.46, 0.006, 0.02), "linen~-4")
    for x in (-0.80, -0.70, -0.60, -0.50):  # straw pushed out through the ticking, at both sides
        for s in (-1.0, 1.0):
            p.tube([(x, 0.10, s * 0.36), (x + 0.02, 0.15, s * 0.47)], 0.005, "straw", sides=3)
    # the blanket: a sheet with a few heaps, and down over the near edge of the pallet at x = 0.95
    nx, nz = 14, 8
    xs = [-0.45 + 1.40 * i / nx for i in range(nx + 1)]
    zs = [-0.42 + 0.84 * j / nz for j in range(nz + 1)]

    def top(x, z):
        return 0.19 + 0.022 * math.sin(6.0 * x + 0.4) * math.cos(8.0 * z) + 0.012 * math.sin(13.0 * x + 2.0 * z)  # always above the ticking

    def hem(x, z):
        return 0.07 + 0.02 * math.sin(9.0 * x + 5.0 * z)  # where the sides of the sheet end, uneven

    grid = [[(x, top(x, z), z) for z in zs] for x in xs]
    for i in range(nx):
        for j in range(nz):
            q = [grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]]
            c = _centre(q)
            p.quad(q[0], q[1], q[2], q[3], "dye", (c[0], c[1] - 0.3, c[2]))  # the cloth lies on the pallet: its inside is under it
    # the sides of the sheet, down past the pallet's top to the hem; each faces out, so its inside is towards the bed
    for ring, away in [([grid[i][0] for i in range(nx + 1)], (0.0, 0.0, 1.0)), ([grid[i][-1] for i in range(nx + 1)], (0.0, 0.0, -1.0)),
                       ([grid[0][j] for j in range(nz + 1)], (1.0, 0.0, 0.0))]:
        for a, b in zip(ring, ring[1:]):
            lo_a, lo_b = (a[0], hem(a[0], a[2]), a[2]), (b[0], hem(b[0], b[2]), b[2])
            c = _centre([a, b, lo_b, lo_a])
            p.quad(a, b, lo_b, lo_a, "dye", (c[0] + 0.3 * away[0], c[1], c[2] + 0.3 * away[2]))
    # the drape over the corner, down the outside of the pallet
    edge = [(0.95, top(0.95, z), z) for z in zs]
    curve = [(0.99, 0.13), (1.0, 0.09), (1.0, 0.04)]
    rows = [edge] + [[(x, y, z) for z in zs] for (x, y) in curve]
    for j in range(len(rows) - 1):
        for i in range(nz):
            q = [rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i]]
            c = _centre(q)
            p.quad(q[0], q[1], q[2], q[3], "dye", (c[0] - 0.6, c[1] - 0.3, c[2]))  # outwards, away from the bed
    # the two ends of the drape: closed with a fan, so that nothing is open at the sides
    for z, away in ((zs[0], -1.0), (zs[-1], 1.0)):
        chain = [(0.95, top(0.95, z), z), (0.99, 0.13, z), (1.0, 0.09, z), (1.0, 0.04, z)]
        centre = (0.975, 0.11, z)
        for k in range(len(chain) - 1):
            p.tri(chain[k], chain[k + 1], centre, "dye", (centre[0], centre[1], z - 0.3 * away))
        p.tri(chain[-1], chain[0], centre, "dye", (centre[0], centre[1], z - 0.3 * away))

    # the pillow, dented in the middle
    def dent(q):
        if q[1] <= 0.18:
            return q
        return (q[0], q[1] - 0.03 * math.exp(-((q[0] + 0.76) ** 2 / 0.03 + q[2] ** 2 / 0.05)), q[2])
    ellipsoid(p, (-0.76, 0.18, 0.0), (0.17, 0.07, 0.30), "linen", 12, 6, warp=dent)
    return p


# ---- the warden: a robed figure with a cape, a hood with a dark opening and a cowl, sleeves, and two hands on a long
# sword point down

def warden_part():
    p = Part("warden")
    p.soft |= {"stone"}
    n = 32

    def fold_ring(y, r0, amp):
        ring = []
        for i in range(n):
            a = TAU * i / n
            k = 1.0 + amp * math.cos(8.0 * a + 1.5 * y)  # eight folds that drift as they go down
            ring.append((math.cos(a) * r0 * k, y, math.sin(a) * r0 * k))
        return ring

    # the robe: a bell from the plinth to the shoulders, with the folds deep at the hem and fading upward
    rows = [(0.40, 0.46), (0.90, 0.40), (1.40, 0.35), (1.90, 0.30)]
    robe = [fold_ring(y, _profile(rows, y), 0.07 * (1.0 - 0.6 * (y - 0.40) / 1.50)) for y in [0.40 + 1.50 * i / 7 for i in range(8)]]
    shell(p, robe, "stone")
    disc(p, robe[0], "stone", (0.0, -1.0, 0.0))
    # the cape over the shoulders, as the drawing has it: wide at the top of the robe, narrowing to the neck
    cape_rows = [(1.80, 0.36), (1.95, 0.42), (2.10, 0.36), (2.26, 0.20)]
    cape = [fold_ring(y, _profile(cape_rows, y), 0.04) for y in [1.80, 1.87, 1.95, 2.02, 2.10, 2.18, 2.26]]
    shell(p, cape, "stone")
    # the hood: a ball, with its opening pressed in at the front and dark inside
    def opening(q):
        if q[2] <= 0.0:
            return q
        u, v = q[0] / 0.12, (q[1] - 2.42) / 0.14
        w = min(max((1.25 - math.sqrt(u * u + v * v)) / 0.25, 0.0), 1.0)
        return (q[0], q[1], q[2] - 0.03 * w)

    def dark(c):
        return "ink" if c[2] > 0.0 and math.sqrt(((c[0]) / 0.12) ** 2 + ((c[1] - 2.42) / 0.14) ** 2) < 1.0 else "stone~-2"

    ellipsoid(p, (0.0, 2.42, 0.0), (0.26, 0.312, 0.26), "stone~-2", 16, 8, warp=opening, slot_of=dark)
    # a cowl rim standing proud round the opening
    rim = [(0.125 * math.cos(TAU * i / 12), 2.42 + 0.15 * math.sin(TAU * i / 12), 0.245) for i in range(12)]
    p.tube(rim + [rim[0]], 0.018, "stone~2", sides=4, caps=False)
    # the arms: from the shoulders to the hands on the grip, with a wide cuff at each wrist
    for s in (-1.0, 1.0):
        shoulder, hand = (s * 0.40, 1.98, 0.0), (s * 0.035, 1.37, 0.47)
        p.tube([shoulder, hand], [0.12, 0.095], "stone", sides=6)
        wrist = (shoulder[0] + (hand[0] - shoulder[0]) * 0.78, shoulder[1] + (hand[1] - shoulder[1]) * 0.78, shoulder[2] + (hand[2] - shoulder[2]) * 0.78)
        length_arm = math.sqrt(sum((hand[i] - shoulder[i]) ** 2 for i in range(3)))
        along = tuple((hand[i] - shoulder[i]) / length_arm for i in range(3))
        p.tube([wrist, tuple(wrist[i] + 0.07 * along[i] for i in range(3))], 0.125, "stone~-2", sides=6)
        ellipsoid(p, hand, (0.055, 0.055, 0.055), "stone", 8, 5)
    # the sword, point down: a blade with a fuller down each face, a cross-guard at 1.27, a grip and a pommel
    blade = []
    for y, w, t in [(1.27, 0.07, 0.025), (0.72, 0.07, 0.025), (0.46, 0.05, 0.02), (0.40, 0.004, 0.003)]:
        ring = []
        for k in range(8):
            a = TAU * k / 8
            x, z = w * math.cos(a), t * math.sin(a)
            if k in (2, 6):  # the fullers: the middle of the front and of the back sunk in
                z *= 0.3
            ring.append((x, y, 0.48 + z))
        blade.append(ring)
    shell(p, blade, "stone~4", slot_of=lambda i, j: "stone~-3" if i in (1, 2, 5, 6) else "stone~4")
    p.box((0.0, 1.27, 0.48), (0.46, 0.09, 0.08), "stone~4", chamfer=0.01)
    p.tube([(0.0, 1.28, 0.48), (0.0, 1.44, 0.48)], 0.022, "stone~-3", sides=6)
    ellipsoid(p, (0.0, 1.47, 0.48), (0.04, 0.04, 0.04), "stone~4", 8, 4)
    return p


# ---- the fire basket: a solid iron pan under the coals, the bars and hoops above it, and four rods hanging up to where
# the chain starts

BASKET_TOP = 1.0  # the rods meet this far above the fire


def basket_part():
    p = Part("fire_basket")
    # the pan: outside, the floor underneath, inside, and the lip that the coals lie on
    shell(p, [_ring_y(0.0, -0.24, 0.0, (0.24, 0.24), 12), _ring_y(0.0, -0.10, 0.0, (0.30, 0.30), 12), _ring_y(0.0, 0.05, 0.0, (0.38, 0.38), 12)], "iron")
    disc(p, _ring_y(0.0, -0.24, 0.0, (0.24, 0.24), 12), "iron", (0.0, -1.0, 0.0))
    inner = [_ring_y(0.0, -0.22, 0.0, (0.22, 0.22), 12), _ring_y(0.0, -0.10, 0.0, (0.28, 0.28), 12), _ring_y(0.0, 0.05, 0.0, (0.36, 0.36), 12)]
    shell(p, inner, "iron~2", inward=True)
    disc(p, inner[0], "iron~2", (0.0, 1.0, 0.0))
    for i in range(12):
        k = (i + 1) % 12
        p.quad(_ring_y(0.0, 0.05, 0.0, (0.38, 0.38), 12)[i], _ring_y(0.0, 0.05, 0.0, (0.38, 0.38), 12)[k],
               inner[-1][k], inner[-1][i], "iron", (0.0, 0.0, 0.0))
    # eight bars, from the foot of the pan up past its lip, and three hoops round them
    for k in range(8):
        a = TAU * k / 8
        p.tube([(0.24 * math.cos(a), -0.24, 0.24 * math.sin(a)), (0.44 * math.cos(a), 0.12, 0.44 * math.sin(a))], 0.016, "iron", sides=4)
    for y in (-0.18, -0.02, 0.10):
        torus(p, (0.0, y, 0.0), 0.24 + 0.20 * (y + 0.24) / 0.36, 0.011, "iron~2", n=12, m=3)
    # four rods from the rim, on four bars, up to where the chain starts
    for k in range(4):
        a = TAU * k / 4
        p.tube([(0.42 * math.cos(a), 0.10, 0.42 * math.sin(a)), (0.0, BASKET_TOP, 0.0)], 0.018, "iron", sides=3)
    return p


# ---- the sconce: a plate on the wall with rivets and a bracket, and the torch, its head wrapped and charred

def sconce_part():
    p = Part("sconce")
    p.box((0.0, 0.0, 0.015), (0.14, 0.40, 0.05), "iron", chamfer=0.01)
    for x in (-0.05, 0.05):
        for y in (-0.15, 0.15):
            ellipsoid(p, (x, y, 0.05), (0.011, 0.011, 0.011), "iron~4", 5, 2)
    # the bracket, from the plate out to the cradle, and the cradle round the foot of the torch
    p.tube([(0.0, 0.10, 0.04), (0.0, -0.10, 0.10)], 0.015, "iron", sides=4)
    p.tube([(0.0, -0.10, 0.07), (0.0, -0.14, 0.08)], 0.05, "iron", sides=4)
    # the torch shaft, and the head on it: a lumpy wrap of rag, charred at the top, with bands that sink into it
    p.tube([(0.0, -0.12, 0.08), (0.0, 0.42, 0.34)], [0.04, 0.065], "wood", sides=6)
    head = [(0.36, 0.085), (0.39, 0.095), (0.42, 0.10), (0.45, 0.098), (0.48, 0.08)]
    rings = []
    for y, r in head:
        rings.append([(r * (1.0 + 0.06 * math.cos(3.0 * TAU * i / 8 + y * 9.0)) * math.cos(TAU * i / 8), y,
                       0.34 + r * (1.0 + 0.06 * math.cos(3.0 * TAU * i / 8 + y * 9.0)) * math.sin(TAU * i / 8)) for i in range(8)])
    shell(p, rings, "ink")
    disc(p, rings[0], "ink", (0.0, -1.0, 0.0))
    disc(p, rings[-1], "ink", (0.0, 1.0, 0.0))
    for y in (0.39, 0.42, 0.45):
        torus(p, (0.0, y, 0.34), 0.099, 0.012, "cord~-2", n=8, m=3)
    return p


def pieces():
    return [skull_part(), bone_part(), urn_part(), bed_part(), warden_part(), basket_part(), sconce_part()]
