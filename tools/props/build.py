"""Builds the props: bakes the textures, checks the meshes and writes the files to import into Studio.

    python build.py [folder] [--file LastStopDetails] [--only Pump,Cars] [--size 512] [--join]

folder  where the textures and working files go (default: build/props)
--file  only this file. Whoever has imported the other one need not do so again
--only  bake just these sets, then stop
--size  a smaller texture size, for a quick look
--join  skip baking; use what is already in the folder
--shapes  no textures and no export: only the sizes for the game. Takes seconds

Writes assets/props/<file>.fbx (and .glb next to the working files), <file>.json with the sizes, and from those
src/shared/Config/PropManifest.luau, which tells the game how big each prop is and where it lay in its file. People also
get assets/props/cast.json and src/shared/Config/CastManifest.luau: where their joints are and how big each limb is.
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
FILES = {
    "LastStopProps": {
        "forecourt": ("Pump",),
        "store": ("Shelving", "Cooler", "Counter"),
        "goods": ("Goods",),
        "rooms": ("Generator", "Security", "Openings", "Lobby"),
        "yard": ("Yard", "Fence", "Pine"),
        "cars": ("Cars",),
    },
    "LastStopDetails": {
        "signs": ("Signs", "Shell"),
        "outside": ("Machines", "Shed"),
        "dressing": ("Walls", "Clutter", "Papers"),
    },
    "LastStopStory": {
        "traces": ("Crews", "Belongings", "Roadside", "HaleCar"),
    },
    "LastStopNeglect": {
        "neglect": ("Shelter", "Bus", "Growth", "Stains", "Shapes"),
    },
    "LastStopMotel": {
        "motel": ("MotelFront", "MotelTop", "MotelInside", "Coffee", "Bay", "Tow"),
    },
    "LastStopPeople": {
        "people": ("Arthur", "Tomasz", "Maren", "Ray", "Elena", "Briggs", "Sienna", "Dale"),
    },
    "LastStopCustomers": {
        "customers": (
            "TruckerA", "TruckerB", "TruckerC", "LocalA", "LocalB", "LocalC", "LocalD", "TravelerA", "TravelerB", "TravelerC", "Earl", "Stranger",
        ),
    },
    "LastStopGhosts": {
        "ghosts": ("LateCheckout", "Vacancy", "BayThree"),
    },
    "LastStopCreatures": {
        "creatures": ("Keykeeper", "MeterWatcher", "PayphoneCarrier"),
        "clues": ("Clues",),
    },
    "LastStopForest": {
        "woods": ("Woods", "Distance", "Earth", "GroundPaint"),
        "wrecks": ("Wrecks",),
    },
    "LastStopAttendant": {
        "attendant": ("Attendant", "Freed"),
    },
    "LastStopWork": {
        "work": ("Repairs", "Uniforms"),
    },
}
SETS = {module: names for sets in FILES.values() for module, names in sets.items()}
OUT = os.path.join(ROOT, "assets", "props")
PREFIX = "LSN_"  # so the game can recognise the import, whatever the model is called
MOST_TRIANGLES = 6000  # Roblox allows 20,000; nothing here needs a third of that


def bake_one(folder, atlas, size):
    import bpy

    import bake

    module = importlib.import_module(next(m for m, names in SETS.items() if atlas in names))
    spec = module.ATLASES[atlas]
    bake.reset()
    textures, size = os.path.join(folder, "textures"), min(size, spec["size"])
    if spec.get("person"):
        person = spec["person"]()
        person.make(textures, size=size)
        with open(os.path.join(folder, atlas + ".cast.json"), "w") as f:
            json.dump(bones(person), f)
    elif spec.get("paint"):
        bake.printed(atlas, spec["make"](), textures, size=size)
    else:
        bake.bake(atlas, spec["make"](), textures, size=size, cutout=spec.get("cutout", False))
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(folder, atlas + ".blend"))


def bones(person):
    """Joints and limbs of a person in studs, from the floor between their feet. -Z is ahead."""
    import tailor

    short = lambda v: [round(float(c), 4) for c in v]
    joints = {n: short(p) for n, p in person.body.joints.items() if not n.startswith("Eye")}
    limbs = {n: [short(middle), short(size)] for n, (middle, size) in tailor.limb_boxes(person.body).items()}
    return dict(joints=joints, limbs=limbs)


def write_cast(new):
    """Keeps what is known of the others."""
    path = os.path.join(OUT, "cast.json")
    cast = json.load(open(path)) if os.path.exists(path) else {}
    cast.update(new)
    with open(path, "w") as f:
        f.write("{\n" + ",\n".join(f"  {json.dumps(n)}: {json.dumps(cast[n], sort_keys=True)}" for n in sorted(cast)) + "\n}\n")
    number = lambda v: f"{v:.4f}".rstrip("0").rstrip(".") if abs(v) > 5e-5 else "0"
    vector = lambda v: f"Vector3.new({', '.join(number(c) for c in v)})"
    lines = [
        "-- Written by tools/props/build.py. Do not edit: build the people again instead.",
        "-- Studs from the floor between the feet, looking along -Z. Joints: where limbs turn. Limbs: middle and size of the",
        "-- plain block that carries each piece of the body.",
        "-- stylua: ignore",
        "return table.freeze({",
    ]
    for name in sorted(cast):
        lines.append(f"\t{name} = {{")
        lines.append("\t\tJoints = {")
        lines += [f"\t\t\t{n} = {vector(v)}," for n, v in sorted(cast[name]["joints"].items())]
        lines.append("\t\t},")
        lines.append("\t\tLimbs = {")
        lines += [f"\t\t\t{n} = {{ Middle = {vector(m)}, Size = {vector(z)} }}," for n, (m, z) in sorted(cast[name]["limbs"].items())]
        lines.append("\t\t},")
        lines.append("\t},")
    lines.append("})")
    with open(os.path.join(ROOT, "src", "shared", "Config", "CastManifest.luau"), "w") as f:
        f.write("\n".join(lines) + "\n")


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


# Where the game writes lit letters just in front of a mesh: which way they face, how far out they are, and
# the area they fill (across, then up). Nothing may stand in front of them.
LETTERS = {
    "StoreSign": ("z", 0.3, (-5, 5), (-2.0, 2.0)),
    "RoadSign": ("x", 0.56, (-5.8, 5.8), (8.7, 15.3)),
    "RoadBarrier": ("z", 0.27, (-3.0, 3.0), (3.2, 5.1)),
    "TownSign": ("z", 0.11, (-3.9, 3.9), (3.9, 6.9)),
    "NightBoard": ("z", 0.06, (-2.45, 2.45), (-1.35, 1.4)),
}


def hides_letters(ob):
    import kit

    facing, out, across, up = LETTERS[ob.name]
    back = kit.TO_BLENDER.inverted()
    points = [back @ v.co for v in ob.data.vertices]
    for polygon in ob.data.polygons:
        corners = [points[i] for i in polygon.vertices]
        depth = [abs(p.x) if facing == "x" else p.z for p in corners]
        sideways = [p.z if facing == "x" else p.x for p in corners]
        height = [p.y for p in corners]
        inside = all(max(v) > low + 1e-4 and min(v) < high - 1e-4 for v, (low, high) in ((sideways, across), (height, up)))
        if inside and max(depth) > out - 0.01:
            return True
    return False


def check(ob, size, triangles):
    data = ob.data
    problems = []
    if ob.name in LETTERS and hides_letters(ob):
        problems.append("stands in front of its letters")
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


def join(folder, file):
    import bpy

    import bake

    bake.reset()
    props, home = [], {}
    for names in FILES[file].values():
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

    os.makedirs(OUT, exist_ok=True)
    fbx = os.path.join(OUT, file + ".fbx")
    bpy.ops.export_scene.fbx(
        filepath=fbx, object_types={"MESH"}, path_mode="COPY", embed_textures=True, apply_scale_options="FBX_SCALE_UNITS",
        axis_forward="Z", axis_up="Y",  # what Roblox recommends; the game would cope with any
        add_leaf_bones=False, bake_anim=False, use_tspace=False, use_custom_props=False,
    )
    glb = os.path.join(folder, file + ".glb")
    bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", export_yup=True, export_animations=False, export_extras=False)
    record(file, info, at, home)
    people = {a: json.load(open(os.path.join(folder, a + ".cast.json"))) for a in set(home.values()) if os.path.exists(os.path.join(folder, a + ".cast.json"))}
    if people:
        write_cast(people)
    verify(fbx, info, at)
    verify(glb, info, at)
    for path in (fbx, glb):
        print(f"{path}: {os.path.getsize(path) / 1e6:.1f} MB")


def shapes(file):
    """Builds every mesh without textures and writes down the sizes."""
    import bake

    bake.reset()
    props, home, people = [], {}, {}
    for module, names in FILES[file].items():
        for atlas in names:
            spec = importlib.import_module(module).ATLASES[atlas]
            if spec.get("person"):
                person = spec["person"]()
                people[atlas] = bones(person)
                made = person.meshes(None)
            else:
                made = bake.shapes(spec["make"]())
            for ob in made:
                props.append(ob)
                home[ob.name] = atlas
    info = {ob.name: bake.measure(ob) for ob in props}
    for ob in props:
        if ob.name in LETTERS and hides_letters(ob):
            sys.exit(f"{ob.name} stands in front of its letters.")
    record(file, info, lay_out(props), home)
    if people:
        write_cast(people)
    return props


def record(file, info, at, home):
    """Writes down the sizes of one file, then the manifest for all of them."""
    os.makedirs(OUT, exist_ok=True)
    cutouts = {a for m in FILES[file] for a, spec in importlib.import_module(m).ATLASES.items() if spec.get("cutout")}
    sizes = {n: dict(size=list(s), middle=list(m), at=list(at[n]), triangles=t, cutout=home[n] in cutouts) for n, (s, m, t) in info.items()}
    tidy_up = {n: {k: [round(c, 7) for c in v] if isinstance(v, list) else v for k, v in sizes[n].items()} for n in sorted(sizes)}
    with open(os.path.join(OUT, file + ".json"), "w") as f:
        f.write("{\n" + ",\n".join(f"  {json.dumps(n)}: {json.dumps(v)}" for n, v in tidy_up.items()) + "\n}\n")
    write_manifest()


def write_manifest():
    number = lambda v: f"{v:.4f}".rstrip("0").rstrip(".") if abs(v) > 5e-5 else "0"
    vector = lambda v: f"Vector3.new({', '.join(number(c) for c in v)})"
    lines = [
        "-- Written by tools/props/build.py. Do not edit: build the props again instead.",
        "-- Size: the finished mesh, in studs. Middle: from the anchor part's centre to the mesh's centre.",
        "-- At: where the mesh lay in its exported file. File: which one, in assets/props.",
        "-- Cutout: its colour texture has see-through parts.",
        "-- stylua: ignore",
        "return table.freeze({",
    ]
    seen = set()
    for file in FILES:
        path = os.path.join(OUT, file + ".json")
        if not os.path.exists(path):
            continue
        with open(path) as f:
            props = json.load(f)
        if seen & set(props):
            sys.exit(f"Two files have a prop with the same name: {sorted(seen & set(props))}")
        seen |= set(props)
        for name in sorted(props):
            p = props[name]
            extra = ", Cutout = true" if p["cutout"] else ""
            lines.append(
                f'\t{name} = {{ File = "{file}", Size = {vector(p["size"])}, Middle = {vector(p["middle"])}, At = {vector(p["at"])}{extra} }},'
            )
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
    parser.add_argument("--file", choices=FILES)
    parser.add_argument("--only")
    parser.add_argument("--one")
    parser.add_argument("--size", type=int, default=1024)
    parser.add_argument("--join", action="store_true")
    parser.add_argument("--shapes", action="store_true")
    options = parser.parse_args()
    folder = os.path.abspath(options.folder)
    os.makedirs(folder, exist_ok=True)
    files = [options.file] if options.file else list(FILES)
    if options.one:
        bake_one(folder, options.one, options.size)
        sys.exit()
    if not options.join and not options.shapes:
        every = [a for file in files for names in FILES[file].values() for a in names]
        bake_all(folder, options.only.split(",") if options.only else every, options.size)
    if options.shapes:
        for file in files:
            shapes(file)
    elif not options.only:
        for file in files:
            join(folder, file)
