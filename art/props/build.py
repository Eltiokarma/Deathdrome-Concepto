"""Cajas, torre de fusión y portales: modelos por código con Blender como módulo de Python.

    python3 art/props/build.py            # escribe game/entities/props/models/*.glb
    python3 art/props/build.py --check    # solo cuenta triángulos

Ejes: x = derecha, y = hacia delante, z = altura, en metros. Godot recibe (x, z, −y).
Cada objeto es una sola malla de una superficie. No hay texturas: el color va por vértice y
el UV dice cómo se pinta: U = cuánto se tiñe con el color del objeto (arma, enlace o Runner),
V = cuánto brilla solo. Lo lee `prop_surface.gdshader`.
"""
import math
import sys
from pathlib import Path

import bpy  # antes que bmesh: es quien lo trae
import bmesh
import numpy as np
from mathutils import Euler, Matrix, Vector

OUT = Path(__file__).resolve().parents[2] / "game/entities/props/models"
TAU = math.tau

# Pinturas: (color lineal, tinte, brillo).
ACCENT = ((1.0, 1.0, 1.0), 1.0, 1.0)
DEEP = ((0.55, 0.55, 0.55), 1.0, 0.7)   # el mismo color en sombra
HOT = ((1.0, 1.0, 1.0), 0.45, 1.3)      # el mismo color casi blanco
STEEL = ((0.085, 0.11, 0.15), 0.0, 0.5)
PLATE = ((0.27, 0.33, 0.41), 0.0, 0.5)
WORN = ((0.58, 0.64, 0.7), 0.0, 0.5)   # filo gastado, donde pasa la mano o la rueda
STONE = ((0.54, 0.49, 0.42), 0.0, 0.5)
STONE_B = ((0.40, 0.375, 0.34), 0.0, 0.5)
STONE_C = ((0.66, 0.6, 0.51), 0.0, 0.5)


def at(x=0.0, y=0.0, z=0.0, rx=0.0, ry=0.0, rz=0.0):
    """Mueve y gira (grados)."""
    turn = Euler([math.radians(a) for a in (rx, ry, rz)]).to_matrix().to_4x4()
    return Matrix.Translation((x, y, z)) @ turn


def ngon(sides, radius, z, phase=0.0, center=(0.0, 0.0)):
    return [(center[0] + radius * math.cos(TAU * (i + phase) / sides),
             center[1] + radius * math.sin(TAU * (i + phase) / sides), z) for i in range(sides)]


class Prop:
    """Acumula piezas cerradas; cada una orienta sus caras hacia fuera."""

    def __init__(self, name, budget):
        self.name, self.budget = name, budget
        self.points, self.faces, self.paint = [], [], []

    def _part(self, points, faces, paints, xf=None, open_below=False):
        mesh = bmesh.new()
        vertices = [mesh.verts.new(Vector(p)) for p in points]
        mark = mesh.faces.layers.int.new("paint")
        for face, index in zip(faces, range(len(faces))):
            mesh.faces.new([vertices[i] for i in face])[mark] = index
        bmesh.ops.recalc_face_normals(mesh, faces=mesh.faces)
        if xf is not None:
            mesh.transform(xf)
        mesh.normal_update()
        if open_below:
            low = min(v.co.z for v in mesh.verts)
            hidden = [f for f in mesh.faces
                      if f.normal.z < -0.99 and f.calc_center_median().z < low + 1e-4]
            bmesh.ops.delete(mesh, geom=hidden, context="FACES_ONLY")
        bmesh.ops.triangulate(mesh, faces=mesh.faces)
        for face in mesh.faces:
            if face.calc_area() < 1e-7:
                continue
            base = len(self.points)
            self.points.extend(tuple(v.co) for v in face.verts)
            self.faces.append((base, base + 1, base + 2))
            (color, tint, glow) = paints[face[mark]]
            # Un poco más oscuro lo que mira abajo: el volumen se lee sin luz de la escena.
            shade = 0.66 + 0.34 * (face.normal.z * 0.5 + 0.5)
            self.paint.append((tuple(c * shade for c in color), tint, glow))
        mesh.free()

    # --- Piezas ------------------------------------------------------------------------
    def loft(self, rings, paint, xf=None, caps=True, open_below=False):
        """Une anillos con el mismo número de puntos; un anillo de un punto es una punta.
        `paint` es una pintura, una lista por tramo o una función (tramo, lado)."""
        points, faces, paints, starts = [], [], [], []
        for ring in rings:
            starts.append(len(points))
            points.extend(ring)
        sides = max(len(ring) for ring in rings)

        def pick(step, side):
            if callable(paint):
                return paint(step, side)
            return paint[step] if isinstance(paint, list) else paint

        for step in range(len(rings) - 1):
            a, b = starts[step], starts[step + 1]
            for side in range(sides):
                other = (side + 1) % sides
                if len(rings[step]) == 1:
                    faces.append((a, b + other, b + side))
                elif len(rings[step + 1]) == 1:
                    faces.append((a + side, a + other, b))
                else:
                    faces.append((a + side, a + other, b + other, b + side))
                paints.append(pick(step, side))
        if caps:
            for step, ring in ((0, rings[0]), (len(rings) - 2, rings[-1])):
                if len(ring) > 2:
                    base = starts[0] if ring is rings[0] else starts[-1]
                    faces.append(tuple(range(base, base + len(ring))))
                    paints.append(pick(step, 0))
        self._part(points, faces, paints, xf, open_below)

    def box(self, sx, sy, sz, paint, xf=None, open_below=False, taper=1.0):
        """Caja centrada en x e y, con la base en z = 0. `taper` encoge la cara de arriba."""
        x, y = sx / 2, sy / 2
        low = [(-x, -y, 0), (x, -y, 0), (x, y, 0), (-x, y, 0)]
        top = [(px * taper, py * taper, sz) for px, py, _z in low]
        self.loft([low, top], paint, xf, open_below=open_below)

    def plate(self, outline, depth, paint, xf=None, side=None):
        """Silueta (x, z) con grosor `depth` en y. `side` pinta el canto."""
        count = len(outline)
        points = [(x, -depth / 2, z) for x, z in outline] + [
            (x, depth / 2, z) for x, z in outline]
        faces = [tuple(range(count)), tuple(range(count, 2 * count))]
        paints = [paint, paint]
        for i in range(count):
            j = (i + 1) % count
            faces.append((i, j, j + count, i + count))
            paints.append(side or paint)
        self._part(points, faces, paints, xf)

    def tube(self, path, radii, sides, paint, xf=None, tip=False):
        """Tubo a lo largo de `path`; con `tip` el último punto es una punta."""
        path = [Vector(p) for p in path]
        rings, normal = [], None
        for i, point in enumerate(path):
            along = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
            if normal is None:
                normal = along.orthogonal().normalized()
            normal = (normal - along * normal.dot(along)).normalized()
            across = along.cross(normal)
            radius = radii[i] if isinstance(radii, (list, tuple)) else radii
            if tip and i == len(path) - 1:
                rings.append([tuple(point)])
            else:
                rings.append([tuple(point + radius * (math.cos(TAU * k / sides) * normal
                                                      + math.sin(TAU * k / sides) * across))
                              for k in range(sides)])
        self.loft(rings, paint, xf)

    def ring(self, profile, segments, paint, xf=None, skip=()):
        """Perfil cerrado (radio, z) girado sobre el eje z. `paint(cara del perfil, tramo)`;
        `skip` son caras del perfil que nadie ve."""
        count = len(profile)
        points = [(r * math.cos(TAU * s / segments), r * math.sin(TAU * s / segments), z)
                  for s in range(segments) for r, z in profile]
        faces, paints = [], []
        for s in range(segments):
            a, b = s * count, (s + 1) % segments * count
            for i in range(count):
                j = (i + 1) % count
                faces.append((a + i, b + i, b + j, a + j))
                paints.append(None if i in skip else (
                    paint(i, s) if callable(paint) else paint))
        self._drop_unseen(points, faces, paints, xf)

    def _drop_unseen(self, points, faces, paints, xf):
        """Orienta la pieza cerrada y después quita las caras sin pintura."""
        before = len(self.faces)
        blank = ((0, 0, 0), -1.0, 0.0)
        self._part(points, faces, [p or blank for p in paints], xf)
        keep = [i for i in range(before, len(self.faces)) if self.paint[i][1] >= 0.0]
        self.faces = self.faces[:before] + [self.faces[i] for i in keep]
        self.paint = self.paint[:before] + [self.paint[i] for i in keep]

    def flat(self, points, faces, paint, xf=None):
        """Dibujo sin grosor: mira hacia donde queden ordenados los puntos (antihorario)."""
        xf = xf or Matrix()
        for face in faces:
            corners = [tuple(xf @ Vector(points[i])) for i in face]
            for k in range(1, len(corners) - 1):
                base = len(self.points)
                self.points.extend((corners[0], corners[k], corners[k + 1]))
                self.faces.append((base, base + 1, base + 2))
                self.paint.append(paint)

    # --- Salida ------------------------------------------------------------------------
    def object(self):
        used = [i for face in self.faces for i in face]
        points = [self.points[i] for i in used]
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata(points, [], [(i, i + 1, i + 2) for i in range(0, len(points), 3)])
        color = mesh.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
        uv = mesh.uv_layers.new(name="UVMap")
        for index, (rgb, tint, glow) in enumerate(self.paint):
            for corner in range(index * 3, index * 3 + 3):
                color.data[corner].color = (*rgb, 1.0)
                # Blender guarda V al revés que glTF. El brillo se escribe a la mitad.
                uv.data[corner].uv = (tint, 1.0 - glow * 0.5)
        item = bpy.data.objects.new(self.name, mesh)
        bpy.context.scene.collection.objects.link(item)
        return item

    def report(self):
        size = np.ptp(np.array([self.points[i] for f in self.faces for i in f]), axis=0)
        print(f"  {self.name:<14} {len(self.faces):>5} / {self.budget} triángulos   "
              f"{size[0]:.2f} × {size[1]:.2f} × {size[2]:.2f} m")
        assert len(self.faces) <= self.budget, f"{self.name} pasa de {self.budget}"


def export(filename, props):
    print(filename)
    for prop in props:
        prop.report()
    if "--check" in sys.argv:
        return
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for prop in props:
        prop.object().select_set(True)
    OUT.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(OUT / filename), export_format="GLB", use_selection=True, export_yup=True,
        export_apply=False, export_materials="NONE", export_vertex_color="ACTIVE",
        export_all_vertex_colors=True, export_normals=True, export_tangents=False,
        export_animations=False, export_skins=False, export_morph=False)


if __name__ == "__main__":
    sys.modules["build"] = sys.modules["__main__"]
    import pickups
    import portals
    import tower
    export("pickups.glb", pickups.build())
    export("tower.glb", tower.build())
    export("portals.glb", portals.build())
