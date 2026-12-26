"""Hub (Área 0). Aquí esperan todos bajo una sola luz: la del óculo, sobre el portal.

Una rueda de basalto pulido: el rayo cae en el centro claro y cuatro calles de caliza con filo
de bronce llevan a las compuertas. El techo sube en gradas hasta el ojo, como una huaca vista
por dentro; la colisión del techo sigue en 6 m. El resto queda en penumbra.
"""
import math

import numpy as np

from fine import UP, beam, bracket_lamp, round_drum
from kit import LAYOUT, Zone

HUB = LAYOUT["hub"]
R, TOP, EYE = HUB["radius"], HUB["ceiling"], HUB["oculus"]
SIDES = 64
AXES = [(0, 1), (1, 0), (0, -1), (-1, 0)]  # salas 1 a 4
BASALT, LIME, COFFER, ASHLAR, CELLS, LED, BRONZE = 2, 53, 54, 18, 48, 33, 27
# Gradas de la cúpula: hasta qué radio baja cada una y a qué altura queda su cara de abajo.
DOME = [(53.0, 6.6), (45.0, 8.4), (37.0, 10.4), (29.0, 12.4), (21.0, 14.4), (13.0, 16.2),
        (EYE, 17.8)]


def polar(radius, index, z, sides=SIDES):
    angle = 2 * math.pi * index / sides
    return (math.sin(angle) * radius, math.cos(angle) * radius, z)


def ring(zone, r0, r1, z, tile, tint, up=1, sides=SIDES, scale=4.0):
    for i in range(sides):
        points = [polar(r0, i, z, sides), polar(r0, i + 1, z, sides), polar(r1, i + 1, z, sides),
                  polar(r1, i, z, sides)]
        if r0 < 0.1:
            points = points[1:]
        zone.quad(points, tile, tint, (0, 0, up), uv=[(p[0] / scale, -p[1] / scale)
                                                      for p in points])


def band(zone, radius, z0, z1, tile, tint, inward, sides=SIDES, scale=4.0, skip=lambda _i: False):
    """Cilindro liso; la loseta corre alrededor."""
    u = round(2 * radius * math.sin(math.pi / sides) / scale * 4) / 4 or 0.25
    way = -1 if inward else 1
    for i in range(sides):
        if skip(i):
            continue
        a, b = polar(radius, i, z0, sides), polar(radius, i + 1, z0, sides)
        c, d = polar(radius, i + 1, z1, sides), polar(radius, i, z1, sides)
        rim = [np.array(polar(way, i + k, 0, sides)) for k in (0, 1, 1, 0)]
        zone.quad([a, b, c, d], tile, tint, rim[0] + rim[1], smooth=rim,
                  uv=[(i * u, -z0 / scale), (i * u + u, -z0 / scale), (i * u + u, -z1 / scale),
                      (i * u, -z1 / scale)])


def floor(zone):
    """Centro claro, corona de bronce y rueda oscura; las calles son los rayos."""
    ring(zone, 0.01, 15.4, 0, LIME, 1.0)
    ring(zone, 15.4, 16, 0, BRONZE, 1.0)
    ring(zone, 16, 35.6, 0, BASALT, 1.15)
    ring(zone, 35.6, 36, 0, BRONZE, 1.0)
    ring(zone, 36, R + 1, 0, BASALT, 1.0)
    for index, (ax, ay) in enumerate(AXES):
        across, along = np.array([ay, -ax, 0.0]), np.array([ax, ay, 0.0])
        a, b = along * 16.05 + UP * 0.012, along * (R + 0.95) + UP * 0.012
        for low, high, tile, tint in ((-2.6, 2.6, LIME, 0.85), (-3.0, -2.6, BRONZE, 1.0),
                                      (2.6, 3.0, BRONZE, 1.0)):
            p, q = across * low, across * high
            zone.quad([a + p, a + q, b + q, b + p], tile, tint, UP)
        for step in range(5):  # chakanas embutidas cada 8 m
            c = along * (21 + step * 8.6) + UP * 0.024
            e, f = along * 1.7, across * 1.7
            zone.quad([c - e - f, c - e + f, c + e + f, c + e - f], 17, 1.0, UP, fit=True)


def podium(zone):
    radius, height = HUB["podium_radius"], HUB["podium_height"]
    band(zone, radius, 0, height - 0.22, ASHLAR, 1.35, False, scale=2.0)
    band(zone, radius + 0.1, height - 0.22, height, BRONZE, 1.0, False)
    ring(zone, 3.6, radius + 0.1, height, LIME, 1.05)
    ring(zone, 3.3, 3.6, height, BRONZE, 1.0)
    ring(zone, 0.01, 3.3, height, BASALT, 1.2, scale=2.5)
    foot, half = HUB["ramp_foot"], HUB["ramp_width"] / 2
    for ax, ay in AXES:
        zone.ramp((ax * foot, ay * foot), (-ax, -ay), half * 2, foot - radius + 0.1, height,
                  side=ASHLAR, tile=4)


def near(i):
    return i % (SIDES // 4) in (0, SIDES // 4 - 1)


def gates(zone):
    """Las cuatro bocas de 8 × 5 m, con su portada y el número de la sala a la que dan."""
    half, top = LAYOUT["corridor"]["width"] / 2, LAYOUT["corridor"]["height"]
    wall = DOME[0][1]
    chord = np.array(polar(R, 1, 0))
    edge = R + (chord[1] - R) * half / chord[0]
    for index, (ax, ay) in enumerate(AXES):
        across, along = np.array([ay, -ax, 0.0]), np.array([ax, ay, 0.0])
        for side in (-1, 1):
            a = across * side * half + along * edge
            b = across * side * chord[0] + along * chord[1]
            zone.quad([a, b, b + UP * wall, a + UP * wall], ASHLAR, 1.0, -along)
            c = across * side * half + along * (R + 1)
            zone.quad([a, c, c + UP * top, a + UP * top], ASHLAR, 1.0, -across * side)
            m = along * R
            zone.quad([m + UP * top, a + UP * top, a + UP * wall, m + UP * wall], ASHLAR, 1.0,
                      -along)
        a, b = across * -half + along * edge, across * half + along * edge
        c, d = across * half + along * (R + 1), across * -half + along * (R + 1)
        zone.quad([p + UP * top for p in (a, b, c, d)], 1, 0.6, (0, 0, -1))
        zone.stepped_gate(ax * (edge - 0.02), ay * (edge - 0.02), (-ax, -ay), half * 2, top,
                          steps=3, step=0.5, depth=0.25, tile=LIME, tint=1.1)
        # Número encendido: la misma señal que sobre las puertas de los patios.
        number, n = index + 1, -along
        right = np.cross(UP, n)
        at = along * (edge - 0.34) + UP * 5.82
        u0, v0 = number % 4 / 4 + 0.02, number // 4 / 4 + 0.005
        r, u = right * 0.62, UP * 0.72
        zone.quad([at - r - u, at + r - u, at + r + u, at - r + u], LED, 1.0, n,
                  uv=[(u0, v0 + 0.24), (u0 + 0.21, v0 + 0.24), (u0 + 0.21, v0), (u0, v0)])
        zone.area(*(along * (edge - 1.4) + UP * 5.2), *((0.8, 6) if ax else (6, 0.8)), 420,
                  (1.0, 0.72, 0.42), tuple(n * 0.5 - UP))


def wall(zone):
    """Sillería con pilastras; entre ellas, celdas de espera. Tres siguen despiertas."""
    top = DOME[0][1]
    band(zone, R, 0, top, ASHLAR, 0.95, True, skip=near)
    for i in range(SIDES):
        if near(i):
            continue
        a, b = np.array(polar(R, i, 0)), np.array(polar(R, i + 1, 0))
        inward = -np.array(polar(1, i + 0.5, 0))
        zone.frieze(*a[:2], *b[:2], 4.7, 1.0, inward, tint=1.15)
        zone.frieze(*a[:2], *b[:2], 0, 0.5, inward, tile=1, tint=0.8, depth=0.14)
        m, t = (a + b) / 2, (b - a) / np.linalg.norm(b - a)
        if i % 2 == 0:
            p = m + inward * 0.05
            lit = i in (6, 28, 42)
            zone.quad([p - t * 2.2 + UP * 0.5, p + t * 2.2 + UP * 0.5, p + t * 2.2 + UP * 4.0,
                       p - t * 2.2 + UP * 4.0], 49 if lit else CELLS, 1.0, inward, fit=True)
            if lit:
                zone.area(*(m + inward * 0.6 + UP * 1.9), 2.5, 2.5, 160, (1.0, 0.62, 0.28),
                          direction=tuple(inward))
            continue
        for w, depth, low, high in ((1.15, 0.24, 0, 0.9), (0.8, 0.2, 0.9, 4.7)):
            p, q, d = m - t * w, m + t * w, inward * depth
            z0, z1 = UP * low, UP * high
            zone.quad([p + d + z0, q + d + z0, q + d + z1, p + d + z1], LIME, 0.9, inward)
            zone.quad([p + z1, q + z1, q + d + z1, p + d + z1], LIME, 1.0, UP)
            for edge, way in ((p, -t), (q, t)):
                zone.quad([edge + z0, edge + d + z0, edge + d + z1, edge + z1], LIME, 0.75, way)
        if i % 4 == 1:
            bracket_lamp(zone, *(m + inward * 0.2)[:2], 3.5, tuple(inward[:2]), 210, 1.1)


def dome(zone):
    """Gradas al revés: cada una baja menos que la anterior y el ojo queda arriba."""
    zone.part = "ceiling"
    outer = R + 1
    for index, (inner, z) in enumerate(DOME):
        ring(zone, inner, outer, z, COFFER, 0.9, up=-1)
        rise = DOME[index + 1][1] if index + 1 < len(DOME) else z + 3.2
        last = index + 1 == len(DOME)
        band(zone, inner, z, rise, LIME if last else ASHLAR, 1.35 if last else 1.0, True)
        band(zone, inner - 0.12, z - 0.02, z + 0.4, BRONZE, 1.0, True)
        outer = inner
    for i in range(16):  # nervios: ocho pares que dejan libres las cuatro calles
        angle = 2 * math.pi * (i + 0.5) / 16
        along = np.array([math.sin(angle), math.cos(angle), 0])
        outer = R - 0.2
        for inner, z in DOME[:-1]:
            beam(zone, along * outer + UP * (z - 0.3), along * (inner - 0.35) + UP * (z - 0.3),
                 1.0, 0.62, ASHLAR, 1.1, ends=True, less=0.6)
            outer = inner
    round_drum(zone, 0, 0, EYE + 0.6, EYE + 0.6, 17.3, 17.8, BRONZE, 1.0, 48, inside=True)
    zone.part = "base"


def build():
    zone = Zone("hub")
    zone.fine = True
    floor(zone)
    podium(zone)
    wall(zone)
    gates(zone)
    dome(zone)
    # La luz que manda: el cielo por el óculo, un rayo que cae derecho sobre el podio.
    zone.spot(0, 0, 46, 260000, (0, 0, -1), 25, (0.86, 0.94, 1.0), 2.0)
    zone.area(0, 0, 20.5, 9, 9, 3000, (0.80, 0.90, 1.0), spread=130)
    for i in range(8):  # apenas un aire frío en la rueda, para que nadie se esconda en negro
        x, y, z = polar(38, i + 0.5, 6.4, 8)
        zone.point(x, y, z, 260, (0.55, 0.72, 1.0), 1.0)
    return zone


BAKE = {"size": 1024, "ambient": (0.13, 0.17, 0.23), "target": 0.42}
