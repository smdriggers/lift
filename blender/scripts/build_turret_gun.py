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
import detail_kit as dk  # noqa: E402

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
X_ = Vector((1.0, 0.0, 0.0))
Y_ = Vector((0.0, 1.0, 0.0))
Z_ = Vector((0.0, 0.0, 1.0))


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


def cartridge(p, base, d, mat_case="M_Brass", mat_bullet="M_Copper"):
    """A 13 mm round lying along d from its base: rim, case, shoulder, neck and the bullet."""
    dk.lathe_axis(p, [(0.0, 0.0), (0.0105, 0.0), (0.0105, 0.004), (0.009, 0.005), (0.0098, 0.008), (0.0098, 0.062),
                      (0.0085, 0.07), (0.0068, 0.074), (0.0068, 0.082), (0.0, 0.082)], base, d, mat_case, segs=10)
    dk.lathe_axis(p, [(0.0, 0.0), (0.0068, 0.0), (0.0066, 0.018), (0.005, 0.034), (0.0025, 0.044), (0.0, 0.047)],
                  Vector(base) + Vector(d).normalized() * 0.082, d, mat_bullet, segs=10)


def belt(p, path, mat_link="M_GunSteel"):
    """Rounds along a path of (base point, direction, link axis) with stamped links between them."""
    for k, (q, d, side) in enumerate(path):
        cartridge(p, q, d)
        for off in (0.028, 0.058):
            dk.torus(p, Vector(q) + Vector(d) * off, d, 0.0115, 0.0022, mat_link, segs=12, rsegs=4)
        if k + 1 < len(path):
            q2 = path[k + 1][0]
            for off in (0.028, 0.058):
                a = Vector(q) + Vector(d) * off
                b = Vector(q2) + Vector(path[k + 1][1]) * off
                dk.rbox(p, (a + b) * 0.5, (0.004, 0.004, (b - a).length), mat_link, bevel=0.001, rot=kit.basis_along(b - a))


def build_pitch(p):
    S, P, W, O, B = "M_GunSteel", "M_GunParkerized", "M_GunWood", "M_Olive", "M_Brass"
    zc, zl = (RECV_Z0 + RECV_Z1) * 0.5, RECV_Z1 - RECV_Z0
    hw = RECV_HW
    # Receiver: a body of stamped plates, rounded at the edges.
    dk.rbox(p, (0.0, 0.0, zc), (hw * 2.0, RECV_Y1 - RECV_Y0, zl), P, bevel=0.008)
    for sx in (-1.0, 1.0):
        x = sx * (hw + 0.002)
        # Pressed side panel with two stiffening ribs, and rivet rows along its top and bottom.
        dk.rbox(p, (x, -0.005, zc + 0.02), (0.006, 0.15, zl - 0.12), P, bevel=0.003)
        for y in (-0.04, 0.03):
            dk.rbox(p, (x + sx * 0.004, y, zc + 0.02), (0.006, 0.012, zl - 0.2), S, bevel=0.003)
        for k in range(11):
            z = RECV_Z0 + 0.06 + k * (zl - 0.12) / 10.0
            for y in (-0.082, 0.072):
                dk.dome_rivet(p, (x + sx * 0.003, y, z), Vector((sx, 0.0, 0.0)), 0.0045, S)
    # Charging handle in a slot on the right, with a guard.
    dk.rbox(p, (hw + 0.004, 0.012, 0.02), (0.004, 0.014, 0.3), "M_Ink", bevel=0.0)
    dk.bent_tube(p, [(hw + 0.004, 0.012, 0.09), (hw + 0.05, 0.012, 0.1), (hw + 0.06, 0.012, 0.13)], 0.007, S, bend=0.02)
    dk.lathe_axis(p, [(0.0, 0.0), (0.016, 0.0), (0.02, 0.02), (0.018, 0.045), (0.0, 0.05)], (hw + 0.06, 0.012, 0.13),
                  Vector((0.3, 0.0, 1.0)), W, segs=12)
    # Top cover: hinged at the front, pressed ribs, latch at the rear.
    tc = Vector((0.0, RECV_Y1 + 0.018, zc - 0.03))
    dk.rbox(p, tc, (hw * 2.0 - 0.012, 0.036, zl - 0.16), S, bevel=0.008)
    for x in (-0.04, 0.0, 0.04):
        dk.rbox(p, tc + Vector((x, 0.019, 0.02)), (0.008, 0.006, zl - 0.3), S, bevel=0.002)
    hz = tc.z - (zl - 0.16) * 0.5
    p.cyl((-hw - 0.004, RECV_Y1 + 0.022, hz), (hw + 0.004, RECV_Y1 + 0.022, hz), 0.012, S, segs=12)
    for sx in (-1, 1):
        dk.hex_bolt(p, (sx * (hw + 0.004), RECV_Y1 + 0.022, hz), Vector((sx, 0.0, 0.0)), 0.009, 0.006, S)
    lz = tc.z + (zl - 0.16) * 0.5
    dk.rbox(p, (0.0, RECV_Y1 + 0.042, lz - 0.02), (0.05, 0.016, 0.05), S, bevel=0.005)
    dk.lathe_axis(p, [(0.0, 0.0), (0.008, 0.0), (0.008, 0.012), (0.014, 0.016), (0.014, 0.026), (0.0, 0.028)],
                  (0.0, RECV_Y1 + 0.05, lz - 0.02), Y_, S, segs=12)
    # Feed tray on the left: a slotted guide with cartridge stops, where the belt comes in.
    ft = Vector((-hw - 0.03, 0.035, -0.2))
    dk.rbox(p, ft, (0.06, 0.06, 0.13), S, bevel=0.006)
    for dz in (-0.045, 0.045):
        dk.rbox(p, ft + Vector((-0.01, 0.034, dz)), (0.07, 0.008, 0.012), S, bevel=0.002)
    # The belt: in from the box below, over the tray, into the receiver.
    path = []
    for k in range(9):
        t = k / 8.0
        x = -0.27 + 0.17 * t
        y = 0.06 + 0.05 * math.sin(t * math.pi) + 0.01 * t
        path.append(((x, y, -0.15), Vector((0.0, 0.0, -1.0)), 1))
    belt(p, path)
    # Ejection chute under the receiver, and a canvas spent-case bag clipped beneath it.
    dk.rbox(p, (0.0, RECV_Y0 - 0.03, -0.12), (0.07, 0.06, 0.08), S, bevel=0.006)
    bag_top = Vector((0.0, RECV_Y0 - 0.07, -0.1))
    dk.torus(p, bag_top, Y_, 0.07, 0.005, S, segs=24, rsegs=6)
    dk.lathe_axis(p, [(0.0, -0.002), (0.07, -0.002), (0.085, -0.05), (0.09, -0.11), (0.08, -0.16), (0.05, -0.19),
                      (0.0, -0.2)], bag_top, Y_, "M_Canvas", segs=20)
    for k in range(6):
        t = math.tau * k / 6
        dk.rbox(p, bag_top + Vector((math.cos(t) * 0.086, -0.08, math.sin(t) * 0.086)), (0.004, 0.13, 0.004), "M_Canvas",
                bevel=0.001)
    # Back plate, buffer tube, spade grips and the butterfly trigger.
    dk.rbox(p, (0.0, 0.0, RECV_Z1 + 0.015), (hw * 2.0 + 0.02, 0.22, 0.03), S, bevel=0.008)
    dk.lathe_axis(p, [(0.0, 0.0), (0.035, 0.0), (0.035, 0.05), (0.03, 0.06), (0.0, 0.062)], (0.0, 0.01, RECV_Z1 + 0.03), Z_,
                  S, segs=20)
    for sx in (-1.0, 1.0):
        x = sx * 0.13
        dk.bent_tube(p, [(sx * 0.07, 0.06, RECV_Z1 + 0.025), (x, 0.065, RECV_Z1 + 0.06), (x, 0.065, 0.6)], 0.011, S,
                     bend=0.04)
        dk.bent_tube(p, [(sx * 0.07, -0.08, RECV_Z1 + 0.025), (x, -0.125, RECV_Z1 + 0.06), (x, -0.125, 0.6)], 0.011, S,
                     bend=0.04)
        dk.lathe_axis(p, [(0.0, 0.0), (0.02, 0.0), (0.024, 0.02), (0.026, 0.06), (0.026, 0.12), (0.024, 0.16),
                          (0.02, 0.175), (0.0, 0.18)], (x, -0.125, 0.6), Y_, W, segs=14)
        for y in (-0.125, 0.065):
            dk.lathe_axis(p, [(0.0, -0.008), (0.018, -0.008), (0.018, 0.008), (0.0, 0.008)], (x, y, 0.6), Y_, S, segs=12)
        dk.lathe_axis(p, [(0.0, 0.0), (0.014, 0.0), (0.012, 0.01), (0.0, 0.012)], (x, 0.073, 0.6), Y_, S, segs=10)
    dk.rbox(p, (0.0, -0.025, 0.585), (0.17, 0.05, 0.008), S, bevel=0.003, rot=kit.Matrix.Rotation(math.radians(-20.0), 3, "X"))
    p.cyl((-0.08, -0.03, 0.57), (0.08, -0.03, 0.57), 0.006, S, segs=8)
    dk.rbox(p, (0.05, 0.03, RECV_Z1 + 0.04), (0.012, 0.04, 0.012), "M_RedEnamel", bevel=0.003)   # safety
    # Trunnion block under the receiver, where the yoke pins go through.
    dk.rbox(p, (0.0, -0.02, 0.0), (hw * 2.0 + 0.004, 0.075, 0.11), S, bevel=0.008)
    p.cyl((-hw - 0.025, -0.02, 0.0), (hw + 0.025, -0.02, 0.0), 0.022, S, segs=16)
    # Barrel, slotted jacket, collars and the flared cone flash hider.
    p.cyl((0.0, 0.0, RECV_Z0 + 0.02), (0.0, 0.0, HIDER_Z0), BARREL_R, S, segs=16)
    tube(p, (0.0, 0.0, RECV_Z0 + 0.03), (0.0, 0.0, RECV_Z0 - 0.06), JACKET_R + 0.016, BARREL_R, S, segs=28)
    dk.bolt_ring(p, (0.0, 0.0, RECV_Z0 - 0.06), -Z_, JACKET_R + 0.008, 6, 0.006, 0.004, S)
    slotted_jacket(p, RECV_Z0 - 0.06, JACKET_Z1, JACKET_R, P, segs=40)
    tube(p, (0.0, 0.0, JACKET_Z1 + 0.02), (0.0, 0.0, JACKET_Z1 - 0.05), JACKET_R + 0.01, BARREL_R, S, segs=28)
    for k in range(6):   # cooling fins on the exposed barrel
        z = JACKET_Z1 - 0.09 - k * 0.035
        dk.lathe_axis(p, [(BARREL_R, -0.006), (BARREL_R + 0.012, -0.004), (BARREL_R + 0.012, 0.004), (BARREL_R, 0.006)],
                      (0.0, 0.0, z), Z_, S, segs=16, closed=True)
    tube(p, (0.0, 0.0, HIDER_Z0), (0.0, 0.0, MUZZLE_Z), BARREL_R + 0.008, BARREL_R - 0.006, S, segs=28,
         r_out2=0.1, r_in2=0.092)
    for k in range(3):
        t = 0.3 + 0.3 * k
        z = HIDER_Z0 + (MUZZLE_Z - HIDER_Z0) * t
        r = BARREL_R + 0.008 + (0.1 - BARREL_R - 0.008) * t
        dk.torus(p, (0.0, 0.0, z), Z_, r, 0.003, S, segs=28, rsegs=4)
    # Carry handle over the jacket: a folding steel bow and a wooden grip.
    dk.bent_tube(p, [(0.0, JACKET_R, -0.55), (0.0, JACKET_R + 0.075, -0.58), (0.0, JACKET_R + 0.075, -0.82),
                     (0.0, JACKET_R, -0.85)], 0.008, S, bend=0.03)
    dk.lathe_axis(p, [(0.0, 0.0), (0.017, 0.0), (0.019, 0.03), (0.019, 0.17), (0.017, 0.2), (0.0, 0.2)],
                  (0.0, JACKET_R + 0.075, -0.6), -Z_, W, segs=12)
    for z in (-0.55, -0.85):
        dk.torus(p, (0.0, 0.0, z), Z_, JACKET_R + 0.004, 0.006, S, segs=32, rsegs=4)
    # Anti-aircraft ring sight on the sight-camera line, and a bead foresight.
    rear_z = -0.25
    dk.rbox(p, (0.0, RECV_Y1 + 0.04, rear_z), (0.05, 0.012, 0.05), S, bevel=0.004)
    dk.bent_tube(p, [(0.0, RECV_Y1 + 0.045, rear_z), (0.0, SIGHT_Y - 0.072, rear_z)], 0.006, S)
    dk.torus(p, (0.0, SIGHT_Y, rear_z), Z_, 0.068, 0.0035, S, segs=40, rsegs=6)
    dk.torus(p, (0.0, SIGHT_Y, rear_z), Z_, 0.03, 0.0025, S, segs=28, rsegs=5)
    for a in range(4):
        t = math.tau * a / 4 + math.pi * 0.25
        p.cyl((math.cos(t) * 0.03, SIGHT_Y + math.sin(t) * 0.03, rear_z),
              (math.cos(t) * 0.068, SIGHT_Y + math.sin(t) * 0.068, rear_z), 0.0018, S, segs=5)
    fz = JACKET_Z1 + 0.06
    dk.torus(p, (0.0, 0.0, fz), Z_, JACKET_R + 0.006, 0.008, S, segs=32, rsegs=5)
    dk.bent_tube(p, [(0.0, JACKET_R + 0.01, fz), (0.0, SIGHT_Y - 0.01, fz)], 0.006, S)
    dk.lathe_axis(p, [(0.0, -0.008), (0.009, -0.006), (0.01, 0.0), (0.009, 0.006), (0.0, 0.008)], (0.0, SIGHT_Y, fz), Z_,
                  B, segs=12)
    # Ammo box hung on the left: stamped olive box, hinged lid with a clasp, a carry handle, stencil.
    bx, by, bz = -0.235, -0.05, -0.05
    dk.rbox(p, (bx, by, bz), (0.16, 0.24, 0.34), O, bevel=0.008)
    for k in range(3):
        dk.rbox(p, (bx - 0.081, by - 0.08 + 0.08 * k, bz), (0.004, 0.012, 0.3), O, bevel=0.002)
    dk.rbox(p, (bx, by + 0.125, bz), (0.17, 0.02, 0.35), O, bevel=0.006)
    p.cyl((bx + 0.08, by + 0.12, bz - 0.16), (bx + 0.08, by + 0.12, bz + 0.16), 0.006, S, segs=8)
    dk.rbox(p, (bx - 0.087, by + 0.09, bz), (0.008, 0.05, 0.05), S, bevel=0.002)
    dk.torus(p, (bx - 0.092, by + 0.075, bz), X_, 0.012, 0.003, S, segs=10, rsegs=4)
    dk.bent_tube(p, [(bx - 0.03, by + 0.135, bz - 0.08), (bx - 0.03, by + 0.16, bz - 0.06), (bx - 0.03, by + 0.16, bz + 0.06),
                     (bx - 0.03, by + 0.135, bz + 0.08)], 0.006, S, bend=0.015)
    dk.text(p, "13MM  x100", (bx - 0.0815, by - 0.02, bz), Vector((0.0, 0.0, 1.0)), Y_, 0.026, "M_DialFace", depth=0.0006)
    dk.rbox(p, (bx + 0.09, 0.02, -0.2), (0.02, 0.14, 0.05), S, bevel=0.004)    # bracket box -> receiver
    for dy in (-0.05, 0.05):
        dk.hex_bolt(p, (bx + 0.1, 0.02 + dy, -0.2), X_, 0.007, 0.005, S)


def build_yaw(p):
    S, P = "M_GunSteel", "M_GunParkerized"
    # Swivel collar over the pintle, with a grease nipple and a clamp bolt.
    dk.lathe_axis(p, [(POST_R - 0.008, -0.17), (0.08, -0.17), (0.085, -0.16), (0.085, -0.115), (0.075, -0.1),
                      (POST_R - 0.008, -0.1)], (0, 0, 0), Y_, S, segs=28, closed=True)
    dk.lathe_axis(p, [(0.0, 0.0), (0.006, 0.0), (0.006, 0.01), (0.0045, 0.014), (0.0, 0.016)], (0.085, -0.14, 0.0), X_,
                  "M_Brass", segs=8)
    # Cast yoke: a cradle and two cheeks with lightening holes, trunnion caps and nuts.
    dk.rbox(p, (0.0, -0.092, 0.0), (0.3, 0.025, 0.16), P, bevel=0.008)
    for sx in (-1.0, 1.0):
        x = sx * (RECV_HW + 0.03)
        dk.rbox(p, (x, -0.055, 0.0), (0.018, 0.08, 0.15), P, bevel=0.006)
        dk.disc_ring(p, (x + sx * 0.0095, -0.075, 0.035), Vector((sx, 0, 0)), 0.0, 0.016, 0.002, "M_Ink", segs=12)
        dk.disc_ring(p, (x + sx * 0.0095, -0.075, -0.035), Vector((sx, 0, 0)), 0.0, 0.016, 0.002, "M_Ink", segs=12)
        dk.lathe_axis(p, [(0.0, 0.0), (0.036, 0.0), (0.036, 0.016), (0.03, 0.024), (0.0, 0.024)], (x + sx * 0.008, -0.02, 0.0),
                      Vector((sx, 0, 0)), S, segs=20)
        dk.hex_bolt(p, (x + sx * 0.032, -0.02, 0.0), Vector((sx, 0, 0)), 0.014, 0.012, S)
    # Elevation lock: a wing knob on a threaded stem through the right cheek.
    ex = RECV_HW + 0.03 + 0.009
    p.cyl((ex, -0.075, 0.06), (ex + 0.04, -0.075, 0.06), 0.006, S, segs=8)
    dk.rbox(p, (ex + 0.045, -0.075, 0.06), (0.012, 0.05, 0.014), S, bevel=0.004)
    # Traverse lock lever on the collar, with a wooden knob.
    dk.bent_tube(p, [(0.08, -0.13, 0.0), (0.13, -0.125, 0.03), (0.16, -0.12, 0.05)], 0.007, S, bend=0.02)
    dk.lathe_axis(p, [(0.0, 0.0), (0.014, 0.0), (0.016, 0.02), (0.012, 0.035), (0.0, 0.037)], (0.16, -0.12, 0.05),
                  Vector((0.5, 0.2, 0.8)), "M_GunWood", segs=12)


def build_mount(p):
    S, P = "M_GunSteel", "M_GunParkerized"
    top = YAW_PIVOT_Y - 0.16
    # Cast base flange, bolted down, with three gussets up the post.
    dk.lathe_axis(p, [(0.0, 0.0), (0.24, 0.0), (0.24, 0.02), (0.2, 0.03), (0.1, 0.045), (POST_R + 0.02, 0.07),
                      (0.0, 0.07)], (0, 0, 0), Y_, P, segs=36)
    dk.bolt_ring(p, (0.0, 0.02, 0.0), Y_, 0.2, 8, 0.014, 0.012, S, phase=math.pi / 8)
    dk.lathe_axis(p, [(0.0, 0.03), (POST_R, 0.03), (POST_R, top - 0.08), (POST_R + 0.015, top - 0.075),
                      (POST_R + 0.015, top), (0.0, top)], (0, 0, 0), Y_, P, segs=24)
    for y in (0.45, 0.9):
        dk.lathe_axis(p, [(POST_R, y - 0.025), (POST_R + 0.012, y - 0.02), (POST_R + 0.012, y + 0.02), (POST_R, y + 0.025)],
                      (0, 0, 0), Y_, S, segs=24, closed=True)
    for k in range(3):
        a = math.tau * k / 3 + math.pi / 6
        ux, uz = math.cos(a), math.sin(a)
        pts = [(POST_R * ux, 0.03, POST_R * uz), (0.21 * ux, 0.03, 0.21 * uz), (0.2 * ux, 0.05, 0.2 * uz),
               (POST_R * ux, 0.4, POST_R * uz)]
        side = Vector((-uz, 0.0, ux)) * 0.006
        a_ = [p.v(Vector(q) + side) for q in pts]
        b_ = [p.v(Vector(q) - side) for q in pts]
        faces = [p.face(a_, P), p.face(list(reversed(b_)), P)]
        for i in range(len(pts)):
            j = (i + 1) % len(pts)
            faces.append(p.face([a_[i], a_[j], b_[j], b_[i]], P))
        p._solid(faces)
    # Foot rest ring for the gunner, on three stays.
    dk.torus(p, (0.0, 0.32, 0.0), Y_, 0.3, 0.012, S, segs=40, rsegs=6)
    for k in range(3):
        a = math.tau * k / 3
        dk.bent_tube(p, [(math.cos(a) * POST_R, 0.38, math.sin(a) * POST_R), (math.cos(a) * 0.3, 0.32, math.sin(a) * 0.3)],
                     0.008, S)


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
