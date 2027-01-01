"""The frame of a siege tower (belfry): its posts, floors, the wet hides over it, the roof, and the rungs of its ladder.

A tower is as tall as the wall it is set against, so its height changes. Each piece is therefore made once, at a unit size
or at the size of one thing, and the game places every post, floor, hide and rung at its own height (see
belfry() in src/gfx/sites.gd). The posts, the hides and the side hides are stretched to the tower's height; the floors, the roof and the rungs are placed at their own height and are not stretched.
The wheels, the flag and its pole stay in the code. See README.md here. Into assets/parts/fine/belfry.glb.
"""
from kit import Part


def post_part():
    """A post one unit tall, its foot at y = 0; the game stretches it to the height of the tower."""
    p = Part("post")
    p.box((0.0, 0.5, 0.0), (0.28, 1.0, 0.28), "wood~-4")
    return p


def floor_part():
    p = Part("floor")
    p.box((0.0, 0.0, 0.0), (3.5, 0.16, 3.1), "wood~2")
    return p


def hide_part():
    """A wet hide at the front, one unit tall; its colour is the caller's paint."""
    p = Part("hide")
    p.box((0.0, 0.0, 0.0), (1.0, 1.0, 0.06), "hide")
    return p


def hide_side_part():
    p = Part("hide_side")
    p.box((0.0, 0.0, 0.0), (0.06, 1.0, 1.1), "hide")
    return p


def roof_part():
    p = Part("roof")
    p.box((0.0, 0.0, 0.0), (2.2, 0.12, 1.9), "wood~3")
    return p


def rung_part():
    p = Part("rung")
    p.box((0.0, 0.0, 0.0), (0.8, 0.07, 0.08), "wood~5")
    return p


def pieces():
    return [post_part(), floor_part(), hide_part(), hide_side_part(), roof_part(), rung_part()]
