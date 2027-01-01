"""The crane at the end of a quay, written to match src/gfx/sites.gd quay().

Only the crane is a part: its post, jib and hoist line have the same size whatever the length of the pier. The planks, piles,
barrels, crates, sacks, lanterns and nets vary with the pier and stay in code. The origin is the foot of the post, on the deck,
with the pier's direction along -z as in the code. Into assets/parts/fine/quay.glb.

Paint slots: `wood` and its steps for the post and the jib, `sack~-1` for the hoist line. See README.md here.
"""
from kit import Part


def crane_part():
    p = Part("crane")
    p.tube([(0.0, 0.0, 0.0), (0.0, 3.6, 0.0)], [0.17, 0.14], "wood", sides=6)  # the post
    p.tube([(0.0, 1.6, 0.0), (2.9, 4.6, 0.0)], [0.12, 0.08], "wood~3", sides=6)  # the jib
    p.tube([(2.8, 1.7, 0.0), (2.8, 4.5, 0.0)], 0.015, "sack~-1", sides=3)  # the hoist line
    return p


def pieces():
    return [crane_part()]
