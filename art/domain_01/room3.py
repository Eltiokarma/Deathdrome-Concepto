"""Sala 3 · Galería: aquí duermen los condenados, una calle de celdas como una nave.

Una sola rendija de cielo corre por la bóveda y baña el eje: la nave manda. A los lados, celdas
en gradas (canto de la plataforma, mirador, muro), casi todas a oscuras; unas pocas, juntas,
siguen despiertas. La salida al hub es lo único verde: la chakana sobre la puerta, en d = 0.
"""
import numpy as np

from shell import DECK, HALF, LEDGE, SIZE, TOP, layout, patio_doors, shell

DARK, LIT, RAIL, SHAFT, SIGN, NAVE, COURSE, ODD = range(48, 56)
STOREY = 3.0  # alto de una planta de celdas
CELL = 2.0  # ancho de una celda
WARM = (1.0, 0.60, 0.26)
SKY = (1.0, 0.86, 0.70)  # alba por la rendija
COOL = (0.72, 0.84, 1.0)
PALE = (1.12, 1.05, 0.93)  # el hormigón de esta sala tira a la caliza
PORTICOS = [40 + 25 * i for i in range(7)]
# Media bóveda en gradas: (u de dentro, u de fuera, techo, canto bajo del arco del pórtico).
VAULT = [(14.0, 18.0, 15.0, 11.0), (10.0, 14.0, 17.0, 13.0), (6.5, 10.0, 19.0, 15.2),
         (3.0, 6.5, 21.0, 17.4)]
SLIT, SLIT_TOP = 3.0, 23.0
TRIBUNE = 9.05  # canto bajo de las dos plantas de celdas que cuelgan sobre la nave
SOFFIT = 10.6  # techo bajo de los canales


class Wall:
    """Plano vertical para vestir: `s` corre a la derecha de quien lo mira, desde `origin`."""

    def __init__(self, zone, origin, out):
        self.zone, self.out = zone, np.array([*out, 0.0])
        self.origin = np.array([*origin, 0.0])
        self.right = np.array([-out[1], out[0], 0.0])

    def at(self, s, z, lift=0.0):
        return self.origin + self.right * s + self.out * lift + np.array([0, 0, z])

    def face(self, s0, s1, z0, z1, tile, tint=1.0, uv=None, lift=0.0, scale=4.0):
        """`uv` es (u0, v0, u1, v1) de la loseta, con v hacia abajo."""
        if uv:
            u0, v0, u1, v1 = uv
            uv = [(u0, v1), (u1, v1), (u1, v0), (u0, v0)]
        self.zone.quad([self.at(s0, z0, lift), self.at(s1, z0, lift), self.at(s1, z1, lift),
                        self.at(s0, z1, lift)], tile, tint, self.out, uv=uv, scale=scale)

    def shelf(self, s0, s1, z, depth, tile=1, tint=1.0, up=True):
        self.zone.quad([self.at(s0, z), self.at(s1, z), self.at(s1, z, depth),
                        self.at(s0, z, depth)], tile, tint, (0, 0, 1 if up else -1))

    def cells(self, s0, s1, z, lit=(), odd=(), tint=1.0, power=60):
        """Hilera de celdas de una planta. `lit` y `odd` son números de celda desde s0."""
        count = round((s1 - s0) / CELL)
        wide = (s1 - s0) / count
        special = {**{i: LIT for i in lit}, **{i: ODD for i in odd}}
        start = 0
        for i in range(count + 1):
            if i < count and i not in special:
                continue
            if i > start:
                self.face(s0 + start * wide, s0 + i * wide, z, z + STOREY, DARK, tint,
                          (start / 2, 0, i / 2, 1))
            if i < count:
                self.face(s0 + i * wide, s0 + (i + 1) * wide, z, z + STOREY, special[i], tint,
                          (i / 2, 0, (i + 1) / 2, 1))
                if special[i] == LIT:
                    self.zone.area(*self.at(s0 + (i + 0.5) * wide, z + 1.5, 0.35), 1.6, 2.4,
                                   power, WARM, tuple(self.out))
            start = i + 1

    def rail(self, s0, s1, z, blankets=(), depth=0.16, tint=1.0):
        """Baranda de una planta alta, con su losa. `blankets`: tramos de 4 m con mantas."""
        cuts = sorted({s0, s1} | {min(max(s0 + 4 * b + d, s0), s1)
                                  for b in blankets for d in (0, 4)})
        for a, b in zip(cuts, cuts[1:]):
            full = round((a - s0) / 4) in blankets and b - a <= 4.01
            v = 0.5 if full else 0.0
            self.face(a, b, z, z + 1.0, RAIL, tint, ((a - s0) / 4, v, (b - s0) / 4, v + 0.5),
                      depth)
        self.face(s0, s1, z - 0.35, z, 1, tint * 1.25, lift=depth)
        self.shelf(s0, s1, z + 1.0, depth, 1, tint * 1.3)
        self.shelf(s0, s1, z - 0.35, depth, 1, tint * 0.6, up=False)

    def fin(self, s, wide, z1, tile=1, tint=1.0, depth=0.25):
        """Pilastra de muro."""
        a, b = s - wide / 2, s + wide / 2
        self.face(a, b, 0, z1, tile, tint, lift=depth)
        for edge, side in ((a, -1), (b, 1)):
            self.zone.quad([self.at(edge, 0), self.at(edge, 0, depth), self.at(edge, z1, depth),
                            self.at(edge, z1)], tile, tint * 0.85, self.right * side)

    def number(self, s, z, digit, size=1.0, tint=1.0, lift=0.04):
        """Cifra a plantilla sobre su placa; `size` es el ancho."""
        u, v = digit % 5 * 12 / 64, digit // 5 * 16 / 64
        self.face(s - size / 2, s + size / 2, z, z + size * 1.45, SIGN, tint,
                  (u, v, u + 11 / 64, v + 16 / 64), lift)

    def blanket(self, s, z, which, tint=1.0):
        """Manta suelta colgada del canto, con el borde de arriba en `z`."""
        x0, x1, low = ((3, 19, 27), (24, 34, 21), (42, 60, 25))[which]
        wide, tall = (x1 - x0) / 12, (low - 1) / 13
        self.face(s, s + wide, z - tall, z, RAIL, tint,
                  (x0 / 64, 33 / 64, x1 / 64, (31 + low) / 64), 0.06)


def drop(zone, test):
    """Quita caras de la planta para ponerlas otra vez, en el mismo plano, con celdas."""
    zone.faces = [face for face in zone.faces if not test(np.array(face["p"]))]


def build():
    data = layout(3)
    pale, mark = (NAVE, 0.88), (NAVE, 0.62)
    patches = [[-18, 18, 0, SIZE, *pale]]
    patches += [[-18, 18, y - 1, y + 1, *mark] for y in PORTICOS]
    patches += [[side - 0.5, side + 0.5, 0, SIZE, 1, 0.8] for side in (-17.5, 17.5)]
    patches += [[-100, -40, 100, 108, 3, 1.3], [40, 100, 100, 108, 3, 1.3]]
    hidden = data["ledges"]  # bajo las plataformas no hay suelo que ver ni que alumbrar
    patches += [[*box, 16, 1.0] for box in hidden]
    zone = shell(3, floor=(3, 1.15), patches=patches, wall=(NAVE, 0.85), block=(NAVE, 0.8),
                 low=(1, 1.3), ledge=(0, 1.0), ledge_top=(6, 1.0), deck=(0, 1.0),
                 slab=(7, 1.0), ceiling=None, skip_pillars=True)
    drop(zone, lambda p: np.all(p[:, 2] == 0) and any(
        np.all((p[:, 0] >= a) & (p[:, 0] <= b) & (p[:, 1] >= c) & (p[:, 1] <= d))
        for a, b, c, d in hidden))
    side_walls(zone)
    end_wall(zone)
    terraces(zone, data)
    pillars(zone, data)
    monoliths(zone)
    exit_wall(zone)
    zone.part = "ceiling"
    vault(zone)
    aisles(zone)
    zone.part = "base"
    lights(zone)
    patio_doors(zone, 3, tile=NAVE)
    return zone


def side_walls(zone):
    """Muros de los canales: tres plantas de celdas entre pilastras cada 12 m."""
    drop(zone, lambda p: np.all(np.abs(p[:, 0]) > HALF - 0.01) and np.ptp(p[:, 1]) > 100)
    for side in (-1, 1):
        wall = Wall(zone, (side * HALF, 0 if side < 0 else SIZE), (-side, 0))
        wall.cells(0, SIZE, 0, odd=(33, 71))
        wall.cells(0, SIZE, 3, lit=(52, 53, 55) if side < 0 else (38,), odd=(20, 64))
        wall.cells(0, SIZE, 6, lit=(53, 54) if side < 0 else (), odd=(47, 90))
        wall.face(0, SIZE, 9, TOP, 0, 0.8)
        wall.rail(0, SIZE, 3, (4, 5, 13, 26, 28, 29, 41))
        wall.rail(0, SIZE, 6, (8, 17, 18, 27, 36, 47))
        for i in range(19):
            s = min(max(i * 12, 0.5), SIZE - 0.5)
            wall.fin(s, 1.0, SOFFIT, NAVE, 1.1)


def end_wall(zone):
    """Fondo de la nave: las celdas siguen hasta la bóveda, con una sola despierta arriba."""
    drop(zone, lambda p: np.all(p[:, 1] > SIZE - 0.01))
    wall = Wall(zone, (-HALF, SIZE), (0, -1))
    c = HALF  # s del eje
    for z in (0, 3, 6):
        wall.cells(0, c - 18, z, lit=(33, 34) if z == 3 else (), odd=(12,) if z == 0 else ())
        wall.cells(c - 18, c + 18, z, odd=(4,) if z == 6 else ())
        wall.cells(c + 18, SIZE, z, odd=(20,) if z == 3 else ())
        if z:
            for a, b, cloths in ((0, c - 18, (3, 9, 16)), (c - 18, c + 18, (1, 2, 6)),
                                 (c + 18, SIZE, (5, 6, 14))):
                wall.rail(max(a, 0.2), min(b, SIZE - 0.2), z, cloths)
    for a, b in ((0, c - 18), (c + 18, SIZE)):
        wall.cells(a, b, 9)
    for i in range(19):
        s = min(max(i * 12, 0.5), SIZE - 0.5)
        if abs(s - c) > 13:
            wall.fin(s, 1.0, 9, NAVE, 1.1)
    # Tímpano escalonado: dos plantas más dentro del perfil de la bóveda.
    for z, half, cloths in ((9, 18, (3, 7)), (12, 18, (2,)), (15, 10, ())):
        wall.cells(c - half, c + half, z, lit={9: (), 12: (5,), 15: (2, 3)}[z], power=260)
        wall.rail(c - half + 0.6, c + half - 0.6, z, cloths, 0.6)
    for sign in (-1, 1):
        a, b = sorted((c + sign * 10, c + sign * 14))
        wall.face(a, b, 15, 17, 1, 0.9)
    wall.face(c - 10, c + 10, 18, SLIT_TOP, 1, 0.9)


def terraces(zone, data):
    """Plataformas y miradores: cada canto es otra hilera de celdas."""
    solids = [(*r, 0) for r in data["ledges"]] + [(*r, LEDGE) for r in data["decks"]]
    for x0, x1, y0, y1, z in solids:
        def side(p, box=(x0, x1, y0, y1, z)):
            a0, a1, b0, b1, low = box
            return (np.ptp(p[:, 2]) > 2.9 and abs(p[:, 2].min() - low) < 0.01 and len(p) == 4
                    and p[:, 0].min() > a0 - 0.01 and p[:, 0].max() < a1 + 0.01
                    and p[:, 1].min() > b0 - 0.01 and p[:, 1].max() < b1 + 0.01
                    and (np.ptp(p[:, 0]) < 0.01 or np.ptp(p[:, 1]) < 0.01))
        drop(zone, side)
        west = x1 < 0
        faces = {"s": ((x0, y0), (0, -1), x1 - x0), "n": ((x1, y1), (0, 1), x1 - x0),
                 "w": ((x0, y1), (-1, 0), y1 - y0), "e": ((x1, y0), (1, 0), y1 - y0)}
        for name, (origin, out, length) in faces.items():
            wall = Wall(zone, origin, out)
            nave = name == ("e" if west else "w")
            under = (name == "n" and y1 == 100) or (name == "s" and y0 == 108)
            if under:  # paso bajo la losa: muro ciego
                wall.face(0, length, z, z + STOREY, 0, 0.9)
                continue
            lit, odd = (), ()
            if nave and z == 0:
                # Los despiertos: un corro al oeste cerca de la entrada, otro al este al fondo.
                if west and y0 == 60:
                    lit, odd = (1, 2, 4), (16,)
                elif not west and y0 == 108:
                    lit, odd = (3, 4), (21,)
                else:
                    odd = (3,)
            elif nave and west:
                lit = (17, 18, 20)
            wall.cells(0, length, z, lit, odd, tint=1.1 if nave else 0.95, power=80)
            if nave or name in "sn":
                rng = np.random.default_rng(int(abs(x0) + y0 + z) + ord(name))
                for i in range(int(length // 9)):
                    s = i * 9 + rng.uniform(1, 6)
                    clear = all(s + 1.8 < n * CELL or s > n * CELL + CELL for n in lit)
                    if rng.random() < 0.55 and clear:
                        wall.blanket(s, z + STOREY - 0.05, int(rng.integers(3)))


def pillars(zone, data):
    """Pórticos numerados desde la salida; los pilares sueltos son puntales de chapa."""
    for x, y, half in data["pillars"]:
        row = abs(x) == 20 and y in PORTICOS
        box = lambda grow, z0, z1, tile, tint, skip: zone.box(
            x - half - grow, x + half + grow, y - half - grow, y + half + grow, z0, z1, tile, 1,
            tint, skip=skip)
        if not row:
            box(0, 0, TOP, 0, 0.85, "bt")
            box(0.12, 0, 1.0, 7, 1.0, "b")
            box(0.12, 5.6, 6.4, 7, 1.0, "")
            continue
        box(0, 0, TOP, SHAFT, 1.15, "bt")
        box(0.24, 0, 0.7, 1, 1.25, "b")
        box(0.12, 0.7, 1.4, 1, 1.15, "b")
        box(0.12, 7.4, 8.2, 1, 1.2, "")
        box(0.24, 8.2, 9.0, 10, 1.2, "")
        zone.part = "ceiling"
        box(0.7, 9.0, 10.2, 1, 1.15, "")
        box(1.3, 10.2, TOP, 1, 1.0, "t")
        zone.part = "base"
        digit = PORTICOS.index(y) + 1
        inner = -np.sign(x)
        for origin, out in (((x, y - half), (0, -1)), ((x, y + half), (0, 1)),
                            ((x + inner * half, y), (inner, 0))):
            Wall(zone, origin, out).number(0, 2.4, digit, 1.7, 0.9)


def monoliths(zone):
    """Los tres bloques del eje: huancas de sillería que reciben la rendija de lleno."""
    for y in (84, 108, 132):
        for grow, z, tall, tile in ((0.12, 0, 0.8, 1), (0.24, 8.0, 1.0, 10)):
            zone.box(-3 - grow, 3 + grow, y - 3 - grow, y + 3 + grow, z, z + tall, tile, 1, 0.8,
                     skip="b" if z == 0 else "")
        for out in ((0, -1), (0, 1)):
            Wall(zone, (0, y + out[1] * 3), out).face(-1.5, 1.5, 3.6, 6.6, 17, 0.75,
                                                     (0, 0, 1, 1), 0.06)
        zone.part = "ceiling"
        for grow, z0, z1 in ((0.0, TOP, 12.6), (-0.8, 12.6, 13.6), (-1.6, 13.6, 14.6)):
            zone.box(-3 - grow, 3 + grow, y - 3 - grow, y + 3 + grow, z0, z1, NAVE, 1, 0.9)
        zone.part = "base"


def exit_wall(zone):
    """La salida: portada escalonada y, encima, la única señal verde de la sala."""
    zone.stepped_gate(0, 0, (0, 1), 8, 5, steps=3, step=0.9, depth=0.2, tile=NAVE, tint=1.1)
    wall = Wall(zone, (0, 0), (0, 1))
    wall.face(-4, 4, 5.3, 5.8, 11, 1.0, (0, 0.32, 8, 0.68), 0.25)
    wall.face(-18, 18, TOP, SLIT_TOP, NAVE, 1.1)
    wall.face(-3.4, 3.4, 13.0, 19.8, SIGN, 1.0, (0, 0.5, 0.5, 1), 0.3)
    for i in range(1, 9):  # contrafuertes: este muro no tiene celdas
        for side in (-1, 1):
            wall.fin(side * (6 + i * 12), 2.0, 9, 1, 1.1)
    zone.area(0, 1.2, 16, 6, 6, 170, (0.40, 1.0, 0.58), (0, 1, -0.25))
    zone.area(0, 1.0, 5.2, 7, 0.6, 160, (0.45, 1.0, 0.62), (0, 0.5, -1))
    for side in (-1, 1):  # sodio a los lados del deflector: por ahí se sale
        zone.lamp(side * 13 - 1.5, side * 13 + 1.5, 1, 2.2, 9.02, 13, 420, WARM)
        zone.box(*sorted((side * 11.3, side * 14.7)), 0.02, 2.4, 9.07, 9.4, 7, skip="s")
    # Espalda del deflector (d = 10): un marco verde dice que la puerta está detrás.
    drop(zone, lambda p: np.all(np.abs(p[:, 1] - 10) < 0.01) and np.ptp(p[:, 0]) > 17)
    back = Wall(zone, (0, 10), (0, 1))
    back.face(-9, 9, 0, TOP, 7, 0.75)
    tube = lambda a, b, z0, z1, uv: back.face(a, b, z0, z1, 11, 1.0, uv, 0.06)
    tube(-8.6, 8.6, 11.0, 11.5, (0, 0.3, 17, 0.7))
    for sign in (-1, 1):  # tubos de pie: la loseta va girada
        a, b = sorted((sign * 8.1, sign * 8.6))
        zone.quad([back.at(a, 0.6, 0.06), back.at(b, 0.6, 0.06), back.at(b, 11, 0.06),
                   back.at(a, 11, 0.06)], 11, 1.0, back.out,
                  uv=[(0, 0.3), (0, 0.7), (5, 0.7), (5, 0.3)])


def vault(zone):
    """Falsa bóveda de huaca: hiladas que avanzan hasta dejar una rendija."""
    for sign in (-1, 1):
        tribune(zone, sign)
        below = VAULT[0][2]
        for inner, outer, top, _arch in VAULT:
            if top > below:
                zone.quad([(sign * outer, 0, below), (sign * outer, SIZE, below),
                           (sign * outer, SIZE, top), (sign * outer, 0, top)], COURSE, 1.1,
                          (-sign, 0, 0), scale=(4.0, 4.0))
            zone.quad([(sign * inner, 0, top), (sign * inner, SIZE, top),
                       (sign * outer, SIZE, top), (sign * outer, 0, top)], 1, 0.85, (0, 0, -1))
            below = top
        zone.quad([(sign * SLIT, 0, below), (sign * SLIT, SIZE, below),
                   (sign * SLIT, SIZE, SLIT_TOP), (sign * SLIT, 0, SLIT_TOP)], 1, 1.2,
                  (-sign, 0, 0))
    for y in PORTICOS:
        arch(zone, y - 1.2, y + 1.2)


def tribune(zone, sign):
    """Dos plantas de celdas colgadas entre los pilares, por encima de los 9 m. Va 0,1 m por
    fuera del fuste para no compartir plano con él."""
    inner, outer = sign * 17.9, sign * 22.1
    # `s` corre a la derecha de quien mira: en el lado oeste sube con d; en el este, baja.
    wall = Wall(zone, (inner, 0 if sign < 0 else SIZE), (-sign, 0))
    where = lambda n: n if sign < 0 else int(SIZE / CELL) - 1 - n  # celda contada desde d = 0
    lit = {9: (53, 54, 56), 12: (55,)} if sign < 0 else {9: (29, 30, 32), 12: (31,)}
    odd = {9: (24, 45), 12: (61,)} if sign < 0 else {9: (28, 68), 12: (22, 83)}
    cloths = {9: (6, 7, 19, 33, 34, 46), 12: (12, 27, 28, 40)}
    for z in (9, 12):
        wall.cells(0, SIZE, z, [where(n) for n in lit[z]], [where(n) for n in odd[z]], 1.1, 130)
        wall.rail(0, SIZE, z, cloths[z], 0.5)
    zone.quad([(inner, 0, TRIBUNE), (inner, SIZE, TRIBUNE), (outer, SIZE, TRIBUNE),
               (outer, 0, TRIBUNE)], 1, 0.7, (0, 0, -1))
    zone.quad([(outer, 0, TRIBUNE), (outer, SIZE, TRIBUNE), (outer, SIZE, TOP),
               (outer, 0, TOP)], 0, 0.8, (sign, 0, 0))


def arch(zone, y0, y1):
    """Arco escalonado entre dos pilares; cruza la rendija con una viga."""
    steps = [(inner, outer, low, top) for inner, outer, top, low in VAULT]
    for sign in (-1, 1):
        for index, (inner, outer, low, top) in enumerate(steps):
            a, b = sorted((sign * inner, sign * outer))
            for y, out in ((y0, -1), (y1, 1)):
                zone.quad([(a, y, low), (b, y, low), (b, y, top), (a, y, top)], NAVE, 1.1,
                          (0, out, 0))
            zone.quad([(a, y0, low), (b, y0, low), (b, y1, low), (a, y1, low)], 1, 1.1,
                      (0, 0, -1))
            following = steps[index + 1][2] if index + 1 < len(steps) else 19.4
            x = sign * inner
            zone.quad([(x, y0, low), (x, y1, low), (x, y1, following), (x, y0, following)], NAVE,
                      1.1, (-sign, 0, 0))
    zone.box(-SLIT, SLIT, y0, y1, 19.4, 20.6, NAVE, 1, 1.1, skip="ew")


def aisles(zone):
    """Techo de los lados: plano a 12 m con vigas; sobre los canales baja a 10,6 m."""
    for sign in (-1, 1):
        x = lambda u: sign * u
        zone.quad([(x(22), 0, TOP), (x(100), 0, TOP), (x(100), SIZE, TOP), (x(22), SIZE, TOP)],
                  15, 0.9, (0, 0, -1))
        zone.quad([(x(100), 0, SOFFIT), (x(HALF), 0, SOFFIT), (x(HALF), SIZE, SOFFIT),
                   (x(100), SIZE, SOFFIT)], 15, 0.8, (0, 0, -1))
        zone.quad([(x(100), 0, SOFFIT), (x(100), SIZE, SOFFIT), (x(100), SIZE, TOP),
                   (x(100), 0, TOP)], 14, 0.9, (-sign, 0, 0), scale=2.8)
        for y in PORTICOS:
            a, b = sorted((x(23.3), x(100)))
            zone.box(a, b, y - 0.8, y + 0.8, 10.6, TOP, 1, tint=0.95, skip="tew")


def lights(zone):
    # La que manda: el alba por la rendija, tras un vidrio lechoso.
    zone.part = "ceiling"
    for y in range(0, 216, 24):
        zone.quad([(-SLIT, y, SLIT_TOP), (SLIT, y, SLIT_TOP), (SLIT, y + 24, SLIT_TOP),
                   (-SLIT, y + 24, SLIT_TOP)], 13, (1.0, 1.15, 1.3), (0, 0, -1),
                  uv=[(0.1, 0.2), (0.1, 0.8), (0.9, 0.8), (0.9, 0.2)])
    zone.part = "base"
    zone.area(0, SIZE / 2, 22.8, 5.6, SIZE - 4, 36000, SKY, spread=62)
    zone.area(0, SIZE - 14, 20, 12, 1, 900, SKY, (0, 1, -0.5), spread=120)  # el fondo
    zone.part = "ceiling"
    for sign in (-1, 1):
        for y in (27, 77, 102, 127, 177):  # naves laterales, entre vigas
            a, b = sorted((sign * 58, sign * 64))
            zone.lamp(a, b, y - 0.6, y + 0.6, TOP - 0.04, 12, 1800, COOL, tint=0.7)
        for y in (52, 102, 152, 202):  # tras los pilares
            a, b = sorted((sign * 29, sign * 33))
            zone.lamp(a, b, y - 0.5, y + 0.5, TOP - 0.04, 12, 1600, COOL, tint=0.6)
        for y in (96, 122):  # miradores
            a, b = sorted((sign * 90, sign * 93))
            zone.lamp(a, b, y - 0.5, y + 0.5, TOP - 0.04, 12, 760, COOL, tint=0.6)
        for y in range(18, 216, 36):  # canales: pocas y frías
            a, b = sorted((sign * 103.2, sign * 104.8))
            zone.lamp(a, b, y - 0.6, y + 0.6, SOFFIT - 0.04, 12, 920, COOL,
                      tint=0.6)
    zone.part = "base"


BAKE = {"size": 1280, "ambient": (0.27, 0.29, 0.33), "target": 0.5, "samples": 20}
