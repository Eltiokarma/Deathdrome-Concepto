"""Hub (Área 0). Aquí esperan todos bajo una sola luz: la del óculo, sobre el portal.

El podio es lo más claro; cuatro avenidas de losa con filo verde llevan a las compuertas, y
cada compuerta es una portada escalonada de huaca. El resto queda en penumbra.
"""
import math

import numpy as np

from kit import LAYOUT, Zone

HUB = LAYOUT["hub"]
R, TOP, EYE = HUB["radius"], HUB["ceiling"], HUB["oculus"]
SIDES = 64
AXES = [(0, 1), (1, 0), (0, -1), (-1, 0)]


def polar(radius, index, z, sides=SIDES):
    angle = 2 * math.pi * index / sides
    return (math.sin(angle) * radius, math.cos(angle) * radius, z)


def planar(points, scale=4.0):
    return [(p[0] / scale, -p[1] / scale) for p in points]


def ring(zone, r0, r1, z, tile, tint, up=1, sides=SIDES, skip=lambda _i: False, scale=4.0):
    for i in range(sides):
        if skip(i):
            continue
        points = [polar(r0, i, z, sides), polar(r0, i + 1, z, sides), polar(r1, i + 1, z, sides),
                  polar(r1, i, z, sides)]
        zone.quad(points, tile, tint, (0, 0, up), uv=planar(points, scale))


def band(zone, radius, z0, z1, tile, tint, inward, sides=SIDES, scale=4.0, skip=lambda _i: False):
    """Cilindro facetado; la loseta corre alrededor."""
    step = 2 * radius * math.sin(math.pi / sides)
    for i in range(sides):
        if skip(i):
            continue
        a, b = polar(radius, i, z0, sides), polar(radius, i + 1, z0, sides)
        c, d = polar(radius, i + 1, z1, sides), polar(radius, i, z1, sides)
        middle = np.array(polar(1, i + 0.5, 0, sides))
        u = round(step / scale) or 1
        zone.quad([a, b, c, d], tile, tint, -middle if inward else middle,
                  uv=[(i * u, -z0 / scale), (i * u + u, -z0 / scale), (i * u + u, -z1 / scale),
                      (i * u, -z1 / scale)])


def build():
    zone = Zone("hub")
    podium, height = HUB["podium_radius"], HUB["podium_height"]
    foot, half = HUB["ramp_foot"], HUB["ramp_width"] / 2

    # Suelo: anillos que se oscurecen hacia el muro. Las avenidas van en la misma malla, por
    # sectores, para no encimar caras.
    ring(zone, 0.01, 16, 0, 18, 1.15)
    ring(zone, 16, 17, 0, 1, 1.7)
    ring(zone, 17, 36, 0, 3, 1.0)
    ring(zone, 36, 37, 0, 1, 1.5)
    ring(zone, 37, R + 1, 0, 3, 0.75)
    for ax, ay in AXES:
        across = np.array([ay, -ax, 0.0])
        along = np.array([ax, ay, 0.0])
        rise = np.array([0, 0, 0.015])
        for side in (-1, 1):  # filo verde de la avenida, a ras de suelo
            a = along * 17 + across * side * 3.7 + rise
            b = along * (R + 0.9) + across * side * 3.7 + rise
            w = across * side * 0.3
            zone.quad([a, b, b + w, a + w], 11, 0.8, (0, 0, 1), scale=0.32,
                      uv=[(0, 0.3), (12, 0.3), (12, 0.7), (0, 0.7)])
        for step in range(11):  # losas con chakana cada 4 m hacia la compuerta
            c = along * (20 + step * 3.8) + rise * 0.6
            e, f = along * 1.6, across * 1.6
            zone.quad([c - e - f, c - e + f, c + e + f, c + e - f], 17, 1.0, (0, 0, 1), fit=True)

    # Podio: tres hiladas de sillería y una corona clara.
    band(zone, podium, 0, height, 18, 1.4, False, scale=1.5)
    ring(zone, 0.01, podium, height, 17, 0.75, scale=2.5)
    for ax, ay in AXES:
        zone.ramp((ax * foot, ay * foot), (-ax, -ay), half * 2, foot - podium + 0.1, height,
                  side=18, tile=4, scale=4.0)

    # Muro con las cuatro bocas de 8 × 5 m.
    gate_half = LAYOUT["corridor"]["width"] / 2
    gate_top = LAYOUT["corridor"]["height"]
    quarter = SIDES // 4
    near = lambda i: i % quarter in (0, quarter - 1)
    band(zone, R, 0, TOP, 0, 0.95, True, skip=near)
    chord = np.array(polar(R, 1, 0))
    share = gate_half / chord[0]
    edge_y = R + (chord[1] - R) * share
    for ax, ay in AXES:
        across, along = np.array([ay, -ax, 0.0]), np.array([ax, ay, 0.0])
        for side in (-1, 1):
            a = across * side * gate_half + along * edge_y
            b = across * side * chord[0] + along * chord[1]
            zone.quad([a, b, b + (0, 0, TOP), a + (0, 0, TOP)], 0, 0.95, -along)
            c = across * side * gate_half + along * (R + 1)
            zone.quad([a, c, c + (0, 0, gate_top), a + (0, 0, gate_top)], 18, 1.0, -across * side)
            m = along * R
            zone.quad([m + (0, 0, gate_top), a + (0, 0, gate_top), a + (0, 0, TOP),
                       m + (0, 0, TOP)], 0, 0.95, -along)
        a, b = across * -gate_half + along * edge_y, across * gate_half + along * edge_y
        c, d = across * gate_half + along * (R + 1), across * -gate_half + along * (R + 1)
        zone.quad([p + (0, 0, gate_top) for p in (a, b, c, d)], 1, 0.6, (0, 0, -1))
        # Portada: las gradas caben entre el vano (5 m) y el techo (6 m), así que son bajas.
        zone.stepped_gate(ax * (edge_y - 0.02), ay * (edge_y - 0.02), (-ax, -ay), gate_half * 2,
                          gate_top, steps=3, step=0.32, depth=0.25)
        zone.quad([across * -3 + along * (edge_y - 0.3) + (0, 0, 5.25),
                   across * 3 + along * (edge_y - 0.3) + (0, 0, 5.25),
                   across * 3 + along * (edge_y - 0.3) + (0, 0, 5.65),
                   across * -3 + along * (edge_y - 0.3) + (0, 0, 5.65)], 11, 0.9, -along,
                  uv=[(0, 0.68), (6, 0.68), (6, 0.32), (0, 0.32)])
        zone.area(*(along * (edge_y - 1.2) + (0, 0, 5.4)), 6, 0.6, 160, (0.45, 1.0, 0.62),
                  direction=tuple(-along * 0.5 + np.array([0, 0, -1.0])))

    # Contrafuertes y greca alrededor del muro; entre ellos, celdas de espera.
    for i in range(SIDES):
        if near(i):
            continue
        a, b = np.array(polar(R, i, 0)), np.array(polar(R, i + 1, 0))
        inward = -np.array(polar(1, i + 0.5, 0))
        zone.frieze(*a[:2], *b[:2], 4.6, 1.0, inward, tint=1.1)
        if i % 2 == 0:
            m, t = (a + b) / 2, (b - a) / np.linalg.norm(b - a)
            p = m + inward * 0.04
            lit = i in (6, 28, 42)
            zone.quad([p - t * 1.7, p + t * 1.7, p + t * 1.7 + (0, 0, 3.4),
                       p - t * 1.7 + (0, 0, 3.4)], 9 if lit else 8, 1.0, inward, fit=True)
            if lit:
                zone.area(*(m + inward * 0.6 + (0, 0, 1.8)), 2.5, 2.5, 90, (1.0, 0.62, 0.28),
                          direction=tuple(inward))
        else:
            m, t = (a + b) / 2, (b - a) / np.linalg.norm(b - a)
            for w, depth, top in ((0.9, 0.24, 4.6),):
                p, q = m - t * w, m + t * w
                d = inward * depth
                z = np.array([0, 0, top])
                zone.quad([p + d, q + d, q + d + z, p + d + z], 18, 1.1, inward)
                zone.quad([p, p + d, p + d + z, p + z], 18, 0.8, -t)
                zone.quad([q, q + d, q + d + z, q + z], 18, 0.8, t)

    # Techo: nervios radiales y tres anillos escalonados que bajan hacia el óculo.
    zone.part = "ceiling"
    ring(zone, EYE, R + 1, TOP, 15, 0.8, up=-1)
    band(zone, EYE, TOP, TOP + 0.5, 1, 1.6, True)
    for index, (radius, drop) in enumerate(((8.0, 0.18), (10.0, 0.12), (12.0, 0.06))):
        inner = EYE if index == 0 else (8.0, 10.0)[index - 1]
        ring(zone, inner, radius, TOP - drop, 18, 1.3 - index * 0.2, up=-1)
        band(zone, radius, TOP - drop, TOP, 1, 1.2, False)
    for i in range(16):
        if i % 4 == 0:
            continue
        angle = 2 * math.pi * i / 16
        along = np.array([math.sin(angle), math.cos(angle), 0])
        across = np.array([along[1], -along[0], 0])
        a, b = along * 12, along * (R - 0.2)
        w, low, high = across * 0.5, np.array([0, 0, TOP - 0.45]), np.array([0, 0, TOP])
        zone.quad([a - w + low, a + w + low, b + w + low, b - w + low], 7, 0.9, (0, 0, -1))
        for side in (-1, 1):
            zone.quad([a + w * side + low, b + w * side + low, b + w * side + high,
                       a + w * side + high], 7, 0.7, across * side)
        lamp = along * 38
        e, f = along * 2.2, across * 0.42
        z = np.array([0, 0, TOP - 0.47])
        zone.quad([lamp - e - f + z, lamp + e - f + z, lamp + e + f + z, lamp - e + f + z], 12,
                  0.55, (0, 0, -1), scale=1.4)
        zone.point(*(lamp + (0, 0, TOP - 0.9)), 190, (0.80, 0.90, 1.0), 0.6)
    zone.part = "base"

    # La luz que manda: el cielo por el óculo, sobre el podio.
    zone.area(0, 0, TOP + 3.0, 9, 9, 5200, (0.88, 0.94, 1.0), spread=75)
    zone.point(0, 0, 4.6, 500, (0.80, 0.90, 1.0), 1.5)
    return zone


BAKE = {"size": 2048, "ambient": (0.20, 0.23, 0.28), "target": 0.45}
