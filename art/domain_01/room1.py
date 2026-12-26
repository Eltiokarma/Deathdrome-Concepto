"""Sala 1 · Patio de ingreso. Aquí los cuentan.

Los presos forman entre pilares numerados; las celdas los rodean en pisos y sobre la tarima
central cuelga el panel con la cuenta. La tarima manda: es lo más claro y tiene el único punto
cálido grande. El resto es luz fría de claraboya.
"""
import numpy as np

from fine import tube
from shell import GATE_TOP, HALF, LEDGE, SIZE, TOP, exit_sign, layout, patio_doors, shell

WARM = (1.0, 0.64, 0.30)
COLD = (0.90, 0.97, 1.0)
GREEN = (0.45, 1.0, 0.62)


def number(zone, center, right, out, text, height, tile=32, tint=1.0):
    """Cifras de las losetas 32 y 33: cada una es una casilla de 16 px."""
    center, right, out = (np.array(v, float) for v in (center, right, out))
    width, up = height * 0.8, np.array([0, 0, height / 2])
    start = center - right * width * len(text) / 2
    for index, char in enumerate(text):
        a, b = start + right * width * index, start + right * width * (index + 1)
        column, row = int(char) % 4, int(char) // 4
        u0, u1 = column / 4 + 0.02, (column + 1) / 4 - 0.02
        v0, v1 = row / 4 + 0.005, (row + 1) / 4 - 0.005
        zone.quad([a - up, b - up, b + up, a + up], tile, tint, out,
                  uv=[(u0, v1), (u1, v1), (u1, v0), (u0, v0)])


def pillars(zone):
    """Columnas con zócalo de sillería y su número por las dos caras de formación."""
    for index, (x, y, half) in enumerate(layout(1)["pillars"]):
        zone.box(x - half, x + half, y - half, y + half, 1.0, 9.4, 0, tint=1.1, skip="bt")
        w = half + 0.2
        zone.box(x - w, x + w, y - w, y + w, 0, 1.0, 1, tint=0.9)
        for side in ((0, -1), (0, 1), (-1, 0), (1, 0)):  # franja blanca y capitel en hongo
            n, t = np.array(side, float), np.array([-side[1], side[0]], float)
            at = lambda u, z, d: (x + t[0] * u + n[0] * d, y + t[1] * u + n[1] * d, z)
            b, top = half - 0.075, half + 2.3
            zone.quad([at(-b, 2.7, half + 0.02), at(b, 2.7, half + 0.02), at(b, 5.7, half + 0.02),
                       at(-b, 5.7, half + 0.02)], 57, 1.1, (*n, 0))
            zone.part = "ceiling"
            zone.quad([at(-half, 9.4, half), at(half, 9.4, half), at(top, TOP - 0.5, top),
                       at(-top, TOP - 0.5, top)], 1, 1.2, (*n, -1))
            zone.quad([at(-top, TOP - 0.5, top), at(top, TOP - 0.5, top), at(top, TOP, top),
                       at(-top, TOP, top)], 1, 1.3, (*n, 0))
            zone.part = "base"
        for side in (-1, 1):
            number(zone, (x, y + side * (half + 0.03), 4.2), (-side, 0, 0), (0, side, 0),
                   f"{index + 1:02d}", 1.9, tint=(0.42, 0.46, 0.50))


def cell_wall(zone, start, end, out, floors, lit=(), pitch=6.0):
    """Celdas en pisos sobre un muro, con pilastras cada dos y una cornisa por piso."""
    a, b, out = np.array([*start, 0.0]), np.array([*end, 0.0]), np.array([*out, 0.0])
    along = (b - a) / np.linalg.norm(b - a)
    count = int(np.linalg.norm(b - a) // pitch)
    for level, z in enumerate(floors):
        for index in range(count):
            middle = a + along * pitch * (index + 0.5) + out * 0.04
            low, high = np.array([0, 0, z + 0.1]), np.array([0, 0, z + 3.1])
            on = (level, index) in lit
            zone.quad([middle - along * 2.0 + low, middle + along * 2.0 + low,
                       middle + along * 2.0 + high, middle - along * 2.0 + high],
                      49 if on else 48, 1.0, out, fit=True)
        zone.frieze(*a[:2], *b[:2], z + 3.4, 0.7, out, tile=10, tint=1.0, depth=0.2)
    top = floors[-1] + 3.4
    for index in range(0, count + 1, 2):
        c = a + along * pitch * index
        for p, q, face in ((c - along * 0.6, c + along * 0.6, out),):
            low, high = np.array([0, 0, floors[0]]), np.array([0, 0, top])
            d = out * 0.18
            zone.quad([p + d + low, q + d + low, q + d + high, p + d + high], 18, 1.05, face)
            zone.quad([p + low, p + d + low, p + d + high, p + high], 18, 0.8, -along)
            zone.quad([q + low, q + d + low, q + d + high, q + high], 18, 0.8, along)


def ledge_cells(zone):
    """Calabozos en el canto de las pasarelas: 3 m de alto, a ras."""
    for side in (-1, 1):
        for y in range(45, 200, 12):
            if abs(y - 110) < 10 or 68 < y < 88:  # rampas laterales; puertas de los patios
                continue
            x = side * (96 - 0.04)
            zone.quad([(x, y - 1.8, 0.1), (x, y + 1.8, 0.1), (x, y + 1.8, 2.7), (x, y - 1.8, 2.7)],
                      48, 1.0, (-side, 0, 0), fit=True)


def ceiling(zone):
    """Vigas sobre las filas de pilares y claraboyas sobre las calles."""
    zone.part = "ceiling"
    for y in (20, 34, 48, 62, 76, 90, 138, 152, 166, 180, 194):
        zone.box(-HALF, HALF, y - 0.7, y + 0.7, TOP - 1.4, TOP, 1, tint=0.75, skip="tew")
        zone.quad([(-HALF, y - 0.7, TOP - 1.4), (HALF, y - 0.7, TOP - 1.4),
                   (HALF, y + 0.7, TOP - 1.4), (-HALF, y + 0.7, TOP - 1.4)], 7, 0.6, (0, 0, -1))
    # Tubos en cada calle, todos iguales: aquí la luz es pareja y no dice qué hora es.
    for x in range(-84, 85, 28):
        for y in (13, 27, 55, 83, 103, 131, 159, 187, 207):
            zone.lamp(x - 4, x + 4, y - 0.8, y + 0.8, TOP - 0.05, 12, 520, COLD)
    for x in (-8, 8):  # sobre la tarima, donde se cuenta, un poco más
        zone.lamp(x - 4, x + 4, 113, 115, TOP - 0.05, 12, 900, COLD)
    for x in (-HALF + 2.2, HALF - 2.2):  # ductos a lo largo de los muros
        tube(zone, (x, 1, TOP - 1.9), (x, SIZE - 1, TOP - 1.9), 0.42, 1, 1.3, 10, 14.0)
    zone.part = "base"


def counter(zone):
    """Panel de conteo colgado sobre la tarima, todo por encima de 9 m. Las cifras las pone y
    las cambia el juego (`DomainLife`)."""
    zone.box(-7, 7, 112.9, 115.1, 9.3, 11.6, 7, tint=0.7, skip="")
    for side in (-1, 1):
        zone.area(0, 114 + side * 2.0, 10.3, 9, 1.4, 900, WARM, direction=(0, side, -0.7))
        for x in (-5, 5):
            zone.box(x - 0.15, x + 0.15, 113.85, 114.15, 11.6, TOP, 7, tint=0.6, skip="bt")
    # Tarima: cada canto lleva una franja clara para que el borde se lea desde abajo.
    for side in (-1, 1):
        zone.quad([(-20, 114 + side * 20.03, LEDGE - 0.35), (20, 114 + side * 20.03, LEDGE - 0.35),
                   (20, 114 + side * 20.03, LEDGE), (-20, 114 + side * 20.03, LEDGE)], 1, 2.0,
                  (0, side, 0))


def way_out(zone):
    """Salida al hub: portada de huaca con neón verde, la única luz verde de la sala."""
    zone.stepped_gate(0, 0.02, (0, 1), 8, GATE_TOP, steps=4, step=1.3, depth=0.25)
    zone.quad([(-3.6, 0.3, 5.5), (3.6, 0.3, 5.5), (3.6, 0.3, 6.0), (-3.6, 0.3, 6.0)], 11, 1.0,
              (0, 1, 0), uv=[(0, 0.68), (6, 0.68), (6, 0.32), (0, 0.32)])
    zone.area(0, 1.0, 5.6, 7, 0.6, 900, GREEN, direction=(0, 0.7, -1))


def build():
    lines = [[x - 0.12, x + 0.12, 12, 85, 57, 0.95] for x in (-4, 4)]
    lanes = [[x - 3, x + 3, 28, 82, 34, 0.95] for x in range(-70, 71, 28)]
    zone = shell(1, floor=(3, 0.9), patches=[*lanes, *lines, [-20, 20, 144, 144.3, 57, 0.95],
                                             [-20, 20, 149.7, 150, 57, 0.95]],
                 wall=(35, 1.0), block=(0, 0.95), low=(1, 1.2), ledge=(0, 1.0),
                 ledge_top=(6, 0.75), deck=(1, 1.0), skip_pillars=True)
    pillars(zone)
    # Encendidas en grupo: un bloque despierto en el muro oeste y otro al fondo.
    cell_wall(zone, (-HALF, 24), (-HALF, SIZE), (1, 0), (LEDGE, LEDGE + 4.2),
              {(0, 6), (0, 7), (1, 7), (0, 22)})
    cell_wall(zone, (HALF, 24), (HALF, SIZE), (-1, 0), (LEDGE, LEDGE + 4.2),
              {(1, 15), (0, 16), (1, 16)})
    cell_wall(zone, (-HALF, SIZE), (HALF, SIZE), (0, -1), (LEDGE, LEDGE + 4.2), {(0, 9), (0, 28)})
    cell_wall(zone, (-HALF, 0), (-12, 0), (0, 1), (0, 4.2))
    cell_wall(zone, (12, 0), (HALF, 0), (0, 1), (0, 4.2))
    for x, y, out in ((-HALF, 66, 1), (HALF, 120, -1)):
        zone.area(x + out * 0.8, y, 5.5, 10, 3, 700, WARM, direction=(out, 0, -0.2))
    ledge_cells(zone)
    ceiling(zone)
    counter(zone)
    way_out(zone)
    exit_sign(zone)
    patio_doors(zone, 1)
    return zone


BAKE = {"size": 1280, "ambient": (0.27, 0.30, 0.32), "target": 0.52, "samples": 20}
