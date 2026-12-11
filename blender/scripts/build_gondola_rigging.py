"""Build the connections between the keel and the four engine gondolas, in ship space.

M7 art pass (zeppelin-blender-brief.md §3: gondolas "reached by external catwalks").
Per gondola:
  - the suspension: a pair of streamlined struts fore and aft from the hull down to the roof's
    centre line (where the grey-box's struts are), an outboard strut at each to the roof's
    outer edge, crossed bracing wires between them, and drag wires to the gondola's ends;
    fittings where they meet the hull and the roof
  - the catwalk from the keel door down to the gondola door: a deck with cleats on two lattice
    stringers, stanchions with a handrail and a mid wire on both sides, hung from the hull by
    wires, and a door frame with a canvas hood where it passes through the envelope

Visual only: Godot keeps the grey-box catwalk's deck and rail collision. Reads the layout that
`--dump-layout` writes (blender/data/ship_layout.json); see build_keel.py.

Run headless: blender --background --factory-startup --python blender/scripts/build_gondola_rigging.py -- --export
"""
import json
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_control_car as kit  # noqa: E402
import build_keel as keel        # noqa: E402  (lattice helper, layout path)
import detail_kit as dk          # noqa: E402

EXPORT = "--export" in sys.argv
COLLECTION = "GondolaRigging"

AXIS_Y = kit.AXIS_Y
OUTBOARD_STRUT_DEG = 38.0       # hull angle (below the axis) of the outboard struts
DECK_T = 0.04
RAIL_H = 1.0
STANCHION_PITCH = 0.75
DOOR_BELOW, DOOR_HEAD = -0.4, 2.2   # ShipGreybox.ENVELOPE_DOOR_BELOW / _HEAD

ALU = "M_KeelAlu"


def wire(p, a, b, r=0.008, buckle=0.5):
    """A bracing wire with a thimble eye at each end and a turnbuckle part way along."""
    a, b = Vector(a), Vector(b)
    d = b - a
    L = d.length
    if L < 0.2:
        return
    u = d / L
    ea, eb = a + u * 0.06, b - u * 0.06
    tb = a + d * buckle
    p.cyl(ea, tb - u * 0.13, r, "M_Wire", segs=6)
    p.cyl(tb + u * 0.13, eb, r, "M_Wire", segs=6)
    dk.lathe_axis(p, [(0.0, -0.13), (r * 1.4, -0.13), (r * 1.6, -0.1), (r * 2.4, -0.08), (r * 2.4, 0.08), (r * 1.6, 0.1),
                      (r * 1.4, 0.13), (0.0, 0.13)], tb, u, "M_Brass", segs=8)
    side = u.cross(Vector((0.0, 1.0, 0.0)) if abs(u.y) < 0.9 else Vector((1.0, 0.0, 0.0))).normalized()
    for e, s_ in ((ea, -1.0), (eb, 1.0)):
        dk.torus(p, e + u * s_ * 0.025, side, 0.022, r * 0.9, "M_Wire", segs=10, rsegs=4)
        p.cyl(e - u * s_ * 0.02, e + u * s_ * 0.0, r * 1.8, "M_Steel", segs=8)


def hull_point(side, z, deg, out=0.0):
    r = kit.hull_radius(z) + out
    t = math.radians(deg)
    return Vector((side * r * math.cos(t), AXIS_Y - r * math.sin(t), z))


def streamlined_strut(p, a, b, chord=0.24, thick=0.08, mat="M_StrutPaint", flow=Vector((0.0, 0.0, -1.0))):
    """A strut with a teardrop section, its long axis along the airflow (-z, forward)."""
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    f = (flow - d * flow.dot(d)).normalized()          # chord direction, square to the strut
    s = d.cross(f).normalized()
    sec = []
    n = 10
    for i in range(n):
        t = math.tau * i / n
        # Rounded leading edge forward (+f), tapering to a sharp trailing edge aft.
        u = math.cos(t)
        w = math.sin(t) * (0.5 * (1.0 + u)) ** 0.6
        sec.append(f * (u * chord * 0.5) + s * (w * thick * 0.5))
    ra = [p.v(a + q) for q in sec]
    rb = [p.v(b + q) for q in sec]
    faces = []
    for i in range(n):
        j = (i + 1) % n
        faces.append(p.face([ra[i], ra[j], rb[j], rb[i]], mat))
    faces.append(p.face(list(reversed(ra)), mat))
    faces.append(p.face(rb, mat))
    p._solid(faces)
    # End fittings: a forged socket over the strut, a fork and a pin through the lug.
    for q, back in ((a, d), (b, -d)):
        dk.lathe_axis(p, [(0.0, 0.0), (0.05, 0.0), (0.06, 0.03), (0.06, 0.16), (chord * 0.4, 0.22), (0.0, 0.22)], q, back,
                      "M_Steel", segs=14)
        for sx in (-1.0, 1.0):
            dk.rbox(p, q + s * sx * 0.035 - back * 0.01, (0.016, 0.1, 0.12), "M_Steel", bevel=0.006,
                    rot=kit.Matrix((s, f, d)).transposed())
        p.cyl(q - s * 0.06, q + s * 0.06, 0.016, "M_Steel", segs=10)
        for sx in (-1.0, 1.0):
            dk.hex_bolt(p, q + s * sx * 0.06, s * sx, 0.022, 0.012, "M_Steel")


def hull_fitting(p, q):
    """A doubler plate on the envelope at a hard point, bolted round, with a lug standing off it."""
    # All of it stands outside the cover (on the true radius or beyond): anything inside would
    # show through into the hull, lit like the outside.
    n = Vector((q.x, q.y - AXIS_Y, 0.0)).normalized()
    dk.lathe_axis(p, [(0.0, 0.002), (0.2, 0.002), (0.2, 0.022), (0.17, 0.042), (0.0, 0.047)], q, n, "M_Steel", segs=24)
    dk.bolt_ring(p, q + n * 0.034, n, 0.165, 10, 0.012, 0.01, "M_Steel")
    dk.rbox(p, q + n * 0.09, (0.03, 0.12, 0.1), "M_Steel", bevel=0.01, rot=kit.basis_along(n))


def on_plate(q):
    """A strut or wire end at hard point q, lifted onto its plate's face (hull_fitting) so it
    doesn't touch the cover and show through inside."""
    return q + Vector((q.x, q.y - AXIS_Y, 0.0)).normalized() * 0.03


def build_suspension(p, g):
    side, z = g["side"], g["z"]
    c = Vector(g["centre"])
    roof = g["roof_y"] + 0.07
    dz = g["strut_dz"]
    for sz in (-1.0, 1.0):
        zz = z + sz * dz
        top_in = Vector(g["attach"]) + Vector((0.0, 0.0, sz * dz))
        top_out = hull_point(side, zz, OUTBOARD_STRUT_DEG)
        low_in = Vector((c.x, roof, zz))
        low_out = Vector((c.x + side * 1.0, roof - 0.12, zz))
        streamlined_strut(p, on_plate(top_in), low_in)
        streamlined_strut(p, on_plate(top_out), low_out)
        hull_fitting(p, top_in)
        hull_fitting(p, top_out)
        p.box(low_out + Vector((0.0, -0.02, 0.0)), (0.2, 0.06, 0.3), "M_Steel")
        # Crossed wires in the transverse plane of each strut pair.
        wire(p, on_plate(top_in), low_out, buckle=0.7)
        wire(p, on_plate(top_out), low_in, buckle=0.7)
        # Drag wires from the hull to the gondola's ends.
        end = Vector((c.x, roof, z + sz * 4.0))
        wire(p, on_plate(Vector(g["attach"]) + Vector((0.0, 0.0, -sz * dz))), end, buckle=0.75)
    # Crossed wires between the fore and aft struts.
    a0 = Vector(g["attach"]) + Vector((0.0, 0.0, -dz))
    a1 = Vector(g["attach"]) + Vector((0.0, 0.0, dz))
    wire(p, on_plate(a0), Vector((c.x, roof, z + dz)), buckle=0.72)
    wire(p, on_plate(a1), Vector((c.x, roof, z - dz)), buckle=0.72)


def hull_crossing(a, b):
    """Where the line a -> b leaves the envelope (parameter t), by bisection."""
    def inside(q):
        return math.hypot(q.x, q.y - AXIS_Y) < kit.hull_radius(q.z)
    lo, hi = 0.0, 1.0
    if not inside(a + (b - a) * lo) or inside(a + (b - a) * hi):
        return None
    for _ in range(40):
        m = (lo + hi) * 0.5
        if inside(a + (b - a) * m):
            lo = m
        else:
            hi = m
    return lo


def build_catwalk(p, g):
    a, b = Vector(g["catwalk_a"]), Vector(g["catwalk_b"])
    hw = g["catwalk_half_width"]
    d = b - a
    L = d.length
    rot = kit.basis_along(d)        # x across (along the ship), y up off the deck, z down the walk
    def q(x, y, t):
        return a + rot @ Vector((x, y, t))
    # Deck plate with turned-down edges, and wooden anti-slip cleats screwed across it.
    dk.rbox(p, q(0.0, -DECK_T * 0.5, L * 0.5), (2 * hw, DECK_T, L), ALU, bevel=0.006, rot=rot)
    for sx in (-1.0, 1.0):
        dk.rbox(p, q(sx * (hw - 0.01), -0.05, L * 0.5), (0.02, 0.1, L), ALU, bevel=0.004, rot=rot)
        t = 0.1
        while t < L - 0.05:
            dk.dome_rivet(p, q(sx * hw, -0.05, t), rot @ Vector((sx, 0.0, 0.0)), 0.006, ALU)
            t += 0.12
    t = 0.2
    while t < L - 0.1:
        dk.rbox(p, q(0.0, 0.014, t), (2 * hw - 0.1, 0.028, 0.045), "M_WoodDark", bevel=0.006, rot=rot)
        for sx in (-1.0, 1.0):
            dk.hex_bolt(p, q(sx * (hw - 0.1), 0.028, t), rot @ Vector((0.0, 1.0, 0.0)), 0.007, 0.004, "M_Steel")
        t += 0.3
    # Lattice stringers under the deck edges.
    for sx in (-1.0, 1.0):
        keel.lattice(p, q(sx * (hw - 0.02), -0.17, 0.0), q(sx * (hw - 0.02), -0.17, L), 0.26, rot @ Vector((0.0, 1.0, 0.0)),
                     chord=0.035, diag=0.016, mat=ALU)
    # Stanchions (vertical, not square to the slope), handrail and mid wire.
    n = max(2, round(L / STANCHION_PITCH))
    for sx in (-1.0, 1.0):
        tops, mids = [], []
        for i in range(n + 1):
            base = q(sx * (hw + 0.05), 0.0, L * i / n)
            top = base + Vector((0.0, RAIL_H, 0.0))
            # Turned stanchion in a bolted socket on a bracket off the deck edge, with a ball
            # knuckle carrying the rail and an eye for the mid wire.
            dk.rbox(p, base - Vector((0.0, 0.03, 0.0)) - rot @ Vector((sx * 0.025, 0.0, 0.0)), (0.09, 0.02, 0.08), ALU,
                    bevel=0.004, rot=rot)
            dk.lathe_axis(p, [(0.0, 0.0), (0.03, 0.0), (0.03, 0.08), (0.02, 0.1), (0.016, 0.11), (0.016, RAIL_H - 0.04),
                              (0.026, RAIL_H - 0.02), (0.026, RAIL_H + 0.02), (0.0, RAIL_H + 0.03)], base, Vector((0.0, 1.0, 0.0)),
                          ALU, segs=10)
            dk.torus(p, base + Vector((0.0, RAIL_H * 0.5, 0.0)), Vector((0.0, 1.0, 0.0)), 0.02, 0.005, ALU, segs=10, rsegs=4)
            tops.append(top)
            mids.append(base + Vector((0.0, RAIL_H * 0.5, 0.0)))
        dk.bent_tube(p, tops, 0.022, "M_Brass", bend=0.05)
        for a_, b_ in zip(mids, mids[1:]):
            p.cyl(a_, b_, 0.005, "M_Wire", segs=6)
    # The opening in the envelope (cut by ShipGreybox._envelope_door): a coaming round it on
    # the hull, and hanger wires from the hull to the stringers further out.
    z = a.z
    half_z = hw + 0.28
    angs = []
    for dy in (DOOR_BELOW, DOOR_HEAD):
        off = Vector((0.0, dy, 0.0))
        t = hull_crossing(a + off, b + off)
        if t is None:
            return
        qx = a + off + d * t
        angs.append(math.atan2(qx.y - AXIS_Y, qx.x))
    a0, a1 = min(angs), max(angs)

    def on_hull(ang, zz, out=0.03):
        r = kit.hull_radius(zz) + out
        return Vector((r * math.cos(ang), AXIS_Y + r * math.sin(ang), zz))
    n = 8
    for zz in (z - half_z, z + half_z):
        pts = [on_hull(a0 + (a1 - a0) * k / n, zz) for k in range(n + 1)]
        p.polyline(pts, 0.07, "M_Steel")
        for k in range(n * 3 + 1):
            ang = a0 + (a1 - a0) * k / (n * 3)
            nrm = Vector((math.cos(ang), math.sin(ang), 0.0))
            dk.dome_rivet(p, on_hull(ang, zz, 0.068), nrm, 0.008, "M_Steel")
    for ang in (a0, a1):
        p.strut(on_hull(ang, z - half_z), on_hull(ang, z + half_z), 0.07, "M_Steel")
        nrm = Vector((math.cos(ang), math.sin(ang), 0.0))
        for k in range(9):
            zz = z - half_z + 2 * half_z * k / 8
            dk.dome_rivet(p, on_hull(ang, zz, 0.068), nrm, 0.008, "M_Steel")
    for t in (0.6, 0.85):
        lo = a + d * t
        for sx in (-1.0, 1.0):
            s0 = lo + Vector((0.0, 0.0, sx * (hw - 0.02))) + Vector((0.0, -0.04, 0.0))
            r = kit.hull_radius(s0.z)
            if abs(s0.x) >= r:
                continue
            hy = AXIS_Y - math.sqrt(r * r - s0.x * s0.x)
            if hy > s0.y + 0.5:
                wire(p, s0, Vector((s0.x, hy, s0.z)), buckle=0.3)
                hull_fitting(p, Vector((s0.x, hy, s0.z)))


def build():
    with open(keel.layout_path(), encoding="utf-8") as f:
        lay = json.load(f)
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
    objs = []
    for i, g in enumerate(lay["gondolas"]):
        p = kit.Part("GondolaRigging_%d" % i)
        build_suspension(p, g)
        build_catwalk(p, g)
        objs.append(kit.finish(p, coll, mats))
    print("GondolaRigging built:", ", ".join("%s %d" % (o.name, len(o.data.polygons)) for o in objs))
    return coll


def export(coll):
    path = os.path.join(kit.repo_root(), "game", "assets", "models", "gondola_rigging.glb")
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
        kit.save_blend("gondola_rigging")
