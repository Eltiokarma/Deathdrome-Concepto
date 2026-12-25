"""Lo que toda sala comparte: la planta de `layout.json` vestida con losetas.

Cada sala llama a `shell(...)` y encima pone lo suyo. Las piezas que chocan salen siempre de
aquí, con las cotas del nivel, para que el dibujo y la colisión no se separen.
"""
import numpy as np

from kit import LAYOUT, Zone

ROOM = LAYOUT["room"]
HALF, SIZE = ROOM["half"], ROOM["half"] * 2
TOP, LEDGE, DECK = ROOM["ceiling"], ROOM["ledge"], ROOM["deck"]
GATE_HALF, GATE_TOP = LAYOUT["corridor"]["width"] / 2, LAYOUT["corridor"]["height"]


def layout(room):
    return LAYOUT["rooms"][str(room)]


def floor_patches(zone, bounds, tile, tint, patches, z=0.0):
    """Suelo sin caras encimadas: corta `bounds` por los bordes de los parches
    [x0, x1, y0, y1, loseta, tinte]; el último manda."""
    x0, x1, y0, y1 = bounds
    xs = sorted({x0, x1} | {min(max(p[i], x0), x1) for p in patches for i in (0, 1)})
    ys = sorted({y0, y1} | {min(max(p[i], y0), y1) for p in patches for i in (2, 3)})
    for bottom, top in zip(ys, ys[1:]):
        run = None  # une celdas vecinas iguales de la fila
        for left, right in list(zip(xs, xs[1:])) + [(None, None)]:
            look = None
            if left is not None:
                look = (tile, tint)
                for p in patches:
                    if p[0] <= left and right <= p[1] and p[2] <= bottom and top <= p[3]:
                        look = (p[4], p[5])
            if run and run[2] != look:
                zone.floor(run[0], run[1], bottom, top, z, run[2][0], run[2][1])
                run = None
            if look:
                run = (run[0] if run else left, right, look)


def shell(room, floor=(3, 0.9), patches=(), wall=(0, 1.0), pillar=(0, 1.0), block=(7, 1.0),
          low=(7, 1.0), ledge=(1, 1.0), ledge_top=(6, 0.8), deck=(7, 1.0), slab=(7, 1.0),
          ceiling=(15, 1.0), ramp_side=(1, 0.9), skip_pillars=False):
    """Planta completa. Cada acabado es (loseta, tinte). `ceiling=None` deja la sala a cielo
    abierto (la colisión del techo sigue ahí). `skip_pillars` deja los pilares a la sala."""
    data = layout(room)
    zone = Zone(f"room{room}")
    floor_patches(zone, (-HALF, HALF, 0, SIZE), floor[0], floor[1], patches)
    walls(zone, *wall)
    for index, item in enumerate(data["blocks"]):
        x0, x1, y0, y1, height = item
        look = low if height > 0 else block
        zone.box(x0, x1, y0, y1, 0, height or TOP, look[0], tint=look[1],
                 skip="b" if height > 0 else "bt")
    for x0, x1, y0, y1 in data["ledges"]:
        zone.box(x0, x1, y0, y1, 0, LEDGE, ledge[0], ledge_top[0], ledge[1], ledge_top[1])
    for x0, x1, y0, y1 in data.get("decks", []):
        zone.box(x0, x1, y0, y1, LEDGE, DECK, deck[0], ledge_top[0], deck[1], ledge_top[1],
                 skip="")
    for x0, x1, y0, y1, height in data.get("slabs", []):
        zone.box(x0, x1, y0, y1, height - ROOM["slab"], height, slab[0], ledge_top[0], slab[1],
                 ledge_top[1], skip="", scale=2.0)
    for item in data["ramps"]:
        zone.ramp(item[:2], item[2], item[3], ROOM["ramp_run"], LEDGE,
                  item[4] if len(item) > 4 else 0.0, side=ramp_side[0], tint=1.0)
    for item in data.get("kickers", []):
        zone.ramp(item[:2], item[2], item[3], ROOM["kicker_run"], ROOM["kicker_rise"], tile=5,
                  side=1, scale=ROOM["kicker_run"])
        back = np.array(item[:2]) + np.array(item[2]) * ROOM["kicker_run"]
        across = np.array([-item[2][1], item[2][0]]) * item[3] / 2
        a, b = back - across, back + across
        z = ROOM["kicker_rise"]
        zone.quad([(*a, 0), (*b, 0), (*b, z), (*a, z)], 1, 0.8, (*item[2], 0))
    if not skip_pillars:
        for x, y, half in data["pillars"]:
            zone.box(x - half, x + half, y - half, y + half, 0, TOP, pillar[0], tint=pillar[1],
                     skip="bt")
    if ceiling:
        zone.part = "ceiling"
        zone.quad([(-HALF, 0, TOP), (HALF, 0, TOP), (HALF, SIZE, TOP), (-HALF, SIZE, TOP)],
                  ceiling[0], ceiling[1], (0, 0, -1))
        zone.part = "base"
    return zone


def walls(zone, tile, tint):
    """Los cuatro muros por dentro, con el vano de 8 × 5 m de la entrada."""
    zone.quad([(HALF, SIZE, 0), (-HALF, SIZE, 0), (-HALF, SIZE, TOP), (HALF, SIZE, TOP)], tile,
              tint, (0, -1, 0))
    for side in (-1, 1):
        zone.quad([(side * HALF, 0, 0), (side * HALF, SIZE, 0), (side * HALF, SIZE, TOP),
                   (side * HALF, 0, TOP)], tile, tint, (-side, 0, 0))
        zone.quad([(side * GATE_HALF, 0, 0), (side * HALF, 0, 0), (side * HALF, 0, TOP),
                   (side * GATE_HALF, 0, TOP)], tile, tint, (0, 1, 0))
    zone.quad([(-GATE_HALF, 0, GATE_TOP), (GATE_HALF, 0, GATE_TOP), (GATE_HALF, 0, TOP),
               (-GATE_HALF, 0, TOP)], tile, tint, (0, 1, 0))
    # Grueso del muro en el vano.
    for side in (-1, 1):
        zone.quad([(side * GATE_HALF, -1, 0), (side * GATE_HALF, 0, 0),
                   (side * GATE_HALF, 0, GATE_TOP), (side * GATE_HALF, -1, GATE_TOP)], tile, tint,
                  (-side, 0, 0))
    zone.quad([(-GATE_HALF, -1, GATE_TOP), (GATE_HALF, -1, GATE_TOP), (GATE_HALF, 0, GATE_TOP),
               (-GATE_HALF, 0, GATE_TOP)], tile, tint, (0, 0, -1))
    zone.floor(-GATE_HALF, GATE_HALF, -1, 0, 0, 3)


def exit_sign(zone, energy=700):
    """El deflector tapa la compuerta: un neón verde en su cara de sala dice «por aquí se
    sale». Verde en neón es la salida al hub en las cuatro salas."""
    for x in (-5, 5):
        zone.quad([(x - 3, 10.04, 5.6), (x + 3, 10.04, 5.6), (x + 3, 10.04, 6.1),
                   (x - 3, 10.04, 6.1)], 11, 1.0, (0, 1, 0),
                  uv=[(0, 0.68), (5, 0.68), (5, 0.32), (0, 0.32)])
    zone.area(0, 11.5, 5.9, 14, 0.6, energy, (0.45, 1.0, 0.62), direction=(0, 0.4, -1))
