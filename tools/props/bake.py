"""Unwraps props, bakes their materials into one set of textures, and measures the result.

The game's mesh is the low model. What it is baked from is a copy of that plus the fine details
(screws, louvres, seams), which only ever exist in the textures.
"""

import math
import os

import bpy  # isort: skip (it makes the next ones available)
import bmesh
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from scipy.ndimage import distance_transform_edt

import kit
import shade

BLACK = (0, 0, 0, 1)


class Piece:
    """Something modelled and baked once.

    low      kit.Mesh that ships
    detail   kit.Mesh that is only baked
    beside   transforms of its own copies that touch it in the finished prop, so the shadows are right
    reach    how far details may stand out, in studs
    density  how much of the texture it deserves; 1 is normal
    cut      False keeps faces that nothing can see, and treats undersides like the rest (for single sheets)
    card     True if the mesh is only a see-through card for the detail (leaves, wire); ships with both sides
    bend     function((x, y, z)) -> (x, y, z), applied after baking: bakes flat, ships curved
    paint    (width, height, lies on the floor, function(pixels down, pixels across) -> colour, alpha, roughness,
             height), for flat things that fade at the edges. Only for sets that are printed, not baked
    """

    def __init__(self, name, low, detail=None, beside=(), reach=0.03, density=1.0, cut=True, card=False, bend=None, paint=None):
        self.name, self.low, self.detail, self.beside = name, low, detail, list(beside)
        self.reach, self.density, self.cut, self.card = reach, density, cut and not card, card
        self.bend, self.paint = bend, paint


class Prop:
    """One mesh for the game, put together from pieces: [(piece, transform), ...].

    round_from  lights it as one round shape around this upright line (x, z), as leaves need
    """

    def __init__(self, name, parts, round_from=None):
        self.name, self.round_from = name, round_from
        self.parts = [(parts, kit.move())] if isinstance(parts, Piece) else parts


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.render.threads_mode = "FIXED"
    scene.render.threads = int(os.environ.get("THREADS", os.cpu_count()))
    scene.world = bpy.data.worlds.new("World")
    shade.MATERIALS.clear()
    shade.SHOW.clear()


def select(objects, active):
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objects:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = active


def unwrap(pieces, objects, size, gap):
    """Cuts each mesh into flat pieces and packs all of them into one square."""
    for ob in objects:
        select([ob], ob)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=math.radians(58), island_margin=0.0, correct_aspect=False)
        bpy.ops.object.mode_set(mode="OBJECT")
    select(objects, objects[0])
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.object.mode_set(mode="OBJECT")
    # Less texture where nobody looks: undersides. (A ceiling is all underside, and is looked at.)
    for piece, ob in zip(pieces, objects):
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        uv = bm.loops.layers.uv.active
        lowest = min(v.co.z for v in bm.verts)
        for island in islands(bm, uv):
            under = piece.cut and all(f.normal.z < -0.95 and f.calc_center_median().z < lowest + 0.05 for f in island)
            k = piece.density * (0.15 if under else 1.0)
            for f in island:
                for loop in f.loops:
                    loop[uv].uv *= k
        bm.to_mesh(ob.data)
        bm.free()
    shorten(objects)
    select(objects, objects[0])
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(
        rotate=True, rotate_method="CARDINAL", scale=True, margin_method="FRACTION", margin=gap / size, shape_method="CONCAVE"
    )
    bpy.ops.object.mode_set(mode="OBJECT")


def shorten(objects):
    """Shrinks long strips, or the longest post would decide how sharp everything else can be."""
    opened, total = [], 0.0
    for ob in objects:
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        uv = bm.loops.layers.uv.active
        for island in islands(bm, uv):
            points = [loop[uv].uv for f in island for loop in f.loops]
            wide = max(p.x for p in points) - min(p.x for p in points)
            high = max(p.y for p in points) - min(p.y for p in points)
            total += wide * high
            opened.append((ob, bm, uv, island, max(wide, high)))
    side = math.sqrt(total / 0.72)
    for ob, bm, uv, island, long in opened:
        if long > side * 0.8:
            for f in island:
                for loop in f.loops:
                    loop[uv].uv *= side * 0.8 / long
    for bm, ob in {id(bm): (bm, ob) for ob, bm, *_ in opened}.values():
        bm.to_mesh(ob.data)
        bm.free()


def islands(bm, uv):
    """Groups of faces joined in the unwrapping."""
    bm.faces.ensure_lookup_table()
    seen, out = set(), []
    for start in bm.faces:
        if start.index in seen:
            continue
        seen.add(start.index)
        group, queue = [], [start]
        while queue:
            f = queue.pop()
            group.append(f)
            for loop in f.loops:
                a, b = loop[uv].uv, loop.link_loop_next[uv].uv
                for other in loop.link_loops:
                    f2 = other.face
                    if f2.index in seen:
                        continue
                    c, d = other[uv].uv, other.link_loop_next[uv].uv
                    if (a - d).length < 1e-5 and (b - c).length < 1e-5:
                        seen.add(f2.index)
                        queue.append(f2)
        out.append(group)
    return out


def grow(pixels, filled):
    """Spreads colours past the edges of each piece, so seams do not show from far away."""
    nearest = distance_transform_edt(~filled, return_distances=False, return_indices=True)
    return pixels[tuple(nearest)]


def hidden_faces(piece, ob):
    """Faces no one can ever see, because other parts of the piece or its neighbours cover them."""
    back = kit.TO_BLENDER.inverted()
    verts, faces = [], []
    for t in (kit.move(), *piece.beside):
        place = kit.TO_BLENDER @ t @ back
        base = len(verts)
        verts += [place @ v.co for v in ob.data.vertices]
        faces += [[base + i for i in f.vertices] for f in ob.data.polygons]
    tree = BVHTree.FromPolygons(verts, faces)
    golden = math.pi * (3 - math.sqrt(5))
    rays = []
    for i in range(90):
        z = 1 - 2 * (i + 0.5) / 90
        r = math.sqrt(1 - z * z)
        rays.append(Vector((r * math.cos(golden * i), r * math.sin(golden * i), z)))
    out = []
    for f in ob.data.polygons:
        corners = [ob.data.vertices[i].co for i in f.vertices]
        middle = f.center
        spots = [middle, *(c.lerp(middle, k) for c in corners for k in (0.04, 0.45))]
        toward = [r for r in rays if r.dot(f.normal) > 0.08]
        if not any(tree.ray_cast(p + f.normal * 0.004, r)[0] is None for p in spots for r in toward):
            out.append(f.index)
    return out


def drop_faces(ob, indices):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.faces[i] for i in indices], context="FACES")
    bm.to_mesh(ob.data)
    bm.free()


def halve(pixels):
    h, w = pixels.shape[:2]
    return pixels.reshape(h // 2, 2, w // 2, 2, -1).mean(axis=(1, 3))


def to_srgb(c):
    c = np.clip(c, 0, 1)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.power(np.maximum(c, 1e-8), 1 / 2.4) - 0.055)


def save(path, pixels):
    from PIL import Image

    data = np.round(np.clip(np.flipud(pixels), 0, 1) * 255).astype(np.uint8)
    if data.shape[2] == 1:
        data = data[..., 0]
    Image.fromarray(data).save(path, optimize=True)


def bake(atlas, props, folder, size=1024, samples=2, cutout=False, gap=4):
    """Bakes everything the props are made of into one set of textures. Returns the finished meshes.

    cutout keeps the background see-through (for leaves and wire).
    """
    scene = bpy.context.scene
    big = size * 2
    materials = shade.MATERIALS
    pieces = list(dict.fromkeys(piece for prop in props for piece, _ in prop.parts))
    lows, sources = [], []
    for i, piece in enumerate(pieces):
        low = piece.low.build(f"{piece.name}_piece", materials)
        near = []
        for mesh in (None if piece.card else piece.low, piece.detail):
            if mesh is None or not mesh.verts:
                continue
            first = mesh.build(f"{piece.name}_from", materials)
            near.append(first)
            for t in piece.beside:
                twin = first.copy()
                scene.collection.objects.link(twin)
                twin.matrix_world = kit.TO_BLENDER @ t @ kit.TO_BLENDER.inverted()
                near.append(twin)
        if piece.cut:
            drop_faces(low, hidden_faces(piece, low))
        for ob in (low, *near):  # apart, so they do not shade each other
            ob.matrix_world.translation.x += i * 100
        lows.append(low)
        sources.append(near)
    bpy.context.view_layer.update()
    unwrap(pieces, lows, big, gap * 2)

    target = bpy.data.materials.new(atlas)
    target.use_nodes = True
    slot = target.node_tree.nodes.new("ShaderNodeTexImage")
    target.node_tree.nodes.active = slot
    for low in lows:
        low.data.materials.clear()
        low.data.materials.append(target)
        low.data.polygons.foreach_set("material_index", [0] * len(low.data.polygons))

    scene.cycles.samples = samples
    scene.cycles.use_denoising = False
    maps = {}
    for channel in ("colour", "finish", "normal"):
        image = bpy.data.images.new(channel, big, big, alpha=True, float_buffer=True)
        image.generated_color = (0, 0, 0, 0)
        image.colorspace_settings.name = "Non-Color"
        slot.image = image
        for show in shade.SHOW.values():
            show("all" if channel == "normal" else channel)
        for low, near, piece in zip(lows, sources, pieces):
            select([*near, low], low)
            bpy.ops.object.bake(
                type="NORMAL" if channel == "normal" else "EMIT",
                use_selected_to_active=True,
                cage_extrusion=piece.reach,
                max_ray_distance=piece.reach * 2 + 0.02,
                margin=0,
                use_clear=False,
                normal_space="TANGENT",
            )
        pixels = np.empty(big * big * 4, dtype=np.float32)
        image.pixels.foreach_get(pixels)
        maps[channel] = pixels.reshape(big, big, 4)
    for show in shade.SHOW.values():
        show("all")

    filled = maps["colour"][..., 3] > 0.5
    alpha = halve(filled.astype(np.float32)[..., None])
    os.makedirs(folder, exist_ok=True)
    colour = to_srgb(halve(grow(maps["colour"][..., :3], filled)))
    if cutout:
        colour = np.concatenate([colour, alpha], axis=2)
    save(f"{folder}/{atlas}_Color.png", colour)
    finish_map = halve(grow(maps["finish"][..., :3], filled))
    save(f"{folder}/{atlas}_Roughness.png", finish_map[..., :1])
    save(f"{folder}/{atlas}_Metalness.png", finish_map[..., 1:2])
    normal = maps["normal"][..., :3] * 2 - 1
    normal[(normal[..., 2] < 0.1) | ~filled] = (0, 0, 1)
    normal = halve(normal)
    normal /= np.maximum(np.linalg.norm(normal, axis=2, keepdims=True), 1e-6)
    save(f"{folder}/{atlas}_Normal.png", normal * 0.5 + 0.5)

    for near in sources:
        for ob in near:
            bpy.data.objects.remove(ob)
    finish(target, atlas, folder, cutout)
    by_piece = {}
    for piece, low in zip(pieces, lows):
        low.matrix_world.identity()
        by_piece[piece] = low
    done = [assemble(prop, by_piece, target) for prop in props]
    for low in lows:
        bpy.data.objects.remove(low)
    print(f"  {atlas}: {size}px, {filled.mean():.0%} of the texture used")
    return done


def printed(atlas, props, folder, size=1024, gap=4):
    """Like bake, but for sheets whose pictures are made of numbers. Only this gives see-through parts that fade."""
    pieces = [piece for prop in props for piece, _ in prop.parts]
    best = None
    for tenth in range(400, 4, -2):  # pixels for each stud, as many as fit
        tall = sorted(pieces, key=lambda p: -p.paint[1] * p.density)
        x = y = row = 0
        places = {}
        for piece in tall:
            w, h = (max(16, int(side * piece.density * tenth / 2)) for side in piece.paint[:2])
            if x + w + 2 * gap > size:
                x, y, row = 0, y + row, 0
            places[piece] = (x + gap, y + gap, w, h)
            x, row = x + w + 2 * gap, max(row, h + 2 * gap)
        if y + row <= size and all(a + w + gap <= size for a, _, w, _ in places.values()):
            best = places
            break
    colour, finish_map = np.zeros((size, size, 4)), np.zeros((size, size, 2))
    normal = np.tile([0.0, 0.0, 1.0], (size, size, 1))
    finish_map[..., 0] = 1
    for piece, (x, y, w, h) in best.items():
        rgb, alpha, rough, height = piece.paint[3](h, w)
        rough = np.broadcast_to(rough, (h, w))
        slope = np.zeros((h, w, 3)) + (0, 0, 1)
        if height is not None:
            slope[..., 0] = -np.gradient(height, axis=1) * 3
            slope[..., 1] = np.gradient(height, axis=0) * 3
            slope /= np.linalg.norm(slope, axis=2, keepdims=True)
        pad = lambda a: np.pad(a, ((gap, gap), (gap, gap), (0, 0)), mode="edge")
        box = np.s_[y - gap : y + h + gap, x - gap : x + w + gap]
        colour[box] = pad(np.concatenate([rgb, alpha[..., None]], axis=2))
        finish_map[box] = pad(np.stack([rough, np.zeros((h, w))], axis=2))
        normal[box] = pad(slope)
    os.makedirs(folder, exist_ok=True)
    save(f"{folder}/{atlas}_Color.png", np.flipud(colour))
    save(f"{folder}/{atlas}_Roughness.png", np.flipud(finish_map[..., :1]))
    save(f"{folder}/{atlas}_Metalness.png", np.flipud(finish_map[..., 1:2]))
    save(f"{folder}/{atlas}_Normal.png", np.flipud(normal * 0.5 + 0.5))

    target = bpy.data.materials.new(atlas)
    target.use_nodes = True
    finish(target, atlas, folder, True)
    by_piece = {}
    for piece, (x, y, w, h) in best.items():
        low = piece.low.build(f"{piece.name}_piece", shade.MATERIALS)
        low.data.materials.clear()
        low.data.materials.append(target)
        low.data.polygons.foreach_set("material_index", [0] * len(low.data.polygons))
        wide, tall, floor, _ = piece.paint
        uv = low.data.uv_layers.new(name="UVMap")
        back = kit.TO_BLENDER.inverted()
        for loop in low.data.loops:
            at = back @ low.data.vertices[loop.vertex_index].co
            u, v = at.x / wide + 0.5, (-at.z if floor else at.y) / tall + 0.5
            uv.data[loop.index].uv = ((x + u * w) / size, 1 - (y + (1 - v) * h) / size)
        by_piece[piece] = low
    done = [assemble(prop, by_piece, target) for prop in props]
    for low in by_piece.values():
        bpy.data.objects.remove(low)
    print(f"  {atlas}: {size}px, {sum(w * h for _, _, w, h in best.values()) / size**2:.0%} of the texture used")
    return done


def shapes(props):
    """The finished meshes without any textures. Takes a second, for checking sizes and places."""
    material = bpy.data.materials.new("plain")
    by_piece = {}
    for piece in dict.fromkeys(piece for prop in props for piece, _ in prop.parts):
        low = piece.low.build(f"{piece.name}_piece", shade.MATERIALS)
        low.data.materials.clear()
        low.data.polygons.foreach_set("material_index", [0] * len(low.data.polygons))
        by_piece[piece] = low
    done = [assemble(prop, by_piece, material) for prop in props]
    for low in by_piece.values():
        bpy.data.objects.remove(low)
    return done


def assemble(prop, by_piece, material):
    """Joins copies of the baked pieces into the mesh that ships. Copies share their bit of texture."""
    bm = bmesh.new()
    for piece, t in prop.parts:
        part = by_piece[piece].data.copy()
        if piece.bend:
            for v in part.vertices:
                v.co = kit.TO_BLENDER @ Vector(piece.bend(kit.TO_BLENDER.inverted() @ v.co))
        place = kit.TO_BLENDER @ t @ kit.TO_BLENDER.inverted()
        part.transform(place)
        if place.determinant() < 0:
            part.flip_normals()
        bm.from_mesh(part)
        if piece.card:
            part.flip_normals()
            bm.from_mesh(part)
        bpy.data.meshes.remove(part)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    data = bpy.data.meshes.new(prop.name)
    bm.to_mesh(data)
    bm.free()
    data.materials.append(material)
    data.shade_smooth()
    data.set_sharp_from_angle(angle=math.radians(38))
    if prop.round_from:
        x, z = prop.round_from
        normals = []
        for v in data.vertices:
            out = Vector((v.co.x - x, v.co.y + z, 0))
            normals.append((out.normalized() + Vector((0, 0, 0.55))).normalized() if out.length > 0.01 else v.normal)
        data.normals_split_custom_set_from_vertices(normals)
    ob = bpy.data.objects.new(prop.name, data)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def finish(material, atlas, folder, cutout):
    """The plain material that ships: four pictures plugged into a Principled shader."""
    tree = material.node_tree
    tree.nodes.clear()
    add = tree.nodes.new
    shader = add("ShaderNodeBsdfPrincipled")
    out = add("ShaderNodeOutputMaterial")
    tree.links.new(shader.outputs[0], out.inputs[0])
    for channel, socket in (("Color", "Base Color"), ("Roughness", "Roughness"), ("Metalness", "Metallic"), ("Normal", None)):
        node = add("ShaderNodeTexImage")
        node.image = bpy.data.images.load(os.path.abspath(f"{folder}/{atlas}_{channel}.png"), check_existing=False)
        if channel != "Color":
            node.image.colorspace_settings.name = "Non-Color"
        if socket:
            tree.links.new(node.outputs[0], shader.inputs[socket])
            if channel == "Color" and cutout:
                tree.links.new(node.outputs[1], shader.inputs["Alpha"])
        else:
            turn = add("ShaderNodeNormalMap")
            tree.links.new(node.outputs[0], turn.inputs["Color"])
            tree.links.new(turn.outputs[0], shader.inputs["Normal"])


def measure(ob):
    """Size and middle of a mesh, in Roblox's axes, with its number of triangles."""
    back = kit.TO_BLENDER.inverted()
    points = [back @ v.co for v in ob.data.vertices]
    low = Vector([min(p[i] for p in points) for i in range(3)])
    high = Vector([max(p[i] for p in points) for i in range(3)])
    return high - low, (high + low) / 2, len(ob.data.polygons)
