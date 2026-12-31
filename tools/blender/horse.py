"""The horse, on the joints the game already gallops (Models._horse and pose_horse). Written to assets/parts/fine/horse.glb
only: Light graphics go on drawing it in code. Sizes are the code drawing's, so a rider sits where they sat.

    body              about the ground under it, facing -z; saddle and bridle are on it
    war, bags         what a war horse or a working one carries, about the same place
    blaze, chanfron   on the face
    fore, hind        a leg about its hip
    tail              about its root

Slots: coat is the horse, hair its mane and tail, hose the foot of its legs, trim the rider's colour.
"""
import math

from kit import Part, add, sub, mul, norm, spline

TAU = math.tau
SOFT = {"coat", "hair", "hose", "trim", "leather", "linen", "steel", "brass"}


def part(name, seed=1):
    p = Part(name, seed=seed)
    p.fine = False
    p.soft = set(SOFT)
    return p


def sweep(p, rows, slot, sides=12, caps=True, at=(0, 0, 0), cuts=2):
    """A body along a path in the y-z plane. rows: (y, z, half across, half through); `through` lies across the path.
    slot may be a function of the angle (0 to one side, 90 degrees over the top or front) for a shaded belly or back."""
    fine = spline(rows, cuts) if len(rows) > 2 and cuts > 1 else rows
    rings, centres = [], []
    for i, (y, z, w, d) in enumerate(fine):
        a, b = fine[max(i - 1, 0)], fine[min(i + 1, len(fine) - 1)]
        ahead = norm((0, b[0] - a[0], b[1] - a[1]))
        out = (0, -ahead[2], ahead[1])
        if out[1] < 0 or (abs(out[1]) < 1e-6 and out[2] > 0):
            out = mul(out, -1)  # keep the same side up all the way along, or the rings twist
        centre = add(at, (0, y, z))
        rings.append([add(centre, add((math.cos(TAU * k / sides) * w, 0, 0), mul(out, math.sin(TAU * k / sides) * d))) for k in range(sides)])
        centres.append(centre)
    name = slot if callable(slot) else (lambda angle: slot)
    for j in range(1, len(rings)):
        mid = mul(add(centres[j - 1], centres[j]), 0.5)
        for k in range(sides):
            m = (k + 1) % sides
            p.quad(rings[j - 1][k], rings[j - 1][m], rings[j][m], rings[j][k], name(360.0 * (k + 0.5) / sides), mid)
    if caps:
        for j, other in ((0, 1), (-1, -2)):
            p.fan(rings[j], centres[j], name(0), add(centres[j], mul(sub(centres[other], centres[j]), 0.2)))


def both(p, a, b, c, d, slot, inside, lining="-7"):
    """Cloth: seen from outside, and in the shade from in."""
    p.quad(a, b, c, d, slot, inside)
    mid = mul(add(add(a, b), add(c, d)), 0.25)
    back = [add(q, mul(norm(sub(inside, q)), 0.005)) for q in (a, b, c, d)]
    p.quad(*back, "%s~%s" % (slot.split("~")[0], lining), add(inside, mul(sub(mid, inside), 3.0)))


# the barrel of it, rump to chest: (z, y, half across, half up)
BARREL = [(.93, 1.29, .16, .20), (.80, 1.29, .28, .33), (.56, 1.27, .33, .385), (.24, 1.23, .315, .375), (-.10, 1.22, .345, .40), (-.48, 1.19, .365, .43), (-.78, 1.21, .32, .375), (-.94, 1.24, .235, .275), (-1.02, 1.27, .13, .16)]


def hide(z):
    """Half across, middle and half up of the barrel at z."""
    for (z0, y0, w0, h0), (z1, y1, w1, h1) in zip(BARREL, BARREL[1:]):
        if z >= z1:
            t = (z0 - z) / (z0 - z1)
            return (w0 + (w1 - w0) * t, y0 + (y1 - y0) * t, h0 + (h1 - h0) * t)
    return (BARREL[-1][2], BARREL[-1][1], BARREL[-1][3])


def on_back(z, deg, out=0.0):
    """A point on the barrel, `deg` from the flank up over the top (90) to the other flank."""
    w, y, h = hide(z)
    a = math.radians(deg)
    return (math.cos(a) * (w + out), y + math.sin(a) * (h + out), z)


def bulge(z):
    """How far the muscle over the legs stands out past the barrel: cloth has to go round it."""
    return .088 * max(0.0, 1 - ((z - .60) / .34) ** 2) + .036 * max(0.0, 1 - ((z + .62) / .28) ** 2)


def body():
    p = part("body", 81)
    belly = lambda a: "coat~-3" if 225 < a < 315 else "coat~1" if 45 < a < 135 else "coat"
    sweep(p, [(y, z, w, h) for z, y, w, h in BARREL], belly, 16)
    for s in (1, -1):  # the muscle over each leg
        p.ball((s * .185, 1.235, -.62), .205, "coat", 10, (0.95, 1.35, 1.15))
        p.ball((s * .185, 1.285, .60), .255, "coat", 10, (0.92, 1.18, 1.18))
    neck = [(1.12, -.60, .215, .30), (1.42, -.70, .205, .305), (1.72, -.83, .155, .255), (2.02, -.98, .122, .19), (2.24, -1.10, .108, .135)]
    sweep(p, neck, "coat~1", 14, caps=False)
    head(p)
    mane(p)
    saddle(p)
    bridle(p)
    return p


# the head, poll to muzzle: (y, z, half across, half through)
HEAD = [(2.30, -1.085, .098, .098), (2.30, -1.17, .140, .150), (2.21, -1.27, .140, .166), (2.10, -1.37, .100, .124), (2.01, -1.455, .086, .100), (1.945, -1.515, .097, .100), (1.91, -1.545, .070, .072)]


def head(p):
    sweep(p, HEAD, "coat", 14)
    p.loft([(0, 1.905, -1.545, .070, .060), (0, 1.945, -1.525, .100, .102), (0, 1.995, -1.480, .093, .095)], "coat~-7", 12)  # the soft end of its nose
    p.tube([(-.062, 1.905, -1.575), (0, 1.892, -1.600), (.062, 1.905, -1.575)], .007, "coat~-12", 4)
    for s in (1, -1):
        p.ball((s * .074, 1.955, -1.590), .024, "coat~-14", 6, (0.8, 1.15, 0.9))
        p.ball((s * .128, 2.225, -1.285), .030, "pupil", 8, (0.8, 1.0, 1.15))
        p.ball((s * .146, 2.234, -1.296), .007, "glint", 4)
        p.tube([(s * .118, 2.268, -1.262), (s * .142, 2.262, -1.290), (s * .128, 2.245, -1.325)], [.012, .016, .008], "coat~-2", 5)  # the lid
        ear = [(s * .072, 2.385, -1.140), (s * .098, 2.470, -1.108), (s * .112, 2.555, -1.092)]
        p.tube(ear, [.052, .040, .004], "coat", 7)
        p.tube([(s * .078, 2.400, -1.176), (s * .100, 2.470, -1.138), (s * .108, 2.525, -1.108)], [.022, .018, .003], "coat~-10", 4)
        p.ball((s * .092, 2.155, -1.215), .078, "coat", 10, (0.55, 1.0, 1.15))  # the round of the jaw


def mane(p):
    crest = [(1.55, -.40), (1.72, -.52), (1.94, -.70), (2.16, -.90), (2.32, -1.02), (2.40, -1.13)]
    sweep(p, [(y, z, .045, .085) for y, z in crest], "hair", 8)
    fine = spline([(y, z) for y, z in crest], 3)
    for i, (y, z) in enumerate(fine):
        s = -1 if i % 4 == 3 else 1  # it falls to the near side, mostly
        r = p.r.uniform(0.8, 1.15)
        p.tube([(0, y + .050, z + .020), (s * .130 * r, y - .045 * r, z + .055), (s * .175 * r, y - .200 * r, z + .060)], [.030, .024, .004], "hair~%d" % [0, 1, -1][i % 3], 5)
    for i in range(5):  # the forelock
        x = (i - 2) * .030
        p.tube([(x * .5, 2.425, -1.105), (x, 2.405, -1.215), (x * 1.5, 2.300 - .022 * (i % 2), -1.335 - .006 * i)], [.022, .020, .003], "hair~%d" % [1, 0, -1][i % 3], 5)


def seat_top(z):
    w, y, h = hide(z)
    return y + h


def saddle(p):
    # a cloth under it
    zs = [-.36, -.18, .02, .22, .44]
    degs = [-8 + i * (196 / 14) for i in range(15)]
    for z0, z1 in zip(zs, zs[1:]):
        for a0, a1 in zip(degs, degs[1:]):
            slot = "trim~-6" if 0 < a0 and a1 < 180 else "trim~3"
            p.quad(on_back(z0, a0, .022 + bulge(z0)), on_back(z0, a1, .022 + bulge(z0)), on_back(z1, a1, .022 + bulge(z1)), on_back(z1, a0, .022 + bulge(z1)), slot, (0, 1.22, (z0 + z1) / 2))
    for z in (zs[0], zs[-1]):
        p.tube([on_back(z, a, .026 + bulge(z)) for a in degs], .012, "trim~4", 4)
    top = seat_top(.05)
    sweep(p, [(top + .070, -.22, .090, .030), (top + .045, -.12, .165, .045), (top + .030, .04, .200, .050), (top + .050, .20, .195, .052), (top + .095, .31, .170, .045)], "leather", 14)
    p.tube([(-.12, top + .06, -.215), (0, top + .165, -.232), (.12, top + .06, -.215)], [.030, .044, .030], "leather~2", 8)  # the pommel
    p.tube([(-.17, top + .06, .31), (-.09, top + .175, .335), (.09, top + .175, .335), (.17, top + .06, .31)], [.030, .048, .048, .030], "leather~2", 8)  # the cantle
    for s in (1, -1):
        flap = lambda z, a: (s * on_back(z, a, .040)[0], on_back(z, a, .040)[1], z)
        for (z0, z1, low0, low1) in ((-.20, -.02, 14, 4), (-.02, .18, 4, 16)):
            for k in range(3):  # bent round its side, a panel at a time
                top0, top1 = 62 + (low0 - 62) * k / 3, 62 + (low1 - 62) * k / 3
                next0, next1 = 62 + (low0 - 62) * (k + 1) / 3, 62 + (low1 - 62) * (k + 1) / 3
                both(p, flap(z0, top0), flap(z1, top1), flap(z1, next1), flap(z0, next0), "leather~1", (0, 1.25, (z0 + z1) / 2))
        # the stirrup on its leather
        w, y, h = hide(.02)
        x = s * (w + .055)
        p.tube([(s * on_back(.0, 45, .05)[0], on_back(.0, 45, .05)[1], .00), (x, 1.30, .015), (x + s * .012, 1.02, .02)], [.014, .014, .014], "leather~-3", 4)
        at = x + s * .012
        p.tube([(at, 1.025, .02), (at, .985, -.052), (at, .900, -.062), (at, .875, .02), (at, .900, .102), (at, .985, .092), (at, 1.025, .02)], .013, "steel~-4", 5)
        p.box((at, .872, .02), (.052, .016, .150), "steel~-6", chamfer=.004)
    p.tube([on_back(-.14, a, .030) for a in range(150, 391, 20)], .022, "leather~-5", 4)  # the girth
    p.tube([on_back(-.82, a, .028) for a in range(-60, 241, 20)], .020, "leather~-2", 4)   # the breast strap
    w, y, h = hide(-.92)
    p.ball((0, y - .06, -1.035), .046, "brass", 8, (1, 1, .45))


def bridle(p):
    def ring(z, y, w, d, slot, r=.012):  # a strap right round the head
        a = math.radians(48)
        p.tube([(math.cos(TAU * k / 16) * w, y + math.sin(TAU * k / 16) * d * math.cos(a), z - math.sin(TAU * k / 16) * d * math.sin(a)) for k in range(17)], r, slot, 4, caps=False)

    ring(-1.425, 2.040, .096, .114, "leather~-2", .013)     # noseband
    ring(-1.190, 2.292, .146, .160, "leather~-2", .011)     # browband and throatlatch
    for s in (1, -1):
        p.tube([(s * .138, 2.355, -1.170), (s * .148, 2.190, -1.310), (s * .112, 2.040, -1.450), (s * .108, 1.985, -1.497)], .011, "leather", 4)
        p.tube([(s * .112 + math.cos(TAU * k / 10) * 0, 1.975 + math.sin(TAU * k / 10) * .040, -1.505 + math.cos(TAU * k / 10) * .040) for k in range(11)], .008, "brass", 4, caps=False)
        p.ball((s * .150, 2.355, -1.170), .020, "brass", 6, (0.5, 1, 1))
        p.tube([(s * .122, 1.975, -1.505), (s * .205, 1.80, -1.22), (s * .245, 1.79, -.90), (s * .215, 1.80, -.56), (s * .045, seat_top(.05) + .150, -.235)], .010, "leather~1", 4)  # the rein, back to the pommel


def war():
    """A war horse's cloth and steel."""
    p = part("war", 83)
    zs = [-.72, -.60, -.44, -.28, -.08, .14, .32, .46, .60, .72, .82]
    for s in (1, -1):
        for z0, z1 in zip(zs, zs[1:]):
            # under the saddle it starts lower; the rows below are shared, or the panels part
            drop = [40 if z0 >= -.36 and z1 <= .24 else 78, 36, -4]

            def at(z, deg, k):
                if k < 3:
                    q = on_back(z, deg, .034 + bulge(z))
                    return (s * q[0], q[1], q[2])
                w, y, h = hide(z)
                return (s * (w + .070 + bulge(z)), .80 + .035 * math.sin(z * 19), z)

            rows = [(drop[0], 0), (drop[1], 1), (drop[2], 2), (0, 3)]
            for (d0, k0), (d1, k1) in zip(rows, rows[1:]):
                slot = "trim~-5" if (int((z0 + 2) * 5) % 2) else "trim~-2"
                both(p, at(z0, d0, k0), at(z1, d0, k0), at(z1, d1, k1), at(z0, d1, k1), slot, (0, 1.2, (z0 + z1) / 2))
        p.tube([(s * (hide(z)[0] + .074 + bulge(z)), .815 + .035 * math.sin(z * 19), z) for z in zs], .015, "brass~-3", 4)
        for z in (-.50, .38):
            p.ball((s * (hide(z)[0] + .060 + bulge(z)), 1.12, z), .040, "brass", 8, (0.45, 1, 1))
    for z in (-.72, .82):  # closed behind and before
        for a0, a1 in zip(range(0, 180, 20), range(20, 181, 20)):
            both(p, on_back(z, a0, .036 + bulge(z)), on_back(z, a1, .036 + bulge(z)), on_back(z + (.06 if z > 0 else -.06), a1, .030), on_back(z + (.06 if z > 0 else -.06), a0, .030), "trim~-4", (0, 1.22, z))
    return p


def chanfron():
    p = part("chanfron", 85)
    face = [(y, z, w, d) for y, z, w, d in HEAD[1:6]]
    for (y0, z0, w0, d0), (y1, z1, w1, d1) in zip(face, face[1:]):
        def at(y, z, w, d, deg):
            a = math.radians(deg)
            up = (0.0, 0.68, -0.73)  # the way the front of its face looks
            return add((math.cos(a) * (w + .016), y, z), mul(up, math.sin(a) * (d + .018)))
        for a0 in range(38, 142, 13):
            p.quad(at(y0, z0, w0, d0, a0), at(y0, z0, w0, d0, a0 + 13), at(y1, z1, w1, d1, a0 + 13), at(y1, z1, w1, d1, a0), "steel~%d" % (3 if 77 <= a0 < 103 else 0), (0, (y0 + y1) / 2, (z0 + z1) / 2))
    p.tube([(0, 2.385, -1.265), (0, 2.320, -1.385), (0, 2.175, -1.480), (0, 2.070, -1.545)], .012, "brass", 5)
    p.tube([(0, 2.36, -1.33), (0, 2.43, -1.44)], [.028, .003], "steel~5", 6)
    return p


def blaze():
    p = part("blaze", 87)
    rows = [((0, 2.370, -1.283), .014), ((0, 2.318, -1.384), .046), ((0, 2.205, -1.452), .026), ((0, 2.095, -1.520), .024), ((0, 2.020, -1.570), .040)]
    for (a, wa), (b, wb) in zip(rows, rows[1:]):
        p.quad((a[0] - wa, a[1], a[2]), (a[0] + wa, a[1], a[2]), (b[0] + wb, b[1], b[2]), (b[0] - wb, b[1], b[2]), "linen~3", (0, a[1] - .2, a[2] + .3))
    return p


def bags():
    p = part("bags", 89)
    for s in (1, -1):
        w, y, h = hide(.50)
        x = s * (w + .02)
        p.box((x, 1.39, .50), (.14, .28, .30), "leather~3", (0, 0, s * .24), chamfer=.045)
        p.box((x + s * .045, 1.49, .50), (.10, .11, .32), "leather~-1", (0, 0, s * .34), chamfer=.028)
        p.ball((x + s * .100, 1.45, .50), .016, "brass", 5)
        p.tube([on_back(.50, 90 - s * a, .03) for a in (0, 20, 40, 58)], .016, "leather~-3", 4)
    for s in (-1, 1):  # a rolled blanket behind the saddle
        p.tube([(s * .02, seat_top(.45) + .075, .45), (s * .24, seat_top(.45) + .030, .45)], [.085, .078], "linen~-8", 10)
        p.tube([(s * .16, seat_top(.45) + .048, .45), (s * .19, seat_top(.45) + .042, .45)], .089, "leather~-3", 10, caps=False)
    return p


def leg_of(name, hind, seed):
    p = part(name, seed)
    if hind:
        upper = [(.06, .020, .115, .170), (-.14, -.020, .128, .180), (-.42, -.096, .088, .122), (-.66, .085, .060, .082), (-.74, .115, .064, .088)]
        shank = [(-.74, .115, .060, .082), (-.90, .070, .048, .058), (-1.04, .022, .048, .056)]
    else:
        upper = [(.05, .000, .112, .130), (-.14, -.004, .122, .130), (-.42, -.022, .086, .112), (-.66, -.052, .060, .068), (-.74, -.058, .068, .078)]
        shank = [(-.74, -.058, .060, .070), (-.84, -.040, .046, .052), (-1.04, .014, .046, .054)]
    sweep(p, upper, "coat~-2", 12)
    sweep(p, shank, "coat~-6", 10, caps=False)
    sweep(p, [(-1.00, .020, .047, .056), (-1.08, -.002, .064, .072), (-1.15, -.040, .060, .070)], "hose", 10, caps=False)  # the fetlock
    p.loft([(0, -1.235, -.052, .088, .112), (0, -1.175, -.048, .078, .098), (0, -1.140, -.040, .066, .078)], "coat~-22", 14)        # the hoof
    p.loft([(0, -1.238, -.052, .092, .116), (0, -1.222, -.052, .091, .114)], "steel~-12", 14, caps=False)                        # its shoe
    p.tube([(0, -1.05, .060), (0, -1.135, .055)], [.040, .004], "hair", 6)  # feather at the back of it
    return p


def fore():
    return leg_of("fore", False, 91)


def hind():
    return leg_of("hind", True, 93)


def tail():
    p = part("tail", 95)
    sweep(p, [(.03, -.02, .058, .060), (-.14, .10, .070, .078), (-.36, .20, .080, .092), (-.58, .27, .066, .084)], "hair~-1", 10)
    for i in range(16):
        a = TAU * i / 16
        dx, dz = math.cos(a) * .070, math.sin(a) * .055
        r = p.r.uniform(.85, 1.15)
        p.tube([(dx * .5, -.06, .05 + dz * .4), (dx * 1.3 * r, -.40 * r, .22 + dz), (dx * 1.1, -.66 * r, .30 + dz), (dx * .4, -.90 * r, .33 + dz * .4)],
               [.026, .032, .022, .002], "hair~%d" % [0, 1, -1, 2][i % 4], 5)
    return p


def pieces():
    return [body(), war(), chanfron(), blaze(), bags(), fore(), hind(), tail()]
