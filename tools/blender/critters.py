"""The small beasts of the country, written to match src/world3d/critters.gd mesh().

Each beast is three or four objects: the body (`<kind>_body`), the head with its neck (`<kind>_head`), the legs
(`<kind>_legs`), and for some a variant only (`cow_spots`, `deer_antlers`). The game does not move these with a skeleton.
Its vertex shader bends the legs and the head by the alpha of each vertex colour, so the alpha is carried by the slot:

- `pelt`, `ink`, `tint`, `white`: alpha 1, the body. Never moved.
- `head` and its steps, and the head colours of that beast (`head_tint`, `head_horn`, `head_red`, `head_gold`, and
  `head_ink` for the sheep and the goat): alpha 0.8, the head and neck, which turn about the neck when it grazes.
- `leg_a` and `leg_b`: alpha 0.6 and 0.3, the two diagonal pairs of legs, which swing in opposite phase.

A head slot that is not in the list for its beast would have alpha 1 and stay behind when the beast grazes, so
`pieces()` checks every face against the family it is in. The eyes and nostrils use the `head` family in darker steps
("head~-26"), since no other head slot is dark enough for every beast.

The shapes are built as rings along z for the bodies and heads (a ring is an ellipse with its own top and bottom radius),
as vertical lofts for the legs, and as tubes for the necks, tails and horns. Each is placed on the pivots the shader uses.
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


def in_patch(a, z, patch):
    """Whether a cell at angle a and z lies inside an elliptical patch (a0, z0, half angle, half length)."""
    a0, z0, da, dz = patch
    d = (a - a0 + PI) % TAU - PI
    return (d / da) ** 2 + ((z - z0) / dz) ** 2 < 1.0


def patches(p, st, marks, slot, push=0.008, sides=14):
    """Patches that lie on a skin: the same cells as the body, pushed `push` metres outward from it, so they follow it."""
    rings, centres = rings_of(st, sides)
    for j in range(len(st) - 1):
        inside = tuple(0.5 * (u + v) for u, v in zip(centres[j], centres[j + 1]))
        zm = 0.5 * (st[j][0] + st[j + 1][0])
        for i in range(sides):
            a = TAU * (i + 0.5) / sides
            if not any(in_patch(a, zm, m) for m in marks): continue
            k = (i + 1) % sides
            pts = [rings[j][i], rings[j][k], rings[j + 1][k], rings[j + 1][i]]
            cs = [centres[j], centres[j], centres[j + 1], centres[j + 1]]
            out = [add(q, mul(norm(sub(q, c)), push)) for q, c in zip(pts, cs)]
            p.quad(out[0], out[1], out[2], out[3], slot, inside)


def placed(p, part, at=(0.0, 0.0, 0.0), rot=(0.0, 0.0, 0.0)):
    """Adds the faces of a small part made about the origin, turned by rot (the game's order) and moved to at."""
    for a, b, c, s in part.tris:
        p.tris.append((add(at, turn(a, *rot)), add(at, turn(b, *rot)), add(at, turn(c, *rot)), s))


def leaf(width, length, thick, slot, sides=4, tip=0.25):
    """An ear: a thin column along +y, widest at the base (`width`) and narrowed to `tip` of that at the end, closed there."""
    part = new("leaf")
    part.loft([(0.0, 0.0, 0.0, width, thick), (0.0, 0.45 * length, 0.0, width * 0.8, thick * 0.9), (0.0, length, 0.0, width * tip, thick * 0.4)], slot, sides=sides)
    return part


def leg(p, x, z, slot, h, r, hoof):
    """One leg from the ground into the body: a hoof (a step darker), a shank that narrows at the joint, and a thigh
    (lighter, so the seam shows less) that goes up inside the body. Its top is at h, which is where the body is."""
    p.loft([(x, 0.0, z, 0.9 * r, 0.9 * r), (x, hoof, z, 0.75 * r, 0.75 * r)], slot + "~-8", sides=4)
    p.loft([(x, hoof, z, 0.62 * r, 0.62 * r), (x, 0.3 * h, z, 0.55 * r, 0.55 * r), (x, 0.5 * h, z, 0.72 * r, 0.72 * r)], slot, sides=4)
    p.loft([(x, 0.5 * h, z, 0.8 * r, 0.8 * r), (x, h, z, 1.2 * r, 1.2 * r), (x, h + 0.06, z, 1.3 * r, 1.3 * r)], slot + "~3", sides=4)


def legs(p, x, z0, z1, h, r, hoof):
    """The four legs, in the same pairs as critters.gd legs(): leg_a on (x, z0) and (-x, z1), leg_b on the others."""
    for qx, qz, slot in ((x, z0, "leg_a"), (-x, z0, "leg_b"), (x, z1, "leg_b"), (-x, z1, "leg_a")):
        leg(p, qx, qz, slot, h, r, hoof)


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
    for k in (-2, -1, 0, 1, 2):  # the tail, a fan of feathers
        f = new("f")
        tip = (0.035 * k, 0.47 - 0.01 * k * k, 0.30)
        f.tube([(0.0, 0.33, 0.18), tip], [0.03, 0.012], "pelt~-5" if k % 2 else "pelt", sides=4)
        placed(body, f)
    for s in (-1, 1):  # the folded wings, thin plates along the side
        skin(body, [(-0.02, 0.30, 0.02, 0.06, 0.04, s * 0.14), (0.06, 0.30, 0.02, 0.07, 0.04, s * 0.14), (0.14, 0.29, 0.02, 0.06, 0.03, s * 0.14),
                    (0.21, 0.30, 0.02, 0.03, 0.02, s * 0.14)], "pelt~-3", sides=8)
    head = new("hen_head")
    head.tube([(0.0, 0.24, -0.06), (0.0, 0.31, -0.12), (0.0, 0.41, -0.17)], [0.07, 0.055, 0.045], "head", sides=6)
    head.ball((0.0, 0.47, -0.17), 0.058, "head", seg=3)
    for at in ((0.0, 0.545, -0.15), (0.0, 0.56, -0.17), (0.0, 0.545, -0.19)):  # the comb
        head.ball(at, 0.022, "head_red", seg=3)
    head.ball((0.0, 0.43, -0.22), 0.018, "head_red", seg=3, squash=(0.6, 1.4, 0.6))  # the wattle
    head.tube([(0.0, 0.465, -0.20), (0.0, 0.46, -0.24), (0.0, 0.455, -0.275)], [0.022, 0.018, 0.006], "head_gold", sides=4)  # the beak
    for x in (-1, 1):
        eye(head, (0.04 * x, 0.48, -0.18), 0.011)
    lg = new("hen_legs")
    leg(lg, 0.05, 0.01, "leg_a", 0.17, 0.015, 0.02)
    leg(lg, -0.05, 0.01, "leg_b", 0.17, 0.015, 0.02)
    for x, s in ((0.05, "leg_a"), (-0.05, "leg_b")):  # the toes
        for dx, dz in ((0.0, -0.05), (0.025, -0.01), (-0.025, -0.01)):
            lg.tube([(x, 0.008, 0.01), (x + dx, 0.004, 0.01 + dz)], [0.009, 0.006], s + "~-8", sides=4)
    return chk([body, head, lg], "hen")


# ---------------------------------------------------------------- the cat and the dog
CAT_BODY = [(-0.17, 0.235, 0.048, 0.055, 0.05), (-0.06, 0.24, 0.06, 0.062, 0.058), (0.06, 0.24, 0.06, 0.062, 0.058),
            (0.15, 0.24, 0.055, 0.06, 0.055), (0.18, 0.24, 0.04, 0.045, 0.045)]
CAT_HEAD = [(-0.15, 0.33, 0.04, 0.05, 0.045), (-0.20, 0.335, 0.052, 0.055, 0.05), (-0.26, 0.332, 0.052, 0.052, 0.048),
            (-0.30, 0.322, 0.036, 0.04, 0.036), (-0.33, 0.315, 0.024, 0.026, 0.024), (-0.35, 0.312, 0.014, 0.016, 0.014)]
DOG_BODY = [(-0.34, 0.47, 0.095, 0.12, 0.12), (-0.20, 0.47, 0.11, 0.12, 0.12), (-0.04, 0.48, 0.10, 0.11, 0.10),
            (0.12, 0.48, 0.095, 0.105, 0.09), (0.26, 0.48, 0.09, 0.10, 0.095), (0.34, 0.47, 0.08, 0.10, 0.09)]
DOG_HEAD = [(-0.30, 0.64, 0.09, 0.10, 0.10), (-0.38, 0.65, 0.10, 0.10, 0.10), (-0.48, 0.63, 0.085, 0.09, 0.085),
            (-0.56, 0.61, 0.055, 0.055, 0.05), (-0.64, 0.61, 0.04, 0.04, 0.04), (-0.68, 0.61, 0.03, 0.03, 0.03)]


def dog_or_cat(kind):
    big = kind == "dog"
    k = 1.0 if big else 0.52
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
        head.ball((0.0, 0.318, -0.345), 0.01, "head~-30", seg=3)  # the nose
        for x in (-1, 1):
            eye(head, (0.045 * x, 0.345, -0.23), 0.011)
            placed(head, leaf(0.028, 0.065, 0.006, "head", sides=4), (0.036 * x, 0.36, -0.21), (0.0, 0.0, -x * 0.25))  # triangular ears
    lg = new(kind + "_legs")
    if big:
        legs(lg, 0.10, -0.24, 0.24, 0.40, 0.045, 0.03)
    else:
        legs(lg, 0.052, -0.125, 0.125, 0.208, 0.024, 0.015)
    return chk([body, head, lg], kind)


# ---------------------------------------------------------------- the sheep and the goat
def fleece(p, centre, semi, n, rad):
    """Lumps of wool over an ellipsoid, laid on a golden spiral over it, so that they overlap like a fleece."""
    golden = PI * (3.0 - math.sqrt(5.0))
    for i in range(n):
        cy = 0.75 - 1.2 * (i + 0.5) / n  # from the top, down to below the middle of the body
        rr = math.sqrt(max(0.0, 1.0 - cy * cy))
        th = golden * i
        at = (centre[0] + 0.93 * semi[0] * rr * math.cos(th), centre[1] + 0.93 * semi[1] * cy, centre[2] + 0.93 * semi[2] * rr * math.sin(th))
        p.ball(at, rad, "pelt" if i % 3 else "pelt~2", seg=3)


def sheep():
    body = new("sheep_body")
    body.ball((0.0, 0.66, 0.02), 0.26, "pelt", seg=6, squash=(1.13, 1.03, 1.73))  # the core, which the lumps hide
    fleece(body, (0.0, 0.66, 0.02), (0.30, 0.28, 0.46), 20, 0.115)
    head = new("sheep_head")
    skin(head, [(-0.74, 0.80, 0.05, 0.06, 0.05), (-0.68, 0.81, 0.07, 0.08, 0.07), (-0.60, 0.84, 0.085, 0.09, 0.08),
                (-0.52, 0.87, 0.085, 0.09, 0.08), (-0.46, 0.90, 0.08, 0.08, 0.07), (-0.42, 0.90, 0.07, 0.07, 0.06)], "head_ink", sides=12)
    head.tube([(0.0, 0.74, -0.34), (0.0, 0.82, -0.50), (0.0, 0.86, -0.56)], [0.12, 0.10, 0.09], "head", sides=7)  # the neck, in the fleece
    for x in (-1, 1):
        eye(head, (0.075 * x, 0.87, -0.58), 0.02, "head_horn")
        placed(head, leaf(0.03, 0.13, 0.012, "head_ink", sides=4), (0.07 * x, 0.90, -0.46), (0.0, 0.0, -x * 1.3))  # ears out to the sides
    lg = new("sheep_legs")
    legs(lg, 0.15, -0.28, 0.28, 0.46, 0.045, 0.03)
    return chk([body, head, lg], "sheep")


GOAT_BODY = [(-0.44, 0.62, 0.12, 0.15, 0.19), (-0.28, 0.64, 0.15, 0.15, 0.20), (-0.06, 0.65, 0.16, 0.15, 0.18),
             (0.12, 0.64, 0.15, 0.15, 0.16), (0.28, 0.64, 0.15, 0.15, 0.17), (0.40, 0.63, 0.12, 0.14, 0.14),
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
    legs(lg, 0.15, -0.28, 0.28, 0.46, 0.045, 0.03)
    return chk([body, head, lg], "goat")


# ---------------------------------------------------------------- the cow
COW_BODY = [(-0.88, 1.10, 0.24, 0.30, 0.34), (-0.72, 1.12, 0.30, 0.34, 0.37), (-0.40, 1.12, 0.32, 0.34, 0.40),
            (-0.10, 1.12, 0.32, 0.33, 0.44), (0.18, 1.10, 0.31, 0.32, 0.46), (0.45, 1.11, 0.33, 0.35, 0.40),
            (0.62, 1.13, 0.34, 0.33, 0.33), (0.78, 1.12, 0.30, 0.31, 0.32), (0.90, 1.12, 0.22, 0.28, 0.28), (0.96, 1.12, 0.10, 0.18, 0.18)]
COW_HEAD = [(-0.74, 1.36, 0.14, 0.17, 0.16), (-0.86, 1.34, 0.17, 0.19, 0.18), (-1.00, 1.30, 0.18, 0.19, 0.18),
            (-1.14, 1.24, 0.17, 0.17, 0.16), (-1.28, 1.19, 0.15, 0.13, 0.13), (-1.40, 1.16, 0.15, 0.11, 0.11),
            (-1.50, 1.14, 0.14, 0.10, 0.10), (-1.56, 1.13, 0.12, 0.09, 0.09), (-1.60, 1.13, 0.06, 0.05, 0.05)]
COW_SPOTS = [(0.0, 0.3, 0.55, 0.30), (math.pi, -0.2, 0.60, 0.30), (0.0, -0.45, 0.45, 0.22), (PI / 2 + 0.3, 0.0, 0.30, 0.25),
             (0.25, 0.62, 0.30, 0.16), (math.pi - 0.3, 0.15, 0.25, 0.14), (math.pi + 0.5, -0.6, 0.30, 0.18), (0.6, -0.05, 0.22, 0.12)]


def cow():
    body = new("cow_body")
    skin(body, COW_BODY, "pelt", sides=14)
    body.ball((0.0, 0.80, 0.45), 0.15, "tint", seg=4, squash=(1.0, 0.7, 1.0))  # the udder
    for x in (-0.07, 0.07):
        body.tube([(x, 0.70, 0.38), (x, 0.64, 0.38)], 0.018, "tint~-2", sides=4)  # the teats
    body.tube([(0.0, 1.30, 0.92), (0.0, 1.00, 0.99), (0.0, 0.72, 1.00), (0.0, 0.52, 0.98)], [0.03, 0.026, 0.02, 0.015], "pelt~-7", sides=5)  # the tail
    body.ball((0.0, 0.50, 0.98), 0.045, "pelt~-6", seg=3)  # the tuft
    head = new("cow_head")
    skin(head, COW_HEAD, lambda a, z: "head_tint" if z < -1.25 else "head", sides=12)
    head.tube([(0.0, 1.00, -0.45), (0.0, 1.16, -0.70), (0.0, 1.27, -0.95)], [0.22, 0.20, 0.17], "head", sides=7)  # the neck
    head.ball((0.0, 1.04, -0.90), 0.10, "head~-2", seg=3, squash=(0.7, 1.6, 0.6))  # the dewlap
    for x in (-1, 1):
        eye(head, (0.185 * x, 1.34, -0.96), 0.028)
        head.ball((0.05 * x, 1.15, -1.55), 0.025, "head~-20", seg=2)  # a nostril
        head.tube([(0.12 * x, 1.46, -1.02), (0.20 * x, 1.58, -1.06), (0.30 * x, 1.66, -1.10), (0.38 * x, 1.68, -1.12)], [0.04, 0.028, 0.018, 0.008], "head_horn", sides=4)
        placed(head, leaf(0.05, 0.17, 0.015, "head", sides=4), (0.17 * x, 1.28, -0.88), (0.0, 0.0, -x * 1.2))  # the ears below the horns
    lg = new("cow_legs")
    legs(lg, 0.24, -0.62, 0.62, 0.78, 0.085, 0.05)
    spots = new("cow_spots")  # the black-and-white one only
    patches(spots, COW_BODY, COW_SPOTS, "ink", push=0.008, sides=14)
    return chk([body, head, lg, spots], "cow")


# ---------------------------------------------------------------- the deer
DEER_BODY = [(-0.56, 1.00, 0.12, 0.16, 0.15), (-0.40, 1.04, 0.15, 0.19, 0.18), (-0.16, 1.05, 0.16, 0.18, 0.18),
             (0.10, 1.02, 0.16, 0.18, 0.18), (0.34, 1.02, 0.16, 0.18, 0.17), (0.50, 1.06, 0.15, 0.17, 0.16),
             (0.60, 1.06, 0.11, 0.13, 0.12), (0.63, 1.06, 0.05, 0.06, 0.06)]
DEER_HEAD = [(-1.06, 1.60, 0.05, 0.07, 0.06), (-0.98, 1.62, 0.065, 0.09, 0.08), (-0.88, 1.66, 0.08, 0.11, 0.10),
             (-0.78, 1.70, 0.09, 0.11, 0.10), (-0.70, 1.72, 0.09, 0.10, 0.10), (-0.66, 1.72, 0.07, 0.08, 0.08)]


def deer():
    body = new("deer_body")
    skin(body, DEER_BODY, lambda a, z: "white" if z > 0.42 else ("tint" if math.sin(a) < -0.45 else "pelt"), sides=14)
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
    legs(lg, 0.13, -0.40, 0.42, 0.86, 0.042, 0.04)
    return chk([body, head, lg, antlers], "deer")


# ---------------------------------------------------------------- the rabbit
RAB_BODY = [(-0.09, 0.14, 0.08, 0.10, 0.09), (0.00, 0.15, 0.115, 0.12, 0.10), (0.10, 0.16, 0.125, 0.125, 0.105),
            (0.18, 0.16, 0.11, 0.115, 0.095), (0.21, 0.15, 0.07, 0.08, 0.08)]
RAB_HEAD = [(-0.20, 0.215, 0.035, 0.04, 0.035), (-0.16, 0.225, 0.06, 0.065, 0.06), (-0.11, 0.225, 0.075, 0.08, 0.075),
            (-0.05, 0.22, 0.078, 0.078, 0.07), (0.0, 0.215, 0.07, 0.07, 0.065)]


def rabbit():
    body = new("rabbit_body")
    skin(body, RAB_BODY, "pelt", sides=14)
    body.ball((0.0, 0.15, 0.175), 0.045, "white", seg=4)  # the round white scut, at the back
    for x in (-1, 1):
        body.ball((0.07 * x, 0.03, 0.12), 0.05, "pelt~-4", seg=3, squash=(0.8, 0.5, 1.6))  # the hind feet
    head = new("rabbit_head")
    skin(head, RAB_HEAD, "head", sides=12)
    head.ball((0.0, 0.205, -0.20), 0.02, "head~6", seg=3)  # the nose
    for x in (-1, 1):
        eye(head, (0.05 * x, 0.24, -0.12), 0.018)
        at = (0.032 * x, 0.27, -0.09)
        rot = (0.3, 0.0, -x * 0.12)
        placed(head, leaf(0.02, 0.18, 0.007, "head", sides=4, tip=0.6), at, rot)  # long ears laid back
        placed(head, leaf(0.013, 0.16, 0.004, "head~8", sides=4, tip=0.6), add(at, turn((0.0, 0.0, -0.0065), *rot)), rot)  # the pale inside of the ear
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
