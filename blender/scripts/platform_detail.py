"""Detail kit for the hull's gun platforms and end turrets (build_hull_internals.py).

Everything is in ship space (Godot axes: x starboard, y up, z aft) and built into a kit.Part.
  - ammo_rack: a steel rack of ready-use ammunition boxes, strapped in
  - signal_lamp: a shuttered signalling lamp on a post, with a yoke, sight and grip
  - speaking_tube: a pipe up through the deck ending in a brass mouthpiece with a chained cap
  - rope_coil, kit_bag, padeye, jackstay: the loose gear and the safety line
  - gun_ring: the bolted base ring under a gun pedestal
  - hatch: the coaming round a deck hatch and its lid, hinged, dogged and handled
  - rivet_line: snap-head rivets along a frame member
"""
import math

from mathutils import Matrix, Vector

import build_control_car as kit
import car_turret
import detail_kit as dk
import gondola_detail as gd
import keel_detail as kd

X = Vector((1.0, 0.0, 0.0))
Y = Vector((0.0, 1.0, 0.0))
Z = Vector((0.0, 0.0, 1.0))


def yaw(a):
    return Matrix.Rotation(a, 3, "Y")


def ammo_rack(p, c, rot, cols=2, rows=2):
    """Ready-use boxes in a rack on the deck at c (floor level): angle posts, a tray, a top frame
    and a canvas strap with a buckle across the front."""
    c = Vector(c)
    w = cols * 0.19 + 0.03
    h = rows * 0.255 + 0.05
    dk.rbox(p, c + rot @ Vector((0.0, 0.015, 0.0)), (w, 0.03, 0.4), "M_Gunmetal", bevel=0.004, rot=rot)
    for sx in (-1, 1):
        for sz in (-1, 1):
            q = c + rot @ Vector((sx * (w * 0.5 - 0.01), 0.0, sz * 0.19))
            kd.angle(p, q, q + Y * h, 0.025, rot @ Vector((-sx, 0.0, 0.0)), rot @ Vector((0.0, 0.0, -sz)), mat="M_Gunmetal")
            dk.hex_bolt(p, q + Y * 0.03 + rot @ Vector((-sx * 0.02, 0.0, 0.0)), Y, 0.007, 0.005, "M_Steel")
    for sz in (-1, 1):
        dk.rbox(p, c + rot @ Vector((0.0, h, sz * 0.19)), (w, 0.02, 0.02), "M_Gunmetal", bevel=0.003, rot=rot)
    for r in range(rows):
        for k in range(cols):
            bc = c + rot @ Vector((-w * 0.5 + 0.025 + 0.19 * (k + 0.5), 0.03 + 0.125 + 0.255 * r, 0.0))
            car_turret.ammo_box(p, bc, rot, stencil=(r == rows - 1))
    # Strap across the front face (local -z) with a buckle.
    for yy in (h * 0.35, h * 0.75):
        dk.rbox(p, c + rot @ Vector((0.0, yy, -0.2)), (w + 0.01, 0.04, 0.006), "M_Canvas", bevel=0.002, rot=rot)
        dk.rbox(p, c + rot @ Vector((w * 0.2, yy, -0.205)), (0.04, 0.05, 0.008), "M_Steel", bevel=0.002, rot=rot)


def signal_lamp(p, base, rot, tilt=0.15):
    """A signalling lamp on a deck post: drum body on a yoke, a shutter of louvres across the
    front, a cooling cap, a sighting tube on top and a pistol grip with the shutter trigger."""
    base = Vector(base)
    kit.Part.cyl(p, base, base + Y * 0.95, 0.028, "M_Gunmetal", segs=10)
    dk.lathe_axis(p, [(0.0, 0.0), (0.08, 0.0), (0.08, 0.015), (0.04, 0.03), (0.03, 0.06), (0.0, 0.06)], base, Y, "M_Gunmetal",
                  segs=14)
    dk.bolt_ring(p, base + Y * 0.015, Y, 0.065, 4, 0.008, 0.006, "M_Steel")
    pivot = base + Y * 1.05
    # Yoke.
    dk.rbox(p, pivot - Y * 0.1, (0.3, 0.025, 0.05), "M_Gunmetal", bevel=0.006, rot=rot)
    for sx in (-1, 1):
        dk.rbox(p, pivot + rot @ Vector((sx * 0.14, -0.04, 0.0)), (0.02, 0.14, 0.05), "M_Gunmetal", bevel=0.005, rot=rot)
        dk.knob(p, pivot + rot @ Vector((sx * 0.152, 0.0, 0.0)), rot @ Vector((sx, 0.0, 0.0)), 0.018, "M_Bakelite",
                skirt_mat="M_Alu")
    fwd = (rot @ Vector((0.0, math.sin(tilt), -math.cos(tilt)))).normalized()
    up = fwd.cross(rot @ X).normalized()
    if up.y < 0:
        up = -up
    back = pivot - fwd * 0.17
    dk.lathe_axis(p, [(0.0, 0.0), (0.06, 0.0), (0.1, 0.03), (0.115, 0.06), (0.115, 0.3), (0.125, 0.31), (0.125, 0.34),
                      (0.0, 0.34)], back, fwd, "M_BlackEnamel", segs=24)
    # Louvred shutter across the lens.
    front = back + fwd * 0.342
    side = fwd.cross(up).normalized()
    srot = Matrix((side, up, fwd)).transposed()
    for k in range(5):
        dk.rbox(p, front + up * (-0.08 + 0.04 * k), (0.2, 0.03, 0.006), "M_Gunmetal", bevel=0.001,
                rot=srot @ Matrix.Rotation(0.5, 3, "X"))
    dk.torus(p, front, fwd, 0.118, 0.01, "M_Brass", segs=24, rsegs=4)
    # Cooling cap, sight and grip.
    dk.lathe_axis(p, [(0.0, 0.0), (0.05, 0.0), (0.05, 0.03), (0.035, 0.05), (0.0, 0.05)], back + fwd * 0.12 + up * 0.115, up,
                  "M_BlackEnamel", segs=12)
    kit.Part.cyl(p, back + fwd * 0.04 + up * 0.15, back + fwd * 0.3 + up * 0.15, 0.012, "M_Brass", segs=8)
    for t in (0.06, 0.28):
        kit.Part.strut(p, back + fwd * t + up * 0.115, back + fwd * t + up * 0.15, 0.01, "M_Brass")
    g0 = back + fwd * 0.05 - up * 0.1
    dk.bent_tube(p, [g0, g0 - up * 0.04 - fwd * 0.02, g0 - up * 0.14 - fwd * 0.05], 0.016, "M_Bakelite", bend=0.03, segs=8)
    kit.Part.strut(p, g0 - up * 0.04 + fwd * 0.03, g0 - up * 0.07 + fwd * 0.04, 0.01, "M_Steel")
    # Its cable down the post.
    dk.bent_tube(p, [back - up * 0.05, back - up * 0.1 - fwd * 0.05, base + Y * 0.8 + rot @ Vector((0.03, 0.0, 0.03)),
                     base + Y * 0.08 + rot @ Vector((0.03, 0.0, 0.03))], 0.006, "M_BlackEnamel", bend=0.04, segs=5)


def speaking_tube(p, foot, out, height=1.15):
    """A speaking tube up through the deck: a pipe with a clamp to a stanchion, bending over to
    a brass mouthpiece facing `out`, its cap hanging on a chain."""
    foot = Vector(foot)
    out = Vector(out).normalized()
    top = foot + Y * height
    mouth = top + out * 0.12 - Y * 0.02
    dk.lathe_axis(p, [(0.0, 0.0), (0.06, 0.0), (0.06, 0.012), (0.035, 0.03), (0.0, 0.03)], foot, Y, "M_Brass", segs=14)
    dk.bent_tube(p, [foot, top - Y * 0.05, mouth], 0.022, "M_Brass", bend=0.08, segs=10)
    dk.lathe_axis(p, [(0.022, 0.0), (0.03, 0.02), (0.05, 0.06), (0.056, 0.075), (0.05, 0.08), (0.0, 0.08)], mouth, out,
                  "M_Brass", segs=16)
    dk.torus(p, mouth + out * 0.08, out, 0.05, 0.006, "M_Brass", segs=16, rsegs=4)
    cap = mouth + out * 0.05 - Y * 0.17
    dk.lathe_axis(p, [(0.0, 0.0), (0.05, 0.0), (0.05, 0.02), (0.02, 0.03), (0.02, 0.05), (0.0, 0.055)], cap, -Y,
                  "M_Brass", segs=14)
    dk.chain(p, mouth + out * 0.02 - Y * 0.05, cap + Y * 0.01, 0.025, 0.003, "M_Brass", segs=8, rsegs=3)
    for t in (0.3, 0.7):
        dk.torus(p, foot + Y * height * t, Y, 0.027, 0.006, "M_Steel", segs=12, rsegs=4)


def rope_coil(p, c, r=0.17, turns=4, mat="M_Rope"):
    """A coil of rope flaked down on the deck, its tail trailing."""
    c = Vector(c)
    for k in range(turns):
        dk.torus(p, c + Y * (0.012 + 0.017 * k) + X * 0.006 * k, Y, r - 0.008 * k, 0.012, mat, segs=20, rsegs=5)
    tail = c + X * (r + 0.01) + Y * 0.012
    dk.bent_tube(p, [tail, tail + X * 0.15 + Z * 0.05, tail + X * 0.25 - Z * 0.08], 0.012, mat, bend=0.05, segs=5)


def kit_bag(p, c, rot):
    """A canvas kit bag standing on the deck, its neck drawn tight, a strap round it."""
    c = Vector(c)
    dk.lathe_axis(p, [(0.0, 0.0), (0.14, 0.0), (0.17, 0.04), (0.175, 0.3), (0.15, 0.4), (0.06, 0.46), (0.045, 0.5),
                      (0.065, 0.54), (0.0, 0.55)], c, Y, "M_Olive", segs=16)
    dk.torus(p, c + Y * 0.47, Y, 0.05, 0.008, "M_Rope", segs=12, rsegs=4)
    dk.torus(p, c + Y * 0.22, Y, 0.177, 0.006, "M_Leather", segs=20, rsegs=3)
    dk.rbox(p, c + rot @ Vector((0.0, 0.22, -0.178)), (0.04, 0.035, 0.01), "M_Brass", bevel=0.002, rot=rot)


def padeye(p, c, along=Z):
    c = Vector(c)
    dk.rbox(p, c + Y * 0.004, (0.06, 0.008, 0.08), "M_Steel", bevel=0.002)
    dk.torus(p, c + Y * 0.035, Vector(along).cross(Y).normalized(), 0.022, 0.006, "M_Steel", segs=10, rsegs=4)


def jackstay(p, a, b):
    """The safety line a -> b between two padeyes: a wire with a turnbuckle, and a harness clip
    riding on it."""
    a, b = Vector(a), Vector(b)
    padeye(p, a, b - a)
    padeye(p, b, b - a)
    lo, hi = a + Y * 0.05, b + Y * 0.05
    kit.Part.strut(p, lo, hi, 0.008, "M_Steel")
    d = (hi - lo).normalized()
    dk.lathe_axis(p, [(0.0, -0.08), (0.008, -0.08), (0.014, -0.05), (0.014, 0.05), (0.008, 0.08), (0.0, 0.08)],
                  lo.lerp(hi, 0.85), d, "M_Brass", segs=6)
    clip = lo.lerp(hi, 0.4)
    dk.torus(p, clip, d.cross(Y).normalized(), 0.03, 0.006, "M_Steel", segs=12, rsegs=4)
    dk.bent_tube(p, [clip - Y * 0.03, clip - Y * 0.04 + d * 0.1, clip - Y * 0.045 + d * 0.3], 0.012, "M_Canvas", bend=0.04,
                 segs=4)


def gun_ring(p, c, r_in=0.14, r_out=0.42):
    """The bolted base ring the gun's pedestal stands on."""
    c = Vector(c)
    dk.disc_ring(p, c + Y * 0.01, Y, r_in, r_out, 0.02, "M_Gunmetal", segs=36)
    dk.disc_ring(p, c + Y * 0.028, Y, r_in, r_in + 0.06, 0.016, "M_Gunmetal", segs=24)
    dk.bolt_ring(p, c + Y * 0.02, Y, r_out - 0.04, 12, 0.012, 0.008, "M_Steel")


def hatch(p, hx0, hx1, hz0, hz1, y, lid_angle=math.radians(18), coaming_mat="M_Steel"):
    """A deck hatch: a coaming round the hole with a lip and corner gussets, and its lid hinged
    on the aft edge (+z) and thrown open to lid_angle: a dished panel with stiffeners, a seal,
    hinge knuckles, four dogs and a grab handle on the underside."""
    cx = (hx0 + hx1) * 0.5
    w, d = hx1 - hx0, hz1 - hz0
    for zz in (hz0, hz1):
        dk.rbox(p, (cx, y + 0.05, zz), (w + 0.06, 0.1, 0.03), coaming_mat, bevel=0.006)
        dk.rbox(p, (cx, y + 0.1, zz), (w + 0.08, 0.012, 0.05), coaming_mat, bevel=0.003)
    for xx in (hx0, hx1):
        dk.rbox(p, (xx, y + 0.05, (hz0 + hz1) * 0.5), (0.03, 0.1, d), coaming_mat, bevel=0.006)
        dk.rbox(p, (xx, y + 0.1, (hz0 + hz1) * 0.5), (0.05, 0.012, d + 0.08), coaming_mat, bevel=0.003)
    # Dog wedges on the coaming.
    for xx in (hx0, hx1):
        for zz in (hz0 + 0.2, hz1 - 0.2):
            sx = -1 if xx == hx0 else 1
            dk.rbox(p, (xx + sx * 0.03, y + 0.06, zz), (0.025, 0.04, 0.05), coaming_mat, bevel=0.004)
    # Lid, hinged along the aft edge.
    hinge = Vector((cx, y + 0.11, hz1 + 0.02))
    a = lid_angle
    along = Vector((0.0, math.sin(a), math.cos(a)))         # from the hinge out to the lid's free edge
    normal = Vector((0.0, math.cos(a), -math.sin(a)))       # the lid's outer face when shut faced +y
    rot = Matrix((X, normal, along)).transposed()
    lc = hinge + along * (d * 0.5 + 0.03) - normal * 0.015
    dk.rbox(p, lc, (w + 0.04, 0.03, d + 0.04), "M_Steel", bevel=0.01, rot=rot)
    dk.rbox(p, lc + normal * 0.02, (w - 0.1, 0.012, d - 0.1), "M_Steel", bevel=0.012, rot=rot)
    for k in (-1, 1):
        dk.rbox(p, lc - normal * 0.025 + X * k * w * 0.22, (0.025, 0.03, d - 0.05), "M_Steel", bevel=0.004, rot=rot)
    # Seal round the underside.
    for sx in (-1, 1):
        dk.rbox(p, lc - normal * 0.017 + X * sx * (w * 0.5 - 0.02), (0.015, 0.008, d - 0.02), "M_BlackEnamel", bevel=0.002,
                rot=rot)
    for sz in (-1, 1):
        dk.rbox(p, lc - normal * 0.017 + along * sz * (d * 0.5 - 0.02), (w - 0.02, 0.008, 0.015), "M_BlackEnamel",
                bevel=0.002, rot=rot)
    # Hinges: knuckles on a pin.
    kit.Part.cyl(p, hinge - X * (w * 0.5 - 0.02), hinge + X * (w * 0.5 - 0.02), 0.008, "M_Steel", segs=8)
    for sx in (-1, 1):
        for kx in (0.0, 0.06):
            q = hinge + X * sx * (w * 0.32 + kx)
            kit.Part.cyl(p, q - X * 0.025, q + X * 0.025, 0.018, "M_Steel", segs=10)
        dk.rbox(p, hinge + X * sx * w * 0.35 + along * 0.08 + normal * 0.012, (0.1, 0.008, 0.14), "M_Steel", bevel=0.002,
                rot=rot)
    # Dogs (wing handles) on the outer face near the free edge, and a grab handle underneath.
    for sx in (-1, 1):
        for t in (0.3, 0.8):
            q = hinge + along * (d * t) + X * sx * (w * 0.5 - 0.06) + normal * 0.02
            dk.lathe_axis(p, [(0.0, 0.0), (0.015, 0.0), (0.015, 0.02), (0.0, 0.025)], q, normal, "M_Steel", segs=8)
            dk.rbox(p, q + normal * 0.03, (0.07, 0.012, 0.016), "M_Steel", bevel=0.004, rot=rot)
    g = hinge + along * (d * 0.55) - normal * 0.035
    dk.bent_tube(p, [g - X * 0.1, g - X * 0.08 - normal * 0.05, g + X * 0.08 - normal * 0.05, g + X * 0.1], 0.01, "M_Steel",
                 bend=0.02, segs=6)


def rivet_line(p, a, b, pitch, n, r=0.006, mat="M_Steel"):
    a, b = Vector(a), Vector(b)
    m = max(1, round((b - a).length / pitch))
    for k in range(m + 1):
        kd.rivet(p, a.lerp(b, k / m), n, r, mat)


def caged_lamp_arm(p, top, inward):
    """A lamp on a bracket off a stanchion head: the arm reaches inward and the lamp hangs below."""
    top = Vector(top)
    inward = Vector(inward).normalized()
    tip = top + inward * 0.22 + Y * 0.08
    dk.bent_tube(p, [top - Y * 0.04, top + Y * 0.08, tip], 0.012, "M_Steel", bend=0.05, segs=6)
    gd.caged_lamp(p, tip - Y * 0.02)
