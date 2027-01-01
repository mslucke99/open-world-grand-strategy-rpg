"""The small beasts of the country, written to match src/world3d/critters.gd mesh().

Each beast is three or four objects: the body (`<kind>_body`), the head with its neck (`<kind>_head`), the legs
(`<kind>_legs`), and for some a variant only (`cow_spots`, `deer_antlers`). The game does not move these with a skeleton.
Its vertex shader bends the legs and the head by the alpha of each vertex colour, so the alpha is carried by the slot
instead:

- `pelt`, `ink`, `tint`, `white`: alpha 1, the body. Never moved.
- `head`, `head_ink`, `head_tint`, `head_horn`, `head_red`, `head_gold`: alpha 0.8, the head, which turns about the neck.
- `leg_a`: alpha 0.6, and `leg_b`: alpha 0.3. The two diagonal pairs of legs, which swing in opposite phase.

The game sets each slot's colour and alpha when it builds the mesh (critters.gd does this with the same alphas). Steps
("pelt~-7") are the darkened and lightened colours the code makes. The child is a person, not a beast, and stays in code.
Into assets/parts/fine/critters.glb. See README.md here.
"""
import math

from kit import Part, turn

PI = math.pi


def axis(p, at, rot, h, r0, r1, slot, sides=5):
    """A cylinder as MB.cyl draws it: from `at`, h along the axis turned by rot (the game's Euler order)."""
    top = tuple(a + b for a, b in zip(at, turn((0.0, h, 0.0), *rot)))
    p.tube([at, top], [r0, r1], slot, sides=sides)


def legs(p, x, z0, z1, h, r):
    """The four legs, each a cylinder from the ground: the same pairs, and the same alpha, as critters.gd legs()."""
    for qx, qz, slot in ((x, z0, "leg_a"), (-x, z0, "leg_b"), (x, z1, "leg_b"), (-x, z1, "leg_a")):
        p.tube([(qx, 0.0, qz), (qx, h, qz)], [r * 0.75, r], slot, sides=5)


def hen():
    body = Part("hen_body")
    body.ball((0.0, 0.26, 0.0), 0.15, "pelt", seg=7, squash=(1.0, 0.85, 1.0))
    body.box((0.0, 0.36, 0.17), (0.05, 0.20, 0.13), "pelt~-5", rot=(0.6, 0.0, 0.0))
    head = Part("hen_head")
    axis(head, (0.0, 0.28, -0.10), (-0.35, 0.0, 0.0), 0.17, 0.075, 0.045, "head", sides=6)
    head.ball((0.0, 0.47, -0.17), 0.058, "head", seg=6)
    head.box((0.0, 0.54, -0.17), (0.02, 0.06, 0.09), "head_red")
    axis(head, (0.0, 0.465, -0.21), (-PI / 2, 0.0, 0.0), 0.06, 0.018, 0.0, "head_gold", sides=4)
    lg = Part("hen_legs")
    lg.tube([(0.05, 0.0, 0.01), (0.05, 0.17, 0.01)], [0.014, 0.016], "leg_a", sides=4)
    lg.tube([(-0.05, 0.0, 0.01), (-0.05, 0.17, 0.01)], [0.014, 0.016], "leg_b", sides=4)
    return [body, head, lg]


def dog_or_cat(kind):
    k = 1.0 if kind == "dog" else 0.52
    body = Part(kind + "_body")
    body.box((0.0, 0.46 * k, 0.0), (0.23 * k, 0.24 * k, 0.70 * k), "pelt")
    axis(body, (0.0, 0.52 * k, 0.33 * k), (0.75, 0.0, 0.0), (0.34 if kind == "dog" else 0.62) * k, 0.035 * k, 0.018 * k, "pelt", sides=5)
    head = Part(kind + "_head")
    head.box((0.0, 0.64 * k, -0.42 * k), (0.20 * k, 0.20 * k, 0.24 * k), "head~2")
    head.box((0.0, 0.60 * k, -0.58 * k), (0.10 * k, 0.10 * k, 0.14 * k), "head~-8")
    for x in (-1, 1):
        axis(head, (x * 0.07 * k, 0.72 * k, -0.40 * k), (0.0, 0.0, 0.0), 0.13 * k, 0.045 * k, 0.0, "head~-7", sides=4)
    lg = Part(kind + "_legs")
    legs(lg, 0.10 * k, -0.24 * k, 0.24 * k, 0.40 * k, 0.045 * k)
    return [body, head, lg]


def sheep():
    body = Part("sheep_body")
    body.ball((0.0, 0.66, 0.02), 0.30, "pelt", seg=8, squash=(1.13, 1.03, 1.73))  # the fleece, as a few lumps
    for at, r in (((0.10, 0.82, 0.18), 0.12), ((-0.12, 0.80, -0.16), 0.12), ((0.0, 0.88, -0.10), 0.11)):
        body.ball(at, r, "pelt~2", seg=6)
    head = Part("sheep_head")
    head.box((0.0, 0.84, -0.56), (0.17, 0.20, 0.30), "head_ink", rot=(0.35, 0.0, 0.0))
    for x in (-1, 1):
        head.box((x * 0.14, 0.90, -0.46), (0.13, 0.04, 0.07), "head_ink", rot=(0.0, 0.0, -x * 0.3))
    lg = Part("sheep_legs")
    legs(lg, 0.15, -0.28, 0.28, 0.46, 0.045)
    return [body, head, lg]


def goat():
    body = Part("goat_body")
    body.box((0.0, 0.64, 0.0), (0.32, 0.34, 0.86), "pelt")
    head = Part("goat_head")
    head.box((0.0, 0.84, -0.56), (0.17, 0.20, 0.30), "head_tint", rot=(0.35, 0.0, 0.0))
    for x in (-1, 1):
        head.box((x * 0.14, 0.90, -0.46), (0.13, 0.04, 0.07), "head_ink", rot=(0.0, 0.0, -x * 0.3))
        axis(head, (x * 0.06, 0.92, -0.46), (0.7, 0.0, x * -0.16), 0.28, 0.028, 0.006, "head_horn", sides=4)
    lg = Part("goat_legs")
    legs(lg, 0.15, -0.28, 0.28, 0.46, 0.045)
    return [body, head, lg]


def cow():
    body = Part("cow_body")
    body.box((0.0, 1.10, 0.0), (0.66, 0.72, 1.72), "pelt")
    body.box((0.0, 1.42, 0.1), (0.50, 0.14, 1.5), "pelt~2")
    body.ball((0.0, 0.80, 0.42), 0.20, "tint", seg=6, squash=(1.0, 0.6, 1.0))  # the udder
    axis(body, (0.0, 1.36, 0.86), (PI - 0.12, 0.0, 0.0), 0.85, 0.03, 0.022, "pelt~-7", sides=4)  # the tail
    head = Part("cow_head")
    head.box((0.0, 1.30, -1.00), (0.36, 0.42, 0.46), "head", rot=(0.3, 0.0, 0.0))
    head.box((0.0, 1.30, -1.32), (0.30, 0.32, 0.42), "head~1", rot=(0.45, 0.0, 0.0))
    head.box((0.0, 1.17, -1.50), (0.24, 0.18, 0.12), "head_tint", rot=(0.45, 0.0, 0.0))
    for x in (-1, 1):
        axis(head, (x * 0.15, 1.48, -1.16), (0.0, 0.0, -x * 0.9), 0.32, 0.04, 0.008, "head_horn", sides=5)
    lg = Part("cow_legs")
    legs(lg, 0.24, -0.62, 0.62, 0.78, 0.085)
    spots = Part("cow_spots")  # the black-and-white one only
    for at in ((0.335, 1.18, 0.3), (-0.335, 1.05, -0.2), (0.335, 1.0, -0.45)):
        spots.box(at, (0.02, 0.40, 0.52), "ink")
    return [body, head, lg, spots]


def deer():
    body = Part("deer_body")
    body.box((0.0, 1.02, 0.0), (0.34, 0.40, 1.08), "pelt")
    body.box((0.0, 0.84, 0.05), (0.28, 0.08, 0.86), "tint")  # the belly
    body.box((0.0, 1.10, 0.56), (0.15, 0.17, 0.06), "white")  # the rump
    head = Part("deer_head")
    axis(head, (0.0, 1.08, -0.44), (-0.55, 0.0, 0.0), 0.60, 0.13, 0.085, "head", sides=6)
    head.box((0.0, 1.66, -0.88), (0.15, 0.16, 0.36), "head", rot=(0.25, 0.0, 0.0))
    for x in (-1, 1):
        head.box((x * 0.14, 1.75, -0.74), (0.17, 0.09, 0.04), "head~3", rot=(0.0, 0.0, x * 0.5))
    antlers = Part("deer_antlers")  # the stag only
    for x in (-1, 1):
        a = (x * 0.05, 1.74, -0.76)
        m = (a[0] + x * 0.24, a[1] + 0.38, a[2] + 0.14)
        tips = [(a, m),
                (m, (m[0] + x * 0.03, m[1] + 0.36, m[2] - 0.08)),
                (m, (m[0] + x * 0.20, m[1] + 0.20, m[2] + 0.10)),
                ((a[0] + (m[0] - a[0]) * 0.45, a[1] + (m[1] - a[1]) * 0.45, a[2] + (m[2] - a[2]) * 0.45),
                 (a[0] + (m[0] - a[0]) * 0.45 + x * 0.02, a[1] + (m[1] - a[1]) * 0.45 + 0.22, a[2] + (m[2] - a[2]) * 0.45 - 0.20))]
        for p0, p1 in tips:
            antlers.tube([p0, p1], [0.026, 0.012], "head_horn", sides=4)
    lg = Part("deer_legs")
    legs(lg, 0.13, -0.40, 0.42, 0.86, 0.042)
    return [body, head, lg, antlers]


def rabbit():
    body = Part("rabbit_body")
    body.ball((0.0, 0.14, 0.05), 0.135, "pelt", seg=7, squash=(1.0, 0.9, 1.0))
    body.ball((0.0, 0.15, 0.19), 0.048, "white", seg=5)  # the nose, which does not turn with the head
    head = Part("rabbit_head")
    head.ball((0.0, 0.22, -0.11), 0.082, "head", seg=6, squash=(1.0, 0.95, 1.0))
    for x in (-1, 1):
        head.box((x * 0.032, 0.36, -0.09), (0.034, 0.18, 0.018), "head~3", rot=(-0.15, 0.0, -x * 0.12))
    return [body, head]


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
