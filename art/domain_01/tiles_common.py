"""Losetas comunes del atlas (0–31). Cada una es de 64 × 64 px y se repite sin costura.

Una función devuelve (rgb float 0–1 de 64×64×3, brillo 0–1 de 64×64): el brillo va al canal
alfa y dice qué píxeles alumbran solos. Colores reservados en docs/09 §2: rojo con blanco es
torre y amarillo con negro es rampa. No se usan para otra cosa.
"""
import numpy as np

N = 64
Y, X = np.mgrid[0:N, 0:N]


def rgb(code):
    code = code.lstrip("#")
    return np.array([int(code[i:i + 2], 16) / 255 for i in (0, 2, 4)])


def fill(color, noise=0.03, seed=0, cell=1):
    """Color plano con ruido por bloques de `cell` px y pocos niveles, como en 1996."""
    rng = np.random.default_rng(seed)
    grain = rng.normal(0, noise, (N // cell, N // cell)).repeat(cell, 0).repeat(cell, 1)
    grain = np.round(grain / 0.02) * 0.02
    return np.clip(rgb(color)[None, None] * (1 + grain[..., None] * 3), 0, 1)


def dark():
    return np.zeros((N, N))


def shade(img, mask, factor):
    img[mask] = np.clip(img[mask] * factor, 0, 1)


def paint(img, mask, color):
    img[mask] = rgb(color)


def bevel(img, x0, y0, x1, y1, light=1.35, low=0.6):
    """Canto claro arriba y a la izquierda, oscuro abajo y a la derecha."""
    shade(img, (Y == y0) & (X >= x0) & (X < x1), light)
    shade(img, (X == x0) & (Y >= y0) & (Y < y1), light)
    shade(img, (Y == y1 - 1) & (X >= x0) & (X < x1), low)
    shade(img, (X == x1 - 1) & (Y >= y0) & (Y < y1), low)


def concrete_wall():
    """Hormigón de encofrado: tablas horizontales, junta y cuatro huecos de amarre."""
    img = fill("#4a5866", 0.02, 1, 2)
    rng = np.random.default_rng(2)
    for row in range(8):
        shade(img, (Y // 8 == row), 1 + rng.uniform(-0.08, 0.08))
    shade(img, Y % 8 == 0, 0.86)
    bevel(img, 0, 0, 64, 64, 1.25, 0.55)
    for cx, cy in ((12, 12), (51, 12), (12, 51), (51, 51)):
        shade(img, (abs(X - cx) <= 1) & (abs(Y - cy) <= 1), 0.45)
    return img, dark()


def concrete_plain():
    return fill("#445160", 0.022, 3, 2), dark()


def floor_tech():
    """El piso azul de docs/09 §4: placa con trazas rectas."""
    img = fill("#24405c", 0.015, 4, 2)
    bevel(img, 0, 0, 64, 64, 1.5, 0.6)
    line = "#3a6389"
    paint(img, (Y == 20) & (X < 30), line)
    paint(img, (X == 30) & (Y >= 20) & (Y < 44), line)
    paint(img, (Y == 44) & (X >= 30), line)
    paint(img, (X == 46) & (Y < 32), line)
    paint(img, (Y == 32) & (X >= 46), line)
    for cx, cy in ((30, 20), (30, 44), (46, 32)):
        paint(img, (abs(X - cx) <= 2) & (abs(Y - cy) <= 2), "#4d7ea8")
    return img, dark()


def floor_slab():
    img = fill("#39444f", 0.022, 5, 2)
    bevel(img, 0, 0, 64, 64, 1.25, 0.55)
    return img, dark()


def ramp_hazard():
    """Amarillo y negro en ángulo: rampa. No va en nada más."""
    img = fill("#d9a514", 0.02, 6, 2)
    dy = np.abs((Y % 32) - 16)
    shade(img, ((X + dy) % 32) < 14, 0.12)
    return img, dark()


def kicker():
    """Rampa de salto: naranja con flechas que apuntan cuesta arriba (hacia v = 0)."""
    img = fill("#e06414", 0.02, 7, 2)
    arrow = ((Y + 0 - np.abs(X - 32) // 1) % 32) < 9
    shade(img, arrow & (np.abs(X - 32) < 24), 0.25)
    return img, dark()


def metal_deck():
    """Chapa estriada: lo que se pisa a +3 y +6."""
    img = fill("#4c5c6b", 0.015, 8, 2)
    a = ((X + Y) % 16 < 2) & ((X - Y) % 16 < 8)
    b = ((X - Y) % 16 < 2) & ((X + Y) % 16 >= 8)
    shade(img, a | b, 1.18)
    bevel(img, 0, 0, 64, 64, 1.25, 0.55)
    return img, dark()


def metal_panel():
    img = fill("#364a5c", 0.015, 9, 2)
    bevel(img, 0, 0, 64, 64, 1.5, 0.45)
    bevel(img, 4, 4, 60, 60, 0.7, 1.3)
    for cx in (8, 32, 56):
        for cy in (8, 56):
            paint(img, (abs(X - cx) <= 1) & (abs(Y - cy) <= 1), "#6f8496")
    return img, dark()


def _cell(lit):
    """Celda de frente: marco, reja y hueco; encendida, el hueco brilla cálido."""
    img = fill("#3c4a58", 0.015, 10, 2)
    glow = dark()
    hole = (X >= 10) & (X < 54) & (Y >= 6) & (Y < 62)
    paint(img, hole, "#0a0f15")
    if lit:
        warm = np.clip(1.15 - (Y - 6) / 70, 0.3, 1)
        img[hole] = (rgb("#d9893a") * warm[..., None])[hole]
        glow[hole] = (0.55 * warm)[hole]
        paint(img, hole & (Y > 44) & (X > 32), "#5a3517")
    bars = hole & ((X % 6 < 2) | (Y == 24) | (Y == 25))
    paint(img, bars, "#1b2530" if lit else "#50647a")
    glow[bars] = 0
    bevel(img, 8, 4, 56, 64, 1.5, 0.5)
    return img, glow


def cell_dark():
    return _cell(False)


def cell_lit():
    return _cell(True)


STEP = [0, 0, 1, 1, 2, 2, 3, 3, 3, 3, 2, 2, 1, 1, 0, 0]


def greca():
    """Greca escalonada de tejido, dos por loseta. Relieve en el hormigón, sin color fuerte."""
    img = fill("#3f4f60", 0.012, 11, 2)
    level = np.array(STEP)[(X // 2) % 16]
    band = (Y >= 8) & (Y < 56)
    up = band & ((55 - Y) // 10 < level + 1)
    paint(img, up, "#7c93a8")
    edge = up & ~np.roll(up, 1, 0)
    paint(img, edge, "#a9bccd")
    shade(img, (Y == 4) | (Y == 5) | (Y == 58) | (Y == 59), 1.5)
    return img, dark()


def _strip(color, level=1.0):
    img = fill("#18222c", 0.01, 12, 2)
    core = (Y >= 24) & (Y < 40)
    paint(img, core, color)
    paint(img, (Y >= 29) & (Y < 35), "#ffffff")
    img[(Y >= 29) & (Y < 35)] = 0.45 + 0.55 * rgb(color)
    glow = dark()
    glow[core] = level
    return img, glow


def neon_sign():
    """Verde de señalética del penal, más apagado que el del HUD."""
    return _strip("#2f9e58", 0.8)


def lamp_cold():
    img = fill("#cfe2f2", 0.01, 13, 2)
    glow = np.ones((N, N))
    frame = (X < 3) | (X >= 61) | (Y < 3) | (Y >= 61) | (X % 32 < 2)
    paint(img, frame, "#1c2733")
    glow[frame] = 0
    return img, glow


def lamp_warm():
    img = fill("#ffb765", 0.01, 14, 2)
    glow = np.ones((N, N))
    frame = (X < 3) | (X >= 61) | (Y < 3) | (Y >= 61)
    paint(img, frame, "#2a211a")
    glow[frame] = 0
    return img, glow


def vent():
    img = fill("#2b3947", 0.012, 15, 2)
    shade(img, Y % 8 < 3, 0.35)
    shade(img, Y % 8 == 3, 1.6)
    bevel(img, 0, 0, 64, 64, 1.5, 0.45)
    return img, dark()


def ceiling_rib():
    img = fill("#27323d", 0.015, 16, 2)
    shade(img, X % 32 < 5, 1.5)
    shade(img, X % 32 == 5, 0.4)
    return img, dark()


def dark_void():
    return fill("#0c1218", 0.02, 17, 2), dark()


def chakana():
    """Losa con cruz escalonada en relieve: marca de lugar importante."""
    img = fill("#35506a", 0.012, 18, 2)
    cx, cy = np.abs(X - 31.5), np.abs(Y - 31.5)
    cross = ((cx < 8) & (cy < 26)) | ((cx < 17) & (cy < 17)) | ((cx < 26) & (cy < 8))
    paint(img, cross, "#6d8ba6")
    paint(img, cross & ~np.roll(cross, 1, 0), "#a9c4dc")
    paint(img, (cx < 5) & (cy < 5), "#1a2734")
    bevel(img, 0, 0, 64, 64, 1.4, 0.55)
    return img, dark()


def adobe_stone():
    """Sillería encajada de huaca, en el gris frío del penal."""
    img = fill("#51606e", 0.02, 19, 2)
    for row, cuts in enumerate(((0, 22, 46), (10, 34, 52), (0, 26, 44), (14, 32, 56))):
        top = row * 16
        band = (Y >= top) & (Y < top + 16)
        shade(img, band & (Y == top), 0.45)
        shade(img, band & (Y == top + 1), 1.35)
        for index, cut in enumerate(cuts):
            shade(img, band & (X == cut), 0.45)
            end = cuts[index + 1] if index + 1 < len(cuts) else 64
            shade(img, band & (X > cut) & (X < end), 0.94 + 0.06 * ((row + index) % 3))
    return img, dark()


TILES = {
    0: concrete_wall, 1: concrete_plain, 2: floor_tech, 3: floor_slab, 4: ramp_hazard,
    5: kicker, 6: metal_deck, 7: metal_panel, 8: cell_dark, 9: cell_lit, 10: greca,
    11: neon_sign, 12: lamp_cold, 13: lamp_warm, 14: vent, 15: ceiling_rib, 16: dark_void,
    17: chakana, 18: adobe_stone,
}
