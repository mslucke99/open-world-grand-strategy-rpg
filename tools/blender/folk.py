"""Everybody else: townspeople, soldiers and the player, as garments, limbs, hair and hats that src/gfx/figures.gd puts together.
Written to assets/parts/fine/folk.glb only: Light graphics go on drawing people in code (Models._human and Carved).

Joints are the ones the game already turns, and everything faces -z:

    garments            about the ground under the feet
    leg                 about the hip
    arm (stiff)         about the shoulder, hand at -0.64. upper and fore are the same arm with an elbow at -0.30
    heads, hair, hats   about the neck, as Berta's (eyes at berta.EYE)

Slots: coat is the person's cloth, trim their accent, hose the legs. There are a lot of them at once, so keep them cheap.
"""
import math

import berta
import fine_berta
from kit import Part, add, mul, spline

TAU = math.tau
SOFT = {"skin", "lip", "hair", "coat", "cloak", "trim", "hose", "linen", "leather", "steel", "brass", "straw"}


def part(name, seed=1):
    p = Part(name, seed=seed)
    p.fine = False  # every curve here is drawn with the sides it needs
    p.soft = set(SOFT)
    return p


def _mid(rows, j):
    return (0, (rows[j][0] + rows[j - 1][0]) / 2, (rows[j][1] + rows[j - 1][1]) / 2)


def hang(p, rows, slot, sides, folds, deep, a0=0.0, a1=360.0, cuts=2):
    """Cloth that falls in folds, seen from outside and, in the shade, from in. rows: (y, z, half across, half deep), foot first."""
    foot, top = rows[0][0], rows[-1][0]
    fine = spline(rows, cuts) if len(rows) > 2 and cuts > 1 else rows
    whole = a1 - a0 >= 359.0

    def at(row, n, inset=0.0):
        a = math.radians(a0 + (a1 - a0) * n / sides)
        amp = deep * (1.0 - 0.85 * (row[0] - foot) / max(top - foot, 0.01))
        k = 1.0 + amp * math.sin(n * TAU * folds / sides)
        return (math.cos(a) * (row[2] * k - inset), row[0], row[1] + math.sin(a) * (row[3] * k - inset))

    for j in range(1, len(fine)):
        mid = _mid(fine, j)
        for n in range(sides):
            q = (at(fine[j - 1], n), at(fine[j - 1], n + 1), at(fine[j], n + 1), at(fine[j], n))
            p.quad(*q, slot, mid)
            if not whole or j <= 2:  # the lining shows under a hem and at the open sides of a cape
                back = (at(fine[j - 1], n, 0.004), at(fine[j - 1], n + 1, 0.004), at(fine[j], n + 1, 0.004), at(fine[j], n, 0.004))
                far = add(mid, mul(add(berta._mid(*q), mul(mid, -1.0)), 3.0))
                p.quad(*back, "%s~-7" % slot.split("~")[0], far)


def band(p, y, x, z, wide, slot, sides=16):
    p.loft([(0, y, 0, x, z), (0, y + wide, 0, x * 0.985, z * 0.985)], slot, sides, caps=False)


# ---------------------------------------------------------------- what people wear

TORSO = [(.84, .212, .168), (.93, .196, .158), (1.04, .204, .160), (1.16, .240, .180), (1.27, .272, .190), (1.36, .268, .174), (1.43, .234, .146), (1.49, .136, .110), (1.515, .096, .092)]


def front(y):
    for (y0, _, z0), (y1, _, z1) in zip(TORSO, TORSO[1:]):
        if y <= y1:
            return -(z0 + (z1 - z0) * max(y - y0, 0.0) / (y1 - y0))
    return -TORSO[-1][2]


def neck(p):
    p.loft([(0, 1.42, 0, .082, .080), (0, 1.565, -.008, .090, .080)], "skin~-1", 10, caps=False)


def belt(p):
    band(p, .852, .226, .181, .062, "leather")
    for x, y, w, h in ((0, .908, .082, .012), (0, .858, .082, .012), (-.036, .883, .012, .050), (.036, .883, .012, .050), (0, .883, .010, .050)):
        p.box((x, y, -.185), (w, h, .014), "brass", chamfer=.003)
    p.box((.196, .785, .098), (.150, .170, .100), "leather~1", (.16, .4, .12), chamfer=.026)  # a pouch behind the hip
    p.box((.214, .845, .124), (.160, .070, .094), "leather~-3", (.16, .4, .12), chamfer=.016)
    p.ball((.236, .822, .170), .012, "brass", 4)


def torso():
    p = part("torso", 3)
    neck(p)
    p.loft([(0, y, 0, x, z) for y, x, z in TORSO], "coat", 14, phase=0.5)
    p.loft([(0, 1.482, 0, .128, .112), (0, 1.540, -.002, .106, .098)], "coat~3", 14, caps=False)  # the collar
    p.tube([(0, y, front(y) - .004) for y in (1.47, 1.38, 1.30, 1.22)], .006, "coat~-6", 4)          # the opening, laced
    for i, y in enumerate((1.425, 1.375, 1.325, 1.275)):
        p.tube([(-.026, y + .016, front(y) - .006), (.026, y - .016, front(y) - .006)], .0036, "leather~3", 3)
        p.tube([(.026, y + .016, front(y) - .007), (-.026, y - .016, front(y) - .007)], .0036, "leather~3", 3)
    # the coat below the belt
    hang(p, [(.625, .006, .286, .214), (.72, .004, .258, .196), (.86, 0, .222, .178)], "coat", 28, 9, 0.050)
    hang(p, [(.620, .006, .290, .218), (.660, .005, .281, .212)], "coat~4", 28, 9, 0.047, cuts=1)
    belt(p)
    for s in (-1, 1):  # a seam over each shoulder
        p.tube([(s * .085, 1.505, -.040), (s * .175, 1.462, -.052), (s * .245, 1.400, -.066)], .0045, "coat~-5", 3)
    return p


def plate():
    p = part("plate", 5)
    neck(p)
    p.loft([(0, y, 0, x, z) for y, x, z in ((.84, .200, .160), (1.10, .200, .160), (1.43, .220, .136), (1.49, .130, .104))], "coat~-4", 12, phase=0.5)
    p.loft([(0, 1.085, 0, .226, .176), (0, 1.18, -.008, .262, .200), (0, 1.29, -.012, .286, .206), (0, 1.38, -.004, .276, .180), (0, 1.445, 0, .222, .140)], "steel", 16, phase=0.5, caps=False)
    for i in range(3):  # lames over the belly, each over the one below
        y = .905 + i * .068
        p.loft([(0, y, 0, .236 - .004 * i, .186 - .004 * i), (0, y + .085, 0, .220 - .004 * i, .172 - .004 * i)], "steel~%d" % (-3 + i), 16, phase=0.5, caps=False)
    p.loft([(0, 1.440, 0, .168, .128), (0, 1.490, -.002, .130, .112), (0, 1.535, -.004, .104, .098)], "steel~-4", 14, caps=False)  # the gorget
    p.tube([(0, 1.43, -.156), (0, 1.29, -.224), (0, 1.12, -.190)], .007, "steel~5", 4)
    p.box((0, 1.300, -.214), (.100, .100, .014), "trim", (0, 0, TAU / 8), chamfer=.006)
    for s in (-1, 1):
        p.ball((s * .215, 1.395, -.110), .018, "brass", 5, (1, 1, .6))
    for i in range(6):  # tassets hanging from the belt
        a = math.radians(212 + i * 23.2)
        at = (math.cos(a) * .238, .755, math.sin(a) * .188)
        p.box(at, (.090, .170, .016), "steel~%d" % (-2 - i % 2), (0, -a - TAU / 4, 0), chamfer=.006)
    hang(p, [(.645, .006, .268, .204), (.86, 0, .220, .174)], "coat", 24, 8, 0.045)
    belt(p)
    return p


def skirt():
    p = part("skirt", 7)
    hang(p, [(.125, .022, .324, .280), (.30, .018, .308, .262), (.55, .010, .280, .226), (.74, .004, .252, .196), (.875, 0, .230, .178)], "coat~-3", 30, 10, 0.070)
    hang(p, [(.119, .022, .329, .285), (.172, .021, .325, .281)], "coat~5", 30, 10, 0.068, cuts=1)
    return p


def robe():
    p = part("robe", 9)
    hang(p, [(.425, .022, .284, .202), (.56, .014, .264, .188), (.72, .004, .246, .182), (.875, 0, .230, .178)], "coat", 30, 10, 0.060)
    hang(p, [(.419, .022, .289, .207), (.470, .019, .282, .201)], "trim~-4", 30, 10, 0.058, cuts=1)
    p.tube([(0, y, -(.182 + (.875 - y) * .066)) for y in (.86, .65, .44)], .012, "trim~-6", 4)
    return p


def cowl():
    """A hood's cape over the shoulders, and the scarf that goes with it."""
    p = part("cowl", 11)
    hang(p, [(1.345, .012, .318, .206), (1.405, .014, .292, .188), (1.465, .012, .204, .142), (1.515, .006, .120, .108)], "coat~2", 24, 7, 0.022)
    hang(p, [(1.338, .012, .322, .210), (1.362, .012, .314, .204)], "coat~-5", 24, 7, 0.022, cuts=1)
    p.tube([(-.098, 1.500, -.074), (-.046, 1.462, -.118), (.030, 1.452, -.126), (.096, 1.492, -.078)], [.022, .032, .034, .022], "coat~6", 6)
    p.tube([(.026, 1.450, -.142), (.052, 1.375, -.190), (.062, 1.290, -.196)], [.026, .022, .012], "coat~5", 5)
    return p


def apron():
    p = part("apron", 13)
    rows = [(.46, .150, -.268), (.66, .146, -.232), (.875, .136, -.190), (.93, .132, -.180)]
    bib = [(.93, .100, -.180), (1.12, .098, -.196), (1.29, .092, -.204)]
    for rows_ in (rows, bib):
        for (y0, w0, z0), (y1, w1, z1) in zip(rows_, rows_[1:]):
            for k in range(6):
                u0, u1 = -1 + k / 3, -1 + (k + 1) / 3
                q = lambda u, y, w, z: (u * w, y, z + u * u * .040 + .004 * math.sin(u * 9))
                p.quad(q(u0, y0, w0, z0), q(u1, y0, w0, z0), q(u1, y1, w1, z1), q(u0, y1, w1, z1), "linen", (0, (y0 + y1) / 2, 0))
    for s in (-1, 1):
        p.tube([(s * .090, 1.285, -.204), (s * .100, 1.420, -.150), (s * .085, 1.505, -.070), (s * .050, 1.520, .060)], .008, "linen~-4", 4)
        p.tube([(s * .132, .925, -.165), (s * .215, .930, -.060), (s * .205, .930, .090), (0, .925, .185)], .009, "linen~-4", 4)
    p.tube([(0, .925, .186), (.050, .850, .196), (.062, .770, .200)], .007, "linen~-4", 4)
    p.box((.064, .720, -.232), (.105, .095, .012), "linen~-3", (-.14, 0, 0), chamfer=.004)
    return p


def sash():
    """What a field hand ties across: a band round the chest."""
    p = part("sash", 15)
    p.loft([(0, 1.090, 0, .232, .178), (0, 1.175, -.004, .254, .192)], "coat~6", 16, phase=0.5, caps=False)
    p.ball((-.140, 1.132, -.158), .024, "coat~3", 6, (1.2, 0.9, 0.6))
    for dx, low in ((-.008, 1.010), (.016, 1.035)):
        p.quad((-.154 + dx, 1.125, -.165), (-.132 + dx, 1.125, -.174), (-.136 + dx * 2, low, -.180), (-.166 + dx * 2, low + .008, -.166), "coat~%d" % (4 if dx < 0 else 2), (0, 1.05, 0))
    return p


def strap():
    p = part("strap", 17)
    path = [(.190, 1.440, -.100), (.120, 1.360, -.196), (.020, 1.235, -.210), (-.090, 1.090, -.182), (-.170, .945, -.130)]
    for s, z in ((1, 0.0), (-1, 0.34)):  # front and back
        p.tube([(x, y, z0 * s + (0 if s > 0 else -.004)) for x, y, z0 in path], .019, "leather", 4)
    p.ball((.085, 1.318, -.212), .034, "brass", 8, (1, 1, .4))
    p.ball((.085, 1.318, -.226), .012, "brass~4", 5)
    return p


def cape():
    p = part("cape", 19)
    hang(p, [(.595, .060, .292, .232), (.82, .050, .262, .204), (1.10, .030, .256, .186), (1.34, .016, .286, .190), (1.435, .012, .248, .168)], "cloak", 22, 5, 0.085, 18.0, 162.0)
    hang(p, [(.588, .061, .297, .237), (.650, .058, .292, .232)], "trim~-2", 22, 5, 0.083, 18.0, 162.0, cuts=1)
    for s in (-1, 1):
        p.ball((s * .158, 1.428, -.158), .020, "brass", 6, (1, 1, .5))
        p.tube([(s * .158, 1.428, -.150), (s * .212, 1.462, -.066), (s * .236, 1.448, .010), (s * .230, 1.425, .085)], [.012, .017, .019, .019], "cloak~-3", 5)
    p.tube([(-.158, 1.425, -.164), (-.078, 1.388, -.190), (0, 1.374, -.198), (.078, 1.388, -.190), (.158, 1.425, -.164)], .0046, "brass~-3", 4)
    return p


def charm():
    p = part("charm", 21)
    for s in (-1, 1):
        p.tube([(s * .085, 1.480, -.112), (s * .055, 1.395, -.196), (0, 1.318, -.218)], .0050, "brass~-4", 4)
    p.box((0, 1.295, -.222), (.050, .050, .016), "brass", (0, 0, TAU / 8), chamfer=.008)
    p.ball((0, 1.295, -.233), .012, "trim~4", 5)
    return p


def quiver():
    p = part("quiver", 23)
    a, b = (-.170, .730, .236), (.210, 1.420, .256)
    at = lambda t: tuple(i + (j - i) * t for i, j in zip(a, b))
    p.tube([at(0), at(.5), at(1.0)], [.060, .078, .090], "leather", 8)
    for t, r, slot in ((.06, .068, "leather~-4"), (.46, .082, "leather~4"), (.90, .096, "trim")):
        p.tube([at(t), at(t + .07)], r, slot, 8, caps=False)
    for i in range(4):
        dx, up = (i - 1.5) * .034, .110 + (i % 3) * .028
        root = (b[0] + dx - .010, b[1] - .020, b[2] + (i % 2) * .036 - .018)
        tip = add(root, (.060, up, .0))
        p.tube([root, tip], .0062, "wood~5", 4)
        for k in range(3):
            w = (math.cos(k * TAU / 3) * .024, 0, math.sin(k * TAU / 3) * .024)
            lo, hi = add(root, mul(add(tip, mul(root, -1)), .45)), add(root, mul(add(tip, mul(root, -1)), .98))
            p.quad(lo, add(lo, add(w, (.004, .012, 0))), add(hi, add(w, (-.006, -.014, 0))), hi, "linen~%d" % (-i), add(lo, (0, 0, -.05 if k else .05)))
            p.quad(lo, add(lo, add(w, (.004, .012, 0))), add(hi, add(w, (-.006, -.014, 0))), hi, "linen~%d" % (-i), add(lo, (.05 if k == 1 else -.05, 0, .02)))
    return p


# ---------------------------------------------------------------- limbs

def boot(p):
    p.loft([(0, -.660, -.004, .070, .078), (0, -.550, 0, .086, .092), (0, -.450, -.004, .086, .090)], "leather~2", 10, caps=False)
    p.loft([(0, -.480, -.004, .094, .098), (0, -.425, -.004, .100, .104)], "leather~6", 10, phase=0.5, caps=False)  # turned down at the top
    p.loft([(0, -.800, -.052, .090, .152), (0, -.755, -.050, .088, .148), (0, -.712, -.024, .072, .098), (0, -.650, -.004, .068, .076)], "leather~1", 10)
    p.loft([(0, -.801, -.052, .095, .158), (0, -.778, -.052, .095, .158)], "leather~-5", 10)
    p.loft([(0, -.580, 0, .090, .096), (0, -.548, 0, .091, .097)], "leather~-4", 10, caps=False)
    p.box((0, -.564, -.098), (.030, .030, .012), "brass", chamfer=.003)


def leg():
    p = part("leg", 25)
    p.loft([(0, -.660, 0, .066, .068), (0, -.440, -.006, .078, .082), (0, -.300, -.010, .090, .090), (0, -.080, 0, .108, .108), (0, .060, 0, .106, .106)], "hose", 10)
    boot(p)
    return p


def leg_plate():
    p = part("leg_plate", 27)
    p.loft([(0, -.660, 0, .066, .068), (0, -.300, -.008, .086, .088), (0, .060, 0, .106, .106)], "hose~-3", 10)
    boot(p)
    p.loft([(0, -.660, -.006, .078, .086), (0, -.500, -.006, .096, .104), (0, -.400, -.006, .092, .100)], "steel~-2", 12, caps=False)
    p.ball((0, -.368, -.062), .072, "steel~2", 8, (1.0, 1.0, 0.8))
    p.loft([(0, -.330, -.008, .096, .098), (0, -.150, -.004, .112, .114), (0, -.020, 0, .114, .114)], "steel", 12, caps=False)
    for y in (-.335, -.415):
        p.loft([(0, y, -.008, .100, .104), (0, y + .016, -.008, .100, .104)], "leather~-2", 10, caps=False)
    return p


def hand(p, y, thumb=1.0):
    """About the wrist at height y. thumb: the side the body is on."""
    p.box((-.002 * thumb, y - .028, -.006), (.040, .068, .074), "skin", (.04, 0, 0), chamfer=.016)
    for i, z in enumerate((-.031, -.012, .007, .025)):
        short = (.006, 0, .002, .014)[i]
        p.tube([(-.004 * thumb, y - .054, z), (.004 * thumb, y - .086 + short * .5, z), (.018 * thumb, y - .100 + short, z + .003)], [.0102, .0090, .0064], "skin~%d" % (i % 2), 4)
    p.tube([(.008 * thumb, y - .006, -.034), (.026 * thumb, y - .038, -.052), (.032 * thumb, y - .070, -.048)], [.0140, .0108, .0066], "skin~1", 4)


def sleeve(p, low):
    """Shoulder to elbow and on to the wrist, stiff."""
    p.loft([(0, -.585, 0, low - .004, low), (0, -.370, .014, .056, .064), (0, -.160, 0, .066, .070), (.008, -.030, 0, .072, .075), (.020, .040, 0, .059, .062), (.036, .074, 0, .030, .034)], "coat", 10)


def arm():
    p = part("arm_l", 29)
    sleeve(p, .050)
    p.loft([(0, -.605, 0, .060, .062), (0, -.500, .004, .072, .074)], "leather", 10, caps=False)
    for y in (-.578, -.530):
        p.loft([(0, y, .002, .074, .077), (0, y + .012, .002, .074, .077)], "leather~-4", 8, caps=False)
    hand(p, -.605)
    return p


def arm_robe():
    p = part("armr_l", 31)
    p.loft([(0, -.560, 0, .082, .088), (0, -.370, .014, .062, .072), (0, -.160, 0, .068, .072), (.008, -.030, 0, .072, .075), (.020, .040, 0, .059, .062), (.036, .074, 0, .030, .034)], "coat", 12)
    p.loft([(0, -.568, 0, .090, .096), (0, -.520, 0, .087, .093)], "trim~-4", 12, caps=False)
    p.loft([(0, -.600, 0, .040, .046), (0, -.500, 0, .054, .056)], "coat~-7", 8, caps=False)
    hand(p, -.605)
    return p


def pauldron(p):
    p.ball((-.018, .020, 0), .108, "steel", 10, (1.0, 0.9, 1.05))
    p.loft([(0, -.110, 0, .100, .108), (0, -.030, 0, .112, .116)], "steel~-3", 12, caps=False)
    p.loft([(0, -.170, 0, .094, .100), (0, -.096, 0, .102, .108)], "steel~1", 12, caps=False)


def arm_plate():
    p = part("armp_l", 33)
    sleeve(p, .050)
    pauldron(p)
    p.loft([(0, -.600, 0, .062, .064), (0, -.470, .006, .082, .084), (0, -.400, .012, .078, .082)], "steel~-1", 12, caps=False)
    p.ball((0, -.368, .030), .060, "steel~2", 8)
    p.loft([(0, -.660, -.004, .040, .056), (0, -.605, 0, .058, .066)], "leather", 8)
    hand(p, -.610)
    return p


def basket_at(p, up):
    """On the left arm: to market and back."""
    n = 14
    rows = [(-.980, .118, .148), (-.900, .146, .180), (-.800, .162, .197)]
    for j in range(1, len(rows)):
        (y0, x0, z0), (y1, x1, z1) = rows[j - 1], rows[j]
        for i in range(n):
            a0, a1 = TAU * i / n, TAU * (i + 1) / n
            p.quad((math.cos(a0) * x0, y0 + up, -.02 + math.sin(a0) * z0), (math.cos(a1) * x0, y0 + up, -.02 + math.sin(a1) * z0),
                   (math.cos(a1) * x1, y1 + up, -.02 + math.sin(a1) * z1), (math.cos(a0) * x1, y1 + up, -.02 + math.sin(a0) * z1),
                   "straw~%d" % (-5 if (i + j) % 2 else -8), (0, (y0 + y1) / 2 + up, -.02))
    p.loft([(0, -.980 + up, -.02, .100, .125), (0, -.970 + up, -.02, .112, .140)], "straw~-9", 14)
    p.tube([(math.cos(TAU * i / 14) * .166, -.795 + up, -.02 + math.sin(TAU * i / 14) * .201) for i in range(15)], .014, "straw~-6", 4)
    for i in range(6):
        a = i * 1.26
        p.ball((math.cos(a) * (.072 if i < 5 else 0), -.790 + up + (.028 if i == 5 else 0), -.02 + math.sin(a) * (.092 if i < 5 else 0)), .052, ["dye", "glass~8", "straw~2"][i % 3], 7)
    p.tube([(0, -.790 + up, -.210), (0, -.690 + up, -.120), (0, -.652 + up, -.020), (0, -.690 + up, .080), (0, -.790 + up, .170)], .014, "straw~-6", 4)


def basket():
    p = part("basket", 35)
    basket_at(p, 0.0)
    return p


def upper():
    p = part("upper_l", 37)
    p.ball((.040, -.010, 0), .068, "coat~-1", 8)
    p.loft([(0, -.318, 0, .050, .054), (0, -.180, 0, .060, .064), (.006, -.040, 0, .071, .074), (.018, .030, 0, .060, .063), (.032, .064, 0, .032, .035)], "coat", 10)
    return p


def fore():
    p = part("fore_l", 39)
    p.ball((0, 0, 0), .049, "coat~-2", 8)
    p.loft([(0, -.232, -.004, .042, .044), (0, -.090, -.006, .052, .055), (0, 0, 0, .048, .051)], "coat", 10)
    p.loft([(0, -.248, -.004, .050, .050), (0, -.198, -.005, .058, .060)], "leather", 10, caps=False)  # a cuff
    p.loft([(0, -.262, -.006, .024, .031), (0, -.238, -.004, .030, .038)], "skin~-1", 8, caps=False)
    hand(p, -.262)
    return p


def fore_bare():
    p = part("foreb_l", 41)
    p.ball((0, 0, 0), .055, "coat~-2", 8)
    p.loft([(0, -.262, -.006, .028, .034), (0, -.150, -.006, .046, .048), (0, -.040, -.004, .052, .054), (0, 0, 0, .050, .052)], "skin", 10)
    for y, r in ((-.048, .068), (-.018, .071), (.010, .064)):  # sleeves rolled
        p.loft([(0, y, 0, r - .004, r - .002), (0, y + .028, 0, r, r + .002)], "coat~3", 10, caps=False)
    hand(p, -.262)
    return p


def fore_robe():
    p = part("forer_l", 43)
    p.ball((0, 0, 0), .056, "coat~-2", 8)
    p.loft([(0, -.225, -.004, .092, .096), (0, -.120, -.006, .066, .070), (0, 0, 0, .056, .058)], "coat", 12)
    p.loft([(0, -.233, -.004, .096, .100), (0, -.190, -.004, .090, .094)], "trim~-4", 12, caps=False)
    p.loft([(0, -.262, -.006, .024, .031), (0, -.180, -.004, .040, .046)], "skin~-1", 8, caps=False)
    hand(p, -.262)
    return p


def basket_elbow():
    p = part("basketf", 45)
    basket_at(p, 0.30)
    return p


# ---------------------------------------------------------------- heads

ROWS, COLS = 1, 2


def _grid():
    faces = fine_berta._faces()
    round_ = [spline(faces[name], COLS) for name in berta.RINGS]
    return [list(ring) for ring in round_]


def _quads(grid, s):
    rows = [[(x * s, y, z) for x, y, z in row] for row in grid]
    for i in range(1, len(rows)):
        for k in range(len(rows[0]) - 1):
            yield rows[i - 1][k], rows[i - 1][k + 1], rows[i][k + 1], rows[i][k], i, k // COLS


def _on(grid, s, u, v):
    """The point of the head that far round (0 the front, 9 the back) and that far up (0 the jaw, 15 the crown ring)."""
    x, y = min(u * COLS, len(grid[0]) - 1.001), min(v, len(grid) - 1.001)
    k, i = int(x), int(y)
    low = add(mul(grid[i][k], 1 - (x - k)), mul(grid[i][k + 1], x - k))
    high = add(mul(grid[i + 1][k], 1 - (x - k)), mul(grid[i + 1][k + 1], x - k))
    q = add(mul(low, 1 - (y - i)), mul(high, y - i))
    return (q[0] * s, q[1], q[2])


def lifted(q, far):
    out = (q[0], q[1] - 0.19, q[2])
    return add(q, mul(out, far / math.sqrt(sum(v * v for v in out))))


def face_skin(p, grid):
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


def face():
    p = part("face", 47)
    p.soft = {"skin", "lip"}
    face_skin(p, _grid())
    for s in (1, -1):
        berta.eye(p, s)
        ear = [(.112 * s, .128, .008), (.124 * s, .140, .022), (.126 * s, .178, .026), (.119 * s, .194, .010), (.114 * s, .176, -.008), (.112 * s, .146, -.008)]
        p.fan(ear, (.121 * s, .160, .008), "skin~-3", (.2 * s, .16, 0))
        p.tube(ear + ear[:1], .0042, "skin~-1", 4, caps=False)
        p.ball((.0080 * s, .1080, -.1190), .0030, "lip~-8", 4, (1.0, 0.55, 0.8))
    p.tube([(-.034, .0800, -.1060), (-.018, .0842, -.1142), (0, .0838, -.1160), (.018, .0842, -.1142), (.034, .0800, -.1060)], [.0008, .0042, .0042, .0042, .0008], "lip~-1", 5)
    p.tube([(-.032, .0795, -.1060), (-.018, .0738, -.1138), (0, .0722, -.1160), (.018, .0738, -.1138), (.032, .0795, -.1060)], [.0008, .0046, .0056, .0046, .0008], "lip~1", 5)
    p.tube([(-.034, .0802, -.1070), (0, .0790, -.1184), (.034, .0802, -.1070)], [.0008, .0018, .0008], "lip~-12", 4)
    return p


def face_old():
    """What the years have done; over the face."""
    p = part("lines", 49)
    for s in (1, -1):
        p.tube([(s * .030, .126, -.116), (s * .046, .100, -.108), (s * .050, .074, -.103)], [.0006, .0022, .0006], "skin~-7", 3)
        p.tube([(s * .076, .176, -.103), (s * .090, .171, -.094)], [.0018, .0004], "skin~-7", 3)
        p.tube([(s * .074, .164, -.103), (s * .085, .154, -.096)], [.0014, .0004], "skin~-7", 3)
    for y, z in ((.236, -.1135), (.256, -.1105)):
        p.tube([(-.052, y - .002, z + .010), (0, y + .002, z - .002), (.052, y - .002, z + .010)], [.0004, .0018, .0004], "skin~-6", 3)
    return p


def face_far():
    """For a soldier across a field: her plain rings, and the least that reads as a face."""
    p = part("farface", 51)
    p.soft = {"skin"}
    faces = fine_berta._faces()
    face_skin_far(p, [faces[name] for name in berta.RINGS])
    for s in (1, -1):
        x, y, z = berta.EYE[0] * s, berta.EYE[1], berta.EYE[2]
        for w, h, d, slot in ((.034, .017, .006, "white"), (.015, .017, .0075, "pupil")):
            p.quad((x - w / 2, y - h / 2, z - d), (x + w / 2, y - h / 2, z - d), (x + w / 2, y + h / 2, z - d), (x - w / 2, y + h / 2, z - d), slot, (x, y, 0))
        p.tube([(s * .022, .202, -.120), (s * .052, .209, -.119), (s * .078, .200, -.103)], [.004, .005, .002], "hair~-2", 3)
        ear = [(.112 * s, .128, .008), (.126 * s, .150, .024), (.122 * s, .192, .014), (.112 * s, .170, -.008)]
        p.fan(ear, (.124 * s, .160, .008), "skin~-3", (.2 * s, .16, 0))
    p.tube([(-.030, .080, -.108), (0, .079, -.117), (.030, .080, -.108)], [.0015, .0045, .0015], "lip~-5", 3)
    return p


def face_skin_far(p, rows):
    for s in (1, -1):
        r = [[(x * s, y, z) for x, y, z in row] for row in rows]
        for i in range(1, len(r)):
            for j in range(len(r[0]) - 1):
                a, b, c, d = r[i - 1][j], r[i - 1][j + 1], r[i][j + 1], r[i][j]
                p.quad(a, b, c, d, "skin", berta._inside(berta._mid(a, b, c, d)))
        for j in range(len(r[0]) - 1):
            p.tri(r[-1][j], r[-1][j + 1], (0, .338, .004), "skin", (0, .2, 0))
            p.tri(r[0][j], r[0][j + 1], (0, .055, 0), "skin~-2", (0, .2, 0))


# ---------------------------------------------------------------- hair

def scalp(p, grid, nape, slot="hair", up_to=15.0, front=True, strands=(), brim=13):
    """Hair lying on the head behind the line `nape` ((how far round, how high), from the side of the head to the back)
    and, over the brow, down to a hairline."""
    def edge(u):
        for (u0, v0), (u1, v1) in zip(nape, nape[1:]):
            if u <= u1:
                return v0 + (v1 - v0) * max(u - u0, 0.0) / (u1 - u0)
        return nape[-1][1]

    base, _, step = slot.partition("~")

    def shade(q):
        return "%s~%d" % (base, int(step or 0) + [0, 1, 0, -1, 0, 1][int(abs(q[0][0]) * 130 + abs(q[0][2]) * 70) % 6])

    for s in (1, -1):
        if front:
            for a, b, c, d, i, j in _quads(grid, s):
                if j < 5 and (i > brim or (i == brim and j >= 3)):
                    q = tuple(lifted(v, .012) for v in (a, b, c, d))
                    p.quad(*q, shade(q), berta._inside(berta._mid(*q)))
        for k in range(5 * COLS, len(grid[0]) - 1):
            u0, u1 = k / COLS, (k + 1) / COLS
            e0, e1 = edge(u0), edge(u1)
            for i in range(1, len(grid)):
                va, vb = max(i - 1, e0), max(i - 1, e1)
                vd, vc = max(min(i, up_to), va), max(min(i, up_to), vb)
                if vd <= va and vc <= vb:
                    continue
                q = [lifted(_on(grid, s, u, v), 0.004 + 0.008 * min(max(v - e, 0.0), 1.0)) for u, v, e in ((u0, va, e0), (u1, vb, e1), (u1, vc, e1), (u0, vd, e0))]
                inside = berta._inside(berta._mid(*q))
                if vd <= va:
                    p.tri(q[0], q[1], q[2], slot, inside)
                elif vc <= vb:
                    p.tri(q[0], q[1], q[3], slot, inside)
                else:
                    p.quad(*q, shade(q), inside)
        for n, way in enumerate(strands):
            path = [lifted(_on(grid, s, u, v), 0.0135) for u, v in way]
            p.tube(path, [0.0022] + [0.0064] * (len(path) - 2) + [0.0030], "%s~%d" % (base, int(step or 0) + (1 if n % 2 else -1)), 4)
        if up_to >= 15.0:
            top = [(x * s, y, z) for x, y, z in grid[-1]]
            for k in range(len(top) - 1):
                p.tri(lifted(top[k], .012), lifted(top[k + 1], .012), (0, .352, .004), slot, (0, .2, 0))


def fringe(p, to=4.6, low=0.0, top=13.6):
    """What falls over the forehead: one sheet off the hairline, parted left of the middle, its edge uneven."""
    grid = _grid()
    edges = {1: [12.25, 11.85, 12.05, 11.75, 12.00, 11.85, 12.30, 12.25, 12.70], -1: [12.25, 12.55, 12.15, 12.35, 12.00, 12.30, 12.10, 12.40, 12.80]}  # ring 11 is the brow, 14 the crown
    for s in (1, -1):
        steps = len(edges[s]) - 1
        for k in range(steps):
            u0, u1 = to * k / steps, to * (k + 1) / steps
            v0, v1 = edges[s][k] - low, edges[s][k + 1] - low
            rows = [(v0, v1, .0045), (v0 + (top - v0) * .45, v1 + (top - v1) * .45, .0150), (top, top, .0135)]
            for (a0, a1, la), (b0, b1, lb) in zip(rows, rows[1:]):
                q = (lifted(_on(grid, s, u0, a0), la), lifted(_on(grid, s, u1, a1), la), lifted(_on(grid, s, u1, b1), lb), lifted(_on(grid, s, u0, b0), lb))
                p.quad(*q, "hair~%d" % [0, 1, -1, 0, 1, 0, -1, 1][k], berta._inside(berta._mid(*q)))


def sideburns(p, low):
    for s in (1, -1):
        p.tube([(s * .108, .244, -.052), (s * .121, .196, -.040), (s * .118, low, -.042)], [.011, .013, .003], "hair~-1", 5)


SHORT_STRANDS = [[(5.3, 11.6), (6.6, 10.4), (8.0, 8.6), (8.9, 7.0)], [(5.6, 9.6), (6.8, 8.2), (8.0, 7.0)], [(6.4, 12.8), (7.6, 11.4), (8.8, 9.8)]]


def hair_short():
    p = part("h_short", 53)
    scalp(p, _grid(), [(5.0, 8.3), (6.0, 7.8), (7.0, 5.8), (8.0, 4.9), (9.0, 4.6)], strands=SHORT_STRANDS)
    fringe(p)
    sideburns(p, .150)
    return p


def hair_long():
    p = part("h_long", 55)
    grid = _grid()
    scalp(p, grid, [(5.0, 8.3), (6.0, 6.0), (7.0, 3.6), (8.0, 2.8), (9.0, 2.6)], strands=SHORT_STRANDS)
    rows = [(-.160, .108, .100, .036), (-.050, .098, .128, .056), (.070, .078, .140, .070), (.190, .046, .134, .092)]
    hang(p, rows, "hair", 16, 6, 0.090, 14.0, 166.0)
    for s in (1, -1):
        p.tube([(s * .100, .272, -.088), (s * .124, .200, -.062), (s * .130, .080, -.036), (s * .122, -.030, -.014), (s * .104, -.110, .000)], [.010, .020, .019, .014, .003], "hair~1", 5)
    fringe(p, 4.6)
    return p


def hair_braid():
    p = part("h_braid", 57)
    grid = _grid()
    scalp(p, grid, fine_berta.NAPE, strands=[[(5.2, 10.2), (6.4, 8.8), (7.8, 6.4), (8.85, 4.3)], [(6.0, 11.8), (7.0, 9.8), (8.0, 6.8), (8.9, 4.5)], [(5.7, 8.7), (6.8, 7.0), (7.9, 5.0), (8.9, 3.7)]])
    for s in (1, -1):
        p.tube([(.090 * s, .258, -.092), (.114 * s, .212, -.068), (.121 * s, .150, -.050), (.113 * s, .100, -.055), (.105 * s, .072, -.067)], [.009, .010, .0078, .0052, .0010], "hair~1", 5)
    fringe(p, 4.6, low=-0.45)
    fine_berta.plait(p)
    return p


def hair_under():
    """What shows below a hat."""
    p = part("h_under", 59)
    scalp(p, _grid(), [(5.0, 9.0), (6.0, 7.8), (7.0, 5.6), (8.0, 4.8), (9.0, 4.4)], up_to=12.0, front=False)
    sideburns(p, .140)
    return p


def hair_bald():
    p = part("h_bald", 61)
    scalp(p, _grid(), [(5.0, 8.6), (6.0, 7.6), (7.0, 5.4), (8.0, 4.6), (9.0, 4.4)], up_to=10.6, front=False)
    sideburns(p, .140)
    return p


def scarf():
    p = part("h_scarf", 63)
    grid = _grid()
    scalp(p, grid, [(5.0, 8.0), (6.0, 6.6), (7.0, 3.6), (8.0, 2.6), (9.0, 2.2)], slot="trim~5", brim=12.5)
    edge = [(-.112, .246, -.060), (-.070, .270, -.108), (0, .278, -.124), (.070, .270, -.108), (.112, .246, -.060)]
    p.tube(edge, .012, "trim~3", 5)
    for s in (1, -1):
        p.tube([(s * .112, .250, -.060), (s * .124, .180, -.020), (s * .106, .090, .046), (s * .040, .052, .092)], [.010, .016, .022, .030], "trim~4", 5)
    p.tube([(0, .070, .110), (.020, -.010, .134), (.014, -.090, .150)], [.040, .030, .004], "trim~2", 5)  # the tail of the knot
    p.tube([(-.018, .060, .104), (-.046, -.004, .128), (-.052, -.050, .136)], [.028, .020, .004], "trim~3", 5)
    fringe(p, 4.0, top=12.55)
    return p


def cap():
    p = part("cap", 65)
    p.loft([(0, .232, .000, .140, .136), (0, .286, .002, .149, .145), (.018, .350, .030, .120, .116), (.046, .378, .050, .050, .050)], "trim~-8", 14)
    p.loft([(0, .226, -.002, .144, .141), (0, .252, -.002, .147, .144)], "trim~-12", 14, caps=False)
    p.tube([(.130, .262, .020), (.176, .356, .072), (.196, .452, .150)], [.006, .016, .002], "linen", 4)
    return p


def beard():
    p = part("beard", 67)
    rows = [(-.052, -.070, .016, .012), (-.026, -.078, .052, .034), (.012, -.066, .082, .060), (.046, -.050, .100, .078), (.078, -.030, .110, .094), (.118, -.012, .116, .092)]
    hang(p, rows, "hair", 18, 6, 0.090, 172.0, 368.0, cuts=1)
    for i in range(7):  # it curls at the end
        a = math.radians(200 + i * 23)
        top = (math.cos(a) * .070, .030, -.068 + math.sin(a) * .058)
        p.tube([top, (top[0] * .86, -.014, top[2] - .006), (top[0] * .60, -.046 + abs(i - 3) * .008, top[2] + .004)], [.014, .012, .002], "hair~%d" % [1, -1, 0][i % 3], 4)
    for s in (1, -1):
        p.tube([(s * .004, .094, -.130), (s * .030, .090, -.128), (s * .054, .072, -.108), (s * .062, .054, -.098)], [.010, .012, .007, .002], "hair~1", 5)
        p.tube([(s * .104, .176, -.040), (s * .112, .110, -.040), (s * .100, .060, -.046)], [.008, .016, .010], "hair", 5)
    return p


# ---------------------------------------------------------------- hats

def hat_kettle():
    p = part("kettle", 69)
    berta.kettle(p)
    return p


def shell(p, rows, slot, sides=18, open_deg=0.0, lining=True):
    """rows: (y, z, half across, half deep). open_deg: how much is left out at the front."""
    a0, a1 = -90.0 + open_deg / 2, 270.0 - open_deg / 2
    for (y0, z0, x0, d0), (y1, z1, x1, d1) in zip(rows, rows[1:]):
        for n in range(sides):
            t0, t1 = math.radians(a0 + (a1 - a0) * n / sides), math.radians(a0 + (a1 - a0) * (n + 1) / sides)
            q = lambda t, y, z, x, d, inset=0.0: (math.cos(t) * (x - inset), y, z + math.sin(t) * (d - inset))
            quad = (q(t0, y0, z0, x0, d0), q(t1, y0, z0, x0, d0), q(t1, y1, z1, x1, d1), q(t0, y1, z1, x1, d1))
            inside = (0, (y0 + y1) / 2, (z0 + z1) / 2)
            p.quad(*quad, slot, inside)
            if lining:
                back = (q(t0, y0, z0, x0, d0, .006), q(t1, y0, z0, x0, d0, .006), q(t1, y1, z1, x1, d1, .006), q(t0, y1, z1, x1, d1, .006))
                p.quad(*back, "%s~-8" % slot.split("~")[0], add(inside, mul(add(berta._mid(*quad), mul(inside, -1.0)), 3.0)))


def hat_hood():
    p = part("hood", 71)
    rows = [(-.030, .040, .140, .110), (.070, .050, .140, .118), (.190, .040, .158, .142), (.290, .012, .140, .138)]
    shell(p, rows, "trim", 18, 110.0)
    shell(p, [rows[-1], (.350, .024, .112, .118), (.388, .048, .060, .070), (.400, .062, .006, .006)], "trim", 18, 0.0, lining=False)

    def rim(row, deg):  # the cord runs along the hood's own opening
        y, z, x, d = row
        return (math.cos(math.radians(deg)) * x, y, z + math.sin(math.radians(deg)) * d)

    edge = [rim(r, 215) for r in rows] + [rim(rows[-1], a) for a in (233, 251, 270, 289, 307)] + [rim(r, 325) for r in reversed(rows)]
    p.tube(edge, .012, "trim~-4", 5)
    fringe(p, 4.0)
    return p


def hat_straw():
    p = part("strawhat", 73)
    n = 24
    for r0, y0, r1, y1, slot in ((.142, .262, .205, .252, "straw"), (.205, .252, .268, .238, "straw~-1")):
        for i in range(n):
            a0, a1 = TAU * i / n, TAU * (i + 1) / n
            wob = lambda a, r: .006 * math.sin(a * 5) * (r - .14) / .13
            q = [(math.cos(a0) * r0, y0 + wob(a0, r0), math.sin(a0) * r0 * .96), (math.cos(a1) * r0, y0 + wob(a1, r0), math.sin(a1) * r0 * .96),
                 (math.cos(a1) * r1, y1 + wob(a1, r1), math.sin(a1) * r1 * .96), (math.cos(a0) * r1, y1 + wob(a0, r1), math.sin(a0) * r1 * .96)]
            shade = "%s" % slot if i % 3 else "straw~-3"
            p.quad(*q, shade, (0, -1, 0))
            p.quad(*[(v[0], v[1] - .008, v[2]) for v in q], "straw~-8", (0, 1, 0))
    p.tube([(math.cos(TAU * i / n) * .268, .234 + .006 * math.sin(TAU * i / n * 5), math.sin(TAU * i / n) * .257) for i in range(n + 1)], .008, "straw~-4", 4)
    p.loft([(0, .258, 0, .143, .137), (0, .320, .004, .132, .127), (0, .362, .008, .108, .103), (0, .378, .010, .056, .054)], "straw~1", 18)
    p.loft([(0, .268, .001, .146, .140), (0, .302, .003, .140, .135)], "trim~-6", 18, caps=False)
    return p


def hat_old():
    """Like the ones on tombs."""
    p = part("oldhelm", 75)
    shell(p, [(-.050, .022, .152, .132), (.090, .040, .142, .108), (.214, .024, .138, .120)], "steel~-10", 16, 130.0)
    p.loft([(0, .206, .000, .139, .134), (0, .292, .000, .120, .118), (0, .372, .002, .066, .066), (0, .420, .004, .010, .010)], "steel~-6", 12)
    p.loft([(0, .200, 0, .144, .139), (0, .224, 0, .142, .137)], "brass~-6", 14, caps=False)
    p.box((0, .168, -.142), (.024, .100, .016), "steel~-4", chamfer=.005)
    return p


def helm():
    p = part("helm", 77)
    p.loft([(0, .200, .002, .152, .146), (0, .262, .002, .146, .140), (0, .340, .004, .108, .104), (0, .396, .006, .052, .052), (0, .424, .006, .014, .014)], "steel", 16)
    p.loft([(0, .192, .002, .158, .152), (0, .226, .002, .156, .150)], "steel~-5", 16, caps=False)
    p.tube([(0, .232, -.156), (0, .300, -.134), (0, .372, -.084), (0, .428, .006), (0, .372, .092), (0, .292, .142)], .007, "steel~5", 4)
    p.box((0, .170, -.150), (.034, .110, .016), "steel~3", (-.06, 0, 0), chamfer=.006)
    for s in (-1, 1):
        p.box((s * .130, .128, -.020), (.016, .140, .092), "steel~-3", (0, 0, s * -.10), chamfer=.007)
        p.ball((s * .146, .190, -.020), .011, "brass", 4)
    shell(p, [(.060, .030, .136, .122), (.130, .020, .146, .134), (.196, .006, .152, .144)], "steel~-7", 16, 190.0)  # mail at the neck
    for k in range(10):
        a = TAU * k / 10
        p.ball((math.cos(a) * .158, .209, .002 + math.sin(a) * .152), .0064, "brass~-4", 4)
    return p


def crest():
    p = part("crest", 79)
    path = [(0, .398, -.060), (0, .452, -.020), (0, .466, .050), (0, .430, .120), (0, .360, .166)]
    p.tube(path, [.012, .030, .040, .030, .008], "trim", 6)
    for i in range(7):
        u = i / 6
        root = (0, .420 + .046 * math.sin(u * 2.6), -.040 + .190 * u)
        p.tube([root, (0, root[1] + .030 - .030 * u, root[2] + .056)], [.014, .003], "trim~%d" % (2 if i % 2 else -2), 4)
    return p


SIDED = [arm, arm_robe, arm_plate, upper, fore, fore_bare, fore_robe]
SINGLE = [torso, plate, skirt, robe, cowl, apron, sash, strap, cape, charm, quiver, leg, leg_plate, basket, basket_elbow,
          face, face_old, face_far, hair_short, hair_long, hair_braid, hair_under, hair_bald, scarf, cap, beard,
          hat_kettle, hat_hood, hat_straw, hat_old, helm, crest]


def pieces():
    out = [make() for make in SINGLE]
    for make in SIDED:
        left = make()
        out += [left, left.mirrored(left.name[:-1] + "r")]
    out += [fine_berta.brow("brow_l", -1), fine_berta.brow("brow_r", 1), fine_berta.lids()]
    return out
