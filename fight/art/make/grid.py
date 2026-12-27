"""Everything a man wears is one or more grids of points. This turns grids into game meshes at three weights
and paints the folds, seams and shade the light meshes lost onto shared pages."""
import numpy as np
from scipy import ndimage as nd

import tiles

PAGE = 2048
GAP = 6


class Grid:
    """P: rows x cols x 3 where it is, metres. flat: rows x cols x 2 metres on the flat cloth, both growing with the grid.
    out: +1 when d(col) x d(row) points outward, -1 when inward. relief: height in metres at (u, v) or an array."""

    def __init__(self, name, P, flat=None, out=1, N=None, W=None, relief=None, tile="wool", slot="coat", part="body",
                 density=700, steps=((1, 1), (2, 2), (5, 5)), crease=0.0, seams=True, shade_in=1.0, tone=0.5, twin=None, sway=None,
                 edge=0.0, geo=True):
        self.name, self.P = name, np.asarray(P, float)
        self.R, self.C = self.P.shape[:2]
        self.flat = np.asarray(flat, float) if flat is not None else self.measure()
        self.out, self.relief, self.tile, self.slot, self.part = out, relief, tile, slot, part
        self.density, self.steps, self.crease, self.seams, self.shade_in = density, steps, crease, seams, shade_in
        self.tone, self.twin, self.W, self.edge, self.geo = tone, twin, W, edge, geo
        self.N = N if N is not None else self.normals(self.P)
        self.sway = sway if sway is not None else np.zeros((self.R, self.C))
        self.rect = None
        self.ao = None
        self.dark = None                        # (u, v) -> 0 where there is a hole
        self.field = None                       # (u scale, v scale, u, v): where the coat of arms sits on it
        self.turn = False                       # the cloth lies turned on the grid: its own direction counts, not the grid's
        self.lift = None                        # how far out it is worn, where that is not the same for the whole piece

    def measure(self):
        """lay the grid flat by its own mean lengths"""
        du = np.linalg.norm(np.diff(self.P, axis=1), axis=2).mean(0)
        dv = np.linalg.norm(np.diff(self.P, axis=0), axis=2).mean(1)
        u = np.concatenate([[0], np.cumsum(du)])
        v = np.concatenate([[0], np.cumsum(dv)])
        return np.stack(np.meshgrid(u - u[-1] / 2, v), 2)

    def closed(self):
        return np.allclose(self.P[:, 0], self.P[:, -1], atol=1e-6)

    def normals(self, P):
        du, dv = slopes(P, self.closed())
        n = np.cross(du, dv) * self.out
        ln = np.linalg.norm(n, axis=2, keepdims=True)
        good = ln[..., 0] > 1e-12
        n = n / np.maximum(ln, 1e-12)
        if not good.all():                      # poles: borrow from the nearest good row
            idx = nd.distance_transform_edt(~good, return_distances=False, return_indices=True)
            n = n[idx[0], idx[1]]
        return n

    def faces(self):
        k = np.arange(self.R * self.C).reshape(self.R, self.C)
        q = np.stack([k[:-1, :-1], k[:-1, 1:], k[1:, 1:], k[1:, :-1]], 2).reshape(-1, 4)
        return q if self.out > 0 else q[:, ::-1]

    def points(self):
        return self.P.reshape(-1, 3)


def slopes(P, wrap):
    if wrap:
        Q = np.concatenate([P[:, -2:-1], P, P[:, 1:2]], 1)
        du = (Q[:, 2:] - Q[:, :-2]) / 2
    else:
        du = np.gradient(P, axis=1)
    return du, np.gradient(P, axis=0)


def pick(n, step):
    return np.unique(np.concatenate([np.arange(0, n - 1, step), [n - 1]]))


def noise_at(u, v, size, cells, seed, octaves=3, fade=0.55, stretch=(1, 1), _keep={}):
    """tiling noise read at flat-cloth metres"""
    key = (cells, seed, octaves, fade, stretch)
    if key not in _keep:
        _keep[key] = tiles.noise(512, cells, seed, octaves, fade, stretch)
    a = _keep[key]
    return nd.map_coordinates(a, [(v / size * 512) % 512, (u / size * 512) % 512], order=1, mode="grid-wrap")


# ---------------------------------------------------------------- packing
def pack(grids, page=PAGE):
    """shelf packing by height onto as many pages as it takes; twins share a place"""
    todo = [g for g in grids if g.twin is None]
    size = {}
    for g in todo:
        f = g.measure() if getattr(g, "turn", False) else g.flat
        w = int(np.clip(np.ptp(f[..., 0], axis=1).max() * g.density, 24, page - 2 * GAP))
        h = int(np.clip(np.ptp(f[..., 1], axis=0).max() * g.density, 24, page - 2 * GAP))
        size[id(g)] = (w, h)
    todo.sort(key=lambda g: -size[id(g)][1])
    pages = []                                   # each: list of shelves [y, height, x used]
    for g in todo:
        w, h = size[id(g)]
        placed = False
        for k, shelves in enumerate(pages):
            for s in shelves:
                if h <= s[1] and s[2] + w + GAP <= page:
                    g.rect, placed = (k, s[2], s[0], w, h), True
                    s[2] += w + GAP
                    break
            if not placed:
                y = shelves[-1][0] + shelves[-1][1] + GAP if shelves else GAP
                if y + h + GAP <= page:
                    shelves.append([y, h, GAP + w + GAP])
                    g.rect, placed = (k, GAP, y, w, h), True
            if placed:
                break
        if not placed:
            pages.append([[GAP, h, GAP + w + GAP]])
            g.rect = (len(pages) - 1, GAP, GAP, w, h)
    for g in grids:
        if g.twin is not None:
            g.rect = g.twin.rect
    return len(pages)


# ---------------------------------------------------------------- shade
def shade(v, n, trees, rays=40, reach=0.35):
    """how much open sky each point sees past everything in the trees"""
    from mathutils import Vector
    u1 = (np.arange(rays) + 0.5) / rays
    phi = np.arange(rays) * 2.39996
    ct, st = np.sqrt(1 - u1), np.sqrt(u1)
    local = np.stack([st * np.cos(phi), st * np.sin(phi), ct], 1)
    x = np.cross(n, [0.31, 0.95, 0.05])
    x /= np.maximum(np.linalg.norm(x, axis=1, keepdims=True), 1e-9)
    y = np.cross(n, x)
    out = np.empty(len(v))
    o = v + n * 0.004
    for i in range(len(v)):
        d = local[:, 0:1] * x[i] + local[:, 1:2] * y[i] + local[:, 2:3] * n[i]
        at = Vector(o[i])
        got = 0.0
        for k in range(rays):
            dv = Vector(d[k])
            far = reach
            for t in trees:
                hit = t.ray_cast(at, dv, far)
                if hit[0] is not None:
                    far = min(far, hit[3])
            got += (far / reach) ** 0.6
        out[i] = got / rays
    return out


def shade_grids(grids, others=()):
    """shade each grid by itself, its companions and others [(v, faces)]"""
    import tailor
    trees = [tailor.tree(a, f) for a, f in others] + [tailor.tree(g.points(), g.faces()) for g in grids]
    for g in grids:
        js, cs = pick(g.R, 2), pick(g.C, 2)
        s = shade(g.P[np.ix_(js, cs)].reshape(-1, 3), g.N[np.ix_(js, cs)].reshape(-1, 3), trees).reshape(len(js), len(cs))
        J, I = np.meshgrid(np.interp(np.arange(g.R), js, np.arange(len(js))), np.interp(np.arange(g.C), cs, np.arange(len(cs))), indexing="ij")
        g.ao = nd.map_coordinates(s, [J, I], order=1, mode="nearest")


# ---------------------------------------------------------------- painting
def up(a, J, I, order=3):
    if a.ndim == 2:
        return nd.map_coordinates(a, [J, I], order=order, mode="nearest")
    return np.stack([nd.map_coordinates(a[..., c], [J, I], order=order, mode="nearest") for c in range(a.shape[2])], 2)


def unit(a):
    return a / np.maximum(np.linalg.norm(a, axis=2, keepdims=True), 1e-12)


def height(g, U, V):
    h = np.zeros(U.shape)
    if g.relief is not None:
        h = h + g.relief(U, V)
    if g.crease:
        a = noise_at(U, V, 0.55, 7, 301, 3, 0.55, (1.0, 1.6))
        b = np.abs(noise_at(U + 0.13, V, 0.6, 5, 302, 3, 0.5, (1.4, 0.8)) - 0.5) * 2
        h = h + ((a - 0.5) * 0.004 + (0.35 - b) * 0.004) * g.crease
    return h


def frames(g):
    """normal, tangent and handedness at every point"""
    if g.turn:
        di, dj = slopes(g.P, g.closed())
        fi, fj = np.gradient(g.flat, axis=1), np.gradient(g.flat, axis=0)
        det = fi[..., 0] * fj[..., 1] - fi[..., 1] * fj[..., 0]
        det = np.where(np.abs(det) < 1e-12, 1e-12, det)[..., None]
        across = (di * fj[..., 1:2] - dj * fi[..., 1:2]) / det
        down = (dj * fi[..., 0:1] - di * fj[..., 0:1]) / det
        t = unit(across - g.N * (across * g.N).sum(2, keepdims=True))
        return g.N, t, 1.0 if (np.cross(g.N, t) * down).sum() >= 0 else -1.0
    du, _ = slopes(g.P, g.closed())
    t = unit(du - g.N * (du * g.N).sum(2, keepdims=True))
    _, dv = slopes(g.P, g.closed())
    hand = np.sign((np.cross(g.N, t) * dv).sum(2).sum())
    return g.N, t, 1.0 if hand >= 0 else -1.0


def paint(g, pages):
    """the fine surface as seen from the light mesh: normal in red and green, shade in blue"""
    layer, x0, y0, w, h = g.rect
    N, T, sgn = frames(g)
    jj, ii = np.linspace(0, g.R - 1, h), np.linspace(0, g.C - 1, w)
    J, I = np.meshgrid(jj, ii, indexing="ij")
    S = up(g.P, J, I)
    F = up(g.flat, J, I, 1)
    H = height(g, F[..., 0], F[..., 1])
    if g.seams:
        e = np.minimum(np.arange(w), np.arange(w)[::-1])[None, :] / g.density
        H = H - 0.0014 * np.clip(1 - e / 0.012, 0, 1) ** 2
    NF = unit(up(N, J, I))
    fine = S + NF * H[..., None]
    du, dv = np.gradient(fine, axis=1), np.gradient(fine, axis=0)
    N1 = np.cross(du, dv) * g.out
    ln = np.linalg.norm(N1, axis=2)
    N1 = np.where((ln > 1e-14)[..., None], N1 / np.maximum(ln, 1e-14)[..., None], NF)
    # the light mesh, as the graphics card will spread it
    js, cs = pick(g.R, g.steps[0][0]), pick(g.C, g.steps[0][1])
    JF, IF = np.meshgrid(np.interp(jj, js, np.arange(len(js))), np.interp(ii, cs, np.arange(len(cs))), indexing="ij")
    nl = unit(up(N[np.ix_(js, cs)], JF, IF, 1))
    tl = up(T[np.ix_(js, cs)], JF, IF, 1)
    tl = unit(tl - nl * (tl * nl).sum(2, keepdims=True))
    bl = np.cross(nl, tl) * sgn
    x, y, z = (N1 * tl).sum(2), (N1 * bl).sum(2), np.maximum((N1 * nl).sum(2), 0.2)
    k = 1 / np.sqrt(x * x + y * y + z * z)
    a = up(g.ao, J, I, 1) if g.ao is not None else np.ones((h, w))
    if g.relief is not None or g.crease:
        loc = tiles.occlusion(np.pad(H, 24, mode="edge"), (h + 48) / g.density, (2, 5, 10))[24:-24, 24:-24]
        a = a * (0.4 + 0.6 * loc)
    a = 1 - (1 - np.clip(a, 0, 1)) * g.shade_in
    if g.dark is not None:
        a = a * nd.gaussian_filter(g.dark(F[..., 0], F[..., 1]).astype(float), 0.6)
    page = pages[layer]
    rows = slice(y0, y0 + h)
    page[rows, x0:x0 + w, 0] = x * k * 0.5 + 0.5
    page[rows, x0:x0 + w, 1] = y * k * 0.5 + 0.5
    page[rows, x0:x0 + w, 2] = a
    page[rows, x0:x0 + w, 3] = 1
    return H


def bleed(page):
    idx = nd.distance_transform_edt(page[..., 3] < 0.5, return_distances=False, return_indices=True)
    return page[idx[0], idx[1], :3]


# ---------------------------------------------------------------- game mesh
def field(g, flat):
    if g.field is None:
        return flat
    return flat * np.array(g.field[:2]) + np.array(g.field[2:])


def mesh(g, level):
    """dict of arrays for one weight of one grid. The page is stored picture way: v runs down, row 0 at y0."""
    _, x0, y0, w, h = g.rect
    N, T, sgn = frames(g)
    js, cs = pick(g.R, g.steps[level][0]), pick(g.C, g.steps[level][1])
    at = np.ix_(js, cs)
    P = g.P[at]
    if g.geo and (g.relief is not None or g.crease):
        P = P + N[at] * height(g, g.flat[..., 0], g.flat[..., 1])[at][..., None]
    a, b = len(js), len(cs)
    u = (x0 + 0.5 + cs / (g.C - 1) * (w - 1)) / PAGE
    v = (y0 + 0.5 + js / (g.R - 1) * (h - 1)) / PAGE
    k = np.arange(a * b).reshape(a, b)
    q = np.stack([k[:-1, :-1], k[:-1, 1:], k[1:, 1:], k[1:, :-1]], 2).reshape(-1, 4)
    if g.out < 0:
        q = q[:, ::-1]
    p = P.reshape(-1, 3)
    d1 = np.linalg.norm(p[q[:, 0]] - p[q[:, 2]], axis=1)
    d2 = np.linalg.norm(p[q[:, 1]] - p[q[:, 3]], axis=1)
    t = np.where((d1 <= d2)[:, None, None], q[:, [[0, 1, 2], [0, 2, 3]]], q[:, [[0, 1, 3], [1, 2, 3]]]).reshape(-1, 3)
    area = np.linalg.norm(np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]]), axis=1)
    t = t[area > 1e-9]
    return dict(v=p, n=N[at].reshape(-1, 3), t=np.concatenate([T[at].reshape(-1, 3), np.full((a * b, 1), sgn)], 1),
                uv=np.stack([np.tile(u, (a, 1)), np.tile(v[:, None], (1, b))], 2).reshape(-1, 2),
                uv2=field(g, g.flat[at]).reshape(-1, 2), tri=t, w=g.W[at].reshape(a * b, -1), sway=g.sway[at].reshape(-1),
                layer=g.rect[0], tile=g.tile, slot=g.slot, part=g.part, tone=g.tone, lift=g.lift)
