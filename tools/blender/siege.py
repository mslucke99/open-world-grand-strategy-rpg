"""Siege engines and an awning: the ram, the counterweight thrower, the mantlet (a screen of planks to shoot from behind) and
the striped awning over a stall or a ship. Written to match src/gfx/sites.gd, so a part placed with the same yaw stands where
the drawing did. See README.md here. Into assets/parts/fine/siege.glb.

The ram and thrower keep the code's own orientation: the ram's head is towards -z, the thrower throws towards -z.
The awning is drawn at its nominal size (3.8 wide, 2.6 deep), and the game stretches it to the size it is given.
"""
import math

from kit import Part
from outdoor import wheel as wheel_geometry


def ram_part():
    p = Part("ram")
    for x in (-1.55, 1.55):
        for z in (-1.0, 1.0):
            wheel_geometry(p, (x, 0.55, z * 2.1), 0.55)
    for z in (-1.0, 1.0):
        p.tube([(-1.55, 0.55, z * 2.1), (1.55, 0.55, z * 2.1)], 0.08, "wood~-7", sides=6)
    for x in (-1, 1):
        p.box((x * 1.35, 0.7, 0.0), (0.24, 0.24, 6.2), "wood~-3")
        for z in (-2.6, 0.0, 2.6):
            p.tube([(x * 1.35, 0.7, z), (0.0, 3.0, z)], [0.11, 0.09], "wood", sides=5)
        for i in range(7):
            for k in range(2):
                p.box((x * (0.42 + k * 0.72), 2.62 - k * 1.02, (i - 3) * 0.92), (0.07, 1.32, 1.02),
                      ["wood", "wood~-2", "wood~-5", "wood~-7"][(i * 2 + k) % 4], rot=(0.0, 0.0, x * 0.61))
    # the beam, its iron head, and the cords that hold the cloth
    p.tube([(0.0, 1.25, 3.2), (0.0, 1.25, -3.4)], [0.36, 0.40], "wood~-3", sides=10)
    p.tube([(0.0, 1.25, -3.3), (0.0, 1.25, -4.0)], [0.44, 0.30], "steel~-8", sides=10)
    for z in (-2.0, 0.0, 2.0):
        p.tube([(0.0, 1.6, z), (0.0, 2.95, z)], 0.025, "sack~-2", sides=4)
    return p


def thrower_part():
    p = Part("thrower")
    tip = (0.0, 0.9, 5.6)
    heel = (0.0, 5.6, -1.9)
    for x in (-1, 1):
        p.box((x * 1.2, 0.22, 0.0), (0.36, 0.36, 6.4), "wood~-3")
        for z in (-1.7, 1.7):
            p.tube([(x * 1.2, 0.3, z), (x * 1.0, 4.3, 0.0)], [0.17, 0.13], "wood", sides=6)
        p.box((x * 1.2, 1.5, 0.0), (0.14, 0.14, 2.5), "wood~1")
    for z in (-2.9, 0.0, 2.9):
        p.box((0.0, 0.26, z), (2.8, 0.26, 0.32), "wood")
    p.tube([(-1.2, 4.25, 0.0), (1.2, 4.25, 0.0)], 0.13, "iron", sides=8)  # the axle
    p.tube([heel, tip], [0.22, 0.10], "wood~1", sides=7)  # the arm
    p.box((heel[0], heel[1] - 1.0, heel[2]), (1.5, 1.3, 1.2), "wood~-7")  # the counterweight box
    for i in range(6):
        at = (heel[0] + ((i % 3) - 1) * 0.42, heel[1] - 0.30, heel[2] + (i // 3) * 0.5 - 0.25)
        p.ball(at, 0.27, "stone" if i == 0 else "stone~-%d" % round(i * 5 / 3), seg=6)
    for x in (-1, 1):
        p.tube([heel, (heel[0] + x * 0.65, heel[1] - 0.45, heel[2])], 0.05, "iron", sides=4)
    p.tube([tip, (0.0, 0.35, 2.6)], 0.03, "sack~-2", sides=4)  # the sling's rope
    p.ball((0.0, 0.45, 2.4), 0.36, "stone", seg=7)  # the stone in the sling
    for i in range(6):
        at = (2.6 + (i % 3) * 0.6, 0.26 + (0.45 if i > 4 else 0.0), 1.6 + (i // 3) * 0.6)
        p.ball(at, 0.34, ["stone", "stone~-2", "stone~-5"][i % 3], seg=7)  # the stones waiting to be thrown
    return p


def mantlet_part():
    """Shoots from behind it: +z is where the arrows come from."""
    p = Part("mantlet")
    for i in range(5):
        p.box(((i - 2) * 0.42, 0.95, 0.0), (0.40, 1.9 + 0.12 * (i % 2), 0.10), ["wood", "wood~-2", "wood~-5"][i % 3], rot=(-0.22, 0.0, 0.0))
    for y in (0.5, 1.4):
        p.box((0.0, y, -0.1), (2.1, 0.13, 0.09), "wood~-8", rot=(-0.22, 0.0, 0.0))
    for s in (-1, 1):
        p.tube([(s * 0.8, 1.5, -0.2), (s * 0.8, 0.0, -1.15)], 0.05, "wood~-6", sides=4)
    for q in ((-0.5, 1.2, 0.5), (0.3, 0.8, 0.45), (0.7, 1.5, 0.4)):  # arrows that were sent back
        p.tube([(q[0], q[1], 0.0), (q[0] + 0.05, q[1] + 0.16, q[2])], 0.014, "linen", sides=3)
    return p


def awning_part():
    """Stripes of the cloth colour (`cloth`, which the caller paints) and white, sloping to the front, with a scalloped edge."""
    p = Part("awning")
    w, d, n = 3.8, 2.6, 8
    for i in range(n):
        x = (i - (n - 1) * 0.5) * w / n
        slot = "cloth" if i % 2 == 0 else "white"
        p.box((x, 2.62, 0.0), (w / n + 0.005, 0.045, d * 1.03), slot, rot=(0.20, 0.0, 0.0))
        for k in range(2):
            xk = x + (k - 0.5) * w / n * 0.5
            p.tube([(xk, 2.40, d * 0.505), (xk, 2.40, d * 0.505 + 0.03)], w / n * 0.27, slot, sides=8)
    for sx in (-1, 1):
        p.tube([(sx * w * 0.47, -0.4, d * 0.44), (sx * w * 0.47, 2.55, d * 0.44)], [0.05, 0.045], "wood", sides=6)
        p.tube([(sx * w * 0.47, -0.4, -d * 0.44), (sx * w * 0.47, 2.92, -d * 0.44)], [0.05, 0.045], "wood", sides=6)
    return p


def pieces():
    return [ram_part(), thrower_part(), mantlet_part(), awning_part()]
