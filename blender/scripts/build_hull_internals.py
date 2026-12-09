"""Build the Lift hull internals: the frame, the upper walkways, the ladders and the gun platforms.

M7 art pass (zeppelin-blender-brief.md §2 and §5; refs/hull-catwalk.jpg, refs/hull-ring-ladders.jpg,
refs/dorsal-platform-photo.webp). Visual only, in ship space, from the layout Godot dumps
(`--dump-layout`, see build_keel.py). The gas cells stay grey-box.

  - Frame: 21 polygonal main rings as lattice girders with gussets at the joints, lattice
    longitudinals on every second side between them, and crossed shear wires in the panels
    (none under the keel, over the dorsal walkway, across the bomb-bay doors or where a gondola
    catwalk leaves the hull).
  - Dorsal catwalk: wooden boards on cross bearers between two Warren trusses that are also its
    railings, hung from the main rings, with lamp fittings; the ring ladders come up through it.
  - Side catwalks: a narrow perforated plank on a lattice stringer under its outer edge, bracketed
    down to the hull, no inner rail; lamps on arms. Cross-gangways at every ring ladder: a plank on
    two lattice stringers, hung from the ring above by wires that carry a rope handline.
  - Ring ladders (between the gas cells): ROPE ladders, two hemp ropes with wooden rungs lashed on,
    shackled to the keel at the bottom and lashed to the dorsal catwalk at the top.
  - The dorsal-gun, nose and tail ladders: steel ladders. Their platforms: slatted decks with a
    coaming round the ladder hole, stanchions with a top rail and two wires; canvas windbreaks
    on the dorsal gun platform.

Run headless: blender --background --factory-startup --python blender/scripts/build_hull_internals.py -- --export
"""
import json
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_control_car as kit  # noqa: E402
import build_keel as keel        # noqa: E402

EXPORT = "--export" in sys.argv
COLLECTION = "HullInternals"
CHUNK = 20.0
ALU = keel.ALU

kit.MATS.update({
    "M_KeelAlu": ((0.6, 0.61, 0.62), 0.75, 0.42, 0.0, False),
    "M_Wire": ((0.35, 0.36, 0.38), 0.8, 0.4, 0.0, False),
    "M_DeckWood": ((0.5, 0.38, 0.25), 0.0, 0.75, 0.0, False),
})
lattice = keel.lattice


class Run:
    """A straight run a -> b with a local frame: x across, y up off the deck, z along."""

    def __init__(self, a, b):
        self.a, self.b = Vector(a), Vector(b)
        self.c = (self.a + self.b) * 0.5
        self.len = (self.b - self.a).length
        self.h = self.len * 0.5
        self.rot = kit.basis_along(self.b - self.a)

    def p(self, x, y, z):
        return self.c + self.rot @ Vector((x, y, z))


def perf_plank(p, s, hw, perf_hw, cell=0.17, hole=0.05, x0=0.0):
    """A perforated plate of half-width hw centred at x0 across run s, top at the run's line."""
    top, T = -0.002, 0.004
    n = max(1, round(s.len / cell))
    cl = s.len / n
    across = max(1, round(2 * perf_hw / cell))
    cw = 2 * perf_hw / across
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
            xc = x0 - perf_hw + cw * (j + 0.5)
            for y, nrm in ((top, up), (top - T, -up)):
                sq = [p.v(s.p(xc + q[0] * cw * 0.5, y, zc + q[1] * cl * 0.5)) for q, _ in ring]
                oc = [p.v(s.p(xc + o[0] * hole, y, zc + o[1] * hole)) for _, o in ring]
                for k in range(8):
                    kk = (k + 1) % 8
                    p._fdir([sq[k], sq[kk], oc[kk], oc[k]], ALU, nrm)
    for sx in (-1.0, 1.0):
        w = hw - perf_hw
        if w > 0.005:
            p.box(s.p(x0 + sx * (perf_hw + w * 0.5), top - 0.003, 0.0), (w, 0.008, s.len), ALU, s.rot)
        p.box(s.p(x0 + sx * (hw - 0.005), -0.03, 0.0), (0.01, 0.06, s.len), ALU, s.rot)


def cleat_plank(p, s, hw, pitch=0.25):
    """A plain aluminium plate across run s with anti-slip cleats and turned-down edges."""
    p.box(s.p(0.0, -0.005, 0.0), (2 * hw, 0.01, s.len), ALU, s.rot)
    n = max(1, round(s.len / pitch))
    for i in range(n):
        p.box(s.p(0.0, 0.006, -s.h + s.len * (i + 0.5) / n), (2 * hw - 0.06, 0.012, 0.02), ALU, s.rot)
    for sx in (-1.0, 1.0):
        p.box(s.p(sx * (hw - 0.005), -0.03, 0.0), (0.01, 0.06, s.len), ALU, s.rot)


def lamp(p, pos, hang_from):
    keel.lamp(p, pos, hang_from)


# --- Frame ---------------------------------------------------------------------------------------
def ring_pts(fr, z, r):
    n = fr["sides"]
    ay = fr["axis_y"]
    return [Vector((r * math.cos(math.tau * (k + 0.5) / n), ay + r * math.sin(math.tau * (k + 0.5) / n), z)) for k in range(n)]


def build_frame(parts, lay):
    fr = lay["frame"]
    n = fr["sides"]
    ay = fr["axis_y"]
    rings = fr["rings"]
    bay = fr["bay"]
    # Where the gondola catwalks leave the hull: (z, angle) to keep wires out of.
    gaps = []
    for g in lay["gondolas"]:
        a = Vector(g["catwalk_a"])
        b = Vector(g["catwalk_b"])
        mid = a.lerp(b, 0.3)
        gaps.append((g["z"], math.atan2(mid.y - ay, mid.x)))

    def axis_at(q):
        return Vector((0.0, ay, q.z))

    for i, (z, r) in enumerate(rings):
        p = kit.Part("Frame_%02d" % i)
        parts.append(p)
        pts = ring_pts(fr, z, r)
        for k in range(n):
            q0, q1 = pts[k], pts[(k + 1) % n]
            mid = (q0 + q1) * 0.5
            inward = (axis_at(mid) - mid).normalized()
            lattice(p, q0, q1, 0.24, inward, chord=0.06, diag=0.025, pitch=1.4)
            p.box(q0 + inward * 0.02, (0.2, 0.2, 0.06), ALU, kit.basis_along(Vector((0.0, 0.0, 1.0))))
        if i + 1 >= len(rings):
            continue
        z1, r1 = rings[i + 1]
        nxt = ring_pts(fr, z1, r1)
        for k in range(0, n, 2):
            a, b = pts[k], nxt[k]
            over_bay = z < bay[0] and z1 > bay[1] and a.y < ay and abs(a.x) < fr["bay_half_x"]
            if over_bay:
                continue
            inward = (axis_at(a) - a).normalized()
            lattice(p, a + inward * 0.02, b + inward * 0.02, 0.18, inward, chord=0.045, diag=0.02, pitch=1.6)
        # Shear wires in the panels between longitudinals.
        for k in range(0, n, 2):
            k2 = (k + 2) % n
            am = math.tau * (k + 1.5) / n
            s = math.sin(am)
            if s < -0.85 or s > 0.85:
                continue                                    # under the keel / over the dorsal walkway
            zm = (z + z1) * 0.5
            if bay[0] - 1.0 < zm < bay[1] + 1.0 and s < 0.0:
                continue
            skip = False
            for gz, ga in gaps:
                if z - 0.5 < gz < z1 + 0.5 and abs(math.atan2(math.sin(am - ga), math.cos(am - ga))) < 0.6:
                    skip = True
            if skip:
                continue
            for q0, q1 in ((pts[k], nxt[k2]), (pts[k2], nxt[k])):
                inward = (axis_at(q0) - q0).normalized() * 0.04
                p.strut(q0 + inward, q1 + inward, 0.006, "M_Wire")


# --- Dorsal catwalk -----------------------------------------------------------------------------
def build_dorsal(parts, lay):
    fr = lay["frame"]
    rings = fr["rings"]
    chunks = {}
    z0 = lay["dorsal"][0]["za"]

    def part_for(z):
        k = int((z - z0) // CHUNK)
        if k not in chunks:
            chunks[k] = kit.Part("Dorsal_%02d" % k)
            parts.append(chunks[k])
        return chunks[k]

    for d in lay["dorsal"]:
        s = Run((0.0, d["ya"], d["za"]), (0.0, d["yb"], d["zb"]))
        p = part_for(s.c.z)
        hw = d["hw"]
        # Boards along the walk, on a bearer at the segment's start.
        x0, x1 = d["x0"], d["x1"]
        nb = max(1, round((x1 - x0) / 0.2))
        bw = (x1 - x0) / nb
        for j in range(nb):
            xc = x0 + bw * (j + 0.5)
            p.box(s.p(xc, -0.02, 0.0), (bw - 0.012, 0.04, s.len - 0.006), "M_DeckWood", s.rot)
        p.box(s.p(0.0, -0.07, -s.h + 0.04), (2 * hw, 0.06, 0.06), ALU, s.rot)
        # Side trusses: bottom chord at the deck edge, top chord the handrail.
        for sx in (-1.0, 1.0):
            lattice(p, s.p(sx * hw, 0.5, -s.h), s.p(sx * hw, 0.5, s.h), 1.0, s.rot @ Vector((0.0, 1.0, 0.0)),
                    chord=0.04, diag=0.02, pitch=0.8)
    # Hangers from the main rings: from each deck edge up to the nearest ring joint.
    for z, r in rings:
        segs = [d for d in lay["dorsal"] if d["za"] - 0.01 <= z <= d["zb"] + 0.01]
        if not segs:
            continue
        d = segs[0]
        t = (z - d["za"]) / max(1e-4, d["zb"] - d["za"])
        y = d["ya"] + (d["yb"] - d["ya"]) * t
        p = part_for(z)
        pts = ring_pts(fr, z, r)
        for sx in (-1.0, 1.0):
            base = Vector((sx * d["hw"], y + 1.0, z))
            top = max((q for q in pts if q.x * sx > 0.0), key=lambda q: q.y - abs(q.x) * 0.3)
            p.strut(base, top, 0.05, ALU)
            p.strut(Vector((sx * d["hw"], y, z)), top, 0.008, "M_Wire")
    for pos in lay["dorsal_lamps"]:
        p = part_for(pos[2])
        lamp(p, pos, Vector((pos[0], pos[1] + 0.6, pos[2])))
        p.strut(Vector((-1.0, pos[1] + 0.6, pos[2])), Vector((1.0, pos[1] + 0.6, pos[2])), 0.03, ALU)
    for z, y, hw in lay["dorsal_ends"]:
        p = part_for(z)
        lattice(p, Vector((-hw, y + 0.5, z)), Vector((hw, y + 0.5, z)), 1.0, Vector((0.0, 1.0, 0.0)), chord=0.04, diag=0.02, pitch=0.8)


# --- Side catwalks and cross-gangways ---------------------------------------------------------------
def build_side(parts, lay):
    chunks = {}
    ay = lay["frame"]["axis_y"]

    def part_for(z, side):
        k = (int((z + 120.0) // CHUNK), side)
        if k not in chunks:
            chunks[k] = kit.Part("Side_%s_%02d" % ("P" if side < 0 else "S", k[0]))
            parts.append(chunks[k])
        return chunks[k]

    for d in lay["side_catwalks"]:
        side = d["side"]
        s = Run(d["a"], d["b"])
        hw = d["hw"]
        p = part_for(s.c.z, side)
        cleat_plank(p, s, hw)
        # Lattice stringer under the outer edge, and a bracket down to the hull at the start.
        out = s.rot @ Vector((side, 0.0, 0.0))
        lattice(p, s.p(side * (hw - 0.03), -0.14, -s.h), s.p(side * (hw - 0.03), -0.14, s.h), 0.22,
                s.rot @ Vector((0.0, 1.0, 0.0)), chord=0.035, diag=0.016)
        if d["index"] % 2 == 0:
            a = s.p(-side * hw, -0.04, -s.h)
            r = keel.kit.hull_radius(a.z) - 0.3
            yb = a.y - 1.2
            hx = side * math.sqrt(max(r * r - (yb - ay) ** 2, 0.0))
            p.strut(a, Vector((hx, yb, a.z)), 0.05, ALU)
            p.strut(s.p(side * hw, -0.25, -s.h), Vector((hx, yb, a.z)), 0.04, ALU)
            p.strut(a, s.p(side * hw, -0.04, -s.h), 0.05, ALU)
    for x, y, z, hw in lay["side_ends"]:
        side = 1.0 if x > 0 else -1.0
        p = part_for(z, side)
        for xx in (x - hw, x + hw):
            p.strut(Vector((xx, y, z)), Vector((xx, y + 1.0, z)), 0.04, ALU)
        p.strut(Vector((x - hw, y + 1.0, z)), Vector((x + hw, y + 1.0, z)), 0.04, "M_Brass")
    for pos in lay["side_lamps"]:
        x, y, z, side = pos
        p = part_for(z, side)
        r = keel.kit.hull_radius(z) - 0.3
        hx = side * math.sqrt(max(r * r - (y + 0.2 - ay) ** 2, 0.0))
        p.strut(Vector((hx, y + 0.2, z)), Vector((x, y + 0.2, z)), 0.03, ALU)
        lamp(p, (x, y, z), Vector((x, y + 0.2, z)))
    # Cross-gangways.
    gp = {}
    for g in lay["gangways"]:
        z = g["z"]
        if z not in gp:
            gp[z] = kit.Part("Gangway_%d" % len(gp))
            parts.append(gp[z])
        p = gp[z]
        y, hw = g["y"], g["hw"]
        s = Run((g["x0"], y, z), (g["x1"], y, z))       # runs across the ship: local x is along -z
        cleat_plank(p, s, hw)
        for sx in (-1.0, 1.0):
            lattice(p, s.p(sx * (hw - 0.03), -0.16, -s.h), s.p(sx * (hw - 0.03), -0.16, s.h), 0.26,
                    Vector((0.0, 1.0, 0.0)), chord=0.035, diag=0.016)
        # Hanger wires to the ring above every ~3 m (clear of the ladder and the dorsal walkway),
        # with a rope handline tied to them at 1 m.
        r = keel.kit.hull_radius(z) - 0.3
        n = max(1, int(s.len // 3.0))
        stations = [s.p(0.0, 0.0, -s.h + s.len * (k + 0.5) / n) for k in range(n)]
        stations = [q for q in stations if abs(q.x) > 2.0]
        for sx in (-1.0, 1.0):
            line = []
            for q in stations:
                e = q + Vector((0.0, 0.0, sx * hw))
                top_y = ay + math.sqrt(max(r * r - q.x * q.x, 0.0))
                p.strut(e + Vector((0.0, -0.16, 0.0)), Vector((e.x, top_y, e.z)), 0.008, "M_Wire")
                line.append(e + Vector((0.0, 1.0, 0.0)))
                p.box(e + Vector((0.0, 1.0, 0.0)), (0.04, 0.04, 0.04), "M_Rope")
            if len(line) > 1:
                p.polyline(line, 0.022, "M_Rope", joints=False)


# --- Ladders ---------------------------------------------------------------------------------------
def rope_ladder(p, L):
    x, rz, y0, top = L["x"], L["rung_z"], L["y0"], L["top"]
    for sx in (-1.0, 1.0):
        p.cyl((x + sx * 0.22, y0, rz), (x + sx * 0.22, top, rz), 0.016, "M_Rope", segs=6, caps=False)
        p.cyl((x + sx * 0.22, y0, rz), (x + sx * 0.22, y0 + 0.06, rz), 0.035, "M_Steel", segs=8)   # shackle eye
    y = y0 + 0.3
    k = 0
    while y < top - 0.3:
        p.cyl((x - 0.24, y, rz), (x + 0.24, y, rz), 0.017, "M_DeckWood", segs=6)
        for sx in (-1.0, 1.0):
            p.cyl((x + sx * 0.22, y - 0.03, rz), (x + sx * 0.22, y + 0.03, rz), 0.024, "M_Rope", segs=6)
        y += 0.3
        k += 1
    # Lashed to the deck at the top.
    for sx in (-1.0, 1.0):
        p.strut((x + sx * 0.22, top - 0.95, rz), (x + sx * 0.3, top - 1.0, rz + 0.25), 0.016, "M_Rope")


def steel_ladder(p, L):
    x, rz, y0, top = L["x"], L["rung_z"], L["y0"], L["top"]
    for sx in (-1.0, 1.0):
        p.box((x + sx * 0.22, (y0 + top) * 0.5, rz), (0.012, top - y0, 0.06), "M_Steel")
    y = y0 + 0.3
    while y < top - 0.3:
        p.cyl((x - 0.22, y, rz), (x + 0.22, y, rz), 0.014, "M_Steel", segs=8)
        y += 0.3
    for sx in (-1.0, 1.0):
        p.cyl((x + sx * 0.22, top, rz), (x + sx * 0.22, top + 0.08, rz), 0.02, "M_Steel", segs=8)


def build_ladders(parts, lay):
    rings = [r[0] for r in lay["ring_ladders"]]
    for i, L in enumerate(lay["ladders"]):
        ring = any(abs(L["z"] - z) < 0.01 for z in rings)
        p = kit.Part("%s_%02d" % ("RopeLadder" if ring else "Ladder", i))
        parts.append(p)
        (rope_ladder if ring else steel_ladder)(p, L)


# --- Gun platforms ---------------------------------------------------------------------------------
def build_platforms(parts, lay):
    for i, P in enumerate(lay["platforms"]):
        p = kit.Part("Platform_%d" % i)
        parts.append(p)
        x0, x1, z0, z1, y = P["x0"], P["x1"], P["z0"], P["z1"], P["y"]
        dorsal = i == 0 and y > 15.0
        # Slatted deck, avoiding the ladder hole.
        nb = max(1, round((x1 - x0) / 0.14))
        bw = (x1 - x0) / nb
        for j in range(nb):
            xc = x0 + bw * (j + 0.5)
            spans = [(z0, z1)]
            if P["hole"] and P["hole_x0"] - 0.01 < xc < P["hole_x1"] + 0.01:
                spans = [(z0, P["hole_z0"]), (P["hole_z1"], z1)]
            for za, zb in spans:
                if zb - za > 0.02:
                    p.box(((xc), y - 0.03, (za + zb) * 0.5), (bw - 0.02, 0.05, zb - za), ALU)
        for zz in (z0 + 0.05, (z0 + z1) * 0.5, z1 - 0.05):
            p.box((((x0 + x1) * 0.5), y - 0.09, zz), (x1 - x0, 0.07, 0.07), ALU)
        if P["hole"]:
            hx0, hx1, hz0, hz1 = P["hole_x0"], P["hole_x1"], P["hole_z0"], P["hole_z1"]
            for zz in (hz0, hz1):
                p.box(((hx0 + hx1) * 0.5, y + 0.03, zz), (hx1 - hx0, 0.06, 0.04), "M_Brass")
            for xx in (hx0, hx1):
                p.box((xx, y + 0.03, (hz0 + hz1) * 0.5), (0.04, 0.06, hz1 - hz0), "M_Brass")
        # Stanchions, a top rail and two wires all round.
        corners = [Vector((x0, y, z0)), Vector((x1, y, z0)), Vector((x1, y, z1)), Vector((x0, y, z1))]
        for q0, q1 in zip(corners, corners[1:] + corners[:1]):
            n = max(1, round((q1 - q0).length / 0.6))
            for k in range(n):
                b = q0.lerp(q1, k / n)
                p.strut(b, b + Vector((0.0, 1.0, 0.0)), 0.03, ALU)
            p.strut(q0 + Vector((0.0, 1.0, 0.0)), q1 + Vector((0.0, 1.0, 0.0)), 0.04, "M_Brass")
            for h in (0.35, 0.7):
                p.strut(q0 + Vector((0.0, h, 0.0)), q1 + Vector((0.0, h, 0.0)), 0.007, "M_Wire")
        if dorsal:
            # Canvas windbreaks laced along both long sides.
            for xx in (x0 - 0.02, x1 + 0.02):
                for za, zb in ((z0 + 0.1, (z0 + z1) * 0.5 - 0.05), ((z0 + z1) * 0.5 + 0.05, z1 - 0.1)):
                    q = [Vector((xx, y + 0.05, za)), Vector((xx, y + 0.05, zb)), Vector((xx, y + 0.9, zb)), Vector((xx, y + 0.9, za))]
                    p.face([p.v(v) for v in q], "M_Canvas")
                    p.face([p.v(v) for v in reversed(q)], "M_Canvas")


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
    parts = []
    build_frame(parts, lay)
    build_dorsal(parts, lay)
    build_side(parts, lay)
    build_ladders(parts, lay)
    build_platforms(parts, lay)
    objs = [kit.finish(p, coll, mats) for p in parts if len(p.bm.faces) > 0]
    groups = {}
    for o in objs:
        key = o.name.split("_")[0]
        groups[key] = groups.get(key, 0) + len(o.data.polygons)
    print("HullInternals built: %d objects, %d faces; %s" % (len(objs), sum(groups.values()), groups))
    return coll


def export(coll):
    path = os.path.join(kit.repo_root(), "game", "assets", "models", "hull_internals.glb")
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
