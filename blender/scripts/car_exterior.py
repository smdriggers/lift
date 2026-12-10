"""Control-car exterior fittings (build_control_car calls build(parts)).

M7 detail pass: the things on the outside of a real control car: streamlined hangers with clevis
ends, handling rails for the ground crew, navigation lamps, drip mouldings over the cabin windows,
airspeed venturis and mushroom vents on the roof, the trailing-aerial fairlead and its weight,
a landing lamp under the bridge, an outside-air thermometer the helmsman can read through the
glass, and a builder's plate. Visual only (the grey-box keeps the collision).

Godot ship space throughout.
"""
import math

from mathutils import Matrix, Vector

import build_control_car as kit
import detail_kit as dk

X = Vector((1.0, 0.0, 0.0))
Y = Vector((0.0, 1.0, 0.0))
Z = Vector((0.0, 0.0, 1.0))


def streamlined_strut(p, a, b, chord=0.1, thick=0.04, mat="M_Alu"):
    """A faired strut from a to b with forged clevis ends and pins."""
    a, b = Vector(a), Vector(b)
    d = b - a
    L = d.length
    rot = kit.basis_along(d)
    dk.rbox(p, (a + b) * 0.5, (chord, thick, L - 0.16), mat, bevel=min(thick * 0.45, 0.018), segments=3, rot=rot)
    for end, s in ((a, 1), (b, -1)):
        dk.rbox(p, end + d.normalized() * s * 0.06, (0.06, 0.05, 0.1), "M_Steel", bevel=0.008, rot=rot)
        for ox in (-0.03, 0.03):
            dk.rbox(p, end + rot @ Vector((ox, 0.0, 0.0)), (0.008, 0.07, 0.07), "M_Steel", bevel=0.003, rot=rot)
        p.cyl(end + rot @ Vector((-0.045, 0.0, 0.0)), end + rot @ Vector((0.045, 0.0, 0.0)), 0.01, "M_Steel", segs=8)
        for sx in (-1, 1):
            dk.hex_bolt(p, end + rot @ Vector((sx * 0.045, 0.0, 0.0)), rot @ Vector((sx, 0.0, 0.0)), 0.012, 0.008, "M_Steel")


def hangers(p):
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            top = Vector((sx * kit.W * 0.9, kit.ROOF + kit.SKIN + 0.04, kit.CZ + sz * (kit.CAR_HALF_LENGTH - 0.6)))
            bot = Vector((sx * 2.4, kit.HULL_Y_CAR + 0.3, top.z + sz * 1.5))
            streamlined_strut(p, top, bot)
            # Roof shoe: a riveted doubler plate with a lug.
            dk.rbox(p, top - Y * 0.035, (0.22, 0.02, 0.22), "M_CarSkin", bevel=0.006)
            for k in range(8):
                t = math.tau * (k + 0.5) / 8
                dk.dome_rivet(p, top - Y * 0.025 + Vector((math.cos(t) * 0.09, 0.0, math.sin(t) * 0.09)), Y, 0.006,
                              "M_CarSkin")
            # Turnbuckle in the middle.
            mid = (top + bot) * 0.5
            d = (bot - top).normalized()
            dk.lathe_axis(p, [(0.0, -0.13), (0.03, -0.12), (0.04, -0.09), (0.04, 0.09), (0.03, 0.12), (0.0, 0.13)], mid, d,
                          "M_Brass", segs=12)


def handling_rails(p):
    """Ground-handling rails along the cabin sides and across the aft end, on forged stand-offs."""
    y = kit.F + 0.55
    o = kit.SKIN + 0.09
    for side in (-1.0, 1.0):
        x = side * (kit.W + o)
        z0, z1 = kit.ZP + 0.25, kit.ZR - 0.12
        pts = [(x, y, z0), (x, y, z1 - 0.05), (side * (kit.W - 0.05), y, kit.ZR + o)]
        dk.bent_tube(p, pts, 0.022, "M_Steel", bend=0.12)
        z = z0 + 0.05
        while z < z1:
            dk.bent_tube(p, [(side * (kit.W + kit.SKIN), y, z), (x, y, z)], 0.014, "M_Steel")
            dk.lathe_axis(p, [(0.0, 0.0), (0.035, 0.0), (0.035, 0.008), (0.018, 0.016), (0.0, 0.016)],
                          (side * (kit.W + kit.SKIN), y, z), Vector((side, 0.0, 0.0)), "M_Steel", segs=12)
            z += 0.75
        # Rail end cap at the front.
        dk.lathe_axis(p, [(0.0, 0.0), (0.024, 0.0), (0.024, 0.01), (0.0, 0.03)], (x, y, z0), -Z, "M_Steel", segs=12)
    # Across the aft end.
    dk.bent_tube(p, [(-kit.W + 0.05, y, kit.ZR + o), (kit.W - 0.05, y, kit.ZR + o)], 0.022, "M_Steel")
    for x in (-0.9, 0.0, 0.9):
        dk.bent_tube(p, [(x, y, kit.ZR + kit.SKIN), (x, y, kit.ZR + o)], 0.014, "M_Steel")
        dk.lathe_axis(p, [(0.0, 0.0), (0.035, 0.0), (0.035, 0.008), (0.018, 0.016), (0.0, 0.016)],
                      (x, y, kit.ZR + kit.SKIN), Z, "M_Steel", segs=12)


def nav_lights(p):
    """Red to port, green to starboard, high on the pier at the partition, with a shade aft."""
    for side, lens in ((-1.0, "M_LampRed"), (1.0, "M_LampGreen")):
        n = Vector((side, 0.0, 0.0))
        c = Vector((side * (kit.W + kit.SKIN), kit.F + 2.22, kit.ZP + 0.02))
        dk.rbox(p, c + n * 0.01, (0.02, 0.14, 0.2), "M_Brass", bevel=0.006)
        dk.lathe_axis(p, [(0.0, 0.0), (0.05, 0.0), (0.055, 0.02), (0.05, 0.07), (0.0, 0.075)], c + n * 0.02, n, "M_Brass",
                      segs=20)
        dk.lathe_axis(p, [(0.0, 0.0), (0.045, 0.0), (0.045, 0.03), (0.035, 0.05), (0.0, 0.056)], c + n * 0.06, n, lens,
                      segs=20)
        for k in range(4):
            t = math.tau * k / 4 + math.pi / 4
            q = c + n * 0.06 + Vector((0.0, math.cos(t) * 0.047, math.sin(t) * 0.047))
            dk.bent_tube(p, [q, q + n * 0.035 - (q - c - n * 0.06) * 0.25], 0.004, "M_Brass")
        # Screen aft of the lamp, so it only shows forward and to its own side.
        dk.rbox(p, c + n * 0.07 + Z * 0.075, (0.13, 0.16, 0.006), "M_Brass", bevel=0.002)


def drip_mouldings(p):
    for w0, w1 in kit.nav_windows():
        arch = kit.arch_points(w0, w1, n=14)
        for side in (-1.0, 1.0):
            x = side * (kit.W + kit.SKIN + 0.02)
            pts = [(x, y + 0.075, z) for z, y in arch]
            dk.bent_tube(p, pts, 0.011, "M_CarSkin")
            for q in (pts[0], pts[-1]):
                dk.lathe_axis(p, [(0.0, 0.0), (0.014, 0.0), (0.0, 0.02)], q, -Y, "M_CarSkin", segs=10)


def venturi(p, base, h=0.32):
    """An airspeed venturi on a faired mast: a waisted tube pointing forward."""
    base = Vector(base)
    top = base + Y * h
    dk.rbox(p, (base + top) * 0.5, (0.02, h, 0.06), "M_Steel", bevel=0.009, segments=3)
    dk.lathe_axis(p, [(0.0, 0.0), (0.04, 0.0), (0.035, 0.008), (0.0, 0.01)], base, Y, "M_Steel", segs=16)
    prof = [(0.05, -0.16), (0.055, -0.15), (0.03, -0.05), (0.022, 0.0), (0.03, 0.08), (0.04, 0.14), (0.042, 0.15),
            (0.036, 0.15), (0.034, 0.14), (0.024, 0.08), (0.016, 0.0), (0.024, -0.05), (0.045, -0.15)]
    dk.lathe_axis(p, prof, top + Y * 0.045, -Z, "M_Brass", segs=20, closed=True)
    # Pressure line down the mast into the roof.
    dk.bent_tube(p, [top + Y * 0.02 + X * 0.012, base + X * 0.012 + Z * 0.04, base + X * 0.012 + Z * 0.04 - Y * 0.02],
                 0.005, "M_Copper", bend=0.03)


def mushroom_vent(p, c):
    c = Vector(c)
    dk.lathe_axis(p, [(0.0, 0.0), (0.16, 0.0), (0.16, 0.01), (0.07, 0.02), (0.07, 0.16), (0.0, 0.16)], c, Y, "M_CarSkin",
                  segs=28)
    dk.lathe_axis(p, [(0.0, 0.18), (0.15, 0.18), (0.16, 0.2), (0.14, 0.24), (0.07, 0.27), (0.0, 0.28)], c, Y, "M_CarSkin",
                  segs=28)
    for k in range(6):
        t = math.tau * k / 6
        q = c + Vector((math.cos(t) * 0.075, 0.0, math.sin(t) * 0.075))
        p.cyl(q + Y * 0.15, q + Y * 0.19, 0.006, "M_Steel", segs=6)
    dk.bolt_ring(p, c + Y * 0.01, Y, 0.13, 8, 0.008, 0.006, "M_Steel")


def aerial_fairlead(p):
    """Under the radio room: the trailing aerial runs out through a fairlead tube, its lead fish
    drawn up in a cup; an insulated lead-in comes down the side from the roof aerial."""
    c = Vector((-0.55, kit.YB - kit.SKIN, kit.ZP + 2.3))
    dk.lathe_axis(p, [(0.0, 0.0), (0.07, 0.0), (0.07, -0.015), (0.03, -0.03), (0.028, -0.18), (0.04, -0.2),
                      (0.04, -0.22), (0.0, -0.22)], c, Y, "M_Brass", segs=20)
    dk.bolt_ring(p, c - Y * 0.012, -Y, 0.055, 6, 0.007, 0.005, "M_Steel")
    fish = c - Y * 0.24
    dk.lathe_axis(p, [(0.0, 0.0), (0.012, -0.01), (0.032, -0.06), (0.034, -0.12), (0.022, -0.2), (0.0, -0.24)], fish, Y,
                  "M_Gunmetal", segs=16)
    for k in range(3):
        t = math.tau * k / 3
        fin = fish - Y * 0.19 + Vector((math.cos(t), 0.0, math.sin(t))) * 0.03
        dk.rbox(p, fin, (0.004, 0.06, 0.04), "M_Gunmetal", bevel=0.001, rot=Matrix.Rotation(-t, 3, "Y"))
    # Roof aerial: two short masts with a wire between them and a lead-in down the port side.
    m0 = Vector((-0.9, kit.ROOF + kit.SKIN, kit.ZP + 0.6))
    m1 = Vector((-0.9, kit.ROOF + kit.SKIN, kit.ZR - 0.4))
    for m in (m0, m1):
        dk.lathe_axis(p, [(0.0, 0.0), (0.04, 0.0), (0.04, 0.01), (0.012, 0.03), (0.01, 0.4), (0.0, 0.41)], m, Y, "M_Steel",
                      segs=12)
        dk.lathe_axis(p, [(0.0, 0.38), (0.018, 0.38), (0.022, 0.4), (0.022, 0.46), (0.018, 0.48), (0.0, 0.48)], m, Y,
                      "M_DialFace", segs=12)
        for k in range(4):
            dk.torus(p, m + Y * (0.395 + 0.02 * k), Y, 0.024, 0.004, "M_DialFace", segs=12, rsegs=4)
    p.cyl(m0 + Y * 0.47, m1 + Y * 0.47, 0.003, "M_Copper", segs=5)
    lead = [m0 + Y * 0.47 + Z * 0.3, Vector((-kit.W + 0.05, kit.ROOF + kit.SKIN + 0.2, kit.ZP + 0.9)),
            Vector((-kit.W - kit.SKIN - 0.04, kit.F + 2.3, kit.ZP + 1.0))]
    dk.bent_tube(p, lead, 0.003, "M_Copper", bend=0.15)
    dk.lathe_axis(p, [(0.0, 0.0), (0.02, 0.0), (0.024, 0.02), (0.02, 0.1), (0.0, 0.11)], lead[-1], -Y, "M_DialFace", segs=12)


def landing_lamp(p):
    """A searchlight in a faired pod under the bridge belly, for night landings."""
    c = Vector((0.0, kit.YB - kit.SKIN - 0.13, kit.ZF + 1.35))
    dk.rbox(p, c + Y * 0.08, (0.12, 0.05, 0.36), "M_CarSkin", bevel=0.02, segments=3)
    prof = [(0.0, -0.22), (0.06, -0.2), (0.1, -0.12), (0.115, -0.02), (0.115, 0.1), (0.11, 0.12), (0.0, 0.12)]
    dk.lathe_axis(p, prof, c, Z, "M_CarSkin", segs=28)
    dk.lathe_axis(p, [(0.0, 0.0), (0.1, 0.0), (0.1, 0.005), (0.0, 0.02)], c - Z * 0.2, -Z, "M_Bulb", segs=28)
    dk.torus(p, c - Z * 0.205, Z, 0.105, 0.008, "M_Brass", segs=28, rsegs=6)
    for k in range(3):
        dk.torus(p, c + Z * (-0.05 + 0.06 * k), Z, 0.116, 0.004, "M_CarSkin", segs=28, rsegs=4)


def thermometer(p):
    """Outside-air thermometer on the starboard bridge frame, facing in for the helmsman."""
    z = kit.ZF + 2.6
    s = kit.width_scale(z)
    x = kit.W * s + kit.SKIN + 0.08
    c = Vector((x, kit.F + 1.62, z - 0.12))
    dk.bent_tube(p, [Vector((kit.W * s + kit.SKIN, c.y + 0.12, z)), Vector((x, c.y + 0.12, z)), c + Y * 0.12],
                 0.006, "M_Brass", bend=0.02)
    dk.rbox(p, c, (0.012, 0.3, 0.06), "M_Brass", bevel=0.004)
    dk.rbox(p, c - X * 0.008, (0.004, 0.27, 0.045), "M_DialFace", bevel=0.001)
    p.cyl(c - X * 0.013 - Y * 0.1, c - X * 0.013 + Y * 0.12, 0.004, "M_Glass", segs=8)
    p.cyl(c - X * 0.013 - Y * 0.1, c - X * 0.013 + Y * 0.02, 0.0025, "M_LampRed", segs=6)
    dk.lathe_axis(p, [(0.0, 0.0), (0.009, 0.004), (0.009, 0.014), (0.0, 0.018)], c - X * 0.013 - Y * 0.12, Y, "M_LampRed",
                  segs=10)
    for k in range(9):
        yy = c.y - 0.08 + k * 0.025
        w = 0.014 if k % 2 == 0 else 0.008
        dk.rbox(p, (c.x - 0.0105, yy, c.z - 0.012 - w * 0.5), (0.0005, 0.0015, w), "M_Ink", bevel=0.0)
    dk.text(p, "C", c - X * 0.0105 + Y * 0.135, -Z, Y, 0.016, "M_Ink", depth=0.0005)


def builders_plate(p):
    c = Vector((0.55, kit.F + 1.5, kit.ZR + kit.SKIN + 0.004))
    dk.rbox(p, c, (0.36, 0.18, 0.006), "M_Brass", bevel=0.003)
    dk.rbox(p, c + Z * 0.004, (0.33, 0.15, 0.002), "M_BlackEnamel", bevel=0.001)
    dk.text(p, "HULL No. 07", c + Z * 0.0055 + Y * 0.03, X, Y, 0.04, "M_Brass", depth=0.0008)
    dk.text(p, "CONTROL CAR  1931", c + Z * 0.0055 - Y * 0.035, X, Y, 0.024, "M_Brass", depth=0.0008)
    for sx in (-1, 1):
        for sy in (-1, 1):
            dk.dome_rivet(p, c + Vector((sx * 0.165, sy * 0.075, 0.003)), Z, 0.006, "M_Brass")


def belly_plating(p):
    """Lapped plates under the flat belly: longitudinal laps, transverse butt straps at the frames,
    rivet rows along both, and drain plugs at the low points."""
    yb = kit.YB - kit.SKIN - 0.003
    half = kit.W - kit.CAR_LOWER_RADIUS
    zs = [z for z in kit.z_stations()]
    for u in (-0.66, -0.22, 0.22, 0.66):
        pts = [(u * half * kit.width_scale(z), yb, z) for z in zs]
        for a, b in zip(pts, pts[1:]):
            a, b = Vector(a), Vector(b)
            d = b - a
            if d.length < 1e-4:
                continue
            rot = kit.basis_along(d)
            dk.rbox(p, (a + b) * 0.5, (0.035, 0.006, d.length + 0.002), "M_CarSkin", bevel=0.002, rot=rot)
            n = max(int(d.length / 0.1), 1)
            for k in range(n):
                q = a + d * ((k + 0.5) / n)
                dk.dome_rivet(p, q - Y * 0.003, -Y, 0.006, "M_CarSkin")
    z = kit.ZF + 0.6
    while z < kit.ZR - 0.2:
        w = half * kit.width_scale(z)
        dk.rbox(p, (0.0, yb, z), (2.0 * w, 0.006, 0.05), "M_CarSkin", bevel=0.002)
        x = -w + 0.05
        while x < w - 0.04:
            for dz in (-0.013, 0.013):
                dk.dome_rivet(p, (x, yb - 0.003, z + dz), -Y, 0.0055, "M_CarSkin")
            x += 0.1
        z += 0.75
    for x, z in ((-0.6, kit.ZP + 0.4), (0.6, kit.ZP + 0.4), (-0.6, kit.ZR - 0.3), (0.6, kit.ZR - 0.3), (0.0, kit.ZF + 2.2)):
        dk.lathe_axis(p, [(0.0, 0.0), (0.025, 0.0), (0.025, -0.006), (0.014, -0.008), (0.014, -0.02), (0.0, -0.02)],
                      (x, yb, z), Y, "M_Brass", segs=6)


def build(parts):
    p = parts["ControlCar_exterior"]
    hangers(p)
    handling_rails(p)
    nav_lights(p)
    drip_mouldings(p)
    for x in (-0.5, 0.5):
        venturi(p, (x, kit.ROOF + kit.SKIN, kit.GLASS_END + 0.6))
    # Over the ceiling grilles in nav/comms (car_navcomms.build_walls).
    for x, z in ((-0.62, kit.ZP + 3.0), (0.4, kit.ZP + 0.6)):
        mushroom_vent(p, (x, kit.ROOF + kit.SKIN, z))
    aerial_fairlead(p)
    landing_lamp(p)
    thermometer(p)
    builders_plate(p)
    belly_plating(p)
