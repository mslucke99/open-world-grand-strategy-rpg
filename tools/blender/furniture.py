"""The furniture of a house and what stands on it. Written to assets/parts/fine/room.glb only: Light graphics go on
drawing these in code (src/gfx/furnish.gd and wares.gd), so there is no plain set.

Sizes are those of the drawings they replace, so nothing moves and nothing blocks a doorway. A piece of furniture stands
on the floor at its own middle and FACES +z, as Furnish draws it (the other parts face -z). Every piece is its own object.
"""
import math

from kit import Part, add

TAU = math.tau
SOFT = {"linen", "dye", "straw", "glass", "wax", "bread", "crust", "cheese", "meat", "pewter", "brass", "glaze", "leather", "bone"}


def part(name, seed=1):
    p = Part(name, seed=seed)
    p.fine = False  # every curve here is drawn with the sides it needs
    p.soft = set(SOFT)
    return p


def lathe(p, rows, slot, sides=12, at=(0, 0, 0), caps=True):
    """Turned on a lathe: rows of (height, radius), foot first."""
    return p.loft([(0, y, 0, r, r) for y, r in rows], slot, sides, origin=at, caps=caps)


def dish(p, rows, slot, sides=12, at=(0, 0, 0)):
    """The hollow of a turned thing, seen from above: rows of (height, radius) from the rim inwards. A lathe faces away from
    its axis, which would leave the inside of a bowl facing nobody."""
    for (y0, r0), (y1, r1) in zip(rows, rows[1:]):
        under = add(at, (0, min(y0, y1) - 1.0, 0))
        for i in range(sides):
            a0, a1 = TAU * i / sides, TAU * (i + 1) / sides
            p.quad(add(at, (math.cos(a0) * r0, y0, math.sin(a0) * r0)), add(at, (math.cos(a1) * r0, y0, math.sin(a1) * r0)),
                   add(at, (math.cos(a1) * r1, y1, math.sin(a1) * r1)), add(at, (math.cos(a0) * r1, y1, math.sin(a0) * r1)), slot, under)


def board(p, at, size, tone, chamfer=0.006, rot=(0, 0, 0), base="wood"):
    p.box(at, size, "%s~%d" % (base, tone), rot, chamfer=chamfer)


def boards(p, at, size, n, along=0, gap=0.004, tones=(2, 0, 1, -1, 3), chamfer=0.005):
    """A flat thing of n planks. along: the axis the planks run (0 x, 1 y, 2 z); they are laid side by side on the other wide one."""
    thin = min(range(3), key=lambda i: size[i])
    across = next(i for i in range(3) if i not in (along, thin))
    wide = size[across] / n
    for k in range(n):
        c, s = list(at), list(size)
        c[across] += (k + 0.5) * wide - size[across] / 2
        s[across] = wide - gap
        board(p, tuple(c), tuple(s), tones[k % len(tones)], chamfer)


def peg(p, at, facing=2, slot="wood~-6", r=0.010):
    size = [r * 2, r * 2, r * 2]
    size[facing] = 0.008
    p.box(at, tuple(size), slot, chamfer=r * 0.4)


def stud(p, at, slot="iron~2", r=0.012):
    p.ball(at, r, slot, 5)


def disc(p, r, y0, y1, n, at=(0, 0, 0), tones=(2, 0, 1, -1, 3, 1, 0)):
    """A round top of n planks."""
    def half(x): return math.sqrt(max(r * r - x * x, 0.0))
    for i in range(n):
        x0 = -r + 2 * r * i / n + 0.0025
        x1 = -r + 2 * r * (i + 1) / n - 0.0025
        xs = [x0 + (x1 - x0) * k / 4.0 for k in range(5)]
        ring = [(x, half(x)) for x in xs] + [(x, -half(x)) for x in reversed(xs)]
        slot = "wood~%d" % tones[i % len(tones)]
        mid = add(at, ((x0 + x1) / 2, (y0 + y1) / 2, 0))
        for k in range(len(ring)):
            (ax, az), (bx, bz) = ring[k], ring[(k + 1) % len(ring)]
            p.quad(add(at, (ax, y0, az)), add(at, (bx, y0, bz)), add(at, (bx, y1, bz)), add(at, (ax, y1, az)), slot, mid)
        for k in range(4):
            a, b = xs[k], xs[k + 1]
            for y in (y0, y1):
                p.quad(add(at, (a, y, -half(a))), add(at, (b, y, -half(b))), add(at, (b, y, half(b))), add(at, (a, y, half(a))), slot, mid)


# ---------------------------------------------------------------- the inn

def table():
    """Round, on one turned foot. Its top is at 0.92, where the game lays it."""
    p = part("table", 3)
    for i in range(4):
        a = i * TAU / 4 + 0.6
        d = (math.cos(a), math.sin(a))
        p.tube([(d[0] * 0.05, 0.17, d[1] * 0.05), (d[0] * 0.17, 0.105, d[1] * 0.17), (d[0] * 0.30, 0.040, d[1] * 0.30), (d[0] * 0.40, 0.030, d[1] * 0.40)],
               [0.052, 0.045, 0.034, 0.026], "wood~-2", 6)
    lathe(p, [(0.05, .085), (.09, .125), (.15, .115), (.19, .070), (.24, .095), (.34, .110), (.46, .080), (.60, .062), (.66, .090), (.70, .066), (.78, .085), (.82, .155)], "wood", 12)
    for rz in (0.0, TAU / 4):
        p.box((0, 0.82, 0), (1.20, 0.05, 0.10), "wood~-3", (0, rz, 0), chamfer=0.008)
    lathe(p, [(0.80, .72), (.85, .76)], "wood~-4", 24, caps=False)
    disc(p, 0.80, 0.84, 0.92, 7)
    lathe(p, [(0.846, .806), (.862, .812), (.900, .812), (.914, .806)], "wood~-1", 32, caps=False)
    return p


def chair():
    """Its back is towards +z. The seat is at 0.47."""
    p = part("chair", 5)
    for sx in (-1, 1):
        lathe(p, [(0.0, .020), (.05, .027), (.09, .021), (.20, .030), (.34, .022), (.38, .028), (.44, .027)], "wood~-2", 8, at=(sx * 0.18, 0, -0.17))
        p.tube([(sx * 0.18, 0.0, 0.185), (sx * 0.18, 0.46, 0.180), (sx * 0.178, 0.74, 0.196), (sx * 0.175, 0.99, 0.232)], [0.024, 0.028, 0.026, 0.023], "wood~-1", 6)
        lathe(p, [(0.985, .020), (1.01, .032), (1.04, .012)], "wood", 8, at=(sx * 0.175, 0, 0.234))
        p.box((sx * 0.185, 0.14, 0.005), (0.026, 0.030, 0.34), "wood~-3", chamfer=0.006)
        p.box((sx * 0.20, 0.43, 0.005), (0.045, 0.060, 0.38), "wood~1", chamfer=0.008)
    for z in (-0.175, 0.175):
        p.box((0, 0.43, z), (0.40, 0.060, 0.045), "wood~1", chamfer=0.008)
    p.box((0, 0.17, -0.17), (0.34, 0.028, 0.026), "wood~-3", chamfer=0.006)
    for k in range(9):  # the rush of the seat, laid front to back
        x = -0.168 + k * 0.042
        p.tube([(x, 0.448, -0.19), (x, 0.466, -0.06), (x, 0.462, 0.07), (x, 0.448, 0.185)], 0.0225, "straw~%d" % (k % 3 - 1), 5)
    for y, h, z in ((0.66, 0.075, 0.190), (0.89, 0.105, 0.212)):
        for k in range(5):  # a slat that bows behind the back
            x0, x1 = -0.17 + k * 0.068, -0.17 + (k + 1) * 0.068
            bow = lambda x: z + 0.022 * (1 - (x / 0.17) ** 2)
            a, b = (x0, y, bow(x0)), (x1, y, bow(x1))
            p.box(((x0 + x1) / 2, y, (a[2] + b[2]) / 2), (0.074, h, 0.022), "wood~1", (0, -math.atan2(b[2] - a[2], x1 - x0), 0), chamfer=0.005)
    return p


def longtable():
    """A trestle table four metres long and a metre and a quarter deep, its top at 0.88."""
    p = part("longtable", 7)
    boards(p, (0, 0.835, 0), (4.0, 0.09, 1.26), 5, along=0, gap=0.006)
    for x in (-1.93, 1.93):
        p.box((x, 0.835, 0), (0.15, 0.102, 1.29), "wood~-2", chamfer=0.012)
        for z in (-0.48, 0, 0.48):
            peg(p, (x, 0.887, z), facing=1)
    for s in (-1, 1):
        x = s * 1.52
        p.box((x, 0.055, 0), (0.24, 0.11, 1.20), "wood~-3", chamfer=0.022)
        p.box((x, 0.745, 0), (0.20, 0.085, 1.02), "wood~-2", chamfer=0.016)
        for z in (-1, 1):
            p.box((x, 0.40, z * 0.26), (0.13, 0.68, 0.13), "wood~-1", (z * -0.22, 0, 0), chamfer=0.020)
            for y in (0.13, 0.68):
                peg(p, (x + s * 0.070, y, z * (0.33 if y < 0.4 else 0.21)), facing=0)
        p.box((x + s * 0.155, 0.30, 0), (0.07, 0.17, 0.05), "wood~3", (0, 0, 0), chamfer=0.010)  # the wedge through the stretcher
    p.box((0, 0.30, 0), (3.42, 0.10, 0.07), "wood~-2", chamfer=0.012)
    return p


def chest():
    p = part("chest", 9)
    w, d = 1.23, 0.66
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box((sx * (w / 2 - 0.05), 0.035, sz * (d / 2 - 0.05)), (0.11, 0.07, 0.11), "wood~-4", chamfer=0.015)
    p.box((0, 0.27, 0), (w - 0.06, 0.40, d - 0.06), "wood~-7")
    for k, y in enumerate((0.125, 0.265, 0.405)):
        for z in (-d / 2 + 0.018, d / 2 - 0.018):
            board(p, (0, y, z), (w, 0.134, 0.036), [2, 0, 1][k])
        for x in (-w / 2 + 0.018, w / 2 - 0.018):
            board(p, (x, y, 0), (0.036, 0.134, d - 0.07), [1, 3, 0][k])
    # the lid, staved over a curve
    def over(t, out=0.0): return (0.50 + math.sin(t) * (0.150 + out), math.cos(t) * (d / 2 + out))
    n = 7
    for k in range(n):
        t0, t1 = math.pi * k / n, math.pi * (k + 1) / n
        (y0, z0), (y1, z1) = over(t0 + 0.012), over(t1 - 0.012)
        slot = "wood~%d" % [1, 3, 0, 2, 0, 3, 1][k]
        for x0, x1 in ((-w / 2, -w / 6), (-w / 6, w / 6), (w / 6, w / 2)):
            p.quad((x0, y0, z0), (x1, y0, z0), (x1, y1, z1), (x0, y1, z1), slot, (0, 0.45, 0))
    for x in (-w / 2, w / 2):
        ring = [(x, *over(math.pi * k / 10)) for k in range(11)]
        for k in range(10):
            p.tri(ring[k], ring[k + 1], (x, 0.50, 0), "wood~-2", (x * 0.5, 0.5, 0))
    for x in (-w / 2 + 0.07, 0.0, w / 2 - 0.07):
        for k in range(10):  # iron straps over the lid and down both faces
            (y0, z0), (y1, z1) = over(math.pi * k / 10, 0.010), over(math.pi * (k + 1) / 10, 0.010)
            p.quad((x - 0.028, y0, z0), (x + 0.028, y0, z0), (x + 0.028, y1, z1), (x - 0.028, y1, z1), "iron", (x, 0.45, 0))
        for z in (-d / 2 - 0.006, d / 2 + 0.006):
            p.box((x, 0.29, z), (0.056, 0.45, 0.014), "iron", chamfer=0.004)
            for y in (0.10, 0.30, 0.47):
                stud(p, (x, y, z + math.copysign(0.008, z)))
    p.box((0, 0.495, d / 2 + 0.014), (w + 0.012, 0.028, 0.012), "iron~-2", chamfer=0.003)
    p.box((0, 0.42, d / 2 + 0.026), (0.15, 0.17, 0.020), "brass", chamfer=0.006)  # the lock and its hasp
    p.box((0, 0.515, d / 2 + 0.030), (0.045, 0.10, 0.016), "iron~3", chamfer=0.005)
    lathe(p, [(0.395, .013), (.422, .013)], "iron~-6", 8, at=(0, 0, d / 2 + 0.040))
    for sx in (-1, 1):
        ring = [(sx * (w / 2 + 0.035), 0.31 - math.sin(math.pi * k / 8) * 0.07, math.cos(math.pi * k / 8) * 0.09) for k in range(9)]
        p.tube(ring, 0.012, "iron~2", 6)
        for z in (-0.09, 0.09):
            p.box((sx * (w / 2 + 0.014), 0.31, z), (0.03, 0.045, 0.045), "iron", chamfer=0.008)
    return p


def mug():
    p = part("mug", 11)
    n = 10
    for i in range(n):
        a0, a1 = TAU * i / n + 0.02, TAU * (i + 1) / n - 0.02
        for (y0, r0), (y1, r1) in (((0.0, .060), (.075, .066)), ((.075, .066), (.150, .061))):
            p.quad((math.cos(a0) * r0, y0, math.sin(a0) * r0), (math.cos(a1) * r0, y0, math.sin(a1) * r0), (math.cos(a1) * r1, y1, math.sin(a1) * r1),
                   (math.cos(a0) * r1, y1, math.sin(a0) * r1), "wood~%d" % [2, 0, 1][i % 3], (0, (y0 + y1) / 2, 0))
    lathe(p, [(0.002, .058), (.148, .058)], "wood~-6", n)
    for y in (0.022, 0.115):
        lathe(p, [(y, .0685), (y + 0.014, .0685)], "pewter~-3", 12, caps=False)
    lathe(p, [(0.142, .056), (.156, .058), (.168, .044), (.174, .015)], "linen~6", 10)  # the froth
    for i in range(4):
        a = i * 1.7
        p.ball((math.cos(a) * 0.030, 0.163, math.sin(a) * 0.030), 0.016, "linen~7", 6, (1, 0.7, 1))
    p.tube([(0.060, 0.128, 0), (0.100, 0.122, 0), (0.112, 0.078, 0), (0.096, 0.040, 0), (0.062, 0.034, 0)], 0.0115, "wood~-2", 6)
    return p


def bottle():
    p = part("bottle", 13)
    lathe(p, [(0.0, .060), (.012, .074), (.150, .076), (.185, .060), (.215, .032), (.232, .024), (.296, .024), (.300, .031), (.314, .031), (.316, .022)], "glass", 14)
    lathe(p, [(0.314, .018), (.336, .020), (.344, .012)], "straw~-2", 8)
    lathe(p, [(0.060, .0778), (.125, .0778)], "linen", 14, caps=False)
    p.box((0, 0.093, -0.078), (0.040, 0.030, 0.004), "dye~-3")
    p.tube([(math.cos(TAU * i / 12) * 0.027, 0.292, math.sin(TAU * i / 12) * 0.027) for i in range(13)], 0.0045, "leather", 5)
    return p


def candle():
    """A dish with a ring to carry it by; the wick ends at 0.17, where the game puts the flame."""
    p = part("candle", 15)
    lathe(p, [(0.0, .058), (.008, .072), (.026, .078)], "pewter", 16, caps=False)
    dish(p, [(0.026, .078), (.030, .070), (.016, .060), (.016, .001)], "pewter", 16)
    lathe(p, [(0.016, .034), (.040, .036), (.046, .030)], "pewter", 16, caps=False)
    p.tube([(0.072, 0.020, 0), (0.104, 0.034, 0), (0.102, 0.058, 0), (0.078, 0.052, 0), (0.072, 0.026, 0)], 0.0065, "pewter~-2", 5)
    lathe(p, [(0.030, .029), (.090, .027), (.150, .025), (.166, .024), (.162, .008)], "wax", 12)
    for a, top, run in ((0.4, 0.163, 0.060), (2.5, 0.160, 0.035), (4.4, 0.164, 0.090)):
        x, z = math.cos(a) * 0.0275, math.sin(a) * 0.0275
        p.tube([(x * 0.9, top, z * 0.9), (x, top - run * 0.5, z), (x * 1.04, top - run, z * 1.04)], [0.007, 0.0045, 0.0065], "wax~1", 5)
    p.tube([(0, 0.158, 0), (0.002, 0.172, 0.001)], 0.0025, "iron~-6", 4)
    return p


def trencher(p):
    lathe(p, [(0.0, .150), (.006, .170), (.022, .176)], "wood~3", 18, caps=False)
    dish(p, [(0.022, .176), (.027, .166), (.020, .150)], "wood~3", 18)
    dish(p, [(0.020, .150), (.020, .001)], "wood~1", 18)


def meal_bread():
    p = part("meal0", 17)
    trencher(p)
    lathe(p, [(0.020, .082), (.035, .106), (.062, .112), (.090, .094), (.110, .060), (.118, .018)], "bread", 16)
    for k in (-1, 0, 1):
        p.tube([(-0.055, 0.108 - abs(k) * 0.012, k * 0.042 - 0.016), (0, 0.121 - abs(k) * 0.012, k * 0.042), (0.055, 0.108 - abs(k) * 0.012, k * 0.042 + 0.016)],
               [0.004, 0.010, 0.004], "crust~-4", 5)
    for x, z in ((0.125, 0.06), (0.10, 0.10), (-0.13, -0.03)):
        p.ball((x, 0.030, z), 0.011, "crust", 5, (1.3, 0.7, 1))
    p.box((-0.01, 0.028, 0.135), (0.16, 0.006, 0.016), "steel", (0, 0.25, 0), chamfer=0.002)  # a knife
    p.box((0.095, 0.030, 0.109), (0.07, 0.012, 0.022), "wood~-4", (0, 0.25, 0), chamfer=0.004)
    return p


def meal_cheese():
    p = part("meal1", 19)
    trencher(p)
    n, r = 16, 0.108
    for i in range(n - 3):  # a wheel with a piece gone
        a0, a1 = TAU * i / n, TAU * (i + 1) / n
        lo = lambda a, rr, y: (math.cos(a) * rr - 0.012, y, math.sin(a) * rr)
        p.quad(lo(a0, r, .022), lo(a1, r, .022), lo(a1, r, .082), lo(a0, r, .082), "crust~5", (-0.012, 0.05, 0))
        p.tri(lo(a0, r, .082), lo(a1, r, .082), (-0.012, 0.086, 0), "cheese", (-0.012, 0.0, 0))
    for a, side in ((0.0, 1), (TAU * (n - 3) / n, -1)):
        p.quad((-0.012, .022, 0), (math.cos(a) * r - 0.012, .022, math.sin(a) * r), (math.cos(a) * r - 0.012, .082, math.sin(a) * r), (-0.012, .086, 0), "cheese~2",
               (-0.012 + math.cos(a + side * 0.4) * 0.05, 0.05, math.sin(a + side * 0.4) * 0.05))
    a = -TAU * 1.5 / n
    p.box((math.cos(a) * 0.112, 0.042, math.sin(a) * 0.112), (0.075, 0.038, 0.034), "cheese~3", (0, -a + 0.3, 0), chamfer=0.008)
    for x, z in ((0.10, 0.085), (0.125, 0.055), (0.072, 0.11), (0.102, 0.06)):
        p.ball((x, 0.036 if (x, z) != (0.102, 0.06) else 0.058, z), 0.019, "dye~-4", 7)  # plums
    return p


def meal_meat():
    p = part("meal2", 21)
    trencher(p)
    p.loft([(-0.090, 0.058, 0, .006, .006), (-0.062, 0.062, 0, .040, .044), (-0.010, 0.066, 0, .060, .062), (0.045, 0.062, 0, .044, .046), (0.082, 0.058, 0, .018, .018)], "meat", 10)
    p.ball((-0.015, 0.064, 0), 0.066, "meat", 10, (1.25, 0.72, 0.95))
    p.tube([(0.065, 0.062, 0), (0.135, 0.078, 0.004)], 0.012, "bone", 6)
    p.ball((0.142, 0.080, -0.006), 0.016, "bone", 6)
    p.ball((0.142, 0.080, 0.014), 0.015, "bone", 6)
    for i in range(5):
        a = 2.2 + i * 0.45
        p.ball((math.cos(a) * 0.115, 0.030, math.sin(a) * 0.115), 0.018, "straw~-3" if i % 2 else "bread~-3", 6, (1.2, 0.7, 1))
    return p


def keg():
    """On its side on two chocks, its tap towards +z. The barrel itself is 0.34 across at the waist, its middle 0.36 up."""
    p = part("keg", 23)
    n = 16
    profile = [(-0.42, .270), (-0.30, .315), (-0.10, .340), (0.08, .340), (0.28, .314), (0.42, .268)]

    def at(z, r, a): return (math.cos(a) * r, 0.36 + math.sin(a) * r, z)
    for i in range(n):
        a0, a1 = TAU * i / n + 0.012, TAU * (i + 1) / n - 0.012
        slot = "wood~%d" % [1, 3, 0, 2][i % 4]
        for (z0, r0), (z1, r1) in zip(profile, profile[1:]):
            p.quad(at(z0, r0, a0), at(z0, r0, a1), at(z1, r1, a1), at(z1, r1, a0), slot, (0, 0.36, (z0 + z1) / 2))
    for (z0, r0), (z1, r1) in zip(profile, profile[1:]):
        for i in range(n):
            a0, a1 = TAU * i / n, TAU * (i + 1) / n
            p.quad(at(z0, r0 - 0.008, a0), at(z0, r0 - 0.008, a1), at(z1, r1 - 0.008, a1), at(z1, r1 - 0.008, a0), "wood~-7", (0, 0.36, (z0 + z1) / 2))
    for z, sign in ((-0.40, -1), (0.40, 1)):
        for i in range(n):
            a0, a1 = TAU * i / n, TAU * (i + 1) / n
            p.tri(at(z, .252, a0), at(z, .252, a1), (0, 0.36, z), "wood~%d" % [2, 3, 2, 4][i // 4], (0, 0.36, 0))
        for x in (-0.09, 0.09):
            p.box((x, 0.36, z + sign * 0.001), (0.005, 0.47, 0.004), "wood~-5")
    for z, r in ((-0.385, .286), (-0.20, .332), (0.19, .332), (0.375, .288)):
        for i in range(n):
            a0, a1 = TAU * i / n, TAU * (i + 1) / n
            p.quad(at(z - 0.024, r + 0.006, a0), at(z - 0.024, r + 0.006, a1), at(z + 0.024, r + 0.006, a1), at(z + 0.024, r + 0.006, a0), "iron", (0, 0.36, z))
            for s in (-1, 1):
                p.quad(at(z + s * 0.024, r + 0.006, a0), at(z + s * 0.024, r + 0.006, a1), at(z + s * 0.024, r - 0.012, a1), at(z + s * 0.024, r - 0.012, a0), "iron~3", (0, 0.36, z))
    for z in (-0.24, 0.24):
        for sx in (-1, 1):
            p.box((sx * 0.21, 0.055, z), (0.17, 0.11, 0.11), "wood~-3", (0, 0, sx * 0.35), chamfer=0.018)
        p.box((0, 0.025, z), (0.56, 0.05, 0.09), "wood~-4", chamfer=0.01)
    p.tube([(0, 0.23, 0.39), (0, 0.23, 0.50)], 0.026, "brass", 8)
    p.tube([(0, 0.23, 0.49), (0, 0.20, 0.515)], 0.020, "brass~-2", 8)
    p.box((0, 0.275, 0.49), (0.11, 0.022, 0.030), "brass~1", chamfer=0.006)
    p.tube([(0, 0.23, 0.49), (0, 0.27, 0.49)], 0.011, "brass", 6)
    p.box((0, 0.50, 0.405), (0.07, 0.035, 0.012), "linen~-2", chamfer=0.003)  # what somebody chalked on it
    return p


def irons():
    """A stand of hearth tools: poker, tongs, shovel and broom."""
    p = part("irons", 25)
    lathe(p, [(0.0, .130), (.016, .118), (.030, .040), (.050, .022)], "iron", 12)
    p.tube([(0, 0.03, 0), (0, 0.66, 0)], 0.014, "iron~1", 6)
    p.tube([(math.cos(TAU * i / 12) * 0.045, 0.70, math.sin(TAU * i / 12) * 0.045) for i in range(13)], 0.008, "brass", 5)
    p.box((0, 0.575, 0), (0.25, 0.018, 0.03), "iron~2", chamfer=0.005)
    p.box((0, 0.575, 0), (0.03, 0.018, 0.20), "iron~2", chamfer=0.005)
    for x, z in ((-0.115, 0.0), (0.115, 0.0), (0.0, -0.09), (0.0, 0.09)):
        p.tube([(x, 0.60, z), (x, 0.17, z)], 0.0085, "iron~%d" % (1 if x else 3), 6)
        lathe(p, [(0.595, .016), (.625, .022), (.648, .008)], "brass", 8, at=(x, 0, z))
    p.tube([(-0.115, 0.19, 0), (-0.115, 0.11, 0), (-0.078, 0.10, 0)], 0.008, "iron", 5)  # the poker's hook
    for s in (-1, 1):
        p.tube([(0.115, 0.22, s * 0.004), (0.115 + 0.001, 0.14, s * 0.030), (0.108, 0.075, s * 0.014)], 0.007, "iron~-2", 5)
    p.box((0.0, 0.115, -0.09), (0.11, 0.115, 0.012), "iron~-1", chamfer=0.004)  # the shovel
    lathe(p, [(0.150, .018), (.175, .024), (.190, .012)], "wood~-2", 8, at=(0, 0, 0.09))
    for i in range(12):
        a = TAU * i / 12
        p.tube([(math.cos(a) * 0.012, 0.155, 0.09 + math.sin(a) * 0.012), (math.cos(a) * 0.040, 0.055, 0.09 + math.sin(a) * 0.034)], [0.0055, 0.002], "straw~%d" % (i % 3 - 2), 4)
    return p


def lantern():
    """Iron and horn, about its foot; 0.40 to the top of its ring. The game lights the inside."""
    p = part("lantern", 27)
    for y, r in ((0.0, 0.085), (0.245, 0.092)):
        lathe(p, [(y, r), (y + 0.022, r)], "iron", 6)
    for i in range(6):
        a = TAU * i / 6
        p.tube([(math.cos(a) * 0.078, 0.02, math.sin(a) * 0.078), (math.cos(a) * 0.082, 0.25, math.sin(a) * 0.082)], 0.007, "iron~1", 5)
        a1 = TAU * (i + 1) / 6
        p.tube([(math.cos(a) * 0.079, 0.135, math.sin(a) * 0.079), (math.cos(a1) * 0.079, 0.135, math.sin(a1) * 0.079)], 0.004, "iron", 4)
    lathe(p, [(0.265, .095), (.300, .060), (.322, .028), (.340, .026)], "iron~2", 12)
    p.tube([(0, 0.338, -0.030), (0, 0.385, -0.022), (0, 0.400, 0), (0, 0.385, 0.022), (0, 0.338, 0.030)], 0.0065, "iron", 5)
    lathe(p, [(0.022, .030), (.090, .027)], "wax", 8)
    return p


# ---------------------------------------------------------------- beds and what goes on them

def post(p, x, z, high):
    lathe(p, [(0.0, .055), (.10, .068), (.16, .052), (.22, .070), (.55 if high > 1.0 else .48, .066), (high - 0.16, .058), (high - 0.11, .042), (high - 0.08, .062)], "wood~-1", 10, at=(x, 0, z))
    lathe(p, [(high - 0.09, .030), (high - 0.05, .058), (high - 0.01, .050), (high + 0.02, .016)], "wood~1", 10, at=(x, 0, z))


def pillow(p, x, y, z, wide, deep, tone=2):
    rows = 9
    for k in range(rows):
        u0, u1 = -1 + 2 * k / rows, -1 + 2 * (k + 1) / rows
        for top in (1, -1):
            for j in range(6):
                v0, v1 = -1 + j / 3, -1 + (j + 1) / 3

                def at(u, v):
                    puff = max(1 - u ** 4, 0) ** 0.5 * max(1 - v ** 4, 0) ** 0.5
                    return (x + u * wide / 2 * (1 - 0.06 * v * v), y + top * 0.075 * puff, z + v * deep / 2 * (1 - 0.06 * u * u))
                p.quad(at(u0, v0), at(u1, v0), at(u1, v1), at(u0, v1), "linen~%d" % tone, (x, y, z))


def pad(p, x, y0, y1, z, wide, deep, slot, lumps=0.0, seed=1):
    """A mattress: flat on top, its edges rounded over."""
    nx, nz = 10, 14
    r = math.radians

    def top(u, v):
        e = max(1 - abs(u) ** 8, 0) ** 0.3 * max(1 - abs(v) ** 10, 0) ** 0.3
        bump = lumps * (math.sin(u * 7.1 + seed) * math.sin(v * 9.3 + seed * 2) + 0.5 * math.sin(u * 13 - v * 11))
        return (x + u * wide / 2, y0 + (y1 - y0) * (0.55 + 0.45 * e) + bump * e, z + v * deep / 2)
    for i in range(nx):
        for k in range(nz):
            u0, u1 = -1 + 2 * i / nx, -1 + 2 * (i + 1) / nx
            v0, v1 = -1 + 2 * k / nz, -1 + 2 * (k + 1) / nz
            p.quad(top(u0, v0), top(u1, v0), top(u1, v1), top(u0, v1), slot, (x, y0 - 0.3, z))
    for i in range(nx):
        for v in (-1, 1):
            a, b = top(-1 + 2 * i / nx, v), top(-1 + 2 * (i + 1) / nx, v)
            p.quad((a[0], y0, a[2]), (b[0], y0, b[2]), b, a, slot, (x, (y0 + y1) / 2, z))
    for k in range(nz):
        for u in (-1, 1):
            a, b = top(u, -1 + 2 * k / nz), top(u, -1 + 2 * (k + 1) / nz)
            p.quad((a[0], y0, a[2]), (b[0], y0, b[2]), b, a, slot, (x, (y0 + y1) / 2, z))


def bed():
    p = part("bed", 31)
    for sx in (-1, 1):
        post(p, sx * 0.63, -1.10, 1.55)
        post(p, sx * 0.63, 1.10, 0.85)
        p.box((sx * 0.62, 0.31, 0), (0.07, 0.15, 2.18), "wood", chamfer=0.012)
    for z in (-1.10, 1.10):
        p.box((0, 0.31, z), (1.22, 0.15, 0.07), "wood", chamfer=0.012)
    for k in range(7):  # the headboard, its top cut to a curve
        x = -0.51 + k * 0.17
        top = 1.20 + 0.16 * math.cos(x / 0.60 * math.pi / 2)
        board(p, (x, (0.42 + top) / 2, -1.125), (0.164, top - 0.42, 0.045), [2, 0, 1, 3, 1, 0, 2][k])
    p.box((0, 0.47, -1.09), (1.20, 0.07, 0.03), "wood~-3", chamfer=0.008)
    p.tube([(-0.60 + k * 0.10, 1.215 + 0.16 * math.cos((-0.60 + k * 0.10) / 0.60 * math.pi / 2), -1.125) for k in range(13)], 0.030, "wood~-2", 6)
    boards(p, (0, 0.53, 1.12), (1.18, 0.28, 0.045), 6, along=1)
    p.box((0, 0.69, 1.12), (1.24, 0.05, 0.07), "wood~-2", chamfer=0.012)
    pad(p, 0, 0.37, 0.55, 0, 1.19, 2.12, "linen", 0.006, seed=2)
    pillow(p, 0, 0.605, -0.82, 0.86, 0.38)
    return p


def drape(p, y, side, z0, z1, wide, drop, slot, turned="linen"):
    """A cover lying at height y from z0 to z1 and hanging `drop` down both sides, in soft folds."""
    nu, nv = 18, 14

    def at(i, k):
        s = -1 + 2 * i / nu
        v = z0 + (z1 - z0) * k / nv
        w = wide / 2
        flat = 0.78
        if abs(s) <= flat:
            x, h = s / flat * w, y + 0.012 * math.sin(s * 9 + v * 6) * math.sin(v * 8 + s * 3) + 0.008 * math.sin(v * 17 + s * 5)
        else:
            t = (abs(s) - flat) / (1 - flat)
            x = math.copysign(w + 0.035 * math.sin(t * 1.6) + 0.018 * t * math.sin(v * 13 + side), s)
            h = y - drop * t + 0.010 * math.sin(v * 11)
        return (x, h, v)
    for i in range(nu):
        for k in range(nv):
            tone = "%s~%d" % (slot, 0 if (k + 1) % 5 else -3)
            p.quad(at(i, k), at(i + 1, k), at(i + 1, k + 1), at(i, k + 1), tone, (at(i, k)[0] * 0.5, y - 0.6, at(i, k)[2]))
    p.tube([(at(i, 0)[0], at(i, 0)[1] + 0.022, z0 + 0.02) for i in range(nu + 1)], 0.030, turned, 6)  # the sheet turned back over its top


def blanket():
    p = part("blanket", 33)
    drape(p, 0.605, 1, -0.42, 1.10, 1.26, 0.22, "dye")
    return p


def bunk():
    p = part("bunk", 35)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box((sx * 0.63, 0.85, sz * 1.10), (0.11, 1.70, 0.11), "wood~-1", chamfer=0.022)
        p.box((sx * 0.62, 0.24, 0), (0.07, 0.13, 2.18), "wood", chamfer=0.012)
        p.box((sx * 0.62, 1.20, 0), (0.07, 0.13, 2.18), "wood", chamfer=0.012)
        p.box((sx * 0.64, 1.50, -0.15), (0.045, 0.09, 1.85), "wood~1", chamfer=0.010)
    for z in (-1.10, 1.10):
        for y in (0.24, 1.20):
            p.box((0, y, z), (1.22, 0.13, 0.07), "wood", chamfer=0.012)
    boards(p, (0, 0.44, -1.13), (1.17, 0.34, 0.035), 5, along=1)
    for y in (0.20, 1.16):
        for k in range(9):
            board(p, (0, y + 0.085, -0.96 + k * 0.24), (1.20, 0.03, 0.17), [0, 2, 1][k % 3])
    pad(p, 0, 0.30, 0.47, 0, 1.15, 2.10, "linen~-2", 0.008, seed=5)
    pillow(p, 0, 0.52, -0.82, 0.72, 0.34, 0)
    pad(p, 0, 1.27, 1.43, 0, 1.15, 2.10, "straw~-2", 0.007, seed=9)
    drape(p, 1.458, 2, -0.30, 1.04, 1.14, 0.10, "linen", "linen~3")
    for x in (0.34, 0.60):  # a ladder at the foot
        p.tube([(x, 0.02, 1.19), (x - 0.0, 1.58, 1.17)], 0.022, "wood~-2", 6)
    for y in (0.34, 0.63, 0.92, 1.21):
        p.tube([(0.34, y, 1.185), (0.60, y, 1.185)], 0.017, "wood~1", 6)
    return p


def pallet():
    p = part("pallet", 37)
    pad(p, 0, 0.01, 0.17, 0, 0.86, 1.84, "straw", 0.020, seed=13)
    for i in range(150):
        side, t = p.r.randrange(4), p.r.uniform(-1, 1)
        x, z = (t * 0.43, -0.92 if side == 0 else 0.92) if side < 2 else (-0.43 if side == 2 else 0.43, t * 0.92)
        out = (0, 0, math.copysign(1, z)) if side < 2 else (math.copysign(1, x), 0, 0)
        y = p.r.uniform(0.02, 0.11)
        tip = (x + out[0] * p.r.uniform(.03, .09) + p.r.uniform(-.04, .04), max(y + p.r.uniform(-.06, .04), 0.008), z + out[2] * p.r.uniform(.03, .09) + p.r.uniform(-.04, .04))
        p.tube([(x, y, z), tip], [0.006, 0.0015], "straw~%d" % p.r.randint(-3, 3), 3, caps=False)
    for z in (-0.45, 0.30):
        p.tube([(-0.44, 0.04, z), (-0.40, 0.165, z), (-0.20, 0.185, z), (0.20, 0.185, z), (0.40, 0.165, z), (0.44, 0.04, z)], 0.010, "cord", 5)
    pillow(p, 0, 0.215, -0.72, 0.50, 0.28, -3)
    return p


def throw():
    """The cover on a pallet."""
    p = part("throw", 39)
    drape(p, 0.205, 3, -0.36, 0.84, 0.86, 0.12, "dye", "dye~5")
    return p


# ---------------------------------------------------------------- storage, work and trade

def shelves():
    """Frame only: 2.5 wide, boards at 0.45, 1.05 and 1.65; the game sets things on them."""
    p = part("shelves", 41)
    for sx in (-1, 1):
        boards(p, (sx * 1.225, 0.95, 0), (0.06, 1.90, 0.45), 2, along=1, tones=(-1, -2))
        lathe(p, [(1.90, .038), (1.935, .046), (1.965, .016)], "wood", 8, at=(sx * 1.225, 0, 0.16))
    for y in (0.45, 1.05, 1.65):
        boards(p, (0, y, 0), (2.42, 0.05, 0.45), 2, along=0, tones=(2, 0))
        p.box((0, y - 0.005, 0.232), (2.42, 0.062, 0.022), "wood~-2", chamfer=0.006)
        for sx in (-1, 1):
            p.box((sx * 1.15, y - 0.085, -0.10), (0.055, 0.13, 0.045), "wood~-3", (0, 0, 0), chamfer=0.01)
            p.box((sx * 1.10, y - 0.075, -0.10), (0.035, 0.17, 0.035), "wood~-2", (0, 0, sx * 0.75), chamfer=0.006)
            peg(p, (sx * 1.256, y, 0.10), facing=0)
    p.box((0, 1.855, -0.19), (2.42, 0.09, 0.04), "wood~-2", chamfer=0.01)
    for s in (-1, 1):
        p.box((0, 0.90, -0.218), (2.75, 0.07, 0.018), "wood~-4", (0, 0, s * 0.56), chamfer=0.004)
    return p


def desk():
    """2 wide, 1 deep, its top at 0.825; a chair goes at +z."""
    p = part("desk", 43)
    for s in (-1, 1):
        x = s * 0.72
        p.box((x, 0.40, -0.02), (0.42, 0.66, 0.66), "wood~-1", chamfer=0.014)
        p.box((x, 0.045, -0.02), (0.46, 0.09, 0.70), "wood~-3", chamfer=0.018)
        for k, (y, h) in enumerate(((0.62, 0.17), (0.43, 0.18), (0.22, 0.20))):
            p.box((x, y, 0.318), (0.35, h - 0.025, 0.024), "wood~%d" % [3, 2, 3][k], chamfer=0.008)
            lathe(p, [(y - 0.014, .010), (y - 0.008, .020), (y + 0.008, .020), (y + 0.014, .010)], "brass", 8, at=(x, 0, 0.346))
            p.box((x, y + h * 0.22, 0.331), (0.012, 0.022, 0.004), "iron~-6")
        boards(p, (x + s * 0.212, 0.40, -0.02), (0.012, 0.56, 0.54), 4, along=1, tones=(2, 0, 1, 0))
    p.box((0, 0.69, -0.31), (1.02, 0.11, 0.03), "wood~-2", chamfer=0.006)
    boards(p, (0, 0.79, 0), (2.0, 0.07, 0.86), 4, along=0, tones=(2, 3, 1, 2))
    p.box((0, 0.782, 0), (2.04, 0.04, 0.90), "wood~-2", chamfer=0.012)
    p.box((-0.02, 0.8235, 0.05), (1.02, 0.005, 0.56), "leather~3", chamfer=0.002)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box((sx * 0.975, 0.812, sz * 0.405), (0.06, 0.028, 0.06), "brass~-3", chamfer=0.006)
    return p


def bookcase():
    """Frame only: 2 wide and 2.1 tall, boards from 0.08 up in steps of 0.5."""
    p = part("bookcase", 45)
    boards(p, (0, 1.05, -0.175), (2.0, 2.10, 0.05), 9, along=1, tones=(-4, -5, -3, -5, -4))
    for sx in (-1, 1):
        p.box((sx * 0.975, 1.05, 0.0), (0.07, 2.10, 0.40), "wood~-1", chamfer=0.012)
        p.box((sx * 0.975, 1.05, 0.208), (0.045, 2.02, 0.016), "wood~2", chamfer=0.005)
    for k in range(5):
        p.box((0, 0.08 + k * 0.5, 0), (1.90, 0.05, 0.40), "wood~%d" % [1, 2, 0, 2, 1][k], chamfer=0.008)
    p.box((0, 0.028, 0.17), (1.92, 0.056, 0.05), "wood~-3", chamfer=0.008)
    p.box((0, 2.125, 0.01), (2.08, 0.055, 0.46), "wood~-2", chamfer=0.014)
    p.box((0, 2.165, 0.02), (2.14, 0.035, 0.50), "wood~1", chamfer=0.012)
    return p


def panel_door(p, x, y, z, wide, high, tone):
    board(p, (x, y, z), (wide, high, 0.028), tone - 1, chamfer=0.006)
    p.box((x, y, z + 0.016), (wide - 0.11, high - 0.13, 0.016), "wood~%d" % (tone + 1), chamfer=0.007)
    p.box((x, y, z + 0.027), (wide - 0.20, high - 0.24, 0.012), "wood~%d" % tone, chamfer=0.005)


def wardrobe():
    p = part("wardrobe", 47)
    p.box((0, 1.11, -0.012), (1.40, 1.98, 0.45), "wood~-2", chamfer=0.012)
    for sx in (-1, 1):
        for sz in (-1, 1):
            lathe(p, [(0.0, .030), (.03, .052), (.09, .044), (.12, .056)], "wood~-4", 8, at=(sx * 0.63, 0, sz * 0.17))
        p.box((sx * 0.695, 1.11, 0.215), (0.055, 1.98, 0.045), "wood~1", chamfer=0.010)
        panel_door(p, sx * 0.335, 1.11, 0.224, 0.655, 1.80, 2 if sx < 0 else 1)
        lathe(p, [(1.032, .010), (1.045, .028), (1.065, .028), (1.078, .010)], "brass", 10, at=(sx * 0.075, 0, 0.270))
        for y in (0.45, 1.75):
            p.box((sx * 0.655, y, 0.245), (0.030, 0.12, 0.020), "iron", chamfer=0.006)
    p.box((0, 0.15, 0.0), (1.47, 0.09, 0.50), "wood~-3", chamfer=0.016)
    p.box((0, 2.12, 0.0), (1.48, 0.05, 0.51), "wood~-1", chamfer=0.014)
    p.box((0, 2.165, 0.01), (1.56, 0.05, 0.55), "wood~-3", chamfer=0.018)
    return p


def dresser():
    p = part("dresser", 49)
    p.box((0, 0.46, -0.02), (1.94, 0.74, 0.40), "wood~-2", chamfer=0.010)
    p.box((0, 0.055, -0.02), (1.98, 0.11, 0.42), "wood~-4", chamfer=0.018)
    for i in range(3):
        x = (i - 1) * 0.64
        panel_door(p, x, 0.40, 0.178, 0.56, 0.54, [1, 2, 1][i])
        lathe(p, [(0.39, .008), (.40, .022), (.42, .022), (.43, .008)], "brass", 8, at=(x + 0.19, 0, 0.222))
        p.box((x, 0.755, 0.185), (0.56, 0.11, 0.026), "wood~3", chamfer=0.008)
        for s in (-1, 1):
            stud(p, (x + s * 0.10, 0.755, 0.202), "brass~-2", 0.014)
    boards(p, (0, 0.865, -0.01), (2.04, 0.06, 0.48), 2, along=0, tones=(3, 2))
    boards(p, (0, 1.42, -0.225), (1.96, 1.06, 0.022), 10, along=1, tones=(-3, -4, -2, -4))
    for sx in (-1, 1):
        p.box((sx * 0.98, 1.38, -0.10), (0.05, 0.98, 0.25), "wood~-1", chamfer=0.010)
    for y in (1.25, 1.65):
        p.box((0, y, -0.10), (1.94, 0.045, 0.25), "wood~1", chamfer=0.008)
        p.box((0, y + 0.045, 0.012), (1.94, 0.016, 0.016), "wood~-2", chamfer=0.004)  # keeps the plates from walking off
    p.box((0, 1.905, -0.09), (2.06, 0.05, 0.30), "wood~-2", chamfer=0.014)
    for i in range(13):  # a scalloped edge
        lathe(p, [(1.855, .020), (1.882, .060)], "wood~-1", 8, at=(-0.90 + i * 0.15, 0, -0.02), caps=False)
    return p


def plate():
    """A dish lying flat, 0.12 across the middle; the game stands it up on the dresser."""
    p = part("plate", 51)
    lathe(p, [(-0.006, .070), (.002, .112), (.012, .122)], "glaze", 20, caps=False)
    dish(p, [(0.012, .122), (.016, .118), (.006, .100), (.004, .060), (.004, .001)], "glaze", 20)
    dish(p, [(0.0052, .060), (.0052, .050)], "dye", 20)
    dish(p, [(0.0170, .1185), (.0140, .112)], "dye", 20)
    return p


def counter():
    """A shop counter 3.5 wide, its top at 1.065."""
    p = part("counter", 53)
    p.box((0, 0.51, -0.01), (3.42, 0.96, 0.46), "wood~-3", chamfer=0.008)
    p.box((0, 0.06, 0.0), (3.52, 0.12, 0.54), "wood~-5", chamfer=0.020)
    for i in range(4):
        panel_door(p, (i - 1.5) * 0.84, 0.54, 0.232, 0.74, 0.74, [0, 1, 0, 1][i])
    for x in (-1.73, -0.84, 0, 0.84, 1.73):
        p.box((x, 0.53, 0.255), (0.075, 0.84, 0.035), "wood~2", chamfer=0.010)
        for y in (0.17, 0.89):
            peg(p, (x, y, 0.276))
    for z in (-0.20, 0.20):
        boards(p, (0, 1.03, z), (3.64, 0.07, 0.36), 2, along=0, tones=(3, 4))
    p.box((0, 0.985, 0.0), (3.56, 0.03, 0.68), "wood~-1", chamfer=0.008)
    return p


def scales():
    """A merchant's balance, about its foot."""
    p = part("scales", 55)
    lathe(p, [(0.0, .095), (.018, .088), (.040, .030), (.060, .016), (.29, .013), (.31, .024), (.33, .010), (.355, .020), (.37, .004)], "brass", 12)
    p.tube([(-0.26, 0.305, 0), (-0.13, 0.318, 0), (0, 0.322, 0), (0.13, 0.318, 0), (0.26, 0.305, 0)], [0.008, 0.011, 0.014, 0.011, 0.008], "brass~1", 6)
    for s in (-1, 1):
        x = s * 0.24
        lathe(p, [(0.105, .020), (.112, .062), (.132, .094)], "brass~-1", 16, at=(x, 0, 0), caps=False)
        dish(p, [(0.132, .094), (.138, .090), (.120, .058), (.114, .001)], "brass", 16, at=(x, 0, 0))
        for a in (0.5, 2.6, 4.7):
            p.tube([(x + math.cos(a) * 0.086, 0.136, math.sin(a) * 0.086), (x, 0.305, 0)], 0.0022, "brass~-3", 3)
        stud(p, (x, 0.307, 0), "brass", 0.014)
    for i, (x, z, r) in enumerate(((0.13, 0.12, 0.030), (0.19, 0.13, 0.024), (0.24, 0.12, 0.018))):
        lathe(p, [(0.0, r), (r * 1.3, r * 0.9), (r * 1.5, r * 0.35), (r * 1.9, r * 0.35)], "iron~%d" % i, 10, at=(x, 0, z))
    return p


def workbench():
    """3 wide, 1 deep, its top at 0.94."""
    p = part("workbench", 57)
    boards(p, (0, 0.88, -0.02), (3.0, 0.12, 0.86), 4, along=0, tones=(4, 3, 5, 2), chamfer=0.010)
    for s in (-1, 1):
        for sz in (-1, 1):
            p.box((s * 1.14, 0.41, sz * 0.28), (0.15, 0.82, 0.13), "wood~-1", chamfer=0.022)
        p.box((s * 1.14, 0.16, 0), (0.09, 0.09, 0.56), "wood~-2", chamfer=0.012)
        p.box((s * 1.14, 0.77, 0), (0.11, 0.10, 0.64), "wood~-2", chamfer=0.012)
    p.box((0, 0.16, 0), (2.24, 0.08, 0.10), "wood~-3", chamfer=0.012)
    boards(p, (0, 0.215, 0.03), (2.14, 0.03, 0.46), 3, along=0, tones=(0, 1, -1))
    # a vice on the front corner
    p.box((-1.22, 0.87, 0.455), (0.26, 0.20, 0.075), "wood~-2", chamfer=0.018)
    p.tube([(-1.22, 0.84, 0.47), (-1.22, 0.84, 0.56)], 0.030, "wood~1", 10)
    p.tube([(-1.31, 0.84, 0.55), (-1.13, 0.84, 0.55)], 0.012, "wood~3", 6)
    for i in range(26):  # shavings
        x, z = p.r.uniform(-1.3, 1.3), p.r.uniform(-0.62, 0.62)
        turn = p.r.uniform(0, TAU)
        p.tube([(x + math.cos(turn + k * 1.3) * 0.030 * (1 - k * 0.14), 0.008 + k * 0.004, z + math.sin(turn + k * 1.3) * 0.030 * (1 - k * 0.14)) for k in range(5)],
               0.005, "wood~%d" % p.r.randint(4, 8), 3, caps=False)
    return p


def rack():
    """For spears: 2 wide. The spears are pieces of their own."""
    p = part("rack", 59)
    for y in (0.55, 1.50):
        p.box((0, y, -0.11), (1.98, 0.09, 0.07), "wood", chamfer=0.014)
        for i in range(8):
            x = (i - 3.5) * 0.27
            p.box((x, y, -0.045), (0.05, 0.06, 0.09), "wood~-2", chamfer=0.014)
    for sx in (-1, 1):
        p.box((sx * 0.94, 0.85, -0.10), (0.09, 1.70, 0.12), "wood~-2", chamfer=0.020)
        p.box((sx * 0.94, 0.04, 0.01), (0.13, 0.08, 0.42), "wood~-3", chamfer=0.018)
        lathe(p, [(1.70, .040), (1.735, .062), (1.78, .012)], "wood", 8, at=(sx * 0.94, 0, -0.10))
    p.box((0, 0.045, 0.14), (1.88, 0.07, 0.11), "wood~-3", chamfer=0.016)
    return p


def spear():
    p = part("spear", 61)
    p.tube([(0, 0.0, 0), (0, 0.96, 0), (0, 1.86, 0)], [0.021, 0.020, 0.018], "wood~6", 7)
    lathe(p, [(0.0, .016), (.02, .024), (.08, .022)], "iron", 7)
    lathe(p, [(1.80, .022), (1.89, .026), (1.92, .016)], "steel~-4", 8)
    p.box((0, 1.845, 0), (0.075, 0.014, 0.014), "steel~-3", chamfer=0.004)
    p.loft([(0, 1.915, 0, .016, .009), (0, 1.975, 0, .046, .008), (0, 2.04, 0, .028, .006), (0, 2.09, 0, .002, .002)], "steel~2", 4)
    for k in range(3):
        p.tube([(0.018, 1.79, 0), (0.038 + k * 0.012, 1.71, (k - 1) * 0.024), (0.040 + k * 0.016, 1.64 - k * 0.02, (k - 1) * 0.035)], [0.007, 0.006, 0.002], "dye~%d" % (k - 1), 4)
    return p


def clock():
    p = part("clock", 63)
    p.box((0, 0.11, 0), (0.50, 0.22, 0.40), "wood~-4", chamfer=0.022)
    p.box((0, 0.90, -0.01), (0.34, 1.38, 0.28), "wood~-3", chamfer=0.016)
    p.box((0, 0.90, 0.138), (0.26, 0.86, 0.022), "wood~-1", chamfer=0.008)  # the door, with a window to see the weight swing
    p.box((0, 0.85, 0.150), (0.16, 0.52, 0.006), "iron~-7")
    p.tube([(0, 1.09, 0.158), (0.028, 0.84, 0.158)], 0.006, "brass~-2", 5)
    lathe(p, [(0.775, .012), (.800, .052), (.840, .052), (.865, .012)], "brass", 14, at=(0.030, 0, 0.158))
    for y in (0.56, 1.14):
        p.box((0, y, 0.152), (0.19, 0.016, 0.012), "brass~-3", chamfer=0.003)
    p.box((0, 1.71, 0), (0.46, 0.46, 0.36), "wood~-3", chamfer=0.020)
    for sx in (-1, 1):
        lathe(p, [(1.48, .030), (1.51, .022), (1.87, .018), (1.91, .032)], "wood~-1", 8, at=(sx * 0.205, 0, 0.172))
    n = 20
    for r, z, slot in ((0.165, 0.183, "brass"), (0.145, 0.189, "linen~6")):
        for i in range(n):
            a0, a1 = TAU * i / n, TAU * (i + 1) / n
            p.tri((math.cos(a0) * r, 1.70 + math.sin(a0) * r, z), (math.cos(a1) * r, 1.70 + math.sin(a1) * r, z), (0, 1.70, z), slot, (0, 1.70, 0))
    for i in range(12):
        a = TAU * i / 12
        big = 0.014 if i % 3 == 0 else 0.008
        p.box((math.sin(a) * 0.118, 1.70 + math.cos(a) * 0.118, 0.192), (0.008, big * 2, 0.004), "iron~-5", (0, 0, -a))
    p.box((0.018, 1.732, 0.197), (0.011, 0.085, 0.004), "iron~-6", (0, 0, -0.55), chamfer=0.001)
    p.box((-0.044, 1.712, 0.201), (0.008, 0.115, 0.004), "iron~-6", (0, 0, 1.33), chamfer=0.001)
    stud(p, (0, 1.70, 0.203), "brass", 0.012)
    p.box((0, 1.965, 0.0), (0.54, 0.055, 0.42), "wood~-2", chamfer=0.016)
    for k in range(5):  # an arched top
        x = -0.16 + k * 0.08
        h = 0.13 * math.cos(x / 0.20 * math.pi / 2)
        p.box((x, 1.99 + h / 2, 0.02), (0.082, h, 0.30), "wood~-1", chamfer=0.010)
    lathe(p, [(2.11, .018), (2.14, .034), (2.175, .020), (2.20, .006)], "brass", 10, at=(0, 0, 0.02))
    return p


def strongbox():
    p = part("strongbox", 65)
    w, h, d = 0.72, 0.62, 0.62
    p.box((0, 0.355, 0), (w, h - 0.02, d), "iron~-2", chamfer=0.018)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box((sx * 0.30, 0.025, sz * 0.24), (0.11, 0.05, 0.11), "iron~-4", chamfer=0.012)
    for y in (0.12, 0.34, 0.56):
        p.box((0, y, 0), (w + 0.035, 0.05, d + 0.035), "iron~2", chamfer=0.010)
        for x in (-0.30, -0.19, 0.19, 0.30):
            stud(p, (x, y, d / 2 + 0.022), "iron~6", 0.014)
    for x in (-0.245, 0.245):
        p.box((x, 0.355, 0), (0.05, h, d + 0.045), "iron~1", chamfer=0.010)
    p.box((0, 0.68, 0), (w + 0.04, 0.045, d + 0.04), "iron~3", chamfer=0.012)
    lathe(p, [(0.34, .085), (.38, .085)], "brass~-2", 14, at=(0, 0, d / 2 - 0.02))
    p.box((0, 0.36, d / 2 + 0.030), (0.15, 0.15, 0.025), "brass", chamfer=0.020)
    p.box((0, 0.345, d / 2 + 0.046), (0.018, 0.058, 0.006), "iron~-7")
    stud(p, (0, 0.378, d / 2 + 0.046), "iron~-7", 0.016)
    for sx in (-1, 1):
        p.tube([(sx * (w / 2 + 0.040), 0.45 - math.sin(math.pi * k / 8) * 0.085, math.cos(math.pi * k / 8) * 0.10) for k in range(9)], 0.014, "iron~4", 6)
        for z in (-0.10, 0.10):
            p.box((sx * (w / 2 + 0.018), 0.45, z), (0.035, 0.05, 0.05), "iron~1", chamfer=0.008)
    return p


def coat():
    """A cloak on its peg; the peg is at 1.75 and the hem at about 0.70."""
    p = part("coat", 67)
    n = 20
    rows = [(0.70, .215, .080, 0.16), (0.95, .180, .072, 0.14), (1.30, .140, .068, 0.10), (1.55, .122, .070, 0.06), (1.66, .080, .060, 0.0), (1.73, .030, .032, 0.0)]

    def at(row, i):
        y, rx, rz, deep = row
        a = TAU * i / n
        k = 1.0 + deep * math.sin(a * 5 + y * 2.3) + deep * 0.4 * math.sin(a * 9)
        return (math.cos(a) * rx * k, y + (0.025 * math.sin(a * 3) if y < 0.8 else 0), math.sin(a) * rz * k)
    for r0, r1 in zip(rows, rows[1:]):
        for i in range(n):
            p.quad(at(r0, i), at(r0, i + 1), at(r1, i + 1), at(r1, i), "dye~%d" % (-1 if r0[0] < 0.8 else 0), (0, (r0[0] + r1[0]) / 2, 0))
    p.fan([at(rows[0], i) for i in range(n)], (0, 0.74, 0), "dye~-8", (0, 1.0, 0))
    p.tube([(-0.085, 1.60, 0.035), (-0.05, 1.50, 0.085), (0.0, 1.44, 0.092), (0.05, 1.50, 0.085), (0.085, 1.60, 0.035)], [0.012, 0.030, 0.038, 0.030, 0.012], "dye~-3", 7)  # the hood hanging back
    p.tube([(0, 1.745, -0.075), (0, 1.755, 0.035), (0, 1.79, 0.055)], 0.014, "wood~-3", 6)
    return p


def washstand():
    p = part("washstand", 69)
    for sx in (-1, 1):
        for sz in (-1, 1):
            lathe(p, [(0.0, .022), (.06, .030), (.10, .022), (.40, .033), (.68, .026), (.72, .032)], "wood~-1", 8, at=(sx * 0.36, 0, sz * 0.15))
        p.box((sx * 0.36, 0.20, 0), (0.028, 0.030, 0.30), "wood~-2", chamfer=0.006)
    boards(p, (0, 0.21, 0), (0.72, 0.022, 0.30), 3, along=0)
    p.box((0, 0.67, 0), (0.78, 0.09, 0.36), "wood~1", chamfer=0.008)
    p.box((0, 0.74, 0), (0.86, 0.045, 0.45), "linen~3", chamfer=0.010)
    boards(p, (0, 0.91, -0.21), (0.86, 0.30, 0.022), 6, along=1)
    lathe(p, [(0.765, .085), (.780, .125), (.850, .195), (.868, .212)], "glaze", 18, at=(0.10, 0, 0), caps=False)
    dish(p, [(0.868, .212), (.866, .190), (.820, .130), (.808, .040), (.808, .001)], "glaze", 18, at=(0.10, 0, 0))
    dish(p, [(0.836, .1475), (.830, .1400)], "dye~3", 18, at=(0.10, 0, 0))
    p.tube([(-0.47, 0.70, -0.13), (-0.47, 0.70, 0.19)], 0.013, "wood~3", 6)
    for z in (-0.13, 0.19):
        p.box((-0.445, 0.70, z), (0.06, 0.025, 0.02), "wood~-2", chamfer=0.004)
    for side, low in ((-1, 0.38), (1, 0.46)):  # a towel over the rail
        for k in range(7):
            z0, z1 = -0.09 + k * 0.032, -0.09 + (k + 1) * 0.032
            x = lambda z: -0.47 + side * (0.016 + 0.006 * math.sin(z * 70))
            p.quad((x(z0), 0.716, z0), (x(z1), 0.716, z1), (x(z1) + side * 0.006, low, z1), (x(z0) + side * 0.006, low, z0), "linen~%d" % (3 if k not in (1, 5) else -5), (-0.47, low, (z0 + z1) / 2))
    return p


# name -> maker; the first of each pair rests on a floor or a table, which darkens its foot
STANDING = [table, chair, longtable, chest, mug, bottle, candle, meal_bread, meal_cheese, meal_meat, keg, irons, lantern, bed, bunk, pallet, shelves, desk, bookcase,
            wardrobe, dresser, counter, scales, workbench, rack, spear, clock, strongbox, washstand]
LOOSE = [plate, blanket, throw, coat]


def pieces():
    return [make() for make in STANDING + LOOSE]


