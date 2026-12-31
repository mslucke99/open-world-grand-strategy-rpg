"""The things that are fought: wolf, cave spider, skeleton, wraith and troll. Written to assets/parts/fine/beasts.glb only:
Light graphics go on drawing them in code (Models._beast and its neighbours). Each moves on the joints it already had, and
Figures puts the glowing eyes and hands on in code, so the sizes of heads are the code drawing's.

Slots: coat is the animal's or the cloth, hair its darker back, linen its paler belly, skin the troll's hide, blush the
troll's belly, iris moss or a mark, bone, leather, steel.
"""
import math

from kit import Part, add, sub, mul, norm, spline
from horse import sweep

TAU = math.tau
SOFT = {"coat", "hair", "linen", "skin", "blush", "leather", "bone"}


def part(name, seed=1, hewn=0):
    p = Part(name, seed=seed, hewn=hewn)
    p.fine = False
    p.soft = set(SOFT)
    return p


def spike(p, root, tip, r, slot, sides=4):
    mid = add(root, mul(sub(tip, root), .5))
    p.tube([root, mid, tip], [r, r * .55, .001], slot, sides)


def fur(p, rows, slot, count, long=.07, down=(0, -.25, 1.0), where=(30, 150), width=.014):
    """Tufts that lie back over a sweep(): rows are its (y, z, half across, half through)."""
    fine = spline(rows, 4)
    for i in range(count):
        t = p.r.uniform(0, len(fine) - 1.001)
        k = int(t)
        y, z, w, d = [a + (b - a) * (t - k) for a, b in zip(fine[k], fine[k + 1])]
        deg = math.radians(p.r.uniform(*where))
        root = (math.cos(deg) * w * .93, y + math.sin(deg) * d * .93, z)
        away = norm(add(norm(down), (math.cos(deg) * .45, math.sin(deg) * .45, 0)))
        spike(p, root, add(root, mul(away, long * p.r.uniform(.7, 1.3))), width, slot)


# ---- wolf ----------------------------------------------------------------------------------------------------------------

def wolf():
    p = part("wolf", 201)
    #           y     z    half across, half through
    trunk = [(.72, .60, .055, .075), (.74, .50, .130, .165), (.71, .28, .180, .222), (.69, .06, .135, .160), (.70, -.18, .150, .185), (.71, -.38, .175, .225), (.75, -.52, .120, .170)]
    sweep(p, trunk, lambda a: "linen~-4" if 225 < a < 315 else "hair" if 55 < a < 125 else "coat", 14)
    for s in (1, -1):
        p.ball((s * .100, .66, -.37), .105, "coat", 9, (0.85, 1.35, 1.1))
        p.ball((s * .095, .66, .43), .125, "coat", 9, (0.8, 1.3, 1.15))
    neck = [(.76, -.42, .135, .175), (.90, -.56, .150, .175), (1.02, -.68, .118, .128)]
    sweep(p, neck, "coat", 12, caps=False)
    fur(p, neck, "hair~2", 34, .11, (0, -.55, .8), (20, 160), .019)
    fur(p, [(y, z, w, d) for y, z, w, d in neck], "linen", 20, .10, (0, -1.0, .2), (230, 310), .018)
    fur(p, trunk[1:6], "hair", 40, .085, (0, .12, 1.0), (60, 120), .016)
    fur(p, trunk[1:6], "coat~-3", 30, .065, (0, -.45, .9), (0, 45), .013)
    fur(p, trunk[1:6], "coat~-3", 30, .065, (0, -.45, .9), (135, 180), .013)
    skull = [(1.065, -.645, .080, .075), (1.090, -.725, .128, .112), (1.075, -.820, .110, .100), (1.030, -.900, .062, .060), (1.012, -.995, .048, .044), (1.006, -1.085, .034, .033)]
    sweep(p, skull, "coat", 12)
    p.tube([(0, 1.150, -.79), (0, 1.075, -.90), (0, 1.050, -1.07)], [.040, .026, .016], "hair", 6)  # dark down its nose
    p.ball((0, 1.020, -1.105), .030, "pupil", 8, (1.1, 0.85, 0.9))
    jaw = [(.985, -.780, .066, .034), (.935, -.900, .046, .026), (.925, -1.040, .030, .018)]  # a little open
    sweep(p, jaw, "linen~-6", 10)
    p.tube([(0, .955, -.83), (0, .945, -.95), (.01, .925, -1.035)], [.024, .024, .008], "dye~-4", 6)
    for s in (1, -1):
        spike(p, (s * .034, .990, -1.055), (s * .032, .935, -1.050), .012, "bone", 5)   # fangs, above and below
        spike(p, (s * .028, .940, -1.020), (s * .028, .985, -1.022), .009, "bone", 4)
        for k in range(3):
            spike(p, (s * .040, .990, -.985 + k * .040), (s * .038, .966, -.983 + k * .040), .007, "bone", 4)
        p.tube([(s * .030, 1.150, -.845), (s * .072, 1.128, -.838), (s * .108, 1.108, -.800)], [.010, .020, .012], "hair", 5)  # brows
        ear = [(s * .072, 1.150, -.700), (s * .092, 1.235, -.668), (s * .110, 1.325, -.645)]
        p.tube(ear, [.052, .036, .003], "hair", 6)
        p.tube([(s * .074, 1.165, -.730), (s * .092, 1.235, -.698), (s * .106, 1.295, -.668)], [.022, .017, .002], "linen~-7", 4)
        for k in range(5):  # the ruff at its cheek
            root = (s * (.095 - k * .006), 1.07 - k * .030, -.74 + k * .012)
            spike(p, root, add(root, (s * .075, -.045 - k * .006, .075)), .022, "linen~-2" if k > 1 else "coat~2", 5)
    return p


def wolf_leg(name, hind):
    p = part(name, 203 + int(hind))
    if hind:
        upper = [(.08, -.01, .060, .130), (-.12, .010, .058, .105), (-.26, .105, .040, .062)]
        lower = [(-.26, .105, .036, .052), (-.38, .130, .028, .034), (-.55, .050, .030, .034)]
        paw = (0, -.585, .020)
    else:
        upper = [(.09, .005, .048, .080), (-.04, -.004, .060, .092), (-.28, -.004, .038, .048)]
        lower = [(-.28, -.004, .034, .042), (-.45, -.022, .028, .032), (-.55, -.035, .033, .036)]
        paw = (0, -.585, -.058)
    sweep(p, upper, "coat~-2", 10)
    sweep(p, lower, "coat~-4", 9, caps=False)
    p.ball(add(paw, (0, .004, 0)), .056, "coat~-5", 8, (1.0, 0.65, 1.25))
    for i in range(4):
        x = (i - 1.5) * .027
        toe = add(paw, (x, -.014, -.062 + abs(i - 1.5) * .010))
        p.ball(toe, .020, "coat~-3", 5, (1, 0.8, 1.2))
        spike(p, add(toe, (0, 0, -.018)), add(toe, (0, -.016, -.042)), .006, "bone~-12")
    return p


def wolf_tail():
    p = part("wolftail", 207)
    brush = [(0.0, .00, .040, .045), (.06, .14, .062, .068), (.13, .26, .082, .086), (.20, .38, .070, .074), (.235, .50, .032, .034), (.24, .575, .004, .004)]
    sweep(p, brush, lambda a: "linen~-5" if 225 < a < 315 else "hair", 10)
    fur(p, brush[1:5], "hair~-2", 34, .12, (0, .22, 1.0), (10, 170), .020)
    fur(p, brush[1:5], "coat", 14, .10, (0, -.1, 1.0), (200, 340), .018)
    return p


# ---- cave spider ---------------------------------------------------------------------------------------------------------

def spider():
    p = part("spider", 211)
    belly = [(.50, -.02, .09, .09), (.55, .12, .27, .24), (.62, .42, .42, .37), (.58, .70, .37, .32), (.52, .90, .17, .15), (.50, .99, .03, .03)]
    sweep(p, belly, lambda a: "coat~3" if 60 < a < 120 else "coat~-3" if 210 < a < 330 else "coat", 16)
    for i, (y, z, w) in enumerate(((.935, .28, .100), (.985, .48, .085), (.925, .68, .060))):  # the warning on its back
        p.quad((-w, y - .030, z), (0, y + .010, z - .085), (w, y - .030, z), (0, y + .004, z + .085), "dye~%d" % (i - 1), (0, 0, z))
    fur(p, belly[1:5], "coat~-6", 90, .075, (0, .1, 1.0), (5, 175), .008)
    front = [(.46, .03, .12, .10), (.47, -.16, .25, .18), (.45, -.36, .21, .165), (.42, -.50, .12, .10), (.40, -.55, .05, .05)]
    sweep(p, front, lambda a: "coat~5" if 45 < a < 135 else "coat~1", 14)
    for s in (1, -1):
        p.ball((s * .062, .365, -.515), .058, "coat~-4", 8, (0.9, 1.3, 1.0))           # the jaws
        spike(p, (s * .068, .335, -.548), (s * .030, .175, -.600), .034, "coat~-10", 6)
        spike(p, (s * .032, .180, -.598), (s * .018, .125, -.585), .010, "bone~-4", 4)
        feeler = [(s * .120, .36, -.46), (s * .175, .40, -.66), (s * .150, .22, -.76), (s * .130, .13, -.76)]
        p.tube(feeler, [.040, .032, .024, .008], "coat~-2", 6)
        for x, y, z in ((.040, .590, -.425), (.115, .592, -.350), (.200, .510, -.300)):  # the small eyes about the big ones
            p.ball((s * x, y, z), .020, "pupil", 6)
    return p


def spider_legs(name, which):
    p = part(name, 213 + which)
    for s in (-1, 1):
        for i in range(4):
            if (i + int(s > 0)) % 2 != which:
                continue
            spread = (i - 1.5) * .52
            hip = (.17 * s, .08, -.20 + (i - 1.5) * .13)
            knee = (.62 * s, .50 - abs(spread) * .12, hip[2] + spread * .62)
            foot = (1.05 * s, -.40, hip[2] + spread * 1.25)
            shin = tuple(a + (b - a) * .55 for a, b in zip(knee, foot))
            p.tube([hip, tuple(a + (b - a) * .5 for a, b in zip(hip, knee)), knee], [.050, .062, .044], "coat~2", 7)
            p.ball(knee, .056, "dye~-8", 7)
            p.tube([knee, tuple(a + (b - a) * .5 for a, b in zip(knee, shin)), shin], [.044, .040, .026], "coat~-4", 6)
            p.ball(shin, .032, "coat~3", 6)
            p.tube([shin, tuple(a + (b - a) * .7 for a, b in zip(shin, foot)), foot], [.028, .018, .004], "coat~-8", 5)
            for a, b, many in ((hip, knee, 6), (knee, shin, 6), (shin, foot, 4)):
                for k in range(many):
                    t = p.r.uniform(.1, .95)
                    at = tuple(u + (v - u) * t for u, v in zip(a, b))
                    out = norm((p.r.uniform(-1, 1), p.r.uniform(-.2, 1), p.r.uniform(-1, 1)))
                    spike(p, add(at, mul(out, .028)), add(at, mul(out, .085)), .006, "coat~-9")
    return p


# ---- skeleton ------------------------------------------------------------------------------------------------------------

def jointed_bone(p, a, b, r, knob=1.6, slot="bone"):
    mid = tuple((i + j) / 2 for i, j in zip(a, b))
    p.tube([a, mid, b], [r * 1.15, r * .72, r], slot, 7)
    p.ball(a, r * knob, slot, 7, (1.1, .85, 1.0))
    p.ball(b, r * knob * .85, slot, 6, (1.1, .85, 1.0))


def skeleton():
    p = part("skeleton", 221)
    for i in range(12):  # the spine
        y = .885 + i * .052
        p.loft([(0, y, .048, .030, .030), (0, y + .034, .048, .028, .028)], "bone~%d" % (-2 - 3 * (i % 2)), 7)
        spike(p, (0, y + .018, .070), (0, y - .004, .122), .012, "bone~-4")
    p.tube([(0, 1.50, .035), (0, 1.57, .015)], .026, "bone~-5", 7)
    for i in range(7):  # the ribs, round from the back to meet the breastbone
        w = [.125, .160, .183, .196, .195, .175, .135][i]
        y = 1.055 + i * .058
        for s in (1, -1):
            path = []
            for k in range(8):
                a = math.radians(88 - k * (176 - (28 if i < 2 else 6)) / 7)
                path.append((s * math.cos(a) * w, y - .050 * math.sin(math.pi * k / 14) - (.022 if k > 4 else 0), math.sin(a) * w * .70))
            p.tube(path, [.017, .016, .015, .014, .013, .012, .011, .010], "bone~%d" % (1 - 2 * (i % 2)), 5)
    p.tube([(0, 1.11, -.112), (0, 1.25, -.140), (0, 1.40, -.126)], [.016, .030, .028], "bone~-3", 6)
    for s in (1, -1):
        p.tube([(0, 1.425, -.105), (s * .10, 1.455, -.080), (s * .19, 1.435, -.030), (s * .278, 1.428, .000)], [.022, .018, .017, .024], "bone", 6)
        p.ball((s * .288, 1.420, 0), .048, "bone", 8)
        blade = [(s * .04, 1.40, .115), (s * .24, 1.41, .070), (s * .10, 1.22, .125)]
        p.tri(*blade, "bone~-5", (0, 1.3, -.5))
        p.tri(*[(x, y, z - .012) for x, y, z in blade], "bone~-9", (0, 1.3, .6))
        hip = [(s * .025, .885, .040), (s * .115, .965, .030), (s * .178, .925, .000), (s * .140, .845, -.040), (s * .045, .800, -.055)]
        p.tube(hip + hip[:1], [.030, .026, .028, .024, .022, .030], "bone~-4", 6)
        p.tri(hip[0], hip[1], hip[3], "bone~-7", (0, .9, .6))
        p.tri(hip[1], hip[2], hip[3], "bone~-7", (0, .9, .6))
    head_of(p)
    rags(p)
    return p


def head_of(p):
    # the dome of it, a cheek under each eye, and a jaw that hangs a little
    p.loft([(0, 1.615, .014, .070, .082), (0, 1.660, .008, .108, .112), (0, 1.720, .012, .118, .124), (0, 1.775, .016, .104, .112), (0, 1.815, .018, .060, .068)], "bone~2", 14)
    for s in (1, -1):
        p.ball((s * .046, 1.660, -.090), .033, "pupil", 9, (1.05, 1.0, .6))                                       # the sockets
        ring = [(s * .047 + math.cos(TAU * k / 10) * .040, 1.662 + math.sin(TAU * k / 10) * .037, -.104 - .006 * math.sin(TAU * k / 10)) for k in range(11)]
        p.tube(ring, .006, "bone~-2", 5, caps=False)
        p.tube([(s * .030, 1.622, -.100), (s * .078, 1.625, -.082), (s * .105, 1.650, -.040)], [.018, .019, .012], "bone", 6)
    p.tri((0, 1.640, -.118), (-.018, 1.606, -.116), (.018, 1.606, -.116), "pupil", (0, 1.62, 0))
    p.box((0, 1.590, -.090), (.092, .032, .052), "bone~-2", chamfer=.010)
    p.tube([(-.082, 1.620, -.010), (-.070, 1.528, -.062), (0, 1.508, -.108), (.070, 1.528, -.062), (.082, 1.620, -.010)], [.014, .020, .022, .020, .014], "bone~-4", 7)
    for i in range(6):
        x = -.035 + i * .014
        z = -.116 + abs(x) * .35
        p.box((x, 1.568, z), (.010, .022, .009), "bone~7")
        p.box((x, 1.535, z + .004), (.010, .018, .009), "bone~3")
    p.tube([(.050, 1.790, -.080), (.028, 1.752, -.106), (.040, 1.728, -.108), (.022, 1.705, -.112)], .0028, "pupil", 3)  # it was not a quiet death


def rags(p):
    # a belt that has outlived the man, a loin cloth, and what is left of a cloak
    ring = [(math.cos(TAU * k / 18) * .185, .852 + .012 * math.sin(TAU * k / 9), math.sin(TAU * k / 18) * .130) for k in range(19)]
    p.tube(ring, .020, "leather~-2", 6, caps=False)
    p.box((0, .852, -.140), (.060, .052, .016), "steel~-12", chamfer=.006)

    def strip(x, top, long, wide, z, slot, lean=0.0):
        ys = [top, top - long * .35, top - long * .7, top - long]
        sag = [0.0, p.r.uniform(-.012, .012), p.r.uniform(-.02, .02), p.r.uniform(-.03, .03)]
        for j in range(3):
            w0, w1 = wide * (1 - .12 * j), wide * (1 - .12 * (j + 1))
            a, b = (x - w0 / 2 + sag[j], ys[j], z + lean * j), (x + w0 / 2 + sag[j], ys[j], z + lean * j)
            c = (x + w1 / 2 + sag[j + 1], ys[j + 1] - (p.r.uniform(0, .06) if j == 2 else 0), z + lean * (j + 1))
            d = (x - w1 / 2 + sag[j + 1], ys[j + 1] - (p.r.uniform(0, .06) if j == 2 else 0), z + lean * (j + 1))
            for off, name in ((-.004, slot), (.004, slot.split("~")[0] + "~-9")):
                p.quad(*[(v[0], v[1], v[2] + off * (1 if z < 0 else -1)) for v in (a, b, c, d)], name, (x, ys[j], z - off * 40 * (1 if z < 0 else -1)))

    for i in range(5):
        strip(-.130 + i * .065, .850, .20 + .09 * (i * 3 % 4), .062, -.135, "coat~%d" % (i % 2), -.008)
    for i in range(5):
        strip(-.170 + i * .085, 1.425, .80 - .11 * (i * 2 % 3), .086, .160, "coat~%d" % (-2 * (i % 2)), .022)
    p.tube([(-.20, 1.435, .11), (-.07, 1.455, .165), (.07, 1.455, .165), (.20, 1.435, .11)], .026, "coat~-3", 6)


def skeleton_cap():
    p = part("cap", 223)
    p.loft([(0, 1.722, .010, .142, .146), (0, 1.775, .012, .128, .132), (0, 1.840, .014, .082, .086), (0, 1.878, .015, .014, .014)], "leather~6", 14)
    p.loft([(0, 1.718, .010, .148, .152), (0, 1.740, .010, .146, .150)], "steel~-14", 14, caps=False)  # its iron band, gone to rust
    p.tube([(0, 1.740, -.140), (0, 1.838, -.078), (0, 1.882, .015), (0, 1.840, .105), (0, 1.742, .158)], .012, "steel~-14", 5)
    return p


def skeleton_leg():
    p = part("boneleg", 225)
    jointed_bone(p, (0, 0, 0), (0, -.385, -.022), .030)
    p.ball((0, -.385, -.058), .022, "bone~3", 6)
    jointed_bone(p, (-.012, -.415, -.020), (-.006, -.735, .010), .024, 1.4)
    p.tube([(.026, -.430, .000), (.030, -.590, .016), (.014, -.730, .016)], .010, "bone~-4", 5)
    p.ball((0, -.765, .020), .038, "bone~-3", 7, (1, .8, 1.1))
    for i in range(4):
        x = (i - 1.5) * .022
        p.tube([(x * .4, -.768, .000), (x, -.786, -.075), (x * 1.25, -.792, -.150)], [.012, .010, .006], "bone~%d" % (-2 * (i % 2)), 5)
    return p


def skeleton_arm():
    p = part("bonearm", 227)
    jointed_bone(p, (0, 0, 0), (0, -.295, .022), .024)
    jointed_bone(p, (-.017, -.325, .024), (-.020, -.590, .002), .013, 1.5)
    jointed_bone(p, (.017, -.325, .016), (.020, -.590, -.004), .012, 1.5, "bone~-3")
    p.ball((0, -.615, 0), .030, "bone~-4", 7)
    for i in range(4):  # closed round what it holds
        x = (i - 1.5) * .019
        p.tube([(x, -.622, -.004), (x * 1.15, -.660, -.042), (x * 1.15, -.690, -.020), (x, -.674, .022)], [.010, .009, .008, .005], "bone", 4)
    p.tube([(-.026, -.615, .016), (-.040, -.650, .034), (-.016, -.668, .030)], [.010, .009, .006], "bone", 4)
    return p


# ---- wraith --------------------------------------------------------------------------------------------------------------

def tatter(p, root, down, wide, slot, side):
    """A strip that thins to nothing, two faces."""
    tip = add(root, down)
    mid = add(root, mul(down, .5))
    mid = add(mid, (p.r.uniform(-.03, .03), 0, p.r.uniform(-.03, .03)))
    a, b = add(root, mul(side, wide)), add(root, mul(side, -wide))
    c, d = add(mid, mul(side, -wide * .55)), add(mid, mul(side, wide * .55))
    for name, way in ((slot, -1), (slot.split("~")[0] + "~-12", 1)):
        inside = add(mid, (root[0] * way * 3, 0, root[2] * way * 3))
        off = mul(norm((root[0], 0, root[2])), -.004 if way > 0 else 0)
        p.quad(*[add(v, off) for v in (a, b, c, d)], name, inside)
        p.tri(add(d, off), add(c, off), add(tip, off), name, inside)


def wraith():
    p = part("wraith", 231)
    #        x    y      z    rx    rz
    gown = [(0, .42, .060, .300, .265), (0, .60, .040, .255, .225), (0, .85, .020, .215, .180), (0, 1.12, .000, .250, .185), (0, 1.38, .000, .290, .180), (0, 1.47, .006, .230, .150), (0, 1.53, .012, .125, .105)]
    n = 30
    rings = []
    for x, y, z, rx, rz in spline(gown, 3):
        fold = max(0.0, (1.25 - y) / .83)  # deeper toward the hem
        rings.append([(x + math.cos(TAU * i / n) * rx * (1 + fold * .14 * math.sin(i * 2 * math.pi / 3)), y,
                       z + math.sin(TAU * i / n) * rz * (1 + fold * .14 * math.sin(i * 2 * math.pi / 3))) for i in range(n)])
    ys = [r[0][1] for r in rings]
    for j in range(1, len(rings)):
        for i in range(n):
            k = (i + 1) % n
            slot = "coat~%d" % (-9 if math.sin((i + .5) * 2 * math.pi / 3) < -.3 else -6)
            p.quad(rings[j - 1][i], rings[j - 1][k], rings[j][k], rings[j][i], slot, (0, (ys[j - 1] + ys[j]) / 2, .02))
    for i in range(n):
        a = TAU * i / n
        root = rings[0][i]
        out = (math.cos(a) * .06, -.16 - .09 * (i * 5 % 4), math.sin(a) * .06 + .05)
        tatter(p, root, out, .036, "coat~%d" % (-8 - 2 * (i % 3)), (-math.sin(a), 0, math.cos(a)))
    # the hood, deep, and nothing in it
    hood = [(1.46, .040, .185, .140), (1.56, .045, .195, .162), (1.68, .040, .188, .168), (1.79, .035, .150, .150), (1.87, .070, .085, .095), (1.93, .140, .028, .030), (1.955, .185, .004, .004)]
    for (y0, z0, x0, d0), (y1, z1, x1, d1) in zip(spline(hood, 2), spline(hood, 2)[1:]):
        for i in range(18):
            open_ = 58.0 if y0 < 1.80 else 0.0
            t0 = math.radians(-90 + open_ + (360 - 2 * open_) * i / 18)
            t1 = math.radians(-90 + open_ + (360 - 2 * open_) * (i + 1) / 18)
            q = lambda t, y, z, x, d, s=1.0: (math.cos(t) * x * s, y, z + math.sin(t) * d * s)
            quad = (q(t0, y0, z0, x0, d0), q(t1, y0, z0, x0, d0), q(t1, y1, z1, x1, d1), q(t0, y1, z1, x1, d1))
            p.quad(*quad, "coat~%d" % (-4 - (i % 3 == 0)), (0, (y0 + y1) / 2, (z0 + z1) / 2))
            back = (q(t0, y0, z0, x0, d0, .94), q(t1, y0, z0, x0, d0, .94), q(t1, y1, z1, x1, d1, .94), q(t0, y1, z1, x1, d1, .94))
            mid = tuple(sum(v[k] for v in quad) / 4 for k in range(3))
            p.quad(*back, "pupil", add(mid, mul(sub(mid, (0, mid[1], z0)), .5)))
    p.ball((0, 1.645, .000), .118, "pupil", 14, (0.95, 1.2, 0.85))
    rim = []
    for y, z, x, d in hood[:5]:
        rim.append((math.cos(math.radians(-32)) * x, y, z + math.sin(math.radians(-32)) * d))
    left = [(-x, y, z) for x, y, z in rim]
    p.tube(rim + [(0, 1.885, -.040)] + left[::-1], .016, "coat~-2", 6)
    for i in range(12):  # the mantle over its shoulders, torn
        a = TAU * i / 12
        root = (math.cos(a) * .250, 1.455, .010 + math.sin(a) * .165)
        tatter(p, root, (math.cos(a) * .09, -.20 - .07 * (i % 3), math.sin(a) * .08), .062, "coat~%d" % (-3 - 2 * (i % 2)), (-math.sin(a), 0, math.cos(a)))
    for s in (-1, 1):
        for i in range(4):
            x = s * (.10 + .05 * i)
            tatter(p, (x, 1.42 - .03 * i, .175 + .01 * i), (s * .03, -.70 - .12 * (i % 3), .14), .030, "coat~-12", (1, 0, 0))
    # a chain it was never let out of
    for i in range(11):
        t = i / 10
        at = (-.19 + .38 * t, 1.155 - .070 * math.sin(math.pi * t), -.200 - .020 * math.sin(math.pi * t))
        flat = i % 2
        link = [add(at, (math.cos(TAU * k / 8) * .024, math.sin(TAU * k / 8) * (.014 if flat else .004), math.sin(TAU * k / 8) * (.004 if flat else .014))) for k in range(9)]
        p.tube(link, .0055, "steel~-10", 4, caps=False)
    return p


def wisp():
    p = part("wisp", 233)
    for i in range(3):
        x = (i - 1) * .06
        tatter(p, (x * .7 + .001, -.24, .03 + .001), (x * .6, -.42 - .06 * (i % 2), .12), .048, "coat~-11", (1, 0, 0))
    return p


def wraith_arm():
    p = part("shroudarm", 235)
    p.loft([(0, -.560, -.010, .105, .115), (0, -.420, .010, .078, .088), (0, -.130, 0, .082, .086), (.010, .000, 0, .074, .078), (.028, .070, 0, .036, .040)], "coat~-7", 14)
    p.loft([(0, -.566, -.010, .072, .082), (0, -.500, 0, .050, .055)], "pupil", 12, caps=False)
    for i in range(9):
        a = TAU * i / 9
        root = (math.cos(a) * .102, -.555, -.010 + math.sin(a) * .112)
        tatter(p, root, (math.cos(a) * .02, -.10 - .07 * (i % 3), math.sin(a) * .02 + .03), .034, "coat~-9", (-math.sin(a), 0, math.cos(a)))
    return p


# ---- troll ---------------------------------------------------------------------------------------------------------------

def troll():
    p = part("troll", 241, hewn=1)
    body = [(0, .60, .02, .260, .215), (0, .80, -.02, .352, .305), (0, 1.02, -.02, .372, .322), (0, 1.25, .04, .385, .285), (0, 1.43, .08, .345, .250), (0, 1.53, .06, .205, .175), (0, 1.58, .04, .080, .080)]
    p.loft(spline(body, 2), "skin", 16)
    p.loft(spline([(0, .73, -.15, .185, .170), (0, .95, -.172, .265, .205), (0, 1.14, -.135, .235, .160), (0, 1.24, -.090, .130, .110)], 2), "blush", 14)
    for s in (1, -1):
        p.ball((s * .150, 1.280, -.140), .150, "skin~1", 10, (1.15, .85, .75))        # the chest
        p.ball((s * .300, 1.360, .045), .170, "skin", 10, (1.05, 1.0, 1.05))          # the shoulders
        p.ball((s * .170, .720, .120), .165, "skin~-1", 10)                           # the haunches
        for i, (x, y, z, r) in enumerate(((.19, 1.50, .15, .095), (.30, 1.49, .05, .080), (.12, 1.45, .25, .080), (.36, 1.43, .12, .062))):
            p.ball((s * x, y, z), r, "iris~%d" % (2 * (i % 2) - 1), 7, (1.15, .55, 1.0))   # moss
    for i in range(6):  # the knobs down its back
        spike(p, (0, 1.46 - i * .13, .28 + (.03 if 0 < i < 4 else 0)), (0, 1.49 - i * .13, .42 - i * .012), .048 - i * .004, "bone~-14", 6)
    for i in range(14):  # warts
        a, y = p.r.uniform(.2, 2.9), p.r.uniform(.85, 1.35)
        p.ball((math.cos(a) * .355, y, .02 + math.sin(a) * .285), p.r.uniform(.016, .032), "skin~%d" % p.r.choice((-4, 3)), 6)
    head(p)
    loin(p)
    return p


def head(p):
    skull = [(0, 1.33, -.215, .095, .092), (0, 1.40, -.250, .168, .132), (0, 1.49, -.232, .162, .146), (0, 1.59, -.192, .132, .130), (0, 1.66, -.160, .075, .082), (0, 1.685, -.150, .020, .024)]
    p.loft(spline(skull, 2), "skin~2", 14)
    p.tube([(-.130, 1.520, -.320), (-.070, 1.545, -.368), (0, 1.530, -.372), (.070, 1.545, -.368), (.130, 1.520, -.320)], [.022, .040, .032, .040, .022], "skin~-5", 7)  # one long brow
    p.ball((0, 1.462, -.382), .056, "skin~4", 10, (1.15, 1.0, 1.1))
    p.ball((0, 1.500, -.374), .030, "skin~2", 7)
    for s in (1, -1):
        p.ball((s * .026, 1.445, -.428), .014, "pupil", 5)
        p.ball((s * .066, 1.500, -.362), .028, "pupil", 8, (1.1, .9, .6))              # the sunk eyes, for the lights to sit in
        ear = [(s * .140, 1.505, -.190), (s * .240, 1.560, -.150), (s * .335, 1.595, -.118)]
        p.tube(ear, [.052, .036, .003], "skin~1", 7)
        p.tube([(s * .160, 1.512, -.218), (s * .240, 1.555, -.180), (s * .300, 1.578, -.150)], [.020, .014, .002], "blush~-6", 5)
    p.ball((0, 1.355, -.318), .112, "skin~-2", 10, (1.25, .7, .8))                      # the under-jaw, stuck out
    p.tube([(-.105, 1.405, -.335), (-.050, 1.388, -.382), (.050, 1.388, -.382), (.105, 1.405, -.335)], [.008, .016, .016, .008], "pupil", 6)
    for s in (1, -1):
        p.tube([(s * .072, 1.368, -.382), (s * .090, 1.420, -.408), (s * .082, 1.478, -.405)], [.022, .017, .002], "bone~2", 7)  # tusks
    for i in range(5):
        p.box((-.036 + i * .018, 1.384, -.392), (.011, .020, .010), "bone~-8")
    for i in range(16):  # a few bristles
        x, z = p.r.uniform(-.07, .07), p.r.uniform(-.22, -.08)
        spike(p, (x, 1.665 - abs(x) * .5, z), (x * 1.7, 1.750 + p.r.uniform(-.02, .03), z + .07), .007, "hair")


def loin(p):
    p.loft([(0, .70, -.01, .336, .288), (0, .79, -.02, .366, .322)], "leather~4", 18, caps=False)
    p.ball((0, .745, -.345), .040, "bone~-4", 8, (1, 1.1, .7))                          # someone's head on the buckle
    for s in (1, -1):
        p.ball((s * .016, .752, -.372), .010, "pupil", 4)
    for side, z, n in ((-1, -.290, 7), (1, .262, 7)):
        for i in range(n):
            x = -.21 + i * .07
            long = .30 + .07 * (i % 3) if side < 0 else .32
            a, b = (x - .040, .72, z), (x + .040, .72, z)
            c, d = (x + .030, .72 - long, z + side * .040), (x - .030, .72 - long + .05, z + side * .040)
            for off, slot in ((side * .008, "coat~%d" % (-3 * (i % 2))), (0.0, "coat~-10")):
                p.quad(*[(v[0], v[1], v[2] + off) for v in (a, b, c, d)], slot, (x, .55, z - (side if off else -side) * .4))


def troll_leg():
    p = part("trollleg", 243)
    p.loft(spline([(0, -.730, -.050, .112, .150), (0, -.580, .000, .105, .112), (0, -.420, -.030, .128, .132), (0, -.250, -.020, .148, .152), (0, .040, 0, .152, .166)], 2), "skin~-2", 14)
    p.ball((0, -.400, -.110), .075, "skin~-3", 8, (1.1, 1.0, .9))                       # the knee
    p.loft([(0, -.800, -.070, .138, .210), (0, -.730, -.050, .132, .188), (0, -.670, -.030, .098, .118)], "skin~-3", 16)
    for i in range(3):
        x = (i - 1) * .078
        p.ball((x, -.772, -.235), .048, "skin~-1", 7, (1, .85, 1.2))
        spike(p, (x, -.770, -.275), (x, -.795, -.335), .026, "bone~-10", 5)
    return p


def troll_arm():
    p = part("trollarm", 245)
    p.loft(spline([(0, -.600, 0, .082, .088), (0, -.420, .012, .128, .132), (0, -.285, .020, .093, .098), (0, -.110, 0, .138, .142), (0, .020, 0, .132, .136), (0, .105, 0, .070, .078)], 2), "skin", 14)
    p.ball((0, -.290, .070), .070, "skin~-3", 8)                                        # the elbow
    p.loft([(0, -.565, 0, .100, .106), (0, -.470, 0, .118, .122)], "leather", 16, caps=False)
    for i in range(5):
        a = math.radians(-160 + i * 35)
        p.ball((math.cos(a) * .118, -.517, math.sin(a) * .122), .016, "steel~-8", 5)
    p.ball((0, -.650, 0), .108, "skin~1", 12, (1.0, .95, 1.1))
    for i in range(4):  # fingers like roots, round the club
        x = (i - 1.5) * .050
        p.tube([(x, -.690, -.060), (x * 1.1, -.720, -.115), (x * 1.1, -.760, -.075), (x, -.745, -.010)], [.032, .029, .025, .016], "skin~-1", 6)
    p.tube([(-.095, -.640, -.030), (-.118, -.690, -.090), (-.060, -.730, -.100)], [.034, .028, .018], "skin~-1", 6)
    p.ball((-.02, .055, -.02), .085, "iris", 8, (1.2, .5, 1.1))
    return p


def pieces():
    return [wolf(), wolf_leg("wolffore", False), wolf_leg("wolfhind", True), wolf_tail(),
            spider(), spider_legs("spiderlegs0", 0), spider_legs("spiderlegs1", 1),
            skeleton(), skeleton_cap(), skeleton_leg(), skeleton_arm(),
            wraith(), wisp(), wraith_arm(),
            troll(), troll_leg(), troll_arm()]
