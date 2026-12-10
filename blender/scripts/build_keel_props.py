"""Build the Lift keel props: what KeelBays hangs and stands in the keel bays.

M7 detail pass (IMPLEMENTATION.md §15, refs/keel-crew-quarters.jpg). Until now KeelBays drew
these from boxes and spheres; `StationArt` hands these meshes to it instead, and it keeps its
own colliders. Each prop is written about the pivot KeelBays already uses, for the STARBOARD
side (the walkway is towards -x); KeelBays turns port ones half round about y (not mirrored,
so stencils still read):

  Keel_cot        on the floor under the cot's centre: a folding tube cot along the walkway,
                  0.6 x 1.9 m, canvas at 0.32 m
  Keel_table      on the floor under the table's centre, the bench 0.7 m forward of it
  Keel_hammock    at the hammock's centre (1.05 m up): slung along the walkway
  Keel_bag        at the top of a ballast bag, its centre 0.54 m below (KeelBays scales this
                  node as the bag drains, so the bag shrinks up into its sling)
  Keel_bag_sling  at the top of the bag too: the slings up to the girder
  Keel_fuel_tank  at the tank's centre, lying along the ship, radius 0.4, 2.2 m long

Run headless: blender --background --factory-startup --python blender/scripts/build_keel_props.py -- --export
"""
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_control_car as kit  # noqa: E402
import car_navcomms as nav  # noqa: E402
import detail_kit as dk  # noqa: E402

EXPORT = "--export" in sys.argv
COLLECTION = "KeelProps"

kit.MATS.update({
    "M_BagCanvas": ((0.5, 0.45, 0.33), 0.0, 0.85, 0.0, False),
    "M_TankPaint": ((0.6, 0.61, 0.58), 0.6, 0.4, 0.0, False),
})

Part = kit.Part
X = Vector((1.0, 0.0, 0.0))
Y = Vector((0.0, 1.0, 0.0))
Z = Vector((0.0, 0.0, 1.0))


def sheet(p, fn, nu, nv, thick, mat):
    """A thin closed sheet over the (u, v) unit square: fn(u, v) -> point on its upper face."""
    top, bot = [], []
    for i in range(nu + 1):
        rt, rb = [], []
        for j in range(nv + 1):
            q = Vector(fn(i / nu, j / nv))
            rt.append(p.v(q))
            rb.append(p.v(q - Y * thick))
        top.append(rt)
        bot.append(rb)
    faces = []
    for i in range(nu):
        for j in range(nv):
            faces.append(p.face([top[i][j], top[i][j + 1], top[i + 1][j + 1], top[i + 1][j]], mat))
            faces.append(p.face([bot[i][j], bot[i + 1][j], bot[i + 1][j + 1], bot[i][j + 1]], mat))
    for i in range(nu):
        for j in (0, nv):
            faces.append(p.face([top[i][j], top[i + 1][j], bot[i + 1][j], bot[i][j]], mat))
    for j in range(nv):
        for i in (0, nu):
            faces.append(p.face([top[i][j], bot[i][j], bot[i][j + 1], top[i][j + 1]], mat))
    p._solid(faces)


# --- Cot -----------------------------------------------------------------------------------------
def build_cot(p):
    w, L, h = 0.6, 1.9, 0.32
    S = "M_Steel"
    hw, hl = w * 0.5, L * 0.5
    # Tube frame: two side rails and end bars, the canvas laced over them.
    for sx in (-1, 1):
        p.cyl((sx * hw, h, -hl), (sx * hw, h, hl), 0.014, S, segs=10)
    for sz in (-1, 1):
        p.cyl((-hw, h, sz * hl), (hw, h, sz * hl), 0.014, S, segs=10)
        for sx in (-1, 1):
            dk.lathe_axis(p, [(0.0, 0.0), (0.018, 0.0), (0.018, 0.03), (0.0, 0.032)], (sx * hw, h, sz * hl), -sz * Z, S, segs=8)
    # Folding X legs at each end and amidships, with rubber feet.
    for zl in (-hl + 0.12, 0.0, hl - 0.12):
        a0, a1 = Vector((-hw + 0.02, h - 0.01, zl - 0.12)), Vector((hw - 0.02, 0.0, zl + 0.12))
        b0, b1 = Vector((hw - 0.02, h - 0.01, zl - 0.12)), Vector((-hw + 0.02, 0.0, zl + 0.12))
        for a, b in ((a0, a1), (b0, b1)):
            p.cyl(a, b, 0.011, S, segs=8)
            dk.lathe_axis(p, [(0.0, 0.0), (0.02, 0.0), (0.02, 0.025), (0.0, 0.03)], Vector((b.x, 0.0, b.z)), Y, "M_BlackEnamel",
                          segs=8)
        dk.hex_bolt(p, ((a0 + a1) * 0.5), X, 0.01, 0.008, S)
    # Canvas, sagging between the rails, and lacing round the rails.
    def canvas(u, v):
        x = -hw + 0.01 + (w - 0.02) * u
        z = -hl + 0.03 + (L - 0.06) * v
        sag = 0.05 * (1.0 - (2.0 * u - 1.0) ** 2) * (1.0 - (2.0 * v - 1.0) ** 6)
        return (x, h + 0.012 - sag, z)
    sheet(p, canvas, 8, 16, 0.006, "M_Canvas")
    z = -hl + 0.08
    while z < hl - 0.05:
        for sx in (-1, 1):
            dk.torus(p, (sx * hw, h, z), Z, 0.02, 0.0035, "M_Rope", segs=8, rsegs=4)
        z += 0.12
    # A grey blanket folded at the foot, a pillow at the head, a kit bag and boots underneath.
    dk.rbox(p, (0.0, h + 0.03, hl - 0.3), (0.52, 0.07, 0.36), "M_Wool", bevel=0.03, segments=3, puff=0.015)
    for k in range(3):
        dk.rbox(p, (0.0, h + 0.07 - k * 0.022, hl - 0.48 + k * 0.004), (0.53, 0.02, 0.02), "M_Wool", bevel=0.009)
    dk.rbox(p, (0.0, h + 0.035, -hl + 0.2), (0.42, 0.09, 0.26), "M_Canvas", bevel=0.04, segments=3, puff=0.03)
    kb = Vector((0.05, 0.13, 0.15))
    dk.lathe_axis(p, [(0.0, -0.32), (0.09, -0.3), (0.12, -0.25), (0.13, 0.2), (0.11, 0.28), (0.05, 0.32), (0.0, 0.33)], kb, Z,
                  "M_BagCanvas", segs=18)
    dk.torus(p, kb + Z * 0.28, Z, 0.105, 0.008, "M_Rope", segs=16, rsegs=4)
    for bx in (-0.12, -0.02):
        dk.rbox(p, (bx - 0.05, 0.04, -0.5), (0.09, 0.08, 0.27), "M_Leather", bevel=0.03, segments=3)
        dk.lathe_axis(p, [(0.0, 0.0), (0.05, 0.0), (0.055, 0.1), (0.055, 0.22), (0.05, 0.24), (0.0, 0.24)],
                      (bx - 0.05, 0.06, -0.58), Y, "M_Leather", segs=14)


# --- Table and bench ------------------------------------------------------------------------------
def build_table(p):
    S, W = "M_Steel", "M_Wood"
    # Folding table: a top with a fiddle rail, hinged off the girder on a drop leg.
    top_y = 0.42
    dk.rbox(p, (0.0, top_y, 0.0), (0.5, 0.03, 0.9), W, bevel=0.008)
    for sx in (-1, 1):
        dk.rbox(p, (sx * 0.24, top_y + 0.025, 0.0), (0.015, 0.025, 0.9), "M_WoodDark", bevel=0.004)
    for sz in (-1, 1):
        dk.rbox(p, (0.0, top_y + 0.025, sz * 0.44), (0.5, 0.025, 0.015), "M_WoodDark", bevel=0.004)
    for sz in (-1, 1):
        p.cyl((0.22, top_y - 0.03, sz * 0.4), (0.22, top_y - 0.03, sz * 0.3), 0.01, S, segs=8)
        dk.bent_tube(p, [(-0.18, top_y - 0.02, sz * 0.38), (-0.18, 0.02, sz * 0.38)], 0.012, S)
        dk.lathe_axis(p, [(0.0, 0.0), (0.03, 0.0), (0.03, 0.02), (0.0, 0.02)], (-0.18, 0.0, sz * 0.38), Y, S, segs=10)
    dk.bent_tube(p, [(-0.18, 0.2, -0.38), (-0.18, 0.2, 0.38)], 0.008, S)
    # Things on it: two enamel mugs, a plate, a hand of cards and the deck, a thermos flask.
    for mx, mz in ((-0.1, -0.25), (0.12, 0.2)):
        c = Vector((mx, top_y + 0.015, mz))
        dk.lathe_axis(p, [(0.0, 0.0), (0.035, 0.0), (0.04, 0.008), (0.04, 0.08), (0.042, 0.085), (0.036, 0.085),
                          (0.034, 0.012), (0.0, 0.012)], c, Y, "M_DialFace", segs=16)
        dk.torus(p, c + Y * 0.045 + X * 0.045, Z, 0.022, 0.005, "M_DialFace", segs=10, rsegs=4)
        dk.torus(p, c + Y * 0.085, Y, 0.04, 0.002, "M_Ink", segs=16, rsegs=3)
    dk.lathe_axis(p, [(0.0, 0.0), (0.08, 0.0), (0.11, 0.012), (0.115, 0.018), (0.1, 0.015), (0.0, 0.008)],
                  (0.05, top_y + 0.015, -0.02), Y, "M_DialFace", segs=24)
    for k in range(5):
        a = -0.4 + 0.2 * k
        dk.rbox(p, (-0.12 + 0.02 * k, top_y + 0.017 + 0.001 * k, 0.05), (0.06, 0.001, 0.09), "M_Paper", bevel=0.0,
                rot=Matrix.Rotation(a, 3, "Y"))
    dk.rbox(p, (0.1, top_y + 0.025, -0.05), (0.06, 0.02, 0.09), "M_Paper", bevel=0.002)
    fl = Vector((-0.15, top_y + 0.015, 0.3))
    dk.lathe_axis(p, [(0.0, 0.0), (0.045, 0.0), (0.045, 0.22), (0.035, 0.25), (0.035, 0.28), (0.0, 0.28)], fl, Y, "M_GreenPaint",
                  segs=16)
    dk.lathe_axis(p, [(0.0, 0.25), (0.04, 0.25), (0.04, 0.31), (0.0, 0.31)], fl, Y, "M_Alu", segs=16)
    # Bench forward of it: a plank on two trestles.
    bz = -0.7
    dk.rbox(p, (0.1, 0.25, bz), (0.3, 0.035, 0.6), W, bevel=0.006)
    for sz in (-1, 1):
        for sx in (-1, 1):
            dk.bent_tube(p, [(0.1 + sx * 0.12, 0.235, bz + sz * 0.24), (0.1 + sx * 0.14, 0.0, bz + sz * 0.24)], 0.011, S)
        p.cyl((0.1 - 0.13, 0.12, bz + sz * 0.24), (0.1 + 0.13, 0.12, bz + sz * 0.24), 0.008, S, segs=8)


# --- Hammock ---------------------------------------------------------------------------------------
def build_hammock(p):
    w, L = 0.45, 1.8
    hw, hl = w * 0.5, L * 0.5
    sag, curl = 0.14, 0.08

    def bed(u, v):
        x = -hw + w * u
        z = -hl + L * v
        y = -sag * (1.0 - (2.0 * v - 1.0) ** 2) + curl * (2.0 * u - 1.0) ** 2 * (0.4 + 0.6 * (1.0 - (2.0 * v - 1.0) ** 2))
        return (x * (0.7 + 0.3 * (2.0 * v - 1.0) ** 2), y, z)
    sheet(p, bed, 8, 18, 0.006, "M_Canvas")
    # Spreader bars, clews fanning to a ring at each end, and the rope up to the girder hook.
    for sz in (-1, 1):
        zb = sz * (hl + 0.05)
        dk.lathe_axis(p, [(0.0, -hw - 0.04), (0.014, -hw - 0.03), (0.016, 0.0), (0.014, hw + 0.03), (0.0, hw + 0.04)],
                      (0.0, 0.02, zb), X, "M_Wood", segs=8)
        ring = Vector((0.0, 0.15, zb + sz * 0.35))
        dk.torus(p, ring, X, 0.03, 0.006, "M_Steel", segs=12, rsegs=4)
        for k in range(6):
            x = -hw + w * (k + 0.5) / 6
            p.cyl((x * 0.85, 0.02, zb), ring - Z * sz * 0.02, 0.003, "M_Rope", segs=4)
            p.cyl((x * 0.85, 0.0, sz * (hl - 0.02)), (x * 0.85, 0.02, zb), 0.003, "M_Rope", segs=4)
        hook = Vector((0.15, 0.75, zb + sz * 0.6))
        p.cyl(ring + Z * sz * 0.02, hook, 0.008, "M_Rope", segs=6)
        dk.torus(p, hook + Y * 0.03, X, 0.03, 0.008, "M_Steel", segs=12, rsegs=4, arc=math.pi * 1.3, start=-math.pi * 0.4)
    # A rolled blanket at one end.
    dk.lathe_axis(p, [(0.0, -0.2), (0.06, -0.2), (0.07, -0.18), (0.07, 0.18), (0.06, 0.2), (0.0, 0.2)], (0.0, -0.02, hl - 0.3),
                  X, "M_Wool", segs=14)
    for dx in (-0.12, 0.12):
        dk.torus(p, (dx, -0.02, hl - 0.3), X, 0.072, 0.006, "M_Leather", segs=14, rsegs=4)


# --- Ballast bag -----------------------------------------------------------------------------------
BAG_TOP = 0.54     # the bag's top above its centre (KeelBays: radius 0.45, height 1.08)


def bag_profile():
    """(r, y) down from the hang point: a neck, the shoulder, the belly and a rounded bottom."""
    pts = [(0.0, 0.0), (0.06, 0.0), (0.075, -0.03), (0.1, -0.08), (0.22, -0.18), (0.36, -0.32), (0.43, -0.48),
           (0.45, -0.62), (0.43, -0.78), (0.37, -0.92), (0.25, -1.02), (0.1, -1.07), (0.0, -1.08)]
    return pts


def build_bag(p):
    prof = bag_profile()
    dk.lathe_axis(p, [(r, y) for r, y in prof], (0.0, 0.0, 0.0), Y, "M_BagCanvas", segs=32)
    # Vertical seams (8 gores) and two load bands with a rope net between them.
    for k in range(8):
        t = math.tau * k / 8
        d = Vector((math.cos(t), 0.0, math.sin(t)))
        pts = [d * (r + 0.004) + Y * y for r, y in prof[2:-1]]
        dk.bent_tube(p, pts, 0.005, "M_BagCanvas", bend=0.05, segs=4)
    for y in (-0.3, -0.62):
        r = [rr for rr, yy in prof if yy <= y][0] if y > -0.5 else 0.45
        dk.torus(p, Y * y, Y, r + 0.006, 0.012, "M_Leather", segs=32, rsegs=5)
    for k in range(12):
        t = math.tau * (k + 0.5) / 12
        d = Vector((math.cos(t), 0.0, math.sin(t)))
        p.cyl(d * 0.37 + Y * -0.3, d * 0.085 + Y * -0.05, 0.005, "M_Rope", segs=4)
    # Neck: a brass filler collar with the fill hose up out of it.
    dk.lathe_axis(p, [(0.0, -0.06), (0.085, -0.06), (0.085, 0.0), (0.06, 0.02), (0.0, 0.02)], (0.0, 0.0, 0.0), Y, "M_Brass",
                  segs=20)
    dk.bolt_ring(p, Y * 0.0, Y, 0.072, 8, 0.007, 0.005, "M_Steel")
    # Dump valve at the bottom with its pull cord up to the walkway side.
    bv = Vector((0.0, -1.08, 0.0))
    dk.lathe_axis(p, [(0.0, 0.0), (0.05, 0.0), (0.05, -0.03), (0.035, -0.05), (0.035, -0.12), (0.045, -0.13), (0.045, -0.15),
                      (0.0, -0.15)], bv, Y, "M_Brass", segs=16)
    p.cyl(bv + Y * -0.08, bv + Y * -0.08 - X * 0.08, 0.006, "M_Steel", segs=6)
    dk.torus(p, bv + Y * -0.08 - X * 0.1, Z, 0.02, 0.004, "M_Steel", segs=10, rsegs=4)
    # Stencil, facing the walkway.
    dk.text(p, "WATER BALLAST", Vector((-0.452, -0.66, 0.0)), Z, Y, 0.06, "M_DialFace", depth=0.0008)


def build_bag_sling(p):
    """Four slings from the neck to a shackle, and a chain up to a hook on the girder above and
    inboard of the bag (where the grey-box's sling was)."""
    sh = Vector((-0.08, 0.32, 0.0))
    for k in range(4):
        t = math.tau * k / 4 + math.pi / 4
        a = Vector((math.cos(t) * 0.085, -0.02, math.sin(t) * 0.085))
        p.cyl(a, sh - Y * 0.03, 0.006, "M_Rope", segs=5)
    dk.torus(p, sh, Z, 0.03, 0.007, "M_Steel", segs=12, rsegs=4, arc=math.pi * 1.5, start=math.pi * 0.75)
    p.cyl(sh + X * -0.03 + Y * 0.02, sh + X * 0.03 + Y * 0.02, 0.006, "M_Steel", segs=6)
    top = Vector((-0.2, 0.86, 0.0))
    dk.chain(p, sh + Y * 0.02, top, 0.055, 0.006, "M_Steel", side=Z)
    dk.rbox(p, top + Y * 0.04, (0.1, 0.03, 0.08), "M_Steel", bevel=0.005)
    dk.torus(p, top + Y * 0.015, Z, 0.025, 0.007, "M_Steel", segs=12, rsegs=4, arc=math.pi * 1.4, start=math.pi * 0.8)


# --- Fuel tank ------------------------------------------------------------------------------------
# Shared with build_keel.py's tank bearers and feed: where the bearers' tops are below the tank's
# centre, and where the tank's outlet stub ends (tank-local, starboard tank; port tanks are turned
# about y).
TANK_BEARER_DROP = 0.6
TANK_OUTLET = (-0.12, -0.51, -0.8)


def _saddle(p, r, yb, zc, w, mat, t=0.012):
    """A cradle saddle: a plate in the x-y plane at zc, from y = yb up to an arc of radius r
    (centred on the origin) between x = -w/2 and w/2, with a flange along its foot."""
    pts = [Vector((-w * 0.5, yb)), Vector((w * 0.5, yb))]
    n = 10
    x0 = w * 0.5
    a0 = math.atan2(-math.sqrt(max(r * r - x0 * x0, 0.0)), x0)
    a1 = math.atan2(-math.sqrt(max(r * r - x0 * x0, 0.0)), -x0)
    for k in range(n + 1):
        ang = a0 + (a1 - a0) * k / n
        pts.append(Vector((r * math.cos(ang), r * math.sin(ang))))
    # a0 is at the right (x0), going round the bottom to the left: the points run right to left.
    top = [p.bm.verts.new(kit.g2b((q.x, q.y, zc + t * 0.5))) for q in pts]
    bot = [p.bm.verts.new(kit.g2b((q.x, q.y, zc - t * 0.5))) for q in pts]
    faces = [p.face(top, mat), p.face(list(reversed(bot)), mat)]
    m = len(pts)
    for k in range(m):
        j = (k + 1) % m
        faces.append(p.face([top[k], bot[k], bot[j], top[j]], mat))
    p._solid(faces)
    p.box(Vector((0.0, yb + 0.004, zc)), (w + 0.04, 0.008, 0.1), mat)
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            dk.hex_bolt(p, Vector((sx * (w * 0.5 + 0.005), yb + 0.008, zc + sz * 0.035)), Y, 0.007, 0.006, mat)


def build_fuel_tank(p):
    R, L = 0.4, 2.2
    hl = L * 0.5
    S, T = "M_Steel", "M_TankPaint"
    prof = [(0.0, -hl), (0.16, -hl + 0.008), (0.28, -hl + 0.03), (0.36, -hl + 0.07), (0.395, -hl + 0.12), (R, -hl + 0.16),
            (R, hl - 0.16), (0.395, hl - 0.12), (0.36, hl - 0.07), (0.28, hl - 0.03), (0.16, hl - 0.008), (0.0, hl)]
    dk.lathe_axis(p, prof, (0.0, 0.0, 0.0), Z, T, segs=40)
    # Riveted seams: the head joints and two girth seams; a lap down the top.
    for z in (-hl + 0.16, -0.37, 0.37, hl - 0.16):
        dk.torus(p, Z * z, Z, R + 0.002, 0.006, T, segs=40, rsegs=4)
        for k in range(36):
            t = math.tau * k / 36
            d = Vector((math.cos(t), math.sin(t), 0.0))
            dk.dome_rivet(p, d * (R + 0.006) + Z * (z + 0.015), d, 0.005, T)
    z = -hl + 0.2
    while z < hl - 0.2:
        dk.dome_rivet(p, Vector((0.0, R + 0.002, z)), Y, 0.005, T)
        z += 0.06
    # The cradle (art-polish-list.md item 5): at each strap station a riveted steel saddle down to
    # the bearer under it (build_keel.py's tank bearers, their top at y = -TANK_BEARER_DROP), a
    # felt pad on the saddle, and a steel band over the top whose ends are tied down to the
    # bearer by rods with turnbuckles.
    yb = -TANK_BEARER_DROP
    for zc in (-0.62, 0.62):
        _saddle(p, R + 0.024, yb, zc, 0.36, S)
        dk.torus(p, Z * zc, Z, R + 0.012, 0.012, "M_Wool", segs=40, rsegs=4, arc=math.pi * 0.5, start=math.pi * 0.25)
        n = 20
        for k in range(n):
            t0, t1 = math.pi * k / n, math.pi * (k + 1) / n
            a0 = Vector((math.cos(t0), math.sin(t0), 0.0)) * (R + 0.01)
            a1 = Vector((math.cos(t1), math.sin(t1), 0.0)) * (R + 0.01)
            d = (a1 - a0)
            rad = ((a0 + a1) * 0.5).normalized()
            p.box((a0 + a1) * 0.5 + Z * zc, (0.006, d.length + 0.002, 0.05), S,
                  Matrix((rad, d.normalized(), Z)).transposed())
        for sx in (-1.0, 1.0):
            top = Vector((sx * (R + 0.03), 0.0, zc))
            # The band's end lug, the tie rod down to a bolted lug on the bearer, a turnbuckle.
            p.box(Vector((sx * (R + 0.018), 0.0, zc)), (0.03, 0.03, 0.05), S)
            foot = Vector((sx * (R + 0.03), yb, zc))
            p.cyl(top, foot + Y * 0.03, 0.007, S, segs=6)
            p.box(foot + Y * 0.015, (0.04, 0.03, 0.05), S)
            dk.hex_bolt(p, foot + Y * 0.03 + X * (sx * 0.012), Y, 0.007, 0.006, S)
            m = (top + foot) * 0.5
            dk.lathe_axis(p, [(0.0, -0.06), (0.011, -0.055), (0.015, -0.035), (0.015, 0.035), (0.011, 0.055), (0.0, 0.06)], m, Y,
                          "M_Brass", segs=8)
    # Filler on top with a chained cap, a vent pipe, and the sight gauge on the walkway side.
    fc = Vector((0.0, R, 0.5))
    dk.lathe_axis(p, [(0.0, -0.02), (0.06, -0.02), (0.06, 0.06), (0.07, 0.065), (0.07, 0.09), (0.0, 0.095)], fc, Y, "M_Brass",
                  segs=18)
    dk.bent_tube(p, [fc + Y * 0.08 + X * 0.07, fc + Y * 0.04 + X * 0.12, fc + Y * -0.005 + X * 0.16], 0.003, S, segs=4)
    # Vent: a copper riser to a gooseneck, its mouth turned down under a gauze flame trap.
    vb = Vector((0.15, R - 0.01, -0.35))
    dk.lathe_axis(p, [(0.0, 0.0), (0.03, 0.0), (0.03, 0.02), (0.0, 0.02)], vb, Y, "M_Brass", segs=12)
    dk.bent_tube(p, [vb, vb + Y * 0.3, vb + Y * 0.38 + X * 0.08, vb + Y * 0.3 + X * 0.16, vb + Y * 0.2 + X * 0.16], 0.012,
                 "M_Copper", bend=0.05)
    dk.lathe_axis(p, [(0.0, 0.0), (0.022, 0.0), (0.026, -0.01), (0.026, -0.05), (0.0, -0.05)], vb + Y * 0.2 + X * 0.16, Y,
                  "M_Brass", segs=12)
    dk.torus(p, vb + Y * 0.17 + X * 0.16, Y, 0.026, 0.003, "M_Steel", segs=12, rsegs=4)
    g = nav.Face(p, (-R - 0.03, 0.0, 0.0), Z, -X)
    g.box(0.0, 0.0, 0.05, 0.6, 0.012, "M_Brass", c=-0.012, bevel=0.004)
    g.box(0.0, 0.0, 0.016, 0.54, 0.006, "M_Glass", bevel=0.0)
    g.box(0.0, -0.08, 0.012, 0.36, 0.004, "M_Copper", bevel=0.0)
    for k in range(7):
        g.box(0.03, -0.24 + k * 0.08, 0.014, 0.003, 0.003, "M_Ink", bevel=0.0)
    for b in (-0.3, 0.3):
        dk.lathe_axis(p, [(0.0, 0.0), (0.016, 0.0), (0.016, 0.03), (0.0, 0.03)], g.P(0.0, b, -0.012), X, "M_Brass", segs=10)
    # Outlet at the bottom: a cock with a T handle and the feed line down into the walkway's run.
    # The feed from there (to the port fuel main) is build_keel.py's (fuel_feed), from TANK_OUTLET.
    oc = Vector((TANK_OUTLET[0], -R, TANK_OUTLET[2]))
    p.cyl(oc, Vector(TANK_OUTLET) + Y * 0.02, 0.014, "M_Copper", segs=10)
    dk.valve(p, oc - Y * 0.06, Y, -X, 0.014, mat="M_Brass", wheel_mat="M_RedEnamel")
    dk.flange(p, Vector(TANK_OUTLET) + Y * 0.02, Y, 0.014, 0.034, 0.012, "M_Copper", bolts=4)
    # Stencils, facing the walkway.
    dk.text(p, "FUEL", Vector((-R - 0.004, 0.12, 0.45)), Z, Y, 0.12, "M_RedEnamel", depth=0.001)
    dk.text(p, "1100 L   NO NAKED LIGHTS", Vector((-R - 0.004, -0.05, 0.1)), Z, Y, 0.045, "M_Ink", depth=0.0008)


PROPS = {
    "Keel_cot": build_cot,
    "Keel_table": build_table,
    "Keel_hammock": build_hammock,
    "Keel_bag": build_bag,
    "Keel_bag_sling": build_bag_sling,
    "Keel_fuel_tank": build_fuel_tank,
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
    print("KeelProps built:", ", ".join("%s %d" % (n, len(o.data.polygons)) for n, o in objs.items()))
    return coll


def export(coll):
    path = os.path.join(kit.repo_root(), "game", "assets", "models", "keel_props.glb")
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
