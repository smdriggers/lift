"""Build the Lift gas cells: netted, pillowed bags of goldbeater's skin between the frame rings.

M7 art pass (zeppelin-blender-brief.md §2). Visual only, in ship space, from the layout Godot
dumps (`--dump-layout`, see build_keel.py): each cell's ends (z0, z1), axis height and radius
are the grey-box cylinder's, so the hole patches GasDamage puts on the cylinder still sit on the
fabric. The cells have no collision.

  - Skin: the bag is pressed out against a diamond net of cord, so it bulges between the cords
    in shallow pillows. Its edges are rounded into the flat ends. The skin is a patchwork: every
    diamond is one of three close shades of goldbeater's skin.
  - Net: a raised cord along every crease, over the sides and the ends (radial cords and rings).
  - Ends: a stitched grommet ring at the centre where the axial cable would pass.
  - Top: two manoeuvring valves either side of the dorsal catwalk, each a flanged ring with a
    spring cage and a bonnet, its control cord running forward to the frame ring.
  - Bottom: two automatic relief valves either side of the keel, and an inflation sleeve, a
    canvas tube tied off and hanging down.
  - Stencils: the cell's number on both flanks (seen from the side catwalks), underneath (seen
    from the keel) and on both ends (seen from the ring ladders).
  - Repair patches here and there, darker, on the pillows.

Run headless: blender --background --factory-startup --python blender/scripts/build_gas_cells.py -- --export
"""
import json
import math
import os
import random
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_control_car as kit  # noqa: E402
import build_keel as keel        # noqa: E402
import detail_kit as dk          # noqa: E402

EXPORT = "--export" in sys.argv
COLLECTION = "GasCells"

SKINS = ("M_CellSkinA", "M_CellSkinB", "M_CellSkinC")
kit.MATS.update({
    # Linear colours (glTF): about the grey-box's tan, sRGB (0.74, 0.68, 0.56), give or take a little.
    "M_CellSkinA": ((0.48, 0.39, 0.25), 0.0, 0.95, 0.0, False),
    "M_CellSkinB": ((0.45, 0.36, 0.225), 0.0, 0.95, 0.0, False),
    "M_CellSkinC": ((0.5, 0.415, 0.27), 0.0, 0.95, 0.0, False),
    "M_CellPatch": ((0.33, 0.25, 0.15), 0.0, 0.95, 0.0, False),
    "M_Cord": ((0.6, 0.55, 0.42), 0.0, 1.0, 0.0, False),
    "M_Stencil": ((0.34, 0.12, 0.08), 0.0, 0.9, 0.0, False),
})

PITCH = 1.6      # diamond size of the net (m)
DEPTH = 0.07     # how far the creases sit in from the pillows' crowns
SHOULDER = 0.5   # radius of the rounded edge into the ends
CORD_W = 0.035
END_SECTORS = 24  # radial cords on each end
END_SUB = 3       # angular steps between radial cords
END_RING = 4      # radial steps between ring cords
END_STEP = 0.4


def pillow(u, v):
    """0 on a crease, 1 at a pillow's crown; u, v are lattice coordinates."""
    fu = u - math.floor(u)
    fv = v - math.floor(v)
    return (math.sin(math.pi * fu) * math.sin(math.pi * fv)) ** 0.6


class Cell:
    def __init__(self, d):
        self.i = d["index"]
        self.z0, self.z1 = d["z0"], d["z1"]
        self.y = d["y"]
        self.r = d["r"]
        self.re = self.r - SHOULDER

    def at(self, a, z, rad):
        """Point at angle a round the axis (0 = starboard, pi/2 = top), z, radius rad."""
        return Vector((math.cos(a) * rad, self.y + math.sin(a) * rad, z))

    def radial(self, a):
        return Vector((math.cos(a), math.sin(a), 0.0))


def face_out(p, verts, mat, out):
    """A face turned to face along `out` (ship space)."""
    f = p.face(verts, mat)
    if f is not None:
        f.normal_update()
        if f.normal.dot(kit.g2b(out)) < 0.0:
            f.normal_flip()
    return f


def build_skin(cell, rng):
    """The side: a welded lattice grid with a crease along every net line, rounded shoulders, and
    the two pillowed ends. Returns the creases (pairs of points) for the cords."""
    p = kit.Part("GasCell_%02d_skin" % cell.i, weld=True)
    C = 2.0 * math.pi * cell.r
    nd = max(8, round(C / PITCH))
    na = nd * 4                                        # angular steps (a quarter diamond each)
    L = cell.z1 - cell.z0 - 2.0 * SHOULDER
    nz = max(4, round(L / (PITCH / 4.0)))
    dz = L / nz
    shades = {}

    def shade(s, t):
        k = (math.floor(s), math.floor(t))
        if k not in shades:
            shades[k] = SKINS[rng.randrange(3)]
        return shades[k]

    def lattice(i, j):
        return (i + j) / 4.0, (i - j) / 4.0

    def vert_side(i, j):
        s, t = lattice(i, j)
        rad = cell.r - DEPTH * (1.0 - pillow(s, t))
        return cell.at(2.0 * math.pi * i / na, cell.z0 + SHOULDER + dz * j, rad)

    grid = [[p.v(vert_side(i % na, j)) for j in range(nz + 1)] for i in range(na)]
    creases = []
    for i in range(na):
        ii = (i + 1) % na
        a_mid = 2.0 * math.pi * (i + 0.5) / na
        out = cell.radial(a_mid)
        for j in range(nz):
            v00, v10, v01, v11 = grid[i][j], grid[ii][j], grid[i][j + 1], grid[ii][j + 1]
            # Split along whichever diagonal is a crease, so the crease is an edge; each
            # triangle takes the shade of the diamond its centre is in.
            if (i + j + 1) % 4 == 0:
                tris = ((v10, v01, v00), (v10, v11, v01))
                cents = ((i + 1.0 / 3.0, j + 1.0 / 3.0), (i + 2.0 / 3.0, j + 2.0 / 3.0))
                # Cords span two quads (the sag over that is under the cord's height).
                if j % 2 == 0:
                    jn = min(j + 2, nz)
                    creases.append((vert_side(i + 1, j), vert_side(i + 1 - (jn - j), jn), out))
            else:
                tris = ((v00, v11, v01), (v00, v10, v11))
                cents = ((i + 1.0 / 3.0, j + 2.0 / 3.0), (i + 2.0 / 3.0, j + 1.0 / 3.0))
                if (i - j) % 4 == 0 and j % 2 == 0:
                    jn = min(j + 2, nz)
                    creases.append((vert_side(i, j), vert_side(i + (jn - j), jn), out))
            for t3, (ci, cj) in zip(tris, cents):
                face_out(p, list(t3), shade(*lattice(ci, cj)), out)
    # Shoulders: rows rounding the side into each end, the pillows fading out over them.
    nsh = 4
    for end, jj in ((-1, 0), (1, nz)):
        prev = [grid[i][jj] for i in range(na)]
        for k in range(1, nsh + 1):
            th = (math.pi * 0.5) * k / nsh
            fade = 1.0 - k / nsh
            row = []
            for i in range(na):
                s, t = lattice(i, jj)
                rad = cell.re + SHOULDER * math.cos(th) - DEPTH * (1.0 - pillow(s, t)) * fade
                zc = (cell.z0 + SHOULDER) if end < 0 else (cell.z1 - SHOULDER)
                row.append(p.v(cell.at(2.0 * math.pi * i / na, zc + end * SHOULDER * math.sin(th), rad)))
            for i in range(na):
                ii = (i + 1) % na
                a_mid = 2.0 * math.pi * (i + 0.5) / na
                out = cell.radial(a_mid) * math.cos(th) + Vector((0.0, 0.0, end)) * math.sin(th)
                face_out(p, [prev[i], prev[ii], row[ii], row[i]], shade(*lattice(i + 0.5, jj)), out)
            prev = row
    # Ends: a polar grid, creased along the radial cords and the rings.
    for end in (-1, 1):
        zf = (cell.z0 if end < 0 else cell.z1) - end * 0.012
        na_e = END_SECTORS * END_SUB
        nr = max(4, round((cell.re + 0.05) / END_STEP))
        dr = (cell.re + 0.05) / nr
        out = Vector((0.0, 0.0, end))

        def vert_end(k, m):
            fu = (k % END_SUB) / END_SUB
            fv = (m % END_RING) / END_RING
            h = (math.sin(math.pi * fu) * math.sin(math.pi * fv)) ** 0.6 if m > 0 else 1.0
            a = 2.0 * math.pi * k / na_e
            rad = dr * m
            fade = min(1.0, m / 3.0) * (1.0 if m < nr else 0.0)
            return Vector((math.cos(a) * rad, cell.y + math.sin(a) * rad, zf - end * DEPTH * (1.0 - h) * fade))

        centre = p.v(Vector((0.0, cell.y, zf)))
        rings = [[p.v(vert_end(k, m)) for k in range(na_e)] for m in range(1, nr + 1)]
        for k in range(na_e):
            kk = (k + 1) % na_e
            mat = SKINS[(k // END_SUB) % 3]
            face_out(p, [centre, rings[0][k], rings[0][kk]], mat, out)
            for m in range(nr - 1):
                mat = shades.setdefault(("e", end, k // END_SUB, m // END_RING), SKINS[rng.randrange(3)])
                face_out(p, [rings[m][k], rings[m][kk], rings[m + 1][kk], rings[m + 1][k]], mat, out)
        # The end's creases: radial cords, and ring cords every END_RING steps.
        for k in range(0, na_e, END_SUB):
            for m in range(2, nr - 1, 2):
                creases.append((vert_end(k, m), vert_end(k, min(m + 2, nr - 1)), out))
        for m in range(END_RING, nr - 1, END_RING):
            for k in range(na_e):
                creases.append((vert_end(k, m), vert_end(k + 1, m), out))
    return p, creases


def cord(p, a, b, out, lift=0.006, h=0.022, w=CORD_W):
    """A cord lying in a crease: a low ridge of two faces from a to b."""
    d = (b - a)
    if d.length < 1e-4:
        return
    side = d.cross(out).normalized() * (w * 0.5)
    up = out.normalized()
    l0 = a + side + up * lift
    l1 = b + side + up * lift
    r0 = a - side + up * lift
    r1 = b - side + up * lift
    t0 = a + up * (lift + h)
    t1 = b + up * (lift + h)
    for q in ((l0, l1, t1, t0), (t0, t1, r1, r0)):
        face_out(p, [p.v(v) for v in q], "M_Cord", up)


def stencil(p, cell, a, z, size, text_):
    """Lettering on the skin at angle a, read from outside the cell: upright on a flank, and
    underneath with the top of the letters forward (read from the keel, looking up)."""
    n = cell.radial(a)
    pos = cell.at(a, z, cell.r + 0.004)
    if abs(n.y) > 0.85:
        up = Vector((0.0, 0.0, -1.0))
    else:
        up = Vector((0.0, 0.0, 1.0)).cross(n)
        if up.y < 0.0:
            up = -up
    right = up.cross(n)
    if right.cross(up).dot(n) < 0.0:
        right = -right
    dk.text(p, text_, pos, right, up, size, "M_Stencil", depth=0.002)


def valve(p, cell, a, z, r=0.32, cage=True):
    """A gas valve let into the skin: flange ring, seat, spring cage and bonnet."""
    n = cell.radial(a)
    c = cell.at(a, z, cell.r - 0.02)
    dk.torus(p, c, n, r, 0.03, "M_Alu", segs=28, rsegs=5)
    dk.lathe_axis(p, [(0.0, 0.0), (r - 0.02, 0.0), (r - 0.02, 0.03), (r * 0.6, 0.05), (0.0, 0.05)], c, n, "M_Alu", segs=28)
    dk.bolt_ring(p, c + n * 0.03, n, r, 8, 0.012, 0.01, "M_Steel")
    if cage:
        for k in range(6):
            t = math.tau * k / 6
            e1 = n.orthogonal().normalized()
            e2 = n.cross(e1)
            foot = c + (e1 * math.cos(t) + e2 * math.sin(t)) * (r * 0.55) + n * 0.05
            kit.Part.strut(p, foot, c + n * 0.24, 0.016, "M_Steel")
        dk.lathe_axis(p, [(0.0, 0.0), (0.06, 0.0), (0.07, 0.04), (0.05, 0.08), (0.0, 0.09)], c + n * 0.22, n, "M_Gunmetal",
                      segs=16)
        # Spring round the spindle.
        prev = None
        for k in range(25):
            t = k / 24
            e1 = n.orthogonal().normalized()
            e2 = n.cross(e1)
            q = c + n * (0.06 + 0.15 * t) + (e1 * math.cos(t * math.tau * 6) + e2 * math.sin(t * math.tau * 6)) * 0.05
            if prev is not None:
                kit.Part.cyl(p, prev, q, 0.005, "M_Steel", segs=4, caps=False)
            prev = q
        kit.Part.cyl(p, c + n * 0.04, c + n * 0.3, 0.01, "M_Steel", segs=8)
    else:
        dk.lathe_axis(p, [(0.0, 0.0), (r * 0.7, 0.0), (r * 0.7, 0.08), (r * 0.5, 0.14), (0.08, 0.16), (0.0, 0.16)],
                      c + n * 0.04, n, "M_Gunmetal", segs=24)
        # Vent slots round the bonnet's skirt.
        for k in range(8):
            t = math.tau * k / 8
            e1 = n.orthogonal().normalized()
            e2 = n.cross(e1)
            q = c + n * 0.08 + (e1 * math.cos(t) + e2 * math.sin(t)) * (r * 0.7 + 0.004)
            kit.Part.box(p, q, (0.012, 0.012, 0.012), "M_BlackEnamel")
    return c


def sleeve(p, cell, a, z, rng):
    """The inflation sleeve: a canvas tube from the bottom of the cell, tied off and hanging."""
    n = cell.radial(a)
    top = cell.at(a, z, cell.r - 0.03)
    dk.torus(p, top + n * 0.02, n, 0.16, 0.025, "M_Alu", segs=20, rsegs=4)
    sway = Vector((rng.uniform(-0.08, 0.08), 0.0, rng.uniform(-0.08, 0.08)))
    pts = [top, top + Vector((0.0, -0.25, 0.0)), top + Vector((0.0, -0.5, 0.0)) + sway * 0.5,
           top + Vector((0.0, -0.7, 0.0)) + sway]
    rads = [0.13, 0.12, 0.1, 0.05]
    for k in range(len(pts) - 1):
        kit.Part.cyl(p, pts[k], pts[k + 1], rads[k], "M_CellSkinB", segs=12, r2=rads[k + 1], caps=False)
    # Tied off: two turns of cord and a tail.
    for dy in (0.0, 0.03):
        q = pts[2].lerp(pts[3], 0.6) + Vector((0.0, -dy, 0.0))
        dk.torus(p, q, Vector((0.0, 1.0, 0.0)), 0.085, 0.008, "M_Cord", segs=14, rsegs=4)
    end = pts[3]
    kit.Part.cyl(p, end, end + Vector((0.0, -0.1, 0.0)) + sway * 0.4, 0.05, "M_CellSkinB", segs=10, r2=0.025)
    kit.Part.strut(p, end + Vector((0.07, 0.04, 0.0)), end + Vector((0.12, -0.2, 0.03)), 0.008, "M_Cord")


def patch(p, cell, a, z, w, h, rng):
    n = cell.radial(a)
    c = cell.at(a, z, cell.r + 0.006)
    t = Vector((0.0, 0.0, 1.0))
    s = n.cross(t)
    rot = rng.uniform(-0.4, 0.4)
    e1 = s * math.cos(rot) + t * math.sin(rot)
    e2 = t * math.cos(rot) - s * math.sin(rot)
    q = [c + e1 * (sx * w * 0.5) + e2 * (sy * h * 0.5) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    # Follow the curve a little: pull the corners onto the cylinder.
    q = [Vector((v.x, v.y, v.z)) for v in q]
    for k, v in enumerate(q):
        rr = Vector((v.x, v.y - cell.y, 0.0))
        rr = rr.normalized() * (cell.r + 0.006)
        q[k] = Vector((rr.x, cell.y + rr.y, v.z))
    face_out(p, [p.v(v) for v in q], "M_CellPatch", n)


def build_fittings(cell, creases, lay, rng):
    p = kit.Part("GasCell_%02d_net" % cell.i)
    for a, b, out in creases:
        cord(p, a, b, out)
    zc = (cell.z0 + cell.z1) * 0.5
    L = cell.z1 - cell.z0
    # Grommet rings at the ends' centres.
    for end in (-1, 1):
        zf = (cell.z0 if end < 0 else cell.z1) - end * 0.012
        c = Vector((0.0, cell.y, zf))
        n = Vector((0.0, 0.0, float(end)))
        dk.torus(p, c, n, 0.35, 0.035, "M_Cord", segs=24, rsegs=5)
        dk.torus(p, c + n * 0.01, n, 0.16, 0.025, "M_Alu", segs=20, rsegs=4)
        dk.disc_ring(p, c + n * 0.012, n, 0.0, 0.14, 0.006, "M_Gunmetal", segs=20)
        # The cell's number, on both ends, to one side of the ring ladders' line.
        for sx in (-1.0, 1.0):
            pos = Vector((sx * cell.re * 0.45, cell.y - cell.re * 0.25, zf + end * 0.005))
            up = Vector((0.0, 1.0, 0.0))
            right = up.cross(n)
            if right.cross(up).dot(n) < 0.0:
                right = -right
            dk.text(p, "%d" % (cell.i + 1), pos, right, up, 1.1, "M_Stencil", depth=0.003)
            dk.text(p, "GAS CELL", pos + Vector((0.0, 0.85, 0.0)), right, up, 0.28, "M_Stencil", depth=0.002)
    # Stencils on the flanks (seen from the side catwalks) and underneath (seen from the keel).
    for a in (0.15, math.pi - 0.15):
        stencil(p, cell, a, zc, 0.9, "%d" % (cell.i + 1))
    stencil(p, cell, -math.pi * 0.5 + 0.28, zc, 0.6, "CELL %d" % (cell.i + 1))
    stencil(p, cell, -math.pi * 0.5 - 0.28, zc, 0.6, "CELL %d" % (cell.i + 1))
    # Manoeuvring valves on the top, either side of the dorsal catwalk, cords run forward.
    for sx in (-1, 1):
        a = math.pi * 0.5 - sx * 0.32
        zv = zc + rng.uniform(-0.3, 0.3)
        c = valve(p, cell, a, zv)
        n = cell.radial(a)
        tip = c + n * 0.3
        fwd = cell.at(a, cell.z0 + 0.3, cell.r + 0.06)
        pts = [tip, tip + Vector((0.0, 0.0, -0.4)) + n * 0.05]
        for k in range(1, 9):
            t = k / 8
            zz = (tip.z - 0.4) + (fwd.z - (tip.z - 0.4)) * t
            pts.append(cell.at(a, zz, cell.r + 0.05 + 0.08 * math.sin(math.pi * t)))
        for u, v in zip(pts, pts[1:]):
            kit.Part.strut(p, u, v, 0.007, "M_Steel")
    # Relief valves underneath, either side of the keel, and the inflation sleeve.
    for sx in (-1, 1):
        valve(p, cell, -math.pi * 0.5 + sx * 0.2, zc + sx * L * 0.18, r=0.42, cage=False)
    if L > 4.0:
        sleeve(p, cell, -math.pi * 0.5 + 0.16 * (1 if cell.i % 2 else -1), zc - L * 0.3, rng)
    # A few old repair patches on the flanks and underneath.
    for _ in range(rng.randrange(2, 6)):
        a = rng.choice((rng.uniform(-0.9, 0.9), rng.uniform(math.pi - 0.9, math.pi + 0.9), rng.uniform(-2.2, -0.9)))
        patch(p, cell, a, rng.uniform(cell.z0 + 1.0, cell.z1 - 1.0), rng.uniform(0.25, 0.6), rng.uniform(0.2, 0.45), rng)
    return p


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
    for d in lay["gas_cells"]:
        cell = Cell(d)
        rng = random.Random(1000 + cell.i)
        skin, creases = build_skin(cell, rng)
        parts.append(skin)
        parts.append(build_fittings(cell, creases, lay, rng))
    objs = [kit.finish(p, coll, mats) for p in parts if len(p.bm.faces) > 0]
    print("GasCells built: %d objects, %d faces" % (len(objs), sum(len(o.data.polygons) for o in objs)))
    return coll


def export(coll):
    path = os.path.join(kit.repo_root(), "game", "assets", "models", "gas_cells.glb")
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
