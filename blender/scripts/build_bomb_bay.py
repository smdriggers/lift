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
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_control_car as kit  # noqa: E402
import build_keel as keel        # noqa: E402
import detail_kit as dk          # noqa: E402
import keel_detail as kd         # noqa: E402
import car_navcomms as nav       # noqa: E402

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
X = Vector((1.0, 0.0, 0.0))
Y = Vector((0.0, 1.0, 0.0))
Z = Vector((0.0, 0.0, 1.0))


def build_bomb(bb):
    """A 250 kg HE bomb: ogive nose with an armed vane fuze, welded body with bands, filling plug and
    stencils, tapered tail with a tail fuze and a braced box-fin tail, the suspension lug at its
    centre of gravity. Its origin at its centre, nose toward -Z."""
    p = kit.Part("Bomb")
    L, r = bb["bomb_length"], bb["bomb_radius"]
    nose = -L * 0.5
    body0 = nose + r * 1.3
    body1 = body0 + L * 0.42
    tail1 = L * 0.5 - 0.02
    O = "M_BombOlive"
    prof = [(0.0, nose + 0.004), (0.03, nose + 0.004)]
    for k in range(1, 13):                                                              # ogive nose
        t = k / 12.0
        prof.append((max(0.03, r * math.sin(t * math.pi * 0.5) ** 0.7), nose + (body0 - nose) * (1.0 - math.cos(t * math.pi * 0.5))))
    prof += [(r, body1)]
    for k in range(1, 7):                                                               # tail cone
        t = k / 6.0
        prof.append((r - (r * 0.64) * (t ** 1.3), body1 + (tail1 - 0.12 - body1) * t))
    prof += [(r * 0.36, tail1), (0.0, tail1)]
    lathe_z(p, prof, O, segs=28)
    # Nose fuze: a brass body, the arming vane on its spindle, the safety fork and its red tag.
    fz = Vector((0.0, 0.0, nose + 0.004))
    dk.lathe_axis(p, [(0.0, 0.0), (0.03, 0.0), (0.028, -0.02), (0.02, -0.035), (0.016, -0.045), (0.0, -0.048)], fz, Z, "M_Brass",
                  segs=16)
    sp = fz - Z * 0.048
    p.cyl(sp, sp - Z * 0.03, 0.004, "M_Steel", segs=6)
    for k in range(3):
        a = math.tau * k / 3
        d = Vector((math.cos(a), math.sin(a), 0.0))
        rot = kd.frame_of(d, Z)
        dk.rbox(p, sp - Z * 0.024 + d * 0.03, (0.05, 0.016, 0.002), "M_Alu", bevel=0.0, rot=rot @ Matrix.Rotation(0.4, 3, "X"))
    dk.lathe_axis(p, [(0.0, 0.0), (0.008, 0.0), (0.008, 0.006), (0.0, 0.008)], sp - Z * 0.03, -Z, "M_Brass", segs=8)
    pin = fz - Z * 0.02 + Y * 0.03
    p.cyl(fz - Z * 0.02 - Y * 0.03, pin, 0.0025, "M_Steel", segs=5)
    dk.torus(p, pin + Y * 0.012, X, 0.012, 0.002, "M_Steel", segs=10, rsegs=3)
    p.cyl(pin + Y * 0.024, pin + Y * 0.05 + Z * 0.02, 0.0015, "M_Steel", segs=4)
    dk.rbox(p, pin + Y * 0.07 + Z * 0.03, (0.002, 0.04, 0.025), "M_RedEnamel", bevel=0.0)
    # Weld seams, the two yellow bands, a filling plug and the stencils.
    for z in (body0, body1):
        dk.torus(p, Z * z, Z, r + 0.001, 0.0035, O, segs=28, rsegs=4)
    lathe_z(p, [(r * 1.006, body0 + 0.05), (r * 1.006, body0 + 0.1)], "M_BombBand", segs=28)
    lathe_z(p, [(r * 1.006, body1 - 0.08), (r * 1.006, body1 - 0.05)], "M_BombBand", segs=28)
    side = Vector((math.cos(math.radians(200)), math.sin(math.radians(200)), 0.0))
    plug = side * r + Z * ((body0 + body1) * 0.5 + 0.08)
    dk.lathe_axis(p, [(0.0, 0.0), (0.03, 0.0), (0.03, 0.006), (0.0, 0.006)], plug, side, "M_BombOlive", segs=12)
    dk.hex_bolt(p, plug + side * 0.006, side, 0.016, 0.01, "M_Steel")
    for ang in (0.0, 180.0):
        a = math.radians(ang)
        n = Vector((math.cos(a), math.sin(a), 0.0))
        right = Y.cross(n).normalized()          # reads left to right from outside
        up = n.cross(right).normalized()
        c = n * (r + 0.0015) + Z * ((body0 + body1) * 0.5 - 0.06)
        dk.text(p, "250 KG  H.E.", c, right, up, 0.026, "M_BombBand", depth=0.0005)
        dk.text(p, "LOT 41-7", c - up * 0.035, right, up, 0.016, "M_DialFace", depth=0.0004)
    # Tail fuze in the tail cone's end, its own little vane.
    tf = Vector((0.0, 0.0, tail1))
    dk.lathe_axis(p, [(0.0, 0.0), (0.03, 0.0), (0.03, 0.02), (0.02, 0.03), (0.0, 0.032)], tf, Z, "M_Brass", segs=14)
    # Box tail: four fins, the box strips round their tips, and struts bracing the box to the cone.
    fz0, fz1 = tail1 - 0.28, tail1 + 0.02
    box_r = r * 0.98
    for k in range(4):
        a = math.pi * 0.5 * k + math.pi * 0.25
        d = Vector((math.cos(a), math.sin(a), 0.0))
        root0 = r * 0.36 + (r * 0.64) * 0.3
        pts = [(root0, fz0 - 0.04), (box_r, fz0 + 0.04), (box_r, fz1), (r * 0.36, fz1)]
        nrm = Z.cross(d)
        for t in (0.0015, -0.0015):
            vs = [p.v(d * rr + Z * zz + nrm * t) for rr, zz in pts]
            p.face(vs if t > 0 else list(reversed(vs)), O)
        rot = kd.frame_of(d, Z)
        dk.rbox(p, d * (box_r * 0.5 + root0 * 0.5) + Z * (fz0 + 0.0), (box_r - root0, 0.004, 0.012), O, bevel=0.0,
                rot=Matrix((d, nrm, Z)).transposed())
    for k in range(4):
        a0 = math.pi * 0.5 * k + math.pi * 0.25
        a1 = a0 + math.pi * 0.5
        q0 = Vector((math.cos(a0), math.sin(a0), 0.0)) * box_r
        q1 = Vector((math.cos(a1), math.sin(a1), 0.0)) * box_r
        mid = (q0 + q1) * 0.5
        out = mid.normalized()
        w = (q1 - q0).length
        dk.rbox(p, mid + Z * (fz1 - 0.06), (w, 0.003, 0.12), O, bevel=0.0,
                rot=Matrix(((q1 - q0).normalized(), out, Z)).transposed())
        for e in (q0, q1):
            dk.dome_rivet(p, e + out * 0.002 + Z * (fz1 - 0.06), out, 0.004, "M_Steel")
        p.cyl(mid * 0.98 + Z * (fz1 - 0.1), mid.normalized() * r * 0.5 + Z * (fz1 - 0.2), 0.004, O, segs=5)
    # Suspension lug on top at the centre of gravity: a riveted base and a forged eye.
    cg = nose + L * 0.42
    base = Vector((0.0, r, cg))
    dk.rbox(p, base + Y * 0.004, (0.05, 0.008, 0.11), "M_Steel", bevel=0.002)
    for dz in (-0.04, 0.04):
        for dx in (-0.015, 0.015):
            dk.dome_rivet(p, base + Y * 0.008 + X * dx + Z * dz, Y, 0.004, "M_Steel")
    dk.rbox(p, base + Y * 0.02, (0.016, 0.03, 0.05), "M_Steel", bevel=0.004)
    dk.torus(p, base + Y * 0.04, X, 0.018, 0.007, "M_Steel", segs=14, rsegs=6)
    return p


# --- Racks --------------------------------------------------------------------------------------
def release_unit(p, c, cable_to):
    """An electro-mechanical release slip: a cast body with its solenoid, the hook, the manual
    release lever and the wiring up to the harness."""
    c = Vector(c)
    dk.rbox(p, c, (0.06, 0.05, 0.13), "M_Gunmetal", bevel=0.008)
    dk.lathe_axis(p, [(0.0, 0.0), (0.02, 0.0), (0.02, 0.06), (0.016, 0.065), (0.0, 0.065)], c + X * 0.03 + Z * -0.03, X,
                  "M_BlackEnamel", segs=10)
    dk.torus(p, c - Y * 0.045, X, 0.018, 0.006, "M_Steel", segs=12, rsegs=5, arc=math.pi * 1.4, start=math.pi * 0.8)
    p.cyl(c + Z * 0.065 + Y * 0.0, c + Z * 0.1 + Y * 0.03, 0.004, "M_Steel", segs=5)
    dk.lathe_axis(p, [(0.0, -0.01), (0.007, -0.008), (0.007, 0.008), (0.0, 0.01)], c + Z * 0.1 + Y * 0.03, Z, "M_RedEnamel",
                  segs=8)
    for k in range(2):
        dk.hex_bolt(p, c + Y * 0.025 + Z * (-0.045 + 0.09 * k), Y, 0.006, 0.005, "M_Steel")
    dk.bent_tube(p, [c + Y * 0.025 + X * -0.02, c + Y * 0.06 + X * -0.03, Vector(cable_to)], 0.004, "M_BlackEnamel", bend=0.03,
                 segs=4)


def sway_brace(p, a, pad, out):
    """A crutch arm from the hanger bar down to a leather pad on the bomb, with its screw adjuster."""
    a, pad = Vector(a), Vector(pad)
    d = pad - a
    m = a + d * 0.55
    p.cyl(a, m, 0.008, STEEL, segs=6)
    p.cyl(m - d.normalized() * 0.02, pad - d.normalized() * 0.012, 0.005, "M_Steel", segs=6)
    dk.lathe_axis(p, [(0.0, -0.008), (0.011, -0.008), (0.011, 0.008), (0.0, 0.008)], m, d, "M_Steel", segs=6)
    dk.rbox(p, pad, (0.04, 0.014, 0.06), "M_Pad", bevel=0.005, rot=kd.frame_of(Z, out))


def build_racks(bb):
    p = kit.Part("Bay_racks")
    dy = bb["door_y"]
    rows, cols = bb["row_y"], bb["column_x"]
    r = bb["bomb_radius"]
    top = rows[-1] + bb["stagger_y"] + 0.35
    bot = dy + 0.1                       # clear of the door skins
    cg = -bb["bomb_length"] * 0.5 + bb["bomb_length"] * 0.42
    for rack in range(4):
        side = -1.0 if rack < 2 else 1.0
        zc = bb["rack_z"][rack % 2]
        x0 = side * (cols[0] - 0.22)
        x1 = side * (cols[1] + 0.22)
        for x in (x0, x1):
            for dz in (-0.5, 0.5):
                # Uprights: angles, their legs turned out of the bomb space.
                kd.angle(p, (x, bot, zc + dz), (x, top, zc + dz), 0.05, Vector((0.0, 0.0, -dz)), Vector((side * (1 if x == x1 else -1), 0, 0)),
                         t=0.005, mat=STEEL)
                dk.rbox(p, (x, bot + 0.008, zc + dz), (0.12, 0.016, 0.12), STEEL, bevel=0.003)          # foot plate
                for bx in (-0.04, 0.04):
                    for bz in (-0.04, 0.04):
                        dk.hex_bolt(p, Vector((x + bx, bot + 0.016, zc + dz + bz)), Y, 0.008, 0.006, "M_Steel")
                for y in (top - 0.05, bot + 0.15):
                    kd.joint_plate(p, Vector((x, y, zc + dz + (0.006 if dz > 0 else -0.006))), Vector((0.0, 0.0, 1.0 if dz > 0 else -1.0)),
                                   X, 0.09, 0.09, rivets=4, mat=STEEL)
            kd.angle(p, (x, top, zc - 0.53), (x, top, zc + 0.53), 0.05, Y, Vector((side, 0.0, 0.0)), t=0.005, mat=STEEL)
            kd.angle(p, (x, bot + 0.15, zc - 0.5), (x, bot + 0.15, zc + 0.5), 0.04, -Y, Vector((side, 0.0, 0.0)), t=0.005,
                     mat=STEEL)
        for dz in (-0.5, 0.5):
            kd.angle(p, (x0, top, zc + dz), (x1, top, zc + dz), 0.05, Y, Vector((0.0, 0.0, dz)), t=0.005, mat=STEEL)
            # Feet down to the bay's hinge rail, braced back to the keel's base girder.
            p.strut((x0, bot, zc + dz), (side * 1.45, bot + 0.55, zc + dz), 0.03, STEEL)
        # Diagonal bracing on the outer and inner faces (the inner one high, clear of the bombs).
        for a, b in (((x1, bot + 0.15, zc - 0.5), (x1, top, zc + 0.5)), ((x1, bot + 0.15, zc + 0.5), (x1, top, zc - 0.5)),
                     ((x0, top - 0.25, zc - 0.5), (x0, top, zc)), ((x0, top - 0.25, zc + 0.5), (x0, top, zc))):
            kd.flat_bar(p, a, b, 0.035, 0.005, X, STEEL)
        # Rack number stencilled on the top rail's outer face.
        # (on the inner face, read from the catwalk)
        dk.text(p, "RACK %d" % (rack + 1), Vector((x0 - side * 0.03, top - 0.05, zc)), Vector((0, 0, side)), Y, 0.03,
                "M_DialFace", depth=0.0005)
        # The release harness: a conduit along the top with a lead to each release unit.
        hx_ = side * (cols[0] + cols[1]) * 0.5
        p.cyl((hx_, top + 0.05, zc - 0.5), (hx_, top + 0.05, zc + 0.5), 0.012, "M_Steel", segs=6)
        dk.rbox(p, (hx_, top + 0.06, zc - 0.45), (0.08, 0.06, 0.06), "M_Steel", bevel=0.006)
        # Bomb stations.
        for row in range(len(rows)):
            for col in range(2):
                yb = rows[row] + bb["stagger_y"] * col
                y = yb + r + 0.04
                xc = side * cols[col]
                xo = x0 if col == 0 else x1
                for dz in (-0.5, 0.5):
                    kd.angle(p, (xo, y, zc + dz), (xc, y, zc + dz), 0.035, -Y, Vector((0.0, 0.0, -dz)), t=0.004, mat=STEEL)
                dk.rbox(p, (xc, y + 0.01, zc), (0.05, 0.03, 1.0), STEEL, bevel=0.004)                    # hanger bar
                for dz in (-0.48, 0.48):
                    dk.hex_bolt(p, Vector((xc, y + 0.025, zc + dz)), Y, 0.009, 0.007, "M_Steel")
                release_unit(p, (xc, y - 0.035, zc + cg), (hx_, top + 0.05, zc + cg))
                # Shackle from the hook to the bomb's lug.
                p.cyl((xc, y - 0.07, zc + cg), (xc, yb + r + 0.045, zc + cg), 0.006, "M_Steel", segs=6)
                # Sway braces: crutch arms each side, fore and aft, with leather pads on the bomb.
                for zz in (zc + cg - 0.32, zc + cg + 0.3):
                    for sx in (-1.0, 1.0):
                        a = Vector((xc + sx * 0.03, y - 0.01, zz))
                        out = Vector((sx * 0.72, 0.72, 0.0)).normalized()
                        sway_brace(p, a, Vector((xc, yb, zz)) + out * (r + 0.007), out)
                # Station tag on the hanger bar's end.
                tag = Vector((xc, y + 0.01, zc - 0.515))
                dk.rbox(p, tag, (0.045, 0.025, 0.002), "M_Brass", bevel=0.0)
                dk.text(p, "%d%s" % (row + 1, "AB"[col]), tag - Z * 0.0012, -X, Y, 0.016, "M_Ink", depth=0.0004)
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
            # Stiffeners on the skirt's inner face, and rivet rows along its top and bottom.
            for k in range(7):
                z = -hz + 0.1 + (hz * 2.0 - 0.2) * k / 6
                kd.angle(p, (x - side * 0.015, dy + 0.05, z), (x - side * 0.015, dy + h, z), 0.03, Vector((-side, 0, 0)), Z, mat=STEEL)
            for y in (dy + 0.12, dy + h - 0.03):
                j = -hz + 0.06
                while j < hz - 0.03:
                    kd.rivet(p, Vector((x - side * 0.015, y, j)), Vector((-side, 0.0, 0.0)), 0.005, "M_BayDoor")
                    j += 0.12
        # Hinge rail: an angle along the opening's edge, a bracket and pin at each knuckle.
        kd.angle(p, (x + side * 0.02, dy + 0.1, -hz - 0.1), (x + side * 0.02, dy + 0.1, hz + 0.1), 0.08, -Y, Vector((side, 0, 0)), t=0.006,
                 mat=STEEL)
        for k in range(4):
            z = -hz + 0.3 + k * (hz * 2.0 - 0.6) / 3.0
            for e in (-0.15, 0.15):
                dk.rbox(p, (x + side * 0.02, dy + 0.02, z + e), (0.06, 0.1, 0.016), STEEL, bevel=0.004)
                dk.hex_bolt(p, Vector((x + side * 0.02, dy + 0.0, z + e + (0.008 if e > 0 else -0.008))), Z * (1 if e > 0 else -1),
                            0.012, 0.008, "M_Steel")
            p.cyl((x, 0.0 + dy, z - 0.17), (x, dy, z + 0.17), 0.009, "M_Steel", segs=8)
            for e in (-0.18, 0.18):
                dk.rbox(p, (x + side * 0.05, dy + 0.1, z + e), (0.1, 0.006, 0.04), STEEL, bevel=0.0)
        # Door actuators: a screw jack on the keel's base girder driving a telescopic strut down to
        # a lug on the door, a clevis at each end.
        for z in (-hz + 0.5, hz - 0.5):
            top_ = Vector((side * 1.47, 0.05, z))
            low = Vector((side * 0.95, dy + 0.06, z))
            d = (low - top_).normalized()
            dk.rbox(p, top_, (0.12, 0.12, 0.12), STEEL, bevel=0.01)
            dk.bolt_ring(p, top_ + Z * 0.061, Z, 0.04, 4, 0.007, 0.005, "M_Steel")
            mid = top_ + (low - top_) * 0.55
            p.cyl(top_, mid, 0.024, "M_Steel", segs=10)
            p.cyl(mid - d * 0.03, low - d * 0.04, 0.015, "M_Alu", segs=10)
            dk.lathe_axis(p, [(0.0, -0.01), (0.03, -0.01), (0.03, 0.01), (0.0, 0.01)], mid, d, "M_Steel", segs=10)
            for e, q in ((1.0, top_ + d * 0.07), (-1.0, low - d * 0.03)):
                for k in (-1.0, 1.0):
                    dk.rbox(p, q + Z * (k * 0.022), (0.04, 0.04, 0.008), "M_Steel", bevel=0.003, rot=kd.frame_of(d, Z.cross(d)))
                p.cyl(q - Z * 0.03, q + Z * 0.03, 0.007, "M_Steel", segs=6)
            # The jack's square drive shaft along the girder to the winch at the bay's forward end.
            p.box((side * 1.47, 0.12, (z + (-hz - 0.6)) * 0.5), (0.025, 0.025, abs(z - (-hz - 0.6))), "M_Steel")
        # Door winch at the forward end of the bay, on the base girder: a gearbox, a handwheel
        # with a spinner knob, a locking pawl and the position plate.
        wz = -hz - 0.6
        wc = Vector((side * 1.3, 0.5, wz))
        dk.rbox(p, wc, (0.16, 0.22, 0.16), "M_GreenPaint", bevel=0.015)
        dk.bolt_ring(p, wc + Z * 0.081, Z, 0.06, 6, 0.007, 0.005, "M_Steel")
        p.cyl(wc - Y * 0.11, Vector((side * 1.47, 0.12, wz)), 0.016, "M_Steel", segs=8)
        hub = wc - Z * 0.08 - Z * 0.06
        p.cyl(wc - Z * 0.08, hub, 0.014, "M_Steel", segs=8)
        dk.torus(p, hub, Z, 0.17, 0.014, "M_RedEnamel", segs=28, rsegs=6)
        for k in range(5):
            a = math.tau * k / 5
            p.cyl(hub, hub + Vector((math.cos(a), math.sin(a), 0.0)) * 0.165, 0.008, "M_RedEnamel", segs=6)
        dk.lathe_axis(p, [(0.0, 0.0), (0.03, 0.0), (0.03, 0.02), (0.0, 0.025)], hub, -Z, "M_Steel", segs=12)
        sp = hub + Vector((0.13, 0.08, 0.0))
        dk.lathe_axis(p, [(0.0, 0.0), (0.012, 0.0), (0.014, 0.05), (0.01, 0.07), (0.0, 0.072)], sp, -Z, "M_Wood", segs=10)
        p.cyl(wc + Vector((-side * 0.08, 0.06, 0.0)), wc + Vector((-side * 0.14, 0.14, -0.02)), 0.008, "M_Steel", segs=6)
        dk.lathe_axis(p, [(0.0, 0.0), (0.012, 0.0), (0.012, 0.03), (0.0, 0.034)], wc + Vector((-side * 0.14, 0.14, -0.02)),
                      Vector((-side, 1.0, 0.0)), "M_BlackEnamel", segs=8)
        f = nav.Face(p, wc + Vector((-side * 0.081, 0.0, 0.0)), Z * side, -X * side)
        f.box(0.0, 0.0, 0.13, 0.08, 0.003, "M_Brass", bevel=0.002)
        f.label(0.0, 0.018, 0.003, "BAY DOORS", size=0.012, plate="M_Brass")
        f.label(-0.035, -0.02, 0.003, "SHUT", size=0.01, plate="M_Brass")
        f.label(0.035, -0.02, 0.003, "OPEN", size=0.01, plate="M_Brass")
    for end in (-1.0, 1.0):
        z = end * hz
        kd.angle(p, (-hx - 0.05, dy + 0.1, z), (hx + 0.05, dy + 0.1, z), 0.1, -Y, Vector((0, 0, end)), t=0.006, mat=STEEL)
        p.box((0.0, dy + 0.12, z + end * 0.03), (hx * 2.0, 0.04, 0.02), STEEL)
        j = -hx + 0.05
        while j < hx:
            kd.rivet(p, Vector((j, dy + 0.06, z + end * 0.004)), Vector((0, 0, end)), 0.005, STEEL)
            j += 0.1
    # Bomb hoist: a runway beam under the ridge the length of the bay, a trolley with its chain
    # block parked at the forward end, the hand chain looped down.
    ry = keel.KEEL_HEIGHT - 0.45          # just under the control cables
    kd.angle(p, (0.0, ry, -hz - 0.2), (0.0, ry, hz + 0.2), 0.08, -Y, X, t=0.008, mat=STEEL)
    kd.angle(p, (0.0, ry, -hz - 0.2), (0.0, ry, hz + 0.2), 0.08, -Y, -X, t=0.008, mat=STEEL)
    for z in (-hz - 0.1, 0.0, hz + 0.1):
        p.box((0.0, ry + 0.2, z), (0.04, 0.4, 0.04), STEEL)
    tz = -hz + 0.3
    for e in (-0.06, 0.06):
        dk.rbox(p, (e, ry - 0.04, tz), (0.012, 0.12, 0.2), STEEL, bevel=0.004)
        for wz_ in (tz - 0.06, tz + 0.06):
            dk.lathe_axis(p, [(0.0, -0.01), (0.03, -0.01), (0.03, 0.01), (0.0, 0.01)], (e * 0.75, ry - 0.0, wz_), X, "M_Steel",
                          segs=12)
    # Chain block: its top hook on the trolley, the case with the hand-chain wheel, the load chain
    # down to a swivel hook, and the endless hand chain hanging in a loop beside it.
    blk = Vector((0.0, ry - 0.3, tz))
    dk.torus(p, Vector((0.0, ry - 0.1, tz)), X, 0.03, 0.008, "M_Steel", segs=12, rsegs=5, arc=math.pi * 1.4, start=-math.pi * 0.2)
    dk.chain(p, Vector((0.0, ry - 0.06, tz)), blk + Y * 0.1, 0.04, 0.005, "M_Steel", side=X)
    dk.rbox(p, blk, (0.1, 0.16, 0.12), "M_GreenPaint", bevel=0.02)
    for e in (-0.055, 0.055):
        dk.bolt_ring(p, blk + X * e, X * (1 if e > 0 else -1), 0.045, 6, 0.006, 0.004, "M_Steel")
    dk.lathe_axis(p, [(0.0, 0.0), (0.1, 0.0), (0.11, 0.008), (0.11, 0.02), (0.1, 0.028), (0.0, 0.028)], blk + X * 0.06, X,
                  "M_Steel", segs=24)
    dk.text(p, "1/2 TON", blk + Z * -0.061 + Y * 0.02, -X, Y, 0.02, "M_DialFace", depth=0.0005)
    hook_top = blk - Y * 0.2              # stowed: the hook run up close under the block
    dk.chain(p, blk - Y * 0.08, hook_top, 0.05, 0.006, "M_Steel", side=Z)
    dk.lathe_axis(p, [(0.0, 0.0), (0.018, 0.0), (0.022, 0.02), (0.012, 0.04), (0.0, 0.045)], hook_top, -Y, "M_Steel", segs=10)
    dk.torus(p, hook_top - Y * 0.085, Z, 0.035, 0.01, "M_Steel", segs=14, rsegs=5, arc=math.pi * 1.55, start=math.pi * 0.55)
    p.cyl(hook_top - Y * 0.04, hook_top - Y * 0.05 + X * 0.03, 0.009, "M_Steel", segs=6)
    # Hand chain: down from either side of the wheel, round the bottom of the loop.
    hx = blk.x + 0.075
    lo = ry - 0.62                         # the hand chain gathered short, clear of heads
    for e in (-0.09, 0.09):
        dk.chain(p, Vector((hx, blk.y + e * 0.3, tz + e)), Vector((hx, lo + 0.07, tz + e * 0.75)), 0.035, 0.004, "M_Steel",
                 side=Z)
    dk.chain(p, Vector((hx, lo + 0.07, tz - 0.068)), Vector((hx, lo + 0.07, tz + 0.068)), 0.035, 0.004, "M_Steel", side=Y,
             sag=0.05)
    return p


def build_door(bb, side):
    """One door in its pivot's space: hinge on the origin, the door reaching toward the centreline."""
    p = kit.Part("Bay_door_%s" % ("port" if side < 0 else "stbd"))
    hx, hz = bb["door_half_x"], bb["door_half_z"]
    inn = -side
    # Skin in four strakes along the ship, lapped, a rivet row down each lap.
    n = 4
    for k in range(n):
        x0 = inn * hx * k / n
        x1 = inn * hx * (k + 1) / n
        p.box(((x0 + x1) * 0.5, -0.012 - 0.004 * (k % 2), 0.0), (abs(x1 - x0) + 0.02, 0.012, hz * 2.0), "M_BayDoor")
        j = 0.06
        while j < hz * 2.0 - 0.03:
            kd.rivet(p, Vector((x1, -0.02 - 0.004 * (k % 2), -hz + j)), -Y, 0.005, "M_BayDoor")
            kd.rivet(p, Vector((x1, 0.0, -hz + j)), Y, 0.005, "M_BayDoor")
            j += 0.08
    # Ribs on the inside (top) face: three angle longitudinals, angle frames every 0.6 m, and a
    # riveted gusset at each crossing.
    for k in (0.15, 0.5, 0.85):
        kd.angle(p, (inn * hx * k, -0.006, -hz + 0.02), (inn * hx * k, -0.006, hz - 0.02), 0.05, Y, X, t=0.004, mat=STEEL)
    nf = round(hz * 2.0 / 0.6)
    for k in range(nf + 1):
        z = -hz + 0.02 + (hz * 2.0 - 0.04) * k / nf
        kd.angle(p, (0.0, -0.006, z), (inn * hx, -0.006, z), 0.04, Y, Z, t=0.004, mat=STEEL)
        for kk in (0.15, 0.5, 0.85):
            kd.joint_plate(p, Vector((inn * hx * kk, 0.0, z)), Y, X, 0.07, 0.07, rivets=4, mat=STEEL)
    # Hinge knuckles with their straps, the actuator lugs, and a lip on the closing edge.
    for k in range(4):
        z = -hz + 0.3 + k * (hz * 2.0 - 0.6) / 3.0
        p.cyl((0.0, 0.0, z - 0.12), (0.0, 0.0, z + 0.12), 0.03, STEEL, segs=12)
        dk.rbox(p, (inn * 0.12, 0.0, z), (0.24, 0.012, 0.2), STEEL, bevel=0.003)
        for e in (0.06, 0.18):
            for ez in (-0.06, 0.06):
                kd.rivet(p, Vector((inn * e, 0.006, z + ez)), Y, 0.006, STEEL)
    for z in (-hz + 0.5, hz - 0.5):
        for e in (-0.025, 0.025):
            dk.rbox(p, (inn * (hx - 0.6), 0.04, z + e), (0.06, 0.06, 0.008), STEEL, bevel=0.003)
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
