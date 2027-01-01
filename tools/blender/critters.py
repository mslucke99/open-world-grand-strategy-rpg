"""The small beasts of the country, written to match src/world3d/critters.gd mesh().

Each beast is three or four objects: the body (`<kind>_body`), the head with its neck (`<kind>_head`), the legs
(`<kind>_legs`), and for some a variant only (`cow_spots`, `deer_antlers`). The game does not move these with a skeleton.
Its vertex shader bends the legs and the head by the alpha of each vertex colour, so the alpha is carried by the slot:

- `pelt`, `ink`, `tint`, `white`: alpha 1, the body. Never moved.
- `head` and its steps, and the head colours of that beast (`head_tint`, `head_horn`, `head_red`, `head_gold`, and
  `head_ink` for the sheep and the goat): alpha 0.8, the head and neck, which turn about the neck when it grazes.
- `leg_a` and `leg_b`: alpha 0.6 and 0.3, the two diagonal pairs of legs, which swing in opposite phase about HIP.

A leg is two parts. The shank, from the hoof up to the hip (HIP[kind]), is in `<kind>_legs` and swings. The thigh, from the
hip up into the body, is in `<kind>_body` and is the body's colour (`pelt`) and never moves: the shader moves nothing above
the hip, so the thigh stays put, and its top is a dome inside the body. Every thigh dome is checked against the body's own
shape at build time (`leg_inside`), so that a leg never stands beside the body.

A head slot that is not in the list for its beast would have alpha 1 and stay behind when the beast grazes, so
`chk()` checks every face against the family of its object. The eyes and nostrils use the `head` family in darker steps
("head~-26"), since no other head slot is dark enough for every beast.

Into assets/parts/fine/critters.glb. See README.md here.
"""
import math

from kit import Part, add, mul, norm, sub, turn

PI = math.pi
TAU = 2 * PI

# the slots that are soft-shaded, so the fur and skin read smoothly
SOFT = {"pelt", "ink", "tint", "white", "head", "head_ink", "head_tint", "head_horn", "head_red", "head_gold", "leg_a", "leg_b"}

# the head family that each beast may use: the colours it is painted in critters.gd _paint()
HEAD_FAMILY = {
    "hen": {"head", "head_red", "head_gold"},
    "cat": {"head"}, "dog": {"head"}, "rabbit": {"head"},
    "sheep": {"head", "head_ink", "head_tint", "head_horn"}, "goat": {"head", "head_ink", "head_tint", "head_horn"},
    "cow": {"head", "head_tint", "head_horn"}, "deer": {"head", "head_horn"},
}
BODY_FAMILY = {"pelt", "ink", "tint", "white"}
HIP = {"hen": 0.17, "cat": 0.1872, "dog": 0.36, "sheep": 0.42, "goat": 0.42, "cow": 0.72, "deer": 0.80}  # critters.gd HIP


def new(name):
    p = Part(name)
    p.soft = set(p.soft) | SOFT
    return p


def slot_fn(slot):
    """A slot name, or a function of (angle, z) that gives one: the angle runs from +x (0) over the top (pi/2)."""
    return slot if callable(slot) else (lambda a, z: slot)


def rings_of(st, sides):
    """A body as stations along z: (z, y, w, up, down[, dx]). Each is an ellipse, half `w` wide, `up` above its centre and
    `down` below it, the two blended round the side. Returns the points of each ring and the centre of each station."""
    rings, centres = [], []
    for s in st:
        z, y, w, up, down = s[:5]
        dx = s[5] if len(s) > 5 else 0.0
        centres.append((dx, y, z))
        ring = []
        for i in range(sides):
            a = TAU * i / sides
            sa = math.sin(a)
            r = down + (up - down) * (0.5 + 0.5 * sa)
            ring.append((dx + w * math.cos(a), y + sa * r, z))
        rings.append(ring)
    return rings, centres


def skin(p, st, slot, sides=14):
    """A body or head from rings along z, closed at both ends. `slot` may depend on the angle and z of each cell."""
    rings, centres = rings_of(st, sides)
    f = slot_fn(slot)
    for j in range(len(st) - 1):
        inside = tuple(0.5 * (u + v) for u, v in zip(centres[j], centres[j + 1]))
        zm = 0.5 * (st[j][0] + st[j + 1][0])
        for i in range(sides):
            k = (i + 1) % sides
            p.quad(rings[j][i], rings[j][k], rings[j + 1][k], rings[j + 1][i], f(TAU * (i + 0.5) / sides, zm), inside)
    p.fan(rings[0], centres[0], f(0.0, st[0][0]), centres[1])
    p.fan(rings[-1], centres[-1], f(0.0, st[-1][0]), centres[-2])


def inside(st, x, y, z):
    """How far in a point is from the skin of a body given as stations: 0 at the centre, 1 at the skin (an ellipse per station)."""
    for i in range(len(st) - 1):
        z0, z1 = st[i][0], st[i + 1][0]
        if z0 <= z <= z1:
            t = (z - z0) / (z1 - z0)
            a = [st[i][k] + (st[i + 1][k] - st[i][k]) * t for k in range(5)]
            dx = (st[i][5] if len(st[i]) > 5 else 0.0)
            yc, w, up, down = a[1], a[2], a[3], a[4]
            sa = y - yc
            r = up if sa > 0 else down
            return math.sqrt(((x - dx) / w) ** 2 + (sa / r) ** 2)
    return 9.0


def in_patch(a, z, patch):
    """Whether a cell at angle a and z lies inside an elliptical patch (a0, z0, half angle, half length)."""
    a0, z0, da, dz = patch
    d = (a - a0 + PI) % TAU - PI
    return (d / da) ** 2 + ((z - z0) / dz) ** 2 < 1.0


def patches(p, st, marks, slot, push=0.008, sides=14):
    """Patches that lie on a skin: the same cells as the body, pushed `push` metres outward from it, so they follow it."""
    rings, centres = rings_of(st, sides)
    for j in range(len(st) - 1):
        inside_c = tuple(0.5 * (u + v) for u, v in zip(centres[j], centres[j + 1]))
        zm = 0.5 * (st[j][0] + st[j + 1][0])
        for i in range(sides):
            a = TAU * (i + 0.5) / sides
            if not any(in_patch(a, zm, m) for m in marks): continue
            k = (i + 1) % sides
            pts = [rings[j][i], rings[j][k], rings[j + 1][k], rings[j + 1][i]]
            cs = [centres[j], centres[j], centres[j + 1], centres[j + 1]]
            out = [add(q, mul(norm(sub(q, c)), push)) for q, c in zip(pts, cs)]
            p.quad(out[0], out[1], out[2], out[3], slot, inside_c)


def placed(p, part, at=(0.0, 0.0, 0.0), rot=(0.0, 0.0, 0.0)):
    """Adds the faces of a small part made about the origin, turned by rot (the game's order) and moved to at."""
    for a, b, c, s in part.tris:
        p.tris.append((add(at, turn(a, *rot)), add(at, turn(b, *rot)), add(at, turn(c, *rot)), s))


def leaf(width, length, thick, slot, sides=4, tip=0.25):
    """An ear: a thin column along +y, widest at the base (`width`) and narrowed to `tip` of that at the end, closed there."""
    part = new("leaf")
    part.loft([(0.0, 0.0, 0.0, width, thick), (0.0, 0.45 * length, 0.0, width * 0.8, thick * 0.9), (0.0, length, 0.0, width * tip, thick * 0.4)], slot, sides=sides)
    return part


def ear(p, rows, at, rot, slot):
    """An ear given by its rows along +y (x, y, z, across, deep): broad in the middle and pointed at the top."""
    part = new("ear")
    part.loft(rows, slot, sides=4)
    placed(p, part, at, rot)


def blade(p, tri_yz, t, slot):
    """A flat, convex prism of a triangle in the (y, z) plane, 2t thick across x: a feather or a comb tooth."""
    top = [(t, y, z) for y, z in tri_yz]
    bot = [(-t, y, z) for y, z in tri_yz]
    c = tuple(sum(q[k] for q in top + bot) / 6.0 for k in range(3))
    p.tri(top[0], top[1], top[2], slot, c)
    p.tri(bot[0], bot[1], bot[2], slot, c)
    for i in range(3):
        j = (i + 1) % 3
        p.quad(bot[i], bot[j], top[j], top[i], slot, c)


def leg(lg, body, st, x, z, slot, h, r, hoof, T, hind, label):
    """One leg. The shank (in the legs object) runs from the hoof up to the hip h, a step darker at the hoof, and bends
    backwards at the hock when it is a hind leg. The thigh (in the body, the body's colour) goes from h up T into the body,
    and its top is a dome inside the body, which is checked here."""
    hk = 0.03 if hind else 0.0
    lg.loft([(x, 0.0, z, 0.9 * r, 0.9 * r), (x, hoof, z, 0.7 * r, 0.7 * r)], slot + "~-8", sides=4)  # the hoof
    lg.loft([(x, hoof, z, 0.7 * r, 0.7 * r), (x, 0.35 * h, z, 0.58 * r, 0.58 * r), (x, 0.6 * h, z + hk, 0.66 * r, 0.7 * r),
             (x, h, z, 0.86 * r, 0.9 * r)], slot, sides=4)
    body.loft([(x, h - 0.01, z, 0.86 * r, 0.9 * r), (x, h + 0.3 * T, z, 1.05 * r, 1.45 * r), (x, h + 0.65 * T, z, 1.05 * r, 1.75 * r),
               (x, h + T, z, 0.3 * r, 0.7 * r)], "pelt", sides=4)  # the thigh, broadest well inside the flank
    top = h + T
    for dx, dz in ((0.3, 0.0), (-0.3, 0.0), (0.0, 0.35), (0.0, -0.35)):
        e = inside(st, x + dx * r, top, z + dz * r)
        assert e < 0.8, "%s: the thigh dome at (%.3f, %.3f) is %.2f of the way out of the body" % (label, x + dx * r, z + dz * r, e)


def legs(lg, body, st, x, z0, z1, h, r, hoof, T, label):
    """The four legs, in the same pairs as critters.gd legs(): leg_a on (x, z0) and (-x, z1), leg_b on the others."""
    for qx, qz, slot in ((x, z0, "leg_a"), (-x, z0, "leg_b"), (x, z1, "leg_b"), (-x, z1, "leg_a")):
        leg(lg, body, st, qx, qz, slot, h, r, hoof, T, qz > 0, label)


def eye(p, at, r=0.02, slot="head~-26"):
    p.ball(at, r, slot, seg=3)


def chk(parts, kind):
    """Every face is in the family of its object, and the head uses only the colours this beast is painted in."""
    for part in parts:
        for a, b, c, s in part.tris:
            base = s.partition("~")[0]
            if part.name.endswith("_legs"):
                assert base in ("leg_a", "leg_b"), "%s: %s in legs" % (part.name, s)
            elif part.name.endswith("_head"):
                assert base in HEAD_FAMILY[kind], "%s: %s is not in the head family of a %s" % (part.name, s, kind)
            elif part.name.endswith("_spots"):
                assert base == "ink", s
            elif part.name.endswith("_antlers"):
                assert base == "head_horn", s
            else:
                assert base in BODY_FAMILY, "%s: %s is not a body slot" % (part.name, s)
    return parts


# ---------------------------------------------------------------- the hen
HEN_BODY = [(-0.11, 0.27, 0.10, 0.12, 0.10), (-0.03, 0.28, 0.13, 0.14, 0.12), (0.05, 0.28, 0.15, 0.16, 0.14),
            (0.13, 0.28, 0.14, 0.15, 0.13), (0.20, 0.30, 0.10, 0.12, 0.10), (0.25, 0.31, 0.05, 0.07, 0.05)]
HEN_HEAD = [(-0.21, 0.47, 0.03, 0.04, 0.04), (-0.17, 0.47, 0.05, 0.05, 0.05), (-0.13, 0.47, 0.058, 0.058, 0.058),
            (-0.08, 0.46, 0.05, 0.05, 0.05), (-0.02, 0.45, 0.04, 0.05, 0.05)]


def hen():
    body = new("hen_body")
    skin(body, HEN_BODY, "pelt", sides=14)
    for k in range(6):  # the tail: six flat blades, upright in a fan, each a little further back than the last
        b = new("blade")
        b.loft([(0.0, 0.0, 0.0, 0.006, 0.03), (0.0, 0.11, 0.0, 0.006, 0.042), (0.0, 0.18, 0.0, 0.003, 0.02)], "pelt" if k % 2 else "pelt~-4", sides=4)
        placed(body, b, (0.004 * (k - 2.5), 0.34, 0.16), (0.05 + 0.12 * k, 0.0, 0.0))
    for s in (-1, 1):  # the folded wings: flat, drop-shaped, lying on the sides and pointed at the back
        skin(body, [(-0.04, 0.30, 0.012, 0.05, 0.04, s * 0.122), (0.03, 0.31, 0.012, 0.06, 0.05, s * 0.138),
                    (0.10, 0.30, 0.012, 0.05, 0.04, s * 0.138), (0.16, 0.29, 0.012, 0.03, 0.02, s * 0.124),
                    (0.21, 0.29, 0.008, 0.01, 0.01, s * 0.100)], "pelt~-3", sides=8)
    head = new("hen_head")
    head.tube([(0.0, 0.24, -0.06), (0.0, 0.31, -0.12), (0.0, 0.41, -0.17)], [0.07, 0.055, 0.045], "head", sides=6)
    head.ball((0.0, 0.47, -0.17), 0.058, "head", seg=3)
    for k, z0 in enumerate((-0.12, -0.145, -0.17, -0.195)):  # the comb: a flat blade along the middle of the head, with teeth
        blade(head, [(0.49, z0 - 0.012), (0.49, z0 + 0.034), (0.555, z0 + 0.016)], 0.004 + 0.0007 * k, "head_red")
    blade(head, [(0.49, -0.12), (0.49, -0.22), (0.53, -0.17)], 0.004, "head_red")
    head.ball((0.0, 0.43, -0.22), 0.018, "head_red", seg=3, squash=(0.6, 1.4, 0.6))  # the wattle
    head.tube([(0.0, 0.465, -0.20), (0.0, 0.46, -0.24), (0.0, 0.455, -0.275)], [0.022, 0.018, 0.006], "head_gold", sides=4)  # the beak
    for x in (-1, 1):
        eye(head, (0.04 * x, 0.48, -0.18), 0.011)
    lg = new("hen_legs")
    legs_hen = [(0.05, "leg_a"), (-0.05, "leg_b")]
    for x, s in legs_hen:
        leg(lg, body, HEN_BODY, x, 0.01, s, HIP["hen"], 0.015, 0.02, 0.10, False, "hen")
        for dx, dz in ((0.0, -0.05), (0.025, -0.01), (-0.025, -0.01)):  # the toes
            lg.tube([(x, 0.008, 0.01), (x + dx, 0.004, 0.01 + dz)], [0.009, 0.006], s + "~-8", sides=4)
    return chk([body, head, lg], "hen")


# ---------------------------------------------------------------- the cat and the dog
CAT_BODY = [(-0.17, 0.235, 0.064, 0.058, 0.05), (-0.06, 0.24, 0.066, 0.062, 0.058), (0.06, 0.24, 0.066, 0.062, 0.058),
            (0.15, 0.24, 0.068, 0.06, 0.055), (0.18, 0.24, 0.04, 0.045, 0.045)]
CAT_HEAD = [(-0.13, 0.335, 0.040, 0.050, 0.045), (-0.165, 0.345, 0.062, 0.060, 0.055), (-0.215, 0.348, 0.071, 0.064, 0.060),
            (-0.265, 0.342, 0.066, 0.056, 0.056), (-0.295, 0.328, 0.046, 0.036, 0.040), (-0.315, 0.321, 0.034, 0.021, 0.030),
            (-0.328, 0.319, 0.014, 0.011, 0.015)]  # round, with a short muzzle
DOG_BODY = [(-0.34, 0.47, 0.13, 0.12, 0.12), (-0.20, 0.47, 0.135, 0.12, 0.12), (-0.04, 0.48, 0.11, 0.11, 0.10),
            (0.12, 0.48, 0.125, 0.105, 0.09), (0.26, 0.48, 0.135, 0.10, 0.095), (0.34, 0.47, 0.10, 0.10, 0.09)]
DOG_HEAD = [(-0.30, 0.64, 0.09, 0.10, 0.10), (-0.38, 0.65, 0.10, 0.10, 0.10), (-0.48, 0.63, 0.085, 0.09, 0.085),
            (-0.56, 0.61, 0.055, 0.055, 0.05), (-0.64, 0.61, 0.04, 0.04, 0.04), (-0.68, 0.61, 0.03, 0.03, 0.03)]


def dog_or_cat(kind):
    big = kind == "dog"
    st_body = DOG_BODY if big else CAT_BODY
    st_head = DOG_HEAD if big else CAT_HEAD
    body = new(kind + "_body")
    skin(body, st_body, "pelt", sides=14)
    tail = [(0.0, 0.52, 0.33), (0.0, 0.60, 0.45), (0.0, 0.72, 0.52), (0.0, 0.77, 0.56)] if big else \
        [(0.0, 0.27, 0.16), (0.0, 0.30, 0.25), (0.0, 0.38, 0.33), (0.0, 0.46, 0.36), (0.0, 0.50, 0.36)]
    radii = [0.035, 0.03, 0.025, 0.018] if big else [0.022, 0.018, 0.015, 0.012, 0.01]
    body.tube(tail, radii, "pelt", sides=5)
    head = new(kind + "_head")
    skin(head, st_head, "head", sides=12)
    if big:
        head.ball((0.0, 0.62, -0.67), 0.03, "head~-30", seg=3)  # the nose
        for x in (-1, 1):
            eye(head, (0.06 * x, 0.68, -0.45), 0.02)
            placed(head, leaf(0.045, 0.15, 0.012, "head~-6", sides=4), (0.07 * x, 0.70, -0.40), (0.3, 0.0, -x * 0.25))  # ears, laid back
    else:
        head.ball((0.0, 0.331, -0.326), 0.009, "head~-30", seg=3)  # the nose
        for x in (-1, 1):
            eye(head, (0.036 * x, 0.363, -0.284), 0.012)
            placed(head, leaf(0.036, 0.075, 0.007, "head~-3", sides=4, tip=0.2), (0.045 * x, 0.385, -0.20), (0.15, 0.0, -x * 0.35))  # ears at the corners
    lg = new(kind + "_legs")
    if big:
        legs(lg, body, DOG_BODY, 0.09, -0.24, 0.24, HIP["dog"], 0.045, 0.03, 0.13, "dog")
    else:
        legs(lg, body, CAT_BODY, 0.042, -0.125, 0.125, HIP["cat"], 0.024, 0.015, 0.05, "cat")
    return chk([body, head, lg], kind)


# ---------------------------------------------------------------- the sheep and the goat
SHEEP_CORE = [(-0.45, 0.66, 0.22, 0.28, 0.28), (0.0, 0.66, 0.30, 0.28, 0.28), (0.45, 0.66, 0.25, 0.28, 0.28)]  # for the leg check only


def fleece(p, centre, semi, n, across=30, rows=15):
    """One woolly skin: an ellipsoid that swells into n curls, laid on a golden spiral, with the folds between them darker."""
    golden = PI * (3.0 - math.sqrt(5.0))
    curls = []
    for i in range(n):
        cy = 1.0 - 2.0 * (i + 0.5) / n
        curls.append((math.sqrt(1.0 - cy * cy) * math.cos(golden * i), cy, math.sqrt(1.0 - cy * cy) * math.sin(golden * i)))
    reach = 1.05 * math.sqrt(4.0 * PI / n) / 1.5

    def at(i, j):
        th, ph = PI * j / rows, TAU * (i % across + 0.5 * (j % 2)) / across
        d = (math.sin(th) * math.cos(ph), math.cos(th), math.sin(th) * math.sin(ph))
        near = min(math.dist(d, c) for c in curls)
        swell = math.sqrt(max(0.0, 1.0 - (near / reach) ** 2))
        k = 0.90 + 0.12 * swell
        return tuple(centre[a] + d[a] * semi[a] * k for a in range(3)), swell

    def face(a, b, c):
        fold = (a[1] + b[1] + c[1]) / 3.0
        p.tri(a[0], b[0], c[0], "pelt~-4" if fold < 0.42 else "pelt", centre)

    for j in range(rows):
        for i in range(across):
            a, b, c, d = at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j + 1)
            if j % 2:
                if j > 0:
                    face(a, b, c)
                if j < rows - 1:
                    face(a, c, d)
            else:
                if j > 0:
                    face(a, b, d)
                if j < rows - 1:
                    face(b, c, d)


def sheep():
    body = new("sheep_body")
    fleece(body, (0.0, 0.66, 0.02), (0.30, 0.28, 0.46), 44)
    head = new("sheep_head")
    skin(head, [(-0.74, 0.80, 0.05, 0.06, 0.05), (-0.68, 0.81, 0.07, 0.08, 0.07), (-0.60, 0.84, 0.085, 0.09, 0.08),
                (-0.52, 0.87, 0.085, 0.09, 0.08), (-0.46, 0.90, 0.08, 0.08, 0.07), (-0.42, 0.90, 0.07, 0.07, 0.06)], "head_ink", sides=12)
    head.tube([(0.0, 0.74, -0.34), (0.0, 0.82, -0.50), (0.0, 0.86, -0.56)], [0.12, 0.10, 0.09], "head", sides=7)  # the neck, in the fleece
    for x in (-1, 1):
        eye(head, (0.075 * x, 0.87, -0.58), 0.02, "head_horn")
        placed(head, leaf(0.03, 0.13, 0.012, "head_ink", sides=4), (0.07 * x, 0.90, -0.46), (0.0, 0.0, -x * 1.3))  # ears out to the sides
    lg = new("sheep_legs")
    legs(lg, body, SHEEP_CORE, 0.15, -0.28, 0.28, HIP["sheep"], 0.045, 0.03, 0.20, "sheep")
    return chk([body, head, lg], "sheep")


GOAT_BODY = [(-0.44, 0.62, 0.12, 0.15, 0.19), (-0.28, 0.64, 0.18, 0.15, 0.20), (-0.06, 0.65, 0.16, 0.15, 0.18),
             (0.12, 0.64, 0.15, 0.15, 0.16), (0.28, 0.64, 0.18, 0.15, 0.17), (0.40, 0.63, 0.12, 0.14, 0.14),
             (0.46, 0.63, 0.07, 0.12, 0.12), (0.48, 0.63, 0.03, 0.05, 0.05)]
GOAT_HEAD = [(-0.72, 0.80, 0.05, 0.055, 0.055), (-0.66, 0.82, 0.07, 0.075, 0.07), (-0.58, 0.86, 0.09, 0.09, 0.085),
             (-0.50, 0.90, 0.095, 0.095, 0.09), (-0.42, 0.90, 0.09, 0.09, 0.085), (-0.38, 0.88, 0.07, 0.07, 0.065)]


def goat():
    body = new("goat_body")
    skin(body, GOAT_BODY, "pelt", sides=14)
    body.tube([(0.0, 0.76, 0.40), (0.0, 0.84, 0.44), (0.0, 0.88, 0.45)], [0.035, 0.03, 0.02], "pelt~-2", sides=4)  # the short tail
    head = new("goat_head")
    skin(head, GOAT_HEAD, lambda a, z: "head_ink" if z < -0.66 else "head_tint", sides=12)
    head.tube([(0.0, 0.74, -0.66), (0.0, 0.66, -0.62), (0.0, 0.60, -0.60)], [0.03, 0.025, 0.018], "head_ink", sides=4)  # the beard
    head.tube([(0.0, 0.70, -0.36), (0.0, 0.80, -0.50), (0.0, 0.86, -0.56)], [0.11, 0.10, 0.09], "head", sides=7)  # the neck
    for x in (-1, 1):
        eye(head, (0.07 * x, 0.88, -0.56), 0.02)
        head.tube([(0.06 * x, 0.92, -0.48), (0.07 * x, 1.04, -0.41), (0.08 * x, 1.12, -0.30)], [0.03, 0.018, 0.006], "head_horn", sides=4)  # curved horns
        placed(head, leaf(0.03, 0.13, 0.012, "head_ink", sides=4), (0.07 * x, 0.90, -0.46), (0.0, 0.0, -x * 1.3))  # ears
    lg = new("goat_legs")
    legs(lg, body, GOAT_BODY, 0.12, -0.28, 0.28, HIP["goat"], 0.045, 0.03, 0.20, "goat")
    return chk([body, head, lg], "goat")


# ---------------------------------------------------------------- the cow
COW_BODY = [(-0.88, 1.10, 0.27, 0.34, 0.40), (-0.70, 1.13, 0.36, 0.34, 0.42), (-0.40, 1.13, 0.36, 0.34, 0.45),
            (-0.10, 1.10, 0.35, 0.34, 0.47), (0.18, 1.10, 0.34, 0.33, 0.47), (0.42, 1.12, 0.36, 0.34, 0.42),
            (0.60, 1.14, 0.37, 0.35, 0.36), (0.76, 1.13, 0.33, 0.33, 0.33), (0.90, 1.12, 0.24, 0.30, 0.28), (0.96, 1.12, 0.10, 0.18, 0.18)]
COW_HEAD = [(-0.70, 1.36, 0.17, 0.19, 0.18), (-0.84, 1.35, 0.20, 0.20, 0.19), (-0.98, 1.31, 0.20, 0.19, 0.18),
            (-1.10, 1.25, 0.18, 0.16, 0.15), (-1.22, 1.20, 0.17, 0.13, 0.13), (-1.32, 1.17, 0.17, 0.10, 0.10),
            (-1.39, 1.15, 0.17, 0.09, 0.09), (-1.44, 1.14, 0.16, 0.09, 0.09), (-1.47, 1.14, 0.08, 0.08, 0.08)]
COW_SPOTS = [(0.0, 0.3, 0.55, 0.30), (math.pi, -0.2, 0.60, 0.30), (0.0, -0.45, 0.45, 0.22), (PI / 2 + 0.3, 0.0, 0.30, 0.25),
             (0.25, 0.62, 0.30, 0.16), (math.pi - 0.3, 0.15, 0.25, 0.14), (math.pi + 0.5, -0.6, 0.30, 0.18), (0.6, -0.05, 0.22, 0.12)]


def cow():
    body = new("cow_body")
    skin(body, COW_BODY, "pelt", sides=12)
    body.ball((0.0, 0.80, 0.45), 0.15, "tint", seg=4, squash=(1.0, 0.7, 1.0))  # the udder
    for x in (-0.07, 0.07):
        body.tube([(x, 0.70, 0.38), (x, 0.64, 0.38)], 0.018, "tint~-2", sides=4)  # the teats
    body.tube([(0.0, 1.30, 0.92), (0.0, 1.00, 0.99), (0.0, 0.72, 1.00), (0.0, 0.52, 0.98)], [0.03, 0.026, 0.02, 0.015], "pelt~-7", sides=5)  # the tail
    body.ball((0.0, 0.50, 0.98), 0.045, "pelt~-6", seg=3)  # the tuft
    head = new("cow_head")
    skin(head, COW_HEAD, lambda a, z: "head_tint" if z < -1.28 else "head", sides=10)  # only the muzzle, the last quarter, is pink
    head.tube([(0.0, 1.00, -0.45), (0.0, 1.16, -0.70), (0.0, 1.27, -0.95)], [0.22, 0.20, 0.17], "head", sides=5)  # the neck
    head.ball((0.0, 1.04, -0.90), 0.10, "head~-2", seg=3, squash=(0.7, 1.6, 0.6))  # the dewlap
    for x in (-1, 1):
        eye(head, (0.19 * x, 1.33, -0.90), 0.028)
        head.ball((0.06 * x, 1.17, -1.40), 0.025, "head~-20", seg=2)  # a nostril
        head.tube([(0.12 * x, 1.46, -0.98), (0.20 * x, 1.58, -1.02), (0.30 * x, 1.66, -1.06), (0.38 * x, 1.68, -1.08)], [0.04, 0.028, 0.018, 0.008], "head_horn", sides=4)
        placed(head, leaf(0.05, 0.17, 0.015, "head", sides=4), (0.19 * x, 1.28, -0.82), (0.0, 0.0, -x * 1.2))  # the ears below the horns
    lg = new("cow_legs")
    legs(lg, body, COW_BODY, 0.24, -0.62, 0.62, HIP["cow"], 0.085, 0.05, 0.32, "cow")
    spots = new("cow_spots")  # the black-and-white one only
    patches(spots, COW_BODY, COW_SPOTS, "ink", push=0.008, sides=12)
    return chk([body, head, lg, spots], "cow")


# ---------------------------------------------------------------- the deer
DEER_BODY = [(-0.56, 1.00, 0.12, 0.16, 0.15), (-0.40, 1.04, 0.165, 0.19, 0.18), (-0.16, 1.05, 0.16, 0.18, 0.18),
             (0.10, 1.02, 0.16, 0.18, 0.18), (0.34, 1.02, 0.16, 0.18, 0.17), (0.50, 1.06, 0.15, 0.17, 0.16),
             (0.60, 1.06, 0.11, 0.13, 0.12), (0.63, 1.06, 0.05, 0.06, 0.06)]
DEER_HEAD = [(-1.06, 1.60, 0.05, 0.07, 0.06), (-0.98, 1.62, 0.065, 0.09, 0.08), (-0.88, 1.66, 0.08, 0.11, 0.10),
             (-0.78, 1.70, 0.09, 0.11, 0.10), (-0.70, 1.72, 0.09, 0.10, 0.10), (-0.66, 1.72, 0.07, 0.08, 0.08)]


def deer():
    body = new("deer_body")
    skin(body, DEER_BODY, lambda a, z: "white" if (z > 0.5 and math.sin(a) > 0.0) else ("tint" if math.sin(a) < -0.45 else "pelt"), sides=14)  # a white patch round the tail
    head = new("deer_head")
    head.tube([(0.0, 1.02, -0.44), (0.0, 1.24, -0.56), (0.0, 1.46, -0.70), (0.0, 1.58, -0.80)], [0.13, 0.11, 0.09, 0.08], "head", sides=7)  # the neck
    skin(head, DEER_HEAD, "head", sides=12)
    for x in (-1, 1):
        eye(head, (0.085 * x, 1.71, -0.80), 0.028)
        placed(head, leaf(0.05, 0.20, 0.012, "head", sides=4), (0.10 * x, 1.72, -0.74), (0.3, 0.0, -x * 1.25))  # big ears
    antlers = new("deer_antlers")  # the stag only
    for x in (-1, 1):
        a = (x * 0.05, 1.74, -0.76)
        m = (a[0] + x * 0.24, a[1] + 0.38, a[2] + 0.14)
        tips = [(a, m), (m, (m[0] + x * 0.03, m[1] + 0.36, m[2] - 0.08)), (m, (m[0] + x * 0.20, m[1] + 0.20, m[2] + 0.10)),
                ((a[0] + (m[0] - a[0]) * 0.45, a[1] + (m[1] - a[1]) * 0.45, a[2] + (m[2] - a[2]) * 0.45),
                 (a[0] + (m[0] - a[0]) * 0.45 + x * 0.02, a[1] + (m[1] - a[1]) * 0.45 + 0.22, a[2] + (m[2] - a[2]) * 0.45 - 0.20))]
        for p0, p1 in tips:
            antlers.tube([p0, p1], [0.026, 0.012], "head_horn", sides=4)
    lg = new("deer_legs")
    legs(lg, body, DEER_BODY, 0.11, -0.40, 0.42, HIP["deer"], 0.042, 0.04, 0.24, "deer")
    return chk([body, head, lg, antlers], "deer")


# ---------------------------------------------------------------- the rabbit
RAB_BODY = [(-0.09, 0.14, 0.08, 0.10, 0.09), (0.00, 0.15, 0.115, 0.12, 0.10), (0.10, 0.16, 0.125, 0.125, 0.105),
            (0.18, 0.16, 0.11, 0.115, 0.095), (0.21, 0.15, 0.07, 0.08, 0.08)]
RAB_HEAD = [(-0.20, 0.215, 0.035, 0.04, 0.035), (-0.16, 0.225, 0.06, 0.065, 0.06), (-0.11, 0.225, 0.075, 0.08, 0.075),
            (-0.05, 0.22, 0.078, 0.078, 0.07), (0.0, 0.215, 0.07, 0.07, 0.065)]
EAR_ROWS = [(0.0, 0.0, 0.0, 0.014, 0.006), (0.0, 0.06, 0.0, 0.024, 0.008), (0.0, 0.12, 0.0, 0.02, 0.007), (0.0, 0.17, 0.0, 0.004, 0.003)]


def rabbit():
    body = new("rabbit_body")
    skin(body, RAB_BODY, "pelt", sides=14)
    body.ball((0.0, 0.15, 0.175), 0.065, "white", seg=4)  # the round white tail, at the back
    for x in (-1, 1):
        body.ball((0.07 * x, 0.03, 0.12), 0.05, "pelt~-4", seg=3, squash=(0.8, 0.5, 1.6))  # the hind feet
    head = new("rabbit_head")
    skin(head, RAB_HEAD, "head", sides=12)
    head.ball((0.0, 0.205, -0.20), 0.014, "head~6", seg=3)  # the nose, a small bump
    for x in (-1, 1):
        eye(head, (0.07 * x, 0.235, -0.115), 0.016)  # on the sides of the head
        at, rot = (0.032 * x, 0.27, -0.09), (0.25, 0.0, -x * 0.12)
        ear(head, EAR_ROWS, at, rot, "head")  # long ears, laid back a little
        ear(head, [(a, b, c, w * 0.7, t * 0.6) for a, b, c, w, t in EAR_ROWS], add(at, turn((0.0, 0.0, -0.0065), *rot)), rot, "head~8")  # the pale inside
    return chk([body, head], "rabbit")


# ---------------------------------------------------------------- the sheep's fleece and the rest
def pieces():
    out = []
    out += hen()
    out += dog_or_cat("cat")
    out += dog_or_cat("dog")
    out += sheep()
    out += goat()
    out += cow()
    out += deer()
    out += rabbit()
    return out
