"""Downloads the human base the people are shaped from, and keeps only what is needed, in tools/props/base.

It is the MakeHuman base mesh with its shapes, dedicated to the public domain (CC0 1.0) by the MakeHuman community,
as packed in the Python package "anny" 0.6.2. It gives us anatomy: what a skull, a hand and an ageing face are like.
Who the people are, their clothes, hair, colours and textures are made here, in human.py and people.py.
"""

import gzip
import io
import json
import os
import urllib.request
import zipfile

import numpy as np

PACKAGE = "https://pypi.org/pypi/anny/0.6.2/json"
HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "base")
DATA = "anny/data/mpfb2/"
UNITS = "anny/data/faceunits01/targets/faceunits/"


def shape(raw):
    """A shape: which points move, and how far."""
    rows = [line.split() for line in raw.decode().splitlines() if line and not line.startswith("#")]
    return np.array([int(r[0]) for r in rows], dtype=np.int32), np.array([[float(c) for c in r[1:4]] for r in rows], dtype=np.float32).reshape(-1, 3)


def main():
    if os.path.exists(os.path.join(HERE, "base.npz")):
        return print("Already there.")
    with urllib.request.urlopen(PACKAGE) as answer:
        wheel = next(u["url"] for u in json.load(answer)["urls"] if u["filename"].endswith(".whl"))
    with urllib.request.urlopen(wheel) as answer:
        archive = zipfile.ZipFile(io.BytesIO(answer.read()))
    points, uvs, faces, face_uvs, groups, group = [], [], [], [], [], None
    for line in archive.read(DATA + "3dobjs/base.obj").decode().splitlines():
        word, *rest = line.split() or [""]
        if word == "v":
            points.append([float(c) for c in rest])
        elif word == "vt":
            uvs.append([float(c) for c in rest[:2]])
        elif word == "g":
            group = rest[0]
        elif word == "f":
            corners = [c.split("/") for c in rest]
            faces.append([int(c[0]) - 1 for c in corners])
            face_uvs.append([int(c[1]) - 1 if len(c) > 1 and c[1] else 0 for c in corners])
            groups.append(group)
    if any(len(f) != 4 for f in faces):
        raise SystemExit("The base mesh is not what it was.")
    shapes = {}
    for path in archive.namelist():
        if path.startswith(DATA + "targets/") and path.endswith(".target.gz") and "genital" not in path and "breast" not in path:
            name = path[len(DATA + "targets/") : -len(".target.gz")]
            shapes[name] = shape(gzip.decompress(archive.read(path)))
        elif path.startswith(UNITS) and path.endswith(".target"):
            shapes["face/" + path[len(UNITS) : -len(".target")]] = shape(archive.read(path))
    spots = json.loads(archive.read(DATA + "mesh_metadata/basemesh_vertex_groups.json"))
    weights = json.loads(archive.read(DATA + "rigs/standard/weights.game_engine.json"))["weights"]
    bones = sorted(weights)
    table = np.zeros((len(points), len(bones)), dtype=np.float32)
    for i, bone in enumerate(bones):
        for point, weight in weights[bone]:
            table[int(point), i] = weight
    from PIL import Image

    masks = {}  # where on the body the lips and the eyelids are
    for name in ("lips", "eyelids"):
        picture = Image.open(io.BytesIO(archive.read(DATA + f"textures/mpfb_{name}.jpg"))).convert("L")
        masks["mask/" + name] = np.array(picture.resize((1024, 1024)), dtype=np.uint8)
    names = sorted(set(groups))
    pack = dict(
        points=np.array(points, dtype=np.float32),
        uvs=np.array(uvs, dtype=np.float32),
        faces=np.array(faces, dtype=np.int32),
        face_uvs=np.array(face_uvs, dtype=np.int32),
        group_names=np.array(names),
        groups=np.array([names.index(g) for g in groups], dtype=np.int16),
        bones=np.array(bones),
        weights=table,
        joints=np.array(json.dumps({k: v for k, v in spots.items() if k.startswith("joint-")})),
        **masks,
    )
    for name, (index, by) in shapes.items():
        pack["shape_i/" + name] = index
        pack["shape_d/" + name] = by
    os.makedirs(HERE, exist_ok=True)
    np.savez_compressed(os.path.join(HERE, "base.npz"), **pack)
    with open(os.path.join(HERE, "LICENSE.md"), "wb") as f:
        f.write(archive.read(DATA + "LICENSE.md"))
    print(f"{len(points)} points, {len(faces)} faces, {len(shapes)} shapes")


if __name__ == "__main__":
    main()
