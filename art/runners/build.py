"""Construye los Runners: modela, despliega, hornea, pinta y escribe al juego.

    python3 art/runners/build.py puma supay     # algunos
    python3 art/runners/build.py                # los ocho
    python3 art/runners/build.py --check        # solo cuenta triángulos

Sale `game/entities/runner/models/<id>.glb` (mallas `Hull` y `HullFar`) y tres imágenes:
`_color` (RGB pintura final, A = cuánto la cambia otro color de Runner), `_surface` (R sombra, G rugosidad,
B metal, A luz) y `_normal` (normal en los ejes del modelo, A = golpe de un solo lado). El vértice lleva la normal soldada para el contorno
en COLOR y, en UV2, el número de rueda (0 = casco) y si es la mitad espejada.
"""
import importlib
import json
import os
import sys
from pathlib import Path

import bpy  # antes que bmesh: es quien lo trae
import bmesh
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from PIL import Image

from forge import *
import paint

OUT = Path(__file__).resolve().parents[2] / "game/entities/runner/models"
IDS = ["puma", "kuntur", "chikchi", "lloqlla", "illapa", "wikuna", "supay", "amaru"]
SIZE, SUPER = 1024, 2
AWAY = 20.0                 # las ruedas se hornean lejos del casco: no guardan su sombra
MAX_NEAR, MAX_FAR = 16500, 2600


def select(*items):
    for one in bpy.context.selected_objects:
        one.select_set(False)
    for item in items:
        item.select_set(True)
    bpy.context.view_layer.objects.active = items[0]


def tag(item, number):
    mesh = item.data
    for name in ("paint", "wheel"):
        layer = mesh.attributes.new(name, "INT", "FACE")
        layer.data.foreach_set("value", [
            DARK if name == "paint" and p.material_index == 1 else item[name] for p in mesh.polygons])
    piece = mesh.attributes.new("piece", "INT", "FACE")
    piece.data.foreach_set("value", [number] * len(mesh.polygons))
    mesh.materials.clear()


def half(item):
    """Se queda con la mitad derecha. Devuelve False si no queda nada."""
    mesh = bmesh.new()
    mesh.from_mesh(item.data)
    if not item["wheel"]:
        geom = mesh.verts[:] + mesh.edges[:] + mesh.faces[:]
        bmesh.ops.bisect_plane(mesh, geom=geom, plane_co=(0, 0, 0), plane_no=(-1, 0, 0),
                               clear_outer=True, dist=1e-5)
    bmesh.ops.triangulate(mesh, faces=mesh.faces)
    slim = [f for f in mesh.faces if f.calc_area() < 1e-8]
    bmesh.ops.delete(mesh, geom=slim, context="FACES")
    mesh.to_mesh(item.data)
    left = len(mesh.faces)
    mesh.free()
    return left > 0


def cull(items):
    """Quita las caras que nadie puede ver: las que quedan dentro de otra pieza."""
    points, faces = [], []
    for item in items:
        for flip in (1, -1):
            base = len(points)
            points += [Vector((v.co.x * flip, v.co.y, v.co.z)) for v in item.data.vertices]
            faces += [tuple(base + i for i in p.vertices) for p in item.data.polygons]
    tree = BVHTree.FromPolygons(points, faces)
    rng = np.random.default_rng(5)
    rays = rng.normal(size=(140, 3))
    rays /= np.linalg.norm(rays, axis=1, keepdims=True)
    gone = 0
    for item in items:
        mesh = bmesh.new()
        mesh.from_mesh(item.data)
        hidden = []
        for face in mesh.faces:
            n = face.normal
            spots = [face.calc_center_median()] + [v.co.lerp(face.calc_center_median(), .15)
                                                   for v in face.verts]
            seen = False
            for spot in spots:
                start = spot + n * 4e-4
                for d in rays:
                    way = Vector(d) if n.dot(Vector(d)) > 0 else -Vector(d)
                    if tree.ray_cast(start, way, 6.0)[0] is None:
                        seen = True
                        break
                if seen:
                    break
            if not seen:
                hidden.append(face)
        gone += len(hidden)
        bmesh.ops.delete(mesh, geom=hidden, context="FACES")
        mesh.to_mesh(item.data)
        mesh.free()
    return gone


def unwrap(target, densities):
    select(target)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(58), island_margin=0.0, area_weight=.3,
                             scale_to_bounds=False)
    bpy.ops.uv.average_islands_scale()
    bpy.ops.object.mode_set(mode="OBJECT")
    mesh = target.data
    uv = np.zeros(len(mesh.loops) * 2)
    mesh.uv_layers.active.data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 2) * np.repeat(densities, 3)[:, None]
    mesh.uv_layers.active.data.foreach_set("uv", uv.ravel())
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method="FRACTION", margin=.0045)
    bpy.ops.object.mode_set(mode="OBJECT")


class Oven:
    """Hornea un dato por punto de la imagen con Cycles."""

    def __init__(self, target, size):
        self.target, self.size = target, size
        self.mat = bpy.data.materials.new("bake")
        self.mat.use_nodes = True
        self.tree = self.mat.node_tree
        target.data.materials.clear()
        target.data.materials.append(self.mat)
        scene = bpy.context.scene
        scene.render.engine = "CYCLES"
        scene.render.bake.margin = 0
        scene.render.bake.use_clear = True

    def run(self, kind, build, samples, **more):
        nodes = self.tree.nodes
        nodes.clear()
        out = nodes.new("ShaderNodeOutputMaterial")
        build(nodes, self.tree.links, out)
        image = bpy.data.images.new("b", self.size, self.size, float_buffer=True, alpha=True)
        image.colorspace_settings.name = "Non-Color"
        image.generated_color = (0, 0, 0, 0)
        slot = nodes.new("ShaderNodeTexImage")
        slot.image = image
        nodes.active = slot
        select(self.target)
        bpy.context.scene.cycles.samples = samples
        bpy.ops.object.bake(type=kind, **more)
        data = np.zeros(self.size * self.size * 4, np.float32)
        image.pixels.foreach_get(data)
        bpy.data.images.remove(image)
        return data.reshape(self.size, self.size, 4)

    def normal(self, radius=0.0, samples=1):
        def build(nodes, links, out):
            bsdf = nodes.new("ShaderNodeBsdfDiffuse")
            if radius:
                bevel = nodes.new("ShaderNodeBevel")
                bevel.samples = 8
                bevel.inputs["Radius"].default_value = radius
                links.new(bevel.outputs[0], bsdf.inputs["Normal"])
            links.new(bsdf.outputs[0], out.inputs[0])
        return self.run("NORMAL", build, samples, normal_space="OBJECT")

    def shadow(self, reach, samples):
        def build(nodes, links, out):
            glow = nodes.new("ShaderNodeEmission")
            dark = nodes.new("ShaderNodeAmbientOcclusion")
            dark.samples = 16
            dark.inputs["Distance"].default_value = reach
            links.new(dark.outputs["AO"], glow.inputs["Color"])
            links.new(glow.outputs[0], out.inputs[0])
        return self.run("EMIT", build, samples)


def raster(mesh, size):
    """Posición, pintura, rueda y pieza de cada punto de la imagen, sin pasar por el horno (que redondea)."""
    count = len(mesh.loops)
    index, co = np.zeros(count, int), np.zeros(len(mesh.vertices) * 3)
    mesh.loops.foreach_get("vertex_index", index)
    mesh.vertices.foreach_get("co", co)
    p = co.reshape(-1, 3)[index].reshape(-1, 3, 3)
    uv = np.zeros(count * 2)
    mesh.uv_layers.active.data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 3, 2) * size
    tags = np.zeros((3, count // 3), int)
    mesh.attributes["paint"].data.foreach_get("value", tags[0])
    mesh.attributes["wheel"].data.foreach_get("value", tags[1])
    mesh.attributes["piece"].data.foreach_get("value", tags[2])
    where, best = np.zeros((size, size, 3)), np.full((size, size), -9.0)
    kind, wheel, piece = (np.zeros((size, size), int) for _ in range(3))
    for t, (a, b, c) in enumerate(uv):
        x0, y0 = np.maximum(np.floor(uv[t].min(0) - 1), 0).astype(int)
        x1, y1 = np.minimum(np.ceil(uv[t].max(0) + 1), size).astype(int)
        area = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(area) < 1e-9 or x1 <= x0 or y1 <= y0:
            continue
        u, v = np.meshgrid(np.arange(x0, x1) + .5, np.arange(y0, y1) + .5)
        w1 = ((u - a[0]) * (c[1] - a[1]) - (v - a[1]) * (c[0] - a[0])) / area
        w2 = ((b[0] - a[0]) * (v - a[1]) - (b[1] - a[1]) * (u - a[0])) / area
        low = np.minimum(np.minimum(w1, w2), 1 - w1 - w2)
        box = np.s_[y0:y1, x0:x1]
        ok = (low > -.35) & (low > best[box])
        best[box] = np.where(ok, low, best[box])
        spot = p[t, 0] + w1[..., None] * (p[t, 1] - p[t, 0]) + w2[..., None] * (p[t, 2] - p[t, 0])
        where[box] = np.where(ok[..., None], spot, where[box])
        kind[box] = np.where(ok, tags[0, t], kind[box])
        wheel[box] = np.where(ok, tags[1, t], wheel[box])
        piece[box] = np.where(ok, tags[2, t], piece[box])
    return where, kind, wheel, piece, best > -9


def spread(image, mask, steps):
    """Corre el color hacia afuera de cada isla para que los niveles lejanos no traigan negro."""
    image, mask = image.copy(), mask.copy()
    for _ in range(steps):
        total, count = np.zeros_like(image), np.zeros(mask.shape, np.float32)
        for axis, way in ((0, 1), (0, -1), (1, 1), (1, -1)):
            near = np.roll(mask, way, axis)
            total += np.roll(image, way, axis) * near[..., None]
            count += near
        fresh = ~mask & (count > 0)
        image[fresh] = total[fresh] / count[fresh][:, None]
        mask |= fresh
    return image


def shrink(image, mask):
    n = image.shape[0] // SUPER
    weight = mask.reshape(n, SUPER, n, SUPER).sum((1, 3)).astype(np.float32)
    total = (image * mask[..., None]).reshape(n, SUPER, n, SUPER, -1).sum((1, 3))
    return total / np.maximum(weight, 1)[..., None], weight > 0


def corners(mesh):
    """Posición, normal, imagen, rueda y pintura por esquina, en los ejes del juego."""
    count = len(mesh.loops)
    index = np.zeros(count, int)
    mesh.loops.foreach_get("vertex_index", index)
    co = np.zeros(len(mesh.vertices) * 3)
    mesh.vertices.foreach_get("co", co)
    normal = np.zeros(count * 3)
    mesh.corner_normals.foreach_get("vector", normal)
    uv = np.zeros(count * 2)
    mesh.uv_layers.active.data.foreach_get("uv", uv)
    wheel, kind = np.zeros(count // 3, int), np.zeros(count // 3, int)
    mesh.attributes["wheel"].data.foreach_get("value", wheel)
    mesh.attributes["paint"].data.foreach_get("value", kind)
    swap = lambda a: np.stack([a[:, 0], a[:, 2], -a[:, 1]], 1)
    return (swap(co.reshape(-1, 3)[index]), swap(normal.reshape(-1, 3)), uv.reshape(-1, 2),
            np.repeat(wheel, 3), np.repeat(kind, 3))


def assemble(vehicle, mesh):
    """Espeja el casco, reparte las ruedas en su sitio y suelda las normales del contorno."""
    p, n, uv, wheel, kind = corners(mesh)
    rows = []
    flip = np.array([-1, 1, 1.])
    order = np.arange(len(p)).reshape(-1, 3)[:, ::-1].ravel()

    def add(mask, offset, side, number):
        i = np.nonzero(mask)[0] if side > 0 else order[mask[order]]
        a, b = p[i] * (flip if side < 0 else 1), n[i] * (flip if side < 0 else 1)
        rows.append((a + offset, b, uv[i], np.full(len(i), number), np.full(len(i), side), kind[i]))
    for side in (1, -1):
        add(wheel == 0, 0, side, 0)
    number = 0
    for one in vehicle.wheels:
        x, y, z = one["at"]
        for side in (1, -1):
            number += side > 0 or x > 0
            mask = wheel == one["kind"]
            if x == 0:            # rueda del centro: su mejor cara, a los dos lados
                outer = p[:, 0].reshape(-1, 3).mean(1) > one["kind"] * AWAY - 1e-6
                mask = mask & np.repeat(outer, 3)
            here = np.array([side * x, y, z]) - np.array([one["kind"] * AWAY * side, 0, 0])
            add(mask, here, side, number)
    return [np.concatenate(c) for c in zip(*rows)]


def welded(p, n):
    key = np.round(p * 1000).astype(int)
    _, back = np.unique(key, axis=0, return_inverse=True)
    back = back.ravel()
    total = np.zeros((back.max() + 1, 3))
    np.add.at(total, back, n)
    size = np.linalg.norm(total, axis=1, keepdims=True)
    return np.where(size[back] > .05, total[back] / np.maximum(size[back], 1e-9), n)


def to_object(name, data):
    p, n, uv, wheel, side, kind = data
    soft = welded(p, n)
    keys = np.round(np.concatenate([p * 2e4, n * 200, uv * 8192, wheel[:, None], side[:, None]], 1))
    _, first, back = np.unique(keys.astype(int), axis=0, return_index=True, return_inverse=True)
    # Fuera los triángulos aplastados o repetidos al soldar: tumban a Blender.
    faces = back.reshape(-1, 3)
    ring = np.sort(faces, 1)
    _, once = np.unique(ring, axis=0, return_index=True)
    once = np.sort(once)
    faces = faces[once][(np.diff(ring[once], axis=1) > 0).all(1)]
    mesh = bpy.data.meshes.new(name)
    blend = lambda a: np.stack([a[:, 0], -a[:, 2], a[:, 1]], 1)
    mesh.from_pydata(blend(p[first]).tolist(), [], faces.tolist())
    loops = np.zeros(len(mesh.loops), int)
    mesh.loops.foreach_get("vertex_index", loops)
    source = first[loops]
    a, b = mesh.uv_layers.new(name="UVMap"), mesh.uv_layers.new(name="Pose")
    a.data.foreach_set("uv", uv[source].ravel())
    pose = np.stack([wheel[source] / 8.0, 1.0 - (side[source] < 0) * 1.0], 1)
    b.data.foreach_set("uv", pose.ravel())
    rim = np.isin(kind[source], [BODY, SECOND, METAL, BARE, GLOW, HEAD, TAIL, RIM]) * 1.0
    tone = mesh.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
    tone.data.foreach_set("color", np.concatenate(
        [soft[source] * .5 + .5, rim[:, None]], 1).ravel())
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.normals_split_custom_set(blend(n)[source].tolist())
    item = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(item)
    return item


def simplify(target, wanted):
    """Versión de lejos: la misma imagen y la misma silueta, con menos triángulos."""
    far = target.copy()
    far.data = target.data.copy()
    bpy.context.scene.collection.objects.link(far)
    mod = far.modifiers.new("d", "DECIMATE")
    mod.ratio = wanted
    select(far)
    bpy.ops.object.modifier_apply(modifier="d")
    return far


def save(image, path, quality):
    data = (np.clip(image[::-1], 0, 1) * 255 + .5).astype(np.uint8)
    if quality == 100:        # el relieve, sin pérdida y a 7 bits: pesa un quinto menos y no se nota
        data[..., :3] = np.minimum(np.round(data[..., :3] / 2) * 2, 254)
    Image.fromarray(data).save(path, quality=quality, method=6, exact=True, lossless=quality == 100)


def make(name, only_count=False):
    module = importlib.import_module(name)
    v = module.build()
    scene = bpy.context.scene
    items = [i for i in v.items if half(i)]
    hull = [i for i in items if not i["wheel"]]
    gone = cull(hull)
    items = [i for i in items if len(i.data.polygons)]
    densities = []
    for number, item in enumerate(items):
        for p in item.data.polygons:
            p.use_smooth = True
        select(item)
        bpy.ops.object.shade_smooth_by_angle(angle=CREASE)
        tag(item, number)
        if item["wheel"]:
            item.data.transform(Matrix.Translation((item["wheel"] * AWAY, 0, 0)))
    order = sorted(items, key=lambda i: i.name)
    select(*order)
    bpy.ops.object.join()
    target = bpy.context.view_layer.objects.active
    mesh = target.data
    kind = np.zeros(len(mesh.polygons), int)
    mesh.attributes["paint"].data.foreach_get("value", kind)
    middle = np.zeros(len(mesh.polygons) * 3)
    mesh.polygons.foreach_get("center", middle)
    normal = np.zeros(len(mesh.polygons) * 3)
    mesh.polygons.foreach_get("normal", normal)
    middle, normal = middle.reshape(-1, 3), normal.reshape(-1, 3)
    densities = np.ones(len(kind))
    densities[kind == GLASS] = .45
    densities[kind == DARK] = .5
    densities[(normal[:, 2] < -.8) & (middle[:, 0] < 5)] = .45
    near = assemble(v, mesh_uv(mesh))
    size = np.ptp(near[0], axis=0)
    print(f"{name}: {len(near[0]) // 3} triángulos ({gone} escondidos fuera), "
          f"{size[0]:.2f} × {size[1]:.2f} × {size[2]:.2f} m, piso {near[0][:, 1].min():.3f}")
    assert len(near[0]) // 3 <= MAX_NEAR, "demasiados triángulos"
    if only_count:
        return
    unwrap(target, densities)
    twin = target.copy()                       # la otra mitad, para que haga sombra
    twin.data = target.data.copy()
    twin.data.transform(Matrix.Scale(-1, 4, Vector((1, 0, 0))))
    twin.data.flip_normals()
    scene.collection.objects.link(twin)
    oven = Oven(target, SIZE * SUPER)
    place_, kinds, wheel, piece, known = raster(target.data, SIZE * SUPER)
    plain, round_, broad = oven.normal(), oven.normal(.011, 6), oven.normal(.032, 6)
    dark = oven.shadow(.30, 5)[..., 0]
    swap = lambda a: np.stack([a[..., 0], a[..., 2], -a[..., 1]], -1)
    mask = known & (plain[..., 3] > .5)
    pos = swap(place_)
    pos[..., 0] -= wheel * AWAY
    unit = lambda a: a / (np.linalg.norm(a, axis=-1, keepdims=True) + 1e-9)
    n0, n1 = unit(swap(plain[..., :3] * 2 - 1)), unit(swap(round_[..., :3] * 2 - 1))
    # Filo: una raya fina y una franja ancha. Con la fina sola, a 3,6 m no se ve nada.
    n2 = unit(swap(broad[..., :3] * 2 - 1))
    wear = np.clip((1 - (n0 * n1).sum(-1)) * 9, 0, 1) * np.clip((dark - .55) * 3, 0, 1)
    rim = np.clip((1 - (n0 * n2).sum(-1)) * 15, 0, 1) * np.clip((dark - .45) * 3, 0, 1)
    skin = paint.Skin(pos.astype(np.float32), n1.astype(np.float32),
                      kinds, wheel, dark, wear, rim, piece, mask, body_color(name))
    module.livery(skin)
    skin.color[~mask], skin.tint[~mask] = .03, 0       # lo que nadie cubre, que no brille
    normal = paint.relief(skin, mask)
    color = np.concatenate([srgb(skin.color),
                            skin.tint[..., None]], -1)
    surface = np.stack([dark ** 1.2, skin.rough, skin.metal, skin.glow], -1)
    OUT.mkdir(parents=True, exist_ok=True)
    for key, image, quality in (("color", color, 90), ("surface", surface, 88),
                                ("normal", np.concatenate([normal, skin.hit[..., None]], -1) * .5 + .5, 100)):
        small, ok = shrink(image, mask)
        save(spread(small, ok, 10), OUT / f"{name}_{key}.webp", quality)
    far_ratio = min(1.0, MAX_FAR * .92 / (len(near[0]) / 3))
    far_mesh = simplify(target, far_ratio)
    near = to_object("Hull", assemble(v, target.data))
    far = to_object("HullFar", assemble(v, far_mesh.data))
    select(near, far)
    bpy.ops.export_scene.gltf(
        filepath=str(OUT / f"{name}.glb"), export_format="GLB", use_selection=True, export_yup=True,
        export_apply=False, export_materials="NONE", export_vertex_color="ACTIVE",
        export_all_vertex_colors=True, export_normals=True, export_tangents=False,
        export_animations=False, export_skins=False, export_morph=False)
    print(f"  lejos: {len(far.data.polygons)} triángulos")
    return {"paint": runner_color(name),
            "wheels": [{"at": [round(side * w["at"][0], 4), w["at"][1], w["at"][2]],
                        "radius": w["radius"], "steer": w["steer"]}
                       for w in v.wheels for side in ((1, -1) if w["at"][0] else (1,))],
            "anchors": v.anchors}


def mesh_uv(mesh):
    if not mesh.uv_layers:
        mesh.uv_layers.new(name="UVMap")
    return mesh


def runner_color(name):
    rows = json.loads((OUT.parents[2] / "data/runners.json").read_text())["runners"]
    return next(r["color"] for r in rows if r["id"] == name)


def body_color(name):
    """Color del Runner en lineal: con él se hornea la pintura."""
    text = runner_color(name)
    c = np.array([int(text[i:i + 2], 16) for i in (1, 3, 5)]) / 255
    return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)


def srgb(c):
    c = np.clip(c, 0, 1)
    return np.where(c <= .0031308, c * 12.92, 1.055 * np.maximum(c, 1e-6) ** (1 / 2.4) - .055)


if __name__ == "__main__":
    names = [a for a in sys.argv[1:] if not a.startswith("-")] or IDS
    book = OUT / "runners_rig.json"
    for name in names:
        rig = make(name, "--check" in sys.argv)
        if rig:
            known = json.loads(book.read_text()) if book.exists() else {}
            known[name] = rig
            book.write_text(json.dumps(dict(sorted(known.items())), indent="\t") + "\n")
