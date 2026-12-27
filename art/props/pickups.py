"""Una silueta por caja: se reconoce en negro, sin ver su color. El origen es el punto que
flota; ocupa ±0,9 m a lo ancho y de −0,7 a +1,0 m de alto. Un solo sitio con detalle."""
import math

from build import ACCENT, DEEP, HOT, PLATE, STEEL, TAU, WORN, Prop, at, ngon

import bmesh

LIMIT = 1000


def missile():
    """Cohete que sube: punta afilada y cuatro aletas grandes."""
    p = Prop("missile", LIMIT)
    aim = at(y=-0.05, z=0.26, rx=-90 + 32)
    p.loft([ngon(8, 0.17, -0.86), ngon(8, 0.27, -0.6), ngon(8, 0.27, 0.12), ngon(8, 0.27, 0.3),
            ngon(8, 0.19, 0.66), [(0, 0, 0.98)]],
           [STEEL, ACCENT, STEEL, HOT, HOT], aim)
    p.loft([ngon(6, 0.13, -0.87), [(0, 0, -1.12)]], HOT, aim)
    for turn in range(4):
        p.plate([(0.2, -0.28), (0.66, -0.72), (0.66, -1.0), (0.2, -0.78)], 0.09, ACCENT,
                aim @ at(rz=45 + turn * 90), DEEP)
    p.box(0.2, 0.06, 0.3, WORN, aim @ at(y=0.25, z=-0.38))
    return p


def rocket():
    """El misil en vuelo: 0,9 m de largo, con la punta hacia delante."""
    p = Prop("rocket", 400)
    aim = at(rx=-90)
    p.loft([ngon(6, 0.07, -0.42), ngon(6, 0.13, -0.32), ngon(6, 0.13, 0.12), ngon(6, 0.13, 0.2),
            ngon(6, 0.09, 0.36), [(0, 0, 0.48)]], [STEEL, WORN, STEEL, ACCENT, ACCENT], aim)
    for turn in range(4):
        p.plate([(0.1, -0.12), (0.3, -0.3), (0.3, -0.46), (0.1, -0.36)], 0.04, ACCENT,
                aim @ at(rz=45 + turn * 90), DEEP)
    return p


def shockwave():
    """Emisor en el suelo y tres ondas que se abren hacia arriba."""
    p = Prop("shockwave", LIMIT)
    p.loft([ngon(8, 0.34, -0.7), ngon(8, 0.26, -0.5)], STEEL)
    p.loft([ngon(6, 0.15, -0.5), [(0, 0, -0.22)]], HOT)
    for radius, z, tube, sides in ((0.36, -0.2, 0.085, 8), (0.62, 0.14, 0.1, 10),
                                   (0.92, 0.52, 0.12, 12)):
        p.ring([(radius - tube, z - tube * 0.7), (radius + tube, z), (radius - tube * 0.4,
               z + tube)], sides, lambda i, _s: DEEP if i == 2 else ACCENT)
    return p


def ram():
    """Ariete: cuña con dos cuernos y su pistón detrás."""
    p = Prop("ram", LIMIT)
    wedge = [(0.0, 0.86), (0.72, 0.1), (0.72, -0.22), (0.0, 0.42), (-0.72, -0.22), (-0.72, 0.1)]
    low, top = [(x, y, -0.5) for x, y in wedge], [(x, y * 0.72, 0.34) for x, y in wedge]
    p.loft([low, top], lambda _step, side: ACCENT if side in (0, 5) else DEEP)
    p.loft([[(x * 1.04, y + 0.03, z) for x, y, z in low],
            [(x * 1.04, y + 0.02, z + 0.2) for x, y, z in low]], WORN)
    for side in (-1, 1):
        p.tube([(side * 0.52, 0.1, 0.28), (side * 0.86, 0.12, 0.5), (side * 0.9, 0.34, 0.82),
                (side * 0.66, 0.66, 1.0)], [0.19, 0.17, 0.12, 0], 5, HOT, tip=True)
    p.loft([ngon(8, 0.17, 0.0), ngon(8, 0.17, 0.55)], STEEL, at(y=0.3, z=-0.08, rx=90))
    p.loft([ngon(8, 0.32, 0.0), ngon(8, 0.32, 0.26)], PLATE, at(y=-0.22, z=-0.08, rx=90))
    return p


def ion_whip():
    """Mango abajo y látigo en espiral que se abre y acaba en punta."""
    p = Prop("ion_whip", LIMIT)
    path, radii = [], []
    steps = 26
    for i in range(steps + 1):
        t = i / steps
        turn, radius = TAU * 2.6 * t, 0.12 + 0.62 * min(1.0, t * 1.25)
        path.append((radius * math.cos(turn), radius * math.sin(turn), -0.12 + 0.98 * t))
        radii.append(0.13 - 0.07 * t)
    path.append((path[-1][0] * 0.2, path[-1][1] * 0.2 + 0.5, 1.05))
    radii.append(0)
    p.tube(path, radii, 3, lambda step, _side: HOT if step > steps - 4 else ACCENT, tip=True)
    grip = at(x=0.1, z=-0.1, ry=180 + 14)
    p.loft([ngon(6, 0.13, -0.08), ngon(6, 0.13, 0.5)], STEEL, grip)
    p.loft([ngon(6, 0.2, 0.5), ngon(6, 0.2, 0.62)], WORN, grip)
    p.loft([ngon(6, 0.22, -0.1), ngon(6, 0.17, 0.02)], PLATE, grip)
    return p


def drainer():
    """Garra que cuelga y aprieta una gota."""
    p = Prop("drainer", LIMIT)
    p.loft([ngon(6, 0.34, 0.6), ngon(6, 0.34, 0.78), ngon(6, 0.16, 1.0)], [STEEL, PLATE])
    for turn in range(3):
        p.tube([(0.2, 0, 0.7), (0.68, 0, 0.62), (0.86, 0, 0.12), (0.66, 0, -0.38),
                (0.2, 0, -0.68)], [0.13, 0.15, 0.13, 0.1, 0], 4, [ACCENT, ACCENT, ACCENT, HOT],
               at(rz=turn * 120 + 30), tip=True)
    p.loft([[(0, 0, 0.56)], ngon(6, 0.2, 0.16), ngon(6, 0.33, -0.1), ngon(6, 0.2, -0.32),
            [(0, 0, -0.4)]], HOT)
    return p


def shield():
    """Escudo de mano: recto arriba, punta abajo, lomo grueso."""
    p = Prop("shield", LIMIT)
    outline = [(0, 1.0), (0.42, 0.9), (0.78, 0.96), (0.78, 0.34), (0.6, -0.16), (0.32, -0.5),
               (0, -0.74), (-0.32, -0.5), (-0.6, -0.16), (-0.78, 0.34), (-0.78, 0.96),
               (-0.42, 0.9)]
    def scaled(factor, y):
        return [(x * factor, y, 0.12 + (z - 0.12) * factor) for x, z in outline]
    p.loft([scaled(0.84, -0.13), scaled(1.0, -0.1), scaled(1.0, 0.1), scaled(0.84, 0.13)],
           [WORN, STEEL, WORN])
    for side in (-1, 1):
        p.loft([scaled(0.8, side * 0.12), scaled(0.74, side * 0.2), scaled(0.3, side * 0.34)],
               lambda _step, k: ACCENT if k in (0, 1, 2, 3, 4, 5) else DEEP)
    return p


def repair_kit():
    """Maletín con asa y una llave que asoma."""
    p = Prop("repair_kit", LIMIT)
    p.plate([(-0.78, -0.68), (0.78, -0.68), (0.78, -0.06), (0.62, 0.12), (-0.62, 0.12),
             (-0.78, -0.06)], 0.62, ACCENT, None, DEEP)
    p.box(1.62, 0.68, 0.1, STEEL, at(z=-0.2))
    for x, y, z, sx, sz in ((-0.3, 0, 0.1, 0.12, 0.34), (0.3, 0, 0.1, 0.12, 0.34)):
        p.box(sx, 0.14, sz, STEEL, at(x, y, z))
    p.box(0.72, 0.18, 0.13, WORN, at(z=0.4))
    p.plate([(-0.09, 0), (0.09, 0), (0.09, 0.62), (0.26, 0.78), (0.26, 1.06), (0.1, 1.06),
             (0.1, 0.88), (-0.1, 0.88), (-0.1, 1.06), (-0.26, 1.06), (-0.26, 0.78),
             (-0.09, 0.62)], 0.14, WORN, at(x=0.34, y=-0.16, z=-0.02, ry=26), PLATE)
    cross = [(-.07, -.2), (.07, -.2), (.07, -.07), (.2, -.07), (.2, .07), (.07, .07), (.07, .2),
             (-.07, .2), (-.07, .07), (-.2, .07), (-.2, -.07), (-.07, -.07)]
    p.plate([(x * 1.15, z * 1.15) for x, z in cross], 0.7, STEEL, at(x=-0.44, z=-0.42))
    return p


def decoy():
    """Bengala encendida: palo inclinado y estallido de púas."""
    p = Prop("decoy", LIMIT)
    ball = bmesh.new()
    bmesh.ops.create_icosphere(ball, subdivisions=1, radius=1.0)
    core = [v.co.copy() for v in ball.verts]
    cells = [[v.index for v in f.verts] for f in ball.faces]
    ball.free()
    points, faces, paints = [tuple(c * 0.3) for c in core], [], []
    for index, cell in enumerate(cells):
        out = sum((core[i] for i in cell), start=core[0] * 0).normalized()
        points.append(tuple(out * (0.78, 0.56, 0.68, 0.5)[index % 4]))
        tip = len(points) - 1
        for k in range(3):
            faces.append((cell[k], cell[(k + 1) % 3], tip))
            paints.append(ACCENT if index % 2 else HOT)
    p._part(points, faces, paints, at(x=0.12, z=0.48))
    stick = at(x=-0.5, z=-0.62, ry=31)
    p.loft([ngon(6, 0.15, 0.0), ngon(6, 0.15, 0.22), ngon(6, 0.15, 0.62), ngon(6, 0.15, 0.95)],
           [STEEL, DEEP, STEEL], stick)
    p.loft([ngon(6, 0.2, 0.8), ngon(6, 0.2, 0.9)], WORN, stick)
    return p


def armor_shell():
    """Coraza: hombreras anchas, cuello hundido y cintura."""
    p = Prop("armor_shell", LIMIT)
    front = [(0.2, 0.62), (0.46, 0.86), (0.6, 0.5), (0.5, 0.16), (0.42, -0.3), (0.0, -0.44),
             (-0.42, -0.3), (-0.5, 0.16), (-0.6, 0.5), (-0.46, 0.86), (-0.2, 0.62)]
    def layer(factor, y):
        return [(x * factor, y, 0.15 + (z - 0.15) * factor) for x, z in front]
    p.loft([layer(0.62, -0.42), layer(1.0, -0.2), layer(1.0, 0.2), layer(0.62, 0.42)],
           lambda step, side: STEEL if step == 1 else (
               ACCENT if side in (0, 1, 2, 8, 9, 10) else DEEP))
    for side in (-1, 1):
        p.loft([ngon(6, 0.36, 0.0), ngon(6, 0.33, 0.2), ngon(6, 0.15, 0.36)],
               [WORN, ACCENT], at(x=side * 0.68, z=0.46, ry=side * 24))
    p.loft([ngon(8, 0.42, -0.52), ngon(8, 0.42, -0.36)], STEEL)
    p.loft([ngon(8, 0.56, -0.72), ngon(8, 0.44, -0.5)], lambda _s, k: DEEP if k % 2 else ACCENT)
    return p


def health_orb():
    """Esfera en su soporte de arco, como un globo terráqueo."""
    p = Prop("health_orb", LIMIT)
    ball = bmesh.new()
    bmesh.ops.create_icosphere(ball, subdivisions=2, radius=0.56)
    points = [tuple(v.co) for v in ball.verts]
    faces = [tuple(v.index for v in f.verts) for f in ball.faces]
    p._part(points, faces, [ACCENT] * len(faces), at(z=0.16))
    ball.free()
    arc = [(0.74 * math.sin(a), 0, 0.16 + 0.74 * math.cos(a))
           for a in (math.radians(d) for d in range(-12, 193, 24))]
    p.tube(arc, 0.075, 4, STEEL)
    p.loft([ngon(8, 0.42, -0.72), ngon(8, 0.2, -0.56)], PLATE)
    p.loft([ngon(6, 0.16, 0.0), ngon(6, 0.1, 0.16)], WORN, at(z=0.68))
    return p


def build():
    return [missile(), shockwave(), ram(), ion_whip(), drainer(), shield(), repair_kit(),
            decoy(), armor_shell(), health_orb(), rocket()]
