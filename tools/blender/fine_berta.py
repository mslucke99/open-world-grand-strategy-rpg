"""Berta for the detailed set. The same pieces on the same joints as berta.py, cut again where rounding was not enough:
narrower in the arm and waist, a cape that covers the shoulders, folds that fall, hair that follows her head, a plait.
"""
import math

import berta
from kit import Part, add, mul, spline

TAU = math.tau
COLS, ROWS = 2, 2
IN = 0.028  # how far her arms are drawn in towards her, inside joints that stay where the game has them


def _faces():
    """The plain rings with the groove that the old mouth sat in filled: the new lips sit on her face, not in a trench."""
    faces = {name: list(ring) for name, ring in berta.FACE.items()}
    for j in range(5):
        x, y, z = faces["mouth"][j]
        level = (faces["lower"][j][2] + faces["upper"][j][2]) / 2
        faces["mouth"][j] = (x, y, z + (level - z) * (0.5 if j < 2 else 1.0))
    return faces


def _grid():
    """Her face again, with a rounded step between every two points of the plain one, round it and up it."""
    faces = _faces()
    round_ = [spline(faces[name], COLS) for name in berta.RINGS]
    cols = [spline([ring[j] for ring in round_], ROWS) for j in range(len(round_[0]))]
    return [[col[i] for col in cols] for i in range(len(cols[0]))]


def _quads(grid, s):
    """(a, b, c, d, ring, column) for one side of the head, numbered as the plain rings are."""
    rows = [[(x * s, y, z) for x, y, z in row] for row in grid]
    for i in range(1, len(rows)):
        for k in range(len(rows[0]) - 1):
            yield rows[i - 1][k], rows[i - 1][k + 1], rows[i][k + 1], rows[i][k], (i - 1) // ROWS + 1, k // COLS


def head():
    p = Part("head", seed=21)
    p.soft = {"skin", "lip", "hair", "steel", "brass", "leather"}
    grid = _grid()
    top, jaw = grid[-1], grid[0]
    for s in (1, -1):
        for a, b, c, d, i, j in _quads(grid, s):
            hi = berta.RINGS[i]
            slot = "skin~-1" if (hi == "upper" and j == 2) or (hi == "above" and j in (1, 2, 3)) else "skin"
            p.quad(a, b, c, d, slot, berta._inside(berta._mid(a, b, c, d)))
        flip = lambda q: (q[0] * s, q[1], q[2])
        for k in range(len(top) - 1):
            p.tri(flip(top[k]), flip(top[k + 1]), (0, .338, .004), "skin", (0, .2, 0))
            p.tri(flip(jaw[k]), flip(jaw[k + 1]), (0, .055, .0), "skin~-2", (0, .2, 0))
    for s in (1, -1):
        berta.eye(p, s)
        ear = [(.112 * s, .128, .008), (.124 * s, .140, .022), (.126 * s, .178, .026), (.119 * s, .194, .010), (.114 * s, .176, -.008), (.112 * s, .146, -.008)]
        p.fan(ear, (.121 * s, .160, .008), "skin~-3", (.2 * s, .16, 0))
        p.tube(ear + ear[:1], .0042, "skin~-1", 5, caps=False)  # the rim of the ear
        p.ball((.0080 * s, .1080, -.1190), .0030, "lip~-8", 5, (1.0, 0.55, 0.8))
        p.ball((.0110 * s, .1150, -.1215), .0075, "skin", 6, (1.0, 0.8, 0.8))  # the wings of the nose
    # lips, thick in the middle and running out to the corners
    p.tube([(-.034, .0800, -.1060), (-.020, .0840, -.1140), (-.007, .0858, -.1160), (0, .0838, -.1160), (.007, .0858, -.1160), (.020, .0840, -.1140), (.034, .0800, -.1060)],
           [.0008, .0036, .0048, .0042, .0048, .0036, .0008], "lip~-1", 6)
    p.tube([(-.032, .0795, -.1060), (-.018, .0738, -.1138), (0, .0722, -.1160), (.018, .0738, -.1138), (.032, .0795, -.1060)], [.0008, .0048, .0058, .0048, .0008], "lip~1", 6)
    p.tube([(-.034, .0802, -.1070), (-.018, .0794, -.1165), (0, .0790, -.1184), (.018, .0794, -.1165), (.034, .0802, -.1070)], [.0008, .0016, .0018, .0016, .0008], "lip~-12", 4)
    hair(p, grid)
    plait(p)
    berta.kettle(p)
    return p


# Where her hair stops behind: (how far round, how many rings up from the jaw). 5 is the side of her head, 9 the middle of
# the back. High over the ear, then down behind it to a soft point where it is gathered into the plait.
NAPE = [(5.0, 8.3), (6.0, 7.6), (7.0, 4.7), (8.0, 3.4), (9.0, 2.3)]


def _edge(u):
    for (u0, v0), (u1, v1) in zip(NAPE, NAPE[1:]):
        if u <= u1:
            return v0 + (v1 - v0) * max(u - u0, 0.0) / (u1 - u0)
    return NAPE[-1][1]


def _on(grid, s, u, v):
    """The point of her head that far round and that far up, on side s. u and v need not fall on the grid."""
    x, y = min(u * COLS, len(grid[0]) - 1.001), min(v * ROWS, len(grid) - 1.001)
    k, i = int(x), int(y)
    low = add(mul(grid[i][k], 1 - (x - k)), mul(grid[i][k + 1], x - k))
    high = add(mul(grid[i + 1][k], 1 - (x - k)), mul(grid[i + 1][k + 1], x - k))
    q = add(mul(low, 1 - (y - i)), mul(high, y - i))
    return (q[0] * s, q[1], q[2])


def hair(p, grid):
    centre = (0.0, 0.19, 0.0)

    def lift(q, far=0.012):
        out = (q[0] - centre[0], q[1] - centre[1], q[2] - centre[2])
        return add(q, mul(out, far / math.sqrt(sum(v * v for v in out))))

    def lock(q):
        p.quad(*q, "hair~%d" % [0, 1, 0, -1, 0, 1][int(abs(q[0][0]) * 130 + abs(q[0][2]) * 70) % 6], berta._inside(berta._mid(*q)))

    for s in (1, -1):
        # the front and temples, as the plain set has them
        for a, b, c, d, i, j in _quads(grid, s):
            if j < 5 and (i >= 14 or (i == 13 and j >= 3)):
                lock((lift(a), lift(b), lift(c), lift(d)))
        # the back, cut to the line of the nape: it lies down to the skin where it ends
        for k in range(5 * COLS, len(grid[0]) - 1):
            u0, u1 = k / COLS, (k + 1) / COLS
            e0, e1 = _edge(u0), _edge(u1)
            for i in range(1, len(grid)):
                va, vb = max((i - 1) / ROWS, e0), max((i - 1) / ROWS, e1)
                vd, vc = max(i / ROWS, e0), max(i / ROWS, e1)
                if vd <= va and vc <= vb:
                    continue
                q = [lift(_on(grid, s, u, v), 0.004 + 0.008 * min(v - e, 1.0)) for u, v, e in ((u0, va, e0), (u1, vb, e1), (u1, vc, e1), (u0, vd, e0))]
                if vd <= va:
                    p.tri(q[0], q[1], q[2], "hair", berta._inside(berta._mid(*q)))
                elif vc <= vb:
                    p.tri(q[0], q[1], q[3], "hair", berta._inside(berta._mid(*q)))
                else:
                    lock(tuple(q))
        # strands drawn back and down into the plait
        for n, way in enumerate([[(5.2, 10.2), (6.4, 8.8), (7.8, 6.4), (8.85, 4.3)], [(6.0, 11.8), (7.0, 9.8), (8.0, 6.8), (8.9, 4.5)],
                                 [(5.7, 8.7), (6.8, 7.0), (7.9, 5.0), (8.9, 3.7)], [(7.6, 4.3), (8.3, 3.8), (8.95, 3.6)],
                                 [(7.6, 12.6), (8.3, 9.6), (8.9, 6.0)]]):
            path = [lift(_on(grid, s, u, v), 0.0135) for u, v in way]
            p.tube(path, [0.0022] + [0.0062] * (len(path) - 2) + [0.0036], "hair~%d" % (1 if n % 2 else -1), 5)
        top = [(x * s, y, z) for x, y, z in grid[-1]]
        for k in range(len(top) - 1):
            p.tri(lift(top[k]), lift(top[k + 1]), (0, .352, .004), "hair", (0, .2, 0))
        # the two that never stay in
        p.tube([(.090 * s, .258, -.092), (.114 * s, .212, -.068), (.121 * s, .150, -.050), (.113 * s, .100, -.055), (.105 * s, .072, -.067)], [.009, .010, .0078, .0052, .0010], "hair~1", 5)
        p.tube([(.060 * s, .262, -.106), (.098 * s, .236, -.090), (.114 * s, .190, -.062)], [.008, .0085, .003], "hair~-1", 5)
    p.tube([(-.075, .252, -.098), (-.025, .266, -.114), (.040, .262, -.110), (.092, .244, -.084)], [.008, .014, .013, .006], "hair~1", 6)


def plait(p):
    path = [(0, .130, .122), (0, .086, .143), (0, .046, .153), (0, .008, .159), (0, -.031, .171), (0, -.070, .186), (0, -.110, .201), (0, -.150, .214),
            (0, -.190, .224), (0, -.232, .231), (0, -.272, .237)]
    for i in range(len(path) - 1):
        # each lock comes in from one side and passes under the next from the other
        side = 1 if i % 2 else -1
        k = 1.0 - i * 0.045
        a, b = path[i], path[i + 1]
        over = add(mul(add(a, b), 0.5), (side * .008 * k, 0, .007 * k))
        p.tube([add(a, (side * .030 * k, .012, -.004)), over, add(b, (-side * .010 * k, -.014, 0))], [.012 * k, .023 * k, .010 * k], "hair~%d" % (1 if i % 2 else -1), 7)
    p.tube([(0, -.280, .238), (0, -.318, .242)], [.020, .019], "trim", 7)
    p.tube([(0, -.318, .242), (0, -.352, .245), (0, -.382, .244)], [.017, .021, .003], "hair", 7)


# ---------------------------------------------------------------- the rest of her

# height, half across, half deep: in at the waist, and not so broad above it
TORSO = [(.93, .186, .146), (1.02, .174, .136), (1.10, .184, .146), (1.20, .214, .172), (1.29, .236, .184), (1.37, .244, .164), (1.44, .216, .134), (1.49, .132, .108), (1.515, .098, .092)]


def _front(y, x):
    """Where the front of her coat is, at this height and this far across."""
    rows = TORSO
    if y <= rows[0][0]:
        rx, rz = .212, .170  # the belt
    else:
        for (y0, x0, z0), (y1, x1, z1) in zip(rows, rows[1:]):
            if y <= y1:
                break
        t = min((y - y0) / (y1 - y0), 1.0)
        rx, rz = x0 + (x1 - x0) * t, z0 + (z1 - z0) * t
    return -rz * math.sqrt(max(1.0 - (x / rx) ** 2, 0.0))


def _cloth(p, a, b, c, d, slot, inside):
    """Cloth seen from both sides. The lining lies 3 mm in, so that each side shades as itself."""
    mid = berta._mid(a, b, c, d)
    p.quad(a, b, c, d, slot, inside)
    lining = [add(q, mul(tuple(i - v for i, v in zip(inside, q)), .003 / max(math.dist(inside, q), .02))) for q in (a, b, c, d)]
    p.quad(*lining, "%s~-7" % slot.split("~")[0], add(inside, mul(tuple(v - i for v, i in zip(mid, inside)), 3.0)))


def _fall(p, rows, slot, sides, folds, deep, a0=0.0, a1=360.0, open_front=0):
    """Cloth that hangs in folds. rows: (y, z, half across, half deep), foot first; the folds are `deep` at the foot."""
    foot, head_ = rows[0][0], rows[-1][0]
    fine = spline(rows, 2) if len(rows) > 2 else rows

    def at(row, n):
        a = math.radians(a0 + (a1 - a0) * n / sides)
        amp = deep * (1.0 - 0.85 * (row[0] - foot) / max(head_ - foot, 0.01))
        k = 1.0 + amp * math.sin(n * TAU * folds / sides)
        return (math.cos(a) * row[2] * k, row[0], row[1] + math.sin(a) * row[3] * k)

    for j in range(1, len(fine)):
        mid = (0, (fine[j - 1][0] + fine[j][0]) / 2, (fine[j - 1][1] + fine[j][1]) / 2)
        for n in range(sides):
            if open_front and n in [(sides * 3 // 4 - open_front + i) % sides for i in range(open_front * 2)]:
                continue
            _cloth(p, at(fine[j - 1], n), at(fine[j - 1], n + 1), at(fine[j], n + 1), at(fine[j], n), slot, mid)


def body():
    p = Part("body", seed=31)
    p.loft([(0, 1.43, 0, .080, .078), (0, 1.57, -.008, .086, .078)], "skin~-1", 10, caps=False)
    p.loft([(0, y, 0, x, z) for y, x, z in TORSO], "coat", 14, phase=0.5)
    _fall(p, [(1.486, .004, .113, .105), (1.548, .004, .100, .094)], "coat~2", 28, 0, 0.0, open_front=1)
    p.box((.058, 1.522, -.080), (.040, .030, .008), "coat~-2", (0, -.62, .12))         # where Joan has mended it
    for dx in (-.014, 0, .014):
        p.box((.058 + dx * .8, 1.537, -.084 + dx * .55), (.003, .012, .003), "linen", (0, -.62, .3))
    p.loft([(0, 1.478, -.004, .118, .112), (0, 1.505, -.006, .112, .106), (0, 1.522, -.004, .094, .090)], "trim~-8", 12, rough=0.03, caps=False)
    p.ball((.004, 1.468, -.124), .028, "trim~-10", 6, (1.2, 0.85, 0.7))
    # the coat below the belt, open at the front to walk in
    skirt = [(.43, .012, .292, .236), (.56, .008, .266, .214), (.72, 0, .236, .188), (.87, 0, .204, .162), (.95, 0, .188, .148)]
    _fall(p, skirt, "coat", 36, 9, 0.055, open_front=1)
    _fall(p, [(.424, .012, .297, .241), (.476, .011, .287, .232)], "coat~-4", 36, 9, 0.053, open_front=1)
    p.loft([(0, .46, .012, .232, .184), (0, .72, 0, .206, .160), (0, .90, 0, .172, .134)], "hose~-2", 12)   # what the split shows
    # down the front
    p.tube([(0, y, _front(y, 0) - .002) for y in (1.475, 1.36, 1.27, 1.17, 1.06, .955)], .011, "coat~-5", 4)
    for y in (1.335, 1.240, 1.145, 1.050):
        z = _front(y, 0) - .010
        p.tube([(-.040, y, _front(y, .040) - .006), (0, y, z), (.040, y, _front(y, .040) - .006)], .0080, "brass~-2", 6)
        for x in (-.040, .040):
            p.ball((x, y, _front(y, x) - .007), .011, "leather", 5)
    # two pockets, stitched round
    for s in (-1, 1):
        flap = [(s * x, 1.215, _front(1.215, x) - .003) for x in (.070, .110, .150)]
        p.tube(flap, .0060, "coat~-4", 4)
        p.tube([(q[0], q[1] - .016, q[2] - .001) for q in flap], .0024, "coat~3", 4)
    # belt, buckle and what hangs from it
    p.loft([(0, .872, 0, .212, .170), (0, .948, 0, .196, .156)], "leather", 16, phase=0.5, caps=False)
    for y in (.880, .940):
        p.loft([(0, y - .003, 0, .213 - (y - .872) * .2, .171 - (y - .872) * .18), (0, y + .003, 0, .213 - (y - .872) * .2, .171 - (y - .872) * .18)], "leather~5", 16, phase=0.5, caps=False)
    for x, y, w, h in ((0, .937, .076, .012), (0, .883, .076, .012), (-.033, .910, .012, .050), (.033, .910, .012, .050), (0, .910, .010, .050)):
        p.box((x, y, -.174), (w, h, .014), "brass", chamfer=.003)
    p.box((.203, .815, .022), (.070, .135, .130), "leather~2", (0, 0, .10), chamfer=.018)
    p.box((.226, .860, .022), (.040, .052, .138), "leather~-2", (0, 0, .10), chamfer=.012)
    p.ball((.249, .845, .022), .011, "brass", 5)
    # a horn for waking everybody, on a strap across her: its top end goes under the cape
    path = [(-.105, 1.405), (-.060, 1.315), (.010, 1.205), (.080, 1.085), (.145, .980), (.200, .903)]
    p.tube([(x, y, _front(y, x) - .012) for x, y in path], .010, "leather~-1", 5)
    p.tube([(.200, .905, -.118), (.232, .842, -.140), (.246, .775, -.128), (.246, .715, -.092), (.236, .672, -.048)], [.014, .022, .030, .038, .046], "linen~-4", 9)
    p.tube([(.236, .678, -.056), (.233, .662, -.034)], .052, "brass", 9)
    p.tube([(.224, .862, -.135), (.232, .842, -.140)], .028, "brass~-3", 9)
    # a cape over the shoulders, wide enough to take in the tops of her arms, its hem cut from the same rings
    cape = [(1.362, .008, .326, .196), (1.420, .010, .308, .184), (1.466, .012, .264, .162), (1.502, .010, .136, .117)]
    _fall(p, cape, "cloak", 40, 8, 0.012)
    _fall(p, [(1.354, .008, .329, .199), (1.374, .008, .325, .196)], "cloak~-5", 40, 8, 0.012)
    # and down the back
    back = [(.50, .048, .292, .236), (.80, .036, .258, .198), (1.10, .020, .248, .170), (1.36, .012, .276, .176), (1.43, .012, .244, .162)]
    _fall(p, back, "cloak", 28, 6, 0.070, 22.0, 158.0)
    _fall(p, [(.494, .049, .297, .241), (.548, .047, .292, .235)], "cloak~-5", 28, 6, 0.069, 22.0, 158.0)
    for s in (1, -1):
        p.ball((.150 * s, 1.425, -.166), .022, "brass", 6, (1.0, 1.0, 0.5))
    p.tube([(-.150, 1.425, -.172), (-.074, 1.390, -.190), (0, 1.380, -.198), (.074, 1.390, -.190), (.150, 1.425, -.172)], .0048, "brass~-3", 5)
    return p


def _drawn_in(part, k, shoulder=False):
    """Slimmer sleeves, and the whole arm (hers is the left one: her body is on its +x side) a little nearer to her.
    shoulder: the top of the sleeve is drawn in further still, so that it stays under her cape."""
    def move(q, slot):
        t = min(max((q[1] + 0.13) / 0.08, 0.0), 1.0) if shoulder else 0.0
        slim = 1.0 if slot.startswith("skin") else k * (1.0 - 0.22 * t)
        return (q[0] * slim + IN + 0.022 * t, q[1], q[2] * slim)
    part.tris = [(move(a, s), move(b, s), move(c, s), s) for a, b, c, s in part.tris]
    return part


def pieces():
    a, f = _drawn_in(berta.arm(), 0.88, shoulder=True), _drawn_in(berta.fore(), 0.90)
    return [head(), body(), berta.leg(), a, f, a.mirrored("arm_r"), f.mirrored("fore_r"), brow("brow_l", -1), brow("brow_r", 1), lids()]


def brow(name, s):
    """Its own piece, so that it can lift and knit as the carved one does. About the middle of the brow; s: -1 left, 1 right."""
    p = Part(name)
    p.soft = {"hair"}
    p.tube([(-.023 * s, -.003, .000), (-.012 * s, .000, -.002), (.004 * s, .0035, -.001), (.016 * s, .0030, .002), (.027 * s, -.003, .009)],
           [.0030, .0046, .0042, .0028, .0008], "hair~-2", 5)
    return p


def lids():
    """Both upper lids, hung from their top edge: the game squashes them flat to open her eyes. In place of the carved boxes."""
    p = Part("lids")
    p.soft = {"skin"}
    steps, half = 8, 0.0245
    for s in (-1, 1):
        x0 = berta.EYE[0] * s
        edge = []
        for k in range(steps + 1):
            u = k / steps * 2.0 - 1.0
            edge.append((x0 + u * half, -0.0105 - 0.0130 * (1.0 - u * u), -0.0022 + 0.0034 * u * u))
        for a, b in zip(edge, edge[1:]):
            # a brow of skin above, curving out over the eye, and down to the lash
            mids = [(q[0], q[1] * 0.45, q[2] - 0.0016) for q in (a, b)]
            p.quad((a[0], 0.0, 0.0006), (b[0], 0.0, 0.0006), mids[1], mids[0], "skin~-1", (x0, -0.01, 0.1))
            p.quad(mids[0], mids[1], b, a, "skin~-2", (x0, -0.01, 0.1))
        p.tube([(q[0], q[1], q[2] - 0.0006) for q in edge], [0.0006] + [0.0014] * (steps - 1) + [0.0006], "hair~-4", 4)
    return p
