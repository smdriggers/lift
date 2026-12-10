"""Build the Lift engine gondola: one module, used for all four gondolas.

M7 art pass (zeppelin-blender-brief.md §3; refs/engine-gondola-interior.jpg,
refs/engine-gondola-gunner-illustration.jpg). Two inline engines either side of a centre aisle,
exhausts curving up through the roof, one shared gearbox with a clutch lever per engine, one
big wooden pusher propeller, lattice ribs and a band of windows along the walls and across the
glazed bow. The gun window is an open gap in the outboard wall.

Visual only: Godot keeps ShipGreybox._build_engine_gondolas' collision, catwalk, struts and
stations (the engine telegraph and the window gun draw themselves). So the walkable surfaces
follow the grey-box: floor at -1.3, walls' inner faces at x = +-1.35, end walls at z = +-4.2,
the inboard door 1.2 m wide amidships, the gun window 1.4 m wide 1.9 m forward of centre.

Module space: Godot axes about the gondola centre, built as a STARBOARD gondola (outboard = +x,
the catwalk door on -x). Godot mirrors it (scale x = -1) for the port gondolas.
EngineGondola_prop is its own object, placed at the hub, so Godot can spin it about its z axis.

Run headless: blender --background --factory-startup --python blender/scripts/build_engine_gondola.py -- --export
"""
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_control_car as kit  # noqa: E402  (shared Part/girder helpers and materials)
import girder_kit as gk  # noqa: E402  (the ship's one girder style)

EXPORT = "--export" in sys.argv
COLLECTION = "EngineGondola"

# --- Mirrors of ShipGreybox (keep in step with ship_greybox.gd) -------------------------------
HW, HH, HL = 1.4, 1.3, 4.25          # GONDOLA_HALF
WALL = 0.1
GUN_Z = -1.9                         # GONDOLA_GUN_Z
WIN_HALF = 0.7                       # GONDOLA_WINDOW_HALF
DOOR_HALF = 0.6                      # GONDOLA_DOOR_HALF
ENGINE_X = 0.8                       # engine_blocks(): +-0.8 from the centre
ENGINE_Z = 2.0                       # ... centred 2 m aft of the gondola centre
ENGINE_SIZE = (0.6, 1.1, 2.8)
GEARBOX_Z = HL - 0.3
PROP_Z = HL + 0.6
PROP_R = 2.3

FY = -HH                             # floor top
IN_X = HW - WALL * 0.5               # inner wall face
IN_Z = HL - WALL * 0.5               # inner end-wall face
RY = HH                              # roof underside
SILL_Y = FY + 1.0                    # window band (the grey-box's glass starts here)
HEAD_Y = 0.95
BELLY_Y = -1.5
SKIN = 0.04

# --- Layout ---------------------------------------------------------------------------------
STATIONS = [-IN_Z, -3.4, GUN_Z - WIN_HALF, GUN_Z + WIN_HALF, -DOOR_HALF, DOOR_HALF, 1.3, 2.0, 2.7, 3.4, IN_Z]
NOSE_LEN, NOSE_STEPS = 0.75, 6
TAIL_LEN, TAIL_STEPS = 0.5, 5
CYL_Z = [0.95 + 0.42 * k for k in range(6)]
CRANK_Y = -0.95

kit.MATS.update({
    "M_EngineCast": ((0.5, 0.5, 0.48), 0.55, 0.55, 0.0, False),
    "M_EngineBlack": ((0.09, 0.09, 0.09), 0.5, 0.5, 0.0, False),
    "M_Copper": ((0.72, 0.4, 0.25), 0.9, 0.35, 0.0, False),
    "M_Exhaust": ((0.32, 0.29, 0.26), 0.7, 0.7, 0.0, False),
    "M_PropWood": ((0.33, 0.19, 0.09), 0.0, 0.35, 0.0, False),
    "M_Olive": ((0.29, 0.31, 0.2), 0.15, 0.7, 0.0, False),
    "M_Red": ((0.55, 0.08, 0.06), 0.1, 0.5, 0.0, False),
})

Part = kit.Part


# --- Shell profile ----------------------------------------------------------------------------
def arc(cx, cy, r, a0, a1, n):
    return [(cx + r * math.cos(a0 + (a1 - a0) * i / n), cy + r * math.sin(a0 + (a1 - a0) * i / n)) for i in range(n + 1)]


def half_profile():
    """Starboard half of the cross-section, roof centre -> belly centre, as (x, y)."""
    pts = [(0.0, RY), (0.5, RY)]
    ru = RY - HEAD_Y
    pts += arc(IN_X - ru, HEAD_Y, ru, math.pi * 0.5, 0.0, 5)       # upper corner, ends at the window head
    pts += [(IN_X, SILL_Y), (IN_X, FY)]
    rb = FY - BELLY_Y
    pts += arc(IN_X - rb, FY, rb, 0.0, -math.pi * 0.5, 4)[1:]      # lower corner, under the floor
    pts += [(0.5, BELLY_Y), (0.0, BELLY_Y)]
    return pts


def profile_loop():
    """The whole closed cross-section with a tag per edge: 'band' for the window band."""
    h = half_profile()
    loop = h[:-1] + [(-x, y) for x, y in reversed(h)][:-1]
    return loop


LOOP = profile_loop()


def edge_kind(a, b):
    """'band_out' / 'band_in' for the window band on the outboard / inboard wall, 'wall_in_low'
    for the inboard wall below the band (the door), else 'skin'."""
    if abs(abs(a[0]) - IN_X) < 1e-4 and abs(abs(b[0]) - IN_X) < 1e-4 and a[0] * b[0] > 0.0:
        lo, hi = min(a[1], b[1]), max(a[1], b[1])
        side = "out" if a[0] > 0.0 else "in"
        if lo >= SILL_Y - 1e-4 and hi <= HEAD_Y + 1e-4:
            return "band_" + side
        if side == "in" and lo >= FY - 1e-4:
            return "wall_in_low"
    return "skin"


def nose_scale(t):
    p = 2.4
    return max(0.0, 1.0 - t ** p) ** (1.0 / p)


NOSE_CENTRE = (0.0, -0.15)
TAIL_CENTRE = (0.0, 0.0)


def sections():
    """(z, scale, centre) per ring, nose tip to tail."""
    out = []
    for i in range(NOSE_STEPS, 0, -1):
        t = i / NOSE_STEPS
        out.append((-IN_Z - NOSE_LEN * t, nose_scale(t), NOSE_CENTRE))
    for z in STATIONS:
        out.append((z, 1.0, (0.0, 0.0)))
    for i in range(1, TAIL_STEPS + 1):
        t = i / TAIL_STEPS
        out.append((IN_Z + TAIL_LEN * t, 1.0 - 0.9 * t ** 1.3, TAIL_CENTRE))
    return out


def scaled(pt, s, c):
    return (c[0] + (pt[0] - c[0]) * s, c[1] + (pt[1] - c[1]) * s)


def build_shell(shell, glass):
    secs = sections()
    n = len(LOOP)
    rings = []
    for z, s, c in secs:
        if s < 1e-3:
            rings.append(None)
            continue
        rings.append([shell.v((*scaled(p, s, c), z)) for p in LOOP])
    gl_rings = [[glass.v((*scaled(p, s, c), z)) for p in LOOP] if s > 1e-3 else None for z, s, c in secs]
    tip = shell.v((NOSE_CENTRE[0], NOSE_CENTRE[1], -IN_Z - NOSE_LEN))
    for k in range(len(secs) - 1):
        z0, z1 = secs[k][0], secs[k + 1][0]
        zm = (z0 + z1) * 0.5
        nose = z1 <= -IN_Z + 1e-4
        tail = z0 >= IN_Z - 1e-4
        for i in range(n):
            j = (i + 1) % n
            kind = edge_kind(LOOP[i], LOOP[j])
            if kind == "band_out" and GUN_Z - WIN_HALF < zm < GUN_Z + WIN_HALF:
                continue                                    # the open gun window
            if kind in ("band_in", "wall_in_low") and -DOOR_HALF < zm < DOOR_HALF:
                continue                                    # the catwalk door
            glazed = kind.startswith("band") and not tail and gl_rings[k] is not None
            ra, rb = rings[k], rings[k + 1]
            if glazed:
                ga, gb = gl_rings[k], gl_rings[k + 1]
                glass.face([ga[i], ga[j], gb[j], gb[i]], "M_Glass")
                continue
            # Faces wound so the normal points INTO the gondola; solidify then goes outward.
            if ra is None:
                shell.face([tip, rb[i], rb[j]], "M_CarPaint")
            else:
                shell.face([ra[j], ra[i], rb[i], rb[j]], "M_CarPaint")
    # End of the tail cone: a small disc round the shaft is left open; the prop hub covers it.


def shell_inside(c):
    """A point inside the gondola to aim the shell's normals at (Blender coordinates: y is -z)."""
    if c.y > IN_Z:                       # the bow
        return Vector((0.0, IN_Z - 0.4, NOSE_CENTRE[1]))
    if c.y < -IN_Z:                      # the tail cone
        return Vector((0.0, -IN_Z + 0.4, 0.0))
    return Vector((0.0, c.y, -0.1))


def fix_inward(part, centre_fn):
    """Point every shell normal inward (towards the gondola's axis)."""
    for f in part.bm.faces:
        f.normal_update()
        c = f.calc_center_median()
        ax = centre_fn(c)
        if f.normal.dot(ax - c) < 0.0:
            f.normal_flip()


# --- Frames and stringers ---------------------------------------------------------------------
def resample(pts, step):
    out = [Vector(pts[0])]
    for a, b in zip(pts, pts[1:]):
        a, b = Vector(a), Vector(b)
        d = (b - a).length
        m = max(1, round(d / step))
        for i in range(1, m + 1):
            out.append(a + (b - a) * (i / m))
    return out


def rib_points():
    """The rib line above the floor, outboard floor -> roof -> inboard floor, as 2D points."""
    h = half_profile()
    up = [p for p in h if p[1] >= FY - 1e-4]       # roof centre .. outboard floor
    up = list(reversed(up))                         # outboard floor .. roof centre
    return up + [(-x, y) for x, y in reversed(up)][1:]


def lattice_rib(p, z, depth=0.075, step=0.16, mat="M_Alu"):
    """A frame rib at station z, bent round the cabin's profile (outboard floor, over the roof,
    inboard floor): one rolled beam with a line of holes (girder_kit.curved_beam), the ship's
    one girder style (art-polish-list.md item 1)."""
    pts = resample(rib_points(), step)
    norms = []
    for i, q in enumerate(pts):
        a = pts[max(0, i - 1)]
        b = pts[min(len(pts) - 1, i + 1)]
        t = (b - a).normalized()
        nrm = Vector((-t.y, t.x))      # left of travel: inward for this winding
        if nrm.dot(Vector((0.0, 0.0)) - q) < 0.0 and abs(q.y) < 1.0:
            nrm = -nrm
        norms.append(nrm)
    off = 0.012 + depth * 0.5
    centre = [Vector((q.x + n.x * off, q.y + n.y * off, z)) for q, n in zip(pts, norms)]
    ins = [Vector((n.x, n.y, 0.0)) for n in norms]
    gk.curved_beam(p, centre, ins, Vector((0.0, 0.0, 1.0)), depth, mat=mat, flange=0.03, pitch=depth * 1.7)


def lattice_girder(p, a, b, depth, up, mat="M_Alu", chord=0.025, diag=0.012):
    """A stringer from a to b, `depth` deep along `up`: one rolled beam with a line of holes
    (girder_kit.beam). `diag` is kept for old callers and ignored."""
    gk.beam(p, a, b, depth, up, mat=mat, flange=max(chord, 0.03), pitch=depth * 1.7)


def build_frames(p):
    for z in STATIONS:
        lattice_rib(p, z)
    x = IN_X - 0.05
    # Sill and head stringers: perforated girders lying flat along each wall.
    for side in (1.0, -1.0):
        for y in (SILL_Y, HEAD_Y):
            spans = [(-IN_Z, IN_Z)]
            if side < 0.0 and y == SILL_Y:
                spans = [(-IN_Z, -DOOR_HALF), (DOOR_HALF, IN_Z)]
            for z0, z1 in spans:
                lattice_girder(p, (side * x, y, z0), (side * x, y, z1), 0.09, (1.0, 0.0, 0.0))
        # Lower stringer at knee height (none across the door).
        spans = [(-IN_Z, IN_Z)] if side > 0.0 else [(-IN_Z, -DOOR_HALF), (DOOR_HALF, IN_Z)]
        for z0, z1 in spans:
            lattice_girder(p, (side * x, FY + 0.45, z0), (side * x, FY + 0.45, z1), 0.09, (1.0, 0.0, 0.0))
    # Roof keelson down the middle.
    lattice_girder(p, (0.0, RY - 0.07, -IN_Z), (0.0, RY - 0.07, IN_Z), 0.12, (0.0, 1.0, 0.0), chord=0.035)
    # Window mullions between frames (the glazing is in panes about 0.7 m wide).
    for z0, z1 in zip(STATIONS, STATIONS[1:]):
        zm = (z0 + z1) * 0.5
        if z1 - z0 < 0.9:
            continue
        for side in (1.0, -1.0):
            if side > 0.0 and GUN_Z - WIN_HALF < zm < GUN_Z + WIN_HALF:
                continue
            if side < 0.0 and -DOOR_HALF < zm < DOOR_HALF:
                continue
            p.box((side * (IN_X - 0.015), (SILL_Y + HEAD_Y) * 0.5, zm), (0.03, HEAD_Y - SILL_Y, 0.03), "M_Frame")
    # Nose glazing bars, following the bow sections.
    for side in (1.0, -1.0):
        for y in (SILL_Y, HEAD_Y):
            pts = []
            for i in range(NOSE_STEPS, -1, -1):
                t = i / NOSE_STEPS
                s = nose_scale(t)
                q = scaled((side * IN_X, y), s, NOSE_CENTRE)
                pts.append((q[0], q[1], -IN_Z - NOSE_LEN * t))
            p.polyline(pts[1:], 0.035, "M_Frame")
    for i in range(1, NOSE_STEPS):
        t = i / NOSE_STEPS
        s = nose_scale(t)
        z = -IN_Z - NOSE_LEN * t
        if i % 2 == 0:
            for side in (1.0, -1.0):
                a = scaled((side * IN_X, SILL_Y), s, NOSE_CENTRE)
                b = scaled((side * IN_X, HEAD_Y), s, NOSE_CENTRE)
                p.strut((a[0], a[1], z), (b[0], b[1], z), 0.03, "M_Frame")


# --- Floor -------------------------------------------------------------------------------------
AISLE_X = ENGINE_X - ENGINE_SIZE[0] * 0.5     # 0.5: engines' inner faces
GRATE_Z0, GRATE_Z1 = 0.62, 3.7


def build_floor(p):
    T = 0.04
    yc = FY - T * 0.5
    p.box((0.0, yc, (-IN_Z + GRATE_Z0) * 0.5), (2 * IN_X, T, GRATE_Z0 + IN_Z), "M_FloorPlate")
    p.box((0.0, yc, (GRATE_Z1 + IN_Z) * 0.5), (2 * IN_X, T, IN_Z - GRATE_Z1), "M_FloorPlate")
    for side in (1.0, -1.0):
        p.box((side * (AISLE_X + IN_X) * 0.5, yc, (GRATE_Z0 + GRATE_Z1) * 0.5), (IN_X - AISLE_X, T, GRATE_Z1 - GRATE_Z0), "M_FloorPlate")
    # Plate seams every 0.6 m.
    z = -IN_Z + 0.6
    while z < IN_Z:
        if not GRATE_Z0 < z < GRATE_Z1:
            p.box((0.0, FY + 0.002, z), (2 * IN_X, 0.004, 0.012), "M_Seam")
        z += 0.6
    # Chevron grating down the aisle between the engines, over a dark pit.
    p.box((0.0, FY - 0.12, (GRATE_Z0 + GRATE_Z1) * 0.5), (2 * AISLE_X, 0.02, GRATE_Z1 - GRATE_Z0), "M_EngineBlack")
    for side in (1.0, -1.0):
        p.box((side * (AISLE_X - 0.02), FY - 0.03, (GRATE_Z0 + GRATE_Z1) * 0.5), (0.04, 0.06, GRATE_Z1 - GRATE_Z0), "M_Steel")
    z = GRATE_Z0 + 0.06
    while z < GRATE_Z1 - 0.12:
        for side in (1.0, -1.0):
            p.box((side * AISLE_X * 0.5, FY - 0.025, z + 0.06),
                  (0.025, 0.05, math.hypot(AISLE_X, 0.12)), "M_Steel",
                  kit.Matrix.Rotation(side * math.atan2(AISLE_X, 0.12), 3, "Y"))
        z += 0.16
    # Door sill.
    p.box((-IN_X + 0.02, FY + 0.01, 0.0), (0.08, 0.02, 2 * DOOR_HALF), "M_Brass")


# --- Engines, gearbox and exhausts --------------------------------------------------------------
def bend_path(pts, r, n=6):
    """A polyline with its corners rounded (radius-ish r), as dense points."""
    pts = [Vector(q) for q in pts]
    out = [pts[0]]
    for i in range(1, len(pts) - 1):
        a, b, c = pts[i - 1], pts[i], pts[i + 1]
        da, dc = (a - b), (c - b)
        ra = min(r, da.length * 0.45)
        rc = min(r, dc.length * 0.45)
        p0 = b + da.normalized() * ra
        p2 = b + dc.normalized() * rc
        for k in range(n + 1):
            t = k / n
            out.append(p0 * (1 - t) ** 2 + b * 2 * t * (1 - t) + p2 * t * t)
    out.append(pts[-1])
    return out


def pipe(p, pts, r, mat, bend=0.18, band_mat=None, segs=12):
    path = bend_path(pts, bend)
    for a, b in zip(path, path[1:]):
        if (b - a).length < 1e-4:
            continue
        d = (b - a).normalized()
        p.cyl(a - d * r * 0.25, b + d * r * 0.25, r, mat, segs=segs, caps=False)
    if band_mat:
        total = 0.0
        acc = 0.0
        for a, b in zip(path, path[1:]):
            total += (b - a).length
        mark = total * 0.3
        for a, b in zip(path, path[1:]):
            L = (b - a).length
            if acc <= mark < acc + L and L > 1e-4:
                c = a + (b - a) * ((mark - acc) / L)
                d = (b - a).normalized()
                p.cyl(c - d * 0.06, c + d * 0.06, r * 1.18, band_mat, segs=segs)
                mark += total * 0.3
            acc += L


def build_prop(p):
    """About the hub (local origin), blades in the x-y plane."""
    p.cyl((0.0, 0.0, -0.16), (0.0, 0.0, 0.16), 0.17, "M_Steel", segs=20)
    p.cyl((0.0, 0.0, 0.16), (0.0, 0.0, 0.5), 0.17, "M_Steel", segs=20, r2=0.02)
    for k in range(6):
        a = math.tau * k / 6 + 0.3
        p.cyl((math.cos(a) * 0.12, math.sin(a) * 0.12, -0.18), (math.cos(a) * 0.12, math.sin(a) * 0.12, -0.16), 0.018, "M_Brass", segs=6)
    # (radius, chord, thickness): a laminated two-blader, widest a third out, round-tipped.
    plan = [(0.12, 0.14, 0.12), (0.25, 0.15, 0.11), (0.45, 0.22, 0.085), (0.75, 0.3, 0.065),
            (1.1, 0.32, 0.05), (1.5, 0.3, 0.038), (1.85, 0.26, 0.028), (2.05, 0.22, 0.022),
            (2.2, 0.17, 0.018), (2.27, 0.11, 0.014), (PROP_R, 0.04, 0.01)]
    pitch = 3.2
    n = 12
    for blade in (0, 1):
        sgn = 1.0 if blade == 0 else -1.0
        rings = []
        for r, chord, thick in plan:
            beta = math.atan2(pitch, math.tau * max(r, 0.4))
            ring = []
            for i in range(n):
                t = math.tau * i / n
                cu = math.cos(t) * chord * 0.5
                cv = math.sin(t) * thick * 0.5 * (1.0 if math.sin(t) > 0 else 0.6)
                # Chord along y (tangential), thickness along z, twisted by beta.
                y = cu * math.cos(beta) - cv * math.sin(beta)
                z = cu * math.sin(beta) + cv * math.cos(beta)
                ring.append((sgn * r, sgn * y, z))
            rings.append((r, [p.v(q) for q in ring]))
        for (r0, ra), (r1, rb) in zip(rings, rings[1:]):
            mat = "M_Brass" if r0 >= 2.04 else "M_PropWood"
            for i in range(n):
                j = (i + 1) % n
                p.face([ra[i], ra[j], rb[j], rb[i]], mat)
        p.face([v for v in rings[-1][1]], "M_Brass")
    import bmesh
    bmesh.ops.recalc_face_normals(p.bm, faces=list(p.bm.faces))


# --- Build -------------------------------------------------------------------------------------
PARTS = [("EngineGondola_shell", True), ("EngineGondola_glass", True), ("EngineGondola_frames", False),
         ("EngineGondola_floor", False), ("EngineGondola_engines", False), ("EngineGondola_interior", False),
         ("EngineGondola_exterior", False), ("EngineGondola_prop", False)]


def build(mirror=False):
    """Build the module; mirror=True builds the port gondola (mirrored across x, lettering kept
    readable), exported separately so Godot needn't mirror it with a negative scale."""
    import detail_kit as dk
    import gondola_detail as gd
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
    parts = {n: Part(n, weld) for n, weld in PARTS}
    build_shell(parts["EngineGondola_shell"], parts["EngineGondola_glass"])
    fix_inward(parts["EngineGondola_shell"], shell_inside)
    build_frames(parts["EngineGondola_frames"])
    build_floor(parts["EngineGondola_floor"])
    for ex in (-ENGINE_X, ENGINE_X):
        gd.build_engine(parts["EngineGondola_engines"], ex)
    gd.build_drive(parts["EngineGondola_engines"])
    gd.build_interior(parts["EngineGondola_interior"])
    gd.build_exterior(parts["EngineGondola_exterior"])
    build_prop(parts["EngineGondola_prop"])
    if mirror:
        for pt in parts.values():
            dk.mirror_part(pt)
    objs = {n: kit.finish(pt, coll, mats) for n, pt in parts.items()}
    objs["EngineGondola_prop"].location = kit.g2b((0.0, 0.0, PROP_Z))
    sol = objs["EngineGondola_shell"].modifiers.new("Skin", "SOLIDIFY")
    sol.thickness = SKIN
    sol.offset = -1.0          # normals point inward, so -1 thickens outward
    sol.use_rim = True
    sol.use_flip_normals = False
    mats_list = objs["EngineGondola_shell"].data.materials
    mats_list.append(mats["M_CarSkin"])
    sol.material_offset = 1
    sol.material_offset_rim = 1
    for name, pos in (("STATION_engine", (0.0, FY, -IN_Z + 0.25)), ("STATION_gun", (IN_X - 0.5, FY, GUN_Z)),
                      ("HITBOX_engine_inboard", (-ENGINE_X, FY + 0.55, ENGINE_Z)),
                      ("HITBOX_engine_outboard", (ENGINE_X, FY + 0.55, ENGINE_Z))):
        e = bpy.data.objects.new(name, None)
        e.empty_display_size = 0.2
        e.location = kit.g2b((-pos[0] if mirror else pos[0], pos[1], pos[2]))
        coll.objects.link(e)
    print("EngineGondola built:", ", ".join("%s %d" % (n, len(o.data.polygons)) for n, o in objs.items()))
    return coll


def export(coll, name="engine_gondola.glb"):
    path = os.path.join(kit.repo_root(), "game", "assets", "models", name)
    for ob in bpy.context.view_layer.objects:
        ob.select_set(False)
    for ob in coll.objects:
        if ob.type == "MESH":
            ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True,
                              export_yup=True, export_extras=False, export_cameras=False, export_lights=False)
    print("exported", path)


if __name__ == "__main__":
    c = build()
    if EXPORT:
        export(c)
        export(build(mirror=True), "engine_gondola_port.glb")
