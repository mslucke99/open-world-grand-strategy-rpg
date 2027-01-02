"""What the plant scripts share: leaves, stems, petals, bells, flower heads and leafy bushes. See README.md here, "Plants".

The foliage material shows both sides of a face, so a leaf or a petal is ONE sheet of triangles, never two. Sizes are in metres, y is up.
Directions need not be unit vectors. Every function takes the Part first and adds to it.
"""
import math
import random

from kit import add, sub, mul, dot, cross, length, norm, lerp

TAU = math.tau
GOLDEN = math.pi * (3.0 - math.sqrt(5.0))  # the turn from one leaf to the next, as plants do it
UP = (0.0, 1.0, 0.0)


def way(angle, rise=0.0):
    """A direction: angle round the plant, rise above the level (both in radians). way(0) is +x, way(pi / 2) is +z."""
    return (math.cos(angle) * math.cos(rise), math.sin(rise), math.sin(angle) * math.cos(rise))


def across(d):
    """A level direction at right angles to d."""
    side = cross(d, UP)
    return norm(side) if length(side) > 1e-4 else (1.0, 0.0, 0.0)


def bend(foot, d, far, droop, steps):
    """Points along something that starts at foot towards d and bends down by droop radians over its length."""
    d = norm(d)
    side = across(d)
    flat = norm(cross(UP, side)) if abs(d[1]) < 0.999 else (0.0, 0.0, 1.0)
    if dot(flat, d) < 0.0:
        flat = mul(flat, -1.0)
    rise = math.atan2(d[1], dot(d, flat))
    pts, at = [foot], foot
    for k in range(steps):
        a = rise - droop * (k + 0.5) / steps
        at = add(at, mul(add(mul(flat, math.cos(a)), mul(UP, math.sin(a))), far / steps))
        pts.append(at)
    return pts


def leaf(p, foot, d, far, wide, slot, droop=0.6, fold=0.25, widest=0.4, steps=3, tip=None, twist=0.0):
    """One pointed leaf from foot towards d: far long, wide across at its widest, which is `widest` of the way along. It
    bends down by droop radians and is folded along its middle by fold (0 is flat, 0.5 a deep V). tip is the slot of its
    last piece. steps=1: 2 triangles, 2: 4 (or 6), 3: 8 (or 10). twist turns it about its own length."""
    pts = bend(foot, d, far, droop, steps + 1 if steps > 1 else 2)
    n = len(pts) - 1
    rows = []
    for k, at in enumerate(pts):
        t = k / n
        w = 0.0 if k in (0, n) else wide * 0.5 * (math.sin(math.pi * 0.5 * t / widest) if t < widest else math.cos(math.pi * 0.5 * (t - widest) / (1.0 - widest)) ** 0.8)
        run = norm(sub(pts[min(k + 1, n)], pts[max(k - 1, 0)]))
        side = across(run)
        face = norm(cross(side, run))
        side = add(mul(side, math.cos(twist)), mul(face, math.sin(twist)))
        lift = mul(norm(cross(side, run)), w * 2.0 * fold)
        rows.append((at, add(add(at, mul(side, w)), lift), add(add(at, mul(side, -w)), lift)))
    for k in range(n):
        a, b = rows[k], rows[k + 1]
        under = add(lerp(a[0], b[0], 0.5), mul(norm(cross(across(sub(b[0], a[0])), sub(b[0], a[0]))), -0.5))
        s = tip if tip and k >= n - 1 else slot
        for e in (1, 2):
            if k == 0:
                p.tri(a[0], b[e], b[0], s, under)
            elif k == n - 1:
                p.tri(a[0], a[e], b[0], s, under)
            else:
                p.quad(a[0], a[e], b[e], b[0], s, under)
    return pts[-1]


def blade(p, foot, d, far, wide, slot, droop=0.8, steps=3, tip=None):
    """One blade of grass or a strap of a leaf: widest at its foot, no fold. 2 * steps - 1 triangles."""
    pts = bend(foot, d, far, droop, steps)
    side = across(d)
    for k in range(steps):
        a, b = pts[k], pts[k + 1]
        w0, w1 = wide * 0.5 * (1.0 - k / steps) ** 0.6, wide * 0.5 * (1.0 - (k + 1) / steps) ** 0.6
        under = add(lerp(a, b, 0.5), mul(norm(cross(side, sub(b, a))), -0.5))
        s = tip if tip and k == steps - 1 else slot
        if k == steps - 1:
            p.tri(add(a, mul(side, w0)), add(a, mul(side, -w0)), b, s, under)
        else:
            p.quad(add(a, mul(side, w0)), add(a, mul(side, -w0)), add(b, mul(side, -w1)), add(b, mul(side, w1)), s, under)
    return pts[-1]


def stem(p, pts, r0, r1, slot, sides=3):
    """A thin stalk through pts, r0 thick at the foot and r1 at the top. 2 * sides triangles to a step."""
    rings = []
    n = len(pts) - 1
    for k, at in enumerate(pts):
        run = norm(sub(pts[min(k + 1, n)], pts[max(k - 1, 0)]))
        u = norm(cross(run, (1.0, 0.0, 0.0) if abs(run[0]) < 0.8 else (0.0, 0.0, 1.0)))
        v = cross(run, u)
        r = r0 + (r1 - r0) * k / n
        rings.append([add(at, add(mul(u, math.cos(TAU * i / sides) * r), mul(v, math.sin(TAU * i / sides) * r))) for i in range(sides)])
    for k in range(n):
        mid = lerp(pts[k], pts[k + 1], 0.5)
        for i in range(sides):
            j = (i + 1) % sides
            p.quad(rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i], slot, mid)


def _round(d):
    d = norm(d)
    u = norm(cross(d, UP if abs(d[1]) < 0.9 else (1.0, 0.0, 0.0)))
    return d, u, cross(d, u)


def blossom(p, at, d, petals, far, wide, slot, heart=None, heart_r=0.0, cup=0.3, turn=0.0, blunt=0.0, tip=None):
    """A flower that faces d: petals of this length and width round a heart. cup lifts the petal tips towards d (0 flat, 1 a
    goblet). blunt 0 gives pointed petals (2 triangles each), 0.5 to 0.8 broad round ones (3 each). The heart is a low button."""
    d, u, v = _round(d)
    for k in range(petals):
        a = turn + TAU * k / petals
        out = add(mul(u, math.cos(a)), mul(v, math.sin(a)))
        side = cross(d, out)
        out = norm(add(out, mul(d, cup)))
        root = add(at, mul(out, heart_r * 0.5))
        mid, end = add(root, mul(out, far * (0.6 if blunt else 0.5))), add(root, mul(out, far))
        l, r = add(mid, mul(side, wide * 0.5)), add(mid, mul(side, -wide * 0.5))
        under = sub(mid, mul(d, 1.0))
        if blunt:
            e0, e1 = add(end, mul(side, wide * 0.5 * blunt)), add(end, mul(side, -wide * 0.5 * blunt))
            p.tri(root, l, r, slot, under)
            p.quad(l, e0, e1, r, tip or slot, under)
        else:
            p.tri(root, l, end, slot, under)
            p.tri(root, end, r, slot, under)
    if heart:
        ring = [add(add(at, mul(d, heart_r * 0.15)), add(mul(u, math.cos(TAU * k / 6) * heart_r), mul(v, math.sin(TAU * k / 6) * heart_r))) for k in range(6)]
        p.fan(ring, add(at, mul(d, heart_r * 0.75)), heart, sub(at, d))


def bell(p, at, d, far, r0, r1, slot, lip=None, sides=5):
    """A bell or trumpet that hangs from at and opens towards d: r0 round at the top, r1 at the mouth, with a flared lip.
    sides * 5 triangles. Look into it and you see its other side."""
    d, u, v = _round(d)
    rows = [(0.0, r0 * 0.5), (0.45, (r0 + r1) * 0.5), (0.85, r1 * 0.9), (1.0, r1 * 1.25)]
    rings = [[add(add(at, mul(d, far * t)), add(mul(u, math.cos(TAU * i / sides) * r), mul(v, math.sin(TAU * i / sides) * r))) for i in range(sides)] for t, r in rows]
    for k in range(len(rows) - 1):
        mid = add(at, mul(d, far * (rows[k][0] + rows[k + 1][0]) * 0.5))
        for i in range(sides):
            j = (i + 1) % sides
            if k == 0:
                p.tri(at, rings[1][i], rings[1][j], slot, mid)
            else:
                p.quad(rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i], (lip or slot) if k == 2 else slot, mid)


def bud(p, at, d, far, r, slot, sides=5, fat=0.4):
    """A closed bud, berry, seed or catkin from at towards d, thickest fat of the way along. 2 * sides triangles."""
    d, u, v = _round(d)
    mid = add(at, mul(d, far * fat))
    ring = [add(mid, add(mul(u, math.cos(TAU * i / sides) * r), mul(v, math.sin(TAU * i / sides) * r))) for i in range(sides)]
    for i in range(sides):
        j = (i + 1) % sides
        p.tri(at, ring[i], ring[j], slot, mid)
        p.tri(add(at, mul(d, far)), ring[i], ring[j], slot, mid)


def umbel(p, at, d, rays, r, slot, stalk, size, rng, dome=0.25, deep=0.5):
    """A flat or domed head like cow parsley, elder or rowan: rays spread from at, each with a little raft of blossom on its end.
    r is how wide the head is (half of it), deep how long the rays are as a part of r, size how wide a raft is. 6 triangles to a ray."""
    d, u, v = _round(d)
    for k in range(rays):
        f = math.sqrt((k + 0.5) / rays)
        a = k * GOLDEN + rng.uniform(-0.15, 0.15)
        out = add(mul(u, math.cos(a) * f * r), mul(v, math.sin(a) * f * r))
        end = add(add(at, out), mul(d, r * (deep + dome * (1.0 - f * f)) + rng.uniform(-0.05, 0.05) * r))
        p.tri(at, add(end, mul(u, size * 0.06)), sub(end, mul(u, size * 0.06)), stalk, sub(at, d))
        ring = [add(end, add(mul(u, math.cos(a + TAU * i / 5) * size * 0.5 * (1.0 if i % 2 else 0.75)), mul(v, math.sin(a + TAU * i / 5) * size * 0.5 * (1.0 if i % 2 else 0.75)))) for i in range(5)]
        p.fan(ring, add(end, mul(d, size * 0.22)), slot, sub(end, d))


def bush(p, at, size, leaves, far, wide, rng, lumps=5, slots=("leaf_low", "leaf", "leaf_high"), lift=0.35, core=0.72, hang=0.5, keep=None):
    """A mass of leaves that fills an ellipsoid (at is its middle, size its three half-widths): a few dark lumps inside, and
    over them `leaves` leaves of 2 triangles, each far long and wide across, lying like roof tiles with their tips lifted by
    lift of their length. hang: how much they point downhill (0 any way, 1 all down; below 0 they stand up). slots are for the
    bottom, the middle and the top. Returns places on the outside, [point, outwards], where flowers and berries can go."""
    low, mid, high = slots
    balls = [(at, mul(size, core))]
    for k in range(lumps - 1):
        a = k * GOLDEN + rng.uniform(-0.3, 0.3)
        y = rng.uniform(-0.25, 0.7)
        o = mul((math.cos(a) * math.sqrt(1 - y * y), y, math.sin(a) * math.sqrt(1 - y * y)), 0.46)
        balls.append(((at[0] + o[0] * size[0], at[1] + o[1] * size[1], at[2] + o[2] * size[2]), mul(size, rng.uniform(0.44, 0.56))))

    def paint(y):
        h = (y - at[1]) / size[1]
        return low if h < -0.2 else high if h > 0.42 else mid

    def within(q, ball):
        return math.sqrt(sum(((q[i] - ball[0][i]) / ball[1][i]) ** 2 for i in range(3)))

    for n, ball in enumerate(balls):
        c, r = ball
        rest = [b for m, b in enumerate(balls) if m != n]
        rings = [[add(c, (math.sin(math.pi * j / 4) * math.cos(TAU * (i + 0.5 * (j % 2)) / 7) * r[0], math.cos(math.pi * j / 4) * r[1], math.sin(math.pi * j / 4) * math.sin(TAU * (i + 0.5 * (j % 2)) / 7) * r[2])) for i in range(7)] for j in range(5)]
        for j in range(4):
            for i in range(7):
                k = (i + 1) % 7
                for t in ((rings[j][i], rings[j][k], rings[j + 1][k]), (rings[j][i], rings[j + 1][k], rings[j + 1][i])):
                    if not any(all(within(q, b) < 1.0 for q in t) for b in rest):
                        p.tri(*t, paint((t[0][1] + t[1][1] + t[2][1]) / 3.0) + "~-3", c)
    spots = []
    share = [b[1][0] * b[1][2] + b[1][0] * b[1][1] for b in balls]
    for k in range(leaves):
        n = rng.choices(range(len(balls)), share)[0]
        c, r = balls[n]
        for _ in range(8):
            a, y = rng.uniform(0, TAU), rng.uniform(-0.75, 1.0)
            o = (math.cos(a) * math.sqrt(1 - y * y), y, math.sin(a) * math.sqrt(1 - y * y))
            q = (c[0] + o[0] * r[0], c[1] + o[1] * r[1], c[2] + o[2] * r[2])
            if all(within(q, b) >= 1.0 for m, b in enumerate(balls) if m != n) and (keep is None or keep(q)):
                break
        else:
            continue
        out = norm((o[0] / r[0], o[1] / r[1], o[2] / r[2]))
        spots.append((q, out))
        u = norm(cross(out, UP if abs(out[1]) < 0.95 else (1.0, 0.0, 0.0)))
        down = cross(out, u)
        if down[1] > 0:
            down = mul(down, -1.0)
        b = rng.uniform(0, TAU)
        d = norm(add(mul(down, hang * 1.6), add(mul(u, math.cos(b)), mul(down, math.sin(b)))))
        d = norm(add(d, mul(out, lift)))
        side = norm(cross(d, out))
        L = far * rng.uniform(0.8, 1.15)
        root = sub(q, mul(out, L * 0.12))
        half = add(root, mul(d, L * 0.45))
        end = add(root, mul(d, L))
        face = mul(out, wide * 0.18)
        s = paint(q[1]) + rng.choice(["", "", "~1", "~-1", "~2"])
        p.tri(root, sub(add(half, mul(side, wide * 0.5)), face), end, s, c)
        p.tri(root, end, sub(add(half, mul(side, -wide * 0.5)), face), s, c)
    return spots
