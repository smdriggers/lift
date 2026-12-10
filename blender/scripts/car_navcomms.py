"""Nav/comms room fittings for the control car (build_control_car.build_navcomms calls build()).

M7 detail pass (zeppelin-blender-brief.md §1): the radio operator's desk and radio set, the
fold-down chart table, tubular-steel leather seats, the canvas bunk slung overhead, the overhead
tank, pipe and cable runs, the gauge board, the pigeon crate and the small fittings of a working
room. Everything stands where ShipGreybox._build_navcomms_fixtures puts the grey-box (the
collision stays there); this is visual only.

Godot ship space throughout (x starboard, y up, -z forward), like the rest of the car kit.
"""
import math

from mathutils import Matrix, Vector

import build_control_car as kit
import detail_kit as dk

F, ZP, ZR, W, ROOF = kit.F, kit.ZP, kit.ZR, kit.W, kit.ROOF
X = Vector((1.0, 0.0, 0.0))
Y = Vector((0.0, 1.0, 0.0))
Z = Vector((0.0, 0.0, 1.0))


def wall_x(y, inset=0.0):
    """Half-width of the interior at height y (absolute), less an inset."""
    return kit.shell_x_at(y) - inset


class Face:
    """A working plane for laying out panel equipment: a is to the right, b up, c out of the face."""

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

    def screw(self, a, b, c, r=0.0045, mat="M_Steel"):
        dk.lathe_axis(self.p, [(0.0, 0.0), (r, 0.0), (r * 0.9, r * 0.4), (r * 0.5, r * 0.6), (0.0, r * 0.62)],
                      self.P(a, b, c), self.n, mat, segs=8)
        # The slot.
        dk.rbox(self.p, self.P(a, b, c + r * 0.62), (r * 1.6, r * 0.25, r * 0.2), "M_Ink", bevel=0.0, rot=self.rot)

    def screws4(self, a, b, w, h, c, inset=0.012, r=0.0045, mat="M_Steel"):
        for sa in (-1, 1):
            for sb in (-1, 1):
                self.screw(a + sa * (w * 0.5 - inset), b + sb * (h * 0.5 - inset), c, r, mat)

    def knob(self, a, b, c, r=0.014, mat="M_Bakelite", skirt="M_Alu"):
        dk.knob(self.p, self.P(a, b, c), self.n, r, mat, skirt_mat=skirt)

    def gauge(self, a, b, c, r, frac=0.4, face="M_DialFace", case="M_Brass"):
        ink = "M_DialFace" if face in ("M_BlackEnamel", "M_Ink") else "M_Ink"
        dk.dial_gauge(self.p, self.P(a, b, c), self.n, r, frac, case_mat=case, face_mat=face, ink=ink)

    def toggle(self, a, b, c, up=True):
        dk.lathe_axis(self.p, [(0.0, 0.0), (0.009, 0.0), (0.009, 0.004), (0.006, 0.005), (0.006, 0.01), (0.0, 0.01)],
                      self.P(a, b, c), self.n, "M_Steel", segs=12)
        tip = self.P(a, b + (0.016 if up else -0.016), c + 0.022)
        self.p.cyl(self.P(a, b, c + 0.009), tip, 0.0025, "M_Steel", segs=6)
        dk.lathe_axis(self.p, [(0.0, -0.002), (0.0035, 0.0), (0.0035, 0.004), (0.0, 0.006)], tip,
                      tip - self.P(a, b, c + 0.009), "M_Steel", segs=8)

    def label(self, a, b, c, body, size=0.012, plate="M_Alu", ink="M_Ink", w=None):
        w = w or (0.02 + 0.62 * size * len(body))
        self.box(a, b, w, size * 1.7, 0.0015, plate, c=c, bevel=0.0)
        dk.text(self.p, body, self.P(a, b, c + 0.0015), self.r, self.u, size, ink, depth=0.0005)
        for sa in (-1, 1):
            dk.dome_rivet(self.p, self.P(a + sa * (w * 0.5 - 0.005), b, c + 0.0015), self.n, 0.0018, "M_Brass")

    def jack(self, a, b, c):
        dk.lathe_axis(self.p, [(0.003, 0.0), (0.008, 0.0), (0.008, 0.003), (0.0065, 0.006), (0.003, 0.006)],
                      self.P(a, b, c), self.n, "M_Brass", segs=12, closed=True)
        dk.disc_ring(self.p, self.P(a, b, c + 0.001), self.n, 0.0, 0.003, 0.001, "M_Ink", segs=8)

    def lamp(self, a, b, c, mat="M_LampRed"):
        dk.lathe_axis(self.p, [(0.0, 0.0), (0.009, 0.0), (0.009, 0.005), (0.0, 0.005)], self.P(a, b, c), self.n,
                      "M_Steel", segs=12)
        dk.lathe_axis(self.p, [(0.0, 0.0), (0.0065, 0.0), (0.0065, 0.004), (0.004, 0.009), (0.0, 0.01)],
                      self.P(a, b, c + 0.005), self.n, mat, segs=12)

    def handle(self, a, b0, b1, c, mat="M_Steel"):
        """A pull handle: a round bar standing off the face on two legs (vertical)."""
        dk.bent_tube(self.p, [self.P(a, b0, c), self.P(a, b0, c + 0.035), self.P(a, b1, c + 0.035), self.P(a, b1, c)],
                     0.0055, mat, bend=0.015, segs=8)
        for b in (b0, b1):
            dk.lathe_axis(self.p, [(0.0, 0.0), (0.011, 0.0), (0.011, 0.004), (0.0, 0.004)], self.P(a, b, c), self.n, mat,
                          segs=10)

    def louvres(self, a, b, w, h, n, c, mat="M_Crackle"):
        for i in range(n):
            bb = b - h * 0.5 + h * (i + 0.5) / n
            dk.rbox(self.p, self.P(a, bb, c + 0.003), (w, h / n * 0.45, 0.006), mat, bevel=0.0015,
                    rot=self.rot @ Matrix.Rotation(-0.5, 3, "X"))

    def perforated(self, a, b, w, h, nx, ny, c, mat="M_Ink"):
        for i in range(nx):
            for j in range(ny):
                aa = a - w * 0.5 + w * (i + 0.5) / nx
                bb = b - h * 0.5 + h * (j + 0.5) / ny
                dk.disc_ring(self.p, self.P(aa, bb, c + 0.0005), self.n, 0.0, min(w / nx, h / ny) * 0.3, 0.0008, mat,
                             segs=6)

    def meter(self, a, b, c, s=0.07, frac=0.35):
        """A square panel meter: bakelite case, an arc scale and a needle behind a bezel."""
        self.box(a, b, s, s, 0.012, "M_Bakelite", c=c, bevel=0.004)
        self.box(a, b + s * 0.05, s * 0.82, s * 0.66, 0.002, "M_DialFace", c=c + 0.012, bevel=0.0)
        cen = self.P(a, b - s * 0.22, c + 0.014)
        for i in range(11):
            t = -0.8 + 1.6 * i / 10
            d = self.u * math.cos(t) + self.r * math.sin(t)
            q0 = cen + d * s * (0.42 if i % 5 else 0.38)
            q1 = cen + d * s * 0.48
            self.p.cyl(q0, q1, 0.0006 if i % 5 else 0.001, "M_Ink", segs=4)
        t = -0.8 + 1.6 * frac
        d = self.u * math.cos(t) + self.r * math.sin(t)
        self.p.cyl(cen + self.n * 0.001, cen + self.n * 0.001 + d * s * 0.46, 0.0007, "M_Ink", segs=4)
        dk.lathe_axis(self.p, [(0.0, 0.0), (s * 0.05, 0.0), (s * 0.05, 0.003), (0.0, 0.003)], cen, self.n, "M_Bakelite",
                      segs=10)
        self.screws4(a, b, s, s, c + 0.012, inset=0.006, r=0.0025, mat="M_Brass")

    def tuning_dial(self, a, b, c, r=0.07):
        """A big tuning dial: a calibrated disc behind a window, a pointer and a large knob."""
        self.box(a, b, r * 2.4, r * 2.4, 0.006, "M_Gunmetal", c=c, bevel=0.004)
        self.screws4(a, b, r * 2.4, r * 2.4, c + 0.006, inset=0.01, r=0.003)
        dk.disc_ring(self.p, self.P(a, b, c + 0.011), self.n, 0.0, r, 0.005, "M_DialFace", segs=40)
        dk.ticks(self.p, self.P(a, b, c + 0.011), self.n, r * 0.78, r * 0.95, 41, -2.6, 2.6, 0.0009, "M_Ink",
                 thick=0.0005, major_every=5, major_in=r * 0.7)
        for k, t in enumerate((-2.6, -1.3, 0.0, 1.3, 2.6)):
            d = dk.dial_dir(self.n, t)
            dk.text(self.p, str(150 + 150 * k), self.P(a, b, c + 0.0115) + d * r * 0.55, self.r, self.u, r * 0.13,
                    "M_Ink", depth=0.0004)
        dk.torus(self.p, self.P(a, b, c + 0.012), self.n, r * 1.02, 0.004, "M_Brass", segs=40, rsegs=6)
        d = dk.dial_dir(self.n, 0.7)
        self.p.cyl(self.P(a, b, c + 0.014), self.P(a, b, c + 0.014) + d * r * 0.95, 0.0012, "M_RedEnamel", segs=4)
        dk.knob(self.p, self.P(a, b, c + 0.012), self.n, r * 0.3, "M_Bakelite", skirt_mat="M_Alu")


# --- Radio operator's desk and radio set (port) -----------------------------------------------------
DZ0, DZ1 = ZP + 0.8, ZP + 2.2       # desk ends
DESK_Y = F + 0.76                   # desk top (grey-box: f + 0.75, 0.05 thick)
RX0, RX1 = -1.56, -1.24             # radio cabinet back and front
RY0, RY1 = F + 0.775, F + 1.62


def build_radio_desk(p):
    # Desk: a teak top with a raised fiddle rail, a front apron and a drawer, on folding brackets.
    x0, x1 = -wall_x(DESK_Y, 0.01), -0.95
    dk.rbox(p, ((x0 + x1) * 0.5, DESK_Y, (DZ0 + DZ1) * 0.5), (x1 - x0, 0.03, DZ1 - DZ0), "M_Wood", bevel=0.006)
    dk.rbox(p, (x1 - 0.012, DESK_Y + 0.02, (DZ0 + DZ1) * 0.5), (0.018, 0.022, DZ1 - DZ0), "M_WoodDark", bevel=0.005)
    for z in (DZ0 + 0.012, DZ1 - 0.012):
        dk.rbox(p, ((RX1 + x1) * 0.5, DESK_Y + 0.02, z), (x1 - RX1, 0.022, 0.018), "M_WoodDark", bevel=0.005)
    dk.rbox(p, (x1 - 0.015, DESK_Y - 0.06, (DZ0 + DZ1) * 0.5), (0.02, 0.1, DZ1 - DZ0 - 0.04), "M_Wood", bevel=0.004)
    # Drawer front with a brass cup pull.
    fz = DZ0 + 0.35
    fa = Face(p, (x1 - 0.005, DESK_Y - 0.06, fz), -Z, X)
    fa.box(0.0, 0.0, 0.4, 0.075, 0.008, "M_WoodDark", bevel=0.003)
    dk.lathe_axis(p, [(0.0, 0.0), (0.022, 0.0), (0.022, 0.012), (0.018, 0.016), (0.0, 0.012)], fa.P(0.0, 0.0, 0.008), X,
                  "M_Brass", segs=16)
    fa.label(0.0, 0.025, 0.008, "LOG", size=0.008, plate="M_Brass")
    # Folding brackets under the desk: a hinged strut from the wall, a knee and a brace.
    for z in (DZ0 + 0.1, DZ1 - 0.1):
        wy = F + 0.25
        wx = -wall_x(wy, 0.01)
        dk.rbox(p, (wx + 0.012, wy, z), (0.025, 0.1, 0.07), "M_Steel", bevel=0.004)
        dk.bent_tube(p, [(wx + 0.02, wy, z), (x1 - 0.06, DESK_Y - 0.03, z)], 0.012, "M_Steel")
        p.cyl((x1 - 0.08, DESK_Y - 0.025, z - 0.03), (x1 - 0.08, DESK_Y - 0.025, z + 0.03), 0.01, "M_Steel", segs=10)
        p.cyl((x0 + 0.02, DESK_Y - 0.022, z), (x1 - 0.06, DESK_Y - 0.022, z), 0.008, "M_Steel", segs=8)

    # The radio set: a steel cabinet of three units, crackle-black fronts, with handles and screws.
    cz = (DZ0 + DZ1) * 0.5
    dk.rbox(p, ((RX0 + RX1) * 0.5 - 0.005, (RY0 + RY1) * 0.5, cz), (RX1 - RX0 - 0.01, RY1 - RY0, DZ1 - DZ0 - 0.02),
            "M_GreenPaint", bevel=0.012)
    # Top: a vented lid with a lip.
    for i in range(8):
        z = DZ0 + 0.15 + (DZ1 - DZ0 - 0.3) * i / 7
        dk.rbox(p, ((RX0 + RX1) * 0.5, RY1 + 0.002, z), (0.18, 0.004, 0.01), "M_Ink", bevel=0.0)
    # Cabinet feet and a strap to the wall.
    for z in (DZ0 + 0.05, DZ1 - 0.05):
        dk.rbox(p, ((RX0 + RX1) * 0.5, RY0 - 0.006, z), (0.25, 0.012, 0.05), "M_Ink", bevel=0.003)
    fr = Face(p, (RX1, 0.0, cz), -Z, X)     # a: -z (aft to fore, as seen facing port), b: y absolute
    # Receiver: the top unit, full width.
    rb0, rb1 = F + 1.3, RY1 - 0.02
    rb = (rb0 + rb1) * 0.5
    rw = DZ1 - DZ0 - 0.06
    fr.box(0.0, rb, rw, rb1 - rb0, 0.01, "M_Crackle", bevel=0.004)
    fr.screws4(0.0, rb, rw, rb1 - rb0, 0.01, inset=0.015)
    for sa in (-1, 1):
        fr.handle(sa * (rw * 0.5 - 0.035), rb - 0.08, rb + 0.08, 0.01)
    fr.tuning_dial(-0.2, rb + 0.005, 0.01, r=0.085)
    fr.label(-0.2, rb1 - 0.02, 0.01, "RECEIVER  E 381", size=0.01)
    fr.meter(0.08, rb + 0.06, 0.01, s=0.075, frac=0.62)
    fr.meter(0.18, rb + 0.06, 0.01, s=0.075, frac=0.3)
    for i, a in enumerate((0.05, 0.13, 0.21, 0.29)):
        fr.knob(a, rb - 0.075, 0.01, r=0.013 if i % 2 else 0.017)
        fr.label(a, rb - 0.112, 0.01, ("VOL", "BAND", "REGEN", "BFO")[i], size=0.007, w=0.045)
    fr.box(0.42, rb + 0.06, 0.09, 0.045, 0.004, "M_Ink", c=0.01, bevel=0.002)    # band window
    for k in range(5):
        fr.box(0.39 + 0.015 * k, rb + 0.06, 0.002, 0.03, 0.001, "M_DialFace", c=0.014, bevel=0.0)
    for i in range(4):
        fr.toggle(0.37 + 0.035 * i, rb - 0.02, 0.01, up=(i % 2 == 0))
    fr.jack(0.37, rb - 0.085, 0.01)
    fr.jack(0.4, rb - 0.085, 0.01)
    fr.lamp(0.47, rb - 0.085, 0.01, "M_LampGreen")
    # Transmitter: lower unit, forward end (the telephone board hangs in the middle).
    tb0, tb1 = RY0 + 0.03, F + 1.28
    tb = (tb0 + tb1) * 0.5
    ta = 0.43
    tw = 0.24
    fr.box(ta, tb, tw, tb1 - tb0, 0.01, "M_Crackle", bevel=0.004)
    fr.screws4(ta, tb, tw, tb1 - tb0, 0.01, inset=0.012)
    fr.label(ta, tb1 - 0.02, 0.01, "TRANSMITTER", size=0.009)
    fr.meter(ta - 0.05, tb1 - 0.08, 0.01, s=0.07, frac=0.5)
    fr.meter(ta + 0.05, tb1 - 0.08, 0.01, s=0.07, frac=0.18)
    # Valve window: a recess with a wire guard and four glowing valves behind it.
    vb = tb - 0.04
    fr.box(ta, vb, 0.17, 0.11, 0.004, "M_Ink", c=0.01, bevel=0.0)
    for i in range(4):
        va = ta - 0.06 + 0.04 * i
        base = fr.P(va, vb - 0.05, 0.0)
        dk.lathe_axis(p, [(0.0, 0.0), (0.011, 0.0), (0.011, 0.012), (0.0, 0.012)], base, Y, "M_Bakelite", segs=12)
        dk.lathe_axis(p, [(0.0, 0.012), (0.012, 0.012), (0.014, 0.03), (0.014, 0.07), (0.01, 0.085), (0.0, 0.09)], base, Y,
                      "M_Valve", segs=14)
    dk.wire_mesh(p, fr.P(ta - 0.085, vb - 0.055, 0.016), fr.r * 0.17, fr.u * 0.11, 10, 7, 0.0008, "M_Steel")
    for i in range(3):
        fr.knob(ta - 0.07 + 0.07 * i, tb0 + 0.04, 0.01, r=0.015)
    for sa in (-1, 1):
        fr.handle(ta + sa * (tw * 0.5 - 0.02), tb - 0.06, tb + 0.06, 0.01)
    # Power unit: lower aft end, with a big rotary switch and fuses.
    pa = -0.43
    fr.box(pa, tb, tw, tb1 - tb0, 0.01, "M_Crackle", bevel=0.004)
    fr.screws4(pa, tb, tw, tb1 - tb0, 0.01, inset=0.012)
    fr.label(pa, tb1 - 0.02, 0.01, "POWER", size=0.01)
    fr.meter(pa - 0.05, tb1 - 0.08, 0.01, s=0.07, frac=0.7)
    fr.gauge(pa + 0.055, tb1 - 0.08, 0.01, 0.034, frac=0.45, face="M_BlackEnamel", case="M_Gunmetal")
    # Rotary switch: a pointer knob over a ring of contacts.
    sw = fr.P(pa - 0.03, tb - 0.04, 0.01)
    dk.disc_ring(p, sw + X * 0.003, X, 0.0, 0.04, 0.003, "M_DialFace", segs=24)
    for i in range(7):
        d = dk.dial_dir(X, -1.6 + 3.2 * i / 6)
        dk.dome_rivet(p, sw + X * 0.003 + d * 0.032, X, 0.0035, "M_Brass")
    dk.knob(p, sw + X * 0.003, X, 0.014, "M_Bakelite", h=0.02)
    dk.rbox(p, sw + X * 0.018 + Y * 0.015, (0.008, 0.03, 0.006), "M_Bakelite", bevel=0.002)
    # Fuse holders.
    for i in range(3):
        q = fr.P(pa + 0.05 + 0.025 * (i - 1), tb - 0.05, 0.01)
        dk.lathe_axis(p, [(0.0, 0.0), (0.008, 0.0), (0.008, 0.02), (0.006, 0.024), (0.0, 0.024)], q, X, "M_Bakelite", segs=10)
    fr.lamp(pa + 0.05, tb - 0.1, 0.01, "M_LampRed")
    for sa in (-1, 1):
        fr.handle(pa + sa * (tw * 0.5 - 0.02), tb - 0.06, tb + 0.06, 0.01)
    # Middle: a blank panel behind the telephone board, louvred.
    fr.box(0.0, tb, 0.58, tb1 - tb0, 0.008, "M_Crackle", bevel=0.003)
    fr.louvres(0.0, tb - 0.08, 0.4, 0.08, 6, 0.008)
    fr.screws4(0.0, tb, 0.58, tb1 - tb0, 0.008, inset=0.012)

    # Cables: a bundle from the back of the set, up the window pier at ZP + 2, stepped in over the
    # cornice and on up the curve of the ceiling (clear of it) to a junction box, cleated to the
    # pier (art-polish-list.md item 9).
    pz = ZP + 2.0
    wx = -wall_x(F + 1.5, 0.03)
    for k, (dz, r) in enumerate(((-0.035, 0.008), (0.0, 0.01), (0.035, 0.007))):
        z = pz + dz
        o = 0.004 * k
        up_x = -wall_x(F + 2.15, 0.1) + o                       # inboard of the cornice and cove
        top_x = -wall_x(ROOF - 0.07, 0.07) + o                  # clear of the ceiling's curve
        dk.bent_tube(p, [(RX0 + 0.05, RY1 - 0.05, z), (RX0 + 0.05, RY1 + 0.04, z), (wx - o, F + 1.75, z),
                         (wx - o, F + 2.0, z), (up_x, F + 2.07, z), (up_x, F + 2.22, z), (top_x, ROOF - 0.07, z),
                         (-1.0, ROOF - 0.045, z)], r, "M_Ink", bend=0.05, segs=8)
    for y in (F + 1.8, F + 1.95):
        dk.rbox(p, (wx + 0.012, y, pz), (0.02, 0.025, 0.11), "M_Brass", bevel=0.003)
        for dz in (-0.05, 0.05):
            dk.dome_rivet(p, (wx + 0.022, y, pz + dz), X, 0.004, "M_Brass")
    jb = Vector((-1.0, ROOF - 0.035, pz))
    dk.rbox(p, jb, (0.14, 0.06, 0.14), "M_Gunmetal", bevel=0.008)
    dk.rbox(p, jb - Y * 0.032, (0.12, 0.004, 0.12), "M_Gunmetal", bevel=0.003)
    for sx in (-1, 1):
        for sz in (-1, 1):
            dk.hex_bolt(p, jb + Vector((sx * 0.05, -0.034, sz * 0.05)), -Y, 0.004, 0.003, "M_Steel")

    # Morse key on the desk: a base, a pivoted lever, a knob and the spring and contacts.
    kx, kz = -1.07, DZ0 + 0.55
    base = Vector((kx, DESK_Y + 0.015, kz))
    dk.rbox(p, base + Y * 0.006, (0.06, 0.012, 0.14), "M_Bakelite", bevel=0.004)
    for dz in (-0.035, 0.035):
        dk.rbox(p, base + Y * 0.025 + Z * dz, (0.04, 0.02, 0.008), "M_Brass", bevel=0.002)
    p.cyl(base + Y * 0.03 + Z * -0.04, base + Y * 0.03 + Z * 0.04, 0.003, "M_Brass", segs=8)
    lever_a = base + Y * 0.03 + Z * 0.07
    lever_b = base + Y * 0.04 + Z * -0.06
    dk.rbox(p, (lever_a + lever_b) * 0.5, (0.012, 0.008, (lever_a - lever_b).length), "M_Brass", bevel=0.002,
            rot=kit.basis_along(lever_a - lever_b) @ Matrix.Rotation(0.0, 3, "Z"))
    dk.lathe_axis(p, [(0.0, 0.0), (0.004, 0.0), (0.004, 0.008), (0.016, 0.01), (0.017, 0.018), (0.012, 0.022), (0.0, 0.023)],
                  lever_a + Y * 0.003, Y, "M_Bakelite", segs=16)
    dk.torus(p, base + Y * 0.025 + Z * 0.045, Y, 0.004, 0.0012, "M_Steel", segs=10, rsegs=4)
    p.cyl(base + Y * 0.012 + Z * 0.045, base + Y * 0.035 + Z * 0.045, 0.002, "M_Steel", segs=6)
    dk.bent_tube(p, [base + Z * -0.07 + Y * 0.006, base + Z * -0.12, Vector((RX1 + 0.02, DESK_Y + 0.01, kz - 0.12)),
                     Vector((RX1 + 0.005, F + 1.05, kz - 0.15))], 0.003, "M_Ink", bend=0.04, segs=6)

    # Headphones on a hook at the aft end of the set: headband, two cups, and the cord to a jack.
    hk = Vector((RX1 + 0.01, F + 1.24, DZ1 - 0.04))
    p.cyl(hk, hk + X * 0.05, 0.004, "M_Brass", segs=8)
    dk.lathe_axis(p, [(0.0, 0.0), (0.006, 0.0), (0.006, 0.008), (0.0, 0.01)], hk + X * 0.05, Y, "M_Brass", segs=8)
    band = []
    for i in range(13):
        t = math.pi * i / 12
        band.append(hk + X * 0.045 + Vector((0.0, -0.085 * (1 - math.sin(t)) - 0.003, -0.085 * math.cos(t))))
    dk.pipe_path(p, band, 0.005, "M_Steel", segs=8)
    for dz in (-0.088, 0.088):
        cup = hk + X * 0.045 + Vector((0.0, -0.1, dz))
        dk.lathe_axis(p, [(0.0, 0.0), (0.036, 0.0), (0.04, 0.008), (0.04, 0.02), (0.032, 0.028), (0.012, 0.032),
                          (0.0, 0.032)], cup, Z if dz < 0 else -Z, "M_Bakelite", segs=20)
        dk.torus(p, cup + (Z if dz < 0 else -Z) * -0.002, Z, 0.032, 0.008, "M_Leather", segs=20, rsegs=8)
    # The cord hangs in a loop below the cups and climbs to the receiver's phone jack.
    jack = fr.P(0.37, rb - 0.085, 0.016)
    dk.bent_tube(p, [hk + X * 0.045 + Vector((0.0, -0.13, 0.09)), hk + X * 0.06 + Vector((0.0, -0.3, 0.06)),
                     hk + X * 0.07 + Vector((0.0, -0.36, -0.08)), jack + Vector((0.04, -0.12, 0.02)),
                     jack + X * 0.03, jack], 0.0025, "M_Ink", bend=0.06, segs=6)

    # Log book open on the desk with a pencil, and the operator's desk lamp on a gooseneck.
    bc = Vector((-1.07, DESK_Y + 0.016, DZ0 + 0.95))
    rot = Matrix.Rotation(0.15, 3, "Y")
    for side in (-1, 1):
        dk.rbox(p, bc + rot @ Vector((0.0, 0.006, side * 0.085)), (0.2, 0.012, 0.165), "M_Paper", bevel=0.003, rot=rot)
        for i in range(9):
            dk.rbox(p, bc + rot @ Vector((-0.08 + 0.02 * i, 0.0125, side * 0.085)), (0.0012, 0.0004, 0.14), "M_Ink",
                    bevel=0.0, rot=rot)
    dk.rbox(p, bc + rot @ Vector((0.0, 0.002, 0.0)), (0.21, 0.004, 0.345), "M_RedEnamel", bevel=0.002, rot=rot)
    p.cyl(bc + rot @ Vector((0.02, 0.016, 0.05)), bc + rot @ Vector((-0.06, 0.016, 0.15)), 0.0035, "M_GreenPaint", segs=6)
    lb = Vector((RX1 + 0.04, DESK_Y + 0.015, DZ0 + 0.06))
    dk.lathe_axis(p, [(0.0, 0.0), (0.045, 0.0), (0.045, 0.01), (0.03, 0.02), (0.012, 0.025), (0.0, 0.025)], lb, Y, "M_Gunmetal",
                  segs=20)
    neck = [lb + Y * 0.02, lb + Y * 0.2, lb + Vector((0.08, 0.32, 0.05)), lb + Vector((0.18, 0.33, 0.1))]
    dk.bent_tube(p, neck, 0.006, "M_Gunmetal", bend=0.1, segs=8)
    for t in range(1, 12):
        q = dk.fillet(neck, 0.1)[min(int(t * len(dk.fillet(neck, 0.1)) / 12), len(dk.fillet(neck, 0.1)) - 1)]
        dk.torus(p, q, Y, 0.0065, 0.0015, "M_Gunmetal", segs=8, rsegs=4)
    shade = lb + Vector((0.19, 0.33, 0.105))
    sd = Vector((0.4, -1.0, 0.2)).normalized()
    dk.lathe_axis(p, [(0.0, -0.01), (0.015, -0.01), (0.02, 0.01), (0.05, 0.06), (0.055, 0.07), (0.05, 0.072),
                      (0.044, 0.064), (0.014, 0.014)], shade, sd, "M_GreenPaint", segs=24)
    dk.lathe_axis(p, [(0.0, 0.015), (0.02, 0.025), (0.022, 0.04), (0.0, 0.05)], shade, sd, "M_Bulb", segs=12)


# --- Fold-down chart table (starboard) ---------------------------------------------------------------
CZ0, CZ1 = ZP + 0.8, ZP + 2.0
CHART_Y = F + 0.9


def build_chart_table(p):
    x1 = wall_x(CHART_Y, 0.005)
    x0 = 0.95
    cz = (CZ0 + CZ1) * 0.5
    # Top with breadboard ends and a brass-bound outer edge, hinged to a wall cleat.
    dk.rbox(p, ((x0 + x1) * 0.5, CHART_Y, cz), (x1 - x0, 0.03, CZ1 - CZ0 - 0.06), "M_Wood", bevel=0.004)
    for z in (CZ0 + 0.03, CZ1 - 0.03):
        dk.rbox(p, ((x0 + x1) * 0.5, CHART_Y, z), (x1 - x0, 0.032, 0.06), "M_WoodDark", bevel=0.004)
    dk.rbox(p, (x0 + 0.004, CHART_Y, cz), (0.008, 0.036, CZ1 - CZ0), "M_Brass", bevel=0.002)
    for i in range(12):
        dk.dome_rivet(p, (x0, CHART_Y, CZ0 + 0.05 + (CZ1 - CZ0 - 0.1) * i / 11), -X, 0.003, "M_Brass")
    dk.rbox(p, (x1 - 0.015, CHART_Y - 0.035, cz), (0.03, 0.05, CZ1 - CZ0), "M_WoodDark", bevel=0.004)
    p.cyl((x1 - 0.03, CHART_Y - 0.012, CZ0), (x1 - 0.03, CHART_Y - 0.012, CZ1), 0.007, "M_Brass", segs=10)
    for i in range(10):
        z = CZ0 + 0.06 + (CZ1 - CZ0 - 0.12) * i / 9
        dk.rbox(p, (x1 - 0.04, CHART_Y - 0.012, z), (0.02, 0.003, 0.05), "M_Brass", bevel=0.0)
    # Fiddle rail on the outboard (aisle) edge, with gaps for chart corners.
    for z0, z1 in ((CZ0 + 0.06, cz - 0.05), (cz + 0.05, CZ1 - 0.06)):
        dk.rbox(p, (x0 + 0.02, CHART_Y + 0.025, (z0 + z1) * 0.5), (0.014, 0.02, z1 - z0), "M_WoodDark", bevel=0.004)
    # Folding legs: two hinged struts from the wall below, with knee joints and a locking stay.
    for z in (CZ0 + 0.1, CZ1 - 0.1):
        wy = F + 0.3
        wx = wall_x(wy, 0.01)
        dk.rbox(p, (wx - 0.012, wy, z), (0.025, 0.1, 0.07), "M_Steel", bevel=0.004)
        knee = Vector(((wx + x0) * 0.5 + 0.06, F + 0.62, z))
        dk.bent_tube(p, [(wx - 0.02, wy, z), knee], 0.011, "M_Steel")
        dk.bent_tube(p, [knee, (x0 + 0.08, CHART_Y - 0.02, z)], 0.011, "M_Steel")
        p.cyl(knee - Z * 0.02, knee + Z * 0.02, 0.016, "M_Steel", segs=12)
        p.cyl((x0 + 0.08, CHART_Y - 0.025, z - 0.025), (x0 + 0.08, CHART_Y - 0.025, z + 0.025), 0.012, "M_Steel", segs=10)

    # The chart: a sheet with printed coastline and grid, a pencil, parallel rule, dividers and weights.
    rot = Matrix.Rotation(0.09, 3, "Y")
    ccen = Vector(((x0 + x1) * 0.5 - 0.01, CHART_Y + 0.0155, cz - 0.05))
    dk.rbox(p, ccen, (0.48, 0.001, 0.75), "M_Paper", bevel=0.0, rot=rot)
    for i in range(7):
        dk.rbox(p, ccen + rot @ Vector((-0.21 + 0.07 * i, 0.0007, 0.0)), (0.0012, 0.0003, 0.72), "M_Alu", bevel=0.0, rot=rot)
    for i in range(10):
        dk.rbox(p, ccen + rot @ Vector((0.0, 0.0007, -0.33 + 0.0733 * i)), (0.45, 0.0003, 0.0012), "M_Alu", bevel=0.0, rot=rot)
    coast = []
    for i in range(30):
        t = i / 29
        coast.append(ccen + rot @ Vector((-0.2 + 0.4 * t + 0.03 * math.sin(t * 17.0), 0.0009,
                                          -0.05 + 0.18 * math.sin(t * 5.1) + 0.05 * math.sin(t * 13.0))))
    dk.pipe_path(p, coast, 0.0011, "M_Ink", segs=4)
    track = [ccen + rot @ Vector((-0.15, 0.0009, 0.3)), ccen + rot @ Vector((0.05, 0.0009, -0.05)),
             ccen + rot @ Vector((0.12, 0.0009, -0.3))]
    dk.pipe_path(p, track, 0.0009, "M_RedEnamel", segs=4)
    for q in track:
        dk.torus(p, q, Y, 0.008, 0.0008, "M_RedEnamel", segs=12, rsegs=4)
    # Parallel rule: two ebony bars on brass links.
    prc = ccen + Vector((0.05, 0.006, 0.18))
    prot = Matrix.Rotation(0.5, 3, "Y")
    for off in (-0.03, 0.03):
        dk.rbox(p, prc + prot @ Vector((off, 0.0, 0.0)), (0.035, 0.008, 0.38), "M_Ink", bevel=0.002, rot=prot)
        dk.rbox(p, prc + prot @ Vector((off - 0.012, 0.0045, 0.0)), (0.003, 0.001, 0.36), "M_Brass", bevel=0.0, rot=prot)
    for lz in (-0.12, 0.12):
        dk.rbox(p, prc + prot @ Vector((0.0, 0.006, lz)), (0.07, 0.003, 0.012), "M_Brass", bevel=0.001,
                rot=prot @ Matrix.Rotation(0.3, 3, "Y"))
    # Dividers: two tapered legs from a hinge, standing open on the chart.
    hinge = ccen + Vector((-0.12, 0.08, -0.15))
    for dz in (-0.05, 0.05):
        p.cyl(hinge, ccen + Vector((-0.12 + dz * 0.3, 0.001, -0.15 + dz)), 0.003, "M_Steel", segs=6, r2=0.0008)
    dk.lathe_axis(p, [(0.0, -0.006), (0.008, -0.006), (0.008, 0.006), (0.0, 0.006)], hinge, X, "M_Brass", segs=10)
    p.cyl(hinge, hinge + Y * 0.02, 0.002, "M_Brass", segs=6)
    # Pencil and chart weights (lead, leather-covered) on the corners.
    p.cyl(ccen + Vector((0.15, 0.004, -0.3)), ccen + Vector((0.2, 0.004, -0.15)), 0.0035, "M_RedEnamel", segs=6)
    for q in ((0.2, -0.36), (-0.2, 0.34)):
        dk.lathe_axis(p, [(0.0, 0.0), (0.03, 0.0), (0.032, 0.01), (0.025, 0.022), (0.0, 0.024)],
                      ccen + Vector((q[0], 0.0, q[1])), Y, "M_Leather", segs=16)
    # Chronometer in its box at the aft end of the table.
    bx = Vector((x1 - 0.13, CHART_Y + 0.015, CZ1 - 0.13))
    dk.rbox(p, bx + Y * 0.035, (0.14, 0.07, 0.14), "M_WoodDark", bevel=0.006)
    dk.rbox(p, bx + Y * 0.072, (0.145, 0.006, 0.145), "M_Wood", bevel=0.003)
    dk.dial_gauge(p, bx + Y * 0.075, Y, 0.05, 0.3, case_mat="M_Brass", numbers=False, red=False)
    for sx in (-1, 1):
        for sz in (-1, 1):
            dk.rbox(p, bx + Vector((sx * 0.07, 0.035, sz * 0.07)), (0.01, 0.07, 0.01), "M_Brass", bevel=0.002)

    # Chart lamp: clamped to the forward end of the table on a jointed brass arm, green shade.
    cb = Vector((x0 + 0.06, CHART_Y + 0.015, CZ0 + 0.06))
    dk.rbox(p, cb - Y * 0.03, (0.05, 0.09, 0.04), "M_Gunmetal", bevel=0.005)
    dk.lathe_axis(p, [(0.0, 0.0), (0.008, 0.0), (0.008, 0.02), (0.02, 0.022), (0.02, 0.03), (0.0, 0.03)],
                  cb - Y * 0.075, -Y, "M_Steel", segs=12)
    elbow = cb + Vector((0.08, 0.36, 0.0))
    head = elbow + Vector((0.12, 0.08, 0.22))
    for a_, b_ in ((cb + Y * 0.015, elbow), (elbow, head)):
        for dz in (-0.012, 0.012):
            p.cyl(Vector(a_) + Z * dz, Vector(b_) + Z * dz, 0.004, "M_Brass", segs=6)
    for q in (cb + Y * 0.015, elbow, head):
        p.cyl(q - Z * 0.02, q + Z * 0.02, 0.01, "M_Brass", segs=10)
    dk.torus(p, (cb + elbow) * 0.5 + Z * 0.0, Vector((0.0, 0.0, 1.0)), 0.012, 0.0015, "M_Steel", segs=8, rsegs=4)
    sd = Vector((0.2, -1.0, 0.35)).normalized()
    dk.lathe_axis(p, [(0.0, -0.03), (0.014, -0.03), (0.016, -0.01), (0.06, 0.05), (0.066, 0.062), (0.06, 0.064),
                      (0.054, 0.056), (0.012, 0.0), (0.0, 0.0)], head, sd, "M_GreenPaint", segs=28)
    dk.lathe_axis(p, [(0.0, 0.005), (0.02, 0.015), (0.022, 0.03), (0.0, 0.04)], head, sd, "M_Bulb", segs=12)
    dk.bent_tube(p, [head - sd * 0.03, elbow + Vector((0.0, 0.0, -0.03)), cb + Vector((-0.04, -0.05, -0.03)),
                     Vector((x0 + 0.02, F + 0.4, CZ0 + 0.02)), Vector((x0 + 0.1, F + 0.01, CZ0 - 0.1))], 0.0025, "M_Ink",
                 bend=0.06, segs=6)

    # Under the table: a chart chest of shallow drawers against the wall, with brass pulls.
    cx0 = 1.05
    cy0, cy1 = F + 0.02, F + 0.62
    ch_z0, ch_z1 = CZ0 + 0.7, CZ1 - 0.02
    cxw = wall_x(F + 0.62, 0.03)
    dk.rbox(p, ((cx0 + cxw) * 0.5, (cy0 + cy1) * 0.5, (ch_z0 + ch_z1) * 0.5), (cxw - cx0, cy1 - cy0, ch_z1 - ch_z0),
            "M_WoodDark", bevel=0.008)
    fc = Face(p, (cx0, 0.0, (ch_z0 + ch_z1) * 0.5), Z, -X)
    for i in range(5):
        b = cy0 + 0.06 + (cy1 - cy0 - 0.08) * i / 4.0 + 0.0
        fc.box(0.0, b, ch_z1 - ch_z0 - 0.04, 0.1, 0.008, "M_Wood", bevel=0.003)
        for sa in (-1, 1):
            fc.box(sa * 0.08, b, 0.05, 0.012, 0.012, "M_Brass", c=0.008, bevel=0.003)
        fc.box(0.0, b + 0.025, 0.05, 0.018, 0.002, "M_Brass", c=0.008, bevel=0.0)


# --- Seats ---------------------------------------------------------------------------------------------
SEAT_Z = ZP + 1.5
SEAT_Y = F + 0.49


def cushion(p, c, size, rot, mat="M_Leather", buttons=(3, 2), pipe=True, bevel=0.03):
    """An upholstered cushion: a soft rounded block, a piped seam round its face, buttons."""
    dk.rbox(p, c, size, mat, bevel=bevel, rot=rot, segments=3, puff=size[1] * 0.25, mid=6)
    w, h, d = size
    if pipe:
        ring = []
        inset = bevel * 0.7
        for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1), (-1, -1)):
            ring.append(Vector(c) + rot @ Vector((a * (w * 0.5 - inset), h * 0.5 - bevel * 0.05, b * (d * 0.5 - inset))))
        dk.bent_tube(p, ring, 0.004, mat, bend=bevel, segs=6, caps=False)
    nx, nz = buttons
    for i in range(nx):
        for j in range(nz):
            lx, lz = -w * 0.5 + w * (i + 0.5) / nx, -d * 0.5 + d * (j + 0.5) / nz
            crown = h * 0.25 * max(0.0, 1 - (lx / (w * 0.5)) ** 2) * max(0.0, 1 - (lz / (d * 0.5)) ** 2)
            q = Vector(c) + rot @ Vector((lx, h * 0.5 + crown - 0.006, lz))
            dk.lathe_axis(p, [(0.0, -0.004), (0.008, -0.004), (0.007, 0.002), (0.0, 0.004)], q, rot @ Vector((0, 1, 0)),
                          "M_WoodDark", segs=8)


def build_seat(p, sx):
    # A cantilever chair in bent steel tube: floor runners, the front bend up under the seat, and
    # the back posts; leather seat and back cushions, buttoned and piped.
    tube = 0.014
    for side in (-1, 1):
        x = sx + side * 0.205
        pts = [(x, F + tube, SEAT_Z + 0.24), (x, F + tube, SEAT_Z - 0.3), (x, SEAT_Y - 0.05, SEAT_Z - 0.22),
               (x, SEAT_Y - 0.05, SEAT_Z + 0.2), (x, F + 1.0, SEAT_Z + 0.3)]
        dk.bent_tube(p, pts, tube, "M_Steel", bend=0.09, segs=10)
        for z in (SEAT_Z + 0.2, SEAT_Z - 0.25):
            dk.lathe_axis(p, [(0.0, 0.0), (0.02, 0.0), (0.02, 0.008), (0.0, 0.008)], (x, F, z), Y, "M_Ink", segs=10)
    for y, z in ((F + tube, SEAT_Z + 0.24), (SEAT_Y - 0.05, SEAT_Z - 0.15), (SEAT_Y - 0.05, SEAT_Z + 0.15),
                 (F + 0.95, SEAT_Z + 0.29)):
        p.cyl((sx - 0.205, y, z), (sx + 0.205, y, z), tube * 0.8, "M_Steel", segs=8)
    cushion(p, (sx, SEAT_Y - 0.01, SEAT_Z), (0.46, 0.08, 0.46), Matrix.Identity(3))
    # Face (local +y) forward, height (local z) up, leaning back with the tube posts.
    back_rot = Matrix.Rotation(-math.pi / 2 + 0.12, 3, "X")
    back_c = Vector((sx, F + 0.8, SEAT_Z + 0.25))
    cushion(p, back_c, (0.44, 0.06, 0.36), back_rot, buttons=(3, 2))
    # Plywood shell behind the back cushion, screwed to the posts.
    dk.rbox(p, back_c + back_rot @ Vector((0.0, -0.038, 0.0)), (0.43, 0.012, 0.35), "M_WoodDark", bevel=0.005, rot=back_rot)
    for sxx in (-1, 1):
        for sz in (-1, 1):
            dk.dome_rivet(p, back_c + back_rot @ Vector((sxx * 0.19, -0.044, sz * 0.13)), back_rot @ Vector((0, -1, 0)),
                          0.005, "M_Steel")
    # Swivel-free, but a brass plate behind the back for the seat number.
    dk.rbox(p, (sx, F + 0.95, SEAT_Z + 0.3 + 0.012), (0.08, 0.025, 0.002), "M_Brass", bevel=0.0)


# --- Canvas bunk (overhead, port) ------------------------------------------------------------------------
def build_bunk(p):
    bx0, bx1 = -1.5, -0.8
    bz0, bz1 = ZR - 2.95, ZR - 1.05
    by = F + 2.05
    frame = [(bx0, by, bz0), (bx1, by, bz0), (bx1, by, bz1), (bx0, by, bz1), (bx0, by, bz0), (bx1, by, bz0)]
    dk.pipe_path(p, dk.fillet(frame, 0.06, 4)[:-4], 0.02, "M_Steel", segs=10, caps=True)
    # Canvas: a sagging sheet with a hem, grommets along the long sides.
    nx, nz = 8, 18
    inset = 0.09
    grid = []
    for i in range(nx + 1):
        row = []
        for j in range(nz + 1):
            u, v = i / nx, j / nz
            sag = 0.08 * math.sin(math.pi * u) * (0.6 + 0.4 * math.sin(math.pi * v)) + 0.008 * math.sin(v * 37.0) * math.sin(math.pi * u)
            row.append(p.v((bx0 + inset + (bx1 - bx0 - 2 * inset) * u, by - sag, bz0 + 0.06 + (bz1 - bz0 - 0.12) * v)))
        grid.append(row)
    for i in range(nx):
        for j in range(nz):
            p.face([grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]], "M_Canvas")
    for x in (bx0 + inset, bx1 - inset):
        p.cyl((x, by, bz0 + 0.06), (x, by, bz1 - 0.06), 0.006, "M_Canvas", segs=6)
    # Grommets and lacing: rope from each grommet over the frame tube and back to the next.
    n = 14
    for side, (xe, xf) in ((-1, (bx0 + inset, bx0)), (1, (bx1 - inset, bx1))):
        for k in range(n):
            z = bz0 + 0.12 + (bz1 - bz0 - 0.24) * k / (n - 1)
            dk.torus(p, (xe, by, z), Y, 0.008, 0.0025, "M_Brass", segs=10, rsegs=4)
            zn = z + (bz1 - bz0 - 0.24) / (n - 1) * 0.5
            dk.pipe_path(p, [(xe, by + 0.002, z), (xf, by + 0.025, (z + zn) * 0.5), (xf - side * 0.02, by - 0.02, zn),
                             (xe, by - 0.004, zn + 0.01)], 0.003, "M_Rope", segs=5)
    # End lashings across the short ends.
    for z0, zf in ((bz0 + 0.06, bz0), (bz1 - 0.06, bz1)):
        for k in range(6):
            x = bx0 + inset + (bx1 - bx0 - 2 * inset) * (k + 0.5) / 6
            dk.pipe_path(p, [(x, by, z0), (x + 0.02, by + 0.022, zf), (x + 0.03, by - 0.02, zf)], 0.003, "M_Rope", segs=5)
    # A folded grey blanket and a pillow at the forward end.
    dk.rbox(p, ((bx0 + bx1) * 0.5, by - 0.04, bz1 - 0.45), (0.46, 0.07, 0.5), "M_Wool", bevel=0.025, segments=3)
    for i in range(3):
        dk.rbox(p, ((bx0 + bx1) * 0.5, by - 0.04 + 0.036, bz1 - 0.65 + 0.15 * i), (0.462, 0.004, 0.012), "M_Wool",
                bevel=0.0015)
    dk.rbox(p, ((bx0 + bx1) * 0.5, by - 0.05, bz0 + 0.25), (0.4, 0.1, 0.26), "M_Canvas", bevel=0.045, segments=3)
    # Hangers: short chains from the frame corners up to eye plates on the roof frames.
    for x in (bx0 + 0.03, bx1 - 0.03):
        for z in (bz0 + 0.03, bz1 - 0.03):
            top = ROOF - 0.01
            dk.rbox(p, (x, top - 0.005, z), (0.07, 0.01, 0.05), "M_Steel", bevel=0.002)
            ylinks = int((top - by) / 0.035)
            for k in range(ylinks):
                y = by + 0.025 + k * 0.035
                dk.torus(p, (x, y, z), X if k % 2 else Z, 0.012, 0.0025, "M_Steel", segs=10, rsegs=4)


# --- Overhead tank, pipes and cable runs ---------------------------------------------------------------
def build_tank(p):
    tx, ty = 1.25, F + 2.15
    tz0, tz1 = ZP + 0.95, ZP + 3.45
    r = 0.18
    # A riveted tank with dished heads.
    prof = [(0.0, 0.0), (0.06, 0.004), (0.12, 0.018), (0.16, 0.04), (r, 0.075), (r, tz1 - tz0 - 0.075),
            (0.16, tz1 - tz0 - 0.04), (0.12, tz1 - tz0 - 0.018), (0.06, tz1 - tz0 - 0.004), (0.0, tz1 - tz0)]
    dk.lathe_axis(p, prof, (tx, ty, tz0), Z, "M_GreenPaint", segs=36)
    for z in (tz0 + 0.08, tz0 + (tz1 - tz0) * 0.5, tz1 - 0.08):
        dk.torus(p, (tx, ty, z), Z, r, 0.004, "M_GreenPaint", segs=36, rsegs=4)
        for i in range(28):
            t = math.tau * i / 28
            d = Vector((math.cos(t), math.sin(t), 0.0))
            dk.dome_rivet(p, Vector((tx, ty, z + 0.014)) + d * (r + 0.001), d, 0.004, "M_GreenPaint")
    # A longitudinal seam along the bottom with rivets.
    for i in range(40):
        z = tz0 + 0.1 + (tz1 - tz0 - 0.2) * i / 39
        dk.dome_rivet(p, (tx - 0.05, ty - r * 0.98 + 0.005, z), Vector((-0.28, -1.0, 0.0)), 0.004, "M_GreenPaint")
    # Straps with turnbuckles, hung from the roof.
    for z in (tz0 + 0.45, tz1 - 0.45):
        dk.torus(p, (tx, ty, z), Z, r + 0.008, 0.008, "M_Gunmetal", segs=36, rsegs=4)
        dk.lathe_axis(p, [(r + 0.002, -0.025), (r + 0.012, -0.025), (r + 0.012, 0.025), (r + 0.002, 0.025)], (tx, ty, z), Z,
                      "M_Gunmetal", segs=36, closed=True)
        for dx in (-1, 1):
            lug = Vector((tx + dx * (r + 0.02), ty + 0.02, z))
            dk.rbox(p, lug, (0.03, 0.05, 0.04), "M_Gunmetal", bevel=0.004)
            top = Vector((tx + dx * (r + 0.02) * 0.8, ROOF - 0.01, z))
            mid = (lug + top) * 0.5
            p.cyl(lug, mid - Y * 0.04, 0.007, "M_Steel", segs=8)
            p.cyl(mid + Y * 0.04, top, 0.007, "M_Steel", segs=8)
            dk.lathe_axis(p, [(0.0, -0.045), (0.013, -0.04), (0.013, 0.04), (0.0, 0.045)], mid, top - lug, "M_Brass", segs=6)
            dk.rbox(p, top, (0.05, 0.01, 0.06), "M_Steel", bevel=0.002)
    # Stencilled name, a filler cap on top, a sight glass, and the outlet valve aft.
    dk.text(p, "FRESH WATER  600 L", (tx - r * 0.72, ty - 0.02, (tz0 + tz1) * 0.5), Z, Vector((0.7, 0.7, 0.0)).normalized(),
            0.05, "M_DialFace", depth=0.0008)
    cap = Vector((tx - 0.05, ty + r * 0.98, tz0 + 0.7))
    dk.lathe_axis(p, [(0.0, -0.01), (0.04, -0.01), (0.04, 0.03), (0.05, 0.035), (0.05, 0.05), (0.0, 0.05)], cap,
                  Vector((-0.25, 1.0, 0.0)), "M_Brass", segs=16)
    gl0, gl1 = Vector((tx - r - 0.03, ty - 0.12, tz0 + 0.3)), Vector((tx - r - 0.03, ty + 0.12, tz0 + 0.3))
    p.cyl(gl0, gl1, 0.01, "M_Glass", segs=10)
    for q in (gl0, gl1):
        dk.rbox(p, q, (0.03, 0.025, 0.03), "M_Brass", bevel=0.004)
        p.cyl(q, q + X * 0.03, 0.006, "M_Brass", segs=8)
    out = Vector((tx, ty - 0.08, tz1 - 0.005))
    dk.bent_tube(p, [out, out + Z * 0.12, out + Vector((0.0, -0.2, 0.2)), Vector((tx, F + 1.65, ZR - 0.25)),
                     Vector((tx, F + 1.2, ZR - 0.15))], 0.018, "M_Copper", bend=0.08, segs=10)
    dk.flange(p, out + Z * 0.02, Z, 0.018, 0.04, 0.006, "M_Brass", bolts=4)
    dk.valve(p, out + Vector((0.0, -0.11, 0.17)), Vector((0.0, -0.7, 0.7)), Vector((-1.0, 0.0, 0.0)), 0.02)
    tap = Vector((tx, F + 1.2, ZR - 0.15))
    dk.lathe_axis(p, [(0.0, 0.0), (0.025, 0.0), (0.025, 0.05), (0.015, 0.07), (0.0, 0.07)], tap, -Y, "M_Brass", segs=14)
    p.cyl(tap - Y * 0.05, tap - Y * 0.05 - Z * 0.05, 0.008, "M_Brass", segs=8)
    dk.handwheel(p, tap + Vector((0.04, -0.03, 0.0)), X, 0.03, "M_RedEnamel", spokes=4, hub_mat="M_Brass")


def build_pipes(p):
    # Three pipe runs along the ceiling with flanged joints, saddle clamps and valves, and an
    # electrical conduit with junction boxes.
    runs = [(-0.35, F + 2.33, 0.028, "M_Steel"), (-0.46, F + 2.34, 0.02, "M_Copper"), (0.12, F + 2.33, 0.032, "M_GreenPaint")]
    for px, py, r, mat in runs:
        dk.pipe_path(p, [(px, py, ZP + 0.05), (px, py, ZR - 0.05)], r, mat, segs=14)
        z = ZP + 0.3
        k = 0
        while z < ZR - 0.2:
            # Saddle clamp: a strap over the pipe, two bolts, a hanger rod to the roof.
            dk.torus(p, (px, py, z), Z, r + 0.004, 0.004, "M_Gunmetal", segs=16, rsegs=4)
            dk.rbox(p, (px, py + r + 0.01, z), (r * 2 + 0.03, 0.01, 0.02), "M_Gunmetal", bevel=0.002)
            for sx in (-1, 1):
                dk.hex_bolt(p, (px + sx * (r + 0.01), py + r + 0.015, z), Y, 0.005, 0.004, "M_Steel")
            p.cyl((px, py + r + 0.015, z), (px, ROOF, z), 0.005, "M_Steel", segs=6)
            if k % 2 == 1:
                dk.flange(p, (px, py, z + 0.25), Z, r, r + 0.022, 0.006, "M_Gunmetal", bolts=6)
            z += 0.55
            k += 1
    # Valves on the steel and green runs.
    dk.valve(p, Vector((-0.35, F + 2.33, ZP + 1.6)), Z, -Y, 0.028)
    dk.valve(p, Vector((0.12, F + 2.33, ZP + 3.1)), Z, -Y, 0.032, wheel_mat="M_Brass")
    dk.valve(p, Vector((-0.46, F + 2.34, ZR - 0.9)), Z, Vector((-0.5, -1.0, 0.0)), 0.02)
    # Conduit along the starboard roof edge with junction boxes and drops to the lamps.
    cx = 0.62
    cy = ROOF - 0.03
    dk.pipe_path(p, [(cx, cy, ZP + 0.05), (cx, cy, ZR - 0.05)], 0.012, "M_Gunmetal", segs=8)
    for z in (ZP + 0.9, ZP + 2.4, ZR - 0.6):
        jb = Vector((cx, cy - 0.01, z))
        dk.rbox(p, jb, (0.09, 0.05, 0.09), "M_Gunmetal", bevel=0.006)
        dk.rbox(p, jb - Y * 0.027, (0.08, 0.004, 0.08), "M_Gunmetal", bevel=0.003)
        for sx in (-1, 1):
            for sz in (-1, 1):
                dk.hex_bolt(p, jb + Vector((sx * 0.032, -0.029, sz * 0.032)), -Y, 0.004, 0.003, "M_Steel")


def build_gauge_board(p):
    # Aft wall, port: a mahogany board with the car's ship's-service gauges, switches and a fuse box.
    gz = ZR - 0.03
    fb = Face(p, (-0.8, 0.0, gz), -X, -Z)    # facing forward: right is -x
    b0 = F + 1.5
    fb.box(0.0, b0, 0.9, 0.62, 0.025, "M_WoodDark", bevel=0.008)
    fb.box(0.0, b0, 0.86, 0.58, 0.004, "M_Wood", c=0.025, bevel=0.002)
    fb.screws4(0.0, b0, 0.9, 0.62, 0.025, inset=0.018, mat="M_Brass")
    names = ["GAS PRESS", "AIR TEMP", "WATER", "BATT V", "GEN A", "FUEL"]
    for i, (gx, gy) in enumerate(((-0.28, 0.14), (0.0, 0.14), (0.28, 0.14), (-0.28, -0.1), (0.0, -0.1), (0.28, -0.1))):
        r = 0.085 if i < 3 else 0.07
        fb.gauge(gx, b0 + gy, 0.029, r, frac=0.2 + 0.13 * i, face="M_BlackEnamel" if i >= 3 else "M_DialFace")
        fb.label(gx, b0 + gy - r - 0.022, 0.029, names[i], size=0.009, plate="M_Brass")
    for i in range(6):
        fb.toggle(-0.3 + 0.12 * i, b0 - 0.24, 0.029, up=i % 3 != 1)
    fb.label(0.0, b0 + 0.285, 0.029, "SHIP'S SERVICES", size=0.014, plate="M_Brass")
    # Copper gauge lines into the top of the board from the ceiling runs.
    for i, gx in enumerate((-0.28, 0.0, 0.28)):
        top = fb.P(gx, b0 + 0.31, 0.012)
        dk.bent_tube(p, [top, top + Y * 0.25 + Z * 0.0, top + Y * 0.42 - Z * (0.25 + 0.05 * i),
                         Vector((-0.46 if i < 2 else -0.35, F + 2.34, ZR - 0.6 - 0.1 * i))], 0.004, "M_Copper",
                     bend=0.06, segs=6)
    # Fuse box beside the board.
    fb.box(-0.62, F + 1.35, 0.2, 0.3, 0.06, "M_Gunmetal", bevel=0.008)
    fb.box(-0.62, F + 1.35, 0.18, 0.28, 0.004, "M_Gunmetal", c=0.06, bevel=0.003)
    fb.label(-0.62, F + 1.45, 0.064, "FUSES", size=0.012)
    for i in range(2):
        fb.box(-0.62 + (0.07 if i else -0.07), F + 1.3, 0.012, 0.03, 0.012, "M_Steel", c=0.064, bevel=0.003)
    for sa in (-1, 1):
        for sb in (-1, 1):
            fb.screw(-0.62 + sa * 0.08, F + 1.35 + sb * 0.13, 0.064)
    dk.bent_tube(p, [fb.P(-0.62, F + 1.5, 0.03), fb.P(-0.62, ROOF - 0.05, 0.03),
                     Vector((0.62, ROOF - 0.03, ZR - 0.05))], 0.012, "M_Gunmetal", bend=0.08, segs=8)


def build_crate(p):
    # Carrier-pigeon crate: slatted wood, a wire-mesh front with a hinged door, a strap handle.
    cx, cy, cz = -1.2, F + 0.2, ZR - 0.7
    sx, sy, sz = 0.5, 0.4, 0.6
    for ex in (-1, 1):
        for ey in (-1, 1):
            dk.rbox(p, (cx + ex * (sx * 0.5 - 0.016), cy, cz + ey * (sz * 0.5 - 0.016)), (0.032, sy, 0.032), "M_Wood",
                    bevel=0.004)
            dk.rbox(p, (cx + ex * (sx * 0.5 - 0.016), cy + ey * (sy * 0.5 - 0.016), cz), (0.032, 0.032, sz - 0.064),
                    "M_Wood", bevel=0.004)
            dk.rbox(p, (cx, cy + ey * (sy * 0.5 - 0.016), cz + ex * (sz * 0.5 - 0.016)), (sx - 0.064, 0.032, 0.032),
                    "M_Wood", bevel=0.004)
    # Slats on the back, top and ends, with gaps.
    for k in range(5):
        z = cz - sz * 0.5 + 0.06 + (sz - 0.12) * k / 4
        dk.rbox(p, (cx, cy + sy * 0.5 - 0.008, z), (sx - 0.06, 0.012, 0.07), "M_Wood", bevel=0.003)
        dk.rbox(p, (cx - sx * 0.5 + 0.008, cy, z), (0.012, sy - 0.06, 0.07), "M_Wood", bevel=0.003)
    for k in range(3):
        y = cy - sy * 0.5 + 0.07 + (sy - 0.14) * k / 2
        for ez in (-1, 1):
            dk.rbox(p, (cx, y, cz + ez * (sz * 0.5 - 0.008)), (sx - 0.06, 0.07, 0.012), "M_Wood", bevel=0.003)
    dk.rbox(p, (cx, cy - sy * 0.5 + 0.008, cz), (sx - 0.04, 0.012, sz - 0.04), "M_Wood", bevel=0.003)
    # Mesh front (inboard face) and a door frame with hinges and a hasp.
    fx = cx + sx * 0.5 - 0.006
    dk.wire_mesh(p, (fx, cy - sy * 0.5 + 0.03, cz - sz * 0.5 + 0.03), Vector((0.0, 0.0, sz - 0.06)),
                 Vector((0.0, sy - 0.06, 0.0)), 18, 12, 0.0012, "M_Steel")
    dc = Vector((fx + 0.008, cy + 0.0, cz + 0.08))
    for dy in (-0.09, 0.09):
        dk.rbox(p, dc + Y * dy, (0.012, 0.018, 0.24), "M_Wood", bevel=0.003)
    for dz in (-0.11, 0.11):
        dk.rbox(p, dc + Z * dz, (0.012, 0.2, 0.018), "M_Wood", bevel=0.003)
    for dy in (-0.06, 0.06):
        dk.rbox(p, dc + Vector((0.006, dy, -0.125)), (0.004, 0.03, 0.035), "M_Brass", bevel=0.001)
        p.cyl(dc + Vector((0.008, dy - 0.015, -0.13)), dc + Vector((0.008, dy + 0.015, -0.13)), 0.003, "M_Brass", segs=6)
    dk.rbox(p, dc + Vector((0.008, 0.0, 0.125)), (0.004, 0.025, 0.045), "M_Brass", bevel=0.001)
    dk.torus(p, dc + Vector((0.012, 0.0, 0.14)), X, 0.008, 0.002, "M_Brass", segs=10, rsegs=4)
    # Leather carry strap on top.
    dk.bent_tube(p, [(cx - 0.05, cy + sy * 0.5, cz - 0.12), (cx - 0.05, cy + sy * 0.5 + 0.07, cz - 0.08),
                     (cx - 0.05, cy + sy * 0.5 + 0.07, cz + 0.08), (cx - 0.05, cy + sy * 0.5, cz + 0.12)], 0.008,
                 "M_Leather", bend=0.04, segs=6)
    for dz in (-0.12, 0.12):
        dk.rbox(p, (cx - 0.05, cy + sy * 0.5 + 0.004, cz + dz), (0.035, 0.006, 0.03), "M_Brass", bevel=0.001)
    dk.text(p, "PIGEONS - LIVE", (cx + 0.0, cy + 0.05, cz - sz * 0.5 - 0.0005), Vector((-1.0, 0.0, 0.0)), Y, 0.04,
            "M_Ink", depth=0.0006)
    dk.text(p, "No 4", (cx + 0.0, cy - 0.04, cz - sz * 0.5 - 0.0005), Vector((-1.0, 0.0, 0.0)), Y, 0.05, "M_Ink",
            depth=0.0006)


def build_small_fittings(p):
    # Fire extinguisher on a wall bracket by the doorway, starboard of the partition.
    ex = Vector((1.15, F + 0.75, ZP + 0.12))
    dk.lathe_axis(p, [(0.0, 0.0), (0.06, 0.0), (0.065, 0.01), (0.065, 0.42), (0.055, 0.45), (0.03, 0.47), (0.018, 0.48),
                      (0.018, 0.52), (0.0, 0.52)], ex, Y, "M_RedEnamel", segs=24)
    dk.lathe_axis(p, [(0.0, 0.0), (0.024, 0.0), (0.024, 0.03), (0.016, 0.04), (0.0, 0.04)], ex + Y * 0.52, Y, "M_Brass",
                  segs=14)
    dk.bent_tube(p, [ex + Y * 0.54 + X * 0.02, ex + Y * 0.58 + X * 0.06, ex + Y * 0.4 + X * 0.09, ex + Y * 0.2 + X * 0.08],
                 0.006, "M_Ink", bend=0.04, segs=6)
    for y in (0.12, 0.36):
        dk.torus(p, ex + Y * y, Y, 0.068, 0.006, "M_Brass", segs=24, rsegs=4)
        dk.rbox(p, ex + Y * y - Z * 0.08, (0.03, 0.02, 0.03), "M_Brass", bevel=0.003)
    dk.text(p, "FIRE", ex + Y * 0.28 + Z * 0.066, X, Y, 0.035, "M_DialFace", depth=0.0008)
    # Aft wall, starboard: a first-aid locker and a coil of line on a cleat.
    fa = Face(p, (1.27, 0.0, ZR - 0.03), -X, -Z)
    fa.box(0.0, F + 1.55, 0.32, 0.28, 0.1, "M_DialFace", bevel=0.008)
    fa.box(0.0, F + 1.55, 0.3, 0.26, 0.004, "M_DialFace", c=0.1, bevel=0.003)
    fa.box(0.0, F + 1.57, 0.1, 0.03, 0.002, "M_RedEnamel", c=0.104, bevel=0.0)
    fa.box(0.0, F + 1.57, 0.03, 0.1, 0.002, "M_RedEnamel", c=0.104, bevel=0.0)
    fa.box(0.13, F + 1.55, 0.014, 0.05, 0.012, "M_Brass", c=0.104, bevel=0.003)
    for sb in (-1, 1):
        fa.box(-0.152, F + 1.55 + sb * 0.09, 0.012, 0.04, 0.008, "M_Brass", c=0.1, bevel=0.002)
    cleat = fa.P(0.0, F + 1.05, 0.0)
    dk.rbox(p, cleat + Vector((0.0, 0.0, -0.03)), (0.16, 0.025, 0.02), "M_Brass", bevel=0.006)
    for i in range(8):
        dk.torus(p, cleat + Vector((0.0, -0.11 - 0.004 * i, -0.05)), Z, 0.1 - 0.002 * (i % 3), 0.007, "M_Rope",
                 segs=28, rsegs=6)


# --- Walls, ceiling and aft bulkhead ------------------------------------------------------------------
def rivet_row(p, a, b, step, normal, r=0.0045, mat="M_CarPaint"):
    a, b = Vector(a), Vector(b)
    n = max(1, int((b - a).length / step))
    for i in range(n + 1):
        dk.dome_rivet(p, a + (b - a) * (i / n), normal, r, mat)


def build_walls(p):
    windows = kit.nav_windows()
    for side in (-1.0, 1.0):
        xw = side * W
        inward = Vector((-side, 0.0, 0.0))
        # Wainscot: a cream raised panel in each window bay, framed by wood stiles and rails, with a
        # bead moulding round each panel; a dado rail on top and a skirting where the belly curves in.
        y0, y1 = F + 0.44, F + 0.95
        dk.rbox(p, (xw - side * 0.012, y0, (ZP + ZR) * 0.5), (0.024, 0.04, ZR - ZP - 0.1), "M_WoodDark", bevel=0.006)
        dk.rbox(p, (xw - side * 0.02, y1 + 0.005, (ZP + ZR) * 0.5), (0.04, 0.035, ZR - ZP - 0.1), "M_WoodDark",
                bevel=0.008)
        for k in range(int(round(ZR - ZP))):
            zc = ZP + k + 0.5
            stile = ZP + k + (0.04 if k == 0 else 0.0)
            dk.rbox(p, (xw - side * 0.01, (y0 + y1) * 0.5, stile), (0.02, y1 - y0, 0.07), "M_WoodDark", bevel=0.005)
            pz0, pz1 = ZP + k + 0.08, ZP + k + 0.92
            py0, py1 = y0 + 0.05, y1 - 0.05
            dk.rbox(p, (xw - side * 0.008, (py0 + py1) * 0.5, zc), (0.016, py1 - py0, pz1 - pz0), "M_CarPaint", bevel=0.008,
                    segments=2)
            xb = xw - side * 0.017
            ring = [(xb, py0, pz0), (xb, py0, pz1), (xb, py1, pz1), (xb, py1, pz0), (xb, py0, pz0), (xb, py0, pz1)]
            dk.pipe_path(p, dk.fillet(ring, 0.01, 2)[:-3], 0.005, "M_Wood", segs=6)
        x_sk = side * (kit.shell_x_at(F + 0.07) - 0.012)
        dk.rbox(p, (x_sk, F + 0.07, (ZP + ZR) * 0.5), (0.024, 0.13, ZR - ZP - 0.1), "M_WoodDark", bevel=0.006)
        # Rivet rows along the curve of the belly, below the wainscot.
        for yy in (F + 0.22, F + 0.34):
            xr = side * (kit.shell_x_at(yy) - 0.002)
            nrm = Vector((-side, 0.15, 0.0)).normalized()
            rivet_row(p, (xr, yy, ZP + 0.1), (xr, yy, ZR - 0.1), 0.06, nrm)
        # Window jambs: wood trims up each side of the opening to the arch springing.
        for w0, w1 in windows:
            for z in (w0, w1):
                dk.rbox(p, (xw - side * 0.012, F + 1.0 + 0.39, z), (0.024, 0.78, 0.035), "M_Wood", bevel=0.005)
        # Piers between windows: a riveted cover plate with a brass coat hook on alternate piers.
        for k in range(1, int(round(ZR - ZP))):
            z = ZP + k
            dk.rbox(p, (xw - side * 0.006, F + 1.5, z), (0.012, 0.98, 0.24), "M_CarPaint", bevel=0.004)
            for dz in (-0.1, 0.1):
                rivet_row(p, (xw - side * 0.012, F + 1.06, z + dz), (xw - side * 0.012, F + 1.94, z + dz), 0.07, inward)
            if k % 2 == 1:
                hk = Vector((xw - side * 0.012, F + 1.72, z))
                dk.rbox(p, hk, (0.006, 0.05, 0.03), "M_Brass", bevel=0.002)
                dk.bent_tube(p, [hk, hk + inward * 0.05 + Y * 0.01, hk + inward * 0.06 + Y * 0.04], 0.004, "M_Brass",
                             bend=0.02, segs=6)
                dk.bent_tube(p, [hk - Y * 0.01, hk + inward * 0.045 - Y * 0.04, hk + inward * 0.06 - Y * 0.02], 0.004,
                             "M_Brass", bend=0.02, segs=6)
        # Cornice along the top of the window band.
        dk.rbox(p, (xw - side * 0.025, F + 2.12, (ZP + ZR) * 0.5), (0.05, 0.05, ZR - ZP - 0.1), "M_WoodDark", bevel=0.01)
        dk.rbox(p, (xw - side * 0.04, F + 2.09, (ZP + ZR) * 0.5), (0.03, 0.02, ZR - ZP - 0.1), "M_Wood", bevel=0.006)

    # Ceiling: rivet rows either side of each rib, and riveted seam straps along the ceiling.
    for k in range(1, int(round(ZR - ZP))):
        z = ZP + k
        for dz in (-0.045, 0.045):
            x = -1.25
            while x <= 1.25:
                in_hatch = kit.HZ0 - 0.1 < z < kit.HZ1 + 0.1 and 0.3 < x < 1.2
                if not in_hatch:
                    dk.dome_rivet(p, (x, ROOF - 0.001, z + dz), -Y, 0.0045, "M_CarPaint")
                x += 0.07
    for xs in (-0.85, 0.85):
        segs_ = [(ZP + 0.1, ZR - 0.1)] if xs < 0 else [(ZP + 0.1, kit.HZ0 - 0.12), (kit.HZ1 + 0.12, ZR - 0.1)]
        for za, zb in segs_:
            if zb - za < 0.1:
                continue
            dk.rbox(p, (xs, ROOF - 0.002, (za + zb) * 0.5), (0.05, 0.004, zb - za), "M_CarPaint", bevel=0.0015)
            for dx in (-0.014, 0.014):
                rivet_row(p, (xs + dx, ROOF - 0.004, za + 0.03), (xs + dx, ROOF - 0.004, zb - 0.03), 0.07, -Y, r=0.004)
    # Ventilator grilles in the ceiling, port and starboard of the lamp.
    for vx, vz in ((-0.62, ZP + 3.0), (0.4, ZP + 0.6)):
        fv = Face(p, (vx, ROOF, vz), X, -Y)
        fv.box(0.0, 0.0, 0.2, 0.14, 0.008, "M_Brass", bevel=0.003)
        for i in range(7):
            fv.box(0.0, -0.054 + 0.018 * i, 0.17, 0.008, 0.006, "M_BlackEnamel", c=0.008, bevel=0.0015)
        fv.screws4(0.0, 0.0, 0.2, 0.14, 0.008, inset=0.012, mat="M_Brass")

    # Aft bulkhead: wainscot to match the sides, a dado rail, and riveted seams above.
    zw = ZR - 0.004
    fa = Face(p, (0.0, 0.0, zw), -X, -Z)
    wx = kit.shell_x_at(F + 0.95) - 0.03
    fa.box(0.0, F + 0.955, wx * 2.0, 0.035, 0.04, "M_WoodDark", bevel=0.008)
    fa.box(0.0, F + 0.44, kit.shell_x_at(F + 0.44) * 2.0 - 0.06, 0.04, 0.024, "M_WoodDark", bevel=0.006)
    for i in range(4):
        a = -1.2 + 0.8 * i + 0.4
        fa.box(a, F + 0.695, 0.68, 0.41, 0.016, "M_CarPaint", bevel=0.008)
        b0, b1 = F + 0.49, F + 0.9
        ring = [fa.P(a - 0.34, b0, 0.017), fa.P(a + 0.34, b0, 0.017), fa.P(a + 0.34, b1, 0.017), fa.P(a - 0.34, b1, 0.017),
                fa.P(a - 0.34, b0, 0.017), fa.P(a + 0.34, b0, 0.017)]
        dk.pipe_path(p, dk.fillet(ring, 0.01, 2)[:-3], 0.005, "M_Wood", segs=6)
    for i in range(5):
        fa.box(-1.2 + 0.8 * i - 0.0 if i < 4 else 1.2, F + 0.695, 0.06, 0.47, 0.02, "M_WoodDark", bevel=0.005)
    for a in (-1.0, 0.0, 1.0):
        fa.box(a, (F + 1.0 + ROOF) * 0.5, 0.05, ROOF - F - 1.05, 0.004, "M_CarPaint", bevel=0.0015)
        for da in (-0.014, 0.014):
            rivet_row(p, fa.P(a + da, F + 1.02, 0.005), fa.P(a + da, ROOF - 0.05, 0.005), 0.07, -Z, r=0.004)
    fa.box(0.0, F + 2.0, 2.9, 0.05, 0.004, "M_CarPaint", bevel=0.0015)
    for db in (-0.014, 0.014):
        rivet_row(p, fa.P(-1.42, F + 2.0 + db, 0.005), fa.P(1.42, F + 2.0 + db, 0.005), 0.07, -Z, r=0.004)

    # Partition, nav side: an aneroid barometer over the door and a notice board, port.
    fp = Face(p, (0.0, 0.0, ZP + 0.04), X, Z)
    dk.disc_ring(p, fp.P(0.0, F + 2.24, 0.012), Z, 0.0, 0.15, 0.012, "M_WoodDark", segs=40)
    dk.torus(p, fp.P(0.0, F + 2.24, 0.014), Z, 0.15, 0.01, "M_WoodDark", segs=40, rsegs=6)
    dk.dial_gauge(p, fp.P(0.0, F + 2.24, 0.014), Z, 0.11, 0.55, case_mat="M_Brass", numbers=True, red=False)
    fp.label(0.0, F + 2.07, 0.014, "BAROMETER", size=0.011, plate="M_Brass")
    nb = (-1.0, F + 1.45)
    fp.box(nb[0], nb[1], 0.6, 0.45, 0.02, "M_WoodDark", bevel=0.006)
    fp.box(nb[0], nb[1], 0.54, 0.39, 0.004, "M_Leather", c=0.02, bevel=0.0)
    import random
    rnd = random.Random(7)
    for i in range(6):
        a = nb[0] - 0.19 + (i % 3) * 0.19 + rnd.uniform(-0.03, 0.03)
        b = nb[1] + (0.09 if i < 3 else -0.1) + rnd.uniform(-0.02, 0.02)
        ang = rnd.uniform(-0.12, 0.12)
        rot = fp.rot @ Matrix.Rotation(ang, 3, "Z")
        dk.rbox(p, fp.P(a, b, 0.026), (0.13, 0.17, 0.001), "M_Paper", bevel=0.0, rot=rot)
        for j in range(6):
            dk.rbox(p, fp.P(a, b + 0.05 - 0.02 * j, 0.0268) + fp.rot @ Vector((0.0, 0.0, 0.0)), (0.1 - 0.02 * (j % 2), 0.002, 0.0004),
                    "M_Ink", bevel=0.0, rot=rot)
        dk.lathe_axis(p, [(0.0, 0.0), (0.006, 0.0), (0.006, 0.003), (0.0, 0.004)], fp.P(a, b + 0.07, 0.027), Z,
                      "M_RedEnamel" if i % 2 else "M_Brass", segs=8)


def build(parts):
    p = parts["ControlCar_navcomms"]
    it = parts["ControlCar_interior"]
    # Curtain rails over the window band, with finials and rings; curtains half drawn.
    for side in (-1.0, 1.0):
        x = side * (W - 0.08)
        p.cyl((x, F + 2.06, ZP + 0.1), (x, F + 2.06, ZR - 0.1), 0.01, "M_Brass", 10)
        for z in (ZP + 0.1, ZR - 0.1):
            dk.lathe_axis(p, [(0.0, -0.025), (0.012, -0.02), (0.018, 0.0), (0.012, 0.02), (0.0, 0.025)], (x, F + 2.06, z),
                          Z, "M_Brass", segs=12)
            p.cyl((x, F + 2.06, z), (side * (W - 0.005), F + 2.06, z), 0.006, "M_Brass", 8)
        for cz in (ZP + 0.5, ZR - 1.6):
            kit.curtain(p, (x, F + 2.03, cz), (x, F + 1.08, cz), axis="z", length=0.6, folds=6, depth=0.05)
            for k in range(7):
                dk.torus(p, (x, F + 2.06, cz - 0.3 + 0.1 * k), Z, 0.016, 0.0025, "M_Brass", segs=12, rsegs=4)
            # Tie-back cord round the gathered curtain.
            dk.torus(p, (x, F + 1.45, cz), Y, 0.05, 0.004, "M_CarpetBorder", segs=16, rsegs=4)
    build_radio_desk(p)
    build_chart_table(p)
    for sx in (-0.75, 0.75):
        build_seat(p, sx)
    build_bunk(p)
    build_tank(p)
    build_pipes(p)
    build_gauge_board(p)
    build_crate(p)
    build_small_fittings(p)
    build_walls(p)
