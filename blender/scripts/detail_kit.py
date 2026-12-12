"""Detail modelling helpers shared by the Lift build scripts (M7 detail pass).

Everything takes Godot-space points and directions (x right, y up, -z forward) and writes into a
`build_control_car.Part` (a bmesh), converting to Blender as vertices are made, like the rest of
the kit. Solids are closed so their normals can be recalculated outward.

  lathe_axis   revolve an (r, h) profile about any axis (turned parts: bosses, bezels, horns)
  torus        a ring of round section (rims, pipe bends with `arc`)
  pipe_path    a round pipe along a polyline, with mitred joints
  rbox         a box with bevelled (rounded) edges
  hex_bolt / bolt_ring   bolt heads, singly or round a circle
  disc_ring    a flat annulus (dial chapter rings, washers)
  perf_disc    a flat ring with round lightening holes
  text         raised lettering from Blender's built-in font
  ticks        radial tick marks on a dial
"""
import math

import bmesh
import bpy
from mathutils import Matrix, Vector

import build_control_car as kit

g2b = kit.g2b


def frame(axis):
    """Two unit vectors perpendicular to axis and to each other (Godot space)."""
    a = Vector(axis).normalized()
    ref = Vector((0.0, 1.0, 0.0)) if abs(a.y) < 0.9 else Vector((1.0, 0.0, 0.0))
    u = a.cross(ref).normalized()
    v = a.cross(u).normalized()
    return a, u, v


def _ring_verts(p, centre, u, v, r, segs, phase=0.0):
    if r < 1e-7:
        return [p.bm.verts.new(g2b(centre))]
    out = []
    for i in range(segs):
        t = math.tau * i / segs + phase
        out.append(p.bm.verts.new(g2b(centre + (u * math.cos(t) + v * math.sin(t)) * r)))
    return out


def _bridge(p, ra, rb, mat, segs):
    faces = []
    for i in range(segs):
        j = (i + 1) % segs
        if len(ra) == 1 and len(rb) == 1:
            continue
        if len(ra) == 1:
            faces.append(p.face([ra[0], rb[j], rb[i]], mat))
        elif len(rb) == 1:
            faces.append(p.face([ra[i], ra[j], rb[0]], mat))
        else:
            faces.append(p.face([ra[i], ra[j], rb[j], rb[i]], mat))
    return faces


def lathe_axis(p, prof, origin, axis, mat, segs=32, closed=False, phase=0.0):
    """Revolve (r, h) points about the axis through origin: h along the axis, r out from it.
    Start and end the profile on the axis (r = 0) for a closed solid."""
    o = Vector(origin)
    a, u, v = frame(axis)
    rings = [_ring_verts(p, o + a * h, u, v, r, segs, phase) for r, h in prof]
    faces = []
    for ra, rb in zip(rings, rings[1:]):
        faces += _bridge(p, ra, rb, mat, segs)
    if closed:
        faces += _bridge(p, rings[-1], rings[0], mat, segs)
    p._solid(faces)


def torus(p, centre, axis, big_r, small_r, mat, segs=32, rsegs=10, arc=None, start=0.0, caps=True):
    """A ring of round section in the plane normal to axis. With arc (radians) it's a bend of
    that angle starting at `start` (measured from u)."""
    c = Vector(centre)
    a, u, v = frame(axis)
    full = arc is None
    sweep = math.tau if full else arc
    n = segs if full else max(2, int(segs * sweep / math.tau) + 1)
    rings = []
    for i in range(n):
        t = start + sweep * i / (segs if full else n - 1)
        radial = u * math.cos(t) + v * math.sin(t)
        ring_c = c + radial * big_r
        rings.append([p.bm.verts.new(g2b(ring_c + (radial * math.cos(s) + a * math.sin(s)) * small_r))
                      for s in (math.tau * k / rsegs for k in range(rsegs))])
    faces = []
    pairs = list(zip(rings, rings[1:]))
    if full:
        pairs.append((rings[-1], rings[0]))
    for ra, rb in pairs:
        for k in range(rsegs):
            m = (k + 1) % rsegs
            faces.append(p.face([ra[k], ra[m], rb[m], rb[k]], mat))
    if not full and caps:
        faces.append(p.face(list(reversed(rings[0])), mat))
        faces.append(p.face(rings[-1], mat))
    p._solid(faces)


def chain_link(p, centre, along, side, length, wire_r, mat, segs=14, rsegs=5):
    """One oval chain link: a stadium of round wire, `length` long outside along `along`, its
    plane spanned by along and side, width about 0.6 of its length."""
    c = Vector(centre)
    a = Vector(along).normalized()
    sd = Vector(side)
    sd = (sd - a * sd.dot(a)).normalized()
    n = a.cross(sd)
    w = (length * 0.6 - 2.0 * wire_r) * 0.5          # centreline half-width
    st = max(0.0, (length - 2.0 * wire_r) * 0.5 - w)   # half the straight
    pts = []
    half = segs // 2
    for end in (1.0, -1.0):
        for i in range(half):
            t = math.pi * i / half
            q = a * (end * st + end * w * math.sin(t)) + sd * (end * w * math.cos(t))
            tan = a * (end * w * math.cos(t)) - sd * (end * w * math.sin(t))
            pts.append((c + q, tan.normalized() if tan.length > 1e-9 else a))
    rings = []
    for q, tan in pts:
        nrm = tan.cross(n).normalized()
        rings.append([p.bm.verts.new(g2b(q + (nrm * math.cos(t) + n * math.sin(t)) * wire_r))
                      for t in (math.tau * k / rsegs for k in range(rsegs))])
    faces = []
    for i in range(len(rings)):
        ra, rb = rings[i], rings[(i + 1) % len(rings)]
        for k in range(rsegs):
            m = (k + 1) % rsegs
            faces.append(p.face([ra[k], ra[m], rb[m], rb[k]], mat))
    p._solid(faces)


def chain(p, a, b, link_len, wire_r, mat, side=None, sag=0.0, segs=12, rsegs=4):
    """A chain from a to b: interlocking oval links, each turned 90 degrees to the last, pitched at
    the link's inside length. With sag (metres) it hangs in a curve below the straight line."""
    a, b = Vector(a), Vector(b)
    pitch = link_len - 4.0 * wire_r        # the inside length: each link's end sits in the next
    L = (b - a).length
    if L < pitch:
        return
    d = (b - a).normalized()
    s0 = Vector(side) if side is not None else (Vector((1.0, 0.0, 0.0)) if abs(d.x) < 0.9 else Vector((0.0, 0.0, 1.0)))
    s0 = (s0 - d * s0.dot(d)).normalized()
    s1 = d.cross(s0)
    # Walk a parabola from a to b in steps of one pitch.
    def at(t):
        return a + (b - a) * t - Vector((0.0, 1.0, 0.0)) * (4.0 * sag * t * (1.0 - t))
    pts = [at(0.0)]
    t = 0.0
    while t < 1.0:
        lo, hi = t, 1.0
        if (at(hi) - pts[-1]).length < pitch:
            break
        for _ in range(24):
            mid = (lo + hi) * 0.5
            if (at(mid) - pts[-1]).length < pitch:
                lo = mid
            else:
                hi = mid
        t = hi
        pts.append(at(t))
    for i in range(len(pts) - 1):
        q0, q1 = pts[i], pts[i + 1]
        dd = (q1 - q0).normalized()
        sd = s0 if i % 2 == 0 else s1
        chain_link(p, (q0 + q1) * 0.5, dd, sd, link_len, wire_r, mat, segs=segs, rsegs=rsegs)


def pipe_path(p, pts, r, mat, segs=12, caps=True):
    """A round pipe through the points (Godot space), with mitred joints."""
    pts = [Vector(q) for q in pts]
    if len(pts) < 2:
        return
    rings = []
    for i, q in enumerate(pts):
        if i == 0:
            d = (pts[1] - pts[0]).normalized()
        elif i == len(pts) - 1:
            d = (pts[-1] - pts[-2]).normalized()
        else:
            d = ((pts[i] - pts[i - 1]).normalized() + (pts[i + 1] - pts[i]).normalized()).normalized()
        if i == 0:
            _, u, v = frame(d)
        else:
            # Parallel transport the previous frame, so the pipe doesn't twist.
            u = (u - d * u.dot(d)).normalized()
            v = d.cross(u).normalized()
        scale = 1.0
        if 0 < i < len(pts) - 1:
            d_in = (pts[i] - pts[i - 1]).normalized()
            cosh = max(0.3, d.dot(d_in))
            scale = 1.0 / cosh
        ring = []
        for k in range(segs):
            t = math.tau * k / segs
            off = u * math.cos(t) + v * math.sin(t)
            # Stretch across the mitre plane.
            if scale != 1.0:
                bend = (pts[i + 1] - pts[i]).normalized() - (pts[i] - pts[i - 1]).normalized()
                if bend.length > 1e-6:
                    bend.normalize()
                    off = off + bend * off.dot(bend) * (scale - 1.0)
            ring.append(p.bm.verts.new(g2b(q + off * r)))
        rings.append(ring)
    faces = []
    for ra, rb in zip(rings, rings[1:]):
        for k in range(segs):
            m = (k + 1) % segs
            faces.append(p.face([ra[k], ra[m], rb[m], rb[k]], mat))
    if caps:
        faces.append(p.face(list(reversed(rings[0])), mat))
        faces.append(p.face(rings[-1], mat))
    p._solid(faces)


def rbox(p, c, size, mat, bevel=0.005, rot=None, segments=2, puff=0.0, mid=1):
    """A box with rounded edges and corners (Godot centre, size, optional 3x3 rotation).

    Built directly as a closed grid rather than with bmesh's bevel (which breaks on soft, deep
    rounding): each point of a subdivided cube is pulled onto the rounded surface. `puff` crowns
    the local +y face like an upholstered cushion; `mid` splits the flat spans."""
    c = Vector(c)
    rot = rot or Matrix.Identity(3)
    h = [size[0] * 0.5, size[1] * 0.5, size[2] * 0.5]
    r = max(0.0, min(bevel, min(h) * 0.95))
    segs = max(1, segments) if r > 1e-5 else 0
    m = max(1, mid if puff <= 0.0 else max(mid, 4))

    def coords(hh):
        inner = hh - r
        out = [-hh]
        for k in range(segs - 1, 0, -1):
            out.append(-(inner + r * math.tan(math.pi * 0.25 * k / segs)))
        if segs:
            out.append(-inner)
        for k in range(1, m):
            out.append(-inner + 2.0 * inner * k / m)
        if segs:
            out.append(inner)
        for k in range(1, segs):
            out.append(inner + r * math.tan(math.pi * 0.25 * k / segs))
        out.append(hh)
        return out

    ax = [coords(h[0]), coords(h[1]), coords(h[2])]
    verts = {}

    def V(ix, iy, iz):
        key = (ix, iy, iz)
        vt = verts.get(key)
        if vt is None:
            q = Vector((ax[0][ix], ax[1][iy], ax[2][iz]))
            if r > 1e-5:
                inner = Vector([max(-(h[i] - r), min(h[i] - r, q[i])) for i in range(3)])
                d = q - inner
                if d.length > 1e-9:
                    q = inner + d.normalized() * r
            if puff > 0.0 and q.y > h[1] - r - 1e-6:
                fx = max(0.0, 1.0 - (q.x / h[0]) ** 2)
                fz = max(0.0, 1.0 - (q.z / h[2]) ** 2)
                q.y += puff * fx * fz
            vt = p.bm.verts.new(g2b(c + rot @ q))
            verts[key] = vt
        return vt

    n = [len(ax[0]) - 1, len(ax[1]) - 1, len(ax[2]) - 1]
    faces = []
    for axis in range(3):
        u_ax, v_ax = [(1, 2), (0, 2), (0, 1)][axis]
        for side in (0, n[axis]):
            for i in range(n[u_ax]):
                for j in range(n[v_ax]):
                    quad = []
                    for di, dj in ((0, 0), (1, 0), (1, 1), (0, 1)):
                        idx = [0, 0, 0]
                        idx[axis] = side
                        idx[u_ax] = i + di
                        idx[v_ax] = j + dj
                        quad.append(V(*idx))
                    f = p.face(quad, mat)
                    if f is not None:
                        faces.append(f)
    p._solid(faces)


def hex_bolt(p, centre, normal, r, h, mat):
    """A hex bolt head standing on a surface (centre on the surface, normal out of it)."""
    a = Vector(normal).normalized()
    lathe_axis(p, [(0.0, 0.0), (r, 0.0), (r, h * 0.8), (r * 0.8, h), (0.0, h)], centre, a, mat, segs=6,
               phase=math.pi / 6)


def dome_rivet(p, centre, normal, r, mat):
    lathe_axis(p, [(0.0, 0.0), (r, 0.0), (r * 0.85, r * 0.45), (r * 0.5, r * 0.7), (0.0, r * 0.78)],
               centre, normal, mat, segs=8)


def bolt_ring(p, centre, axis, ring_r, n, bolt_r, h, mat, phase=0.0, rivets=False):
    a, u, v = frame(axis)
    for i in range(n):
        t = math.tau * i / n + phase
        q = Vector(centre) + (u * math.cos(t) + v * math.sin(t)) * ring_r
        if rivets:
            dome_rivet(p, q, a, bolt_r, mat)
        else:
            hex_bolt(p, q, a, bolt_r, h, mat)


def disc_ring(p, centre, axis, r_in, r_out, thick, mat, segs=48):
    """A flat annulus (or disc if r_in is 0) thick along axis, front face at centre."""
    lathe_axis(p, [(max(r_in, 0.0), 0.0), (r_out, 0.0), (r_out, -thick), (max(r_in, 0.0), -thick)],
               centre, axis, mat, segs=segs, closed=r_in > 0.0)


def perf_disc(p, centre, axis, r_in, r_out, cells, thick, mat, hole_ratio=0.36, per_side=4):
    """A flat ring with a round lightening hole in each of `cells` sectors (like WheelStation's)."""
    c = Vector(centre)
    a, u, v = frame(axis)

    def P(x, y, z):
        return p.bm.verts.new(g2b(c + u * x + v * y + a * z))

    step = math.tau / cells
    r_mid = (r_in + r_out) * 0.5
    hole = hole_ratio * min(r_out - r_in, step * r_mid)
    h = thick * 0.5
    faces = []
    for cidx in range(cells):
        a0 = step * cidx
        a1 = a0 + step
        cen = Vector((math.cos(a0 + step * 0.5), math.sin(a0 + step * 0.5))) * r_mid
        outline, rim = [], []
        for i in range(per_side):
            t = a0 + (a1 - a0) * i / per_side
            outline.append(Vector((math.cos(t), math.sin(t))) * r_in)
            rim.append(True)
        for i in range(per_side):
            outline.append(Vector((math.cos(a1), math.sin(a1))) * (r_in + (r_out - r_in) * i / per_side))
            rim.append(False)
        for i in range(per_side):
            t = a1 + (a0 - a1) * i / per_side
            outline.append(Vector((math.cos(t), math.sin(t))) * r_out)
            rim.append(True)
        for i in range(per_side):
            outline.append(Vector((math.cos(a0), math.sin(a0))) * (r_out + (r_in - r_out) * i / per_side))
            rim.append(False)
        n = len(outline)
        for k in range(n):
            j = (k + 1) % n
            p0, p1 = outline[k], outline[j]
            q0 = cen + (p0 - cen).normalized() * hole
            q1 = cen + (p1 - cen).normalized() * hole
            faces.append(p.face([P(p0.x, p0.y, h), P(p1.x, p1.y, h), P(q1.x, q1.y, h), P(q0.x, q0.y, h)], mat))
            faces.append(p.face([P(q0.x, q0.y, -h), P(q1.x, q1.y, -h), P(p1.x, p1.y, -h), P(p0.x, p0.y, -h)], mat))
            faces.append(p.face([P(q0.x, q0.y, h), P(q1.x, q1.y, h), P(q1.x, q1.y, -h), P(q0.x, q0.y, -h)], mat))
            if rim[k]:
                faces.append(p.face([P(p0.x, p0.y, -h), P(p1.x, p1.y, -h), P(p1.x, p1.y, h), P(p0.x, p0.y, h)], mat))
    return faces


_FONT_TMP = "_lift_text_tmp"


def text(p, body, pos, right, up, size, mat, depth=0.0006, align="CENTER", bold=False):
    """Raised lettering: Blender's built-in font, laid in the plane of right/up at pos, facing
    right x up, `size` metres tall (cap height about 0.7 of it)."""
    cu = bpy.data.curves.new(_FONT_TMP, "FONT")
    cu.body = body
    cu.size = size
    cu.align_x = align
    cu.align_y = "CENTER"
    cu.extrude = depth * 0.5
    cu.resolution_u = 3
    ob = bpy.data.objects.new(_FONT_TMP, cu)
    bpy.context.scene.collection.objects.link(ob)
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    bpy.data.objects.remove(ob, do_unlink=True)
    bpy.data.curves.remove(cu)
    r = Vector(right).normalized()
    u = Vector(up).normalized()
    n = r.cross(u).normalized()
    o = Vector(pos) + n * depth * 0.5
    vmap = [p.bm.verts.new(g2b(o + r * vt.co.x + u * vt.co.y + n * vt.co.z)) for vt in me.vertices]
    faces = [p.face([vmap[i] for i in poly.vertices], mat) for poly in me.polygons]
    bpy.data.meshes.remove(me)
    # Remembered so a mirrored copy of the part can turn its lettering the right way round again
    # (mirror_part).
    if not hasattr(p, "labels"):
        p.labels = []
    p.labels.append((vmap, faces, g2b(o), g2b(r) - g2b(Vector())))


def mirror_part(p):
    """Mirror a part's mesh across x = 0 (port from starboard), keeping its normals outward and
    its lettering readable: each label is reflected back across its own centre line."""
    import bmesh as _bm
    for v in p.bm.verts:
        v.co.x = -v.co.x
    _bm.ops.reverse_faces(p.bm, faces=list(p.bm.faces))
    for vmap, faces, o, r in getattr(p, "labels", []):
        o2 = Vector((-o.x, o.y, o.z))
        r2 = Vector((-r.x, r.y, r.z)).normalized()
        for v in vmap:
            v.co = v.co - r2 * (2.0 * (v.co - o2).dot(r2))
        _bm.ops.reverse_faces(p.bm, faces=[f for f in faces if f is not None and f.is_valid])


def ticks(p, centre, axis, r_in, r_out, n, a0, a1, width, mat, thick=0.0006, major_every=0, major_in=None):
    """Radial tick marks on a dial face (front face at centre, facing axis), from angle a0 to a1
    measured from 'up' (v) clockwise as seen from the front."""
    for i in range(n):
        t = a0 + (a1 - a0) * i / max(n - 1, 1)
        d = dial_dir(axis, t)
        side = d.cross(Vector(axis).normalized()).normalized()
        rin = major_in if (major_every and i % major_every == 0 and major_in is not None) else r_in
        q0 = Vector(centre) + d * rin
        q1 = Vector(centre) + d * r_out
        w = width * (1.6 if (major_every and i % major_every == 0) else 1.0)
        corners = [q0 - side * w * 0.5, q1 - side * w * 0.5, q1 + side * w * 0.5, q0 + side * w * 0.5]
        ax = Vector(axis).normalized()
        bot = [p.bm.verts.new(g2b(q)) for q in corners]
        top = [p.bm.verts.new(g2b(q + ax * thick)) for q in corners]
        faces = [p.face(list(reversed(bot)), mat), p.face(top, mat)]
        for k in range(4):
            m = (k + 1) % 4
            faces.append(p.face([bot[k], bot[m], top[m], top[k]], mat))
        p._solid(faces)


def dial_dir(axis, t):
    """Unit direction on a dial facing axis at angle t from up, clockwise seen from the front."""
    ax = Vector(axis).normalized()
    up = Vector((0.0, 1.0, 0.0))
    rt = up.cross(ax).normalized()
    return up * math.cos(t) + rt * math.sin(t)


def fillet(pts, rad, n=5):
    """A polyline with its corners rounded (quadratic Bezier through each corner), for bent tube."""
    pts = [Vector(q) for q in pts]
    out = [pts[0]]
    for i in range(1, len(pts) - 1):
        a, b, c = pts[i - 1], pts[i], pts[i + 1]
        la, lc = (a - b).length, (c - b).length
        t = min(rad, la * 0.45, lc * 0.45)
        p0 = b + (a - b).normalized() * t
        p2 = b + (c - b).normalized() * t
        for k in range(n + 1):
            s = k / n
            out.append(p0 * (1 - s) ** 2 + b * 2 * s * (1 - s) + p2 * s * s)
    out.append(pts[-1])
    return out


def bent_tube(p, pts, r, mat, bend=0.06, segs=10, caps=True):
    pipe_path(p, fillet(pts, bend), r, mat, segs=segs, caps=caps)


def flange(p, centre, axis, r_in, r_out, thick, mat, bolts=6, bolt_mat="M_Steel"):
    """A pipe flange (pair of plates) centred on centre, with bolt heads both sides."""
    a = Vector(axis).normalized()
    c = Vector(centre)
    lathe_axis(p, [(r_in, -thick), (r_out, -thick), (r_out, thick), (r_in, thick)], c, a, mat, segs=max(16, bolts * 3),
               closed=True)
    br = (r_in + r_out) * 0.5 + (r_out - r_in) * 0.12
    bs = min((r_out - r_in) * 0.28, 0.012)
    bolt_ring(p, c + a * thick, a, br, bolts, bs, bs * 0.7, bolt_mat, phase=math.pi / bolts)
    bolt_ring(p, c - a * thick, -a, br, bolts, bs, bs * 0.7, bolt_mat, phase=math.pi / bolts)


def handwheel(p, centre, axis, r, mat, spokes=4, rim=None, hub_mat=None, phase=0.0):
    """A valve handwheel: rim, spokes and a boss with a nut, in the plane normal to axis."""
    a, u, v = frame(axis)
    c = Vector(centre)
    rr = rim or r * 0.12
    torus(p, c, a, r, rr, mat, segs=28, rsegs=8)
    for i in range(spokes):
        t = math.tau * i / spokes + phase
        d = u * math.cos(t) + v * math.sin(t)
        p.cyl(c + d * r * 0.18, c + d * (r - rr * 0.5), rr * 0.75, mat, segs=6)
    lathe_axis(p, [(0.0, -rr * 1.6), (r * 0.22, -rr * 1.6), (r * 0.22, rr * 1.4), (r * 0.12, rr * 2.2), (0.0, rr * 2.2)],
               c, a, hub_mat or mat, segs=16)


def valve(p, centre, pipe_axis, stem_axis, pipe_r, mat="M_Brass", wheel_mat="M_RedEnamel"):
    """A globe valve on a pipe: a body, a bonnet up the stem and a handwheel."""
    c = Vector(centre)
    pa = Vector(pipe_axis).normalized()
    sa = Vector(stem_axis).normalized()
    lathe_axis(p, [(0.0, -pipe_r * 2.6), (pipe_r * 1.25, -pipe_r * 2.6), (pipe_r * 1.25, -pipe_r * 2.0),
                   (pipe_r * 1.9, -pipe_r * 1.2), (pipe_r * 2.0, 0.0), (pipe_r * 1.9, pipe_r * 1.2),
                   (pipe_r * 1.25, pipe_r * 2.0), (pipe_r * 1.25, pipe_r * 2.6), (0.0, pipe_r * 2.6)], c, pa, mat, segs=16)
    lathe_axis(p, [(0.0, pipe_r * 1.4), (pipe_r * 1.2, pipe_r * 1.4), (pipe_r * 1.2, pipe_r * 2.4), (pipe_r * 0.8, pipe_r * 2.6),
                   (pipe_r * 0.8, pipe_r * 3.6), (pipe_r * 0.35, pipe_r * 3.7), (pipe_r * 0.35, pipe_r * 4.6), (0.0, pipe_r * 4.6)],
               c, sa, mat, segs=12)
    handwheel(p, c + sa * pipe_r * 4.4, sa, pipe_r * 2.2, wheel_mat, spokes=5, hub_mat=mat)


def dial_gauge(p, centre, normal, r, frac=0.5, case_mat="M_Brass", face_mat="M_DialFace", sweep_deg=270.0,
               numbers=True, depth=None, red=True, ink="M_Ink", needle=True, labels=None):
    """A complete round gauge (case, bezel, face, scale, needle) on a wall, face along normal.

    needle=False leaves the needle and hub off, for a dial whose needle Godot turns (a separate
    part from dial_needle). labels: the three numbers at the scale's start, middle and end
    (default 0, 5, 10). Returns the face centre, where a separate needle's pivot goes."""
    n = Vector(normal).normalized()
    c = Vector(centre)
    d = depth if depth is not None else r * 0.35
    lathe_axis(p, [(0.0, 0.0), (r * 0.92, 0.0), (r * 0.96, d * 0.2), (r * 0.96, d * 0.8), (0.0, d * 0.8)], c, n,
               case_mat, segs=32)
    lathe_axis(p, [(r * 0.84, d * 0.75), (r, d * 0.75), (r, d * 1.05), (r * 0.94, d * 1.2), (r * 0.86, d * 1.15)],
               c, n, case_mat, segs=40, closed=True)
    f = c + n * d * 0.95
    disc_ring(p, f, n, 0.0, r * 0.86, r * 0.04, face_mat, segs=32)
    sw = math.radians(sweep_deg)
    big = r > 0.05
    ticks(p, f, n, r * 0.7, r * 0.8, 21 if big else 11, -sw * 0.5, sw * 0.5, r * 0.014, ink, thick=r * 0.006,
          major_every=5 if big else 5, major_in=r * 0.62)
    if red:
        _sector(p, f, n, r * 0.71, r * 0.79, sw * 0.5 - 0.4, sw * 0.5, "M_RedEnamel", r * 0.005)
    if numbers and (big or labels):
        names = labels or ("0", "5", "10")
        for k, t in enumerate((-sw * 0.5, 0.0, sw * 0.5)):
            text(p, names[k], f + n * r * 0.006 + dial_dir(n, t) * r * 0.5, _right_of(n), Vector((0, 1, 0)), r * 0.13,
                 ink, depth=r * 0.006)
    if not needle:
        return f
    t = -sw * 0.5 + sw * frac
    dd = dial_dir(n, t)
    side = dd.cross(n).normalized()
    tip = f + n * r * 0.03 + dd * r * 0.74
    tail = f + n * r * 0.03 - dd * r * 0.18
    w = r * 0.035
    pts = [tail - side * w, tail + side * w, tip]
    bot = [p.bm.verts.new(g2b(q)) for q in pts]
    top = [p.bm.verts.new(g2b(q + n * r * 0.01)) for q in pts]
    faces = [p.face(list(reversed(bot)), ink), p.face(top, ink)]
    for k in range(3):
        m = (k + 1) % 3
        faces.append(p.face([bot[k], bot[m], top[m], top[k]], ink))
    p._solid(faces)
    lathe_axis(p, [(0.0, 0.0), (r * 0.07, 0.0), (r * 0.07, r * 0.05), (0.0, r * 0.06)], f + n * r * 0.02, n, case_mat, segs=10)
    return f


def dial_needle(p, r, ink="M_Ink", hub_mat="M_Brass"):
    """dial_gauge's needle and hub on their own, about the origin: the face is the xy plane
    (Godot axes), the needle points along +y and the pivot is the z axis. For a part Godot turns."""
    n = Vector((0.0, 0.0, 1.0))
    dd = Vector((0.0, 1.0, 0.0))
    side = Vector((1.0, 0.0, 0.0))
    tip = n * r * 0.03 + dd * r * 0.74
    tail = n * r * 0.03 - dd * r * 0.18
    w = r * 0.035
    pts = [tail - side * w, tail + side * w, tip]
    bot = [p.bm.verts.new(g2b(q)) for q in pts]
    top = [p.bm.verts.new(g2b(q + n * r * 0.01)) for q in pts]
    faces = [p.face(list(reversed(bot)), ink), p.face(top, ink)]
    for k in range(3):
        m = (k + 1) % 3
        faces.append(p.face([bot[k], bot[m], top[m], top[k]], ink))
    p._solid(faces)
    lathe_axis(p, [(0.0, 0.0), (r * 0.07, 0.0), (r * 0.07, r * 0.05), (0.0, r * 0.06)], n * r * 0.02, n, hub_mat, segs=10)


def _right_of(n):
    """Text 'right' for a face looking along n (upright text)."""
    up = Vector((0.0, 1.0, 0.0))
    r = up.cross(Vector(n).normalized())
    return r.normalized() if r.length > 1e-6 else Vector((1.0, 0.0, 0.0))


def _sector(p, centre, axis, r0, r1, t0, t1, mat, thick, segs=8):
    c = Vector(centre)
    ax = Vector(axis).normalized()
    outer = [c + dial_dir(ax, t0 + (t1 - t0) * i / segs) * r1 for i in range(segs + 1)]
    inner = [c + dial_dir(ax, t0 + (t1 - t0) * i / segs) * r0 for i in range(segs + 1)]
    faces = []
    ob = [p.bm.verts.new(g2b(q)) for q in outer]
    ib = [p.bm.verts.new(g2b(q)) for q in inner]
    ot = [p.bm.verts.new(g2b(q + ax * thick)) for q in outer]
    it = [p.bm.verts.new(g2b(q + ax * thick)) for q in inner]
    for i in range(segs):
        faces.append(p.face([ot[i], ot[i + 1], it[i + 1], it[i]], mat))
        faces.append(p.face([ib[i], ib[i + 1], ob[i + 1], ob[i]], mat))
        faces.append(p.face([ob[i], ob[i + 1], ot[i + 1], ot[i]], mat))
        faces.append(p.face([it[i], it[i + 1], ib[i + 1], ib[i]], mat))
    faces.append(p.face([ob[0], ot[0], it[0], ib[0]], mat))
    faces.append(p.face([ib[-1], it[-1], ot[-1], ob[-1]], mat))
    p._solid(faces)


def knob(p, centre, axis, r, mat="M_Bakelite", h=None, skirt_mat=None):
    """A fluted control knob with a pointer skirt."""
    h = h or r * 1.1
    a = Vector(axis).normalized()
    lathe_axis(p, [(0.0, 0.0), (r * 1.25, 0.0), (r * 1.25, h * 0.15), (r, h * 0.25), (r, h * 0.85), (r * 0.8, h),
                   (0.0, h)], centre, a, mat, segs=14)
    if skirt_mat:
        disc_ring(p, Vector(centre) + a * h * 0.16, a, r * 1.05, r * 1.3, h * 0.05, skirt_mat, segs=20)


def wire_mesh(p, origin, u, v, nu, nv, r, mat):
    """A grid of thin round wires over the rectangle origin + s*u + t*v."""
    o, u, v = Vector(origin), Vector(u), Vector(v)
    for i in range(nu + 1):
        a = o + u * (i / nu)
        p.cyl(a, a + v, r, mat, segs=4, caps=False)
    for j in range(nv + 1):
        a = o + v * (j / nv)
        p.cyl(a, a + u, r, mat, segs=4, caps=False)
