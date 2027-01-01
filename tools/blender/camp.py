"""The camp's things: the spears, the shield rail and its shields, the hearth (stones, ash, logs), the pot on its tripod,
the target, and the gabion. Written to match src/gfx/sites.gd (spears, shields, fire, target, gabion), so a part placed
with the transform the code uses stands where the drawing did. See README.md here. Into assets/parts/fine/camp.glb.

The hooks in sites.gd pass the colours the code gives that PAINT does not have, in the slot each face names here:
`steel` (spear blades, shield boss), `iron` (the pot), `stone` (the hearth), `leather` (charred wood and the stew),
`dye` and `brass` (the target's red and gold rings). A shield's face takes its colour as `cloth`.
Turns are written as sites.gd writes them: a cylinder's rot is Basis.from_euler(rot), which `kit.turn` reproduces.
"""
import math

from kit import Part, add, sub, mul, cross, norm, lerp, turn

TAU = math.tau
PI = math.pi
TILT = PI / 2 - 0.12  # the target's rings and the shield faces lean this much (rot x in sites.gd)


def _frame(t):
    """Two directions across a path whose direction is t."""
    up = (0.0, 1.0, 0.0) if abs(t[1]) < 0.9 else (1.0, 0.0, 0.0)
    a = norm(cross(up, t))
    return a, cross(t, a)


def rope(p, path, radii, slot, sides=6, closed=False, cap_slot=None):
    """A tube along a path, open or closed into a ring. Not smoothed: the faces are the ones written here."""
    n = len(path)
    if not isinstance(radii, (list, tuple)):
        radii = [radii] * n
    rings = []
    for j in range(n):
        if closed:
            prev, nxt = path[(j - 1) % n], path[(j + 1) % n]
        else:
            prev, nxt = path[max(j - 1, 0)], path[min(j + 1, n - 1)]
        a, b = _frame(norm(sub(nxt, prev)))
        r = radii[j]
        rings.append([add(path[j], add(mul(a, r * math.cos(TAU * k / sides)), mul(b, r * math.sin(TAU * k / sides)))) for k in range(sides)])
    for j in range(n if closed else n - 1):
        k1 = (j + 1) % n
        mid = lerp(path[j], path[k1], 0.5)  # on the axis of the tube, so inside it
        for i in range(sides):
            k = (i + 1) % sides
            p.quad(rings[j][i], rings[j][k], rings[k1][k], rings[k1][i], slot, mid)
    if not closed:
        p.fan(rings[0], path[0], cap_slot or slot, lerp(path[0], path[1], 0.2))
        p.fan(rings[-1], path[-1], cap_slot or slot, lerp(path[-1], path[-2], 0.2))


def lathe(p, profile, slot_of, sides=20, origin=(0.0, 0.0, 0.0), rot=(0.0, 0.0, 0.0)):
    """A solid of turning about the local y axis. profile is a closed loop of (radius, height); slot_of(segment, sector)
    gives the slot of each face, or None to leave it out. Each face is oriented by the loop's own inside."""
    n = len(profile)
    area = sum(profile[j][0] * profile[(j + 1) % n][1] - profile[(j + 1) % n][0] * profile[j][1] for j in range(n)) / 2.0
    sign = 1.0 if area > 0 else -1.0

    def at(r, t, i):
        a = TAU * i / sides
        return add(origin, turn((r * math.cos(a), t, r * math.sin(a)), *rot))

    for j in range(n):
        (r0, t0), (r1, t1) = profile[j], profile[(j + 1) % n]
        L = math.hypot(r1 - r0, t1 - t0) or 1.0
        nr, nt = -(t1 - t0) / L * sign, (r1 - r0) / L * sign  # the side the loop encloses
        mr, mt = (r0 + r1) / 2.0 + 0.004 * nr, (t0 + t1) / 2.0 + 0.004 * nt
        for i in range(sides):
            slot = slot_of(j, i)
            if slot is None:
                continue
            k = (i + 1) % sides
            a = TAU * (i + 0.5) / sides
            inside = add(origin, turn((mr * math.cos(a), mt, mr * math.sin(a)), *rot))
            p.quad(at(r0, t0, i), at(r1, t1, i), at(r1, t1, k), at(r0, t0, k), slot, inside)


def _blob(p, c, rx, rz, h, seed, slot, n=9):
    """A stone: a lumpy dome standing on a flat bottom at c's height. Each one is its own shape."""
    def pt(k, i):
        th = (PI / 2) * k / 3.0
        a = TAU * i / n
        lump = 1.0 + 0.10 * math.sin(2.0 * i + 1.3 * k + seed * 0.9) + 0.06 * math.cos(3.0 * i - 0.7 * k + seed * 1.7)
        return (c[0] + rx * lump * math.sin(th) * math.cos(a), c[1] + h * math.cos(th), c[2] + rz * lump * math.sin(th) * math.sin(a))

    inside = (c[0], c[1] + h * 0.35, c[2])
    top = (c[0], c[1] + h, c[2])
    rings = {k: [pt(k, i) for i in range(n)] for k in (1, 2, 3)}
    p.fan(rings[1], top, slot, inside)
    for k in (1, 2):
        for i in range(n):
            j = (i + 1) % n
            p.quad(rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i], slot, inside)
    p.fan(rings[3], (c[0], c[1], c[2]), slot, inside)


# ---------------------------------------------------------------- the spears
def _blade(part, top, a):
    """A leaf blade with a diamond section, standing on its socket at top, its width across the radius of the bundle."""
    rho = (math.cos(a), 0.0, math.sin(a))
    tang = (-math.sin(a), 0.0, math.cos(a))
    rings, centres = [], []
    for k in range(6):
        s = k / 5.0
        w = 0.018 * (1.0 - s) + 0.030 * math.sin(PI * s) ** 0.9
        th = 0.35 * w
        c = (top[0], 2.29 + 0.27 * s, top[2])
        centres.append(c)
        rings.append([add(c, mul(rho, w)), add(c, mul(tang, th)), add(c, mul(rho, -w)), add(c, mul(tang, -th))])
    for s in range(5):
        inside = lerp(centres[s], centres[s + 1], 0.5)
        for i in range(4):
            j = (i + 1) % 4
            part.quad(rings[s][i], rings[s][j], rings[s + 1][j], rings[s + 1][i], "steel", inside)


def spears_part():
    part = Part("spears")
    for i in range(6):
        a = TAU * i / 6.0
        cs, sn = math.cos(a), math.sin(a)
        butt = (0.55 * cs, 0.0, 0.55 * sn)
        base = (0.55 * cs, 0.06, 0.55 * sn)
        top = (-0.10 * cs, 2.30, -0.10 * sn)
        rope(part, [butt, (butt[0], 0.09, butt[2])], [0.034, 0.030], "iron", sides=8)  # the iron shoe at the foot
        rope(part, [base, top], [0.030, 0.022], "wood~3", sides=8)  # the ash shaft, a lighter wood
        rope(part, [(top[0], 2.22, top[2]), (top[0], 2.29, top[2])], 0.026, "steel", sides=8)  # the socket
        _blade(part, top, a)
    # one binding where the shafts cross: each shaft runs through the axis at about y 1.955, so the bundle is no wider there than the shafts
    y = 1.955
    ring = [(0.030 * math.cos(TAU * k / 14), y, 0.030 * math.sin(TAU * k / 14)) for k in range(14)]
    rope(part, ring, 0.009, "cord", sides=4, closed=True)
    return part


# ---------------------------------------------------------------- the shield rail and the shield
def rail_part():
    part = Part("shield_rail")
    for x in (-1.3, 1.3):
        rope(part, [(x, -0.1, 0.0), (x, 1.1, 0.0)], [0.05, 0.04], "wood", sides=6)
    part.box((0.0, 1.0, 0.0), (2.8, 0.08, 0.08), "wood~-2", chamfer=0.01)
    for x in (-1.3, 1.3):  # a tight cord wrap where each post meets the rail: three turns round the post, across the rail's faces
        pts = [(x + 0.052 * math.cos(TAU * k / 10), 0.95 + 0.10 * k / 29.0, 0.052 * math.sin(TAU * k / 10)) for k in range(30)]
        rope(part, pts, 0.011, "cord", sides=4)
    for i in range(4):  # a peg under the rail for each shield, going into its top
        x = -0.98 + 0.65 * i
        rope(part, [(x, 0.975, 0.0), (x, 0.86, 0.12)], 0.014, "wood~2", sides=5)
    return part


def shield_part():
    """One round shield, its back at the origin and its face towards +y, already leaning as the code leans it."""
    part = Part("shield")
    rot = (TILT, 0.0, 0.0)

    def at(x, y, z):
        return turn((x, y, z), *rot)

    # the back: five planks, alternately two shades, with two battens across and a grip
    R = 0.29  # out to the rim's inner edge, so no sky shows between the boards and the rim
    for e in range(6):
        x0, x1 = -R + 2 * R * e / 6.0, -R + 2 * R * (e + 1) / 6.0
        h0, h1 = math.sqrt(R * R - x0 * x0), math.sqrt(R * R - x1 * x1)
        part.quad(at(x0, 0.0, -h0), at(x1, 0.0, -h1), at(x1, 0.0, h1), at(x0, 0.0, h0), "wood" if e % 2 == 0 else "wood~-2", at(0.0, 0.03, 0.0))
    for z in (-0.16, 0.16):
        part.box(at(0.0, 0.002, z), (0.44, 0.016, 0.05), "wood~-3", rot=rot)
    part.box(at(0.0, -0.018, 0.0), (0.22, 0.05, 0.05), "leather", rot=rot)

    # the face: a dome, quartered by a darker paint, and an iron rim with thickness
    def face(j, i):
        if j in (0, 8):
            return None
        if j <= 3:
            return "iron"
        return "cloth~-5" if i < 5 else "cloth"

    lathe(part, [(0.0, 0.0), (0.28, 0.0), (0.30, 0.012), (0.30, 0.048), (0.27, 0.062), (0.22, 0.066), (0.16, 0.069), (0.08, 0.071), (0.0, 0.072)],
          face, sides=20, rot=rot)
    # the boss: a flange on the dome, a dome of steel above it, and eight rivets round it
    lathe(part, [(0.0, 0.066), (0.10, 0.066), (0.10, 0.078), (0.0, 0.078)], lambda j, i: "steel" if j < 3 else None, sides=20, rot=rot)
    part.ball(at(0.0, 0.078, 0.0), 0.065, "steel", seg=6, squash=(1.0, 0.75, 1.0))
    for k in range(8):
        a = TAU * k / 8.0
        part.ball(at(0.17 * math.cos(a), 0.0686, 0.17 * math.sin(a)), 0.011, "steel", seg=2)
    return part


# ---------------------------------------------------------------- the hearth
def fire_part():
    part = Part("fire")
    for i in range(9):  # nine stones, each its own, round the bed
        a = i * 0.7
        rad = 0.62 + 0.03 * math.sin(i * 2.3)
        _blob(part, (math.cos(a) * rad, -0.01, math.sin(a) * rad), 0.15 + 0.02 * math.sin(i * 1.7), 0.13 + 0.02 * math.cos(i * 2.9),
              0.11 + 0.03 * math.sin(i * 0.9 + 1.0), i, ["stone", "stone~-3", "stone~-6"][i % 3])
    rope(part, [(0.0, 0.0, 0.0), (0.0, 0.05, 0.0)], [0.5, 0.42], "ink", sides=10)  # the bed of ash
    for i in range(6):  # charred bits in the ash
        a = 0.4 + i * 1.05
        rr = 0.22 + 0.08 * ((i * 7) % 3) / 2.0
        part.ball((math.cos(a) * rr, 0.03, math.sin(a) * rr), 0.028 + 0.008 * (i % 2), "leather", seg=4, squash=(1.0, 0.5, 1.0))
    for i in range(4):  # four charred logs leaning together, their cut ends lighter
        ang = 1.6 * i
        base = (math.cos(ang) * 0.36, 0.06, math.sin(ang) * 0.36)
        top = add(base, turn((0.0, 0.62, 0.0), 0.95, -ang - PI / 2, 0.0))
        rope(part, [base, top], [0.065, 0.045], "leather", sides=8, cap_slot="wood~3")
    return part


def pot_part():
    """The tripod, its lashing, the chain, and the pot with its handle and its stew, on the hearth."""
    part = Part("fire_pot")
    for i in range(3):
        ang = 2.1 * i
        foot = (math.cos(ang) * 0.95, 0.0, math.sin(ang) * 0.95)
        rope(part, [foot, (0.0, 1.75, 0.0)], [0.035, 0.025], "wood", sides=6)
    # one tight binding of three turns at the top of the tripod, touching all three legs (each leg is radial, 0.95 at the foot, 0 at the apex)
    pts = []
    for k in range(36):
        th = TAU * k / 12.0
        y = 1.58 + 0.03 * k / 35.0
        R = 0.95 * (1.0 - y / 1.75) + 0.037
        pts.append((R * math.cos(th), y, R * math.sin(th)))
    rope(part, pts, 0.010, "cord", sides=4)
    # the chain: from the handle's top, straight up to the binding, and a short hook from its top to the binding itself
    top = (0.0, pts[3][1], 0.0)  # pts[3] is at a quarter turn, where it stands clear of the legs
    rope(part, [(0.0, 1.21, 0.0), top], 0.012, "iron", sides=5)
    rope(part, [top, pts[3]], 0.009, "iron", sides=4)
    rope(part, [(-0.27, 1.03, 0.0), (-0.25, 1.14, 0.0), (-0.15, 1.20, 0.0), (0.0, 1.21, 0.0), (0.15, 1.20, 0.0), (0.25, 1.14, 0.0), (0.27, 1.03, 0.0)],
         0.022, "iron", sides=5)
    # the pot: round belly, thick rim, an open mouth and a dark inside
    profile = [(0.0, 0.58), (0.12, 0.58), (0.19, 0.60), (0.26, 0.68), (0.29, 0.80), (0.295, 0.90), (0.30, 0.98), (0.285, 1.04),
               (0.26, 1.07), (0.22, 1.07), (0.235, 1.02), (0.24, 0.95), (0.21, 0.75), (0.14, 0.67), (0.0, 0.66)]

    def pot_face(j, i):
        if j == 14:
            return None
        return "ink" if j >= 10 else "iron"

    lathe(part, profile, pot_face, sides=20)
    # the stew: a brown disc lying in the pot a little below the rim, its edge sunk into the wall
    lathe(part, [(0.0, 0.985), (0.245, 0.985), (0.245, 0.995), (0.0, 0.995)], lambda j, i: "cord" if j < 3 else None, sides=20)
    return part


# ---------------------------------------------------------------- the target
def target_part():
    part = Part("target")
    for x in (-1.0, 1.0):  # the two front legs, which lean in to the top
        rope(part, [(x * 0.5, 0.0, 0.1), (x * 0.12, 1.9, -0.08)], [0.05, 0.04], "wood", sides=6)
    rope(part, [(0.0, 0.0, -0.9), (0.0, 1.8, -0.1)], [0.05, 0.04], "wood", sides=6)  # the back leg
    part.box((0.0, 0.35, 0.067), (0.9, 0.06, 0.06), "wood")  # the cross-piece between the front legs

    bases = [(0.0, 1.15, 0.04 + 0.02 * i) for i in range(4)]  # as the code stacks the rings

    def tw(base, local):
        return add(base, turn(local, TILT, 0.0, 0.0))

    # the straw disc: coiled rings on the back as on the front, and the rim
    straw = {0: "straw~-2", 1: "straw", 2: "straw~-3", 3: "straw", 4: "straw~-3", 5: "straw", 6: "straw~-2",
             7: "straw", 8: "straw~-3", 9: "straw", 10: "straw~-3", 11: "straw"}
    lathe(part, [(0.0, 0.0), (0.46, 0.0), (0.48, 0.0), (0.52, 0.0), (0.56, 0.0), (0.60, 0.0), (0.62, 0.0), (0.62, 0.14), (0.60, 0.14),
                 (0.56, 0.14), (0.52, 0.14), (0.48, 0.14), (0.46, 0.14), (0.0, 0.14)],
          lambda j, i: straw.get(j), sides=24, origin=bases[0], rot=(TILT, 0.0, 0.0))
    for base, r, slot in ((bases[1], 0.46, "white"), (bases[2], 0.30, "dye"), (bases[3], 0.14, "brass")):
        lathe(part, [(0.0, 0.0), (r, 0.0), (r, 0.14), (0.0, 0.14)], lambda j, i, s=slot: s if j in (1, 2) else None, sides=24,
              origin=base, rot=(TILT, 0.0, 0.0))
    for x in (-1.0, 1.0):  # lashings from the front legs to the rings
        for dy in (-0.25, 0.25):
            y = 1.15 + dy
            leg = (x * (0.5 - 0.38 * y / 1.9), y, 0.1 - 0.18 * y / 1.9)
            rope(part, [leg, tw(bases[0], (x * 0.2, 0.0, -dy / 0.993))], 0.012, "cord", sides=4)
    rope(part, [(0.0, 1.8, -0.1), tw(bases[0], (0.0, 0.0, -0.503))], 0.012, "cord", sides=4)  # and from the back leg
    return part


# ---------------------------------------------------------------- the gabion
def _withy_band(part, y0, y1, phase, slot):
    """One band of the wall: a closed ring of 16 sides, out past a stake and in between, with an outer side and an upper lip.
    The stakes are the even sides (8 of them). Every second band has its over and under the other way round."""
    n = 16

    def radius(y, i):
        stake = i % 2 == 0
        out = stake if phase == 0 else not stake
        return (0.42 + 0.08 * y) + (0.010 if out else -0.008)  # the cone: 0.42 at the foot, 0.50 at the rim

    def point(y, i, r):
        a = TAU * i / n
        return (r * math.cos(a), y, r * math.sin(a))

    for i in range(n):
        j = (i + 1) % n
        rb0, rb1 = radius(y0, i), radius(y0, j)
        rt0, rt1 = radius(y1, i), radius(y1, j)
        part.quad(point(y0, i, rb0), point(y0, j, rb1), point(y1, j, rt1), point(y1, i, rt0), slot, (0.0, (y0 + y1) / 2.0, 0.0))
        # the upper lip: from the outer edge inwards, 1.4 cm wide, lying a little above the band's top
        li0, li1 = rt0 - 0.014, rt1 - 0.014
        mid_r = (rt0 + rt1) / 2.0 - 0.007
        mid_a = TAU * (i + 0.5) / n
        part.quad(point(y1, i, rt0), point(y1, j, rt1), point(y1 + 0.004, j, li1), point(y1 + 0.004, i, li0), slot,
                  (mid_r * math.cos(mid_a), y1 - 0.004, mid_r * math.sin(mid_a)))


def gabion_part():
    """A full wicker basket: seven closed bands of withies from the ground to the rim, the earth heaped to the edge."""
    part = Part("gabion")
    bands = 7
    h = 1.0 / bands
    for k in range(bands):  # alternate cord and a darker cord
        top = (k + 1) * h + (0.012 if k < bands - 1 else 0.0)  # each band overlaps the one above it, but the top band stops at the rim
        _withy_band(part, k * h, top, k % 2, "cord" if k % 2 == 0 else "cord~-3")
    for k in range(8):  # upright stakes on the outside, from below the ground to 3 cm above the rim, kept inside the footprint
        a = TAU * k / 8.0
        rope(part, [(0.41 * math.cos(a), -0.02, 0.41 * math.sin(a)), (0.485 * math.cos(a), 1.03, 0.485 * math.sin(a))], 0.013, "wood", sides=4)
    # the earth: its edge meets the inside of the top band 4 cm below the rim, at each of the 16 corners, and rises to the middle
    n = 16
    top_band = lambda y, i: (0.42 + 0.08 * y) + (0.010 if i % 2 == 0 else -0.008)  # the top band is phase 0: out at the stakes
    ring = [(top_band(0.96, i) - 0.014, 0.96) for i in range(n)]  # 1.4 cm in from the band's outer side
    rings = [
        [(r * math.cos(TAU * i / n), 0.96, r * math.sin(TAU * i / n)) for i, (r, _) in enumerate(ring)],
        [(0.46 * math.cos(TAU * i / n), 1.03, 0.46 * math.sin(TAU * i / n)) for i in range(n)],
        [(0.30 * math.cos(TAU * i / n), 1.09, 0.30 * math.sin(TAU * i / n)) for i in range(n)],
        [(0.15 * math.cos(TAU * i / n), 1.13, 0.15 * math.sin(TAU * i / n)) for i in range(n)],
    ]
    inside = (0.0, 0.98, 0.0)
    for a in range(len(rings) - 1):
        for i in range(n):
            j = (i + 1) % n
            part.quad(rings[a][i], rings[a][j], rings[a + 1][j], rings[a + 1][i], "bark", inside)
    for i in range(n):
        part.tri(rings[-1][i], rings[-1][(i + 1) % n], (0.0, 1.15, 0.0), "bark", inside)
    _blob(part, (0.15, 1.10, 0.07), 0.07, 0.06, 0.05, 20, "stone")
    _blob(part, (-0.22, 1.04, -0.08), 0.06, 0.05, 0.05, 21, "stone~-3")
    return part


def pieces():
    return [spears_part(), rail_part(), shield_part(), fire_part(), pot_part(), target_part(), gabion_part()]
