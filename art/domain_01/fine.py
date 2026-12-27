"""Piezas de alta calidad: curvas lisas, bocas en arco con fondo, tubos, faroles y rieles."""
import math

import numpy as np

from kit import MODULE

UP = np.array([0.0, 0.0, 1.0])
IRON, LAMP, STONE, BRICK, EMBER = 9, 13, 18, 20, 45


def round_drum(zone, x, y, r0, r1, z0, z1, tile, tint=1.0, sides=32, cap=None, scale=MODULE,
               inside=False):
    """Tronco de cono liso. La loseta da vueltas enteras, así no se ve dónde cierra."""
    turns = max(1, round(2 * math.pi * max(r0, r1) / scale))
    lean = (r0 - r1) / max(z1 - z0, 1e-6)
    way = -1 if inside else 1
    height = math.hypot(z1 - z0, r0 - r1) / scale
    base = z0 / scale
    for k in range(sides):
        a, b = (2 * math.pi * (k + d) / sides for d in (0, 1))
        rim = [np.array([math.cos(w), math.sin(w), 0.0]) for w in (a, b)]
        at = np.array([x, y, 0.0])
        points = [at + rim[0] * r0 + UP * z0, at + rim[1] * r0 + UP * z0,
                  at + rim[1] * r1 + UP * z1, at + rim[0] * r1 + UP * z1]
        smooth = [(rim[i] + UP * lean) * way for i in (0, 1, 1, 0)]
        u0, u1 = k / sides * turns, (k + 1) / sides * turns
        zone.quad(points, tile, tint, (rim[0] + rim[1]) * way + UP * lean * way,
                  uv=[(u0, -base), (u1, -base), (u1, -base - height), (u0, -base - height)],
                  smooth=smooth)
        if cap is not None:
            zone.quad([points[3], points[2], at + UP * z1], cap, tint, UP, scale=scale)


def _light_less(zone, start, factor):
    """Menos mapa de luz para lo delgado: lo gana el piso y los muros."""
    for face in zone.faces[start:]:
        face["flat"] = [(u * factor, v * factor) for u, v in face["flat"]]
        face["size"] = tuple(size * factor for size in face["size"])


def tube(zone, a, b, r, tile=IRON, tint=1.0, sides=12, flange=0.0):
    """Tubo de `a` a `b`; con `flange`, una brida cada tantos metros."""
    start = len(zone.faces)
    a, b = np.array(a, float), np.array(b, float)
    length = np.linalg.norm(b - a)
    t = (b - a) / length
    s = np.cross(t, UP if abs(t[2]) < 0.9 else np.array([1.0, 0, 0]))
    s = s / np.linalg.norm(s)
    v = np.cross(s, t)

    def shell(p, q, radius):
        span = np.linalg.norm(q - p)
        for k in range(sides):
            rim = [s * math.cos(w) + v * math.sin(w)
                   for w in (2 * math.pi * (k + d) / sides for d in (0, 1))]
            u = [2 * math.pi * radius * (k + d) / sides / MODULE for d in (0, 1)]
            zone.quad([p + rim[0] * radius, p + rim[1] * radius, q + rim[1] * radius,
                       q + rim[0] * radius], tile, tint, rim[0] + rim[1],
                      uv=[(u[0], 0), (u[1], 0), (u[1], span / MODULE), (u[0], span / MODULE)],
                      smooth=[rim[0], rim[1], rim[1], rim[0]])

    shell(a, b, r)
    if flange:
        for k in range(1, int(length / flange) + 1):
            c = a + t * flange * (k - 0.5)
            shell(c - t * 0.09, c + t * 0.09, r * 1.25)
            for end, way in ((c - t * 0.09, -t), (c + t * 0.09, t)):
                for j in range(sides):
                    rim = [s * math.cos(w) + v * math.sin(w)
                           for w in (2 * math.pi * (j + d) / sides for d in (0, 1))]
                    zone.quad([end + rim[0] * r, end + rim[1] * r, end + rim[1] * r * 1.25,
                               end + rim[0] * r * 1.25], tile, tint, way)
    _light_less(zone, start, 0.3 if r < 0.5 else 0.6)


def beam(zone, a, b, width, height, tile, tint=1.0, scale=MODULE, ends=False, less=1.0):
    """Viga recta de `a` a `b` (centros), en cualquier dirección."""
    start = len(zone.faces)
    a, b = np.array(a, float), np.array(b, float)
    t = (b - a) / np.linalg.norm(b - a)
    s = np.cross(UP if abs(t[2]) < 0.9 else np.array([1.0, 0, 0]), t)
    s = s / np.linalg.norm(s)
    v = np.cross(t, s)
    s, v = s * width / 2, v * height / 2
    for p, q, out in ((-s - v, s - v, -v), (s - v, s + v, s), (s + v, -s + v, v),
                      (-s + v, -s - v, -s)):
        zone.quad([a + p, a + q, b + q, b + p], tile, tint, out, scale)
    if ends:
        for at, way in ((a, -t), (b, t)):
            zone.quad([at - s - v, at + s - v, at + s + v, at - s + v], tile, tint, way, scale)
    if less != 1.0:
        _light_less(zone, start, less)


def arch_wall(zone, center, out, width, height, opening, sill, spring, depth, tile=BRICK,
              tint=1.0, segments=14, bars=7):
    """Muro con una boca de horno en arco de medio punto: grueso, dovelas, reja y brasas.
    `center` es el pie del muro; el hueco va hacia adentro, dentro de lo que ya choca."""
    n = np.array([*out, 0.0])
    right = np.cross(UP, n)
    c = np.array([*center, 0.0])
    half, r = width / 2, opening / 2
    at = lambda u, z, d=0.0: c + right * u + UP * z - n * d
    uv = lambda *points: [(p.dot(right) / MODULE, -p[2] / MODULE) for p in points]

    def wall(*points):
        zone.quad(points, tile, tint, n, uv=uv(*points))

    wall(at(-half, 0), at(half, 0), at(half, sill), at(-half, sill))
    for side in (-1, 1):
        a, b = sorted((side * half, side * r))
        wall(at(a, sill), at(b, sill), at(b, height), at(a, height))
        zone.quad([at(side * r, sill), at(side * r, sill, depth), at(side * r, spring, depth),
                   at(side * r, spring)], tile, tint * 0.9, -right * side)
    zone.quad([at(-r, sill), at(r, sill), at(r, sill, depth), at(-r, sill, depth)], STONE, 1.0, UP)
    angle = [math.pi * k / segments for k in range(segments + 1)]
    rim = [(-r * math.cos(w), spring + r * math.sin(w)) for w in angle]
    ring = 0.62
    outer = [(-(r + ring) * math.cos(w), spring + (r + ring) * math.sin(w)) for w in angle]
    lift = 0.16
    for k in range(segments):
        (u0, z0), (u1, z1) = rim[k], rim[k + 1]
        wall(at(u0, z0), at(u1, z1), at(u1, height), at(u0, height))
        middle = (angle[k] + angle[k + 1]) / 2
        way = right * -math.cos(middle) + UP * math.sin(middle)
        zone.quad([at(u0, z0, -lift), at(u1, z1, -lift), at(u1, z1, depth), at(u0, z0, depth)],
                  tile, tint * 0.9, -way)
        tone = 1.15 if k % 2 else 0.95  # dovelas
        (a0, b0), (a1, b1) = outer[k], outer[k + 1]
        front = [at(u0, z0, -lift), at(u1, z1, -lift), at(a1, b1, -lift), at(a0, b0, -lift)]
        zone.quad(front, STONE, tone, n, scale=2.6)
        zone.quad([at(a0, b0, -lift), at(a1, b1, -lift), at(a1, b1), at(a0, b0)], STONE, tone, way,
                  scale=2.6)
    for side in (-1, 1):  # jambas de piedra bajo el arco
        a, b = sorted((side * r, side * (r + ring)))
        zone.quad([at(a, sill, -lift), at(b, sill, -lift), at(b, spring, -lift),
                   at(a, spring, -lift)], STONE, 1.05, n, scale=2.6)
        for u, way in ((side * r, -side), (side * (r + ring), side)):
            zone.quad([at(u, sill), at(u, sill, -lift), at(u, spring, -lift), at(u, spring)],
                      STONE, 0.95, right * way, scale=2.6)
    # Fondo: cama de brasas inclinada y pared que se pierde en lo rojo.
    bed = sill + (spring - sill) * 0.55
    zone.quad([at(-r, sill + 0.15, 0.5), at(r, sill + 0.15, 0.5), at(r, bed, depth),
               at(-r, bed, depth)], EMBER, 1.0, n + UP, scale=2.4)
    zone.quad([at(-r, bed, depth), at(r, bed, depth), at(r, spring + r, depth),
               at(-r, spring + r, depth)], EMBER, 0.42, n, scale=5.0)
    for k in range(bars):  # reja
        u = -r + (k + 1) * 2 * r / (bars + 1)
        top = spring + math.sqrt(max(r * r - u * u, 0))
        tube(zone, at(u, sill, 0.25), at(u, top, 0.25), 0.07, sides=6)
    for z in (sill + (spring - sill) * 0.45, spring):
        tube(zone, at(-r, z, 0.25), at(r, z, 0.25), 0.09, sides=6)


def bracket_lamp(zone, x, y, z, out, energy, reach=1.7):
    """Farol de brazo: pantalla de fierro, vidrio encendido y su charco cálido."""
    n = np.array([*out, 0.0])
    foot, tip = np.array([x, y, z]), np.array([x, y, z + 0.5]) + n * reach
    tube(zone, foot, foot + UP * 0.5 + n * reach, 0.07, sides=6)
    tube(zone, foot + UP * 0.9, tip, 0.045, sides=6)
    round_drum(zone, tip[0], tip[1], 0.75, 0.22, tip[2] - 0.55, tip[2], IRON, 1.0, 14, cap=IRON)
    for k in range(10):
        a, b = (2 * math.pi * (k + d) / 10 for d in (0, 1))
        low = tip - UP * 0.5
        rim = [low + np.array([math.cos(w), math.sin(w), 0]) * 0.62 for w in (a, b)]
        zone.quad([rim[0], rim[1], low], LAMP, 1.0, -UP, uv=[(0.4, 0.4), (0.6, 0.4), (0.5, 0.6)])
    zone.area(tip[0], tip[1], tip[2] - 0.7, 1.0, 1.0, energy, (1.0, 0.66, 0.34), spread=150)


def pendant(zone, x, y, z, roof, energy, color=(1.0, 0.70, 0.38), radius=1.5):
    """Campana de taller colgada del techo: pantalla de fierro, vidrio encendido y su charco."""
    tube(zone, (x, y, z), (x, y, roof), 0.05, sides=5)
    round_drum(zone, x, y, radius, radius * 0.35, z - 0.75, z - 0.1, IRON, 1.2, 18, cap=IRON)
    round_drum(zone, x, y, radius * 0.86, radius * 0.3, z - 0.72, z - 0.14, LAMP, 0.8, 18,
               inside=True)
    for k in range(14):
        rim = [np.array([x + math.cos(w) * radius * 0.6, y + math.sin(w) * radius * 0.6, z - 0.5])
               for w in (2 * math.pi * (k + d) / 14 for d in (0, 1))]
        zone.quad([rim[0], rim[1], np.array([x, y, z - 0.62])], LAMP, 1.6, -UP,
                  uv=[(0.4, 0.4), (0.6, 0.4), (0.5, 0.6)])
    zone.area(x, y, z - 0.85, radius, radius, energy, color, spread=150)


def rails(zone, points, gauge=1.5):
    """Vía de carritos empotrada: dos rieles a ras y su canal oscuro."""
    for a, b in zip(points, points[1:]):
        a, b = np.array([*a, 0.0]), np.array([*b, 0.0])
        t = (b - a) / np.linalg.norm(b - a)
        s = np.cross(UP, t)
        for side in (-1, 1):
            m = s * side * gauge / 2
            for w, z, tile, tint in ((0.17, 0.021, IRON, 0.35), (0.06, 0.034, IRON, 1.9)):
                p, q = a + m + UP * z, b + m + UP * z
                zone.quad([p - s * w, p + s * w, q + s * w, q - s * w], tile, tint, UP)


def grate(zone, x, y, half_x, half_y, energy=700):
    """Rejilla del piso con brasa debajo: se pisa como el suelo."""
    zone.floor(x - half_x, x + half_x, y - half_y, y + half_y, 0.022, EMBER, 0.8, scale=2.4)
    across = int(half_x * 2 / 0.4)
    start = len(zone.faces)
    for k in range(across + 1):
        u = x - half_x + k * 2 * half_x / across
        zone.floor(u - 0.09, u + 0.09, y - half_y, y + half_y, 0.036, IRON, 0.9)
    for v in (y - half_y, y, y + half_y):
        zone.floor(x - half_x - 0.1, x + half_x + 0.1, v - 0.1, v + 0.1, 0.044, IRON, 1.1)
    _light_less(zone, start, 0.3)
    zone.area(x, y, 0.25, half_x * 2, half_y * 2, energy, (1.0, 0.42, 0.14), (0, 0, 1))
