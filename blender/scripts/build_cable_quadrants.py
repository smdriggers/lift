"""The control-cable quadrants at the aft end of the keel: where the rudder and elevator cables
are tended and repaired (ControlSurfaces, DESIGN.md §8).

Two devices, each written about its own pivot (the point ControlSurfaces places the quadrant at;
the keel floor is 1.0 m below it, the walkway towards +x, the cables run forward, -z):

  Rudder_Frame      a portal of steel channel on a bolted floor plate holding a vertical axle:
                    a graduated brass sector lying flat on it, a red tensioner lever, a name
                    plate, and the two control cables off the sector's rim, with turnbuckles, to
                    a cable box on a stand
  Rudder_Pointer    the red pointer over the sector's scale; ControlSurfaces turns it about y
  Elevator_Frame    the same with the axle along x and the sector standing on edge facing the
                    walkway
  Elevator_Pointer  turned about x

Run headless: blender --background --factory-startup --python blender/scripts/build_cable_quadrants.py -- --export
"""
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_control_car as kit  # noqa: E402
import detail_kit as dk  # noqa: E402

EXPORT = "--export" in sys.argv
COLLECTION = "CableQuadrants"
Part = kit.Part

FLOOR = -1.0          # the keel floor, below the pivot
R_HUB = 0.07
R_RIM = 0.34          # the sector's rim (flanges); the groove with the cable sits just inside
R_GROOVE = 0.31
SPAN = math.radians(50.0)   # the sector spans +-SPAN about forward
BOX_Z = -1.3          # the cable box's centre
SHEAVE_Z = BOX_Z + 0.15


def V(*a):
    return Vector(a)


def pol(u, n_axis, r, phi, off=0.0):
    """A point on the sector at radius r, angle phi from forward (-z), in the plane spanned by
    forward and u, off along the axle."""
    return u * (r * math.sin(phi)) + V(0, 0, -1) * (r * math.cos(phi)) + n_axis * off


def sector(p, u, n, r0, r1, a0, a1, t0, t1, mat, steps=14):
    """An annular sector solid between axle offsets t0 and t1."""
    outer_a, outer_b, inner_a, inner_b = [], [], [], []
    for i in range(steps + 1):
        phi = a0 + (a1 - a0) * i / steps
        outer_a.append(p.v(pol(u, n, r1, phi, t0)))
        outer_b.append(p.v(pol(u, n, r1, phi, t1)))
        inner_a.append(p.v(pol(u, n, r0, phi, t0)))
        inner_b.append(p.v(pol(u, n, r0, phi, t1)))
    faces = []
    for i in range(steps):
        j = i + 1
        faces.append(p.face([outer_b[i], outer_b[j], inner_b[j], inner_b[i]], mat))   # top
        faces.append(p.face([outer_a[j], outer_a[i], inner_a[i], inner_a[j]], mat))   # bottom
        faces.append(p.face([outer_a[i], outer_a[j], outer_b[j], outer_b[i]], mat))   # rim
        faces.append(p.face([inner_a[j], inner_a[i], inner_b[i], inner_b[j]], mat))   # bore
    faces.append(p.face([inner_a[0], outer_a[0], outer_b[0], inner_b[0]], mat))
    faces.append(p.face([outer_a[-1], inner_a[-1], inner_b[-1], outer_b[-1]], mat))
    p._solid(faces)


def wire(p, a, b, r=0.006):
    p.cyl(a, b, r, "M_Wire", segs=6)


def turnbuckle(p, a, b, t=0.45):
    c = Vector(a).lerp(Vector(b), t)
    d = (Vector(b) - Vector(a)).normalized()
    p.cyl(c - d * 0.05, c + d * 0.05, 0.011, "M_Brass", segs=8)
    for s in (-1, 1):
        p.cyl(c + d * 0.05 * s, c + d * 0.08 * s, 0.014, "M_Steel", segs=8)


def build(rudder):
    """One quadrant. rudder: vertical axle, flat sector. Otherwise: axle along x, sector on edge."""
    name = "Rudder" if rudder else "Elevator"
    n = V(0, 1, 0) if rudder else V(1, 0, 0)      # the axle
    u = V(1, 0, 0) if rudder else V(0, 1, 0)      # across the sector, in its plane
    frame = Part("%s_Frame" % name)
    ptr = Part("%s_Pointer" % name)

    # Floor plate, bolted down.
    frame.box(V(0, FLOOR + 0.01, 0), (0.7, 0.02, 0.62), "M_Gunmetal")
    for sx in (-1, 1):
        for sz in (-1, 1):
            frame.cyl(V(sx * 0.3, FLOOR + 0.02, sz * 0.26), V(sx * 0.3, FLOOR + 0.045, sz * 0.26), 0.018, "M_Steel", segs=6)

    if rudder:
        # A portal: two uprights and a cross bar (channel), the axle between a bearing on the
        # plate and one hung under the bar.
        top = 0.40
        for sx in (-1, 1):
            frame.box(V(sx * 0.27, (FLOOR + top) * 0.5, 0), (0.05, top - FLOOR, 0.07), "M_Olive")
            frame.box(V(sx * 0.27, (FLOOR + top) * 0.5, 0), (0.07, top - FLOOR - 0.06, 0.03), "M_Olive")
            frame.strut(V(sx * 0.27, FLOOR + 0.04, 0), V(sx * 0.1, FLOOR + 0.35, 0), 0.03, "M_Olive")
        frame.box(V(0, top, 0), (0.62, 0.06, 0.08), "M_Olive")
        frame.box(V(0, FLOOR + 0.2, 0), (0.14, 0.34, 0.14), "M_Gunmetal")           # lower bearing
        frame.box(V(0, top - 0.09, 0), (0.12, 0.12, 0.12), "M_Gunmetal")            # upper bearing
        frame.cyl(V(0, FLOOR + 0.05, 0), V(0, top, 0), 0.028, "M_Steel", segs=12)
        frame.cyl(V(0, -0.04, 0), V(0, 0.03, 0), R_HUB, "M_Brass", segs=20)
        # Name plate on the cross bar, facing the walkway, and the red tensioner lever.
        frame.box(V(0.0, top, 0.043), (0.3, 0.05, 0.004), "M_Brass")
        dk.text(frame, "RUDDER CABLES", V(0.0, top, 0.047), V(1, 0, 0), V(0, 1, 0), 0.028, "M_Ink")
        frame.strut(V(0.27, top - 0.02, 0.0), V(0.27, top + 0.34, -0.14), 0.022, "M_RedEnamel")
        dk.rbox(frame, V(0.27, top + 0.37, -0.15), (0.06, 0.06, 0.06), "M_RedEnamel", bevel=0.02)
    else:
        # Two upright plates either side of the sector, an axle across them, a bearing on each.
        top = 0.04
        for sx in (-1, 1):
            frame.box(V(sx * 0.17, (FLOOR + top) * 0.5 - 0.02, 0), (0.04, top - FLOOR + 0.04, 0.34), "M_Olive")
            frame.box(V(sx * 0.17, top + 0.03, 0), (0.07, 0.09, 0.14), "M_Gunmetal")
            frame.strut(V(sx * 0.17, FLOOR + 0.05, -0.15), V(sx * 0.17, FLOOR + 0.5, -0.02), 0.03, "M_Olive")
            frame.strut(V(sx * 0.17, FLOOR + 0.05, 0.15), V(sx * 0.17, FLOOR + 0.5, 0.02), 0.03, "M_Olive")
        frame.box(V(0, FLOOR + 0.04, 0.0), (0.38, 0.05, 0.4), "M_Olive")
        frame.cyl(V(-0.25, 0, 0), V(0.25, 0, 0), 0.028, "M_Steel", segs=12)
        frame.cyl(V(-0.04, 0, 0), V(0.04, 0, 0), R_HUB, "M_Brass", segs=20)
        # Name plate across the top of the near upright, and the red tensioner lever.
        frame.box(V(0.2, FLOOR + 0.3, 0.0), (0.004, 0.06, 0.3), "M_Brass")
        dk.text(frame, "ELEVATOR CABLES", V(0.203, FLOOR + 0.3, 0.0), V(0, 0, -1), V(0, 1, 0), 0.026, "M_Ink")
        frame.strut(V(0.24, 0.02, 0.0), V(0.34, 0.3, -0.06), 0.022, "M_RedEnamel")
        dk.rbox(frame, V(0.35, 0.33, -0.065), (0.06, 0.06, 0.06), "M_RedEnamel", bevel=0.02)

    # The sector: a brass web between two flanges, so the rim is a groove the cable runs in; the
    # scale is engraved on the face the pointer sweeps.
    sector(frame, u, n, R_HUB, R_GROOVE - 0.005, -SPAN - 0.1, SPAN + 0.1, -0.012, 0.012, "M_Brass")
    for off in (-0.02, 0.014):
        sector(frame, u, n, R_GROOVE - 0.04, R_RIM, -SPAN - 0.1, SPAN + 0.1, off, off + 0.006, "M_Brass")
    face = 0.0125
    for k in range(-5, 6):
        phi = math.radians(k * 10.0)
        length = 0.07 if k % 5 == 0 else 0.04
        a = pol(u, n, R_GROOVE - 0.045, phi, face)
        b = pol(u, n, R_GROOVE - 0.045 - length, phi, face)
        frame.strut(a, b, 0.006 if k else 0.012, "M_Ink", t2=0.002)
    # The cable round the groove, and off the two ends to the cable box.
    ends = []
    prev = None
    for i in range(0, 25):
        phi = -SPAN + 2 * SPAN * i / 24
        q = pol(u, n, R_GROOVE, phi)
        if prev is not None:
            wire(frame, prev, q)
        prev = q
    for s in (-1, 1):
        e = pol(u, n, R_GROOVE, s * SPAN)
        g = u * (0.16 * s) + V(0, 0, SHEAVE_Z)
        wire(frame, e, g)
        turnbuckle(frame, e, g)
        frame.cyl(g, g + V(0, 0, -0.12), 0.012, "M_Brass", segs=8)
        frame.cyl(g, g + V(0, 0, -0.012), 0.022, "M_Steel", segs=10)  # fairlead ring
    # The cable box on its stand: the cables end in it.
    wide, tall = (0.5, 0.36) if rudder else (0.36, 0.5)
    frame.box(V(0, 0, BOX_Z), (wide, tall, 0.26), "M_Gunmetal")
    frame.box(V(0, 0, BOX_Z + 0.131), (wide + 0.02, tall + 0.02, 0.01), "M_Steel")
    frame.box(V(0, FLOOR + 0.01, BOX_Z), (0.5, 0.02, 0.34), "M_Gunmetal")
    bottom = -tall * 0.5
    for s in (-1, 1):
        frame.box(V(s * 0.16, (FLOOR + 0.02 + bottom) * 0.5, BOX_Z), (0.04, bottom - FLOOR - 0.02, 0.04), "M_Olive")

    # The pointer, a red arm over the scale with a brass cap, turned by ControlSurfaces.
    off = 0.036
    ptr.cyl(pol(u, n, 0.0, 0.0, off - 0.004), pol(u, n, 0.0, 0.0, off + 0.012), 0.03, "M_Brass", segs=14)
    ptr.strut(pol(u, n, 0.02, 0.0, off), pol(u, n, R_GROOVE - 0.03, 0.0, off), 0.016, "M_RedEnamel", t2=0.006)
    ptr.strut(pol(u, n, 0.02, math.pi, off), pol(u, n, 0.11, math.pi, off), 0.026, "M_RedEnamel", t2=0.006)
    return frame, ptr


def build_all():
    mats = kit.make_materials()
    coll = _clear(COLLECTION)
    for rudder in (True, False):
        for part in build(rudder):
            kit.finish(part, coll, mats)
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
    path = os.path.join(kit.repo_root(), "game", "assets", "models", "cable_quadrants.glb")
    for ob in bpy.context.view_layer.objects:
        ob.select_set(False)
    for ob in coll.objects:
        ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True,
                              export_yup=True, export_extras=False, export_cameras=False, export_lights=False)
    print("exported", path)


if __name__ == "__main__":
    c = build_all()
    if EXPORT:
        export(c)
        kit.save_blend("cable_quadrants")
