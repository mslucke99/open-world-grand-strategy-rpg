"""The round-bellied trader at its mooring, written to match src/gfx/sites.gd ship().

The hull, deck, rails, poop, hatch, mast, yard, stays, bowsprit and rudder are here. The sail and the flag stay in the
code (they take the colours of the house that owns the ship), and so does the sail's hanging. The origin is on the
waterline at the middle of the ship, the bow towards -z, as in the code. Into assets/parts/fine/ships.glb.

Paint slots: `hull` (the colour of the hull, which each ship has), `wood` and its steps, `cord` for the rigging,
`leather` for the hatch. See README.md here.
"""
from kit import Part, spline

# z, half-width, and height of the gunwale at each station, from the bow (-z) to the open stern (+z): as sites.gd ribs
RIBS = [(-7.6, 0.25, 3.6), (-6.2, 1.5, 2.8), (-3.6, 2.35, 2.15), (0.0, 2.6, 1.9), (3.4, 2.4, 2.1), (6.0, 1.9, 2.75), (7.2, 1.6, 3.4)]
BILGE = -0.9  # the keel line, below the waterline


def section(z, w, h):
    """One ring of the hull across the ship, from the port gunwale to the starboard one, open across the top."""
    return [(-w, h, z), (-0.96 * w, 0.45 * h, z), (-0.35 * w, BILGE, z), (0.0, BILGE, z), (0.35 * w, BILGE, z), (0.96 * w, 0.45 * h, z), (w, h, z)]


def stations(part):
    """The ribs as they are drawn: a few more in the detailed set, so the sheer and the bow curve smoothly."""
    return spline(RIBS, cuts=3) if part.fine else RIBS


def hull(p, st):
    for i in range(len(st) - 1):
        a, b = section(*st[i]), section(*st[i + 1])
        inside = (0.0, 0.6, (st[i][0] + st[i + 1][0]) * 0.5)
        for k in range(len(a) - 1):
            p.quad(a[k], a[k + 1], b[k + 1], b[k], "hull", inside)
    for end, inside_z in ((0, 1.0), (len(st) - 1, -1.0)):  # the bow and the stern close with a fan
        ring = section(*st[end])
        p.fan(ring, (0.0, st[end][2] * 0.35, st[end][0]), "hull", (0.0, 0.6, st[end][0] + inside_z))


def deck(p, st):
    """Planks running the length of the ship, alternating in two shades so the seams show."""
    cols = [-0.9, -0.45, 0.0, 0.45, 0.9]
    rows = []
    for z, w, h in st:
        rows.append([(f * w, h - 0.55, z) for f in cols])
    for i in range(len(rows) - 1):
        inside = (0.0, rows[i][0][1] - 1.0, (rows[i][0][2] + rows[i + 1][0][2]) * 0.5)
        for j in range(len(cols) - 1):
            slot = "wood~5" if j % 2 == 0 else "wood~4"
            a, b = rows[i][j], rows[i][j + 1]
            c, d = rows[i + 1][j + 1], rows[i + 1][j]
            p.quad(a, b, c, d, slot, inside)


def frame(p):
    """The rails, the poop and the hatch, the mast and its rigging, and the bowsprit, rudder and keel."""
    for s in (-1, 1):
        p.tube([(s * w, h + 0.05, z) for z, w, h in RIBS], 0.09, "hull~-9", sides=5)
    p.tube([(0.0, BILGE, -7.3), (0.0, BILGE, 6.9)], 0.14, "wood~-3", sides=6)  # keel
    p.tube([(0.0, BILGE, -7.6), (0.0, 3.6, -7.7)], [0.16, 0.12], "wood~-1", sides=6)  # stem
    p.box((0.0, 3.0, 6.0), (3.3, 0.14, 2.6), "wood~2")  # the poop
    for s in (-1, 1):
        for z in (4.9, 7.1):
            p.tube([(s * 1.5, 1.6, z), (s * 1.5, 2.93, z)], 0.07, "wood~-4", sides=5)
        p.tube([(s * 1.6, 3.25, 4.8), (s * 1.6, 3.25, 7.3)], 0.05, "wood~-1", sides=4)
    p.tube([(-1.6, 3.25, 7.3), (1.6, 3.25, 7.3)], 0.05, "wood~-1", sides=4)
    p.box((0.0, 1.43, 0.0), (1.6, 0.16, 1.6), "leather")  # the hatch cover
    for s in (-1, 1):
        p.box((0.0, 1.6, s * 0.74), (1.6, 0.32, 0.12), "wood~-1")  # its coaming
        p.box((s * 0.74, 1.6, 0.0), (0.12, 0.32, 1.6), "wood~-1")
    p.tube([(0.0, 1.35, -0.4), (0.0, 12.6, -0.4)], [0.11, 0.05], "wood~-1", sides=6)  # the mast
    p.tube([(-4.0, 9.6, -0.15), (4.0, 9.6, -0.15)], 0.10, "wood", sides=5)  # the yard
    for s in (-1, 1):
        for z in (-2.0, 1.4):
            p.tube([(s * 2.4, 2.1, z), (0.0, 11.0, -0.4)], 0.02, "cord~-3", sides=3)  # shrouds
    p.tube([(0.0, 3.9, -8.8), (0.0, 12.0, -0.4)], 0.02, "cord~-3", sides=3)  # the forestay
    p.tube([(0.0, 3.0, -7.0), (0.0, 4.8, -10.1)], [0.13, 0.07], "wood", sides=6)  # the bowsprit
    p.box((0.0, 0.4, 7.45), (0.12, 2.6, 0.7), "wood~-2")  # the rudder
    p.tube([(0.0, 2.0, 7.0), (0.0, 1.9, 6.2)], 0.06, "wood", sides=4)  # the tiller


def ship_part():
    p = Part("ship")
    st = stations(p)
    hull(p, st)
    deck(p, st)
    frame(p)
    return p


def pieces():
    return [ship_part()]
