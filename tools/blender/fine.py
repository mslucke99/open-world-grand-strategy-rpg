"""The detailed set, for computers that can spare it. Same names, slots, sizes and pivots as the plain set, which stays as
it is. build.py turns Part.fine on before calling these, so every loft, rope and ball here and in berta.py comes out rounder.
"""
import math

import berta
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
            p.quad((a, lid, -half(a)), (b, lid, -half(b)), (b, lid, half(b)), (a, lid, half(a)), "wood~%d" % [2, 0, 1, -1, 2][i], (0, 0, 0))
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
    p.tris = [(a, b, c, "sack" if slot in ("sack~1", "sack~-1") else slot) for a, b, c, slot in p.tris]  # one cloth, not patchwork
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

# ---------------------------------------------------------------- Berta

COLS, ROWS = 2, 2


def _grid():
    """Her face again, with a rounded step between every two points of the plain one, round it and up it."""
    round_ = [spline(berta.FACE[name], COLS) for name in berta.RINGS]
    cols = [spline([ring[j] for ring in round_], ROWS) for j in range(len(round_[0]))]
    return [[col[i] for col in cols] for i in range(len(cols[0]))]


def head():
    p = Part("head", seed=21)
    p.soft = {"skin", "blush", "lip"}
    grid = _grid()
    for s in (1, -1):
        rows = [[(x * s, y, z) for x, y, z in row] for row in grid]
        for i in range(1, len(rows)):
            hi = berta.RINGS[min((i - 1) // ROWS + 1, len(berta.RINGS) - 1)]
            for k in range(len(rows[0]) - 1):
                j = k // COLS
                a, b, c, d = rows[i - 1][k], rows[i - 1][k + 1], rows[i][k + 1], rows[i][k]
                mid = berta._mid(a, b, c, d)
                slot = "skin"
                if hi == "upper" and j == 2:
                    slot = "skin~-1"
                elif hi == "above" and j in (1, 2, 3):
                    slot = "skin~-1"
                p.quad(a, b, c, d, slot, berta._inside(mid))
        for k in range(len(rows[0]) - 1):
            p.tri(rows[-1][k], rows[-1][k + 1], (0, .338, .004), "skin", (0, .2, 0))
            p.tri(rows[0][k], rows[0][k + 1], (0, .055, .0), "skin~-2", (0, .2, 0))
    for s in (1, -1):
        berta.eye(p, s)
        ear = [(.112 * s, .128, .008), (.124 * s, .140, .022), (.126 * s, .178, .026), (.119 * s, .194, .010), (.114 * s, .176, -.008), (.112 * s, .146, -.008)]
        p.fan(ear, (.121 * s, .160, .008), "skin~-3", (.2 * s, .16, 0))
        p.tube(ear + ear[:1], .0042, "skin~-1", 5, caps=False)  # the rim of the ear
        p.ball((.0080 * s, .1080, -.1190), .0030, "lip~-8", 5, (1.0, 0.55, 0.8))
        p.ball((.0110 * s, .1150, -.1215), .0075, "skin", 6, (1.0, 0.8, 0.8))  # the wings of the nose
    # lips, thick in the middle and running out to the corners
    p.tube([(-.035, .0800, -.1035), (-.020, .0840, -.1125), (-.007, .0858, -.1150), (0, .0838, -.1150), (.007, .0858, -.1150), (.020, .0840, -.1125), (.035, .0800, -.1035)],
           [.0008, .0036, .0048, .0042, .0048, .0036, .0008], "lip~-1", 6)
    p.tube([(-.033, .0795, -.1035), (-.018, .0738, -.1122), (0, .0722, -.1148), (.018, .0738, -.1122), (.033, .0795, -.1035)], [.0008, .0048, .0058, .0048, .0008], "lip~1", 6)
    p.tube([(-.035, .0802, -.1045), (-.018, .0794, -.1152), (0, .0790, -.1170), (.018, .0794, -.1152), (.035, .0802, -.1045)], [.0008, .0016, .0018, .0016, .0008], "lip~-12", 4)
    berta.hair(p)
    berta.braid(p)
    berta.kettle(p)
    return p


def brow(name, s):
    """Its own piece, so that it can lift and knit as the carved one does. About the middle of the brow; s: -1 left, 1 right."""
    p = Part(name)
    p.soft = {"hair"}
    p.tube([(-.023 * s, -.003, .000), (-.012 * s, .000, -.002), (.004 * s, .0035, -.001), (.016 * s, .0030, .002), (.027 * s, -.003, .009)],
           [.0030, .0046, .0042, .0028, .0008], "hair~-2", 5)
    return p


def pieces():
    arms = [berta.arm(), berta.fore()]
    arms[0].ball((.014, -.004, 0), .068, "coat", 8, (1.0, 0.92, 1.0))  # a round shoulder under the cloth
    a, f = arms
    return [head(), berta.body(), berta.leg(), a, f, a.mirrored("arm_r"), f.mirrored("fore_r"), brow("brow_l", -1), brow("brow_r", 1)]
