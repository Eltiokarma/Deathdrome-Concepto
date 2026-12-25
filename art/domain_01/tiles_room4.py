"""Losetas de la sala 4 · Patio de vigilancia (56–63)."""
import numpy as np

from tiles_common import N, STEP, X, Y, bevel, dark, fill, paint, rgb, shade

# Letras de patio en 8 × 8, de trazo escalonado.
LETTERS = (
    ("00111100", "01111110", "11000011", "11000011", "11111111", "11111111", "11000011",
     "11000011"),
    ("11111100", "11111110", "11000011", "11111110", "11111110", "11000011", "11111110",
     "11111100"),
    ("00111111", "01111111", "11100000", "11000000", "11000000", "11100000", "01111111",
     "00111111"),
    ("11111100", "11111110", "11000111", "11000011", "11000011", "11000111", "11111110",
     "11111100"),
)


def letters():
    """Placa con las letras A B / C D, una por cuarto de loseta."""
    img = fill("#2a3a4a", 0.012, 56, 2)
    for index, rows in enumerate(LETTERS):
        x0, y0 = index % 2 * 32, index // 2 * 32
        glyph = np.array([[c == "1" for c in row] for row in rows]).repeat(3, 0).repeat(3, 1)
        mask = np.zeros((N, N), bool)
        mask[y0 + 4:y0 + 28, x0 + 4:x0 + 28] = glyph
        paint(img, mask, "#b9c8d4")
        worn = np.random.default_rng(57 + index).random((32, 32)).repeat(2, 0).repeat(2, 1)
        shade(img, mask & (worn > 0.86), 0.72)
        bevel(img, x0, y0, x0 + 32, y0 + 32, 1.5, 0.5)
    return img, dark()


def worn_paint():
    """Pintura vieja, gris azulada: líneas de formación, cables y mallas."""
    return fill("#8496a5", 0.03, 60, 4), dark()


def _window(guard):
    """Ventanal de la torre: luz de sodio, parteluces y, a veces, alguien que mira."""
    img = fill("#2a333d", 0.01, 58, 2)
    glow = dark()
    pane = (Y >= 5) & (Y < 59) & (X % 32 >= 3) & (X % 32 < 29)
    warm = np.clip(1.1 - Y / 110, 0.4, 1.1)
    img[pane] = np.clip(rgb("#ffb055") * warm[..., None], 0, 1)[pane]
    glow[pane] = (0.9 * warm)[pane]
    if guard:
        cx = X - 45
        body = ((np.abs(cx) < 3) & (Y >= 22) & (Y < 29)) | ((np.abs(cx) < 5) & (Y == 22))
        body |= (np.abs(cx) < 7 - (Y < 32) * 2) & (Y >= 29) & (Y < 59)
        body &= pane
        paint(img, body, "#1a1410")
        glow[body] = 0
    bar = pane & (Y >= 40) & (Y < 42)
    paint(img, bar, "#2a333d")
    glow[bar] = 0
    return img, glow


def window():
    return _window(False)


def window_guard():
    return _window(True)


def exit_sign():
    """Salida: flechas escalonadas verdes que bajan."""
    img = fill("#15212b", 0.01, 61, 2)
    ax = np.abs(X - 31.5)
    arrow = ((Y + (ax // 4).astype(int) * 4) % 32 < 10) & (ax < 24)
    paint(img, arrow, "#3aa866")
    glow = dark()
    glow[arrow] = 0.8
    return img, glow


def truss():
    """Viga de celosía: cordones claros y aspas sobre fondo de noche."""
    img = fill("#111a23", 0.01, 62, 2)
    cross = (np.abs((X % 32) - Y / 2) < 2.5) | (np.abs(31 - (X % 32) - Y / 2) < 2.5)
    paint(img, cross, "#5d7284")
    paint(img, (Y < 10) | (Y >= 54) | (X % 32 < 3), "#6f8698")
    shade(img, (Y == 9) | (Y == 63), 0.5)
    shade(img, (Y == 0) | (Y == 54), 1.4)
    return img, dark()


def floodlight():
    """Reflector: lente escalonada en su caja."""
    img = fill("#1c2733", 0.01, 63, 2)
    cx, cy = np.abs(X - 31.5) // 4, np.abs(Y - 31.5) // 4
    lens = cx + cy < 9
    glow = dark()
    paint(img, lens, "#ffe2b0")
    paint(img, cx + cy < 6, "#fff6e4")
    glow[lens] = 1
    bevel(img, 0, 0, 64, 64, 1.6, 0.5)
    return img, glow


def dado():
    """Zócalo de patio: pintura verde apagada que termina en gradas, y hormigón encima."""
    img = fill("#47555f", 0.018, 64, 2)
    level = np.array(STEP)[(X // 4) % 16]
    green = Y >= 26 - level * 6
    paint(img, green, "#2f4a45")
    grain = fill("#2f4a45", 0.018, 65, 2)
    img[green] = grain[green]
    paint(img, green & ~np.roll(green, 1, 0), "#6f8f88")
    shade(img, green & (Y >= 56), 0.7)
    shade(img, X == 0, 0.7)
    return img, dark()


TILES = {
    56: letters, 57: worn_paint, 58: window, 59: window_guard, 60: exit_sign, 61: truss,
    62: floodlight, 63: dado,
}
