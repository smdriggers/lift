"""Build the Lift station props: the hardware the bridge and comms stations show.

M7 detail pass. Until now the stations drew themselves from Godot primitives (boxes, cylinders);
these are real models that `StationArt` (game/scripts/stations/station_art.gd) swaps in. Each
prop is one or more objects, every one written about its own pivot in the station's local space
(Godot axes: x right, y up, the user stands at +z facing -z), so Godot puts them straight under
the station or under the station's animated pivot node:

  Telegraph_body   station origin       Telegraph_handle  pivot (0, 1.3, 0.07)   turns about z
                                        Telegraph_needle  pivot (0, 1.3, 0.055)  turns about z
  Wheel_wheel      pivot (0, 1.15, 0), turns about z (helm and elevator wheels)
  Gauge_body       gauge origin, face +z, radius 0.09 (Godot scales it for other radii)
  Gauge_needle     pivot (0, 0, 0.022)
  GasValve_body    station origin       GasValve_lever    pivot (0, 1.0, -0.06)  swings about x
  Ballast_body     station origin       Ballast_toggle    each toggle pivot      swings about x
  Tube_body        station origin (a speaking tube: horn at (0, 1.55, 0.07) facing +z)
  Comms_body       station origin (the ship's telephone board on the comms desk)
  BombRelease_body station origin       BombRelease_lever    pivot (0.28, 1.25, -0.08)  swings about x
                                        BombRelease_selector pivot (-0.21, 1.32, -0.09)  turns about z
  Bombsight_body   station origin (eyepiece towards +z)
  EngineTel_body   station origin       EngineTel_order   pivot (0, 1.3, 0.055)  turns about z
                                        EngineTel_handle  pivot (0, 1.3, 0.08)   turns about z

Keep these pivots in step with the station scripts.

Run headless: blender --background --factory-startup --python blender/scripts/build_station_props.py -- --export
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
COLLECTION = "StationProps"


Part = kit.Part
X = Vector((1.0, 0.0, 0.0))
Y = Vector((0.0, 1.0, 0.0))
Z = Vector((0.0, 0.0, 1.0))

SETTINGS = ["ASTERN", "STOP", "SLOW", "HALF", "FULL", "FLANK"]   # EngineSim.SETTING_NAMES


def setting_angle(i):
    """Dial angle (clockwise from up, seen from the front) of telegraph setting i.
    TelegraphStation._angle_for turns the handle lerp(1.6, -1.6) about +z (counter-clockwise)."""
    return -(1.6 + (-3.2) * i / (len(SETTINGS) - 1))


def sector(p, centre, axis, r0, r1, t0, t1, mat, thick=0.0008, segs=12):
    """A flat annular sector on a dial (front face at centre + axis * thick)."""
    c = Vector(centre)
    ax = Vector(axis).normalized()
    pts = []
    for i in range(segs + 1):
        t = t0 + (t1 - t0) * i / segs
        pts.append(c + dk.dial_dir(ax, t) * r1)
    for i in range(segs + 1):
        t = t1 + (t0 - t1) * i / segs
        pts.append(c + dk.dial_dir(ax, t) * r0)
    bot = [p.bm.verts.new(kit.g2b(q)) for q in pts]
    top = [p.bm.verts.new(kit.g2b(q + ax * thick)) for q in pts]
    faces = []
    n = len(pts)
    # Fan the annular sector as quads between the outer and inner arcs.
    for i in range(segs):
        o0, o1 = i, i + 1
        i1, i0 = n - 1 - (i + 1), n - 1 - i
        faces.append(p.face([top[o0], top[o1], top[i1], top[i0]], mat))
        faces.append(p.face([bot[i0], bot[i1], bot[o1], bot[o0]], mat))
    for k in range(n):
        m = (k + 1) % n
        faces.append(p.face([bot[k], bot[m], top[m], top[k]], mat))
    p._solid(faces)


# --- Engine telegraph -----------------------------------------------------------------------------
TG_C = Vector((0.0, 1.3, 0.0))     # dial centre
TG_R = 0.235                       # housing radius
TG_FACE_Z = 0.045                  # front of the dial face


def build_telegraph_body(p):
    # Cast base with a moulded foot, bolted down.
    dk.lathe_axis(p, [(0.0, 0.0), (0.19, 0.0), (0.19, 0.022), (0.175, 0.03), (0.13, 0.038), (0.1, 0.055),
                      (0.085, 0.075), (0.0, 0.075)], (0, 0, 0), Y, "M_Gunmetal", segs=40)
    dk.bolt_ring(p, (0.0, 0.022, 0.0), Y, 0.155, 6, 0.013, 0.012, "M_Steel", phase=math.pi / 6)
    # Column: turned, with collars, and twelve flutes.
    dk.lathe_axis(p, [(0.0, 0.07), (0.072, 0.07), (0.072, 0.1), (0.064, 0.11), (0.06, 0.13), (0.054, 0.93),
                      (0.06, 0.95), (0.068, 0.97), (0.068, 0.995), (0.058, 1.005), (0.05, 1.04), (0.05, 1.07),
                      (0.0, 1.07)], (0, 0, 0), Y, "M_Brass", segs=32)
    for i in range(12):
        t = math.tau * i / 12
        r = 0.054
        kit.Part.cyl(p, (r * math.cos(t), 0.15, r * math.sin(t)), (r * math.cos(t), 0.91, r * math.sin(t)),
                     0.006, "M_Brass", segs=6)
    # Saddle carrying the dial housing.
    dk.rbox(p, (0.0, 1.075, -0.01), (0.15, 0.04, 0.11), "M_Brass", bevel=0.01)
    # Dial housing: a deep drum, brass, rounded at the back.
    dk.lathe_axis(p, [(0.0, -0.075), (0.17, -0.075), (0.205, -0.07), (0.228, -0.055), (TG_R, -0.035),
                      (TG_R, 0.03), (0.2, 0.03), (0.0, 0.03)], TG_C, Z, "M_Brass", segs=56)
    dk.lathe_axis(p, [(0.0, -0.075), (0.06, -0.075), (0.055, -0.095), (0.035, -0.105), (0.0, -0.105)],
                  TG_C, Z, "M_Brass", segs=24)
    # Bezel ring proud of the face, with screws.
    dk.lathe_axis(p, [(0.192, 0.028), (TG_R, 0.028), (TG_R - 0.002, 0.045), (0.228, 0.058), (0.212, 0.064),
                      (0.198, 0.062), (0.192, 0.055)], TG_C, Z, "M_Brass", segs=56, closed=True)
    dk.bolt_ring(p, TG_C + Z * 0.061, Z, 0.214, 8, 0.0055, 0.003, "M_Brass", phase=math.pi / 8, rivets=True)
    # Dial face.
    dk.disc_ring(p, TG_C + Z * TG_FACE_Z, Z, 0.0, 0.193, 0.015, "M_DialFace", segs=56)
    f = TG_C + Z * TG_FACE_Z
    # Sectors: astern red, stop black, ahead plain; names along the radius.
    bounds = [setting_angle(0) - 0.32] + [(setting_angle(i) + setting_angle(i + 1)) * 0.5 for i in range(5)] \
        + [setting_angle(5) + 0.32]
    for i, name in enumerate(SETTINGS):
        t0, t1 = bounds[i], bounds[i + 1]
        if i == 0:
            sector(p, f, Z, 0.105, 0.185, t0, t1, "M_RedEnamel")
        elif i == 1:
            sector(p, f, Z, 0.105, 0.185, t0, t1, "M_BlackEnamel")
        t = setting_angle(i)
        d = dk.dial_dir(Z, t)
        right = d.cross(Z).normalized()
        ink = "M_DialFace" if i <= 1 else "M_Ink"
        dk.text(p, name, f + Z * 0.0009 + d * 0.146, right, d, 0.021 if len(name) < 5 else 0.0175, ink, depth=0.0008)
    dk.ticks(p, f, Z, 0.105, 0.188, 7, bounds[0], bounds[-1], 0.0025, "M_Ink", thick=0.0012)
    # Chapter rings.
    dk.disc_ring(p, f + Z * 0.0012, Z, 0.186, 0.19, 0.0012, "M_Ink")
    dk.disc_ring(p, f + Z * 0.0012, Z, 0.102, 0.106, 0.0012, "M_Ink")
    # Lower face: the maker's line.
    dk.text(p, "ENGINE ROOM", f + Z * 0.0009 + Y * -0.055, X, Y, 0.017, "M_Ink", depth=0.0008)
    dk.text(p, "TELEGRAPH", f + Z * 0.0009 + Y * -0.078, X, Y, 0.013, "M_Ink", depth=0.0008)
    # Answering gong on top.
    top = TG_C + Y * TG_R
    kit.Part.cyl(p, top - Y * 0.01, top + Y * 0.05, 0.008, "M_Brass", segs=10)
    dk.lathe_axis(p, [(0.0, 0.0), (0.012, 0.0), (0.04, 0.012), (0.055, 0.03), (0.058, 0.036), (0.0, 0.04)],
                  top + Y * 0.045, Y, "M_Brass", segs=28)
    dk.lathe_axis(p, [(0.0, 0.0), (0.01, 0.0), (0.008, 0.012), (0.0, 0.014)], top + Y * 0.085, Y, "M_Brass", segs=12)


def build_telegraph_handle(p):
    # About the handle pivot: a boss on the spindle, an arm out past the rim and a turned grip.
    dk.lathe_axis(p, [(0.0, -0.006), (0.032, -0.006), (0.032, 0.008), (0.024, 0.016), (0.012, 0.02), (0.0, 0.02)],
                  (0, 0, 0), Z, "M_Brass", segs=28)
    dk.rbox(p, (0.0, 0.135, 0.005), (0.026, 0.25, 0.012), "M_Brass", bevel=0.004)
    dk.rbox(p, (0.0, 0.17, 0.012), (0.012, 0.03, 0.004), "M_Ink", bevel=0.001)   # pointer index
    dk.lathe_axis(p, [(0.0, 0.0), (0.016, 0.0), (0.019, 0.012), (0.017, 0.03), (0.021, 0.06), (0.023, 0.085),
                      (0.017, 0.098), (0.0, 0.1)], (0.0, 0.255, 0.008), Z, "M_WoodDark", segs=20)


def build_telegraph_needle(p):
    # The answering pointer, behind the handle: a slim tapered blade and a counterweight.
    pts = [(-0.004, -0.03), (0.004, -0.03), (0.0022, 0.12), (0.0, 0.175), (-0.0022, 0.12)]
    bot = [p.bm.verts.new(kit.g2b((x, y, -0.0008))) for x, y in pts]
    top = [p.bm.verts.new(kit.g2b((x, y, 0.0008))) for x, y in pts]
    faces = [p.face(list(reversed(bot)), "M_Ink"), p.face(top, "M_Ink")]
    for k in range(len(pts)):
        m = (k + 1) % len(pts)
        faces.append(p.face([bot[k], bot[m], top[m], top[k]], "M_Ink"))
    p._solid(faces)
    dk.lathe_axis(p, [(0.0, -0.002), (0.016, -0.002), (0.016, 0.003), (0.0, 0.003)], (0.0, -0.035, 0.0), Z, "M_Ink",
                  segs=20)
    dk.lathe_axis(p, [(0.0, -0.003), (0.01, -0.003), (0.01, 0.004), (0.006, 0.006), (0.0, 0.006)], (0, 0, 0), Z,
                  "M_Brass", segs=16)


# --- Engine-room telegraph repeater (engine gondolas) --------------------------------------------
# EngineStation: the dial at (0, 1.3) shows the bridge's ORDER on a red pointer, and the crew answer
# with the reply handle. Both turn by EngineStation.setting_angle: 120 deg counter-clockwise from up
# for ASTERN round to 120 deg clockwise for FLANK. The tachometer is a Gauge (radius 0.11) at
# (-0.38, 1.3, 0), on the port side clear of the gondola's own engine board; this body carries its
# bracket and drive shaft. The order bell is on the starboard side.
ET_TACHO = Vector((-0.38, 1.3, 0.0))


def eng_angle(i):
    """Dial angle (clockwise from up, seen from the front) of setting i on the repeater."""
    return -math.radians(120.0 - 240.0 * i / (len(SETTINGS) - 1))


def build_engtel_body(p):
    G, B, K = "M_Gunmetal", "M_Brass", "M_BlackEnamel"
    # Heavy cast foot, bolted through the floor plates.
    dk.lathe_axis(p, [(0.0, 0.0), (0.2, 0.0), (0.2, 0.025), (0.185, 0.034), (0.14, 0.042), (0.105, 0.06),
                      (0.09, 0.08), (0.0, 0.08)], (0, 0, 0), Y, G, segs=40)
    dk.bolt_ring(p, (0.0, 0.025, 0.0), Y, 0.162, 6, 0.014, 0.013, "M_Steel")
    # Column: black enamel with brass collars, and an inspection door down the front.
    dk.lathe_axis(p, [(0.0, 0.075), (0.078, 0.075), (0.078, 0.105), (0.066, 0.118), (0.062, 0.14), (0.058, 0.93),
                      (0.064, 0.95), (0.0, 0.95)], (0, 0, 0), Y, K, segs=32)
    for y, r in ((0.12, 0.07), (0.94, 0.072)):
        dk.torus(p, (0.0, y, 0.0), Y, r, 0.009, B, segs=32, rsegs=6)
    dk.lathe_axis(p, [(0.0, 0.95), (0.074, 0.95), (0.074, 0.99), (0.062, 1.0), (0.052, 1.04), (0.052, 1.075),
                      (0.0, 1.075)], (0, 0, 0), Y, B, segs=32)
    door = Vector((0.0, 0.52, 0.06))
    dk.rbox(p, door, (0.075, 0.42, 0.012), K, bevel=0.004)
    dk.rbox(p, door + Z * 0.004, (0.082, 0.43, 0.006), B, bevel=0.002)
    dk.rbox(p, door + Z * 0.008, (0.066, 0.41, 0.004), K, bevel=0.002)
    for sy in (-1, 1):
        dk.hex_bolt(p, door + Vector((0.0, sy * 0.19, 0.008)), Z, 0.006, 0.005, B)
    dk.rbox(p, door + Vector((0.033, 0.0, 0.012)), (0.01, 0.05, 0.012), B, bevel=0.003)   # door catch
    # Instruction plate on the door.
    pl = door + Vector((0.0, 0.12, 0.011))
    dk.rbox(p, pl, (0.062, 0.05, 0.002), B, bevel=0.001)
    dk.text(p, "ANSWER", pl + Vector((0.0, 0.011, 0.0012)), X, Y, 0.009, "M_Ink", depth=0.0004)
    dk.text(p, "EVERY", pl + Vector((0.0, -0.001, 0.0012)), X, Y, 0.009, "M_Ink", depth=0.0004)
    dk.text(p, "ORDER", pl + Vector((0.0, -0.013, 0.0012)), X, Y, 0.009, "M_Ink", depth=0.0004)
    # Saddle and the dial drum: black enamel, rounded at the back, with a brass bezel.
    dk.rbox(p, (0.0, 1.075, -0.01), (0.16, 0.045, 0.12), B, bevel=0.01)
    dk.lathe_axis(p, [(0.0, -0.08), (0.17, -0.08), (0.205, -0.074), (0.228, -0.058), (TG_R, -0.035),
                      (TG_R, 0.03), (0.2, 0.03), (0.0, 0.03)], TG_C, Z, K, segs=56)
    dk.lathe_axis(p, [(0.0, -0.08), (0.07, -0.08), (0.064, -0.1), (0.04, -0.11), (0.0, -0.11)], TG_C, Z, K, segs=24)
    dk.torus(p, TG_C - Z * 0.035, Z, TG_R, 0.007, B, segs=56, rsegs=6)
    dk.lathe_axis(p, [(0.192, 0.028), (TG_R, 0.028), (TG_R - 0.002, 0.045), (0.228, 0.058), (0.212, 0.064),
                      (0.198, 0.062), (0.192, 0.055)], TG_C, Z, B, segs=56, closed=True)
    dk.bolt_ring(p, TG_C + Z * 0.061, Z, 0.214, 8, 0.0055, 0.003, B, phase=math.pi / 8, rivets=True)
    # Notches round the bezel at each setting, where the handle's spring catch drops in.
    for i in range(len(SETTINGS)):
        d = dk.dial_dir(Z, eng_angle(i))
        side = d.cross(Z).normalized()
        dk.rbox(p, TG_C + d * 0.226 + Z * 0.062, (0.012, 0.014, 0.006), "M_Steel", bevel=0.002,
                rot=Matrix((side, d, Z)).transposed())
    # Dial face: astern red, stop black, ahead plain, names along the radius.
    dk.disc_ring(p, TG_C + Z * TG_FACE_Z, Z, 0.0, 0.193, 0.015, "M_DialFace", segs=56)
    f = TG_C + Z * TG_FACE_Z
    half = math.radians(24.0)
    bounds = [eng_angle(0) - half] + [(eng_angle(i) + eng_angle(i + 1)) * 0.5 for i in range(5)] + [eng_angle(5) + half]
    for i, name in enumerate(SETTINGS):
        t0, t1 = bounds[i], bounds[i + 1]
        if i == 0:
            sector(p, f, Z, 0.105, 0.185, t0, t1, "M_RedEnamel")
        elif i == 1:
            sector(p, f, Z, 0.105, 0.185, t0, t1, "M_BlackEnamel")
        d = dk.dial_dir(Z, eng_angle(i))
        right = d.cross(Z).normalized()
        ink = "M_DialFace" if i <= 1 else "M_Ink"
        dk.text(p, name, f + Z * 0.0009 + d * 0.146, right, d, 0.021 if len(name) < 5 else 0.0175, ink, depth=0.0008)
    dk.ticks(p, f, Z, 0.105, 0.188, 7, bounds[0], bounds[-1], 0.0025, "M_Ink", thick=0.0012)
    dk.disc_ring(p, f + Z * 0.0012, Z, 0.186, 0.19, 0.0012, "M_Ink")
    dk.disc_ring(p, f + Z * 0.0012, Z, 0.102, 0.106, 0.0012, "M_Ink")
    # AHEAD / ASTERN arcs inside the ring, and the maker's line low on the face.
    for name, t in (("ASTERN", eng_angle(0) + 0.15), ("AHEAD", eng_angle(4) - 0.1)):
        d = dk.dial_dir(Z, t)
        dk.text(p, name, f + Z * 0.0009 + d * 0.085, d.cross(Z).normalized(), d, 0.011, "M_RedEnamel" if name == "ASTERN" else "M_Ink",
                depth=0.0006)
    dk.text(p, "ENGINE ROOM", f + Z * 0.0009 + Y * -0.05, X, Y, 0.0155, "M_Ink", depth=0.0008)
    dk.text(p, "REPEATER", f + Z * 0.0009 + Y * -0.07, X, Y, 0.012, "M_Ink", depth=0.0008)
    # Junction box on the back of the drum and the order cable up to the gondola roof.
    dk.rbox(p, TG_C - Z * 0.125, (0.09, 0.09, 0.04), G, bevel=0.008)
    for sx in (-1, 1):
        for sy in (-1, 1):
            dk.hex_bolt(p, TG_C + Vector((sx * 0.033, sy * 0.033, -0.145)), -Z, 0.004, 0.003, "M_Steel")
    c0 = TG_C + Vector((0.0, 0.045, -0.125))
    dk.bent_tube(p, [c0, c0 + Y * 0.06, Vector((0.0, c0.y + 0.06, -0.2)), Vector((0.0, 2.55, -0.2))], 0.013, "M_Steel",
                 bend=0.05)
    dk.lathe_axis(p, [(0.0, 0.0), (0.022, 0.0), (0.022, 0.02), (0.016, 0.026), (0.0, 0.026)], c0 + Y * 0.004, Y, B, segs=14)
    for y in (1.75, 2.1, 2.45):
        dk.torus(p, (0.0, y, -0.2), Y, 0.016, 0.004, B, segs=16, rsegs=4)
    dk.lathe_axis(p, [(0.0, 0.0), (0.05, 0.0), (0.05, 0.008), (0.02, 0.02), (0.0, 0.02)], (0.0, 2.57, -0.2), -Y, B, segs=20)
    # Dial lamp: a little hooded lamp on a swan neck over the face.
    dk.bent_tube(p, [TG_C + Vector((0.0, TG_R - 0.01, -0.04)), TG_C + Vector((0.0, TG_R + 0.06, -0.04)),
                     TG_C + Vector((0.0, TG_R + 0.06, 0.07))], 0.006, B, bend=0.035)
    lc = TG_C + Vector((0.0, TG_R + 0.05, 0.09))
    ld = Vector((0.0, -0.75, -0.66)).normalized()
    dk.lathe_axis(p, [(0.0, -0.012), (0.012, -0.012), (0.022, 0.005), (0.036, 0.025), (0.037, 0.03), (0.0, 0.03)],
                  lc, ld, K, segs=20)
    dk.lathe_axis(p, [(0.0, 0.012), (0.014, 0.014), (0.016, 0.022), (0.0, 0.03)], lc, ld, "M_Bulb", segs=12)
    # Order bell on the column's starboard side: a gong over the coil box, with its striker.
    gb = Vector((0.2, 0.93, 0.0))
    dk.rbox(p, (0.12, gb.y, -0.01), (0.12, 0.03, 0.03), G, bevel=0.006)
    dk.rbox(p, gb, (0.075, 0.085, 0.06), K, bevel=0.01)
    dk.hex_bolt(p, gb + Z * 0.03, Z, 0.008, 0.005, B)
    gc = gb + Vector((0.0, 0.1, 0.015))
    kit.Part.cyl(p, gb + Vector((0.0, 0.04, 0.015)), gc, 0.007, B, segs=8)
    dk.lathe_axis(p, [(0.0, 0.0), (0.075, 0.0), (0.077, 0.006), (0.066, 0.022), (0.042, 0.034), (0.012, 0.038),
                      (0.0, 0.038)], gc, Z, B, segs=36)
    dk.hex_bolt(p, gc + Z * 0.038, Z, 0.007, 0.006, B)
    kit.Part.cyl(p, gb + Vector((-0.025, 0.04, 0.025)), gb + Vector((-0.025, 0.07, 0.035)), 0.003, "M_Steel", segs=6)
    dk.lathe_axis(p, [(0.0, 0.0), (0.007, 0.002), (0.007, 0.01), (0.0, 0.012)], gb + Vector((-0.025, 0.07, 0.035)), Y,
                  "M_Steel", segs=10)
    kit.Part.cyl(p, gb + Vector((0.02, -0.043, 0.0)), (0.22, 0.0, 0.0), 0.006, "M_Steel", segs=8)   # bell wire to the floor
    # Tachometer bracket off the column's port side, a backing plate behind the gauge, and
    # the flexible drive coming up from the engines below the floor.
    t = ET_TACHO
    dk.disc_ring(p, t - Z * 0.03, Z, 0.0, 0.142, 0.012, K, segs=40)
    dk.torus(p, t - Z * 0.036, Z, 0.142, 0.005, B, segs=40, rsegs=5)
    dk.bolt_ring(p, t - Z * 0.03, Z, 0.128, 4, 0.005, 0.003, B, phase=math.pi / 4)
    kit.Part.strut(p, (-0.05, 1.27, -0.05), (t.x + 0.1, 1.27, -0.05), 0.03, G, 0.015)
    kit.Part.strut(p, (-0.05, 1.05, -0.05), (t.x + 0.06, 1.2, -0.05), 0.022, G, 0.014)
    dk.rbox(p, (-0.06, 1.16, -0.05), (0.03, 0.26, 0.045), G, bevel=0.006)
    for y in (1.06, 1.27):
        dk.hex_bolt(p, (-0.076, y, -0.05), -X, 0.007, 0.005, "M_Steel")
    dk.lathe_axis(p, [(0.0, 0.0), (0.016, 0.0), (0.016, 0.02), (0.012, 0.026), (0.0, 0.026)], t - Z * 0.042, -Z, B, segs=6)
    dk.bent_tube(p, [t - Z * 0.066, t - Z * 0.11, Vector((t.x, 0.75, -0.2)), Vector((t.x, 0.0, -0.2))], 0.008, "M_Steel",
                 bend=0.12)
    for y in (0.4, 0.04):
        dk.rbox(p, (t.x, y, -0.2), (0.03, 0.02, 0.03), "M_Brass", bevel=0.004)
    pl = t + Vector((0.0, -0.165, -0.025))
    dk.rbox(p, pl, (0.09, 0.026, 0.003), B, bevel=0.001)
    dk.text(p, "ENGINE REVS", pl + Z * 0.0018, X, Y, 0.009, "M_Ink", depth=0.0004)
    # Engine log on a clipboard, hung from the bracket, with a pencil on a string.
    hk = Vector((-0.2, 1.135, -0.04))
    kit.Part.cyl(p, hk, hk + Z * 0.025, 0.003, "M_Steel", segs=6)
    lb = Vector((-0.2, 0.98, -0.022))
    dk.rbox(p, lb, (0.15, 0.21, 0.008), "M_WoodDark", bevel=0.003)
    dk.rbox(p, lb + Vector((0.0, -0.012, 0.005)), (0.13, 0.18, 0.002), "M_Paper", bevel=0.0)
    dk.rbox(p, lb + Vector((0.0, 0.1, 0.008)), (0.06, 0.02, 0.01), "M_Steel", bevel=0.003)
    kit.Part.cyl(p, hk + Vector((0.0, -0.005, 0.02)), lb + Vector((-0.02, 0.11, 0.006)), 0.0015, "M_Rope", segs=4)
    kit.Part.cyl(p, hk + Vector((0.0, -0.005, 0.02)), lb + Vector((0.02, 0.11, 0.006)), 0.0015, "M_Rope", segs=4)
    dk.text(p, "ENGINE LOG", lb + Vector((0.0, 0.062, 0.0065)), X, Y, 0.011, "M_Ink", depth=0.0004)
    for k in range(9):
        y = lb.y + 0.04 - k * 0.016
        dk.rbox(p, (lb.x, y, lb.z + 0.0062), (0.115, 0.0012, 0.0004), "M_Ink", bevel=0.0)
    kit.Part.cyl(p, (lb.x - 0.03, lb.y + 0.055, lb.z + 0.0035), (lb.x - 0.03, lb.y - 0.08, lb.z + 0.0035), 0.0022,
                 "M_Ink", segs=4)   # ruled column
    pc = lb + Vector((0.09, -0.07, 0.006))
    kit.Part.cyl(p, pc, pc + Vector((0.0, -0.09, 0.0)), 0.004, "M_GreenPaint", segs=6)
    kit.Part.cyl(p, pc + Vector((0.0, -0.09, 0.0)), pc + Vector((0.0, -0.105, 0.0)), 0.004, "M_Wood", segs=6, r2=0.0008)
    kit.Part.cyl(p, lb + Vector((0.07, 0.1, 0.006)), pc, 0.0012, "M_Rope", segs=4)


def build_engtel_order(p):
    # The bridge's order: a red pointer with an arrowhead and a counterweight, on a brass boss.
    pts = [(-0.005, -0.035), (0.005, -0.035), (0.003, 0.125), (0.009, 0.128), (0.0, 0.178), (-0.009, 0.128),
           (-0.003, 0.125)]
    bot = [p.bm.verts.new(kit.g2b((x, y, -0.001))) for x, y in pts]
    top = [p.bm.verts.new(kit.g2b((x, y, 0.001))) for x, y in pts]
    faces = [p.face(list(reversed(bot)), "M_RedEnamel"), p.face(top, "M_RedEnamel")]
    for k in range(len(pts)):
        m = (k + 1) % len(pts)
        faces.append(p.face([bot[k], bot[m], top[m], top[k]], "M_RedEnamel"))
    p._solid(faces)
    dk.lathe_axis(p, [(0.0, -0.002), (0.018, -0.002), (0.018, 0.003), (0.0, 0.003)], (0.0, -0.04, 0.0), Z,
                  "M_RedEnamel", segs=20)
    dk.lathe_axis(p, [(0.0, -0.004), (0.012, -0.004), (0.012, 0.004), (0.007, 0.007), (0.0, 0.007)], (0, 0, 0), Z,
                  "M_Brass", segs=16)


def build_engtel_handle(p):
    # The reply handle: a boss on the spindle, a forked arm out past the rim, a spring catch
    # along it that drops into the bezel notches, and a turned grip.
    dk.lathe_axis(p, [(0.0, -0.008), (0.036, -0.008), (0.036, 0.008), (0.028, 0.016), (0.014, 0.022), (0.0, 0.022)],
                  (0, 0, 0), Z, "M_Brass", segs=28)
    dk.hex_bolt(p, Z * 0.022, Z, 0.01, 0.006, "M_Steel")
    for sx in (-1, 1):
        dk.rbox(p, (sx * 0.011, 0.13, 0.004), (0.01, 0.23, 0.014), "M_Brass", bevel=0.003)
    dk.rbox(p, (0.0, 0.245, 0.004), (0.034, 0.02, 0.016), "M_Brass", bevel=0.004)
    dk.rbox(p, (0.0, 0.17, 0.006), (0.012, 0.03, 0.004), "M_Ink", bevel=0.001)          # pointer index
    # Spring catch: a rod between the fork with a thumb trigger under the grip.
    kit.Part.cyl(p, (0.0, 0.07, 0.006), (0.0, 0.24, 0.006), 0.0035, "M_Steel", segs=6)
    dk.rbox(p, (0.0, 0.226, 0.012), (0.012, 0.008, 0.006), "M_Steel", bevel=0.002)      # latch tooth at the rim
    dk.rbox(p, (0.0, 0.262, 0.022), (0.016, 0.014, 0.012), "M_Steel", bevel=0.003)      # thumb trigger
    dk.lathe_axis(p, [(0.0, 0.0), (0.017, 0.0), (0.02, 0.012), (0.018, 0.03), (0.022, 0.06), (0.024, 0.085),
                      (0.018, 0.098), (0.0, 0.1)], (0.0, 0.255, 0.004), Z, "M_WoodDark", segs=20)
    dk.lathe_axis(p, [(0.0, 0.0), (0.022, 0.0), (0.022, 0.006), (0.0, 0.006)], (0.0, 0.255, 0.004 + 0.1), Z, "M_Brass",
                  segs=20)


# --- Ship's wheel (helm and elevator) ------------------------------------------------------------
WH_R = 0.4


def _spoke(p, a, b, w0, w1, t0, t1, mat):
    """A cast spoke from a to b in the wheel's plane (normal Z): a tapered I-section, `w` wide in
    the plane and `t` deep along Z, its web thinner than its flanges."""
    a, b = Vector(a), Vector(b)
    d = (b - a)
    L = d.length
    u = d / L
    side = Z.cross(u)
    n = 6
    for k in range(n):
        f0, f1 = k / n, (k + 1) / n
        q = a + d * ((f0 + f1) * 0.5)
        w = w0 + (w1 - w0) * (f0 + f1) * 0.5
        t = t0 + (t1 - t0) * (f0 + f1) * 0.5
        rot = Matrix((side, u, Z)).transposed()
        # Web, and the two edge flanges (the I lies in the wheel's plane).
        dk.rbox(p, q, (w * 0.35, L / n + 0.002, t), mat, bevel=0.002, rot=rot)
        for sg in (-1.0, 1.0):
            dk.rbox(p, q + side * (sg * w * 0.42), (w * 0.18, L / n + 0.002, t * 1.35), mat, bevel=0.002, rot=rot)


def build_wheel(p):
    """The helm and elevator wheel (art-polish-list.md item 11; refs/detail-sub-control-panel.webp
    for the density): a cast aluminium spider of six I-section spokes and a stiffening ring, a
    wooden rim in eight felloes on an aluminium channel with brass joint bands and finger
    scallops, six turned grips through the rim on the spokes (the top one brass-capped, with a
    Turk's head so you can feel it in the dark), a spinner knob for fast turns, and a cast hub
    with a riveted flange, a brass cap, a castle nut and split pin."""
    R = WH_R
    # Rim: the aluminium channel inside, the wooden rim on it, joint bands, finger scallops.
    dk.torus(p, (0, 0, 0), Z, R - 0.022, 0.012, "M_Alu", segs=72, rsegs=8)
    dk.torus(p, (0, 0, 0), Z, R, 0.026, "M_WoodDark", segs=96, rsegs=14)
    for i in range(8):
        t = math.tau * (i + 0.5) / 8 + math.pi / 2
        d = Vector((math.cos(t), math.sin(t), 0.0))
        tang = Z.cross(d)
        dk.torus(p, d * R, tang, 0.028, 0.0035, "M_Brass", segs=16, rsegs=4)
        for k in (-1, 1):
            q = d * R + tang * (k * 0.012)
            dk.dome_rivet(p, q + Z * 0.027, Z, 0.0035, "M_Brass")
    for i in range(48):
        t = math.tau * i / 48
        d = Vector((math.cos(t), math.sin(t), 0.0))
        dk.lathe_axis(p, [(0.0, 0.0), (0.008, 0.0), (0.006, 0.006), (0.0, 0.008)], d * (R - 0.024), -d, "M_WoodDark", segs=6)
    # Spider: six spokes, a stiffening ring at mid radius, and fillets into the hub.
    RS = 0.2
    dk.torus(p, (0, 0, 0), Z, RS, 0.011, "M_Alu", segs=48, rsegs=8)
    for i in range(6):
        t = math.tau * i / 6 + math.pi / 2
        d = Vector((math.cos(t), math.sin(t), 0.0))
        _spoke(p, d * 0.07, d * (R - 0.03), 0.05, 0.03, 0.032, 0.022, "M_Alu")
        # Where the spoke meets the rim channel: a riveted clevis.
        dk.rbox(p, d * (R - 0.04), (0.04, 0.03, 0.03), "M_Alu", bevel=0.004,
                rot=Matrix((Z.cross(d), d, Z)).transposed())
        for zz in (-1.0, 1.0):
            dk.dome_rivet(p, d * (R - 0.04) + Z * (zz * 0.015), Z * zz, 0.004, "M_Steel")
        # Gussets either side of the spoke at the stiffening ring.
        side = Z.cross(d)
        for sg in (-1.0, 1.0):
            dk.rbox(p, d * RS + side * (sg * 0.03), (0.035, 0.018, 0.006), "M_Alu", bevel=0.002,
                    rot=Matrix((side, d, Z)).transposed())
        # Turned grip through the rim on the spoke's line.
        mat = "M_Brass" if i == 0 else "M_WoodDark"
        base = d * (R + 0.02)
        dk.lathe_axis(p, [(0.0, 0.0), (0.018, 0.0), (0.018, 0.01), (0.013, 0.018), (0.016, 0.03), (0.021, 0.055),
                          (0.022, 0.075), (0.019, 0.095), (0.013, 0.108), (0.0, 0.112)], base, d, mat, segs=18)
        dk.torus(p, base + d * 0.006, d, 0.019, 0.004, "M_Brass", segs=14, rsegs=4)
        if i == 0:
            # The king spoke: a Turk's head knot below the brass cap.
            for k in range(3):
                dk.torus(p, base + d * (0.04 + k * 0.012), d, 0.0215, 0.0045, "M_Rope", segs=16, rsegs=5)
    # Spinner knob on the rim face between two spokes, on a riveted bracket.
    t = math.tau * 0.5 / 6 + math.pi / 2
    d = Vector((math.cos(t), math.sin(t), 0.0))
    sb = d * (R - 0.01) + Z * 0.03
    dk.rbox(p, sb - Z * 0.008, (0.05, 0.04, 0.01), "M_Alu", bevel=0.003, rot=Matrix((Z.cross(d), d, Z)).transposed())
    p.cyl(sb, sb + Z * 0.03, 0.006, "M_Steel", segs=8)
    dk.lathe_axis(p, [(0.0, 0.0), (0.014, 0.0), (0.016, 0.01), (0.018, 0.04), (0.015, 0.06), (0.008, 0.068), (0.0, 0.07)],
                  sb + Z * 0.03, Z, "M_WoodDark", segs=16)
    # Hub: a cast boss with a flange riveted to the spider, a brass cap and a castle nut.
    dk.lathe_axis(p, [(0.0, -0.08), (0.045, -0.08), (0.06, -0.065), (0.072, -0.03), (0.08, -0.02), (0.08, 0.02),
                      (0.068, 0.03), (0.055, 0.045), (0.0, 0.045)], (0, 0, 0), Z, "M_Alu", segs=36)
    dk.disc_ring(p, Z * 0.0, Z, 0.05, 0.095, 0.01, "M_Alu", segs=36)
    dk.bolt_ring(p, Z * 0.005, Z, 0.085, 12, 0.005, 0.004, "M_Steel", rivets=True)
    dk.lathe_axis(p, [(0.0, 0.045), (0.052, 0.045), (0.054, 0.05), (0.05, 0.062), (0.035, 0.07), (0.0, 0.072)], (0, 0, 0), Z,
                  "M_Brass", segs=36)
    dk.bolt_ring(p, Z * 0.06, Z, 0.043, 6, 0.0045, 0.004, "M_Steel")
    dk.lathe_axis(p, [(0.0, 0.07), (0.02, 0.07), (0.02, 0.09), (0.0, 0.09)], (0, 0, 0), Z, "M_Steel", segs=6)
    for k in range(3):
        a = math.tau * k / 6
        dk.rbox(p, Z * 0.088 + Vector((math.cos(a), math.sin(a), 0.0)) * 0.0, (0.044, 0.006, 0.006), "M_Ink", bevel=0.0,
                rot=Matrix.Rotation(a, 3, "Z"))
    dk.torus(p, Z * 0.094, X, 0.008, 0.0018, "M_Steel", segs=10, rsegs=4)   # split pin eye
    p.cyl(Vector((-0.03, 0.0, 0.088)), Vector((0.03, 0.0, 0.088)), 0.0018, "M_Steel", segs=4)


# --- Round gauge ----------------------------------------------------------------------------------
GA_R = 0.09


def build_gauge_body(p):
    # Case, a knurled bezel and a face with a 270-degree scale (Gauge.SWEEP); the caption stays a
    # Godot TextMesh, below the centre where the scale leaves room.
    dk.lathe_axis(p, [(0.0, -0.022), (0.08, -0.022), (0.086, -0.016), (0.086, 0.01), (0.0, 0.01)], (0, 0, 0), Z,
                  "M_Brass", segs=40)
    dk.lathe_axis(p, [(0.077, 0.008), (GA_R, 0.008), (GA_R, 0.022), (0.087, 0.027), (0.081, 0.029), (0.077, 0.026)],
                  (0, 0, 0), Z, "M_Brass", segs=48, closed=True)
    for i in range(36):
        t = math.tau * i / 36
        d = Vector((math.cos(t), math.sin(t), 0.0))
        kit.Part.cyl(p, d * GA_R + Z * 0.01, d * GA_R + Z * 0.021, 0.0025, "M_Brass", segs=4)
    dk.disc_ring(p, Z * 0.017, Z, 0.0, 0.079, 0.007, "M_DialFace", segs=40)
    face = Z * 0.017
    sweep = math.radians(270.0)
    dk.ticks(p, face, Z, 0.064, 0.074, 31, -sweep * 0.5, sweep * 0.5, 0.0012, "M_Ink", thick=0.0006,
             major_every=5, major_in=0.058)
    dk.disc_ring(p, face + Z * 0.0006, Z, 0.0735, 0.0755, 0.0006, "M_Ink", segs=40)
    # Red limit sector at the top of the scale.
    sector(p, face, Z, 0.066, 0.073, sweep * 0.5 - 0.35, sweep * 0.5, "M_RedEnamel", thick=0.0005, segs=6)
    for k, t in enumerate((-sweep * 0.5, -sweep * 0.25, 0.0, sweep * 0.25, sweep * 0.5)):
        d = dk.dial_dir(Z, t)
        dk.text(p, str(k * 25), face + Z * 0.0006 + d * 0.048, X, Y, 0.0095, "M_Ink", depth=0.0005)
    # Mounting lugs.
    for t in (0.0, math.tau / 3, 2 * math.tau / 3):
        d = Vector((math.cos(t + 0.5), math.sin(t + 0.5), 0.0))
        dk.rbox(p, d * 0.092 - Z * 0.016, (0.03, 0.03, 0.006), "M_Brass", bevel=0.003,
                rot=Matrix((Vector((-d.y, d.x, 0)), d, Z)).transposed())


def build_gauge_needle(p):
    pts = [(-0.0025, -0.016), (0.0025, -0.016), (0.0012, 0.05), (0.0, 0.066), (-0.0012, 0.05)]
    bot = [p.bm.verts.new(kit.g2b((x, y, -0.0006))) for x, y in pts]
    top = [p.bm.verts.new(kit.g2b((x, y, 0.0006))) for x, y in pts]
    faces = [p.face(list(reversed(bot)), "M_Ink"), p.face(top, "M_Ink")]
    for k in range(len(pts)):
        m = (k + 1) % len(pts)
        faces.append(p.face([bot[k], bot[m], top[m], top[k]], "M_Ink"))
    p._solid(faces)
    dk.lathe_axis(p, [(0.0, -0.001), (0.007, -0.001), (0.007, 0.002), (0.004, 0.004), (0.0, 0.004)], (0, 0, 0), Z,
                  "M_Brass", segs=14)


# --- Panels -----------------------------------------------------------------------------------------
def panel_with_frame(p, centre, w, h, plate_text=None, plate_y=None):
    """A cast panel: an enamelled plate in a moulded frame, bolted at the corners."""
    c = Vector(centre)
    dk.rbox(p, c, (w, h, 0.035), "M_BlackEnamel", bevel=0.006)
    t = 0.032
    zf = c.z + 0.0175
    for (x, y, sw, sh) in ((0.0, h * 0.5 - t * 0.5, w, t), (0.0, -h * 0.5 + t * 0.5, w, t),
                           (w * 0.5 - t * 0.5, 0.0, t, h - 2 * t), (-w * 0.5 + t * 0.5, 0.0, t, h - 2 * t)):
        dk.rbox(p, (c.x + x, c.y + y, zf + 0.006), (sw, sh, 0.014), "M_Gunmetal", bevel=0.004)
    for sx in (-1, 1):
        for sy in (-1, 1):
            dk.hex_bolt(p, (c.x + sx * (w * 0.5 - t * 0.5), c.y + sy * (h * 0.5 - t * 0.5), zf + 0.013), Z, 0.008,
                        0.006, "M_Brass")
    if plate_text:
        py = plate_y if plate_y is not None else c.y + h * 0.5 - t - 0.03
        dk.rbox(p, (c.x, py, zf + 0.002), (0.05 + 0.022 * len(plate_text), 0.04, 0.004), "M_Brass", bevel=0.002)
        for sx in (-1, 1):
            dk.dome_rivet(p, (c.x + sx * (0.014 + 0.011 * len(plate_text)), py, zf + 0.004), Z, 0.004, "M_Brass")
        dk.text(p, plate_text, (c.x, py, zf + 0.004), X, Y, 0.024, "M_Ink", depth=0.0008)


def pedestal(p, x, z, top_y, w=0.13, d=0.09):
    """A cast pedestal: a bolted foot, a panelled post and a cap."""
    dk.rbox(p, (x, 0.012, z), (w + 0.12, 0.024, d + 0.12), "M_Gunmetal", bevel=0.008)
    for sx in (-1, 1):
        for sz in (-1, 1):
            dk.hex_bolt(p, (x + sx * (w * 0.5 + 0.035), 0.024, z + sz * (d * 0.5 + 0.035)), Y, 0.01, 0.008, "M_Steel")
    dk.rbox(p, (x, 0.05, z), (w + 0.05, 0.05, d + 0.05), "M_Gunmetal", bevel=0.012)
    dk.rbox(p, (x, (0.07 + top_y) * 0.5, z), (w, top_y - 0.07, d), "M_Gunmetal", bevel=0.01)
    # Recessed panel down the front.
    dk.rbox(p, (x, (0.14 + top_y - 0.08) * 0.5, z + d * 0.5 + 0.002), (w - 0.04, top_y - 0.26, 0.006), "M_BlackEnamel",
            bevel=0.002)


def build_gasvalve_body(p):
    pedestal(p, 0.0, -0.14, 1.19)
    panel_with_frame(p, (0.0, 1.45, -0.125), 0.9, 0.55, "GAS VALVES", plate_y=1.665)
    # Bosses behind each gauge (the Gauge nodes sit at z -0.08).
    for x, y in ((-0.32, 1.52), (-0.11, 1.52), (0.11, 1.52), (0.32, 1.52), (0.32, 1.28)):
        dk.disc_ring(p, (x, y, -0.1), Z, 0.0, 0.1, 0.006, "M_Gunmetal", segs=40)
    # Lever quadrant: two notched plates either side of the lever, on a bracket off the pedestal.
    swing = math.radians(70.0)
    piv = Vector((0.0, 1.0, -0.06))
    dk.rbox(p, (0.0, 1.0, -0.075), (0.1, 0.07, 0.03), "M_Gunmetal", bevel=0.008)
    for sx in (-1, 1):
        x = sx * 0.024
        pts = []
        for i in range(17):
            a = -0.12 + (swing + 0.24) * i / 16
            pts.append((math.sin(a) * 0.27, math.cos(a) * 0.27))
        for i in range(17):
            a = swing + 0.12 - (swing + 0.24) * i / 16
            pts.append((math.sin(a) * 0.2, math.cos(a) * 0.2))
        pts.append((0.0, 0.03))
        a_ = [p.bm.verts.new(kit.g2b((x - 0.004, piv.y + yy, piv.z + zz))) for zz, yy in pts]
        b_ = [p.bm.verts.new(kit.g2b((x + 0.004, piv.y + yy, piv.z + zz))) for zz, yy in pts]
        faces = [p.face(a_, "M_Gunmetal"), p.face(list(reversed(b_)), "M_Gunmetal")]
        for k in range(len(pts)):
            m = (k + 1) % len(pts)
            faces.append(p.face([a_[k], a_[m], b_[m], b_[k]], "M_Gunmetal"))
        p._solid(faces)
        # Notches: small teeth on the outer edge, one per detent.
        for i in range(8):
            a = swing * i / 7
            q = piv + Vector((0.0, math.cos(a), math.sin(a))) * 0.275
            dk.rbox(p, (x, q.y, q.z), (0.008, 0.012, 0.012), "M_Steel", bevel=0.002,
                    rot=Matrix.Rotation(a, 3, "X"))
    dk.text(p, "SHUT", (0.0, 1.31, -0.087), X, Y, 0.02, "M_DialFace", depth=0.0008)
    q = piv + Vector((0.0, math.cos(swing), math.sin(swing))) * 0.31
    dk.text(p, "OPEN", (0.0, q.y - 0.02, q.z + 0.02), X, Y, 0.02, "M_RedEnamel", depth=0.0008)
    kit.Part.cyl(p, piv - X * 0.04, piv + X * 0.04, 0.012, "M_Steel", segs=12)


def build_gasvalve_lever(p):
    kit.Part.cyl(p, (-0.018, 0, 0), (0.018, 0, 0), 0.03, "M_Steel", segs=20)
    dk.rbox(p, (0.0, 0.16, 0.0), (0.024, 0.28, 0.018), "M_Steel", bevel=0.004)
    # Spring latch: a rod up the arm to a squeeze grip under the knob.
    kit.Part.cyl(p, (0.0, 0.05, 0.016), (0.0, 0.27, 0.016), 0.004, "M_Steel", segs=8)
    dk.rbox(p, (0.0, 0.275, 0.022), (0.02, 0.03, 0.012), "M_Steel", bevel=0.003)
    dk.lathe_axis(p, [(0.0, 0.0), (0.012, 0.0), (0.016, 0.01), (0.034, 0.03), (0.038, 0.045), (0.032, 0.062),
                      (0.018, 0.072), (0.0, 0.074)], (0.0, 0.29, 0.0), Y, "M_RedEnamel", segs=24)


BALLAST_N = 8


def ballast_x(i):
    return -0.36 + 0.72 * i / (BALLAST_N - 1)


def build_ballast_body(p):
    pedestal(p, 0.0, -0.14, 0.97)
    panel_with_frame(p, (0.0, 1.2, -0.125), 0.9, 0.5)
    # Header plate above the panel.
    dk.rbox(p, (0.0, 1.49, -0.11), (0.3, 0.05, 0.006), "M_Brass", bevel=0.003)
    dk.text(p, "WATER BALLAST", (0.0, 1.49, -0.106), X, Y, 0.022, "M_Ink", depth=0.0008)
    for i in range(BALLAST_N):
        x = ballast_x(i)
        # Sight glass round the level bar (BallastStation draws the water at y 1.23..1.41).
        for sx in (-1, 1):
            kit.Part.cyl(p, (x + sx * 0.032, 1.215, -0.085), (x + sx * 0.032, 1.425, -0.085), 0.005, "M_Brass", segs=8)
        for y in (1.215, 1.425):
            dk.rbox(p, (x, y, -0.088), (0.08, 0.016, 0.024), "M_Brass", bevel=0.004)
        dk.rbox(p, (x, 1.32, -0.1), (0.07, 0.21, 0.004), "M_DialFace", bevel=0.001)
        for k in range(5):
            y = 1.23 + 0.045 * k
            dk.rbox(p, (x - 0.022, y, -0.097), (0.012 if k % 2 else 0.02, 0.0015, 0.001), "M_Ink", bevel=0.0)
        # Toggle boss and guard, and the bag's number.
        dk.lathe_axis(p, [(0.0, 0.0), (0.02, 0.0), (0.02, 0.012), (0.014, 0.018), (0.0, 0.018)], (x, 1.1, -0.1), Z,
                      "M_Steel", segs=16)
        for sx in (-1, 1):
            dk.rbox(p, (x + sx * 0.028, 1.13, -0.085), (0.006, 0.08, 0.03), "M_Gunmetal", bevel=0.002)
        dk.text(p, str(i + 1), (x, 1.02, -0.106), X, Y, 0.026, "M_DialFace", depth=0.0008)
    dk.text(p, "FWD", (-0.36, 0.985, -0.106), X, Y, 0.013, "M_DialFace", depth=0.0006)
    dk.text(p, "AFT", (0.36, 0.985, -0.106), X, Y, 0.013, "M_DialFace", depth=0.0006)


def build_ballast_toggle(p):
    kit.Part.cyl(p, (-0.012, 0, 0), (0.012, 0, 0), 0.012, "M_Steel", segs=12)
    dk.rbox(p, (0.0, 0.055, 0.0), (0.014, 0.1, 0.01), "M_Steel", bevel=0.003)
    dk.lathe_axis(p, [(0.0, 0.0), (0.01, 0.0), (0.013, 0.012), (0.012, 0.03), (0.0, 0.034)], (0.0, 0.1, 0.0), Y,
                  "M_RedEnamel", segs=14)


# --- Bomb release panel --------------------------------------------------------------------------
# Keep in step with BombReleaseStation: the panel face at z -0.1, lamps at the positions below
# (z -0.085), the door lever's pivot, the release button and the mode selector's pivot.
BR_LEVER = Vector((0.28, 1.25, -0.08))
BR_BUTTON = Vector((0.28, 1.06, -0.08))
BR_SELECT = Vector((-0.21, 1.32, -0.09))
BR_MODES = (("SINGLE", 0.6), ("STICK", 0.0), ("SALVO", -0.6))


def br_lamp_pos(rack, col, row):
    return (-0.33 + 0.1 * rack + 0.03 * col + (0.08 if rack >= 2 else 0.0), 1.1 + 0.05 * row)


def build_bombrelease_body(p):
    pedestal(p, 0.0, -0.14, 0.95)
    panel_with_frame(p, (0.0, 1.2, -0.125), 0.84, 0.54, "BOMB RELEASE", plate_y=1.415)
    zf = -0.1075
    # The rack diagram: an enamelled plate with a frame round each rack's lamps, rack numbers
    # under them and PORT / STBD over them, the keel catwalk drawn down the middle.
    dk.rbox(p, (-0.13, 1.155, zf + 0.001), (0.47, 0.2, 0.002), "M_DialFace", bevel=0.0)
    for rack in range(4):
        x0, _ = br_lamp_pos(rack, 0, 0)
        x1, _ = br_lamp_pos(rack, 1, 0)
        cx = (x0 + x1) * 0.5
        for (dx, dy, w, h) in ((0.0, 0.065, 0.075, 0.003), (0.0, 0.205, 0.075, 0.003), (-0.036, 0.135, 0.003, 0.14),
                               (0.036, 0.135, 0.003, 0.14)):
            dk.rbox(p, (cx + dx, 1.1 - 0.075 + dy, zf + 0.0025), (w, h, 0.001), "M_Ink", bevel=0.0)
        dk.text(p, str(rack + 1), (cx, 1.068, zf + 0.0025), X, Y, 0.014, "M_Ink", depth=0.0005)
    dk.rbox(p, (-0.13 + 0.0, 1.155, zf + 0.0025), (0.04, 0.18, 0.001), "M_Gunmetal", bevel=0.0)
    dk.text(p, "PORT", (-0.25, 1.24, zf + 0.0025), X, Y, 0.013, "M_Ink", depth=0.0005)
    dk.text(p, "STBD", (-0.0, 1.24, zf + 0.0025), X, Y, 0.013, "M_Ink", depth=0.0005)
    # A bezel round every lamp.
    for rack in range(4):
        for col in range(2):
            for row in range(3):
                x, y = br_lamp_pos(rack, col, row)
                dk.rbox(p, (x, y, zf + 0.006), (0.03, 0.038, 0.008), "M_Brass", bevel=0.002)
    # Mode selector: a dial plate with the three settings round it (the knob is its own part).
    dk.disc_ring(p, (BR_SELECT.x, BR_SELECT.y, zf + 0.002), Z, 0.0, 0.048, 0.003, "M_Gunmetal", segs=32)
    for name, a in BR_MODES:
        d = Vector((-math.sin(a), math.cos(a), 0.0))
        q = Vector((BR_SELECT.x, BR_SELECT.y, zf + 0.001)) + d * 0.066
        dk.text(p, name, q, X, Y, 0.011, "M_DialFace", depth=0.0005)
        dk.rbox(p, Vector((BR_SELECT.x, BR_SELECT.y, zf + 0.005)) + d * 0.042, (0.003, 0.01, 0.002), "M_DialFace",
                bevel=0.0, rot=Matrix.Rotation(a, 3, "Z"))
    dk.text(p, "MODE", (BR_SELECT.x, BR_SELECT.y - 0.065, zf + 0.001), X, Y, 0.011, "M_DialFace", depth=0.0005)
    # Two guarded switches and a dimmer on the left: the panel's master and the lamp test.
    for k, (y, name) in enumerate(((1.02, "MASTER"), (0.95, "LAMP TEST"))):
        x = -0.34
        dk.lathe_axis(p, [(0.0, 0.0), (0.012, 0.0), (0.012, 0.006), (0.008, 0.008), (0.0, 0.008)], (x, y, zf), Z, "M_Steel",
                      segs=12)
        kit.Part.cyl(p, (x, y, zf + 0.006), (x, y + 0.014, zf + 0.026), 0.0028, "M_Steel", segs=6)
        dk.lathe_axis(p, [(0.0, -0.002), (0.0045, 0.0), (0.0045, 0.006), (0.0, 0.008)], (x, y + 0.014, zf + 0.026),
                      (0.0, 0.5, 0.86), "M_Steel", segs=8)
        for sx in (-1, 1):
            dk.rbox(p, (x + sx * 0.02, y, zf + 0.015), (0.005, 0.03, 0.03), "M_RedEnamel" if k == 0 else "M_Gunmetal",
                    bevel=0.002)
        dk.text(p, name, (x + 0.075, y, zf + 0.001), X, Y, 0.011, "M_DialFace", depth=0.0005)
    dk.knob(p, (-0.34, 1.3, zf), Z, 0.016, "M_Bakelite", skirt_mat="M_Alu")
    dk.text(p, "DIM", (-0.34, 1.34, zf + 0.001), X, Y, 0.011, "M_DialFace", depth=0.0005)
    # Door lever quadrant: notched plates either side of the lever, SHUT towards you, OPEN away.
    piv = BR_LEVER
    for sx in (-1, 1):
        x = piv.x + sx * 0.022
        pts = []
        for i in range(13):
            a = -0.75 + 1.5 * i / 12
            pts.append((math.sin(a) * 0.11, math.cos(a) * 0.11))
        for i in range(13):
            a = 0.75 - 1.5 * i / 12
            pts.append((math.sin(a) * 0.065, math.cos(a) * 0.065))
        a_ = [p.bm.verts.new(kit.g2b((x - 0.003, piv.y + yy, piv.z + zz))) for zz, yy in pts]
        b_ = [p.bm.verts.new(kit.g2b((x + 0.003, piv.y + yy, piv.z + zz))) for zz, yy in pts]
        faces = [p.face(a_, "M_Gunmetal"), p.face(list(reversed(b_)), "M_Gunmetal")]
        for k in range(len(pts)):
            m = (k + 1) % len(pts)
            faces.append(p.face([a_[k], a_[m], b_[m], b_[k]], "M_Gunmetal"))
        p._solid(faces)
        for a in (0.6, -0.6):
            q = piv + Vector((0.0, math.cos(a), math.sin(a))) * 0.112
            dk.rbox(p, (x, q.y, q.z), (0.007, 0.012, 0.012), "M_Steel", bevel=0.002, rot=Matrix.Rotation(a, 3, "X"))
    kit.Part.cyl(p, piv - X * 0.032, piv + X * 0.032, 0.01, "M_Steel", segs=12)
    dk.rbox(p, (piv.x, piv.y, zf + 0.01), (0.07, 0.07, 0.02), "M_Gunmetal", bevel=0.006)
    # Labels in a column left of the quadrant, where the plates don't hide them.
    dk.text(p, "DOORS", (piv.x - 0.1, piv.y + 0.08, zf + 0.001), X, Y, 0.013, "M_DialFace", depth=0.0005)
    dk.text(p, "SHUT", (piv.x - 0.1, piv.y + 0.04, zf + 0.001), X, Y, 0.011, "M_DialFace", depth=0.0005)
    dk.text(p, "pull", (piv.x - 0.1, piv.y + 0.015, zf + 0.001), X, Y, 0.008, "M_DialFace", depth=0.0004)
    dk.text(p, "OPEN", (piv.x - 0.1, piv.y - 0.02, zf + 0.001), X, Y, 0.011, "M_RedEnamel", depth=0.0005)
    dk.text(p, "push", (piv.x - 0.1, piv.y - 0.045, zf + 0.001), X, Y, 0.008, "M_RedEnamel", depth=0.0004)
    # Release button: a red mushroom head in a guard ring, its hinged cover flipped up.
    b = BR_BUTTON
    dk.lathe_axis(p, [(0.0, 0.0), (0.05, 0.0), (0.05, 0.008), (0.044, 0.012), (0.0, 0.012)], (b.x, b.y, zf), Z, "M_Gunmetal",
                  segs=24)
    dk.torus(p, (b.x, b.y, zf + 0.03), Z, 0.044, 0.005, "M_Steel", segs=24, rsegs=5)
    for k in range(3):
        a = math.tau * k / 3 + 0.5
        q = Vector((b.x + math.cos(a) * 0.044, b.y + math.sin(a) * 0.044, 0.0))
        kit.Part.cyl(p, (q.x, q.y, zf + 0.01), (q.x, q.y, zf + 0.03), 0.003, "M_Steel", segs=6)
    dk.lathe_axis(p, [(0.0, 0.0), (0.018, 0.0), (0.018, 0.014), (0.0, 0.014)], (b.x, b.y, zf + 0.012), Z, "M_Steel", segs=16)
    dk.lathe_axis(p, [(0.0, 0.0), (0.034, 0.0), (0.036, 0.008), (0.032, 0.016), (0.02, 0.021), (0.0, 0.022)],
                  (b.x, b.y, zf + 0.026), Z, "M_RedEnamel", segs=24)
    hinge = Vector((b.x, b.y + 0.05, zf + 0.04))
    kit.Part.cyl(p, hinge - X * 0.03, hinge + X * 0.03, 0.004, "M_Steel", segs=8)
    for sx in (-1, 1):
        dk.rbox(p, hinge + X * sx * 0.022 - Z * 0.02, (0.01, 0.014, 0.04), "M_Steel", bevel=0.002)
    dk.rbox(p, hinge + Vector((0.0, 0.03, 0.006)), (0.05, 0.055, 0.003), "M_RedEnamel", bevel=0.003,
            rot=Matrix.Rotation(-0.25, 3, "X"))
    dk.text(p, "RELEASE", (b.x, b.y - 0.07, zf + 0.001), X, Y, 0.013, "M_DialFace", depth=0.0005)
    # A brass instruction plate under the lamps.
    dk.rbox(p, (-0.13, 1.005, zf + 0.002), (0.18, 0.07, 0.003), "M_Brass", bevel=0.001)
    for k, line in enumerate(("DOORS FULLY OPEN", "BEFORE RELEASE", "LAMP LIT = ABOARD")):
        dk.text(p, line, (-0.13, 1.025 - k * 0.02, zf + 0.0035), X, Y, 0.0105, "M_Ink", depth=0.0004)
    for sx in (-1, 1):
        dk.dome_rivet(p, (-0.13 + sx * 0.082, 1.005, zf + 0.0035), Z, 0.003, "M_Brass")
    # Cable gland under the panel and the armoured cable down the pedestal into the floor.
    dk.lathe_axis(p, [(0.0, 0.0), (0.025, 0.0), (0.025, 0.02), (0.018, 0.035), (0.0, 0.035)], (0.1, 0.93, -0.125), -Y,
                  "M_Brass", segs=12)
    dk.bent_tube(p, [(0.1, 0.9, -0.125), (0.1, 0.6, -0.13), (0.09, 0.08, -0.13), (0.09, 0.02, -0.25)], 0.012, "M_Steel",
                 bend=0.06, segs=6)
    # A handset on a hook on the pedestal's side: the line to the bomb aimer.
    hk = Vector((-0.085, 0.75, -0.14))
    dk.rbox(p, hk, (0.02, 0.06, 0.04), "M_Gunmetal", bevel=0.004)
    dk.bent_tube(p, [hk + Vector((-0.02, -0.12, 0.0)), hk + Vector((-0.035, -0.06, 0.0)), hk + Vector((-0.035, 0.06, 0.0)),
                     hk + Vector((-0.02, 0.12, 0.0))], 0.012, "M_Bakelite", bend=0.025, segs=6)
    for e in (-1, 1):
        dk.lathe_axis(p, [(0.0, 0.0), (0.022, 0.0), (0.026, 0.02), (0.0, 0.024)], hk + Vector((-0.02, e * 0.13, 0.0)),
                      Vector((1.0, 0.0, 0.0)), "M_Bakelite", segs=12)
    dk.bent_tube(p, [hk + Vector((-0.02, -0.15, 0.0)), hk + Vector((-0.03, -0.3, 0.03)), hk + Vector((0.0, -0.45, 0.02)),
                     hk + Vector((0.02, -0.6, 0.0))], 0.004, "M_BlackEnamel", bend=0.04, segs=4)


def build_bombrelease_lever(p):
    kit.Part.cyl(p, (-0.016, 0, 0), (0.016, 0, 0), 0.022, "M_Steel", segs=16)
    dk.rbox(p, (0.0, 0.09, 0.0), (0.018, 0.17, 0.014), "M_Steel", bevel=0.003)
    kit.Part.cyl(p, (0.0, 0.03, 0.012), (0.0, 0.15, 0.012), 0.003, "M_Steel", segs=6)
    dk.rbox(p, (0.0, 0.155, 0.016), (0.016, 0.022, 0.01), "M_Steel", bevel=0.002)
    dk.lathe_axis(p, [(0.0, 0.0), (0.01, 0.0), (0.013, 0.01), (0.026, 0.025), (0.028, 0.04), (0.022, 0.052),
                      (0.012, 0.058), (0.0, 0.06)], (0.0, 0.17, 0.0), Y, "M_RedEnamel", segs=20)


def build_bombrelease_selector(p):
    dk.knob(p, (0.0, 0.0, 0.0), Z, 0.022, "M_Bakelite", skirt_mat="M_Alu")
    dk.rbox(p, (0.0, 0.03, 0.006), (0.006, 0.03, 0.004), "M_DialFace", bevel=0.001)


# --- Bombsight ----------------------------------------------------------------------------------------
def build_bombsight_body(p):
    """The bomb aimer's sight on its column: a floor collar where the sighting tube goes down
    through the catwalk, the column, a gimballed head with the eyepiece towards the user (+z),
    knurled drums for range and drift, a spirit level, a stopwatch clamped on, a maker's plate."""
    G, B = "M_Gunmetal", "M_Brass"
    # Floor collar and the tube down through it.
    dk.lathe_axis(p, [(0.0, 0.0), (0.12, 0.0), (0.12, 0.012), (0.08, 0.02), (0.07, 0.03), (0.0, 0.03)], (0.0, 0.0, -0.05), Y,
                  G, segs=28)
    dk.bolt_ring(p, (0.0, 0.012, -0.05), Y, 0.1, 6, 0.008, 0.006, "M_Steel")
    kit.Part.cyl(p, (0.0, -0.6, -0.05), (0.0, 0.85, -0.05), 0.06, "M_Steel", segs=20)
    for y in (0.2, 0.5, 0.8):
        dk.torus(p, (0.0, y, -0.05), Y, 0.062, 0.006, B, segs=24, rsegs=4)
    # Column beside the tube with a clamp band round both.
    dk.rbox(p, (0.0, 0.45, -0.13), (0.07, 0.9, 0.05), G, bevel=0.01)
    for y in (0.35, 0.7):
        dk.rbox(p, (0.0, y, -0.09), (0.15, 0.03, 0.12), G, bevel=0.008)
        dk.hex_bolt(p, (0.075, y, -0.09), X, 0.008, 0.006, "M_Steel")
    # Gimbal ring and the head.
    hc = Vector((0.0, 0.95, -0.05))
    dk.torus(p, hc - Y * 0.1, Y, 0.1, 0.012, G, segs=28, rsegs=6)
    for sx in (-1, 1):
        kit.Part.cyl(p, hc + Vector((sx * 0.1, -0.1, 0.0)), hc + Vector((sx * 0.12, -0.1, 0.0)), 0.016, B, segs=12)
    dk.rbox(p, hc, (0.2, 0.17, 0.26), G, bevel=0.03, segments=3)
    dk.rbox(p, hc + Y * 0.09, (0.14, 0.02, 0.18), "M_BlackEnamel", bevel=0.008)
    # Eyepiece on the user's side, with a rubber cup and a brow pad.
    ep = hc + Vector((0.0, 0.03, 0.13))
    dk.lathe_axis(p, [(0.0, 0.0), (0.03, 0.0), (0.03, 0.04), (0.026, 0.05), (0.026, 0.07), (0.0, 0.07)], ep, Z, B, segs=20)
    dk.lathe_axis(p, [(0.0, 0.07), (0.028, 0.07), (0.036, 0.09), (0.034, 0.1), (0.022, 0.095), (0.0, 0.09)], ep, Z,
                  "M_BlackEnamel", segs=20)
    dk.rbox(p, hc + Vector((0.0, 0.1, 0.16)), (0.12, 0.03, 0.03), "M_Leather", bevel=0.012, segments=3, puff=0.004)
    # Range drum on the right, drift knob on the left, each with a scale.
    for sx, r, name in ((1, 0.05, "RANGE"), (-1, 0.035, "DRIFT")):
        c = hc + Vector((sx * 0.1, 0.0, 0.0))
        dk.lathe_axis(p, [(0.0, 0.0), (r, 0.0), (r, 0.04), (0.0, 0.04)], c, X * sx, "M_DialFace", segs=28)
        for k in range(24):
            a = math.tau * k / 24
            q = c + X * sx * 0.02 + Vector((0.0, math.cos(a), math.sin(a))) * (r + 0.0008)
            dk.rbox(p, q, (0.012 if k % 4 else 0.02, 0.002, 0.002), "M_Ink", bevel=0.0,
                    rot=Matrix.Rotation(a, 3, "X"))
        dk.knob(p, c + X * sx * 0.04, X * sx, 0.022, "M_Bakelite", skirt_mat="M_Alu")
        dk.text(p, name, hc + Vector((sx * 0.101, -0.06, 0.0)), Z * -sx, Y, 0.012, "M_DialFace", depth=0.0005)
    # Spirit levels on top and a dimmer for the reticle lamp.
    for d in (X, Z):
        c = hc + Y * 0.105
        kit.Part.cyl(p, c - d * 0.05, c + d * 0.05, 0.009, "M_Glass", segs=10)
        dk.rbox(p, c, (0.012, 0.012, 0.012), "M_Bulb", bevel=0.005)
    dk.knob(p, hc + Vector((0.07, 0.04, 0.131)), Z, 0.01, "M_Bakelite", skirt_mat="M_Alu")
    # Stopwatch clamped to the column, facing the user.
    sw = Vector((0.0, 0.68, -0.06))
    dk.rbox(p, sw - Z * 0.02, (0.05, 0.04, 0.03), "M_Steel", bevel=0.005)
    dk.dial_gauge(p, sw, Z, 0.035, 0.0, case_mat="M_Alu", face_mat="M_DialFace", ink="M_Ink")
    dk.lathe_axis(p, [(0.0, 0.0), (0.006, 0.0), (0.006, 0.012), (0.009, 0.014), (0.009, 0.02), (0.0, 0.021)],
                  sw + Y * 0.037, Y, "M_Alu", segs=10)
    # Maker's plate.
    dk.rbox(p, hc + Vector((0.0, -0.04, 0.131)), (0.1, 0.035, 0.002), B, bevel=0.0)
    dk.text(p, "LIFT WORKS SIGHT", hc + Vector((0.0, -0.033, 0.1325)), X, Y, 0.009, "M_Ink", depth=0.0004)
    dk.text(p, "MK II  No. 214", hc + Vector((0.0, -0.048, 0.1325)), X, Y, 0.009, "M_Ink", depth=0.0004)


# --- Speaking tube -----------------------------------------------------------------------------------
def build_tube(p):
    r = 0.022
    bend_r = 0.07
    yb = 1.55 + bend_r
    dk.pipe_path(p, [(0.0, 2.1, 0.0), (0.0, yb, 0.0)], r, "M_Brass", segs=16)
    dk.torus(p, (0.0, yb, bend_r), X, bend_r, r, "M_Brass", segs=24, rsegs=16, arc=math.pi / 2, start=math.pi / 2)
    # Couplings along the pipe and a flange where it leaves the deckhead.
    for y in (1.75, 1.98):
        dk.lathe_axis(p, [(0.0, -0.012), (r + 0.008, -0.012), (r + 0.01, -0.006), (r + 0.01, 0.006), (r + 0.008, 0.012),
                          (0.0, 0.012)], (0.0, y, 0.0), Y, "M_Brass", segs=16)
    dk.lathe_axis(p, [(0.0, 0.0), (0.06, 0.0), (0.06, 0.008), (r + 0.006, 0.02), (0.0, 0.02)], (0.0, 2.1, 0.0),
                  -Y, "M_Brass", segs=24)
    # Mouthpiece: a flared horn with a rolled lip.
    hz = bend_r
    dk.lathe_axis(p, [(0.0, 0.0), (r, 0.0), (r + 0.004, 0.03), (0.034, 0.07), (0.05, 0.1), (0.075, 0.125),
                      (0.088, 0.135), (0.0, 0.135)], (0.0, 1.55, hz), Z, "M_Brass", segs=32)
    dk.torus(p, (0.0, 1.55, hz + 0.135), Z, 0.088, 0.006, "M_Brass", segs=40, rsegs=8)
    dk.disc_ring(p, (0.0, 1.55, hz + 0.128), Z, 0.0, 0.08, 0.002, "M_BlackEnamel", segs=32)
    # Whistle stopper hanging from the lip on a chain.
    for k in range(5):
        y = 1.55 - 0.088 - 0.016 * k
        dk.torus(p, (0.0, y, hz + 0.135), X if k % 2 else Y, 0.006, 0.0016, "M_Brass", segs=10, rsegs=5)
    dk.lathe_axis(p, [(0.0, 0.0), (0.014, 0.0), (0.02, 0.02), (0.016, 0.03), (0.006, 0.034), (0.006, 0.045),
                      (0.0, 0.045)], (0.0, 1.55 - 0.088 - 0.095, hz + 0.135), Y, "M_Brass", segs=16)


# --- Ship's telephone board (comms desk) -------------------------------------------------------------
def build_comms_body(p):
    # A walnut-cased board on the comms desk: a row of line keys with jewel lamps, a selector
    # dial, a speaker grille, the handset on its cradle and a magneto crank at the side.
    c = Vector((0.0, 1.2, -0.29))
    dk.rbox(p, c, (0.56, 0.34, 0.09), "M_WoodDark", bevel=0.012)
    dk.rbox(p, c + Z * 0.046, (0.5, 0.28, 0.006), "M_BlackEnamel", bevel=0.003)
    zf = c.z + 0.05
    dk.rbox(p, (0.0, c.y + 0.115, zf + 0.002), (0.26, 0.032, 0.004), "M_Brass", bevel=0.002)
    dk.text(p, "SHIP'S TELEPHONE", (0.0, c.y + 0.115, zf + 0.004), X, Y, 0.016, "M_Ink", depth=0.0007)
    lines = ["BRIDGE", "KEEL", "ENG 1", "ENG 2", "ENG 3", "ENG 4", "GUNS", "BAY"]
    for i, name in enumerate(lines):
        x = -0.205 + 0.0586 * i
        lamp = "M_LampGreen" if i in (0, 1) else "M_LampRed"
        dk.lathe_axis(p, [(0.0, 0.0), (0.011, 0.0), (0.011, 0.004), (0.0, 0.004)], (x, c.y + 0.06, zf), Z, "M_Brass", segs=16)
        dk.lathe_axis(p, [(0.0, 0.0), (0.008, 0.0), (0.008, 0.004), (0.005, 0.01), (0.0, 0.011)],
                      (x, c.y + 0.06, zf + 0.004), Z, lamp, segs=12)
        dk.lathe_axis(p, [(0.0, 0.0), (0.009, 0.0), (0.009, 0.006), (0.0, 0.006)], (x, c.y + 0.01, zf), Z, "M_Steel", segs=12)
        rot = Matrix.Rotation(-0.35 if i % 3 else 0.35, 3, "X")
        dk.rbox(p, Vector((x, c.y + 0.01, zf + 0.006)) + rot @ Vector((0.0, 0.0, 0.016)), (0.006, 0.006, 0.03),
                "M_Bakelite", bevel=0.002, rot=rot)
        dk.text(p, name, (x, c.y - 0.022, zf + 0.0005), X, Y, 0.0095, "M_DialFace", depth=0.0005)
    # Speaker grille and selector dial along the bottom.
    dk.rbox(p, (-0.13, c.y - 0.085, zf + 0.001), (0.16, 0.07, 0.004), "M_Brass", bevel=0.002)
    for k in range(7):
        dk.rbox(p, (-0.13, c.y - 0.11 + 0.0085 * k * 1.2, zf + 0.0035), (0.14, 0.0035, 0.002), "M_BlackEnamel", bevel=0.0)
    dk.lathe_axis(p, [(0.0, 0.0), (0.045, 0.0), (0.045, 0.006), (0.0, 0.006)], (0.09, c.y - 0.085, zf), Z, "M_DialFace",
                  segs=32)
    dk.ticks(p, Vector((0.09, c.y - 0.085, zf + 0.006)), Z, 0.032, 0.042, 9, -2.2, 2.2, 0.0015, "M_Ink", thick=0.0005)
    dk.lathe_axis(p, [(0.0, 0.0), (0.022, 0.0), (0.022, 0.012), (0.018, 0.02), (0.0, 0.022)],
                  (0.09, c.y - 0.085, zf + 0.006), Z, "M_Bakelite", segs=20)
    dk.rbox(p, (0.09, c.y - 0.085 + 0.012, zf + 0.029), (0.004, 0.02, 0.002), "M_DialFace", bevel=0.0)
    # Handset cradle on the right end and the handset on it.
    hx = 0.31
    dk.rbox(p, (hx, c.y - 0.02, c.z + 0.01), (0.06, 0.14, 0.05), "M_Bakelite", bevel=0.01)
    for y in (c.y + 0.07, c.y - 0.11):
        dk.rbox(p, (hx, y, c.z + 0.045), (0.05, 0.016, 0.04), "M_Brass", bevel=0.005)
    kit.Part.cyl(p, (hx, c.y - 0.12, c.z + 0.075), (hx, c.y + 0.08, c.z + 0.075), 0.013, "M_Bakelite", segs=14)
    dk.lathe_axis(p, [(0.0, 0.0), (0.016, 0.0), (0.03, 0.018), (0.033, 0.035), (0.0, 0.036)],
                  (hx, c.y + 0.08, c.z + 0.075), Y, "M_Bakelite", segs=20)
    dk.lathe_axis(p, [(0.0, 0.0), (0.016, 0.0), (0.03, 0.018), (0.033, 0.035), (0.0, 0.036)],
                  (hx, c.y - 0.12, c.z + 0.075), -Y, "M_Bakelite", segs=20)
    # Cord: a few loops down to the case.
    pts = []
    for k in range(40):
        t = k / 39
        a = t * math.tau * 9
        base = Vector((hx - 0.01, c.y - 0.15 - 0.08 * t, c.z + 0.07 - 0.07 * t))
        pts.append(base + Vector((math.cos(a) * 0.008, 0.0, math.sin(a) * 0.008)))
    dk.pipe_path(p, pts, 0.0025, "M_Bakelite", segs=6)
    # Magneto crank on the left end.
    kx = -0.28 - 0.01
    dk.lathe_axis(p, [(0.0, 0.0), (0.02, 0.0), (0.02, 0.012), (0.0, 0.012)], (kx, c.y - 0.03, c.z), -X, "M_Brass", segs=16)
    dk.rbox(p, (kx - 0.016, c.y - 0.075, c.z), (0.008, 0.11, 0.016), "M_Brass", bevel=0.003)
    dk.lathe_axis(p, [(0.0, 0.0), (0.01, 0.0), (0.012, 0.02), (0.01, 0.045), (0.0, 0.047)],
                  (kx - 0.02, c.y - 0.125, c.z), -X, "M_WoodDark", segs=12)


PROPS = {
    "Telegraph_body": build_telegraph_body,
    "Telegraph_handle": build_telegraph_handle,
    "Telegraph_needle": build_telegraph_needle,
    "Wheel_body": build_wheel,
    "Gauge_body": build_gauge_body,
    "Gauge_needle": build_gauge_needle,
    "GasValve_body": build_gasvalve_body,
    "GasValve_lever": build_gasvalve_lever,
    "Ballast_body": build_ballast_body,
    "Ballast_toggle": build_ballast_toggle,
    "Tube_body": build_tube,
    "Comms_body": build_comms_body,
    "BombRelease_body": build_bombrelease_body,
    "BombRelease_lever": build_bombrelease_lever,
    "BombRelease_selector": build_bombrelease_selector,
    "Bombsight_body": build_bombsight_body,
    "EngineTel_body": build_engtel_body,
    "EngineTel_order": build_engtel_order,
    "EngineTel_handle": build_engtel_handle,
}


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
    objs = {}
    for name, fn in PROPS.items():
        p = Part(name)
        fn(p)
        objs[name] = kit.finish(p, coll, mats)
    print("StationProps built:", ", ".join("%s %d" % (n, len(o.data.polygons)) for n, o in objs.items()))
    return coll


def export(coll):
    path = os.path.join(kit.repo_root(), "game", "assets", "models", "station_props.glb")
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
        kit.save_blend("station_props")
