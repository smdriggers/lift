"""Build the Lift bomb bay: the bomb, the racks, the clamshell doors and the opening's frame.

M7 art pass (zeppelin-blender-brief.md §2, DESIGN.md §7.5, refs/bomb-bay-sketch.png). Visual only.
The keel catwalk over the bay (plank, railings) is build_keel.py's. Dimensions come from the layout
Godot dumps (`--dump-layout`), so the bombs sit in BombBay's slots.

Objects, all in Godot axes (exported +Y up), each in the space BombBay parents it to:
  - Bomb: one bomb, its own origin at its centre, nose toward -Z (BombBay copies it per slot and
    for every bomb that falls). Ogive nose with a fuze, parallel body, tapered tail with a box-fin
    ring, a suspension lug, a yellow band.
  - Bay_racks: bay space (origin on the keel floor at the bay's centre). Per rack: angle-section
    uprights and top frame, diagonal bracing on the outer face, and over each bomb station a
    hanger bar with a release unit, a shackle and two pairs of sway-brace pads.
  - Bay_frame: bay space. Skirts from the hinge lines up to the hull, the fore and aft coamings,
    hinge rails, the door actuator rods' brackets.
  - Bay_door_port / Bay_door_stbd: each in its door pivot's space (origin on the hinge line):
    a skin with lapped seams, longitudinal and transverse ribs inside, hinge knuckles.

Run headless: blender --background --factory-startup --python blender/scripts/build_bomb_bay.py -- --export
"""
import json
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_control_car as kit  # noqa: E402
import build_keel as keel        # noqa: E402

EXPORT = "--export" in sys.argv
COLLECTION = "BombBay"

kit.MATS.update({
    "M_BombOlive": ((0.3, 0.34, 0.2), 0.3, 0.6, 0.0, False),
    "M_BombBand": ((0.85, 0.68, 0.12), 0.1, 0.6, 0.0, False),
    "M_RackSteel": ((0.24, 0.25, 0.26), 0.75, 0.45, 0.0, False),
    "M_BayDoor": ((0.66, 0.67, 0.68), 0.75, 0.38, 0.0, False),
    "M_Pad": ((0.25, 0.18, 0.12), 0.0, 0.8, 0.0, False),
})
STEEL = "M_RackSteel"


def lathe_z(p, prof, mat, segs=16, z0=0.0):
    """Revolve (r, z) points about the Z axis (Godot), from the first point to the last."""
    rings = []
    for r, z in prof:
        if r < 1e-6:
            rings.append([p.v((0.0, 0.0, z0 + z))])
        else:
            rings.append([p.v((r * math.cos(math.tau * i / segs), r * math.sin(math.tau * i / segs), z0 + z))
                          for i in range(segs)])
    faces = []
    for ra, rb in zip(rings, rings[1:]):
        for i in range(segs):
            j = (i + 1) % segs
            if len(ra) == 1 and len(rb) == 1:
                continue
            if len(ra) == 1:
                faces.append(p.face([ra[0], rb[j], rb[i]], mat))
            elif len(rb) == 1:
                faces.append(p.face([ra[i], ra[j], rb[0]], mat))
            else:
                faces.append(p.face([ra[i], ra[j], rb[j], rb[i]], mat))
    p._solid(faces)


# --- Bomb ---------------------------------------------------------------------------------------
def build_bomb(bb):
    p = kit.Part("Bomb")
    L, r = bb["bomb_length"], bb["bomb_radius"]
    nose = -L * 0.5
    body0 = nose + r * 1.3
    body1 = body0 + L * 0.42
    tail1 = L * 0.5 - 0.02
    prof = [(0.0, nose - 0.04), (0.018, nose - 0.04), (0.018, nose - 0.005)]          # fuze
    for k in range(1, 8):                                                               # ogive nose
        t = k / 7.0
        prof.append((r * math.sin(t * math.pi * 0.5) ** 0.7, nose + (body0 - nose) * (1.0 - math.cos(t * math.pi * 0.5))))
    prof += [(r, body1), (r * 0.36, tail1 - 0.12), (r * 0.36, tail1), (0.0, tail1)]
    lathe_z(p, prof, "M_BombOlive", segs=16)
    # Yellow band and the filling-plug ring.
    lathe_z(p, [(r * 1.012, body0 + 0.05), (r * 1.012, body0 + 0.11)], "M_BombBand", segs=16)
    lathe_z(p, [(r * 1.008, body1 - 0.06), (r * 1.008, body1 - 0.03)], "M_BombBand", segs=16)
    # Box tail: four fins and a ring of struts round their tips.
    fz0, fz1 = tail1 - 0.26, tail1
    for k in range(4):
        a = math.pi * 0.5 * k + math.pi * 0.25
        dx, dy = math.cos(a), math.sin(a)
        root, tip = r * 0.4, r * 1.05
        q = [(dx * root, dy * root, fz1), (dx * tip, dy * tip, fz1), (dx * tip, dy * tip, fz0 + 0.05), (dx * root, dy * root, fz0 - 0.06)]
        for flip in (False, True):
            vs = [p.v(v) for v in (reversed(q) if flip else q)]
            p.face(vs, "M_BombOlive")
    box_r = r * 0.95
    for k in range(4):
        a0 = math.pi * 0.5 * k + math.pi * 0.25
        a1 = a0 + math.pi * 0.5
        q0 = Vector((math.cos(a0) * box_r, math.sin(a0) * box_r, 0.0))
        q1 = Vector((math.cos(a1) * box_r, math.sin(a1) * box_r, 0.0))
        quad = [q0 + Vector((0, 0, fz1 - 0.1)), q1 + Vector((0, 0, fz1 - 0.1)), q1 + Vector((0, 0, fz1)), q0 + Vector((0, 0, fz1))]
        for flip in (False, True):
            vs = [p.v(v) for v in (reversed(quad) if flip else quad)]
            p.face(vs, "M_BombOlive")
    # Suspension lug on top, at the centre of gravity.
    cg = nose + L * 0.42
    p.box((0.0, r + 0.012, cg), (0.03, 0.024, 0.08), "M_Steel")
    p.cyl((-0.012, r + 0.035, cg), (0.012, r + 0.035, cg), 0.014, "M_Steel", segs=8)
    return p


# --- Racks --------------------------------------------------------------------------------------
def build_racks(bb):
    p = kit.Part("Bay_racks")
    dy = bb["door_y"]
    rows, cols = bb["row_y"], bb["column_x"]
    r = bb["bomb_radius"]
    top = rows[-1] + bb["stagger_y"] + 0.35
    bot = dy + 0.1                       # clear of the door skins
    for rack in range(4):
        side = -1.0 if rack < 2 else 1.0
        zc = bb["rack_z"][rack % 2]
        x0 = side * (cols[0] - 0.22)
        x1 = side * (cols[1] + 0.22)
        for x in (x0, x1):
            for dz in (-0.5, 0.5):
                p.box((x, (top + bot) * 0.5, zc + dz), (0.05, top - bot, 0.05), STEEL)
                p.box((x, bot + 0.02, zc + dz), (0.12, 0.04, 0.12), STEEL)          # foot plate
            p.box((x, top, zc), (0.05, 0.05, 1.06), STEEL)                           # top rail
            p.box((x, bot + 0.15, zc), (0.04, 0.04, 1.0), STEEL)                     # bottom rail
        for dz in (-0.5, 0.5):
            p.box(((x0 + x1) * 0.5, top, zc + dz), (abs(x1 - x0) + 0.05, 0.05, 0.05), STEEL)
            # Feet down to the bay's hinge rail, braced back to the keel's base girder.
            p.strut((x0, bot, zc + dz), (side * 1.45, bot + 0.55, zc + dz), 0.03, STEEL)
        # Diagonal bracing on the outer and inner faces (the inner one high, clear of the bombs).
        p.strut((x1, bot + 0.15, zc - 0.5), (x1, top, zc + 0.5), 0.025, STEEL)
        p.strut((x1, bot + 0.15, zc + 0.5), (x1, top, zc - 0.5), 0.025, STEEL)
        p.strut((x0, top - 0.25, zc - 0.5), (x0, top, zc), 0.025, STEEL)
        p.strut((x0, top - 0.25, zc + 0.5), (x0, top, zc), 0.025, STEEL)
        # Bomb stations.
        for row in range(len(rows)):
            for col in range(2):
                yb = rows[row] + bb["stagger_y"] * col
                y = yb + r + 0.04
                xc = side * cols[col]
                xo = x0 if col == 0 else x1
                for dz in (-0.5, 0.5):
                    p.box(((xo + xc) * 0.5, y, zc + dz), (abs(xo - xc) + 0.03, 0.035, 0.035), STEEL)
                p.box((xc, y + 0.01, zc), (0.05, 0.03, 1.0), STEEL)                   # hanger bar
                # Release unit over the lug, its shackle down to the bomb.
                cg = -bb["bomb_length"] * 0.5 + bb["bomb_length"] * 0.42
                p.box((xc, y - 0.035, zc + cg), (0.06, 0.05, 0.12), "M_Gunmetal")
                p.strut((xc, y - 0.02, zc + cg), (xc, yb + r + 0.03, zc + cg), 0.012, "M_Steel")
                # Sway braces: crutch arms each side, fore and aft, with leather pads on the bomb.
                for zz in (zc + cg - 0.32, zc + cg + 0.3):
                    for sx in (-1.0, 1.0):
                        a = Vector((xc + sx * 0.03, y - 0.01, zz))
                        pad = Vector((xc + sx * r * 0.72, yb + r * 0.72, zz))
                        p.strut(a, pad, 0.016, STEEL)
                        p.box(pad, (0.035, 0.02, 0.05), "M_Pad", kit.basis_along(Vector((0.0, 0.0, 1.0))))
    return p


# --- Frame and doors -----------------------------------------------------------------------------
def hull_y(bb, x):
    rr = bb["hull_radius"]
    return bb["axis_y"] - math.sqrt(max(rr * rr - x * x, 0.0)) - bb["floor_y"]


def build_frame(bb):
    p = kit.Part("Bay_frame")
    hx, hz, dy = bb["door_half_x"], bb["door_half_z"], bb["door_y"]
    for side in (-1.0, 1.0):
        x = side * hx
        h = hull_y(bb, hx) - dy
        if h > 0.02:
            p.box((x, dy + h * 0.5, 0.0), (0.03, h, hz * 2.0), "M_BayDoor")
        # Hinge rail along the opening's edge, and hinge brackets at the knuckles.
        p.box((x + side * 0.04, dy + 0.05, 0.0), (0.08, 0.1, hz * 2.0 + 0.2), STEEL)
        for k in range(4):
            z = -hz + 0.3 + k * (hz * 2.0 - 0.6) / 3.0
            p.box((x + side * 0.02, dy + 0.0, z), (0.06, 0.08, 0.12), STEEL)
        # Door actuator: a bracket on the keel's base girder and a rod down toward the door.
        for z in (-hz + 0.5, hz - 0.5):
            p.box((side * 1.47, 0.05, z), (0.1, 0.1, 0.1), STEEL)
            p.cyl((side * 1.47, 0.0, z), (side * 0.95, dy + 0.06, z), 0.018, "M_Steel", segs=8)
    for end in (-1.0, 1.0):
        z = end * hz
        p.box((0.0, dy + 0.05, z), (hx * 2.0 + 0.1, 0.1, 0.08), STEEL)
        p.box((0.0, dy + 0.12, z + end * 0.03), (hx * 2.0, 0.04, 0.02), STEEL)
    return p


def build_door(bb, side):
    """One door in its pivot's space: hinge on the origin, the door reaching toward the centreline."""
    p = kit.Part("Bay_door_%s" % ("port" if side < 0 else "stbd"))
    hx, hz = bb["door_half_x"], bb["door_half_z"]
    inn = -side
    # Skin in four strakes along the ship, lapped.
    n = 4
    for k in range(n):
        x0 = inn * hx * k / n
        x1 = inn * hx * (k + 1) / n
        p.box(((x0 + x1) * 0.5, -0.012 - 0.004 * (k % 2), 0.0), (abs(x1 - x0) + 0.02, 0.012, hz * 2.0), "M_BayDoor")
        j = 0.1
        while j < hz * 2.0 - 0.05:
            p.box((x1, -0.02 - 0.004 * (k % 2), -hz + j), (0.012, 0.006, 0.012), "M_BayDoor")
            j += 0.15
    # Ribs on the inside (top) face: three longitudinals, transverse frames every 0.6 m.
    for k in (0.15, 0.5, 0.85):
        p.box((inn * hx * k, 0.03, 0.0), (0.025, 0.06, hz * 2.0 - 0.04), STEEL)
    nf = round(hz * 2.0 / 0.6)
    for k in range(nf + 1):
        z = -hz + 0.02 + (hz * 2.0 - 0.04) * k / nf
        p.box((inn * hx * 0.5, 0.025, z), (hx - 0.02, 0.05, 0.025), STEEL)
    # Hinge knuckles and a lip on the closing edge.
    for k in range(4):
        z = -hz + 0.3 + k * (hz * 2.0 - 0.6) / 3.0
        p.cyl((0.0, 0.0, z - 0.12), (0.0, 0.0, z + 0.12), 0.03, STEEL, segs=10)
    p.box((inn * (hx - 0.015), 0.02, 0.0), (0.03, 0.05, hz * 2.0), STEEL)
    return p


def build():
    with open(keel.layout_path(), encoding="utf-8") as f:
        bb = json.load(f)["bomb_bay"]
    mats = kit.make_materials()
    coll = bpy.data.collections.get(COLLECTION)
    if coll is None:
        coll = bpy.data.collections.new(COLLECTION)
        bpy.context.scene.collection.children.link(coll)
    for ob in list(coll.objects):
        data = ob.data
        bpy.data.objects.remove(ob, do_unlink=True)
        if data is not None and data.users == 0 and isinstance(data, bpy.types.Mesh):
            bpy.data.meshes.remove(data)
    parts = [build_bomb(bb), build_racks(bb), build_frame(bb), build_door(bb, -1.0), build_door(bb, 1.0)]
    objs = [kit.finish(p, coll, mats) for p in parts]
    print("BombBay built: %s" % {o.name: len(o.data.polygons) for o in objs})
    return coll


def export(coll):
    path = os.path.join(kit.repo_root(), "game", "assets", "models", "bomb_bay.glb")
    for ob in bpy.context.view_layer.objects:
        ob.select_set(False)
    for ob in coll.objects:
        ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True,
                              export_yup=True, export_extras=False, export_cameras=False, export_lights=False)
    print("exported", path)


if __name__ == "__main__":
    c = build()
    if EXPORT:
        export(c)
