"""Human bodies: a base with someone's age, build and face, standing the way Roblox's R15 bodies stand.

Everything that leaves this file is in Roblox's axes and in studs: X to the body's right, Y up, the face towards -Z,
the soles at Y 0. Needs get_base.py once.
"""

import json
import math
import os

import bpy  # noqa: F401  isort: skip (it makes the next ones available)
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
SEGMENTS = (
    "Head", "UpperTorso", "LowerTorso",
    "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
    "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot",
)
# R15's joints, and the joint of the base each of them is at.
JOINTS = {
    "Neck": "joint-neck", "Waist": "joint-spine-3",
    "Shoulder": "joint-{}-shoulder", "Elbow": "joint-{}-elbow", "Wrist": "joint-{}-hand",
    "Hip": "joint-{}-upper-leg", "Knee": "joint-{}-knee", "Ankle": "joint-{}-ankle",
}
_base = None


def base():
    global _base
    if _base is None:
        path = os.path.join(HERE, "base", "base.npz")
        if not os.path.exists(path):
            raise SystemExit("Run tools/props/get_base.py first.")
        _base = dict(np.load(path))
        _base["joints"] = json.loads(str(_base["joints"]))
    return _base


def between(value, *steps):
    """How much of each named step there is at a value from 0 to 1."""
    at = min(max(value, 0), 1) * (len(steps) - 1)
    low = min(int(at), len(steps) - 2)
    return {steps[low]: 1 - (at - low), steps[low + 1]: at - low}


def turn_to(a, b):
    """The shortest turn from direction a to direction b."""
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    v, c = np.cross(a, b), float(a @ b)
    k = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + k + k @ k / (1 + c)


def about(axis, degrees):
    axis = np.asarray(axis, dtype=float)
    axis = axis / np.linalg.norm(axis)
    a = math.radians(degrees)
    k = np.array([[0, -axis[2], axis[1]], [axis[2], 0, -axis[0]], [-axis[1], axis[0], 0]])
    return np.eye(3) + math.sin(a) * k + (1 - math.cos(a)) * k @ k


class Human:
    """
    man      0 (woman) to 1 (man)
    age      0.5 is about 25, 1 is about 90
    race     how much of each of "caucasian", "asian", "african"
    muscle, weight, height, proportions   0 to 1, 0.5 is average
    face     {shape: amount}: anything of the base except its size. "both/" stands for the left and right one
    tall     in studs, from the soles to the top of the head
    head     how much larger the head is than life: people are smaller on a phone than in life
    arms     how many studs longer they are than life, from the shoulder to the wrist
    calm     lifts the corners of the mouth, which hang on every old face: 0.2 looks neither glad nor sad
    moods    more expressions: {name: {shape: amount}}
    curl     how bent the fingers are, in degrees for each joint: {"Left": 20, "Right": 20}
    """

    def __init__(self, man, age, race=None, muscle=0.5, weight=0.5, height=0.5, proportions=0.5, face=None, tall=5.4, head=1.1, curl=None, thumb=10, arms=0.0, calm=0.0, moods=None):
        b = base()
        self.points = b["points"].astype(np.float64).copy()
        self._macro(man, age, race or {"caucasian": 1}, muscle, weight, height, proportions)
        for name, amount in (face or {}).items():
            self._add(self.points, name, amount)
        for name in ("face/mouthSmileLeft", "face/mouthSmileRight") if calm else ():
            self._add(self.points, name, calm)
        # Expressions, as differences to the face at rest
        self.moods = {}
        self._mood("Blink", {"face/eyeBlinkLeft": 1.0, "face/eyeBlinkRight": 1.0})
        self._mood("Talk", {"face/jawOpen": 0.34, "face/mouthFunnel": 0.12, "face/mouthLowerDownLeft": 0.25, "face/mouthLowerDownRight": 0.25})
        for name, shapes in (moods or {}).items():
            self._mood(name, shapes)
        self._stand(curl or {}, thumb)
        self._scale(tall, head, arms)

    # ------------------------------------------------------------- shapes

    def _add(self, points, name, amount):
        b = base()
        for one in (name.replace("both/", "", 1).replace("*", side) for side in "lr") if name.startswith("both/") else (name,):
            points[b["shape_i/" + one]] += b["shape_d/" + one] * amount

    def _macro(self, man, age, race, muscle, weight, height, proportions):
        b = base()
        ages = between(age, "baby", "child", "young", "old")
        if age >= 0.1875:  # the steps are not even: a baby is 0, a child 0.19, young 0.5, old 1
            ages = between((age - 0.1875) / 0.3125, "child", "young") if age < 0.5 else between((age - 0.5) / 0.5, "young", "old")
        whole = sum(race.values())
        muscles = between(muscle, "minmuscle", "averagemuscle", "maxmuscle")
        weights = between(weight, "minweight", "averageweight", "maxweight")
        heights = between(height, "minheight", "", "maxheight")
        shares = between(proportions, "uncommonproportions", "", "idealproportions")
        for g, gw in {"female": 1 - man, "male": man}.items():
            for a, aw in ages.items():
                for r, rw in race.items():
                    self._macro_add(b, f"macrodetails/{r}-{g}-{a}", gw * aw * rw / whole)
                for m, mw in muscles.items():
                    for w, ww in weights.items():
                        k = gw * aw * mw * ww
                        self._macro_add(b, f"macrodetails/universal-{g}-{a}-{m}-{w}", k)
                        for h, hw in heights.items():
                            self._macro_add(b, f"macrodetails/height/{g}-{a}-{m}-{w}-{h}", k * hw if h else 0)
                        for p, pw in shares.items():
                            self._macro_add(b, f"macrodetails/proportions/{g}-{a}-{m}-{w}-{p}", k * pw if p else 0)

    def _macro_add(self, b, name, amount):
        if amount > 1e-6 and "shape_i/" + name in b:
            self.points[b["shape_i/" + name]] += b["shape_d/" + name] * amount

    def _mood(self, name, shapes):
        points = np.zeros_like(self.points)
        for one, amount in shapes.items():
            self._add(points, one, amount)
        self.moods[name] = points

    # ------------------------------------------------------------- standing

    def _spot(self, name):
        spans = base()["joints"][name]
        return np.concatenate([self.points[a : b + 1] for a, b in spans]).mean(axis=0)

    def _stand(self, curl, thumb):
        """Arms and legs straight down, like the rest pose of R15."""
        b = base()
        bones = list(b["bones"])
        moves = {bone: np.eye(4) for bone in bones}

        def follow(names, about_point, turn):
            step = np.eye(4)
            step[:3, :3] = turn
            step[:3, 3] = about_point - turn @ about_point
            for bone in names:
                moves[bone] = step @ moves[bone]

        def now(name, bone):
            return (moves[bone] @ np.append(self._spot(name), 1))[:3]

        fingers = ("thumb", "index", "middle", "ring", "pinky")
        for side, sign in (("l", 1), ("r", -1)):
            hand = [f"hand_{side}"] + [f"{f}_0{i}_{side}" for f in fingers for i in (1, 2, 3)]
            low = [f"lowerarm_{side}", *hand]
            arm = [f"upperarm_{side}", *low]
            joint = lambda n: f"joint-{side}-{n}"
            follow([f"clavicle_{side}", *arm], self._spot(joint("clavicle")), about((0, 0, 1), -5 * sign))
            top, elbow = now(joint("shoulder"), arm[0]), now(joint("elbow"), arm[0])
            follow(arm, top, turn_to(elbow - top, np.array([0, -1.0, 0])))
            elbow, wrist = now(joint("elbow"), low[0]), now(joint("hand"), low[0])
            follow(low, elbow, turn_to(wrist - elbow, np.array([0, -1.0, 0])))
            wrist = now(joint("hand"), hand[0])
            palm = now(joint("finger-3-1"), hand[0])
            follow(hand, wrist, turn_to(palm - wrist, np.array([0.05 * sign, -1.0, 0.08])))
            # The palm faces the thigh and a little back, as hanging hands do.
            one, last = now(joint("finger-2-1"), hand[0]), now(joint("finger-5-1"), hand[0])
            flat = (one - last) * (1, 0, 1)
            wanted = np.array([-0.42 * sign, 0, 1.0])
            follow(hand, wrist, turn_to(flat, wanted))
            bend = curl.get("Left" if side == "l" else "Right", 17)
            for number, finger in enumerate(fingers):
                for i in (1, 2, 3):
                    chain = [f"{finger}_0{k}_{side}" for k in range(i, 4)]
                    if chain[0] not in moves:
                        continue
                    at = now(joint(f"finger-{number + 1}-{i}"), chain[0])
                    ahead = now(joint(f"finger-{number + 1}-{i + 1}"), chain[0]) - at
                    across = one - last if finger != "thumb" else np.array([0.2 * sign, -1.0, 0.3])
                    across = across - ahead * (across @ ahead) / (ahead @ ahead)
                    much = thumb if finger == "thumb" else bend * (0.8, 1.0, 0.8)[i - 1] * (1 + 0.07 * number)
                    follow(chain, at, about(across, -much * sign if finger != "thumb" else much * sign))
            foot = [f"foot_{side}", f"ball_{side}"]
            shin = [f"calf_{side}", *foot]
            leg = [f"thigh_{side}", *shin]
            hip, knee = now(joint("upper-leg"), leg[0]), now(joint("knee"), leg[0])
            follow(leg, hip, turn_to(knee - hip, np.array([0, -1.0, 0])))
            knee, ankle = now(joint("knee"), shin[0]), now(joint("ankle"), shin[0])
            follow(shin, knee, turn_to(ankle - knee, np.array([0, -1.0, 0])))
            # Feet flat on the ground again
            ankle = now(joint("ankle"), foot[0])
            moves_foot = moves[foot[0]][:3, :3]
            follow(foot, ankle, np.linalg.inv(moves_foot))

        table = np.stack([moves[bone] for bone in bones])
        w = b["weights"]
        blended = np.einsum("pb,bij->pij", w, table)
        full = np.concatenate([self.points, np.ones((len(self.points), 1))], axis=1)
        self.points = np.einsum("pij,pj->pi", blended, full)[:, :3]
        for name, by in self.moods.items():
            self.moods[name] = np.einsum("pij,pj->pi", blended[:, :3, :3], by)

    def _scale(self, tall, head, arms):
        b = base()
        body = np.unique(b["faces"][self._group("body")])
        low, high = self.points[body, 1].min(), self.points[body, 1].max()
        bones = list(b["bones"])
        # A larger head, around the joint it turns on
        share = b["weights"][:, bones.index("head")] + 0.45 * b["weights"][:, bones.index("neck_01")]
        pivot = self._spot("joint-neck")
        self.points += (self.points - pivot) * (head - 1) * share[:, None]
        for by in self.moods.values():
            by *= head
        # High enough that whoever is asked to be so tall is so tall without the larger head
        k = tall / (high - low)
        middle = np.array([0, low, self._spot("joint-pelvis")[2]])
        flip = np.array([-1, 1, -1])  # from the base's axes to Roblox's: the face towards -Z
        self.points = (self.points - middle) * k * flip
        for name in self.moods:
            self.moods[name] = self.moods[name] * k * flip
        for side in "lr" if arms else "":
            share = self.part_weight(*(f"{bone}_{side}" for bone in ("upperarm", "lowerarm", "hand")), *(f"{f}_0{i}_{side}" for f in ("thumb", "index", "middle", "ring", "pinky") for i in (1, 2, 3)))
            top, wrist = self._spot(f"joint-{side}-shoulder")[1], self._spot(f"joint-{side}-hand")[1]
            self.points[:, 1] -= arms * share * np.clip((top - self.points[:, 1]) / (top - wrist), 0, 1)
        self.unit = k  # studs for each of the base's units (a tenth of a metre)
        self.joints = {}
        for name, spot in JOINTS.items():
            if "{}" in spot:
                self.joints["Left" + name] = self._spot(spot.format("l"))
                self.joints["Right" + name] = self._spot(spot.format("r"))
            else:
                self.joints[name] = self._spot(spot)
        self.joints["Root"] = (self.joints["LeftHip"] + self.joints["RightHip"]) / 2 + (0, 0.1 * k, 0)
        self.eyes = [self._spot("joint-l-eye"), self._spot("joint-r-eye")]
        self.mouth = self._spot("joint-mouth")

    # ------------------------------------------------------------- surfaces

    def _group(self, name):
        b = base()
        return b["groups"] == list(b["group_names"]).index(name)

    def part_weight(self, *bones):
        """How much each point belongs to these bones. A name without a side means both."""
        b = base()
        names = list(b["bones"])
        used = [i for i, n in enumerate(names) if n in bones or n[:-2] in bones or n.split("_0")[0] in bones]
        return b["weights"][:, used].sum(axis=1)

    def faces(self, group, keep=None):
        """The faces of a group, those whose points all pass keep(point numbers)."""
        faces = base()["faces"][self._group(group)]
        if keep is not None:
            faces = faces[keep[faces].all(axis=1)]
        return faces

    def tree(self, *faces):
        used = np.concatenate(faces)
        points = [Vector(p) for p in self.points]
        return BVHTree.FromPolygons(points, [list(map(int, f)) for f in used])
