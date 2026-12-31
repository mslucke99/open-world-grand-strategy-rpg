"""Berta Pike, night watch. Six moving pieces on the joints the game already turns (Models._human and Carved):

    head     about the neck          body     about the ground under her feet
    leg      about the hip           arm_l/r  about the shoulder
    fore_l/r about the elbow, hand and all

Eyes and brows sit where Carved puts its lids and brows: EYE is (0.049, 0.172, -0.107) from the neck.
"""
import math

from kit import Part, add, sub, mul, lerp, norm, length

EYE = (0.049, 0.172, -0.107)

# The face: rings from under the jaw to the crown, each from the middle of the front round one side to the middle of the back.
FACE = {
    "jaw":    [(0, .022, -.094), (.022, .022, -.091), (.044, .030, -.080), (.068, .044, -.056), (.090, .068, -.020), (.088, .078, .022), (.072, .074, .062), (.040, .070, .084), (0, .068, .090)],
    "chin":   [(0, .045, -.113), (.024, .046, -.107), (.050, .052, -.092), (.081, .066, -.062), (.100, .088, -.019), (.100, .096, .026), (.084, .095, .070), (.047, .094, .097), (0, .094, .104)],
    "under":  [(0, .060, -.106), (.018, .061, -.107), (.044, .065, -.096), (.084, .080, -.068), (.107, .105, -.016), (.106, .112, .030), (.090, .112, .076), (.050, .112, .104), (0, .112, .112)],
    "lower":  [(0, .069, -.119), (.016, .070, -.116), (.034, .077, -.104), (.090, .094, -.070), (.111, .122, -.014), (.110, .128, .032), (.094, .128, .080), (.052, .128, .108), (0, .128, .117)],
    "mouth":  [(0, .079, -.111), (.017, .079, -.111), (.034, .080, -.102), (.092, .100, -.071), (.113, .130, -.012), (.112, .138, .034), (.096, .138, .082), (.054, .138, .111), (0, .138, .120)],
    "upper":  [(0, .090, -.121), (.013, .092, -.119), (.036, .088, -.103), (.092, .108, -.073), (.114, .140, -.010), (.114, .148, .036), (.098, .148, .084), (.056, .148, .113), (0, .148, .123)],
    "lip":    [(0, .103, -.113), (.017, .106, -.113), (.041, .102, -.101), (.091, .114, -.075), (.115, .150, -.009), (.115, .156, .037), (.099, .157, .085), (.056, .157, .115), (0, .157, .125)],
    "tip":    [(0, .119, -.146), (.019, .116, -.121), (.045, .119, -.103), (.088, .123, -.078), (.116, .162, -.008), (.116, .168, .038), (.100, .169, .086), (.057, .169, .116), (0, .169, .127)],
    "nose":   [(0, .147, -.131), (.013, .144, -.113), (.048, .146, -.100), (.086, .144, -.080), (.117, .178, -.007), (.117, .182, .039), (.101, .182, .086), (.058, .182, .117), (0, .182, .128)],
    "below":  [(0, .163, -.120), (.015, .161, -.105), (.049, .158, -.103), (.083, .162, -.090), (.117, .192, -.007), (.118, .195, .039), (.102, .195, .086), (.058, .195, .117), (0, .195, .128)],
    "above":  [(0, .186, -.112), (.017, .186, -.106), (.050, .187, -.106), (.084, .184, -.093), (.117, .208, -.006), (.118, .210, .039), (.102, .210, .085), (.058, .210, .116), (0, .210, .127)],
    "brow":   [(0, .202, -.118), (.022, .205, -.120), (.054, .208, -.117), (.089, .200, -.095), (.117, .224, -.006), (.117, .226, .037), (.101, .226, .082), (.057, .226, .112), (0, .226, .123)],
    "fore":   [(0, .248, -.112), (.030, .248, -.111), (.064, .247, -.100), (.094, .244, -.075), (.111, .255, -.004), (.110, .256, .036), (.095, .256, .077), (.054, .256, .104), (0, .256, .114)],
    "high":   [(0, .296, -.087), (.024, .296, -.085), (.050, .295, -.074), (.072, .294, -.052), (.088, .294, -.002), (.087, .294, .030), (.075, .294, .058), (.042, .294, .079), (0, .294, .086)],
    "crown":  [(0, .324, -.045), (.014, .324, -.043), (.028, .324, -.036), (.040, .323, -.024), (.050, .323, .002), (.048, .323, .020), (.040, .323, .036), (.022, .323, .047), (0, .323, .050)],
}
RINGS = list(FACE)

# one more column across the cheek, a little proud: without it the faces there are long splinters that catch the light
for _ring in FACE.values():
    _a, _b = _ring[2], _ring[3]
    _ring.insert(3, ((_a[0] + _b[0]) / 2, (_a[1] + _b[1]) / 2, (_a[2] + _b[2]) / 2 - 0.0055))


def _inside(p):
    return (0.0, min(max(p[1], 0.12), 0.22), 0.006)


def _mid(*ps):
    return mul((sum(p[0] for p in ps), sum(p[1] for p in ps), sum(p[2] for p in ps)), 1.0 / len(ps))


def head():
    p = Part("head", seed=21)
    p.soft = {"skin", "blush", "lip"}
    for s in (1, -1):
        row = {name: [(x * s, y, z) for x, y, z in FACE[name]] for name in RINGS}
        for i in range(1, len(RINGS)):
            lo, hi = RINGS[i - 1], RINGS[i]
            for j in range(9):
                slot = "skin"
                if hi in ("mouth", "upper") and j < 2:
                    slot = "lip~0"
                elif hi == "upper" and j == 2:
                    slot = "skin~-1"
                elif hi == "above" and j in (1, 2, 3):
                    slot = "skin~-2"   # the socket the eye sits in
                elif hi == "nose" and j == 3:
                    slot = "blush~0"
                elif hi == "lower" and j < 2:
                    slot = "lip~1"
                a, b, c, d = row[lo][j], row[lo][j + 1], row[hi][j + 1], row[hi][j]
                p.quad(a, b, c, d, slot, _inside(_mid(a, b, c, d)))
        for j in range(9):
            p.tri(row["crown"][j], row["crown"][j + 1], (0, .338, .004), "skin", (0, .2, 0))
            p.tri(row["jaw"][j], row["jaw"][j + 1], (0, .055, .0), "skin~-2", (0, .2, 0))
    for s in (1, -1):
        eye(p, s)
        ear = [(.112 * s, .128, .008), (.124 * s, .140, .022), (.126 * s, .178, .026), (.119 * s, .194, .010), (.114 * s, .176, -.008), (.112 * s, .146, -.008)]
        p.fan(ear, (.130 * s, .162, .008), "skin~-2", (0, .16, 0))
        p.fan(ear, (.121 * s, .160, .008), "skin~-4", (.2 * s, .16, 0))
    p.tube([(-.034, .080, -.1038), (-.018, .0796, -.1122), (0, .0788, -.1126), (.018, .0796, -.1122), (.034, .080, -.1038)], [.0012, .0022, .0024, .0022, .0012], "lip~-12", 4)
    for s in (1, -1):
        p.ball((.0085 * s, .1085, -.1188), .0030, "lip~-8", 4)
    hair(p)
    braid(p)
    kettle(p)
    return p


def eye(p, s):
    x, y, z = EYE[0] * s, EYE[1], EYE[2]
    front = lambda pts, depth, slot: p.fan([(x + a, y + b, z - depth + 0.0025) for a, b in pts], (x, y, z - depth), slot, (x, y, z + 0.1))
    front([(-.023, 0), (-.012, .0105), (.010, .0110), (.023, .001), (.012, -.0095), (-.011, -.0100)], .0035, "white")
    ix = x - s * .002
    ring = lambda r, d, slot: p.fan([(ix + math.cos(math.tau * k / 8) * r, y + math.sin(math.tau * k / 8) * r, z - d) for k in range(8)], (ix, y, z - d - .0004), slot, (ix, y, z + 0.1))
    ring(.0102, .0048, "iris")
    ring(.0052, .0058, "pupil")
    p.fan([(ix + .0030 + a, y + .0038 + b, z - .0068) for a, b in ((-.0022, 0), (0, .0022), (.0022, 0), (0, -.0022))], (ix + .0030, y + .0038, z - .0069), "glint", (ix, y, z + 0.1))
    p.tube([(x - .025 * s, y + .006, z - .002), (x - .010 * s, y + .0125, z - .006), (x + .012 * s, y + .0128, z - .006), (x + .027 * s, y + .005, z + .002)], [.0022, .0030, .0032, .0014], "hair~-4", 4)
    p.tube([(x - .019 * s, y - .009, z - .002), (x, y - .0125, z - .0035), (x + .019 * s, y - .008, z - .001)], .0016, "skin~-5", 4, caps=False)


def hair(p):
    centre = (0.0, 0.19, 0.0)
    lift = lambda q, by: add(q, mul(norm(sub(q, centre)), by))
    for s in (1, -1):
        row = {name: [(x * s, y, z) for x, y, z in FACE[name]] for name in RINGS}
        for i in range(1, len(RINGS)):
            lo, hi = RINGS[i - 1], RINGS[i]
            for j in range(9):
                behind = j >= 6 and i >= 4                 # the back of the head, from the nape up
                above = j == 5 and i >= 10                 # over the ear
                top = i >= 14 or (i == 13 and j >= 3)      # under the hat, down to a hairline
                if not (behind or above or top):
                    continue
                a, b, c, d = (lift(row[lo][j], .011), lift(row[lo][j + 1], .012), lift(row[hi][j + 1], .012), lift(row[hi][j], .011))
                p.quad(a, b, c, d, "hair~%d" % ((j + i) % 3 - 1), _inside(_mid(a, b, c, d)))
        for j in range(9):
            p.tri(lift(row["crown"][j], .012), lift(row["crown"][j + 1], .012), (0, .352, .004), "hair", (0, .2, 0))
        # the two that never stay in
        p.tube([(.090 * s, .258, -.092), (.113 * s, .212, -.066), (.120 * s, .150, -.048), (.112 * s, .100, -.052), (.104 * s, .072, -.064)], [.010, .011, .0085, .0060, .0015], "hair~1", 5)
        p.tube([(.060 * s, .262, -.106), (.098 * s, .236, -.090), (.114 * s, .190, -.060)], [.008, .0085, .004], "hair~-1", 5)
    # pushed back off the forehead
    p.tube([(-.075, .252, -.098), (-.025, .266, -.114), (.040, .262, -.110), (.092, .244, -.084)], [.008, .014, .013, .006], "hair~1", 6)


def braid(p):
    path = [(0, .122, .126), (0, .084, .144), (0, .046, .153), (0, .008, .159), (0, -.031, .171), (0, -.070, .186), (0, -.110, .201), (0, -.150, .214),
            (0, -.190, .224), (0, -.230, .231), (0, -.268, .236)]
    for i, q in enumerate(path):
        side = .012 if i % 2 else -.012
        k = 1.0 - i * 0.043
        p.ball(add(q, (side, 0, 0)), .036 * k, "hair~%d" % (2 if i % 2 else -1), 6, (1.0, 1.25, 0.70))
    p.tube([(0, -.292, .240), (0, -.318, .242)], [.020, .019], "trim", 7)
    p.tube([(0, -.318, .242), (0, -.352, .245), (0, -.382, .244)], [.017, .021, .003], "hair", 7)


def kettle(p):
    """The watch's hat: an iron kettle with a brim to keep off rain, and whatever is thrown."""
    n, z0 = 18, 0.004

    def ring(r, y, tip=0.0):
        return [(math.cos(math.tau * k / n) * r, y - math.sin(math.tau * k / n) * tip, z0 + math.sin(math.tau * k / n) * r * 0.96) for k in range(n)]

    def band(a, b, slot, inside):
        for k in range(n):
            m = (k + 1) % n
            p.quad(a[k], a[m], b[m], b[k], slot, inside)

    # tipped back a little, so that her face is not in its shadow
    under_in, under_out = ring(.130, .258, .006), ring(.214, .230, .018)
    top_out, top_in = ring(.216, .240, .018), ring(.137, .268, .008)
    band(under_in, under_out, "steel~-6", (0, .40, 0))
    band(under_out, top_out, "steel~4", (0, .24, 0))
    band(top_out, top_in, "steel", (0, .05, 0))
    domes = [ring(.137, .268, .008), ring(.133, .305, .004), ring(.116, .339), ring(.083, .364), ring(.042, .378)]
    for i in range(1, len(domes)):
        band(domes[i - 1], domes[i], "steel~%d" % (i % 2), (0, .28, 0))
    p.fan(domes[-1], (0, .382, z0), "steel~1", (0, .3, 0))
    band(ring(.1405, .270, .008), ring(.1395, .290, .007), "leather", (0, .28, 0))
    for k in range(0, n, 3):
        a = math.tau * (k + 0.5) / n
        p.ball((math.cos(a) * .141, .281 - math.sin(a) * .0075, z0 + math.sin(a) * .136), .0062, "brass", 4)
    p.tube([(0, .292, -.134), (0, .348, -.104), (0, .381, -.042), (0, .386, .012), (0, .376, .062), (0, .338, .118), (0, .290, .139)], .0075, "steel~5", 5)
    for s in (1, -1):
        p.tube([(.117 * s, .236, .000), (.120 * s, .136, -.002), (.100 * s, .062, -.040), (.050 * s, .026, -.088), (0, .014, -.096)], .0048, "leather~1", 5, caps=False)


# ---------------------------------------------------------------- the rest of her

def body():
    p = Part("body", seed=31)
    skin = [(0, 1.43, 0, .080, .078), (0, 1.57, -.008, .086, .078)]
    p.loft(skin, "skin~-1", 10, caps=False)
    torso = [(0, .93, 0, .190, .148), (0, 1.05, 0, .198, .156), (0, 1.18, -.006, .232, .178), (0, 1.28, -.010, .258, .190),
             (0, 1.37, 0, .266, .170), (0, 1.44, .008, .228, .136), (0, 1.49, .008, .132, .108), (0, 1.515, .006, .098, .092)]
    p.loft(torso, "coat", 14, phase=0.5, rough=0.012)
    collar = [(0, 1.488, .004, .112, .104), (0, 1.545, .004, .100, .094)]
    _band(p, collar, "coat~2", 14, gap=1, double=True)
    p.box((.058, 1.522, -.080), (.040, .030, .008), "coat~-4", (0, -.62, .12))         # where Joan has mended it
    for dx in (-.014, 0, .014):
        p.box((.058 + dx * .8, 1.537, -.084 + dx * .55), (.003, .012, .003), "linen", (0, -.62, .3))
    # a scarf inside the collar, its ends tucked down the front
    p.loft([(0, 1.478, -.004, .118, .112), (0, 1.505, -.006, .112, .106), (0, 1.522, -.004, .094, .090)], "trim~-8", 12, rough=0.05, caps=False)
    p.ball((.004, 1.468, -.124), .028, "trim~-10", 6, (1.2, 0.85, 0.7))
    # the coat below the belt, open at the front to walk in
    skirt = [(0, .43, .012, .292, .236), (0, .56, .008, .268, .215), (0, .72, 0, .240, .192), (0, .87, 0, .208, .166), (0, .95, 0, .192, .152)]
    _band(p, skirt, "coat", 16, gap=1, double=True, rough=0.020)
    _band(p, [(0, .425, .012, .296, .240), (0, .475, .011, .288, .232)], "coat~-4", 16, gap=1, double=True)
    p.loft([(0, .46, .012, .236, .188), (0, .72, 0, .212, .166), (0, .90, 0, .180, .140)], "hose~-2", 12)   # what the split shows
    # down the front
    p.tube([(0, 1.475, -.128), (0, 1.36, -.172), (0, 1.27, -.199), (0, 1.17, -.184), (0, 1.06, -.160), (0, .955, -.153)], .013, "coat~-5", 4)
    for y, z in ((1.340, -.188), (1.245, -.206), (1.150, -.190), (1.055, -.171)):
        p.tube([(-.040, y, z + .007), (.040, y, z + .007)], .0085, "brass~-2", 6)
        p.ball((-.040, y, z + .006), .012, "leather", 5)
        p.ball((.040, y, z + .006), .012, "leather", 5)
    # belt, buckle and what hangs from it
    p.loft([(0, .872, 0, .214, .172), (0, .948, 0, .202, .162)], "leather", 16, phase=0.5, caps=False)
    for x, y, w, h in ((0, .937, .076, .012), (0, .883, .076, .012), (-.033, .910, .012, .050), (.033, .910, .012, .050), (0, .910, .010, .050)):
        p.box((x, y, -.176), (w, h, .014), "brass", chamfer=.003)
    p.box((.205, .815, .022), (.070, .135, .130), "leather~2", (0, 0, .10), chamfer=.018)
    p.box((.228, .860, .022), (.040, .052, .138), "leather~-2", (0, 0, .10), chamfer=.012)
    p.ball((.251, .845, .022), .011, "brass", 5)
    # a horn for waking everybody, on a strap across her
    p.tube([(-.150, 1.452, -.098), (-.075, 1.330, -.192), (.010, 1.205, -.202), (.085, 1.080, -.176), (.158, .975, -.142), (.210, .900, -.110)], .011, "leather~-1", 5)
    p.tube([(.200, .905, -.118), (.232, .842, -.140), (.246, .775, -.128), (.246, .715, -.092), (.236, .672, -.048)], [.014, .022, .030, .038, .046], "linen~-4", 9)
    p.tube([(.236, .678, -.056), (.233, .662, -.034)], .052, "brass", 9)
    p.tube([(.224, .862, -.135), (.232, .842, -.140)], .028, "brass~-3", 9)
    # over the shoulders, and down the back
    p.loft([(0, 1.395, .010, .288, .188), (0, 1.455, .012, .240, .160), (0, 1.500, .010, .136, .116)], "cloak", 16, phase=0.5, rough=0.02, caps=False)
    _band(p, [(0, 1.385, .010, .294, .192), (0, 1.405, .010, .290, .190)], "cloak~-5", 16, gap=0, double=True)
    back = [(0, .50, .050, .300, .250), (0, .80, .040, .272, .228), (0, 1.10, .024, .262, .204), (0, 1.36, .014, .274, .184), (0, 1.43, .012, .250, .165)]
    _arc(p, back, "cloak", 10, 22.0, 158.0)
    _arc(p, [(0, .495, .052, .305, .255), (0, .545, .050, .300, .250)], "cloak~-5", 10, 22.0, 158.0)
    for s in (1, -1):
        p.ball((.150 * s, 1.425, -.140), .022, "brass", 6, (1.0, 1.0, 0.5))
    p.tube([(-.150, 1.425, -.148), (-.072, 1.392, -.178), (0, 1.383, -.188), (.072, 1.392, -.178), (.150, 1.425, -.148)], .0048, "brass~-3", 5)
    return p


def _ring(row, a):
    x, y, z, rx, rz = row
    return (x + math.cos(a) * rx, y, z + math.sin(a) * rz)


def _both(p, a, b, c, d, slot, inside):
    """Seen from outside, and from inside in the shade."""
    p.quad(a, b, c, d, slot, inside)
    far = add(inside, mul(sub(_mid(a, b, c, d), inside), 3.0))
    p.quad(a, b, c, d, "%s~-7" % slot.split("~")[0], far)


def _band(p, rows, slot, sides, gap=0, double=False, rough=0.0):
    """A tube open at both ends; `gap` leaves out that many faces at the front (which is -z, three quarters round)."""
    rows = [(r[0], r[1], r[2], r[3], r[4]) for r in rows]
    wob = [1.0 + p.r.uniform(-rough, rough) for _ in range(sides)]
    open_at = [(sides * 3 // 4 - gap + i) % sides for i in range(gap * 2)] if gap else []
    for j in range(1, len(rows)):
        mid = lerp(rows[j - 1][:3], rows[j][:3], 0.5)
        for i in range(sides):
            if i in open_at:
                continue
            k = (i + 1) % sides
            def at(row, n): return _ring((row[0], row[1], row[2], row[3] * wob[n], row[4] * wob[n]), math.tau * n / sides)
            q = (at(rows[j - 1], i), at(rows[j - 1], k), at(rows[j], k), at(rows[j], i))
            if double:
                _both(p, *q, slot, mid)
            else:
                p.quad(*q, slot, mid)


def _arc(p, rows, slot, parts, a0, a1):
    """Part of a tube, between two angles in degrees. 90 is straight back."""
    for j in range(1, len(rows)):
        mid = lerp(rows[j - 1][:3], rows[j][:3], 0.5)
        for i in range(parts):
            t0, t1 = math.radians(a0 + (a1 - a0) * i / parts), math.radians(a0 + (a1 - a0) * (i + 1) / parts)
            fold = lambda i_: 1.0 + (0.045 if i_ % 2 else -0.020)
            def at(row, t, n): return _ring((row[0], row[1], row[2], row[3] * fold(n), row[4] * fold(n)), t)
            _both(p, at(rows[j - 1], t0, i), at(rows[j - 1], t1, i + 1), at(rows[j], t1, i + 1), at(rows[j], t0, i), slot, mid)


def leg():
    p = Part("leg", seed=41)
    p.loft([(0, -.440, .000, .074, .078), (0, -.300, -.008, .082, .084), (0, -.100, 0, .100, .102), (0, .060, 0, .100, .102)], "hose", 10)
    p.loft([(0, -.740, -.004, .062, .072), (0, -.640, -.004, .066, .070), (0, -.520, 0, .086, .090), (0, -.420, -.004, .082, .086)], "leather~2", 10, caps=False)
    p.loft([(0, -.430, -.004, .090, .094), (0, -.385, -.004, .098, .102)], "leather~5", 10, phase=0.5)          # turned down at the top
    p.loft([(0, -.800, -.042, .084, .142), (0, -.760, -.040, .082, .138), (0, -.722, -.018, .064, .090), (0, -.690, -.004, .062, .070)], "leather~1", 10)
    p.loft([(0, -.801, -.042, .088, .147), (0, -.782, -.042, .088, .147)], "leather~-4", 10)
    p.loft([(0, -.545, -.001, .087, .092), (0, -.512, -.001, .090, .094)], "leather~-3", 10, caps=False)
    p.box((0, -.528, -.094), (.030, .030, .010), "brass", chamfer=.003)
    return p


def arm():
    """The left one: the body is on its +x side."""
    p = Part("arm_l", seed=43)
    p.loft([(0, -.315, 0, .052, .056), (0, -.190, 0, .060, .062), (0, -.050, 0, .073, .076), (.012, .025, 0, .070, .072), (.034, .060, 0, .036, .040)], "coat", 10, rough=0.02)
    p.loft([(0, -.262, 0, .059, .063), (0, -.228, 0, .060, .064)], "coat~-4", 10, caps=False)
    return p


def fore():
    p = Part("fore_l", seed=47)
    p.ball((0, 0, 0), .054, "coat~-2", 8)
    p.loft([(0, -.190, -.004, .047, .048), (0, -.090, -.005, .060, .062), (0, 0, 0, .054, .056)], "coat", 10, rough=0.02)
    p.loft([(0, -.245, -.004, .040, .046), (0, -.150, -.005, .058, .060)], "leather~3", 10, caps=False)         # a bracer
    for y in (-.172, -.200, -.228):
        r = .058 + (y + .150) * .19
        p.tube([(-r * .9, y, -.016), (-r, y - .012, .004), (-r * .9, y, .024)], .0036, "leather~-4", 4)
    p.loft([(0, -.262, -.006, .022, .031), (0, -.238, -.004, .028, .038)], "skin~-1", 8, caps=False)
    p.box((-.002, -.290, -.006), (.034, .066, .072), "skin", (.04, 0, 0), chamfer=.013)
    for i, z in enumerate((-.031, -.012, .007, .025)):
        short = (.006, 0, .002, .014)[i]
        p.tube([(-.004, -.316, z), (.002, -.346 + short * .5, z), (.014, -.365 + short, z + .002), (.026, -.364 + short, z + .003)], [.0100, .0092, .0084, .0062], "skin~%d" % (i % 2), 5)
    p.tube([(.006, -.268, -.034), (.022, -.294, -.050), (.030, -.322, -.050), (.032, -.338, -.046)], [.0135, .0115, .0095, .0065], "skin~1", 5)
    return p


def pieces():
    a, f = arm(), fore()
    return [head(), body(), leg(), a, f, a.mirrored("arm_r"), f.mirrored("fore_r")]


# where each piece hangs when she is put together
JOINTS = {"head": (0, 1.47, 0), "body": (0, 0, 0), "leg": (-.135, .80, 0), "arm_l": (-.304, 1.403, 0), "fore_l": (-.304, 1.103, 0),
          "arm_r": (.304, 1.403, 0), "fore_r": (.304, 1.103, 0)}
