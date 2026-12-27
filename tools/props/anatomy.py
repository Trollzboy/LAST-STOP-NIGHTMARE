"""The parts every person has: head with a face, eyes, hands, shoes, and the plain shapes that clothes are cut from."""

import math

import bpy
import numpy as np
from scipy.ndimage import map_coordinates

import tailor
from human import base
from tailor import PI, Patch, around, bump, dome, mix, noise, outward, place, rgb, ridges, rings_of, sheet, smooth


# --------------------------------------------------------------------------------------------- simplifying


def simplify(points, faces, uv, target, keep=None, more=None, symmetric=False):
    """The same surface with about `target` triangles. `keep` (0 to 1 for each point) protects places that matter.

    Returns points, triangles, uv for each corner's own point, and `more` for the new points.
    """
    used = np.unique(faces)
    index = np.full(len(points), -1)
    index[used] = np.arange(len(used))
    data = bpy.data.meshes.new("simplify")
    data.from_pydata([tuple(p) for p in points[used]], [], index[faces].tolist())
    if uv is not None:
        layer = data.uv_layers.new(name="UVMap")
        layer.data.foreach_set("uv", uv.reshape(-1).astype(np.float32))
    for name, value in (more or {}).items():
        attribute = data.attributes.new(name, "FLOAT_VECTOR", "POINT")
        attribute.data.foreach_set("vector", value[used].astype(np.float32).reshape(-1))
    ob = bpy.data.objects.new("simplify", data)
    bpy.context.scene.collection.objects.link(ob)
    change = ob.modifiers.new("simplify", "DECIMATE")
    change.ratio = min(1.0, target / (2 * len(faces) if faces.shape[1] == 4 else len(faces)))
    change.use_collapse_triangulate = True
    change.use_symmetry = symmetric
    change.symmetry_axis = "X"
    if keep is not None:
        group = ob.vertex_groups.new(name="keep")
        for i, k in enumerate(keep[used]):
            group.add([i], float(1 - k), "REPLACE")
        change.vertex_group = "keep"
        change.vertex_group_factor = 1.0
    done = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    done.calc_loop_triangles()
    out_points = np.array([v.co[:] for v in done.vertices])
    out_faces = np.array([p.vertices[:] for p in done.polygons])
    corner = np.array([d.uv[:] for d in done.uv_layers[0].data]) if uv is not None else None
    out_more = {}
    for name in more or {}:
        value = np.empty(len(out_points) * 3, dtype=np.float32)
        done.attributes[name].data.foreach_get("vector", value)
        out_more[name] = value.reshape(-1, 3)
    loops = np.array([p.loop_indices[:] for p in done.polygons])
    bpy.data.objects.remove(ob)
    return out_points, out_faces, (corner[loops] if uv is not None else None), out_more


def split_corners(points, faces, corner_uv, more=None):
    """Gives each point one place in the picture, by doubling points where the picture is cut."""
    keys, new_points, new_uv, new_faces, source = {}, [], [], [], []
    for f, face in enumerate(faces):
        row = []
        for c, i in enumerate(face):
            key = (int(i), round(float(corner_uv[f][c][0]), 5), round(float(corner_uv[f][c][1]), 5))
            if key not in keys:
                keys[key] = len(new_points)
                new_points.append(points[i])
                new_uv.append(corner_uv[f][c])
                source.append(int(i))
            row.append(keys[key])
        new_faces.append(row)
    return np.array(new_points), np.array(new_uv), new_faces, {k: v[source] for k, v in (more or {}).items()}


# --------------------------------------------------------------------------------------------- head


def _bend(x, k):
    return x * (1 + k * (1 - x * x))


class Head:
    """The head and the neck. `paint` gets, besides the usual: lips and lids (0 to 1), and `at`, the place on the face
    in eye distances: x to the body's right, y up, from between the eyes."""

    WIDE, HIGH = 0.42, 0.35  # how much of the picture the face gets, compared with the back of the head

    def __init__(self, body):
        self.body = body
        self.eye = (body.eyes[0] + body.eyes[1]) / 2
        self.gap = abs(body.eyes[0][0] - body.eyes[1][0])
        self.centre = np.array([0, self.eye[1] - 0.35 * self.gap, self.eye[2] + 1.35 * self.gap])
        # Where the nose and the mouth are, in eye distances from between the eyes
        b = base()

        def mark(name):
            by = np.linalg.norm(b["shape_d/" + name], axis=1)
            return (body.points[b["shape_i/" + name][by > by.max() * 0.6]] - self.eye) / self.gap

        corners = mark("mouth/mouth-angles-down")
        self.nose_y, self.mouth_y = mark("nose/nose-flaring-incr")[:, 1].mean(), corners[:, 1].mean()
        self.mouth_x = np.abs(corners[:, 0]).mean() * 0.92
        # Between the lips. Not body.mouth, which is a joint deep in the head, behind the nose
        self.lips = self.eye + np.array([0, self.mouth_y, -0.28]) * self.gap
        self.line = None  # how high the lips meet, for each x

    def lay(self, points):
        """Where points of the head are in its picture."""
        d = points - self.centre
        r = np.linalg.norm(d, axis=1)
        a = np.arctan2(d[:, 0], -d[:, 2]) / PI
        b = np.arcsin(np.clip(d[:, 1] / r, -1, 1)) / (PI / 2)
        return np.stack([0.5 + 0.5 * _bend(a, self.WIDE), 0.5 + 0.5 * _bend(b, self.HIGH)], axis=1)

    def _corners(self, points, faces):
        uv = self.lay(points)[faces]
        for face in uv:  # across the back of the head
            if face[:, 0].max() - face[:, 0].min() > 0.5:
                if (face[:, 0] > 0.5).sum() * 2 >= len(face):
                    face[face[:, 0] < 0.5, 0] = 1
                else:
                    face[face[:, 0] > 0.5, 0] = 0
        return uv

    def _even(self, points, used):
        """Both halves exactly alike, so that simplifying treats them alike too. A lopsided mouth looks like a sneer."""
        from scipy.spatial import cKDTree

        plain = base()["points"][used]
        _, other = cKDTree(plain).query(plain * (-1, 1, 1))
        out = points.copy()
        out[used] = (points[used] + points[used][other] * (-1, 1, 1)) / 2
        return out

    def _shut(self, points, skin):
        """The base has its lips a little apart, which looks like a sneer from afar. Here they meet, in a soft line."""
        g, m = self.gap, self.lips
        edges = np.sort(np.concatenate([skin[:, [i, (i + 1) % 4]] for i in range(4)]), axis=1)
        edges, times = np.unique(edges, axis=0, return_counts=True)
        edges = edges[times == 1]
        edges = edges[np.linalg.norm(points[edges].mean(axis=1) - m, axis=1) < 0.62 * g]
        rim = np.unique(edges)
        if len(rim) < 8:
            return points
        p = points[rim]
        x = p[:, 0]
        ends = x.min(), x.max()
        line = np.interp(x, ends, (p[x.argmin(), 1], p[x.argmax(), 1]))
        # Which lip each point is on: along the edge from one corner to the other
        near = {i: [] for i in rim}
        for a, b in edges:
            near[a].append(b)
            near[b].append(a)
        left, right = rim[x.argmin()], rim[x.argmax()]
        halves = []
        for first in near[left][:2]:
            way, before, now = [left], left, first
            while now != right and len(way) < 200:
                way.append(now)
                ahead = [k for k in near[now] if k != before]
                if not ahead:
                    break
                before, now = now, ahead[0]
            halves.append([*way, right])
        if len(halves) < 2:
            return points
        halves.sort(key=lambda h: points[h, 1].mean())
        low, high = (points[h][np.argsort(points[h, 0])] for h in halves)
        self.lips_x = (ends[1] - ends[0]) / 2
        at = points[:, 0]
        y0, y1 = np.interp(at, low[:, 0], low[:, 1]), np.interp(at, high[:, 0], high[:, 1])
        z0, z1 = np.interp(at, low[:, 0], low[:, 2]), np.interp(at, high[:, 0], high[:, 2])
        meet_y, meet_z = 0.6 * y0 + 0.4 * y1, 0.5 * (z0 + z1)
        self.line = lambda x: np.interp(x, np.sort(at[rim]), meet_y[rim][np.argsort(at[rim])])
        upper = np.zeros(len(points), dtype=bool)
        upper[halves[1]] = True
        above = upper | (~np.isin(np.arange(len(points)), rim) & (points[:, 1] > (y0 + y1) / 2))
        inside = (at > ends[0]) & (at < ends[1]) & (np.abs(points[:, 2] - m[2]) < 0.8 * g)
        far = np.where(above, points[:, 1] - y1, y0 - points[:, 1])
        share = np.where(inside, 1 - smooth(far, 0.02 * g, 0.4 * g), 0)
        out = points.copy()
        out[:, 1] += share * np.where(above, meet_y - y1 - 0.012 * g, meet_y - y0 + 0.012 * g)  # touching, a little pressed
        out[:, 2] += share * np.where(above, meet_z - z1, meet_z - z0) * 0.8
        return out

    def patch(self, paint, triangles=2700, size=(2.55, 1.75), density=1.65):
        body, b = self.body, base()
        weight = body.part_weight("head", "neck_01")
        # Down to below the collar, so that no ragged edge shows
        neck = body.joints["Neck"]
        root = np.hypot(body.points[:, 0], body.points[:, 2] - neck[2]) < 0.75 * body.unit
        keep = (weight > 0.3) | ((weight > 0.04) & root & (body.points[:, 1] > neck[1] - 0.25))
        faces = body.faces("body", keep)
        corner_uv = b["uvs"][b["face_uvs"][body._group("body")][keep[b["faces"][body._group("body")]].all(axis=1)]]
        inner = corner_uv[..., 0].mean(axis=1) > 0.6
        inner &= corner_uv[..., 1].mean(axis=1) < 0.15  # the inside of the mouth
        skin = faces[~inner]
        points = body.points
        points = self._even(points, np.unique(skin))
        points = self._even(self._shut(points, skin), np.unique(skin))
        # Below the collar the neck goes inward, so that its lower edge is never seen on the skin of the chest
        deep = smooth(neck[1] + 0.05 - points[:, 1], 0.0, 0.16)[:, None] * 0.35
        points = points - (points - (0, 0, neck[2])) * deep * (1, 0, 1)
        # Places that matter most: eyes, nose, lips, ears
        near = np.zeros(len(points))
        for spot, wide in ((body.eyes[0], 0.62), (body.eyes[1], 0.62), (self.lips, 0.75), (self.eye + (0, -0.75 * self.gap, -0.35 * self.gap), 0.55)):
            near = np.maximum(near, 1 - smooth(np.linalg.norm(points - spot, axis=1) / self.gap, wide * 0.7, wide * 1.7))
        # Where the lips and the lids end. If one of these points went, there would be a gap between the lips
        edges = np.sort(np.concatenate([skin[:, [i, (i + 1) % 4]] for i in range(4)]), axis=1)
        edges, times = np.unique(edges, axis=0, return_counts=True)
        rim = np.unique(edges[times == 1])
        rim = rim[np.linalg.norm(points[rim] - self.eye, axis=1) < 2.6 * self.gap]
        low, low_faces, _, more = simplify(points, skin, None, triangles, keep=np.where(np.isin(np.arange(len(points)), rim), 1.0, 0.42 + 0.52 * near), more=dict(body.moods), symmetric=True)
        corners = self._corners(low, low_faces)
        low, uv, low_faces, more = split_corners(low, low_faces, corners, more)
        # The fine one, with what each dot needs to know
        used = np.unique(skin)
        index = np.full(len(points), -1)
        index[used] = np.arange(len(used))
        lips, lids = np.zeros(len(points)), np.zeros(len(points))
        where = np.zeros((len(points), 2))
        where[faces.reshape(-1)] = corner_uv.reshape(-1, 2)
        for name, out in (("lips", lips), ("eyelids", lids)):
            mask = b["mask/" + name].astype(np.float32) / 255
            out[used] = map_coordinates(mask, [(1 - where[used, 1]) * 1023, where[used, 0] * 1023], order=1)
        fine_points = points[used]
        fine_faces = index[skin]
        fine_corners = self._corners(fine_points, fine_faces)
        extra = {"lips": lips[used][:, None], "lids": lids[used][:, None]}
        fine_points, fine_uv, fine_faces, extra = split_corners(fine_points, fine_faces, fine_corners, extra)

        def whole(coat):
            coat.at = (coat.p[..., 0] / self.gap, (coat.p[..., 1] - self.eye[1]) / self.gap)
            coat.gap = self.gap
            coat.nose_y, coat.mouth_y, coat.mouth_x = self.nose_y, self.mouth_y, self.mouth_x
            coat.lip_line = lambda x: (self.line(x * self.gap) - self.eye[1]) / self.gap if self.line else x * 0 + self.mouth_y
            # Where the lips meet, the picture also shows what is folded in behind them: that is lip too, and has no relief
            x, y = coat.at
            narrow = 0.02 + 0.98 * np.sqrt(np.clip(1 - (x / self.mouth_x) ** 2, 0, 1))
            fold = (1 - smooth(np.abs(y - coat.lip_line(x)) / narrow, 0.045, 0.08)) * (np.abs(x) < self.mouth_x)
            coat.more["lips"] = np.maximum(coat.more["lips"], fold)
            coat.flat = fold
            paint(coat)

        out = Patch(low, uv, low_faces, size, whole, density, fine=(fine_points, fine_uv, fine_faces, extra), moods=more)
        # The inside of the mouth is a dark plate behind the lips, seen while talking
        def black(coat):
            coat.coat(rgb(34, 14, 13), rough=0.5)

        g, m = self.gap, self.lips
        rows = [[m + (x * g, y * g, (0.16 + 0.5 * x * x + 0.5 * max(0, y)) * g) for x in (0.5, 0.25, 0, -0.25, -0.5)] for y in (0.36, 0.1, -0.34)]
        plate = sheet(np.array(rows), black, 0.2)
        plate.hollow = True
        out.shadow = 0.55
        # No shadow is baked into the lips themselves: few points carry it, and it would show as a dark spike
        out.light = 1 - smooth(np.linalg.norm((low - self.eye) / g - (0, self.mouth_y, -0.38), axis=1), 0.3, 0.75)
        patches = [out, plate]
        return patches

    def eyes(self, iris, white=(214, 206, 192), red=0.4, pupil=0.36, down=2.0, apart=1.5):
        """Two eyeballs. down and apart turn them a little, in degrees."""
        out = []
        for side, (sign, group) in enumerate(((-1, "helper-l-eye"), (1, "helper-r-eye"))):
            used = np.unique(self.body.faces(group))
            ball = self.body.points[used]
            centre = (ball.min(axis=0) + ball.max(axis=0)) / 2
            r = (ball.max(axis=0) - ball.min(axis=0))[1] / 2 * 0.985
            rows = []
            yaw, pitch = math.radians(apart) * sign, math.radians(-down)
            ahead = np.array([math.sin(yaw) * math.cos(pitch), math.sin(pitch), -math.cos(yaw) * math.cos(pitch)])
            right = np.cross((0, 1, 0), ahead)
            right = right / np.linalg.norm(right)
            up = np.cross(ahead, right)
            n, uv, points, faces = 10, [(0.5, 0.5)], [centre + ahead * r * 1.03], []
            for k, a in enumerate((14, 31, 50, 74)):
                a = math.radians(a)
                for i in range(n):
                    t = 2 * PI * i / n
                    points.append(centre + r * (ahead * math.cos(a) * (1.025 if k == 0 else 1) + (right * math.cos(t) + up * math.sin(t)) * math.sin(a)))
                    s = 0.5 * a / math.radians(76)
                    uv.append((0.5 + s * math.cos(t), 0.5 + s * math.sin(t)))
            faces += [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)]
            for k in range(3):
                faces += [(1 + k * n + i, 1 + (k + 1) * n + i, 1 + (k + 1) * n + (i + 1) % n, 1 + k * n + (i + 1) % n) for i in range(n)]

            def paint(coat, seed=side):
                x, y = coat.u * 2 - 1, coat.v * 2 - 1
                far = np.sqrt(x * x + y * y) * 76  # degrees from the middle of the eye
                t = np.arctan2(y, x)
                flat = np.stack([x, y, x * 0], axis=-1)
                coat.coat(rgb(*white), rough=0.1)
                veins = ridges(flat, (9, 9, 1), 70 + seed, 3)
                coat.coat(rgb(170, 74, 62), smooth(veins, 0.72, 0.98) * smooth(far, 26, 60) * red)
                coat.coat(rgb(168, 104, 86), smooth(far, 44, 74) * 0.7)
                fibre = noise(np.stack([np.cos(t) * 9, np.sin(t) * 9, far * 0.05], axis=-1), 1, 5 + seed, 2)
                edge = 1 - smooth(far, 25.5, 28.5)
                coat.coat(rgb(*iris), edge)
                coat.tint(0.7 + 0.6 * fibre, edge)
                coat.tint(1.35, edge * bump(far, 16, 8))
                coat.coat(rgb(20, 16, 14), bump(far, 27, 4) * 0.75)
                coat.coat(rgb(6, 5, 5), 1 - smooth(far, 28 * pupil - 1, 28 * pupil + 1))
                coat.tint(1 - 0.42 * smooth(y, 0.04, 0.42))  # the shadow of the upper lid
                # A small light in both eyes, on the same side. Without it a face looks dead
                coat.coat(rgb(236, 240, 244), (1 - smooth(np.hypot(x + 0.11, y - 0.13), 0.035, 0.075)) * 0.85)

            out.append(Patch(points, uv, faces, (0.3, 0.3), paint))
        return out


# --------------------------------------------------------------------------------------------- hands


def hand(body, side, paint, triangles=300, size=(0.62, 0.62)):
    """One hand, with the picture laid out as the base has it. `paint` also gets `nails` and `knuckles`."""
    b = base()
    s = side[0].lower()
    names = [f"hand_{s}"] + [f"{f}_0{i}_{s}" for f in ("thumb", "index", "middle", "ring", "pinky") for i in (1, 2, 3)]
    keep = body.part_weight(*names) > 0.12
    group = body._group("body")
    inside = keep[b["faces"][group]].all(axis=1)
    faces, corner = b["faces"][group][inside], b["uvs"][b["face_uvs"][group][inside]]
    low_uv, high_uv = corner.reshape(-1, 2).min(axis=0), corner.reshape(-1, 2).max(axis=0)
    corner = (corner - low_uv) / (high_uv - low_uv)
    points, low_faces, low_corner, _ = simplify(body.points, faces, corner, triangles)
    points, uv, low_faces, _ = split_corners(points, low_faces, low_corner)
    used = np.unique(faces)
    index = np.full(len(body.points), -1)
    index[used] = np.arange(len(used))
    joints = b["joints"]
    knuckles, nails = np.zeros(len(used)), np.zeros(len(used))
    p = body.points[used]
    for finger in range(1, 6):
        for i in (1, 2, 3):
            spot = body._spot(f"joint-{s}-finger-{finger}-{i}")
            knuckles = np.maximum(knuckles, 1 - smooth(np.linalg.norm(p - spot, axis=1), 0.02, 0.055))
        tip = body._spot(f"joint-{s}-finger-{finger}-4")
        nails = np.maximum(nails, 1 - smooth(np.linalg.norm(p - tip, axis=1), 0.02, 0.05))
    extra = {"knuckles": knuckles[:, None], "nails": nails[:, None]}
    fine_points, fine_uv, fine_faces, extra = split_corners(p, index[faces], corner, extra)
    ratio = (high_uv - low_uv)[1] / (high_uv - low_uv)[0]
    return Patch(points, uv, low_faces, (size[0], size[0] * ratio), paint, fine=(fine_points, fine_uv, fine_faces, extra))


# --------------------------------------------------------------------------------------------- shapes for clothes


class Shapes:
    """Measures the body once, for everything that is worn on it. All `grow` values are studs away from the skin."""

    def __init__(self, body, smooth_skin=True):
        self.body = body
        arm = body.part_weight("upperarm", "lowerarm", "hand", "thumb", "index", "middle", "ring", "pinky")
        self.trunk = body.tree(body.faces("helper-tights", arm < 0.5), body.faces("body", arm < 0.02))
        self.cloth = body.tree(body.faces("helper-tights"))
        self.skin = body.tree(body.faces("body"))
        j = body.joints
        self.u = body.unit
        self.neck = j["Neck"]
        self.waist = j["Waist"][1]
        self.hip = j["LeftHip"][1]
        self.shoulder = j["LeftShoulder"][1]
        self.axis = np.array([0, 0, (j["Waist"][2] + j["Neck"][2]) / 2])
        self.wide = abs(j["LeftShoulder"][0])

    def torso(self, paint, low, front=(), grow=0.03, n=20, neck=0.0, hem=None, density=1.0, steps=6, reshape=None, collar=0.62):
        """Chest and back, from the base of the neck down to the height `low`.

        grow     studs, or function(angles, height share from 0 at the hem to 1 at the neck) -> studs
        hem      studs that the lowest row stands off, for jackets
        neck     how much wider the neck hole is
        """
        axis, u = self.axis, self.u
        chest = self.shoulder - 0.75 * u  # from here down the body is a tube, above it closes to the neck
        # The neck hole is lower in front than at the back
        slope = lambda e: lambda a: math.radians(e * (1 - 0.2 * (0.5 + 0.5 * math.cos(a)) ** 2))
        spots = [((axis[0], chest, axis[2]), slope(e)) for e in (66, 56, 45, 33, 20, 9)]
        spots += [((axis[0], y, axis[2]), 0.0) for y in np.linspace(chest, max(low, self.waist - 0.05), steps)]
        angles = around(n, front)
        r = rings_of(self.trunk, spots, angles, 4.2 * u, drape=1.0, limit=self._armhole)
        # The neck hole follows the neck
        top = np.array([collar * u * (1 + 0.12 * abs(math.cos(a))) + neck for a in angles])
        level = np.array([slope(66)(a) for a in angles])
        r[0] = np.maximum(r[0], top / np.cos(level))
        rows = place(spots, angles, r)
        if low < self.waist - 0.05:  # over the hips
            extra = [((axis[0], y, axis[2]), 0.0) for y in np.linspace(self.waist - 0.05, low, 4)[1:]]
            r2 = rings_of(self.trunk, extra, angles, 4.2 * u, drape=1.2, limit=self._armhole)
            r2 = np.maximum(r2, r[-1] * 0.98)
            rows = np.concatenate([rows, place(extra, angles, r2)])
        return self._grown(rows, axis, angles, grow, hem, low, paint, density, reshape)

    def _armhole(self, origin, d):
        """Stops at the shoulder where the arm has been taken off."""
        side = np.abs(d[:, 0])
        return np.where(side > 0.05, (self.wide - 0.16 * self.u) / np.maximum(side, 0.05), 99)

    def _grown(self, rows, axis, angles, grow, hem, low, paint, density, reshape):
        heights = rows[..., 1].mean(axis=1)
        share = (heights - heights[-1]) / (heights[0] - heights[-1])
        out = []
        for row, s in zip(rows, share):
            g = np.broadcast_to(grow(angles, s) if callable(grow) else grow, (len(angles),))
            if hem is not None:
                g = g + hem * (1 - s) ** 3
            out.append(row + outward(angles) * g[:, None])
        out = np.array(out)
        if reshape is not None:
            out = reshape(out, angles, share)
        self.last = out
        self.hole = out[0]
        return sheet(out, paint, density)

    def throat(self, paint):
        """Skin between the neck and the neck hole of what is worn. It stays still when the head turns."""
        hole = self.hole
        middle = np.array([0, self.neck[1] + 0.03, self.neck[2] + 0.02])
        d = hole - middle
        d[:, 1] = 0
        d = d / np.linalg.norm(d, axis=1, keepdims=True)
        r = fill_ring(tailor.reach(self.skin, middle, d[:-1], 1.2 * self.u))
        inner = middle + d * np.append(r, r[0])[:, None] * 0.985
        rim, lower = hole - d * 0.004 - (0, 0.004, 0), hole - d * 0.012 - (0, 0.05, 0)  # and on, behind the cloth

        def under_the_chin(c):
            paint(c)
            c.tint(0.76, 1 - smooth(c.v, 0.0, 0.75))

        return sheet(np.array([inner, inner * 0.45 + rim * 0.55 - (0, 0.02, 0), rim, lower]), under_the_chin)

    def hips(self, paint, grow=0.03, n=20, top=None, density=1.0, closed=True, front=()):
        """From the waist down to between the legs."""
        axis = np.array([0, 0, (self.axis[2] + self.body.joints["LeftHip"][2]) / 2])
        top = self.waist + 0.04 if top is None else top
        low = self.hip - 0.42 * self.u * 1.6
        angles = around(n, front)
        spots = [((0, y, axis[2]), 0.0) for y in np.linspace(top, self.hip - 0.1 * self.u, 5)]
        r = rings_of(self.trunk, spots, angles, 4 * self.u, drape=1.0, limit=lambda o, d: np.full(len(d), 2.6 * self.u))
        rows = place(spots, angles, r)
        last = rows[-1] + outward(angles) * 0
        rows = [*rows]
        for k, y in ((0.93, self.hip - 0.35 * self.u), (0.62, low), (0.02, low - 0.05)):
            ring = np.array([0, 0, axis[2]]) + (last - np.array([0, 0, axis[2]])) * np.array([k, 0, k])
            ring[:, 1] = y
            rows.append(ring)
        rows = np.array(rows)
        g = np.broadcast_to(grow(angles, 0) if callable(grow) else grow, (len(angles),))[:, None]
        rows[:-3] += outward(angles) * g
        rows[-3:-1] += outward(angles) * 0.6 * g
        lid = dome(rows[0], (0, rows[0, 0, 1], axis[2]), 1, steps=(40, 15), size=0.94)
        return sheet(np.concatenate([lid, rows]), paint, density)

    def _limb(self, tree, side, a, b, spread, paint, grow, n, steps, cap, density, low=None, extra=None, most=1.5):
        j = self.body.joints
        top, end = j[side + a].copy(), j[side + b].copy()
        end[1] = end[1] - (0.02 if b == "Wrist" else 0) if low is None else low
        x = top[0]
        spots = [((x, y, top[2] + (end[2] - top[2]) * (top[1] - y) / (top[1] - end[1])), 0.0) for y in np.linspace(top[1], end[1], steps)]
        angles = around(n)
        r = rings_of(tree, spots, angles, most * self.u, drape=0.7, limit=spread)
        rows = place(spots, angles, r)
        share = np.linspace(1, 0, steps)
        for i, s in enumerate(share):
            g = grow(s) if callable(grow) else grow
            rows[i] += outward(angles) * g
        if extra is not None:
            rows = np.concatenate([rows, extra(rows[-1], angles)])
        if cap:
            rows = np.concatenate([dome(rows[0], top, 1, size=cap), rows])
        return rows, angles, spots

    def upper_arm(self, side, paint, grow=0.03, n=10, steps=5, low=None, density=1.0, skin=False, extra=None):
        """The shoulder is part of it, so that it closes when the arm is raised."""
        j = self.body.joints
        top = j[side + "Shoulder"]
        tree = self.skin if skin else self.cloth
        rows, angles, _ = self._limb(tree, side, "Shoulder", "Elbow", lambda o, d: np.full(len(d), 0.66 * self.u), paint, grow, n, steps, 0, density, low, extra, most=1.2)
        spots = [(tuple(top), math.radians(a)) for a in (80, 52, 25)]
        sign = -1 if side == "Left" else 1
        # Towards the body it stays inside the torso
        r = rings_of(tree, spots, angles, 1.2 * self.u, drape=0.7, limit=lambda o, d: 0.78 * self.u - 0.3 * self.u * smooth(-d[:, 0] * sign, 0.0, 0.7))
        cap = place(spots, angles, r + (grow(1) if callable(grow) else grow))
        return sheet(np.concatenate([cap, rows]), paint, density)

    def lower_arm(self, side, paint, grow=0.03, n=10, steps=5, low=None, density=1.0, skin=False, cap=1.0, extra=None):
        tree = self.skin if skin else self.cloth
        rows, _, _ = self._limb(tree, side, "Elbow", "Wrist", lambda o, d: np.full(len(d), 0.62 * self.u), paint, grow, n, steps, cap, density, low, extra, most=1.0)
        return sheet(rows, paint, density)

    def _between_legs(self, side):
        sign = -1 if side == "Left" else 1
        x = abs(self.body.joints[side + "Hip"][0])

        def limit(origin, d):
            inward = np.maximum(-d[:, 0] * sign, 0)  # towards the other leg
            return np.minimum(np.where(inward > 0.05, (x - 0.02) / np.maximum(inward, 0.05), 99), 1.35 * self.u)

        return limit

    def upper_leg(self, side, paint, grow=0.03, n=12, steps=6, density=1.0, skin=False, low=None, extra=None):
        tree = self.skin if skin else self.cloth
        rows, _, _ = self._limb(tree, side, "Hip", "Knee", self._between_legs(side), paint, grow, n, steps, 0.9, density, low, extra, most=1.6)
        return sheet(rows, paint, density)

    def lower_leg(self, side, paint, grow=0.03, n=12, steps=6, density=1.0, skin=False, low=None, extra=None):
        tree = self.skin if skin else self.cloth
        rows, _, _ = self._limb(tree, side, "Knee", "Ankle", lambda o, d: np.full(len(d), 1.0 * self.u), paint, grow, n, steps, 1.0, density, low, extra, most=1.2)
        return sheet(rows, paint, density)

    def shoe(self, side, paint, length=0.0, wide=1.0, high=1.0, sole=0.05, toe=0.9, shaft=0.16, density=1.0):
        """Heel to toe, with a sole that stands out a little. paint sees the sole where v is below 0.2."""
        body = self.body
        s = side[0].lower()
        foot = body.part_weight(f"foot_{s}", f"ball_{s}") > 0.6
        used = np.unique(body.faces("body", foot))
        p = body.points[used]
        x = (p[:, 0].min() + p[:, 0].max()) / 2
        heel, tip = p[:, 2].max() + 0.05, p[:, 2].min() - 0.07 - length
        half = (p[:, 0].max() - p[:, 0].min()) / 2 * wide + 0.02
        ankle = body.joints[side + "Ankle"]
        tall = (ankle[1] + shaft) * high
        #          how far along, width, height, how far the top leans to the middle
        profile = [(0.0, 0.52, 0.80), (0.05, 0.72, 0.98), (0.2, 0.80, 1.0), (0.36, 0.82, 0.92), (0.5, 0.9, 0.66), (0.66, 1.0, 0.50), (0.82, 0.96, 0.42 * toe / 0.9), (0.94, 0.74, 0.36 * toe / 0.9), (1.0, 0.42, 0.24 * toe / 0.9)]
        rows = []
        for t, w, h in profile:
            z = heel + (tip - heel) * t
            w, h = half * w, max(tall * h, sole + 0.06)
            ring = []
            for a in np.linspace(0, 2 * PI, 15):  # from under the foot, up its left side, over it, and down
                c, d = -math.sin(a), -math.cos(a)
                px = math.copysign(abs(c) ** 0.72, c) * w
                py = h / 2 + math.copysign(abs(d) ** 0.62, d) * h / 2
                out = 1.09 if py < sole * 1.1 else (1.0 if py < h * 0.5 else 1 - 0.28 * (py / h - 0.5))
                ring.append((x + px * out, max(py, 0), z))
            rows.append(ring)
        first = [[(x, tall * 0.4, heel - 0.01)] * 15]
        last = [[(x, tall * 0.1 + 0.03, tip + 0.012)] * 15]
        return sheet(np.array(first + rows + last), paint, density, flip=True)


# --------------------------------------------------------------------------------------------- skin and hair


def line_mask(x, y, points, width):
    """1 on a line through points, 0 from `width` away."""
    far = np.full(x.shape, 9.0, dtype=np.float32)
    for (ax, ay), (bx, by) in zip(points, points[1:]):
        dx, dy = bx - ax, by - ay
        t = np.clip(((x - ax) * dx + (y - ay) * dy) / max(dx * dx + dy * dy, 1e-9), 0, 1)
        far = np.minimum(far, np.hypot(x - ax - t * dx, y - ay - t * dy))
    return 1 - smooth(far, 0, width)


def face_paint(skin, lips=(150, 88, 76), brows=(60, 46, 36), brow=0.9, brow_wide=1.0, brow_up=0.0, stubble=0.0, stubble_colour=(84, 84, 86),
               old=0.5, bags=0.5, red=0.35, spots=0.2, scalp=None, hairline=None, wet=0.0, pale=0.0, seed=1, also=None, lashes=1.0):
    """How a face is coloured. old: wrinkles. bags: tired eyes. scalp: hair colour under the hair, inside `hairline`."""

    def paint(c):
        x, y = c.at
        g, nose_y, mouth_y, mouth_x = c.gap, c.nose_y, c.mouth_y, c.mouth_x
        a = np.abs(x)
        front = smooth(-c.n[..., 2], -0.1, 0.35) * smooth(-c.p[..., 2], -0.4 * g, 0.4 * g)
        tone = noise(c.p, 3.2, seed, 4)
        fine = noise(c.p, 26, seed + 3, 3)
        spot = lambda px, py, wx, wy: np.exp(-(((a - px) / wx) ** 2 + ((y - py) / wy) ** 2)) * front
        c.coat(rgb(*skin), rough=0.6)
        c.tint(0.95 + 0.1 * tone)
        c.coat(rgb(*skin) * np.array([0.84, 0.86, 0.8]), smooth(noise(c.p, 7, seed + 8, 3), 0.5, 0.8) * 0.12)
        # Blood under the skin: nose, cheeks, ears, lids. Bone shows paler
        warm = rgb(*skin) * np.array([1.0, 0.7, 0.64])
        ear = smooth(a, 1.2, 1.4) * bump(y, -0.2, 0.6)
        c.coat(warm, np.clip(spot(0, nose_y, 0.24, 0.2) * 0.6 + spot(0.78, nose_y + 0.12, 0.46, 0.36) * 0.42 * (0.7 + 0.6 * tone) + ear * 0.8 + c.more["lids"] * 0.4, 0, 1) * red * (1 - pale))
        c.coat(np.minimum(rgb(*skin) * 1.12, 1), (spot(0, 0.95, 0.6, 0.35) + spot(0, nose_y + 0.4, 0.07, 0.3)) * 0.35)
        c.tint(0.88, spot(0.85, nose_y - 0.4, 0.28, 0.35) * old)  # hollow cheeks
        # Tired eyes: dark round the socket, and a bag below
        c.coat(rgb(*skin) * np.array([0.62, 0.5, 0.52]), np.clip(spot(0.5, 0.1, 0.3, 0.1) * 0.5 + spot(0.42, -0.15, 0.3, 0.12) * 0.9, 0, 1) * (0.2 + 0.55 * bags))
        bag = line_mask(a, y, [(0.24, -0.2), (0.42, -0.31), (0.62, -0.3), (0.76, -0.2)], 0.08) * front
        c.tint(0.92, bag * bags)
        c.lift(-0.006 * bag * bags)
        c.lift(0.007 * spot(0.5, -0.22, 0.22, 0.06) * bags)
        # Lines of age: mostly shape, little colour
        wave = 0.05 * np.sin(x * 4 + seed) + 0.09 * (noise(c.p, 4, seed + 11, 2) - 0.5)
        broken = smooth(noise(c.p, 6, seed + 12, 2), 0.3, 0.6)
        lines = 0
        for k, up in enumerate((0.78, 0.96, 1.14)):
            lines = np.maximum(lines, line_mask(x, y + wave, [(-0.62, up - 0.05), (-0.25, up + 0.02), (0.25, up + 0.02), (0.62, up - 0.05)], 0.05) * (0.9 - 0.2 * k) * broken)
        fold = line_mask(a, y, [(0.31, nose_y + 0.04), (0.42, nose_y - 0.16), (mouth_x + 0.02, mouth_y + 0.12), (mouth_x + 0.04, mouth_y - 0.1)], 0.075)
        crow = 0
        for up in (0.10, -0.02, -0.14):
            crow = np.maximum(crow, line_mask(a, y, [(0.86, up * 0.5 - 0.02), (1.08, up * 1.7 - 0.02)], 0.03))
        frown = line_mask(a, y, [(0.1, 0.28), (0.09, 0.44)], 0.05)
        mouth_end = line_mask(a, y, [(mouth_x - 0.05, mouth_y - 0.06), (mouth_x + 0.0, mouth_y - 0.3)], 0.05)
        neck = smooth(-y, 1.95, 2.3) * bump((y * 3.0 + 0.5 * noise(c.p, 3, seed + 4, 2)) % 1, 0.5, 0.2) * 0.6
        c.lift(-0.007 * np.clip(lines * 0.8 + fold * 0.6 + crow * 0.35 + frown * 0.4 + mouth_end * 0.5 + neck, 0, 1) * old * np.maximum(front, neck))
        c.tint(0.93, np.clip(lines * 0.7 + fold + crow * 0.4 + frown * 0.6 + mouth_end * 0.7, 0, 1) * min(old, 1.0) * 0.8 * front)
        # Pores and small unevenness
        c.lift(0.0014 * (noise(c.p, 70, seed + 21, 2) - 0.5) * 2 + 0.003 * (fine - 0.5))
        c.coat(rgb(*skin) * np.array([0.7, 0.58, 0.5]), smooth(noise(c.p, 15, seed + 31, 2), 0.72, 0.84) * spots * 0.6 * front)
        # Lips, the upper one in its own shadow, and the line between them: dark in the middle, gone at the ends
        lip = smooth(c.more["lips"], 0.25, 0.8)
        c.coat(rgb(*lips), lip * 0.72, rough=0.42)
        c.tint(0.9, lip * smooth(y, mouth_y - 0.01, mouth_y + 0.03))
        c.lift(-0.001 * np.maximum(ridges(c.p, (40, 3, 3), seed + 41, 1), 0) * lip)
        c.coat(rgb(*lips) * 0.45, bump(y, c.lip_line(x), 0.035) * (1 - smooth(a, mouth_x * 0.7, mouth_x * 1.05)) * front * 0.75)
        c.tint(0.93, spot(0, mouth_y - 0.21, 0.26, 0.05))
        # Beard shadow
        if stubble:
            jaw = smooth(-y, -nose_y + 0.12, -nose_y + 0.34) * (1 - smooth(-y, 1.75, 2.15)) * smooth(-c.p[..., 2], -1.1 * g, -0.4 * g)
            side = smooth(a, 0.86, 1.05) * bump(y, nose_y, 0.7) * smooth(-c.p[..., 2], -0.8 * g, 0.0)
            area = np.clip(jaw * (1 - 0.5 * spot(0.75, nose_y - 0.1, 0.4, 0.4)) + side * 0.8, 0, 1) * (1 - smooth(lip, 0.1, 0.5))
            area = area * (0.75 + 0.25 * noise(c.p, 5, seed + 52, 2))
            hairs = smooth(noise(c.p, (95, 60, 95), seed + 51, 2), 0.4, 0.7)
            c.coat(rgb(*skin) * 0.62 + rgb(*stubble_colour) * 0.25, area * stubble * (0.45 + 0.55 * hairs), rough=0.75)
        # Brows: full at the nose, thin at the temple, in single hairs that lie along them
        line = [(0.13, 0.245), (0.32, 0.325), (0.56, 0.37), (0.74, 0.325), (0.93, 0.225)]
        px, py = np.array(line).T
        middle = np.interp(a, px, py) + brow_up
        half = np.interp(a, [0.09, 0.17, 0.4, 0.7, 0.97], [0.02, 0.062, 0.068, 0.045, 0.008]) * brow_wide
        lean = np.interp(a, [0.1, 0.35, 0.9], [2.2, 0.7, -0.25])  # how steeply the hairs rise
        hairs = noise(np.stack([(y - lean * a) * 1.0, a * 0.35 + y * 0.35, x * 0], axis=-1), (46, 7, 1), seed + 61, 2)
        within = 1 - smooth(np.abs(y - middle) / np.maximum(half, 1e-3), 0.35, 1.45)
        within = within * smooth(a, 0.08, 0.2) * (1 - smooth(a, 0.86, 1.0))
        c.coat(rgb(*brows), np.clip(within * (0.45 + 1.0 * hairs), 0, 1) * brow * 0.92 * front, rough=0.85)
        c.lift(0.004 * within * (hairs - 0.3) * front)
        # The edge of the lids, with lashes
        lid = line_mask(a, y, [(0.27, -0.03), (0.38, 0.06), (0.54, 0.085), (0.69, 0.05), (0.80, -0.03)], 0.045) * front
        c.coat(rgb(48, 34, 30), lid * (0.6 + 0.25 * smooth(a, 0.4, 0.8)) * lashes)
        crease = line_mask(a, y, [(0.26, 0.06), (0.4, 0.155), (0.56, 0.175), (0.74, 0.12), (0.86, 0.02)], 0.045) * front
        c.tint(0.86, crease)
        low = line_mask(a, y, [(0.30, -0.08), (0.5, -0.125), (0.74, -0.06)], 0.03) * front
        c.coat(rgb(*skin) * np.array([0.72, 0.5, 0.46]), low * 0.45, rough=0.35)
        if hairline is not None and scalp is not None:
            k = hairline(c)
            strands = noise(c.p, (80, 11, 80), seed + 71, 2)
            c.coat(rgb(*scalp), smooth(k + (strands - 0.5) * 0.9 * (1 - k), 0.2, 0.85) * 0.94, rough=0.8)
        if wet:
            c.rough = c.rough * (1 - 0.6 * wet)
            c.tint(1 - 0.1 * wet)
        if also:
            also(c)

    return paint


def hand_paint(skin, old=0.4, dirt=0.0, red=0.3, seed=3):
    def paint(c):
        c.coat(rgb(*skin), rough=0.62)
        c.tint(0.84 + 0.3 * noise(c.p, 8, seed, 4))
        c.coat(rgb(*skin) * np.array([1.0, 0.66, 0.58]), c.more["knuckles"] * (red + 0.15))
        c.lift(-0.008 * ridges(c.p, (4, 30, 4), seed + 1, 2) * c.more["knuckles"] * old)
        veins = smooth(ridges(c.p, (11, 3.5, 11), seed + 2, 1), 0.7, 0.98)
        c.lift(0.008 * veins * old)
        c.coat(rgb(*skin) * np.array([0.82, 0.86, 0.9]), veins * 0.25 * old)
        c.coat(rgb(214, 176, 158), smooth(c.more["nails"], 0.55, 0.8) * smooth(c.n[..., 0] * np.sign(c.x), -0.2, 0.3) * 0.6, rough=0.35)
        if dirt:
            c.dirt(dirt, rgb(38, 32, 28), 9, seed + 5)
            c.coat(rgb(30, 26, 24), smooth(ridges(c.p, 22, seed + 6, 2), 0.7, 0.95) * dirt * 0.8)

    return paint


def skin_paint(skin, old=0.4, hair=0.0, dirt=0.0, seed=7, tan=0.0):
    """Arms and legs."""

    def paint(c):
        c.coat(rgb(*skin), rough=0.62)
        c.tint(0.86 + 0.28 * noise(c.p, 4, seed, 4))
        veins = smooth(ridges(c.p, (6, 2, 6), seed + 2, 2), 0.78, 0.98)
        c.lift(0.006 * veins * old)
        c.coat(rgb(*skin) * np.array([0.8, 0.86, 0.92]), veins * 0.3 * old)
        c.lift(0.002 * noise(c.p, 60, seed + 3, 2))
        if hair:
            c.coat(rgb(70, 52, 40), smooth(noise(c.p, (70, 16, 70), seed + 4, 2), 0.4, 0.9) * hair * 0.5)
        if dirt:
            c.dirt(dirt, rgb(36, 31, 27), 5, seed + 5)

    return paint


def hair_paint(colour, other=None, grey=0.3, shine=0.55, flow=(78, 3), wet=0.0, seed=11, edge=0.9):
    """Strands run down the patch. other is the colour of the lighter strands."""
    other = other or tuple(min(255, int(k * 1.7 + 24)) for k in colour)

    def paint(c):
        at = np.stack([c.su, c.sv, c.u * 0], axis=-1)
        warp = noise(c.p, 3, seed + 9, 2) * 0.35
        at[..., 0] += warp
        fine, broad = noise(at, (flow[0], flow[1], 1), seed, 2), noise(at, (flow[0] / 4, flow[1] / 2, 1), seed + 1, 2)
        c.coat(rgb(*colour), rough=1 - shine * 0.62)
        c.coat(rgb(*other), smooth(broad * 0.6 + fine * 0.5, 0.62 - 0.35 * grey, 0.95 - 0.35 * grey) * min(1, grey * 1.4))
        c.coat(rgb(*colour), smooth(c.v, 0.72, 1.0) * edge * (0.5 + 0.5 * fine))  # like the scalp where it begins
        c.tint(0.62 + 0.76 * fine)
        c.lift(0.016 * (broad - 0.5) + 0.009 * (fine - 0.5))
        c.rough = np.clip(c.rough + (fine - 0.5) * 0.3 - wet * 0.35, 0.12, 1)

    return paint


def hair(head, body, paint, line, thick, n=30, m=9, density=1.0, edge=0.6):
    """A cap of hair. line(angle) is how low it reaches, in degrees above the middle of the head; thick(angle, t) how
    thick it is, t from 0 on top to 1 at the edge. edge: how much thinner it gets there."""
    tree = body.tree(body.faces("body", body.part_weight("head", "neck_01") > 0.3))
    angles = around(n)
    centre = head.centre + (0, 0.1 * head.gap, 0.0)
    rows = []
    for i in range(m + 1):
        t = i / m
        low = np.array([line(a) + 1.6 * math.sin(a * 11 + 1) + 1.1 * math.sin(a * 7) for a in angles])  # never cut with a ruler
        up = np.radians(89.5 + (low - 89.5) * t)
        d = outward(angles) * np.cos(up)[:, None] + np.stack([up * 0, np.sin(up), up * 0], axis=1)
        r = fill_ring(tailor.reach(tree, centre, d[:-1], 3 * head.gap))
        r = np.append(r, r[0])
        top = np.mean([thick(a, 0) for a in angles[:-1]])
        off = np.array([top + (thick(a, t) - top) * smooth(t, 0, 0.35) for a in angles]) * (1 - edge * smooth(t, 0.55, 1.0))
        if i == 0:
            r = r * 0 + r.mean()
        if i == m:
            off = off * 0 - 0.012
        rows.append(centre + d * (r + off)[:, None])
    return sheet(np.array(rows), paint, density)


def fill_ring(r):
    return tailor.fill_gaps(r, 1.0)
