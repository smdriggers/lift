"""Build the Lift control car (bridge forward, nav/comms aft) and the chin-turret mount above it.

M7 art pass, item 1 (IMPLEMENTATION.md §5.4, zeppelin-blender-brief.md §1).

Visual only: Godot keeps the grey-box's collision, ladders and stations (IMPLEMENTATION.md §5.3),
so every walkable surface here follows ShipGreybox._build_control_car / _build_car_shell /
_build_turret_pit. The interactive parts that the stations draw themselves (helm and elevator
wheels, telegraph pedestals and dials, gas-valve and ballast panels, speaking-tube horns, the
comms board, the turret gun) are not modelled here.

Idempotent: clears the "ControlCar" collection and rebuilds it from the numbers below.

Run it
  - from Blender MCP: exec(compile(open(p).read(), p, "exec"), {"__file__": p, "__name__": "__main__"})
  - headless: blender --background --python blender/scripts/build_control_car.py -- --export
It exports to game/assets/models/control_car.glb when EXPORT is true or --export is passed.

Coordinates: geometry is written in Godot ship space (x starboard, y up, -z forward, origin on
the centreline at the keel floor amidships) and converted to Blender (x, -z, y) as vertices are
made. The glTF exporter (+Y up) maps it back, so the model drops in at identity.
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

EXPORT = "--export" in sys.argv

# --- Hull: read from the layout Godot dumps (ShipDims; `--dump-layout`), so the two can't drift --
def _load_profile():
    import json
    here = os.path.dirname(os.path.abspath(__file__))
    path = os.path.join(here, "..", "data", "ship_layout.json")
    with open(path, encoding="utf-8") as f:
        return json.load(f)["profile"]


_PROFILE = _load_profile()
LENGTH = _PROFILE["length"]
RADIUS = _PROFILE["radius"]
AXIS_Y = _PROFILE["axis_y"]
KEEL_FLOOR_OFFSET = _PROFILE["keel_floor_offset"]
CONTROL_CAR_Z = _PROFILE["control_car_z"]
_TABLE = [tuple(p) for p in _PROFILE["table"]]

# --- Mirrors of ShipGreybox (keep in step with the .gd file) -----------------------------------
CAR_HALF_WIDTH = 1.6
CAR_HALF_LENGTH = 4.5
CAR_HEIGHT = 2.4
CAR_GAP = 1.5
CAR_BELLY_DEPTH = 0.35
CAR_LOWER_RADIUS = 0.75
CAR_NOSE_LENGTH = 1.6
CAR_NOSE_TIP = 0.1
WALL = 0.1
PARTITION_OFFSET = -0.5
DOOR_HALF_WIDTH = 0.45
HATCH_HALF_WIDTH = 0.4
HATCH_X = 0.75
HATCH_Z0 = 3.3
HATCH_Z1 = 4.4
TURRET_OFFSET = -9.5
TURRET_DEPTH = 2.7
TUB_RADIUS = 1.7
TUB_WALL = 1.05

# --- Art parameters ----------------------------------------------------------------------------
SKIN = 0.05            # metal shell thickness, outward from the interior surface
UPPER_RADIUS = 0.3     # rounded roof edge (the grey-box is square there; nothing walks in it)
LOWER_SEGS = 12
UPPER_SEGS = 6
NOSE_SEGS = 12
FRAME = 0.05           # window frame section
COLLECTION = "ControlCar"
WINDOW_PITCH = 1.0     # nav/comms windows: one per metre, with metal piers between
PIER = 0.3
ARCH_SPRING = 0.78     # arch springline above the sill (f + 1.0); the band top is f + 2.0


def _profile_slope(i):
    a = _TABLE[max(i - 1, 0)]
    b = _TABLE[min(i + 1, len(_TABLE) - 1)]
    return (b[1] - a[1]) / (b[0] - a[0])


def hull_radius(z):
    """ShipDims.hull_radius: cubic Hermite through the measured LZ 127 outline."""
    u = (z + LENGTH * 0.5) / LENGTH
    if u <= 0.0 or u >= 1.0:
        return 0.0
    i = 0
    while i < len(_TABLE) - 2 and _TABLE[i + 1][0] < u:
        i += 1
    (x0, y0), (x1, y1) = _TABLE[i], _TABLE[i + 1]
    m0, m1 = _profile_slope(i), _profile_slope(i + 1)
    h = x1 - x0
    t = (u - x0) / h
    t2, t3 = t * t, t * t * t
    r = (2 * t3 - 3 * t2 + 1) * y0 + (t3 - 2 * t2 + t) * h * m0 + (-2 * t3 + 3 * t2) * y1 + (t3 - t2) * h * m1
    return RADIUS * min(max(r, 0.0), 1.0)


def keel_floor_y(z):
    return AXIS_Y - hull_radius(z) + KEEL_FLOOR_OFFSET


CZ = CONTROL_CAR_Z
F = keel_floor_y(CZ) - KEEL_FLOOR_OFFSET - CAR_GAP - WALL - CAR_HEIGHT   # car floor
ZF = CZ - CAR_HALF_LENGTH
ZR = CZ + CAR_HALF_LENGTH
ZP = CZ + PARTITION_OFFSET
GLASS_END = ZF + 2.0
HZ0 = CZ + HATCH_Z0
HZ1 = CZ + HATCH_Z1
W = CAR_HALF_WIDTH
YB = F - CAR_BELLY_DEPTH
ROOF = F + CAR_HEIGHT + WALL - SKIN   # inner face of the roof; the outside is at f + 2.5
TZ = CZ + TURRET_OFFSET
TY = keel_floor_y(TZ) - TURRET_DEPTH
HULL_Y_CAR = keel_floor_y(CZ) - KEEL_FLOOR_OFFSET


def width_scale(z):
    u = min(max((z - ZF) / CAR_NOSE_LENGTH, 0.0), 1.0)
    return CAR_NOSE_TIP + (1.0 - CAR_NOSE_TIP) * math.sqrt(1.0 - (1.0 - u) * (1.0 - u))


def profile():
    """Half cross-section (x >= 0), the interior surface, belly centre round to roof centre."""
    r = CAR_LOWER_RADIUS
    pts = [(0.0, YB), (W - r, YB)]
    for k in range(1, LOWER_SEGS + 1):
        a = -math.pi * 0.5 + math.pi * 0.5 * k / LOWER_SEGS
        pts.append((W - r + r * math.cos(a), YB + r + r * math.sin(a)))
    pts += [(W, F + 1.0), (W, F + 2.0), (W, ROOF - UPPER_RADIUS)]
    for k in range(1, UPPER_SEGS + 1):
        a = math.pi * 0.5 * k / UPPER_SEGS
        pts.append((W - UPPER_RADIUS + UPPER_RADIUS * math.cos(a), ROOF - UPPER_RADIUS + UPPER_RADIUS * math.sin(a)))
    pts += [(HATCH_X + HATCH_HALF_WIDTH, ROOF), (HATCH_X - HATCH_HALF_WIDTH, ROOF), (0.0, ROOF)]
    return pts


def shell_x_at(y):
    """Half-width of the interior surface at height y, full-width section."""
    p = profile()
    best = 0.0
    for (ax, ay), (bx, by) in zip(p, p[1:]):
        if min(ay, by) - 1e-6 <= y <= max(ay, by) + 1e-6 and abs(by - ay) > 1e-9:
            t = (y - ay) / (by - ay)
            best = max(best, ax + (bx - ax) * t)
    return best


FLOOR_HW = shell_x_at(F) - 0.005


# --- Geometry helpers (Godot space in, Blender out) --------------------------------------------
def g2b(p):
    return Vector((p[0], -p[2], p[1]))


def basis_along(d):
    z = Vector(d).normalized()
    up = Vector((0.0, 1.0, 0.0))
    ref = up if abs(z.dot(up)) < 0.95 else Vector((1.0, 0.0, 0.0))
    x = ref.cross(z).normalized()
    y = z.cross(x)
    return Matrix((x, y, z)).transposed()


class Part:
    """One exported object: a bmesh with its own material slots."""

    def __init__(self, name, weld=False):
        self.name = name
        self.bm = bmesh.new()
        self.mats = []
        self.weld = weld
        self.cache = {}

    def mi(self, mat):
        if mat not in self.mats:
            self.mats.append(mat)
        return self.mats.index(mat)

    def v(self, p):
        if self.weld:
            key = (round(p[0], 5), round(p[1], 5), round(p[2], 5))
            if key in self.cache:
                return self.cache[key]
            vert = self.bm.verts.new(g2b(p))
            self.cache[key] = vert
            return vert
        return self.bm.verts.new(g2b(p))

    def face(self, verts, mat):
        try:
            f = self.bm.faces.new(verts)
        except ValueError:
            return None
        f.material_index = self.mi(mat)
        return f

    # Closed solids: faces made, then normals recalculated outward.
    def _solid(self, faces):
        faces = [f for f in faces if f is not None]
        if faces:
            bmesh.ops.recalc_face_normals(self.bm, faces=faces)

    def box(self, c, size, mat, rot=None):
        c = Vector(c)
        rot = rot or Matrix.Identity(3)
        hx, hy, hz = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5
        corners = []
        for sx in (-1, 1):
            for sy in (-1, 1):
                for sz in (-1, 1):
                    corners.append(c + rot @ Vector((sx * hx, sy * hy, sz * hz)))
        vs = [self.bm.verts.new(g2b(p)) for p in corners]
        quads = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
        self._solid([self.face([vs[i] for i in q], mat) for q in quads])

    def strut(self, a, b, t, mat, t2=None):
        a, b = Vector(a), Vector(b)
        d = b - a
        if d.length < 1e-4:
            return
        self.box((a + b) * 0.5, (t, t2 if t2 else t, d.length), mat, basis_along(d))

    def cyl(self, a, b, r, mat, segs=12, r2=None, caps=True):
        a, b = Vector(a), Vector(b)
        d = b - a
        if d.length < 1e-5:
            return
        rot = basis_along(d)
        r2 = r if r2 is None else r2
        ra, rb = [], []
        for i in range(segs):
            t = math.tau * i / segs
            o = Vector((math.cos(t), math.sin(t), 0.0))
            ra.append(self.bm.verts.new(g2b(a + rot @ (o * r))))
            rb.append(self.bm.verts.new(g2b(b + rot @ (o * r2))))
        faces = []
        for i in range(segs):
            j = (i + 1) % segs
            faces.append(self.face([ra[i], ra[j], rb[j], rb[i]], mat))
        if caps:
            faces.append(self.face(list(reversed(ra)), mat))
            faces.append(self.face(rb, mat))
        self._solid(faces)

    def lathe(self, prof, centre, mat, segs=32, closed=False):
        """Revolve (r, y) points about a vertical axis through centre (x, z of a Godot point)."""
        cx, cz = centre
        rings = []
        for r, y in prof:
            if r < 1e-6:
                rings.append([self.bm.verts.new(g2b((cx, y, cz)))])
            else:
                rings.append([self.bm.verts.new(g2b((cx + r * math.sin(math.tau * i / segs), y,
                                                     cz + r * math.cos(math.tau * i / segs))))
                              for i in range(segs)])
        pairs = list(zip(rings, rings[1:]))
        if closed:
            pairs.append((rings[-1], rings[0]))
        faces = []
        for ra, rb in pairs:
            for i in range(segs):
                j = (i + 1) % segs
                if len(ra) == 1 and len(rb) == 1:
                    continue
                if len(ra) == 1:
                    faces.append(self.face([ra[0], rb[j], rb[i]], mat))
                elif len(rb) == 1:
                    faces.append(self.face([ra[i], ra[j], rb[0]], mat))
                else:
                    faces.append(self.face([ra[i], ra[j], rb[j], rb[i]], mat))
        self._solid(faces)

    def prism(self, pts2d, z0, z1, mat):
        """A slab from a convex (x, y) outline, between z0 and z1."""
        a = [self.bm.verts.new(g2b((x, y, z0))) for x, y in pts2d]
        b = [self.bm.verts.new(g2b((x, y, z1))) for x, y in pts2d]
        faces = [self.face(a, mat), self.face(list(reversed(b)), mat)]
        n = len(pts2d)
        for i in range(n):
            j = (i + 1) % n
            faces.append(self.face([a[i], a[j], b[j], b[i]], mat))
        self._solid(faces)

    def prism_x(self, pts_zy, x0, x1, mat):
        """A slab from a (z, y) outline, between x0 and x1."""
        a = [self.bm.verts.new(g2b((x0, y, z))) for z, y in pts_zy]
        b = [self.bm.verts.new(g2b((x1, y, z))) for z, y in pts_zy]
        faces = [self.face(a, mat), self.face(list(reversed(b)), mat)]
        n = len(pts_zy)
        for i in range(n):
            j = (i + 1) % n
            faces.append(self.face([a[i], a[j], b[j], b[i]], mat))
        self._solid(faces)

    def _fdir(self, verts, mat, want):
        """A face turned so its normal points along `want` (a Godot-space direction)."""
        f = self.face(verts, mat)
        if f is None:
            return None
        f.normal_update()
        if f.normal.dot(g2b(want)) < 0.0:
            f.normal_flip()
        return f

    def perf_web(self, a, u, v, length, height, thick, mat, ratio=0.72, segs=16):
        """A flat plate with a row of round lightening holes, like the Graf Zeppelin's
        aluminium girders. a: centre of the start edge; u: along the length; v: across it."""
        a, u, v = Vector(a), Vector(u).normalized(), Vector(v).normalized()
        n = u.cross(v)
        cells = max(1, round(length / height))
        c = length / cells
        r = min(c, height) * 0.5 * ratio
        ps = segs // 4
        hc, hh = c * 0.5, height * 0.5
        corners = [(-hc, -hh), (hc, -hh), (hc, hh), (-hc, hh)]
        rect = []
        for k in range(4):
            p0, p1 = corners[k], corners[(k + 1) % 4]
            for j in range(ps):
                t = j / ps
                rect.append((p0[0] + (p1[0] - p0[0]) * t, p0[1] + (p1[1] - p0[1]) * t))
        circ = [(r * x / math.hypot(x, y), r * y / math.hypot(x, y)) for x, y in rect]
        m = len(rect)
        for i in range(cells):
            centre = a + u * (c * (i + 0.5))

            def pt(q, side):
                return centre + u * q[0] + v * q[1] + n * (side * thick * 0.5)

            fr = [self.bm.verts.new(g2b(pt(q, 1))) for q in rect]
            fc = [self.bm.verts.new(g2b(pt(q, 1))) for q in circ]
            br = [self.bm.verts.new(g2b(pt(q, -1))) for q in rect]
            bc = [self.bm.verts.new(g2b(pt(q, -1))) for q in circ]
            for k in range(m):
                j = (k + 1) % m
                self._fdir([fr[k], fr[j], fc[j], fc[k]], mat, n)
                self._fdir([br[k], br[j], bc[j], bc[k]], mat, -n)
                mid_c = (pt(circ[k], 0) + pt(circ[j], 0)) * 0.5
                self._fdir([fc[k], fc[j], bc[j], bc[k]], mat, centre - mid_c)
                side_k = k // ps  # 0 bottom, 1 aft end, 2 top, 3 fore end
                if side_k in (0, 2) or (side_k == 1 and i == cells - 1) or (side_k == 3 and i == 0):
                    mid_r = (pt(rect[k], 0) + pt(rect[j], 0)) * 0.5
                    self._fdir([fr[k], fr[j], br[j], br[k]], mat, mid_r - centre)

    def girder(self, a, b, height, mat, up=(0.0, 1.0, 0.0), flange=0.05, web=0.006, ft=0.01, ratio=0.72):
        """A perforated I-girder from a to b: a holed web between two flanges. `up` sets which way
        the web stands (its height direction, made square to the girder)."""
        a, b = Vector(a), Vector(b)
        u = b - a
        length = u.length
        if length < 1e-3:
            return
        u.normalize()
        v = Vector(up)
        v = (v - u * v.dot(u)).normalized()
        n = u.cross(v)
        self.perf_web(a, u, v, length, height, web, mat, ratio)
        rot = Matrix((n, v, u)).transposed()
        for sgn in (-1.0, 1.0):
            self.box((a + b) * 0.5 + v * (sgn * (height + ft) * 0.5), (flange, ft, length), mat, rot)

    def plan_slab(self, stations, y0, y1, mat):
        """A slab under a plan outline: stations are (z, x_left, x_right), fore to aft."""
        top = [(self.bm.verts.new(g2b((xl, y1, z))), self.bm.verts.new(g2b((xr, y1, z)))) for z, xl, xr in stations]
        bot = [(self.bm.verts.new(g2b((xl, y0, z))), self.bm.verts.new(g2b((xr, y0, z)))) for z, xl, xr in stations]
        faces = []
        for i in range(len(stations) - 1):
            faces.append(self.face([top[i][0], top[i][1], top[i + 1][1], top[i + 1][0]], mat))
            faces.append(self.face([bot[i][0], bot[i + 1][0], bot[i + 1][1], bot[i][1]], mat))
            faces.append(self.face([top[i][0], top[i + 1][0], bot[i + 1][0], bot[i][0]], mat))
            faces.append(self.face([top[i][1], bot[i][1], bot[i + 1][1], top[i + 1][1]], mat))
        faces.append(self.face([top[0][0], bot[0][0], bot[0][1], top[0][1]], mat))
        faces.append(self.face([top[-1][0], top[-1][1], bot[-1][1], bot[-1][0]], mat))
        self._solid(faces)

    def polyline(self, pts, t, mat, joints=True):
        for a, b in zip(pts, pts[1:]):
            self.strut(a, b, t, mat)
        if joints:
            for p in pts[1:-1]:
                self.box(p, (t, t, t), mat)


# --- Materials ---------------------------------------------------------------------------------
MATS = {
    # name: (base colour, metallic, roughness, emission strength, double sided)
    "M_CarSkin": ((0.70, 0.71, 0.72), 0.75, 0.35, 0.0, False),
    "M_CarPaint": ((0.78, 0.74, 0.65), 0.0, 0.8, 0.0, False),
    "M_Brass": ((0.78, 0.6, 0.3), 0.85, 0.4, 0.0, False),
    "M_Frame": ((0.16, 0.18, 0.16), 0.5, 0.45, 0.0, False),
    "M_Alu": ((0.62, 0.63, 0.65), 0.8, 0.45, 0.0, False),
    "M_Wood": ((0.45, 0.3, 0.18), 0.0, 0.55, 0.0, False),
    "M_WoodDark": ((0.26, 0.16, 0.09), 0.0, 0.6, 0.0, False),
    "M_Carpet": ((0.38, 0.16, 0.13), 0.0, 1.0, 0.0, False),
    "M_CarpetBorder": ((0.62, 0.48, 0.22), 0.0, 1.0, 0.0, False),
    "M_FloorPlate": ((0.42, 0.43, 0.45), 0.8, 0.5, 0.0, False),
    "M_Seam": ((0.16, 0.16, 0.17), 0.6, 0.6, 0.0, False),
    "M_Steel": ((0.55, 0.57, 0.6), 0.7, 0.45, 0.0, False),
    "M_Leather": ((0.55, 0.3, 0.17), 0.0, 0.55, 0.0, False),
    "M_Canvas": ((0.85, 0.82, 0.72), 0.0, 1.0, 0.0, True),
    "M_Curtain": ((0.9, 0.88, 0.8), 0.0, 1.0, 0.0, True),
    "M_Gunmetal": ((0.18, 0.19, 0.2), 0.8, 0.4, 0.0, False),
    "M_DialFace": ((0.92, 0.9, 0.82), 0.0, 0.5, 0.0, False),
    "M_Rope": ((0.6, 0.5, 0.35), 0.0, 1.0, 0.0, False),
    "M_Paper": ((0.88, 0.84, 0.7), 0.0, 0.9, 0.0, True),
    "M_Bulb": ((1.0, 0.86, 0.62), 0.0, 0.4, 4.0, False),
    "M_Glass": ((0.75, 0.85, 0.95), 0.0, 0.05, 0.0, True),
}


def make_materials():
    out = {}
    for name, (col, metal, rough, emit, double) in MATS.items():
        m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
        m.use_nodes = True
        bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        bsdf.inputs["Base Color"].default_value = (*col, 1.0)
        bsdf.inputs["Metallic"].default_value = metal
        bsdf.inputs["Roughness"].default_value = rough
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = (*col, 1.0)
            bsdf.inputs["Emission Strength"].default_value = emit
        if name == "M_Glass":
            bsdf.inputs["Alpha"].default_value = 0.15
            for attr, val in (("surface_render_method", "BLENDED"), ("blend_method", "BLEND")):
                try:
                    setattr(m, attr, val)
                except (AttributeError, TypeError):
                    pass
        m.use_backface_culling = not double
        m.diffuse_color = (*col, 0.3 if name == "M_Glass" else 1.0)
        out[name] = m
    return out


# --- The car shell -----------------------------------------------------------------------------
def nav_windows():
    """(z_fwd, z_aft) of each nav/comms window."""
    out = []
    z = ZP
    while z + WINDOW_PITCH <= ZR + 1e-6:
        out.append((z + PIER * 0.5, z + WINDOW_PITCH - PIER * 0.5))
        z += WINDOW_PITCH
    return out


def z_stations():
    zs = [ZF + CAR_NOSE_LENGTH * (1.0 - math.cos(math.pi * 0.5 * k / NOSE_SEGS)) for k in range(NOSE_SEGS + 1)]
    extra = [GLASS_END, ZP, HZ0, HZ1, ZR]
    for a, b in nav_windows():
        extra += [a, b]
    for z in extra:
        if all(abs(z - q) > 0.01 for q in zs):
            zs.append(z)
    return sorted(zs)


def is_glass(zm, a, b):
    if abs(a[1] - YB) < 1e-6 and abs(b[1] - YB) < 1e-6:
        return False
    if abs(a[1] - ROOF) < 1e-6 and abs(b[1] - ROOF) < 1e-6:
        return zm < GLASS_END
    if zm < ZP:
        return True
    ym = (a[1] + b[1]) * 0.5
    return F + 1.0 < ym < F + 2.0 and any(w0 < zm < w1 for w0, w1 in nav_windows())


def in_hatch(side, zm, a, b):
    return (side > 0 and HZ0 < zm < HZ1 and abs(a[1] - ROOF) < 1e-6 and abs(b[1] - ROOF) < 1e-6
            and HATCH_X - HATCH_HALF_WIDTH - 1e-6 <= min(a[0], b[0]) and max(a[0], b[0]) <= HATCH_X + HATCH_HALF_WIDTH + 1e-6)


def oriented_quad(part, pts, mat, ref):
    """Add a face whose normal points away from ref (the inside of the car)."""
    centre = sum((Vector(p) for p in pts), Vector()) / len(pts)
    e1 = Vector(pts[1]) - Vector(pts[0])
    e2 = Vector(pts[-1]) - Vector(pts[0])
    n = e1.cross(e2)
    if n.length < 1e-10:
        return
    if n.dot(centre - Vector(ref)) < 0.0:
        pts = list(reversed(pts))
    part.face([part.v(p) for p in pts], mat)


def build_shell(parts):
    shell = parts["ControlCar_shell"]
    bridge_glass = parts["Bridge_glass"]
    nav_glass = parts["NavComms_glass"]
    prof = profile()
    zs = z_stations()
    for z0, z1 in zip(zs, zs[1:]):
        s0, s1 = width_scale(z0), width_scale(z1)
        zm = (z0 + z1) * 0.5
        ref = (0.0, F + 1.1, CZ)
        for side in (-1.0, 1.0):
            for a, b in zip(prof, prof[1:]):
                if in_hatch(side, zm, a, b):
                    continue
                quad = [(side * a[0] * s0, a[1], z0), (side * a[0] * s1, a[1], z1),
                        (side * b[0] * s1, b[1], z1), (side * b[0] * s0, b[1], z0)]
                if is_glass(zm, a, b):
                    oriented_quad(bridge_glass if zm < ZP else nav_glass, quad, "M_Glass", ref)
                else:
                    oriented_quad(shell, quad, "M_CarSkin", ref)
    # Nose: a flat glazed face across the tip.
    s = width_scale(ZF)
    yc = (YB + ROOF) * 0.5
    for side in (-1.0, 1.0):
        for a, b in zip(prof, prof[1:]):
            oriented_quad(bridge_glass, [(0.0, yc, ZF), (side * a[0] * s, a[1], ZF), (side * b[0] * s, b[1], ZF)],
                          "M_Glass", (0.0, yc, ZF + 1.0))
    # Aft end wall.
    for side in (-1.0, 1.0):
        for a, b in zip(prof, prof[1:]):
            oriented_quad(shell, [(0.0, F + 1.0, ZR), (side * a[0], a[1], ZR), (side * b[0], b[1], ZR)],
                          "M_CarSkin", (0.0, F + 1.0, ZR - 1.0))
    # Solidify gives the faces at the original (inner) position the offset material.
    shell.mi("M_CarPaint")


def section(z, out=0.0, y_min=None, y_max=None, skip_roof=False):
    """The profile at z as Godot points for one side (x >= 0), pushed out by `out`."""
    s = width_scale(z)
    pts = []
    for x, y in profile():
        if y_min is not None and y < y_min - 1e-6:
            continue
        if y_max is not None and y > y_max + 1e-6:
            continue
        if skip_roof and abs(y - ROOF) < 1e-6 and x < W - UPPER_RADIUS - 1e-6:
            continue
        pts.append((x * s, y, z))
    # push outward along the 2D normal of the section (approximate: away from the inner centre)
    res = []
    for x, y, zz in pts:
        d = Vector((x - 0.0, y - (F + 1.1)))
        if x > W * s - UPPER_RADIUS * s - 0.01 or y < F + 0.4:
            nx, ny = d.normalized() if d.length > 0 else (0.0, 0.0)
        else:
            nx, ny = (0.0, 1.0)
        if F + 0.4 - 1e-6 <= y <= ROOF - UPPER_RADIUS + 1e-6 and x >= W * s - 1e-6:
            nx, ny = (1.0, 0.0)
        if abs(y - ROOF) < 1e-6 and x <= (W - UPPER_RADIUS) * s + 1e-6:
            nx, ny = (0.0, 1.0)
        if abs(y - YB) < 1e-6 and x <= (W - CAR_LOWER_RADIUS) * s + 1e-6:
            nx, ny = (0.0, -1.0)
        res.append((x + nx * out, y + ny * out, zz))
    return res


def mirror(pts):
    return [(-x, y, z) for x, y, z in pts]


def build_frames(parts):
    fr = parts["ControlCar_frames"]
    t = FRAME
    o = SKIN * 0.5
    # Bridge mullions round the whole glazed section, roof ribs across the glass roof.
    # Panes about half a metre wide, as on the reference cars (the reference photos of real control cars).
    for z in (ZF + 0.2, ZF + 0.8, ZF + 1.6, ZF + 2.1, ZF + 2.6, ZF + 3.1, ZF + 3.6, ZP):
        sec = section(z, o, y_min=YB)
        sec = sec[1:]  # the belly is metal: start where the glass does
        if z > GLASS_END + 0.01:
            sec = [p for p in sec if not (abs(p[1] - ROOF - o) < 1e-3 and abs(p[0]) < (W - UPPER_RADIUS) * width_scale(z) - 0.01)]
        for pts in (sec, mirror(sec)):
            if z <= GLASS_END + 0.01:
                pts = pts + [(0.0, ROOF + o, z)]
            fr.polyline(pts, t, "M_Frame")
    # Stringers along the glazing, following the nose in plan. The bridge is glass floor to
    # ceiling (no rails across it); nav/comms has a window band between f + 1 and f + 2.
    for (px, py), start, stop in (((W - CAR_LOWER_RADIUS, YB), ZF, ZP), ((W, F + 0.4), ZF, ZP), ((W, F + 1.15), ZF, ZP),
                                  ((W, F + 1.0), ZP, ZR), ((W, F + 2.0), ZP, ZR),
                                  ((W, ROOF - UPPER_RADIUS), ZF, ZP), ((W - UPPER_RADIUS, ROOF), ZF, GLASS_END)):
        zz = [z for z in z_stations() if start - 1e-6 <= z <= stop + 1e-6]
        for side in (-1.0, 1.0):
            pts = []
            for z in zz:
                s = width_scale(z)
                nx = 0.0 if py == ROOF else (1.0 if px == W else 0.6)
                ny = 1.0 if py == ROOF else (-0.8 if py == YB else 0.0)
                pts.append((side * (px * s + nx * o), py + ny * o, z))
            fr.polyline(pts, t, "M_Frame", joints=False)
    # Roof centreline over the glass roof.
    fr.strut((0.0, ROOF + o, ZF), (0.0, ROOF + o, GLASS_END), t, "M_Frame")
    # Nose tip frame: the outline of the narrow flat tip, and its transoms.
    s = width_scale(ZF)
    out = [(x, y, ZF - o) for x, y, _ in section(ZF)]
    fr.polyline(out, t, "M_Frame")
    fr.polyline(mirror(out), t, "M_Frame")
    fr.strut((-W * s, F + 0.4, ZF - o), (W * s, F + 0.4, ZF - o), t, "M_Frame")
    fr.strut((-W * s, F + 1.15, ZF - o), (W * s, F + 1.15, ZF - o), t, "M_Frame")
    build_nav_windows(parts)
    build_plating(parts)
    # Hangers from the roof to the hull (as the grey-box), with turnbuckles.
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            top = Vector((sx * W * 0.9, ROOF + SKIN, CZ + sz * (CAR_HALF_LENGTH - 0.6)))
            bot = Vector((sx * 2.4, HULL_Y_CAR + 0.3, top.z + sz * 1.5))
            fr.cyl(top, bot, 0.04, "M_Steel", 10)
            mid = (top + bot) * 0.5
            d = (bot - top).normalized()
            fr.cyl(mid - d * 0.15, mid + d * 0.15, 0.06, "M_Steel", 10)
            fr.box(top + Vector((0, 0.03, 0)), (0.18, 0.06, 0.18), "M_Steel")


def arch_points(w0, w1, n=10):
    """Segmental arch over a nav window: (z, y) from the fore springline to the aft one."""
    spring = F + 1.0 + ARCH_SPRING
    top = F + 2.0 - 0.03
    half = (w1 - w0) * 0.5
    rise = top - spring
    r = (half * half + rise * rise) / (2.0 * rise)
    zc, yc = (w0 + w1) * 0.5, top - r
    a0 = math.atan2(spring - yc, -half)
    a1 = math.atan2(spring - yc, half)
    return [(zc + r * math.cos(a0 + (a1 - a0) * i / n), yc + r * math.sin(a0 + (a1 - a0) * i / n)) for i in range(n + 1)]


def build_nav_windows(parts):
    """Arched nav/comms windows (refs: the Graf Zeppelin car's arched cabin windows): spandrel
    plates fill the corners of each rectangular opening, framed round the arch."""
    fr = parts["ControlCar_frames"]
    sh = parts["ControlCar_trim"]
    o = SKIN * 0.5
    for w0, w1 in nav_windows():
        arch = arch_points(w0, w1)
        for side in (-1.0, 1.0):
            x0, x1 = side * (W - 0.012), side * (W + SKIN + 0.006)
            # spandrels: the corners between the arch and the top of the opening
            fwd = [(z, y) for z, y in arch if z <= (w0 + w1) * 0.5 + 1e-6]
            aft = [(z, y) for z, y in arch if z >= (w0 + w1) * 0.5 - 1e-6]
            sh.prism_x([(w0, F + 2.0)] + fwd + [((w0 + w1) * 0.5, F + 2.0)], x0, x1, "M_CarSkin")
            sh.prism_x([((w0 + w1) * 0.5, F + 2.0)] + aft + [(w1, F + 2.0)], x0, x1, "M_CarSkin")
            xo = side * (W + SKIN + 0.01)
            pts = [(xo, F + 1.0, w0)] + [(xo, y, z) for z, y in arch] + [(xo, F + 1.0, w1), (xo, F + 1.0, w0)]
            fr.polyline(pts, 0.04, "M_Frame")
            xi = side * (W - 0.015)
            fr.polyline([(xi, y, z) for z, y in arch], 0.03, "M_Wood")
            fr.box((side * (W - 0.03), F + 0.99, (w0 + w1) * 0.5), (0.07, 0.025, w1 - w0 + 0.06), "M_Wood")


def build_plating(parts):
    """Lapped aluminium strakes with rivet rows over the solid parts of the shell (refs: the
    museum car's lapped plating), and a fender along the belly."""
    tr = parts["ControlCar_trim"]
    out = SKIN + 0.004
    # strake laps: (profile height, z from, z to)
    laps = []
    for i in range(7):
        laps.append((F - 0.2 + i * 0.17, ZP, ZR))
    for y in (F + 2.12, ROOF - 0.05):
        laps.append((y, ZP, ZR))
    for y, z0, z1 in laps:
        x = shell_x_at(y)
        n = Vector((x - (W - CAR_LOWER_RADIUS), y - (YB + CAR_LOWER_RADIUS))) if y < F + 0.4 - 1e-6 else Vector((1.0, 0.0))
        if y > ROOF - UPPER_RADIUS:
            n = Vector((x - (W - UPPER_RADIUS), y - (ROOF - UPPER_RADIUS)))
        n.normalize()
        for side in (-1.0, 1.0):
            px, py = side * (x + n.x * out), y + n.y * out
            tr.box((px, py, (z0 + z1) * 0.5), (0.014, 0.03, z1 - z0), "M_CarSkin", _lap_basis(side * n.x, n.y))
            z = z0 + 0.06
            while z < z1 - 0.04:
                if not any(w0 - 0.02 < z < w1 + 0.02 for w0, w1 in nav_windows()) or y < F + 1.0 or y > F + 2.0:
                    tr.box((px + side * n.x * 0.004, py + n.y * 0.004, z), (0.012, 0.012, 0.012), "M_Steel")
                z += 0.15
    # vertical rivet lines down the piers and the aft corners
    z = ZP
    while z <= ZR + 1e-6:
        for side in (-1.0, 1.0):
            y = F + 1.05
            while y < F + 1.98:
                tr.box((side * (W + out + 0.004), y, z), (0.012, 0.012, 0.012), "M_Steel")
                y += 0.15
        z += WINDOW_PITCH
    # aft end: vertical lap joints
    for x in (-0.9, -0.3, 0.3, 0.9):
        y0, y1 = YB + 0.05, ROOF - 0.05
        if abs(x) > W - CAR_LOWER_RADIUS:
            y0 = YB + CAR_LOWER_RADIUS - math.sqrt(max(CAR_LOWER_RADIUS ** 2 - (abs(x) - (W - CAR_LOWER_RADIUS)) ** 2, 0.0)) + 0.05
        tr.box((x, (y0 + y1) * 0.5, ZR + out), (0.035, y1 - y0, 0.006), "M_CarSkin")
    # belly fender: a rubbing strake round the turn of the belly, nose to tail, and a buffer under the car
    for side in (-1.0, 1.0):
        pts = []
        for z in z_stations():
            s = width_scale(z)
            pts.append((side * (W - CAR_LOWER_RADIUS + 0.12) * s, YB - out - 0.02, z))
        tr.polyline(pts, 0.06, "M_WoodDark", joints=False)
    tr.cyl((0.0, YB - 0.2, ZP + 0.6), (0.0, YB - 0.2, ZP + 3.2), 0.17, "M_Leather", 16)
    for zz, d in ((ZP + 0.6, -0.25), (ZP + 3.2, 0.25)):
        tr.cyl((0.0, YB - 0.2, zz), (0.0, YB - 0.2, zz + d), 0.17, "M_Leather", 16, r2=0.06)
    for zz in (ZP + 1.0, ZP + 1.9, ZP + 2.8):
        for side in (-1.0, 1.0):
            tr.strut((side * 0.12, YB - 0.04, zz), (side * 0.14, YB - 0.22, zz), 0.03, "M_Steel")


def _lap_basis(nx, ny):
    """Basis whose x axis is the outward normal (nx, ny) in the cross-section."""
    x = Vector((nx, ny, 0.0)).normalized()
    z = Vector((0.0, 0.0, 1.0))
    y = z.cross(x)
    return Matrix((x, y, z)).transposed()


# --- Floors ------------------------------------------------------------------------------------
def build_floors(parts):
    fl = parts["ControlCar_floor"]
    zs = [z for z in z_stations() if z <= ZP + 1e-6]

    def hw(z):
        return FLOOR_HW * width_scale(z)

    # Bridge: varnished wood deck with plank seams, carpet runner down the middle.
    fl.plan_slab([(z, -hw(z), hw(z)) for z in zs], F - 0.06, F, "M_Wood")
    x = 0.15
    while x < FLOOR_HW - 0.03:
        for side in (-1.0, 1.0):
            xs = side * x
            z0 = ZP
            for z in [ZF + i * 0.02 for i in range(int(CAR_NOSE_LENGTH / 0.02) + 1)]:
                if hw(z) > x + 0.02:
                    z0 = z
                    break
            fl.box((xs, F + 0.001, (z0 + ZP) * 0.5), (0.008, 0.002, ZP - z0), "M_WoodDark")
        x += 0.15
    rz0 = ZF + 0.25
    fl.box((0.0, F + 0.006, (rz0 + ZP) * 0.5), (0.9, 0.012, ZP - rz0), "M_Carpet")
    for xs in (-0.38, 0.38):
        fl.box((xs, F + 0.0125, (rz0 + ZP) * 0.5), (0.03, 0.002, ZP - rz0 - 0.04), "M_CarpetBorder")
    for zz in (rz0 + 0.01, ZP - 0.01):
        fl.cyl((-0.46, F + 0.012, zz), (0.46, F + 0.012, zz), 0.008, "M_Brass", 8)

    # Nav/comms: riveted steel plates with access hatches.
    fl.box((0.0, F - 0.03, (ZP + ZR) * 0.5), (FLOOR_HW * 2.0, 0.06, ZR - ZP), "M_FloorPlate")
    seams_x = (-0.5, 0.5)
    for xs in seams_x:
        fl.box((xs, F + 0.001, (ZP + ZR) * 0.5), (0.012, 0.002, ZR - ZP), "M_Seam")
    z = ZP + 1.0
    while z < ZR - 0.1:
        fl.box((0.0, F + 0.001, z), (FLOOR_HW * 2.0, 0.002, 0.012), "M_Seam")
        z += 1.0
    # rivets either side of the seams
    for xs in seams_x:
        z = ZP + 0.06
        while z < ZR - 0.05:
            for dx in (-0.03, 0.03):
                fl.box((xs + dx, F + 0.003, z), (0.014, 0.006, 0.014), "M_Steel")
            z += 0.125
    z = ZP + 1.0
    while z < ZR - 0.1:
        x = -FLOOR_HW + 0.06
        while x < FLOOR_HW - 0.05:
            for dz in (-0.03, 0.03):
                fl.box((x, F + 0.003, z + dz), (0.014, 0.006, 0.014), "M_Steel")
            x += 0.125
        z += 1.0
    for hz in (ZP + 2.5, ZP + 3.5):
        for a, b in (((-0.3, hz - 0.3), (0.3, hz - 0.3)), ((-0.3, hz + 0.3), (0.3, hz + 0.3)),
                     ((-0.3, hz - 0.3), (-0.3, hz + 0.3)), ((0.3, hz - 0.3), (0.3, hz + 0.3))):
            fl.strut((a[0], F + 0.0015, a[1]), (b[0], F + 0.0015, b[1]), 0.012, "M_Seam", 0.003)
        fl.box((0.22, F + 0.004, hz), (0.04, 0.008, 0.1), "M_Brass")


# --- Partition, ceiling details ----------------------------------------------------------------
def build_interior(parts):
    it = parts["ControlCar_interior"]
    # Partition with a doorway, cream-painted with wood trim.
    for side in (-1.0, 1.0):
        pts = [(DOOR_HALF_WIDTH, F)]
        pts += [(x, y) for x, y in profile() if F < y < ROOF - 1e-6 and x > 0.5]
        pts += [(W - UPPER_RADIUS, ROOF), (DOOR_HALF_WIDTH, ROOF)]
        pts.insert(1, (shell_x_at(F), F))
        pts = [(side * x, y) for x, y in pts]
        if side < 0:
            pts.reverse()
        it.prism(pts, ZP - 0.04, ZP + 0.04, "M_CarPaint")
    it.box((0.0, (F + 2.0 + ROOF) * 0.5, ZP), (DOOR_HALF_WIDTH * 2.0, ROOF - F - 2.0, 0.08), "M_CarPaint")
    for zz in (ZP - 0.05, ZP + 0.05):
        for xs in (-DOOR_HALF_WIDTH - 0.03, DOOR_HALF_WIDTH + 0.03):
            it.box((xs, F + 1.0, zz), (0.06, 2.0, 0.02), "M_Wood")
        it.box((0.0, F + 2.03, zz), (DOOR_HALF_WIDTH * 2.0 + 0.12, 0.06, 0.02), "M_Wood")
        # dado rail and skirting
        for side in (-1.0, 1.0):
            x0, x1 = DOOR_HALF_WIDTH + 0.06, shell_x_at(F + 0.9) - 0.01
            it.box((side * (x0 + x1) * 0.5, F + 0.9, zz), (x1 - x0, 0.04, 0.02), "M_Wood")
            x1 = shell_x_at(F + 0.06) - 0.01
            it.box((side * (x0 + x1) * 0.5, F + 0.06, zz), (x1 - x0, 0.12, 0.02), "M_WoodDark")
    # Bridge clock over the door; a framed chart on the port panel.
    it.cyl((0.0, F + 2.22, ZP - 0.04), (0.0, F + 2.22, ZP - 0.08), 0.12, "M_Brass", 20)
    it.cyl((0.0, F + 2.22, ZP - 0.08), (0.0, F + 2.22, ZP - 0.085), 0.1, "M_DialFace", 20)
    it.box((0.0, F + 2.25, ZP - 0.09), (0.008, 0.07, 0.004), "M_Gunmetal")
    it.box((-1.0, F + 1.45, ZP - 0.05), (0.62, 0.46, 0.02), "M_WoodDark")
    it.box((-1.0, F + 1.45, ZP - 0.062), (0.54, 0.38, 0.004), "M_Paper")
    # A bunched curtain beside the doorway, bridge side.
    curtain(it, (0.62, F + 0.15, ZP - 0.08), (0.62, F + 2.0, ZP - 0.08), axis="x", length=0.22, folds=4, depth=0.05)
    it.cyl((-0.7, F + 2.06, ZP - 0.08), (0.7, F + 2.06, ZP - 0.08), 0.012, "M_Brass", 8)

    # Interior ribs over the metal parts of the walls and ceiling.
    for z in (ZF + 2.6, ZF + 3.6, ZP + 1.0, ZP + 2.0, ZP + 3.0, ZP + 4.0):
        rib = section(z, -0.02, y_min=F + 0.02)
        for side in (-1.0, 1.0):
            pts = rib if side > 0 else mirror(rib)
            segs = []
            cur = []
            for p in pts:
                in_band = F + 1.0 < p[1] < F + 2.0 and z > ZP
                in_glass = z < ZP and p[1] < ROOF - UPPER_RADIUS * 0.3
                in_hatch_zone = side > 0 and HZ0 - 0.1 < z < HZ1 + 0.1 and abs(p[1] - ROOF + 0.02) < 1e-3
                if in_band or in_glass or in_hatch_zone:
                    if len(cur) > 1:
                        segs.append(cur)
                    cur = []
                else:
                    cur.append(p)
            if side > 0 and not (HZ0 - 0.1 < z < HZ1 + 0.1):
                cur.append((0.0, ROOF - 0.02, z))
            elif side < 0:
                cur.append((0.0, ROOF - 0.02, z))
            if len(cur) > 1:
                segs.append(cur)
            for sg in segs:
                it.polyline(sg, 0.05, "M_CarPaint")

    # Lamps (Godot keeps its own OmniLights at these points).
    for lz in (ZF + 2.5, ZP + 2.0):
        it.cyl((0.0, ROOF, lz), (0.0, F + 2.22, lz), 0.012, "M_Brass", 8)
        it.cyl((0.0, F + 2.22, lz), (0.0, F + 2.1, lz), 0.05, "M_Brass", 16, r2=0.17)
        it.cyl((0.0, F + 2.14, lz), (0.0, F + 2.06, lz), 0.045, "M_Bulb", 12, r2=0.03)

    build_bridge_girders(parts)

    # Gas-valve and ballast control lines up into a manifold running aft along the starboard roof edge.
    mx, my = 1.45, F + 2.25
    it.cyl((mx, my, ZF + 1.6), (mx, my, ZP - 0.06), 0.035, "M_Brass", 10)
    for z, ytop in ((ZF + 1.95, F + 1.73), (ZF + 2.2, F + 1.73), (ZF + 2.45, F + 1.73), (ZF + 3.1, F + 1.46), (ZF + 3.5, F + 1.46)):
        it.cyl((1.47, ytop, z), (1.47, my, z), 0.012, "M_Brass", 6)
        it.cyl((1.47, my - 0.06, z), (1.47, my - 0.12, z), 0.022, "M_Brass", 8)
    # Speaking tube from the bridge horn up into the roof.
    it.cyl((-0.9, F + 2.07, ZP - 0.4), (-0.9, ROOF, ZP - 0.4), 0.025, "M_Brass", 10)

    # Helm pedestal (the wheel is drawn by the helm station) with the compass binnacle forward of it.
    hz = ZF + 0.55
    it.box((0.0, F + 0.02, hz), (0.36, 0.04, 0.36), "M_Gunmetal")
    perf_column(it, (0.0, F + 0.04, hz), F + 1.01, (1.0, 0.0, 0.0))
    it.box((0.0, F + 1.12, hz + 0.02), (0.22, 0.22, 0.26), "M_Brass")
    it.cyl((0.0, F + 1.15, hz + 0.1), (0.0, F + 1.15, ZF + 0.68), 0.035, "M_Brass", 10)
    it.cyl((0.0, F + 1.23, hz - 0.12), (0.0, F + 1.35, hz - 0.12), 0.11, "M_Brass", 16)
    it.cyl((0.0, F + 1.35, hz - 0.12), (0.0, F + 1.36, hz - 0.12), 0.095, "M_DialFace", 16)
    it.box((0.0, F + 1.37, hz - 0.12), (0.01, 0.006, 0.15), "M_Gunmetal")
    it.strut((0.0, F + 1.0, hz - 0.06), (0.0, F + 1.25, hz - 0.12), 0.03, "M_Brass")
    # Elevator wheel pedestal, port, axle out to the wheel.
    ex, ez = -1.34, ZF + 2.4
    it.box((ex, F + 0.02, ez), (0.36, 0.04, 0.36), "M_Gunmetal")
    perf_column(it, (ex, F + 0.04, ez), F + 1.01, (0.0, 0.0, 1.0))
    it.box((ex - 0.02, F + 1.12, ez), (0.26, 0.22, 0.22), "M_Brass")
    it.cyl((ex + 0.1, F + 1.15, ez), (-1.18, F + 1.15, ez), 0.035, "M_Brass", 10)
    # Altitude scale on the glass mullion beside the elevator man.
    it.box((ex - 0.02, F + 1.55, ez), (0.04, 0.5, 0.12), "M_WoodDark")
    it.box((ex + 0.0, F + 1.55, ez), (0.004, 0.44, 0.08), "M_DialFace")


def perf_column(part, base, top_y, across):
    """A pedestal as a box girder: two perforated webs facing each other, flanges at the sides.
    `across` is the webs' width direction; the holes face the other horizontal axis."""
    base = Vector(base)
    across = Vector(across).normalized()
    up = Vector((0.0, 1.0, 0.0))
    face = across.cross(up)
    h = top_y - base.y
    for sgn in (-1.0, 1.0):
        part.perf_web(base + face * (sgn * 0.07), up, across, h, 0.16, 0.006, "M_Alu")
    for sgn in (-1.0, 1.0):
        c = base + up * (h * 0.5) + across * (sgn * 0.085)
        part.box(c, (0.012, h, 0.012), "M_Alu", Matrix((across, up, face)).transposed())
        part.box(c, (0.012, h, 0.152), "M_Alu", Matrix((across, up, face)).transposed())


# The bridge's girder frame (refs: the Graf Zeppelin's control room). Every member ends on a node:
# two rings follow the glazing, the console ring (lower chord, at the sill) and the head ring
# (upper chord, where the walls turn into the roof). They're tied to the window frames at the
# frame stations, where posts carry the console ring off the floor. Diagonals only run between
# nodes on neighbouring frames; the overhead beams sit on head-ring nodes and hang from the roof
# ribs; fittings hang from or bolt to those members.
FRAME_STATIONS = [ZF + 0.2, ZF + 0.8, ZF + 1.6, ZF + 2.1, ZF + 2.6, ZF + 3.1, ZF + 3.6]
RING_INSET = 0.07
CONSOLE_Y = F + 0.91     # centre of the console ring's web (shelf on top at f + 1.0)
HEAD_Y = F + 2.1         # centre of the head ring and the overhead beams
RING_TIP_Z = ZF + 0.07


def ring_node(side, z, y):
    """Where a ring at height y crosses frame station z, on the given side."""
    if z <= RING_TIP_Z + 1e-6:
        return Vector((side * (shell_x_at(y) * width_scale(z) - RING_INSET), y, RING_TIP_Z))
    return Vector((side * (shell_x_at(y) * width_scale(z) - RING_INSET), y, z))


def ring_points(y):
    """The ring at height y: port end at the partition, forward through every frame station,
    across the nose tip, and back aft to the starboard end. Extra points smooth the nose."""
    zs = sorted(set([RING_TIP_Z, ZF + 0.4, ZF + 1.2] + FRAME_STATIONS + [ZP - 0.05]))
    port = [ring_node(-1.0, z, y) for z in reversed(zs)]
    stbd = [ring_node(1.0, z, y) for z in zs]
    return port + stbd


def build_bridge_girders(parts):
    gi = parts["ControlCar_girders"]
    up = Vector((0.0, 1.0, 0.0))
    # The two rings, and the console's shelf on top of the lower one.
    for y, depth in ((CONSOLE_Y, 0.15), (HEAD_Y, 0.12)):
        ring = ring_points(y)
        for a, b in zip(ring, ring[1:]):
            gi.girder(a, b, depth, "M_Alu", flange=0.04)
            if y == CONSOLE_Y:
                u = (b - a).normalized()
                n = u.cross(up)
                mid = (a + b) * 0.5
                inward = n if n.dot(Vector((-mid.x, 0.0, (ZF + ZP) * 0.5 - mid.z))) > 0 else -n
                gi.box(mid + inward * 0.035 + up * 0.093, (0.12, 0.012, (b - a).length + 0.01), "M_Alu",
                       Matrix((n, up, u)).transposed())
        # end plates where the rings meet the partition
        for side in (-1.0, 1.0):
            e = ring_node(side, ZP - 0.05, y)
            gi.box(e + Vector((0.0, 0.0, 0.0)), (0.1, depth + 0.06, 0.012), "M_Alu")
    # At each frame station: brackets tying both rings out to the window frame, and a post from
    # the floor up to the console ring (skipped where a station's own post already stands).
    for z in FRAME_STATIONS:
        for side in (-1.0, 1.0):
            for y in (CONSOLE_Y, HEAD_Y):
                node = ring_node(side, z, y)
                wall = Vector((side * shell_x_at(y) * width_scale(z), y, node.z))
                gi.strut(node, wall, 0.05, "M_Alu", 0.1)
            if side > 0 and abs(z - (ZF + 2.1)) < 1e-6:
                continue  # the gas-valve panel's post
            top = ring_node(side, z, CONSOLE_Y - 0.085)
            foot = Vector((side * (shell_x_at(F + 0.02) * width_scale(z) - RING_INSET), F, top.z))
            gi.girder(foot, top, 0.08, "M_Alu", up=(0.0, 0.0, 1.0), flange=0.03)
            gi.box(foot + Vector((0.0, 0.006, 0.0)), (0.1, 0.012, 0.1), "M_Alu")
    # Diagonals, each from a node on one frame to a node on the next:
    # console ring up to the head ring in the side bays (both sides),
    for side in (-1.0, 1.0):
        for z_low, z_high in ((ZF + 0.8, ZF + 1.6), (ZF + 3.6, ZF + 2.6)):
            gi.girder(ring_node(side, z_low, CONSOLE_Y + 0.085), ring_node(side, z_high, HEAD_Y - 0.07), 0.12, "M_Alu")
    # in the nose, a V rising forward from the console to the head ring by the tip,
    for side in (-1.0, 1.0):
        gi.girder(ring_node(side, ZF + 0.8, CONSOLE_Y + 0.085), ring_node(side, ZF + 0.2, HEAD_Y - 0.07), 0.12, "M_Alu", up=(1.0, 0.0, 0.0))
    # and under the console on the port side (starboard has the panels' posts there).
    gi.girder(Vector((-(shell_x_at(F + 0.02) - RING_INSET), F + 0.04, ZF + 2.6)), ring_node(-1.0, ZF + 3.6, CONSOLE_Y - 0.085), 0.1, "M_Alu")
    # Overhead beams across the bridge on head-ring nodes, hung from the roof ribs above them.
    for z in (ZF + 1.6, ZF + 2.6, ZF + 3.6):
        a, b = ring_node(-1.0, z, HEAD_Y), ring_node(1.0, z, HEAD_Y)
        gi.girder(a, b, 0.14, "M_Alu", flange=0.05)
        for p in (a, b):
            gi.box(p, (0.16, 0.2, 0.012), "M_Alu")  # gusset where the beam meets the ring
        for x in (-0.6, 0.6):
            gi.strut((x, HEAD_Y + 0.08, z), (x, ROOF, z), 0.04, "M_Alu", 0.08)
    # Repeater dials bolted to the aft face of the forward beam.
    for x in (-0.5, 0.5):
        z = ZF + 1.6 + 0.06
        gi.cyl((x, HEAD_Y, z - 0.03), (x, HEAD_Y, z + 0.03), 0.1, "M_Brass", 20)
        gi.cyl((x, HEAD_Y, z + 0.03), (x, HEAD_Y, z + 0.035), 0.085, "M_DialFace", 20)
        gi.box((x + 0.015, HEAD_Y + 0.02, z + 0.038), (0.005, 0.07, 0.003), "M_Gunmetal", _roll_basis(0.5 if x < 0 else -0.8))
    # Gas-valve pull chains, starboard in the gap between the gas-valve and ballast panels, from a
    # bar bracketed aft off the middle beam.
    cz = ZF + 2.75
    by = HEAD_Y - 0.1
    gi.strut((1.1, by, cz), (1.42, by, cz), 0.03, "M_Alu")
    for x in (1.13, 1.39):
        gi.strut((x, HEAD_Y - 0.07, ZF + 2.6), (x, by, cz), 0.025, "M_Alu")
    for i, x in enumerate((1.14, 1.22, 1.30, 1.38)):
        y_end = F + 1.35 + 0.07 * i
        y = by - 0.03
        k = 0
        while y > y_end:
            rot = Matrix.Identity(3) if k % 2 == 0 else Matrix(((0.0, 0.0, 1.0), (0.0, 1.0, 0.0), (-1.0, 0.0, 0.0)))
            gi.box((x, y, cz), (0.004, 0.032, 0.014), "M_Steel", rot)
            y -= 0.026
            k += 1
        gi.box((x, y_end - 0.02, cz), (0.09, 0.012, 0.012), "M_Wood")
    # The helm pedestal braced forward to the console ring at the nose.
    gi.girder(Vector((0.0, CONSOLE_Y, ZF + 0.46)), Vector((0.0, CONSOLE_Y, RING_TIP_Z + 0.02)), 0.1, "M_Alu", flange=0.04)


def curtain(part, a, b, axis="z", length=0.6, folds=6, depth=0.04, mat="M_Curtain"):
    """A pleated curtain hanging from a (top) to b (bottom) along `axis`, as zigzag panels."""
    a, b = Vector(a), Vector(b)
    h = abs(a.y - b.y)
    yc = (a.y + b.y) * 0.5
    n = folds * 2
    pts = []
    for i in range(n + 1):
        u = -length * 0.5 + length * i / n
        d = depth * 0.5 * (1 if i % 2 else -1)
        if axis == "z":
            pts.append(Vector((a.x + d, yc, a.z + u)))
        else:
            pts.append(Vector((a.x + u, yc, a.z + d)))
    for p, q in zip(pts, pts[1:]):
        part.box((p + q) * 0.5, (0.012, h, (q - p).length), mat, _yaw_basis(q - p))


def _yaw_basis(d):
    z = Vector((d.x, 0.0, d.z)).normalized()
    y = Vector((0.0, 1.0, 0.0))
    x = y.cross(z)
    return Matrix((x, y, z)).transposed()


# --- Nav/comms fittings --------------------------------------------------------------------------
def build_navcomms(parts):
    it = parts["ControlCar_interior"]
    # Curtain rails over the window band, curtains half drawn (where the grey-box has them).
    for side in (-1.0, 1.0):
        x = side * (W - 0.08)
        it.cyl((x, F + 2.06, ZP + 0.1), (x, F + 2.06, ZR - 0.1), 0.01, "M_Brass", 8)
        for cz in (ZP + 0.5, ZR - 1.6):
            curtain(it, (x, F + 2.03, cz), (x, F + 1.08, cz), axis="z", length=0.6, folds=6, depth=0.05)

    # Fold-down chart table, starboard, on folding legs to the wall.
    cz0, cz1 = ZP + 0.8, ZP + 2.0
    it.box((1.25, F + 0.89, (cz0 + cz1) * 0.5), (0.6, 0.03, cz1 - cz0), "M_Wood")
    it.cyl((0.95, F + 0.9, cz0), (0.95, F + 0.9, cz1), 0.012, "M_Brass", 8)
    for z in (cz0 + 0.08, cz1 - 0.08):
        it.strut((1.0, F + 0.87, z), (1.57, F + 0.3, z), 0.025, "M_Steel")
        it.box((1.58, F + 0.86, z), (0.03, 0.06, 0.08), "M_Steel")
    it.box((1.22, F + 0.906, ZP + 1.35), (0.46, 0.002, 0.62), "M_Paper", _yaw_basis(Vector((0.12, 0, 1))))
    it.box((1.1, F + 0.912, ZP + 1.55), (0.04, 0.008, 0.36), "M_WoodDark")

    # Radio operator's desk, port, with the radio rack (the comms station's board hangs on its face).
    dz0, dz1 = ZP + 0.8, ZP + 2.2
    it.box((-1.25, F + 0.76, (dz0 + dz1) * 0.5), (0.6, 0.03, dz1 - dz0), "M_Wood")
    for z in (dz0 + 0.08, dz1 - 0.08):
        it.strut((-1.0, F + 0.74, z), (-1.57, F + 0.2, z), 0.025, "M_Steel")
    rx0, rx1 = -1.575, -1.24
    ry0, ry1 = F + 0.775, F + 1.75
    it.box(((rx0 + rx1) * 0.5, (ry0 + ry1) * 0.5, (dz0 + dz1) * 0.5), (rx1 - rx0, ry1 - ry0, dz1 - dz0), "M_Gunmetal")
    for y in (F + 1.45, F + 1.0):
        it.box((rx1 + 0.003, y, (dz0 + dz1) * 0.5), (0.006, 0.01, dz1 - dz0 - 0.04), "M_Seam")
    for y, z, r in ((F + 1.62, dz0 + 0.18, 0.07), (F + 1.62, dz1 - 0.18, 0.07), (F + 1.62, (dz0 + dz1) * 0.5, 0.09),
                    (F + 1.18, dz0 + 0.18, 0.08), (F + 1.18, dz1 - 0.18, 0.08)):
        it.cyl((rx1, y, z), (rx1 + 0.025, y, z), r + 0.012, "M_Brass", 16)
        it.cyl((rx1 + 0.025, y, z), (rx1 + 0.03, y, z), r, "M_DialFace", 16)
    for y in (F + 0.88,):
        for i in range(6):
            z = dz0 + 0.2 + i * 0.2
            it.cyl((rx1, y, z), (rx1 + 0.04, y, z), 0.022, "M_WoodDark", 10)
    # Headphones on a hook at the aft end of the rack, a Morse key on the desk.
    hx, hy, hz = rx1 + 0.02, F + 1.5, dz1 + 0.04
    it.box((hx, hy + 0.12, hz), (0.03, 0.03, 0.03), "M_Brass")
    for dx in (-0.08, 0.08):
        it.cyl((hx + dx, hy - 0.04, hz), (hx + dx, hy - 0.04, hz + 0.035), 0.045, "M_Leather", 12)
    it.polyline([(hx - 0.08, hy - 0.02, hz + 0.02), (hx - 0.06, hy + 0.08, hz + 0.02), (hx, hy + 0.11, hz + 0.02),
                 (hx + 0.06, hy + 0.08, hz + 0.02), (hx + 0.08, hy - 0.02, hz + 0.02)], 0.012, "M_Gunmetal")
    it.box((-1.05, F + 0.79, dz0 + 0.25), (0.08, 0.025, 0.14), "M_WoodDark")
    it.box((-1.05, F + 0.81, dz0 + 0.25), (0.02, 0.02, 0.1), "M_Brass")

    # Leather seats on tubular steel frames (where the grey-box seats are).
    sz = ZP + 1.5
    for sx in (-0.75, 0.75):
        it.box((sx, F + 0.45, sz), (0.45, 0.08, 0.45), "M_Leather")
        it.box((sx, F + 0.76, sz + 0.25), (0.45, 0.55, 0.08), "M_Leather")
        for dx in (-0.2, 0.2):
            for dz in (-0.18, 0.18):
                it.cyl((sx + dx, F, sz + dz), (sx + dx, F + 0.41, sz + dz), 0.014, "M_Steel", 8)
            it.cyl((sx + dx, F + 0.41, sz + 0.3), (sx + dx, F + 1.04, sz + 0.3), 0.014, "M_Steel", 8)
            it.cyl((sx + dx * 1.15, F + 0.66, sz + 0.3), (sx + dx * 1.15, F + 0.66, sz - 0.2), 0.014, "M_Steel", 8)
            it.cyl((sx + dx * 1.15, F + 0.66, sz - 0.2), (sx + dx * 1.15, F + 0.41, sz - 0.2), 0.014, "M_Steel", 8)
        it.cyl((sx - 0.2, F + 0.41, sz - 0.2), (sx + 0.2, F + 0.41, sz - 0.2), 0.014, "M_Steel", 8)
        it.cyl((sx - 0.2, F + 1.04, sz + 0.3), (sx + 0.2, F + 1.04, sz + 0.3), 0.014, "M_Steel", 8)

    # Canvas bunk slung overhead, port, laced to a tube frame.
    bx0, bx1 = -1.5, -0.8
    bz0, bz1 = ZR - 2.95, ZR - 1.05
    by = F + 2.05
    frame = [(bx0, by, bz0), (bx1, by, bz0), (bx1, by, bz1), (bx0, by, bz1), (bx0, by, bz0)]
    it.polyline(frame, 0.03, "M_Steel")
    nx, nz = 4, 9
    grid = []
    for i in range(nx + 1):
        row = []
        for j in range(nz + 1):
            u, v = i / nx, j / nz
            sag = 0.07 * math.sin(math.pi * u) * math.sin(math.pi * v) + 0.01
            row.append(it.v((bx0 + 0.07 + (bx1 - bx0 - 0.14) * u, by - sag, bz0 + 0.08 + (bz1 - bz0 - 0.16) * v)))
        grid.append(row)
    for i in range(nx):
        for j in range(nz):
            it.face([grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]], "M_Canvas")
    z = bz0 + 0.12
    k = 0
    while z < bz1 - 0.08:
        for xa, xb in ((bx0, bx0 + 0.07), (bx1, bx1 - 0.07)):
            it.strut((xa, by, z), (xb, by - 0.01, z + (0.05 if k % 2 else -0.05)), 0.008, "M_Rope")
        z += 0.1
        k += 1
    for x in (bx0 + 0.02, bx1 - 0.02):
        for zz in (bz0 + 0.02, bz1 - 0.02):
            it.strut((x, by, zz), (x * 0.95, ROOF, zz), 0.012, "M_Rope")

    # Overhead tank, starboard, with straps, and pipes and valves along the ceiling.
    tx, ty = 1.25, F + 2.15
    tz0, tz1 = ZP + 0.95, ZP + 3.45
    it.cyl((tx, ty, tz0 + 0.1), (tx, ty, tz1 - 0.1), 0.18, "M_Steel", 20)
    it.cyl((tx, ty, tz0 + 0.1), (tx, ty, tz0), 0.18, "M_Steel", 20, r2=0.09)
    it.cyl((tx, ty, tz1 - 0.1), (tx, ty, tz1), 0.18, "M_Steel", 20, r2=0.09)
    for z in (tz0 + 0.45, tz1 - 0.45):
        it.cyl((tx, ty, z - 0.025), (tx, ty, z + 0.025), 0.19, "M_Gunmetal", 20)
        for dx in (-0.17, 0.17):
            it.strut((tx + dx, ty + 0.05, z), (tx + dx * 0.8, ROOF, z), 0.03, "M_Gunmetal", 0.05)
    it.cyl((tx, ty, tz1), (tx, ty, tz1 + 0.15), 0.025, "M_Brass", 8)
    it.cyl((tx - 0.06, ty, tz1 + 0.12), (tx + 0.06, ty, tz1 + 0.12), 0.05, "M_Brass", 12)
    for px, py, r in ((-0.35, F + 2.36, 0.028), (-0.46, F + 2.37, 0.02), (0.12, F + 2.36, 0.032)):
        it.cyl((px, py, ZP + 0.05), (px, py, ZR - 0.05), r, "M_Steel", 10)
        z = ZP + 0.5
        while z < ZR:
            it.strut((px, py, z), (px, ROOF, z), 0.02, "M_Gunmetal")
            z += 1.0
    for px, z in ((-0.35, ZP + 1.6), (0.12, ZP + 3.1)):
        it.cyl((px, F + 2.33, z), (px, F + 2.24, z), 0.012, "M_Brass", 6)
        it.cyl((px, F + 2.24, z), (px, F + 2.22, z), 0.07, "M_Brass", 12)

    # Gauge panel on the aft wall, port.
    gz = ZR - 0.03
    it.box((-0.8, F + 1.5, gz), (0.9, 0.6, 0.03), "M_WoodDark")
    for i, (gx, gy) in enumerate(((-1.1, F + 1.62), (-0.8, F + 1.62), (-0.5, F + 1.62), (-1.1, F + 1.36), (-0.8, F + 1.36), (-0.5, F + 1.36))):
        r = 0.09 if i < 3 else 0.075
        it.cyl((gx, gy, gz - 0.015), (gx, gy, gz - 0.04), r + 0.012, "M_Brass", 16)
        it.cyl((gx, gy, gz - 0.04), (gx, gy, gz - 0.044), r, "M_DialFace", 16)
        it.box((gx + 0.02, gy + 0.02, gz - 0.047), (0.006, r * 0.9, 0.003), "M_Gunmetal", _roll_basis(0.6 - i * 0.4))

    # Carrier-pigeon crate.
    cx, cy, cz = -1.2, F + 0.2, ZR - 0.7
    sx, sy, sz = 0.5, 0.4, 0.6
    for ex in (-1, 1):
        for ey in (-1, 1):
            it.box((cx + ex * (sx * 0.5 - 0.015), cy, cz + ey * (sz * 0.5 - 0.015)), (0.03, sy, 0.03), "M_Wood")
            it.box((cx + ex * (sx * 0.5 - 0.015), cy + ey * (sy * 0.5 - 0.015), cz), (0.03, 0.03, sz), "M_Wood")
            it.box((cx, cy + ey * (sy * 0.5 - 0.015), cz + ex * (sz * 0.5 - 0.015)), (sx, 0.03, 0.03), "M_Wood")
    it.box((cx, cy + sy * 0.5 - 0.01, cz), (sx - 0.04, 0.012, sz - 0.04), "M_Wood")
    it.box((cx, cy - sy * 0.5 + 0.01, cz), (sx - 0.04, 0.012, sz - 0.04), "M_Wood")
    it.box((cx - sx * 0.5 + 0.01, cy, cz), (0.012, sy - 0.04, sz - 0.04), "M_Wood")
    fx = cx + sx * 0.5 - 0.01
    for i in range(1, 9):
        z = cz - sz * 0.5 + sz * i / 9
        it.box((fx, cy, z), (0.004, sy - 0.04, 0.004), "M_Gunmetal")
    for i in range(1, 6):
        y = cy - sy * 0.5 + sy * i / 6
        it.box((fx, y, cz), (0.004, 0.004, sz - 0.04), "M_Gunmetal")
    for side in (-1, 1):
        it.box((cx + side * 0.1, cy, cz - sz * 0.5 + 0.01), (0.012, sy - 0.04, 0.012), "M_Wood")


def _roll_basis(a):
    c, s = math.cos(a), math.sin(a)
    return Matrix(((c, -s, 0.0), (s, c, 0.0), (0.0, 0.0, 1.0)))


# --- Hatch shaft and ladder up to the keel -------------------------------------------------------
def ladder(part, x, z, y0, y1):
    for side in (-1.0, 1.0):
        part.cyl((x + side * 0.22, y0, z), (x + side * 0.22, y1, z), 0.025, "M_Steel", 10)
        part.cyl((x + side * 0.22, y1, z), (x + side * 0.22, y1 + 0.03, z), 0.032, "M_Brass", 10)
    y = y0 + 0.3
    while y < y1 - 0.3:
        part.cyl((x - 0.22, y, z), (x + 0.22, y, z), 0.017, "M_Steel", 8)
        y += 0.3


def build_shaft(parts):
    sh = parts["ControlCar_shaft"]
    hw = HATCH_HALF_WIDTH
    hx = HATCH_X
    keel_lo = min(keel_floor_y(HZ0), keel_floor_y(HZ1))
    keel_hi = max(keel_floor_y(HZ0), keel_floor_y(HZ1))
    y_bot = ROOF
    y_top = keel_lo - 0.06
    ym, h = (y_top + y_bot) * 0.5, y_top - y_bot
    for side in (-1.0, 1.0):
        sh.box((hx + side * (hw + 0.04), ym, (HZ0 + HZ1) * 0.5), (0.08, h, HZ1 - HZ0 + 0.16), "M_CarSkin")
    sh.box((hx, ym, HZ0 - 0.04), (2.0 * hw, h, 0.08), "M_CarSkin")
    sh.box((hx, ym, HZ1 + 0.04), (2.0 * hw, h, 0.08), "M_CarSkin")
    # riveted bands round the trunk between the car roof and the hull
    for y in (ROOF + SKIN + 0.25, ROOF + SKIN + 0.8, HULL_Y_CAR - 0.1):
        if y < y_top - 0.05:
            sh.box((hx, y, (HZ0 + HZ1) * 0.5), (2.0 * hw + 0.2, 0.05, HZ1 - HZ0 + 0.2), "M_Steel")
    # hatch coaming in the ceiling, lid swung open against the forward shaft wall
    for (a, b) in (((hx - hw, HZ0), (hx + hw, HZ0)), ((hx - hw, HZ1), (hx + hw, HZ1)), ((hx - hw, HZ0), (hx - hw, HZ1)), ((hx + hw, HZ0), (hx + hw, HZ1))):
        sh.strut((a[0], ROOF - 0.03, a[1]), (b[0], ROOF - 0.03, b[1]), 0.06, "M_Brass")
    sh.box((hx, ROOF + SKIN + 0.45, HZ0 + 0.03), (2.0 * hw - 0.06, 0.8, 0.03), "M_Steel")
    ladder(sh, hx, HZ1 - 0.08, F, keel_hi + 1.0)


# --- Chin turret mount ---------------------------------------------------------------------------
def build_turret(parts):
    tu = parts["ChinTurret_mount"]
    zc = TZ + 0.2
    keel_y = keel_floor_y(TZ)
    hull_y = keel_y - KEEL_FLOOR_OFFSET
    r_in = TUB_RADIUS - 0.04
    r_out = TUB_RADIUS + 0.04
    prof = [(0.0, TY - 0.62), (0.6, TY - 0.6), (1.1, TY - 0.5), (1.45, TY - 0.33), (r_out - 0.02, TY - 0.12), (r_out, TY + 0.02),
            (r_out, TY + TUB_WALL - 0.04), (r_out + 0.05, TY + TUB_WALL), (r_out + 0.02, TY + TUB_WALL + 0.05),
            (r_in, TY + TUB_WALL + 0.03), (r_in, TY - 0.01), (0.0, TY - 0.01)]
    tu.lathe(prof, (0.0, zc), "M_CarSkin", 36)
    tu.cyl((0.0, TY - 0.01, zc), (0.0, TY, zc), r_in - 0.005, "M_FloorPlate", 36)
    # floor plate seams and a mounting ring for the gun's pintle
    for ang in range(0, 180, 45):
        a = math.radians(ang)
        d = Vector((math.sin(a), 0.0, math.cos(a))) * (r_in - 0.02)
        c = Vector((0.0, TY + 0.001, zc))
        tu.strut(c - d, c + d, 0.012, "M_Seam", 0.002)
    tu.cyl((0.0, TY, TZ - 0.5), (0.0, TY + 0.03, TZ - 0.5), 0.32, "M_Gunmetal", 24)
    for i in range(8):
        a = math.tau * i / 8
        tu.cyl((math.sin(a) * 0.26, TY + 0.03, TZ - 0.5 + math.cos(a) * 0.26), (math.sin(a) * 0.26, TY + 0.05, TZ - 0.5 + math.cos(a) * 0.26), 0.02, "M_Steel", 6)
    # riveted bands round the outside
    for y in (TY + 0.35, TY + 0.75):
        tu.lathe([(r_out, y - 0.025), (r_out + 0.015, y - 0.025), (r_out + 0.015, y + 0.025), (r_out, y + 0.025)], (0.0, zc), "M_Steel", 36, closed=True)
    # hangers from the rim up to the hull (as the grey-box), braced to each other
    tops = []
    for a in (math.pi * 0.25, math.pi * 0.75, math.pi * 1.25, math.pi * 1.75):
        rim = Vector((math.sin(a) * TUB_RADIUS, TY + TUB_WALL, zc + math.cos(a) * TUB_RADIUS))
        top = Vector((math.sin(a) * 1.0, hull_y + 0.3, zc + math.cos(a) * 1.0))
        tu.cyl(rim, top, 0.045, "M_Steel", 10)
        tu.box(rim + Vector((0, 0.04, 0)), (0.14, 0.08, 0.14), "M_Steel")
        tops.append(top)
    for a, b in zip(tops, tops[1:] + tops[:1]):
        tu.cyl(a + Vector((0, -0.25, 0)), b + Vector((0, -0.25, 0)), 0.03, "M_Steel", 8)
    # short shaft through the hull bottom and the ladder down from the keel
    hz0, hz1 = TZ + 0.5, TZ + 1.5
    hw, hx = HATCH_HALF_WIDTH, HATCH_X
    y_top = min(keel_floor_y(hz0), keel_floor_y(hz1)) - 0.06
    ym, h = (y_top + hull_y) * 0.5, max(y_top - hull_y, 0.1)
    for side in (-1.0, 1.0):
        tu.box((hx + side * (hw + 0.04), ym, (hz0 + hz1) * 0.5), (0.08, h, hz1 - hz0 + 0.16), "M_CarSkin")
    tu.box((hx, ym, hz0 - 0.04), (2.0 * hw, h, 0.08), "M_CarSkin")
    tu.box((hx, ym, hz1 + 0.04), (2.0 * hw, h, 0.08), "M_CarSkin")
    ladder(tu, hx, hz1 - 0.08, TY, max(keel_floor_y(hz0), keel_floor_y(hz1)) + 1.0)


# --- Marker empties (IMPLEMENTATION.md §5.2; nothing reads them yet) ----------------------------
def markers(coll):
    marks = {
        "STATION_helm_0": (0.0, F, ZF + 0.75),
        "STATION_elevator_0": (-1.12, F, ZF + 2.4),
        "STATION_gasvalve_0": (1.32, F, ZF + 2.2),
        "STATION_ballast_0": (1.32, F, ZF + 3.3),
        "STATION_telegraph_port": (-1.1, F, ZF + 1.0),
        "STATION_telegraph_stbd": (1.1, F, ZF + 1.0),
        "STATION_tube_bridge": (-0.9, F, ZP - 0.4),
        "STATION_comms_0": (-0.95, F, ZP + 1.5),
        "STATION_turret_chin": (0.0, TY, TZ - 0.5),
        "LADDER_car": (HATCH_X, F, HZ1 - 0.08),
        "LADDER_chin": (HATCH_X, TY, TZ + 1.5 - 0.08),
    }
    for name, p in marks.items():
        e = bpy.data.objects.new(name, None)
        e.empty_display_type = "ARROWS"
        e.empty_display_size = 0.3
        e.location = g2b(p)
        coll.objects.link(e)


# --- Build -----------------------------------------------------------------------------------------
PART_NAMES = [("ControlCar_shell", True), ("Bridge_glass", True), ("NavComms_glass", True), ("ControlCar_frames", False),
              ("ControlCar_trim", False), ("ControlCar_girders", False),
              ("ControlCar_floor", False), ("ControlCar_interior", False), ("ControlCar_shaft", False),
              ("ChinTurret_mount", False)]


def clear_collection():
    coll = bpy.data.collections.get(COLLECTION)
    if coll is None:
        coll = bpy.data.collections.new(COLLECTION)
        bpy.context.scene.collection.children.link(coll)
    for ob in list(coll.objects):
        data = ob.data
        bpy.data.objects.remove(ob, do_unlink=True)
        if data is not None and data.users == 0 and isinstance(data, bpy.types.Mesh):
            bpy.data.meshes.remove(data)
    return coll


def finish(part, coll, mats):
    me = bpy.data.meshes.new(part.name)
    part.bm.to_mesh(me)
    part.bm.free()
    for m in part.mats:
        me.materials.append(mats[m])
    for p in me.polygons:
        p.use_smooth = True
    try:
        me.set_sharp_from_angle(angle=math.radians(35.0))
    except (AttributeError, TypeError):
        pass
    ob = bpy.data.objects.new(part.name, me)
    coll.objects.link(ob)
    return ob


def build():
    mats = make_materials()
    coll = clear_collection()
    parts = {n: Part(n, weld) for n, weld in PART_NAMES}
    build_shell(parts)
    build_frames(parts)
    build_floors(parts)
    build_interior(parts)
    build_navcomms(parts)
    build_shaft(parts)
    build_turret(parts)
    objs = {n: finish(p, coll, mats) for n, p in parts.items()}
    # The shell is the interior surface: thicken it outward. Blender's solidify puts the material
    # offset on the faces left at the original position, so the inside comes out M_CarPaint.
    sol = objs["ControlCar_shell"].modifiers.new("Skin", "SOLIDIFY")
    sol.thickness = SKIN
    sol.offset = 1.0
    sol.use_rim = True
    sol.material_offset = 1
    sol.material_offset_rim = 1
    markers(coll)
    print("ControlCar built: floor y %.3f, car z %.2f..%.2f, turret floor y %.3f" % (F, ZF, ZR, TY))
    return coll


def repo_root():
    if "__file__" in globals():
        return os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
    return os.environ.get("LIFT_REPO", os.getcwd())


def export(coll):
    path = os.path.join(repo_root(), "game", "assets", "models", "control_car.glb")
    os.makedirs(os.path.dirname(path), exist_ok=True)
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
