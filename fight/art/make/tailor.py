"""Cuts coats out of grids, hangs them on a body and lets them fall (Blender's cloth solver).

A coat is one welded net: a front and a back panel, joined at the sides and shoulders, with a sleeve
running from each armhole. Because it is cut from grids, every point keeps its place on the flat cloth,
so patterns, seams and coarser copies come for free.
"""
import time

import bpy
import numpy as np


class Net:
    def __init__(self):
        self.v = []            # where it hangs, metres, game axes
        self.quads = []        # vertex numbers
        self.uv = []           # per quad corner: place on the flat cloth in metres, one island per panel
        self.panel = []        # per quad: panel name
        self.grids = {}        # panel -> 2D array of vertex numbers (rows up or along, columns across)
        self.flat = {}         # panel -> same shape + 2: metres on the flat cloth
        self.flipped = {}      # panel -> whether its columns run the other way round

    def add(self, p):
        self.v.append(np.asarray(p, float))
        return len(self.v) - 1

    def grid(self, name, ids, flat, flip=False):
        ids = np.asarray(ids)
        self.grids[name] = ids
        self.flat[name] = flat
        self.flipped[name] = flip
        for j in range(ids.shape[0] - 1):
            for i in range(ids.shape[1] - 1):
                c = [(j, i), (j, i + 1), (j + 1, i + 1), (j + 1, i)]
                if flip:
                    c = c[::-1]
                self.quads.append([int(ids[a]) for a in c])
                self.uv.append([flat[a] for a in c])
                self.panel.append(name)

    def done(self):
        self.v = np.array(self.v)
        return self


def _smooth(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def tree(v, faces):
    """a body to measure against"""
    from mathutils.bvhtree import BVHTree
    return BVHTree.FromPolygons([tuple(p) for p in np.asarray(v)], [tuple(map(int, f)) for f in faces], all_triangles=False)


def clear_of(v, body, margin=0.008, rounds=12, links=None, reach=0.3):
    """push points out of the body until they stand off it by the margin, keeping the net even"""
    from mathutils import Vector
    v = np.array(v)
    for r in range(rounds):
        worst = 0.0
        for i, p in enumerate(v):
            at, n, _, d = body.find_nearest(Vector(p), reach)
            if at is None:
                continue
            off = (Vector(p) - at).dot(n)
            if off < margin:
                v[i] = np.array(at) + np.array(n) * margin * 1.05
                worst = max(worst, margin - off)
        if worst < 1e-3:
            break
        if links is not None and r < rounds - 2:
            a, b = links
            s = np.zeros_like(v)
            c = np.zeros(len(v))
            np.add.at(s, a, v[b])
            np.add.at(s, b, v[a])
            np.add.at(c, a, 1)
            np.add.at(c, b, 1)
            v = v * 0.6 + s / c[:, None] * 0.4
    return v


def links_of(quads):
    e = {tuple(sorted((q[k], q[(k + 1) % len(q)]))) for q in quads for k in range(len(q))}
    e = np.array(sorted(e))
    return e[:, 0], e[:, 1]


def coat(hem=0.52, armpit=1.265, tip=(0.235, 1.485), neck=(0.085, 1.555), neck_z=0.005, scoop=0.07, scoop_back=0.015,
         girth_chest=1.16, girth_waist=1.12, girth_hem=1.7, waist=1.02,
         sleeve=0.50, cuff=0.26, arm_dir=(np.cos(np.radians(42)), -np.sin(np.radians(42))),
         dx=0.0125, centre_z=0.0, depth=0.72, split=0.0):
    """split: how far up from the hem the front and back are slit (riders and mail coats)"""
    net = Net()
    nx = 2 * int(round(girth_chest / 4 / dx))                         # columns across one panel
    na = int(round((tip[1] - armpit) * 1.25 / dx))                    # rows from armpit to shoulder tip
    na += na % 2
    nb = int(round((armpit - hem) / dx))
    nb += nb % 2
    ny = nb + na
    ni = max(2, int(round(neck[0] / (girth_chest / 2) * nx)) * 2)      # columns of the neck hole
    ni += (nx - ni) % 2
    lo, hi = (nx - ni) // 2, (nx + ni) // 2

    def girth(y):
        if y < waist:
            t = (waist - y) / (waist - hem)
            return girth_waist + (girth_hem - girth_waist) * t
        return girth_waist + (girth_chest - girth_waist) * _smooth((y - waist) / (armpit - waist))

    def ellipse(y):
        g = girth(y)
        # half width a, half depth b=depth*a, perimeter about pi*(a+b)
        a = g / (np.pi * (1 + depth))
        return a, a * depth

    ang = np.linspace(-np.pi / 2, np.pi / 2, nx + 1)
    panels = {}
    rows_y = np.concatenate([np.linspace(hem, armpit, nb + 1), armpit + (np.arange(1, na + 1) / na) * (tip[1] - armpit)])
    ids = {"front": np.full((ny + 1, nx + 1), -1), "back": np.full((ny + 1, nx + 1), -1)}
    for name, face in (("front", 1.0), ("back", -1.0)):
        g = ids[name]
        for j in range(ny + 1):
            y = rows_y[j]
            a, b = ellipse(min(y, armpit))
            t = max(0.0, (j - nb) / na)
            for i in range(nx + 1):
                edge = i in (0, nx)
                if name == "back":
                    if edge and j <= nb:
                        g[j, i] = ids["front"][j, i]                 # side seam
                        continue
                    if j == ny and (i <= lo or i >= hi):
                        g[j, i] = ids["front"][j, i]                 # shoulder seam
                        continue
                x = a * np.sin(ang[i])
                z = b * np.cos(ang[i])
                yy = y
                if t > 0:
                    u = i / nx * 2 - 1                               # -1 .. 1 across
                    # the top edge: shoulder line outside, neck hole inside
                    if lo < i < hi:
                        s = (i - nx / 2) / (ni / 2)
                        dip = scoop if name == "front" else scoop_back
                        top = np.array([s * neck[0], neck[1] - dip * np.sqrt(max(0, 1 - s * s)), neck_z / face + (0.07 if name == "front" else 0.055) * np.sqrt(max(0, 1 - s * s))])
                    else:
                        k = (abs(u) - ni / nx) / (1 - ni / nx)
                        top = np.array([np.sign(u) * (neck[0] + (tip[0] - neck[0]) * k), neck[1] + (tip[1] - neck[1]) * k, neck_z / face])
                    side = np.array([x, armpit, z])
                    # bulge outward so the panel starts clear of chest and shoulder blades
                    x, yy, z = side * (1 - t) + top * t + np.array([0, 0, 0.05 * np.sin(np.pi * t) * (0.4 + 0.6 * np.cos(ang[i]))])
                g[j, i] = net.add([x, yy, centre_z + face * z])
        w = np.array([[(i / nx - 0.5) * girth(min(rows_y[j], armpit)) / 2 for i in range(nx + 1)] for j in range(ny + 1)])
        flat = np.stack([w, np.repeat(rows_y[:, None], nx + 1, 1)], 2)
        panels[name] = flat
    slit = int(round(split / dx))
    for name in ("front", "back"):
        net.grid(name, ids[name], panels[name], flip=name == "back")
    if slit:
        _slit(net, ids, nx // 2, slit)
    # sleeves: a ring round each armhole, run down the arm
    if sleeve > 0:
        nl = int(round(sleeve / dx))
        nl += nl % 2
        for name, sgn, col in (("sleeve_l", 1.0, nx), ("sleeve_r", -1.0, 0)):
            ring = [ids["front"][nb + k, col] for k in range(na)] + [ids["back"][ny - k, col] for k in range(na)]
            n = len(ring)
            start = np.array([net.v[k] for k in ring])
            c = start.mean(0)
            d = np.array([sgn * arm_dir[0], arm_dir[1], 0.0])
            up = np.array([sgn * -arm_dir[1], arm_dir[0], 0.0])
            grid = np.full((nl + 1, n + 1), -1)
            grid[0, :n] = ring
            grid[0, n] = ring[0]
            per = np.linalg.norm(start - np.roll(start, 1, 0), axis=1).sum()
            for j in range(1, nl + 1):
                t = j / nl
                r = (per * (1 - t) + cuff * t) / (2 * np.pi)
                for k in range(n):
                    a = 2 * np.pi * k / n                            # 0 is the armpit, then front, top, back
                    q = c + d * (sleeve * t) + r * (-np.cos(a) * up + np.sin(a) * np.array([0, 0, 1.0]))
                    blend = _smooth(t * 6)
                    p = (start[k] + d * sleeve * t) * (1 - blend) + q * blend
                    grid[j, k] = net.add(p)
                grid[j, n] = grid[j, 0]
            rr = np.array([(per * (1 - j / nl) + cuff * j / nl) for j in range(nl + 1)])
            flat = np.stack([(np.arange(n + 1)[None] / n - 0.5) * rr[:, None], np.repeat((np.arange(nl + 1) * sleeve / nl)[:, None], n + 1, 1)], 2)
            net.grid(name, grid, flat, flip=sgn > 0)
    net.rows = {"hem": 0, "armpit": nb, "top": ny, "nx": nx, "na": na, "y": rows_y}
    return net.done()


def _slit(net, ids, col, rows):
    """open the middle of front and back from the hem up: the centre column is doubled"""
    for name in ("front", "back"):
        extra = {}
        for j in range(rows):
            k = ids[name][j, col]
            extra[int(k)] = net.add(net.v[k])
        for q, quad in enumerate(net.quads):
            if net.panel[q] != name:
                continue
            j, i = divmod_index(net, name, q)
            if i >= col:
                net.quads[q] = [extra.get(k, k) if on else k for k, on in zip(quad, [net_col(net, name, q, c) == col for c in range(4)])]


def divmod_index(net, name, q):
    first = net.panel.index(name)
    n = net.grids[name].shape[1] - 1
    return divmod(q - first, n)


def net_col(net, name, q, corner):
    j, i = divmod_index(net, name, q)
    order = [i, i + 1, i + 1, i]
    if name == "back":
        order = order[::-1]
    return order[corner]


def to_blender(name, v, faces):
    m = bpy.data.meshes.new(name)
    v = np.asarray(v)
    m.from_pydata(np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1).tolist(), [], [list(map(int, f)) for f in faces])
    m.update()
    o = bpy.data.objects.new(name, m)
    bpy.context.scene.collection.objects.link(o)
    return o


def from_blender(o):
    dg = bpy.context.evaluated_depsgraph_get()
    e = o.evaluated_get(dg)
    m = e.to_mesh()
    co = np.empty(len(m.vertices) * 3)
    m.vertices.foreach_get("co", co)
    e.to_mesh_clear()
    co = co.reshape(-1, 3)
    return np.stack([co[:, 0], co[:, 2], -co[:, 1]], 1)


def drape(net, bodies, frames=90, mass=0.25, stretch=20, bend=1.0, shear=6, gap=0.004, body_gap=0.004, friction=12,
          belt=None, pin=None, quality=8, self_hit=True, air=1.0, talk=True, keep=None, gravity=1.0, grip=None):
    """let it fall. belt: (row centre y, half width, shrink); pin: {vertex: weight}; keep: frames to return as well"""
    scene = bpy.context.scene
    scene.frame_start, scene.frame_end = 1, frames
    scene.gravity = (0, 0, -9.81 * gravity)
    made = []
    for k, (bv, bf) in enumerate(bodies):
        o = to_blender("body%d" % k, bv, bf)
        c = o.modifiers.new("hit", "COLLISION")
        o.collision.thickness_outer = body_gap
        o.collision.thickness_inner = 0.05
        o.collision.cloth_friction = friction
        o.collision.damping = 0.4
        o.collision.use_culling = False
        made.append(o)
    o = to_blender("cloth", net.v, net.quads)
    made.append(o)
    m = o.modifiers.new("cloth", "CLOTH")
    s = m.settings
    s.quality = quality
    s.mass = mass
    s.air_damping = air
    s.tension_stiffness = stretch
    s.compression_stiffness = stretch
    s.shear_stiffness = shear
    s.bending_stiffness = bend
    s.tension_damping = 5
    s.compression_damping = 5
    s.shear_damping = 5
    s.bending_damping = 0.5
    if pin:
        g = o.vertex_groups.new(name="pin")
        for i, w in pin.items():
            g.add([int(i)], float(w), "REPLACE")
        s.vertex_group_mass = "pin"
        s.pin_stiffness = 1.0
    if belt:
        g = o.vertex_groups.new(name="belt")
        for y, half, _ in [belt]:
            for name in ("front", "back"):
                ids = net.grids[name]
                fy = net.flat[name][:, :, 1]
                for a in range(ids.shape[0]):
                    d = abs(fy[a, 0] - y)
                    w = 1.0 if d <= half else max(0.0, 1 - (d - half) / (half * 1.5 + 1e-6))
                    if w > 0:
                        g.add([int(k) for k in ids[a]], w, "REPLACE")
        s.vertex_group_shrink = "belt"
        s.shrink_min = 0.0
        s.shrink_max = belt[2]
    c = m.collision_settings
    c.collision_quality = 4
    c.distance_min = gap
    c.use_self_collision = self_hit
    c.self_distance_min = gap * 0.8
    c.self_friction = 5
    m.point_cache.frame_start, m.point_cache.frame_end = 1, frames
    t0 = time.time()
    out = []
    for f in range(1, frames + 1):
        scene.frame_set(f)
        if keep and f in keep:
            out.append(from_blender(o))
    v = from_blender(o)
    if talk:
        print("draped %d points, %d frames, %.0f s; moved %.3f in the last frame" % (len(net.v), frames, time.time() - t0, 0.0), flush=True)
    for x in made:
        d = x.data
        bpy.data.objects.remove(x)
        bpy.data.meshes.remove(d)
    return (v, out) if keep else v
