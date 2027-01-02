"""What the part scripts share. See README.md here.

Everything is written in the GAME's coordinates: x across, y up, and the front of a thing towards -z, the same numbers
that src/gfx uses. They are turned into Blender's (z up, front towards +y) only when the mesh is made.

A face has no colour, only a slot name ("wood", "skin"). The game paints the slots, so that one part can be a different
person or a different barrel every time. "wood~2" is the same paint, two steps lighter; "wood~-2", two steps darker.
"""
import math
import os
import random

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

# only for looking at in Blender; the game never reads these
LOOKS = {
    "wood": (0.42, 0.29, 0.18), "oak": (0.55, 0.38, 0.22), "iron": (0.23, 0.22, 0.22), "steel": (0.54, 0.58, 0.61),
    "sack": (0.70, 0.61, 0.44), "cord": (0.50, 0.40, 0.26), "glaze": (0.62, 0.36, 0.22), "skin": (0.83, 0.61, 0.47),
    "hair": (0.26, 0.15, 0.11), "coat": (0.27, 0.31, 0.37), "cloak": (0.38, 0.42, 0.48), "trim": (0.65, 0.50, 0.25),
    "hose": (0.25, 0.26, 0.28), "leather": (0.24, 0.15, 0.10), "brass": (0.73, 0.53, 0.27), "linen": (0.78, 0.73, 0.60),
    "white": (0.93, 0.90, 0.82), "iris": (0.30, 0.42, 0.34), "pupil": (0.06, 0.05, 0.05), "glint": (0.98, 0.97, 0.92),
    "lip": (0.72, 0.42, 0.35), "blush": (0.83, 0.55, 0.43), "dye": (0.55, 0.24, 0.20), "straw": (0.76, 0.63, 0.34), "glass": (0.30, 0.44, 0.34),
    "wax": (0.90, 0.85, 0.70), "bread": (0.72, 0.48, 0.24), "crust": (0.60, 0.38, 0.18), "cheese": (0.90, 0.76, 0.38), "meat": (0.55, 0.30, 0.17),
    "bone": (0.88, 0.83, 0.72), "pewter": (0.52, 0.53, 0.54),
    "stone": (0.50, 0.48, 0.44), "water": (0.22, 0.36, 0.42), "hull": (0.24, 0.43, 0.47), "cloth": (0.55, 0.24, 0.20), "hide": (0.42, 0.31, 0.22), "canvas": (0.80, 0.75, 0.62), "mark": (0.55, 0.24, 0.20), "tent_dark": (0.10, 0.08, 0.07),
    "pelt": (0.50, 0.40, 0.30), "ink": (0.14, 0.11, 0.10), "tint": (0.80, 0.74, 0.62), "head": (0.50, 0.40, 0.30), "head_ink": (0.20, 0.17, 0.15),
    "head_tint": (0.62, 0.52, 0.42), "head_horn": (0.66, 0.60, 0.48), "head_red": (0.78, 0.14, 0.10), "head_gold": (0.86, 0.62, 0.20),
    "leg_a": (0.40, 0.30, 0.24), "leg_b": (0.40, 0.30, 0.24),
    "bark": (0.34, 0.26, 0.19), "scar": (0.17, 0.15, 0.14), "stem": (0.38, 0.45, 0.25), "petal": (0.80, 0.50, 0.60), "petal_low": (0.60, 0.35, 0.50), "heart": (0.92, 0.76, 0.30), "seed": (0.55, 0.42, 0.24),
    "leaf_low": (0.20, 0.30, 0.14), "leaf": (0.33, 0.43, 0.20), "leaf_high": (0.47, 0.57, 0.25), "fruit": (0.78, 0.31, 0.16),
}
STEP = 0.03


def spline(points, cuts=2):
    """Catmull-Rom through tuples of numbers: the same points, with rounded steps between them."""
    out = []
    n = len(points)
    for i in range(n - 1):
        a, b, c, d = points[max(i - 1, 0)], points[i], points[i + 1], points[min(i + 2, n - 1)]
        for k in range(cuts):
            t = k / cuts
            out.append(tuple(0.5 * (2 * q + (r - p) * t + (2 * p - 5 * q + 4 * r - s) * t * t + (3 * q - p - 3 * r + s) * t * t * t) for p, q, r, s in zip(a, b, c, d)))
    out.append(tuple(points[-1]))
    return out


def add(a, b): return (a[0] + b[0], a[1] + b[1], a[2] + b[2])
def sub(a, b): return (a[0] - b[0], a[1] - b[1], a[2] - b[2])
def mul(a, k): return (a[0] * k, a[1] * k, a[2] * k)
def dot(a, b): return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
def cross(a, b): return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])
def lerp(a, b, t): return add(a, mul(sub(b, a), t))
def length(a): return math.sqrt(dot(a, a))
def norm(a):
    n = length(a)
    return mul(a, 1.0 / n) if n > 1e-9 else (0.0, 1.0, 0.0)


def turn(p, rx=0.0, ry=0.0, rz=0.0):
    """Turns a point about the origin, in Godot's order for Basis.from_euler: z, then x, then y."""
    x, y, z = p
    x, y = x * math.cos(rz) - y * math.sin(rz), x * math.sin(rz) + y * math.cos(rz)
    y, z = y * math.cos(rx) - z * math.sin(rx), y * math.sin(rx) + z * math.cos(rx)
    x, z = x * math.cos(ry) + z * math.sin(ry), -x * math.sin(ry) + z * math.cos(ry)
    return (x, y, z)


class Part:
    """One object in the file that is written: a bag of triangles, each with a slot."""

    fine = False  # set while the detailed set is made: rounder, and smooth where cloth or clay would be

    def __init__(self, name, seed=1, hewn=0):
        self.name = name
        self.tris = []  # (a, b, c, slot)
        self.soft = set()  # slots whose faces run into one another, up to a crease: skin, mostly
        self.r = random.Random(seed)
        self.hewn = hewn  # facets take the paint a little differently, like something cut with a knife
        if self.fine:
            self.soft = {"sack", "glaze", "coat", "cloak", "hose", "leather", "linen", "trim", "steel", "brass"}

    def tri(self, a, b, c, slot, inside):
        """Wound so that it faces away from `inside`."""
        n = cross(sub(b, a), sub(c, a))
        if length(n) < 1e-10:
            return
        mid = mul(add(add(a, b), c), 1.0 / 3.0)
        if dot(n, sub(mid, inside)) < 0.0:
            b, c = c, b
        if self.hewn and "~" not in slot:
            k = self.r.randint(-self.hewn, self.hewn)
            if k:
                slot = "%s~%d" % (slot, k)
        self.tris.append((a, b, c, slot))

    def quad(self, a, b, c, d, slot, inside):
        self.tri(a, b, c, slot, inside)
        self.tri(a, c, d, slot, inside)

    def fan(self, ring, mid, slot, inside):
        for i in range(len(ring)):
            self.tri(ring[i], ring[(i + 1) % len(ring)], mid, slot, inside)

    def loft(self, rows, slot, sides=8, origin=(0, 0, 0), caps=True, phase=0.0, rough=0.0):
        """Rings of (x, y, z, radius across, radius deep), joined. The same shape as Models._loft."""
        if self.fine:
            if len(rows) > 2:
                rows = spline(rows)
            sides, phase, rough = sides * 2, phase * 2, rough * 0.5
        rings = []
        for x, y, z, rx, rz in rows:
            ring = []
            for i in range(sides):
                a = math.tau * (i + phase) / sides
                k = 1.0 + (self.r.uniform(-rough, rough) if rough else 0.0)
                ring.append(add(origin, (x + math.cos(a) * rx * k, y, z + math.sin(a) * rz * k)))
            rings.append(ring)
        for j in range(1, len(rows)):
            mid = add(origin, lerp(rows[j - 1][:3], rows[j][:3], 0.5))
            for i in range(sides):
                k = (i + 1) % sides
                self.quad(rings[j - 1][i], rings[j - 1][k], rings[j][k], rings[j][i], slot, mid)
        if caps:
            up = 1.0 if rows[-1][1] >= rows[0][1] else -1.0
            for j, d in ((0, 0.02), (len(rows) - 1, -0.02)):
                mid = add(origin, rows[j][:3])
                self.fan(rings[j], mid, slot, add(mid, (0, d * up, 0)))
        return rings

    def box(self, at, size, slot, rot=(0, 0, 0), chamfer=0.0):
        """A box about `at`; with a chamfer, its edges are planed off."""
        hx, hy, hz = size[0] / 2.0, size[1] / 2.0, size[2] / 2.0
        c = min(chamfer, hx * 0.9, hy * 0.9, hz * 0.9)

        def put(x, y, z):
            return add(at, turn((x, y, z), *rot))

        def vx(sx, sy, sz): return put(sx * hx, sy * (hy - c), sz * (hz - c))
        def vy(sx, sy, sz): return put(sx * (hx - c), sy * hy, sz * (hz - c))
        def vz(sx, sy, sz): return put(sx * (hx - c), sy * (hy - c), sz * hz)

        both = (-1, 1)
        for s in both:
            self.quad(vx(s, -1, -1), vx(s, 1, -1), vx(s, 1, 1), vx(s, -1, 1), slot, at)
            self.quad(vy(-1, s, -1), vy(1, s, -1), vy(1, s, 1), vy(-1, s, 1), slot, at)
            self.quad(vz(-1, -1, s), vz(1, -1, s), vz(1, 1, s), vz(-1, 1, s), slot, at)
        if c > 0.0:
            for a in both:
                for b in both:
                    self.quad(vx(a, b, -1), vy(a, b, -1), vy(a, b, 1), vx(a, b, 1), slot, at)  # along z
                    self.quad(vx(a, -1, b), vz(a, -1, b), vz(a, 1, b), vx(a, 1, b), slot, at)  # along y
                    self.quad(vy(-1, a, b), vz(-1, a, b), vz(1, a, b), vy(1, a, b), slot, at)  # along x
                    for d in both:
                        self.tri(vx(a, b, d), vy(a, b, d), vz(a, b, d), slot, at)

    def tube(self, path, radii, slot, sides=6, caps=True):
        """A rope along a path of points, `radii` thick at each."""
        if self.fine:
            if isinstance(radii, (list, tuple)):
                radii = [r[0] for r in spline([(r,) for r in radii])] if len(path) > 2 else radii
            if len(path) > 2:
                path = spline(path)
            sides = min(sides * 2, 12)
        rings = []
        up = (0.0, 0.0, 1.0)
        for i, p in enumerate(path):
            ahead = norm(sub(path[min(i + 1, len(path) - 1)], path[max(i - 1, 0)]))
            side = cross(up, ahead)
            if length(side) < 0.2:
                side = cross((1.0, 0.0, 0.0), ahead)
            side = norm(side)
            other = norm(cross(ahead, side))
            r = radii[i] if isinstance(radii, (list, tuple)) else radii
            rings.append([add(p, add(mul(side, math.cos(math.tau * k / sides) * r), mul(other, math.sin(math.tau * k / sides) * r))) for k in range(sides)])
        for j in range(1, len(path)):
            mid = lerp(path[j - 1], path[j], 0.5)
            for i in range(sides):
                k = (i + 1) % sides
                self.quad(rings[j - 1][i], rings[j - 1][k], rings[j][k], rings[j][i], slot, mid)
        if caps:
            self.fan(rings[0], path[0], slot, lerp(path[0], path[1], 0.2))
            self.fan(rings[-1], path[-1], slot, lerp(path[-1], path[-2], 0.2))

    def ball(self, at, radius, slot, seg=6, squash=(1.0, 1.0, 1.0)):
        if self.fine:
            seg = seg * 2
        rows = seg // 2 + 1
        def p(i, j):
            th, ph = math.pi * j / rows, math.tau * i / seg
            return add(at, (math.sin(th) * math.cos(ph) * radius * squash[0], math.cos(th) * radius * squash[1], math.sin(th) * math.sin(ph) * radius * squash[2]))
        for j in range(rows):
            for i in range(seg):
                if j > 0:
                    self.tri(p(i, j), p(i + 1, j), p(i + 1, j + 1), slot, at)
                if j < rows - 1:
                    self.tri(p(i, j), p(i + 1, j + 1), p(i, j + 1), slot, at)

    def mirrored(self, name):
        """The same thing for the other side of a body."""
        other = Part(name)
        other.soft = set(self.soft)
        m = lambda p: (-p[0], p[1], p[2])
        other.tris = [(m(a), m(c), m(b), s) for a, b, c, s in self.tris]
        return other


def _material(slot):
    m = bpy.data.materials.get(slot)
    if m is None:
        m = bpy.data.materials.new(slot)
        base, _, step = slot.partition("~")
        col = LOOKS.get(base, (1.0, 0.0, 1.0))
        k = int(step or 0) * STEP
        col = [c + (1.0 - c) * k if k > 0 else c * (1.0 + k) for c in col]
        linear = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in col]
        m.diffuse_color = (*linear, 1.0)
        if m.node_tree:
            shade = m.node_tree.nodes.get("Principled BSDF")
            if shade:
                shade.inputs["Base Color"].default_value = (*linear, 1.0)
                shade.inputs["Roughness"].default_value = 0.9
    return m


def _object(part):
    verts, faces, slots, soft, shared = [], [], [], [], {}
    for a, b, c, s in part.tris:
        smooth = s.partition("~")[0] in part.soft
        face = []
        for p in (a, b, c):
            at = (p[0], -p[2], p[1])  # the game's y is Blender's z
            key = tuple(round(q, 5) for q in at) if smooth else None
            if key is None or key not in shared:
                verts.append(at)
                if key is not None:
                    shared[key] = len(verts) - 1
                face.append(len(verts) - 1)
            else:
                face.append(shared[key])
        if len(set(face)) < 3:
            continue
        faces.append(tuple(face))
        slots.append(s)
        soft.append(smooth)
    mesh = bpy.data.meshes.new(part.name)
    mesh.from_pydata(verts, [], faces, shade_flat=False)
    for poly, smooth in zip(mesh.polygons, soft):
        poly.use_smooth = smooth
    if part.soft:
        mesh.set_sharp_from_angle(angle=math.radians(75))
        for poly, smooth in zip(mesh.polygons, soft):
            poly.use_smooth = smooth
    names = sorted(set(slots))
    for n in names:
        mesh.materials.append(_material(n))
    for poly, s in zip(mesh.polygons, slots):
        poly.material_index = names.index(s)
    _shade(mesh, part.name in STANDS)
    ob = bpy.data.objects.new(part.name, mesh)
    bpy.context.scene.collection.objects.link(ob)
    return ob


STANDS = {"barrel", "crate", "sack", "stool", "pot", "woodpile", "hay", "hives", "trough", "scarecrow", "cart", "wagon", "rowboat", "wheel", "ram", "thrower", "mantlet", "awning", "post", "tent", "pavilion"}  # these rest on a floor, which darkens their feet
REACH, DEEP, RAYS = 0.09, 0.30, 48  # how far off a thing shades another, how dark it can get, how many looks around


def _shade(mesh, floor):
    """Soft shading, baked: each corner looks about it and is darker for what is close by. One piece at a time, so that
    an arm's shadow is never stuck to the coat it has swung away from."""
    verts = [v.co.copy() for v in mesh.vertices]
    faces = [list(f.vertices) for f in mesh.polygons]
    if floor:
        n = len(verts)
        verts += [Vector((-2, -2, -0.001)), Vector((2, -2, -0.001)), Vector((2, 2, -0.001)), Vector((-2, 2, -0.001))]
        faces.append([n, n + 1, n + 2, n + 3])
    tree = BVHTree.FromPolygons(verts, faces)
    dome = []  # looks spread over half a ball about +z, thick near the top
    for i in range(RAYS):
        r, a = math.sqrt((i + 0.5) / RAYS), i * 2.399963
        dome.append(Vector((r * math.cos(a), r * math.sin(a), math.sqrt(1.0 - r * r))))
    normals = [Vector(n.vector) for n in mesh.corner_normals]
    seen, values = {}, []
    for i, loop in enumerate(mesh.loops):
        at, normal = mesh.vertices[loop.vertex_index].co, normals[i]
        key = (tuple(round(q, 4) for q in at), tuple(round(q, 2) for q in normal))
        if key not in seen:
            turn_to = Vector((0, 0, 1)).rotation_difference(normal)
            origin, hidden = at + normal * 0.004, 0.0
            for d in dome:
                hit = tree.ray_cast(origin, turn_to @ d, REACH)
                if hit[0] is not None:
                    hidden += 1.0 - hit[3] / REACH
            seen[key] = 1.0 - DEEP * min(hidden / RAYS * 1.6, 1.0)
        values.append(seen[key])
    colours = mesh.color_attributes.new("shade", "FLOAT_COLOR", "CORNER")
    for item, v in zip(colours.data, values):
        item.color = (v, v, v, 1.0)
    mesh.color_attributes.active_color = colours


def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def write(parts, path):
    """One .glb holding these parts, each about its own pivot."""
    clear()
    for p in parts:
        _object(p)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=False, export_animations=False,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True)
    print("PART %s: %s" % (os.path.basename(path), ", ".join("%s %d" % (p.name, len(p.tris)) for p in parts)))


def view(groups, path):
    """A .blend to open and turn about: every part, laid out on a floor. groups: [(part, where)]."""
    clear()
    for part, where in groups:
        ob = _object(part)
        ob.location = (where[0], -where[2], where[1])
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=path, check_existing=False)
    print("VIEW " + path)
