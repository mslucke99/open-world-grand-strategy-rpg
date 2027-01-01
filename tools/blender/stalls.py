"""The frame of a market stall: its counter, the fringe of cloth that hangs from the front, and two posts. Written to match
src/gfx/sites.gd stall(), so a part placed with the same yaw stands where the drawing did. The goods on the counter stay in
the code, since they differ by trade. See README.md here. Into assets/parts/fine/stalls.glb.

The fringe is painted `cloth` (the stall's colour, which the caller chooses). The customers come to +z.
"""
from kit import Part


def stall_part():
    p = Part("stall")
    p.box((0.0, 0.92, 0.35), (3.3, 0.08, 1.1), "wood~5")  # the counter
    for i in range(11):  # the fringe of cloth, darker at every other board
        p.box(((i - 5) * 0.29, 0.44, 0.88 + 0.02 * (i % 2)), (0.30, 0.92, 0.03), "cloth~-5" if i % 2 == 0 else "cloth~-7")
    for s in (-1, 1):
        p.box((s * 1.5, 0.44, 0.0), (0.09, 0.95, 0.09), "wood")
    return p


def pieces():
    return [stall_part()]
