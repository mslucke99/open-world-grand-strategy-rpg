"""The grass underfoot, as it is close to you. Drawn nearly white: the game gives every tuft the colour of its own ground. Into assets/parts/fine/sward.glb."""
import math
import random

from kit import Part, add, mul
from green import GOLDEN, UP, way, bend, leaf, blade, stem, bud


def tuft(name, seed, blades, spread, far, wide, droop, seeds=0, clover=0):
    """Fine blades spread over a round patch, the middle ones longer. seeds: stalks with a loose head of seed. clover: threefold leaves between, near the ground."""
    rng = random.Random(seed)
    p = Part(name, seed)
    for k in range(blades):
        t = math.sqrt((k + 0.5) / blades)
        a = k * GOLDEN + rng.uniform(-0.3, 0.3)
        foot = add(mul(way(a), spread * t), (0.0, -0.03, 0.0))
        tall = far * (1.15 - 0.45 * t) * rng.uniform(0.6, 1.2)
        blade(p, foot, way(a + rng.uniform(-1.4, 1.4), rng.uniform(0.95, 1.4)), tall, wide * rng.uniform(0.75, 1.25), "leaf_low" if rng.random() < 0.3 else "leaf",
              droop=droop * rng.uniform(0.6, 1.5), steps=3 if tall > far * 1.05 else 2, tip="leaf_high")
    for k in range(seeds):
        a = k * GOLDEN + 1.0
        pts = bend(mul(way(a), spread * rng.uniform(0.1, 0.7)), way(a + rng.uniform(-1, 1), 1.35), far * rng.uniform(1.25, 1.6), 0.5, 3)
        stem(p, pts, 0.0035, 0.002, "stem")
        for i in range(6):
            f = i / 6.0
            at = add(mul(pts[2], 1 - f), mul(pts[3], f))
            bud(p, at, way(a + i * 2.4, 0.7), 0.030 - f * 0.010, 0.006, "seed", sides=3)
    for k in range(clover):
        a = k * GOLDEN + 0.5
        at = add(mul(way(a), spread * math.sqrt((k + 0.5) / clover) * 1.05), (0.0, 0.05 + rng.uniform(0, 0.05), 0.0))
        turn = rng.uniform(0, 6.28)
        for i in range(3):
            leaf(p, at, way(turn + i * 2.094, 0.15), 0.042, 0.040, "heart", droop=0.2, fold=0.12, widest=0.62, steps=1)
    return p


def pieces():
    return [
        tuft("grass0", 5, 76, 0.72, 0.38, 0.032, 0.75, clover=9),
        tuft("grass1", 6, 66, 0.72, 0.42, 0.030, 0.8, seeds=5, clover=4),
        tuft("sedge0", 7, 44, 0.30, 0.68, 0.024, 0.85, seeds=3),
    ]
