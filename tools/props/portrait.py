"""Draws people as in a photo studio, to judge them.

    python portrait.py folder Arthur [--size 512] [--views front,face] [--mood Talk] [--pose pose.json]

--without  limbs that the game does not draw, such as thighs under a skirt
--pose  where each limb is, as the game would hold them: {limb: the twelve numbers of its CFrame}. Without it they
        stand straight, as they were made
"""

import argparse
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import attendant  # noqa: E402
import bake  # noqa: E402
import creatures  # noqa: E402
import customers  # noqa: E402
import ghosts  # noqa: E402
import people  # noqa: E402
import tailor  # noqa: E402

VIEWS = {
    "waist": (24, 0.7, 3.4, 1240, 1400),  # from where, how high the middle is (share of the height), how much is seen (studs), width and height
    "front": (0, 0.5, 5.9, 420, 900),
    "side": (90, 0.5, 5.9, 420, 900),
    "back": (180, 0.5, 5.9, 420, 900),
    "turned": (32, 0.5, 5.9, 420, 900),
    "face": (0, 0.925, 1.35, 620, 700),
    "face3": (38, 0.925, 1.35, 620, 700),
    "chest": (12, 0.78, 2.4, 620, 700),
    "mouth": (0, 0.885, 0.5, 700, 500),
    "tall": (0, 0.5, 6.9, 420, 900),
    "tall3": (35, 0.5, 6.9, 420, 900),
    "bust": (28, 0.84, 2.6, 620, 700),
    "low": (20, 0.3, 3.4, 620, 700),
    "beast": (-28, 0.5, 8.0, 760, 800),
    "beast_side": (-88, 0.5, 8.0, 760, 800),
    "beast_back": (150, 0.5, 8.0, 760, 800),
    "beast_front": (0, 0.5, 8.0, 760, 800),
    "beast_face": (0, 0.8, 2.2, 700, 700),
    "beast_top": (-24, 0.8, 3.0, 760, 700),
}


def studio():
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 24
    scene.cycles.use_denoising = False
    scene.render.film_transparent = False
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("studio")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.10, 0.115, 0.13, 1)
    scene.world = world
    for name, turn, up, power, size, colour in (("key", -38, 34, 420, 4, (1, 0.93, 0.84)), ("fill", 55, 12, 110, 6, (0.75, 0.85, 1)), ("rim", 160, 40, 260, 3, (0.8, 0.9, 1))):
        light = bpy.data.objects.new(name, bpy.data.lights.new(name, "AREA"))
        light.data.energy, light.data.size, light.data.color = power, size, colour
        a, b = math.radians(turn), math.radians(up)
        light["turn"] = (a, b)
        scene.collection.objects.link(light)


def shoot(path, view, middle_x, tall, samples):
    scene = bpy.context.scene
    turn, share, seen, w, h = VIEWS[view]
    at = Vector((middle_x, 0, tall * share))
    a = math.radians(turn)
    for light in [o for o in scene.objects if o.type == "LIGHT"]:
        b, c = light["turn"]
        b += a
        light.location = at + Vector((math.sin(b) * math.cos(c), math.cos(b) * math.cos(c), math.sin(c))) * 7
        light.rotation_euler = (at - light.location).to_track_quat("-Z", "Y").to_euler()
    camera = scene.camera
    if camera is None:
        camera = bpy.data.objects.new("camera", bpy.data.cameras.new("camera"))
        scene.collection.objects.link(camera)
        scene.camera = camera
    camera.data.lens = 85
    camera.data.sensor_fit = "VERTICAL"
    far = seen / (2 * math.tan(camera.data.angle_y / 2))
    camera.location = at + Vector((math.sin(a), math.cos(a), 0.02)) * far
    camera.rotation_euler = (at - camera.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.resolution_x, scene.render.resolution_y = w, h
    scene.cycles.samples = samples
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("folder")
    parser.add_argument("name")
    parser.add_argument("--size", type=int, default=1024)
    parser.add_argument("--views", default="front,side,back,face,face3")
    parser.add_argument("--mood", default="")
    parser.add_argument("--samples", type=int, default=20)
    parser.add_argument("--pose")
    parser.add_argument("--without", default="")
    o = parser.parse_args()
    os.makedirs(o.folder, exist_ok=True)
    bake.reset()
    person = (people.PEOPLE | customers.CUSTOMERS | ghosts.GHOSTS | creatures.CREATURES | attendant.PEOPLE)[o.name]()
    meshes = person.make(os.path.join(o.folder, "textures"), o.size)
    boxes = tailor.limb_boxes(person.body)
    pose = json.load(open(o.pose)) if o.pose else {}
    total = 0
    for ob in meshes:
        limb = next(l for l in sorted(boxes, key=len, reverse=True) if ob.name.startswith(o.name + l))
        mood = ob.name[len(o.name + limb):]
        wanted = o.mood if limb == "Head" else ""
        if mood != wanted or limb in o.without.split(","):
            ob.hide_render = True
            continue
        total += len(ob.data.polygons)
        ob.location = tailor.TO_BLENDER @ Vector(boxes[limb][0])
        if limb in pose:
            x, y, z, *turn = pose[limb]
            turn = Matrix([turn[0:3], turn[3:6], turn[6:9]]).to_4x4()
            to = tailor.TO_BLENDER
            ob.matrix_world = to @ Matrix.Translation((x, y, z)) @ turn @ to.inverted()
    print(f"{o.name}: {total} triangles", {limb: sum(len(ob.data.polygons) for ob in meshes if ob.name == o.name + limb) for limb in person.patches})
    # Roblox does not draw the back of a surface, so neither may the picture
    material = meshes[0].data.materials[0]
    tree = material.node_tree
    out = next(n for n in tree.nodes if n.type == "OUTPUT_MATERIAL")
    front = out.inputs[0].links[0].from_socket
    clear, blend, side = tree.nodes.new("ShaderNodeBsdfTransparent"), tree.nodes.new("ShaderNodeMixShader"), tree.nodes.new("ShaderNodeNewGeometry")
    eye, both = tree.nodes.new("ShaderNodeLightPath"), tree.nodes.new("ShaderNodeMath")
    both.operation = "MULTIPLY"
    tree.links.new(side.outputs["Backfacing"], both.inputs[0])
    tree.links.new(eye.outputs["Is Camera Ray"], both.inputs[1])
    tree.links.new(both.outputs[0], blend.inputs[0])
    tree.links.new(front, blend.inputs[1])
    tree.links.new(clear.outputs[0], blend.inputs[2])
    tree.links.new(blend.outputs[0], out.inputs[0])
    tall = person.body.points[np.unique(person.body.faces("body")), 1].max()
    studio()
    for view in o.views.split(","):
        shoot(os.path.join(os.path.abspath(o.folder), f"{o.name}_{view}{o.mood}.png"), view, 0, tall, o.samples)


if __name__ == "__main__":
    main()
