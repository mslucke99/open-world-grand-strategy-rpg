"""The foxglove and the bush: the two plants the others are measured by. Into assets/parts/fine/glade.glb. See README.md, "Plants"."""
import math
import random

from kit import Part, add
from green import TAU, GOLDEN, UP, way, bend, leaf, stem, bell, bud, blossom, bush


def foxglove(name, seed, spikes):
    """Broad grey-green leaves in a rosette, and above it spikes of bells that open from the bottom up, buds at the top."""
    rng = random.Random(seed)
    p = Part(name, seed)
    for k in range(11):  # the rosette: the low leaves are long and lie out, the upper ones are short and stand up
        t = k / 10
        leaf(p, (0.0, 0.02 + t * 0.10, 0.0), way(k * GOLDEN, 0.35 + t * 0.6), 0.40 - t * 0.16, 0.15 - t * 0.05,
             "leaf~%d" % rng.randint(-2, 2), droop=1.0 - t * 0.3, fold=0.22, widest=0.5, tip="leaf_high")
    for n, (x, z, tall) in enumerate(spikes):
        lean = way(rng.uniform(0, TAU), 1.45)
        pts = bend((x * 0.3, 0.0, z * 0.3), add(lean, (x * 0.35, 0.0, z * 0.35)), tall, rng.uniform(0.05, 0.16), 4)
        stem(p, pts, 0.014, 0.005, "stem", sides=4)

        def on(t):
            f = min(t, 0.999) * 4
            a, b = pts[int(f)], pts[int(f) + 1]
            return tuple(a[i] + (b[i] - a[i]) * (f - int(f)) for i in range(3))

        for k in range(4):  # a few leaves up the stalk
            leaf(p, on(0.12 + k * 0.07), way(k * GOLDEN + n, 0.5), 0.17 - k * 0.025, 0.06, "leaf", droop=0.9, steps=2)
        bells = int(tall * 18)
        for k in range(bells):  # the bells lean to one side, as they do, and grow smaller and paler upwards
            t = k / (bells - 1)
            a = n * 2.0 + math.sin(k * GOLDEN) * 1.9
            size = 0.075 * (1.0 - 0.62 * t)
            at = on(0.42 + 0.53 * t)
            if t < 0.8:
                bell(p, at, way(a, -0.75 + t * 0.5), size, size * 0.20, size * 0.36, "petal~%d" % (1 + int(t * 4)), lip="petal_low", sides=5)
            else:
                bud(p, at, way(a, 0.1 + t * 0.5), size * 0.8, size * 0.24, "leaf_high", sides=4)
        bud(p, pts[-1], UP, 0.035, 0.010, "leaf_high", sides=4)
    return p


def shrub(name, seed, roses):
    """A low round bush: four masses of leaves that run together, some bare stems under it, and on one of the two a few dog roses."""
    rng = random.Random(seed)
    p = Part(name, seed)
    for k in range(7):
        a = k * GOLDEN
        stem(p, [(math.cos(a) * 0.06, -0.05, math.sin(a) * 0.06), (math.cos(a) * 0.20, 0.25, math.sin(a) * 0.20), (math.cos(a) * 0.38, 0.52, math.sin(a) * 0.38)], 0.022, 0.010, "bark")
    spots = []
    for k in range(4):
        a, o = k * 2.4, k * 0.26
        f = rng.uniform(0.9, 1.1)
        spots += bush(p, (math.cos(a) * o, 0.50, math.sin(a) * o), (0.66 * f, 0.60 * f, 0.66 * f), 190, 0.15, 0.09, rng, lumps=4, lift=0.5, hang=0.35)
    if roses:
        for at, out in rng.sample([q for q in spots if q[1][1] > 0.0], 22):
            blossom(p, add(at, tuple(0.06 * v for v in out)), out, 5, 0.055, 0.06, "petal~%d" % rng.randint(0, 3), heart="heart", heart_r=0.016, cup=0.3, turn=rng.uniform(0, 1), blunt=0.7)
    return p


def pieces():
    return [foxglove("foxglove0", 5, [(0.0, 0.0, 1.15), (0.5, 0.3, 0.85), (-0.3, 0.5, 0.70)]), foxglove("foxglove1", 8, [(0.0, 0.0, 0.95)]),
            shrub("bush0", 3, False), shrub("bush1", 4, True)]
