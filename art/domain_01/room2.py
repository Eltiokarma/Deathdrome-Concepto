"""Sala 2 · Taller: aquí trabajan los presos en un telar que nunca se apaga.

El patio del anillo es el telar: los doce pilares son sus postes, y la urdimbre cruza por
encima de los 9 m. Es lo único cálido y claro. El techo en diente de sierra enseña los vidrios
a quien entra y la chapa a quien vuelve: mirar a oscuras es mirar hacia el hub.
"""
import math

import numpy as np

from fine import UP, pendant, tube

from shell import GATE_HALF, GATE_TOP, HALF, LEDGE, SIZE, TOP, layout, patio_doors, shell

MACHINE, BOBBINS, YARN, CLOTH, GLASS, FIRE, WHEEL, SHEET = range(40, 48)
SODIUM = (1.0, 0.70, 0.38)
MOON = (0.50, 0.82, 0.80)
EXIT = (0.25, 1.0, 0.48)
GREEN = [(0, 0.62), (4, 0.62), (4, 0.38), (0, 0.38)]  # solo el tubo de la loseta 11
# Dientes con vidrio en las naves laterales (lado, diente); los demás están cegados.
OPEN = {(-1, 1), (-1, 5), (-1, 6), (-1, 10), (1, 0), (1, 3), (1, 7), (1, 8)}
TOOTH, PEAK = 18.0, 17.0  # paso y altura del diente; el valle queda en el techo que choca
BONE, STEEL, MOSS, OCHRE = ((1.05, 1.02, 0.92), (0.52, 0.68, 0.80), (0.54, 0.68, 0.60),
                            (0.95, 0.74, 0.50))
IRON = (0.95, 1.15, 0.92)


def shaded(tint, k):
    return tuple(c * k for c in tint)


# --- Piezas ------------------------------------------------------------------------------
def panel(zone, center, out, width, z0, z1, depth, tile, tint=1.0, scale=4.0, fit=False,
          turn=False):
    """Placa plana a `depth` de una cara vertical. `turn` gira la loseta un cuarto."""
    n = np.array([out[0], out[1], 0.0])
    a = np.array([-n[1], n[0], 0.0]) * width / 2
    c = np.array([center[0], center[1], 0.0]) + n * depth
    low, high = np.array([0, 0, z0]), np.array([0, 0, z1])
    points = [c - a + low, c + a + low, c + a + high, c - a + high]
    if turn:
        points = points[1:] + points[:1]
    zone.quad(points, tile, tint, out=(*out, 0), scale=scale, fit=fit)


def slab(zone, center, out, width, z0, z1, depth, tile, tint=1.0, **look):
    """Placa con canto: la cara va a `depth` y los costados llegan al muro."""
    panel(zone, center, out, width, z0, z1, depth, tile, tint, **look)
    n, k = np.array([out[0], out[1], 0.0]), tint if isinstance(tint, tuple) else (tint,) * 3
    a = np.array([-n[1], n[0], 0.0]) * width / 2
    c = np.array([center[0], center[1], 0.0])
    low, high = np.array([0, 0, z0]), np.array([0, 0, z1])
    for side in (-1, 1):
        p = c + a * side
        zone.quad([p + low, p + n * depth + low, p + n * depth + high, p + high], 1,
                  shaded(k, 0.8), a * side)
    zone.quad([c - a + high, c + a + high, c + a + n * depth + high, c - a + n * depth + high],
              1, k, (0, 0, 1))
    if z0 > 0.1:
        zone.quad([c - a + low, c + a + low, c + a + n * depth + low, c - a + n * depth + low],
                  1, shaded(k, 0.6), (0, 0, -1))


def roller(zone, x0, x1, y, z, radius, tile, tint, scale=4.0, axis=0, sides=14):
    """Rodillo a lo largo de u (`axis` 0) o de d (1), sin tapas."""
    for i in range(sides):
        a, b = (2 * math.pi * (i + k) / sides for k in (0, 1))
        ring = [(math.cos(q) * radius, math.sin(q) * radius) for q in (a, b)]
        points = [(x0, y + ring[0][0], z + ring[0][1]), (x0, y + ring[1][0], z + ring[1][1]),
                  (x1, y + ring[1][0], z + ring[1][1]), (x1, y + ring[0][0], z + ring[0][1])]
        m = (a + b) / 2
        out = (0, math.cos(m), math.sin(m))
        if axis:
            points = [(q[1], q[0], q[2]) for q in points]
            out = (out[1], out[0], out[2])
        n = [(0, math.cos(w), math.sin(w)) for w in (a, b)]
        if axis:
            n = [(q[1], q[0], q[2]) for q in n]
        zone.quad(points, tile, tint, out, scale, smooth=[n[0], n[1], n[1], n[0]])


SIDES = [(0, -1), (0, 1), (-1, 0), (1, 0)]


def soft_square(zone, x, y, half, z0, z1, tile, tint, scale=4.0, turn=False, round_=0.45):
    """Cuerpo cuadrado de esquinas redondas. `turn` acuesta la loseta: la lana da vueltas."""
    rim = []
    for k in range(4):
        middle = math.pi / 2 * k
        for d in (-1, 0, 1):
            w = middle + math.pi / 4 * (1 + d)
            cx, cy = (math.copysign(half - round_, f(middle + math.pi / 4))
                      for f in (math.cos, math.sin))
            n = np.array([math.cos(w), math.sin(w), 0.0])
            rim.append((np.array([x + cx, y + cy, 0.0]) + n * round_, n))
    run = 0.0
    for (p, n), (q, m) in zip(rim, rim[1:] + rim[:1]):
        far = run + np.linalg.norm(q - p)
        flat = [(run, z0), (far, z0), (far, z1), (run, z1)]
        uv = [((b, a) if turn else (a, -b)) for a, b in flat]
        zone.quad([p + UP * z0, q + UP * z0, q + UP * z1, p + UP * z1], tile, tint, n + m,
                  uv=[(u / scale, v / scale) for u, v in uv], smooth=[n, m, m, n])
        run = far


def column(zone, x, y, half, bands, neck=0.6):
    """Cuerpo que llena su caja exacta hasta el techo. `bands` va de abajo arriba:
    (z0, z1, loseta, tinte, relieve, opciones de `panel`)."""
    for z0, z1, tile, tint, bump, look in bands:
        r = half + bump
        if look.get("fit"):
            for out in SIDES:
                panel(zone, (x, y), out, r * 2, z0, z1, r, tile, tint, **look)
        else:
            soft_square(zone, x, y, r, z0, z1, tile, tint, **look)
        if bump:
            zone.floor(x - r, x + r, y - r, y + r, z1, 1, tint)
            if z0 > 0:
                zone.quad([(x - r, y - r, z0), (x + r, y - r, z0), (x + r, y + r, z0),
                           (x - r, y + r, z0)], 1, 0.5, (0, 0, -1))
    zone.part = "ceiling"  # sobre el valle sigue un cuello que atraviesa la chapa
    r = half * neck
    zone.box(x - r, x + r, y - r, y + r, TOP, PEAK, 7, tint=0.7, skip="bt")
    zone.part = "base"


def spool(zone, x, y, half, wool, cuts=(1.0, 8.6)):
    """Bobina de pie: zócalo, lana en vueltas y pestaña arriba."""
    low, high = cuts
    column(zone, x, y, half, [
        (0, low, 7, IRON, 0.2, {"scale": 2.0}),
        (low, high, YARN, wool, 0, {"turn": True}),
        (high, high + 0.7, 7, IRON, 0.25, {"scale": 2.0}),
        (high + 0.7, TOP, 7, 0.75, 0, {})])


def loom_machine(zone, x, y, half, front, wool):
    """Telar mecánico: chapa abajo, urdimbre arriba y un volante en cada costado."""
    column(zone, x, y, half, [
        (0, 0.7, 1, 0.7, 0.22, {}),
        (0.7, 5.2, MACHINE, 1.15, 0, {"fit": True}),
        (5.2, 6.1, 10, IRON, 0.22, {"scale": 0.9}),
        (6.1, 10.2, YARN, wool, 0, {}),
        (10.2, TOP, 7, 0.9, 0.24, {"scale": 2.0})])
    for side in (-1, 1):
        out = (-front[1] * side, front[0] * side)
        zone.box(x + out[0] * (half + 0.1) - 0.35, x + out[0] * (half + 0.1) + 0.35,
                 y + out[1] * (half + 0.1) - 0.35, y + out[1] * (half + 0.1) + 0.35, 2.65, 3.35, 9,
                 skip="")  # cojinete: el volante lo pone y lo gira el juego


def rack_machine(zone, x, y, half):
    """Fileta: estante de bobinas por los cuatro lados."""
    column(zone, x, y, half, [
        (0, 0.7, 1, 0.7, 0.22, {}),
        (0.7, 6.7, BOBBINS, 1.25, 0, {"fit": True}),
        (6.7, 7.4, 7, IRON, 0.24, {"scale": 2.0}),
        (7.4, TOP, 7, 0.9, 0, {"scale": 3.0})])


def boiler(zone, x, y, half):
    """La caldera del fondo mueve todo el taller."""
    column(zone, x, y, half, [
        (0, 0.6, 18, 1.0, 0.24, {"scale": 2.4}),
        (0.6, 5.6, 7, IRON, 0, {"scale": 3.0}),
        (5.6, 6.5, 10, IRON, 0.24, {"scale": 0.9}),
        (6.5, TOP, 14, 1.1, 0, {"scale": 3.0})])
    slab(zone, (x, y - half), (0, -1), 5.2, 0.6, 5.0, 0.2, 18, 1.1, scale=2.4)
    panel(zone, (x, y - half), (0, -1), 4.4, 0.9, 4.6, 0.24, FIRE, 1.25, fit=True)
    for k in range(6):  # reja de la boca
        u = x - 1.9 + k * 0.76
        tube(zone, (u, y - half - 0.3, 0.9), (u, y - half - 0.3, 4.6), 0.07, sides=6)
    for z in (1.4, 4.1):
        tube(zone, (x - 2.2, y - half - 0.3, z), (x + 2.2, y - half - 0.3, z), 0.09, sides=6)
    for side in (-1, 1):
        panel(zone, (x + side * half, y), (side, 0), 2.6, 1.2, 3.6, 0.06, FIRE, 0.9, fit=True)
    zone.area(x, y - half - 0.5, 2.8, 4.2, 3.4, 2600, (1.0, 0.52, 0.2), direction=(0, -1, -0.1))


# --- Zonas -------------------------------------------------------------------------------
def roof(zone):
    """Diente de sierra: el vidrio mira a la entrada y la chapa al fondo."""
    zone.part = "ceiling"
    teeth = round(SIZE / TOOTH)
    for i in range(teeth):
        y0, y1 = i * TOOTH, (i + 1) * TOOTH
        loom = 72 <= y1 <= 162
        for side, (x0, x1) in ((-1, (-HALF, -60)), (0, (-60, 60)), (1, (60, HALF))):
            middle = side == 0
            lit = (middle and 2 <= i <= 9) or (side, i) in OPEN
            zone.quad([(x0, y0, TOP), (x1, y0, TOP), (x1, y1, PEAK), (x0, y1, PEAK)], SHEET,
                      1.0, (0, 0, -1))
            level = 0.7 if loom else 0.45
            zone.quad([(x0, y1, TOP), (x1, y1, TOP), (x1, y1, PEAK), (x0, y1, PEAK)],
                      GLASS if lit else SHEET, level if lit else 0.8, (0, -1, 0),
                      scale=(8.0, 5.0) if lit else 4.0)
            if not lit:
                continue
            width = x1 - x0
            zone.area((x0 + x1) / 2, y1 - 0.4, 14.4, width - 2, 4,
                      width * (16 if loom else 17), MOON, direction=(0, -0.75, -1))
        for side in (-1, 1):  # hastial de cada diente
            zone.quad([(side * HALF, y0, TOP), (side * HALF, y1, TOP), (side * HALF, y1, PEAK)],
                      0, 0.6, (-side, 0, 0))
        if i:  # viga canal en el valle
            zone.box(-HALF, HALF, y0 - 0.45, y0 + 0.45, 11.3, TOP - 0.02, 7, tint=0.75, skip="ewt",
                     scale=2.0, bottom=7)
            if not 76 < y0 < 142:  # flecha verde escalonada: solo la ve quien va al hub
                for width, z in ((12, 11.55), (7, 11.05), (2, 10.55)):
                    zone.quad([(-width / 2, y0 + 0.47, z), (width / 2, y0 + 0.47, z),
                               (width / 2, y0 + 0.47, z + 0.4), (-width / 2, y0 + 0.47, z + 0.4)],
                              11, 1.3, (0, 1, 0), uv=GREEN)
    zone.part = "base"


def loom(zone):
    """El telar: rodillos, lizos y urdimbre entre los pilares del patio."""
    zone.part = "ceiling"
    for side in (-1, 1):  # largueros
        zone.box(side * 32 - 0.9, side * 32 + 0.9, 80, 140, 9.2, 10.5, 7, tint=IRON, skip="ns",
                 scale=2.0)
    spans = ((-30, -18), (-14, 14), (18, 30))
    for x0, x1 in spans:
        roller(zone, x0, x1, 80, 10.5, 1.25, YARN, BONE)
        roller(zone, x0, x1, 140, 10.3, 1.25, CLOTH, 1.2, 2.0)
    for i in range(15):  # urdimbre en dos capas que se cruzan en los lizos
        x = -28 + i * 4
        z = 11.6 if i % 2 else 9.5
        wool = (BONE, OCHRE, BONE, STEEL)[i % 4]
        for y0, z0, y1, z1 in ((81, 10.6, 102, z), (102, z, 122, 11.8)):
            zone.quad([(x - 1.2, y0, z0), (x + 1.2, y0, z0), (x + 1.2, y1, z1),
                       (x - 1.2, y1, z1)], YARN, wool, (0, 0, -1), scale=2.4)
    for y in (99, 102, 105):  # lizos
        for z in (9.15, 11.7):
            zone.box(-31, 31, y - 0.15, y + 0.15, z, z + 0.3, 7, tint=1.3, skip="ew", scale=1.0)
    # La tela baja hacia el fondo: su cara de abajo mira a quien entra.
    zone.quad([(-30, 122, 11.8), (30, 122, 11.8), (30, 139, 9.2), (-30, 139, 9.2)], CLOTH, 1.3,
              (0, -1, -1), scale=6.0)
    for x in (-20, 0, 20):
        for y in (90, 114):
            zone.lamp(x - 2.5, x + 2.5, y - 0.8, y + 0.8, 9.1, 13, 7000, SODIUM, spread=150)
    for x in (-24, 24):  # frente del telar: la cara que ve quien entra
        zone.lamp(x - 4, x + 4, 67.4, 68.6, 9.1, 13, 6500, SODIUM, spread=170)
    zone.part = "base"
    zone.area(0, 112, 8.6, 50, 4, 3200, SODIUM, direction=(0, 0.75, 0.45))


def cranes(zone):
    """Puentes grúa en las naves laterales, cada uno parado donde lo dejaron."""
    zone.part = "ceiling"
    for side in (-1, 1):
        for x in (side * 107.4, side * 63):
            zone.box(x - 0.35, x + 0.35, 0, SIZE, 9.9, 10.5, 7, tint=0.9, skip="ns", scale=2.0)
        for y in range(18, 216, 36):  # cuelgues del carril interior
            zone.box(side * 63 - 0.2, side * 63 + 0.2, y - 0.2, y + 0.2, 10.5, 11.4, 1,
                     tint=0.8, skip="bt")
        roller(zone, 0, SIZE, side * 84, 9.7, 0.22, 7, 1.4, 2.0, axis=1, sides=6)
    green = (1.1, 1.6, 1.4)
    for side, y, trolley in ((-1, 66, 92), (1, 62, 76), (1, 150, 94)):
        x0, x1 = sorted((side * 107, side * 62.5))
        for shift in (-1.6, 1.6):
            zone.box(x0, x1, y + shift - 0.4, y + shift + 0.4, 10.5, 11.25, 7, tint=green,
                     skip="", scale=1.5)
        x = side * trolley
        zone.box(x - 1.6, x + 1.6, y - 2.2, y + 2.2, 10.0, 11.28, 14, tint=1.3, skip="t",
                 scale=2.0)
        zone.box(x - 0.45, x + 0.45, y - 0.45, y + 0.45, 9.1, 10.0, 7, tint=green, skip="t",
                 scale=1.0)
        zone.lamp(x - 1.2, x + 1.2, y + 2.4, y + 3.4, 9.9, 12, 1500, tint=0.8)
    zone.part = "base"


def walls(zone):
    """Pilastras en cada valle y, entre ellas, grupos: estantes al oeste, máquinas al este."""
    for i in range(1, 12):
        y = i * TOOTH
        for side in (-1, 1):
            slab(zone, (side * HALF, y), (-side, 0), 1.6, 0, 9.4, 0.25, 1, 1.25)
    for i in range(1, 12):
        x = -HALF + i * TOOTH
        if abs(x) > 26:
            slab(zone, (x, SIZE), (0, -1), 1.6, 0, 9.4, 0.25, 1, 1.25)
            slab(zone, (x, 0), (0, 1), 1.6, 0, 9.4, 0.25, 1, 1.25)
    for y in (63, 81, 99, 171):  # estantes de bobinas
        slab(zone, (-HALF, y), (1, 0), 15, 0.6, 6.6, 0.2, BOBBINS, 1.15, scale=3.0)
    for y in (45, 117, 135, 153):
        slab(zone, (HALF, y), (-1, 0), 15, 0.6, 5.6, 0.2, MACHINE, 1.0, scale=5.0)
    for y in (27, 135, 189):
        panel(zone, (-HALF, y), (1, 0), 12, 5, 8, 0.05, 14, 1.0, scale=3.0)
    for y in (81, 189):
        panel(zone, (HALF, y), (-1, 0), 12, 5, 8, 0.05, 14, 1.0, scale=3.0)
    for x in (-81, 63, 81):
        slab(zone, (x, SIZE), (0, -1), 15, 0.6, 6.6, 0.2, BOBBINS, 1.0, scale=3.0)
    # La tela terminada, en el muro del fondo, detrás de la caldera.
    slab(zone, (0, SIZE), (0, -1), 48, 1.0, 11.0, 0.12, CLOTH, 1.25, scale=8.0)
    for x in (-14, 14):
        zone.area(x, SIZE - 5, 9.4, 14, 1, 380, SODIUM, direction=(0, 1, -0.6))


def catwalk(zone):
    """El anillo de los capataces: greca en el canto, filo claro y garitas de vidrio."""
    data = layout(2)
    top = LEDGE + 0.02
    for x0, x1, y0, y1 in data["ledges"]:
        for ax, ay, bx, by, out in ((x0, y0, x1, y0, (0, -1, 0)), (x1, y1, x0, y1, (0, 1, 0)),
                                    (x0, y1, x0, y0, (-1, 0, 0)), (x1, y0, x1, y1, (1, 0, 0))):
            touch = any(q != [x0, x1, y0, y1] and q[0] <= min(ax, bx) and max(ax, bx) <= q[1]
                        and q[2] <= min(ay, by) and max(ay, by) <= q[3] for q in data["ledges"])
            if not touch:
                zone.frieze(ax, ay, bx, by, 1.9, 0.9, out, tint=1.2, depth=0.12)
    for x0, x1, y0, y1 in ((-60, -6, 50, 50.4), (6, 48, 50, 50.4), (-60, -6, 169.6, 170),
                           (6, 48, 169.6, 170), (-48, -6, 61.6, 62), (6, 48, 61.6, 62),
                           (-48, -6, 158, 158.4), (6, 48, 158, 158.4), (-60, -59.6, 50.4, 158),
                           (59.6, 60, 62, 158), (-48.4, -48, 62, 104), (-48.4, -48, 116, 158),
                           (48, 48.4, 62, 104), (48, 48.4, 116, 158), (-48, 48, 104, 104.4),
                           (-48, 48, 115.6, 116)):
        zone.floor(x0, x1, y0, y1, top, 1, 1.45)
    for x0, x1, y0, y1 in data["decks"]:
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        for out in SIDES:
            if out == (0, 0) or (out[0] and out[0] == -np.sign(cx)):
                continue  # por ahí sube la rampa
            at = (cx + out[0] * 6, cy + out[1] * 6)
            panel(zone, at, out, 10.4, 4.0, 5.4, 0.06, GLASS, 1.5, scale=(5.2, 2.8))
            zone.area(at[0] + out[0] * 0.6, at[1] + out[1] * 0.6, 4.7, 9, 1.2, 70, MOON,
                      direction=(*out, -0.5))


def way_out(zone):
    """La salida: portada de huaca más ancha que el deflector y verde del penal."""
    zone.stepped_gate(0, 0.0, (0, 1), GATE_HALF * 2, GATE_TOP, steps=3, step=1.0, depth=0.25)
    for side in (-1, 1):  # gradas grandes, a los lados del deflector
        for index, (width, high) in enumerate(((5, 11.0), (5, 8.5), (5, 6.0))):
            x = side * (10.0 + index * 5)
            slab(zone, (x, 0), (0, 1), width, 0, high, 0.2, 18, 1.35, scale=3.0)
            panel(zone, (x, 0), (0, 1), width, high - 1.0, high - 0.4, 0.23, 11, 1.5,
                  scale=(1.0, 1.6))
        zone.area(side * 15, 1.6, 10, 14, 1, 900, EXIT, direction=(0, -0.5, -1))
    # Espalda del deflector: es lo que se ve desde el patio al volver.
    slab(zone, (0, 10), (0, 1), 17.4, 0, 11.4, 0.1, 18, 1.2, scale=3.0)
    for index in range(4):  # escalera de luz: baja hacia los dos costados, por donde se pasa
        x, z = index * 2.1, 9.6 - index * 2.2
        for side in (-1, 1):
            for x0, x1, z0, z1 in ((x, x + 2.1, z, z + 0.5), (x + 1.6, x + 2.1, z - 1.7, z)):
                flat = [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]
                zone.quad([(side * u, 10.14, v) for u, v in flat], 11, 1.3, (0, 1, 0),
                          uv=[(0, 0.6), (1, 0.6), (1, 0.4), (0, 0.4)])
    zone.area(0, 12.0, 10.8, 16, 0.6, 420, EXIT, direction=(0, -0.6, -1))
    for side in (-1, 1):  # filo verde del suelo, el mismo del hub
        zone.quad([(side * 5 - 0.15, 12, 0.02), (side * 5 + 0.15, 12, 0.02),
                   (side * 5 + 0.15, 62, 0.02), (side * 5 - 0.15, 62, 0.02)], 11, 0.8, (0, 0, 1),
                  uv=[(0, 0.3), (0, 0.7), (12, 0.7), (12, 0.3)])


def build():
    pads = [[x - h - 1.5, x + h + 1.5, y - h - 1.5, y + h + 1.5, 7, 0.8]
            for x, y, h in layout(2)["pillars"] if h == 3]
    zone = shell(2, floor=(3, 1.0), wall=(0, 0.9), block=(18, 1.0), low=(MACHINE, 1.0),
                 ledge=(0, 1.0), ledge_top=(6, 0.95), deck=(7, 1.1), slab=(7, 1.0), ceiling=None,
                 skip_pillars=True,
                 patches=[[-48, 48, 62, 158, 3, (1.12, 0.98, 0.82)],
                          [-5, 5, 0, 62, 18, 0.95], *pads])
    for x, y, half in layout(2)["pillars"]:
        if half == 2 and y in (80, 140):
            spool(zone, x, y, half, BONE if y == 80 else OCHRE)
        elif half == 2 and abs(x) == 32:
            spool(zone, x, y, half, STEEL if y == 96 else MOSS, (1.0, 7.4))
        elif half == 2:
            rack_machine(zone, x, y, half)
        elif x == 0:
            boiler(zone, x, y, half)
        elif abs(x) == 36:
            loom_machine(zone, x, y, half, (0, 1), STEEL if y < 100 else BONE)
        elif y == 110:
            rack_machine(zone, x, y, half)
        else:
            spool(zone, x, y, half, MOSS if x * (y - 110) > 0 else STEEL, (1.2, 8.4))
    roof(zone)
    loom(zone)
    cranes(zone)
    walls(zone)
    catwalk(zone)
    way_out(zone)
    # Focos de sodio sueltos en las naves; más juntos junto a las rampas.
    zone.part = "ceiling"
    for x, y in ((-74, 24), (-92, 54), (-96, 88), (-74, 140), (-60, 192), (66, 34),
                 (96, 104), (74, 172), (0, 172), (-20, 38), (24, 30), (-96, 172), (96, 200),
                 (-88, 118), (96, 52), (-40, 206), (44, 206)):
        pendant(zone, x, y, 11.2, 13.0, 2600, SODIUM)
    zone.part = "base"
    patio_doors(zone, 2)
    return zone


BAKE = {"size": 1280, "ambient": (0.27, 0.27, 0.22), "target": 0.55, "samples": 20}
