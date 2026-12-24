"""Pictures of the finished meshes with their finished textures, on a plain floor with a person's height for scale."""

import math

import bpy
from mathutils import Vector

import kit


def studio(objects, path, size=(900, 760), turn=35, tilt=14, samples=20, light=1.0, zoom=1.0, spread=0.6, columns=None, look=None, spin=0):
    """Rows of objects side by side. A list inside the list is one object made of several meshes."""
    scene = bpy.context.scene
    points = []
    x = 0
    placed = []
    rows = [objects[i : i + (columns or 99)] for i in range(0, len(objects), columns or 99)]
    back = 0
    for row in rows:
        x, deep = 0, 0
        for group in row:
            group = group if isinstance(group, (list, tuple)) else [group]
            b = []
            for ob in group:
                ob.rotation_euler = (0, 0, math.radians(spin))
                b += [ob.rotation_euler.to_matrix() @ Vector(c) for c in ob.bound_box]
            low = Vector([min(p[i] for p in b) for i in range(3)])
            high = Vector([max(p[i] for p in b) for i in range(3)])
            for ob in group:
                ob.location = (x - low.x, back - low.y, -low.z)
                placed.append(ob)
            points += [Vector(p) + group[0].location for p in b]
            x += high.x - low.x + spread
            deep = max(deep, high.y - low.y)
        back += deep + spread
    low = Vector([min(p[i] for p in points) for i in range(3)])
    high = Vector([max(p[i] for p in points) for i in range(3)])
    middle, radius = (low + high) / 2, (high - low).length / 2
    if look:
        middle, radius = Vector(look[0]), look[1]

    floor_data = bpy.data.meshes.new("floor")
    k = radius * 40
    floor_data.from_pydata([(-k, -k, 0), (k, -k, 0), (k, k, 0), (-k, k, 0)], [], [(0, 1, 2, 3)])
    floor = bpy.data.objects.new("floor", floor_data)
    grey = bpy.data.materials.new("floor")
    grey.use_nodes = True
    grey.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.09, 0.09, 0.095, 1)
    grey.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.55
    floor_data.materials.append(grey)
    scene.collection.objects.link(floor)

    a, t = math.radians(turn), math.radians(tilt)
    away = Vector((math.sin(a) * math.cos(t), -math.cos(a) * math.cos(t), math.sin(t)))
    camera = bpy.data.objects.new("camera", bpy.data.cameras.new("camera"))
    camera.data.sensor_fit = "VERTICAL" if size[1] < size[0] else "HORIZONTAL"
    camera.data.angle = math.radians(26)
    camera.rotation_euler = (-away).to_track_quat("-Z", "Y").to_euler()
    camera.data.clip_end = 5000
    scene.collection.objects.link(camera)
    scene.camera = camera
    scene.render.resolution_x, scene.render.resolution_y = size
    bpy.context.view_layer.update()
    if look:
        camera.location = middle + away * radius / math.sin(math.radians(13)) / zoom
    else:
        spot, _ = camera.camera_fit_coords(bpy.context.evaluated_depsgraph_get(), [c for p in points for c in p])
        camera.location = middle + (spot - middle) * 1.06 / zoom

    def lamp(direction, power, width, colour):
        data = bpy.data.lights.new("lamp", "AREA")
        data.energy, data.size, data.color = power * radius * radius * light, width * radius, colour
        ob = bpy.data.objects.new("lamp", data)
        ob.location = middle + Vector(direction) * radius * 3
        ob.rotation_euler = (middle - ob.location).to_track_quat("-Z", "Y").to_euler()
        scene.collection.objects.link(ob)
        return ob

    spin = lambda v: (v[0] * math.cos(a) - v[1] * math.sin(a), v[0] * math.sin(a) + v[1] * math.cos(a), v[2])
    extra = [floor, camera]
    extra.append(lamp(spin((-0.8, -0.7, 0.9)), 150, 1.6, (1, 0.94, 0.86)))
    extra.append(lamp(spin((1.1, -0.3, 0.4)), 45, 1.2, (0.7, 0.82, 1)))
    extra.append(lamp(spin((0.2, 1.1, 0.8)), 90, 1.0, (0.85, 0.92, 1)))
    scene.world.use_nodes = True
    bg = scene.world.node_tree.nodes.get("Background") or scene.world.node_tree.nodes.new("ShaderNodeBackground")
    out = scene.world.node_tree.nodes.get("World Output") or scene.world.node_tree.nodes.new("ShaderNodeOutputWorld")
    scene.world.node_tree.links.new(bg.outputs[0], out.inputs[0])
    bg.inputs[0].default_value = (0.045, 0.05, 0.06, 1)

    scene.render.resolution_x, scene.render.resolution_y = size
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 5
    scene.cycles.transparent_max_bounces = 24
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    for ob in extra:
        bpy.data.objects.remove(ob)
    for ob in placed:
        ob.location = ob.rotation_euler = (0, 0, 0)


def tint(ob, colour):
    """Multiplies a mesh's colour texture, as SurfaceAppearance.Color does in the game."""
    for slot in ob.material_slots:
        slot.material = slot.material.copy()
        tree = slot.material.node_tree
        shader = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
        old = shader.inputs["Base Color"].links[0].from_socket
        mix = tree.nodes.new("ShaderNodeMix")
        mix.data_type, mix.blend_type = "RGBA", "MULTIPLY"
        mix.inputs[0].default_value = 1
        tree.links.new(old, mix.inputs[6])
        mix.inputs[7].default_value = (*colour, 1)
        tree.links.new(mix.outputs[2], shader.inputs["Base Color"])
