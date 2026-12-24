"""Materials, made of maths rather than photos, so nothing here needs a licence.

surface() layers what happens to real things: uneven paint, printed graphics, dirt in the corners, runs
down the sides, dust on top, paint worn off the edges, rust, scratches and smudges.
Colours are given like Roblox's, 0 to 255.
"""

import math

import bpy

MATERIALS = {}


def rgb(r, g, b):
    def linear(c):
        c /= 255
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    return (linear(r), linear(g), linear(b), 1)


class S:
    """A number, colour or direction flowing between nodes. Supports + - * /."""

    def __init__(self, graph, socket):
        self.g, self.socket = graph, socket

    def __add__(self, o):
        return self.g.math("ADD", self, o)

    def __radd__(self, o):
        return self.g.math("ADD", o, self)

    def __sub__(self, o):
        return self.g.math("SUBTRACT", self, o)

    def __rsub__(self, o):
        return self.g.math("SUBTRACT", o, self)

    def __mul__(self, o):
        return self.g.math("MULTIPLY", self, o)

    __rmul__ = __mul__

    def __truediv__(self, o):
        return self.g.math("DIVIDE", self, o)


class Graph:
    def __init__(self, tree):
        self.tree = tree
        coords = self.node("ShaderNodeTexCoord").outputs["Object"]
        x, y, z = self.split(S(self, coords))
        self.x, self.y, self.z = x, z, y * -1  # back to Roblox's axes
        self.position = self.vector(self.x, self.y, self.z)
        self.normal = S(self, self.node("ShaderNodeNewGeometry").outputs["Normal"])
        nx, ny, nz = self.split(self.normal)
        self.nx, self.ny, self.nz = nx, nz, ny * -1

    def node(self, kind, **props):
        n = self.tree.nodes.new(kind)
        for k, v in props.items():
            setattr(n, k, v)
        return n

    def plug(self, value, socket):
        if isinstance(value, S):
            self.tree.links.new(value.socket, socket)
        elif isinstance(value, tuple) and len(socket.default_value) == 3:
            socket.default_value = value[:3]
        else:
            socket.default_value = value

    def math(self, op, a, b=0.0, clamp=False):
        n = self.node("ShaderNodeMath", operation=op, use_clamp=clamp)
        self.plug(a, n.inputs[0])
        self.plug(b, n.inputs[1])
        return S(self, n.outputs[0])

    def clamp(self, a):
        return self.math("ADD", a, 0.0, clamp=True)

    def smooth(self, a, low, high):
        """0 below low, 1 above high."""
        n = self.node("ShaderNodeMapRange", interpolation_type="SMOOTHSTEP")
        for i, v in enumerate((a, low, high, 0.0, 1.0)):
            self.plug(v, n.inputs[i])
        return S(self, n.outputs[0])

    def fract(self, a):
        return self.math("FRACT", a)

    def split(self, v):
        n = self.node("ShaderNodeSeparateXYZ")
        self.plug(v, n.inputs[0])
        return [S(self, o) for o in n.outputs]

    def vector(self, x, y, z):
        n = self.node("ShaderNodeCombineXYZ")
        for i, v in enumerate((x, y, z)):
            self.plug(v, n.inputs[i])
        return S(self, n.outputs[0])

    def stretched(self, sx, sy, sz):
        return self.vector(self.x * sx, self.y * sy, self.z * sz)

    def mix(self, a, b, t):
        """From colour a to colour b."""
        n = self.node("ShaderNodeMix", data_type="RGBA")
        self.plug(t, n.inputs[0])
        self.plug(a, n.inputs[6])
        self.plug(b, n.inputs[7])
        return S(self, n.outputs[2])

    def blend(self, a, b, t):
        """From number a to number b."""
        n = self.node("ShaderNodeMix", data_type="FLOAT")
        self.plug(t, n.inputs[0])
        self.plug(a, n.inputs[2])
        self.plug(b, n.inputs[3])
        return S(self, n.outputs[0])

    def shade(self, colour, amount):
        """Multiplies a colour by a number."""
        n = self.node("ShaderNodeVectorMath", operation="SCALE")
        self.plug(colour, n.inputs[0])
        self.plug(amount, n.inputs[3])
        return S(self, n.outputs[0])

    def noise(self, scale, at=None, detail=5.0, rough=0.6, seed=0.0, bend=0.0):
        n = self.node("ShaderNodeTexNoise", noise_dimensions="4D")
        self.plug(at or self.position, n.inputs["Vector"])
        self.plug(seed, n.inputs["W"])
        self.plug(scale, n.inputs["Scale"])
        self.plug(detail, n.inputs["Detail"])
        self.plug(rough, n.inputs["Roughness"])
        self.plug(bend, n.inputs["Distortion"])
        return S(self, n.outputs[0])

    def cells(self, scale, at=None, feature="F1", output="Distance"):
        n = self.node("ShaderNodeTexVoronoi", feature=feature)
        self.plug(at or self.position, n.inputs["Vector"])
        self.plug(scale, n.inputs["Scale"])
        return S(self, n.outputs[output])

    def occlusion(self, distance, samples=8):
        n = self.node("ShaderNodeAmbientOcclusion", samples=samples)
        n.inputs["Distance"].default_value = distance
        return S(self, n.outputs["AO"])

    def bevel(self, radius, samples=4):
        n = self.node("ShaderNodeBevel", samples=samples)
        n.inputs["Radius"].default_value = radius
        return S(self, n.outputs["Normal"])

    def dot(self, a, b):
        n = self.node("ShaderNodeVectorMath", operation="DOT_PRODUCT")
        self.plug(a, n.inputs[0])
        self.plug(b, n.inputs[1])
        return S(self, n.outputs["Value"])

    def bump(self, height, distance, normal):
        n = self.node("ShaderNodeBump")
        self.plug(height, n.inputs["Height"])
        n.inputs["Distance"].default_value = distance
        self.plug(normal, n.inputs["Normal"])
        return S(self, n.outputs[0])

    def picture(self, image, c, size, facing="+z", tile=False):
        """A picture laid on the prop: c is its middle, size its width and height in studs.

        facing is the side it is read from. Returns its colour, and how solid it is there (0 to 1).
        """
        if facing == "round":  # wrapped once around an upright cylinder; its middle faces +Z
            u = self.math("ARCTAN2", self.x - c[0], self.z - c[2]) / math.tau + 0.5
            n = self.node("ShaderNodeTexImage", image=image, extension="CLIP")
            self.plug(self.vector(u, (self.y - c[1]) / size[1] + 0.5, 0.0), n.inputs[0])
            level = self.math("LESS_THAN", self.math("ABSOLUTE", self.ny), 0.6)
            return S(self, n.outputs["Color"]), S(self, n.outputs["Alpha"]) * level
        sign = 1 if facing[0] == "+" else -1
        axis = facing[1]
        if axis == "z":
            u, v, toward = (self.x - c[0]) * sign, self.y - c[1], self.nz * sign
            off = self.z - c[2]
        elif axis == "x":
            u, v, toward = (self.z - c[2]) * -sign, self.y - c[1], self.nx * sign
            off = self.x - c[0]
        else:
            u, v, toward = self.x - c[0], (self.z - c[2]) * -sign, self.ny * sign
            off = self.y - c[1]
        n = self.node("ShaderNodeTexImage", image=image, extension="REPEAT" if tile else "CLIP")
        self.plug(self.vector(u / size[0] + 0.5, v / size[1] + 0.5, 0.0), n.inputs[0])
        near = self.math("LESS_THAN", self.math("ABSOLUTE", off), size[2] if len(size) > 2 else 0.12)
        solid = S(self, n.outputs["Alpha"]) * self.math("GREATER_THAN", toward, 0.5) * near
        return S(self, n.outputs["Color"]), solid


RUST_DARK, RUST_LIGHT = rgb(54, 34, 26), rgb(116, 72, 46)


def surface(
    name,
    colour,
    rough=0.5,
    metal=0.0,
    tone=0.1,  # how uneven the colour is
    under=rgb(120, 118, 114),  # what shows where the surface has worn off
    under_metal=1.0,
    under_rough=0.42,
    wear=0.3,
    rust=0.0,
    grime=0.45,
    grime_colour=rgb(38, 33, 28),
    runs=0.25,
    dust=0.15,
    dust_colour=rgb(118, 108, 94),
    splash=None,  # (height, how far up): dirt thrown up from the ground
    scratches=0.25,
    grain=0.004,  # height of the fine texture, in studs
    grain_scale=30.0,
    edge=0.035,  # how round the edges look, in studs
    pictures=(),  # what Graph.picture takes, plus optional rough and metal
    pattern=None,  # function(graph) -> colour, height (0 to 1), or None for either
    pattern_depth=0.02,
    seed=0.0,
):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    tree = m.node_tree
    tree.nodes.clear()
    g = Graph(tree)

    contact = g.occlusion(0.35, samples=5)
    near = g.occlusion(0.08, samples=4)
    round_normal = g.bevel(edge)
    # Only outward edges wear; inner corners are hidden from the light.
    fold = g.clamp((1.0 - g.dot(g.normal, round_normal)) * 3.4) * g.smooth(near, 0.55, 0.9)
    broad = g.noise(0.9, seed=seed, detail=4)
    fine = g.noise(7.0, seed=seed + 3.7, detail=7, rough=0.68)

    base, height = colour, None
    if pattern:
        made, height = pattern(g)
        base = made or colour
    base = g.shade(base, 1.0 - tone + (broad * 0.7 + fine * 0.3) * 2.0 * tone)
    roughness = g.clamp(rough + (g.noise(2.6, seed=seed + 9.1, detail=6, rough=0.7) - 0.5) * 0.34)
    metalness = metal
    for p in pictures:
        c, solid = g.picture(p["image"], p["at"], p["size"], p.get("facing", "+z"), p.get("tile", False))
        base = g.mix(base, c, solid)
        if "rough" in p:
            roughness = g.blend(roughness, p["rough"], solid)
        if "metal" in p:
            metalness = g.blend(metalness, p["metal"], solid)

    # Paint worn off the edges
    worn = g.smooth(fold + (fine - 0.5) * 1.5, 1.02 - wear * 0.95, 1.2 - wear * 0.95)
    chips = g.smooth(g.noise(3.1, seed=seed + 21, detail=8, rough=0.72), 0.80 - wear * 0.16, 0.82 - wear * 0.16)
    worn = g.math("MAXIMUM", worn, chips * (0.9 if wear > 0 else 0.0))
    base = g.mix(base, g.shade(under, 0.7 + fine * 0.6), worn)
    roughness = g.blend(roughness, under_rough, worn)
    metalness = g.blend(metalness, under_metal, worn)

    # Rust, in blotches and spreading from worn places
    rusted = None
    if rust > 0:
        spread = g.noise(1.5, seed=seed + 31, detail=9, rough=0.7) + fold * 0.10 + (1.0 - contact) * 0.16
        rusted = g.smooth(spread, 0.78 - rust * 0.42, 0.84 - rust * 0.42)
        tint = g.mix(RUST_DARK, RUST_LIGHT, g.smooth(fine, 0.35, 0.7))
        base = g.mix(base, tint, rusted)
        roughness = g.blend(roughness, 0.88, rusted)
        metalness = g.blend(metalness, 0.0, rusted)

    # Dirt in the corners, runs down the sides, splashes near the ground, dust on top
    corner = g.smooth((1.0 - contact) + (fine - 0.5) * 0.55, 0.22, 0.75)
    upright = 1.0 - g.math("ABSOLUTE", g.ny)
    run = g.noise(1.0, at=g.stretched(7.0, 0.45, 7.0), seed=seed + 41, detail=5, rough=0.62)
    dirt = corner * grime + g.smooth(run, 0.5, 0.78) * upright * runs
    if splash:
        low, reach = splash
        dirt = dirt + (1.0 - g.smooth(g.y + (fine - 0.5) * reach, low, low + reach)) * 0.7
    dirt = g.clamp(dirt)
    base = g.mix(base, grime_colour, dirt * 0.85)
    roughness = g.blend(roughness, 0.85, dirt * 0.8)
    metalness = metalness * (1.0 - dirt * 0.8)
    settled = g.smooth(g.ny, 0.6, 0.95) * g.smooth(broad + fine * 0.5, 0.45, 0.95) * dust
    base = g.mix(base, dust_colour, settled)
    roughness = g.blend(roughness, 0.95, settled)
    metalness = metalness * (1.0 - settled)

    # Scratches: thin lines where stretched noise crosses its middle
    lines = None
    if scratches > 0:
        for turn, stretch in enumerate(((0.35, 9.0, 0.35), (6.0, 0.5, 6.0))):
            n = g.noise(1.7, at=g.stretched(*stretch), seed=seed + 51 + turn, detail=2, rough=0.4, bend=0.6)
            line = 1.0 - g.smooth(g.math("ABSOLUTE", n - 0.5), 0.0, 0.006)
            line = line * g.smooth(g.noise(1.1, seed=seed + 61 + turn), 0.52, 0.62)
            lines = line if lines is None else g.math("MAXIMUM", lines, line)
        lines = lines * scratches
        base = g.mix(base, under, lines * 0.55)
        roughness = g.clamp(roughness + lines * 0.2)

    # A little baked shadow in corners, because Roblox has no map for it
    base = g.shade(base, g.blend(0.62, 1.0, g.occlusion(0.9, samples=6)))

    normal = round_normal
    if height is not None:
        normal = g.bump(height, pattern_depth, normal)
    relief = g.noise(grain_scale, seed=seed + 71, detail=3) * 0.6 + fine * 0.4 - worn * 1.2
    if rusted is not None:
        relief = relief + rusted * (g.noise(18.0, seed=seed + 81, detail=5) * 2.6)
    if lines is not None:
        relief = relief - lines
    normal = g.bump(relief, grain, normal)

    shader = g.node("ShaderNodeBsdfPrincipled")
    g.plug(base, shader.inputs["Base Color"])
    g.plug(roughness, shader.inputs["Roughness"])
    g.plug(metalness, shader.inputs["Metallic"])
    g.plug(normal, shader.inputs["Normal"])
    out = g.node("ShaderNodeOutputMaterial")
    tree.links.new(shader.outputs[0], out.inputs[0])
    colour_light, finish_light = g.node("ShaderNodeEmission"), g.node("ShaderNodeEmission")
    g.plug(base, colour_light.inputs[0])
    g.plug(g.vector(roughness, metalness, 0.0), finish_light.inputs[0])

    def show(channel):
        """Makes the material plainly show its colour or its finish (roughness, metalness), for baking."""
        source = {"colour": colour_light, "finish": finish_light}.get(channel, shader)
        tree.links.new(source.outputs[0], out.inputs[0])

    MATERIALS[name] = m
    SHOW[name] = show
    return m


SHOW = {}
