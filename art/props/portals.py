"""Portal de ascenso (aro, reja y luz) y portal de enlace. El aro de ascenso vive sobre el
podio de 5 m de radio y bajo el óculo del hub; su origen es el suelo del podio."""
import math

from build import (ACCENT, HOT, PLATE, STEEL, STONE, STONE_B, STONE_C, TAU, WORN, Prop,
                   at, ngon)

LIMIT = 1200
STONES = (STONE, STONE_B, STONE_C, STONE, STONE_C, STONE_B, STONE)
LAMP = ((0.8, 0.86, 0.92), 0.0, 0.9)  # hueso frío: el amarillo es de las rampas
SIDES = 24


def stone(index):
    return STONES[index * 5 % len(STONES)]


def round_ring():
    """Umbral de piedra con canal de luz, y la corona que cuelga del óculo."""
    p = Prop("round_ring", 640)
    # Piso: piedra por fuera, canal encendido por dentro. Bajo, porque se pasa por encima.
    p.ring([(4.98, 0.0), (4.98, 0.16), (4.7, 0.22), (4.66, 0.1), (4.42, 0.1), (4.36, 0.0)],
           SIDES, lambda i, s: ACCENT if i == 3 else (stone(s) if i in (0, 1) else STEEL),
           skip=(5,))
    for turn in range(4):
        # Escalera andina en las diagonales, entre rampa y rampa.
        for width, y, z in ((2.3, 4.32, 0.14), (1.4, 4.0, 0.14), (0.6, 3.7, 0.14)):
            p.box(width, 0.34, z, stone(turn + int(width * 10)), at(rz=45 + 90 * turn)
                  @ at(y=y), open_below=True)
        # Flecha hacia dentro, frente a cada rampa.
        arrow = [(0, 3.0), (0.75, 3.75), (0.75, 4.1), (0, 3.35), (-0.75, 4.1), (-0.75, 3.75)]
        p.flat([(x, y, 0.05) for x, y in arrow], [(0, 1, 2, 3), (0, 3, 4, 5)], ACCENT,
               at(rz=90 * turn))
    # Corona: aro de acero que cuelga del borde del óculo, con la luz mirando abajo.
    p.ring([(6.08, 4.3), (5.66, 3.98), (5.3, 3.9), (5.16, 4.3)], SIDES,
           lambda i, _s: (PLATE, ACCENT, WORN, STEEL)[i], skip=(3,))
    for turn in range(4):
        # Pendiente escalonado: la misma escalera, del revés.
        p.plate([(-1.0, 4.1), (-1.0, 3.62), (-0.42, 3.62), (-0.42, 3.12), (0.42, 3.12),
                 (0.42, 3.62), (1.0, 3.62), (1.0, 4.1)], 0.3, STONE,
                at(rz=45 + 90 * turn) @ at(y=5.46), STONE_B)
    return p


def round_gate():
    """Reja cerrada: estacas de acero, un larguero y un candado frente a cada rampa.
    Llena el cilindro que choca: 5 m de radio y 2 m de alto."""
    p = Prop("round_gate", LIMIT - 640)
    stakes = 24
    for index in range(stakes):
        if index % 6:
            p.loft([ngon(4, 0.15, 0.05, 0.5), ngon(4, 0.15, 1.7, 0.5), [(0, 0, 2.08)]],
                   [PLATE, WORN], at(rz=360 / stakes * index) @ at(y=4.84), open_below=True)
    p.ring([(4.99, 1.2), (4.99, 1.42), (4.78, 1.31)], stakes, WORN, skip=(2,))
    for turn in range(4):
        face = at(rz=90 * turn) @ at(y=4.84)
        p.box(1.3, 0.36, 0.95, LAMP, face @ at(z=0.25), open_below=True)
        p.box(0.2, 0.44, 0.42, STEEL, face @ at(z=0.5), taper=0.7)
        p.tube([(-0.42, 0, 1.15), (-0.42, 0, 1.62), (-0.2, 0, 1.9), (0.2, 0, 1.9),
                (0.42, 0, 1.62), (0.42, 0, 1.15)], 0.13, 3, LAMP, face)
    return p


def round_beam():
    """Luz abierta: columna que sube al óculo y flechas hacia arriba. El brillo es su alfa."""
    p = Prop("round_beam", 120)
    for k in range(24):
        a, b = TAU * k / 24, TAU * (k + 1) / 24
        ring = [(4.52 * math.cos(t), 4.52 * math.sin(t), z)
                for t, z in ((a, 0.1), (b, 0.1), (b, 4.4), (a, 4.4))]
        p.flat(ring, [(0, 1, 2, 3)], ((1, 1, 1), 1.0, 0.0))
    for turn in range(4):
        for z in (0.3, 1.0):
            points = [(-0.95, 4.6, z), (0, 4.6, z + 0.75), (0.95, 4.6, z), (0.95, 4.6, z + 0.4),
                      (0, 4.6, z + 1.15), (-0.95, 4.6, z + 0.4)]
            p.flat(points, [(0, 1, 4, 5), (1, 2, 3, 4)], ((1, 1, 1), 0.5, 2.0), at(rz=90 * turn))
    return p


def link_ring():
    """Aro del enlace: tubo encendido de 3 m de radio con abrazaderas, zócalos escalonados y
    clave de huaca. Una abrazadera falta. En el piso, el círculo por donde se entra."""
    p = Prop("link_ring", LIMIT)
    up = at(z=3.0, rx=90)
    segments = 40
    p.ring([(3.0, -0.12), (3.0, 0.12), (2.86, 0.2), (2.65, 0.1), (2.65, -0.1), (2.86, -0.2)],
           segments, lambda i, _s: STEEL if i == 0 else (HOT if i == 3 else ACCENT), up)
    for index in range(12):
        angle = 15 + 30 * index
        if index in (2, 8, 9):  # la que falta, y las dos que tapa el zócalo
            continue
        p.box(0.34, 0.56, 0.5, WORN if index in (0, 5) else PLATE,
              up @ at(rz=angle) @ at(x=2.62, ry=90))
    for side in (-1, 1):
        for width, height, z, k in ((1.5, 0.42, 0.0, 0), (1.05, 0.42, 0.42, 1),
                                    (0.62, 0.42, 0.84, 2)):
            p.box(width, 0.9 - 0.16 * k, height, stone(k + 2 + side),
                  at(x=side * (1.62 + 0.33 * k + (1.5 - width) / 2 * 0.6), z=z),
                  open_below=k == 0)
    for width, z, k in ((1.9, 5.86, 0), (1.25, 6.16, 1), (0.6, 6.46, 2)):
        p.box(width, 0.8 - 0.14 * k, 0.3, stone(k), at(z=z))
    p.ring([(3.0, 0.0), (3.0, 0.05), (2.78, 0.05), (2.78, 0.0)], segments, ACCENT,
           skip=(2, 3))
    return p


def build():
    return [round_ring(), round_gate(), round_beam(), link_ring()]
