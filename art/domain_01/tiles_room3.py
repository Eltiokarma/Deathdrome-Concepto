"""Losetas de la sala 3, Galería (48–55): celdas, barandas con mantas, números y bóveda.

Las de celdas miden 4 × 3 m y llevan dos celdas de 2 m: media loseta (u) es una celda.
"""
from tiles_common import N, X, Y, bevel, dark, fill, np, paint, rgb, shade

LEFT = X < 32
CX = X % 32  # columna dentro de cada celda
HOLE = (CX >= 4) & (CX < 28) & (Y >= 15) & (Y < 60)
BARS = HOLE & ((CX % 4 == 0) | (Y == 34) | (Y == 35))


def _front():
    """Frente común: losa arriba, dintel con placa de número, jambas y umbral."""
    img = fill("#465564", 0.015, 48, 2)
    shade(img, Y < 5, 1.3)
    shade(img, Y == 5, 0.4)
    shade(img, Y >= 61, 0.7)
    shade(img, (CX < 2) | (CX >= 30), 0.78)
    plate = (CX >= 11) & (CX < 21) & (Y >= 8) & (Y < 13)
    paint(img, plate, "#8698a6")
    rng = np.random.default_rng(3)
    for x0 in (12, 15, 18, 44, 47, 50):  # números ilegibles de lejos, distintos por celda
        for y in range(9, 12):
            for x in range(x0, x0 + 2):
                if rng.random() < 0.65:
                    img[y, x] = rgb("#1b2630")
    shade(img, (CX == 3) & (Y >= 14) & (Y < 61), 1.5)
    shade(img, (CX >= 3) & (CX < 28) & (Y == 14), 1.5)
    return img


def cells_dark():
    img = _front()
    paint(img, HOLE, "#070b10")
    # Literas en sombra: apenas se adivinan.
    paint(img, HOLE & LEFT & (CX > 12) & ((Y // 2 == 23) | (Y // 2 == 16)), "#1a242e")
    paint(img, HOLE & ~LEFT & (CX < 18) & ((Y // 2 == 25) | (Y // 2 == 19)), "#1a242e")
    paint(img, BARS, "#4e6275")
    paint(img, (CX >= 23) & (CX < 27) & (Y >= 36) & (Y < 42), "#66798a")
    return img, dark()


def cells_lit():
    """Quien está despierto. A la izquierda, uno de pie agarrado a la reja; a la derecha,
    uno sentado en la litera."""
    img = _front()
    glow = dark()
    warm = np.clip(1.1 - (Y - 15) / 62, 0.35, 1)
    img[HOLE] = (rgb("#dd9040") * warm[..., None])[HOLE]
    glow[HOLE] = (0.75 * warm)[HOLE]
    bulb = HOLE & (np.abs(CX - 16) < 2) & (Y < 21)
    paint(img, bulb, "#ffe2a8")
    body = LEFT & (((np.abs(CX - 13) < 3) & (Y >= 27) & (Y < 34))
                   | ((np.abs(CX - 13) < 6) & (Y >= 34) & (Y < 48))
                   | ((np.abs(CX - 13) < 4) & (Y >= 48)))
    bed = ~LEFT & (((Y >= 48) & (Y < 52)) | ((CX > 24) & (Y >= 40)))
    body |= ~LEFT & (((np.abs(CX - 12) < 3) & (Y >= 33) & (Y < 39))
                     | ((np.abs(CX - 11) < 4) & (Y >= 39) & (Y < 50))
                     | ((CX > 13) & (CX < 17) & (Y >= 46)))
    paint(img, HOLE & (body | bed), "#2a1a10")
    glow[HOLE & (body | bed)] = 0
    paint(img, BARS, "#241c18")
    glow[BARS] = 0
    return img, glow


WEAVES = (("#5d4a42", "#8b7d64", "#3c4a50"), ("#44585a", "#83826c", "#2c3a42"),
          ("#6b5a45", "#47525c", "#97896c"))


def rail_blankets():
    """Baranda de 4 × 1 m. Mitad de arriba, vacía; mitad de abajo, con mantas tendidas."""
    img = fill("#0c1218", 0.01, 50, 2)
    y = Y % 32
    paint(img, (X % 4 == 0) & (y > 4), "#465a6c")
    paint(img, (y >= 18) & (y < 20), "#465a6c")
    paint(img, y < 5, "#7089a0")
    shade(img, y == 4, 0.5)
    paint(img, y >= 29, "#566a7c")
    for (x0, x1, low), (base, band, line) in zip(((3, 19, 27), (24, 34, 21), (42, 60, 25)),
                                                 WEAVES):
        cloth = (Y >= 32) & (X >= x0) & (X < x1) & (y >= 1) & (y < low)
        paint(img, cloth, base)
        paint(img, cloth & (y % 9 >= 5) & (y % 9 < 8), band)
        paint(img, cloth & (y % 9 == 6) & ((X - x0) % 4 < 2), line)
        paint(img, cloth & (y == low - 1) & (X % 2 == 0), "#0c1218")
        shade(img, cloth & (y < 3), 1.35)
        shade(img, cloth & (X == x1 - 1), 0.55)
    return img, dark()


def pillar_shaft():
    """Fuste acanalado en gradas: del canto al centro baja tres escalones."""
    img = fill("#526272", 0.015, 51, 2)
    edge = np.minimum(X, 63 - X)
    for limit, tone in ((8, 0.86), (15, 0.74), (22, 0.6)):
        shade(img, edge >= limit, tone)
        shade(img, X == limit, 0.5)
        shade(img, X == 63 - limit, 1.7)
    shade(img, (Y == 0) | (Y == 32), 0.55)
    shade(img, (Y == 1) | (Y == 33), 1.25)
    return img, dark()


FONT = ("111101101101111", "010110010010111", "111001111100111", "111001111001111",
        "101101111001001", "111100111001111", "111100111101111", "111001010010010",
        "111101111101111", "111101111001111")


def digits():
    """Arriba, 0–9 a plantilla (12 × 16 px cada uno). Abajo, chakana verde: la salida."""
    img = fill("#2b3743", 0.02, 52, 2)
    glow = dark()
    rng = np.random.default_rng(9)
    for number, bits in enumerate(FONT):
        x0, y0 = number % 5 * 12 + 1, number // 5 * 16 + 2
        for index, bit in enumerate(bits):
            if bit == "1":
                x, y = x0 + index % 3 * 3, y0 + index // 3 * 2
                y += index // 3 // 2
                img[y:y + 3, x:x + 3] = rgb("#c4d0d8") * rng.uniform(0.8, 1.0)
    cx, cy = np.abs((X % 32) - 15.5), np.abs((Y % 32) - 15.5)
    low = (Y >= 32) & LEFT
    cross = low & (((cx < 5) & (cy < 14)) | ((cx < 10) & (cy < 10)) | ((cx < 14) & (cy < 5)))
    eye = low & (cx < 3) & (cy < 3)
    paint(img, low, "#141d26")
    paint(img, cross, "#2f9e58")
    paint(img, cross & (cx < 9) & (cy < 9) & ((cx > 6) | (cy > 6)), "#8fe0a8")
    glow[cross] = 0.85
    paint(img, eye, "#141d26")
    glow[eye] = 0
    return img, glow


def nave_floor():
    """Enlosado claro y gastado de la nave: losas de 4 × 2 m a tresbolillo, poco contraste."""
    img = fill("#3e4a57", 0.009, 53, 2)
    row = Y // 32
    shade(img, row == 1, 0.95)
    joint = (Y % 32 == 0) | ((X + row * 32) % 64 == 0)
    shade(img, joint, 0.62)
    shade(img, (Y % 32 == 1) & ~joint, 1.16)
    return img, dark()


def vault_course():
    """Hilada de la bóveda: casetones escalonados de 2 m entre juntas."""
    img = fill("#465463", 0.018, 54, 2)
    cx, cy = np.abs(CX - 15.5), np.abs((Y % 32) - 15.5)
    ring = np.maximum(cx, cy)
    for limit, tone in ((12, 0.8), (8, 0.7), (4, 0.55)):
        shade(img, ring < limit, tone)
    shade(img, (ring < 12) & (ring >= 11) & (Y % 32 > 16), 1.6)
    shade(img, (CX == 0) | (Y % 32 == 0), 0.5)
    return img, dark()


def cells_odd():
    """El hueco en la hilera. Izquierda: reja reventada, celda vacía. Derecha: tapiada."""
    img = _front()
    paint(img, HOLE, "#05080c")
    bars = HOLE & LEFT & (CX % 4 == 0)
    bent = LEFT & HOLE & (np.abs(CX - 16) < 9) & (Y > 26)
    paint(img, bars & ~bent, "#4e6275")
    for x0, turn in ((8, -1), (12, -1), (20, 1), (24, 1)):
        curve = x0 + turn * np.round(3 * np.sin((Y - 26) / 34 * np.pi)).astype(int)
        paint(img, LEFT & HOLE & (Y > 26) & (CX == curve), "#5d7488")
    brick = HOLE & ~LEFT
    row = (Y - 15) // 5
    paint(img, brick, "#5b5f60")
    shade(img, brick & ((row * 7) % 3 == 0), 0.88)
    shade(img, brick & (((Y - 15) % 5 == 0) | ((CX + row % 2 * 4) % 8 == 0)), 0.5)
    return img, dark()


TILES = {
    48: cells_dark, 49: cells_lit, 50: rail_blankets, 51: pillar_shaft, 52: digits,
    53: nave_floor, 54: vault_course, 55: cells_odd,
}
