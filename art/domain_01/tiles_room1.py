"""Losetas de la sala 1 (32–39): números pintados, panel de conteo y piso de formación."""
from tiles_common import N, X, Y, bevel, dark, fill, floor_slab, paint, shade

FONT = {
    "0": "01110 10001 10011 10101 11001 10001 01110", "1": "00100 01100 00100 00100 00100 00100 01110",
    "2": "01110 10001 00001 00110 01000 10000 11111", "3": "11110 00001 00001 01110 00001 00001 11110",
    "4": "00010 00110 01010 10010 11111 00010 00010", "5": "11111 10000 11110 00001 00001 10001 01110",
    "6": "01110 10000 10000 11110 10001 10001 01110", "7": "11111 00001 00010 00100 01000 01000 01000",
    "8": "01110 10001 10001 01110 10001 10001 01110", "9": "01110 10001 10001 01111 00001 00001 01110",
}


def digits():
    """Máscara de 4 × 4 casillas de 16 px con los dígitos 0–9 al doble de tamaño."""
    mask = X < 0
    for index in range(10):
        left, top = index % 4 * 16 + 3, index // 4 * 16 + 1
        for r, row in enumerate(FONT[str(index)].split()):
            for c, on in enumerate(row):
                if on == "1":
                    mask |= (X // 2 == (left + c * 2) // 2) & (Y // 2 == (top + 1 + r * 2) // 2)
    return mask


def painted_digits():
    """Números pintados a plantilla sobre placa oscura."""
    img = fill("#1c2834", 0.02, 71, 2)
    paint(img, digits(), "#a9b8c2")
    return img, dark()


def led_digits():
    """Dígitos encendidos del panel de conteo (sodio, no rojo: el rojo es de la Purga)."""
    img = fill("#0b0f14", 0.01, 72, 2)
    glow = dark()
    mask = digits()
    paint(img, mask, "#ffb35a")
    glow[mask] = 1.0
    return img, glow


def formation():
    """Losa con las marcas donde se para cada preso: cuatro cuadros y su línea."""
    img, glow = floor_slab()
    line = (abs(X - 32) < 1) & (Y % 8 < 5)
    shade(img, line, 1.35)
    for cx in (16, 48):
        for cy in (16, 48):
            edge = (abs(X - cx) <= 5) & (abs(Y - cy) <= 5) & ((abs(X - cx) > 3) | (abs(Y - cy) > 3))
            shade(img, edge, 1.45)
    return img, glow


def cell_block():
    """Paño de muro entre celdas: panel hundido con dos remaches y una línea de altura."""
    img = fill("#34414e", 0.02, 74, 2)
    bevel(img, 2, 2, N - 2, N - 2, 0.7, 1.3)
    shade(img, abs(Y - 40) < 2, 1.25)
    return img, dark()


TILES = {32: painted_digits, 33: led_digits, 34: formation, 35: cell_block}
