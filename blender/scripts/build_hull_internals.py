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
    "M_Envelope": ((0.72, 0.73, 0.74), 0.3, 0.55, 0.0, False),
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
    """Minimal, after refs/hull-catwalk.jpg: one perforated plank on a single lattice girder,
    hung from the rings on wires; a handline on the port side only; small plates where the
    ladders come up."""
    fr = lay["frame"]
    ay = fr["axis_y"]
    chunks = {}
    z0 = lay["dorsal"][0]["za"]

    def part_for(z):
        k = int((z - z0) // CHUNK)
        if k not in chunks:
            chunks[k] = kit.Part("Dorsal_%02d" % k)
            parts.append(chunks[k])
        return chunks[k]

    def hull_top(z):
        return ay + keel.kit.hull_radius(z) - 0.3

    since_post = 99.0
    for d in lay["dorsal"]:
        s = Run((0.0, d["ya"], d["za"]), (0.0, d["yb"], d["zb"]))
        p = part_for(s.c.z)
        hw = d["hw"]
        perf_plank(p, s, hw, 0.1, cell=0.2, hole=0.06)
        lattice(p, s.p(0.0, -0.2, -s.h), s.p(0.0, -0.2, s.h), 0.3, s.rot @ Vector((0.0, 1.0, 0.0)),
                chord=0.035, diag=0.016, pitch=1.6)
        # Port handline: a wire at 1 m on thin stanchions about every 2.5 m.
        if not d["open"][0]:
            if since_post > 2.4:
                p.strut(s.p(-hw, 0.0, -s.h), s.p(-hw, 1.0, -s.h), 0.022, ALU)
                since_post = 0.0
            p.strut(s.p(-hw, 1.0, -s.h), s.p(-hw, 1.0, s.h), 0.01, "M_Wire")
        else:
            since_post = 99.0
        since_post += s.len
    # Wire hangers from each ring's top joints down to the plank's edges.
    for z, r in fr["rings"]:
        segs = [d for d in lay["dorsal"] if d["za"] - 0.01 <= z <= d["zb"] + 0.01]
        if not segs:
            continue
        d = segs[0]
        t = (z - d["za"]) / max(1e-4, d["zb"] - d["za"])
        y = d["ya"] + (d["yb"] - d["ya"]) * t
        p = part_for(z)
        top_y = ay + r - 0.05
        for sx in (-1.0, 1.0):
            p.strut(Vector((sx * d["hw"], y - 0.03, z)), Vector((sx * 0.9, top_y - 0.1, z)), 0.008, "M_Wire")
        p.strut(Vector((-d["hw"] - 0.05, y - 0.05, z)), Vector((d["hw"] + 0.05, y - 0.05, z)), 0.04, ALU)
    # Landing plates beside the plank, on a bracket under each.
    for L in lay["dorsal_landings"]:
        side, y = L["side"], L["y"]
        xi, xo = side * L["x_in"], side * L["x_out"]
        zc = (L["z0"] + L["z1"]) * 0.5
        s = Run((xi, y, zc), (xo, y, zc))
        p = part_for(zc)
        cleat_plank(p, s, (L["z1"] - L["z0"]) * 0.5, pitch=0.2)
        p.strut(Vector((xo, y - 0.04, zc)), Vector((xi * 0.3, y - 0.3, zc)), 0.035, ALU)
        p.strut(Vector((xo, y, L["z1"] - 0.03)), Vector((xo, y + 1.0, L["z1"] - 0.03)), 0.022, ALU)
        p.strut(Vector((xo, y + 1.0, L["z1"] - 0.03)), Vector((xo, hull_top(zc), L["z1"] - 0.03)), 0.008, "M_Wire")
    for pos in lay["dorsal_lamps"]:
        p = part_for(pos[2])
        lamp(p, pos, Vector((pos[0], hull_top(pos[2]), pos[2])))
    for z, y, hw in lay["dorsal_ends"]:
        p = part_for(z)
        for sx in (-hw, hw):
            p.strut(Vector((sx, y, z)), Vector((sx, y + 1.0, z)), 0.022, ALU)
        p.strut(Vector((-hw, y + 1.0, z)), Vector((hw, y + 1.0, z)), 0.01, "M_Wire")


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
def crescent(p, c, r0, r1, a0, a1, y, n=14, mat="M_DeckWood"):
    """A C-shaped slatted standing ring about c (x, z), from angle a0 to a1 (0 = aft, +x side first)."""
    for k in range(n):
        t0 = a0 + (a1 - a0) * k / n
        t1 = a0 + (a1 - a0) * (k + 0.82) / n
        q = []
        for r, t in ((r0, t0), (r1, t0), (r1, t1), (r0, t1)):
            q.append(Vector((c[0] + r * math.sin(t), y, c[1] + r * math.cos(t))))
        top = [p.v(v + Vector((0.0, 0.025, 0.0))) for v in q]
        bot = [p.v(v) for v in q]
        faces = [p.face(top, mat), p.face(list(reversed(bot)), mat)]
        for j in range(4):
            jj = (j + 1) % 4
            faces.append(p.face([bot[j], bot[jj], top[jj], top[j]], mat))
        p._solid(faces)
    # Rim strips under the slats.
    for r in (r0 + 0.02, r1 - 0.02):
        pts = [Vector((c[0] + r * math.sin(a0 + (a1 - a0) * k / 12), y - 0.01, c[1] + r * math.cos(a0 + (a1 - a0) * k / 12))) for k in range(13)]
        p.polyline(pts, 0.02, ALU, joints=False)


def build_dorsal_gun(p, P, lay):
    """After refs/dorsal-platform-photo.webp: a flat slatted deck let into the envelope's back,
    the envelope's fabric folded back round the opening, a single low wire on thin stanchions, a
    slatted crescent to stand on round the gun and another aft to port, a centre board, and a
    square hatch (the ladder's) with its lid thrown open."""
    ay = lay["frame"]["axis_y"]
    x0, x1, z0, z1, y = P["x0"], P["x1"], P["z0"], P["z1"], P["y"]
    zc = (z0 + z1) * 0.5
    r = keel.kit.hull_radius(zc)

    def hull_y(x, z):
        rr = keel.kit.hull_radius(z)
        return ay + math.sqrt(max(rr * rr - x * x, 0.0))

    # Deck: fine transverse slats, with the ladder hatch left open.
    pitch = 0.07
    n = round((z1 - z0) / pitch)
    for k in range(n):
        za = z0 + (z1 - z0) * k / n
        zb = za + (z1 - z0) / n - 0.012
        zm = (za + zb) * 0.5
        spans = [(x0, x1)]
        if P["hole"] and P["hole_z0"] - 0.01 < zm < P["hole_z1"] + 0.01:
            spans = [(x0, P["hole_x0"]), (P["hole_x1"], x1)]
        for xa, xb in spans:
            if xb - xa > 0.02:
                p.box(((xa + xb) * 0.5, y - 0.02, zm), (xb - xa, 0.03, zb - za), "M_Steel")
    for xx in (x0 + 0.03, -0.6, 0.0, 0.6, x1 - 0.03):
        p.box((xx, y - 0.06, zc), (0.05, 0.05, z1 - z0), ALU)
    # Canvas skirt from the deck's edges down to the envelope, so it reads as let into the hull.
    for sx, xe in ((-1.0, x0), (1.0, x1)):
        nz = 8
        for k in range(nz):
            za = z0 + (z1 - z0) * k / nz
            zb = z0 + (z1 - z0) * (k + 1) / nz
            q = [Vector((xe, y - 0.04, za)), Vector((xe, y - 0.04, zb)),
                 Vector((xe + sx * 0.35, hull_y(xe + sx * 0.35, zb) - 0.02, zb)),
                 Vector((xe + sx * 0.35, hull_y(xe + sx * 0.35, za) - 0.02, za))]
            for flip in (False, True):
                p.face([p.v(v) for v in (reversed(q) if flip else q)], "M_Canvas")
    for zf in (z0, z1):
        q = [Vector((x0, y - 0.04, zf)), Vector((x1, y - 0.04, zf)), Vector((x1, hull_y(x1, zf), zf)), Vector((x0, hull_y(x0, zf), zf))]
        for flip in (False, True):
            p.face([p.v(v) for v in (reversed(q) if flip else q)], "M_Canvas")
    # The envelope's own fabric, cut and folded back round the opening: a soft roll along each
    # side, highest at the forward corners and dying away aft, and a low lip across the front.
    zm = z0 + (z1 - z0) * 0.6
    zr = z1 - 0.25

    def fold(sx, xe, u, v):
        """u 0..1 forward to aft, v 0..1 from the deck edge out over the fold to the envelope."""
        z = z0 + 0.05 + (zr - z0 - 0.05) * u
        h = 0.55 * (1.0 - u) ** 1.6 + 0.06
        w = 0.25 + 0.35 * (1.0 - u)
        x = xe + sx * w * v
        base = y + (hull_y(x, z) - 0.02 - y) * v
        return Vector((x, base + h * math.sin(math.pi * v) ** 0.8, z))

    nu, nv = 10, 6
    for sx, xe in ((-1.0, x0), (1.0, x1)):
        grid = [[fold(sx, xe, i / nu, j / nv) for j in range(nv + 1)] for i in range(nu + 1)]
        for i in range(nu):
            for j in range(nv):
                q = [grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]]
                for flip in (False, True):
                    p.face([p.v(v) for v in (reversed(q) if flip else q)], "M_Envelope")
        p.polyline([grid[i][nv // 2] + Vector((0.0, 0.02, 0.0)) for i in range(nu + 1)], 0.03, "M_Rope", joints=False)
    # Front lip: an arch of fabric between the two folds' forward ends.
    nl = 10
    lip_lo, lip_hi = [], []
    for k in range(nl + 1):
        t = k / nl
        x = x0 + (x1 - x0) * t
        hl = 0.6 * math.sin(math.pi * t) ** 0.5 * 0.35 + 0.25
        lip_lo.append(Vector((x, y - 0.02, z0 + 0.02)))
        lip_hi.append(Vector((x, y + hl, z0 - 0.15)))
    for k in range(nl):
        q = [lip_lo[k], lip_lo[k + 1], lip_hi[k + 1], lip_hi[k]]
        for flip in (False, True):
            p.face([p.v(v) for v in (reversed(q) if flip else q)], "M_Envelope")
        q = [lip_hi[k], lip_hi[k + 1], Vector((lip_hi[k + 1].x, hull_y(lip_hi[k + 1].x, z0 - 0.6), z0 - 0.6)),
             Vector((lip_hi[k].x, hull_y(lip_hi[k].x, z0 - 0.6), z0 - 0.6))]
        for flip in (False, True):
            p.face([p.v(v) for v in (reversed(q) if flip else q)], "M_Envelope")
    # Thin stanchions and a single wire round the open sides and the aft end.
    corners = [Vector((x0, y, zm)), Vector((x0, y, z1)), Vector((x1, y, z1)), Vector((x1, y, zm))]
    for q0, q1 in zip(corners, corners[1:]):
        m = max(1, round((q1 - q0).length / 0.9))
        for k in range(m + 1):
            b = q0.lerp(q1, k / m)
            p.strut(b, b + Vector((0.0, 0.95, 0.0)), 0.02, ALU)
        p.strut(q0 + Vector((0.0, 0.9, 0.0)), q1 + Vector((0.0, 0.9, 0.0)), 0.008, "M_Wire")
    # Crescents: round the gun (open aft, where the gunner steps in) and one aft to port.
    gun = (0.0, z0 + 0.15 + 0.85)
    crescent(p, gun, 0.45, 0.8, math.radians(40), math.radians(320), y)
    crescent(p, (x0 + 0.65, z1 - 0.9), 0.25, 0.55, math.radians(-150), math.radians(18), y, n=12)
    # Centre board from the hatch forward to the gun ring.
    p.box((0.0, y + 0.012, (gun[1] + 0.8 + z1 - 0.3) * 0.5), (0.3, 0.025, z1 - 0.3 - gun[1] - 0.8), "M_WoodDark")
    # Hatch coaming and its lid, hinged on the aft edge and thrown open.
    if P["hole"]:
        hx0, hx1, hz0, hz1 = P["hole_x0"], P["hole_x1"], P["hole_z0"], P["hole_z1"]
        for zz in (hz0, hz1):
            p.box(((hx0 + hx1) * 0.5, y + 0.04, zz), (hx1 - hx0 + 0.06, 0.08, 0.04), "M_Steel")
        for xx in (hx0, hx1):
            p.box((xx, y + 0.04, (hz0 + hz1) * 0.5), (0.04, 0.08, hz1 - hz0), "M_Steel")
        lid_c = Vector(((hx0 + hx1) * 0.5, y + 0.08 + (hz1 - hz0) * 0.5 * math.sin(math.radians(18)), hz1 + (hz1 - hz0) * 0.5 * math.cos(math.radians(18))))
        p.box(lid_c, (hx1 - hx0, 0.03, hz1 - hz0), "M_Steel", kit.basis_along(Vector((0.0, math.sin(math.radians(18)), math.cos(math.radians(18))))))
    # Ammunition boxes and a stowed bag by the forward rail.
    for k, xx in enumerate((x0 + 0.35, x1 - 0.35)):
        p.box((xx, y + 0.12, z0 + 0.45), (0.3, 0.22, 0.16), "M_Frame")
    p.cyl((x1 - 0.5, y + 0.1, zm + 0.3), (x1 - 0.5, y + 0.32, zm + 0.3), 0.12, "M_Canvas", segs=10)


def build_platforms(parts, lay):
    for i, P in enumerate(lay["platforms"]):
        p = kit.Part("Platform_%d" % i)
        parts.append(p)
        x0, x1, z0, z1, y = P["x0"], P["x1"], P["z0"], P["z1"], P["y"]
        if i == 0 and y > 15.0:
            build_dorsal_gun(p, P, lay)
            continue
        dorsal = False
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
            # No bearer across the ladder hole.
            if P["hole"] and P["hole_z0"] - 0.05 < zz < P["hole_z1"] + 0.05:
                continue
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
            on_end = lambda key: abs(q0.z - P.get(key, 1e9)) < 1e-3 and abs(q1.z - P.get(key, 1e9)) < 1e-3
            if on_end("open_z") or on_end("ladder_z"):
                continue  # opens into an end turret, or the ladder comes up there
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


# --- Nose and tail turrets -----------------------------------------------------------------------
def build_end_turrets(parts, lay):
    """The nose and tail guns' glazed domes (the user's call): the envelope ends in a clean
    circular cut, capped by a framed glass hemisphere facing straight forward (nose) or aft
    (tail), like a bomber's tail turret. A metal rim ring at the cut, the platform's floor plate
    on into the dome, and ammunition boxes either side of the gunner."""
    for T in lay.get("end_turrets", []):
        end = T["end"]
        name = "Nose" if end < 0 else "Tail"
        c = Vector(T["c"])
        R = T["r"]
        p = kit.Part("EndTurret_%s" % name)
        g = kit.Part("EndTurret_%s_glass" % name)
        parts.extend([p, g])

        def pt(az, el, r=R):
            # az round the ship's axis, el from the rim (0) to the dome's pole (90 deg, out along z).
            return c + Vector((math.cos(az) * math.cos(el), math.sin(az) * math.cos(el), end * math.sin(el))) * r

        n_az, n_el = 24, 6
        for i in range(n_az):
            a0 = 2 * math.pi * i / n_az
            a1 = 2 * math.pi * (i + 1) / n_az
            for j in range(n_el):
                e0 = math.pi / 2 * j / n_el
                e1 = math.pi / 2 * (j + 1) / n_el
                q = [pt(a0, e0, R - 0.01), pt(a1, e0, R - 0.01), pt(a1, e1, R - 0.01), pt(a0, e1, R - 0.01)]
                g.face([g.v(v) for v in q], "M_Glass")
        # Frames: meridians every 30 deg meeting at a small cap, rings at 30 and 60 deg.
        for k in range(12):
            az = 2 * math.pi * k / 12
            pts = [pt(az, math.radians(80) * t / 10) for t in range(11)]
            for u, v in zip(pts, pts[1:]):
                p.strut(u, v, 0.035, "M_Frame")
        for el, th in ((30, 0.03), (60, 0.03), (80, 0.045)):
            ring = [pt(2 * math.pi * k / 36, math.radians(el)) for k in range(37)]
            for u, v in zip(ring, ring[1:]):
                p.strut(u, v, th, "M_Frame")
        # Rim ring at the envelope's cut, and a narrower inner one.
        for rr, th in ((R + 0.04, 0.07), (R - 0.08, 0.04)):
            ring = [c + Vector((math.cos(2 * math.pi * k / 40) * rr, math.sin(2 * math.pi * k / 40) * rr, 0.0)) for k in range(41)]
            for u, v in zip(ring, ring[1:]):
                p.strut(u, v, th, "M_Gunmetal")
        yf = T["floor_y"]
        z0, z1 = sorted((T["zp"], T["zf"]))
        p.box((0.0, yf - 0.03, (z0 + z1) * 0.5), (1.6, 0.05, z1 - z0), "M_FloorPlate")
        for sx in (-0.6, 0.6):
            p.box((sx, yf + 0.25, c.z + end * 0.3), (0.25, 0.45, 0.5), "M_Gunmetal")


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
    build_end_turrets(parts, lay)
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
