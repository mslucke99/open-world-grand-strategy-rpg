"""The cloth of a ridge tent and of the captain's pavilion, written to match src/gfx/sites.gd tent() and pavilion().

The tent is made at its nominal size (2.9 x 2.2 x 3.7, origin on the ground at its centre, the ridge along z). The game
stretches it to the size it is given, so one part serves every tent. The poles and guy ropes stay in the code, since they
follow the ground. The pavilion is made at its real size, with its entrance open on the side facing +z.

Paint slots: `cloth` (the tent's colour), `canvas` (the pavilion's second colour), `mark` (the band and the stripe), and
`tent_dark` (the door). The darker faces use the same slot with a step, as in the code. See README.md here.
Into assets/parts/fine/tents.glb.
"""
import math

from kit import Part

NOMINAL = (2.9, 2.2, 3.7)
UP = (0.0, 1.0, 0.0)


def tent_part():
    p = Part("tent")
    hx, hz = NOMINAL[0] * 0.5, NOMINAL[2] * 0.5
    inside = (0.0, NOMINAL[1] * 0.35, 0.0)
    n = 4
    for i in range(n):  # the cloth sags between its poles
        z0 = -hz + NOMINAL[2] * i / n
        z1 = -hz + NOMINAL[2] * (i + 1) / n
        y0 = NOMINAL[1] - math.sin(math.pi * i / n) * 0.16
        y1 = NOMINAL[1] - math.sin(math.pi * (i + 1) / n) * 0.16
        for s in (-1, 1):
            a = (0.0, y0, z0)
            c = (0.0, y1, z1)
            a1 = (s * hx * 0.56, NOMINAL[1] * 0.40, z0)
            c1 = (s * hx * 0.56, NOMINAL[1] * 0.40, z1)
            a2 = (s * hx, 0.02, z0)
            c2 = (s * hx, 0.02, z1)
            tint = "cloth~-2" if i % 2 else "cloth"
            for t in ((a, c, a1), (c, c1, a1), (a1, c1, a2), (c1, c2, a2)):
                p.tri(t[0], t[1], t[2], tint, inside)
                mid = tuple((t[0][k] + t[1][k] + t[2][k]) / 3.0 for k in range(3))
                back = tuple(mid[k] + (mid[k] - inside[k]) * 2.0 for k in range(3))
                p.tri(t[0], t[1], t[2], "cloth~-15", back)  # the underside, darkened by 0.45
    back_c = [(-hx, 0.02, -hz), (hx, 0.02, -hz), (0.0, NOMINAL[1], -hz)]
    p.tri(back_c[0], back_c[1], back_c[2], "cloth~-3", inside)
    top = (0.0, NOMINAL[1], hz)
    p.tri((-hx, 0.02, hz), (-hx * 0.28, 0.02, hz), top, "cloth~-1", inside)
    p.tri((hx, 0.02, hz), (hx * 0.72, 0.02, hz + 0.45), top, "cloth~-1", inside)
    door_top = (top[0], top[1] - 0.1, top[2] - 0.12)
    p.tri((-hx * 0.4, 0.03, hz - 0.12), (hx * 0.8, 0.03, hz - 0.12), door_top, "tent_dark", inside)
    return p


def pavilion_part():
    p = Part("pavilion")
    n = 10
    r = 2.7
    R = r * 1.12
    peak = (0.0, 4.5, 0.0)
    for i in range(n):
        a0 = 2 * math.pi * i / n
        a1 = 2 * math.pi * (i + 1) / n
        f0 = (math.cos(a0), math.sin(a0))
        f1 = (math.cos(a1), math.sin(a1))
        c = "cloth" if i % 2 == 0 else "canvas"
        o0 = (f0[0] * R, 2.15, f0[1] * R)
        o1 = (f1[0] * R, 2.15, f1[1] * R)
        mid = ((f0[0] + f1[0]) * 0.5 * R, 1.75, (f0[1] + f1[1]) * 0.5 * R)
        p.tri(o0, o1, peak, c, UP)
        p.tri(o0, o1, mid, "mark", UP)
        if i == 2:
            continue  # the way in
        for near, far, k in ((f0, f1, 0.0), (f1, f0, 1.0)):
            lo = -0.25 if k == 0.0 else 2.15
            hi = 2.15 if k == 0.0 else -0.25
            p.tri((near[0] * r, lo, near[1] * r), (far[0] * r, lo, far[1] * r), (near[0] * r, hi, near[1] * r), c + "~-2", UP)
    return p


def pieces():
    return [tent_part(), pavilion_part()]
