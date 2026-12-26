"""Conexión hub ↔ sala. Aquí te cuentan al pasar: pórticos cada 12 m que marcan la distancia.

Una sola malla para las cuatro. Local: x = lateral, y = metros desde el muro del hub.
"""
from fine import tube
from kit import LAYOUT, Zone

SPEC = LAYOUT["corridor"]
LENGTH, HALF, TOP = SPEC["length"], SPEC["width"] / 2, SPEC["height"]


def build():
    zone = Zone("corridor")
    zone.fine = True
    for k in range(7):  # por tramos: caben mejor en el mapa de luz
        y0, y1 = (1 + (LENGTH - 1) * (k + d) / 7 for d in (0, 1))
        zone.floor(-HALF, -2.4, y0, y1, 0, 3, 0.9)
        zone.floor(2.4, HALF, y0, y1, 0, 3, 0.9)
        zone.floor(-2.4, 2.4, y0, y1, 0, 53, 0.8)
        for side in (-1, 1):
            x = side * HALF
            for low, high, tile, tint, scale in ((0, 1.2, 18, 1.0, 2.4), (1.2, 4.0, 0, 0.95, 4.0),
                                                 (4.0, TOP, 10, 1.1, 1.0)):
                zone.quad([(x, y0, low), (x, y1, low), (x, y1, high), (x, y0, high)], tile, tint,
                          (-side, 0, 0), scale=scale)
            n = x - side * 0.05
            zone.quad([(n, y0, 1.22), (n, y1, 1.22), (n, y1, 1.42), (n, y0, 1.42)], 11, 0.8,
                      (-side, 0, 0), uv=[(0, 0.68), (6, 0.68), (6, 0.32), (0, 0.32)])
        zone.part = "ceiling"
        zone.quad([(-HALF, y0, TOP), (HALF, y0, TOP), (HALF, y1, TOP), (-HALF, y1, TOP)], 15, 0.9,
                  (0, 0, -1))
        zone.part = "base"
    for index in range(7):
        y = 6 + index * 12
        for side in (-1, 1):
            x = side * HALF
            for depth, wide in ((0.24, 0.8), (0.12, 1.4)):
                x0, x1 = sorted((x, x - side * depth))
                zone.box(x0, x1, y - wide / 2, y + wide / 2, 0, TOP, 18, tint=1.15,
                         skip="bt" + ("e" if side > 0 else "w"))
        zone.part = "ceiling"
        zone.box(-HALF, HALF, y - 0.4, y + 0.4, TOP - 0.24, TOP, 7, skip="tew", bottom=7)
        zone.lamp(-1.2, 1.2, y + 5.5, y + 6.3, TOP - 0.03, 12, 130, tint=0.9)
        zone.part = "base"
    for x, r in ((-3.4, 0.12), (-3.1, 0.07), (3.3, 0.16)):
        zone.part = "ceiling"
        tube(zone, (x, 1, TOP - 0.42), (x, LENGTH, TOP - 0.42), r, tint=1.3, sides=8, flange=12.0)
        zone.part = "base"
    return zone


BAKE = {"size": 512, "ambient": (0.18, 0.21, 0.25), "target": 0.6}
