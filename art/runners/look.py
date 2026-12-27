"""Vista rápida en arcilla, sin hornear: python3 art/runners/look.py puma salida.png"""
import importlib
import sys

import bpy
from forge import *

CLAY = {BODY: (.8, .3, .05), SECOND: (.09, .1, .12), DARK: (.02, .02, .02), METAL: (.5, .5, .5),
        GLASS: (.01, .015, .025), HEAD: (3, 2.6, 2), TAIL: (4, .1, .05), TYRE: (.03, .03, .03),
        RIM: (.35, .36, .38), GLOW: (2, 1, .3), BARE: (.3, .3, .3)}


def shade(v):
    for item in v.items:
        for p in item.data.polygons:
            p.use_smooth = True
        bpy.context.view_layer.objects.active = item
        for one in bpy.context.selected_objects:
            one.select_set(False)
        item.select_set(True)
        bpy.ops.object.shade_smooth_by_angle(angle=CREASE)


def main(name, out, size=(1500, 1000)):
    v = importlib.import_module(name).build()
    shade(v)
    scene = bpy.context.scene
    for item in list(v.items):
        paint, kind = item["paint"], item["wheel"]
        mat = bpy.data.materials.get(str(paint)) or bpy.data.materials.new(str(paint))
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes["Principled BSDF"]
        color = CLAY[paint]
        if max(color) > 1:
            bsdf.inputs["Emission Color"].default_value = (*[c / 4 for c in color], 1)
            bsdf.inputs["Emission Strength"].default_value = 4
        bsdf.inputs["Base Color"].default_value = (*[min(c, 1) for c in color], 1)
        bsdf.inputs["Roughness"].default_value = .12 if paint == GLASS else .28 if paint == BODY else .5
        bsdf.inputs["Metallic"].default_value = .8 if paint in (METAL, RIM) else 0
        item.data.materials.clear()
        item.data.materials.append(mat)
        if kind:
            for w in v.wheels:
                if w["kind"] == kind:
                    for side in (-1, 1):
                        twin = item.copy()
                        x, y, z = w["at"]
                        twin.matrix_world = Matrix.Translation((side * x, -z, y)) @ Matrix.Scale(
                            side, 4, Vector((1, 0, 0)))
                        scene.collection.objects.link(twin)
            scene.collection.objects.unlink(item)
    each = sorted(((sum(len(p.vertices) - 2 for p in o.data.polygons), o["paint"], o["wheel"])
                   for o in v.items), reverse=True)[:14]
    print(each)
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in scene.objects
               if o.type == "MESH")
    print(name, "triángulos con ruedas:", tris)
    bpy.ops.mesh.primitive_plane_add(size=40)
    ground = bpy.data.materials.new("g")
    ground.use_nodes = True
    ground.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (.12, .12, .13, 1)
    ground.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = .35
    bpy.context.object.data.materials.append(ground)
    world = bpy.data.worlds.new("w")
    scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (.35, .42, .55, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = .5
    for at, power, wide in (((3, 3, 4), 260, 3), ((-4, 1, 3), 160, 2), ((0, -4, 3.5), 200, 3)):
        lamp = bpy.data.lights.new("l", "AREA")
        lamp.energy, lamp.size = power, wide
        o = bpy.data.objects.new("l", lamp)
        o.location = at
        o.rotation_euler = (Vector((0, 0, .3)) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
        scene.collection.objects.link(o)
    cam = bpy.data.cameras.new("c")
    eye = bpy.data.objects.new("c", cam)
    scene.collection.objects.link(eye)
    scene.camera = eye
    cam.angle = math.radians(38)
    scene.render.engine = "CYCLES"
    scene.cycles.samples, scene.cycles.use_denoising = 24, False
    scene.view_settings.view_transform = "Standard"
    scene.render.resolution_x, scene.render.resolution_y = size[0] // 2, size[1] // 2
    from PIL import Image
    sheet = Image.new("RGB", size)
    views = [((-1.9, 1.15, -2.4), .3), ((1.6, 1.3, 2.6), .35), ((3.3, .5, 0), .35), ((0, 1.7, 3.2), .35)]
    for k, (at, h) in enumerate(views):
        eye.location = to_blender(at)
        eye.rotation_euler = (to_blender((0, h, 0)) - eye.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = f"/tmp/_look{k}.png"
        bpy.ops.render.render(write_still=True)
        sheet.paste(Image.open(scene.render.filepath).convert("RGB"),
                    (k % 2 * size[0] // 2, k // 2 * size[1] // 2))
    sheet.save(out)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
