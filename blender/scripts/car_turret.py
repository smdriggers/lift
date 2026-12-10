"""Chin-turret tub, hangers and access shaft, and the ladder kit (build_control_car calls these).

M7 detail pass (zeppelin-blender-brief.md §1, chin turret): a riveted tub with an inner frame,
a padded coaming, a treadplate floor and the gun's mounting ring; ready-use ammunition in racks;
streamlined hangers with clevis ends and bracing wires up to the hull; the access shaft from the
keel with its ladder. The grey-box keeps the collision (ShipGreybox._build_turret_pit).

Godot ship space throughout.
"""
import math

from mathutils import Matrix, Vector

import build_control_car as kit
import detail_kit as dk

X = Vector((1.0, 0.0, 0.0))
Y = Vector((0.0, 1.0, 0.0))
Z = Vector((0.0, 0.0, 1.0))


# --- Ladder -------------------------------------------------------------------------------------------
def ladder(p, x, z, y0, y1, facing=Z, wall_gap=0.12, width=0.44, bracket_from=None):
    """A steel ladder: channel-section stiles, round rungs with grip rings, standoff brackets back
    to the wall (behind, along -facing) and grab-hoop tops. Stays where the old kit ladder was."""
    f = Vector(facing).normalized()
    side = Y.cross(f).normalized()
    c0 = Vector((x, 0.0, z))
    hw = width * 0.5
    for s in (-1, 1):
        base = c0 + side * s * hw
        # Channel: a web facing sideways and two flanges.
        mid = Vector((base.x, (y0 + y1) * 0.5, base.z))
        rot = Matrix((side, Y, f)).transposed()
        dk.rbox(p, mid + side * s * 0.0, (0.008, y1 - y0, 0.06), "M_Steel", bevel=0.002, rot=rot)
        for fo in (-0.027, 0.027):
            dk.rbox(p, mid + f * fo - side * s * 0.012, (0.03, y1 - y0, 0.006), "M_Steel", bevel=0.002, rot=rot)
        # Foot plate and a top cap.
        dk.rbox(p, Vector((base.x, y0 + 0.004, base.z)), (0.06, 0.008, 0.09), "M_Steel", bevel=0.002)
        dk.rbox(p, Vector((base.x, y1 + 0.004, base.z)), (0.04, 0.008, 0.07), "M_Brass", bevel=0.002)
    # Rungs every 0.3 m, with knurled grip rings.
    y = y0 + 0.3
    while y < y1 - 0.05:
        a = c0 + Y * y - side * (hw - 0.004)
        b = c0 + Y * y + side * (hw - 0.004)
        p.cyl(a, b, 0.016, "M_Steel", segs=10)
        for k in range(1, 8):
            q = a + (b - a) * (k / 8)
            dk.torus(p, q, side, 0.0165, 0.0018, "M_Steel", segs=10, rsegs=4)
        for s in (-1, 1):
            dk.hex_bolt(p, c0 + Y * y + side * s * (hw + 0.004), side * s, 0.009, 0.006, "M_Steel")
        y += 0.3
    # Standoff brackets to the wall behind every 0.9 m.
    y = y0 + 0.45
    while bracket_from is not None and y < bracket_from + 0.15:
        y += 0.9
    while y < y1 - 0.2:
        for s in (-1, 1):
            q = c0 + Y * y + side * s * hw
            dk.rbox(p, q - f * (wall_gap * 0.5 + 0.03), (0.008, 0.05, wall_gap), "M_Steel", bevel=0.002,
                    rot=Matrix((side, Y, f)).transposed())
            dk.rbox(p, q - f * (wall_gap + 0.03), (0.06, 0.07, 0.008), "M_Steel", bevel=0.002,
                    rot=Matrix((side, Y, f)).transposed())
        y += 0.9


# --- Turret tub -----------------------------------------------------------------------------------------
def ammo_box(p, c, rot, stencil=True):
    c = Vector(c)
    dk.rbox(p, c, (0.16, 0.24, 0.34), "M_Olive", bevel=0.008, rot=rot)
    for k in range(3):
        dk.rbox(p, c + rot @ Vector((-0.081, -0.08 + 0.08 * k, 0.0)), (0.004, 0.012, 0.3), "M_Olive", bevel=0.002, rot=rot)
    dk.rbox(p, c + rot @ Vector((0.0, 0.125, 0.0)), (0.17, 0.02, 0.35), "M_Olive", bevel=0.006, rot=rot)
    dk.rbox(p, c + rot @ Vector((-0.087, 0.09, 0.0)), (0.008, 0.05, 0.05), "M_GunSteel", bevel=0.002, rot=rot)
    pts = [c + rot @ Vector(q) for q in ((-0.0, 0.135, -0.08), (0.0, 0.16, -0.06), (0.0, 0.16, 0.06), (0.0, 0.135, 0.08))]
    dk.bent_tube(p, pts, 0.006, "M_GunSteel", bend=0.015)
    if stencil:
        dk.text(p, "13MM", c + rot @ Vector((-0.0815, -0.02, 0.0)), rot @ Vector((0.0, 0.0, 1.0)), rot @ Y, 0.03,
                "M_DialFace", depth=0.0006)


def build_turret(parts):
    p = parts["ChinTurret_mount"]
    TY, TZ = kit.TY, kit.TZ
    R = kit.TUB_RADIUS
    WALL = kit.TUB_WALL
    zc = TZ + 0.2
    keel_y = kit.keel_floor_y(TZ)
    hull_y = keel_y - kit.KEEL_FLOOR_OFFSET
    r_in = R - 0.04
    r_out = R + 0.04
    C = Vector((0.0, 0.0, zc))
    # Shell: the faired bowl, the cylindrical wall and a rolled rim.
    prof = [(0.0, TY - 0.62), (0.6, TY - 0.6), (1.1, TY - 0.5), (1.45, TY - 0.33), (r_out - 0.02, TY - 0.12), (r_out, TY + 0.02),
            (r_out, TY + WALL - 0.04), (r_out + 0.02, TY + WALL), (r_in, TY + WALL), (r_in, TY - 0.01), (0.0, TY - 0.01)]
    p.lathe(prof, (0.0, zc), "M_CarSkin", 64)
    dk.torus(p, C + Y * (TY + WALL + 0.01), Y, R, 0.035, "M_CarSkin", segs=72, rsegs=10)
    # Padded leather coaming roll on the inside of the rim, stitched in sections.
    dk.torus(p, C + Y * (TY + WALL - 0.03), Y, r_in - 0.04, 0.045, "M_Leather", segs=72, rsegs=12)
    for k in range(24):
        t = math.tau * k / 24
        d = Vector((math.sin(t), 0.0, math.cos(t)))
        dk.torus(p, C + Y * (TY + WALL - 0.03) + d * (r_in - 0.04), Vector((-d.z, 0.0, d.x)), 0.046, 0.003, "M_WoodDark",
                 segs=16, rsegs=4)
    # Outside: riveted bands and vertical lap straps.
    for y in (TY + 0.35, TY + 0.75):
        p.lathe([(r_out, y - 0.025), (r_out + 0.012, y - 0.025), (r_out + 0.012, y + 0.025), (r_out, y + 0.025)], (0.0, zc),
                "M_CarSkin", 64, closed=True)
        for k in range(64):
            t = math.tau * (k + 0.5) / 64
            d = Vector((math.sin(t), 0.0, math.cos(t)))
            dk.dome_rivet(p, C + Y * y + d * (r_out + 0.012), d, 0.006, "M_CarSkin")
    for k in range(12):
        t = math.tau * k / 12
        d = Vector((math.sin(t), 0.0, math.cos(t)))
        side = Vector((d.z, 0.0, -d.x))
        q = C + d * (r_out + 0.004)
        dk.rbox(p, q + Y * (TY + WALL * 0.5), (0.05, WALL - 0.1, 0.008), "M_CarSkin", bevel=0.002,
                rot=Matrix((side, Y, d)).transposed())
        for yy in [TY + 0.08 + 0.07 * i for i in range(14)]:
            dk.dome_rivet(p, q + Y * yy + d * 0.004, d, 0.005, "M_CarSkin")
    # Inside: frames every 20 degrees, a stringer ring at mid height.
    for k in range(18):
        t = math.tau * k / 18
        d = Vector((math.sin(t), 0.0, math.cos(t)))
        side = Vector((d.z, 0.0, -d.x))
        q = C + d * (r_in - 0.03)
        dk.rbox(p, q + Y * (TY + WALL * 0.45), (0.008, WALL * 0.85, 0.06), "M_CarPaint", bevel=0.002,
                rot=Matrix((side, Y, d)).transposed())
        dk.rbox(p, q - d * 0.03 + Y * (TY + WALL * 0.45), (0.04, WALL * 0.85, 0.006), "M_CarPaint", bevel=0.002,
                rot=Matrix((side, Y, d)).transposed())
    dk.torus(p, C + Y * (TY + 0.5), Y, r_in - 0.065, 0.012, "M_CarPaint", segs=72, rsegs=6)
    # Floor: treadplate (raised lozenges) over the plates, seams, and the gun's mounting ring.
    p.cyl((0.0, TY - 0.01, zc), (0.0, TY, zc), r_in - 0.005, "M_FloorPlate", 64)
    step = 0.07
    i = 0
    x = -r_in
    while x <= r_in:
        z = -r_in
        j = 0
        while z <= r_in:
            if x * x + z * z < (r_in - 0.06) ** 2:
                ang = 0.6 if (i + j) % 2 else -0.6
                p.box((x, TY + 0.002, zc + z), (0.008, 0.004, 0.04), "M_FloorPlate", Matrix.Rotation(ang, 3, "Y"))
            z += step * 0.5
            j += 1
        x += step * 0.5
        i += 1
    for ang in range(0, 180, 45):
        a = math.radians(ang)
        d = Vector((math.sin(a), 0.0, math.cos(a))) * (r_in - 0.02)
        p.strut(Vector((0.0, TY + 0.001, zc)) - d, Vector((0.0, TY + 0.001, zc)) + d, 0.014, "M_Seam", 0.004)
    gz = TZ - 0.5
    dk.lathe_axis(p, [(0.0, 0.0), (0.34, 0.0), (0.34, 0.02), (0.31, 0.03), (0.0, 0.03)], (0.0, TY, gz), Y, "M_Gunmetal", segs=48)
    dk.bolt_ring(p, (0.0, TY + 0.03, gz), Y, 0.3, 12, 0.012, 0.01, "M_Steel")
    # Ready-use ammunition: boxes in a rack against the wall each side, aft of the gunner.
    for side in (-1, 1):
        t = math.radians(118.0) * side
        d = Vector((math.sin(t), 0.0, math.cos(t)))
        tang = Vector((d.z, 0.0, -d.x))
        base = C + d * (r_in - 0.2) + Y * TY
        rot = Matrix((d, Y, tang)).transposed()
        # Rack: a steel shelf frame with a strap over the boxes.
        for k in range(3):
            q = base + tang * (k - 1) * 0.37 + Y * 0.42
            ammo_box(p, q, Matrix((tang.cross(Y) * -1.0, Y, tang)).transposed() @ Matrix.Rotation(math.pi / 2, 3, "Y"))
        for yy in (0.28, 0.02):
            dk.rbox(p, base + Y * yy, (0.2, 0.02, 1.2), "M_Gunmetal", bevel=0.003, rot=rot)
        for k in (-1, 1):
            dk.rbox(p, base + tang * k * 0.6 + Y * 0.3, (0.2, 0.6, 0.02), "M_Gunmetal", bevel=0.003, rot=rot)
        dk.bent_tube(p, [base + tang * -0.58 + Y * 0.56 - d * 0.09, base + tang * -0.55 + Y * 0.58 + d * 0.02,
                         base + tang * 0.55 + Y * 0.58 + d * 0.02, base + tang * 0.58 + Y * 0.56 - d * 0.09], 0.008,
                     "M_Leather", bend=0.04, segs=6)
    # A telephone box on the wall to starboard of the gunner, its handset on a hook.
    t = math.radians(70.0)
    d = Vector((math.sin(t), 0.0, math.cos(t)))
    tang = Vector((d.z, 0.0, -d.x))
    tb = C + d * (r_in - 0.11) + Y * (TY + 0.72)
    rot = Matrix((tang, Y, -d)).transposed()
    dk.rbox(p, tb, (0.18, 0.24, 0.1), "M_GreenPaint", bevel=0.01, rot=rot)
    dk.rbox(p, tb - d * 0.052, (0.15, 0.2, 0.004), "M_GreenPaint", bevel=0.004, rot=rot)
    dk.lathe_axis(p, [(0.0, 0.0), (0.012, 0.0), (0.016, 0.03), (0.016, 0.16), (0.012, 0.19), (0.0, 0.19)],
                  tb - d * 0.085 + Y * -0.09 + tang * 0.05, Y, "M_Bakelite", segs=12)
    for e in (-0.09, 0.1):
        dk.lathe_axis(p, [(0.0, 0.0), (0.02, 0.0), (0.03, 0.02), (0.031, 0.03), (0.0, 0.032)],
                      tb - d * 0.085 + Y * e + tang * 0.05, -d, "M_Bakelite", segs=14)
    dk.text(p, "BRIDGE", tb - d * 0.055 + Y * 0.06, tang, Y, 0.022, "M_DialFace", depth=0.0006)

    # Hangers from the rim up to the hull: streamlined struts with clevis ends, cross-braced.
    tops = []
    rims = []
    # (Spread wide of the aft quarter, where the access shaft comes down: art-polish-list.md item 6.)
    for a in (math.pi * 0.5, math.pi * 0.8, math.pi * 1.2, math.pi * 1.5):
        rim = Vector((math.sin(a) * R, TY + WALL + 0.04, zc + math.cos(a) * R))
        top = Vector((math.sin(a) * 1.0, hull_y + 0.3, zc + math.cos(a) * 1.0))
        dvec = top - rim
        L = dvec.length
        rot = kit.basis_along(dvec)
        dk.rbox(p, (rim + top) * 0.5, (0.1, 0.04, L - 0.16), "M_Alu", bevel=0.018, segments=3, rot=rot)
        for end, s in ((rim, 1), (top, -1)):
            q = end + dvec.normalized() * s * 0.06
            dk.rbox(p, q, (0.06, 0.05, 0.1), "M_Steel", bevel=0.008, rot=rot)
            for ox in (-0.03, 0.03):
                dk.rbox(p, end + rot @ Vector((ox, 0.0, 0.0)), (0.008, 0.07, 0.07), "M_Steel", bevel=0.003, rot=rot)
            p.cyl(end + rot @ Vector((-0.045, 0.0, 0.0)), end + rot @ Vector((0.045, 0.0, 0.0)), 0.01, "M_Steel", segs=8)
        dk.rbox(p, rim - Y * 0.02, (0.16, 0.03, 0.16), "M_Steel", bevel=0.006)
        for sx in (-1, 1):
            for sz in (-1, 1):
                dk.hex_bolt(p, rim + Vector((sx * 0.055, -0.005, sz * 0.055)), Y, 0.009, 0.007, "M_Steel")
        tops.append(top)
        rims.append(rim)
    for i in range(4):
        if rims[i].z < zc and rims[(i + 1) % 4].z < zc:
            continue  # leave the forward bay clear: it's the gunner's field of fire
        if rims[i].z > zc - 1e-6 and rims[(i + 1) % 4].z > zc - 1e-6:
            continue  # and the aft bay: the way in from the shaft
        a, b = rims[i], tops[(i + 1) % 4]
        c, d = tops[i], rims[(i + 1) % 4]
        for u, v in ((a, b), (d, c)):
            u2 = u + (v - u).normalized() * 0.12
            v2 = v - (v - u).normalized() * 0.12
            p.cyl(u2, v2, 0.005, "M_Steel", segs=6)
            m = (u2 + v2) * 0.5
            dk.lathe_axis(p, [(0.0, -0.06), (0.01, -0.055), (0.01, 0.055), (0.0, 0.06)], m, v - u, "M_Brass", segs=6)

    # Access shaft from the keel: framed, riveted panels, and the ladder.
    hz0, hz1 = TZ + 0.5, TZ + 1.5
    hw, hx = kit.HATCH_HALF_WIDTH, kit.HATCH_X
    y_top = min(kit.keel_floor_y(hz0), kit.keel_floor_y(hz1)) - 0.06
    ym, h = (y_top + hull_y) * 0.5, max(y_top - hull_y, 0.1)
    shaft_walls(p, hx, hw, hz0, hz1, hull_y - 0.02, y_top)
    ladder(p, hx, hz1 - 0.08, TY, max(kit.keel_floor_y(hz0), kit.keel_floor_y(hz1)) + 1.0, bracket_from=hull_y)


def shaft_walls(p, hx, hw, hz0, hz1, y0, y1, mat="M_CarSkin"):
    """A rectangular trunk: skin panels with corner angles, frames every 0.5 m and rivet rows."""
    h = y1 - y0
    ym = (y0 + y1) * 0.5
    zc = (hz0 + hz1) * 0.5
    for side in (-1.0, 1.0):
        p.box((hx + side * (hw + 0.04), ym, zc), (0.08, h, hz1 - hz0 + 0.16), mat)
    p.box((hx, ym, hz0 - 0.04), (2.0 * hw, h, 0.08), mat)
    p.box((hx, ym, hz1 + 0.04), (2.0 * hw, h, 0.08), mat)
    # Corner angles inside.
    for sx in (-1, 1):
        for zz in (hz0, hz1):
            q = Vector((hx + sx * (hw - 0.015), ym, zz + (0.015 if zz == hz0 else -0.015)))
            dk.rbox(p, q, (0.03, h, 0.03), "M_CarPaint", bevel=0.003)
    # Frames round the trunk inside every 0.5 m, with rivets along them.
    y = y0 + 0.25
    while y < y1 - 0.1:
        for sx in (-1, 1):
            dk.rbox(p, (hx + sx * (hw - 0.01), y, zc), (0.02, 0.04, hz1 - hz0), "M_CarPaint", bevel=0.003)
            for k in range(8):
                z = hz0 + 0.06 + (hz1 - hz0 - 0.12) * k / 7
                dk.dome_rivet(p, (hx + sx * (hw - 0.002), y + 0.03, z), Vector((-sx, 0.0, 0.0)), 0.005, "M_CarPaint")
        for zz, s in ((hz0, 1), (hz1, -1)):
            dk.rbox(p, (hx, y, zz + s * 0.01), (2 * hw, 0.04, 0.02), "M_CarPaint", bevel=0.003)
        y += 0.5


def hatch_lid(p, hx, hw, z_wall, y0):
    """The roof hatch lid, swung up flat against the forward shaft wall: a dished panel with
    edge flanges, two hinges at the bottom, quarter-turn dogs and a pull handle on its inner face."""
    w = 2.0 * hw - 0.06
    h = 0.8
    c = Vector((hx, y0 + h * 0.5, z_wall + 0.035))
    dk.rbox(p, c, (w, h, 0.03), "M_CarSkin", bevel=0.012, puff=0.0)
    dk.rbox(p, c + Z * 0.02, (w - 0.08, h - 0.08, 0.01), "M_CarPaint", bevel=0.01)
    # Rubber seal round the edge.
    for sx in (-1, 1):
        dk.rbox(p, c + X * sx * (w * 0.5 - 0.025) + Z * 0.018, (0.012, h - 0.04, 0.008), "M_BlackEnamel", bevel=0.003)
    for sy in (-1, 1):
        dk.rbox(p, c + Y * sy * (h * 0.5 - 0.025) + Z * 0.018, (w - 0.04, 0.012, 0.008), "M_BlackEnamel", bevel=0.003)
    # Stiffeners: an X of pressed ribs.
    for s in (-1, 1):
        d = Vector((w * 0.5 - 0.07, s * (h * 0.5 - 0.07), 0.0))
        dk.rbox(p, c + Z * 0.03, (0.025, d.length * 2.0, 0.012), "M_CarPaint", bevel=0.005,
                rot=Matrix.Rotation(math.atan2(d.x, d.y) * -1.0, 3, "Z"))
    # Hinges at the bottom (the lid swung up on them).
    for sx in (-0.6, 0.6):
        q = Vector((hx + sx * hw * 0.8, y0 - 0.01, z_wall + 0.05))
        p.cyl(q - X * 0.05, q + X * 0.05, 0.018, "M_Steel", segs=12)
        dk.rbox(p, q + Y * 0.07 + Z * 0.0, (0.08, 0.14, 0.008), "M_Steel", bevel=0.003)
        for k in range(3):
            dk.dome_rivet(p, q + Y * (0.03 + 0.04 * k) + Z * 0.005 + X * 0.025, Z, 0.006, "M_Steel")
            dk.dome_rivet(p, q + Y * (0.03 + 0.04 * k) + Z * 0.005 - X * 0.025, Z, 0.006, "M_Steel")
    # Quarter-turn dogs on the edges.
    for q in (c + X * (w * 0.5 - 0.05) + Z * 0.03, c - X * (w * 0.5 - 0.05) + Z * 0.03, c + Y * (h * 0.5 - 0.05) + Z * 0.03):
        dk.lathe_axis(p, [(0.0, 0.0), (0.02, 0.0), (0.02, 0.012), (0.0, 0.014)], q, Z, "M_Steel", segs=12)
        dk.rbox(p, q + Z * 0.02, (0.09, 0.018, 0.012), "M_Steel", bevel=0.005)
    # Pull handle.
    hc = c + Z * 0.03 - Y * 0.1
    dk.bent_tube(p, [hc - X * 0.12, hc - X * 0.12 + Z * 0.06, hc + X * 0.12 + Z * 0.06, hc + X * 0.12], 0.011, "M_Steel",
                 bend=0.025)
    dk.text(p, "KEEP SHUT IN ACTION", c + Z * 0.036 + Y * 0.18, X, Y, 0.028, "M_RedEnamel", depth=0.0008)
