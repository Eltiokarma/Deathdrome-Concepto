"""Losetas de la sala 2 · Taller (40–47)."""
import numpy as np

from tiles_common import N, X, Y, bevel, dark, fill, paint, rgb, shade

# Tintes de lana gastada: hueso, acero, musgo y ocre. Ninguno compite con un Runner.
WOOL = ("#a9a694", "#5d7d92", "#4f6f62", "#96764a")


def machine():
    """Costado de máquina: chapa con puerta de registro, rejilla y un reloj."""
    img = fill("#3a5058", 0.015, 40, 2)
    bevel(img, 0, 0, 64, 64, 1.5, 0.45)
    bevel(img, 5, 6, 40, 42, 0.6, 1.4)
    shade(img, (X >= 6) & (X < 39) & (Y >= 7) & (Y < 41), 0.82)
    shade(img, (X >= 10) & (X < 35) & (Y >= 12) & (Y < 36) & (Y % 4 < 2), 0.45)
    dial = (X - 51) ** 2 + (Y - 15) ** 2
    paint(img, dial < 50, "#1b262c")
    paint(img, dial < 32, "#b9c4bd")
    paint(img, (np.abs((X - 51) + (Y - 15)) < 1) & (dial < 26) & (X >= 51), "#1b262c")
    for cy in (30, 37, 44):
        paint(img, (X >= 46) & (X < 57) & (Y >= cy) & (Y < cy + 4), "#1b262c")
        paint(img, (X >= 47 + cy % 5) & (X < 50 + cy % 5) & (Y >= cy) & (Y < cy + 4), "#8fa3a5")
    paint(img, (Y >= 50) & (Y < 53), "#6d8890")
    shade(img, Y == 53, 0.4)
    for cx in range(4, 64, 8):
        paint(img, (abs(X - cx) <= 1) & (abs(Y - 58) <= 1), "#8ba3aa")
    return img, dark()


def bobbins():
    """Estante de bobinas: cuatro por fila, cada una de su lana."""
    img = fill("#141d23", 0.01, 41, 2)
    order = (0, 1, 0, 2, 1, 3, 0, 1, 2, 0, 1, 0, 0, 2, 1, 3)
    for index, wool in enumerate(order):
        cx, top = index % 4 * 16 + 8, index // 4 * 16
        body = (np.abs(X - cx + 0.5) < 5.5) & (Y >= top + 3) & (Y < top + 13)
        round_ = 1.15 - ((X - cx + 2.5) / 7.0) ** 2 * 0.7
        img[body] = np.clip(rgb(WOOL[wool])[None, None] * round_[..., None], 0, 1)[body]
        shade(img, body & (Y % 2 == 0), 0.74)
        for y in (top + 2, top + 13):
            paint(img, (np.abs(X - cx + 0.5) < 7) & (Y == y), "#7f9298")
        paint(img, Y == top + 15, "#52656d")
    return img, dark()


def yarn():
    """Hilos tensos a lo largo de V: urdimbre, y vuelta de bobina si se gira."""
    rng = np.random.default_rng(42)
    img = fill("#98968a", 0.012, 42, 2)
    tone = rng.uniform(0.72, 1.12, 16).repeat(4)
    img *= tone[None, :, None]
    shade(img, X % 4 == 3, 0.5)
    shade(img, X % 4 == 0, 1.18)
    return np.clip(img, 0, 1), dark()


def cloth():
    """Tejido con rombo escalonado y franjas; se repite en los dos sentidos."""
    img = fill("#2f4a5a", 0.012, 43, 2)
    cx = (np.abs(X - 31.5) // 4).astype(int)
    cy = (np.abs(Y - 27.5) // 4).astype(int)
    far = cx + cy
    band = Y < 56
    paint(img, band & (far <= 6), "#b0a88e")
    paint(img, band & (far <= 5), "#8c6a3e")
    paint(img, band & (far <= 3), "#2f4a5a")
    paint(img, band & (far <= 1), "#c4b993")
    corner = ((31 - np.abs(X - 31.5)) // 4 + (27 - np.abs(Y - 27.5)) // 4).astype(int)
    paint(img, band & (corner <= 2), "#567564")
    paint(img, band & (corner <= 0), "#b0a88e")
    paint(img, (Y >= 56) & (Y < 58), "#b0a88e")
    paint(img, (Y >= 59) & (Y < 62), "#8c6a3e")
    shade(img, X % 2 == 0, 0.86)
    return img, dark()


def skylight():
    """Vidrio de lucernario: paños sucios, alguno cegado. Alumbra poco y frío."""
    img = fill("#5f8ca8", 0.01, 44, 2)
    glow = np.full((N, N), 0.8)
    rng = np.random.default_rng(44)
    for row in range(4):
        for column in range(8):
            pane = (Y // 16 == row) & (X // 8 == column)
            level = rng.choice((0.72, 0.92, 1.0, 1.0, 1.06))
            shade(img, pane, level)
    shade(img, Y % 16 > 11, 0.8)
    bars = (X % 8 == 0) | (Y % 16 == 0) | (X % 32 == 1)
    paint(img, bars, "#1a252d")
    glow[bars] = 0
    return img, glow


def fire():
    """Boca de la caldera: rejilla negra y brasa detrás. Nunca se apaga."""
    img = fill("#201812", 0.01, 45, 2)
    glow = dark()
    hole = (X >= 5) & (X < 59) & (Y >= 6) & (Y < 58)
    heat = np.clip(0.45 + (Y - 6) / 70 + 0.1 * np.sin(X * 0.55) * np.cos(Y * 0.3), 0.3, 1.1)
    heat = np.round(heat * 7) / 7
    ember = np.stack([heat, heat ** 1.7 * 0.62, heat ** 3 * 0.24], -1)
    img[hole] = np.clip(ember, 0, 1)[hole]
    glow[hole] = 1.0
    bars = hole & ((X % 9 < 3) | (Y % 26 < 3))
    paint(img, bars, "#1a120d")
    glow[bars] = 0
    bevel(img, 3, 4, 61, 60, 2.2, 0.5)
    return img, glow


def flywheel():
    """Volante de seis radios. Se usa en un octágono, con `disc`."""
    img = fill("#18232a", 0.01, 46, 2)
    dx, dy = X - 31.5, Y - 31.5
    r, a = np.hypot(dx, dy), np.arctan2(dy, dx)
    spoke = np.abs(np.sin(a * 3)) * r < 4.2
    paint(img, spoke & (r < 24), "#5f7a80")
    paint(img, (r >= 23) & (r < 32), "#728d92")
    paint(img, (r >= 23) & (r < 24.5), "#a3b8b8")
    shade(img, (r >= 30), 0.6)
    paint(img, r < 8, "#8fa5a6")
    paint(img, r < 3, "#18232a")
    return img, dark()


def roof_sheet():
    """Chapa acanalada del techo, con una costura y remaches."""
    img = fill("#2a3a42", 0.012, 47, 2)
    wave = np.array([1.35, 1.2, 1.0, 0.85, 0.65, 0.6, 0.8, 1.1])[X % 8]
    img = np.clip(img * wave[..., None], 0, 1)
    shade(img, Y == 0, 0.5)
    shade(img, Y == 1, 1.4)
    shade(img, (Y == 4) & (X % 16 == 1), 1.7)
    return img, dark()


TILES = {40: machine, 41: bobbins, 42: yarn, 43: cloth, 44: skylight, 45: fire, 46: flywheel,
         47: roof_sheet}
