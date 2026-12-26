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

from fine import arch_wall, bracket_lamp, grate, rails, round_drum, tube
from kit import LAYOUT, Zone
from room4 import COLD, FLOOD, PAINT, SIDES, TRUSS, WARM, cable, coarse, line, panel, split, tier
from shell import DECK, DOOR_TOP, HALF as ROOM_HALF, LEDGE, TOP, cut, door, floor_patches, interior

HALF, SIZE = LAYOUT["patio"]["size"] / 2, LAYOUT["patio"]["size"]
SHIFT = (LAYOUT["hub"]["radius"] + LAYOUT["corridor"]["length"]
         - ROOM_HALF - LAYOUT["room"]["wall"])
CROWN = 13.6  # los muros asoman sobre la colisión: tapan el revés de los techos vecinos
EARTH, BRICK, STONE, PLATE, CURB, WOVEN, FURROWS = range(19, 26)
FIRE = 45
STEEL = (0.62, 0.78, 1.0)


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
def shell(patio, floor, patches=(), wall=(0, 1.0), band=(24, 1.0), power=1.0, fine=False,
          **looks):
    data = LAYOUT["patios"][str(patio)]
    zone = Zone(f"patio{patio}")
    zone.fine = fine
    floor_patches(zone, (-HALF, HALF, 0, SIZE), *floor, patches)
    style = {"pillar": (18, 1.1), "block": (18, 1.0), "low": (18, 1.15), "ledge": (0, 1.1),
             "ledge_top": (6, 0.95), "deck": (0, 1.1), "slab": (7, 1.0), "ramp_side": (1, 0.9)}
    interior(zone, data, **{**style, **looks})
    walls(zone, *wall, *band)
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
    zone.spot(-120, -60, 230, (1.1e6 if fine else 6.5e5) * power, (120, 124, -230), 62, COLD, 5.0)
    zone.area(0, SIZE / 2, 50, 130, 130, 16000 * power, COLD)
    return zone


def walls(zone, tile, tint, band, band_tint):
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
        zone.frieze(*(a + inner), *(b - inner), 0, 1.2, (*out, 0), 18, 0.95, 0.12)
        zone.frieze(*(a + inner), *(b - inner), 9.8, 1.9, (*out, 0), band, band_tint, 0.12)
        for k in range(7):
            c = a + t * (16 + 16 * k)
            for w, low, top, d in ((1.6, 0, 4.4, 0.24), (0.9, 4.4, 9.8, 0.19)):
                p, q = c - t * w, c + t * w
                shift = n * d
                zone.quad([(*(p + shift), low), (*(q + shift), low), (*(q + shift), top),
                           (*(p + shift), top)], 18, 1.1, (*out, 0))
                zone.quad([(*p, top), (*q, top), (*(q + shift), top), (*(p + shift), top)], 1, 1.2,
                          (0, 0, 1))
                for edge, way in ((p, -t), (q, t)):
                    zone.quad([(*edge, low), (*(edge + shift), low), (*(edge + shift), top),
                               (*edge, top)], 18, 0.85, (*way, 0))
        # Los muros de las puertas miden 1 m y detrás está la sala: la almena no los pasa.
        half = 0.42 if (a[0] == b[0] == -HALF) or (a[1] == b[1] == 0) else 0.6
        start = len(zone.faces)
        for k in range(8):  # almena de tres gradas, por fuera del paso
            c = a + t * (8 + 16 * k) - n * half
            for w, low, top in ((3.4, CROWN, CROWN + 0.9), (2.2, CROWN + 0.9, CROWN + 1.8),
                                (1.0, CROWN + 1.8, CROWN + 2.7)):
                p, q = c - abs(t) * w - abs(n) * half, c + abs(t) * w + abs(n) * half
                zone.box(p[0], q[0], p[1], q[1], low, top, 18, 1, 1.05)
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


def ring(zone, x, y, inner, outer, z, tile, tint, sides=24, scale=4.0):
    """Corona plana: marca la curva por dentro o por fuera."""
    for k in range(sides):
        a, b = (2 * math.pi * (k + d) / sides for d in (0, 1))
        point = lambda r, w: (x + r * math.cos(w), y + r * math.sin(w), z)
        zone.quad([point(outer, a), point(outer, b), point(inner, b), point(inner, a)], tile, tint,
                  (0, 0, 1), uv=[(k, 1), (k + 1, 1), (k + 1, 0), (k, 0)])


def drum(zone, x, y, r0, r1, z0, z1, tile, tint=1.0, sides=10, scale=4.0, cap=False, turn=0.5):
    """Tronco de prisma: tanque, chimenea y chullpa. Cada cara con un tono, como cincelada."""
    for k in range(sides):
        a, b = (2 * math.pi * (k + turn + d) / sides for d in (0, 1))
        m = (a + b) / 2
        at = lambda r, w, z: (x + r * math.cos(w), y + r * math.sin(w), z)
        wide = 2 * max(r0, r1) * math.sin(math.pi / sides) / scale
        zone.quad([at(r0, a, z0), at(r0, b, z0), at(r1, b, z1), at(r1, a, z1)], tile,
                  tint * (1.0 if k % 2 else 0.9), (math.cos(m), math.sin(m), 0.001),
                  uv=[(k * wide, -z0 / scale), ((k + 1) * wide, -z0 / scale),
                      ((k + 1) * wide, -z1 / scale), (k * wide, -z1 / scale)])
        if cap:
            zone.quad([at(r1, a, z1), at(r1, b, z1), (x, y, z1)], 1, tint, (0, 0, 1))


def mast(zone, x, y, z0, z1, half, aim, energy):
    """Torre de luz: celosía desde un pilar y dos reflectores con su haz."""
    start = len(zone.faces)
    zone.box(x - half, x + half, y - half, y + half, z0, z1, TRUSS, 1, 1.2, scale=2 * half)
    coarse(zone, start, 0.4)
    way = np.array([*aim, 0.0]) - np.array([x, y, 0.0])
    way = way / np.linalg.norm(way)
    across = np.cross([0, 0, 1], way)
    c = np.array([x, y, z1 + 1.6])
    for k in (-1, 1):
        f = c + across * k * 1.9 + way * 0.9
        r, u, b = across * 1.7, np.array([0, 0, 1.7]), -way * 1.6
        zone.quad([f - r - u, f + r - u, f + r + u, f - r + u], FLOOD, 1.0, way, fit=True)
        for p, q, o in ((r - u, r + u, across), (-r - u, -r + u, -across), (-r - u, r - u, -u),
                        (-r + u, r + u, u)):
            zone.quad([f + p, f + q, f + q + b, f + p + b], 7, 0.9, o)
        zone.quad([f + b - r - u, f + b + r - u, f + b + r + u, f + b - r + u], 7, 0.8, -way)
    at = c + way * 1.6
    zone.spot(*at, energy, tuple(np.array([*aim, 0.0]) - at), 74, (1.0, 0.84, 0.62), 0.8)


def lantern(zone, x, y, z, out, energy=900):
    """Farol de muro: caja encendida y su charco de luz."""
    n = np.array([*out, 0.0])
    c = np.array([x, y, z]) + n * 0.2
    r, u = np.cross([0, 0, 1], n) * 0.7, np.array([0, 0, 0.45])
    zone.quad([c - r - u, c + r - u, c + r + u, c - r + u], 13, 1.0, n, fit=True)
    zone.area(*(c + n * 0.5), 1.4, 1.4, energy, WARM, (out[0], out[1], -1.4))


# --- 5 · Cancha -----------------------------------------------------------------------------
def patio5():
    court = [-30, 30, 28, 100, EARTH, 1.0]
    zone = shell(5, floor=(3, 1.05), patches=[court], power=1.0)
    for x0, y0, x1, y1 in ((-30, 28, 30, 28), (-30, 100, 30, 100), (-30, 28, -30, 100),
                           (30, 28, 30, 100), (-30, 50, -20, 50), (-30, 78, -20, 78),
                           (-20, 50, -20, 78), (30, 50, 20, 50), (30, 78, 20, 78),
                           (20, 50, 20, 78)):
        line(zone, x0, y0, x1, y1, 0.5, 0.95, 0.03)
    ring(zone, 0, 64, 9.6, 10.1, 0.035, PAINT, 0.95, 20)
    # Tribuna: gradas pintadas en el canto y numeradas por la greca.
    zone.frieze(-20, 110, 44, 110, 0.6, 1.4, (0, -1, 0), WOVEN, 1.15, 0.1)
    # Marcador sobre la tribuna, por encima del paso.
    zone.box(-4, 28, 126.6, 128, 13.6, 21, 7, 1, 0.9, skip="")
    for k, char in enumerate((0, 0, 0, 0)):
        x = 1.5 + k * 7 + (0 if k < 2 else 0)
        u0, v0 = char % 4 / 4 + 0.02, char // 4 / 4 + 0.005
        panel(zone, (x, 126.5, 17.3), (0, -1), 4.6, 5.8, 33,
              uv=[(u0, v0 + 0.24), (u0 + 0.21, v0 + 0.24), (u0 + 0.21, v0), (u0, v0)])
    zone.area(12, 124, 17, 26, 5, 1500, WARM, (0, -1, -0.8))
    mast(zone, 48, 94, TOP, 27, 0.9, (6, 60), 420000)
    mast(zone, -30, 94, TOP, 20, 0.8, (-6, 40), 150000)
    for x in (-40, 30):
        cable(zone, (x, 34, 11.4), (0, 22, 11.4), 0.12, 0.8)
    split(zone)
    return zone


# --- 6 · Tanque -----------------------------------------------------------------------------
def patio6():
    basin = [-16, 16, 48, 80, 2, 1.25]
    zone = shell(6, floor=(3, 1.0), patches=[basin], slab=(PLATE, 1.3), pillar=(1, 1.35),
                 ledge=(PLATE, 1.1))
    for x in (-10, 10):  # cruces entre patas, sobre el paso
        zone.box(x - 0.4, x + 0.4, 55.5, 72.5, 9.4, 10.2, TRUSS, 1, 1.2, skip="", scale=0.8)
    for y in (54, 74):
        zone.box(-8.5, 8.5, y - 0.4, y + 0.4, 9.4, 10.2, TRUSS, 1, 1.2, skip="", scale=0.8)
    drum(zone, 0, 64, 9.0, 15.5, 10.6, 13.0, PLATE, 0.95, 12)
    drum(zone, 0, 64, 15.5, 15.5, 13.0, 22.5, PLATE, 1.35, 12)
    drum(zone, 0, 64, 16.3, 16.3, 21.6, 22.8, 1, 1.5, 12, cap=True)
    drum(zone, 0, 64, 16.3, 2.0, 22.8, 27.5, PLATE, 0.9, 12)
    drum(zone, 0, 64, 1.2, 1.2, 27.5, 30.0, 1, 1.2, 6, cap=True)
    for k in range(12):  # vientre
        a, b = (2 * math.pi * (k + 0.5 + d) / 12 for d in (0, 1))
        zone.quad([(9 * math.cos(a), 64 + 9 * math.sin(a), 10.6),
                   (9 * math.cos(b), 64 + 9 * math.sin(b), 10.6), (0, 64, 10.6)], 7, 0.9,
                  (0, 0, -1))
    ring(zone, 0, 64, 16.4, 17.4, 0.03, CURB, 0.95, 24)
    zone.lamp(-4, 4, 62.5, 65.5, 10.5, 13, 5200, WARM)
    # Acueducto: arcos dibujados por debajo no caben; se marca la sombra del paso.
    for y in (90, 98):
        line(zone, -34, y, 34, y, 0.5, 0.7, 0.03)
    zone.frieze(-34, 90, 34, 90, 2.5, 0.5, (0, -1, 0), CURB, 1.0, 0.05)
    zone.frieze(34, 98, -34, 98, 2.5, 0.5, (0, 1, 0), CURB, 1.0, 0.05)
    # Tubería que baja del tanque y corre por lo alto de los muros.
    for x0, x1, y0, y1, z0, z1 in ((14, 63, 63, 65, 14.2, 16.2), (61, 63, 65, 127, 14.2, 16.2),
                                   (-63, 61, 125.5, 127.5, 14.2, 16.2)):
        zone.box(x0, x1, y0, y1, z0, z1, PLATE, PLATE, 1.15, skip="", scale=2.0)
    for x, y, out in ((HALF, 88, (-1, 0)), (0, SIZE, (0, -1)), (-HALF, 40, (1, 0)),
                      (-24, 0, (0, 1)), (52, 0, (0, 1))):
        lantern(zone, x, y, 7.2, out, 2600)
    zone.point(0, 40, 16, 5000, WARM, 1.0)  # baña el tanque
    zone.point(-24, 70, 18, 4200, STEEL, 1.0)
    split(zone)
    return zone


# --- 7 · Horno ------------------------------------------------------------------------------
def patio7():
    zone = shell(7, floor=(3, 1.0), wall=(BRICK, 1.05), block=(BRICK, 1.15), low=(BRICK, 1.2),
                 pillar=(BRICK, 1.15), ledge=(BRICK, 1.1), fine=True)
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
    path = [[-44, -14, 40, 128, FURROWS, 1.0], [-14, 64, 40, 76, FURROWS, 1.0]]
    zone = shell(8, floor=(3, 1.0), patches=path, wall=(STONE, 0.85), block=(STONE, 1.05),
                 low=(STONE, 1.3), ledge=(STONE, 1.25), ledge_top=(18, 1.05), deck=(STONE, 1.35),
                 pillar=(STONE, 1.15), ramp_side=(STONE, 1.1))
    x, y = 51, 116  # la chullpa: más ancha arriba que abajo, con su vano al este
    tier(zone, x, y, 5.24, DECK, DECK + 0.9, 18, 1.4)
    drum(zone, x, y, 5.6, 7.4, TOP, 21, STONE, 1.6, 10)
    drum(zone, x, y, 7.9, 7.9, 21, 22.4, 18, 1.6, 10)
    drum(zone, x, y, 7.4, 4.0, 22.4, 25.5, STONE, 1.45, 10)
    drum(zone, x, y, 4.0, 0.2, 25.5, 26.6, STONE, 1.45, 10)
    drum(zone, x, y, 5.9, 5.6, TOP - 0.4, TOP, 1, 1.4, 10, cap=True)
    panel(zone, (x - 5.12, y, 8.6), (-1, 0), 2.6, 3.8, 9, 1.0)
    panel(zone, (x, y - 5.12, 8.6), (0, -1), 2.6, 3.8, 9, 1.0)
    for at, way in (((x - 6.4, y), (-1, 0)), ((x, y - 6.4), (0, -1))):
        zone.area(*at, 8.6, 2.4, 2.4, 2600, WARM, (*way, -0.7))
    zone.quad([(36, 108, DECK + 0.02), (44, 108, DECK + 0.02), (44, 116, DECK + 0.02),
               (36, 116, DECK + 0.02)], 17, 1.7, (0, 0, 1), fit=True)
    for px, py, z in ((38, 102, 13), (42, 124, 15)):  # baña la chullpa
        zone.point(px, py, z, 5200, WARM, 1.0)
    # Faroles por la subida: guían de terraza en terraza.
    for lx, ly, z in ((-13, 86, LEDGE), (20, 104, DECK), (63, 86, LEDGE)):
        zone.area(lx, ly - 0.8, z + 1.2, 3, 1, 1500, WARM, (0, -0.6, -1))
    for lx, ly, out in ((-HALF, 60, (1, 0)), (HALF, 60, (-1, 0)), (-28, SIZE, (0, -1))):
        lantern(zone, lx, ly, 7.2, out, 2600)
    split(zone)
    return zone


BAKE = {"size": 1024, "ambient": (0.20, 0.23, 0.29), "target": 0.56}
