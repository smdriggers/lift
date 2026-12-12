"""The outer cover (envelope) of the hull, from the nose dome's rim to the tail dome's.

The cover stretched over the frame (BulletHoleGeometry.cover_radius in Godot is the same
surface, and holes are placed on it): through the LZ 127 outline (build_control_car.hull_radius)
at the main rings' corners, flat between them round the hull, sagging inward between the rings
in the middle of each panel between longitudinals (every second corner), and round again at the
nose and tail domes. The corners are creased (sharp normals). Denser towards the blunt nose and
the tail cone, with no skin over the openings:
  - the gondola catwalk doorways, the control car's and chin turret's hatches and the dorsal
    gun's hatch (layout "envelope" "doors": z0, z1, angle0, angle1, angles round the hull from
    +x towards +y);
  - the bomb-bay doors' opening on the underside (layout "frame" "bay", "bay_half_x").
One object, "Envelope", faces outward. Godot's import (ship_art_import.gd) adds the inside face
with the cover's own shader. Ported from ShipGreybox._build_envelope.

Run headless: blender --background --factory-startup --python blender/scripts/build_envelope.py -- --export
"""

import json
import math
import os
import sys

import bmesh
import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_control_car as kit  # noqa: E402

COLLECTION = "Envelope"
N_LONG = 200
# Points round the hull per ring side (the corners, quarter, mid-side and three-quarter points).
PER_SIDE = 4
CUT_CLEAR = 0.3     # no ring of the regular spacing within this of a cut (m)
# Rows between two main rings, at least, so the sag between them is round.
PER_BAY = 10
# Normals crease where the facets meet at a corner (18° for 20 sides); the sag bends far less.
CREASE_DEG = 10.0


def load_layout():
    with open(os.path.join(kit.repo_root(), "blender", "data", "ship_layout.json"), encoding="utf-8") as f:
        return json.load(f)


def cover_radius(z, a, lay):
    """Distance from the hull axis to the cover at (z, a): BulletHoleGeometry.cover_radius."""
    fr, env = lay["frame"], lay["envelope"]
    n = fr["sides"]
    rings = [r[0] for r in fr["rings"]]
    r = kit.hull_radius(z)
    step = 2.0 * math.pi / n
    fade = env["facet_fade"]
    if z < rings[0]:
        w = min(max(1.0 - (rings[0] - z) / fade, 0.0), 1.0)
    elif z > rings[-1]:
        w = min(max(1.0 - (z - rings[-1]) / fade, 0.0), 1.0)
    else:
        w = 1.0
    facet = r * math.cos(step * 0.5) / math.cos(a - round(a / step) * step)
    sag = 0.0
    if rings[0] <= z < rings[-1]:
        i = max(k for k in range(len(rings) - 1) if rings[k] <= z)
        u = (z - rings[i]) / (rings[i + 1] - rings[i])
        v = ((a / step - 0.5) % 2.0) * 0.5
        sag = env["sag"] * r / env["max_radius"] * math.sin(math.pi * u) * math.sin(math.pi * v)
    return r + (facet - r) * w - sag


def cover_point(z, a, lay, inset=0.0):
    """A point on the cover (Godot ship space), `inset` in from it towards the axis."""
    r = cover_radius(z, a, lay) - inset
    return (r * math.cos(a), kit.AXIS_Y + r * math.sin(a), z)


def hull_point(z, a, lay):
    return kit.g2b(cover_point(z, a, lay))


def build():
    lay = load_layout()
    env = lay["envelope"]
    fr = lay["frame"]
    z_nose, z_tail = env["z_nose"], env["z_tail"]
    doors = env["doors"]
    bay0, bay1 = fr["bay"]
    bay_hx = fr["bay_half_x"]

    cuts = [bay0, bay1]
    n_around = fr["sides"] * PER_SIDE
    angles = [2.0 * math.pi * j / n_around for j in range(n_around + 1)]
    for d in doors:
        cuts += [d[0], d[1]]
        angles += [d[2], d[3]]
    angles.sort()
    # Rows: the cuts, every main ring (where the cover rests on the frame), PER_BAY between
    # rings, and a denser spacing towards the ends.
    rings = [r[0] for r in fr["rings"]]
    fixed = list(cuts) + [z for z in rings if z_nose < z < z_tail]
    zl = list(fixed)
    extra = []
    for i in range(N_LONG + 1):
        extra.append(z_nose + (z_tail - z_nose) * (0.5 - 0.5 * math.cos(math.pi * i / N_LONG)))
    for za, zb in zip(rings, rings[1:]):
        extra += [za + (zb - za) * k / PER_BAY for k in range(1, PER_BAY)]
    for z in sorted(extra):
        if z_nose - 1e-4 <= z <= z_tail + 1e-4 and all(abs(z - c) > CUT_CLEAR for c in fixed) \
                and all(abs(z - c) > 0.2 for c in zl):
            zl.append(z)
    zl.sort()

    mats = kit.make_materials()
    coll = _clear(COLLECTION)
    bm = bmesh.new()
    verts = {}

    def vert(i, j):
        key = (i, j)
        v = verts.get(key)
        if v is None:
            v = bm.verts.new(hull_point(zl[i], angles[j], lay))
            verts[key] = v
        return v

    for i in range(len(zl) - 1):
        z0, z1 = zl[i], zl[i + 1]
        in_bay = z0 >= bay0 - 0.001 and z1 <= bay1 + 0.001
        zm = (z0 + z1) * 0.5
        for j in range(len(angles) - 1):
            a0, a1 = angles[j], angles[j + 1]
            if a1 - a0 < 1e-5:
                continue
            am = (a0 + a1) * 0.5
            if in_bay and math.sin(am) < 0.0 and abs(kit.hull_radius(z0) * math.cos(am)) < bay_hx:
                continue
            if any(d[0] < zm < d[1] and d[2] < am < d[3] for d in doors):
                continue
            # Counter-clockwise seen from outside (Blender's and glTF's front face): outward.
            q = [vert(i, j), vert(i, j + 1), vert(i + 1, j + 1), vert(i + 1, j)]
            try:
                bm.faces.new(q)
            except ValueError:
                pass
    # Angles 0 and 2π are the same seam: weld it, and any zero-length rings at the ends.
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    me = bpy.data.meshes.new("Envelope")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mats["M_Envelope"])
    for p in me.polygons:
        p.use_smooth = True
    me.set_sharp_from_angle(angle=math.radians(CREASE_DEG))
    ob = bpy.data.objects.new("Envelope", me)
    coll.objects.link(ob)
    print("envelope: %d faces, %d rings" % (len(me.polygons), len(zl)))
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
    path = os.path.join(kit.repo_root(), "game", "assets", "models", "envelope.glb")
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
        kit.save_blend("envelope")
