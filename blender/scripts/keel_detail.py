"""Detail for the keel corridor (build_keel.py), M7 detail pass.

What build_keel draws as the structure, this adds as the ship's working insides along it:
  - girder members as real sections: angle chords, flat-bar lacing, gusset plates at every node
  - riveted joint plates where the A-frame legs meet the floor beam and the ridge
  - the services every keel carried, clipped to each frame:
      starboard base: an electrical cable tray (three cables) with a junction box per segment
      port base:      the fuel main (copper) and the water main (steel), flanged at each joint
      under the ridge: four control cables (elevator and rudder, up and back) over pulleys
                       at each frame, and the lighting conduit
  - frame fittings on the A-frame legs, facing the walkway: frame number plates at the main
    rings, fire extinguishers, telephone points, first-aid boxes, NO SMOKING placards
  - lamps: caged bulbs on a conduit drop with a junction box
Visual only, in ship space (Godot axes). All of it stays clear of the walkway (|x| < 0.35)
and of the space KeelBays fills beside it (cots to |x| 1.18 at 0.35 m, bags hung at |x| 0.95).
"""
import math

from mathutils import Matrix, Vector

import build_control_car as kit
import car_navcomms as nav
import detail_kit as dk
import girder_kit as gk
import gondola_detail as gd

X = Vector((1.0, 0.0, 0.0))
Y = Vector((0.0, 1.0, 0.0))
Z = Vector((0.0, 0.0, 1.0))

ALU = "M_KeelAlu"


def frame_of(x, y):
    """A rotation with columns x, y and x cross y (all normalised)."""
    x = Vector(x).normalized()
    y = Vector(y)
    y = (y - x * y.dot(x)).normalized()
    return Matrix((x, y, x.cross(y))).transposed()


# --- Members ----------------------------------------------------------------------------------
def angle(p, a, b, size, out, side, t=0.004, mat=ALU):
    """An angle (L) section from a to b: one leg `size` wide along `out`, the other along `side`."""
    a, b = Vector(a), Vector(b)
    d = b - a
    if d.length < 1e-4:
        return
    u = d.normalized()
    o = Vector(out)
    o = (o - u * o.dot(u)).normalized()
    s = Vector(side)
    s = (s - u * s.dot(u) - o * s.dot(o)).normalized()
    c = (a + b) * 0.5
    L = d.length
    p.box(c + o * (size * 0.5) + s * (t * 0.5), (size, t, L), mat, Matrix((o, s, u)).transposed())
    p.box(c + s * (size * 0.5) + o * (t * 0.5), (t, size, L), mat, Matrix((o, s, u)).transposed())


def flat_bar(p, a, b, w, t, plane_n, mat=ALU):
    """A flat bar from a to b, `w` wide in the plane whose normal is plane_n, `t` thick."""
    a, b = Vector(a), Vector(b)
    d = b - a
    if d.length < 1e-4:
        return
    u = d.normalized()
    n = Vector(plane_n)
    n = (n - u * n.dot(u)).normalized()
    wv = n.cross(u)
    p.box((a + b) * 0.5, (w, t, d.length), mat, Matrix((wv, n, u)).transposed())


def lattice(p, a, b, depth, up, chord=0.035, diag=0.016, mat=ALU, pitch=1.3):
    """A girder from a to b, `depth` deep along `up`: since the polish pass (art-polish-list.md
    item 1) every girder is one rolled aluminium beam with a line of large holes and lipped
    flanges (girder_kit.beam), joined to the next by riveted knees. `chord` is the flange width;
    `diag` and `pitch` are kept for the old Warren lattice's callers and ignored."""
    gk.beam(p, a, b, depth, up, mat=mat, flange=chord)


def rivet(p, c, n, r, mat):
    """A low-poly snap-head rivet (the keel has thousands)."""
    dk.lathe_axis(p, [(0.0, 0.0), (r, 0.0), (r * 0.7, r * 0.5), (0.0, r * 0.7)], c, n, mat, segs=6)


def joint_plate(p, c, n, right, w, h, rivets=6, mat=ALU):
    """A riveted joint plate on a node: c its centre, n out of it."""
    c, n = Vector(c), Vector(n).normalized()
    r = Vector(right)
    r = (r - n * r.dot(n)).normalized()
    u = n.cross(r)
    p.box(c, (w, h, 0.005), mat, Matrix((r, u, n)).transposed())
    cols = max(2, rivets // 2)
    for i in range(cols):
        for j in (-1, 1):
            q = c + r * (w * 0.8 * (i / (cols - 1) - 0.5)) + u * (j * h * 0.32) + n * 0.0025
            rivet(p, q, n, 0.006, mat)


# --- Services ---------------------------------------------------------------------------------
TRAY_X, TRAY_Y = 1.24, 0.47
PIPE_X = 1.3
FUEL_Y, WATER_Y = 0.24, 0.38
CABLE_X = (-0.13, -0.05, 0.05, 0.13)
CABLE_DROP = 0.42          # control cables below the apex
CONDUIT_X, CONDUIT_DROP = 0.22, 0.3


def services(p, s, first, last, side_ok, frames, keel_h, index=0):
    """The services along segment s (build_keel.Seg). side_ok[i]: that side's base is free (no
    gondola door). frames: the z (along s, -h..h) of the frames on this segment."""
    up = s.rot @ Y
    along = s.rot @ Z
    if side_ok[1]:
        # Starboard: cable tray, three lead-sheathed cables in it, a bracket at each frame.
        x = TRAY_X
        p.box(s.p(x, TRAY_Y - 0.03, 0.0), (0.12, 0.004, s.len), "M_Steel", s.rot)
        for e in (-1.0, 1.0):
            p.box(s.p(x + e * 0.06, TRAY_Y, 0.0), (0.004, 0.06, s.len), "M_Steel", s.rot)
        for k, cx in enumerate((-0.035, 0.0, 0.035)):
            p.cyl(s.p(x + cx, TRAY_Y - 0.015, -s.h), s.p(x + cx, TRAY_Y - 0.015, s.h), 0.011 + 0.002 * k,
                  "M_BlackEnamel" if k != 1 else "M_Leather", segs=6, caps=False)
        for zf in frames:
            p.box(s.p(x + 0.02, TRAY_Y - 0.05, zf), (0.18, 0.012, 0.03), "M_Steel", s.rot)
            p.box(s.p(x + 0.1, TRAY_Y - 0.12, zf), (0.012, 0.16, 0.03), "M_Steel", s.rot)
            for cx in (-0.035, 0.035):
                dk.hex_bolt(p, s.p(x + cx, TRAY_Y - 0.028, zf), up, 0.007, 0.006, "M_Steel")
        # A junction box mid-segment, with a cable gland down into the tray.
        if s.len > 1.6 and index % 3 == 0:
            f = nav.Face(p, s.p(x - 0.07, TRAY_Y + 0.16, 0.0), -along, -(s.rot @ X))
            f.box(0.0, 0.0, 0.16, 0.12, 0.07, "M_GreenPaint", c=-0.07, bevel=0.006)
            f.box(0.0, 0.0, 0.14, 0.1, 0.004, "M_GreenPaint", bevel=0.002)
            f.screws4(0.0, 0.0, 0.14, 0.1, 0.004)
            f.label(0.0, 0.03, 0.005, "LIGHTING", size=0.012)
            p.cyl(f.P(0.0, -0.06, -0.035), f.P(0.0, -0.13, -0.035), 0.012, "M_Brass", segs=8)
    if side_ok[0]:
        # Port: the fuel main and the water main, on saddle clips at each frame.
        x = -PIPE_X
        for y, r, mat in ((FUEL_Y, 0.02, "M_Copper"), (WATER_Y, 0.026, "M_Steel")):
            p.cyl(s.p(x, y, -s.h), s.p(x, y, s.h), r, mat, segs=10, caps=False)
            for e in ([-s.h] if first else []) + [s.h]:
                c = s.p(x, y, e - 0.02 if e > 0 else e + 0.02)
                dk.flange(p, c, along, r, r * 2.4, 0.016, mat, bolts=4)
            for zf in frames:
                c = s.p(x, y, zf)
                dk.torus(p, c, along, r + 0.006, 0.005, "M_Steel", segs=10, rsegs=4, arc=math.pi * 1.2, start=math.pi * 0.4)
                p.box(c + s.rot @ Vector((-0.05, 0.0, 0.0)), (0.06, 0.03, 0.02), "M_Steel", s.rot)
        # A stencilled band on each main, and a drain cock low on the water main.
        for y, body, mat in ((FUEL_Y, "FUEL", "M_RedEnamel"), (WATER_Y, "WATER", "M_GreenPaint")):
            dk.torus(p, s.p(x, y, 0.3), along, 0.031 if body == "WATER" else 0.025, 0.006, mat, segs=12, rsegs=4)
        if s.len > 1.6 and index % 4 == 2:
            dk.valve(p, s.p(x, WATER_Y, -0.4), along, Y, 0.026, mat="M_Brass", wheel_mat="M_RedEnamel")
    # Under the ridge: the control cables and the lighting conduit.
    for cx in CABLE_X:
        p.cyl(s.p(cx, keel_h - CABLE_DROP, -s.h), s.p(cx, keel_h - CABLE_DROP, s.h), 0.004, "M_Wire", segs=5, caps=False)
    for zf in frames:
        # Pulley bracket hung off the apex: a cross bar and a sheave for each cable.
        p.box(s.p(0.0, keel_h - CABLE_DROP + 0.09, zf), (0.36, 0.012, 0.05), "M_Steel", s.rot)
        for ex in (-0.17, 0.17):
            p.box(s.p(ex, keel_h - CABLE_DROP + 0.2, zf), (0.012, 0.24, 0.04), "M_Steel", s.rot)
        for cx in CABLE_X:
            c = s.p(cx, keel_h - CABLE_DROP + 0.04, zf)
            ax = s.rot @ X
            dk.lathe_axis(p, [(0.0, -0.012), (0.045, -0.012), (0.038, 0.0), (0.045, 0.012), (0.0, 0.012)], c, ax, "M_Brass",
                          segs=10)
            p.box(c + up * 0.025, (0.03, 0.05, 0.012), "M_Steel", s.rot)
    p.cyl(s.p(CONDUIT_X, keel_h - CONDUIT_DROP, -s.h), s.p(CONDUIT_X, keel_h - CONDUIT_DROP, s.h), 0.012, "M_Steel",
          segs=6, caps=False)
    for zf in frames:
        p.box(s.p(CONDUIT_X, keel_h - CONDUIT_DROP + 0.04, zf), (0.03, 0.08, 0.02), "M_Steel", s.rot)


def cable_labels(p, s, keel_h):
    """Tags on the control cables: which surface each one works."""
    for cx, body in zip(CABLE_X, ("ELEV UP", "ELEV DN", "RUD P", "RUD S")):
        c = s.p(cx, keel_h - CABLE_DROP - 0.03, 0.0)
        p.box(c, (0.004, 0.03, 0.07), "M_Brass", s.rot)
        dk.text(p, body, c + s.rot @ Vector((-0.0025, 0.0, 0.0)), -(s.rot @ Z), s.rot @ Y, 0.011, "M_Ink", depth=0.0005)


# --- Frame fittings ---------------------------------------------------------------------------
def leg_point(s, side, z, t, keel_h, half_w, inset=0.16):
    """A point on the inside face of an A-frame leg, t of the way from the base to the apex,
    and the leg's inward normal."""
    base = s.p(side * half_w, 0.0, z)
    apex = s.p(0.0, keel_h, z)
    d = apex - base
    across = s.rot @ Z
    inward = d.cross(across).normalized()
    if inward.dot(s.c - base) < 0.0:
        inward = -inward
    return base + d * t + inward * inset, inward


# The A-frame legs' inner face (girder_kit.beam: centre 0.07 in from the leg line, 0.12 deep).
LEG_FACE = 0.07 + 0.06 + 0.002


def leg_face_x(y, keel_h, half_w):
    """How far out from the centreline (segment-local x) the leg's inner face is at height y."""
    L = math.hypot(half_w, keel_h)
    return half_w * (1.0 - y / keel_h) - LEG_FACE * L / keel_h


def standoff(p, s, side, z, xb, y, keel_h, half_w, w=0.035):
    """A steel arm from a fitting's back (segment-local x = xb, height y) out to the leg's inner
    face, with a clamp plate on the leg's flange. Upright fittings on a sloping leg need these."""
    xf = leg_face_x(y, keel_h, half_w) - 0.004
    if xf - xb > 0.004:
        p.box(s.p(side * (xb + xf) * 0.5, y, z), (xf - xb, 0.022, w), "M_Steel", s.rot)
    tilt = Matrix.Rotation(side * math.atan2(half_w, keel_h), 3, "Z")
    p.box(s.p(side * (xf + 0.002), y, z), (0.004, 0.07, 0.05), "M_Steel", s.rot @ tilt)
    for dy in (-0.025, 0.025):
        q = s.p(side * (leg_face_x(y + dy, keel_h, half_w) - 0.008), y + dy, z + 0.015)
        dk.hex_bolt(p, q, s.rot @ Vector((-side, 0.0, 0.0)), 0.006, 0.005, "M_Steel")


def plate_basis(n, along):
    """Right and up on a plate facing n, right along the ship's axis as seen from the walkway."""
    n = Vector(n).normalized()
    right = Y.cross(n)
    if right.length < 1e-3:
        right = Vector(along)
    right.normalize()
    return right, n.cross(right).normalized()


def frame_number(p, s, side, z, number, keel_h, half_w):
    c, n = leg_point(s, side, z, 0.62, keel_h, half_w, inset=LEG_FACE + 0.003)
    right, up = plate_basis(n, s.rot @ Z)
    rot = Matrix((right, up, n)).transposed()
    dk.rbox(p, c, (0.2, 0.12, 0.006), "M_BlackEnamel", bevel=0.002, rot=rot)
    dk.text(p, "FRAME", c + up * 0.03 + n * 0.0035, right, up, 0.022, "M_DialFace", depth=0.0006)
    dk.text(p, str(number), c - up * 0.02 + n * 0.0035, right, up, 0.05, "M_DialFace", depth=0.0008)
    for a in (-0.085, 0.085):
        for b in (-0.045, 0.045):
            dk.dome_rivet(p, c + right * a + up * b + n * 0.003, n, 0.005, "M_Steel")


def extinguisher(p, s, side, z, keel_h, half_w):
    """Upright beside an A-frame leg, clear of it at the top (the leg leans in), on a standoff."""
    y0 = 0.012
    xb = leg_face_x(y0 + 0.6, keel_h, half_w) - 0.008
    xc = xb - 0.062
    flat = (s.rot @ Vector((-side, 0.0, 0.0))).normalized()
    foot = s.p(side * xc, y0, z)
    gd.fire_extinguisher(p, foot, flat)
    standoff(p, s, side, z, xc + 0.095, y0 + 0.32, keel_h, half_w)
    # It stands in a steel floor cup screwed to the boards.
    dk.lathe_axis(p, [(0.0, -0.012), (0.075, -0.012), (0.075, 0.04), (0.068, 0.04), (0.068, 0.0), (0.0, 0.0)], foot, Y,
                  "M_Steel", segs=16)


def phone_point(p, s, side, z, keel_h, half_w, label):
    yc = 0.4 * keel_h
    xb = leg_face_x(yc + 0.12, keel_h, half_w) - 0.006
    flat = (s.rot @ Vector((-side, 0.0, 0.0))).normalized()
    right, _ = plate_basis(flat, s.rot @ Z)
    c = s.p(side * (xb - 0.09), yc, z)
    f = nav.Face(p, c, right, flat)
    f.box(0.0, 0.0, 0.16, 0.24, 0.09, "M_BlackEnamel", c=-0.09, bevel=0.008)
    for y in (yc - 0.08, yc + 0.08):
        standoff(p, s, side, z, xb - 0.004, y, keel_h, half_w, w=0.03)
    f.box(0.0, 0.06, 0.12, 0.08, 0.004, "M_Brass", bevel=0.002)
    f.label(0.0, 0.06, 0.004, label, size=0.013, plate="M_Brass")
    # Handset on its cradle: earpiece and mouthpiece on a bakelite handle.
    f.box(0.0, -0.03, 0.04, 0.03, 0.02, "M_Steel", bevel=0.004)
    dk.bent_tube(p, [f.P(-0.06, -0.06, 0.03), f.P(-0.04, -0.03, 0.04), f.P(0.04, -0.03, 0.04), f.P(0.06, -0.06, 0.03)], 0.012,
                 "M_Bakelite", bend=0.025, segs=6)
    for a in (-0.065, 0.065):
        dk.lathe_axis(p, [(0.0, 0.0), (0.022, 0.0), (0.026, 0.02), (0.024, 0.024), (0.0, 0.022)], f.P(a, -0.07, 0.03), -f.u,
                      "M_Bakelite", segs=12)
    dk.bent_tube(p, [f.P(-0.065, -0.09, 0.03), f.P(-0.07, -0.13, 0.02), f.P(-0.04, -0.15, 0.0), f.P(-0.07, -0.11, 0.0)],
                 0.004, "M_BlackEnamel", bend=0.02, segs=4)
    f.knob(0.055, -0.1, 0.0, r=0.012)
    # Its cable up along the leg's inner face towards the conduit, clipped to it.
    hi, _ = leg_point(s, side, z, 0.85, keel_h, half_w, inset=LEG_FACE + 0.008)
    mid, _ = leg_point(s, side, z, 0.6, keel_h, half_w, inset=LEG_FACE + 0.008)
    dk.bent_tube(p, [f.P(0.0, 0.12, -0.045), mid, hi], 0.006, "M_BlackEnamel", bend=0.05, segs=4)


def first_aid(p, s, side, z, keel_h, half_w):
    yc = 0.42 * keel_h
    xb = leg_face_x(yc + 0.1, keel_h, half_w) - 0.006
    flat = (s.rot @ Vector((-side, 0.0, 0.0))).normalized()
    right, _ = plate_basis(flat, s.rot @ Z)
    f = nav.Face(p, s.p(side * (xb - 0.1), yc, z), right, flat)
    f.box(0.0, 0.0, 0.26, 0.2, 0.1, "M_DialFace", c=-0.1, bevel=0.01)
    for y in (yc - 0.06, yc + 0.06):
        standoff(p, s, side, z, xb - 0.004, y, keel_h, half_w, w=0.03)
    f.box(0.0, 0.0, 0.07, 0.022, 0.002, "M_RedEnamel", bevel=0.0)
    f.box(0.0, 0.0, 0.022, 0.07, 0.002, "M_RedEnamel", bevel=0.0)
    f.box(0.0, 0.0, 0.25, 0.005, 0.002, "M_Steel", bevel=0.0, c=-0.001)
    for a in (-0.1, 0.1):
        f.box(a, 0.1, 0.03, 0.012, 0.012, "M_Steel", bevel=0.002)
    f.label(0.0, -0.065, 0.001, "FIRST AID", size=0.014, plate="M_DialFace", ink="M_RedEnamel")


def placard(p, s, side, z, keel_h, half_w, body):
    c, n = leg_point(s, side, z, 0.5, keel_h, half_w, inset=LEG_FACE + 0.002)
    right, up = plate_basis(n, s.rot @ Z)
    rot = Matrix((right, up, n)).transposed()
    w = 0.04 + 0.6 * 0.03 * len(body)
    dk.rbox(p, c, (w, 0.06, 0.004), "M_RedEnamel", bevel=0.002, rot=rot)
    dk.text(p, body, c + n * 0.0025, right, up, 0.03, "M_DialFace", depth=0.0006)
    for a in (-w * 0.5 + 0.012, w * 0.5 - 0.012):
        dk.dome_rivet(p, c + right * a + n * 0.002, n, 0.004, "M_Steel")


# --- Lamp -------------------------------------------------------------------------------------
def lamp(p, pos, conduit_y):
    """A caged bulb on a conduit drop from the lighting conduit, with a junction box."""
    pos = Vector(pos)
    top = Vector((CONDUIT_X, conduit_y, pos.z))
    jb = Vector((0.0, conduit_y - 0.02, pos.z))
    dk.rbox(p, jb, (0.1, 0.06, 0.1), "M_Steel", bevel=0.008)
    dk.bolt_ring(p, jb - Y * 0.03, Y, 0.035, 4, 0.006, 0.004, "M_Steel")
    p.cyl(top, jb + X * 0.05, 0.012, "M_Steel", segs=6)
    p.cyl(jb - Y * 0.03, pos + Y * 0.02, 0.011, "M_Steel", segs=8)
    gd.caged_lamp(p, pos + Y * 0.02)
