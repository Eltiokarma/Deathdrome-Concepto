"""Kit del Dominio 1: piezas de bajo polígono, horneado de luz en Blender y salida a Godot.

Coordenadas: x = u (derecha), y = d (hacia el fondo), z = altura, en metros, como en las
tablas del nivel. Godot recibe (u, altura, −d) y cada sala se gira hacia su compuerta.

La colisión la pone `PenalAltiplanoGreybox`. Lo que se dibuja tiene que coincidir con ella:
- Lo que se pisa o frena (suelos, bloques, rampas, plataformas) va en su sitio exacto.
- Un relieve sobresale 0,25 m como mucho hasta 9 m de altura; por encima, libre.
- Lo que no choca no puede parecer que choca.
"""
import json
import math
import time
from pathlib import Path

import bpy
import numpy as np

from denoise import clean

HERE = Path(__file__).resolve().parent
OUT = HERE.parents[1] / "game/levels/domain_01/art"
LAYOUT = json.loads((HERE / "layout.json").read_text())
MODULE = 4.0
LIGHT_RANGE = 4.0  # igual que en domain_surface.gdshader
# Tres ejes en (tangente, bitangente, normal), a la misma distancia de la normal.
AXES = [(math.sqrt(2 / 3), 0.0, 1 / math.sqrt(3)),
        (-1 / math.sqrt(6), 1 / math.sqrt(2), 1 / math.sqrt(3)),
        (-1 / math.sqrt(6), -1 / math.sqrt(2), 1 / math.sqrt(3))]
LIGHT_KNEE = 2.0  # por más foco que haya, la luz no pasa de aquí: nada se quema a blanco


# Losetas viejas que en alta calidad salen de otro material: (loseta, tinte).
STAND_IN = {16: (1, 0.12), 35: (0, 1.0), 51: (18, 1.0), 62: (13, 1.4)}


class Zone:
    """Acumula caras y luces de una zona. `part` separa lo que Godot muestra u oculta aparte:
    "base" y "ceiling" (se quita en las vistas aéreas)."""

    def __init__(self, name):
        self.name = name
        self.faces = []
        self.lights = []
        self.part = "base"
        self.fine = False  # materiales de `surfaces.py`, luz con dirección y aristas biseladas
        self.bevel = 0.07

    # --- Caras -------------------------------------------------------------------------
    def quad(self, points, tile, tint=1.0, out=None, scale=MODULE, fit=False, uv=None,
             smooth=None):
        """Cara de 3 o 4 puntos. `out` es hacia dónde mira: ordena los vértices sola.
        La loseta mide `scale` metros (número o par ancho, alto) y se ancla al mundo, así dos
        caras vecinas empalman; con `fit` se estira una vez sobre la cara. Sin `uv`, el eje U
        va del punto 0 al 1 y el V del último al 0 (arriba de la loseta = lado del punto 3)."""
        if self.fine and tile in STAND_IN:
            tile, factor = STAND_IN[tile]
            tint = tuple(np.multiply(tint, factor)) if isinstance(tint, tuple) else tint * factor
        p = [np.array(q, float) for q in points]
        axis_u = p[1] - p[0]
        width = np.linalg.norm(axis_u)
        axis_u = axis_u / width
        axis_v = p[-1] - p[0]
        axis_v = axis_v - axis_u * axis_v.dot(axis_u)
        height = np.linalg.norm(axis_v)
        axis_v = axis_v / height
        if uv is None:
            su, sv = scale if isinstance(scale, tuple) else (scale, scale)
            if fit:
                uv = [((q - p[0]).dot(axis_u) / width, 1 - (q - p[0]).dot(axis_v) / height)
                      for q in p]
            else:
                uv = [(q.dot(axis_u) / su, -q.dot(axis_v) / sv) for q in p]
        flat = [((q - p[0]).dot(axis_u), (q - p[0]).dot(axis_v)) for q in p]
        normal = np.cross(axis_u, axis_v)
        if out is not None and normal.dot(np.array(out, float)) < 0:
            p, uv, flat = p[::-1], uv[::-1], flat[::-1]
            smooth = smooth[::-1] if smooth else None
        if isinstance(tint, (int, float)):
            tint = (tint,) * 3
        low = np.min(flat, axis=0)
        flat = [tuple(np.array(q) - low) for q in flat]
        self.faces.append({"p": p, "uv": uv, "flat": flat, "tile": tile, "tint": tint,
                           "part": self.part, "size": tuple(np.max(flat, axis=0)),
                           "smooth": smooth})

    def box(self, x0, x1, y0, y1, z0, z1, side, top=None, tint=1.0, top_tint=None, skip="b",
            scale=MODULE, bottom=None, fit=False):
        """Caja. `skip` quita caras: n (y1), s (y0), e (x1), w (x0), t y b (arriba, abajo).
        La de abajo no se dibuja salvo que se pida `skip` sin "b"."""
        top = side if top is None else top
        top_tint = tint if top_tint is None else top_tint
        args = {"scale": scale, "fit": fit}
        cut = min(self.bevel, (x1 - x0) / 5, (y1 - y0) / 5, (z1 - z0) / 5)
        if self.fine and not fit and cut > 0.008 and not set("nsew") & set(skip):
            self._soft_box(x0, x1, y0, y1, z0, z1, side, top, tint, top_tint, skip, scale, cut)
            return
        if "s" not in skip:
            self.quad([(x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1)], side, tint,
                      (0, -1, 0), **args)
        if "n" not in skip:
            self.quad([(x1, y1, z0), (x0, y1, z0), (x0, y1, z1), (x1, y1, z1)], side, tint,
                      (0, 1, 0), **args)
        if "w" not in skip:
            self.quad([(x0, y1, z0), (x0, y0, z0), (x0, y0, z1), (x0, y1, z1)], side, tint,
                      (-1, 0, 0), **args)
        if "e" not in skip:
            self.quad([(x1, y0, z0), (x1, y1, z0), (x1, y1, z1), (x1, y0, z1)], side, tint,
                      (1, 0, 0), **args)
        if "t" not in skip:
            self.quad([(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)], top, top_tint,
                      (0, 0, 1), scale=scale)
        if "b" not in skip:
            self.quad([(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0)],
                      side if bottom is None else bottom, tint, (0, 0, -1), scale=scale)

    def _soft_box(self, x0, x1, y0, y1, z0, z1, side, top, tint, top_tint, skip, scale, c):
        """Caja con los filos matados hacia dentro: el canto recoge la luz como en la obra."""
        capped = "t" not in skip
        high = z1 - c if capped else z1
        low = z0 + c if "b" not in skip else z0
        ring = [((x0 + c, y0), (x1 - c, y0), (0, -1)), ((x1, y0 + c), (x1, y1 - c), (1, 0)),
                ((x1 - c, y1), (x0 + c, y1), (0, 1)), ((x0, y1 - c), (x0, y0 + c), (-1, 0))]
        for index, (a, b, out) in enumerate(ring):
            n, following = np.array(out, float), ring[(index + 1) % 4]
            self.quad([(*a, low), (*b, low), (*b, high), (*a, high)], side, tint, (*out, 0),
                      scale)
            e = following[0]
            m = n + np.array(following[2], float)
            self.quad([(*b, low), (*e, low), (*e, high), (*b, high)], side, tint, (*m, 0), scale)
            for z, edge, way in ((high, z1, 1), (low, z0, -1)):
                if (way > 0 and not capped) or (way < 0 and "b" in skip):
                    continue
                inner = [np.array(q) - n * c for q in (a, b)]
                self.quad([(*a, z), (*b, z), (*inner[1], edge), (*inner[0], edge)], side, tint,
                          (*out, way), scale)
                self.quad([(*b, z), (*e, z), (*inner[1], edge)], side, tint, (*m, way), scale)
        if capped:
            self.quad([(x0 + c, y0 + c, z1), (x1 - c, y0 + c, z1), (x1 - c, y1 - c, z1),
                       (x0 + c, y1 - c, z1)], top, top_tint, (0, 0, 1), scale)
        if "b" not in skip:
            self.quad([(x0 + c, y0 + c, z0), (x1 - c, y0 + c, z0), (x1 - c, y1 - c, z0),
                       (x0 + c, y1 - c, z0)], side, tint, (0, 0, -1), scale)

    def floor(self, x0, x1, y0, y1, z, tile, tint=1.0, scale=MODULE):
        self.quad([(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)], tile, tint, (0, 0, 1),
                  scale)

    def ramp(self, foot, uphill, width, run, rise, base=0.0, tile=4, side=1, tint=1.0,
             scale=MODULE):
        """Rampa igual a `_ramp` del nivel: pie en `foot` (u, d), sube hacia `uphill`."""
        up = np.array([uphill[0], uphill[1], 0.0])
        across = np.array([-up[1], up[0], 0.0])
        start = np.array([foot[0], foot[1], base])
        a, b = start + across * width / 2, start - across * width / 2
        lift = up * run + np.array([0, 0, rise])
        length = math.hypot(run, rise)
        self.quad([a, b, b + lift, a + lift], tile, tint, (0, 0, 1),
                  uv=[(0, length / scale), (width / scale, length / scale), (width / scale, 0),
                      (0, 0)])
        ground = up * run
        for corner, out in ((a, across), (b, -across)):
            self.quad([corner, corner + ground, corner + lift], side, tint, out)

    # --- Piezas ------------------------------------------------------------------------
    def frieze(self, x0, y0, x1, y1, z, height, out, tile=10, tint=1.0, depth=0.12):
        """Cornisa: banda que sobresale `depth` de un muro que va de (x0, y0) a (x1, y1)."""
        n = np.array(out, float) * depth
        a, b = np.array([x0, y0, z], float), np.array([x1, y1, z], float)
        h = np.array([0, 0, height])
        self.quad([a + n, b + n, b + n + h, a + n + h], tile, tint, out, scale=height)
        self.quad([a + h, b + h, b + n + h, a + n + h], 1, tint, (0, 0, 1))
        self.quad([a, b, b + n, a + n], 1, tint * 0.6 if isinstance(tint, float) else tint,
                  (0, 0, -1))

    def stepped_gate(self, x, y, out, width, height, steps=3, step=0.8, depth=0.24, tile=18,
                     tint=1.15):
        """Portada escalonada de huaca alrededor de un vano centrado en (x, y): cada grada es
        más ancha y más baja. `width` y `height` son del hueco; no lo invade."""
        out = np.array([out[0], out[1], 0.0])
        across = np.array([-out[1], out[0], 0.0])
        center = np.array([x, y, 0.0])
        for index in range(steps):
            d = out * depth * (steps - index) / steps
            inner = width / 2 + index * step
            outer = inner + step
            top = height + (steps - index) * step
            for side in (-1, 1):
                a, b = center + across * inner * side, center + across * outer * side
                z = np.array([0, 0, top])
                self.quad([a + d, b + d, b + d + z, a + d + z], tile, tint, out)
                self.quad([b, b + d, b + d + z, b + z], tile, tint * 0.8, across * side)
                if index == 0:
                    z0 = np.array([0, 0, height])
                    self.quad([a, a + d, a + d + z0, a + z0], tile, tint * 0.8, -across * side)
                self.quad([a + z, b + z, b + z + d, a + z + d], 1, tint, (0, 0, 1))
        d = out * depth
        a, b = center - across * width / 2, center + across * width / 2
        low, high = np.array([0, 0, height]), np.array([0, 0, height + steps * step])
        self.quad([a + d + low, b + d + low, b + d + high, a + d + high], tile, tint, out)
        self.quad([a + low, b + low, b + d + low, a + d + low], 1, tint * 0.6, (0, 0, -1))
        self.quad([a + high, b + high, b + d + high, a + d + high], 1, tint, (0, 0, 1))

    def lamp(self, x0, x1, y0, y1, z, tile=12, energy=None, color=(0.86, 0.93, 1.0), spread=170,
             tint=1.0):
        """Panel de luz que mira abajo, con su luz para el horneado (vatios de Blender)."""
        self.quad([(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)], tile, tint, (0, 0, -1),
                  scale=2.0)
        if energy:
            self.area((x0 + x1) / 2, (y0 + y1) / 2, z - 0.06, x1 - x0, y1 - y0, energy, color,
                      spread=spread)

    # --- Luces (solo existen al hornear) -------------------------------------------------
    def area(self, x, y, z, sx, sy, energy, color=(1, 1, 1), direction=(0, 0, -1), spread=170):
        self.lights.append({"type": "AREA", "at": (x, y, z), "size": (sx, sy),
                            "energy": energy, "color": color, "dir": direction,
                            "spread": spread})

    def point(self, x, y, z, energy, color=(1, 1, 1), radius=0.3):
        self.lights.append({"type": "POINT", "at": (x, y, z), "energy": energy, "color": color,
                            "radius": radius})

    def spot(self, x, y, z, energy, direction, angle=60, color=(1, 1, 1), radius=0.3):
        self.lights.append({"type": "SPOT", "at": (x, y, z), "energy": energy, "color": color,
                            "dir": direction, "angle": angle, "radius": radius})

    # --- Horneado y salida -----------------------------------------------------------------
    def _pack(self, size, pad=2):
        """Un rectángulo por cara, en estantes. Devuelve la mayor densidad (px/m) que cabe."""
        def attempt(density, place=False):
            order = []
            for index, face in enumerate(self.faces):
                w = max(2, math.ceil(face["size"][0] * density)) + pad * 2
                h = max(2, math.ceil(face["size"][1] * density)) + pad * 2
                turned = h > w
                if turned:
                    w, h = h, w
                if w > size:
                    return False
                order.append((h, w, index, turned))
            order.sort(reverse=True)
            x = y = shelf = 0
            for h, w, index, turned in order:
                if x + w > size:
                    y, x, shelf = y + shelf, 0, 0
                shelf = max(shelf, h)
                if y + h > size:
                    return False
                if place:
                    face = self.faces[index]
                    sx, sy = face["size"]
                    result = []
                    for fx, fy in face["flat"]:
                        a, b = fx / max(sx, 1e-6), fy / max(sy, 1e-6)
                        if turned:
                            a, b = b, a
                        result.append(((x + pad + a * (w - pad * 2)) / size,
                                       (y + pad + b * (h - pad * 2)) / size))
                    face["light_uv"] = result
                x += w
            return True

        low, high = 0.05, 64.0
        for _step in range(24):
            middle = (low + high) / 2
            low, high = (middle, high) if attempt(middle) else (low, middle)
        assert attempt(low, True), "no caben las caras en el mapa de luz"
        return low

    def _layer(self, tile):
        if not self.fine:
            return tile
        from surfaces import LAYERS
        return LAYERS[tile]

    def triangles(self):
        return sum(len(face["p"]) - 2 for face in self.faces)

    def build(self, bounce, size=1024, samples=24, target=0.6, ambient=(0.13, 0.15, 0.18),
              blockers=()):
        """Arma la malla, hornea la luz y escribe `<zona>.glb` y `<zona>_light.png`.
        `target` es la luz típica del suelo y lo que se pisa: la exposición se ajusta sola para
        dar ese valor, así que las potencias solo cuentan entre ellas. 1.0 enseña la loseta con
        su color; el techo del mapa es LIGHT_RANGE. `ambient` se suma al final, sin sombra. `blockers` son cajas
        [x0, x1, y0, y1, z0, z1] que tapan luz y no se exportan."""
        start = time.time()
        bpy.ops.wm.read_factory_settings(use_empty=True)
        density = self._pack(size)
        scene = bpy.context.scene
        image = bpy.data.images.new("light", size, size, float_buffer=True, alpha=False)
        material = self._material(image)
        objects = [self._object(part, material, bounce)
                   for part in dict.fromkeys(face["part"] for face in self.faces)]
        for index, blocker in enumerate(blockers):
            self._blocker(index, blocker)
        for light in self.lights:
            self._light(light)
        scene.render.engine = "CYCLES"
        scene.cycles.device = "CPU"
        scene.cycles.samples = samples
        scene.cycles.max_bounces = 3
        scene.cycles.diffuse_bounces = 3
        scene.cycles.sample_clamp_indirect = 4.0
        scene.cycles.use_adaptive_sampling = False
        scene.render.bake.use_pass_direct = True
        scene.render.bake.use_pass_indirect = True
        scene.render.bake.use_pass_color = False
        scene.render.bake.margin = 4
        scene.render.bake.margin_type = "EXTEND"
        world = bpy.data.worlds.new("world")
        scene.world = world
        lights = [clean(self._bake(objects, image, material, axis), *self._guides(size))
                  for axis in (AXES if self.fine else [None])]
        light = sum(lights) / len(lights)
        if self.fine:
            self._save_direction(lights, light)
        light = light * (target / self._floor_light(light))
        light = light / (1 + light / LIGHT_KNEE) + np.array(ambient)
        self._save_light(light)
        self._export(objects)
        print(f"{self.name}: {self.triangles()} triángulos, {density:.1f} px/m, "
              f"{len(self.lights)} luces, {time.time() - start:.0f} s")
        return light

    def _bake(self, objects, image, material, axis):
        """Una pasada de luz. Con `axis` se mide la que llega a una superficie inclinada así
        (tangente, bitangente, normal): con tres se reconstruye cualquier relieve."""
        if axis is not None:
            for name, value in zip("TBN", axis):
                material.node_tree.nodes[f"scale_{name}"].inputs["Scale"].default_value = value
        for index, item in enumerate(objects):
            bpy.ops.object.select_all(action="DESELECT")
            item.select_set(True)
            bpy.context.view_layer.objects.active = item
            bpy.context.scene.render.bake.use_clear = index == 0
            bpy.ops.object.bake(type="DIFFUSE")
        size = image.size[0]
        light = np.empty(size * size * 4, np.float32)
        image.pixels.foreach_get(light)
        return light.reshape(size, size, 4)[::-1, :, :3]

    def _save_direction(self, lights, light):
        """Qué parte de la luz trae cada uno de los tres ejes: 1/3 es repartida."""
        from PIL import Image
        weight = np.array((0.2126, 0.7152, 0.0722))
        total = np.maximum(light.dot(weight) * len(lights), 1e-5)
        share = np.dstack([item.dot(weight) / total for item in lights])
        Image.fromarray((np.clip(share, 0, 1) * 255 + 0.5).astype(np.uint8)).save(
            OUT / f"{self.name}_dir.webp", quality=92)

    def _guides(self, size):
        """Color y normal por cara, con su margen, para el reductor de ruido."""
        albedo, normal = np.zeros((size, size, 3)), np.zeros((size, size, 3))
        colors = np.random.default_rng(1).uniform(0.1, 1.0, (len(self.faces), 3))
        for face, color in zip(self.faces, colors):
            y0, y1, x0, x1 = self._pixels(face, size, 2)
            a, b, c = (np.array(q) for q in face["p"][:3])
            out = np.cross(b - a, c - b)
            albedo[y0:y1, x0:x1] = color
            normal[y0:y1, x0:x1] = out / np.linalg.norm(out)
        return albedo, normal

    @staticmethod
    def _pixels(face, size, grow=0):
        """Filas y columnas de la cara en el mapa, con la fila 0 arriba."""
        uv = np.array(face["light_uv"]) * size
        (x0, y0), (x1, y1) = np.round(uv.min(0)).astype(int), np.round(uv.max(0)).astype(int)
        return size - y1 - grow, size - y0 + grow, x0 - grow, x1 + grow

    def _floor_light(self, light):
        """Luz típica de las caras que miran arriba: media geométrica por área, para que un
        solo foco no decida la exposición de toda la zona."""
        size = len(light)
        total = area = 0.0
        for face in self.faces:
            a, b, c = (np.array(q) for q in face["p"][:3])
            normal = np.cross(b - a, c - b)
            if normal[2] < 0.7 * np.linalg.norm(normal) or face["part"] != "base":
                continue
            y0, y1, x0, x1 = self._pixels(face, size)
            patch = light[y0:y1, x0:x1].dot((0.2126, 0.7152, 0.0722))
            patch = np.log(patch + 1e-4).mean()
            weight = face["size"][0] * face["size"][1]
            total, area = total + patch * weight, area + weight
        return math.exp(total / area)

    def _save_light(self, light):
        from PIL import Image
        coded = np.sqrt(np.clip(light / LIGHT_RANGE, 0, 1))
        OUT.mkdir(parents=True, exist_ok=True)
        Image.fromarray((coded * 255 + 0.5).astype(np.uint8)).save(
            OUT / f"{self.name}_light.png", optimize=True)

    def _material(self, image):
        material = bpy.data.materials.new("surface")
        material.use_nodes = True
        nodes, links = material.node_tree.nodes, material.node_tree.links
        nodes.clear()
        output = nodes.new("ShaderNodeOutputMaterial")
        diffuse = nodes.new("ShaderNodeBsdfDiffuse")
        color = nodes.new("ShaderNodeVertexColor")
        color.layer_name = "Bounce"
        links.new(color.outputs["Color"], diffuse.inputs["Color"])
        if self.fine:
            self._tilt(nodes, links, diffuse)
        links.new(diffuse.outputs["BSDF"], output.inputs["Surface"])
        target = nodes.new("ShaderNodeTexImage")
        target.image = image
        where = nodes.new("ShaderNodeUVMap")
        where.uv_map = "Light"
        links.new(where.outputs["UV"], target.inputs["Vector"])
        nodes.active = target
        return material

    @staticmethod
    def _tilt(nodes, links, diffuse):
        """Normal = T·t + B·b + N·n, con la base de cada cara guardada en la malla."""
        previous = None
        for name in "TBN":
            source = nodes.new("ShaderNodeAttribute")
            source.attribute_name = f"axis_{name}"
            scale = nodes.new("ShaderNodeVectorMath")
            scale.operation, scale.name = "SCALE", f"scale_{name}"
            links.new(source.outputs["Vector"], scale.inputs[0])
            if previous is None:
                previous = scale
                continue
            add = nodes.new("ShaderNodeVectorMath")
            add.operation = "ADD"
            links.new(previous.outputs[0], add.inputs[0])
            links.new(scale.outputs[0], add.inputs[1])
            previous = add
        links.new(previous.outputs[0], diffuse.inputs["Normal"])

    @staticmethod
    def _basis(face):
        """Por esquina: T (hacia donde crece la U), B = N × T y N. Igual que en el shader."""
        p, uv = np.array(face["p"][:3]), np.array(face["uv"][:3], float)
        e, d = p[1:] - p[0], uv[1:] - uv[0]
        flat = np.cross(e[0], e[1])
        flat = flat / np.linalg.norm(flat)
        det = d[0][0] * d[1][1] - d[1][0] * d[0][1]
        along = (e[0] * d[1][1] - e[1] * d[0][1]) / det if abs(det) > 1e-12 else e[0]
        for index in range(len(face["p"])):
            n = np.array(face["smooth"][index]) if face["smooth"] else flat
            n = n / np.linalg.norm(n)
            t = along - n * along.dot(n)
            t = t / np.linalg.norm(t)
            yield t, np.cross(n, t), n

    def _object(self, part, material, bounce):
        faces = [face for face in self.faces if face["part"] == part]
        vertices, polygons = [], []
        for face in faces:
            polygons.append(tuple(range(len(vertices), len(vertices) + len(face["p"]))))
            vertices.extend(tuple(point) for point in face["p"])
        mesh = bpy.data.meshes.new(part)
        mesh.from_pydata(vertices, [], polygons)
        base = mesh.uv_layers.new(name="UVMap")
        light = mesh.uv_layers.new(name="Light")
        tint = mesh.color_attributes.new("Tint", "FLOAT_COLOR", "CORNER")
        back = mesh.color_attributes.new("Bounce", "FLOAT_COLOR", "CORNER")
        corner = 0
        for face in faces:
            shift = np.floor(np.min(face["uv"], axis=0))  # UV chicas: menos error de redondeo
            average = np.clip(bounce[face["tile"]] * np.array(face["tint"]), 0, 0.9)
            for uv, light_uv in zip(face["uv"], face["light_uv"]):
                u, v = np.array(uv) - shift
                base.data[corner].uv = (u, 1 - v)
                light.data[corner].uv = (light_uv[0], light_uv[1])
                tint.data[corner].color = (*(min(c / 2, 1) for c in face["tint"]),
                                           self._layer(face["tile"]) / 255)
                back.data[corner].color = (*average, 1)
                corner += 1
        if self.fine:
            base = [axes for face in faces for axes in self._basis(face)]
            for k, name in enumerate("TBN"):
                values = mesh.attributes.new(f"axis_{name}", "FLOAT_VECTOR", "CORNER")
                values.data.foreach_set("vector", np.array([b[k] for b in base]).ravel())
            mesh.normals_split_custom_set([tuple(b[2]) for b in base])
        mesh.uv_layers.active = light  # Blender hornea sobre el UV activo
        mesh.color_attributes.active_color = tint
        mesh.color_attributes.render_color_index = 0
        mesh.materials.append(material)
        item = bpy.data.objects.new(part, mesh)
        bpy.context.scene.collection.objects.link(item)
        return item

    def _blocker(self, index, box):
        x0, x1, y0, y1, z0, z1 = box
        points = [(x, y, z) for x in (x0, x1) for y in (y0, y1) for z in (z0, z1)]
        mesh = bpy.data.meshes.new(f"blocker{index}")
        mesh.from_pydata(points, [], [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6),
                                      (0, 2, 6, 4), (1, 5, 7, 3)])
        bpy.context.scene.collection.objects.link(bpy.data.objects.new(mesh.name, mesh))

    def _light(self, data):
        from mathutils import Vector
        light = bpy.data.lights.new("light", data["type"])
        light.energy = data["energy"]
        light.color = data["color"]
        if data["type"] == "AREA":
            light.shape = "RECTANGLE"
            light.size, light.size_y = data["size"]
            light.spread = math.radians(data["spread"])
        else:
            light.shadow_soft_size = data["radius"]
        if data["type"] == "SPOT":
            light.spot_size = math.radians(data["angle"])
            light.spot_blend = 0.5
        item = bpy.data.objects.new("light", light)
        item.location = data["at"]
        if "dir" in data:
            item.rotation_mode = "QUATERNION"
            item.rotation_quaternion = Vector(data["dir"]).to_track_quat("-Z", "Y")
        bpy.context.scene.collection.objects.link(item)

    def _export(self, objects):
        bpy.ops.object.select_all(action="DESELECT")
        for item in objects:
            item.data.color_attributes.remove(item.data.color_attributes["Bounce"])
            for name in "TBN":
                if f"axis_{name}" in item.data.attributes:
                    item.data.attributes.remove(item.data.attributes[f"axis_{name}"])
            item.data.materials.clear()
            item.select_set(True)
        bpy.ops.export_scene.gltf(
            filepath=str(OUT / f"{self.name}.glb"), export_format="GLB", use_selection=True,
            export_yup=True, export_apply=False, export_materials="NONE",
            export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_normals=True,
            export_tangents=False, export_animations=False, export_skins=False,
            export_morph=False)
