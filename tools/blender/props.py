"""The things that stand about in rooms and yards. Sizes match the drawings in src/gfx that they replace."""
import math

from kit import Part, add, turn


def barrel():
    p = Part("barrel", seed=3)
    tall, staves = 0.82, 12

    def r(y): return 0.262 + 0.070 * math.sin(math.pi * min(max(y / tall, 0.02), 0.98)) ** 0.75

    heights = [0.0, 0.09, 0.24, 0.41, 0.58, 0.73, tall]
    lid, wall = 0.765, 0.026
    for i in range(staves):
        a0, a1 = math.tau * i / staves, math.tau * (i + 1) / staves
        slot = "wood~%d" % [1, 3, 0, 4, 2, 0][i % 6]
        def at(y, a, off=0.0): return (math.cos(a) * (r(y) + off), y, math.sin(a) * (r(y) + off))
        cols = [(a0, -0.007), ((a0 + a1) / 2, 0.003), (a1, -0.007)]  # a plank is a little proud in its middle
        for j in range(1, len(heights)):
            y0, y1 = heights[j - 1], heights[j]
            for k in range(2):
                p.quad(at(y0, cols[k][0], cols[k][1]), at(y0, cols[k + 1][0], cols[k + 1][1]), at(y1, cols[k + 1][0], cols[k + 1][1]), at(y1, cols[k][0], cols[k][1]), slot, (0, (y0 + y1) / 2, 0))
        # the rim that stands above the lid
        inner = lambda y, a: (math.cos(a) * (r(tall) - wall), y, math.sin(a) * (r(tall) - wall))
        for k in range(2):
            b0, b1 = cols[k], cols[k + 1]
            p.quad(at(tall, b0[0], b0[1]), at(tall, b1[0], b1[1]), inner(tall, b1[0]), inner(tall, b0[0]), "wood~4", (0, 0.4, 0))
            out = lambda a: (math.cos(a) * 0.9, lid, math.sin(a) * 0.9)
            p.quad(inner(tall, b0[0]), inner(tall, b1[0]), inner(lid, b1[0]), inner(lid, b0[0]), "wood~-3", out((b0[0] + b1[0]) / 2))
        p.tri(at(0.004, a0), at(0.004, a1), (0, 0.004, 0), "wood~-4", (0, 0.4, 0))
    # four planks for a lid
    rl = r(tall) - wall
    cuts = [-rl, -rl * 0.5, 0.0, rl * 0.5, rl]
    for i in range(4):
        x0, x1 = cuts[i] + 0.004, cuts[i + 1] - 0.004
        xs = [x0 + (x1 - x0) * k / 3.0 for k in range(4)]
        half = lambda x: math.sqrt(max(rl * rl - x * x, 0.0004))
        for k in range(3):
            a, b = xs[k], xs[k + 1]
            for s in (-1, 1):
                p.quad((a, lid, s * half(a)), (b, lid, s * half(b)), (b, lid, 0.0), (a, lid, 0.0), "wood~%d" % [2, 0, 1, -1][i], (0, 0, 0))
    p.fan([(math.cos(math.tau * i / staves) * rl, lid - 0.004, math.sin(math.tau * i / staves) * rl) for i in range(staves)], (0, lid - 0.004, 0), "wood~-6", (0, 0, 0))  # the dark between them
    # hoops, bent over the same faces as the planks so that they never cut into them
    for y, h in ((0.035, 0.045), (0.205, 0.035), (0.585, 0.035), (0.735, 0.045)):
        for i in range(staves):
            a0, a1 = math.tau * i / staves, math.tau * (i + 1) / staves
            def at(yy, a, off): return (math.cos(a) * (r(yy) + off), yy, math.sin(a) * (r(yy) + off))
            y0, y1 = y - h / 2, y + h / 2
            cols = [(a0, 0.004), ((a0 + a1) / 2, 0.014), (a1, 0.004)]
            for k in range(2):
                (b0, o0), (b1, o1) = cols[k], cols[k + 1]
                p.quad(at(y0, b0, o0), at(y0, b1, o1), at(y1, b1, o1), at(y1, b0, o0), "iron", (0, y, 0))
                p.quad(at(y1, b0, o0), at(y1, b1, o1), at(y1, b1, o1 - 0.016), at(y1, b0, o0 - 0.016), "iron~3", (0, 0, 0))

    # the bung
    p.tube([(0, 0.44, -r(0.44) + 0.01), (0, 0.44, -r(0.44) - 0.028)], 0.030, "wood~-3", 7)
    return p


def crate():
    """One unit across and 0.9 tall; the game scales it."""
    p = Part("crate", seed=5)
    p.box((0, 0.45, 0), (0.90, 0.82, 0.90), "wood~-5")  # the dark inside, seen between the planks
    post = 0.13
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box((sx * 0.45, 0.45, sz * 0.45), (post, 0.90, post), "wood", chamfer=0.018)
    for face in range(4):
        ry = face * math.pi / 2
        def out(x, y, z): return turn((x, y, z), 0, ry, 0)
        for k, y in enumerate((0.16, 0.45, 0.74)):
            tilt = p.r.uniform(-0.006, 0.006)
            p.box(out(0, y + tilt, 0.468), (0.76, 0.262, 0.035), "wood~%d" % [3, 4, 2][(k + face) % 3], (0, ry, 0))
            for x in (-0.33, 0.33):  # nail heads
                p.quad(out(x - 0.014, y - 0.014, 0.4865), out(x + 0.014, y - 0.014, 0.4865), out(x + 0.014, y + 0.014, 0.4865), out(x - 0.014, y + 0.014, 0.4865), "iron", out(0, y, 0))
        lean = math.atan2(0.62, 0.66) * (1 if face % 2 else -1)
        p.box(out(0, 0.45, 0.492), (0.92, 0.085, 0.022), "wood~1", (0, ry, lean))
        for y in (0.045, 0.855):
            p.box(out(0, y, 0.475), (0.86, 0.085, 0.052), "wood~0", (0, ry, 0))
    for i in range(4):
        p.box((-0.33 + i * 0.22, 0.888, 0), (0.21, 0.035, 0.84), "wood~%d" % [3, 5, 2, 4][i])
    for z in (-0.29, 0.29):
        p.box((0, 0.915, z), (0.90, 0.028, 0.075), "wood")
    return p


def sack():
    """Sits on its bottom, about 0.56 tall."""
    p = Part("sack", seed=11, hewn=1)
    p.loft([(0, 0.0, 0, 0.255, 0.235), (0.004, 0.035, 0, 0.350, 0.320), (0.010, 0.140, 0.004, 0.368, 0.338), (0, 0.265, 0, 0.318, 0.290),
            (-0.012, 0.370, -0.004, 0.228, 0.205), (-0.018, 0.445, -0.006, 0.112, 0.104), (-0.020, 0.478, -0.006, 0.060, 0.056)], "sack", 11, rough=0.055)
    p.loft([(-0.021, 0.470, -0.006, 0.074, 0.070), (-0.021, 0.500, -0.006, 0.074, 0.070)], "cord", 9)
    # what is left over above the cord stands up in folds
    n = 11
    low = [(-0.020 + math.cos(math.tau * i / n) * 0.060, 0.492, -0.006 + math.sin(math.tau * i / n) * 0.056) for i in range(n)]
    high = [(-0.028 + math.cos(math.tau * i / n) * (0.135 if i % 2 else 0.075), 0.548 + (0.030 if i % 2 else 0.0) + p.r.uniform(-0.012, 0.012),
             -0.006 + math.sin(math.tau * i / n) * (0.118 if i % 2 else 0.066)) for i in range(n)]
    for i in range(n):
        k = (i + 1) % n
        p.quad(low[i], low[k], high[k], high[i], "sack~1", (-0.02, 0.45, 0))
        p.tri(high[i], high[k], (-0.022, 0.510, -0.006), "sack~-3", (-0.02, 0.40, 0))
    p.tube([(0.050, 0.486, -0.025), (0.095, 0.452, -0.075), (0.108, 0.390, -0.150)], [0.011, 0.010, 0.009], "cord", 5)
    return p


def stool():
    p = Part("stool", seed=7)
    p.loft([(0, 0.450, 0, 0.205, 0.205), (0, 0.466, 0, 0.232, 0.232), (0, 0.502, 0, 0.232, 0.232), (0, 0.518, 0, 0.212, 0.212)], "oak", 12, phase=0.5)
    feet = []
    for i in range(3):
        a = math.tau * i / 3 + 0.4
        top = (math.cos(a) * 0.12, 0.46, math.sin(a) * 0.12)
        foot = (math.cos(a) * 0.20, 0.0, math.sin(a) * 0.20)
        p.tube([foot, top], [0.026, 0.034], "wood~1", 6)
        feet.append((foot[0] * 0.86, 0.14, foot[2] * 0.86))
    for i in range(3):
        p.tube([feet[i], feet[(i + 1) % 3]], 0.015, "wood~-1", 5, caps=False)
    return p


def pot():
    """A jug with a handle, 0.30 tall. Its glaze is whatever colour the caller wants."""
    p = Part("pot", seed=13)
    sides = 12
    p.loft([(0, 0.000, 0, 0.082, 0.082), (0, 0.012, 0, 0.092, 0.092), (0, 0.070, 0, 0.145, 0.145), (0, 0.140, 0, 0.152, 0.152)], "glaze", sides, caps=False)
    p.loft([(0, 0.140, 0, 0.152, 0.152), (0, 0.172, 0, 0.140, 0.140)], "glaze~-4", sides, caps=False)
    p.loft([(0, 0.172, 0, 0.140, 0.140), (0, 0.215, 0, 0.095, 0.095), (0, 0.262, 0, 0.078, 0.078), (0, 0.298, 0, 0.104, 0.104)], "glaze~1", sides, caps=False)
    for i in range(sides):
        a0, a1 = math.tau * i / sides, math.tau * (i + 1) / sides
        def at(a, rr, y): return (math.cos(a) * rr, y, math.sin(a) * rr)
        p.quad(at(a0, 0.104, 0.298), at(a1, 0.104, 0.298), at(a1, 0.082, 0.298), at(a0, 0.082, 0.298), "glaze~3", (0, 0, 0))
        p.tri(at(a0, 0.082, 0.298), at(a1, 0.082, 0.298), (0, 0.235, 0), "glaze~-8", (0, 0.0, 0))  # down into it
    p.fan([(math.cos(math.tau * i / sides) * 0.082, 0.0, math.sin(math.tau * i / sides) * 0.082) for i in range(sides)], (0, 0, 0), "glaze~-5", (0, 0.1, 0))
    p.tube([(0.088, 0.270, 0), (0.160, 0.282, 0), (0.205, 0.235, 0), (0.195, 0.165, 0), (0.138, 0.115, 0)], [0.020, 0.019, 0.018, 0.017, 0.022], "glaze~1", 6)
    return p


ALL = {"barrel": barrel, "crate": crate, "sack": sack, "stool": stool, "pot": pot}
