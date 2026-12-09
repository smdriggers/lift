"""Build the Lift keel corridor: the triangular lattice keel the crew walk along, end to end.

M7 art pass, build order item 3 (zeppelin-blender-brief.md §2; refs/keel-crew-quarters.jpg,
refs/hull-catwalk.jpg).

Visual only, in ship space. The keel follows the hull bottom and is cut by hatches, gondola
doors, ladder shafts and the bomb bay, all worked out in ShipGreybox._build_keel. Rather than
copy that logic, this script reads the layout Godot dumps:
    $GODOT --headless --path game -- --solo --no-enemies --dump-layout
which writes blender/data/ship_layout.json. Rerun that whenever the grey-box changes.

What it builds, per keel segment (a straight run between two of the grey-box's stations):
  - the walkway plank: a perforated aluminium plate with flanged edges, top at the keel floor
  - the floor beside it (the grey-box's "cover"), as light boards between the frames
  - lattice A-frames at every 2.5 m bay and at hatch edges, lattice posts at door edges
  - lattice longitudinals along both base corners and the apex, a lattice diagonal and a pair of
    bracing wires in each side wall (none across a gondola door or a ladder shaft)
  - a coaming round each floor hatch, sill plates at the gondola doors, lamp fittings
The bomb bay's segments are left to the grey-box (it draws its own catwalk and racks).

Objects are cut into chunks about 20 m long (Keel_00, Keel_01, ...) so Godot can cull them.

Run headless: blender --background --factory-startup --python blender/scripts/build_keel.py -- --export
"""
import json
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_control_car as kit  # noqa: E402

EXPORT = "--export" in sys.argv
COLLECTION = "Keel"

# --- Mirrors of ShipGreybox (keep in step with ship_greybox.gd) -------------------------------
BAY_LENGTH = 2.5
KEEL_HALF_WIDTH = 1.5
KEEL_HEIGHT = 2.8
PLANK_HALF_WIDTH = 0.35
HATCH_X = 0.75
HATCH_HALF_WIDTH = 0.4

CHUNK = 20.0
PERF_CELL = 0.15
PERF_HOLE = 0.045
PERF_HALF = 0.225          # half-width of the perforated middle of the plank

kit.MATS.update({
    "M_KeelBoard": ((0.66, 0.62, 0.54), 0.0, 0.85, 0.0, False),
    "M_Wire": ((0.35, 0.36, 0.38), 0.8, 0.4, 0.0, False),
    "M_KeelAlu": ((0.6, 0.61, 0.62), 0.75, 0.42, 0.0, False),
})
ALU = "M_KeelAlu"


def layout_path():
    return os.path.join(kit.repo_root(), "blender", "data", "ship_layout.json")


class Seg:
    """A keel segment's local frame: x across, y up off the floor, z along (a -> b)."""

    def __init__(self, d):
        self.d = d
        self.a = Vector((0.0, d["ya"], d["za"]))
        self.b = Vector((0.0, d["yb"], d["zb"]))
        self.c = (self.a + self.b) * 0.5
        self.len = (self.b - self.a).length
        self.h = self.len * 0.5
        self.rot = kit.basis_along(self.b - self.a)

    def p(self, x, y, z):
        """z is measured along the segment from its middle (-h .. h)."""
        return self.c + self.rot @ Vector((x, y, z))


# --- Members ----------------------------------------------------------------------------------
def lattice(p, a, b, depth, up, chord=0.035, diag=0.016, mat=ALU, pitch=1.3):
    """A Warren lattice girder from a to b, its two chords `depth` apart along `up`."""
    a, b = Vector(a), Vector(b)
    u = b - a
    L = u.length
    if L < 1e-3:
        return
    v = Vector(up)
    v = (v - u.normalized() * v.dot(u.normalized())).normalized() * (depth * 0.5)
    p.strut(a + v, b + v, chord, mat)
    p.strut(a - v, b - v, chord, mat)
    n = max(1, round(L / (depth * pitch)))
    for i in range(n):
        q0 = a + u * (i / n)
        q1 = a + u * ((i + 1) / n)
        s = 1.0 if i % 2 == 0 else -1.0
        p.strut(q0 + v * s, q1 - v * s, diag, mat)


def a_frame(p, s, z, posts=(True, True)):
    """A transverse keel frame at z along segment s: two lattice legs base -> apex and a floor beam."""
    apex = s.p(0.0, KEEL_HEIGHT, z)
    for i, side in enumerate((-1.0, 1.0)):
        if not posts[i]:
            continue
        base = s.p(side * KEEL_HALF_WIDTH, 0.0, z)
        d = apex - base
        across = s.rot @ Vector((0.0, 0.0, 1.0))
        inward = d.cross(across).normalized()
        if inward.dot(s.c - base) < 0.0:
            inward = -inward
        lattice(p, base + inward * 0.07, apex + inward * 0.07, 0.12, inward)
        p.box(base + s.rot @ Vector((-side * 0.06, -0.06, 0.0)), (0.16, 0.12, 0.08), ALU, s.rot)   # foot gusset
    lattice(p, s.p(-KEEL_HALF_WIDTH, -0.13, z), s.p(KEEL_HALF_WIDTH, -0.13, z), 0.12, s.rot @ Vector((0.0, 1.0, 0.0)))
    p.box(apex + s.rot @ Vector((0.0, -0.08, 0.0)), (0.2, 0.14, 0.08), ALU, s.rot)


def perf_plank(p, s):
    """The walkway: a perforated plate in the middle and solid flanged strips at the edges."""
    T = 0.004
    top = -0.002
    n = max(1, round(s.len / PERF_CELL))
    cl = s.len / n
    across = round(2 * PERF_HALF / PERF_CELL)
    cw = 2 * PERF_HALF / across
    up = s.rot @ Vector((0.0, 1.0, 0.0))
    ring = []
    for k in range(8):
        t = math.pi * 0.25 * k + math.pi / 8
        cx, cy = math.cos(t), math.sin(t)
        m = max(abs(cx), abs(cy))
        ring.append(((cx / m, cy / m), (cx, cy)))
    for i in range(n):
        zc = -s.h + cl * (i + 0.5)
        for j in range(across):
            xc = -PERF_HALF + cw * (j + 0.5)
            for y, nrm in ((top, up), (top - T, -up)):
                sq = [p.v(s.p(xc + q[0] * cw * 0.5, y, zc + q[1] * cl * 0.5)) for q, _ in ring]
                oc = [p.v(s.p(xc + o[0] * PERF_HOLE, y, zc + o[1] * PERF_HOLE)) for _, o in ring]
                for k in range(8):
                    kk = (k + 1) % 8
                    p._fdir([sq[k], sq[kk], oc[kk], oc[k]], ALU, nrm)
    for side in (-1.0, 1.0):
        w = PLANK_HALF_WIDTH - PERF_HALF
        p.box(s.p(side * (PERF_HALF + w * 0.5), top - 0.003, 0.0), (w, 0.008, s.len), ALU, s.rot)
        p.box(s.p(side * (PLANK_HALF_WIDTH - 0.005), -0.035, 0.0), (0.01, 0.07, s.len), ALU, s.rot)
        # Rivet line along each edge strip.
        k = 0.1
        while k < s.len - 0.05:
            p.box(s.p(side * (PLANK_HALF_WIDTH - 0.06), top + 0.004, -s.h + k), (0.012, 0.006, 0.012), ALU, s.rot)
            k += 0.2


def cover(p, s, hatch):
    """The floor beside the plank: boards laid across between the frames."""
    for side in (-1.0, 1.0):
        inner = HATCH_X + HATCH_HALF_WIDTH if hatch and side > 0.0 else PLANK_HALF_WIDTH + 0.01
        w = KEEL_HALF_WIDTH - 0.05 - inner
        if w <= 0.02:
            continue
        p.box(s.p(side * (inner + w * 0.5), -0.012, 0.0), (w, 0.024, s.len - 0.01), "M_KeelBoard", s.rot)
        k = 0.42
        while k < s.len - 0.1:
            p.box(s.p(side * (inner + w * 0.5), 0.0005, -s.h + k), (w, 0.002, 0.01), "M_Seam", s.rot)
            k += 0.42
    if hatch:
        # Coaming round the floor hatch (the opening itself is the control car's / turret's shaft).
        x0, x1 = HATCH_X - HATCH_HALF_WIDTH, HATCH_X + HATCH_HALF_WIDTH
        for z in (-s.h + 0.03, s.h - 0.03):
            p.box(s.p((x0 + x1) * 0.5, 0.04, z), (x1 - x0, 0.08, 0.06), "M_Brass", s.rot)
        p.box(s.p(x1 + 0.03, 0.04, 0.0), (0.06, 0.08, s.len), "M_Brass", s.rot)


def side_wall(p, s, side, flip):
    base_a, base_b = s.p(side * KEEL_HALF_WIDTH, 0.0, -s.h), s.p(side * KEEL_HALF_WIDTH, 0.0, s.h)
    apex_a, apex_b = s.p(0.0, KEEL_HEIGHT, -s.h), s.p(0.0, KEEL_HEIGHT, s.h)
    out = s.rot @ Vector((side, 0.0, 0.0))
    # Base longitudinal: a lattice girder standing up at the floor's outer edge.
    lattice(p, base_a + s.rot @ Vector((-side * 0.03, 0.09, 0.0)), base_b + s.rot @ Vector((-side * 0.03, 0.09, 0.0)),
            0.16, s.rot @ Vector((0.0, 1.0, 0.0)))
    # The wall diagonal (alternating, as in the grey-box) and a pair of bracing wires.
    wall_n = (apex_a - base_a).cross(base_b - base_a).normalized()
    if wall_n.dot(out) < 0.0:
        wall_n = -wall_n
    a, b = (base_a, apex_b) if not flip else (apex_a, base_b)
    lattice(p, a - wall_n * 0.05, b - wall_n * 0.05, 0.1, wall_n, chord=0.03, diag=0.014)
    p.strut(base_a - wall_n * 0.02, apex_b - wall_n * 0.02, 0.006, "M_Wire")
    p.strut(apex_a - wall_n * 0.02, base_b - wall_n * 0.02, 0.006, "M_Wire")


BAY_RAIL_X = PLANK_HALF_WIDTH + 0.02


def bay_segment(p, s, first, last):
    """Over the bomb bay: the plank railed both sides at its edges, base girders and the ridge
    girder, A-frames only at the bay's ends (the racks stand in the keel's triangle)."""
    perf_plank(p, s)
    if first:
        a_frame(p, s, -s.h)
    if last:
        a_frame(p, s, s.h)
    for side in (-1.0, 1.0):
        x = side * BAY_RAIL_X
        n = max(1, round(s.len / 0.7))
        for k in range(n + (1 if last else 0)):
            z = -s.h + s.len * k / n
            p.strut(s.p(x, 0.0, z), s.p(x, 1.1, z), 0.035, ALU)
            p.box(s.p(x, 0.01, z), (0.07, 0.02, 0.07), ALU, s.rot)
        for y in (0.55, 1.05):
            p.cyl(s.p(x, y, -s.h), s.p(x, y, s.h), 0.02, "M_Brass", segs=8, caps=False)
        p.strut(s.p(x, 0.12, -s.h), s.p(x, 0.12, s.h), 0.012, "M_Steel")            # kick rail
        lattice(p, s.p(side * (KEEL_HALF_WIDTH - 0.03), 0.09, -s.h), s.p(side * (KEEL_HALF_WIDTH - 0.03), 0.09, s.h),
                0.16, s.rot @ Vector((0.0, 1.0, 0.0)))
    lattice(p, s.p(0.0, KEEL_HEIGHT - 0.12, -s.h), s.p(0.0, KEEL_HEIGHT - 0.12, s.h), 0.16, s.rot @ Vector((0.0, 1.0, 0.0)))


def lamp(p, pos, apex):
    pos, apex = Vector(pos), Vector(apex)
    p.strut(apex, pos + Vector((0.0, 0.12, 0.0)), 0.012, "M_Wire")
    p.cyl(pos + Vector((0.0, 0.12, 0.0)), pos + Vector((0.0, 0.05, 0.0)), 0.07, "M_Brass", segs=12, r2=0.11)
    p.cyl(pos + Vector((0.0, 0.05, 0.0)), pos + Vector((0.0, -0.06, 0.0)), 0.05, "M_Bulb", segs=10)
    for k in range(4):
        t = math.tau * k / 4 + math.pi / 4
        o = Vector((math.cos(t) * 0.075, 0.0, math.sin(t) * 0.075))
        p.strut(pos + o + Vector((0.0, 0.05, 0.0)), pos + o + Vector((0.0, -0.08, 0.0)), 0.008, "M_Steel")


# --- Build -------------------------------------------------------------------------------------
def build():
    with open(layout_path(), encoding="utf-8") as f:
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

    segs = [Seg(d) for d in lay["keel"]]
    z0 = segs[0].d["za"]
    parts = {}

    def part_for(z):
        k = int((z - z0) // CHUNK)
        name = "Keel_%02d" % k
        if name not in parts:
            parts[name] = kit.Part(name)
        return parts[name]

    def regular(z):
        q = (z - z0) / BAY_LENGTH
        return abs(q - round(q)) < 1e-3

    for idx, s in enumerate(segs):
        d = s.d
        if d["bomb_bay"]:
            bay_segment(part_for(s.c.z), s, idx == 0 or not segs[idx - 1].d["bomb_bay"],
                        idx + 1 >= len(segs) or not segs[idx + 1].d["bomb_bay"])
            continue
        p = part_for(s.c.z)
        door, shaft = d["door"], d["shaft"]
        perf_plank(p, s)
        cover(p, s, d["hatch"])
        # Frame at the start of the segment: a full A-frame on the bay grid and at hatch edges,
        # a lattice post on a gondola door's side where the door starts or ends.
        prev = segs[idx - 1].d if idx > 0 else None
        prev_bay = prev is not None and prev["bomb_bay"]
        if prev_bay:
            pass                                    # the bay's last segment has the frame
        elif (regular(d["za"]) or d["hatch"] or (prev is not None and prev["hatch"])):
            a_frame(p, s, -s.h)
        else:
            posts = tuple(door[i] or (prev is not None and prev["door"][i]) for i in range(2))
            if any(posts) and not prev_bay:
                a_frame(p, s, -s.h, posts)
        nxt = segs[idx + 1].d if idx + 1 < len(segs) else None
        if nxt is None or nxt["bomb_bay"]:
            a_frame(p, s, s.h)
        for i, side in enumerate((-1.0, 1.0)):
            if door[i]:
                # Gondola door: no wall, no base girder; a sill plate at the floor's edge.
                p.box(s.p(side * (KEEL_HALF_WIDTH - 0.04), 0.01, 0.0), (0.08, 0.02, s.len), "M_Steel", s.rot)
                continue
            if shaft[i]:
                # A ladder climbs here: keep the wall clear, just the base girder.
                lattice(p, s.p(side * (KEEL_HALF_WIDTH - 0.03), 0.09, -s.h), s.p(side * (KEEL_HALF_WIDTH - 0.03), 0.09, s.h),
                        0.16, s.rot @ Vector((0.0, 1.0, 0.0)))
                continue
            side_wall(p, s, side, d["index"] % 2 == 1)
        # Apex longitudinal, hanging just under the ridge.
        lattice(p, s.p(0.0, KEEL_HEIGHT - 0.12, -s.h), s.p(0.0, KEEL_HEIGHT - 0.12, s.h), 0.16, s.rot @ Vector((0.0, 1.0, 0.0)))

    lamps = kit.Part("Keel_lamps")
    for pos in lay["keel_lamps"]:
        z = pos[2]
        seg = min(segs, key=lambda s: abs(s.c.z - z))
        apex = seg.p(0.0, KEEL_HEIGHT - 0.2, 0.0)
        apex.z = z
        lamp(lamps, pos, apex)
    parts["Keel_lamps"] = lamps

    # The keel's end bulkheads: canvas on a lattice frame.
    ends = kit.Part("Keel_ends")
    for z, y in lay["keel_ends"]:
        pts = [Vector((-KEEL_HALF_WIDTH, y, z)), Vector((KEEL_HALF_WIDTH, y, z)), Vector((0.0, y + KEEL_HEIGHT, z))]
        ends.face([ends.v(q) for q in pts], "M_Canvas")
        for q0, q1 in zip(pts, pts[1:] + pts[:1]):
            ends.strut(q0, q1, 0.06, ALU)
    parts["Keel_ends"] = ends

    objs = {n: kit.finish(pt, coll, mats) for n, pt in sorted(parts.items())}
    total = sum(len(o.data.polygons) for o in objs.values())
    print("Keel built: %d objects, %d faces, %d segments" % (len(objs), total, len(segs)))
    return coll


def export(coll):
    path = os.path.join(kit.repo_root(), "game", "assets", "models", "keel.glb")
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
