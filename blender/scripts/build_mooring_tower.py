"""The mooring mast on the inter-mission screen's sky island (DESIGN.md §9.2, IMPLEMENTATION.md
§16): a high mast in the manner of the 1920s ones (Cardington, Lakehurst), red-oxide lattice
steel on four concrete piers, that the ship rides at by her nose.

Godot space, origin on the ground at the foot of the mast's axis, +y up. The ship lies towards +z
(her nose points back at the mast, -z in her own space).

  Mast_Tower   the fixed mast: piers, four tapering legs, girts and cross bracing, the lift shaft
               up the middle, the caged ladder, the top platform with its rails, the winch house
               and cable drums at the foot
  Mast_Head    the turning head, written about its pivot on the mast's axis at the platform
               (HEAD_Y): the turntable drum, the king post, the mooring boom and the yoke that
               grips the rim of the ship's nose dome, a red warning lamp. The game turns it about
               y with the ship as she swings to the wind.

The yoke's centre is at (0, COUPLING_Y, YOKE_Z): the ship's nose dome rim (ShipGreybox
end_turret_centre(-1): z -117.1, on the hull axis, 14.5 m above the keel floor) goes there, so
the ship's origin is at (0, COUPLING_Y - 14.5, YOKE_Z + 117.1) in mast space (MooringBackdrop).

Run headless: blender --background --factory-startup --python blender/scripts/build_mooring_tower.py -- --export
"""
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_control_car as kit  # noqa: E402
import detail_kit as dk  # noqa: E402

EXPORT = "--export" in sys.argv
COLLECTION = "MooringTower"
Part = kit.Part

PAINT = "M_RedOxide"
BASE_HALF = 6.0        # legs' half-spacing at the piers
TOP_HALF = 2.2         # ...and at the platform
PIER_Y = 1.2           # top of the concrete piers
HEAD_Y = 33.0          # the platform deck: the head turns about the axis here
COUPLING_Y = 38.5      # the yoke's centre: the ship's hull axis
YOKE_Z = 4.2           # the yoke's centre, ahead of the mast towards the ship
DOME_R = 1.9           # the ship's nose dome radius, which the yoke rings
LEG = 0.55             # leg section
GIRT = 0.32
BRACE = 0.22
BAYS = 7               # girt levels from the piers to the platform


def V(*a):
    return Vector(a)


def half_at(y):
    t = (y - PIER_Y) / (HEAD_Y - PIER_Y)
    return BASE_HALF + (TOP_HALF - BASE_HALF) * t


def corner(sx, sz, y):
    h = half_at(y)
    return V(sx * h, y, sz * h)


def build_tower():
    p = Part("Mast_Tower")
    corners = [(1, 1), (-1, 1), (-1, -1), (1, -1)]
    # Concrete piers with a bolted shoe on each.
    for sx, sz in corners:
        c = V(sx * BASE_HALF, PIER_Y * 0.5 - 0.4, sz * BASE_HALF)
        dk.rbox(p, c, (2.2, PIER_Y + 0.8, 2.2), "M_Concrete", bevel=0.08)
        p.box(V(sx * BASE_HALF, PIER_Y + 0.08, sz * BASE_HALF), (1.2, 0.16, 1.2), "M_GunSteel")
    # The legs, each up from its pier to the platform.
    for sx, sz in corners:
        p.strut(corner(sx, sz, PIER_Y), corner(sx, sz, HEAD_Y), LEG, PAINT)
    # Girts at every level and X bracing on every face between them.
    levels = [PIER_Y + 0.6 + (HEAD_Y - PIER_Y - 0.6) * i / BAYS for i in range(BAYS + 1)]
    for i, y in enumerate(levels):
        for k in range(4):
            a = corner(*corners[k], y)
            b = corner(*corners[(k + 1) % 4], y)
            p.strut(a, b, GIRT, PAINT)
        if i == 0:
            continue
        y0 = levels[i - 1]
        for k in range(4):
            a0 = corner(*corners[k], y0)
            b0 = corner(*corners[(k + 1) % 4], y0)
            a1 = corner(*corners[k], y)
            b1 = corner(*corners[(k + 1) % 4], y)
            p.strut(a0, b1, BRACE, PAINT)
            p.strut(b0, a1, BRACE, PAINT)
            # Gusset plates where the braces cross.
            mid = (a0 + b1 + b0 + a1) * 0.25
            p.box(mid, (0.45, 0.45, 0.45), PAINT)
        # Plan bracing every other level keeps the square square.
        if i % 2 == 0:
            p.strut(corner(1, 1, y), corner(-1, -1, y), BRACE, PAINT)
            p.strut(corner(-1, 1, y), corner(1, -1, y), BRACE, PAINT)
    # The lift shaft up the middle: a steel tube with banded joints, and its motor house on top
    # under the platform.
    p.cyl(V(0, 0.0, 0), V(0, HEAD_Y - 0.4, 0), 0.9, "M_Steel", segs=16)
    for y in levels[1:]:
        dk.torus(p, V(0, y, 0), V(0, 1, 0), 0.92, 0.07, "M_GunSteel", segs=16, rsegs=6)
    dk.rbox(p, V(0, 1.4, 1.3), (1.6, 2.8, 0.8), "M_GunSteel", bevel=0.05)   # the lift's door frame
    # The caged ladder up the -x face (the backup to the lift).
    lx = -1.4
    for s in (-0.25, 0.25):
        p.strut(V(lx, 0.0, s), V(lx, HEAD_Y, s), 0.07, "M_GunSteel")
    y = 0.3
    while y < HEAD_Y:
        p.strut(V(lx, y, -0.25), V(lx, y, 0.25), 0.04, "M_GunSteel")
        y += 0.3
    y = 2.6
    while y < HEAD_Y:
        dk.torus(p, V(lx - 0.38, y, 0), V(0, 1, 0), 0.42, 0.03, "M_GunSteel", segs=12, rsegs=4,
                 arc=math.pi * 1.3, start=math.pi * 0.35)
        y += 1.2
    # The platform: a square deck with a skirt, railings with three courses and a toe board.
    deck_half = TOP_HALF + 1.4
    p.box(V(0, HEAD_Y - 0.15, 0), (deck_half * 2, 0.3, deck_half * 2), "M_FloorPlate")
    p.box(V(0, HEAD_Y - 0.55, 0), (deck_half * 2 + 0.1, 0.5, deck_half * 2 + 0.1), PAINT)
    for sx, sz in corners:
        # Knee brackets from each leg out under the overhang.
        p.strut(corner(sx, sz, HEAD_Y - 3.0), V(sx * deck_half, HEAD_Y - 0.6, sz * deck_half), 0.25, PAINT)
    rail_pts = [V(sx * deck_half, 0, sz * deck_half) for sx, sz in corners]
    for k in range(4):
        a, b = rail_pts[k], rail_pts[(k + 1) % 4]
        for hgt in (0.45, 0.8, 1.1):
            p.strut(a + V(0, HEAD_Y + hgt, 0), b + V(0, HEAD_Y + hgt, 0), 0.06, "M_GunSteel")
        p.strut(a + V(0, HEAD_Y + 0.08, 0), b + V(0, HEAD_Y + 0.08, 0), 0.16, PAINT)
        n = 5
        for i in range(n + 1):
            q = a.lerp(b, i / n)
            p.strut(q + V(0, HEAD_Y, 0), q + V(0, HEAD_Y + 1.12, 0), 0.07, "M_GunSteel")
    # At the foot: the winch house (where the mooring lines are hauled in), cable drums, a fuel
    # and water hydrant, and a concrete apron.
    p.box(V(0, -0.1, 0), (BASE_HALF * 2 + 6.0, 0.3, BASE_HALF * 2 + 6.0), "M_Concrete")
    wh = V(-11.0, 0.0, -2.0)
    p.box(wh + V(0, 1.7, 0), (6.0, 3.4, 4.5), "M_GreenPaint")
    # Pitched roof as two slabs.
    for s in (-1, 1):
        c = wh + V(0, 4.05, s * 1.2)
        ang = math.radians(28.0) * -s
        rot = Matrix.Rotation(ang, 3, "X")
        p.box(c, (6.5, 0.14, 2.75), "M_Tarpaper", rot)
    p.box(wh + V(3.02, 1.1, 0.6), (0.06, 2.2, 1.1), "M_WoodDark")             # door
    for wz in (-1.3, 1.6):
        p.box(wh + V(3.02, 2.2, wz), (0.06, 0.8, 0.9), "M_Ink")   # windows
    p.cyl(wh + V(-1.5, 3.4, -1.2), wh + V(-1.5, 6.0, -1.2), 0.22, "M_GunSteel", segs=10)   # stove pipe
    for i, (dx, dz) in enumerate(((4.5, 4.5), (-4.5, 8.5))):
        c = V(dx + wh.x + 8.0, 0.9, dz)
        dk.lathe_axis(p, [(0.0, -0.8), (0.9, -0.8), (0.9, -0.7), (0.55, -0.7), (0.55, 0.7),
                          (0.9, 0.7), (0.9, 0.8), (0.0, 0.8)], c, V(1, 0, 0), "M_Wood", segs=14)
        for s in (-1, 1):
            p.box(c + V(s * 0.85, -0.45, 0), (0.12, 0.9, 1.6), "M_GunSteel")
        dk.lathe_axis(p, [(0.62, -0.68), (0.62, 0.68)], c, V(1, 0, 0), "M_Wire", segs=14)
    # A hydrant post with a brass valve.
    p.cyl(V(7.6, 0.0, -7.6), V(7.6, 1.1, -7.6), 0.18, "M_Red", segs=10)
    dk.torus(p, V(7.6, 1.15, -7.6), V(0, 1, 0), 0.2, 0.04, "M_Brass", segs=12, rsegs=5)
    return p


def build_head():
    """Written about its pivot: the mast's axis at the platform deck (HEAD_Y)."""
    p = Part("Mast_Head")
    top = COUPLING_Y - HEAD_Y
    # Turntable drum with a bolted rim and a gear ring.
    p.cyl(V(0, 0.0, 0), V(0, 1.0, 0), 1.6, PAINT, segs=24)
    dk.torus(p, V(0, 1.0, 0), V(0, 1, 0), 1.6, 0.09, "M_GunSteel", segs=24, rsegs=6)
    dk.torus(p, V(0, 0.15, 0), V(0, 1, 0), 1.65, 0.08, "M_Brass", segs=24, rsegs=6)
    dk.bolt_ring(p, V(0, 1.02, 0), V(0, 1, 0), 1.35, 16, 0.05, 0.05, "M_GunSteel")
    # The king post: a tapering steel column up to the coupling's height and a little over.
    p.cyl(V(0, 1.0, 0), V(0, top + 1.2, 0), 0.7, "M_Steel", segs=16, r2=0.5)
    dk.torus(p, V(0, top + 1.2, 0), V(0, 1, 0), 0.5, 0.08, "M_GunSteel", segs=16, rsegs=6)
    # The mooring boom out to the yoke: a box girder with a diagonal tie from the post's top.
    a = V(0, top, 0.5)
    b = V(0, top, YOKE_Z - DOME_R - 0.3)
    p.strut(a, b, 0.7, PAINT, t2=0.9)
    p.strut(V(0, top + 1.2, 0.2), V(0, top + 0.5, YOKE_Z - DOME_R - 0.4), 0.18, "M_GunSteel")
    p.strut(V(0, 1.2, 0.6), V(0, top - 0.45, YOKE_Z - DOME_R - 0.6), 0.25, PAINT)
    # The yoke: a ring round the dome's rim, held by three arms from a hub on the boom's end,
    # padded with leather where it bears on the ship.
    yc = V(0, top, YOKE_Z)
    dk.torus(p, yc, V(0, 0, 1), DOME_R + 0.22, 0.16, PAINT, segs=32, rsegs=8)
    dk.torus(p, yc + V(0, 0, 0.12), V(0, 0, 1), DOME_R + 0.05, 0.08, "M_Leather", segs=32, rsegs=6)
    hub = V(0, top, YOKE_Z - DOME_R - 0.3)
    for k in range(3):
        ang = math.radians(90.0 + 120.0 * k)
        rim = yc + V(math.cos(ang), math.sin(ang), 0.0) * (DOME_R + 0.22)
        p.strut(hub, rim, 0.18, PAINT)
    p.box(hub, (0.9, 0.9, 0.5), PAINT)
    # The warning lamp on the post's top, in a little cage.
    lamp = V(0, top + 1.45, 0)
    p.cyl(V(0, top + 1.2, 0), lamp, 0.12, "M_GunSteel", segs=8)
    dk.lathe_axis(p, [(0.0, -0.2), (0.22, -0.18), (0.24, 0.0), (0.2, 0.2), (0.0, 0.26)], lamp + V(0, 0.2, 0),
                  V(0, 1, 0), "M_LampRed", segs=14, closed=False)
    for k in range(4):
        ang = math.tau * k / 4
        o = V(math.cos(ang), 0, math.sin(ang)) * 0.3
        p.strut(lamp + o, lamp + o + V(0, 0.48, 0), 0.03, "M_GunSteel")
    return p


def build_all():
    mats = kit.make_materials()
    coll = _clear(COLLECTION)
    for part in (build_tower(), build_head()):
        kit.finish(part, coll, mats)
    head = bpy.data.objects["Mast_Head"]
    head.location = kit.g2b((0.0, HEAD_Y, 0.0))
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
    path = os.path.join(kit.repo_root(), "game", "assets", "models", "mooring_tower.glb")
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
        kit.save_blend("mooring_tower")
