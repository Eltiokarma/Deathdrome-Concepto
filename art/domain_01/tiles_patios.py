"""Losetas de los patios (19–25): lo que solo hay a cielo abierto. Mismas reglas que las comunes."""
import numpy as np

from tiles_common import X, Y, bevel, dark, fill, paint, rgb, shade


def packed_earth():
    """Tierra apisonada de la cancha: manchas de pasto seco y surcos de llanta."""
    img = fill("#3f4a3c", 0.02, 190, 2)
    rng = np.random.default_rng(191)
    clumps = rng.random((16, 16)).repeat(4, 0).repeat(4, 1)
    shade(img, clumps > 0.86, 1.22)
    shade(img, clumps < 0.12, 0.8)
    for x in (18, 26):
        shade(img, (np.abs(X - x) < 1.5) & (Y % 8 < 5), 0.78)
    return img, dark()


def brick():
    """Ladrillo de horno: hiladas a soga, juntas oscuras y alguna pieza quemada."""
    img = fill("#60463d", 0.02, 200, 2)
    rng = np.random.default_rng(201)
    row = Y // 8
    column = (X + (row % 2) * 8) // 16
    burnt = rng.uniform(0.78, 1.18, (8, 5))[row, column]
    img = np.clip(img * burnt[..., None], 0, 1)
    shade(img, Y % 8 == 0, 0.5)
    shade(img, (X + (row % 2) * 8) % 16 == 0, 0.5)
    shade(img, Y % 8 == 1, 1.25)
    return img, dark()


def dry_stone():
    """Muro de andén: piedra sin mortero, con pasto en la corona."""
    img = fill("#6a6658", 0.02, 210, 2)
    rows = ((0, 14, 34, 52), (6, 24, 46, 58), (0, 18, 30, 50), (10, 26, 42, 56), (0, 20, 38, 54))
    for index, cuts in enumerate(rows):
        top = 4 + index * 12
        band = (Y >= top) & (Y < top + 12)
        shade(img, band & (Y == top), 0.45)
        for k, at in enumerate(cuts):
            end = cuts[k + 1] if k + 1 < len(cuts) else 64
            stone = band & (X >= at) & (X < end)
            shade(img, stone, 0.84 + 0.1 * ((index * 3 + k) % 4))
            shade(img, stone & (X == at), 0.45)
            shade(img, stone & (Y == top + 1), 1.3)
    paint(img, Y < 4 + (X * 7 % 11 < 4) * 3, "#6c6c4c")
    return img, dark()


def tank_plate():
    """Chapa roblonada con óxido que chorrea desde las juntas."""
    img = fill("#5b5f62", 0.015, 220, 2)
    rng = np.random.default_rng(221)
    drip = rng.integers(4, 26, 32).repeat(2)[X]
    rust = (Y % 32) < drip * (rng.random(32).repeat(2)[X] > 0.45)
    img[rust] = img[rust] * 0.4 + rgb("#7a4a2c") * 0.6
    shade(img, Y % 32 == 0, 0.45)
    shade(img, (Y % 32 == 3) & (X % 6 < 2), 1.5)
    shade(img, X % 32 == 0, 0.6)
    return img, dark()


def two_tone():
    """Orilla de curva: bloques claros y oscuros que cuentan los metros al pasar."""
    img = fill("#a9b6bf", 0.02, 230, 2)
    paint(img, X >= 32, "#26333f")
    shade(img, (Y < 4) | (Y >= 60), 0.7)
    return img, dark()


def woven_band():
    """Faja tejida pintada en el muro: rombos escalonados en tierra, hueso y azul."""
    img = fill("#2d3d4c", 0.012, 240, 2)
    cx, cy = np.abs((X % 32) - 15.5) // 2, np.abs(Y - 31.5) // 4
    ring = (cx + cy).astype(int)
    paint(img, ring < 9, "#8a5a45")
    paint(img, ring < 7, "#2d3d4c")
    paint(img, ring < 5, "#a99f86")
    paint(img, ring < 2, "#3f6480")
    for low, high, color in ((0, 4, "#a99f86"), (4, 7, "#8a5a45"), (57, 60, "#8a5a45"),
                             (60, 64, "#a99f86")):
        paint(img, (Y >= low) & (Y < high), color)
    return img, dark()


def furrows():
    """Tierra de andén: surcos rectos con brotes secos."""
    img = fill("#4a463a", 0.02, 250, 2)
    shade(img, Y % 16 < 5, 0.72)
    shade(img, Y % 16 == 5, 1.3)
    paint(img, (Y % 16 >= 9) & (Y % 16 < 12) & ((X + Y // 16 * 9) % 16 < 3), "#5f6243")
    bevel(img, 0, 0, 64, 64, 1.0, 0.8)
    return img, dark()


TILES = {19: packed_earth, 20: brick, 21: dry_stone, 22: tank_plate, 23: two_tone,
         24: woven_band, 25: furrows}
