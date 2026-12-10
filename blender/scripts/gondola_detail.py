"""Engine-gondola detail pass (build_engine_gondola calls these in place of its plain builders).

M7 detail pass, at the control car's density (IMPLEMENTATION.md §15): each engine is a full
inline six (ribbed crankcase with a bolted split line and a finned sump, separate cylinders
in welded water jackets with hold-down nuts and transfer pipes, an overhead camshaft with a
bevel-drive tower, dual ignition with plug leads into brass conduits and two magnetos, two
carburettors with float bowls and a throttle linkage, flanged exhaust stubs, water pump,
header tank, oil filter and lines, a tachometer and a maker's plate). The gearbox has ribs,
inspection plates, a filler, a breather and a sight glass; the shaft runs aft through a
thrust bearing and a gland. The cabin gets tool lockers, a gauge board, a workbench and a
vice, cans, a fire extinguisher, ammunition, lamps and a lined, riveted skin; the outside a
roof radiator with shutters, strut shoes, a railed walkway, rivet rows and banded silencers.

Module space (Godot axes about the gondola centre, built as the STARBOARD gondola: outboard +x).
"""
import math

from mathutils import Matrix, Vector

import build_engine_gondola as G
import car_navcomms as nav
import car_turret
import detail_kit as dk

X = Vector((1.0, 0.0, 0.0))
Y = Vector((0.0, 1.0, 0.0))
Z = Vector((0.0, 0.0, 1.0))

FY, RY, IN_X, IN_Z = G.FY, G.RY, G.IN_X, G.IN_Z
CRANK_Y = G.CRANK_Y
CYL_Z = G.CYL_Z


def _rot_x(a):
    return Matrix.Rotation(a, 3, "X")


# --- Engine --------------------------------------------------------------------------------------
def spark_plug(p, base, d):
    d = Vector(d).normalized()
    dk.lathe_axis(p, [(0.0, 0.0), (0.011, 0.0), (0.011, 0.012), (0.008, 0.014), (0.007, 0.03), (0.005, 0.034),
                      (0.0045, 0.042), (0.0, 0.043)], base, d, "M_Steel", segs=6)
    dk.lathe_axis(p, [(0.0, 0.012), (0.0072, 0.013), (0.0072, 0.032), (0.0, 0.033)], base, d, "M_DialFace", segs=10)


def hose(p, a, b, r, mat="M_BlackEnamel"):
    """A short rubber hose between two pipe ends, with a clip at each end."""
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    p.cyl(a, b, r * 1.2, mat, segs=12)
    for q in (a + d * 0.015, b - d * 0.015):
        dk.torus(p, q, d, r * 1.25, r * 0.18, "M_Steel", segs=12, rsegs=4)


def build_engine(p, ex):
    out = 1.0 if ex > 0.0 else -1.0          # towards the nearer wall (the exhaust side)
    inb = -out                               # towards the aisle (the intake side)
    z0, z1 = G.ENGINE_Z - G.ENGINE_SIZE[2] * 0.5, G.ENGINE_Z + G.ENGINE_SIZE[2] * 0.5    # 0.6 .. 3.4
    L = z1 - z0
    S, C, B = "M_Steel", "M_EngineCast", "M_EngineBlack"

    # Bearers: steel channels on the floor, bolted down, and the engine's cast feet.
    for s in (-1.0, 1.0):
        x = ex + s * 0.22
        dk.rbox(p, (x, FY + 0.05, G.ENGINE_Z), (0.07, 0.1, L + 0.12), S, bevel=0.006)
        dk.rbox(p, (x - s * 0.03, FY + 0.05, G.ENGINE_Z), (0.012, 0.08, L + 0.1), "M_Gunmetal", bevel=0.002)
        z = z0 - 0.02
        while z < z1 + 0.05:
            dk.hex_bolt(p, (x + s * 0.025, FY + 0.1, z), Y, 0.011, 0.008, S)
            z += 0.25
        for zf in (z0 + 0.3, G.ENGINE_Z, z1 - 0.3):
            dk.rbox(p, (ex + s * 0.21, FY + 0.15, zf), (0.12, 0.1, 0.14), C, bevel=0.015)
            for dz in (-0.04, 0.04):
                dk.hex_bolt(p, (ex + s * 0.23, FY + 0.2, zf + dz), Y, 0.012, 0.012, S)

    # Crankcase: upper half with a bolted split line and ribs, lower half with a finned sump.
    dk.rbox(p, (ex, -0.97, G.ENGINE_Z), (0.46, 0.34, L - 0.3), C, bevel=0.03, segments=3)
    dk.rbox(p, (ex, -1.15, G.ENGINE_Z), (0.52, 0.025, L - 0.26), C, bevel=0.008)
    for s in (-1.0, 1.0):
        z = z0 + 0.2
        while z < z1 - 0.15:
            dk.hex_bolt(p, (ex + s * 0.25, -1.135, z), Y, 0.01, 0.009, S)
            z += 0.11
        for k in range(len(CYL_Z) + 1):
            zr = CYL_Z[0] - 0.21 + 0.42 * k
            dk.rbox(p, (ex + s * 0.235, -0.98, zr), (0.025, 0.3, 0.03), C, bevel=0.008)
    dk.rbox(p, (ex, FY + 0.09, G.ENGINE_Z), (0.34, 0.08, L - 0.7), C, bevel=0.02)
    for k in range(24):
        z = z0 + 0.4 + k * (L - 0.8) / 23
        for s in (-1.0, 1.0):
            dk.rbox(p, (ex + s * 0.18, FY + 0.1, z), (0.04, 0.06, 0.008), C, bevel=0.002)
    dk.hex_bolt(p, (ex, FY + 0.05, z0 + 0.45), -Y, 0.016, 0.01, S)                   # drain plug
    # Dipstick and oil filler on the aisle side.
    ds = Vector((ex + inb * 0.24, -0.92, z0 + 0.55))
    dk.lathe_axis(p, [(0.0, 0.0), (0.018, 0.0), (0.018, 0.02), (0.012, 0.03), (0.012, 0.1), (0.0, 0.1)], ds,
                  Vector((inb, 0.6, 0.0)), C, segs=10)
    dk.torus(p, ds + Vector((inb, 0.6, 0.0)).normalized() * 0.13, Z, 0.018, 0.004, S, segs=12, rsegs=4)
    fl = Vector((ex + inb * 0.235, -0.9, z1 - 0.5))
    dk.lathe_axis(p, [(0.0, 0.0), (0.03, 0.0), (0.03, 0.05), (0.04, 0.055), (0.04, 0.075), (0.0, 0.08)], fl, X * inb, "M_Brass",
                  segs=14)

    # Cylinders: steel barrels in welded water jackets, held down by four nuts, with transfer
    # pipes between neighbouring jackets.
    for i, z in enumerate(CYL_Z):
        c = Vector((ex, 0.0, z))
        dk.disc_ring(p, c + Y * -0.8, Y, 0.0, 0.14, 0.012, C, segs=24)
        for k in range(4):
            t = math.tau * k / 4 + math.pi / 4
            dk.hex_bolt(p, c + Y * -0.788 + Vector((math.cos(t), 0.0, math.sin(t))) * 0.118, Y, 0.012, 0.012, S)
        dk.lathe_axis(p, [(0.0, -0.79), (0.1, -0.79), (0.1, -0.74), (0.12, -0.73), (0.122, -0.7), (0.118, -0.69),
                          (0.118, -0.52), (0.122, -0.51), (0.12, -0.48), (0.1, -0.47), (0.1, -0.42), (0.0, -0.42)],
                      c, Y, B, segs=24)
        for y in (-0.62, -0.57):
            dk.torus(p, c + Y * y, Y, 0.119, 0.003, S, segs=24, rsegs=4)
        if i + 1 < len(CYL_Z):
            hose(p, c + Y * -0.55 + X * out * 0.06 + Z * 0.1, c + Y * -0.55 + X * out * 0.06 + Z * 0.32, 0.02)
        # Head with a rocker box and two knurled nuts on its cover.
        dk.rbox(p, (ex, -0.37, z), (0.24, 0.09, 0.27), C, bevel=0.012)
        for s in (-1.0, 1.0):
            for dz in (-0.1, 0.1):
                dk.hex_bolt(p, (ex + s * 0.1, -0.325, z + dz), Y, 0.011, 0.01, S)
        dk.rbox(p, (ex, -0.235, z), (0.15, 0.05, 0.2), C, bevel=0.015, puff=0.01)
        for dz in (-0.06, 0.06):
            dk.lathe_axis(p, [(0.0, 0.0), (0.016, 0.0), (0.016, 0.012), (0.01, 0.016), (0.006, 0.026), (0.0, 0.027)],
                          (ex, -0.21, z + dz), Y, "M_Brass", segs=10)
        # Pushrod tubes on the aisle side, and two plugs (dual ignition) per cylinder.
        p.cyl((ex + inb * 0.13, -0.76, z - 0.07), (ex + inb * 0.13, -0.33, z - 0.07), 0.012, S, segs=8)
        for s in (-1.0, 1.0):
            spark_plug(p, (ex + s * 0.12, -0.39, z + 0.06), X * s)
            term = Vector((ex + s * 0.163, -0.39, z + 0.06))
            dk.bent_tube(p, [term, term + X * s * 0.02 + Y * 0.04, Vector((ex + s * 0.16, -0.3, z + 0.06))], 0.004,
                         "M_BlackEnamel", bend=0.02, segs=6)
        # Exhaust stub with a flange at the head and one into the manifold.
        a = Vector((ex + out * 0.12, -0.56, z))
        b = Vector((ex + out * 0.24, -0.56, z))
        p.cyl(a, b, 0.032, "M_Exhaust", segs=12)
        dk.flange(p, a + X * out * 0.01, X * out, 0.032, 0.05, 0.006, "M_Exhaust", bolts=4)
    # Overhead camshaft housing with a screwed lid, and the bevel-drive tower at the front.
    zc0, zc1 = CYL_Z[0] - 0.18, CYL_Z[-1] + 0.18
    dk.rbox(p, (ex, -0.28, (zc0 + zc1) * 0.5), (0.11, 0.06, zc1 - zc0), C, bevel=0.015)
    z = zc0 + 0.06
    while z < zc1 - 0.04:
        for s in (-1.0, 1.0):
            dk.hex_bolt(p, (ex + s * 0.045, -0.25, z), Y, 0.006, 0.005, S)
        z += 0.14
    tw = Vector((ex, 0.0, zc0 - 0.04))
    p.cyl(tw + Y * -0.8, tw + Y * -0.3, 0.032, C, segs=14)
    dk.lathe_axis(p, [(0.0, -0.3), (0.055, -0.3), (0.06, -0.27), (0.06, -0.22), (0.0, -0.22)], tw, Y, C, segs=16)
    dk.lathe_axis(p, [(0.0, -0.86), (0.06, -0.86), (0.06, -0.8), (0.04, -0.77), (0.0, -0.77)], tw, Y, C, segs=16)
    # Ignition conduits along both sides under the heads, running forward to the magnetos.
    for s in (-1.0, 1.0):
        x = ex + s * 0.16
        dk.bent_tube(p, [(x, -0.3, CYL_Z[-1] + 0.12), (x, -0.3, zc0 - 0.12), (ex + s * 0.12, -0.52, z0 - 0.06)], 0.012,
                     "M_Brass", bend=0.08)
        for z in CYL_Z:
            dk.torus(p, (x, -0.3, z - 0.12), Z, 0.013, 0.003, S, segs=10, rsegs=4)
    # Magnetos on a platform at the front, with distributor caps and the conduit ends.
    dk.rbox(p, (ex, -0.74, z0 - 0.04), (0.38, 0.02, 0.2), C, bevel=0.005)
    for s in (-1.0, 1.0):
        m = Vector((ex + s * 0.12, -0.65, z0 - 0.04))
        dk.rbox(p, m, (0.09, 0.15, 0.16), B, bevel=0.012)
        dk.torus(p, m + Y * 0.075, Z, 0.045, 0.012, "M_RedEnamel", segs=14, rsegs=6, arc=math.pi, start=0.0)
        dk.lathe_axis(p, [(0.0, 0.0), (0.038, 0.0), (0.038, 0.02), (0.03, 0.035), (0.0, 0.04)], m - Z * 0.08, -Z,
                      "M_Bakelite", segs=16)
        for k in range(6):
            t = math.tau * k / 6
            q = m - Z * 0.105 + Vector((math.cos(t) * 0.022, math.sin(t) * 0.022, 0.0))
            p.cyl(q, q - Z * 0.012, 0.004, "M_Brass", segs=6)
        dk.lathe_axis(p, [(0.0, 0.0), (0.04, 0.0), (0.04, 0.012), (0.0, 0.012)], m + Z * 0.08, Z, S, segs=14)
    # Timing case at the front, water pump below it with its pipes.
    dk.rbox(p, (ex, -0.95, z0 + 0.08), (0.42, 0.4, 0.14), C, bevel=0.03, segments=3)
    dk.bolt_ring(p, (ex, -0.95, z0 + 0.01), -Z, 0.17, 10, 0.009, 0.008, S)
    wp = Vector((ex + out * 0.1, -1.1, z0 + 0.0))
    dk.lathe_axis(p, [(0.0, 0.0), (0.075, 0.0), (0.08, 0.02), (0.075, 0.06), (0.04, 0.09), (0.0, 0.1)], wp, -Z, C, segs=18)
    dk.lathe_axis(p, [(0.0, 0.1), (0.045, 0.1), (0.045, 0.115), (0.0, 0.115)], wp, -Z, S, segs=16)
    G.pipe(p, [wp + X * out * 0.07, wp + X * out * 0.14 + Y * 0.08, Vector((ex + out * 0.14, -0.6, z0 + 0.25)),
               Vector((ex + out * 0.06, -0.55, CYL_Z[0] - 0.08))], 0.02, "M_Copper", bend=0.06)
    # Water outlet rail along the top, a branch from each head, up to the header tank.
    rail_y = -0.18
    G.pipe(p, [(ex + inb * 0.02, rail_y, CYL_Z[0] - 0.15), (ex + inb * 0.02, rail_y, CYL_Z[-1] + 0.1),
               (ex + inb * 0.02, RY - 0.29, CYL_Z[-1] + 0.3)], 0.024, "M_Copper", bend=0.1)
    for z in CYL_Z:
        hose(p, (ex + inb * 0.02, -0.21, z + 0.11), (ex + inb * 0.02, rail_y - 0.02, z + 0.11), 0.012)
    ht = Vector((ex, RY - 0.2, CYL_Z[-1] + 0.3))
    dk.lathe_axis(p, [(0.0, -0.2), (0.06, -0.2), (0.085, -0.185), (0.095, -0.15), (0.095, 0.15), (0.085, 0.185), (0.06, 0.2),
                      (0.0, 0.2)], ht, X, "M_Copper", segs=20)
    for dx in (-0.11, 0.11):
        dk.torus(p, ht + X * dx, X, 0.097, 0.007, S, segs=20, rsegs=4)
        dk.bent_tube(p, [ht + X * dx + Y * 0.095, Vector((ex + dx, RY - 0.01, ht.z))], 0.007, S)
    dk.lathe_axis(p, [(0.0, 0.0), (0.025, 0.0), (0.025, 0.025), (0.034, 0.03), (0.034, 0.045), (0.0, 0.05)],
                  ht - Z * 0.09 + Y * 0.05, -Z + Y, "M_Brass", segs=14)
    # Intake manifold on the aisle side and two carburettors with float bowls and air horns.
    xi = ex + inb * 0.17
    G.pipe(p, [(xi, -0.5, CYL_Z[0]), (xi, -0.5, CYL_Z[-1])], 0.032, C)
    for z in CYL_Z:
        p.cyl((xi, -0.5, z), (ex + inb * 0.1, -0.45, z), 0.024, C, segs=10)
        dk.flange(p, (ex + inb * 0.11, -0.45, z), X * inb, 0.024, 0.04, 0.005, C, bolts=4)
    link = []
    for zc in (1.6, 2.45):
        cb = Vector((ex + inb * 0.25, -0.72, zc))
        p.cyl((xi, -0.5, zc), cb + Y * 0.05, 0.03, C, segs=10)
        dk.rbox(p, cb, (0.09, 0.12, 0.11), "M_Brass", bevel=0.01)
        dk.lathe_axis(p, [(0.0, 0.0), (0.045, 0.0), (0.05, 0.01), (0.05, 0.07), (0.04, 0.08), (0.0, 0.08)],
                      cb + X * inb * 0.08 + Y * -0.03, -Y, "M_Brass", segs=16)
        dk.lathe_axis(p, [(0.0, 0.0), (0.035, 0.0), (0.035, 0.06), (0.05, 0.12), (0.055, 0.13), (0.0, 0.13)],
                      cb - Y * 0.06, -Y, "M_Brass", segs=18)
        dk.hex_bolt(p, cb + X * inb * 0.08 + Y * -0.11, -Y, 0.012, 0.01, S)
        lever = cb + X * inb * 0.05 + Y * 0.04 - Z * 0.06
        p.cyl(lever, lever + X * inb * 0.03, 0.006, S, segs=6)
        link.append(lever + X * inb * 0.03 + Y * 0.03)
        p.cyl(lever + X * inb * 0.03, link[-1], 0.004, S, segs=6)
        # Fuel feed down from the float bowl into the floor, through a cock.
        fb = cb + X * inb * 0.08 + Y * -0.11
        G.pipe(p, [fb, Vector((fb.x, FY + 0.35, fb.z)), Vector((fb.x, FY, fb.z))], 0.006, "M_Copper", bend=0.03)
        dk.lathe_axis(p, [(0.0, -0.025), (0.012, -0.025), (0.014, 0.0), (0.012, 0.025), (0.0, 0.025)],
                      (fb.x, FY + 0.25, fb.z), Y, "M_Brass", segs=10)
        p.cyl((fb.x, FY + 0.25, fb.z), (fb.x - inb * -0.05, FY + 0.25, fb.z), 0.004, "M_Brass", segs=6)
    qx = ex + inb * 0.3
    q_lever = Vector((qx + inb * 0.02, -0.62, z0 + 0.02))
    dk.bent_tube(p, [link[1], link[0], Vector((link[0].x, link[0].y, z0 + 0.1)), q_lever + Y * 0.05], 0.004, S,
                 bend=0.04, segs=6)
    # Throttle on a notched quadrant at the front corner of the aisle.
    dk.rbox(p, (qx, -0.62, z0 + 0.02), (0.012, 0.2, 0.2), "M_Brass", bevel=0.004)
    for k in range(9):
        t = -0.7 + 1.4 * k / 8
        d = Vector((0.0, math.cos(t), math.sin(t)))
        dk.rbox(p, Vector((qx, -0.62, z0 + 0.02)) + d * 0.1, (0.016, 0.012, 0.008), "M_Brass", bevel=0.001,
                rot=_rot_x(-t))
    tip = Vector((qx + inb * 0.02, -0.28, z0 - 0.12))
    dk.bent_tube(p, [q_lever, tip], 0.01, S)
    dk.lathe_axis(p, [(0.0, 0.0), (0.02, 0.0), (0.024, 0.03), (0.02, 0.06), (0.0, 0.065)], tip, (tip - q_lever),
                  "M_RedEnamel", segs=12)
    fq = nav.Face(p, (qx + inb * 0.007, -0.62, z0 + 0.02), -Z * inb, X * inb)
    fq.label(0.0, 0.07, 0.0, "OPEN", size=0.012)
    fq.label(0.0, -0.07, 0.0, "SHUT", size=0.012)
    # Tachometer on a stalk over the front of the engine, turned to the aisle for the mechanic.
    p.cyl((ex, -0.2, z0 + 0.12), (ex, -0.04, z0 + 0.12), 0.012, S, segs=8)
    dk.rbox(p, (ex, -0.02, z0 + 0.12), (0.04, 0.04, 0.03), S, bevel=0.008)
    dk.bent_tube(p, [(ex, -0.02, z0 + 0.12), (ex + inb * 0.06, 0.02, z0 + 0.12)], 0.01, S)
    dk.dial_gauge(p, (ex + inb * 0.06, 0.06, z0 + 0.12), X * inb, 0.085, frac=0.62)
    # Flywheel housing and clutch at the back into the gearbox.
    dk.lathe_axis(p, [(0.0, -0.15), (0.2, -0.15), (0.21, -0.12), (0.21, 0.03), (0.23, 0.04), (0.23, 0.07), (0.15, 0.08),
                      (0.14, G.GEARBOX_Z - 0.2 - z1), (0.0, G.GEARBOX_Z - 0.2 - z1)], (ex, CRANK_Y, z1), Z, C, segs=28)
    dk.bolt_ring(p, (ex, CRANK_Y, z1 + 0.075), Z, 0.19, 10, 0.011, 0.009, S)
    # Oil filter on the aisle side, piped from the sump to the gearbox oil tank.
    of = Vector((ex + inb * 0.28, -1.0, z1 - 0.25))
    dk.lathe_axis(p, [(0.0, -0.1), (0.05, -0.1), (0.055, -0.08), (0.055, 0.08), (0.04, 0.1), (0.0, 0.1)], of, Y, S, segs=16)
    dk.hex_bolt(p, of + Y * 0.1, Y, 0.014, 0.012, S)
    G.pipe(p, [Vector((ex + inb * 0.17, FY + 0.1, z1 - 0.45)), Vector((of.x, FY + 0.1, z1 - 0.45)), of - Y * 0.1],
           0.008, "M_Copper", bend=0.04)
    G.pipe(p, [of + Y * 0.06 + Z * 0.05, Vector((of.x, -0.94, z1 + 0.35)), Vector((of.x, 0.42, IN_Z - 0.2))], 0.008,
           "M_Copper", bend=0.1)
    # Maker's plate on the crankcase, aisle side.
    n = X * inb
    pc = Vector((ex + inb * 0.236, -0.97, G.ENGINE_Z - 0.4))
    dk.rbox(p, pc + n * 0.002, (0.004, 0.09, 0.2), "M_Brass", bevel=0.002)
    right = Y.cross(n)
    dk.text(p, "LIFT WORKS", pc + n * 0.004 + Y * 0.022, right, Y, 0.022, "M_Ink", depth=0.0006)
    dk.text(p, "550 PS  No. 12", pc + n * 0.004 - Y * 0.02, right, Y, 0.017, "M_Ink", depth=0.0006)
    for s in (-1, 1):
        dk.dome_rivet(p, pc + n * 0.004 + right * s * 0.088, n, 0.004, "M_Brass")

    # Exhaust manifold: rises at the front, curves up through the roof, and runs aft to a silencer.
    xm = ex + out * 0.27
    G.pipe(p, [(xm, -0.56, CYL_Z[-1] + 0.05), (xm, -0.56, 0.85)], 0.05, "M_Exhaust", bend=0.1)
    for z in CYL_Z:
        dk.torus(p, (xm, -0.56, z - 0.15), Z, 0.052, 0.006, "M_Exhaust", segs=14, rsegs=4)
    xr = ex + out * 0.33
    xroof = ex + out * 0.12
    route = [(xm, -0.56, 0.85), (xm, -0.56, 0.73), (xr, -0.35, 0.73), (xr, 0.8, 0.73),
             (xroof, RY + 0.2, 0.73), (xroof, RY + 0.22, 1.3), (xroof, RY + 0.22, 2.6)]
    G.pipe(p, route, 0.055, "M_Exhaust", bend=0.22)
    for y in (-0.1, 0.3, 0.6):
        dk.torus(p, (xr, y, 0.73), Y, 0.058, 0.01, "M_Canvas", segs=14, rsegs=5)
    # Lagging over the run up past the window band, and a wall bracket.
    p.cyl((xr, -0.2, 0.73), (xr, 0.7, 0.73), 0.064, "M_Canvas", segs=16)
    dk.bent_tube(p, [(xr, 0.35, 0.73 + 0.07), (xr, 0.35, 0.73 + 0.14), (out * (IN_X - 0.02), 0.35, 0.87)], 0.008, S)
    # Silencer on the roof: a banded drum with domed ends and a tailpipe.
    sc = Vector((xroof, RY + 0.22, 3.15))
    dk.lathe_axis(p, [(0.0, -0.6), (0.055, -0.6), (0.09, -0.56), (0.11, -0.5), (0.11, 0.5), (0.09, 0.56), (0.045, 0.6),
                      (0.045, 0.95), (0.0, 0.95)], sc, Z, "M_Exhaust", segs=20)
    for dz in (-0.35, 0.0, 0.35):
        dk.torus(p, sc + Z * dz, Z, 0.112, 0.008, S, segs=20, rsegs=4)
    for z in (1.2, 3.0):
        dk.rbox(p, (xroof, RY + 0.08, z), (0.05, 0.16, 0.05), S, bevel=0.006)
        dk.torus(p, (xroof, RY + 0.22, z), Z, 0.07 if z < 2.0 else 0.115, 0.01, S, segs=16, rsegs=4)


# --- Gearbox, shaft and oil tank ------------------------------------------------------------------
def build_drive(p):
    S, C = "M_Steel", "M_EngineCast"
    gz = G.GEARBOX_Z
    gz0, gz1 = gz - 0.2, gz + 0.2
    for s in (-1.0, 1.0):
        x = s * G.ENGINE_X
        dk.lathe_axis(p, [(0.0, -0.2), (0.3, -0.2), (0.32, -0.18), (0.32, 0.18), (0.3, 0.2), (0.0, 0.2)], (x, CRANK_Y, gz), Z, C,
                      segs=32)
        dk.bolt_ring(p, (x, CRANK_Y, gz0), -Z, 0.3, 12, 0.01, 0.008, S)
        for k in range(8):
            t = math.tau * k / 8
            d = Vector((math.cos(t), math.sin(t), 0.0))
            dk.rbox(p, Vector((x, CRANK_Y, gz)) + d * 0.325, (0.02, 0.02, 0.36), C, bevel=0.006,
                    rot=Matrix.Rotation(t, 3, "Z"))
        dk.rbox(p, (s * G.ENGINE_X * 0.5, CRANK_Y, gz), (G.ENGINE_X, 0.42, 0.34), C, bevel=0.03, segments=3)
        # Inspection plate with screws on each drum's top.
        f = nav.Face(p, (x, CRANK_Y + 0.31, gz), X, Y)
        f.box(0.0, 0.0, 0.18, 0.16, 0.012, C, bevel=0.006)
        f.screws4(0.0, 0.0, 0.18, 0.16, 0.012, inset=0.015, r=0.007)
    # Centre tower up to the propeller shaft.
    dk.rbox(p, (0.0, (FY - 0.1) * 0.5 + 0.05, gz), (0.56, -FY + 0.05, 0.4), C, bevel=0.03, segments=3)
    dk.lathe_axis(p, [(0.0, -0.21), (0.28, -0.21), (0.3, -0.19), (0.3, 0.19), (0.28, 0.21), (0.0, 0.21)], (0.0, 0.0, gz), Z, C,
                  segs=32)
    dk.bolt_ring(p, (0.0, 0.0, gz0 - 0.01), -Z, 0.25, 12, 0.01, 0.008, S)
    for k in range(5):
        y = FY + 0.2 + k * 0.2
        dk.rbox(p, (0.0, y, gz0 - 0.01), (0.6, 0.02, 0.02), C, bevel=0.006)
    # Filler with a breather, and an oil-level sight glass on the front face.
    dk.lathe_axis(p, [(0.0, 0.0), (0.035, 0.0), (0.035, 0.04), (0.05, 0.045), (0.05, 0.07), (0.0, 0.075)], (0.18, 0.3, gz),
                  Y, "M_Brass", segs=14)
    G.pipe(p, [(-0.18, 0.3, gz), (-0.18, 0.5, gz), (-0.18, 0.55, gz - 0.1)], 0.008, S, bend=0.04)
    dk.lathe_axis(p, [(0.0, 0.0), (0.02, 0.0), (0.02, 0.012), (0.0, 0.018)], (-0.18, 0.55, gz - 0.1), -Z, S, segs=10)
    sg = nav.Face(p, (0.0, -0.75, gz0 - 0.02), -X, -Z)
    sg.box(0.0, 0.0, 0.05, 0.16, 0.012, "M_Brass", bevel=0.004)
    sg.box(0.0, 0.0, 0.022, 0.12, 0.004, "M_Glass", c=0.012, bevel=0.0)
    sg.box(0.0, -0.025, 0.018, 0.06, 0.003, "M_Exhaust", c=0.012, bevel=0.0)
    sg.screws4(0.0, 0.0, 0.05, 0.16, 0.012, inset=0.008, r=0.004, mat="M_Brass")
    # Bed plate bolted to the floor.
    dk.rbox(p, (0.0, FY + 0.03, gz), (2.4, 0.06, 0.5), S, bevel=0.008)
    for x in (-1.1, -0.6, -0.2, 0.2, 0.6, 1.1):
        for dz in (-0.2, 0.2):
            dk.hex_bolt(p, (x, FY + 0.06, gz + dz), Y, 0.012, 0.01, S)
    # Propeller shaft: a flexible coupling, the thrust bearing and the gland through the tail.
    p.cyl((0.0, 0.0, gz1), (0.0, 0.0, G.PROP_Z - 0.15), 0.07, S, segs=18)
    dk.flange(p, (0.0, 0.0, gz1 + 0.06), Z, 0.07, 0.15, 0.012, S, bolts=8)
    dk.lathe_axis(p, [(0.0, -0.06), (0.16, -0.06), (0.17, -0.04), (0.17, 0.06), (0.12, 0.08), (0.0, 0.08)],
                  (0.0, 0.0, IN_Z - 0.04), Z, C, segs=24)
    dk.bolt_ring(p, (0.0, 0.0, IN_Z - 0.1), -Z, 0.14, 8, 0.01, 0.008, S)
    # Clutch levers on notched quadrants, red knobs, with ENGAGED / FREE plates.
    for s in (-1.0, 1.0):
        x = s * 0.42
        c = Vector((x, -0.62, gz0 - 0.03))
        dk.rbox(p, c, (0.014, 0.24, 0.18), S, bevel=0.004)
        for k in range(5):
            t = -0.5 + k * 0.25
            dk.rbox(p, c + Vector((0.0, math.cos(t), -math.sin(t))) * 0.12, (0.018, 0.012, 0.01), S, bevel=0.001,
                    rot=_rot_x(t))
        top = Vector((x + s * 0.02, -0.02, gz0 - 0.2))
        dk.bent_tube(p, [c + X * s * 0.02, top], 0.012, S)
        dk.lathe_axis(p, [(0.0, 0.0), (0.026, 0.0), (0.03, 0.03), (0.026, 0.06), (0.0, 0.065)], top, top - c, "M_RedEnamel",
                      segs=14)
        f = nav.Face(p, (x + s * 0.008, -0.62, gz0 - 0.03), -Z if s > 0 else Z, X * s)
        f.label(0.0, 0.09, 0.0, "ENGAGED", size=0.011)
        f.label(0.0, -0.09, 0.0, "FREE", size=0.011)
    # Oil tank on the aft wall above the gearbox: dished ends, straps, a filler and a sight glass.
    tc = Vector((0.0, 0.58, IN_Z - 0.2))
    dk.lathe_axis(p, [(0.0, -0.95), (0.1, -0.95), (0.15, -0.93), (0.165, -0.88), (0.165, 0.88), (0.15, 0.93), (0.1, 0.95),
                      (0.0, 0.95)], tc, X, S, segs=28)
    for dx in (-0.9, 0.9):
        dk.bolt_ring(p, tc + X * dx, X, 0.15, 12, 0.006, 0.004, S, rivets=True)
    for dx in (-0.55, 0.55):
        dk.torus(p, tc + X * dx, X, 0.168, 0.012, S, segs=28, rsegs=4)
        dk.bent_tube(p, [tc + X * dx - Y * 0.15, Vector((dx, -0.62, IN_Z - 0.12))], 0.014, S)
        dk.bent_tube(p, [tc + X * dx + Z * 0.15, Vector((dx, 0.58, IN_Z))], 0.014, S)
    dk.lathe_axis(p, [(0.0, 0.0), (0.04, 0.0), (0.04, 0.04), (0.05, 0.045), (0.05, 0.07), (0.0, 0.075)], tc + X * 0.3 + Y * 0.16,
                  Y, "M_Brass", segs=14)
    sg = nav.Face(p, tc + X * -0.3 - Z * 0.166, -X, -Z)
    sg.box(0.0, 0.0, 0.04, 0.2, 0.01, "M_Brass", bevel=0.003)
    sg.box(0.0, 0.0, 0.016, 0.17, 0.003, "M_Glass", c=0.01, bevel=0.0)
    sg.box(0.0, -0.03, 0.012, 0.1, 0.002, "M_Exhaust", c=0.01, bevel=0.0)
    sg.label(0.0, 0.14, 0.0, "OIL", size=0.016)


# --- Cabin fittings ---------------------------------------------------------------------------------
def tool_locker(p, xc, w, zf):
    """A steel locker against the bow either side of the telegraph: louvred doors, latches, a
    wooden top with a brass edge, and things left on it."""
    h = 0.84
    d = 0.3
    zc = zf + d * 0.5
    dk.rbox(p, (xc, FY + h * 0.5, zc), (w, h, d), "M_Steel", bevel=0.01)
    dk.rbox(p, (xc, FY + h + 0.02, zc + 0.01), (w + 0.04, 0.04, d + 0.04), "M_WoodDark", bevel=0.008)
    dk.rbox(p, (xc, FY + h + 0.02, zc + d * 0.5 + 0.03), (w + 0.04, 0.045, 0.008), "M_Brass", bevel=0.002)
    f = nav.Face(p, (xc, FY, zf + d), X, Z)
    for k in range(2):
        b = 0.22 + k * 0.4
        f.box(0.0, b, w - 0.06, 0.34, 0.012, "M_Steel", bevel=0.006)
        f.louvres(0.0, b + 0.06, w - 0.2, 0.12, 5, 0.012, mat="M_Steel")
        f.handle(w * 0.5 - 0.07, b - 0.06, b - 0.12, 0.012)
        for sa in (-1, 1):
            f.screw(sa * (w * 0.5 - 0.045), b + 0.15, 0.012)
            f.screw(sa * (w * 0.5 - 0.045), b - 0.15, 0.012)
        f.label(-0.05, b - 0.1, 0.012, ("SPARES" if k == 0 else "TOOLS"), size=0.014)


def oil_can(p, c):
    c = Vector(c)
    dk.lathe_axis(p, [(0.0, 0.0), (0.06, 0.0), (0.065, 0.01), (0.065, 0.06), (0.04, 0.1), (0.012, 0.12), (0.012, 0.13),
                      (0.0, 0.13)], c, Y, "M_Copper", segs=16)
    dk.bent_tube(p, [c + Y * 0.12, c + Y * 0.2 + X * 0.04, c + Y * 0.26 + X * 0.16], 0.004, "M_Brass", bend=0.03, segs=6)
    dk.bent_tube(p, [c + Y * 0.05 - X * 0.065, c + Y * 0.07 - X * 0.12, c + Y * 0.1 - X * 0.05], 0.006, "M_Brass", bend=0.02)


def fuel_can(p, c, yaw=0.0):
    c = Vector(c)
    rot = Matrix.Rotation(yaw, 3, "Y")
    dk.rbox(p, c + Y * 0.22, (0.17, 0.44, 0.32), "M_RedEnamel", bevel=0.02)
    for s in (-1, 1):
        dk.rbox(p, c + Y * 0.22 + rot @ Vector((s * 0.086, 0.0, 0.0)), (0.006, 0.3, 0.2), "M_RedEnamel", bevel=0.004,
                rot=rot)
    for dz in (-0.06, 0.0, 0.06):
        dk.bent_tube(p, [c + rot @ Vector((0.0, 0.44, dz - 0.03)), c + rot @ Vector((0.0, 0.48, dz - 0.03)),
                         c + rot @ Vector((0.0, 0.48, dz + 0.03)), c + rot @ Vector((0.0, 0.44, dz + 0.03))], 0.007,
                     "M_RedEnamel", bend=0.01, segs=6)
    spout = c + rot @ Vector((0.0, 0.44, 0.12))
    dk.lathe_axis(p, [(0.0, 0.0), (0.025, 0.0), (0.025, 0.03), (0.03, 0.035), (0.03, 0.045), (0.0, 0.048)], spout, Y,
                  "M_Steel", segs=12)


def fire_extinguisher(p, c, wall_n):
    c = Vector(c)
    n = Vector(wall_n)
    dk.lathe_axis(p, [(0.0, 0.0), (0.055, 0.0), (0.06, 0.01), (0.06, 0.42), (0.05, 0.46), (0.025, 0.48), (0.02, 0.52),
                      (0.0, 0.52)], c, Y, "M_RedEnamel", segs=18)
    dk.lathe_axis(p, [(0.0, 0.52), (0.022, 0.52), (0.022, 0.55), (0.0, 0.56)], c, Y, "M_Brass", segs=12)
    dk.bent_tube(p, [c + Y * 0.53, c + Y * 0.55 + n * 0.05, c + Y * 0.45 + n * 0.08, c + Y * 0.3 + n * 0.07], 0.006,
                 "M_BlackEnamel", bend=0.03, segs=6)
    dk.bent_tube(p, [c + Y * 0.54, c + Y * 0.58 - n * 0.02 + Z * 0.04], 0.005, "M_Brass", segs=6)
    dk.torus(p, c + Y * 0.32, Y, 0.062, 0.008, "M_Steel", segs=18, rsegs=4)
    dk.rbox(p, c + Y * 0.32 - n * 0.07, (0.05, 0.06, 0.05), "M_Steel", bevel=0.006)
    right = Y.cross(n)
    dk.text(p, "FIRE", c + Y * 0.22 + n * 0.061, right, Y, 0.03, "M_DialFace", depth=0.0008)


def caged_lamp(p, c):
    c = Vector(c)
    dk.lathe_axis(p, [(0.0, 0.0), (0.07, 0.0), (0.07, -0.02), (0.04, -0.03), (0.0, -0.03)], c, Y, "M_Steel", segs=16)
    dk.lathe_axis(p, [(0.0, -0.03), (0.035, -0.03), (0.035, -0.06), (0.0, -0.06)], c, Y, "M_Brass", segs=12)
    dk.lathe_axis(p, [(0.0, -0.06), (0.04, -0.07), (0.055, -0.11), (0.05, -0.15), (0.03, -0.18), (0.0, -0.185)], c, Y,
                  "M_Bulb", segs=16)
    for k in range(6):
        t = math.tau * k / 6
        d = Vector((math.cos(t), 0.0, math.sin(t)))
        dk.bent_tube(p, [c - Y * 0.04 + d * 0.06, c - Y * 0.1 + d * 0.075, c - Y * 0.19 + d * 0.04, c - Y * 0.21], 0.003,
                     "M_Steel", bend=0.03, segs=4, caps=False)
    for y in (-0.08, -0.14):
        dk.torus(p, c + Y * y, Y, 0.074, 0.003, "M_Steel", segs=16, rsegs=4)


def build_interior(p):
    S = "M_Steel"
    # Tool lockers either side of the engine telegraph.
    for s in (1.0, -1.0):
        x0, x1 = s * 0.42, s * (IN_X - 0.03)
        tool_locker(p, (x0 + x1) * 0.5, abs(x1 - x0), -IN_Z + 0.01)
    oil_can(p, (0.85, FY + 0.88, -3.95))
    dk.rbox(p, (0.65, FY + 0.89, -3.92), (0.22, 0.02, 0.16), "M_Canvas", bevel=0.008, puff=0.01, rot=Matrix.Rotation(0.3, 3, "Y"))
    # Gauge board on the inboard side of the bow: oil, water, fuel, revs. It sits on the locker's
    # counter between the bow rib and the repeater's tacho (art-polish-list.md item 2).
    gb = nav.Face(p, (-0.87, FY + 1.2, -IN_Z + 0.04), X, Z)
    BW, BH = 0.66, 0.5
    GX = (-0.24, -0.08, 0.08, 0.24)
    gb.box(0.0, 0.0, BW, BH, 0.03, "M_WoodDark", bevel=0.008)
    gb.box(0.0, 0.0, BW - 0.07, BH - 0.07, 0.006, "M_BlackEnamel", c=0.03, bevel=0.003)
    for gx, cap, frac in zip(GX, ("OIL", "WATER", "FUEL", "REVS"), (0.55, 0.4, 0.7, 0.62)):
        gb.gauge(gx, 0.05, 0.036, 0.06, frac=frac)
        gb.label(gx, -0.05, 0.036, cap, size=0.012)
    for gx in GX:
        gb.toggle(gx, -0.14, 0.036, up=gx < 0.0)
    gb.screws4(0.0, 0.0, BW, BH, 0.03, inset=0.02, r=0.006, mat="M_Brass")
    gb.label(0.0, 0.19, 0.036, "ENGINE ROOM", size=0.016)
    # Copper capillaries from the gauges down behind the board into a brass gland plate on the
    # counter (they carry on through the locker and under the floor to the engines).
    top = FY + 0.88
    gz = -IN_Z + 0.06
    xs = [gb.P(gx, 0.0, 0.0).x for gx in GX]
    dk.rbox(p, ((xs[0] + xs[-1]) * 0.5, top + 0.006, gz), (xs[-1] - xs[0] + 0.08, 0.012, 0.05), "M_Brass", bevel=0.003)
    for gx in GX:
        a = gb.P(gx, -0.22, 0.0)
        G.pipe(p, [a, Vector((a.x, top + 0.035, a.z)), Vector((a.x, top + 0.012, gz))], 0.004,
               "M_Copper", bend=0.02, segs=6)
        dk.lathe_axis(p, [(0.0, 0.0), (0.011, 0.0), (0.011, 0.008), (0.007, 0.014), (0.0, 0.014)],
                      (a.x, top + 0.012, gz), Y, "M_Brass", segs=10)
    # Speaking tube down from the roof to a horn beside the board.
    G.pipe(p, [(-IN_X + 0.08, RY - 0.05, -IN_Z + 0.25), (-IN_X + 0.08, FY + 1.35, -IN_Z + 0.25),
               (-IN_X + 0.08, FY + 1.35, -IN_Z + 0.5)], 0.025, "M_Brass", bend=0.08)
    for y in (FY + 1.8, RY - 0.3):
        dk.torus(p, (-IN_X + 0.08, y, -IN_Z + 0.25), Y, 0.028, 0.006, "M_Brass", segs=14, rsegs=4)
        dk.bent_tube(p, [(-IN_X + 0.08, y, -IN_Z + 0.25), (-IN_X + 0.01, y, -IN_Z + 0.25)], 0.006, S)
    dk.lathe_axis(p, [(0.025, 0.0), (0.03, 0.02), (0.045, 0.08), (0.075, 0.12), (0.08, 0.13), (0.072, 0.13), (0.04, 0.09),
                      (0.021, 0.02)], (-IN_X + 0.08, FY + 1.35, -IN_Z + 0.48), Z, "M_Brass", segs=20, closed=True)
    # Folding seat on the inboard wall with a leather cushion and back pad.
    sx, sz = -IN_X + 0.24, -2.95
    dk.rbox(p, (sx, FY + 0.46, sz), (0.36, 0.02, 0.36), S, bevel=0.005)
    nav.cushion(p, Vector((sx, FY + 0.5, sz)), (0.34, 0.06, 0.34), Matrix.Identity(3), buttons=(2, 2), bevel=0.025)
    for dz in (-0.15, 0.15):
        dk.bent_tube(p, [(sx + 0.15, FY + 0.45, sz + dz), (sx + 0.12, FY, sz + dz)], 0.012, S)
        dk.bent_tube(p, [(-IN_X + 0.03, FY + 0.47, sz + dz), (-IN_X + 0.03, FY + 0.95, sz + dz)], 0.012, S)
        dk.lathe_axis(p, [(0.0, 0.0), (0.025, 0.0), (0.025, 0.006), (0.0, 0.006)], (sx + 0.12, FY, sz + dz), Y, S, segs=10)
    nav.cushion(p, Vector((-IN_X + 0.05, FY + 0.8, sz)), (0.26, 0.05, 0.34), Matrix(((0, 1, 0), (-1, 0, 0), (0, 0, 1))),
                buttons=(2, 2), bevel=0.02)
    # Fuel cans and an oil can in the outboard forward corner, held by a strap.
    fuel_can(p, (1.08, FY, -3.6))
    fuel_can(p, (1.08, FY, -3.25), yaw=0.08)
    dk.bent_tube(p, [(IN_X - 0.02, FY + 0.32, -3.8), (0.98, FY + 0.32, -3.8), (0.98, FY + 0.32, -3.05),
                     (IN_X - 0.02, FY + 0.32, -3.05)], 0.008, "M_Leather", bend=0.04, segs=6)
    oil_can(p, (1.15, FY, -2.85))
    # Ammunition boxes for the window gun, stacked aft of the window.
    gz1 = G.GUN_Z + G.WIN_HALF
    for k in range(3):
        rot = Matrix.Rotation(0.04 * (k - 1), 3, "Y")
        car_turret.ammo_box(p, (1.1, FY + 0.13 + k * 0.255, gz1 + 0.26 + (k % 2) * 0.03), rot)
    # Workbench with a vice, aft of the ammunition, and tools on it.
    bz = (gz1 + 0.55 + 0.45) * 0.5 + 0.0
    bz0, bz1 = gz1 + 0.5, 0.45
    bx0, bx1 = 0.98, IN_X - 0.02
    top_y = FY + 0.82
    dk.rbox(p, ((bx0 + bx1) * 0.5, top_y, (bz0 + bz1) * 0.5), (bx1 - bx0, 0.05, bz1 - bz0), "M_WoodDark", bevel=0.006)
    for z in (bz0 + 0.04, bz1 - 0.04):
        dk.rbox(p, (bx0 + 0.04, (FY + top_y) * 0.5, z), (0.04, top_y - FY, 0.04), S, bevel=0.005)
    dk.rbox(p, ((bx0 + bx1) * 0.5, FY + 0.25, (bz0 + bz1) * 0.5), (bx1 - bx0, 0.02, bz1 - bz0), S, bevel=0.004)
    vc = Vector((bx0 + 0.07, top_y + 0.025, bz0 + 0.25))
    dk.rbox(p, vc + Y * 0.03, (0.08, 0.06, 0.12), S, bevel=0.01)
    for dx in (-0.03, 0.05):
        dk.rbox(p, vc + Y * 0.09 + X * dx, (0.03, 0.08, 0.12), S, bevel=0.006)
    p.cyl(vc + Y * 0.08 - X * 0.05, vc + Y * 0.08 - X * 0.2, 0.008, S, segs=8)
    p.cyl(vc + Y * 0.08 - X * 0.2 - Z * 0.06, vc + Y * 0.08 - X * 0.2 + Z * 0.06, 0.006, S, segs=8)
    # A spanner and a hammer on the bench.
    sp = Vector((1.18, top_y + 0.028, bz0 + 0.5))
    dk.rbox(p, sp, (0.02, 0.006, 0.18), S, bevel=0.002, rot=Matrix.Rotation(0.4, 3, "Y"))
    for e in (-1, 1):
        dk.torus(p, sp + Matrix.Rotation(0.4, 3, "Y") @ Vector((0.0, 0.0, e * 0.1)), Y, 0.018, 0.006, S, segs=12, rsegs=4)
    hm = Vector((1.15, top_y + 0.04, bz1 - 0.18))
    dk.lathe_axis(p, [(0.0, 0.0), (0.012, 0.0), (0.014, 0.1), (0.011, 0.24), (0.0, 0.24)], hm, Vector((0.6, 0.0, -0.8)),
                  "M_Wood", segs=8)
    dk.rbox(p, hm + Vector((0.6, 0.0, -0.8)) * 0.24, (0.03, 0.03, 0.1), S, bevel=0.006,
            rot=Matrix.Rotation(math.atan2(0.6, -0.8), 3, "Y"))
    # Gun window: a padded leather sill roll and the canvas shutter rolled up under the head.
    p.cyl((IN_X - 0.03, G.SILL_Y + 0.04, G.GUN_Z - G.WIN_HALF), (IN_X - 0.03, G.SILL_Y + 0.04, gz1), 0.045, "M_Leather",
          segs=16)
    for k in range(7):
        z = G.GUN_Z - G.WIN_HALF + 0.1 + k * (2 * G.WIN_HALF - 0.2) / 6
        dk.torus(p, (IN_X - 0.03, G.SILL_Y + 0.04, z), Z, 0.046, 0.003, "M_WoodDark", segs=14, rsegs=4)
    p.cyl((IN_X - 0.06, G.HEAD_Y - 0.06, G.GUN_Z - G.WIN_HALF), (IN_X - 0.06, G.HEAD_Y - 0.06, gz1), 0.055, "M_Canvas",
          segs=16)
    for dz in (-G.WIN_HALF + 0.15, G.WIN_HALF - 0.15):
        z = G.GUN_Z + dz
        dk.torus(p, (IN_X - 0.06, G.HEAD_Y - 0.06, z), Z, 0.058, 0.01, "M_Leather", segs=16, rsegs=4)
        dk.bent_tube(p, [(IN_X - 0.06, G.HEAD_Y - 0.12, z), (IN_X - 0.06, G.HEAD_Y - 0.25, z)], 0.008, "M_Leather")
        dk.lathe_axis(p, [(0.0, 0.0), (0.012, 0.0), (0.012, 0.02), (0.0, 0.02)], (IN_X - 0.06, G.HEAD_Y - 0.27, z), Y, "M_Brass",
                      segs=8)
    # Fire extinguisher by the door, grab rails either side of it.
    fire_extinguisher(p, (-IN_X + 0.1, FY + 0.55, -1.4), X)
    for dz in (-G.DOOR_HALF - 0.12, G.DOOR_HALF + 0.12):
        dk.bent_tube(p, [(-IN_X + 0.01, FY + 0.65, dz), (-IN_X + 0.08, FY + 0.65, dz), (-IN_X + 0.08, FY + 1.75, dz),
                         (-IN_X + 0.01, FY + 1.75, dz)], 0.016, "M_Brass", bend=0.05)
        for y in (FY + 0.65, FY + 1.75):
            dk.lathe_axis(p, [(0.0, 0.0), (0.03, 0.0), (0.03, 0.008), (0.0, 0.008)], (-IN_X + 0.01, y, dz), X, "M_Brass",
                          segs=12)
    dk.rbox(p, (-IN_X + 0.02, FY + 2.0, 0.0), (0.04, 0.04, 2 * G.DOOR_HALF + 0.1), "M_Brass", bevel=0.008)
    # Fuel lines along both walls at knee height, clipped, with a cock in each.
    for side in (1.0, -1.0):
        spans = [(-3.85, 3.3)] if side > 0.0 else [(-3.85, -G.DOOR_HALF - 0.2), (G.DOOR_HALF + 0.2, 3.3)]
        x = side * (IN_X - 0.11)
        for z0, z1 in spans:
            p.cyl((x, FY + 0.32, z0), (x, FY + 0.32, z1), 0.014, "M_Copper", segs=10)
            z = z0 + 0.3
            while z < z1:
                dk.rbox(p, (side * (IN_X - 0.065), FY + 0.32, z), (0.09, 0.035, 0.02), S, bevel=0.004)
                dk.hex_bolt(p, (side * (IN_X - 0.03), FY + 0.32, z), X * -side, 0.007, 0.006, S)
                z += 0.6
        dk.valve(p, (x, FY + 0.32, 0.4 if side > 0 else 1.0), Z, Y, 0.014, mat="M_Brass", wheel_mat="M_RedEnamel")
    # Caged lamps under the roof.
    for z in (-2.3, 1.9):
        caged_lamp(p, (0.0, RY - 0.12, z))
        G.pipe(p, [(0.0, RY - 0.12, z), (0.0, RY - 0.12, z + 0.25 if z < 0 else z - 0.25)], 0.008, S)
    # Lining: rivet rows down each frame on the solid wall below the sill.
    for z in G.STATIONS:
        for side in (1.0, -1.0):
            if side < 0.0 and -G.DOOR_HALF - 0.01 < z < G.DOOR_HALF + 0.01:
                continue
            y = FY + 0.1
            while y < G.SILL_Y - 0.05:
                for dz in (-0.05, 0.05):
                    dk.dome_rivet(p, (side * (IN_X - 0.002), y, z + dz), X * -side, 0.005, "M_CarPaint")
                y += 0.09


# --- Outside ----------------------------------------------------------------------------------------
def roof_radiator(p):
    """A honeycomb radiator on the roof amidships, in a frame with vertical shutters at the front,
    piped down through the roof to the engines' header tanks."""
    c = Vector((0.0, RY + G.SKIN + 0.32, 1.95))
    w, h, d = 0.8, 0.5, 0.28
    dk.rbox(p, c, (w + 0.08, h + 0.08, d), "M_Steel", bevel=0.015)
    core = nav.Face(p, c - Z * (d * 0.5 + 0.001), -X, -Z)
    core.box(0.0, 0.0, w, h, 0.004, "M_Copper", bevel=0.0)
    for i in range(9):
        a = -w * 0.5 + w * (i + 0.5) / 9
        core.box(a, 0.0, 0.012, h, 0.05, "M_Steel", c=0.004, bevel=0.003)          # shutter vanes, half open
    p.cyl(core.P(-w * 0.5 - 0.02, h * 0.5 + 0.02, 0.03), core.P(w * 0.5 + 0.02, h * 0.5 + 0.02, 0.03), 0.006, "M_Steel",
          segs=8)
    for i in range(10):
        a = -w * 0.5 + w * i / 9
        dk.hex_bolt(p, core.P(a, h * 0.5 + 0.035, 0.002), -Z, 0.008, 0.006, "M_Steel")
    back = nav.Face(p, c + Z * (d * 0.5 + 0.001), X, Z)
    back.box(0.0, 0.0, w, h, 0.004, "M_Copper", bevel=0.0)
    for i in range(17):
        back.box(0.0, -h * 0.5 + h * (i + 0.5) / 17, w, 0.006, 0.008, "M_Steel", c=0.004, bevel=0.0)
    back.screws4(0.0, 0.0, w + 0.06, h + 0.06, 0.0, inset=0.012, r=0.008)
    for s in (-1.0, 1.0):
        dk.rbox(p, c + X * s * (w * 0.5 + 0.02) - Y * 0.3, (0.05, 0.2, d * 0.8), "M_Steel", bevel=0.01)
        G.pipe(p, [c + X * s * 0.3 + Z * (d * 0.5) - Y * 0.15, Vector((s * 0.3, RY + G.SKIN, c.z + 0.35)),
                   Vector((s * 0.3, RY - 0.1, c.z + 0.35))], 0.025, "M_Copper", bend=0.08)
        dk.flange(p, Vector((s * 0.3, RY + G.SKIN + 0.02, c.z + 0.35)), Y, 0.025, 0.045, 0.006, "M_Steel", bolts=4)
    dk.lathe_axis(p, [(0.0, 0.0), (0.035, 0.0), (0.035, 0.03), (0.045, 0.035), (0.045, 0.06), (0.0, 0.065)],
                  c + Y * (h * 0.5 + 0.04) + Z * 0.05, Y, "M_Brass", segs=14)


def build_exterior(p):
    S = "M_Steel"
    top = RY + G.SKIN
    # Strut shoes where the grey-box's struts land: doubler plates, lugs and pins.
    for z in (-3.0, 3.0):
        dk.rbox(p, (0.0, top + 0.01, z), (0.5, 0.02, 0.36), "M_CarSkin", bevel=0.006)
        for k in range(12):
            t = math.tau * k / 12
            dk.dome_rivet(p, (math.cos(t) * 0.2, top + 0.02, z + math.sin(t) * 0.14), Y, 0.007, "M_CarSkin")
        for dx in (-0.04, 0.04):
            dk.rbox(p, (dx, top + 0.1, z), (0.02, 0.18, 0.18), S, bevel=0.008)
        p.cyl((-0.07, top + 0.13, z), (0.07, top + 0.13, z), 0.018, S, segs=12)
        for s in (-1, 1):
            dk.hex_bolt(p, (s * 0.07, top + 0.13, z), X * s, 0.02, 0.012, S)
    # Railed walkway along the roof for the riggers, a treadplate strip with stanchions.
    dk.rbox(p, (0.0, top + 0.01, 0.0), (0.42, 0.02, 5.6), "M_FloorPlate", bevel=0.004)
    z = -2.7
    while z <= 2.7:
        for s in (-1.0, 1.0):
            dk.lathe_axis(p, [(0.0, 0.0), (0.025, 0.0), (0.025, 0.01), (0.012, 0.02), (0.01, 0.5), (0.0, 0.5)],
                          (s * 0.55, top, z), Y, S, segs=10)
        z += 0.9
    for s in (-1.0, 1.0):
        dk.bent_tube(p, [(s * 0.55, top + 0.5, -2.75), (s * 0.55, top + 0.5, 2.75)], 0.014, S)
    roof_radiator(p)
    # Rivet rows down each frame on the outer skin, and along the lower edges.
    for z in G.STATIONS:
        pts = G.half_profile()
        pts = pts + [(-x, y) for x, y in reversed(pts)]
        for (ax, ay), (bx, by) in zip(pts, pts[1:]):
            a = Vector((ax, ay))
            b = Vector((bx, by))
            seg = b - a
            if seg.length < 1e-4:
                continue
            nrm = Vector((seg.y, -seg.x)).normalized()
            if nrm.dot(a + b) < 0.0:
                nrm = -nrm
            band = abs(abs(ax) - IN_X) < 1e-3 and abs(abs(bx) - IN_X) < 1e-3 and G.SILL_Y - 0.01 < min(ay, by) and \
                max(ay, by) < G.HEAD_Y + 0.01
            if band:
                continue
            if ax < 0 and bx < 0 and -G.DOOR_HALF < z < G.DOOR_HALF and min(ay, by) > FY - 0.05:
                continue
            n = max(1, int(seg.length / 0.09))
            for k in range(n):
                q = a + seg * ((k + 0.5) / n) + nrm * (G.SKIN + 0.002)
                dk.dome_rivet(p, (q.x, q.y, z), Vector((nrm.x, nrm.y, 0.0)), 0.007, "M_CarSkin")
    # Rubbing strakes along the outer bottom edges, and a leather buffer under the belly.
    for side in (1.0, -1.0):
        spans = [(-IN_Z, IN_Z)] if side > 0.0 else [(-IN_Z, -G.DOOR_HALF - 0.05), (G.DOOR_HALF + 0.05, IN_Z)]
        for z0, z1 in spans:
            dk.rbox(p, (side * (IN_X + G.SKIN + 0.02), FY - 0.05, (z0 + z1) * 0.5), (0.05, 0.06, z1 - z0), "M_WoodDark",
                    bevel=0.015)
            z = z0 + 0.15
            while z < z1 - 0.1:
                dk.hex_bolt(p, (side * (IN_X + G.SKIN + 0.046), FY - 0.05, z), X * side, 0.008, 0.005, S)
                z += 0.4
    yb = G.BELLY_Y - G.SKIN - 0.12
    dk.lathe_axis(p, [(0.0, -2.55), (0.05, -2.53), (0.11, -2.47), (0.14, -2.38), (0.14, 2.38), (0.11, 2.47), (0.05, 2.53),
                      (0.0, 2.55)], (0.0, yb, 0.0), Z, "M_Leather", segs=20)
    for k in range(11):
        dk.torus(p, (0.0, yb, -2.2 + k * 0.44), Z, 0.141, 0.004, "M_WoodDark", segs=20, rsegs=4)
    for z in (-2.0, 0.0, 2.0):
        for s in (-1, 1):
            dk.bent_tube(p, [(s * 0.06, G.BELLY_Y - G.SKIN, z), (s * 0.09, yb + 0.06, z)], 0.012, S)
    # Step and grab handles under the door, outside.
    dk.rbox(p, (-IN_X - G.SKIN - 0.15, FY - 0.04, 0.0), (0.3, 0.03, 0.8), "M_FloorPlate", bevel=0.006)
    for dz in (-0.35, 0.35):
        dk.bent_tube(p, [(-IN_X - G.SKIN, FY - 0.25, dz), (-IN_X - G.SKIN - 0.28, FY - 0.06, dz)], 0.016, S)
