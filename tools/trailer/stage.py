"""
The trailer's stage: the real map with its lamps, the real models, and whoever is in the shot. Blender draws it.

    python stage.py WORK OUT SHOT [--frames 0,24 or 0-60] [--samples 24] [--scale 1.0]

WORK holds map.json (map.luau), poses.json (poses.luau), the first-person takes (T*.json from tools/motion/eyes) and a
folder `models` with the .blend files of tools/props/build.py. For each frame OUT gets a .exr (colour without fog, and
depth) and a .json with camera and lamps: grade.py makes the picture from them.
"""

import argparse
import glob
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path[:0] = [os.path.join(ROOT, "tools", "props"), HERE]

import bpy  # noqa: E402  (first: the others are inside it)
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import bake  # noqa: E402
import guis  # noqa: E402
import kit  # noqa: E402
import preview  # noqa: E402
import shots  # noqa: E402

B = kit.TO_BLENDER
BACK = B.inverted()
FONTS = os.path.join(ROOT, "tools", "props", "fonts")
LAMP = 37.0  # Roblox brightness to Blender's watts, measured for the lighting pass
WIDTH, HEIGHT = 1920, 804  # 2.39 to 1; the rest of 1080 is black


def lin(color):
    return tuple(v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in color)


def matrix(c):
    x, y, z, *r = c
    return Matrix(((r[0], r[1], r[2], x), (r[3], r[4], r[5], y), (r[6], r[7], r[8], z), (0, 0, 0, 1)))


def standing(at, yaw):
    """Feet at x, y, z; yaw in degrees as in Roblox: 0 looks along -Z, 90 along -X."""
    return Matrix.Translation(at) @ Matrix.Rotation(math.radians(yaw), 4, "Y")


class Materials:
    ROUGH = {"Glass": 0.05, "Metal": 0.4, "CeramicTiles": 0.22, "SmoothPlastic": 0.45, "Concrete": 0.9}
    BRICKS = {"Brick": (1.33, 0.66), "CeramicTiles": (2, 2), "Pavement": (4, 4), "WoodPlanks": (6, 0.8)}

    def __init__(self, wet):
        self.known, self.wet = {}, wet

    def __call__(self, row):
        key = (row["material"], tuple(round(c, 3) for c in row["color"]), round(row["t"], 2))
        if key not in self.known:
            self.known[key] = self.make(row)
        return self.known[key]

    def make(self, row):
        kind, col = row["material"], (*lin(row["color"]), 1)
        m = bpy.data.materials.new(kind)
        m.use_nodes = True
        t = m.node_tree
        n, link = t.nodes, t.links.new
        p = n["Principled BSDF"]
        p.inputs["Base Color"].default_value = col
        rough = self.ROUGH.get(kind, 0.85)
        p.inputs["Roughness"].default_value = rough
        if kind == "Neon":
            p.inputs["Emission Color"].default_value = col
            p.inputs["Emission Strength"].default_value = 3 if row["t"] <= 0 else 1
            p.inputs["Alpha"].default_value = 1 - row["t"]
            m["shines"] = True
        elif kind in ("Glass", "SmoothPlastic") and row["t"] > 0.2:
            p.inputs["Alpha"].default_value = 0.12
            p.inputs["Base Color"].default_value = (*[c * 0.3 for c in col[:3]], 1)
        elif kind != "SmoothPlastic":
            at, apart = n.new("ShaderNodeNewGeometry"), n.new("ShaderNodeSeparateXYZ")
            link(at.outputs["Position"], apart.inputs[0])
            noise = n.new("ShaderNodeTexNoise")
            noise.inputs["Scale"].default_value, noise.inputs["Detail"].default_value = 1.3, 4
            noise.inputs["Roughness"].default_value = 0.7
            link(at.outputs["Position"], noise.inputs["Vector"])
            vary = n.new("ShaderNodeMapRange")
            for i, v in enumerate((0.3, 0.7, 0.72, 1.18)):
                vary.inputs[i + 1].default_value = v
            link(noise.outputs[0], vary.inputs[0])
            mix = n.new("ShaderNodeMix")
            mix.data_type, mix.blend_type = "RGBA", "MULTIPLY"
            mix.inputs[0].default_value, mix.inputs[6].default_value = 1, col
            link(vary.outputs[0], mix.inputs[7])
            if kind in self.BRICKS:
                link(self.bricks(t, at, apart, kind, col), mix.inputs[6])
            link(mix.outputs[2], p.inputs["Base Color"])
            bump = n.new("ShaderNodeBump")
            bump.inputs["Strength"].default_value, bump.inputs["Distance"].default_value = 0.25, 0.1
            link(noise.outputs[0], bump.inputs["Height"])
            link(bump.outputs[0], p.inputs["Normal"])
            if self.wet and kind in ("Asphalt", "Concrete", "Pavement"):  # water stands in the low places
                pools = n.new("ShaderNodeTexNoise")
                pools.inputs["Scale"].default_value, pools.inputs["Detail"].default_value = 0.09, 3
                link(at.outputs["Position"], pools.inputs["Vector"])
                shine = n.new("ShaderNodeMapRange")
                for i, v in enumerate((0.44, 0.6, 0.62, 0.06)):
                    shine.inputs[i + 1].default_value = v
                link(pools.outputs[0], shine.inputs[0])
                link(shine.outputs[0], p.inputs["Roughness"])
                flat = n.new("ShaderNodeMapRange")
                for i, v in enumerate((0.44, 0.58, 0.25, 0.01)):
                    flat.inputs[i + 1].default_value = v
                link(pools.outputs[0], flat.inputs[0])
                link(flat.outputs[0], bump.inputs["Strength"])
        return m

    def bricks(self, t, at, apart, kind, col):
        n, link = t.nodes, t.links.new

        def do(op, a, b=None):
            x = n.new("ShaderNodeMath")
            x.operation = op
            for i, v in enumerate((a, b)):
                if isinstance(v, (int, float)):
                    x.inputs[i].default_value = v
                elif v is not None:
                    link(v, x.inputs[i])
            return x.outputs[0]

        way = n.new("ShaderNodeSeparateXYZ")
        link(at.outputs["Normal"], way.inputs[0])
        side = do("GREATER_THAN", do("ABSOLUTE", way.outputs[0]), 0.5)
        flat = do("GREATER_THAN", do("ABSOLUTE", way.outputs[2]), 0.5)
        x, y, z = apart.outputs
        u = do("ADD", do("MULTIPLY", x, do("SUBTRACT", 1, side)), do("MULTIPLY", y, side))
        v = do("ADD", do("MULTIPLY", z, do("SUBTRACT", 1, flat)), do("MULTIPLY", y, flat))
        both = n.new("ShaderNodeCombineXYZ")
        link(u, both.inputs[0])
        link(v, both.inputs[1])
        brick = n.new("ShaderNodeTexBrick")
        link(both.outputs[0], brick.inputs["Vector"])
        wide, high = self.BRICKS[kind]
        for name, value in {"Scale": 1, "Mortar Size": 0.035, "Mortar Smooth": 0.3, "Brick Width": wide, "Row Height": high, "Color1": col, "Color2": (*[c * 0.86 for c in col[:3]], 1), "Mortar": (*[c * 0.4 for c in col[:3]], 1)}.items():
            brick.inputs[name].default_value = value
        if kind in ("CeramicTiles", "Pavement"):
            brick.offset = 0
        return brick.outputs[0]


class Stage:
    def __init__(self, work, shot):
        self.work, self.shot = work, shot
        bake.reset()
        self.scene = bpy.context.scene
        self.materials = Materials(shot.get("wet", True))
        self.layout = {}
        for path in glob.glob(os.path.join(ROOT, "assets", "props", "*.json")):
            self.layout |= json.load(open(path))
        self.poses = json.load(open(os.path.join(work, "poses.json")))
        rows = [r for r in json.load(open(os.path.join(work, "map.json"))) if self.isNear(r)]
        self.lamps, self.leaves, self.tinted, self.moving = [], {}, {}, []
        self.takes = {}
        self.load(rows)
        for row in rows:
            self.add(row)
        self.cast()

    def isNear(self, row):
        """Whatever the shot never sees costs time all the same."""
        far, eye = self.shot.get("far", 420), Vector(self.shot["middle"])
        if (Vector(row["cf"][:3]) - eye).length > far + max(row.get("size") or [0]) / 2:
            return False
        return not (row.get("name") in self.shot.get("without", ()))

    def load(self, rows):
        want = {r["prop"] for r in rows if r.get("prop")}
        for actor in self.shot.get("actors", ()):
            want |= {actor["who"] + n for n in LIMBS}
        want |= {"TravelerB" + n for n in ARMS}  # the player's own arms
        want |= {c["prop"] for c in self.shot.get("props", ())}
        self.meshes = {}
        for path in sorted(glob.glob(os.path.join(self.work, "models", "*.blend"))):
            with bpy.data.libraries.load(path) as (there, here):
                here.objects = [n for n in there.objects if n in want and n not in self.meshes]
            for ob in here.objects:
                self.meshes[ob.name] = ob.data
        missing = want - set(self.meshes)
        assert not missing, missing

    def tint(self, mesh, color):
        key = (mesh.name, tuple(color))
        if key not in self.tinted:
            ob = bpy.data.objects.new("t", mesh.copy())
            preview.tint(ob, lin(color))
            ob.data.materials[0] = ob.material_slots[0].material
            self.tinted[key] = ob.data
        return self.tinted[key]

    def link(self, name, data, at):
        ob = bpy.data.objects.new(name, data)
        self.scene.collection.objects.link(ob)
        ob.matrix_world = at
        return ob

    def add(self, row):
        at, size = matrix(row["cf"]), row["size"]
        if "gui" in row:
            self.addGui(row, at)
        elif "letters" in row:
            self.addLetters(row, at)
        elif "light" in row:
            self.addLamp(row, at)
        elif row.get("prop"):
            info = self.layout[row["prop"]]
            k = [a / b for a, b in zip(size, info["size"])]
            local = Matrix.Diagonal((*k, 1)) @ Matrix.Translation(-Vector(info["middle"])) @ BACK
            ob = self.link(row["prop"], self.meshes[row["prop"]], B @ at @ local)
            if row.get("moves"):
                self.leaves.setdefault(row["moves"], []).append((ob, at.copy(), local))
        else:
            m = kit.Mesh()
            if row["shape"] == "Cylinder":
                m.cylinder((-size[0] / 2, 0, 0), (size[0] / 2, 0, 0), size[1] / 2, "x", n=20)
            elif row["shape"] == "Ball":
                r = size[0] / 2
                m.lathe([(math.sin(math.pi * i / 10) * r, -math.cos(math.pi * i / 10) * r) for i in range(11)], "x", n=16)
            else:
                m.box((0, 0, 0), size, "x")
            ob = m.build(row["name"], {"x": self.materials(row)})
            ob.matrix_world = B @ at @ BACK
            if row["material"] in ("Glass", "SmoothPlastic") and row["t"] > 0.2:
                ob.visible_shadow = False

    def addGui(self, row, at):
        path = os.path.join(self.work, f"gui_{os.getpid()}_{len(bpy.data.images)}.png")
        guis.draw(row, os.path.join(HERE, "fonts")).save(path)
        image = bpy.data.images.load(path)
        image.pack()
        os.remove(path)
        m = bpy.data.materials.new("gui")
        m.use_nodes = True
        t = m.node_tree
        p, x = t.nodes["Principled BSDF"], t.nodes.new("ShaderNodeTexImage")
        x.image = image
        t.links.new(x.outputs[0], p.inputs["Base Color"])
        t.links.new(x.outputs[1], p.inputs["Alpha"])
        t.links.new(x.outputs[0], p.inputs["Emission Color"])
        p.inputs["Roughness"].default_value, p.inputs["Emission Strength"].default_value = 1, row["shine"] * 0.35
        w, h = row["size"][0] / 2, row["size"][1] / 2
        me = bpy.data.meshes.new("gui")
        me.from_pydata([(-w, -h, 0.012), (w, -h, 0.012), (w, h, 0.012), (-w, h, 0.012)], [], [(0, 1, 2, 3)])
        uv = me.uv_layers.new()
        for i, c in enumerate(((0, 0), (1, 0), (1, 1), (0, 1))):
            uv.data[i].uv = c
        me.materials.append(m)
        self.link("gui", me, B @ at).visible_shadow = False

    def addLetters(self, row, at):
        c = bpy.data.curves.new("text", "FONT")
        c.body, c.align_x, c.align_y = row["letters"], "CENTER", "CENTER"
        c.font = bpy.data.fonts.load(os.path.join(FONTS, "Anton-Regular.ttf"), check_existing=True)
        ob = self.link("text", c, Matrix())
        bpy.context.view_layer.update()
        f = min(row["size"][0] * 0.86 / ob.dimensions.x, row["size"][1] * 0.7 / ob.dimensions.y)
        m = bpy.data.materials.new("text")
        m.use_nodes = True
        p, col = m.node_tree.nodes["Principled BSDF"], (*lin(row["color"]), 1)
        p.inputs["Base Color"].default_value = p.inputs["Emission Color"].default_value = col
        p.inputs["Emission Strength"].default_value = 2.2 if row["lit"] else 0
        m["shines"] = True
        c.materials.append(m)
        ob.matrix_world = B @ at @ Matrix.Diagonal((f, f, f, 1))

    def addLamp(self, row, at):
        """A lamp as Roblox has it: even up to its range, where it ends."""
        isEmergency = row["power"] == "emergency"
        if row["range"] <= 0 or row["brightness"] <= 0 or isEmergency and not self.shot.get("emergency"):
            return None
        isSpot = row["light"] == "SpotLight"
        d = bpy.data.lights.new("lamp", "SPOT" if isSpot else "POINT")
        d.color, d.shadow_soft_size, d.use_shadow, d.use_nodes = lin(row["color"]), row.get("soft", 0.35), True, True
        t = d.node_tree
        fall, path = t.nodes.new("ShaderNodeLightFalloff"), t.nodes.new("ShaderNodeLightPath")
        fall.inputs[0].default_value = 1

        def do(op, a, b):
            x = t.nodes.new("ShaderNodeMath")
            x.operation = op
            for i, v in enumerate((a, b)):
                if isinstance(v, (int, float)):
                    x.inputs[i].default_value = v
                else:
                    t.links.new(v, x.inputs[i])
            return x.outputs[0]

        share = do("DIVIDE", path.outputs["Ray Length"], row["range"])
        left = do("MAXIMUM", do("SUBTRACT", 1, do("MULTIPLY", share, share)), 0)
        shine = next(x for x in t.nodes if x.type == "EMISSION")
        t.links.new(do("MULTIPLY", fall.outputs["Constant"], do("MULTIPLY", left, left)), shine.inputs["Strength"])
        if isSpot:
            d.spot_size, d.spot_blend = math.radians(min(row["angle"], 178)), row.get("blend", 0.35)
        d.cycles.use_multiple_importance_sampling = False
        d.energy = LAMP * row["brightness"] * (0.5 if isEmergency else 1)
        if isEmergency:
            d.color = (d.color[0], d.color[1] * 0.7, d.color[2] * 0.7)
        ob = self.link("lamp", d, Matrix())
        ob.visible_glossy = self.shot.get("glints", True)
        lamp = {"ob": ob, "row": row, "energy": d.energy, "power": row["power"]}
        self.aim(lamp, at)
        self.lamps.append(lamp)
        return lamp

    def aim(self, lamp, at):
        row, s = lamp["row"], lamp["row"]["size"]
        ways = {"Front": (0, 0, -1), "Back": (0, 0, 1), "Bottom": (0, -1, 0), "Top": (0, 1, 0), "Left": (-1, 0, 0), "Right": (1, 0, 0)}
        way = Vector(ways.get(row["face"], (0, -1, 0)))
        aim = at.to_3x3() @ way
        inset = row.get("inset", 0.35) + abs(way.dot(Vector(s))) / 2
        lamp["at"], lamp["aim"] = at.translation + aim * inset, aim
        lamp["ob"].location = B @ lamp["at"]
        lamp["ob"].rotation_mode = "QUATERNION"
        lamp["ob"].rotation_quaternion = (B.to_3x3() @ aim).to_track_quat("-Z", "Y")

    # ------------------------------------------------------------------ whoever is in the shot

    def body(self, who):
        limbs = {}
        for name in self.layout:
            if name.startswith(who) and name[len(who):] in LIMBS:
                limbs[name[len(who):]] = self.link(name, self.meshes[name], Matrix())
        assert len(limbs) == 15, (who, limbs.keys())
        return limbs

    def cast(self):
        for actor in self.shot.get("actors", ()):
            actor["limbs"] = self.body(actor["who"])
        for prop in self.shot.get("props", ()):
            mesh = self.meshes[prop["prop"]]
            if prop.get("tint"):
                mesh = self.tint(mesh, prop["tint"])
            prop["ob"] = self.link(prop["prop"], mesh, Matrix())
        for lamp in self.shot.get("lamps", ()):
            row = {"light": "SpotLight", "size": [0, 0, 0], "face": "Front", "power": "own", "inset": 0, "soft": 0.08, "angle": 60} | lamp
            lamp["lamp"] = self.addLamp(row, standing((0, 0, 0), 0))
        if self.shot.get("take"):
            name = self.shot["take"]
            self.take = json.load(open(os.path.join(self.work, name + ".json")))[0]
            self.arms = {n: self.link("Arm" + n, self.sleeve(n), Matrix()) for n in ARMS}
            self.pieces = {}
            for n, part in enumerate(self.take["parts"]):  # the flashlight of the game
                if part["name"] in ("Piece", "Button", "Glass") and self.shot.get("arms", True):
                    self.pieces[n] = self.piece(part, next(r for f in self.take["frames"] for r in f["parts"] if r[0] == n + 1)[2:5])
            self.fist = self.closedHand() if self.shot.get("arms", True) else None
            self.torch = [self.addLamp({"light": "SpotLight", "size": [0, 0, 0], "face": "Front", "power": "own", "inset": 0, "soft": 0.05, "angle": 60, "range": 60, "brightness": 1, "color": [1, 1, 1], "blend": 0.6}, Matrix()) for _ in range(2)]
            for lamp in self.torch:
                self.spare(lamp)

    def closedHand(self):
        """The hand of the game around the flashlight (client/Motion/Fist): its round pieces, melted into one skin.
        Returns the object and the number of the piece it moves with, or None if nobody holds one in this take."""
        rows = next((r for f in self.take["frames"] if (r := [p for p in f["parts"] or [] if self.take["parts"][p[0] - 1]["name"] == "Finger"])), None)
        if not rows:
            return None
        base, whole = matrix(rows[0][5:17]).inverted(), bmesh.new()
        for row in rows:
            size = row[2:5]
            at = B @ base @ matrix(row[5:17]) @ BACK
            if self.take["parts"][row[0] - 1]["shape"] == "Rod":  # along X
                at = at @ Matrix.Rotation(math.radians(90), 4, "Y") @ Matrix.Diagonal((size[1], size[1], size[0], 1))
                bmesh.ops.create_cone(whole, cap_ends=True, segments=24, radius1=0.5, radius2=0.5, depth=1, matrix=at)
            else:
                bmesh.ops.create_uvsphere(whole, u_segments=24, v_segments=16, radius=0.5, matrix=at @ Matrix.Diagonal((*[size[0]] * 3, 1)))
        mesh = bpy.data.meshes.new("Fist")
        whole.to_mesh(mesh)
        whole.free()
        skin = bpy.data.materials.new("Fist")
        skin.use_nodes = True
        n, link = skin.node_tree.nodes, skin.node_tree.links.new
        p = n["Principled BSDF"]
        blood, mixed, fine, bump = n.new("ShaderNodeTexNoise"), n.new("ShaderNodeMix"), n.new("ShaderNodeTexNoise"), n.new("ShaderNodeBump")
        blood.inputs["Scale"].default_value, fine.inputs["Scale"].default_value = 7, 70
        mixed.data_type = "RGBA"
        mixed.inputs["A"].default_value, mixed.inputs["B"].default_value = (*lin((0.74, 0.55, 0.45)), 1), (*lin((0.80, 0.63, 0.53)), 1)
        bump.inputs["Strength"].default_value, bump.inputs["Distance"].default_value = 0.25, 0.01
        link(blood.outputs["Fac"], mixed.inputs["Factor"])
        link(mixed.outputs["Result"], p.inputs["Base Color"])
        link(fine.outputs["Fac"], bump.inputs["Height"])
        link(bump.outputs["Normal"], p.inputs["Normal"])
        p.inputs["Roughness"].default_value = 0.55
        p.inputs["Subsurface Weight"].default_value, p.inputs["Subsurface Scale"].default_value = 0.15, 0.03
        mesh.materials.append(skin)
        ob = self.link("Fist", mesh, Matrix())
        melt, soft = ob.modifiers.new("melt", "REMESH"), ob.modifiers.new("soft", "SMOOTH")
        melt.mode, melt.voxel_size, melt.use_smooth_shade = "VOXEL", 0.012, True
        soft.factor, soft.iterations = 0.5, 5
        return ob, rows[0][0] - 1

    def sleeve(self, name):
        """Lamps right above burn the pale cloth out: `sleeve` is a darker colour for it. The hands keep theirs."""
        mesh, color = self.meshes["TravelerB" + name], self.shot.get("sleeve")
        return self.tint(mesh, color) if color and "Hand" not in name else mesh

    def spare(self, lamp):
        """The flashlight in the hand does not light the hand that holds it, and gets no shadow from it."""
        own = bpy.data.collections.new("Own")
        for ob in [*self.arms.values(), *self.pieces.values(), *([self.fist[0]] if self.fist else [])]:
            own.objects.link(ob)
        for entry in own.collection_objects:
            entry.light_linking.link_state = "EXCLUDE"
        lamp["ob"].light_linking.receiver_collection = own
        lamp["ob"].light_linking.blocker_collection = own

    def piece(self, part, size):
        m = kit.Mesh()
        if part["shape"] == "Rod":
            m.cylinder((-size[0] / 2, 0, 0), (size[0] / 2, 0, 0), size[1] / 2, "x", n=28)
        else:
            m.box((0, 0, 0), size, "x")
        kind = "Neon" if part["glows"] else "Metal"
        ob = m.build(part["name"], {"x": self.materials({"material": kind, "color": part["color"], "t": 0})})
        if part["glows"]:
            ob.visible_shadow = False
        return ob

    def play(self, i):
        """Everything where it is in frame `i` of the shot."""
        shot, t = self.shot, i / shots.FPS
        for actor in shot.get("actors", ()):
            frames = self.poses[actor["take"]]["frames"]
            at = i - round(actor.get("starts", 0) * shots.FPS)
            pose = frames[max(0, min(at, len(frames) - 1))]
            place = actor["at"](t) if callable(actor["at"]) else actor["at"]
            base = standing(place[:3], place[3])
            for limb, ob in actor["limbs"].items():
                self.move(ob, B @ base @ matrix(pose[limb]) @ BACK, i)
                ob.hide_render = "only" in actor and not (limb.startswith(actor["only"]) and "Arm" in limb + "Arm" * ("Hand" in limb))
        for prop in shot.get("props", ()):
            x, y, z, yaw = prop["at"](t) if callable(prop["at"]) else prop["at"]
            self.move(prop["ob"], B @ standing((x, y, z), yaw) @ BACK, i)
        if shot.get("take"):
            self.playTake(i, i + round(shot.get("takeFrom", 0) * shots.FPS))
        for name, turn in shot.get("doors", {}).items():
            self.swing(name, turn(t), i)
        power = shot.get("power", lambda t, lamp: 1)
        for lamp in self.lamps:
            if lamp["power"] in ("power", "always"):
                lamp["now"] = power(t, lamp["row"]) if lamp["power"] == "power" else shot.get("always", 1)
        for own in shot.get("lamps", ()):
            lamp = own["lamp"]
            spot = own["at"](t)
            eye, target = Vector(spot[0]), Vector(spot[1])
            aim = (target - eye).normalized()
            lamp["at"], lamp["aim"], lamp["now"] = eye, aim, own.get("shines", lambda t: 1)(t)
            lamp["ob"].location = B @ eye
            lamp["ob"].rotation_quaternion = (B.to_3x3() @ aim).to_track_quat("-Z", "Y")
        for lamp in self.lamps:
            lamp["ob"].data.energy = lamp["energy"] * lamp.get("now", 1)
            lamp["ob"].hide_render = lamp.get("now", 1) <= 0.002
        glow = shot.get("glow", lambda t: 1)(t)
        for m in self.shining:
            m[0].default_value = m[1] * glow
        self.look(i, t)

    def swing(self, name, degrees, i):
        """Opens a door of the map about its hinge."""
        for ob, at, local in self.leaves[name]:
            side = self.shot.get("hinge", -1) * 2.45
            hinge = at @ Matrix.Translation((side, 0, 0)) @ Matrix.Rotation(math.radians(degrees), 4, "Y") @ Matrix.Translation((-side, 0, 0))
            self.move(ob, B @ hinge @ local, i)

    def move(self, ob, to, i):
        ob.rotation_mode = "QUATERNION"
        ob.matrix_world = to
        for path in ("location", "rotation_quaternion", "scale"):
            ob.keyframe_insert(path, frame=i)

    def playTake(self, i, there):
        """Frame `there` of the take is seen in frame `i` of the shot: the keys belong to `i`."""
        frames = self.take["frames"]
        frame = frames[max(0, min(there, len(frames) - 1))]
        self.eye = frame["eye"]
        seen = set()
        for row in frame["parts"] or []:
            part = self.take["parts"][row[0] - 1]
            at = matrix(row[5:17])
            if part["isBody"] and part["name"] in self.arms and row[1] < 0.5:
                name = part["name"]
                seen.add(name)
                k = 1.32
                at = self.nearer(at, 0.17)  # a real hand is thinner than the block: up, into the grip
                self.move(self.arms[name], B @ at @ Matrix.Scale(k, 4) @ BACK, i)
            elif self.fist and row[0] - 1 == self.fist[1]:
                seen.add("Fist")
                self.move(self.fist[0], B @ self.nearer(at) @ BACK, i)
            elif row[0] - 1 in self.pieces and row[1] < 0.5:
                seen.add(row[0] - 1)
                self.move(self.pieces[row[0] - 1], B @ self.nearer(at) @ BACK, i)
            elif part["name"] in self.leaves:
                for ob, _, local in self.leaves[part["name"]]:
                    if "doors" not in self.shot:
                        self.move(ob, B @ at @ local, i)
        for name, ob in [*self.arms.items(), *self.pieces.items(), *([("Fist", self.fist[0])] if self.fist else [])]:
            ob.hide_render = name not in seen or not self.shot.get("arms", True)
        lights = frame["lights"] or []
        for lamp, light in zip(self.torch, list(lights) + [None, None]):
            lamp["now"] = 0
            if light:
                at = matrix(light["at"])
                lamp["row"] |= {"range": light["range"], "angle": light["angle"], "color": light["color"], "brightness": light["brightness"]}
                lamp["ob"].data.spot_size = math.radians(light["angle"])
                lamp["ob"].data.color = lin(light["color"])
                lamp["now"] = light["brightness"] * self.shot.get("torch", 1.6)
                self.aim(lamp, at)

    def nearer(self, at, up=0.0):
        return Matrix.Translation(matrix(self.eye).to_3x3() @ (Vector(self.shot.get("armsAt", ARMS_AT)) + Vector((0, up, 0)))) @ at

    def look(self, i, t):
        c = self.shot["camera"]
        if c == "take":
            at = matrix(self.eye) @ Matrix.Rotation(math.radians(self.shot.get("tilt", 0)), 4, "X")
            fov = self.shot.get("fov", 46)
            shake = self.shot.get("shake")
            if shake:
                at = at @ shake(t)
            to = B @ at
        else:
            eye, target, fov, *roll = c(t)
            aim = (B.to_3x3() @ (Vector(target) - Vector(eye))).to_track_quat("-Z", "Y").to_matrix().to_4x4()
            to = Matrix.Translation(B @ Vector(eye)) @ aim @ Matrix.Rotation(math.radians(roll[0] if roll else 0), 4, "Z")
        self.fov = fov
        self.move(self.eyeOb, to, i)
        self.eyeOb.data.angle = math.radians(fov)
        focus = self.shot.get("focus")
        if focus:
            distance, stops = focus(t)
            self.eyeOb.data.dof.use_dof = True
            self.eyeOb.data.dof.focus_distance, self.eyeOb.data.dof.aperture_fstop = distance, stops

    # ------------------------------------------------------------------ drawing

    def prepare(self, samples, scale):
        scene, shot = self.scene, self.shot
        cam = bpy.data.cameras.new("eye")
        cam.clip_start, cam.clip_end, cam.sensor_fit = 0.05, 3000, "VERTICAL"
        self.eyeOb = self.link("eye", cam, Matrix())
        scene.camera = self.eyeOb
        world = bpy.data.worlds.new("night")
        world.use_nodes = True
        sky = shot.get("sky", (0.010, 0.014, 0.022))
        world.node_tree.nodes["Background"].inputs[0].default_value = (*sky, 1)
        scene.world = world
        if shot.get("moon", 0.05) > 0:
            moon = bpy.data.lights.new("moon", "SUN")
            moon.energy, moon.angle, moon.color = shot.get("moon", 0.05), 0.03, (0.62, 0.74, 1)
            self.link("moon", moon, Matrix()).rotation_euler = (math.radians(shot.get("moonTilt", -52)), math.radians(shot.get("moonTurn", 28)), 0)
        self.shining = []
        for m in bpy.data.materials:
            m.cycles.emission_sampling = "NONE"
            if m.get("shines") and m.node_tree:
                strength = m.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"]
                self.shining.append((strength, strength.default_value))
        r, c = scene.render, scene.cycles
        r.engine = "CYCLES"
        r.resolution_x, r.resolution_y = round(WIDTH * scale), round(HEIGHT * scale)
        r.film_transparent, r.use_persistent_data, r.use_motion_blur = True, True, shot.get("blur", 0.5) > 0
        r.motion_blur_shutter = shot.get("blur", 0.5) or 0.5
        r.fps = shots.FPS
        r.threads_mode, r.threads = "FIXED", int(os.environ.get("THREADS", "4"))
        c.samples, c.use_adaptive_sampling, c.adaptive_threshold = samples, True, 0.02
        c.max_bounces, c.diffuse_bounces, c.glossy_bounces = 3, 1, 1
        c.transmission_bounces, c.transparent_max_bounces = 2, 8
        c.sample_clamp_indirect, c.sample_clamp_direct = 2, 20
        c.use_denoising, c.denoiser, c.denoising_input_passes = True, "OPENIMAGEDENOISE", "RGB_ALBEDO_NORMAL"
        c.denoising_prefilter = "FAST"
        c.use_light_tree = True
        scene.view_settings.view_transform = "Raw"
        layer = scene.view_layers[0]
        layer.use_pass_z = True
        r.image_settings.file_format = "OPEN_EXR_MULTILAYER"
        r.image_settings.color_depth, r.image_settings.exr_codec = "16", "ZIP"

    def draw(self, i, path):
        self.scene.frame_set(i)
        self.play_lamps_only(i)
        self.scene.render.filepath = path + ".exr"
        bpy.ops.render.render(write_still=True)
        eye = BACK @ self.eyeOb.matrix_world
        lamps = []
        for lamp in self.lamps:
            now = lamp.get("now", 1)
            if now > 0.002:
                row = lamp["row"]
                lamps.append({"at": list(lamp["at"]), "aim": list(lamp["aim"]), "range": row["range"], "angle": row["angle"] if row["light"] == "SpotLight" else 0, "color": lin(row["color"]), "power": row["brightness"] * now if lamp["power"] != "own" or "take" not in self.shot else now, "own": lamp["power"] == "own"})
        json.dump({"fov": self.fov, "eye": [list(r) for r in eye], "lamps": lamps, "t": i / shots.FPS}, open(path + ".json", "w"))

    def play_lamps_only(self, i):
        self.play(i)
        self.scene.frame_set(i)
        # frame_set puts keyed objects where their keys say; lamps, hidden limbs and the lens have no keys
        self.eyeOb.data.angle = math.radians(self.fov)


ARMS_AT = (0.12, 0.3, -0.12)  # the lens of the film sees less below than the one of the game
LIMBS = {"Head", "UpperTorso", "LowerTorso"} | {s + n for s in ("Left", "Right") for n in ("UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot")}
ARMS = [s + n for s in ("Left", "Right") for n in ("UpperArm", "LowerArm", "Hand")]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("work")
    parser.add_argument("out")
    parser.add_argument("shot")
    parser.add_argument("--frames")
    parser.add_argument("--samples", type=int, default=24)
    parser.add_argument("--scale", type=float, default=1)
    o = parser.parse_args()
    shot = shots.SHOTS[o.shot]
    count = round(shot["seconds"] * shots.FPS)
    if o.frames and "-" in o.frames:
        a, b = map(int, o.frames.split("-"))
        wanted = range(a, min(b, count))
    else:
        wanted = [int(n) for n in o.frames.split(",")] if o.frames else range(count)
    os.makedirs(o.out, exist_ok=True)
    wanted = [i for i in wanted if not os.path.exists(os.path.join(o.out, f"{o.shot}_{i:04d}.json"))]
    if not wanted:
        return
    stage = Stage(o.work, shot)
    stage.prepare(o.samples, o.scale)
    for i in range(min(wanted) - 1, max(wanted) + 2):  # keys first: motion blur looks at the frames beside
        stage.play(i)
    for i in wanted:
        stage.draw(i, os.path.join(os.path.abspath(o.out), f"{o.shot}_{i:04d}"))
        print("drawn", o.shot, i, flush=True)


if __name__ == "__main__":
    main()
