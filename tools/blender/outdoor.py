"""Things out of doors: the wheel, carts, a wagon and its canvas, woodpiles, hay, beehives, a trough, a scarecrow, a fence
panel, a flower box and a rowboat. Written to match the code drawings in src/gfx/dressing.gd, so a part placed with the same
yaw stands where the drawing did. See README.md here.

Each piece keeps the code's own local shape, including its orientation: a cart's shafts run towards +z, a wagon's towards -z.
The game places them with the same basis that dressing.gd uses, so the orientation is not a convention to change here.

Into assets/parts/fine/outdoor.glb. Light graphics draw these in code, as they always did.
"""
import math

from kit import Part


def cylinder(part, at, r0, r1, h, slot, sides=8):
    """Stands on at, the bottom ring r0 and the top r1, h high: the same as MB.cyl in the game."""
    x, y, z = at
    part.loft([(x, y, z, r0, r0), (x, y + h, z, r1, r1)], slot, sides=sides)


def wheel(part, c, r):
    """A wheel with its axle along x, centred on c: a rim of short planks, spokes, and a hub. The same as dressing.gd wheel()."""
    x, y, z = c
    for i in range(10):
        a = math.tau * i / 10.0
        part.box((x, y + math.sin(a) * r * 0.92, z + math.cos(a) * r * 0.92), (0.08, 0.11, r * 0.64), "wood~-5", rot=(-a + math.pi / 2, 0, 0))
        if i % 2 == 0:
            part.box((x, y + math.sin(a) * r * 0.46, z + math.cos(a) * r * 0.46), (0.05, 0.05, r * 0.9), "wood", rot=(-a, 0, 0))
    part.tube([(x - 0.18, y, z), (x, y, z)], 0.09, "wood", sides=6)


def wheel_part():
    p = Part("wheel")
    wheel(p, (0.0, 0.0, 0.0), 0.52)  # the game scales it to the radius it is given
    return p


def cart_part():
    p = Part("cart")
    p.box((0.0, 0.72, 0.0), (1.3, 0.10, 2.1), "wood~2")
    for k in (-1, 1):
        p.box((k * 0.65, 0.93, 0.0), (0.08, 0.34, 2.1), "wood")
        p.box((k * 0.5, 0.62, 1.75), (0.08, 0.08, 1.7), "wood", rot=(0.12, 0.0, 0.0))
        wheel(p, (k * 0.80, 0.52, -0.1), 0.52)
    return p


def woodpile_part():
    """Two metres wide: the game stretches it across x for any other width."""
    p = Part("woodpile")
    wide = 2.0
    for row in range(4):
        n = int(wide / 0.27) - row % 2
        for i in range(n):
            x = (i - (n - 1) * 0.5) * 0.27
            y = 0.13 + row * 0.235
            p.tube([(x, y, -0.36), (x, y, 0.36)], 0.13, "wood~%d" % -(3 + 2 * ((i * 3 + row) % 3)), sides=6)
            p.tube([(x, y, 0.36), (x, y, 0.375)], 0.115, ["sack", "sack~-2", "sack~-4"][(i + row) % 3], sides=6)
    for k in (-1, 1):
        p.box((k * (wide * 0.5 + 0.06), 0.55, 0.0), (0.09, 1.15, 0.6), "wood")
    return p


def hay_part():
    p = Part("hay")
    cylinder(p, (0.0, -0.1, 0.0), 1.25, 1.45, 0.9, "straw~-4", sides=10)
    cylinder(p, (0.0, 0.8, 0.0), 1.45, 0.95, 0.85, "straw", sides=10)
    cylinder(p, (0.0, 1.65, 0.0), 0.95, 0.12, 0.75, "straw~1", sides=10)
    cylinder(p, (0.0, 2.2, 0.0), 0.05, 0.04, 0.6, "wood", sides=4)
    return p


def hives_part():
    p = Part("hives")
    p.box((0.0, 0.35, 0.0), (1.9, 0.08, 0.6), "wood")
    for k in (-1, 0, 1):
        for i in range(4):
            cylinder(p, (k * 0.6, 0.39 + i * 0.12, 0.0), 0.25 - i * 0.045, 0.23 - i * 0.06, 0.13, "straw" if i % 2 == 0 else "straw~-2", sides=9)
        p.box((k * 0.6, 0.46, 0.235), (0.10, 0.06, 0.04), "leather")
    return p


def trough_part():
    p = Part("trough")
    p.box((0.0, 0.26, 0.0), (1.7, 0.5, 0.6), "stone")
    p.box((0.0, 0.50, 0.0), (1.45, 0.03, 0.38), "water")
    return p


def scarecrow_part():
    """Post, arm bar, sack head and hat. The arms are cloth hung from the bar, and stay in the code."""
    p = Part("scarecrow")
    p.tube([(0.0, 0.0, 0.0), (0.0, 1.9, 0.0)], 0.05, "wood", sides=5)
    p.box((0.0, 1.38, 0.0), (1.5, 0.07, 0.07), "wood", rot=(0.0, 0.0, 0.04))
    cylinder(p, (0.0, 0.75, 0.0), 0.32, 0.20, 0.72, "cord", sides=7)
    p.ball((0.0, 1.72, 0.0), 0.19, "sack", seg=7)
    cylinder(p, (0.0, 1.80, 0.0), 0.36, 0.33, 0.04, "cord", sides=9)
    cylinder(p, (0.0, 1.84, 0.0), 0.19, 0.12, 0.22, "cord~-1", sides=8)
    return p


def fence_part():
    """One panel, 1.5 metres along x, its posts at the ends: the game stretches it to fit each stretch of fence."""
    p = Part("fence")
    for x in (-0.75, 0.75):
        p.box((x, 0.42, 0.0), (0.11, 1.05, 0.11), "wood")
    for y in (0.40, 0.76):
        p.box((0.0, y, 0.0), (1.62, 0.09, 0.05), "wood~1")
    return p


def flowerbox_part():
    """A box one metre long along x: the game stretches it to the width it is given. The flowers stay in the code."""
    p = Part("flowerbox")
    p.box((0.0, 0.0, 0.0), (1.0, 0.17, 0.22), "wood")
    return p


def rowboat_part():
    """The hull is painted `hull`, so each boat can have its own cloth; the planks inside are wood."""
    p = Part("rowboat")
    ribs = [(-1.75, 0.10, 0.62), (-1.2, 0.52, 0.42), (0.0, 0.66, 0.36), (1.1, 0.55, 0.42), (1.7, 0.42, 0.5)]
    for i in range(len(ribs) - 1):
        a, z = ribs[i], ribs[i + 1]
        for s in (-1, 1):
            q = [(s * a[1], a[2], a[0]), (s * z[1], z[2], z[0]), (s * a[1] * 0.5, 0.0, a[0] * 0.9), (s * z[1] * 0.5, 0.0, z[0] * 0.9)]
            mid = (0.0, 0.5, (a[0] + z[0]) * 0.5)
            far = (s * 9.0, 0.3, 0.0)
            for t in ((0, 1, 2), (1, 3, 2)):
                p.tri(q[t[0]], q[t[1]], q[t[2]], "hull", mid)
                p.tri(q[t[0]], q[t[1]], q[t[2]], "wood~1", far)
        p.box((0.0, 0.05, (a[0] + z[0]) * 0.45), (0.6, 0.05, 1.1), "wood")
    for z in (-0.6, 0.55):
        p.box((0.0, 0.34, z), (1.15, 0.05, 0.26), "wood~1")
    p.tube([(0.35, 0.42, -0.9), (0.35, 0.42, 1.2)], 0.03, "wood~1", sides=4)
    return p


def wagon_part():
    """The body of a carrier's wagon, shafts towards -z, without its wheels (they turn, so the game draws them) or its canvas."""
    p = Part("wagon")
    p.box((0.0, 0.98, 0.0), (2.0, 0.12, 3.7), "oak~2")
    for z in (-1.15, 1.15):
        p.box((0.0, 0.66, z), (2.3, 0.14, 0.14), "wood~-6")
    for s in (-1, 1):
        for k in range(2):
            p.box((s * (1.03 + k * 0.05), 1.18 + k * 0.28, 0.0), (0.07, 0.24, 3.7), "oak~%d" % (2 + k))
        for z in (-1.7, -0.6, 0.6, 1.7):
            p.box((s * 1.12, 1.30, z), (0.08, 0.72, 0.10), "wood")
        p.box((0.0, 1.28, s * 1.82), (2.0, 0.5, 0.08), "oak~2")
        p.box((s * 0.46, 0.94, -2.95), (0.08, 0.08, 2.5), "wood")
    p.box((0.0, 1.62, -1.45), (1.9, 0.09, 0.5), "oak~2")
    return p


def canvas_part():
    """The arched cover over the wagon. The one stripe down the middle is `dye`, which the caller paints."""
    p = Part("canvas")
    n = 9

    def at(i, j):
        a = math.pi * j / n
        sag = 0.0 if i % 2 == 0 else 0.07
        return (math.cos(a) * (1.12 - sag), 1.42 + math.sin(a) * (1.35 - sag), -0.95 + i * 0.45)

    mid = (0.0, 1.4, 0.5)
    for i in range(6):
        for j in range(n):
            slot = "dye" if j == 4 else ("linen" if i % 2 == 0 else "linen~-2")
            inner = slot.split("~")[0] + "~-15"  # the face that looks in is darker
            for t in ((at(i, j), at(i + 1, j), at(i, j + 1)), (at(i + 1, j), at(i + 1, j + 1), at(i, j + 1))):
                p.tri(t[0], t[1], t[2], slot, mid)
                centre = tuple((t[0][k] + t[1][k] + t[2][k]) / 3.0 * 2.0 - mid[k] for k in range(3))
                p.tri(t[0], t[1], t[2], inner, centre)
    return p


def pieces():
    return [wheel_part(), cart_part(), woodpile_part(), hay_part(), hives_part(), trough_part(), scarecrow_part(), fence_part(),
            flowerbox_part(), rowboat_part(), wagon_part(), canvas_part()]
