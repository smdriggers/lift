"""Build the Lift turret gun: one invented heavy machine gun used at every gun station.

M7 art pass (zeppelin-blender-brief.md §6). Look from the MG42 and DP (slotted barrel jacket,
flared cone flash hider, stamped steel with some wood); size and handling from the Browning M2
(big receiver, spade grips, a pintle mount, belt feed from an ammo box). An anti-aircraft ring
sight sits on the line of the gunner's sight camera.

Three objects, each about its own pivot, so TurretStation can parent them to its nodes:
  - Gun_mount: the pintle post and base, about the station origin (floor level).
  - Gun_yaw:   the swivel and yoke, about the yaw pivot (1.3 m above the floor).
  - Gun_pitch: the gun itself, about the trunnions (the same point).
Keep these in step with TurretStation._build: yaw pivot 1.3 m up, muzzle 2.0 m ahead of the
trunnions, sight camera at (0, 0.34, 0.95).

Coordinates are written Godot-style (x right, y up, -z forward along the barrel) and converted
to Blender as vertices are made; the glTF exporter maps them back.

Run headless: blender --background --factory-startup --python blender/scripts/build_turret_gun.py -- --export
"""
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_control_car as kit  # noqa: E402  (shared Part/girder helpers and materials)

EXPORT = "--export" in sys.argv
COLLECTION = "TurretGun"

# --- Mirrors of TurretStation (keep in step with turret_station.gd) ---------------------------
YAW_PIVOT_Y = 1.3
MUZZLE_Z = -2.0
SIGHT_Y = 0.34

# --- Gun proportions ----------------------------------------------------------------------------
RECV_HW = 0.09          # receiver half-width
RECV_Y0, RECV_Y1 = -0.1, 0.1
RECV_Z0, RECV_Z1 = -0.38, 0.45
JACKET_R = 0.07
JACKET_Z1 = -1.32       # front of the slotted jacket
BARREL_R = 0.024
HIDER_Z0 = -1.76        # flash hider starts here and flares out to the muzzle
POST_R = 0.06

kit.MATS.update({
    "M_GunSteel": ((0.13, 0.14, 0.15), 0.85, 0.38, 0.0, False),
    "M_GunParkerized": ((0.22, 0.22, 0.21), 0.6, 0.62, 0.0, False),
    "M_Olive": ((0.29, 0.31, 0.2), 0.15, 0.7, 0.0, False),
    "M_GunWood": ((0.36, 0.2, 0.1), 0.0, 0.5, 0.0, False),
})

Part = kit.Part


def tube(p, a, b, r_out, r_in, mat, segs=16, r_out2=None, r_in2=None):
    """A hollow tube (or cone) from a to b as a closed solid, with annular ends."""
    a, b = Vector(a), Vector(b)
    d = b - a
    rot = kit.basis_along(d)
    r_out2 = r_out if r_out2 is None else r_out2
    r_in2 = r_in if r_in2 is None else r_in2
    rings = []
    for c, r in ((a, r_out), (b, r_out2), (b, r_in2), (a, r_in)):
        rings.append([p.bm.verts.new(kit.g2b(c + rot @ Vector((math.cos(math.tau * i / segs) * r,
                                                                math.sin(math.tau * i / segs) * r, 0.0))))
                      for i in range(segs)])
    faces = []
    for k in range(4):
        ra, rb = rings[k], rings[(k + 1) % 4]
        for i in range(segs):
            j = (i + 1) % segs
            faces.append(p.face([ra[i], ra[j], rb[j], rb[i]], mat))
    p._solid(faces)


def slotted_jacket(p, z0, z1, r, mat, segs=32, slot_rows=6, slots_round=5, thick=0.005):
    """The MG42-style cooling jacket: a thin tube along -z with rows of long slots."""
    rows = slot_rows * 4 + 1           # each slot spans 3 rows with a 1-row land between
    def ring(rr):
        out = []
        for k in range(rows + 1):
            z = z0 + (z1 - z0) * k / rows
            out.append([p.v((math.cos(math.tau * i / segs) * rr, math.sin(math.tau * i / segs) * rr, z))
                        for i in range(segs)])
        return out
    outer, inner = ring(r), ring(r - thick)
    per = segs // slots_round
    for k in range(rows):
        slot_row = (k % 4) != 0
        for i in range(segs):
            j = (i + 1) % segs
            col = i % per
            if slot_row and 2 <= col <= per - 3:
                continue
            p._fdir([outer[k][i], outer[k][j], outer[k + 1][j], outer[k + 1][i]], mat,
                    (math.cos(math.tau * (i + 0.5) / segs), math.sin(math.tau * (i + 0.5) / segs), 0.0))
            p._fdir([inner[k][i], inner[k][j], inner[k + 1][j], inner[k + 1][i]], mat,
                    (-math.cos(math.tau * (i + 0.5) / segs), -math.sin(math.tau * (i + 0.5) / segs), 0.0))


def ring_wire(p, c, r, t, mat, segs=20):
    """A thin wire ring in the x-y plane (facing along z), centred on c."""
    c = Vector(c)
    pts = [c + Vector((math.cos(math.tau * i / segs) * r, math.sin(math.tau * i / segs) * r, 0.0))
           for i in range(segs + 1)]
    p.polyline(pts, t, mat, joints=False)


def build_pitch(p):
    S, P, W, O, B = "M_GunSteel", "M_GunParkerized", "M_GunWood", "M_Olive", "M_Brass"
    zc, zl = (RECV_Z0 + RECV_Z1) * 0.5, RECV_Z1 - RECV_Z0
    # Receiver: a riveted box of stamped plates, with side ribs and a hinged top cover.
    p.box((0.0, 0.0, zc), (RECV_HW * 2.0, RECV_Y1 - RECV_Y0, zl), P)
    for sx in (-1.0, 1.0):
        for y in (-0.055, 0.045):
            p.box((sx * (RECV_HW + 0.004), y, zc + 0.02), (0.008, 0.022, zl - 0.12), S)
        for k in range(7):
            z = RECV_Z0 + 0.07 + k * (zl - 0.14) / 6.0
            for y in (-0.085, 0.085):
                p.cyl((sx * RECV_HW, y, z), (sx * (RECV_HW + 0.006), y, z), 0.006, S, segs=6)
    p.box((0.0, RECV_Y1 + 0.018, zc - 0.04), (RECV_HW * 2.0 - 0.02, 0.036, zl - 0.18), S)       # top cover
    p.cyl((-RECV_HW + 0.01, RECV_Y1 + 0.02, RECV_Z1 - 0.12), (RECV_HW - 0.01, RECV_Y1 + 0.02, RECV_Z1 - 0.12), 0.014, S, segs=10)
    p.box((0.0, RECV_Y1 + 0.04, RECV_Z1 - 0.16), (0.06, 0.012, 0.06), S)                      # cover latch
    # Feed tray on the left, where the belt comes in.
    p.box((-RECV_HW - 0.03, 0.035, -0.2), (0.06, 0.06, 0.12), S)
    # Charging handle on the right.
    p.cyl((RECV_HW, 0.0, 0.05), (RECV_HW + 0.06, 0.0, 0.05), 0.008, S, segs=8)
    p.box((RECV_HW + 0.065, 0.0, 0.05), (0.02, 0.05, 0.03), W)
    # Back plate, spade grips and butterfly trigger (Browning-style).
    p.box((0.0, 0.0, RECV_Z1 + 0.015), (RECV_HW * 2.0 + 0.02, 0.22, 0.03), S)
    for sx in (-1.0, 1.0):
        p.strut((sx * 0.07, 0.06, RECV_Z1 + 0.02), (sx * 0.13, 0.05, 0.6), 0.022, S)
        p.strut((sx * 0.07, -0.08, RECV_Z1 + 0.02), (sx * 0.13, -0.12, 0.6), 0.022, S)
        p.cyl((sx * 0.13, -0.135, 0.6), (sx * 0.13, 0.065, 0.6), 0.024, W, segs=10)
        p.cyl((sx * 0.13, 0.065, 0.6), (sx * 0.13, 0.08, 0.6), 0.016, S, segs=10)
    p.box((0.0, -0.02, 0.585), (0.18, 0.05, 0.008), S, kit.Matrix.Rotation(math.radians(-20.0), 3, "X"))
    # Trunnion block under the receiver, where the yoke pins go through.
    p.box((0.0, -0.02, 0.0), (RECV_HW * 2.0 + 0.002, 0.07, 0.1), S)
    p.cyl((-RECV_HW - 0.025, -0.02, 0.0), (RECV_HW + 0.025, -0.02, 0.0), 0.022, S, segs=12)
    # Barrel, slotted jacket, collars and the flared cone flash hider.
    p.cyl((0.0, 0.0, RECV_Z0 + 0.02), (0.0, 0.0, HIDER_Z0), BARREL_R, S, segs=12)
    tube(p, (0.0, 0.0, RECV_Z0 + 0.03), (0.0, 0.0, RECV_Z0 - 0.06), JACKET_R + 0.016, BARREL_R, S, segs=20)
    slotted_jacket(p, RECV_Z0 - 0.06, JACKET_Z1, JACKET_R, P)
    tube(p, (0.0, 0.0, JACKET_Z1 + 0.02), (0.0, 0.0, JACKET_Z1 - 0.05), JACKET_R + 0.01, BARREL_R, S, segs=20)
    for k in range(4):   # cooling rings on the exposed barrel
        z = JACKET_Z1 - 0.1 - k * 0.04
        p.cyl((0.0, 0.0, z), (0.0, 0.0, z - 0.018), BARREL_R + 0.008, S, segs=12)
    tube(p, (0.0, 0.0, HIDER_Z0), (0.0, 0.0, MUZZLE_Z), BARREL_R + 0.008, BARREL_R - 0.006, S, segs=20,
         r_out2=0.1, r_in2=0.092)
    # Carry handle over the jacket (wooden grip).
    p.strut((0.0, JACKET_R, -0.55), (0.0, JACKET_R + 0.07, -0.6), 0.012, S)
    p.strut((0.0, JACKET_R, -0.85), (0.0, JACKET_R + 0.07, -0.8), 0.012, S)
    p.cyl((0.0, JACKET_R + 0.075, -0.58), (0.0, JACKET_R + 0.075, -0.82), 0.016, W, segs=10)
    # Anti-aircraft ring sight on the sight-camera line, and a bead foresight.
    rear_z = -0.25
    p.strut((0.0, RECV_Y1 + 0.03, rear_z), (0.0, SIGHT_Y - 0.065, rear_z), 0.012, S)
    ring_wire(p, (0.0, SIGHT_Y, rear_z), 0.065, 0.004, S)
    ring_wire(p, (0.0, SIGHT_Y, rear_z), 0.028, 0.003, S, segs=16)
    for a in range(4):
        t = math.tau * a / 4 + math.pi * 0.25
        p.strut((math.cos(t) * 0.028, SIGHT_Y + math.sin(t) * 0.028, rear_z),
                (math.cos(t) * 0.065, SIGHT_Y + math.sin(t) * 0.065, rear_z), 0.003, S)
    fz = JACKET_Z1 + 0.06
    p.strut((0.0, JACKET_R, fz), (0.0, SIGHT_Y, fz), 0.01, S)
    p.cyl((0.0, SIGHT_Y, fz + 0.006), (0.0, SIGHT_Y, fz - 0.006), 0.009, B, segs=10)
    # Ammo box hung on the left, with a lid, latch and handle, and the belt running up into the tray.
    bx, by, bz = -0.235, -0.05, -0.05
    p.box((bx, by, bz), (0.16, 0.24, 0.34), O)
    p.box((bx, by + 0.125, bz), (0.17, 0.02, 0.35), O)
    p.box((bx - 0.083, by + 0.08, bz), (0.008, 0.04, 0.05), S)
    p.strut((bx - 0.03, by + 0.135, bz - 0.08), (bx - 0.03, by + 0.155, bz - 0.06), 0.008, S)
    p.strut((bx - 0.03, by + 0.155, bz - 0.06), (bx - 0.03, by + 0.155, bz + 0.06), 0.008, S)
    p.strut((bx - 0.03, by + 0.155, bz + 0.06), (bx - 0.03, by + 0.135, bz + 0.08), 0.008, S)
    p.box((bx + 0.08 + 0.01, 0.02, -0.2), (0.02, 0.14, 0.05), S)    # bracket box -> receiver
    belt = [(-0.3 + 0.022 * k, 0.07 + 0.012 * math.sin(k * 0.6), -0.2) for k in range(9)]
    for (x, y, z) in belt:
        p.cyl((x, y, z + 0.05), (x, y, z - 0.055), 0.0075, B, segs=8)
        p.cyl((x, y, z - 0.055), (x, y, z - 0.075), 0.005, "M_Steel", segs=6)
        p.box((x, y - 0.002, z + 0.02), (0.02, 0.018, 0.012), S)
        p.box((x, y - 0.002, z - 0.02), (0.02, 0.018, 0.012), S)


def build_yaw(p):
    S, P = "M_GunSteel", "M_GunParkerized"
    # Swivel collar over the pintle, a yoke and the trunnion bosses.
    tube(p, (0.0, -0.16, 0.0), (0.0, -0.1, 0.0), 0.08, POST_R - 0.01, S, segs=20)
    p.box((0.0, -0.09, 0.0), (0.3, 0.025, 0.14), P)
    for sx in (-1.0, 1.0):
        x = sx * (RECV_HW + 0.03)
        p.box((x, -0.06, 0.0), (0.016, 0.07, 0.12), P)
        p.cyl((x - sx * 0.008, -0.02, 0.0), (x + sx * 0.018, -0.02, 0.0), 0.035, S, segs=14)
        p.box((x, -0.075, 0.07), (0.016, 0.03, 0.03), S)
    # A travel lock lever on the collar.
    p.strut((0.08, -0.13, 0.0), (0.16, -0.12, 0.05), 0.012, S)
    p.box((0.165, -0.12, 0.055), (0.03, 0.03, 0.03), "M_GunWood")


def build_mount(p):
    S, P = "M_GunSteel", "M_GunParkerized"
    top = YAW_PIVOT_Y - 0.16
    p.cyl((0.0, 0.0, 0.0), (0.0, 0.03, 0.0), 0.22, P, segs=24)
    for k in range(6):
        a = math.tau * k / 6
        p.cyl((math.cos(a) * 0.17, 0.03, math.sin(a) * 0.17), (math.cos(a) * 0.17, 0.045, math.sin(a) * 0.17), 0.016, S, segs=6)
    p.cyl((0.0, 0.03, 0.0), (0.0, top, 0.0), POST_R, P, segs=16)
    p.cyl((0.0, top - 0.08, 0.0), (0.0, top, 0.0), POST_R + 0.015, S, segs=16)
    p.cyl((0.0, 0.45, 0.0), (0.0, 0.5, 0.0), POST_R + 0.012, S, segs=16)
    for k in range(3):
        a = math.tau * k / 3 + math.pi / 6
        ux, uz = math.cos(a), math.sin(a)
        ox, oz = -uz * 0.006, ux * 0.006
        pts = [(POST_R * ux, 0.03, POST_R * uz), (0.2 * ux, 0.03, 0.2 * uz), (POST_R * ux, 0.38, POST_R * uz)]
        for q, r in zip(pts, pts[1:] + pts[:1]):
            p.strut((q[0] + ox, q[1], q[2] + oz), (r[0] + ox, r[1], r[2] + oz), 0.012, S)
        p.face([p.v(q) for q in pts], P)
        p.face([p.v(q) for q in reversed(pts)], P)


def build():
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
    parts = {"Gun_mount": build_mount, "Gun_yaw": build_yaw, "Gun_pitch": build_pitch}
    objs = {}
    for name, fn in parts.items():
        p = Part(name)
        fn(p)
        objs[name] = kit.finish(p, coll, mats)
    print("TurretGun built:", ", ".join("%s %d faces" % (n, len(o.data.polygons)) for n, o in objs.items()))
    return coll


def export(coll):
    path = os.path.join(kit.repo_root(), "game", "assets", "models", "turret_gun.glb")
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
