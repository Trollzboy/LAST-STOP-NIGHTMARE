"""Puts several of the finished prop files into one, so that they can be imported in one go.

    python tools/props/merge.py OUT.fbx [LastStopForest LastStopPeople ...]      without names: all of them

Each file keeps its own rows, side by side with the others: the game tells them apart by the names of the pieces and
works out the place of each file on its own. The result is too large for the repository.
"""

import os
import sys

import bpy
from mathutils import Matrix

from build import FILES, OUT


def meshes():
    return [o for o in bpy.data.objects if o.type == "MESH"]


def state():
    """Every mesh with its triangles and pictures, to compare what went in with what came out."""
    found = {}
    for ob in meshes():
        images = {n.image.name for m in ob.data.materials for n in m.node_tree.nodes if n.type == "TEX_IMAGE" and n.image and n.image.size[0]}
        found[ob.name] = (len(ob.data.polygons), tuple(sorted(images)))
    return found


def merge(out, files):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    across = 0.0
    for file in files:
        before = set(bpy.data.objects)
        bpy.ops.import_scene.fbx(filepath=os.path.join(OUT, file + ".fbx"))
        bpy.context.view_layer.update()
        new = [o for o in bpy.data.objects if o not in before]
        edges = [(o.matrix_world @ v.co).x for o in new if o.type == "MESH" for v in o.data.vertices]
        aside = Matrix.Translation((across - min(edges), 0, 0))
        across += max(edges) - min(edges) + 10
        for ob in new:
            if ob.parent is None:
                ob.matrix_world = aside @ ob.matrix_world
    bpy.context.view_layer.update()
    sent = state()
    bpy.ops.export_scene.fbx(
        filepath=out, object_types={"MESH"}, path_mode="COPY", embed_textures=True, apply_scale_options="FBX_SCALE_UNITS",
        axis_forward="Z", axis_up="Y", add_leaf_bones=False, bake_anim=False, use_tspace=False, use_custom_props=False,
    )
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=out)
    if state() != sent:
        sys.exit("WRONG: what is in the file is not what went in.")
    print(f"{out}: {len(sent)} models from {len(files)} files, all as sent, {os.path.getsize(out) / 1e6:.1f} MB")


if __name__ == "__main__":
    merge(os.path.abspath(sys.argv[1]), sys.argv[2:] or list(FILES))
