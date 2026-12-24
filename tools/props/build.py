"""Builds every prop: bakes the textures, checks the meshes and writes the file to import into Studio.

    python build.py [folder] [--only Pump,Cars] [--size 512] [--join]

folder  where the textures and working files go (default: build/props)
--only  bake just these sets, then stop
--size  a smaller texture size, for a quick look
--join  skip baking; use what is already in the folder
--shapes  no textures and no export: only the sizes for the game, and layout.json. Takes seconds

Writes assets/props/LastStopProps.fbx (and .glb next to the working files), and
src/shared/Config/PropManifest.luau, which tells the game how big each prop is and where it lay in the file.
"""

import argparse
import importlib
import json
import math
import os
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
SETS = {
    "forecourt": ("Pump",),
    "store": ("Shelving", "Cooler", "Counter"),
    "goods": ("Goods",),
    "rooms": ("Generator", "Security", "Openings", "Lobby"),
    "yard": ("Yard", "Fence", "Pine"),
    "cars": ("Cars",),
}
PREFIX = "LSN_"  # so the game can recognise the import, whatever the model is called
MOST_TRIANGLES = 6000  # Roblox allows 20,000; nothing here needs a third of that


def bake_one(folder, atlas, size):
    import bpy

    import bake

    module = importlib.import_module(next(m for m, names in SETS.items() if atlas in names))
    spec = module.ATLASES[atlas]
    bake.reset()
    bake.bake(atlas, spec["make"](), os.path.join(folder, "textures"), size=min(size, spec["size"]), cutout=spec.get("cutout", False))
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(folder, atlas + ".blend"))


def bake_all(folder, names, size, at_once=2):
    """Each set in its own process, two at a time."""
    waiting, running, failed = list(names), {}, []
    while waiting or running:
        while waiting and len(running) < at_once:
            atlas = waiting.pop(0)
            log = open(os.path.join(folder, atlas + ".log"), "w")
            job = subprocess.Popen(
                [sys.executable, os.path.abspath(__file__), folder, "--one", atlas, "--size", str(size)], stdout=log, stderr=log
            )
            running[job] = (atlas, time.time())
        for job in [j for j in running if j.poll() is not None]:
            atlas, began = running.pop(job)
            print(f"{atlas}: {'baked' if job.returncode == 0 else 'FAILED'} in {time.time() - began:.0f} s", flush=True)
            if job.returncode:
                failed.append(atlas)
        time.sleep(0.5)
    if failed:
        sys.exit("Failed: " + ", ".join(failed))


def lay_out(props):
    """Stands everything on a floor in rows, like a showroom. Returns {name: middle}, in Roblox's axes."""
    from mathutils import Vector

    import bake
    import kit

    at, x, z, deep = {}, 0.0, 0.0, 0.0
    for ob in sorted(props, key=lambda o: (round(bake.measure(o)[0].y), o.name)):
        size, middle, _ = bake.measure(ob)
        if x > 0 and x + size.x > 74:
            x, z, deep = 0.0, z - deep - 2, 0.0
        spot = Vector((x + size.x / 2, size.y / 2, z - size.z / 2))
        ob.location = kit.TO_BLENDER @ (spot - middle)
        at[ob.name] = spot
        x += size.x + 2
        deep = max(deep, size.z)
    return at


def check(ob, size, triangles):
    data = ob.data
    problems = []
    if triangles > MOST_TRIANGLES:
        problems.append(f"{triangles} triangles")
    if any(len(p.vertices) != 3 for p in data.polygons):
        problems.append("not only triangles")
    if any(p.area < 1e-9 for p in data.polygons):
        problems.append(f"{sum(p.area < 1e-9 for p in data.polygons)} triangles with no area")
    uv = data.uv_layers.active.data
    if any(not (-0.001 <= c <= 1.001) for loop in uv for c in loop.uv):
        problems.append("texture coordinates outside the picture")
    if len(data.materials) != 1:
        problems.append(f"{len(data.materials)} materials")
    if max(size) > 40:
        problems.append(f"{max(size):.0f} studs long")
    return problems


def tidy(ob):
    """Removes slivers with no area, which carving can leave."""
    import bmesh

    bm = bmesh.new()
    bm.from_mesh(ob.data)
    slivers = [f for f in bm.faces if f.calc_area() < 1e-7]
    normals = ob.data.has_custom_normals
    if slivers and not normals:
        bmesh.ops.delete(bm, geom=slivers, context="FACES_ONLY")
        bm.to_mesh(ob.data)
    bm.free()


def join(folder):
    import bpy

    import bake

    bake.reset()
    props, home = [], {}
    for names in SETS.values():
        for atlas in names:
            path = os.path.join(folder, atlas + ".blend")
            with bpy.data.libraries.load(path) as (there, here):
                here.objects = list(there.objects)
            for ob in here.objects:
                if ob.type != "MESH":
                    continue
                if "." in ob.name:
                    sys.exit(f"Two props share a name: {ob.name} in {atlas}")
                bpy.context.scene.collection.objects.link(ob)
                props.append(ob)
                home[ob.name] = atlas
    failed, total, info = False, 0, {}
    for ob in props:
        tidy(ob)
        size, middle, triangles = bake.measure(ob)
        problems = check(ob, size, triangles)
        failed |= bool(problems)
        total += triangles
        info[ob.name] = (size, middle, triangles)
        print(f"{ob.name:16} {size.x:6.2f} {size.y:6.2f} {size.z:6.2f}  {triangles:5} triangles  {home[ob.name]}  {', '.join(problems)}")
    print(f"{len(props)} props, {total} triangles")
    if failed:
        sys.exit("Some props are not fit to ship.")
    at = lay_out(props)
    for ob in props:
        name, ob.name = ob.name, PREFIX + ob.name
        ob.data.name = ob.name
        ob["prop"] = name
    bpy.context.view_layer.update()

    out = os.path.join(ROOT, "assets", "props")
    os.makedirs(out, exist_ok=True)
    fbx = os.path.join(out, "LastStopProps.fbx")
    bpy.ops.export_scene.fbx(
        filepath=fbx, object_types={"MESH"}, path_mode="COPY", embed_textures=True, apply_scale_options="FBX_SCALE_UNITS",
        axis_forward="Z", axis_up="Y",  # what Roblox recommends; the game would cope with any
        add_leaf_bones=False, bake_anim=False, use_tspace=False, use_custom_props=False,
    )
    glb = os.path.join(folder, "LastStopProps.glb")
    bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", export_yup=True, export_animations=False, export_extras=False)
    record(folder, info, at, home)
    verify(fbx, info, at)
    verify(glb, info, at)
    for path in (fbx, glb):
        print(f"{path}: {os.path.getsize(path) / 1e6:.1f} MB")


def shapes(folder):
    """Builds every mesh without textures and writes down the sizes."""
    import bake

    bake.reset()
    props, home = [], {}
    for module, names in SETS.items():
        for atlas in names:
            for ob in bake.shapes(importlib.import_module(module).ATLASES[atlas]["make"]()):
                props.append(ob)
                home[ob.name] = atlas
    info = {ob.name: bake.measure(ob) for ob in props}
    record(folder, info, lay_out(props), home)
    return props


def record(folder, info, at, home):
    write_manifest(info, at, home)
    with open(os.path.join(folder, "layout.json"), "w") as f:
        json.dump({n: dict(size=list(s), middle=list(m), at=list(at[n]), triangles=t) for n, (s, m, t) in info.items()}, f)


def write_manifest(info, at, home):
    number = lambda v: f"{v:.4f}".rstrip("0").rstrip(".") if abs(v) > 5e-5 else "0"
    vector = lambda v: f"Vector3.new({', '.join(number(c) for c in v)})"
    cutouts = {a for m in SETS for a, spec in importlib.import_module(m).ATLASES.items() if spec.get("cutout")}
    lines = [
        "-- Written by tools/props/build.py. Do not edit: build the props again instead.",
        "-- Size: the finished mesh, in studs. Middle: from the anchor part's centre to the mesh's centre.",
        "-- At: where the mesh lay in the exported file. Cutout: its colour texture has see-through parts.",
        "-- stylua: ignore",
        "return table.freeze({",
    ]
    for name in sorted(info):
        size, middle, _ = info[name]
        extra = ", Cutout = true" if home[name] in cutouts else ""
        lines.append(f"\t{name} = {{ Size = {vector(size)}, Middle = {vector(middle)}, At = {vector(at[name])}{extra} }},")
    lines.append("})")
    with open(os.path.join(ROOT, "src", "shared", "Config", "PropManifest.luau"), "w") as f:
        f.write("\n".join(lines) + "\n")


def verify(path, info, at):
    """Opens the exported file again and compares it with what went in."""
    import bpy

    import bake
    import kit

    bpy.ops.wm.read_factory_settings(use_empty=True)
    if path.endswith(".fbx"):
        bpy.ops.import_scene.fbx(filepath=path)
    else:
        bpy.ops.import_scene.gltf(filepath=path)
    bpy.context.view_layer.update()
    found = {o.name: o for o in bpy.data.objects if o.type == "MESH"}
    back = kit.TO_BLENDER.inverted()
    wrong = set(PREFIX + n for n in info) ^ set(found)
    for name, (size, middle, triangles) in info.items():
        ob = found.get(PREFIX + name)
        if not ob:
            continue
        points = [back @ (ob.matrix_world @ v.co) for v in ob.data.vertices]
        for i in range(3):
            low, high = min(p[i] for p in points), max(p[i] for p in points)
            if abs(high - low - size[i]) > 0.01 or abs((low + high) / 2 - at[name][i]) > 0.01:
                wrong.add(name)
        if len(ob.data.polygons) != triangles:
            wrong.add(f"{name} ({len(ob.data.polygons)} of {triangles} triangles)")
        images = [n.image for n in ob.data.materials[0].node_tree.nodes if n.type == "TEX_IMAGE" and n.image]
        if len(images) < 3 or any(i.size[0] == 0 for i in images):
            wrong.add(f"{name} (pictures)")
    print(os.path.basename(path), "read back:", "all as sent" if not wrong else f"WRONG {sorted(wrong)}")
    if wrong:
        sys.exit(1)


if __name__ == "__main__":
    sys.path.insert(0, HERE)
    parser = argparse.ArgumentParser()
    parser.add_argument("folder", nargs="?", default=os.path.join(ROOT, "build", "props"))
    parser.add_argument("--only")
    parser.add_argument("--one")
    parser.add_argument("--size", type=int, default=1024)
    parser.add_argument("--join", action="store_true")
    parser.add_argument("--shapes", action="store_true")
    options = parser.parse_args()
    folder = os.path.abspath(options.folder)
    os.makedirs(folder, exist_ok=True)
    if options.one:
        bake_one(folder, options.one, options.size)
    elif options.shapes:
        shapes(folder)
    elif options.join:
        join(folder)
    else:
        every = [a for names in SETS.values() for a in names]
        bake_all(folder, options.only.split(",") if options.only else every, options.size)
        if not options.only:
            join(folder)
