"""What people hold: weapons, shields, the adept's book, and the two tools. Written to assets/parts/fine/arms.glb only:
Light graphics go on drawing them in code (Models.weapon).

The hand is at the origin and a thing held low points along -z, so a blade's width is up and down (y) and its thickness
across (x). Shields face -x, the way the left arm carries them. Better gear (grade 1 and 2) is longer and has more on it.
Slots: trim is the owner's colour or the magic in it; wood, steel, leather, brass and linen are themselves.
"""
import math

from kit import Part, add, sub, mul, norm, spline

TAU = math.tau
SOFT = {"wood", "leather", "linen", "brass"}


def part(name, seed=1):
    p = Part(name, seed=seed)
    p.fine = False
    p.soft = set(SOFT)
    return p


def blade(p, z0, long, wide, thick=.016, fuller=True, leaf=0.0, rune=None):
    """Forward from z0: two edges, two flats, and a groove down the middle. `leaf` swells it, for a spear."""
    rows = [(0.0, 1.0), (.09, 1.02 + leaf * .5), (.34, .93 + leaf), (.62, .80 + leaf * .4), (.83, .66), (.94, .38), (1.0, 0.02)]
    rings = []
    for t, k in rows:
        w, t_ = wide * k, thick * (1.0 - .55 * t)
        g = t_ * (.45 if fuller and t < .8 else 1.0)
        z = z0 - long * t
        rings.append([(0, w, z), (t_, w * .42, z), (g, 0, z), (t_, -w * .42, z), (0, -w, z), (-t_, -w * .42, z), (-g, 0, z), (-t_, w * .42, z)])
    for j in range(1, len(rings)):
        mid = (0, 0, (rings[j - 1][0][2] + rings[j][0][2]) / 2)
        for i in range(8):
            k = (i + 1) % 8
            slot = "steel~7" if i in (0, 3, 4, 7) else ("steel~-3" if fuller and rows[j][0] < .8 else "steel~3")
            p.quad(rings[j - 1][i], rings[j - 1][k], rings[j][k], rings[j][i], slot, mid)
    p.fan(rings[0], (0, 0, z0), "steel", (0, 0, z0 - .05))
    if rune:  # small marks cut down the groove, on both faces
        for n in range(6):
            z = z0 - long * (.08 + .085 * n)
            x = thick * .45 + .0015
            lean = wide * .20 * (1 if n % 2 else -1)
            for side in (1, -1):
                p.tube([(side * x, -lean, z + .012), (side * x, lean, z - .012)], .0042, rune, 4)
                if n % 3 == 0:
                    p.tube([(side * x, lean, z + .016), (side * x, lean, z - .016)], .0036, rune, 4)


def grip(p, back, front, r, wraps):
    p.tube([(0, 0, back), (0, 0, front)], r, "leather", 8)
    for i in range(wraps):
        z = back + (front - back) * (i + .5) / wraps
        p.tube([(0, 0, z - .006), (0, 0, z + .006)], r + .004, "leather~%d" % (-4 if i % 2 else 3), 8, caps=False)


def sword(grade, long, wide, back, quillon, name):
    p = part("%s%d" % (name, grade), 101 + grade)
    grip(p, back, -.11, .026, 6 if back > .12 else 4)
    p.ball((0, 0, back + .032), .042 if name == "sword" else .034, "brass", 8, (0.75, 1.0, 1.0))
    p.ball((0, 0, back + .070), .013, "brass~-4", 5)
    z = -.128
    curl = .045 + .02 * grade
    for s in (1, -1):
        p.tube([(0, 0, z), (0, s * quillon * .55, z - .004), (0, s * quillon * .9, z - curl * .5), (0, s * quillon, z - curl)],
               [.022, .017, .013, .010], "brass", 7)
        p.ball((0, s * quillon, z - curl - .004), .017, "brass~3", 6)
    p.box((0, 0, z), (.052, .070, .046), "brass~-2", chamfer=.012)
    blade(p, z - .016, long, wide, rune="trim~3" if grade > 1 else None)
    if grade > 0:
        for s in (1, -1):
            p.ball((s * .028, 0, z), .015, "trim~5", 6, (0.6, 1, 1))
    if grade > 1:
        for s in (1, -1):
            p.ball((s * .030, 0, back + .032), .013, "trim~5", 6, (0.6, 1, 1))
    return p


def haft(p, back, front, r0, r1, seed_wobble=.004):
    path, radii = [], []
    for i in range(7):
        t = i / 6
        z = back + (front - back) * t
        path.append((p.r.uniform(-seed_wobble, seed_wobble), p.r.uniform(-seed_wobble, seed_wobble), z))
        radii.append(r0 + (r1 - r0) * t)
    p.tube(path, radii, "wood", 8)


def lighter(slot, k):
    base, _, step = slot.partition("~")
    return "%s~%d" % (base, int(step or 0) + k)


def axe_head(p, z, drop, half, thick=.034, spike=True, slot="steel"):
    """Hung below the haft at z, edge downward."""
    #        y      back z   front z   thickness
    rows = [(.052, .058, -.058, thick), (-.040, .050, -.050, thick), (-drop * .38, .045, -.070, thick * .55),
            (-drop * .72, .085, -half * .82, thick * .34), (-drop * .93, half * .72, -half * 1.02, .006), (-drop, half * .42, -half * .78, .001)]
    rings = []
    for y, zb, zf, t in rows:
        rings.append([(t, y, z + zb), (t, y, z + zf), (-t, y, z + zf), (-t, y, z + zb)])
    for j in range(1, len(rows)):
        mid = (0, (rows[j - 1][0] + rows[j][0]) / 2, z + (rows[j][1] + rows[j][2]) / 2)
        name = lighter(slot, 8) if j >= len(rows) - 2 else slot
        for i in range(4):
            k = (i + 1) % 4
            p.quad(rings[j - 1][i], rings[j - 1][k], rings[j][k], rings[j][i], name, mid)
    p.fan(rings[0], (0, rows[0][0] + .012, z), slot, (0, 0, z))
    p.fan(rings[-1], (0, -drop - .002, z - half * .2), lighter(slot, 8), (0, -drop + .05, z))
    p.tube([(0, 0, z + .062), (0, 0, z - .062)], .042, lighter(slot, -6), 8)
    for s in (1, -1):
        p.ball((s * .040, -.005, z), .014, "brass", 5)
    if spike:
        p.tube([(0, .04, z), (0, .10, z + .004), (0, .185, z + .03)], [.030, .018, .001], "steel~2", 6)


def axe(grade):
    p = part("axe%d" % grade, 111 + grade)
    haft(p, .45, -1.32, .030, .025)
    grip(p, .22, .045, .033, 5)
    p.ball((0, 0, .465), .040, "steel~-6", 7, (1, 1, .7))
    axe_head(p, -1.22, .40 + .03 * grade, .19 + .012 * grade)
    for i, z in enumerate((-.98, -1.06)):
        p.tube([(0, 0, z - .012), (0, 0, z + .012)], .034, "steel~-8", 8, caps=False)
    if grade > 0:
        for s in (1, -1):
            p.ball((s * .030, -.17, -1.22), .022, "trim~5", 6, (0.5, 1, 1))
    if grade > 1:
        p.tube([(0, -.06, -1.175), (0, -.22, -1.16), (0, -.31, -1.10)], .008, "brass", 5)
        p.tube([(0, -.06, -1.265), (0, -.22, -1.28), (0, -.31, -1.34)], .008, "brass", 5)
    return p


def hatchet():
    p = part("hatchet", 115)
    haft(p, .45, -.87, .028, .023)
    grip(p, .22, .045, .032, 4)
    axe_head(p, -.77, .28, .14, .028, spike=False, slot="steel~-3")
    return p


def club():
    p = part("club", 117)
    p.tube([(0, 0, .15), (.006, 0, -.25), (-.008, .006, -.62), (.010, -.004, -.95), (0, 0, -1.20), (0, 0, -1.34), (0, 0, -1.40)],
           [.040, .052, .066, .098, .132, .122, .040], "wood~-2", 9)
    grip(p, .13, -.14, .050, 5)
    p.ball((0, 0, .165), .052, "wood~-5", 7)
    for z, r in ((-1.02, .118), (-1.22, .142)):
        p.tube([(0, 0, z - .022), (0, 0, z + .022)], r, "steel~-10", 10, caps=False)
    for i in range(10):  # knots and nails
        a, z = i * 2.4, -.80 - i * .056
        r = .085 + .045 * min(1.0, (-z - .80) / .4)
        at = (math.cos(a) * r, math.sin(a) * r, z)
        if i % 2:
            p.tube([mul(at, 1.0)[:2] + (z,), (at[0] * 1.55, at[1] * 1.55, z)], [.014, .001], "steel~-5", 5)
        else:
            p.ball(at, .026, "wood~-6", 5)
    return p


def spear():
    p = part("spear", 119)
    haft(p, .68, -1.95, .028, .025, .002)
    grip(p, .14, -.14, .032, 6)
    p.tube([(0, 0, .68), (0, 0, .78)], [.030, .008], "steel~-8", 7)
    p.tube([(0, 0, -1.84), (0, 0, -1.96), (0, 0, -2.00)], [.034, .042, .022], "steel~-4", 8)
    blade(p, -1.97, .40, .050, .018, fuller=False, leaf=.45)
    p.tube([(0, 0, -1.82), (0, 0, -1.84)], .040, "brass", 8)
    for s in (1, -1):  # a tassel under the head
        p.tube([(0, 0, -1.83), (s * .03, -.07, -1.78), (s * .045, -.17, -1.76)], [.016, .014, .001], "trim~%d" % (s * 2), 5)
    return p


def lance():
    p = part("lance", 121)
    p.tube([(0, 0, .68), (0, 0, .30), (0, 0, -.05), (0, 0, -.30), (0, 0, -1.6), (0, 0, -3.04)], [.050, .062, .034, .056, .044, .026], "wood~3", 10)
    grip(p, .10, -.08, .037, 4)
    p.tube([(0, 0, -.18), (0, 0, -.25), (0, 0, -.34)], [.155, .105, .060], "steel", 12, caps=True)  # the guard before the hand
    for i in range(22):  # painted round in the rider's colour
        z, a = -.45 - i * .10, i * 1.1
        r = .056 - .018 * (i / 22)
        p.tube([(math.cos(a) * r, math.sin(a) * r, z), (math.cos(a + 1.1) * r, math.sin(a + 1.1) * r, z - .10)], .014, "trim", 4)
    p.tube([(0, 0, -2.98), (0, 0, -3.08)], [.034, .026], "steel~-4", 8)
    blade(p, -3.05, .34, .044, .018, fuller=False, leaf=.3)
    top, low = -.035, -.245  # a swallow-tailed pennon, with a little wind in it
    cols = [(-2.82, 0.0, .000), (-2.66, .030, -.008), (-2.50, -.026, -.020), (-2.34, .022, -.040)]
    for (z0, x0, d0), (z1, x1, d1) in zip(cols, cols[1:]):
        a, b, c, d = (x0, top + d0, z0), (x1, top + d1, z1), (x1, low + d1 + (.06 if z1 > -2.4 else 0), z1), (x0, low + d0, z0)
        for off, slot in ((.002, "trim"), (-.002, "trim~-5")):
            p.quad(add(a, (off, 0, 0)), add(b, (off, 0, 0)), add(c, (off, 0, 0)), add(d, (off, 0, 0)), slot, (-off * 40, -.14, (z0 + z1) / 2))
    for y in (top - .040, low + .004):  # the tails
        for off, slot in ((.002, "trim"), (-.002, "trim~-5")):
            p.tri((.022 + off, y - .020, -2.34), (.022 + off, y + .035, -2.34), (-.012 + off, y, -2.16), slot, (-off * 40, y, -2.3))
    return p


def bow(grade):
    p = part("bow%d" % grade, 123 + grade)
    s = 1.0 + grade * .09
    half = [(0.0, -.210), (.14, -.205), (.28, -.190), (.52, -.120), (.66, .015), (.73, .110), (.775, .120)]
    for side in (1, -1):
        path = [(0, side * y * s, (z + .21) * s) for y, z in half]
        p.tube(path, [.026, .030, .025, .019, .014, .011, .007], "wood~7" if grade < 2 else "wood~-4", 8)
        p.tube([(0, side * .70 * s, (.072 + .21) * s), (0, side * .74 * s, (.116 + .21) * s)], .016, "linen~-4", 6)  # the horn nock
        if grade > 0:
            for y, z in ((.17, -.202), (.45, -.150)):
                p.tube([(0, side * (y - .018) * s, (z + .208) * s), (0, side * (y + .018) * s, (z + .214) * s)], .033 - y * .02, "trim", 8, caps=False)
        if grade > 1:
            p.tube([(0, side * y * s, (z + .187) * s) for y, z in half[1:5]], .006, "brass", 5)
    p.tube([(0, -.115, 0), (0, .115, 0)], .036, "leather", 8)
    for i in range(5):
        y = -.09 + i * .045
        p.tube([(0, y - .007, 0), (0, y + .007, 0)], .040, "leather~%d" % (-4 if i % 2 else 3), 8, caps=False)
    p.tube([(0, -.745 * s, .325 * s), (0, .745 * s, .325 * s)], .0045, "linen~5", 4)
    return p


def staff(grade):
    p = part("staff%d" % grade, 129 + grade)
    top = (0, .97 + grade * .12, -.11)
    path = []
    for i in range(10):
        t = i / 9
        path.append((math.sin(t * 9.0) * .012 * (1 - t * .3), -.91 + (top[1] + .91) * t, .10 - .21 * t + math.cos(t * 7.0) * .008))
    path[-1] = top
    p.tube(path, [.022, .026, .028, .029, .029, .030, .031, .033, .036, .040], "wood~-2", 9)
    p.tube([(0, -.14, .016), (0, .13, -.014)], .040, "leather", 9)
    for i in range(6):
        y = -.11 + i * .045
        p.tube([(0, y - .006, .013 - y * .11), (0, y + .006, .012 - y * .11)], .044, "leather~%d" % (-4 if i % 2 else 3), 9, caps=False)
    p.tube([(0, -.93, .102), (0, -.82, .089)], [.020, .030], "brass~-4", 8)
    p.tube([add(top, (0, -.075, .008)), add(top, (0, .01, 0))], [.042, .052], "brass", 10)
    rows = [(0.0, .044), (.05, .082), (.11, .094), (.18, .070), (.27 + .02 * grade, .004)]
    rings = []
    for y, r in rows:
        rings.append([add(top, (math.cos(TAU * k / 6 + .3) * r, y + .015, math.sin(TAU * k / 6 + .3) * r)) for k in range(6)])
    for j in range(1, len(rows)):
        mid = add(top, (0, (rows[j - 1][0] + rows[j][0]) / 2, 0))
        for k in range(6):
            m = (k + 1) % 6
            p.quad(rings[j - 1][k], rings[j - 1][m], rings[j][m], rings[j][k], "trim~%d" % (9 if k % 2 else 3), mid)
    for i in range(3 + grade):
        a = TAU * i / (3 + grade)
        c, s = math.cos(a), math.sin(a)
        p.tube([add(top, (c * .042, -.01, s * .042)), add(top, (c * .118, .08, s * .118)), add(top, (c * .100, .18, s * .100)), add(top, (c * .045, .235, s * .045))],
               [.018, .015, .010, .003], "brass", 6)
    if grade > 0:
        p.tube([add(top, (0, -.135, .014)), add(top, (0, -.11, .012))], .044, "brass", 9)
    if grade > 1:
        for s in (1, -1):
            p.tube([add(top, (s * .04, -.10, 0)), add(top, (s * .09, -.20, .02)), add(top, (s * .075, -.34, .045))], [.010, .014, .001], "trim", 5)
    return p


def round_shield():
    p = part("shield0", 141)
    R, n = .29, 24
    def at(r, a, x):
        return (x, math.sin(a) * r, math.cos(a) * r)
    def face(r):
        return -.040 - .028 * (1.0 - (r / R) ** 2)
    radii = [0.0, .10, .19, .262]
    for r0, r1 in zip(radii, radii[1:]):
        for k in range(n):
            a0, a1 = TAU * k / n, TAU * (k + 1) / n
            z = math.cos((a0 + a1) / 2) * (r0 + r1) / 2  # boards, painted in two halves
            plank = int((z + 1.0) / .085) % 2
            slot = "trim~%d" % ((-2 if z > 0 else 7) - plank)
            p.quad(at(r0, a0, face(r0)), at(r0, a1, face(r0)), at(r1, a1, face(r1)), at(r1, a0, face(r1)), slot, (.2, 0, 0))
            p.quad(at(r0, a0, face(r0) + .034), at(r0, a1, face(r0) + .034), at(r1, a1, face(r1) + .030), at(r1, a0, face(r1) + .030),
                   "wood~%d" % (1 - 3 * plank), (-.3, 0, 0))
    ring = [at(.278, TAU * k / n, -.034) for k in range(n + 1)]
    p.tube(ring, .022, "steel~-6", 7, caps=False)
    for k in range(12):
        p.ball(at(.250, TAU * (k + .5) / 12, face(.250) - .004), .011, "brass", 5)
    p.ball((-.072, 0, 0), .082, "steel~2", 12, (.62, 1, 1))
    p.tube([at(.084, TAU * k / 16, face(.084) - .002) for k in range(17)], .009, "brass", 5, caps=False)
    p.tube([(.010, -.10, 0), (.040, 0, 0), (.010, .10, 0)], .016, "leather", 6)  # the hand grip behind
    return p


def kite(grade):
    p = part("shield%d" % grade, 141 + grade)
    top = .39 + grade * .06
    outline = spline([(-.44, .010), (-.30, .190), (-.08, .285), (.14, .325), (top - .08, .318), (top, .268)], 3)
    cols = 8

    def at(y, half, u, x=0.0):  # u: -1..1 across
        z = half * u
        return (x - .055 * (1.0 - (z / .34) ** 2), y, z)

    for (y0, w0), (y1, w1) in zip(outline, outline[1:]):
        for c in range(cols):
            u0, u1 = -1 + 2 * c / cols, -1 + 2 * (c + 1) / cols
            y, z = (y0 + y1) / 2, (w0 + w1) / 2 * (u0 + u1) / 2
            stripe = abs(z) < .040 or (grade > 1 and abs(y - (.12 - abs(z) * .7)) < .045)
            slot = "trim~14" if stripe else "trim~%d" % (-4 if z > 0 else 1)
            p.quad(at(y0, w0, u0), at(y0, w0, u1), at(y1, w1, u1), at(y1, w1, u0), slot, (.4, y, 0))
            p.quad(at(y0, w0, u0, .030), at(y0, w0, u1, .030), at(y1, w1, u1, .030), at(y1, w1, u0, .030), "wood~-2", (-.4, y, 0))
    rim = [at(y, w, 1, .012) for y, w in outline] + [at(top + .022, .268, u, .012) for u in (.55, 0.0, -.55)] + [at(y, w, -1, .012) for y, w in reversed(outline)]
    p.tube(rim + rim[:1], .019, "steel~-4" if grade < 2 else "brass", 6, caps=False)
    for y, w in outline[2::3]:
        for s in (1, -1):
            p.ball(at(y, w, s * .90, -.008), .011, "brass" if grade < 2 else "steel~5", 5)
    p.ball((-.078, 0, 0), .074, "brass", 12, (.60, 1, 1))
    p.ball((-.122, 0, 0), .022, "steel~5", 6, (.7, 1, 1))
    p.tube([(.010, -.09, 0), (.045, 0, 0), (.010, .09, 0)], .016, "leather", 6)
    return p


def tome(grade):
    p = part("tome%d" % grade, 151 + grade)
    p.box((0, 0, 0), (.245, .086, .318), "linen~-2", chamfer=.006)
    for i in range(4):  # the leaves, seen edge on
        y = -.028 + i * .019
        p.tube([(.124, y, -.150), (.124, y, .155), (-.105, y, .161)], .0025, "linen~-9", 4)
    for edge in (1, -1):
        p.box((0, .055 * edge, 0), (.278, .024, .350), "trim~-9", chamfer=.008)
        for x in (.118, -.112):
            for z in (.152, -.152):
                p.box((x, .068 * edge, z), (.046, .008, .050), "brass", chamfer=.003)
        p.box((.015, .069 * edge, 0), (.110, .007, .140), "trim~-4", chamfer=.003)
    p.tube([(-.138, 0, -.175), (-.138, 0, .175)], .068, "leather", 12)
    for z in (-.10, 0.0, .10):
        p.tube([(-.138, 0, z - .012), (-.138, 0, z + .012)], .074, "leather~-4", 12, caps=False)
    p.tube([(.085, .070, 0), (.148, .050, 0), (.150, -.050, 0), (.085, -.070, 0)], .013, "leather~2", 6)  # the strap that shuts it
    p.ball((.156, 0, 0), .018, "brass", 6)
    if grade > 0:
        p.box((.015, .080, 0), (.064, .014, .064), "brass", (0, math.pi / 4, 0), chamfer=.004)
        p.ball((.015, .090, 0), .020, "trim~10", 6, (1, .6, 1))
    return p


def arrow():
    p = part("arrow", 161)
    p.tube([(0, 0, .39), (0, 0, -.36)], .010, "wood~9", 6)
    blade(p, -.34, .14, .030, .008, fuller=False, leaf=.35)
    p.tube([(0, 0, -.345), (0, 0, -.31)], .014, "steel~-6", 6)
    for i in range(3):
        a = TAU * i / 3 + math.pi / 2
        c, s = math.cos(a), math.sin(a)
        rows = [(.19, .012), (.25, .040), (.33, .046), (.365, .020)]
        for (z0, h0), (z1, h1) in zip(rows, rows[1:]):
            for side in (1, -1):
                off = (-s * .0016 * side, c * .0016 * side, 0)
                p.quad(add((c * .008, s * .008, z0), off), add((c * h0, s * h0, z0 + .012), off), add((c * h1, s * h1, z1 + .012), off), add((c * .008, s * .008, z1), off),
                       "trim~%d" % (0 if i else 9), (c * .02 + s * .1 * side, s * .02 - c * .1 * side, (z0 + z1) / 2))
    p.tube([(0, 0, .375), (0, 0, .40)], .013, "linen~-5", 6)
    return p


def hoe():
    p = part("hoe", 163)
    haft(p, .25, -1.27, .030, .022)
    head = (0, 0, -1.24)
    p.tube([(0, 0, -1.19), (0, 0, -1.28)], .033, "steel~-10", 8)
    p.tube([head, (0, -.09, -1.265), (0, -.17, -1.28)], [.026, .020, .020], "steel~-9", 7)
    p.box((0, -.175, -1.305), (.250, .026, .200), "steel~-6", (-.23, 0, 0), chamfer=.010)
    p.box((0, -.198, -1.400), (.262, .012, .028), "steel~3", (-.23, 0, 0))
    return p


def rod():
    p = part("rod", 165)
    bend, tip = (0, .32, -1.61), (0, .24, -2.48)
    p.tube([(0, 0, .37), (0, 0, -.20)], .034, "leather", 9)
    p.tube([(0, 0, -.15), (0, .20, -.95), bend, (0, .31, -2.05), tip], [.026, .019, .014, .010, .006], "wood~8", 8)
    for y, z in ((.20, -.95), (.32, -1.61), (.29, -2.20)):
        p.tube([(0, y, z - .012), (0, y, z + .012)], .022, "brass", 6, caps=False)
    p.tube([(.035, -.045, -.14), (-.035, -.045, -.14)], .040, "wood~-3", 10)  # the reel
    p.tube([tip, (0, -.89, -2.48)], .0035, "linen~4", 4)
    p.ball((0, -.86, -2.48), .030, "trim", 7, (1, 1.2, 1))
    p.ball((0, -.83, -2.48), .020, "linen~6", 6)
    return p


def pieces():
    made = []
    for g in range(3):
        made.append(sword(g, 1.12 + .07 * g, .060 + .004 * g, .18, .140 + .012 * g, "sword"))
        made.append(sword(g, .50 + .07 * g, .040 + .003 * g, .105, .080 + .008 * g, "dagger"))
        made += [axe(g), bow(g), staff(g)]
    made += [hatchet(), club(), spear(), lance(), round_shield(), kite(1), kite(2), tome(0), tome(1), arrow(), hoe(), rod()]
    return made
