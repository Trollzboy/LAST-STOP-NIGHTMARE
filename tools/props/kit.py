"""Modelling helpers.

Everything is written in Roblox's axes and units: X right, Y up, Z towards the viewer, in studs,
measured from the centre of the map part the prop replaces. Conversion to Blender happens in one place.
"""

import math
from contextlib import contextmanager

import bpy  # isort: skip (it makes the next ones available)
import bmesh
from mathutils import Matrix, Vector

TO_BLENDER = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))


def move(x=0, y=0, z=0, rx=0, ry=0, rz=0, s=1):
    """A transform: scale, then turn (degrees, X then Z then Y), then move."""
    turn = (
        Matrix.Rotation(math.radians(ry), 4, "Y")
        @ Matrix.Rotation(math.radians(rz), 4, "Z")
        @ Matrix.Rotation(math.radians(rx), 4, "X")
    )
    scale = Matrix.Diagonal((*(s if isinstance(s, tuple) else (s, s, s)), 1))
    return Matrix.Translation((x, y, z)) @ turn @ scale


def rounded(w, h, r, steps=3):
    """A rounded rectangle around the origin, anticlockwise."""
    points = []
    for cx, cy, start in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        for i in range(steps + 1):
            a = math.radians(start + 90 * i / steps)
            points.append((cx * (w / 2 - r) + r * math.cos(a), cy * (h / 2 - r) + r * math.sin(a)))
    return points


def curve(points, steps=6):
    """A smooth line through the points (Catmull-Rom)."""
    p = [Vector(q) for q in points]
    p = [2 * p[0] - p[1], *p, 2 * p[-1] - p[-2]]
    out = []
    for i in range(1, len(p) - 2):
        a, b, c, d = p[i - 1 : i + 3]
        for k in range(steps):
            t = k / steps
            out.append(
                0.5
                * (
                    2 * b
                    + (c - a) * t
                    + (2 * a - 5 * b + 4 * c - d) * t * t
                    + (3 * b - a - 3 * c + d) * t * t * t
                )
            )
    out.append(p[-2])
    return out


class Mesh:
    """Collects shapes, each with a named material."""

    def __init__(self):
        self.verts, self.faces, self.mats, self.open_faces = [], [], [], set()
        self._now = Matrix.Identity(4)

    @contextmanager
    def at(self, *args, **kwargs):
        """Everything drawn inside the block is moved. Takes a matrix, or what move() takes."""
        before = self._now
        self._now = before @ (args[0] if args and isinstance(args[0], Matrix) else move(*args, **kwargs))
        yield self
        self._now = before

    def add(self, verts, faces, mat, is_open=False):
        base = len(self.verts)
        self.verts += [self._now @ Vector(v) for v in verts]
        flipped = self._now.determinant() < 0
        for f in faces:
            if is_open:
                self.open_faces.add(len(self.faces))
            self.faces.append([base + i for i in (reversed(f) if flipped else f)])
            self.mats.append(mat)

    # ------------------------------------------------------------- shapes

    def box(self, c, size, mat, chamfer=0, taper=(1, 1)):
        """A box around c. chamfer cuts every edge; taper scales the top in X and Z."""
        hx, hy, hz = (s / 2 for s in size)

        def out(x, y, z):
            if y > 0:
                x, z = x * taper[0], z * taper[1]
            return (c[0] + x, c[1] + y, c[2] + z)

        signs = [(x, y, z) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
        if chamfer <= 0:
            verts = [out(x * hx, y * hy, z * hz) for x, y, z in signs]
            faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
            return self.add(verts, faces, mat)
        k, verts = chamfer, []
        for x, y, z in signs:
            verts.append(out(x * hx, y * (hy - k), z * (hz - k)))
            verts.append(out(x * (hx - k), y * hy, z * (hz - k)))
            verts.append(out(x * (hx - k), y * (hy - k), z * hz))
        at = {s: i * 3 for i, s in enumerate(signs)}
        faces = []
        for axis in range(3):
            u, v = (axis + 1) % 3, (axis + 2) % 3
            for side in (-1, 1):
                ring = []
                for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    s = [0, 0, 0]
                    s[axis], s[u], s[v] = side, a, b
                    ring.append(at[tuple(s)] + axis)
                faces.append(ring if side > 0 else ring[::-1])
            for a in (-1, 1):
                for b in (-1, 1):
                    s0, s1 = [0, 0, 0], [0, 0, 0]
                    s0[axis], s0[u], s0[v] = -1, a, b
                    s1[axis], s1[u], s1[v] = 1, a, b
                    i, j = at[tuple(s0)], at[tuple(s1)]
                    quad = [i + u, j + u, j + v, i + v]
                    faces.append(quad if a * b < 0 else quad[::-1])
        for s in signs:
            i = at[s]
            faces.append((i, i + 1, i + 2) if s[0] * s[1] * s[2] > 0 else (i + 2, i + 1, i))
        self.add(verts, faces, mat)

    def prism(self, outline, a, b, mat, axis="z", top=None):
        """An outline pushed from a to b along an axis. top is another outline for the far end.

        The outline is (x, y) for z, (z, y) for x and (x, z) for y.
        """
        top = top or outline
        place = {
            "z": lambda p, d: (p[0], p[1], d),
            "x": lambda p, d: (d, p[1], p[0]),
            "y": lambda p, d: (p[0], d, p[1]),
        }[axis]
        n = len(outline)
        verts = [place(p, a) for p in outline] + [place(p, b) for p in top]
        faces = [list(range(n))[::-1], list(range(n, 2 * n))]
        faces += [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
        self.add(verts, faces, mat)

    def loft(self, rings, mat, caps=True, closed=True):
        """A skin over rings of points, all the same length."""
        n = len(rings[0])
        verts = [p for ring in rings for p in ring]
        faces = []
        for r in range(len(rings) - 1):
            for i in range(n if closed else n - 1):
                j = (i + 1) % n
                faces.append((r * n + i, r * n + j, (r + 1) * n + j, (r + 1) * n + i))
        if caps:
            faces.append(list(range(n))[::-1])
            faces.append([(len(rings) - 1) * n + i for i in range(n)])
        self.add(verts, faces, mat, is_open=not caps or not closed)

    def lathe(self, profile, mat, c=(0, 0, 0), n=16):
        """A shape turned around a vertical line. The profile is (radius, height), bottom to top."""
        rings = []
        for r, y in profile:
            rings.append(
                [
                    (
                        c[0] + max(r, 0.0005) * math.cos(-math.tau * i / n),
                        c[1] + y,
                        c[2] + max(r, 0.0005) * math.sin(-math.tau * i / n),
                    )
                    for i in range(n)
                ]
            )
        self.loft(rings, mat)

    def cylinder(self, a, b, r, mat, r2=None, n=12):
        self.tube([a, b], r, mat, n=n, r2=r2)

    def tube(self, points, r, mat, n=8, r2=None):
        """A round pipe along points. r may be a list, one per point."""
        p = [Vector(q) for q in points]
        radii = r if isinstance(r, (list, tuple)) else [r] * len(p)
        if r2 is not None:
            radii = [r, r2]
        rings, side = [], None
        for i, q in enumerate(p):
            forward = (p[min(i + 1, len(p) - 1)] - p[max(i - 1, 0)]).normalized()
            if side is None:
                side = forward.cross(Vector((0, 1, 0) if abs(forward.y) < 0.9 else (1, 0, 0))).normalized()
            side = (side - forward * side.dot(forward)).normalized()
            up = side.cross(forward)
            rings.append(
                [
                    q + (side * math.cos(math.tau * k / n) + up * math.sin(math.tau * k / n)) * radii[i]
                    for k in range(n)
                ]
            )
        self.loft([[tuple(v) for v in ring] for ring in rings], mat)

    def recess(self, c, size, inner, depth, mat, inside=None, floor=None):
        """A frame facing +Z with a sunken middle: c is the middle of the front, inner the hole."""
        w, h = size[0] / 2, size[1] / 2
        (ix, iy), iw, ih = inner[0], inner[1] / 2, inner[2] / 2
        outer = [(-w, -h), (w, -h), (w, h), (-w, h)]
        hole = [(ix - iw, iy - ih), (ix + iw, iy - ih), (ix + iw, iy + ih), (ix - iw, iy + ih)]
        verts = [(c[0] + x, c[1] + y, c[2]) for x, y in outer + hole]
        verts += [(c[0] + x, c[1] + y, c[2] - depth) for x, y in hole]
        ring = [(i, (i + 1) % 4, 4 + (i + 1) % 4, 4 + i) for i in range(4)]
        self.add(verts, ring, mat, is_open=True)
        walls = [(4 + i, 4 + (i + 1) % 4, 8 + (i + 1) % 4, 8 + i) for i in range(4)]
        self.add(verts, walls, inside or mat, is_open=True)
        self.add(verts, [(8, 9, 10, 11)], floor or inside or mat, is_open=True)

    def sheet(self, corners, mat):
        """One flat face, for cut-out textures."""
        self.add(corners, [(0, 1, 2, 3)], mat, is_open=True)

    # ------------------------------------------------------------- output

    def build(self, name, materials, smooth_angle=38):
        """Turns the shapes into a Blender object. materials maps names to Blender materials."""
        used = sorted(set(self.mats))
        data = bpy.data.meshes.new(name)
        data.from_pydata([tuple(TO_BLENDER @ v) for v in self.verts], [], self.faces)
        for m in used:
            data.materials.append(materials[m])
        data.polygons.foreach_set("material_index", [used.index(m) for m in self.mats])
        bm = bmesh.new()
        bm.from_mesh(data)
        bm.faces.ensure_lookup_table()
        solid = [f for i, f in enumerate(bm.faces) if i not in self.open_faces]
        bmesh.ops.recalc_face_normals(bm, faces=solid)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
        bmesh.ops.dissolve_degenerate(bm, dist=1e-5, edges=bm.edges)
        bm.to_mesh(data)
        bm.free()
        data.shade_smooth()
        data.set_sharp_from_angle(angle=math.radians(smooth_angle))
        ob = bpy.data.objects.new(name, data)
        bpy.context.scene.collection.objects.link(ob)
        return ob


def carve(mesh, cutter):
    """The mesh with the cutter's shape taken out of it. The new surfaces keep the cutter's materials."""
    names = sorted(set(mesh.mats) | set(cutter.mats))
    materials = {n: bpy.data.materials.new("cut_" + n) for n in names}
    a, b = mesh.build("cut_a", materials), cutter.build("cut_b", materials)
    cut = a.modifiers.new("cut", "BOOLEAN")
    cut.object, cut.operation, cut.solver, cut.material_mode = b, "DIFFERENCE", "EXACT", "TRANSFER"
    result = a.evaluated_get(bpy.context.evaluated_depsgraph_get())
    data = result.to_mesh()
    back = TO_BLENDER.inverted()
    out = Mesh()
    out.verts = [back @ v.co for v in data.vertices]
    out.faces = [list(f.vertices) for f in data.polygons]
    out.mats = [data.materials[f.material_index].name.split(".")[0][4:] for f in data.polygons]
    result.to_mesh_clear()
    for ob in (a, b):
        bpy.data.objects.remove(ob)
    for m in materials.values():
        bpy.data.materials.remove(m)
    return out
