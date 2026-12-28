"""Los cuatro patios a cielo abierto que cierran el anillo del Dominio 1.

Cada uno tiene una frase, un verbo y un hito que asoma por encima de los muros, para saber
hacia dónde queda desde las salas:

5 · Cancha: aquí juegan cuando los dejan. Se salta. Hito: la torre de luz y el marcador.
6 · Tanque: aquí se reparte el agua. Se pasa por debajo. Hito: el tanque.
7 · Horno: aquí se quema lo que sobra. Se da la vuelta. Hito: la chimenea.
8 · Andenes: aquí siembran para comer. Se sube. Hito: la chullpa.

El vano y el grueso de cada puerta los pinta la sala (`shell.patio_doors`).
"""
import math

import numpy as np

from fine import UP, arch_wall, beam, bracket_lamp, grate, rails, round_drum, tube
from kit import LAYOUT, Zone
from room4 import COLD, PAINT, SIDES, TRUSS, WARM, cable, coarse, line, panel, split, tier
from shell import DECK, DOOR_TOP, HALF as ROOM_HALF, LEDGE, TOP, cut, door, floor_patches, interior

HALF, SIZE = LAYOUT["patio"]["size"] / 2, LAYOUT["patio"]["size"]
SHIFT = (LAYOUT["hub"]["radius"] + LAYOUT["corridor"]["length"]
         - ROOM_HALF - LAYOUT["room"]["wall"])
CROWN = 13.6  # los muros asoman sobre la colisión: tapan el revés de los techos vecinos
EARTH, BRICK, STONE, PLATE, CURB, WOVEN, FURROWS = range(19, 26)
IRON, LAMP, WATER, BRONZE = 9, 13, 26, 27
STADIUM = (0.94, 0.98, 1.0)
POOL = (0.36, 0.86, 1.0)
DUSK = (0.70, 0.46, 1.0)


def rooms_of(patio):
    base = patio - 4
    return base, base % 4 + 1


def doors(patio):
    """[(centro, hacia dentro, ancho, sala)] de las dos puertas."""
    a, b = rooms_of(patio)
    da, db = (LAYOUT["doors"][str(room)] for room in (a, b))
    return [((-HALF, sum(da) / 2 + SHIFT), (1, 0), da[1] - da[0], a),
            ((sum(db) / 2 + SHIFT - HALF, 0), (0, 1), db[1] - db[0], b)]


# --- Lo común -------------------------------------------------------------------------------
def shell(patio, floor, patches=(), wall=(0, 1.0), band=(24, 1.0), power=1.0, moon=COLD,
          trim=18, merlons=True, **looks):
    data = LAYOUT["patios"][str(patio)]
    zone = Zone(f"patio{patio}")
    zone.fine = True
    floor_patches(zone, (-HALF, HALF, 0, SIZE), *floor, patches)
    style = {"pillar": (18, 1.1), "block": (18, 1.0), "low": (18, 1.15), "ledge": (0, 1.1),
             "ledge_top": (6, 0.95), "deck": (0, 1.1), "slab": (7, 1.0), "ramp_side": (1, 0.9)}
    interior(zone, data, **{**style, **looks})
    walls(zone, *wall, *band, trim, merlons)
    tops(zone, data)
    entries = doors(patio)
    margin = 2.7
    faces = []
    for face in zone.faces:  # vanos: el muro justo, los relieves con la portada
        points = np.array(face["p"])
        for index, (at, _out, width, _room) in enumerate(entries):
            depth = points[:, 0] + HALF if index == 0 else points[:, 1]
            if depth.max() < 0.6:
                break
        else:
            faces.append(face)
            continue
        extra = 0 if depth.max() < 0.005 else margin
        middle = at[1] if index == 0 else at[0]
        low, high = (middle - width / 2 - extra, 0), (middle + width / 2 + extra, DOOR_TOP + extra)
        if index == 0:
            faces += cut(face, low, high)
        else:  # `cut` mira (y, z): se gira la cara y se devuelve a su sitio
            turned = {**face, "p": [np.array([p[1], p[0], p[2]]) for p in face["p"]]}
            for piece in cut(turned, low, high):
                faces.append({**piece, "p": [np.array([p[1], p[0], p[2]]) for p in piece["p"]]})
    zone.faces = faces
    for at, out, width, room in entries:
        door(zone, at, out, width, room, 5200 * power)
        brakes(zone, at, out, width)
    zone.spot(-120, -60, 230, 1.1e6 * power, (120, 124, -230), 62, moon, 5.0)
    zone.area(0, SIZE / 2, 50, 130, 130, 16000 * power, moon)
    return zone


def walls(zone, tile, tint, band, band_tint, trim, merlons):
    """Muro, zócalo, machones, faja y almenas escalonadas."""
    runs = [((-HALF, 0), (-HALF, SIZE), (1, 0)), ((-HALF, 0), (HALF, 0), (0, 1)),
            ((HALF, 0), (HALF, SIZE), (-1, 0)), ((-HALF, SIZE), (HALF, SIZE), (0, -1))]
    for a, b, out in runs:
        n, a, b = np.array(out, float), np.array(a, float), np.array(b, float)
        t = (b - a) / SIZE
        zone.quad([(*a, 0), (*b, 0), (*b, CROWN), (*a, CROWN)], tile, tint, (*out, 0))
        zone.quad([(*a, CROWN), (*b, CROWN), (*(b - n * 0.9), CROWN), (*(a - n * 0.9), CROWN)], 1,
                  1.1, (0, 0, 1))
        inner = t * 0.13
        zone.frieze(*(a + inner), *(b - inner), 0, 1.2, (*out, 0), trim, 0.95, 0.12)
        zone.frieze(*(a + inner), *(b - inner), 9.8, 1.9, (*out, 0), band, band_tint, 0.12)
        for k in range(7):
            c = a + t * (16 + 16 * k)
            for w, low, top, d in ((1.6, 0, 4.4, 0.24), (0.9, 4.4, 9.8, 0.19)):
                p, q = c - t * w, c + t * w
                shift = n * d
                zone.quad([(*(p + shift), low), (*(q + shift), low), (*(q + shift), top),
                           (*(p + shift), top)], trim, 1.1, (*out, 0))
                zone.quad([(*p, top), (*q, top), (*(q + shift), top), (*(p + shift), top)], 1, 1.2,
                          (0, 0, 1))
                for edge, way in ((p, -t), (q, t)):
                    zone.quad([(*edge, low), (*(edge + shift), low), (*(edge + shift), top),
                               (*edge, top)], trim, 0.85, (*way, 0))
        if not merlons:
            continue
        # Los muros de las puertas miden 1 m y detrás está la sala: la almena no los pasa.
        half = 0.42 if (a[0] == b[0] == -HALF) or (a[1] == b[1] == 0) else 0.6
        start = len(zone.faces)
        for k in range(8):  # almena de tres gradas, por fuera del paso
            c = a + t * (8 + 16 * k) - n * half
            for w, low, top in ((3.4, CROWN, CROWN + 0.9), (2.2, CROWN + 0.9, CROWN + 1.8),
                                (1.0, CROWN + 1.8, CROWN + 2.7)):
                p, q = c - abs(t) * w - abs(n) * half, c + abs(t) * w + abs(n) * half
                zone.box(p[0], q[0], p[1], q[1], low, top, trim, 1, 1.05)
        coarse(zone, start, 0.35)


def tops(zone, data):
    """Remate escalonado de pilares y tapa de los muros sueltos: se ven porque no hay techo."""
    for x, y, half in data["pillars"]:
        tier(zone, x, y, half + 0.24, 0, 0.9, tint=1.2)
        for z0, z1, d in ((9.6, 10.5, 0.4), (10.5, TOP, 0.8)):
            tier(zone, x, y, half + d, z0, z1, tint=1.25, skip="")
    for x0, x1, y0, y1, height in data["blocks"]:
        if height == 0:
            zone.floor(x0, x1, y0, y1, TOP, 1, 1.1)
        else:  # filo claro: el borde del murete se lee desde la moto
            zone.box(x0 - 0.06, x1 + 0.06, y0 - 0.06, y1 + 0.06, height - 0.28, height + 0.02, 1,
                     tint=1.9)
    for boxes, z in ((data["ledges"], LEDGE), (data["decks"], DECK)):
        for x0, x1, y0, y1 in boxes:  # canto de las plataformas
            for out, p, q in (((0, -1, 0), (x0, y0), (x1, y0)), ((0, 1, 0), (x1, y1), (x0, y1)),
                              ((-1, 0, 0), (x0, y1), (x0, y0)), ((1, 0, 0), (x1, y0), (x1, y1))):
                edge = abs(p[0]) == HALF and p[0] == q[0] or p[1] == q[1] == SIZE
                if not edge:
                    zone.frieze(*p, *q, z - 0.3, 0.3, out, 1, 1.9, 0.06)


def brakes(zone, at, out, width):
    """Marcas de frenado: tres rayas a 30 m de la puerta y una a 15 m."""
    n, at = np.array(out, float), np.array(at, float)
    t = np.abs(np.array([out[1], out[0]], float))
    for distance in (15.0, 28.0, 30.0, 32.0):
        p, q = at + n * distance - t * width * 0.4, at + n * distance + t * width * 0.4
        line(zone, *p, *q, 0.6, 0.62, 0.025)


def ring(zone, x, y, inner, outer, z, tile, tint, sides=24, way=1):
    """Corona plana: marca la curva por dentro o por fuera."""
    for k in range(sides):
        a, b = (2 * math.pi * (k + d) / sides for d in (0, 1))
        point = lambda r, w: (x + r * math.cos(w), y + r * math.sin(w), z)
        zone.quad([point(outer, a), point(outer, b), point(inner, b), point(inner, a)], tile, tint,
                  (0, 0, way), uv=[(k, 1), (k + 1, 1), (k + 1, 0), (k, 0)])


def mast(zone, x, y, z0, z1, aim, energy):
    """Torre de luz: celosía de cuatro patas y un tablero de ocho focos blancos."""
    start = len(zone.faces)
    wide, thin = 1.25, 0.55
    corner = lambda k, t: np.array([x + (1 if k in (0, 3) else -1) * (wide + (thin - wide) * t),
                                    y + (1 if k < 2 else -1) * (wide + (thin - wide) * t),
                                    z0 + (z1 - z0) * t])
    bays = round((z1 - z0) / 2.6)
    for k in range(4):
        beam(zone, corner(k, 0), corner(k, 1), 0.26, 0.26, IRON, 1.5)
        for j in range(bays):
            a, b = (k, (k + 1) % 4) if j % 2 else ((k + 1) % 4, k)
            beam(zone, corner(a, j / bays), corner(b, (j + 1) / bays), 0.12, 0.12, IRON, 1.6)
    coarse(zone, start, 0.3)
    way = np.array([*aim, 0.0]) - np.array([x, y, 0.0])
    way = way / np.linalg.norm(way)
    way = way * 0.93 - UP * 0.37  # mira un poco abajo
    across = np.cross(UP, way)
    across = across / np.linalg.norm(across)
    rise = np.cross(way, across)
    c = np.array([x, y, z1 + 1.3])
    for z in (-1.35, 1.35):
        beam(zone, c + across * -4 + rise * z, c + across * 4 + rise * z, 0.2, 0.2, IRON, 1.4)
    for row in (-1, 1):
        for column in (-3, -1, 1, 3):
            m = c + across * column * 1.02 + rise * row * 0.95 + way * 0.25
            rim = [across * math.cos(w) + rise * math.sin(w)
                   for w in (2 * math.pi * k / 14 for k in range(14))]
            for p, q in zip(rim, rim[1:] + rim[:1]):
                zone.quad([m + p * 0.86, m + q * 0.86, m + q * 0.5 - way * 0.9,
                           m + p * 0.5 - way * 0.9], IRON, 1.2, p + q, smooth=[p, q, q, p])
                zone.quad([m + p * 0.8 + way * 0.02, m + q * 0.8 + way * 0.02, m + way * 0.1],
                          12, (2.0, 2.0, 2.0), way, uv=[(0.31, 0.3), (0.31, 0.6), (0.32, 0.5)])
    at = c + way * 1.4
    zone.spot(*at, energy, tuple(np.array([*aim, 0.0]) - at), 84, STADIUM, 0.8)


def bunting(zone, a, b, sag, tones):
    """Cordel de banderines entre dos puntos altos: quedaron de la última fiesta."""
    a, b = np.array(a, float), np.array(b, float)
    count = int(np.linalg.norm(b - a) / 1.7)
    at = lambda t: a + (b - a) * t - UP * sag * 4 * t * (1 - t)
    for k in range(count):
        p, q = at(k / count), at((k + 1) / count)
        cable(zone, p, q, 0.03, 0.8)
        side = np.cross(UP, q - p)
        p, q = p + (q - p) * 0.12, p + (q - p) * 0.88
        tip = (p + q) / 2 - UP * 1.25 + side * 0.12 * (-1) ** k
        for way in (1, -1):
            zone.quad([p, q, tip], PAINT, tones[k % len(tones)], side * way, scale=8.0)


def fence(zone, a, b, z, high, out):
    """Malla alta sobre un muro: postes doblados y tres hilos."""
    a, b, n = np.array([*a, z], float), np.array([*b, z], float), np.array([*out, 0.0])
    start = len(zone.faces)
    count = round(np.linalg.norm(b - a) / 8)
    for k in range(count + 1):
        p = a + (b - a) * k / count
        beam(zone, p, p + UP * high, 0.14, 0.14, IRON, 1.4)
        beam(zone, p + UP * high, p + UP * (high + 0.7) + n * 0.7, 0.12, 0.12, IRON, 1.4)
    for d, w in ((0.35, 0), (high * 0.66, 0), (high, 0), (high + 0.7, 0.7)):
        cable(zone, a + UP * d + n * w, b + UP * d + n * w, 0.04, 1.3)
    coarse(zone, start, 0.2)


# --- 5 · Cancha -----------------------------------------------------------------------------
def patio5():
    lime = (PAINT, 0.82)
    zone = shell(5, floor=(3, 1.05), patches=[[-30, 30, 28, 100, EARTH, 0.72]], power=0.55,
                 wall=lime, block=lime, low=(PAINT, 1.0), pillar=(PAINT, 0.9), ledge=(1, 1.15), ledge_top=(3, 1.0),
                 trim=1, merlons=False)
    for x0, y0, x1, y1 in ((-30, 28, 30, 28), (-30, 100, 30, 100), (-30, 28, -30, 100),
                           (30, 28, 30, 100), (-30, 50, -20, 50), (-30, 78, -20, 78),
                           (-20, 50, -20, 78), (30, 50, 20, 50), (30, 78, 20, 78),
                           (20, 50, 20, 78)):
        line(zone, x0, y0, x1, y1, 0.4, 1.1, 0.03)
    ring(zone, 0, 64, 9.6, 10.0, 0.035, PAINT, 1.1, 40)
    zone.frieze(-20, 110, 44, 110, 0.6, 1.4, (0, -1, 0), WOVEN, 1.15, 0.1)
    # Marcador sobre la tribuna, por encima del paso. Nadie lo apagó.
    zone.box(-4, 28, 126.6, 128, 13.8, 21, 7, 1, 0.55, skip="")
    zone.box(-4.5, 28.5, 126.4, 128.2, 21, 21.5, IRON, tint=1.3, skip="")
    for x in (1, 23):
        for y in (126.8, 127.8):
            beam(zone, (x, y, 12), (x, y, 13.8), 0.35, 0.35, IRON, 1.3)
    for k in range(4):
        x = 1.5 + k * 7
        panel(zone, (x, 126.5, 17.3), (0, -1), 4.6, 5.8, 33,
              uv=[(0.02, 0.245), (0.23, 0.245), (0.23, 0.005), (0.02, 0.005)])
    zone.area(12, 124, 17, 26, 5, 1500, WARM, (0, -1, -0.8))
    mast(zone, 48, 94, TOP, 27, (6, 60), 900000)
    mast(zone, -30, 94, TOP, 21, (-6, 40), 420000)
    mast(zone, -40, 34, TOP, 24, (4, 72), 420000)
    tones = [(1.5, 1.15, 0.25), (0.25, 0.75, 1.3), (1.45, 0.45, 0.85), (0.3, 1.1, 0.55),
             (1.6, 1.55, 1.4)]
    for a, b in (((-40, 34, 11.4), (0, 22, 11.4)), ((0, 22, 11.4), (30, 34, 11.4)),
                 ((30, 34, 11.4), (48, 94, 11.4)), ((-30, 94, 11.4), (-12, 98, 11.4)),
                 ((-40, 34, 11.4), (-30, 94, 11.4))):
        bunting(zone, a, b, 1.3, tones)
    fence(zone, (HALF + 0.4, 24), (HALF + 0.4, SIZE), CROWN, 3.2, (-1, 0))
    fence(zone, (-HALF, SIZE + 0.4), (-8, SIZE + 0.4), CROWN, 3.2, (0, -1))
    split(zone, 40.0)
    return zone


# --- 6 · Tanque -----------------------------------------------------------------------------
def patio6():
    steel = (PLATE, 1.3)
    zone = shell(6, floor=(3, 0.80), patches=[[-16, 16, 48, 80, WATER, 1.0]], slab=steel,
                 pillar=(PLATE, 1.0), ledge=steel, wall=(0, 0.8), low=(1, 1.2), power=0.8,
                 band=(10, 0.9), trim=1, merlons=False)
    legs = [(-10, 54), (10, 54), (10, 74), (-10, 74)]
    for (ax, ay), (bx, by) in zip(legs, legs[1:] + legs[:1]):  # cruces, sobre el paso
        a, b = np.array([ax, ay, 0.0]), np.array([bx, by, 0.0])
        for z in (9.4, 10.6):
            beam(zone, a + UP * z, b + UP * z, 0.42, 0.42, IRON, 1.5)
        for k in range(5):
            p, q = a + (b - a) * k / 5, a + (b - a) * (k + 1) / 5
            low, high = (9.4, 10.6) if k % 2 else (10.6, 9.4)
            beam(zone, p + UP * low, q + UP * high, 0.2, 0.2, IRON, 1.5)
    bands = [(0.4, 9.0, 10.8, 11.2), (9.0, 15.4, 11.2, 13.2), (15.4, 15.5, 13.2, 22.4),
             (16.1, 16.1, 22.4, 22.9), (16.1, 1.4, 22.9, 27.4), (1.3, 1.3, 27.4, 29.2),
             (1.9, 0.1, 29.2, 30.2)]
    for index, (r0, r1, z0, z1) in enumerate(bands):
        round_drum(zone, 0, 64, r0, r1, z0, z1, PLATE, 1.15 if index != 4 else 0.85, 48)
    for r0, r1, z, way in ((15.4, 16.1, 22.4, -1), (1.3, 1.9, 29.2, -1)):  # aleros
        ring(zone, 0, 64, r0, r1, z, IRON, 1.2, 32, way=way)
    for z in (13.4, 16.4, 19.4, 22.0):  # zunchos
        round_drum(zone, 0, 64, 15.62, 15.62, z, z + 0.3, IRON, 1.4, 48)
    # Pasarela alrededor de la panza y escalera hasta la tapa.
    ring(zone, 0, 64, 15.4, 17.2, 13.3, 6, 1.1, 48)
    ring(zone, 0, 64, 15.4, 17.2, 13.2, 6, 0.8, 48, way=-1)
    round_drum(zone, 0, 64, 17.2, 17.2, 13.05, 13.35, IRON, 1.4, 48)
    round_drum(zone, 0, 64, 17.2, 17.2, 14.25, 14.35, IRON, 1.6, 48)
    for k in range(32):
        w = 2 * math.pi * k / 32
        p = np.array([17.2 * math.cos(w), 64 + 17.2 * math.sin(w), 13.3])
        beam(zone, p, p + UP, 0.07, 0.07, IRON, 1.5, less=0.3)
    for k in range(14):
        z = 14 + k * 0.62
        tube(zone, (-15.75, 63.65, z), (-15.75, 64.35, z), 0.035, sides=5)
    for y in (63.65, 64.35):
        tube(zone, (-15.75, y, 13.3), (-15.75, y, 23.4), 0.05, sides=6)
    ring(zone, 0, 64, 16.6, 17.4, 0.03, CURB, 0.95, 48)
    # El agua alumbra desde abajo: celeste en el vientre y en las patas.
    zone.area(0, 64, 0.5, 26, 26, 9000, POOL, (0, 0, 1))
    zone.area(0, 64, 10.6, 14, 14, 3200, POOL)
    for x, y in ((-20, 64), (20, 64), (0, 44), (0, 84)):
        zone.point(x, y, 9.5, 900, POOL, 0.8)
    for y in (90, 98):
        line(zone, -34, y, 34, y, 0.5, 0.7, 0.03)
    for y, out in ((90, (0, -1, 0)), (98, (0, 1, 0))):
        zone.frieze(-34 * -out[1] * -1, y, 34 * -out[1] * -1, y, 2.5, 0.5, out, CURB, 1.0, 0.05)
    # Tubería que baja del tanque y corre por lo alto de los muros.
    route = [(15.0, 64, 15.2), (62, 64, 15.2), (62, 126.5, 15.2), (-62, 126.5, 15.2),
             (-62, 30, 15.2)]
    for a, b in zip(route, route[1:]):
        tube(zone, a, b, 0.95, PLATE, 1.25, 20, flange=9.0)
    for x, y, z in route[1:4]:  # codos
        round_drum(zone, x, y, 1.25, 1.25, z - 1.25, z + 1.25, PLATE, 1.2, 20, cap=PLATE)
        round_drum(zone, x, y, 0.1, 1.25, z - 1.26, z - 1.25, PLATE, 1.0, 20)
    for x in (30, 46):  # patas de la tubería: suben desde pilares y muros
        beam(zone, (x, 64, 14.3), (x, 64, 13.4), 1.6, 0.3, IRON, 1.3)
    for x, y in ((62, 90), (62, 40), (20, 126.5), (-24, 126.5), (-62, 80)):
        beam(zone, (x, y, 13.6), (x, y, 14.4), 0.5, 0.5, IRON, 1.3)
    for x, y, out in ((HALF, 88, (-1, 0)), (0, SIZE, (0, -1)), (-HALF, 40, (1, 0)),
                      (-24, 0, (0, 1)), (52, 0, (0, 1))):
        bracket_lamp(zone, x, y, 7.2, out, 900)
    zone.point(-26, 40, 17, 3200, (0.75, 0.9, 1.0), 1.0)
    # Las entradas quedaban negras: piso y muro no se separaban.
    for x, y, energy in ((-56, 97, 1800), (-39, 114, 2600), (40, 114, 2600)):
        zone.point(x, y, 8, energy, POOL, 1.0)
    split(zone, 40.0)
    return zone


# --- 7 · Horno ------------------------------------------------------------------------------
def patio7():
    zone = shell(7, floor=(3, 1.0), wall=(BRICK, 1.05), block=(BRICK, 1.15), low=(BRICK, 1.2),
                 pillar=(BRICK, 1.15), ledge=(BRICK, 1.1))
    kilns = [(-7, 7, 57, 71, SIDES, (7.0, 1.2, 4.0, 1.9)),
             (-40, -28, 24, 32, [(0, 1)], (4.6, 0.9, 2.6, 1.3)),
             (30, 42, 90, 98, [(0, -1)], (4.6, 0.9, 2.6, 1.3))]
    for x0, x1, y0, y1, mouths, arch in kilns:
        inside = lambda p: x0 - 0.01 <= p[0] <= x1 + 0.01 and y0 - 0.01 <= p[1] <= y1 + 0.01
        zone.faces = [face for face in zone.faces
                      if not (all(inside(p) for p in face["p"])
                              and max(p[2] for p in face["p"]) > 1)]
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        for side in SIDES:
            wide, deep = ((y1 - y0, (x1 - x0) / 2) if side[0] else (x1 - x0, (y1 - y0) / 2))
            foot = (cx + side[0] * deep, cy + side[1] * deep)
            if side in mouths:
                opening, sill, spring, depth = arch
                arch_wall(zone, foot, side, wide, TOP, opening, sill, spring, depth, tint=1.15)
                for d, energy in ((0.9, 3400), (-0.7, 700)):  # afuera, y dentro de la boca
                    zone.area(foot[0] + side[0] * d, foot[1] + side[1] * d, spring,
                              *((0.8, opening * 0.8) if side[0] else (opening * 0.8, 0.8)),
                              energy * opening / 7, (1.0, 0.46, 0.16), (*side, -0.3))
            else:
                n, t = np.array(side, float), np.array([-side[1], side[0]], float) * wide / 2
                p, q = np.array(foot) - t, np.array(foot) + t
                zone.quad([(*p, 0), (*q, 0), (*q, TOP), (*p, TOP)], BRICK, 1.15, (*n, 0))
        for px, py in ((x0, y0), (x1, y0), (x1, y1), (x0, y1)):  # esquineros de piedra
            for k in range(10):
                w = 0.75 if k % 2 else 1.1
                mx, my = px + (w / 2 - 0.14) * np.sign(cx - px), py + (w / 2 - 0.14) * np.sign(cy - py)
                zone.box(mx - w / 2, mx + w / 2, my - w / 2, my + w / 2, k * 1.2 + 0.02,
                         k * 1.2 + 1.18, 18, tint=1.1 if k % 2 else 0.95, skip="bt", scale=2.6)
    # Cuerpo alto del horno y chimenea redonda, con zunchos y corona volada.
    for half, z0, z1 in ((7.7, 11.0, 11.8), (8.0, 11.8, 12.5), (6.6, 12.5, 14.4),
                         (5.4, 14.4, 16.4)):
        tier(zone, 0, 64, half, z0, z1, 18 if z0 < 12.4 else BRICK, 1.15,
             skip="" if z0 == 11.0 else "b")
    round_drum(zone, 0, 64, 4.9, 4.6, 16.4, 17.6, 18, 1.1, cap=18)
    round_drum(zone, 0, 64, 4.3, 3.0, 17.6, 33.4, BRICK, 1.2)
    for z in (19.5, 23, 26.5, 30):
        r = 4.3 - 1.3 * (z - 17.6) / 15.8 + 0.07
        round_drum(zone, 0, 64, r, r - 0.03, z, z + 0.42, 9, 1.1, cap=9)
    for z0, z1, r0, r1 in ((33.4, 33.9, 3.0, 3.5), (33.9, 34.5, 3.5, 3.5), (34.5, 35.0, 3.5, 4.0),
                           (35.0, 36.4, 4.0, 3.9)):
        round_drum(zone, 0, 64, r0, r1, z0, z1, 18, 1.15, cap=18 if z1 == 36.4 else None)
    round_drum(zone, 0, 64, 2.7, 2.7, 36.42, 36.6, 45, 0.9, 20, cap=45, scale=2.4)
    for k in range(26):  # escalera de gato
        z = 17.8 + k * 0.6
        r = 4.3 - 1.3 * (z - 17.6) / 15.8
        tube(zone, (-0.35, 64 - r - 0.28, z), (0.35, 64 - r - 0.28, z), 0.035, sides=5)
    for x in (-0.35, 0.35):
        tube(zone, (x, 64 - 4.6, 17.6), (x, 64 - 3.32, 33.2), 0.05, sides=6)
    # Hornos chicos: remate, chimenea corta y su ducto por lo alto hasta la grande.
    for cx, cy in ((-34, 28), (36, 94)):
        zone.box(cx - 6.3, cx + 6.3, cy - 4.3, cy + 4.3, 11.2, 12.2, 18, tint=1.1, skip="")
        round_drum(zone, cx, cy, 2.3, 1.9, 12.2, 15.6, BRICK, 1.15, 24)
        round_drum(zone, cx, cy, 2.2, 2.2, 15.6, 16.3, 18, 1.15, 24, cap=9)
        way = np.array([-cx, 64 - cy]) / math.hypot(cx, 64 - cy)
        a, b = np.array([cx, cy]) + way * 1.6, np.array([0, 64]) - way * 5.0
        tube(zone, (*a, 14.2), (*b, 15.4), 0.85, tint=1.15, sides=18, flange=6.0)
    # Anillo de circulación, vías y rejillas con brasa.
    ring(zone, 0, 64, 10.6, 11.8, 0.03, CURB, 1.0, 40)
    ring(zone, 0, 64, 23.0, 24.0, 0.03, CURB, 0.9, 64)
    rails(zone, [(-60, 87), (-14, 87), (-14, 74), (-14, 47), (30, 47), (49, 28), (49, 4)])
    for x, y, hx, hy in ((0, 50.5, 3.2, 0.8), (0, 77.5, 3.2, 0.8), (-34, 37.5, 2.4, 0.7),
                         (36, 84.5, 2.4, 0.7)):
        grate(zone, x, y, hx, hy)
    # Tuberías por lo alto de los muros.
    for z, r in ((9.45, 0.17), (9.05, 0.11)):
        for a, b in (((-HALF + 0.3, 1), (-HALF + 0.3, SIZE - 1)),
                     ((HALF - 0.3, 1), (HALF - 0.3, SIZE - 1)),
                     ((-HALF + 1, SIZE - 0.3), (HALF - 1, SIZE - 0.3))):
            tube(zone, (*a, z), (*b, z), r, tint=1.2, sides=8, flange=8.0)
    # Faroles: en los pilares y a lo largo de los muros.
    for x, y, half in LAYOUT["patios"]["7"]["pillars"]:
        for side in SIDES[::2] if x else SIDES[1::2]:
            bracket_lamp(zone, x + side[0] * half, y + side[1] * half, 7.4, side, 900)
    for x, y, out in ((HALF, 40, (-1, 0)), (HALF, 88, (-1, 0)), (-HALF, 24, (1, 0)),
                      (-HALF, 56, (1, 0)), (-20, 0, (0, 1)), (16, 0, (0, 1)),
                      (24, SIZE, (0, -1)), (56, SIZE, (0, -1)), (-52, SIZE, (0, -1))):
        bracket_lamp(zone, x, y, 7.2, out, 1100)
    split(zone, 40.0)
    return zone


# --- 8 · Andenes ----------------------------------------------------------------------------
def patio8():
    # Surcos más oscuros que los muros: con la misma claridad, el borde del andén se perdía.
    path = [[-44, -14, 40, 128, FURROWS, .62], [-14, 64, 40, 76, FURROWS, .62]]
    zone = shell(8, floor=(3, 1.0), patches=path, wall=(STONE, 0.95), block=(STONE, 1.05),
                 low=(STONE, 1.2), ledge=(STONE, 1.15), ledge_top=(18, 0.85), deck=(STONE, 1.2),
                 pillar=(STONE, 1.1), ramp_side=(STONE, 1.1), moon=DUSK, power=0.5,
                 trim=STONE)
    x, y = 51, 116  # la chullpa: más ancha arriba que abajo, con su vano al este
    tier(zone, x, y, 5.24, DECK, DECK + 0.9, 18, 1.4)
    for r0, r1, z0, z1, tile, tint in (
            (5.6, 6.0, TOP - 0.4, TOP + 0.4, 18, 1.2), (5.7, 7.5, TOP + 0.4, 21, STONE, 1.3),
            (8.1, 8.1, 21, 21.7, 18, 1.35), (7.7, 7.7, 21.7, 22.5, 18, 1.2),
            (7.3, 5.9, 22.5, 24.3, STONE, 1.2), (5.9, 3.2, 24.3, 25.8, STONE, 1.2),
            (3.2, 0.1, 25.8, 26.5, STONE, 1.2)):
        round_drum(zone, x, y, r0, r1, z0, z1, tile, tint, 32)
    for r0, r1, z, way in ((0.1, 6.0, TOP - 0.4, -1), (7.4, 8.1, 21, -1), (7.7, 8.1, 21.7, 1),
                           (7.2, 7.7, 22.5, 1)):
        ring(zone, x, y, r0, r1, z, 18, 1.1, 32, way=way)
    for k in range(16):  # la faja tejida de la torre
        a, b = (2 * math.pi * (k + d) / 16 for d in (0, 1))
        r = 7.13
        rim = [np.array([math.cos(w), math.sin(w), 0.0]) for w in (a, b)]
        c = np.array([x, y, 0.0])
        zone.quad([c + rim[0] * r + UP * 18.0, c + rim[1] * r + UP * 18.0,
                   c + rim[1] * (r + 0.32) + UP * 19.6, c + rim[0] * (r + 0.32) + UP * 19.6],
                  WOVEN, 1.2, rim[0] + rim[1], uv=[(k, 1), (k + 1, 1), (k + 1, 0), (k, 0)],
                  smooth=[rim[0], rim[1], rim[1], rim[0]])
    for at, way in (((x - 5.12, y), (-1, 0)), ((x, y - 5.12), (0, -1))):  # vanos con lumbre
        panel(zone, (*at, 8.4), way, 2.4, 3.6, 49, uv=[(0.62, 0.97), (0.9, 0.97), (0.9, 0.22),
                                                       (0.62, 0.22)])
        n, t = np.array([*way, 0.0]), np.cross(UP, np.array([*way, 0.0]))
        c = np.array([*at, 0.0]) + n * 0.12
        for side in (-1, 1):
            beam(zone, c + t * side * 1.5 + UP * 6.6, c + t * side * 1.3 + UP * 10.4, 0.6, 0.35,
                 18, 1.3)
        beam(zone, c - t * 2.0 + UP * 10.6, c + t * 2.0 + UP * 10.6, 0.4, 0.6, 18, 1.4, ends=True)
        zone.area(*(np.array(at) + np.array(way) * 1.3), 8.6, 2.4, 2.4, 2200, WARM, (*way, -0.7))
    zone.quad([(36, 108, DECK + 0.02), (44, 108, DECK + 0.02), (44, 116, DECK + 0.02),
               (36, 116, DECK + 0.02)], 17, 1.3, (0, 0, 1), fit=True)
    for px, py, z in ((38, 102, 13), (42, 124, 15)):  # baña la chullpa
        zone.point(px, py, z, 4200, WARM, 1.0)
    # Faroles por la subida: guían de terraza en terraza.
    for lx, ly, z in ((-13, 85.98, LEDGE), (20, 103.98, DECK), (63, 85.98, LEDGE)):
        zone.area(lx, ly - 0.8, z + 1.2, 3, 1, 1300, WARM, (0, -0.6, -1))
    for lx, ly, out in ((-HALF, 60, (1, 0)), (HALF, 60, (-1, 0)), (HALF, 92, (-1, 0)),
                        (-28, SIZE, (0, -1)), (8, SIZE, (0, -1)), (-HALF, 90, (1, 0))):
        bracket_lamp(zone, lx, ly, 8.6, out, 1500)
    for px, py, half in LAYOUT["patios"]["8"]["pillars"][:3]:
        bracket_lamp(zone, px, py + half, 7.4, (0, 1), 900)
    split(zone, 40.0)
    return zone


BAKE = {"size": 1024, "ambient": (0.20, 0.23, 0.29), "target": 0.56}
AMBIENT = {"patio5": (0.22, 0.26, 0.29), "patio6": (0.16, 0.27, 0.32), "patio8": (0.22, 0.16, 0.30)}
