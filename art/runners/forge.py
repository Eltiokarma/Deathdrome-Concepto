"""Fragua de los Runners: piezas, despliegue y horneado con Blender como módulo de Python.

Se modela en los ejes del juego, en metros: x = derecha, y = altura, −z = adelante. Todo es
simétrico: se guarda la mitad derecha y al salir se espeja, así la imagen rinde el doble.
"""
import math

import bpy  # antes que bmesh: es quien lo trae
import bmesh
import numpy as np
from mathutils import Matrix, Vector

TAU = math.tau
# Pinturas: qué es cada pieza. Lo leen `paint.py` y el sombreador (por la imagen, no por número).
BODY, SECOND, DARK, METAL, GLASS, HEAD, TAIL, TYRE, RIM, GLOW, BARE = range(11)
WHEEL_NONE = 0
BEVEL = 0.005
CREASE = math.radians(33)


def to_blender(p):
    return Vector((p[0], -p[2], p[1]))


def curve(points, steps=6):
    """Curva suave (Catmull-Rom) que pasa por `points`."""
    pts = [np.array(p, float) for p in points]
    pts = [2 * pts[0] - pts[1]] + pts + [2 * pts[-1] - pts[-2]]
    out = []
    for i in range(1, len(pts) - 2):
        a, b, c, d = pts[i - 1:i + 3]
        for s in range(steps):
            t = s / steps
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t
                              + (3 * b - a - 3 * c + d) * t ** 3))
    return out + [pts[-2]]


TURN = 0.42                 # giro de una rueda de adelante si nada la estorba


class Vehicle:
    # Canto mínimo, en un solo paso. A 2,5 m de la cola, 9 mm son 3 px: menos no se ve.
    slim_bevel = 0.0

    def __init__(self, name):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        self.name, self.items, self.wheels = name, [], []

    # --- Piezas ---------------------------------------------------------------------------
    def _object(self, mesh_data, paint, wheel=WHEEL_NONE, density=1.0):
        mesh = bpy.data.meshes.new("part")
        mesh_data.to_mesh(mesh)
        mesh_data.free()
        item = bpy.data.objects.new("part", mesh)
        bpy.context.scene.collection.objects.link(item)
        item["paint"], item["wheel"], item["density"] = paint, wheel, density
        self.items.append(item)
        return item

    def _apply(self, item):
        bpy.context.view_layer.objects.active = item
        for one in bpy.context.selected_objects:
            one.select_set(False)
        item.select_set(True)
        for modifier in list(item.modifiers):
            bpy.ops.object.modifier_apply(modifier=modifier.name)

    def _bevel(self, item, width, segments=2):
        if width:
            if self.slim_bevel:
                width, segments = max(width, self.slim_bevel), 1
            mod = item.modifiers.new("b", "BEVEL")
            mod.width, mod.segments, mod.limit_method = width, segments, "ANGLE"
            mod.angle_limit, mod.use_clamp_overlap = CREASE, True
            mod.miter_outer = "MITER_ARC"
        self._apply(item)
        return item

    def shell(self, stations, paint, crease=None, ends=0.0, levels=2, cuts=(), bevel=BEVEL,
              density=1.0, thin=.62):
        """Piel curva. Cada estación es (z, [(x, y)…]) desde el centro de abajo al de arriba.
        `crease` endurece columnas {columna: 0..1}; `ends`, el filo de las dos tapas."""
        crease = crease or {}
        mesh = bmesh.new()
        soft = mesh.edges.layers.float.new("crease_edge")
        columns = len(stations[0][1])
        right = [[mesh.verts.new(to_blender((max(x, 0.0), y, z))) for x, y in row]
                 for z, row in stations]
        left = [[right[s][c] if row[c][0] <= 1e-6 else
                 mesh.verts.new(to_blender((-row[c][0], row[c][1], z)))
                 for c in range(columns)] for s, (z, row) in enumerate(stations)]
        for side, flip in ((right, False), (left, True)):
            for s in range(len(stations) - 1):
                for c in range(columns - 1):
                    ring = [side[s][c], side[s][c + 1], side[s + 1][c + 1], side[s + 1][c]]
                    ring = [v for i, v in enumerate(ring) if v not in ring[:i]]
                    if len(ring) > 2:
                        mesh.faces.new(ring[::-1] if flip else ring)
        for s in (0, len(stations) - 1):
            for c in range(columns - 1):
                ring = [right[s][c], right[s][c + 1], left[s][c + 1], left[s][c]]
                ring = [v for i, v in enumerate(ring) if v not in ring[:i]]
                if len(ring) > 2:
                    mesh.faces.new(ring)
        bmesh.ops.recalc_face_normals(mesh, faces=mesh.faces)
        for side in (right, left):
            for c, value in crease.items():
                for s in range(len(stations) - 1):
                    edge = mesh.edges.get((side[s][c], side[s + 1][c]))
                    if edge:
                        edge[soft] = value
            for s in (0, len(stations) - 1):
                for c in range(columns - 1):
                    edge = mesh.edges.get((side[s][c], side[s][c + 1]))
                    if edge:
                        edge[soft] = ends
        item = self._object(mesh, paint, density=density)
        mod = item.modifiers.new("s", "SUBSURF")
        mod.levels = levels
        less = item.modifiers.new("d", "DECIMATE")
        less.ratio, less.use_symmetry, less.symmetry_axis = thin, True, "X"
        self._apply(item)
        self._cut(item, cuts)
        return self._bevel(item, bevel if cuts else 0, 1)

    def _cut(self, item, cuts):
        for cutter in cuts:
            tool = cutter(self)
            self.items.remove(tool)
            # Lo que deja la herramienta va en oscuro: es el fondo del hueco.
            for one, slots in ((item, 1), (tool, 2)):
                while len(one.data.materials) < slots:
                    one.data.materials.append(_slot(len(one.data.materials)))
            for face in tool.data.polygons:
                face.material_index = 1
            mod = item.modifiers.new("c", "BOOLEAN")
            mod.operation, mod.solver, mod.object = "DIFFERENCE", "EXACT", tool
            mod.material_mode = "TRANSFER"
            self._apply(item)
            bpy.data.objects.remove(tool)

    def solid(self, points, faces, paint, xf=None, bevel=BEVEL, both=True, cuts=(), wheel=0,
              density=1.0, segments=2):
        """Pieza cerrada cualquiera. `both` la repite en espejo a la izquierda."""
        mesh = bmesh.new()
        verts = [mesh.verts.new(to_blender(xf @ Vector(p) if xf else p)) for p in points]
        for face in faces:
            mesh.faces.new([verts[i] for i in face])
        bmesh.ops.recalc_face_normals(mesh, faces=mesh.faces)
        item = self._object(mesh, paint, wheel, density)
        self._cut(item, cuts)
        self._bevel(item, bevel, segments)
        if both and not wheel:
            self._mirror(item)
        return item

    def _mirror(self, item):
        twin = item.copy()
        twin.data = item.data.copy()
        twin.data.transform(Matrix.Scale(-1, 4, Vector((1, 0, 0))))
        twin.data.flip_normals()
        bpy.context.scene.collection.objects.link(twin)
        self.items.append(twin)

    def box(self, center, size, paint, turn=(0, 0, 0), taper=(1.0, 1.0), **more):
        """Caja con canto. `taper` encoge la cara de arriba en x y en z; `turn`, grados x, y, z."""
        sx, sy, sz = (s / 2 for s in size)
        points = [(x * (taper[0] if y > 0 else 1), y, z * (taper[1] if y > 0 else 1))
                  for y in (-sy, sy) for x, z in ((-sx, -sz), (sx, -sz), (sx, sz), (-sx, sz))]
        faces = [(0, 1, 2, 3), (4, 5, 6, 7)] + [
            (i, (i + 1) % 4, (i + 1) % 4 + 4, i + 4) for i in range(4)]
        return self.solid(points, faces, paint, place(center, turn), **more)

    def stick(self, x, z, size, paint, lift=0.0, yaw=0.0, roll=0.0, pitch=0.0, **more):
        """Caja apoyada en la chapa que haya debajo de (x, z), con su inclinación."""
        y, normal = self.ground(x, z)
        tilt_x = math.degrees(math.atan2(normal[2], normal[1]))
        tilt_z = -math.degrees(math.atan2(normal[0], normal[1]))
        xf = (Matrix.Translation((x, y + lift, z)) @ Matrix.Rotation(math.radians(tilt_z + roll), 4, "Z")
              @ Matrix.Rotation(math.radians(tilt_x + pitch), 4, "X")
              @ Matrix.Rotation(math.radians(yaw), 4, "Y"))
        sx, sy, sz = (s / 2 for s in size)
        points = [(a, b, c) for b in (-sy, sy) for a, c in ((-sx, -sz), (sx, -sz), (sx, sz), (-sx, sz))]
        faces = [(0, 1, 2, 3), (4, 5, 6, 7)] + [(i, (i + 1) % 4, (i + 1) % 4 + 4, i + 4) for i in range(4)]
        return self.solid(points, faces, paint, xf, **more)

    def ground(self, x, z):
        """Altura y normal de la chapa más alta en (x, z)."""
        best = (-1.0, (0, 1, 0))
        for item in self.items:
            if item["wheel"]:
                continue
            hit, at, normal, _ = item.ray_cast(Vector((x, -z, 3)), Vector((0, 0, -1)))
            if hit and at.z > best[0]:
                best = (at.z, (normal.x, normal.z, -normal.y))
        return best

    def plate(self, outline, depth, paint, center=(0, 0, 0), turn=(0, 0, 0), **more):
        """Silueta de perfil (z, y) con grosor `depth` a lo ancho."""
        n = len(outline)
        points = [(s * depth / 2, y, z) for s in (-1, 1) for z, y in outline]
        faces = [tuple(range(n)), tuple(range(n, 2 * n))] + [
            (i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
        return self.solid(points, faces, paint, place(center, turn), **more)

    def slab(self, outline, height, thick, paint, turn=(0, 0, 0), center=(0, 0, 0), **more):
        """Silueta vista de arriba (x, z) con grosor `thick`."""
        n = len(outline)
        points = [(x, height + s * thick / 2, z) for s in (-1, 1) for x, z in outline]
        faces = [tuple(range(n)), tuple(range(n, 2 * n))] + [
            (i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
        return self.solid(points, faces, paint, place(center, turn), **more)

    def tube(self, path, radii, paint, sides=16, tip=False, squash=1.0, **more):
        """Tubo a lo largo de `path`. `tip` lo termina en punta."""
        path = [Vector(p) for p in path]
        radii = radii if isinstance(radii, (list, tuple, np.ndarray)) else [radii] * len(path)
        points, faces, normal = [], [], None
        for i, point in enumerate(path):
            along = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
            if normal is None:
                guide = Vector((0, 1, 0)) if abs(along.y) < 0.9 else Vector((0, 0, 1))
                normal = (guide - along * guide.dot(along)).normalized()
            normal = (normal - along * normal.dot(along)).normalized()
            across = along.cross(normal)
            radius = 0.0008 if tip and i == len(path) - 1 else float(radii[i])
            points += [tuple(point + radius * (math.cos(TAU * k / sides) * normal * squash
                                               + math.sin(TAU * k / sides) * across))
                       for k in range(sides)]
        for i in range(len(path) - 1):
            for k in range(sides):
                j = (k + 1) % sides
                faces.append((i * sides + k, i * sides + j, (i + 1) * sides + j,
                              (i + 1) * sides + k))
        faces += [tuple(range(sides)), tuple(range(len(points) - sides, len(points)))]
        return self.solid(points, faces, paint, **{"bevel": 0, **more})

    def lathe(self, profile, paint, center=(0, 0, 0), sides=28, axis="x", closed=True, **more):
        """Perfil (radio, avance) girado sobre un eje: llantas, aros, toberas, faros."""
        points, faces, n = [], [], len(profile)
        for s in range(sides):
            c, d = math.cos(TAU * s / sides), math.sin(TAU * s / sides)
            for r, a in profile:
                p = {"x": (a, r * c, r * d), "z": (r * d, r * c, a), "y": (r * d, a, r * c)}[axis]
                points.append(tuple(np.add(p, center)))
        for s in range(sides):
            a, b = s * n, (s + 1) % sides * n
            for i in range(n if closed else n - 1):
                j = (i + 1) % n
                faces.append((a + i, b + i, b + j, a + j))
        if not closed:
            faces += [tuple(s * n for s in range(sides)), tuple(s * n + n - 1 for s in range(sides))]
        return self.solid(points, faces, paint, **{"bevel": 0, **more})

    # --- Ruedas ---------------------------------------------------------------------------
    def wheel_kind(self, radius, width, spokes=6, rim=0.66, style="spoke"):
        """Una rueda con el origen en su eje; `wheel()` la coloca. Devuelve su número."""
        kind = len({w["kind"] for w in self.wheels} | {i["wheel"] for i in self.items
                                                       if i["wheel"]}) + 1
        half, r = width / 2, radius
        inner = r * rim
        # Goma de hombro redondo: es lo que apoya cuando el casco se inclina.
        tyre = [(inner, -half * .82), (r * .80, -half), (r * .92, -half * .96), (r * .985, -half * .74),
                (r, -half * .36), (r, 0), (r, half * .36), (r * .985, half * .74), (r * .92, half * .96),
                (r * .80, half), (inner, half * .82)]
        self.lathe(tyre, TYRE, sides=28, wheel=kind, density=1.15)
        lip = [(inner, half * .70), (inner * 1.03, half * .90), (inner * .95, half * .92),
               (inner * .88, half * .55), (inner * .88, -half * .8), (inner, -half * .8)]
        self.lathe(lip, RIM, sides=28, wheel=kind)
        disc = [(inner * .9, half * .05), (inner * .9, half * -.05)]
        self.lathe(disc, DARK, sides=16, closed=False, wheel=kind, density=.6)
        if style == "disc":
            dish = [(inner * .93, half * .62), (inner * .55, half * .80), (inner * .30, half * .74),
                    (0.004, half * .74), (0.004, half * .4), (inner * .93, half * .4)]
            self.lathe(dish, RIM, sides=30, wheel=kind)
        else:
            for k in range(spokes):
                turn = 360.0 * k / spokes
                a, b = inner * .16, inner * .93
                w0, w1 = inner * .17, inner * .105
                points = [(half * h, y, s * w) for h in (.42, 1.0)
                          for y, w, s in ((a, w0, -1), (a, w0, 1), (b, w1, 1), (b, w1, -1))]
                points = [(x * (.74 if y > a and x > half * .5 else .78 if x > half * .5 else 1), y, z)
                          for x, y, z in points]
                faces = [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6),
                         (3, 0, 4, 7)]
                self.solid(points, faces, RIM, place((0, 0, 0), (turn, 0, 0)), wheel=kind,
                           bevel=.004, segments=1)
        hub = [(inner * .27, half * .5), (inner * .27, half * .84), (inner * .20, half * .98),
               (0.003, half * .98), (0.003, half * .5)]
        self.lathe(hub, GLOW if style == "glow" else METAL, sides=18, wheel=kind)
        self._kinds = getattr(self, "_kinds", {})
        self._kinds[kind] = radius
        return kind

    def wheel(self, kind, x, z, steer=False, y=None):
        """Coloca un par de ruedas en ±x; con x = 0, una sola en el centro. `steer`: cuánto gira, en radianes."""
        radius = self._kinds[kind]
        self.wheels.append({"kind": kind, "at": (x, radius if y is None else y, z),
                            "radius": radius, "steer": TURN if steer is True else float(steer)})


def _slot(number):
    name = f"slot{number}"
    return bpy.data.materials.get(name) or bpy.data.materials.new(name)


def place(center=(0, 0, 0), turn=(0, 0, 0)):
    rx, ry, rz = (math.radians(a) for a in turn)
    return (Matrix.Translation(center) @ Matrix.Rotation(ry, 4, "Y") @ Matrix.Rotation(rx, 4, "X")
            @ Matrix.Rotation(rz, 4, "Z"))


def arch(z, y, radius, x_in, x_out=0.9, sides=40):
    """Herramienta: hueco redondo para la rueda, a los dos lados."""
    def make(v):
        points, faces = [], []
        for side in (-1, 1):
            base = len(points)
            for x in (x_in, x_out):
                points.extend((side * x, y + radius * math.cos(TAU * k / sides),
                               z + radius * math.sin(TAU * k / sides)) for k in range(sides))
            faces += [tuple(range(base, base + sides)), tuple(range(base + sides, base + 2 * sides))]
            faces += [(base + k, base + (k + 1) % sides, base + (k + 1) % sides + sides,
                       base + k + sides) for k in range(sides)]
        return v.solid(points, faces, DARK, bevel=0, both=False)
    return make


def notch(center, size, turn=(0, 0, 0), taper=(1, 1), both=True):
    """Herramienta: hueco de caja; con `both`, también en espejo."""
    def make(v):
        points, faces = [], []
        for side in ((1, -1) if both else (1,)):
            sx, sy, sz = (s / 2 for s in size)
            xf, base = place(center, turn), len(points)
            for y in (-sy, sy):
                for x, z in ((-sx, -sz), (sx, -sz), (sx, sz), (-sx, sz)):
                    k = taper if y > 0 else (1, 1)
                    p = xf @ Vector((x * k[0], y, z * k[1]))
                    points.append((p.x * side, p.y, p.z))
            faces += [tuple(base + i for i in f) for f in (
                (0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7))]
        return v.solid(points, faces, DARK, bevel=0, both=False)
    return make
