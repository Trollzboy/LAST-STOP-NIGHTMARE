"""Clothes, skin, hair and faces for the bodies of human.py, and the pictures that go on them.

A person is made of patches. A patch is a piece of surface with its own rectangle in the person's picture. Its
colours are not baked from anything: a function paints every dot of it, knowing where on the body that dot is.
All in Roblox's axes, in studs. Heights are studs too, so a fold of 0.02 is a real fold.
"""

import math
import os

import bpy  # isort: skip (it makes the next ones available)
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates

from kit import TO_BLENDER

PI = math.pi


# --------------------------------------------------------------------------------------------- numbers


def smooth(x, low, high):
    t = np.clip((x - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def bump(x, middle, width):
    """1 in the middle, 0 from `width` away on."""
    return 1 - smooth(np.abs(x - middle), 0, width)


def mix(a, b, t):
    t = np.asarray(t)[..., None] if np.ndim(a) > np.ndim(t) or np.ndim(b) > np.ndim(t) else t
    return a * (1 - t) + np.asarray(b) * t


def rgb(r, g, b):
    return np.array([r, g, b], dtype=np.float32) / 255


def _hash(x, y, z, seed):
    h = x.astype(np.uint32) * np.uint32(374761393) + y.astype(np.uint32) * np.uint32(668265263)
    h = h + z.astype(np.uint32) * np.uint32(2246822519) + np.uint32(seed * 3266489917 % 4294967296)
    h = (h ^ (h >> np.uint32(13))) * np.uint32(1274126177)
    h = (h ^ (h >> np.uint32(16))) * np.uint32(2654435761)
    return (h >> np.uint32(8)).astype(np.float32) / 16777216.0


def noise(p, scale=1.0, seed=0, octaves=3, rough=0.5):
    """Smooth noise, 0 to 1. p is (..., 3); scale may be one number or one for each axis."""
    p = np.asarray(p, dtype=np.float32) * np.asarray(scale, dtype=np.float32) + 517.3
    total, size, whole = 0.0, 1.0, 0.0
    with np.errstate(over="ignore"):
        for octave in range(octaves):
            low = np.floor(p).astype(np.int64)
            f = p - low
            f = f * f * (3 - 2 * f)
            x, y, z = low[..., 0], low[..., 1], low[..., 2]
            fx, fy, fz = f[..., 0], f[..., 1], f[..., 2]
            value = 0.0
            for dx in (0, 1):
                wx = fx if dx else 1 - fx
                for dy in (0, 1):
                    wy = fy if dy else 1 - fy
                    for dz in (0, 1):
                        value = value + wx * wy * (fz if dz else 1 - fz) * _hash(x + dx, y + dy, z + dz, seed + octave * 17)
            total = total + value * size
            whole += size
            size *= rough
            p = p * 2.03 + 11.7
    return total / whole


def ridges(p, scale=1.0, seed=0, octaves=2):
    """Thin crests with wide valleys, like folds in cloth."""
    return 1 - np.abs(noise(p, scale, seed, octaves) * 2 - 1) * 2


# --------------------------------------------------------------------------------------------- surfaces


class Patch:
    """
    points   (n, 3) corners of the mesh
    uv       (n, 2) where each is in the patch, 0 to 1
    faces    triangles or quads
    size     width and height of the patch in studs; `density` makes it more or less important than others
    paint    function(Coat): colours it
    grid     the points as rows and columns, if it is a regular sheet
    fine     (points, uv, faces, other values for each point) of a finer mesh of the same surface: the picture
             shows its shape
    moods    {name: (n, 3)} how the points move for an expression
    """

    def __init__(self, points, uv, faces, size, paint, density=1.0, grid=None, fine=None, moods=None, flip=False):
        self.points, self.uv = np.asarray(points, dtype=float), np.asarray(uv, dtype=float)
        self.faces = [list(f)[::-1] for f in faces] if flip else [list(f) for f in faces]
        self.size, self.paint, self.density = size, paint, density
        self.grid, self.fine, self.moods = grid, fine, moods or {}
        self.shade = np.ones(len(self.points))
        self.hollow = False  # seen from inside, like a mouth
        self.light = None  # for each point, how little it is darkened: 1 is not at all
        self.shadow = 1.0  # how strongly hidden places are darkened


def sheet(rows, paint, density=1.0, flip=False, size=None):
    """A patch from rows of points, top to bottom. Seen from outside, the first point of a row is on the left."""
    rows = np.asarray(rows, dtype=float)
    m, n = rows.shape[:2]
    across = np.linalg.norm(np.diff(rows, axis=1), axis=2).sum(axis=1).mean()
    steps = np.linalg.norm(np.diff(rows, axis=0), axis=2).mean(axis=1)
    down = np.concatenate([[0], np.cumsum(steps)])
    v = 1 - down / max(down[-1], 1e-6)
    lengths = np.linalg.norm(np.diff(rows, axis=1), axis=2).mean(axis=0)
    u = np.concatenate([[0], np.cumsum(lengths)])
    u = u / max(u[-1], 1e-6)
    uv = np.stack(np.broadcast_arrays(u[None, :], v[:, None]), axis=2).reshape(-1, 2)
    faces = [(i * n + j, (i + 1) * n + j, (i + 1) * n + j + 1, i * n + j + 1) for i in range(m - 1) for j in range(n - 1)]
    return Patch(rows.reshape(-1, 3), uv, faces, size or (across, max(down[-1], 1e-3)), paint, density, grid=(rows, u, v), flip=flip)


def around(n, front=()):
    """Directions around the body, from the back over its right side, the front (0) and its left to the back again.
    Seen from outside that is from left to right.

    `front` adds exact extra directions, such as the edges of an open jacket.
    """
    even = np.linspace(-PI, PI, n + 1)
    extra = [a for a in front]
    even = [a for a in even if all(abs(a - e) > 0.11 for e in extra) or abs(abs(a) - PI) < 1e-6]
    return np.array(sorted([*even, *extra], reverse=True))


def outward(angle):
    """The direction of an angle: 0 is the front (-Z), a quarter turn is the body's right (+X)."""
    return np.stack([np.sin(angle), np.zeros_like(angle), -np.cos(angle)], axis=-1)


def reach(tree, origin, directions, most, least=0.02, inside=True):
    """How far the surface is from a point inside it, in each direction. nan where there is none."""
    out = np.full(len(directions), np.nan)
    for i, d in enumerate(directions):
        hit = tree.ray_cast(Vector(origin), Vector(d), most)
        if hit[0] is not None:
            out[i] = max(hit[3], least)
    return out


def fill_gaps(r, fallback):
    """Fills missing distances of a closed ring from their neighbours."""
    n = len(r)
    good = ~np.isnan(r)
    if not good.any():
        return np.full(n, fallback)
    index = np.arange(n)
    three = np.concatenate([index[good] - n, index[good], index[good] + n])
    return np.interp(index, three, np.tile(r[good], 3))


def tilt(angles, up):
    """Directions that also look up. `up` is an angle, or a function of the direction."""
    up = np.array([up(a) for a in angles]) if callable(up) else np.full(len(angles), up)
    return outward(angles) * np.cos(up)[:, None] + np.stack([up * 0, np.sin(up), up * 0], axis=1)


def rings_of(tree, spots, angles, most, drape=1.0, limit=None):
    """Measures a surface: for each (origin, elevation) the distance in each direction. Returns distances."""
    closed = angles[:-1]
    table = []
    for origin, up in spots:
        d = tilt(closed, up)
        r = reach(tree, origin, d, most)
        if limit is not None:
            top = limit(np.asarray(origin), d)
            r = np.where(np.isnan(r), top, np.minimum(r, top))
        table.append(fill_gaps(r, most / 2))
    table = np.array(table)
    if drape > 0:  # cloth hangs over hollows instead of following them
        soft = np.concatenate([table, table, table], axis=1)
        soft = gaussian_filter(soft, (drape * 0.7, drape), mode="nearest")[:, len(closed) : 2 * len(closed)]
        table = np.maximum(table, soft * 0.6 + table * 0.4)
    return np.concatenate([table, table[:, :1]], axis=1)


def place(spots, angles, r):
    rows = []
    for (origin, up), ring in zip(spots, r):
        rows.append(np.asarray(origin) + tilt(angles, up) * ring[:, None])
    return np.array(rows)


def dome(row, centre, up, steps=(62, 32), size=1.0):
    """Rows that close a ring like half a ball. up is +1 or -1. Fills the gap when the joint bends."""
    centre = np.asarray(centre, dtype=float)
    around_it = row - centre
    level = np.linalg.norm(around_it[:, [0, 2]], axis=1).mean() * size
    out = []
    for s in steps:
        a = math.radians(s)
        ring = centre + around_it * np.array([1, 0, 1]) * math.cos(a) * size
        ring[:, 1] = row[:, 1] + up * level * math.sin(a)
        out.append(ring)
    return np.array(out)


def ball(centre, radii, paint, n=10, m=6, density=1.0, turn=None):
    rows = []
    for i in range(m + 1):
        a = PI / 2 - PI * i / m
        angle = np.linspace(PI, -PI, n + 1)
        ring = outward(angle) * max(math.cos(a), 0.02) + np.array([0, math.sin(a), 0])
        ring = ring * radii
        rows.append(ring @ turn.T + centre if turn is not None else ring + centre)
    return sheet(rows, paint, density)


def tube(points, r, paint, n=6, density=1.0, caps=True):
    p = [np.asarray(q, dtype=float) for q in points]
    radii = list(r) if isinstance(r, (list, tuple)) else [r] * len(p)
    if caps:
        first, last = p[0] - (p[1] - p[0]) * 1e-3, p[-1] + (p[-1] - p[-2]) * 1e-3
        p, radii = [first, *p, last], [radii[0] * 0.02, *radii, radii[-1] * 0.02]
    rows, side = [], None
    for i, q in enumerate(p):
        ahead = p[min(i + 1, len(p) - 1)] - p[max(i - 1, 0)]
        ahead = ahead / max(np.linalg.norm(ahead), 1e-9)
        if side is None:
            side = np.cross(ahead, (0, 1, 0) if abs(ahead[1]) < 0.9 else (1, 0, 0))
        side = side - ahead * (side @ ahead)
        side = side / np.linalg.norm(side)
        other = np.cross(side, ahead)
        a = np.linspace(0, 2 * PI, n + 1)
        rows.append(q + (np.cos(a)[:, None] * side + np.sin(a)[:, None] * other) * radii[i])
    return sheet(rows, paint, density)


def slab(middle, right, up, w, h, thick, paint, density=1.0, bend=None):
    """A flat piece with edges, such as a pocket flap or a name tag. right and up are directions."""
    right, up = np.asarray(right, dtype=float), np.asarray(up, dtype=float)
    right, up = right / np.linalg.norm(right), up / np.linalg.norm(up)
    out = np.cross(right, up)
    middle = np.asarray(middle, dtype=float)
    k = thick * 0.6
    rows = []
    for y, inset, z in ((h / 2, 0, 0), (h / 2, 0, thick - k), (h / 2 - k, k, thick), (-h / 2 + k, k, thick), (-h / 2, 0, thick - k), (-h / 2, 0, 0)):
        xs = (-w / 2, -w / 2, -w / 2 + k, w / 2 - k, w / 2, w / 2)
        zs = (0, min(z, thick - k), z, z, min(z, thick - k), 0) if z > 0 else (0,) * 6
        rows.append([middle + right * x + up * y + out * d for x, d in zip(xs, zs)])
    if bend is not None:
        rows = [[bend(p) for p in row] for row in rows]
    return sheet(rows, paint, density)


# --------------------------------------------------------------------------------------------- painting


class Coat:
    """What a paint function works on. All arrays are (height, width) dots, or with 3 values for each dot.

    p, n     where on the body the dot is, and which way it faces
    u, v     where in the patch it is, 0 to 1; su, sv the same in studs
    more     extra values of the finer mesh
    """

    def __init__(self, p, n, u, v, size, more):
        self.p, self.n, self.u, self.v = p, n, u, v
        self.x, self.y, self.z = p[..., 0], p[..., 1], p[..., 2]
        self.su, self.sv = u * size[0], v * size[1]
        self.more = more
        self.angle = np.arctan2(self.x, -self.z)
        shape = u.shape
        self.colour = np.full((*shape, 3), 0.5, dtype=np.float32)
        self.rough = np.full(shape, 0.8, dtype=np.float32)
        self.metal = np.zeros(shape, dtype=np.float32)
        self.height = np.zeros(shape, dtype=np.float32)
        self.everywhere = np.ones(shape, dtype=np.float32)

    def around(self, x=0.0, z=0.0):
        """The direction from an upright line, 0 is the front."""
        return np.arctan2(self.x - x, -(self.z - z))

    def coat(self, colour, mask=None, rough=None, metal=None):
        mask = self.everywhere if mask is None else np.clip(mask, 0, 1)
        self.colour = mix(self.colour, colour, mask).astype(np.float32)
        if rough is not None:
            self.rough = mix(self.rough, rough, mask)
        if metal is not None:
            self.metal = mix(self.metal, metal, mask)

    def tint(self, amount, mask=None):
        """Darker below 1, lighter above."""
        k = amount if mask is None else 1 + (amount - 1) * np.clip(mask, 0, 1)
        self.colour = self.colour * (k[..., None] if np.ndim(k) else k)

    def lift(self, by, mask=None):
        self.height = self.height + (by if mask is None else by * mask)

    def dirt(self, amount, colour=rgb(44, 36, 28), scale=2.2, seed=5, mask=None):
        spread = smooth(noise(self.p, scale, seed, 5, 0.62), 0.62 - 0.3 * amount, 0.86 - 0.2 * amount)
        spread = spread * (0.35 + 0.65 * noise(self.p, 14, seed + 1, 3))
        spread = spread if mask is None else spread * mask
        self.coat(colour, spread * min(1.2 * amount + 0.25, 0.9), rough=0.92)


def stripe(at, middle, width, soft=0.004):
    return smooth(width / 2 + soft - np.abs(at - middle), 0, 2 * soft)


def seam(coat, at, middle, mask=None, deep=0.006):
    """A sewn line, with stitches beside it."""
    k = coat.everywhere if mask is None else mask
    coat.lift(-deep * bump(at, middle, 0.018) * k)
    coat.tint(0.82, bump(at, middle, 0.014) * k)


def stitches(coat, at, middle, along, colour, mask=None, off=0.028):
    k = coat.everywhere if mask is None else mask
    dash = smooth(np.abs((along / 0.035) % 1 - 0.5), 0.1, 0.2)
    coat.coat(colour, stripe(at, middle + off, 0.006, 0.003) * dash * k * 0.7)


# --------------------------------------------------------------------------------------------- the picture


def raster(points, uv, faces, values, w, h, depth=None):
    """Draws triangles into a picture of dots. values is (n, k); returns them for each dot, and which dots are filled."""
    out = np.zeros((h, w, values.shape[1]), dtype=np.float32)
    front = np.full((h, w), -np.inf, dtype=np.float32)
    px = uv * (w, h) - 0.5
    for face in faces:
        for i in range(1, len(face) - 1):
            t = [face[0], face[i], face[i + 1]]
            a, b, c = px[t]
            area = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
            if abs(area) < 1e-9:
                continue
            x0, x1 = max(int(math.floor(min(a[0], b[0], c[0]))), 0), min(int(math.ceil(max(a[0], b[0], c[0]))), w - 1)
            y0, y1 = max(int(math.floor(min(a[1], b[1], c[1]))), 0), min(int(math.ceil(max(a[1], b[1], c[1]))), h - 1)
            if x1 < x0 or y1 < y0:
                continue
            gx, gy = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
            wb = ((gx - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (gy - a[1])) / area
            wc = ((b[0] - a[0]) * (gy - a[1]) - (gx - a[0]) * (b[1] - a[1])) / area
            wa = 1 - wb - wc
            inside = (wa >= -0.02) & (wb >= -0.02) & (wc >= -0.02)
            if not inside.any():
                continue
            v = wa[..., None] * values[t[0]] + wb[..., None] * values[t[1]] + wc[..., None] * values[t[2]]
            if depth is not None:
                d = wa * depth[t[0]] + wb * depth[t[1]] + wc * depth[t[2]]
                inside &= d > front[y0 : y1 + 1, x0 : x1 + 1]
                front[y0 : y1 + 1, x0 : x1 + 1][inside] = d[inside]
            else:
                front[y0 : y1 + 1, x0 : x1 + 1][inside] = 0
            out[y0 : y1 + 1, x0 : x1 + 1][inside] = v[inside]
    return out, front > -np.inf


def normals_of(points, faces):
    n = np.zeros_like(points)
    for f in faces:
        a, b, c = points[f[0]], points[f[1]], points[f[2]]
        d = np.cross(b - a, c - a)
        if len(f) == 4:
            d = d + np.cross(c - a, points[f[3]] - a)
        for i in f:
            n[i] += d
    # Corners that share a place share their light, also across the edge of a patch
    keys = {}
    for i, p in enumerate(np.round(points, 4)):
        keys.setdefault(tuple(p), []).append(i)
    for same in keys.values():
        if len(same) > 1:
            n[same] = n[same].sum(axis=0)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)


def spread(pixels, filled):
    nearest = distance_transform_edt(~filled, return_distances=False, return_indices=True)
    return pixels[tuple(nearest)]


def paint_patch(patch, w, h):
    """All pictures of one patch: colour, roughness, metalness, normal, each (h, w, k), first row at the bottom."""
    gy, gx = np.mgrid[0:h, 0:w]
    u, v = (gx + 0.5) / w, (gy + 0.5) / h
    slope, more = None, {}
    if patch.fine is not None:
        points, uv, faces, extra = patch.fine
        n = normals_of(points, faces)
        names = list(extra)
        columns = [points, n, *[np.asarray(extra[k]).reshape(len(points), -1) for k in names]]
        centre = points.mean(axis=0)
        values, filled = raster(points, uv, faces, np.concatenate(columns, axis=1).astype(np.float32), w, h, depth=np.linalg.norm(points - centre, axis=1))
        values = spread(values, filled)
        p, n = values[..., :3], values[..., 3:6]
        at = 6
        for k, column in zip(names, columns[2:]):
            more[k] = values[..., at : at + column.shape[1]].squeeze()
            at += column.shape[1]
        # How the finer shape leans, seen from the plain one
        low_n = normals_of(patch.points, patch.faces)
        tangents = tangents_of(patch.points, patch.uv, patch.faces, low_n)
        low, low_filled = raster(patch.points, patch.uv, patch.faces, np.concatenate([low_n, *tangents], axis=1).astype(np.float32), w, h, depth=np.linalg.norm(patch.points - centre, axis=1))
        low = spread(low, low_filled & filled if (low_filled & filled).any() else low_filled)
        slope = np.stack([(n * low[..., 3:6]).sum(-1), (n * low[..., 6:9]).sum(-1), (n * low[..., :3]).sum(-1)], axis=-1)
        slope[slope[..., 2] < 0.55] = (0, 0, 1)
        slope = np.stack([gaussian_filter(slope[..., i], 0.8, mode="nearest") for i in range(3)], axis=-1)
    elif patch.grid is not None:
        rows, us, vs = patch.grid
        column, row = np.interp(u[0], us, np.arange(len(us))), np.interp(-v[:, 0], -vs, np.arange(len(vs)))
        at = np.meshgrid(row, column, indexing="ij")
        p = np.stack([map_coordinates(rows[..., i], at, order=1, mode="nearest") for i in range(3)], axis=-1)
        du, dv = np.gradient(p, axis=1), np.gradient(p, axis=0)
        n = np.cross(du, dv)
        n = n / np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-9)
    else:
        p = np.stack([u * patch.size[0], v * patch.size[1], np.zeros_like(u)], axis=-1)
        n = np.zeros_like(p) + (0, 0, 1)
    coat = Coat(p.astype(np.float32), n, u, v, patch.size, more)
    patch.paint(coat)
    if slope is not None and hasattr(coat, "flat"):
        slope = slope * (1 - coat.flat[..., None]) + np.array([0, 0, 1]) * coat.flat[..., None]
    # Folds are darker inside: Roblox has no map for that, and far away nothing else shows them
    step = patch.size[0] / w
    hollow = coat.height - gaussian_filter(coat.height, max(0.05 / step, 1.0), mode="nearest")
    coat.tint(np.clip(1 + hollow * 16, 0.6, 1.18))
    gx, gy = np.gradient(coat.height, axis=1) / step, np.gradient(coat.height, axis=0) / (patch.size[1] / h)
    detail = np.stack([-gx, -gy, np.ones_like(gx)], axis=-1)
    normal = detail if slope is None else np.concatenate([detail[..., :2] * slope[..., 2:] + slope[..., :2], slope[..., 2:]], axis=-1)
    normal = normal / np.linalg.norm(normal, axis=-1, keepdims=True)
    # Where surfaces lie behind each other in the picture, such as the inside of an eye socket, the outer one counts
    far = np.linalg.norm(patch.points - patch.points.mean(axis=0), axis=1) if patch.fine is not None else None
    shade, filled = raster(patch.points, patch.uv, patch.faces, patch.shade[:, None].astype(np.float32), w, h, depth=far)
    coat.tint(spread(shade, filled)[..., 0] if filled.any() else np.ones((h, w)))
    return (np.clip(coat.colour, 0, 1), np.clip(coat.rough, 0.04, 1)[..., None], np.clip(coat.metal, 0, 1)[..., None], normal * 0.5 + 0.5)


def tangents_of(points, uv, faces, normals):
    t = np.zeros_like(points)
    for f in faces:
        for i in range(1, len(f) - 1):
            a, b, c = f[0], f[i], f[i + 1]
            e1, e2 = points[b] - points[a], points[c] - points[a]
            d1, d2 = uv[b] - uv[a], uv[c] - uv[a]
            k = d1[0] * d2[1] - d2[0] * d1[1]
            if abs(k) < 1e-12:
                continue
            s = (e1 * d2[1] - e2 * d1[1]) * np.sign(k)
            for j in (a, b, c):
                t[j] += s
    t = t - normals * (t * normals).sum(axis=1, keepdims=True)
    t = t / np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-9)
    return t, np.cross(normals, t)


def pack(patches, size, gap=3):
    """Finds each patch a rectangle, all as sharp as they can be. Returns {patch: (x, y, w, h)}."""
    def attempt(k):
        boxes = [(p, max(8, int(round(p.size[0] * p.density * k))), max(8, int(round(p.size[1] * p.density * k)))) for p in patches]
        x = y = row = 0
        out = {}
        for p, w, h in sorted(boxes, key=lambda b: (-b[2], -b[1])):
            if w + 2 * gap > size:
                return None
            if x + w + 2 * gap > size:
                x, y, row = 0, y + row, 0
            if y + h + 2 * gap > size:
                return None
            out[p] = (x + gap, y + gap, w, h)
            x, row = x + w + 2 * gap, max(row, h + 2 * gap)
        return out

    low, high = 1.0, 2000.0
    for _ in range(24):
        middle = (low + high) / 2
        low, high = (middle, high) if attempt(middle) else (low, middle)
    return attempt(low), low


# --------------------------------------------------------------------------------------------- a person


class Person:
    """Collects patches for each limb, then makes the pictures and the meshes."""

    def __init__(self, name, body):
        self.name, self.body = name, body
        self.patches = {}  # limb -> patches

    def add(self, limb, *patches):
        self.patches.setdefault(limb, []).extend(patches)

    def shadows(self, reach_=0.55, rays=40):
        """Darkens what is hidden from the sky by the same limb and its neighbours, but not by arms that move."""
        golden = PI * (3 - math.sqrt(5))
        d = []
        for i in range(rays):
            z = 1 - 2 * (i + 0.5) / rays
            r = math.sqrt(1 - z * z)
            d.append((r * math.cos(golden * i), z, r * math.sin(golden * i)))
        d = np.array(d)
        trunk = ("Head", "UpperTorso", "LowerTorso")
        for limb, patches in self.patches.items():
            near = trunk if limb in trunk else (limb,)
            points, faces = [], []
            for other in near:
                for patch in self.patches.get(other, []):
                    base = sum(len(p) for p in points)
                    points.append(patch.points)
                    faces += [[base + i for i in f] for f in patch.faces]
            tree = BVHTree.FromPolygons([Vector(p) for p in np.concatenate(points)], faces)
            for patch in patches:
                normals = normals_of(patch.points, patch.faces)
                for i, (p, n) in enumerate(zip(patch.points, normals)):
                    weight = d @ n
                    use = weight > 0.1
                    free = total = 0.0
                    start = Vector(p + n * 0.02)
                    for ray, k in zip(d[use], weight[use]):
                        k *= 1.0 + 0.5 * ray[1]  # the sky counts for more than the ground
                        total += k
                        if tree.ray_cast(start, Vector(ray), reach_)[0] is None:
                            free += k
                    patch.shade[i] = 1 - 0.5 * patch.shadow * (1 - (free / total if total else 1))
                if patch.light is not None:
                    patch.shade = 1 - (1 - patch.shade) * (1 - patch.light)
                if limb == "LowerTorso" or limb.endswith("UpperLeg"):  # or the hips would look like shorts
                    patch.shade[:] = 1 - (1 - patch.shade) * 0.3

    def check(self):
        """Every patch must face outward: Roblox does not draw the back of a surface."""
        for limb, patches in self.patches.items():
            for number, patch in enumerate(patches):
                centre = patch.points.mean(axis=0)
                good = whole = 0.0
                for f in patch.faces:
                    a, b, c = (patch.points[i] for i in f[:3])
                    n = np.cross(b - a, c - a)
                    toward = (n @ (patch.points[f].mean(axis=0) - centre)) / max(np.linalg.norm(patch.points[f].mean(axis=0) - centre), 1e-9)
                    whole += abs(toward)
                    good += max(toward, 0)
                if whole > 0 and good / whole < 0.5 and not patch.hollow:
                    print(f"  {self.name} {limb} patch {number}: faces inward ({good / whole:.0%})")

    def make(self, folder, size=1024):
        """Writes the four pictures and returns the meshes, each measured from the middle of its limb."""
        from bake import finish, save

        self.check()

        self.shadows()
        everything = [p for patches in self.patches.values() for p in patches]
        boxes, sharp = pack(everything, size)
        colour = np.zeros((size, size, 3), dtype=np.float32)
        rough, metal = np.ones((size, size, 1), dtype=np.float32), np.zeros((size, size, 1), dtype=np.float32)
        normal = np.tile(np.array([0.5, 0.5, 1.0], dtype=np.float32), (size, size, 1))
        gap = 3
        for patch, (x, y, w, h) in boxes.items():
            for sheet_, made in zip((colour, rough, metal, normal), paint_patch(patch, w, h)):
                sheet_[y - gap : y + h + gap, x - gap : x + w + gap] = np.pad(made, ((gap, gap), (gap, gap), (0, 0)), mode="edge")
        os.makedirs(folder, exist_ok=True)
        for channel, made in (("Color", colour), ("Roughness", rough), ("Metalness", metal), ("Normal", normal)):
            save(f"{folder}/{self.name}_{channel}.png", made)
        material = bpy.data.materials.new(self.name)
        material.use_nodes = True
        finish(material, self.name, folder, False)
        used = sum(w * h for _, _, w, h in boxes.values()) / size**2
        print(f"  {self.name}: {size}px, {used:.0%} of the picture used, {sharp:.0f} dots a stud")
        self.boxes, self.size = boxes, size
        return self.meshes(material)

    def meshes(self, material):
        out = []
        for limb in self.patches:
            middle = np.array(limb_boxes(self.body)[limb][0])
            moods = {m for p in self.patches[limb] for m in p.moods}
            for mood in ("", *sorted(moods)):
                out.append(self._mesh(limb, mood, middle, material))
        return out

    def _mesh(self, limb, mood, middle, material):
        points, faces, uvs, lights = [], [], [], []
        for patch in self.patches[limb]:
            at = patch.points + (patch.moods[mood] if mood in patch.moods else 0)
            start = len(points)
            points += list(at - middle)
            lights += list(normals_of(at, patch.faces))
            box = getattr(self, "boxes", {}).get(patch)
            uv = (patch.uv * box[2:] + box[:2]) / self.size if box else patch.uv
            for f in patch.faces:
                for i in range(1, len(f) - 1):
                    t = (f[0], f[i], f[i + 1])
                    a, b, c = (at[k] for k in t)
                    if np.linalg.norm(np.cross(b - a, c - a)) > 2e-6:
                        faces.append([start + k for k in t])
                        uvs.append([uv[k] for k in t])
        data = bpy.data.meshes.new(self.name + limb + mood)
        data.from_pydata([tuple(TO_BLENDER @ Vector(p)) for p in points], [], faces)
        layer = data.uv_layers.new(name="UVMap")
        layer.data.foreach_set("uv", np.array(uvs, dtype=np.float32).reshape(-1))
        data.materials.append(material)
        data.shade_smooth()
        data.normals_split_custom_set_from_vertices([tuple(TO_BLENDER.to_3x3() @ Vector(n)) for n in lights])
        ob = bpy.data.objects.new(data.name, data)
        bpy.context.scene.collection.objects.link(ob)
        return ob


def limb_boxes(body):
    """The plain block of each limb, as the game builds it: {limb: (middle, size)}. The meshes hang on these."""
    j = body.joints
    u = body.unit
    boxes = {
        "Head": (j["Neck"] + (0, 1.45 * u, -0.25 * u), (1.7 * u, 2.2 * u, 2.0 * u)),
        "UpperTorso": ((j["Neck"] + j["Waist"]) / 2 - (0, 0.1 * u, 0), (3.3 * u, abs(j["Neck"][1] - j["Waist"][1]), 2.1 * u)),
        "LowerTorso": ((j["Waist"] + j["Root"]) / 2 - (0, 0.15 * u, 0), (3.2 * u, abs(j["Waist"][1] - j["Root"][1]) + 0.9 * u, 2.1 * u)),
    }
    for side in ("Left", "Right"):
        for limb, a, b, wide in (("UpperArm", "Shoulder", "Elbow", 1.15), ("LowerArm", "Elbow", "Wrist", 0.9), ("UpperLeg", "Hip", "Knee", 1.6), ("LowerLeg", "Knee", "Ankle", 1.2)):
            a, b = j[side + a], j[side + b]
            boxes[side + limb] = ((a + b) / 2, (wide * u, abs(a[1] - b[1]), wide * u))
        wrist, ankle = j[side + "Wrist"], j[side + "Ankle"]
        boxes[side + "Hand"] = (wrist - (0, 0.85 * u, 0), (0.6 * u, 1.7 * u, 1.0 * u))
        boxes[side + "Foot"] = (np.array([ankle[0], ankle[1] / 2, ankle[2] - 0.55 * u]), (1.0 * u, ankle[1], 2.6 * u))
    return boxes
