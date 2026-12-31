"""The detailed props (Berta is in fine_berta.py), for computers that can spare it. Same names, slots, sizes and pivots as the plain set, which stays as
it is. build.py turns Part.fine on before calling these, so every loft, rope and ball here and in berta.py comes out rounder.
"""
import math

import props
from kit import Part, add, mul, spline

TAU = math.tau


def barrel():
    p = Part("barrel", seed=3)
    tall, staves, lid, wall = 0.82, 16, 0.765, 0.026

    def r(y): return 0.262 + 0.070 * math.sin(math.pi * min(max(y / tall, 0.02), 0.98)) ** 0.75

    def at(y, a, off=0.0): return (math.cos(a) * (r(y) + off), y, math.sin(a) * (r(y) + off))

    heights = [0.0, 0.07, 0.24, 0.58, 0.75, tall]
    for i in range(staves):
        a0, a1 = TAU * i / staves, TAU * (i + 1) / staves
        tone = [1, 3, 0, 4, 2, 0][i % 6]
        # a dark seam, the face of the plank, the other seam
        cols = [(a0, -0.012), (a0 + (a1 - a0) * 0.09, 0.002), (a0 + (a1 - a0) * 0.91, 0.002), (a1, -0.012)]
        grain = [-4, tone, -4]
        for j in range(1, len(heights)):
            y0, y1 = heights[j - 1], heights[j]
            for k in range(len(cols) - 1):
                p.quad(at(y0, *cols[k]), at(y0, *cols[k + 1]), at(y1, *cols[k + 1]), at(y1, *cols[k]), "wood~%d" % grain[k], (0, (y0 + y1) / 2, 0))

        def inner(y, a): return (math.cos(a) * (r(tall) - wall), y, math.sin(a) * (r(tall) - wall))
        for k in range(len(cols) - 1):
            b0, b1 = cols[k], cols[k + 1]
            p.quad(at(tall, *b0), at(tall, *b1), inner(tall, b1[0]), inner(tall, b0[0]), "wood~4", (0, 0.4, 0))
            m = (b0[0] + b1[0]) / 2
            p.quad(inner(tall, b0[0]), inner(tall, b1[0]), inner(lid, b1[0]), inner(lid, b0[0]), "wood~-3", (math.cos(m) * 0.9, lid, math.sin(m) * 0.9))
        p.tri(at(0.004, a0), at(0.004, a1), (0, 0.004, 0), "wood~-4", (0, 0.4, 0))
    # the lid: five planks with a shadow between them, and two pegs
    rl = r(tall) - wall
    cuts = [-rl, -rl * 0.62, -rl * 0.21, rl * 0.21, rl * 0.62, rl]

    def half(x): return math.sqrt(max(rl * rl - x * x, 0.0004))
    for i in range(5):
        x0, x1 = cuts[i] + 0.003, cuts[i + 1] - 0.003
        xs = [x0 + (x1 - x0) * k / 4.0 for k in range(5)]
        for k in range(4):
            a, b = xs[k], xs[k + 1]
            for s in (-1, 1):
                p.quad((a, lid, s * half(a)), (b, lid, s * half(b)), (b, lid, 0.0), (a, lid, 0.0), "wood~%d" % [2, 0, 1, -1, 2][i], (0, 0, 0))
    p.fan([(math.cos(TAU * i / 32) * rl, lid - 0.005, math.sin(TAU * i / 32) * rl) for i in range(32)], (0, lid - 0.005, 0), "wood~-7", (0, 0, 0))
    for x, z in ((-0.10, 0.07), (0.11, -0.09)):
        p.box((x, lid + 0.001, z), (0.022, 0.006, 0.022), "wood~-4", chamfer=0.002)
    # hoops with their edges turned, and a rivet where each one laps
    for n, (y, h) in enumerate(((0.035, 0.048), (0.205, 0.036), (0.585, 0.036), (0.735, 0.048))):
        for i in range(staves):
            a0, a1 = TAU * i / staves, TAU * (i + 1) / staves
            cols = [(a0, 0.003), ((a0 + a1) / 2, 0.012), (a1, 0.003)]
            rows = [(y - h / 2, -0.003, "iron~-4"), (y - h / 2 + 0.006, 0.004, "iron"), (y + h / 2 - 0.006, 0.004, "iron~5"), (y + h / 2, -0.003, "iron~5")]
            for j in range(3):
                (y0, d0, slot), (y1, d1, _s) = rows[j], rows[j + 1]
                for k in range(2):
                    (b0, o0), (b1, o1) = cols[k], cols[k + 1]
                    p.quad(at(y0, b0, o0 + d0), at(y0, b1, o1 + d0), at(y1, b1, o1 + d1), at(y1, b0, o0 + d1), slot, (0, y, 0))
        a = TAU * ((n * 5 + 2) + 0.5) / staves
        for da in (-0.07, 0.07):
            p.box(at(y, a + da, 0.014), (0.014, 0.014, 0.014), "iron~6", (0, -(a + da), 0))
    # the bung, in its collar
    p.tube([(0, 0.44, -r(0.44) + 0.01), (0, 0.44, -r(0.44) - 0.008)], 0.044, "wood~-5", 8)
    p.tube([(0, 0.44, -r(0.44) - 0.004), (0, 0.44, -r(0.44) - 0.030)], [0.030, 0.026], "wood~-1", 8)
    return p


def crate():
    p = Part("crate", seed=5)
    p.box((0, 0.45, 0), (0.90, 0.82, 0.90), "wood~-6")
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box((sx * 0.45, 0.45, sz * 0.45), (0.13, 0.90, 0.13), "wood", chamfer=0.020)
            for y in (0.035, 0.865):  # iron shoes at the corners
                p.box((sx * 0.452, y, sz * 0.452), (0.138, 0.070, 0.138), "iron~1")
    for face in range(4):
        ry = face * math.pi / 2

        def out(x, y, z):
            return (x * math.cos(ry) + z * math.sin(ry), y, -x * math.sin(ry) + z * math.cos(ry))

        def nail(x, y, z):
            p.box(out(x, y, z), (0.022, 0.022, 0.012), "iron~4", (0, ry, 0.785))

        def grain(x, y, z, w):
            p.box(out(x, y, z), (w, 0.006, 0.003), "wood~-1", (0, ry, p.r.uniform(-0.02, 0.02)))

        for k, y in enumerate((0.16, 0.45, 0.74)):
            tilt = p.r.uniform(-0.006, 0.006)
            p.box(out(0, y + tilt, 0.468), (0.76, 0.266, 0.035), "wood~%d" % [3, 4, 2][(k + face) % 3], (0, ry, 0), chamfer=0.011)
            grain(p.r.uniform(-0.16, 0.16), y + p.r.uniform(-0.09, 0.09), 0.486, p.r.uniform(0.10, 0.30))
            for x in (-0.33, 0.33):
                nail(x, y + tilt, 0.488)
        lean = math.atan2(0.62, 0.66) * (1 if face % 2 else -1)
        p.box(out(0, 0.45, 0.492), (0.92, 0.090, 0.022), "wood~1", (0, ry, lean), chamfer=0.007)
        for y in (0.045, 0.855):
            p.box(out(0, y, 0.475), (0.86, 0.090, 0.052), "wood~0", (0, ry, 0), chamfer=0.012)
    for i in range(4):
        x = -0.33 + i * 0.22
        p.box((x, 0.888, 0), (0.212, 0.035, 0.84), "wood~%d" % [3, 5, 2, 4][i], chamfer=0.010)
        p.box((x + p.r.uniform(-0.06, 0.06), 0.906, p.r.uniform(-0.2, 0.2)), (0.005, 0.003, p.r.uniform(0.12, 0.34)), "wood~-1")
    for z in (-0.29, 0.29):
        p.box((0, 0.915, z), (0.90, 0.028, 0.075), "wood", chamfer=0.008)
        for x in (-0.33, -0.11, 0.11, 0.33):
            p.box((x, 0.932, z), (0.022, 0.010, 0.022), "iron~4", (0, 0.785, 0))
    return p


def sack():
    p = props.sack()
    p.hewn = 0  # one cloth, not patchwork
    p.tris = [t for t in p.tris if t[3].partition("~")[0] != "sack" or min(q[1] for q in t[:3]) > 0.49]  # keep the gathered top
    # the belly again, with the folds that run down from where it is tied
    rows = spline([(0.0, 0.000, 0.255, 0.235, 0.00), (0.0, 0.035, 0.350, 0.320, 0.02), (0.010, 0.140, 0.368, 0.338, 0.03), (0.0, 0.265, 0.318, 0.290, 0.11),
                   (-0.012, 0.370, 0.228, 0.205, 0.22), (-0.018, 0.445, 0.112, 0.104, 0.26), (-0.020, 0.478, 0.060, 0.056, 0.05)], 2)
    n = 28

    def at(row, i):
        x, y, rx, rz, deep = row
        a = math.tau * i / n
        fold = abs(math.sin(a * 3.5 + 0.9 + y * 2.0)) - 0.65
        k = 1.0 + deep * fold + 0.018 * math.sin(a * 5.0 + y * 31.0)
        return (x + math.cos(a) * rx * k, y, math.sin(a) * rz * k)

    for j in range(1, len(rows)):
        mid = (rows[j][0], (rows[j - 1][1] + rows[j][1]) / 2, 0.0)
        for i in range(n):
            crease = rows[j][1] > 0.27 and abs(math.sin((i + 0.5) / n * math.tau * 3.5 + 0.9 + rows[j][1] * 2.0)) < 0.3
            p.quad(at(rows[j - 1], i), at(rows[j - 1], i + 1), at(rows[j], i + 1), at(rows[j], i), "sack~-2" if crease else "sack", mid)
    p.fan([at(rows[0], i) for i in range(n)], (0, 0, 0), "sack~-4", (0, 0.1, 0))
    # a second turn of cord, and the seam down one side
    p.loft([(-0.021, 0.503, -0.006, 0.072, 0.068), (-0.021, 0.514, -0.006, 0.072, 0.068)], "cord", 9)
    seam = [(0.258, 0.040, 0.0), (0.374, 0.140, 0.004), (0.324, 0.265, 0.0), (0.224, 0.370, -0.004), (0.096, 0.446, -0.006)]
    p.tube(seam, 0.006, "sack~-5", 4)
    for i, q in enumerate(spline(seam, 3)[1:-1]):
        p.tube([add(q, (0.002, 0.008, -0.018)), add(q, (0.006, -0.008, 0.018))], 0.0035, "cord", 4)
    return p


def stool():
    p = props.stool()
    # rings of the wood on the seat, and the wedged ends of the legs coming through it
    for rad, slot in ((0.165, "oak~-3"), (0.105, "oak~-2"), (0.052, "oak~-3")):
        for i in range(28):
            a0, a1 = TAU * i / 28, TAU * (i + 1) / 28

            def at(a, rr): return (math.cos(a) * rr + 0.018, 0.5188, math.sin(a) * rr * 0.93 - 0.012)
            p.quad(at(a0, rad), at(a1, rad), at(a1, rad - 0.005), at(a0, rad - 0.005), slot, (0, 0, 0))
    for i in range(3):
        a = TAU * i / 3 + 0.4
        x, z = math.cos(a) * 0.12, math.sin(a) * 0.12
        p.box((x, 0.5195, z), (0.050, 0.004, 0.050), "wood~-2", (0, -a, 0))
        p.box((x, 0.522, z), (0.052, 0.004, 0.008), "oak~3", (0, -a, 0))
        foot = (math.cos(a) * 0.20, 0.0, math.sin(a) * 0.20)
        top = (x, 0.46, z)
        swell = add(foot, mul((top[0] - foot[0], top[1], top[2] - foot[2]), 0.62))
        p.ball(swell, 0.040, "wood~1", 4, (1.0, 0.6, 1.0))
    return p


def pot():
    p = props.pot()
    for y, rr, thick, slot in ((0.140, 0.153, 0.006, "glaze~-6"), (0.298, 0.096, 0.008, "glaze~2")):
        ring = [(math.cos(TAU * i / 16) * rr, y, math.sin(TAU * i / 16) * rr) for i in range(17)]
        for i in range(16):
            was, Part.fine = Part.fine, False  # round enough as it is
            p.tube([ring[i], ring[i + 1]], thick, slot, 4, caps=False)
            Part.fine = was
    return p


ALL = {"barrel": barrel, "crate": crate, "sack": sack, "stool": stool, "pot": pot}

