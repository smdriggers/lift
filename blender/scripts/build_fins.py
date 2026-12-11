"""The tail fins and their control surfaces (LZ 127's long, low cruciform fins).

Four fixed fins (top, bottom, port, starboard), fabric-covered like the hull, with an airfoil
section that thins toward the tip and the trailing edge, and the fabric's rib lines over the
frames inside. Behind each fin's trailing edge hinges its control surface: rudders on the top and
bottom fins, elevators on the side ones. Each surface is its own object with its origin on the
hinge line (where ControlSurfaces swings it), and carries hinge fittings and a control horn.

Sizes come from the layout's "fins" (ControlSurfaces' constants, via --dump-layout), so the art
matches the game's hit boxes. Built in ship space. The fins' roots are sunk into the envelope; the
surfaces stand clear of it.

Run headless: blender --background --factory-startup --python blender/scripts/build_fins.py -- --export
"""

import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_control_car as kit  # noqa: E402

COLLECTION = "Fins"
# Godot-space radial direction of each fin, its name and its surface's name.
FINS = [((0.0, 1.0, 0.0), "Top", "Rudder"), ((0.0, -1.0, 0.0), "Bottom", "Rudder"),
        ((-1.0, 0.0, 0.0), "Port", "Elevator"), ((1.0, 0.0, 0.0), "Starboard", "Elevator")]
THICK_ROOT = 0.9      # the fin's greatest thickness at its root (m)
THICK_TIP = 0.35      # ... and at its tip
TRAIL_HALF = 0.08     # half-thickness at the fin's trailing edge, where the surface hinges
SURF_TRAIL = 0.02     # half-thickness at the surface's trailing edge
SURF_CLEAR = 0.05     # the surface's root stands this far off the hull at the hinge
N_SPAN = 10
N_CHORD = 16
RIBS = 6              # rib lines across each fin, root to tip
RIB_WIDTH = 0.12
RIB_LIFT = 0.012


def load_fins():
    with open(os.path.join(kit.repo_root(), "blender", "data", "ship_layout.json"), encoding="utf-8") as f:
        return json.load(f)["fins"]


def naca(u):
    """Half-thickness of a symmetric NACA section of thickness 1 at chord fraction u (max 0.5)."""
    u = min(max(u, 0.0), 1.0)
    return 5.0 * (0.2969 * math.sqrt(u) - 0.1260 * u - 0.3516 * u * u + 0.2843 * u ** 3 - 0.1036 * u ** 4)


class Frame:
    """A fin's plane: radial direction out from the hull axis, and the thickness direction."""
    def __init__(self, radial):
        self.radial = Vector(radial)
        self.across = self.radial.cross(Vector((0.0, 0.0, 1.0))).normalized()
        self.axis = Vector((0.0, kit.AXIS_Y, 0.0))

    def point(self, r, z, off):
        """Godot-space point at distance r from the axis, ship z, `off` off the fin's plane."""
        return self.axis + self.radial * r + Vector((0.0, 0.0, z)) + self.across * off


class Fins:
    def __init__(self, d):
        self.d = d
        self.z0, self.tip_z0, self.z1 = d["z0"], d["tip_z0"], d["z1"]
        self.tip_r, self.inset = d["tip_r"], d["root_inset"]

    def root_r(self, z):
        return kit.hull_radius(z) - self.inset

    def at(self, s, u):
        """(r, z) of the fin at span fraction s (root 0, tip 1) and chord fraction u (leading 0)."""
        z = (self.z0 + (self.tip_z0 - self.z0) * s) * (1.0 - u) + self.z1 * u
        r0 = self.root_r(z)
        return r0 + (self.tip_r - r0) * s, z

    def half(self, s, u):
        """The fin's half-thickness: an airfoil that thins to TRAIL_HALF at the hinge."""
        t = THICK_ROOT + (THICK_TIP - THICK_ROOT) * s
        return max(t * naca(u), TRAIL_HALF * u ** 4 if u < 1.0 else TRAIL_HALF)


def chord_us(n):
    """Chord fractions clustered toward the rounded leading edge."""
    return [0.5 - 0.5 * math.cos(math.pi * i / n) for i in range(n + 1)]


def solid(bm, rows, cols, pos):
    """A closed skin from pos(i, j, side) over an (rows+1) x (cols+1) grid, both sides joined
    round all four edges. Faces wound outward."""
    vs = {}
    for side in (1.0, -1.0):
        for i in range(rows + 1):
            for j in range(cols + 1):
                vs[(side, i, j)] = bm.verts.new(kit.g2b(pos(i, j, side)))
    faces = []

    def quad(a, b, c, e):
        try:
            faces.append(bm.faces.new((a, b, c, e)))
        except ValueError:
            pass
    for i in range(rows):
        for j in range(cols):
            quad(vs[(1.0, i, j)], vs[(1.0, i + 1, j)], vs[(1.0, i + 1, j + 1)], vs[(1.0, i, j + 1)])
            quad(vs[(-1.0, i, j)], vs[(-1.0, i, j + 1)], vs[(-1.0, i + 1, j + 1)], vs[(-1.0, i + 1, j)])
    for i in range(rows):      # the leading and trailing edges
        for j in (0, cols):
            quad(vs[(1.0, i, j)], vs[(-1.0, i, j)], vs[(-1.0, i + 1, j)], vs[(1.0, i + 1, j)])
    for j in range(cols):      # root and tip
        for i in (0, rows):
            quad(vs[(1.0, i, j)], vs[(1.0, i, j + 1)], vs[(-1.0, i, j + 1)], vs[(-1.0, i, j)])
    bmesh.ops.remove_doubles(bm, verts=list(vs.values()), dist=1e-4)
    live = [f for f in faces if f.is_valid]
    bmesh.ops.recalc_face_normals(bm, faces=live)
    return live


def to_object(bm, name, coll, mats, origin=None):
    me = bpy.data.meshes.new(name)
    if origin is not None:
        bmesh.ops.translate(bm, verts=bm.verts, vec=-origin)
    bm.to_mesh(me)
    bm.free()
    for m in mats:
        me.materials.append(m)
    for p in me.polygons:
        p.use_smooth = True
    try:
        me.set_sharp_from_angle(angle=math.radians(40.0))
    except (AttributeError, TypeError):
        pass
    ob = bpy.data.objects.new(name, me)
    if origin is not None:
        ob.location = origin
    coll.objects.link(ob)
    return ob


def build_fin(F, frame, name, coll, mats):
    bm = bmesh.new()
    us = chord_us(N_CHORD)

    def pos(i, j, side):
        s = i / N_SPAN
        r, z = F.at(s, us[j])
        return frame.point(r, z, side * F.half(s, us[j]))
    solid(bm, N_SPAN, N_CHORD, pos)
    for f in bm.faces:
        f.material_index = 0
    # Rib lines over the frames inside the fabric: a raised tape along the chord on each side.
    for k in range(1, RIBS + 1):
        s = (k - 0.5) / RIBS
        for side in (1.0, -1.0):
            prev = None
            for j, u in enumerate(us):
                r, z = F.at(s, u)
                h = F.half(s, u) + RIB_LIFT
                a = bm.verts.new(kit.g2b(frame.point(r - RIB_WIDTH * 0.5, z, side * h)))
                b = bm.verts.new(kit.g2b(frame.point(r + RIB_WIDTH * 0.5, z, side * h)))
                if prev is not None:
                    try:
                        f = bm.faces.new((prev[0], prev[1], b, a) if side > 0 else (prev[1], prev[0], a, b))
                        f.material_index = 1
                    except ValueError:
                        pass
                prev = (a, b)
    bm.normal_update()
    return to_object(bm, name, coll, [mats["M_Envelope"], mats["M_Tape"]])


def build_surface(F, frame, name, coll, mats, hinge_r, length):
    """The control surface behind the fin, its origin on the hinge line at hinge_r."""
    bm = bmesh.new()
    r0 = kit.hull_radius(F.z1) + SURF_CLEAR
    r1 = F.tip_r
    n_span, n_chord = 6, 6
    root_half = F.half(0.0, 1.0)
    tip_half = F.half(1.0, 1.0)

    def pos(i, j, side):
        s = i / n_span
        u = j / n_chord
        r = r0 + (r1 - r0) * s
        h0 = root_half + (tip_half - root_half) * s
        # Round at the hinge, tapering straight to a thin trailing edge.
        h = h0 * math.sqrt(max(1.0 - u, 0.0)) * (1.0 - u) + SURF_TRAIL * u
        return frame.point(r, F.z1 + 0.02 + length * u, side * h)
    solid(bm, n_span, n_chord, pos)
    for f in bm.faces:
        f.material_index = 0
    # Hinge fittings along the hinge line and a control horn near the root, on both sides.
    def block(centre, size, mat):
        c = kit.g2b(centre)
        res = bmesh.ops.create_cube(bm, size=1.0)
        for v in res["verts"]:
            local = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
            # size is (along radial, along across, along z) in the fin's frame
            g = frame.radial * local.x + frame.across * local.y + Vector((0.0, 0.0, local.z))
            v.co = c + kit.g2b(g)
        for f in {f for v in res["verts"] for f in v.link_faces}:
            f.material_index = mat
    for k in range(4):
        r = r0 + (r1 - r0) * (k + 0.5) / 4.0
        block(frame.point(r, F.z1, 0.0), (0.18, root_half * 2.6, 0.22), 1)
    horn_r = r0 + 0.6
    for side in (1.0, -1.0):
        block(frame.point(horn_r, F.z1 + 0.45, side * (root_half + 0.18)), (0.05, 0.36, 0.5), 1)
    hinge = kit.g2b(frame.point(hinge_r, F.z1, 0.0))
    bm.normal_update()
    return to_object(bm, name, coll, [mats["M_Envelope"], mats["M_Gunmetal"]], origin=hinge)


def build():
    d = load_fins()
    F = Fins(d)
    mats = kit.make_materials()
    coll = _clear(COLLECTION)
    for radial, side_name, surf_name in FINS:
        frame = Frame(radial)
        build_fin(F, frame, "Fin_%s" % side_name, coll, mats)
        build_surface(F, frame, "%s_%s" % (surf_name, side_name), coll, mats, d["hinge_r"], d["surface_length"])
    bpy.context.view_layer.update()
    return coll


def _clear(name):
    coll = bpy.data.collections.get(name)
    if coll is None:
        coll = bpy.data.collections.new(name)
        bpy.context.scene.collection.children.link(coll)
    for ob in list(coll.objects):
        bpy.data.objects.remove(ob)
    return coll


def export(coll):
    path = os.path.join(kit.repo_root(), "game", "assets", "models", "fins.glb")
    for ob in bpy.context.view_layer.objects:
        ob.select_set(False)
    for ob in coll.objects:
        ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True,
                              export_yup=True, export_extras=False, export_cameras=False, export_lights=False)
    print("exported", path)


if __name__ == "__main__":
    c = build()
    if kit.EXPORT:
        export(c)
        kit.save_blend("fins")
