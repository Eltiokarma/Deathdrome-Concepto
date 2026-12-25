"""Conexión hub ↔ sala. Aquí te cuentan al pasar: pórticos cada 12 m que marcan la distancia.

Una sola malla para las cuatro. Local: x = lateral, y = metros desde el muro del hub.
"""
from kit import LAYOUT, Zone

SPEC = LAYOUT["corridor"]
LENGTH, HALF, TOP = SPEC["length"], SPEC["width"] / 2, SPEC["height"]


def build():
    zone = Zone("corridor")
    zone.floor(-HALF, -2.4, 1, LENGTH, 0, 3, 0.8)
    zone.floor(2.4, HALF, 1, LENGTH, 0, 3, 0.8)
    zone.floor(-2.4, 2.4, 1, LENGTH, 0, 2, 0.95)
    for side in (-1, 1):
        x = side * HALF
        zone.quad([(x, 1, 0), (x, LENGTH, 0), (x, LENGTH, 1.2), (x, 1, 1.2)], 18, 1.0,
                  (-side, 0, 0), scale=2.4)
        zone.quad([(x, 1, 1.2), (x, LENGTH, 1.2), (x, LENGTH, 4.0), (x, 1, 4.0)], 0, 0.9,
                  (-side, 0, 0))
        zone.quad([(x, 1, 4.0), (x, LENGTH, 4.0), (x, LENGTH, TOP), (x, 1, TOP)], 10, 0.9,
                  (-side, 0, 0), scale=1.0)
        n = x - side * 0.03
        zone.quad([(n, 1, 1.25), (n, LENGTH, 1.25), (n, LENGTH, 1.4), (n, 1, 1.4)], 11, 0.75,
                  (-side, 0, 0), uv=[(0, 0.68), (40, 0.68), (40, 0.32), (0, 0.32)])
    zone.part = "ceiling"
    zone.quad([(-HALF, 1, TOP), (HALF, 1, TOP), (HALF, LENGTH, TOP), (-HALF, LENGTH, TOP)], 14,
              0.8, (0, 0, -1))
    zone.part = "base"
    for index in range(7):
        y = 6 + index * 12
        for side in (-1, 1):
            x = side * HALF
            for depth, wide in ((0.24, 0.8), (0.12, 1.4)):
                x0, x1 = sorted((x, x - side * depth))
                zone.box(x0, x1, y - wide / 2, y + wide / 2, 0, TOP, 18, tint=1.1,
                         skip="bt" + ("e" if side > 0 else "w"))
        zone.part = "ceiling"
        zone.box(-HALF, HALF, y - 0.4, y + 0.4, TOP - 0.24, TOP, 7, skip="tew", bottom=7)
        zone.lamp(-1.4, 1.4, y + 5.5, y + 6.5, TOP - 0.03, 12, 130, tint=0.8)
        zone.part = "base"
    return zone


BAKE = {"size": 512, "ambient": (0.18, 0.21, 0.25), "target": 0.6}
