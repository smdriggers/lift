"""Girder kit: the ship's one girder style (art-polish-list.md item 1, refs/girder-section-photo.png).

Every structural member is a rolled aluminium beam: a thin web with a single line of large
weight-reduction holes, and two flanges whose edges are curled back into lips (a lipped channel).
Its ends are left solid, where riveted aluminium knees join it to the next member.

  beam(p, a, b, depth, up, ...)  one member from a to b, `depth` deep along `up`
  knee(p, corner, d1, d2, ...)   a riveted triangular knee in the plane of d1 and d2
  splice(p, c, n, along, ...)    a riveted splice plate across a straight joint

Godot axes (x right, y up, z aft), like the rest of the kit. Hull-scale members use few faces:
the frame alone is about 3.5 km of girder, so holes are octagons and the beam is boxes and quads.
"""
import math

from mathutils import Matrix, Vector

import build_control_car as kit
import detail_kit as dk

ALU = "M_KeelAlu"
HOLE_SEGS = 8


def _frame(a, b, up):
    a, b = Vector(a), Vector(b)
    d = b - a
    L = d.length
    if L < 1e-4:
        return None
    u = d / L
    v = Vector(up)
    v = (v - u * v.dot(u))
    if v.length < 1e-6:
        v = Vector((0.0, 1.0, 0.0)) if abs(u.y) < 0.9 else Vector((1.0, 0.0, 0.0))
        v = v - u * v.dot(u)
    v.normalize()
    n = u.cross(v)
    return a, u, v, n, L


def _cell_outline(hc, h, r, segs):
    """A web cell's hole (a `segs`-gon of radius r) and its outer rectangle (half sizes hc, h),
    as matching point rings: the rectangle's points are the hole's angles laid on a unit square
    and stretched to the cell, with the point nearest each corner moved onto it, so every
    quad between the rings is convex however long and shallow the cell is."""
    circ, sq = [], []
    for k in range(segs):
        ang = math.tau * k / segs
        cx, cy = math.cos(ang), math.sin(ang)
        circ.append((r * cx, r * cy))
        m = max(abs(cx), abs(cy))
        sq.append([cx / m, cy / m])
    for qx, qy in ((1.0, 1.0), (-1.0, 1.0), (-1.0, -1.0), (1.0, -1.0)):
        best = min(range(segs), key=lambda i: (sq[i][0] - qx) ** 2 + (sq[i][1] - qy) ** 2)
        sq[best] = [qx, qy]
    rect = [(x * hc, y * h) for x, y in sq]
    return circ, rect


def _web(p, a, u, v, n, L, h, t, pitch, ratio, mat, x0, x1, segs=HOLE_SEGS):
    """The perforated web between x0 and x1 along the member: cells of `pitch`, each with one
    round hole of `segs` sides; the web plane is (u, v), `t` thick."""
    span = x1 - x0
    cells = max(1, round(span / pitch))
    c = span / cells
    r = min(c, 2.0 * h) * 0.5 * ratio
    hc = c * 0.5
    circ, rect = _cell_outline(hc, h, r, segs)
    m = segs
    for i in range(cells):
        centre = a + u * (x0 + c * (i + 0.5))

        def pt(q, side):
            return centre + u * q[0] + v * q[1] + n * (side * t * 0.5)

        fr = [p.bm.verts.new(kit.g2b(pt(q, 1))) for q in rect]
        fc = [p.bm.verts.new(kit.g2b(pt(q, 1))) for q in circ]
        br = [p.bm.verts.new(kit.g2b(pt(q, -1))) for q in rect]
        bc = [p.bm.verts.new(kit.g2b(pt(q, -1))) for q in circ]
        for k in range(m):
            j = (k + 1) % m
            p._fdir([fr[k], fr[j], fc[j], fc[k]], mat, n)
            p._fdir([br[k], br[j], bc[j], bc[k]], mat, -n)
            mid_c = (pt(circ[k], 0) + pt(circ[j], 0)) * 0.5
            p._fdir([fc[k], fc[j], bc[j], bc[k]], mat, centre - mid_c)
            # Outer edges along the flanges only (the cells butt end to end).
            if abs(abs(rect[k][1]) - h) < 1e-7 and abs(abs(rect[j][1]) - h) < 1e-7 and rect[k][1] * rect[j][1] > 0:
                mid_r = (pt(rect[k], 0) + pt(rect[j], 0)) * 0.5
                p._fdir([fr[k], fr[j], br[j], br[k]], mat, mid_r - centre)


def beam(p, a, b, depth, up, mat=ALU, flange=None, t=0.004, lip=None, end=None, pitch=None, ratio=0.66,
         holes=True):
    """One rolled member from a to b: a web `depth` deep along `up` with a line of large holes,
    lipped flanges `flange` wide on one side of it, solid ends `end` long for the knees.
    The section is centred on the a-b line."""
    f = _frame(a, b, up)
    if f is None:
        return
    a, u, v, n, L = f
    h = depth * 0.5
    fl = flange if flange is not None else max(0.025, depth * 0.3)
    lp = lip if lip is not None else fl * 0.35
    e = end if end is not None else min(depth * 0.75, L * 0.25)
    pc = pitch if pitch is not None else max(depth * 1.6, 0.26)
    rot = Matrix((n, v, u)).transposed()
    wn = -fl * 0.5 + t * 0.5        # web on the back of the channel
    aw = a + n * wn
    # Web: solid ends, perforated between (or solid all through on short members).
    if holes and L - 2.0 * e > pc * 0.8:
        for x0, x1 in ((0.0, e), (L - e, L)):
            p.box(aw + u * ((x0 + x1) * 0.5), (t, depth - 2.0 * t, x1 - x0), mat, rot)
        _web(p, aw, u, v, n, L, h - t, t, pc, ratio, mat, e, L - e, segs=10 if depth < 0.17 else HOLE_SEGS)
    else:
        p.box(aw + u * (L * 0.5), (t, depth - 2.0 * t, L), mat, rot)
    # Flanges and their curled lips.
    for s in (1.0, -1.0):
        p.box(a + u * (L * 0.5) + v * (s * (h - t * 0.5)), (fl, t, L), mat, rot)
        p.box(a + u * (L * 0.5) + v * (s * (h - lp * 0.5)) + n * (fl * 0.5 - t * 0.5), (t, lp, L), mat, rot)


def knee(p, corner, d1, d2, s1=0.2, s2=None, mat=ALU, t=0.004, offset=0.0, rivets=3, rivet_mat=None, both=False):
    """A riveted triangular knee plate at `corner`, its legs along d1 and d2 (s1, s2 long), lying
    in their plane and `offset` out of it along d1 x d2. The hypotenuse is cut back in a shallow
    curve, as rolled knees were."""
    c = Vector(corner)
    d1 = Vector(d1).normalized()
    d2 = Vector(d2)
    d2 = (d2 - d1 * d2.dot(d1))
    if d2.length < 1e-6:
        return
    d2.normalize()
    s2 = s1 if s2 is None else s2
    nn = d1.cross(d2).normalized()
    c = c + nn * offset
    pts = [Vector((0.0, 0.0))]
    pts.append(Vector((s1, 0.0)))
    pts.append(Vector((s1, s2 * 0.18)))
    # Concave hypotenuse from (s1, 0.18 s2) round to (0.18 s1, s2).
    for k in range(1, 4):
        f = k / 4
        q = Vector((s1 * (1.0 - f) + s1 * 0.18 * f, s2 * 0.18 * (1.0 - f) + s2 * f))
        q -= Vector((s1, s2)).normalized() * (0.08 * min(s1, s2) * math.sin(math.pi * f))
        pts.append(q)
    pts.append(Vector((s1 * 0.18, s2)))
    pts.append(Vector((0.0, s2)))
    top = [p.bm.verts.new(kit.g2b(c + d1 * q.x + d2 * q.y + nn * (t * 0.5))) for q in pts]
    bot = [p.bm.verts.new(kit.g2b(c + d1 * q.x + d2 * q.y - nn * (t * 0.5))) for q in pts]
    faces = [p.face(top, mat), p.face(list(reversed(bot)), mat)]
    m = len(pts)
    for k in range(m):
        j = (k + 1) % m
        faces.append(p.face([top[k], bot[k], bot[j], top[j]], mat))
    p._solid(faces)
    rm = rivet_mat or mat
    rr = max(0.004, min(s1, s2) * 0.028)
    for k in range(rivets):
        f = (k + 0.7) / (rivets + 0.4)
        for along, across, s in ((d1, d2, s1), (d2, d1, s2)):
            q = c + along * (s * f) + across * (min(s1, s2) * 0.07)
            for sg in ((1.0, -1.0) if both else (1.0,)):
                rivet(p, q + nn * (sg * t * 0.5), nn * sg, rr, rm)


def splice(p, c, n, along, w, h, mat=ALU, t=0.004, rivets=3):
    """A riveted splice plate centred on c, facing n, `w` long along `along`, `h` across."""
    c, n = Vector(c), Vector(n).normalized()
    r = Vector(along)
    r = (r - n * r.dot(n)).normalized()
    up = n.cross(r)
    p.box(c, (w, h, t), mat, Matrix((r, up, n)).transposed())
    for side in (-1.0, 1.0):
        for k in range(rivets):
            q = c + r * (side * w * (0.15 + 0.3 * k / max(1, rivets - 1))) + n * (t * 0.5)
            for j in (-1.0, 1.0):
                rivet(p, q + up * (j * h * 0.28), n, max(0.004, h * 0.03), mat)


def rivet(p, c, n, r, mat):
    """A low-poly snap-head rivet (there are tens of thousands)."""
    dk.lathe_axis(p, [(0.0, 0.0), (r, 0.0), (r * 0.6, r * 0.55), (0.0, r * 0.7)], c, n, mat, segs=5)


def web_offset(depth, flange=None, t=0.004):
    """How far the web's back face sits from the member's line, along beam()'s n (negative)."""
    fl = flange if flange is not None else max(0.025, depth * 0.3)
    return -fl * 0.5


def cleat(p, end, along, depth_dir, web_n, h, w=0.07, mat=ALU, t=0.004, web_back=0.0):
    """An angle cleat joining a member's end to the face of the member it butts against: one leg
    riveted to the member's web (behind it, `web_back` along web_n from its line), the other
    riveted flat to the face it meets. `along` points into the member from the joint face."""
    e = Vector(end)
    u = Vector(along).normalized()
    v = Vector(depth_dir)
    v = (v - u * v.dot(u)).normalized()
    n = Vector(web_n)
    n = (n - u * n.dot(u) - v * n.dot(v)).normalized()
    base = e + n * web_back
    # Leg on the web: in the (u, v) plane, behind the web.
    p.box(base + u * (w * 0.5) - n * (t * 0.5), (t, h, w), mat, Matrix((n, v, u)).transposed())
    # Leg on the face: in the (n, v) plane, sticking out behind the web.
    p.box(base + u * (t * 0.5) - n * (w * 0.5), (w, h, t), mat, Matrix((n, v, u)).transposed())
    rr = 0.005
    for j in (-1.0, 1.0):
        q = v * (j * h * 0.3)
        rivet(p, base + q + u * (w * 0.6) - n * t, -n, rr, mat)
        rivet(p, base + q - n * (w * 0.6) + u * t, u, rr, mat)


def curved_beam(p, pts, ins, n, depth, mat=ALU, flange=None, t=0.004, lip=None, pitch=None, ratio=0.66, segs=10,
                end_cells=1):
    """A rolled member bent along a curve: `pts` its centreline, `ins` the in-plane direction its
    depth runs along at each point (unit), `n` the normal of the plane it's bent in. Same section
    as beam(): web on the back (-n), lipped flanges, a line of holes spaced along the arc, and
    `end_cells` solid cells at each end for the knees."""
    pts = [Vector(q) for q in pts]
    ins = [Vector(d).normalized() for d in ins]
    # n: one plane normal, or one per point for a member bent out of a plane (a ring round a
    # car's plan, its web upright).
    ns = [Vector(x).normalized() for x in n] if isinstance(n, list) else [Vector(n).normalized()] * len(pts)
    if len(pts) < 2:
        return
    cum = [0.0]
    for a, b in zip(pts, pts[1:]):
        cum.append(cum[-1] + (b - a).length)
    L = cum[-1]
    if L < 1e-4:
        return

    def at(sv):
        for i in range(len(cum) - 1):
            if sv <= cum[i + 1] or i == len(cum) - 2:
                seg = max(cum[i + 1] - cum[i], 1e-9)
                f = min(max((sv - cum[i]) / seg, 0.0), 1.0)
                return (pts[i].lerp(pts[i + 1], f), ins[i].lerp(ins[i + 1], f).normalized(),
                        ns[i].lerp(ns[i + 1], f).normalized())
        return pts[-1], ins[-1], ns[-1]

    h = depth * 0.5
    fl = flange if flange is not None else max(0.025, depth * 0.3)
    lp = lip if lip is not None else fl * 0.35
    pc = pitch if pitch is not None else max(depth * 1.6, 0.26)
    # Sample at the cell boundaries and at every original vertex in between, so the flanges
    # follow the curve; cells are the hole spacing.
    # Cell boundaries: even spacing, restarted at every sharp bend (so no web cell cuts a corner).
    breaks = [0.0]
    for i in range(1, len(pts) - 1):
        d0, d1 = pts[i] - pts[i - 1], pts[i + 1] - pts[i]
        if d0.length > 1e-6 and d1.length > 1e-6 and d0.normalized().dot(d1.normalized()) < math.cos(math.radians(8.0)):
            breaks.append(cum[i])
    breaks.append(L)
    bounds = [0.0]
    for r0, r1 in zip(breaks, breaks[1:]):
        k = max(1, round((r1 - r0) / pc))
        bounds += [r0 + (r1 - r0) * (j + 1) / k for j in range(k)]
    cells = len(bounds) - 1
    wn = -fl * 0.5 + t * 0.5
    hw = h - t
    for i in range(cells):
        s0, s1 = bounds[i], bounds[i + 1]
        cl = s1 - s0
        if cl < 1e-5:
            continue
        c0, in0, n0 = at(s0 + 1e-6)
        c1, in1, n1 = at(s1 - 1e-6)
        c0, c1 = c0 + n0 * wn, c1 + n1 * wn
        solid = i < end_cells or i >= cells - end_cells or cells <= 2 * end_cells or cl < pc * 0.6
        _web_quad(p, c0, in0, c1, in1, (n0 + n1).normalized(), hw, t, ratio, mat, segs, solid, cl)
    # Flanges and lips along the curve, sampled at the original points.
    for sg in (1.0, -1.0):
        rows = []
        for q, d in zip(pts, ins):
            e = q + d * (sg * (h - t * 0.5))
            rows.append(e)
        _strip(p, rows, ns, [d * sg for d in ins], fl, t, mat, 0.0)
        lips = [q + d * (sg * (h - lp * 0.5)) + nn * (fl * 0.5 - t * 0.5) for q, d, nn in zip(pts, ins, ns)]
        _strip(p, lips, [d * sg for d in ins], ns, lp, t, mat, 0.0, along_n=False)


def _strip(p, rows, w_dir, t_dirs, w, t, mat, _unused, along_n=True):
    """A thin plate along the polyline `rows`: `w` wide along w_dir (one vector, or one per row)
    and `t` thick along t_dirs (one per row)."""
    m = len(rows)
    if m < 2:
        return
    wd = [Vector(w_dir)] * m if not isinstance(w_dir, list) else [Vector(x) for x in w_dir]
    td = [Vector(x) for x in t_dirs] if isinstance(t_dirs, list) else [Vector(t_dirs)] * m
    ring = []
    for q, a, b in zip(rows, wd, td):
        a = a.normalized()
        b = b.normalized()
        ring.append([p.bm.verts.new(kit.g2b(q + a * (sa * w * 0.5) + b * (sb * t * 0.5)))
                     for sa, sb in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
    faces = []
    for i in range(m - 1):
        r0, r1 = ring[i], ring[i + 1]
        for k in range(4):
            j = (k + 1) % 4
            faces.append(p.face([r0[k], r0[j], r1[j], r1[k]], mat))
    faces.append(p.face(list(reversed(ring[0])), mat))
    faces.append(p.face(ring[-1], mat))
    p._solid(faces)


def _web_quad(p, c0, in0, c1, in1, n, h, t, ratio, mat, segs, solid, cl):
    """One web cell between centreline points c0 and c1 (depth directions in0, in1), holed
    unless `solid`; the hole is mapped bilinearly onto the (possibly curved) cell."""
    def local(x, y, side):
        f = (x / (cl * 0.5) + 1.0) * 0.5
        c = c0.lerp(c1, f)
        d = in0.lerp(in1, f).normalized()
        return c + d * y + n * (side * t * 0.5)

    hc = cl * 0.5
    if solid:
        q = [(-hc, -h), (hc, -h), (hc, h), (-hc, h)]
        top = [p.bm.verts.new(kit.g2b(local(x, y, 1))) for x, y in q]
        bot = [p.bm.verts.new(kit.g2b(local(x, y, -1))) for x, y in q]
        faces = [p.face(top, mat), p.face(list(reversed(bot)), mat)]
        for k in range(4):
            j = (k + 1) % 4
            faces.append(p.face([top[k], bot[k], bot[j], top[j]], mat))
        p._solid(faces)
        return
    r = min(cl, 2.0 * h) * 0.5 * ratio
    circ, rect = _cell_outline(hc, h, r, segs)
    centre = local(0.0, 0.0, 0)
    fr = [p.bm.verts.new(kit.g2b(local(x, y, 1))) for x, y in rect]
    fc = [p.bm.verts.new(kit.g2b(local(x, y, 1))) for x, y in circ]
    br = [p.bm.verts.new(kit.g2b(local(x, y, -1))) for x, y in rect]
    bc = [p.bm.verts.new(kit.g2b(local(x, y, -1))) for x, y in circ]
    for k in range(segs):
        j = (k + 1) % segs
        p._fdir([fr[k], fr[j], fc[j], fc[k]], mat, n)
        p._fdir([br[k], br[j], bc[j], bc[k]], mat, -n)
        mid_c = (local(*circ[k], 0) + local(*circ[j], 0)) * 0.5
        p._fdir([fc[k], fc[j], bc[j], bc[k]], mat, centre - mid_c)
        if abs(abs(rect[k][1]) - h) < 1e-7 and abs(abs(rect[j][1]) - h) < 1e-7 and rect[k][1] * rect[j][1] > 0:
            mid_r = (local(*rect[k], 0) + local(*rect[j], 0)) * 0.5
            p._fdir([fr[k], fr[j], br[j], br[k]], mat, mid_r - centre)
