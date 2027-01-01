"""The yard's three things: the brazier, the mill's sails and the street lantern. Written to match src/gfx/dressing.gd
brazier() and sails(), and src/gfx/regional_building.gd lantern(). See README.md here. Into assets/parts/fine/yard.glb.

The coals and the lit panes are drawn in code, as is the light. The brazier is a basket on three legs, with a tie ring,
a thick rim and rivets where the bars meet it. The sails are the drawing's hub and four arms: tapering stocks, iron straps,
the rungs and side rails of the lattice, canvas laced over the lower part of it (and seen from both sides), and the lacing.
The lantern is the iron frame, base, cap, vent and bail ring, with thin bars across each pane.

Paint slots: `iron` (the brazier and the lantern are painted Color("#352f2c")), `wood` (the sails' drawing colour is WOOD),
`canvas` (the sails' cloth, Color(0.86, 0.82, 0.72)) and `cord` for the lacing.
"""
import math

from kit import Part, add, sub, mul, dot, cross, norm, length, lerp, turn

TAU = math.tau
PI = math.pi


def same(q):
    return q


def spin(th):
    """Turns a point about the sail's axle (z) by th: the same turn as Basis(Vector3.BACK, th) in the drawing."""
    return lambda q: turn(q, rz=th)


def _basis(d, ref):
    """Two unit vectors across a tube whose axis runs along d. ref fixes the first of them."""
    d = norm(d)
    a = sub(ref, mul(d, dot(ref, d)))
    a = norm(a) if length(a) > 1e-6 else (1.0, 0.0, 0.0)
    return a, cross(d, a)


def section(p, path, hw, hd, slot, n=8, phase=0.0, ref=(1.0, 0.0, 0.0), T=same):
    """A tube along path. At each point it is a ring of n sides, half-width hw and half-depth hd there (a number, or one
    per point). phase is in sides: 0.5 turns the ring so that it has flat faces on the axes."""
    k = len(path)
    hws = list(hw) if isinstance(hw, (list, tuple)) else [hw] * k
    hds = list(hd) if isinstance(hd, (list, tuple)) else [hd] * k
    rings = []
    for i, c in enumerate(path):
        a, b = _basis(sub(path[min(i + 1, k - 1)], path[max(i - 1, 0)]), ref)
        ring = []
        for j in range(n):
            t = TAU * (j + phase) / n
            ring.append(T(add(c, add(mul(a, math.cos(t) * hws[i]), mul(b, math.sin(t) * hds[i])))))
        rings.append(ring)
    for i in range(1, k):
        mid = T(lerp(path[i - 1], path[i], 0.5))
        for j in range(n):
            q = (j + 1) % n
            p.quad(rings[i - 1][j], rings[i - 1][q], rings[i][q], rings[i][j], slot, mid)
    p.fan(rings[0], T(path[0]), slot, T(lerp(path[0], path[1], 0.2)))
    p.fan(rings[-1], T(path[-1]), slot, T(lerp(path[-1], path[-2], 0.2)))


def hoop(p, c, R, r, slot, a, b, n=12, m=4):
    """A ring of tube radius r round the centre c, at radius R, lying in the plane of the unit vectors a and b."""
    nrm = cross(a, b)

    def pt(t, f):
        rr = R + r * math.cos(f)
        return add(c, add(add(mul(a, rr * math.cos(t)), mul(b, rr * math.sin(t))), mul(nrm, r * math.sin(f))))

    for i in range(n):
        t0, t1 = TAU * i / n, TAU * (i + 1) / n
        tm = (t0 + t1) / 2
        mid = add(c, add(mul(a, R * math.cos(tm)), mul(b, R * math.sin(tm))))
        for j in range(m):
            f0, f1 = TAU * j / m, TAU * (j + 1) / m
            p.quad(pt(t0, f0), pt(t1, f0), pt(t1, f1), pt(t0, f1), slot, mid)


def bead(p, c, r, slot, n=5):
    """A rivet head: a small dome, whole, with its middle ring at the height of its centre."""
    top, mid_ring, bottom = [], [], []
    for i in range(n):
        th = TAU * i / n
        top.append(add(c, (r * 0.5 * math.cos(th), r * 0.87, r * 0.5 * math.sin(th))))
        mid_ring.append(add(c, (r * math.cos(th), 0.0, r * math.sin(th))))
        bottom.append(add(c, (r * 0.9 * math.cos(th), -r * 0.5, r * 0.9 * math.sin(th))))
    p.fan(top, add(c, (0.0, r, 0.0)), slot, c)
    for i in range(n):
        j = (i + 1) % n
        p.quad(top[i], top[j], mid_ring[j], mid_ring[i], slot, c)
        p.quad(mid_ring[i], mid_ring[j], bottom[j], bottom[i], slot, c)
    p.fan(bottom, add(c, (0.0, -r * 0.9, 0.0)), slot, c)


def polar(th, r, y):
    """A point at radius r from the brazier's middle, at angle th in the ground, and height y (the code's cos and sin)."""
    return (r * math.cos(th), y, r * math.sin(th))


def brazier_part():
    p = Part("brazier")
    p.soft |= {"iron"}
    # three legs: each goes up from a curled foot to the bowl. The code has them at 0, 2.1 and 4.2 radians.
    leg = [(0.20, 0.90), (0.215, 0.80), (0.24, 0.62), (0.27, 0.44), (0.30, 0.26), (0.33, 0.12), (0.342, 0.055)]
    cx, cy, R = 0.375, 0.055, 0.033  # the curl at the foot
    for deg in (225, 270, 315, 360, 450):
        a = math.radians(deg)
        leg.append((cx + R * math.cos(a), cy + R * math.sin(a)))
    radii = [0.024, 0.023, 0.023, 0.022, 0.021, 0.020] + [0.019] * 6
    for i in range(3):
        th = i * 2.1
        path = [polar(th, r, y) for r, y in leg]
        section(p, path, radii, radii, "iron", n=6, ref=(0.0, 0.0, 1.0))
    # the tie, half-way up the legs
    hoop(p, (0.0, 0.5, 0.0), 0.255, 0.011, "iron", (1.0, 0.0, 0.0), (0.0, 0.0, 1.0), n=12, m=4)
    # the bottom ring and the floor the coals lie on
    hoop(p, (0.0, 0.93, 0.0), 0.2, 0.018, "iron", (1.0, 0.0, 0.0), (0.0, 0.0, 1.0), n=12, m=3)
    ring = [(0.2 * math.cos(TAU * i / 12), 0.93, 0.2 * math.sin(TAU * i / 12)) for i in range(12)]
    p.fan(ring, (0.0, 0.93, 0.0), "iron", (0.0, 0.8, 0.0))  # underside of the bottom: normal down
    floor = [(0.32 * math.cos(TAU * i / 16), 1.11, 0.32 * math.sin(TAU * i / 16)) for i in range(16)]
    p.fan(floor, (0.0, 1.11, 0.0), "iron~1", (0.0, 1.0, 0.0))  # the top of the floor: normal up
    # the basket: six bars from the bottom ring up to the rim, so the coals show between them
    for k in range(6):
        th = math.radians(30 + 60 * k)
        bar = [polar(th, r, y) for r, y in [(0.20, 0.93), (0.26, 1.00), (0.32, 1.10), (0.355, 1.20)]]
        section(p, bar, 0.015, 0.015, "iron~-1", n=5, ref=(0.0, 0.0, 1.0))
    # the thick rim
    hoop(p, (0.0, 1.22, 0.0), 0.36, 0.028, "iron~2", (1.0, 0.0, 0.0), (0.0, 0.0, 1.0), n=16, m=4)
    # rivets where the bars meet the rim
    for k in range(6):
        th = math.radians(30 + 60 * k)
        bead(p, polar(th, 0.36, 1.25), 0.016, "iron~2", n=5)
    return p


def sails_part():
    p = Part("sails")
    p.soft |= {"wood", "iron"}
    # the hub: the drawing's cylinder along z, from z -0.15 to 0.27, with iron bands
    section(p, [(0.0, 0.0, -0.15), (0.0, 0.0, 0.27)], [0.30, 0.24], [0.30, 0.24], "wood", n=10, ref=(1.0, 0.0, 0.0))
    section(p, [(0.0, 0.0, -0.12), (0.0, 0.0, -0.08)], 0.31, 0.31, "iron", n=12, ref=(1.0, 0.0, 0.0))
    section(p, [(0.0, 0.0, 0.20), (0.0, 0.0, 0.235)], 0.262, 0.262, "iron", n=12, ref=(1.0, 0.0, 0.0))
    for i in range(4):
        th = i * PI / 2
        T = spin(th)
        # a tapering stock from the hub to the tip (5.35 m), with flat faces
        section(p, [(0.0, 0.2, 0.0), (0.0, 2.8, 0.0), (0.0, 5.35, 0.0)], [0.10, 0.08, 0.055], [0.08, 0.062, 0.045],
                "wood", n=8, phase=0.5, ref=(1.0, 0.0, 0.0), T=T)
        # the iron strap that binds the root of the arm to the hub
        p.box(T((0.0, 0.75, 0.0)), (0.22, 0.05, 0.19), "iron", rot=(0.0, 0.0, th))
        # the lattice: eight rungs out from the stock, and the side rail that closes them
        for k in range(8):
            y = 1.0 + 0.6 * k
            p.box(T((0.45, y, 0.02)), (0.95, 0.06, 0.05), "wood~-2" if k % 2 else "wood", rot=(0.0, 0.0, th))
        p.box(T((0.9325, 3.1, 0.015)), (0.055, 4.3, 0.05), "wood~1", rot=(0.0, 0.0, th))
        # the canvas, over the lower part of the lattice, belly between the rungs, and seen from both sides
        ys = [0.95] + [1.0 + 0.3 * j for j in range(14)]
        xs = [0.05 + 0.88 * j / 4 for j in range(5)]

        def sag(x, y):
            u = (x - 0.05) / 0.88
            if y < 1.0 or y > 4.6:
                return 0.0
            bay = ((y - 1.0) % 0.6) / 0.6
            return -0.055 * math.sin(PI * bay) * math.sin(PI * u)

        for a in range(len(ys) - 1):
            for b in range(len(xs) - 1):
                corners = [(xs[b], ys[a]), (xs[b + 1], ys[a]), (xs[b + 1], ys[a + 1]), (xs[b], ys[a + 1])]
                pts = [(x, y, sag(x, y)) for x, y in corners]
                mid = (sum(q[0] for q in pts) / 4, sum(q[1] for q in pts) / 4, sum(q[2] for q in pts) / 4)
                for side in (0.3, -0.3):  # the back, then the front: a face is one-sided
                    inside = T((mid[0], mid[1], mid[2] + side))
                    p.quad(*[T(q) for q in pts], "canvas", inside)
        # the lacing: a cord across the side rail at each rung
        for k in range(7):
            y = 1.0 + 0.6 * k
            section(p, [(0.90, y - 0.05, -0.06), (0.955, y + 0.05, 0.05)], 0.008, 0.008, "cord", n=4,
                    ref=(0.0, 1.0, 0.0), T=T)
    return p


def lantern_part():
    p = Part("lantern")
    p.soft |= {"iron"}
    p.box((0.0, -0.18, 0.0), (0.27, 0.03, 0.27), "iron~1", chamfer=0.008)  # the base, with its lip
    p.box((0.0, 0.15, 0.0), (0.25, 0.03, 0.25), "iron~1", chamfer=0.008)   # the top plate
    for x in (-0.095, 0.095):
        for z in (-0.095, 0.095):
            p.box((x, 0.0, z), (0.026, 0.34, 0.026), "iron")             # the corner posts, from base to top plate
    for s in (-0.1, 0.1):  # a bar down the middle of each face, and two rails across each face
        p.box((0.0, 0.0, s), (0.012, 0.34, 0.016), "iron~-1")
        p.box((s, 0.0, 0.0), (0.016, 0.34, 0.012), "iron~-1")
        for y in (-0.13, 0.13):
            p.box((0.0, y, s), (0.19, 0.014, 0.01), "iron")
            p.box((s, y, 0.0), (0.01, 0.014, 0.19), "iron")
    # the cap: four pitched sides to a flat top, with a vent on it and a ring to hang it by. The room above the
    # drawing's top is small, so the cap is low and the ring sits in the vent.
    base, top = 0.16, 0.195
    corners = [(-0.13, -0.13), (0.13, -0.13), (0.13, 0.13), (-0.13, 0.13)]
    tops = [(-0.035, -0.035), (0.035, -0.035), (0.035, 0.035), (-0.035, 0.035)]
    for k in range(4):
        j = (k + 1) % 4
        b0 = (corners[k][0], base, corners[k][1])
        b1 = (corners[j][0], base, corners[j][1])
        t1 = (tops[j][0], top, tops[j][1])
        t0 = (tops[k][0], top, tops[k][1])
        p.quad(b0, b1, t1, t0, "iron~1", (0.0, 0.2, 0.0))
    t = [(x, top, z) for x, z in tops]
    p.quad(t[0], t[1], t[2], t[3], "iron~1", (0.0, 0.2, 0.0))
    section(p, [(0.0, 0.19, 0.0), (0.0, 0.21, 0.0)], 0.016, 0.016, "iron", n=6, ref=(1.0, 0.0, 0.0))
    hoop(p, (0.0, 0.215, 0.0), 0.011, 0.0035, "iron~2", (1.0, 0.0, 0.0), (0.0, 1.0, 0.0), n=10, m=3)
    return p


def pieces():
    return [brazier_part(), sails_part(), lantern_part()]
