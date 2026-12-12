"""Bridge fittings for the control car (build_control_car calls build()).

M7 detail pass (zeppelin-blender-brief.md §1): the helm stand with its compass binnacle, the
elevator stand with the elevator man's instrument board (altimeter, variometer, inclinometer),
the repeater dials on the forward beam, the gas-valve pull chains, the bridge clock and chart on
the partition, the speaking-tube pipe, and roller blinds and latches on the side glazing. The
stations draw their own working parts (wheels, telegraphs, panels; build_station_props.py);
everything here stands round them. Visual only.

Godot ship space throughout (x starboard, y up, -z forward).
"""
import math

from mathutils import Matrix, Vector

import build_control_car as kit
import detail_kit as dk

F, ZF, ZP, W, ROOF = kit.F, kit.ZF, kit.ZP, kit.W, kit.ROOF
X = Vector((1.0, 0.0, 0.0))
Y = Vector((0.0, 1.0, 0.0))
Z = Vector((0.0, 0.0, 1.0))

# The instruments' moving parts (BridgeInstruments, game/scripts/ship/bridge_instruments.gd turns
# them about their local z): name -> (Part, Godot transform of its pivot). Each is built about
# its own origin, face in local xy, and build_control_car places it with that transform.
MOVING = {}


def moving(name, origin, right, up, normal):
    """A new moving part pivoted at origin, with local axes (right, up, normal); normal is the
    axis it turns about."""
    p = kit.Part(name)
    m = Matrix.Identity(4)
    for k, v in enumerate((right, up, normal)):
        v = Vector(v).normalized()
        m[0][k], m[1][k], m[2][k] = v.x, v.y, v.z
    m[0][3], m[1][3], m[2][3] = origin[0], origin[1], origin[2]
    MOVING[name] = (p, m)
    return p


def needle_for(name, face, normal, r, ink="M_Ink", hub="M_Brass"):
    """A dial_gauge needle as its own part, pivoted on the face centre (dial_gauge's return value).
    At rest it points up the dial; Godot turns it clockwise by -angle about the face normal."""
    n = Vector(normal).normalized()
    p = moving(name, face, Y.cross(n).normalized(), Y, n)
    dk.dial_needle(p, r, ink=ink, hub_mat=hub)
    return p


def lamp_for(name, centre, normal, r=0.012):
    """A small indicator lamp lens, its own part so Godot can light it (material override)."""
    n = Vector(normal).normalized()
    p = moving(name, centre, Y.cross(n).normalized(), Y, n)
    dk.lathe_axis(p, [(0.0, 0.0), (r, 0.0), (r * 0.9, r * 0.5), (r * 0.5, r * 0.85), (0.0, r * 0.95)], (0, 0, 0),
                  Z, "M_LampLens", segs=16)
    return p


def gearbox(p, c, axis, length, r, mat="M_Gunmetal"):
    """A cast gear housing: a ribbed drum along axis with bolted end covers and a bearing boss."""
    a = Vector(axis).normalized()
    c = Vector(c)
    h = length * 0.5
    dk.lathe_axis(p, [(0.0, -h), (r * 0.8, -h), (r * 0.95, -h + 0.01), (r, -h + 0.025), (r, h - 0.025),
                      (r * 0.95, h - 0.01), (r * 0.8, h), (0.0, h)], c, a, mat, segs=32)
    for s in (-1, 1):
        dk.lathe_axis(p, [(0.0, 0.0), (r * 0.85, 0.0), (r * 0.85, 0.008), (r * 0.7, 0.014), (0.0, 0.016)],
                      c + a * s * h, a * s, mat, segs=32)
        dk.bolt_ring(p, c + a * s * (h + 0.008), a * s, r * 0.72, 8, 0.007, 0.006, "M_Steel", phase=math.pi / 8)
    # Casting ribs round the drum.
    _, u, v = dk.frame(a)
    for i in range(6):
        t = math.tau * i / 6
        d = u * math.cos(t) + v * math.sin(t)
        dk.rbox(p, c + d * (r + 0.006), (0.012, 0.014, length - 0.06), mat, bevel=0.004,
                rot=Matrix((d.cross(a), d, a)).transposed())
    # Oil filler cap on top.
    dk.lathe_axis(p, [(0.0, 0.0), (0.014, 0.0), (0.014, 0.012), (0.02, 0.014), (0.02, 0.024), (0.0, 0.026)],
                  c + Y * r * 0.98, Y, "M_Brass", segs=12)


def build_helm_stand(p):
    hz = ZF + 0.55
    # Base plate and the perforated column (the bridge girders' style), then the gearbox.
    dk.rbox(p, (0.0, F + 0.015, hz), (0.4, 0.03, 0.4), "M_Gunmetal", bevel=0.008)
    for sx in (-1, 1):
        for sz in (-1, 1):
            dk.hex_bolt(p, (sx * 0.16, F + 0.03, hz + sz * 0.16), Y, 0.011, 0.009, "M_Steel")
    kit.perf_column(p, (0.0, F + 0.04, hz), F + 1.01, (1.0, 0.0, 0.0))
    dk.rbox(p, (0.0, F + 1.02, hz), (0.2, 0.03, 0.2), "M_Gunmetal", bevel=0.006)
    gearbox(p, (0.0, F + 1.14, hz + 0.02), Z, 0.26, 0.1)
    # Wheel shaft out of the gearbox to the hub, in a bearing.
    p.cyl((0.0, F + 1.15, hz + 0.15), (0.0, F + 1.15, ZF + 0.68), 0.03, "M_Steel", segs=16)
    dk.lathe_axis(p, [(0.0, 0.0), (0.05, 0.0), (0.05, 0.03), (0.038, 0.045), (0.0, 0.045)], (0.0, F + 1.15, hz + 0.15),
                  Z, "M_Brass", segs=20)
    # Rudder cables: two runs down from the gearbox, over sheaves, and away forward under the console.
    for sx in (-1, 1):
        top = Vector((sx * 0.06, F + 1.06, hz - 0.08))
        sheave = Vector((sx * 0.06, F + 0.12, hz - 0.18))
        p.cyl(top, sheave + Y * 0.04, 0.004, "M_Steel", segs=6)
        dk.torus(p, sheave, X, 0.04, 0.008, "M_Brass", segs=20, rsegs=6)
        dk.rbox(p, sheave, (0.03, 0.1, 0.1), "M_Gunmetal", bevel=0.006)
        p.cyl(sheave + Vector((0.0, -0.04, 0.0)), Vector((sx * 0.06, F + 0.08, ZF + 0.12)), 0.004, "M_Steel", segs=6)

    # Compass binnacle on a brass column forward of the wheel, the card at the helmsman's eye line.
    bz = ZF + 0.33
    bc = Vector((0.0, F + 1.66, bz))
    dk.lathe_axis(p, [(0.0, F + 1.0), (0.06, F + 1.0), (0.06, F + 1.03), (0.04, F + 1.06), (0.032, F + 1.1),
                      (0.032, F + 1.49), (0.04, F + 1.52), (0.07, F + 1.56), (0.09, F + 1.58), (0.0, F + 1.58)],
                  (0.0, 0.0, bz), Y, "M_Brass", segs=24)
    dk.rbox(p, (0.0, F + 1.0, bz + 0.05), (0.12, 0.03, 0.22), "M_Alu", bevel=0.005)
    for y in (F + 1.2, F + 1.38):
        dk.torus(p, (0.0, y, bz), Y, 0.034, 0.005, "M_Brass", segs=20, rsegs=6)
    # Bowl in gimbals: an outer ring on two trunnions, the bowl, the card and lubber line.
    dk.torus(p, bc, Y, 0.125, 0.008, "M_Brass", segs=40, rsegs=8)
    for sx in (-1, 1):
        p.cyl(bc + X * sx * 0.12, bc + X * sx * 0.155, 0.008, "M_Brass", segs=10)
        p.cyl((sx * 0.155, F + 1.58, bz), bc + X * sx * 0.155, 0.01, "M_Brass", segs=10)
    dk.lathe_axis(p, [(0.0, -0.06), (0.05, -0.058), (0.085, -0.045), (0.105, -0.02), (0.112, 0.01), (0.112, 0.03),
                      (0.1, 0.03), (0.0, 0.03)], bc, Y, "M_Brass", segs=40)
    card = bc + Y * 0.031
    # The card turns with the heading (BridgeInstruments): its own part, face up, north forward.
    cp = moving("Bridge_compass_card", card + Y * 0.006, X, -Z, Y)
    o = Vector((0.0, 0.0, 0.0))
    lz = Z
    dk.disc_ring(cp, o, lz, 0.0, 0.095, 0.006, "M_DialFace", segs=48)
    dk.ticks(cp, o, lz, 0.075, 0.093, 72, 0.0, math.tau * 71 / 72, 0.0012, "M_Ink", thick=0.0006,
             major_every=9, major_in=0.068)
    for name, d in (("N", Y), ("E", X), ("S", -Y), ("W", -X)):
        right = d.cross(lz)
        dk.text(cp, name, o + lz * 0.0006 + d * 0.055, right, d, 0.026, "M_RedEnamel" if name == "N" else "M_Ink",
                depth=0.0008)
    dk.lathe_axis(cp, [(0.0, 0.0), (0.012, 0.0), (0.006, 0.012), (0.0, 0.014)], o, lz, "M_Brass", segs=12)
    dk.torus(p, card + Y * 0.012, Y, 0.103, 0.006, "M_Brass", segs=40, rsegs=6)
    dk.rbox(p, card + Vector((0.0, 0.012, -0.1)), (0.006, 0.02, 0.012), "M_RedEnamel", bevel=0.001)   # lubber line
    # A binnacle lamp aft on the starboard side (no quadrant spheres: art-polish-list.md item 11).
    lamp = Vector((0.12, F + 1.72, bz + 0.1))
    dk.lathe_axis(p, [(0.0, -0.04), (0.025, -0.04), (0.028, 0.0), (0.025, 0.035), (0.012, 0.05), (0.0, 0.055)], lamp, Y,
                  "M_Brass", segs=16)
    dk.disc_ring(p, lamp + Vector((-0.02, 0.0, -0.015)), Vector((-0.8, 0.0, -0.6)), 0.0, 0.014, 0.003, "M_Bulb", segs=12)
    p.cyl(lamp - Y * 0.04, Vector((0.09, F + 1.58, bz + 0.06)), 0.005, "M_Brass", segs=8)


def build_elevator_stand(p):
    ex, ez = -1.34, ZF + 2.4
    dk.rbox(p, (ex, F + 0.015, ez), (0.4, 0.03, 0.4), "M_Gunmetal", bevel=0.008)
    for sx in (-1, 1):
        for sz in (-1, 1):
            dk.hex_bolt(p, (ex + sx * 0.16, F + 0.03, ez + sz * 0.16), Y, 0.011, 0.009, "M_Steel")
    kit.perf_column(p, (ex, F + 0.04, ez), F + 1.01, (0.0, 0.0, 1.0))
    dk.rbox(p, (ex, F + 1.02, ez), (0.2, 0.03, 0.2), "M_Gunmetal", bevel=0.006)
    gearbox(p, (ex - 0.02, F + 1.14, ez), X, 0.26, 0.1)
    p.cyl((ex + 0.11, F + 1.15, ez), (-1.18, F + 1.15, ez), 0.03, "M_Steel", segs=16)
    dk.lathe_axis(p, [(0.0, 0.0), (0.05, 0.0), (0.05, 0.03), (0.038, 0.045), (0.0, 0.045)], (ex + 0.11, F + 1.15, ez), X,
                  "M_Brass", segs=20)
    # Elevator cables away aft under the floor.
    for sz in (-1, 1):
        p.cyl((ex - 0.08, F + 1.06, ez + sz * 0.06), (ex - 0.08, F + 0.06, ez + sz * 0.06), 0.004, "M_Steel", segs=6)

    # The elevator man's instrument board, standing on the console shelf behind the wheel:
    # altimeter, variometer, an inclinometer (a bubble in a curved tube) and a trim-angle scale.
    bx = -1.47
    fb = Face(p, (bx, 0.0, ez), -Z, X)
    b0, b1 = F + 1.02, F + 1.99
    bm = (b0 + b1) * 0.5
    fb.box(0.0, bm, 0.5, b1 - b0, 0.025, "M_WoodDark", bevel=0.008)
    fb.box(0.0, bm, 0.46, b1 - b0 - 0.04, 0.004, "M_Wood", c=0.025, bevel=0.002)
    fb.screws4(0.0, bm, 0.5, b1 - b0, 0.025, inset=0.018, mat="M_Brass")
    # Altimeter in hundreds of metres; variometer in m/s (BridgeInstruments sets the ranges).
    fb.gauge(-0.11, F + 1.66, 0.029, 0.095, needle="Bridge_needle_altitude", labels=("0", "10", "20"))
    fb.label(-0.11, F + 1.54, 0.029, "ALTITUDE x100 M", size=0.008, plate="M_Brass")
    fb.gauge(0.12, F + 1.66, 0.029, 0.08, face="M_BlackEnamel", case="M_Gunmetal", needle="Bridge_needle_climb",
             labels=("-6", "0", "+6"), red=False)
    fb.label(0.12, F + 1.54, 0.029, "CLIMB M/S", size=0.009, plate="M_Brass")
    # Inclinometer: a brass channel bent in an arc, a dark liquid with a bubble, and a scale.
    ic = fb.P(0.0, F + 1.82, 0.029)   # along the top, clear of the wheel rim
    arc_c = ic + fb.u * 0.55
    for k in range(25):
        t = -0.32 + 0.64 * k / 24
        q = arc_c + (fb.r * math.sin(t) - fb.u * math.cos(t)) * 0.55
        if k % 4 == 0:
            dk.rbox(p, q + fb.n * 0.012, (0.003, 0.03, 0.002), "M_Ink", bevel=0.0,
                    rot=fb.rot @ Matrix.Rotation(-t, 3, "Z"))
    # torus measures start from frame(axis)'s u (+z here), so +pi/2 puts the bend below the centre.
    dk.torus(p, arc_c + fb.n * 0.01, fb.n, 0.55, 0.012, "M_Brass", segs=200, rsegs=8, arc=0.66, start=-0.33 + math.pi / 2)
    dk.torus(p, arc_c + fb.n * 0.02, fb.n, 0.55, 0.007, "M_Ink", segs=200, rsegs=6, arc=0.6, start=-0.3 + math.pi / 2)
    # The bubble swings round the arc's centre with the ship's pitch (BridgeInstruments).
    bp = moving("Bridge_incline_bubble", arc_c, fb.r, fb.u, fb.n)
    dk.lathe_axis(bp, [(0.0, -0.012), (0.006, -0.008), (0.007, 0.0), (0.006, 0.008), (0.0, 0.012)],
                  (0.0, -0.55, 0.026), X, "M_DialFace", segs=10)
    fb.label(0.0, F + 1.94, 0.029, "INCLINATION", size=0.009, plate="M_Brass")
    # Trim scale: a vertical ivory strip with a sliding brass pointer.
    fb.box(-0.19, F + 1.2, 0.04, 0.26, 0.004, "M_DialFace", c=0.029, bevel=0.0)
    for k in range(11):
        fb.box(-0.2, F + 1.08 + 0.024 * k, 0.012 if k % 5 else 0.022, 0.0015, 0.001, "M_Ink", c=0.033, bevel=0.0)
    fb.box(-0.165, F + 1.23, 0.02, 0.012, 0.01, "M_Brass", c=0.029, bevel=0.002)
    # Elevator angle: what the elevators are actually doing (less than the wheel when they are damaged).
    fb.gauge(0.12, F + 1.2, 0.029, 0.068, needle="Bridge_needle_elevator", labels=("DN", "0", "UP"),
             sweep_deg=120.0, red=False)
    fb.label(0.12, F + 1.11, 0.029, "ELEVATOR", size=0.008, plate="M_Brass")
    # Stay from the board to the head ring.
    p.cyl(fb.P(0.0, b1, 0.0), Vector((bx - 0.02, kit.HEAD_Y - 0.06, ez)), 0.012, "M_Alu", segs=10)


class Face:
    """Panel layout plane, as in car_navcomms (a right, b up, c out)."""

    def __init__(self, p, origin, right, normal):
        self.p = p
        self.o = Vector(origin)
        self.r = Vector(right).normalized()
        self.n = Vector(normal).normalized()
        self.u = self.n.cross(self.r).normalized()
        self.rot = Matrix((self.r, self.u, self.n)).transposed()

    def P(self, a, b, c=0.0):
        return self.o + self.r * a + self.u * b + self.n * c

    def box(self, a, b, w, h, d, mat, c=0.0, bevel=0.003):
        dk.rbox(self.p, self.P(a, b, c + d * 0.5), (w, h, d), mat, bevel=bevel, rot=self.rot)

    def screws4(self, a, b, w, h, c, inset=0.012, r=0.0045, mat="M_Steel"):
        for sa in (-1, 1):
            for sb in (-1, 1):
                dk.dome_rivet(self.p, self.P(a + sa * (w * 0.5 - inset), b + sb * (h * 0.5 - inset), c), self.n, r, mat)

    def gauge(self, a, b, c, r, frac=0.4, face="M_DialFace", case="M_Brass", needle=None, labels=None,
              sweep_deg=270.0, red=True):
        """A dial; with needle="<part name>" its needle is a separate moving part."""
        ink = "M_DialFace" if face in ("M_BlackEnamel", "M_Ink") else "M_Ink"
        f = dk.dial_gauge(self.p, self.P(a, b, c), self.n, r, frac, case_mat=case, face_mat=face, ink=ink,
                          needle=needle is None, labels=labels, sweep_deg=sweep_deg, red=red)
        if needle is not None:
            needle_for(needle, f, self.n, r, ink=ink, hub=case)

    def label(self, a, b, c, body, size=0.012, plate="M_Alu", ink="M_Ink", w=None):
        w = w or (0.02 + 0.62 * size * len(body))
        self.box(a, b, w, size * 1.7, 0.0015, plate, c=c, bevel=0.0)
        dk.text(self.p, body, self.P(a, b, c + 0.0015), self.r, self.u, size, ink, depth=0.0005)


def build_repeaters(p):
    # Two repeater dials on the aft face of the forward beam: the steering compass and airspeed.
    z = ZF + 1.6 + 0.075
    for x, name in ((-0.5, "COMPASS"), (0.5, "AIRSPEED")):
        c = Vector((x, kit.HEAD_Y, z))
        dk.rbox(p, c - Z * 0.008, (0.26, 0.26, 0.012), "M_Alu", bevel=0.01)
        for sx in (-1, 1):
            for sy in (-1, 1):
                dk.hex_bolt(p, c + Vector((sx * 0.105, sy * 0.105, -0.002)), Z, 0.007, 0.005, "M_Steel")
        if name == "COMPASS":
            dk.lathe_axis(p, [(0.0, 0.0), (0.11, 0.0), (0.115, 0.01), (0.115, 0.03), (0.0, 0.03)], c, Z, "M_Brass", segs=40)
            f = c + Z * 0.03
            # The card turns with the heading under a fixed lubber mark at the top.
            cp = moving("Bridge_repeater_card", f, X, Y, Z)
            o = Vector((0.0, 0.0, 0.0))
            dk.disc_ring(cp, o, Z, 0.0, 0.1, 0.004, "M_BlackEnamel", segs=40)
            dk.ticks(cp, o, Z, 0.08, 0.095, 36, 0.0, math.tau * 35 / 36, 0.002, "M_DialFace", thick=0.0006,
                     major_every=9, major_in=0.07)
            for nm, t in (("N", 0.0), ("E", math.pi / 2), ("S", math.pi), ("W", -math.pi / 2)):
                d = dk.dial_dir(Z, t + 0.0)
                dk.text(cp, nm, o + Z * 0.0006 + d * 0.055, d.cross(Z), d, 0.024, "M_DialFace", depth=0.0006)
            dk.torus(p, f + Z * 0.004, Z, 0.105, 0.007, "M_Brass", segs=40, rsegs=6)
            dk.rbox(p, f + Vector((0.0, 0.088, 0.008)), (0.008, 0.024, 0.004), "M_RedEnamel", bevel=0.001)
        else:
            # Airspeed in mph, 0-80 (BridgeInstruments.AIRSPEED_MAX_MPH).
            f = dk.dial_gauge(p, c, Z, 0.115, 0.0, case_mat="M_Brass", numbers=True, needle=False,
                              labels=("0", "40", "80"))
            needle_for("Bridge_needle_airspeed", f, Z, 0.115)
        dk.rbox(p, c + Vector((0.0, -0.15, -0.004)), (0.14, 0.03, 0.004), "M_Brass", bevel=0.001)
        dk.text(p, name if name == "COMPASS" else "AIRSPEED MPH", c + Vector((0.0, -0.15, -0.002)), X, Y,
                0.016 if name == "COMPASS" else 0.012, "M_Ink", depth=0.0006)
    build_rudder_indicator(p, z)
    build_engine_board(p, z)
    build_wind_indicators(p, z)


def beam_plate(p, c, w, h):
    """A bolted aluminium mounting plate on the forward beam's aft face."""
    dk.rbox(p, c - Z * 0.008, (w, h, 0.012), "M_Alu", bevel=0.01)
    for sx in (-1, 1):
        for sy in (-1, 1):
            dk.hex_bolt(p, c + Vector((sx * (w * 0.5 - 0.025), sy * (h * 0.5 - 0.025), -0.002)), Z, 0.007, 0.005,
                        "M_Steel")


def build_rudder_indicator(p, z):
    # Rudder angle indicator between the compass and airspeed repeaters, in front of the helmsman:
    # a needle that swings port or starboard with the rudders (less than the wheel when they are damaged).
    c = Vector((0.0, kit.HEAD_Y, z))
    beam_plate(p, c, 0.26, 0.26)
    f = dk.dial_gauge(p, c, Z, 0.105, 0.0, case_mat="M_Brass", face_mat="M_BlackEnamel", ink="M_DialFace",
                      sweep_deg=120.0, red=False, needle=False, labels=("P", "0", "S"))
    # Red and green halves of the scale, port and starboard.
    for t0, t1, mat in ((-math.radians(60.0), -0.04, "M_RedEnamel"), (0.04, math.radians(60.0), "M_GreenPaint")):
        dk._sector(p, f, Z, 0.074, 0.082, t0, t1, mat, 0.0006)
    needle_for("Bridge_needle_rudder", f, Z, 0.105, ink="M_DialFace")
    dk.rbox(p, c + Vector((0.0, -0.15, -0.004)), (0.12, 0.03, 0.004), "M_Brass", bevel=0.001)
    dk.text(p, "RUDDER", c + Vector((0.0, -0.15, -0.002)), X, Y, 0.016, "M_Ink", depth=0.0006)


def build_wind_indicators(p, z):
    # The wind indicators (DESIGN.md 6.6), in the gaps either side of the rudder indicator: the
    # direction beside the steering compass, the speed beside the airspeed. The direction dial is a
    # card that turns with the ship's head, like the compass repeater, with a red arrow on it that
    # points where the wind comes from: read against the card it's the true direction, against the
    # lubber mark it's which bow or quarter the wind is on. BridgeInstruments turns both.
    c = Vector((-0.25, kit.HEAD_Y, z))
    beam_plate(p, c, 0.2, 0.2)
    dk.lathe_axis(p, [(0.0, 0.0), (0.083, 0.0), (0.087, 0.008), (0.087, 0.024), (0.0, 0.024)], c, Z, "M_Brass", segs=36)
    f = c + Z * 0.024
    cp = moving("Bridge_wind_card", f, X, Y, Z)
    o = Vector((0.0, 0.0, 0.0))
    dk.disc_ring(cp, o, Z, 0.0, 0.075, 0.003, "M_DialFace", segs=36)
    dk.ticks(cp, o, Z, 0.062, 0.073, 36, 0.0, math.tau * 35 / 36, 0.0016, "M_Ink", thick=0.0006,
             major_every=9, major_in=0.054)
    for nm, t in (("N", 0.0), ("E", math.pi / 2), ("S", math.pi), ("W", -math.pi / 2)):
        d = dk.dial_dir(Z, t)
        dk.text(cp, nm, o + Z * 0.0006 + d * 0.042, d.cross(Z), d, 0.017, "M_Ink", depth=0.0006)
    # The arrow, pivoted just above the card: tip towards where the wind comes from.
    ap = moving("Bridge_needle_wind_dir", f + Z * 0.004, X, Y, Z)
    dk.rbox(ap, (0.0, 0.0, 0.0015), (0.0035, 0.1, 0.0015), "M_RedEnamel", bevel=0.0)
    # A broad head at the tip; fletching at the tail, its chevrons pointing the same way as the head.
    for sx in (-1, 1):
        dk.rbox(ap, (sx * 0.0075, 0.043, 0.0015), (0.0042, 0.024, 0.0015), "M_RedEnamel", bevel=0.0,
                rot=Matrix.Rotation(sx * 0.55, 3, "Z"))
        for k in range(2):
            dk.rbox(ap, (sx * 0.004, -0.045 + 0.009 * k, 0.0015), (0.0025, 0.011, 0.0015), "M_RedEnamel", bevel=0.0,
                    rot=Matrix.Rotation(sx * 0.7, 3, "Z"))
    dk.lathe_axis(ap, [(0.0, 0.0), (0.007, 0.0), (0.006, 0.004), (0.0, 0.005)], (0, 0, 0), Z, "M_Brass", segs=14)
    dk.torus(p, f + Z * 0.004, Z, 0.08, 0.005, "M_Brass", segs=36, rsegs=6)
    dk.rbox(p, f + Vector((0.0, 0.066, 0.007)), (0.006, 0.018, 0.003), "M_Ink", bevel=0.001)
    dk.rbox(p, c + Vector((0.0, -0.12, -0.004)), (0.11, 0.024, 0.004), "M_Brass", bevel=0.001)
    dk.text(p, "WIND FROM", c + Vector((0.0, -0.12, -0.002)), X, Y, 0.011, "M_Ink", depth=0.0006)

    # Wind speed in mph, 0-40 (BridgeInstruments.WIND_MAX_MPH).
    c = Vector((0.25, kit.HEAD_Y, z))
    beam_plate(p, c, 0.2, 0.2)
    f = dk.dial_gauge(p, c, Z, 0.085, 0.0, case_mat="M_Brass", numbers=True, needle=False, red=False,
                      labels=("0", "20", "40"))
    needle_for("Bridge_needle_wind_speed", f, Z, 0.085)
    dk.rbox(p, c + Vector((0.0, -0.12, -0.004)), (0.11, 0.024, 0.004), "M_Brass", bevel=0.001)
    dk.text(p, "WIND MPH", c + Vector((0.0, -0.12, -0.002)), X, Y, 0.011, "M_Ink", depth=0.0006)


# Engine gondolas in ShipController order: port fwd, stbd fwd, port aft, stbd aft.
ENGINE_BOARD = [(-0.92, "PORT FWD"), (0.92, "STBD FWD"), (-1.2, "PORT AFT"), (1.2, "STBD AFT")]


def build_engine_board(p, z):
    # Engine status: a tachometer per gondola outboard of the repeaters (hundreds of rpm), with a
    # warning lamp over it that BridgeInstruments lights amber when the engine is damaged and red
    # when it's on fire or out.
    for i, (x, name) in enumerate(ENGINE_BOARD):
        c = Vector((x, kit.HEAD_Y, z))
        beam_plate(p, c + Y * 0.02, 0.2, 0.3)
        f = dk.dial_gauge(p, c, Z, 0.078, 0.0, case_mat="M_Brass", needle=False, labels=("0", "8", "16"))
        needle_for("Bridge_needle_engine_%d" % i, f, Z, 0.078)
        lc = c + Vector((0.0, 0.115, 0.0))
        dk.lathe_axis(p, [(0.0, 0.0), (0.019, 0.0), (0.019, 0.012), (0.016, 0.016), (0.0, 0.016)], lc, Z, "M_Brass",
                      segs=16)
        lamp_for("Bridge_lamp_engine_%d" % i, lc + Z * 0.012, Z)
        dk.rbox(p, c + Vector((0.0, -0.105, -0.004)), (0.11, 0.024, 0.004), "M_Brass", bevel=0.001)
        dk.text(p, name, c + Vector((0.0, -0.105, -0.002)), X, Y, 0.011, "M_Ink", depth=0.0006)


def build_pull_chains(p):
    # Gas-valve pull chains: a bar bracketed aft off the middle beam, chains of real links, turned
    # wooden toggles, and brass tags naming the cells.
    cz = ZF + 2.75
    by = kit.HEAD_Y - 0.1
    p.cyl((1.1, by, cz), (1.42, by, cz), 0.014, "M_Alu", segs=10)
    for x in (1.13, 1.39):
        dk.bent_tube(p, [(x, kit.HEAD_Y - 0.07, ZF + 2.6), (x, by, cz)], 0.01, "M_Alu")
    for i, x in enumerate((1.14, 1.22, 1.30, 1.38)):
        y_end = F + 1.35 + 0.07 * i
        dk.torus(p, (x, by - 0.012, cz), Z, 0.012, 0.003, "M_Steel", segs=10, rsegs=4)
        y = by - 0.03
        k = 0
        while y > y_end:
            dk.torus(p, (x, y, cz), X if k % 2 else Z, 0.011, 0.0022, "M_Steel", segs=10, rsegs=4)
            y -= 0.017
            k += 1
        dk.lathe_axis(p, [(0.0, 0.0), (0.008, 0.0), (0.012, -0.012), (0.016, -0.03), (0.016, -0.06), (0.012, -0.075),
                          (0.006, -0.08), (0.0, -0.08)], (x, y_end - 0.005, cz), Y, "M_WoodDark", segs=14)
        dk.rbox(p, (x, y_end - 0.11, cz), (0.035, 0.022, 0.002), "M_Brass", bevel=0.0)
        dk.text(p, "CELL %d" % (i * 4 + 3), (x, y_end - 0.11, cz + 0.0012), X, Y, 0.0075, "M_Ink", depth=0.0004)
        p.cyl((x, y_end - 0.08, cz), (x, y_end - 0.1, cz), 0.0012, "M_Steel", segs=4)


def build_partition_fwd(p):
    # Bridge clock over the doorway: a brass-cased dial with numerals and hands at ten past ten.
    c = Vector((0.0, F + 2.24, ZP - 0.04))
    n = -Z
    dk.lathe_axis(p, [(0.0, 0.0), (0.13, 0.0), (0.135, 0.01), (0.135, 0.035), (0.125, 0.045), (0.0, 0.045)], c, n,
                  "M_Brass", segs=48)
    f = c + n * 0.04
    dk.disc_ring(p, f, n, 0.0, 0.118, 0.004, "M_DialFace", segs=48)
    dk.ticks(p, f, n, 0.1, 0.112, 60, 0.0, math.tau * 59 / 60, 0.0014, "M_Ink", thick=0.0006, major_every=5, major_in=0.094)
    for k in range(1, 13):
        d = dk.dial_dir(n, math.tau * k / 12)
        dk.text(p, str(k), f + n * 0.0006 + d * 0.077, -X, Y, 0.02, "M_Ink", depth=0.0006)
    for t, ln, w in ((math.tau * (10.17 / 12), 0.055, 0.006), (math.tau * (10 / 60), 0.085, 0.004)):
        d = dk.dial_dir(n, t)
        q = f + n * 0.004
        dk.rbox(p, q + d * ln * 0.45, (w, ln, 0.002), "M_Ink", bevel=0.0,
                rot=Matrix((d.cross(n).normalized(), d, n)).transposed())
    dk.lathe_axis(p, [(0.0, 0.0), (0.008, 0.0), (0.008, 0.004), (0.0, 0.006)], f + n * 0.004, n, "M_Brass", segs=10)
    dk.torus(p, f + n * 0.004, n, 0.122, 0.007, "M_Brass", segs=48, rsegs=6)
    # Framed chart of the patrol area, starboard panel (the speaking tube is to port).
    fc = Face(p, (1.06, 0.0, ZP - 0.045), -X, -Z)
    fc.box(0.0, F + 1.45, 0.54, 0.46, 0.022, "M_WoodDark", bevel=0.006)
    fc.box(0.0, F + 1.45, 0.47, 0.39, 0.002, "M_Paper", c=0.022, bevel=0.0)
    for i in range(7):
        fc.box(-0.21 + 0.07 * i, F + 1.45, 0.001, 0.37, 0.0004, "M_Alu", c=0.024, bevel=0.0)
    for j in range(6):
        fc.box(0.0, F + 1.28 + 0.068 * j, 0.45, 0.001, 0.0004, "M_Alu", c=0.024, bevel=0.0)
    coast = []
    for i in range(40):
        t = i / 39
        coast.append(fc.P(-0.22 + 0.44 * t, F + 1.42 + 0.1 * math.sin(t * 6.0) + 0.03 * math.sin(t * 23.0), 0.0245))
    dk.pipe_path(p, coast, 0.0012, "M_Ink", segs=4)
    for k, (a, b) in enumerate(((-0.12, 1.33), (0.05, 1.37), (0.18, 1.3))):
        dk.lathe_axis(p, [(0.0, 0.0), (0.006, 0.0), (0.006, 0.004), (0.0, 0.005)], fc.P(a, F + b, 0.024), -Z,
                      "M_RedEnamel", segs=8)
    fc.label(0.0, F + 1.25, 0.024, "SECTOR 7", size=0.012, plate="M_Brass")
    # Speaking-tube pipe from the bridge horn up into the roof, with couplings and a flange.
    x, z = -0.9, ZP - 0.4
    p.cyl((x, F + 2.08, z), (x, ROOF, z), 0.022, "M_Brass", segs=16)
    for y in (F + 2.2, F + 2.33):
        dk.lathe_axis(p, [(0.0, -0.012), (0.03, -0.012), (0.032, 0.0), (0.03, 0.012), (0.0, 0.012)], (x, y, z), Y, "M_Brass",
                      segs=16)
    dk.flange(p, (x, ROOF - 0.006, z), Y, 0.022, 0.06, 0.006, "M_Brass", bolts=4)


def build_partition_panels(p):
    # Bridge face of the partition: raised panels either side of the doorway, below and above the
    # dado rail, with bead mouldings, like the nav room's wainscot.
    z = ZP - 0.042
    for side in (-1, 1):
        x0 = kit.DOOR_HALF_WIDTH + 0.1
        for (y0, y1) in ((F + 0.16, F + 0.86), (F + 0.96, F + 2.02)):
            x1 = kit.shell_x_at((y0 + y1) * 0.5) - 0.08
            if side > 0 and y0 > F + 0.9:
                x1 = min(x1, 0.74)      # leave the framed chart its own field
            xa, xb = side * x0, side * x1
            xc = (xa + xb) * 0.5
            w = abs(xb - xa)
            dk.rbox(p, (xc, (y0 + y1) * 0.5, z - 0.006), (w, y1 - y0, 0.012), "M_CarPaint", bevel=0.008, segments=2)
            ring = [(xa, y0, z - 0.012), (xb, y0, z - 0.012), (xb, y1, z - 0.012), (xa, y1, z - 0.012), (xa, y0, z - 0.012),
                    (xb, y0, z - 0.012)]
            dk.pipe_path(p, dk.fillet(ring, 0.01, 2)[:-3], 0.005, "M_Wood", segs=6)


def build_blinds(p):
    """Roller blinds over the side glazing, hung outboard of the bridge girders
    (art-polish-list.md item 13): the roll tucks into the curve of the roof above the head ring,
    on brass brackets to the roof edge, and the canvas drops through the gap between the glass
    and the ring's web, clear of the frame-station brackets at the bay ends. Most are rolled up;
    two are drawn part way, with a wooden batten and a pull cord and ring inside the gap."""
    bays = [(ZF + 1.6, ZF + 2.1), (ZF + 2.1, ZF + 2.6), (ZF + 2.6, ZF + 3.1), (ZF + 3.1, ZF + 3.6), (ZF + 3.6, ZP - 0.05)]
    drawn = {(-1, 3): F + 1.6, (1, 0): F + 1.75}
    rr = 0.018                                    # the rolled canvas
    xs_ = W - 0.022                               # canvas plane: 22 mm in from the glass
    xr_ = xs_ - rr                                # roll axis, the canvas leaving its outboard side
    yr = F + 2.21                                 # above the head ring (top at HEAD_Y + 0.06)
    cx, cy = W - kit.UPPER_RADIUS, ROOF - kit.UPPER_RADIUS   # centre of the roof-edge curve
    for side in (-1, 1):
        xr, xs = side * xr_, side * xs_
        nrm = Vector((xr - side * cx, yr - cy, 0.0)).normalized()   # out to the roof curve
        tng = nrm.cross(Z)
        for i, (z0, z1) in enumerate(bays):
            za, zb = z0 + 0.05, z1 - 0.05
            p.cyl((xr, yr, za + 0.01), (xr, yr, zb - 0.01), rr, "M_Canvas", segs=14)
            for zz in (za, zb):
                # End bracket: a brass plate from the roll's spindle out to the roof edge, two screws.
                rot = Matrix((nrm, tng, Z)).transposed()
                dk.rbox(p, Vector((xr, yr, zz)) + nrm * 0.014, (0.04, 0.034, 0.006), "M_Brass", bevel=0.002, rot=rot)
                for k in (-1, 1):
                    dk.dome_rivet(p, Vector((xr, yr, zz)) + nrm * 0.026 + tng * (k * 0.01) + Z * (0.003 if zz == za else -0.003),
                                  Z if zz == za else -Z, 0.003, "M_Brass")
                dk.lathe_axis(p, [(0.0, 0.0), (0.008, 0.0), (0.008, 0.008), (0.0, 0.01)], (xr, yr, zz), Z if zz == za else -Z,
                              "M_Brass", segs=10)
            bottom = drawn.get((side, i))
            if bottom is not None:
                q = [p.v((xs, yr, za + 0.01)), p.v((xs, yr, zb - 0.01)), p.v((xs, bottom, zb - 0.01)),
                     p.v((xs, bottom, za + 0.01))]
                p.face(q, "M_Canvas")
                dk.rbox(p, (xs, bottom, (za + zb) * 0.5), (0.012, 0.022, zb - za - 0.02), "M_WoodDark", bevel=0.004)
                top_of_cord = bottom - 0.011
                ring_y = bottom - 0.12
            else:
                # Rolled up: the batten sits under the roll.
                dk.rbox(p, (xs - side * 0.004, yr - rr - 0.008, (za + zb) * 0.5), (0.012, 0.014, zb - za - 0.02),
                        "M_WoodDark", bevel=0.003)
                top_of_cord = yr - rr - 0.015
                ring_y = top_of_cord - 0.06
            zc = (za + zb) * 0.5
            p.cyl((xs - side * 0.004, top_of_cord, zc), (xs - side * 0.004, ring_y + 0.012, zc), 0.0015, "M_Rope", segs=4)
            dk.torus(p, (xs - side * 0.004, ring_y, zc), Z, 0.012, 0.0025, "M_Brass", segs=12, rsegs=4)
    # Casement latches on the side mullions: a cam handle on a backplate at shoulder height.
    for side in (-1, 1):
        for z in (ZF + 2.1, ZF + 3.1):
            y = F + 1.55
            x = side * (kit.shell_x_at(y) - 0.045)
            n = Vector((-side, 0.0, 0.0))
            dk.rbox(p, (x, y, z), (0.008, 0.09, 0.03), "M_Brass", bevel=0.002)
            dk.lathe_axis(p, [(0.0, 0.0), (0.01, 0.0), (0.01, 0.012), (0.0, 0.014)], (x - side * 0.004, y + 0.02, z), n,
                          "M_Brass", segs=10)
            dk.bent_tube(p, [(x - side * 0.016, y + 0.02, z), (x - side * 0.02, y - 0.06, z + 0.02)], 0.005, "M_Brass")


def build(parts):
    MOVING.clear()
    p = parts["ControlCar_bridge"]
    build_helm_stand(p)
    build_elevator_stand(p)
    build_repeaters(p)
    build_pull_chains(p)
    build_partition_fwd(p)
    build_partition_panels(p)
    build_blinds(p)
