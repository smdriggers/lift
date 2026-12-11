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
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_control_car as kit  # noqa: E402
import build_keel as keel        # noqa: E402
import build_envelope as envelope  # noqa: E402
import detail_kit as dk          # noqa: E402
import gondola_detail as gd      # noqa: E402
import keel_detail as kd         # noqa: E402
import girder_kit as gk          # noqa: E402
import platform_detail as pd     # noqa: E402

EXPORT = "--export" in sys.argv
COLLECTION = "HullInternals"
CHUNK = 20.0
ALU = keel.ALU

lattice = keel.lattice

# Hull frame girders (girder_kit.beam): main-ring segments and longitudinals.
RING_DEPTH, RING_FLANGE = 0.24, 0.06
LONG_DEPTH, LONG_FLANGE = 0.18, 0.045
# Walkway lamps on the gun platforms: one every LAMP_SPACING metres, alternating sides.
LAMP_SPACING = 8.0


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


Y = Vector((0.0, 1.0, 0.0))


def lamp(p, pos, hang_from):
    """A caged bulb hung on its flex from a ceiling rose: the flex down from the girder, a
    junction box above the lamp."""
    pos, top = Vector(pos), Vector(hang_from)
    jb = pos + Y * 0.08
    p.cyl(top, jb + Y * 0.03, 0.005, "M_BlackEnamel", segs=5)
    dk.lathe_axis(p, [(0.0, 0.0), (0.04, 0.0), (0.04, 0.02), (0.0, 0.03)], top - Y * 0.02, Y, "M_Steel", segs=10)
    dk.rbox(p, jb, (0.07, 0.05, 0.07), "M_Steel", bevel=0.006)
    gd.caged_lamp(p, pos + Y * 0.05)


def turnbuckle(p, a, b, t=0.5, r=0.006):
    """A brass turnbuckle on a wire a -> b, t of the way along."""
    a, b = Vector(a), Vector(b)
    d = b - a
    dk.lathe_axis(p, [(0.0, -0.09), (r * 1.2, -0.09), (r * 2.2, -0.06), (r * 2.2, 0.06), (r * 1.2, 0.09), (0.0, 0.09)],
                  a + d * t, d, "M_Brass", segs=6)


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
            gk.beam(p, q0, q1, RING_DEPTH, inward, flange=RING_FLANGE, pitch=RING_DEPTH * 1.8)
            # The joint: a riveted splice plate on the back of the web (the ring's fore face),
            # and a lug for the wires.
            jin = (axis_at(q0) - q0).normalized()
            tang = Vector((0.0, 0.0, 1.0)).cross(jin)
            gk.splice(p, q0 + Vector((0.0, 0.0, gk.web_offset(RING_DEPTH, RING_FLANGE) - 0.002)), Vector((0.0, 0.0, -1.0)), tang,
                      0.34, RING_DEPTH - 0.02, rivets=2)
            dk.torus(p, q0 + jin * (RING_DEPTH * 0.5 + 0.03), tang, 0.025, 0.008, "M_Steel", segs=8, rsegs=4)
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
            # The longitudinal stops at the ring's flanges and is clipped to the ring's web at each
            # end by a riveted angle cleat.
            # Each ring's web is on its fore face (girder_kit.beam's n is +z for the rings), its
            # channel open aft: the longitudinal runs into the channel of the ring ahead, up to the
            # web, and stops against the web of the ring behind.
            wz = gk.web_offset(RING_DEPTH, RING_FLANGE)
            a2 = a + inward * 0.02 + Vector((0.0, 0.0, wz + 0.005))
            b2 = b + inward * 0.02 + Vector((0.0, 0.0, wz - 0.001))
            gk.beam(p, a2, b2, LONG_DEPTH, inward, flange=LONG_FLANGE, pitch=LONG_DEPTH * 2.0, ratio=0.7)
            nl = Vector((0.0, 0.0, 1.0)).cross(inward)
            for end, along in ((a2, Vector((0.0, 0.0, 1.0))), (b2, Vector((0.0, 0.0, -1.0)))):
                gk.cleat(p, end - along * 0.004, along, inward, nl, LONG_DEPTH * 0.7, w=0.07,
                         web_back=gk.web_offset(LONG_DEPTH, LONG_FLANGE))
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
            for j, (q0, q1) in enumerate(((pts[k], nxt[k2]), (pts[k2], nxt[k]))):
                inward = (axis_at(q0) - q0).normalized() * 0.04
                p.strut(q0 + inward, q1 + inward, 0.006, "M_Wire")
                turnbuckle(p, q0 + inward, q1 + inward, 0.3 if j == 0 else 0.7)


def stanchion(p, base, rot):
    """A turned stanchion in a bolted socket, with an eye at the top for the handline."""
    base = Vector(base)
    dk.rbox(p, base - Y * 0.012, (0.08, 0.02, 0.08), ALU, bevel=0.004, rot=rot)
    for bx in (-0.025, 0.025):
        dk.hex_bolt(p, base + rot @ Vector((bx, 0.0, 0.025)) - Y * 0.002, Y, 0.007, 0.005, "M_Steel")
    dk.lathe_axis(p, [(0.0, 0.0), (0.026, 0.0), (0.026, 0.06), (0.016, 0.08), (0.013, 0.09), (0.013, 0.95), (0.02, 0.97),
                      (0.02, 1.0), (0.0, 1.01)], base, Y, ALU, segs=8)
    dk.torus(p, base + Y * 1.0, Vector((1.0, 0.0, 0.0)), 0.02, 0.005, "M_Steel", segs=8, rsegs=4)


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
                stanchion(p, s.p(-hw, 0.0, -s.h), s.rot)
                since_post = 0.0
            p.cyl(s.p(-hw, 1.0, -s.h), s.p(-hw, 1.0, s.h), 0.012, "M_Rope", segs=6)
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
        stanchion(p, Vector((xo, y, L["z1"] - 0.03)), Matrix.Identity(3))
        p.strut(Vector((xo, y + 1.0, L["z1"] - 0.03)), Vector((xo, hull_top(zc), L["z1"] - 0.03)), 0.008, "M_Wire")
    for pos in lay["dorsal_lamps"]:
        p = part_for(pos[2])
        lamp(p, pos, Vector((pos[0], hull_top(pos[2]), pos[2])))
    for z, y, hw in lay["dorsal_ends"]:
        p = part_for(z)
        for sx in (-hw, hw):
            stanchion(p, Vector((sx, y, z)), Matrix.Identity(3))
        p.cyl(Vector((-hw, y + 1.0, z)), Vector((hw, y + 1.0, z)), 0.012, "M_Rope", segs=6)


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
            foot = Vector((hx, yb, a.z))
            kd.angle(p, a, foot, 0.05, Vector((0.0, 0.0, 1.0)), out, t=0.005)
            kd.angle(p, s.p(side * hw, -0.25, -s.h), foot, 0.04, Vector((0.0, 0.0, 1.0)), out, t=0.005)
            kd.angle(p, a, s.p(side * hw, -0.04, -s.h), 0.05, Vector((0.0, 0.0, 1.0)), -(s.rot @ Vector((0.0, 1.0, 0.0))), t=0.005)
            for q in (a, foot):
                kd.joint_plate(p, q + Vector((0.0, 0.0, 0.03)), Vector((0.0, 0.0, 1.0)), out, 0.14, 0.1, rivets=4)
            hn = (Vector((0.0, ay, a.z)) - foot).normalized()
            dk.rbox(p, foot - hn * 0.01, (0.16, 0.016, 0.12), ALU, bevel=0.003, rot=kd.frame_of(Vector((0.0, 0.0, 1.0)).cross(hn), hn))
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
                dk.lathe_axis(p, [(0.0, -0.035), (0.02, -0.03), (0.03, 0.0), (0.02, 0.03), (0.0, 0.035)], e + Vector((0.0, 1.0, 0.0)),
                              Vector((0.0, 1.0, 0.0)), "M_Rope", segs=6)
                turnbuckle(p, e + Vector((0.0, 1.2, 0.0)), Vector((e.x, top_y, e.z)), 0.0, r=0.005)
            if len(line) > 1:
                p.polyline(line, 0.022, "M_Rope", joints=False)


# --- Ladders ---------------------------------------------------------------------------------------
def rope_ladder(p, L):
    x, rz, y0, top = L["x"], L["rung_z"], L["y0"], L["top"]
    for sx in (-1.0, 1.0):
        p.cyl((x + sx * 0.22, y0, rz), (x + sx * 0.22, top, rz), 0.016, "M_Rope", segs=7, caps=False)
        # Spliced eye round a thimble, shackled to a padeye on the keel.
        dk.torus(p, (x + sx * 0.22, y0 + 0.05, rz), (0.0, 0.0, 1.0), 0.035, 0.01, "M_Steel", segs=12, rsegs=4)
        dk.lathe_axis(p, [(0.0, 0.0), (0.02, 0.0), (0.024, 0.06), (0.018, 0.14), (0.0, 0.15)], (x + sx * 0.22, y0 + 0.08, rz),
                      (0.0, 1.0, 0.0), "M_Rope", segs=7)
        dk.rbox(p, (x + sx * 0.22, y0 + 0.004, rz), (0.08, 0.008, 0.06), "M_Steel", bevel=0.002)
    y = y0 + 0.3
    k = 0
    while y < top - 0.3:
        dk.lathe_axis(p, [(0.0, -0.25), (0.014, -0.25), (0.02, 0.0), (0.014, 0.25), (0.0, 0.25)], (x, y, rz), (1.0, 0.0, 0.0),
                      "M_DeckWood", segs=7)
        for sx in (-1.0, 1.0):
            # The lashing: turns of marline bulging round the rope and the rung's end.
            dk.lathe_axis(p, [(0.0, -0.045), (0.022, -0.045), (0.028, 0.0), (0.022, 0.045), (0.0, 0.045)],
                          (x + sx * 0.22, y, rz), (0.0, 1.0, 0.0), "M_Rope", segs=6)
        y += 0.3
        k += 1
    # Lashed to the deck at the top.
    for sx in (-1.0, 1.0):
        p.strut((x + sx * 0.22, top - 0.95, rz), (x + sx * 0.3, top - 1.0, rz + 0.25), 0.016, "M_Rope")


def steel_ladder(p, L):
    import car_turret
    x, rz, y0, top = L["x"], L["rung_z"], L["y0"], L["top"]
    car_turret.ladder(p, x, rz, y0, top, facing=Vector((0.0, 0.0, L.get("facing_z", 1.0))), bracket_from=None)
    for sx in (-1.0, 1.0):
        dk.lathe_axis(p, [(0.0, 0.0), (0.02, 0.0), (0.02, 0.08), (0.0, 0.09)], (x + sx * 0.22, top, rz), Y, "M_Steel", segs=8)


def end_ladder_brackets(p, L, z_end, y_end):
    """The nose and tail ladders stand just inboard of the keel's end frame (art-polish-list.md
    item 7) and are bracketed to its A-frame leg where each rail passes it."""
    x, rz = L["x"], L["rung_z"]
    kh, hw = keel.KEEL_HEIGHT, keel.KEEL_HALF_WIDTH
    side = 1.0 if x > 0.0 else -1.0
    toward = 1.0 if z_end > rz else -1.0
    zf = z_end - toward * 0.022            # the leg's flange face on the ladder's side
    for sx in (-1.0, 1.0):
        xr = x + sx * 0.22
        # Height where the leg's inner face (0.13 in from its line) passes this rail.
        h = kh * (1.0 - (abs(xr) + 0.15) / hw)
        if not (0.15 < h < kh - 0.15):
            continue
        y = y_end + h
        a = Vector((xr, y, rz + toward * 0.025))
        b = Vector((xr, y, zf))
        p.box((a + b) * 0.5, (0.012, 0.05, (b - a).length), "M_Steel")
        p.box(Vector((xr, y, zf + toward * 0.003)), (0.07, 0.09, 0.006), "M_Steel")
        for dy in (-0.028, 0.028):
            dk.hex_bolt(p, Vector((xr + side * 0.022, y + dy, zf - toward * 0.0)), Vector((0.0, 0.0, -toward)), 0.007,
                        0.005, "M_Steel")
        # The clip round the rail.
        dk.torus(p, Vector((xr, y, rz)), Y, 0.034, 0.006, "M_Steel", segs=12, rsegs=4)


def build_ladders(parts, lay):
    rings = [r[0] for r in lay["ring_ladders"]]
    ends = lay.get("keel_ends", [])
    for i, L in enumerate(lay["ladders"]):
        ring = any(abs(L["z"] - z) < 0.01 for z in rings)
        p = kit.Part("%s_%02d" % ("RopeLadder" if ring else "Ladder", i))
        parts.append(p)
        (rope_ladder if ring else steel_ladder)(p, L)
        for z_end, y_end in ends:
            if not ring and abs(L["z"] - z_end) < 0.8 and L["y0"] < y_end + 0.5:
                end_ladder_brackets(p, L, z_end, y_end)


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


def hatch_trunk(p, hx0, hx1, hz0, hz1, y, hull_y):
    """The dorsal hatch's trunk down through the envelope to the ladder's head (art-polish-list.md
    item 15): plate walls round the hole from under the deck to below the cover, angle irons up
    the corners, a stiffening band, a riveted lip round the foot, the envelope's fabric clamped
    to the trunk by a bolted frame where it passes through, a caged lamp on the aft wall, and
    grab hoops on the deck either side for the last step out."""
    t = 0.006
    cx, cz = (hx0 + hx1) * 0.5, (hz0 + hz1) * 0.5
    w, d = hx1 - hx0, hz1 - hz0
    hy = min(hull_y(hx0, cz), hull_y(hx1, cz))          # where the cover meets the trunk
    yt, yb = y - 0.035, hy - 0.32
    ym = (yt + yb) * 0.5
    hh = yt - yb
    # Walls, just outside the hole.
    for zz in (hz0 - t * 0.5, hz1 + t * 0.5):
        p.box((cx, ym, zz), (w + 2 * t, hh, t), ALU)
    for xx in (hx0 - t * 0.5, hx1 + t * 0.5):
        p.box((xx, ym, cz), (t, hh, d), ALU)
    # Angle irons up the outside corners.
    for xx, sx in ((hx0, -1.0), (hx1, 1.0)):
        for zz, sz in ((hz0, -1.0), (hz1, 1.0)):
            p.box((xx + sx * (t + 0.02), ym, zz + sz * (t + 0.002)), (0.04, hh, 0.004), ALU)
            p.box((xx + sx * (t + 0.002), ym, zz + sz * (t + 0.02)), (0.004, hh, 0.04), ALU)
    # Stiffening band round the outside at mid-height, and the riveted lip at the foot.
    for yy, wd, th in ((ym + 0.04, 0.03, 0.006), (yb + 0.004, 0.05, 0.008)):
        for zz, sz in ((hz0, -1.0), (hz1, 1.0)):
            p.box((cx, yy, zz + sz * (t + wd * 0.5)), (w + 2 * (t + wd), th if yy > yb + 0.01 else th, wd), ALU)
        for xx, sx in ((hx0, -1.0), (hx1, 1.0)):
            p.box((xx + sx * (t + wd * 0.5), yy, cz), (wd, th, d), ALU)
    k = 0
    while k * 0.1 <= w + 0.001:
        for zz, sz in ((hz0, -1.0), (hz1, 1.0)):
            kd.rivet(p, Vector((hx0 + k * 0.1, yb - 0.001, zz + sz * (t + 0.025))), -Y, 0.006, ALU)
        k += 1
    k = 0
    while k * 0.1 <= d + 0.001:
        for xx, sx in ((hx0, -1.0), (hx1, 1.0)):
            kd.rivet(p, Vector((xx + sx * (t + 0.025), yb - 0.001, hz0 + k * 0.1)), -Y, 0.006, ALU)
        k += 1
    # The envelope clamped to the trunk: a flat bar frame, bolted through the fabric.
    for zz, sz in ((hz0, -1.0), (hz1, 1.0)):
        p.box((cx, hy - 0.01, zz + sz * (t + 0.035)), (w + 2 * (t + 0.07), 0.01, 0.07), "M_Steel")
        for i in range(5):
            dk.hex_bolt(p, (hx0 + w * (i + 0.5) / 5, hy - 0.015, zz + sz * (t + 0.035)), -Y, 0.008, 0.006, "M_Steel")
    for xx, sx in ((hx0, -1.0), (hx1, 1.0)):
        p.box((xx + sx * (t + 0.035), hy - 0.01, cz), (0.07, 0.01, d), "M_Steel")
        for i in range(5):
            dk.hex_bolt(p, (xx + sx * (t + 0.035), hy - 0.015, hz0 + d * (i + 0.5) / 5), -Y, 0.008, 0.006, "M_Steel")
    # Caged lamp on the inside of the aft wall, and its conduit down the wall.
    lp = Vector((cx, ym + 0.02, hz1 - 0.05))
    dk.rbox(p, lp + Vector((0.0, 0.0, 0.035)), (0.1, 0.1, 0.012), "M_Steel", bevel=0.004)
    dk.lathe_axis(p, [(0.0, 0.0), (0.03, 0.0), (0.034, 0.02), (0.026, 0.05), (0.0, 0.055)], lp + Vector((0.0, 0.0, 0.03)),
                  Vector((0.0, 0.0, -1.0)), "M_Bulb", segs=12)
    for i in range(4):
        a = math.tau * i / 4
        u = Vector((math.cos(a), math.sin(a), 0.0))
        dk.bent_tube(p, [lp + Vector((0.0, 0.0, 0.03)) + u * 0.036, lp + u * 0.036 - Vector((0.0, 0.0, 0.01)),
                         lp - Vector((0.0, 0.0, 0.03))], 0.002, "M_Steel", segs=4)
    p.cyl(Vector((cx + 0.06, lp.y, hz1 - 0.012)), Vector((cx + 0.06, yt, hz1 - 0.012)), 0.008, "M_Steel", segs=8)
    # Grab hoops on the deck either side of the hatch, over the forward half where you step out.
    for xx, sx in ((hx0, -1.0), (hx1, 1.0)):
        xh = xx + sx * 0.07
        za, zb = hz0 + 0.05, cz
        dk.bent_tube(p, [(xh, y, za), (xh, y + 0.24, za), (xh, y + 0.24, zb), (xh, y, zb)], 0.012, "M_Brass",
                     bend=0.06, segs=6)
        for zz in (za, zb):
            dk.rbox(p, (xh, y + 0.004, zz), (0.05, 0.008, 0.05), "M_Brass", bevel=0.002)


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
    done = set()
    for q0, q1 in zip(corners, corners[1:]):
        m = max(1, round((q1 - q0).length / 0.9))
        for k in range(m + 1):
            b = q0.lerp(q1, k / m)
            key = (round(b.x, 3), round(b.z, 3))
            if key not in done:
                done.add(key)
                stanchion(p, b, Matrix.Identity(3))
        p.strut(q0 + Vector((0.0, 1.0, 0.0)), q1 + Vector((0.0, 1.0, 0.0)), 0.008, "M_Wire")
        turnbuckle(p, q0 + Vector((0.0, 1.0, 0.0)), q1 + Vector((0.0, 1.0, 0.0)), 0.5)
    # Crescents: round the gun (open aft, where the gunner steps in) and one aft to port.
    gun = (0.0, z0 + 0.15 + 0.85)
    crescent(p, gun, 0.45, 0.8, math.radians(40), math.radians(320), y)
    crescent(p, (x0 + 0.65, z1 - 0.9), 0.25, 0.55, math.radians(-150), math.radians(18), y, n=12)
    # Centre board from the hatch forward to the gun ring, with the jackstay along it.
    zb0, zb1 = gun[1] + 0.8, z1 - 0.3
    p.box((0.0, y + 0.012, (zb0 + zb1) * 0.5), (0.3, 0.025, zb1 - zb0), "M_WoodDark")
    for k in range(int((zb1 - zb0) / 0.35) + 1):
        for sx in (-1, 1):
            kd.rivet(p, Vector((sx * 0.11, y + 0.025, zb0 + 0.1 + 0.35 * k)), Y, 0.007, "M_Brass")
    pd.jackstay(p, Vector((0.0, y + 0.025, zb0 + 0.12)), Vector((0.0, y + 0.025, zb1 - 0.12)))
    pd.gun_ring(p, (0.0, y, gun[1]))
    # Hatch coaming and its lid, hinged on the aft edge and thrown open.
    if P["hole"]:
        hx0, hx1, hz0, hz1 = P["hole_x0"], P["hole_x1"], P["hole_z0"], P["hole_z1"]
        pd.hatch(p, hx0, hx1, hz0, hz1, y)
        # A plate on the forward coaming: clip on before going out.
        n = Vector((0.0, 0.0, -1.0))
        pc = Vector(((hx0 + hx1) * 0.5, y + 0.055, hz0 - 0.017))
        dk.rbox(p, pc, (0.26, 0.05, 0.004), "M_Brass", bevel=0.002)
        dk.text(p, "CLIP ON TO THE LINE", pc + n * 0.002, Y.cross(n), Y, 0.018, "M_Ink", depth=0.0006)
        # The speaking tube to the control car, beside the hatch.
        pd.speaking_tube(p, Vector((hx1 + 0.04, y, hz0 - 0.28)), Vector((-1.0, 0.0, 0.0)))
        hatch_trunk(p, hx0, hx1, hz0, hz1, y, hull_y)
    # Ready-use ammunition in racks by the forward rail, a kit bag, a coiled line, and the
    # signal lamp at the aft port corner.
    for xx in (x0 + 0.33, x1 - 0.33):
        pd.ammo_rack(p, Vector((xx, y, z0 + 0.38)), pd.yaw(0.0))
    pd.kit_bag(p, Vector((x1 - 0.25, y, z0 + 1.55)), pd.yaw(-0.4))
    pd.rope_coil(p, Vector((x0 + 0.35, y, z0 + 1.55)))
    pd.signal_lamp(p, Vector((x0 + 0.22, y, z1 - 0.22)), pd.yaw(0.6))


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
        # Stanchions, a top rail and two wires all round, toe boards along the sides.
        corners = [Vector((x0, y, z0)), Vector((x1, y, z0)), Vector((x1, y, z1)), Vector((x0, y, z1))]
        for q0, q1 in zip(corners, corners[1:] + corners[:1]):
            on_end = lambda key: abs(q0.z - P.get(key, 1e9)) < 1e-3 and abs(q1.z - P.get(key, 1e9)) < 1e-3
            if on_end("open_z") or on_end("ladder_z"):
                continue  # opens into an end turret, or the ladder comes up there
            n = max(1, round((q1 - q0).length / 1.2))
            for k in range(n + 1):
                b = q0.lerp(q1, k / n)
                stanchion(p, b, Matrix.Identity(3))
            p.cyl(q0 + Vector((0.0, 1.02, 0.0)), q1 + Vector((0.0, 1.02, 0.0)), 0.019, "M_Brass", segs=8)
            for h in (0.35, 0.7):
                p.strut(q0 + Vector((0.0, h, 0.0)), q1 + Vector((0.0, h, 0.0)), 0.007, "M_Wire")
                turnbuckle(p, q0 + Vector((0.0, h, 0.0)), q1 + Vector((0.0, h, 0.0)), 0.15)
            d = (q1 - q0).normalized()
            inward = Vector((-d.z, 0.0, d.x))
            if inward.dot(Vector(((x0 + x1) * 0.5, 0.0, (z0 + z1) * 0.5)) - Vector((q0.x, 0.0, q0.z))) < 0.0:
                inward = -inward
            dk.rbox(p, (q0 + q1) * 0.5 + Y * 0.045 + inward * 0.012, ((q1 - q0).length if abs(d.x) > 0.5 else 0.012, 0.09,
                    (q1 - q0).length if abs(d.z) > 0.5 else 0.012), "M_DeckWood", bevel=0.003)
            # Lamps on arms off a stanchion, reaching in over the walk: about one every 8 m,
            # alternating sides (art-polish-list.md item 8).
            if abs(d.z) > 0.5 and n > 1:
                za, zb = min(q0.z, q1.z), max(q0.z, q1.z)
                zt = za + 2.0 + (0.0 if q0.x < 0.0 else LAMP_SPACING)
                while zt < zb - 0.6:
                    k = min(range(1, n), key=lambda j: abs(q0.lerp(q1, j / n).z - zt))
                    pd.caged_lamp_arm(p, q0.lerp(q1, k / n) + Y * 1.0, inward)
                    zt += 2.0 * LAMP_SPACING
        # Hangers: wires from the bearers' ends up and out to the hull, and struts down.
        ay = lay["frame"]["axis_y"]
        m = max(2, round((z1 - z0) / 2.5))
        for k in range(m + 1):
            zz = z0 + 0.3 + (z1 - z0 - 0.6) * k / m
            R = keel.kit.hull_radius(zz) - 0.35
            for sx, xe in ((-1.0, x0), (1.0, x1)):
                foot = Vector((xe, y - 0.09, zz))
                for el, mat_, t in ((math.radians(55), "M_Wire", 0.008), (math.radians(-35), ALU, 0.03)):
                    top = Vector((sx * R * math.cos(el), ay + R * math.sin(el), zz))
                    if (top - foot).length > 0.4:
                        p.strut(foot, top, t, mat_)
                        if mat_ == "M_Wire":
                            turnbuckle(p, foot, top, 0.2)
                dk.rbox(p, foot, (0.06, 0.08, 0.08), ALU, bevel=0.006)
        # By the end turret: ready-use ammunition both sides, an extinguisher and a speaking tube.
        if abs(P.get("open_z", 1e9)) < 1e8:
            oz = P["open_z"]
            sgn = 1.0 if oz > (z0 + z1) * 0.5 else -1.0
            zr = oz - sgn * 1.4
            for sx, xe in ((-1.0, x0), (1.0, x1)):
                pd.ammo_rack(p, Vector((xe - sx * 0.26, y, zr)), pd.yaw(math.pi * 0.5 * sx), cols=2, rows=2)
            gd.fire_extinguisher(p, Vector((x0 + 0.1, y, zr - sgn * 0.9)), Vector((1.0, 0.0, 0.0)))
            pd.speaking_tube(p, Vector((x1 - 0.12, y, zr - sgn * 0.9)), Vector((-1.0, 0.0, 0.0)))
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
        for sx in (-0.62, 0.62):
            pd.ammo_rack(p, Vector((sx, yf, c.z + end * 0.3)), pd.yaw(-math.copysign(math.pi * 0.5, sx)), cols=2, rows=1)
        # Rivets along the glazing bars and round the rim, and a rubber seal inside each bar.
        for k in range(12):
            az = 2 * math.pi * k / 12
            pts = [pt(az, math.radians(80) * t / 10) for t in range(11)]
            for u, v in zip(pts, pts[1:]):
                n_out = ((u + v) * 0.5 - c).normalized()
                pd.rivet_line(p, u + n_out * 0.02, v + n_out * 0.02, 0.22, n_out, r=0.006)
                p.strut(u - n_out * 0.02, v - n_out * 0.02, 0.045, "M_BlackEnamel", t2=0.01)
        for k in range(40):
            a = 2 * math.pi * (k + 0.5) / 40
            q = c + Vector((math.cos(a) * (R + 0.04), math.sin(a) * (R + 0.04), -end * 0.04))
            dk.hex_bolt(p, q, Vector((0.0, 0.0, -end)), 0.012, 0.01, "M_Steel")


# --- Outer cover, inside face ---------------------------------------------------------------------
def build_envelope_seams(parts, lay):
    """The outer cover seen from inside: it's made of panels laced to the longitudinals, so a
    doubled tape runs along every frame side (the laced edges either side of the girder) and a
    single one down the middle of each panel, with a ring of tape at every main ring and one
    between. None across the gondola doorways or the bomb-bay doors."""
    env = lay.get("envelope")
    if not env:
        return
    fr = lay["frame"]
    ay = fr["axis_y"]
    sides = fr["sides"]
    bay0, bay1 = fr["bay"]
    bay_hx = fr["bay_half_x"]
    doors = env["doors"]
    zn, zt = env["z_nose"], env["z_tail"]
    R = keel.kit.hull_radius

    def skip(z, a):
        a = a % (2 * math.pi)
        for d in doors:
            if d[0] - 0.05 < z < d[1] + 0.05 and d[2] - 0.02 < a < d[3] + 0.02:
                return True
        r = R(z)
        return bay0 - 0.05 < z < bay1 + 0.05 and math.sin(a) < 0.0 and abs(r * math.cos(a)) < bay_hx + 0.1

    def pt(z, a, inset=0.025):
        # The cover is flat panels between envelope.N_AROUND points round the hull, so inside
        # a panel it lies short of the true radius (3 cm mid-panel amidships). Measure the
        # inset from the panel, or the tape pokes out through the cover.
        step = 2.0 * math.pi / envelope.N_AROUND
        centre = (math.floor(a / step) + 0.5) * step
        r = R(z) * math.cos(step * 0.5) / math.cos(a - centre) - inset
        return Vector((r * math.cos(a), ay + r * math.sin(a), z))

    zs = [zn + (zt - zn) * (0.5 - 0.5 * math.cos(math.pi * i / 160)) for i in range(161)]
    chunks = {}

    def part_for(z):
        k = int((z - zn) // CHUNK)
        if k not in chunks:
            chunks[k] = kit.Part("Envelope_seams_%d" % k)
            parts.append(chunks[k])
        return chunks[k]

    def tape(a, za, zb, off, w):
        if skip((za + zb) * 0.5, a):
            return
        p = part_for((za + zb) * 0.5)
        ra, rb = R(za), R(zb)
        da = (off - w * 0.5) / max(ra, 0.3), (off + w * 0.5) / max(ra, 0.3)
        db = (off - w * 0.5) / max(rb, 0.3), (off + w * 0.5) / max(rb, 0.3)
        q = [pt(za, a + da[0]), pt(zb, a + db[0]), pt(zb, a + db[1]), pt(za, a + da[1])]
        p.face([p.v(v) for v in q], "M_Tape")

    for k in range(sides):
        a_g = 2 * math.pi * (k + 0.5) / sides     # the ring's corners, where the longitudinals run
        a_m = 2 * math.pi * (k + 1.0) / sides     # mid-panel
        for za, zb in zip(zs, zs[1:]):
            for off in (-0.07, 0.07):
                tape(a_g, za, zb, off, 0.035)
            tape(a_m, za, zb, 0.0, 0.06)
    # Rings of tape at each main ring and halfway between.
    rings = [r[0] for r in fr["rings"]]
    ring_z = list(rings) + [(a + b) * 0.5 for a, b in zip(rings, rings[1:])]
    for z in ring_z:
        if not (zn + 0.3 < z < zt - 0.3):
            continue
        n = 96
        p = part_for(z)
        for j in range(n):
            a0 = 2 * math.pi * j / n
            a1 = 2 * math.pi * (j + 1) / n
            if skip(z, (a0 + a1) * 0.5):
                continue
            q = [pt(z - 0.04, a0, 0.03), pt(z - 0.04, a1, 0.03), pt(z + 0.04, a1, 0.03), pt(z + 0.04, a0, 0.03)]
            p.face([p.v(v) for v in q], "M_Tape")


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
    build_envelope_seams(parts, lay)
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
        kit.save_blend("hull_internals")
