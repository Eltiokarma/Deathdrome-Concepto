"""Materiales propios de cada zona del Dominio 1. Mismas reglas que `surfaces.py`: 1024 px por
loseta de 4 m, relieve en metros y todo periódico, salvo letreros y frentes de celda, que se
ponen enteros o por cuartos.
"""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

from surfaces import (N, X, Y, bite, blocks, blur, cells, concrete, drips, finish, mix, noise,
                      rgb, rusted, step, worn_edges)


# --- Dibujo -----------------------------------------------------------------------------------
def shape(paint, soft=0.8, big=2):
    """Máscara 0–1 dibujada al doble. `paint(draw, k)` recibe el lápiz y la escala."""
    image = Image.new("L", (N * big, N * big), 0)
    paint(ImageDraw.Draw(image), big)
    if soft:
        image = image.filter(ImageFilter.GaussianBlur(soft * big))
    return np.asarray(image.resize((N, N), Image.BOX), np.float32) / 255


def halo(mask, radius):
    return np.clip(blur(mask, radius), 0, 1)


def boxes(*items, soft=0.8):
    """Rectángulos (x0, y0, x1, y1) en píxeles."""
    def paint(draw, k):
        for x0, y0, x1, y1 in items:
            draw.rectangle((x0 * k, y0 * k, x1 * k - 1, y1 * k - 1), 255)
    return shape(paint, soft)


def polygons(*items, soft=0.8):
    def paint(draw, k):
        for points in items:
            draw.polygon([(x * k, y * k) for x, y in points], 255)
    return shape(paint, soft)


def text(items, size, gap=14):
    """Letras de plantilla: (texto, x, y) del centro, con los puentes de la plantilla."""
    def paint(draw, k):
        font = ImageFont.load_default(size * k)
        for char, x, y in items:
            draw.text((x * k, y * k), char, 255, font, anchor="mm",
                      stroke_width=max(1, size * k // 26))
            if gap:
                draw.rectangle(((x - gap / 2) * k, (y - size) * k, (x + gap / 2) * k,
                                (y + size) * k), 0)
    return shape(paint, 1.0)


def joints(axis, period, width=3.0, wobble=0.0):
    gap = np.abs((axis + period / 2) % period - period / 2) + wobble
    return 1 - step(width * 0.5, width * 1.7, gap)


def chakana_at(cx, cy, r):
    a, b = r, r / 3
    return [[(cx - b, cy - a), (cx + b, cy - a), (cx + b, cy + a), (cx - b, cy + a)],
            [(cx - a, cy - b), (cx + a, cy - b), (cx + a, cy + b), (cx - a, cy + b)],
            [(cx - 2 * b, cy - 2 * b), (cx + 2 * b, cy - 2 * b), (cx + 2 * b, cy + 2 * b),
             (cx - 2 * b, cy + 2 * b)]]


# --- Hormigón, piedra y piso ------------------------------------------------------------------
def formwork():
    """Hormigón de encofrado: la veta de cada tabla quedó marcada. Junta cada 2 m y amarres."""
    board = 64
    index = (X // board).astype(int)
    rng = np.random.default_rng(1001)
    tone, lift = rng.uniform(0.9, 1.08, 16)[index], rng.uniform(-1, 1, 16)[index]
    shift = rng.integers(0, N, 16)[index]
    vein = noise(1002, 2, 300, 0.7)
    fiber = blur(noise(1003, 40, 500, 0.1), 0.5)
    column = X.astype(int)
    row = (Y.astype(int) + shift) % N
    streak = np.repeat(noise(1004, 20, 500, 0.3)[:1], N, 0)
    grain = 0.6 * streak + 0.4 * vein[row // 6 % N, column] + 0.2 * fiber
    seam = joints(X, board, 1.6)
    joint = np.maximum(joints(X, 512, 3.5), joints(Y, 512, 3.5))
    height = 0.0016 * grain + 0.0022 * lift - 0.004 * seam - 0.012 * joint
    holes = np.zeros((N, N), np.float32)
    for cx in (96, 416, 608, 928):
        for cy in (112, 400, 624, 912):
            holes = np.maximum(holes, 1 - step(9, 13, np.hypot(X - cx, Y - cy)))
    height -= 0.03 * holes
    pores = step(2.0, 2.8, noise(1005, 60, 260, 0.3))
    height -= 0.003 * pores
    color = rgb("#83888b") * (tone * (1 + 0.05 * grain))[..., None]
    color = color * (1 - 0.35 * joint - 0.12 * seam - 0.7 * holes)[..., None]
    stain = drips(1006, 0.45, 0.45)
    color = mix(color, color * rgb("#7a6a58") * 1.3, stain * 0.55)
    return finish(color, height, 0.80 + 0.04 * grain)


def basalt():
    """Basalto pulido en losas de 2 m con filo de bronce: el piso del hub."""
    broad, vein = noise(1020, 2, 60, 1.2), noise(1021, 3, 90, 0.9)
    crack = 1 - step(0.02, 0.10, np.abs(vein))
    speck = step(1.9, 2.6, noise(1022, 90, 400, 0.2))
    color = rgb("#2f363b") * (1 + 0.13 * broad)[..., None]
    color = mix(color, rgb("#59656c"), crack * 0.35 * step(0.1, 1.2, noise(1023, 1, 8, 1.0)))
    color = mix(color, rgb("#7e8b91"), speck * 0.35)
    inlay = np.maximum(joints(X, 512, 5.5), joints(Y, 512, 5.5))
    worn = step(0.5, 1.8, noise(1024, 6, 160, 0.9))
    color = mix(color, rgb("#a47d48"), inlay * (1 - 0.6 * worn))
    scuff = step(0.9, 2.0, noise(1025, 3, 120, 1.0))
    rough = 0.27 + 0.05 * broad + 0.22 * scuff
    return finish(color, 0.0004 * noise(1026, 30, 300, 0.4) - 0.002 * inlay * worn, rough,
                  inlay * 0.85 * (1 - 0.6 * worn))


def limestone():
    """Caliza clara de la nave, en losas de 2 × 1 m a tresbolillo, lisa de tanta pisada."""
    rows, rh = 4, N / 4
    row = (Y // rh).astype(int)
    shifted = (X + (row % 2) * 256) % N
    column = (shifted // 512).astype(int)
    tone = np.random.default_rng(1040).uniform(0.9, 1.08, (rows, 2))[row, column]
    wob = noise(1041, 6, 90, 0.9) * 0.8
    seam = np.maximum(joints(shifted, 512, 3.2, wob), joints(Y, rh, 3.2, wob))
    broad, bed = noise(1042, 2, 50, 1.2), noise(1043, 30, 300, 0.5)
    fossil = step(1.9, 2.4, noise(1044, 20, 110, 0.6))
    color = rgb("#b5ae9f") * (tone * (1 + 0.07 * broad + 0.03 * bed))[..., None]
    color = mix(color, rgb("#8f8877"), fossil * 0.5)
    color = color * (1 - 0.55 * seam)[..., None]
    dirt = step(0.6, 2.0, noise(1045, 3, 60, 1.1))
    color = mix(color, rgb("#6f6a60"), dirt * 0.35)
    height = -0.007 * seam - 0.002 * fossil + 0.0012 * broad
    return finish(color, height, 0.50 - 0.06 * broad + 0.2 * dirt)


def coffers():
    """Hilada de la bóveda: casetones escalonados de 2 m en la misma caliza."""
    dx, dy = np.abs(X % 512 - 256), np.abs(Y % 512 - 256)
    far = np.maximum(dx, dy)
    height = sum(0.05 * step(edge - 3, edge + 3, far) for edge in (96, 146, 196))
    seam = np.maximum(joints(X, 512, 3.5), joints(Y, 512, 3.5))
    height -= 0.012 * seam
    broad, bed = noise(1050, 2, 50, 1.2), noise(1051, 40, 400, 0.4)
    color = rgb("#a9a498") * (0.62 + 2.5 * height + 0.05 * broad + 0.03 * bed)[..., None]
    color = color * (1 - 0.35 * drips(1052, 0.35))[..., None]
    return finish(color, height + 0.0008 * bed, 0.78)


def dry_stone():
    """Muro de andén: piedras sin mortero, liquen y pasto en las rendijas. Lo que se lee de
    lejos es el bloque: cada uno sale, se inclina y se aclara distinto; el detalle va al filo."""
    count = 90
    edge, which, dx, dy = blocks(
        1060, count, Y + 9 * noise(1090, 2, 9, 1.2) + 1.6 * noise(1091, 14, 70, 0.8),
        X + 9 * noise(1092, 2, 9, 1.2) + 1.6 * noise(1093, 14, 70, 0.8))
    rng = np.random.default_rng(1062)
    tone, warm = rng.uniform(0.68, 1.22, count)[which], rng.random(count)[which]
    lift, way = rng.uniform(-1, 1, count)[which], rng.uniform(0, 2 * np.pi, count)
    fall, order = rng.uniform(0.35, 1, count)[which], rng.permutation(count)[which]
    body, inside = step(2, 9, edge), step(4, 42, edge)
    # Unos salen, otros se hunden; 14 son cuenco y 16 tienen panza.
    turn = (dx * np.cos(way[which]) + dy * np.sin(way[which])) / 100
    form = 0.010 * lift + 0.03 * fall * np.clip(turn, -1.2, 1.2)
    form += 0.010 * inside * ((order >= 14) & (order < 30)) - 0.012 * inside * (order < 14)
    height = blur(body * (0.05 + form), 1.5)
    # El filo se rompe a tramos, nunca entero.
    ring = body * (1 - step(6, 22, edge)) * step(0, 0.9, noise(1094, 3, 14, 1.0)) * 1.3
    height = mix(height, bite(height, blur(noise(1095, 30, 160, 0.6), 1.0), 7),
                 np.clip(ring, 0, 1))
    pick, broad = noise(1063, 40, 300, 0.5), noise(1064, 5, 60, 1.1)
    coarse = rng.uniform(0.15, 1, count)[which]
    pits = step(1.5, 2.3, noise(1096, 40, 140, 0.4)) * step(-0.3, 1, noise(1097, 3, 14, 1.0))
    height += body * (0.0024 * broad + (0.0007 * pick - 0.004 * pits) * coarse)
    color = mix(rgb("#857b6d"), rgb("#988366"), warm) * (tone * (1 + 0.05 * pick
                                                               + 0.06 * broad))[..., None]
    lichen = step(1.0, 1.8, noise(1065, 6, 90, 0.9)) * body
    color = mix(color, rgb("#a79c59"), lichen * 0.55)
    grass = step(0.6, 1.5, noise(1066, 6, 200, 0.7)) * (1 - step(1, 6, edge))
    color = mix(mix(rgb("#29251f"), color, step(1, 6, edge)), rgb("#867d40"), grass)
    way = rng.uniform(0, 2 * np.pi, count)
    slope = (0.33 * np.sqrt(rng.uniform(0.1, 1, count)))[which] * blur(body, 1.0)
    return finish(color, height, 0.9, cavity=0.6,
                  lean=(slope * np.cos(way[which]), slope * np.sin(way[which])))


def pitch():
    """Cancha: pasto ralo del altiplano, pelado donde más se corre."""
    blade = noise(1070, 90, 512, 0.0)
    tuft = noise(1071, 10, 90, 0.7)
    bare = step(0.3, 1.3, noise(1072, 2, 40, 1.1) + 0.3 * tuft)
    green = mix(rgb("#4e6a34"), rgb("#8b8f4a"), step(-1, 1.6, noise(1073, 4, 120, 0.8)))
    green = green * (1 + 0.16 * blade + 0.10 * tuft)[..., None]
    soil = rgb("#80684c") * (1 + 0.08 * blade + 0.08 * tuft)[..., None]
    color = mix(green, soil, bare)
    height = (0.010 * tuft + 0.006 * np.abs(blade)) * (1 - bare) + 0.003 * tuft
    return finish(color, height, 0.94, cavity=0.6)


def ichu():
    """Tierra de andén en surcos, con matas de ichu seco."""
    wave = np.cos(2 * np.pi * (Y / 256 + 0.03 * noise(1080, 2, 12, 1.0)))
    clod = noise(1081, 12, 260, 0.7)
    tuft = step(1.0, 1.7, noise(1082, 8, 60, 0.6) + 0.5 * wave)
    blade = noise(1083, 90, 512, 0.0)
    soil = mix(rgb("#4b3829"), rgb("#7a5d40"), 0.5 + 0.5 * wave) * (1 + 0.12 * clod)[..., None]
    straw = mix(rgb("#75613a"), rgb("#8d774a"), step(-1, 1, blade))
    color = mix(soil, straw, tuft * (0.45 + 0.30 * step(-0.6, 0.8, blade)))
    return finish(color, 0.03 * wave + 0.006 * clod + 0.03 * tuft, 0.95)


def water():
    """Fondo del estanque: baldosa celeste con sarro. El agua la pone el juego encima."""
    seam = np.maximum(joints(X, 64, 1.8), joints(Y, 64, 1.8))
    tone = np.random.default_rng(1090).uniform(0.82, 1.1, (16, 16))
    tone = tone[(Y // 64).astype(int), (X // 64).astype(int)]
    scale = step(0.4, 1.6, noise(1091, 3, 90, 1.0))
    color = mix(rgb("#4f9aa6") * tone[..., None], rgb("#cfd6cc"), scale * 0.45)
    color = mix(color, rgb("#37545a"), seam * 0.7)
    return finish(color, -0.003 * seam, 0.12 + 0.3 * scale)


def dado():
    """Zócalo verde de institución, pintado a mano en gradas; arriba, el hormigón."""
    color, height, rough = concrete(1100, "#8a8f90")
    col = np.minimum(X % 512, 512 - X % 512)
    top = 330 - 62 * np.floor(np.clip(col, 0, 255) / 64)
    ragged = noise(1101, 10, 200, 0.7) * 2.5
    coat = step(-3, 3, Y - top + ragged)
    worn = step(1.0, 1.6, noise(1102, 8, 180, 0.8) + 0.9 * step(860, 1010, Y))
    paint = rgb("#3f7156") * (1 + 0.06 * noise(1103, 3, 60, 1.1))[..., None]
    line = step(-3, 3, Y - top + 14) * (1 - coat)
    color = mix(color, paint, coat * (1 - 0.85 * worn))
    color = mix(color, rgb("#d8d2b8"), line * 0.8)
    color = color * (1 - 0.35 * drips(1104, 0.3))[..., None]
    return finish(color, height + 0.0008 * coat * (1 - worn), rough - 0.38 * coat * (1 - worn))


def greca():
    """Greca de gradas labrada en la piedra: dos por loseta."""
    stairs = np.array([0, 0, 1, 1, 2, 2, 3, 3, 3, 3, 2, 2, 1, 1, 0, 0])
    level = stairs[(X // 32).astype(int) % 16]
    up = step(-4, 4, Y - (752 - 170 * level)) * (1 - step(876, 884, Y))
    rail = np.maximum(step(50, 58, Y) * (1 - step(108, 116, Y)),
                      step(914, 922, Y) * (1 - step(972, 980, Y)))
    raised = np.maximum(up * step(176, 184, Y), rail)
    soft, pick = blur(raised, 2.0), noise(1110, 40, 300, 0.5)
    broad = noise(1111, 3, 50, 1.1)
    color = mix(rgb("#4b4f52"), rgb("#9b9a93"), soft) * (1 + 0.05 * pick + 0.06 * broad)[..., None]
    color = color * (1 - 0.3 * drips(1112, 0.35))[..., None]
    return finish(color, 0.035 * soft + 0.0012 * pick, 0.8 - 0.08 * soft)


def chakana():
    """Losa con la cruz escalonada embutida en bronce."""
    cross = polygons(*chakana_at(512, 512, 400))
    inner = polygons(*chakana_at(512, 512, 366))
    eye = 1 - step(92, 98, np.hypot(X - 512, Y - 512))
    ring = np.clip(cross - inner, 0, 1)
    broad, bed = noise(1120, 2, 50, 1.2), noise(1121, 30, 300, 0.5)
    color = rgb("#3a4146") * (1 + 0.1 * broad)[..., None]
    color = mix(color, rgb("#a9a394") * (1 + 0.07 * broad + 0.04 * bed)[..., None], inner)
    worn = step(0.7, 1.8, noise(1122, 6, 160, 0.9))
    metal = np.maximum(ring, eye)
    color = mix(color, rgb("#b08748"), metal * (1 - 0.5 * worn))
    seam = np.maximum(joints(X, N, 6), joints(Y, N, 6))
    color = color * (1 - 0.6 * seam)[..., None]
    return finish(color, 0.004 * metal - 0.008 * seam, mix(0.36 + 0.05 * bed, 0.3, metal),
                  metal * 0.85)


def bronze():
    """Bronce pulido por el roce, con verdín en las rayas."""
    brush = noise(1125, 60, 500, 0.2) * 0.5 + noise(1126, 3, 60, 1.0) * 0.5
    green = step(1.1, 2.0, noise(1127, 5, 160, 0.9))
    color = rgb("#b98a48") * (1 + 0.08 * brush)[..., None]
    color = mix(color, rgb("#5f8a76"), green * 0.7)
    return finish(color, 0.0004 * brush, 0.30 + 0.05 * brush + 0.35 * green, 0.9 * (1 - green))


# --- Metal y taller ---------------------------------------------------------------------------
def louvers():
    """Rejilla de ventilación."""
    phase = (Y % 128) / 128
    blade = step(0.0, 0.62, phase) * (1 - step(0.62, 0.68, phase))
    frame = 1 - step(26, 30, np.minimum(np.minimum(X, N - X), np.minimum(Y, N - Y)))
    height = np.maximum(0.05 * blade, 0.055 * frame)
    color = mix(rgb("#15181a"), rgb("#6b757b"), np.maximum(blade, frame))
    color = color * (1 + 0.07 * noise(1130, 4, 90, 1.0))[..., None]
    return finish(*rusted(color, height, 0.5, 0.7, 1131, -0.1))


def ribs():
    """Techo de viguetas: nervio cada 2 m y tabla de encofrado."""
    color, height, rough = concrete(1140, "#6e747a")
    rib = joints(X, 512, 36)
    height = height + 0.10 * blur(rib, 3)
    boards = joints(Y, 128, 1.5)
    color = color * (0.72 + 0.4 * rib - 0.12 * boards)[..., None]
    return finish(color, height - 0.003 * boards, rough)


def machine():
    """Costado de máquina: chapa verde de taller, registro atornillado, reloj y palancas."""
    paint = np.broadcast_to(rgb("#3e6a5b"), (N, N, 3)).copy()
    paint *= (1 + 0.05 * noise(1150, 3, 50, 1.1))[..., None]
    door, inset = boxes((70, 90, 660, 700)), boxes((96, 116, 634, 674))
    slats = boxes(*[(150, 190 + 62 * k, 580, 220 + 62 * k) for k in range(7)])
    base = boxes((0, 800, N, N))
    height = 0.014 * door - 0.006 * inset - 0.03 * slats + 0.03 * base
    bolts = np.zeros((N, N), np.float32)
    for cx, cy in [(84, 104), (646, 104), (84, 686), (646, 686), (365, 104), (365, 686)] + [
            (64 + 128 * k, 850) for k in range(8)]:
        bolts = np.maximum(bolts, 1 - step(11, 14, np.hypot(X - cx, Y - cy)))
    height += 0.012 * bolts
    far = np.hypot(X - 835, Y - 230)
    dial, bezel = 1 - step(100, 104, far), 1 - step(126, 130, far)
    height += 0.03 * (bezel - dial)
    marks = np.zeros((N, N), np.float32)
    turn = np.arctan2(Y - 230, X - 835)
    marks = (np.abs((turn / (np.pi / 6) + 0.5) % 1 - 0.5) < 0.06) * step(74, 78, far) * dial
    needle = polygons([(828, 238), (842, 224), (900, 160)])
    levers = boxes(*[(735 + 80 * k, 420, 765 + 80 * k, 690) for k in range(3)])
    knobs = boxes(*[(722 + 80 * k, y, 778 + 80 * k, y + 54) for k, y in enumerate((460, 560, 500))])
    height += -0.02 * levers + 0.05 * knobs
    edges = worn_edges(height, 0.004)
    chips = step(1.5, 1.9, noise(1151, 10, 160, 0.8) + edges)
    color = mix(paint, rgb("#83898a"), chips)
    color = mix(color, rgb("#141617"), np.maximum(slats, levers * (1 - knobs)))
    color = mix(color, rgb("#a8392b"), knobs)
    color = mix(color, rgb("#a98a4c"), np.clip(bezel - dial, 0, 1))
    color = mix(color, rgb("#e9e2cc"), dial)
    color = mix(color, rgb("#1c1d1e"), np.maximum(marks, needle))
    grease = step(0.6, 1.8, noise(1152, 3, 50, 1.2)) * step(620, 900, Y)
    color = color * (1 - 0.45 * grease)[..., None]
    metal = np.clip(chips * 0.8 + (bezel - dial) * 0.8, 0, 1)
    out = rusted(color, height, 0.46 - 0.15 * grease, metal, 1153, -0.5, edges * 0.5)
    made = finish(*out)
    made["glow"] = np.broadcast_to(0.25 * dial * (1 - marks) * (1 - needle), (N, N))
    return made


WOOLS = ["#d9cfb4", "#35618c", "#c98a35", "#8d2f2b", "#4c7a5b", "#b9b3a3"]


def bobbins():
    """Estante de bobinas, cuatro por fila: carrete de madera y lana teñida."""
    cell = 256
    bx, by = X % cell, Y % cell
    index = ((X // cell).astype(int) + 4 * (Y // cell).astype(int))
    pick = np.random.default_rng(1160).permutation(16)[index] % 6
    around = np.clip(1 - ((bx - 128) / 84) ** 2, 0, 1) ** 0.5
    cone = np.clip(1 - ((bx - 128) / 96) ** 2, 0, 1) ** 0.5
    wool = step(50, 56, by) * (1 - step(200, 206, by)) * step(0.02, 0.2, around)
    spool = np.maximum(step(34, 38, by) * (1 - step(52, 56, by)),
                       step(200, 204, by) * (1 - step(220, 224, by))) * step(0.02, 0.2, cone)
    shelf = step(226, 230, by)
    thread = np.sin((by + 6 * np.sin(bx / 30)) * np.pi / 4)
    height = 0.10 * around * wool + 0.115 * cone * spool + 0.12 * shelf + 0.003 * thread * wool
    tones = np.array([rgb(c) for c in WOOLS])[pick]
    color = np.broadcast_to(rgb("#14100d"), (N, N, 3)).copy()
    color = mix(color, tones * ((0.45 + 0.6 * around) * (1 + 0.12 * thread))[..., None], wool)
    color = mix(color, rgb("#a47a4b") * (0.5 + 0.55 * cone)[..., None], spool)
    color = mix(color, rgb("#59646a") * (1 + 0.07 * noise(1161, 4, 90, 1.0))[..., None], shelf)
    return finish(color, height, mix(0.92, 0.5, shelf), shelf * 0.6, cavity=0.5)


def yarn():
    """Hilos tensos a lo largo de V: urdimbre, y vuelta de bobina si se gira."""
    thread = 16
    index = (X // thread).astype(int)
    across = (X % thread) / thread * 2 - 1
    round_ = np.sqrt(np.clip(1 - across ** 2, 0, 1))
    twist = np.sin((Y + X * 1.5) * 2 * np.pi / 32)
    tone = np.random.default_rng(1170).uniform(0.8, 1.12, 64)[index]
    fuzz = noise(1171, 80, 500, 0.1)
    color = rgb("#cfc5ac") * ((0.42 + 0.62 * round_) * tone * (1 + 0.07 * twist
                                                               + 0.06 * fuzz))[..., None]
    return finish(color, 0.012 * round_ + 0.0012 * twist, 0.93, cavity=0.4)


def cloth():
    """Tejido de telar: rombos escalonados con la trama a la vista."""
    count = 128
    size = N / count
    tx, ty = (X // size).astype(int), (Y // size).astype(int)
    dx, dy = np.abs(tx % 64 - 31.5) // 3, np.abs(ty % 64 - 31.5) // 3
    ring = (dx + dy).astype(int)
    palette = ["#e3d6b5", "#b5442f", "#b5442f", "#1f3b57", "#d99a3e", "#d99a3e", "#1f3b57",
               "#1f3b57", "#2f6f6b", "#e3d6b5", "#b5442f", "#1f3b57"]
    color = np.array([rgb(c) for c in palette])[np.minimum(ring, len(palette) - 1)]
    over = (tx + ty) % 2
    fx, fy = X % size / size - 0.5, Y % size / size - 0.5
    bulge = np.where(over, 1 - (2 * fy) ** 2, 1 - (2 * fx) ** 2)
    tone = np.random.default_rng(1180).uniform(0.86, 1.1, (count, count))[ty, tx]
    color = color * ((0.72 + 0.32 * bulge) * tone)[..., None]
    fold = noise(1181, 1, 6, 1.0)
    return finish(color, 0.004 * bulge + 0.012 * fold, 0.94, cavity=0.4)


def skylight():
    """Lucernario: paños de vidrio sucio, alguno roto y tapado con cartón."""
    pw, ph = 128, 256
    px, py = X % pw, Y % ph
    index = ((X // pw).astype(int), (Y // ph).astype(int))
    rng = np.random.default_rng(1190)
    tone = rng.uniform(0.45, 1.0, (4, 8))[index[1], index[0]]
    blind = (rng.random((4, 8)) > 0.88)[index[1], index[0]]
    edge = np.minimum(np.minimum(px, pw - px), np.minimum(py, ph - py))
    glass = step(6, 9, edge)
    dirt = step(-0.4, 1.6, noise(1191, 3, 90, 1.0) + (1 - step(8, 40, edge)))
    sky = mix(rgb("#5f97a8"), rgb("#2d4b58"), dirt * 0.75) * tone[..., None]
    sky = np.where(blind[..., None], rgb("#6b5a43") * 0.8, sky)
    color = mix(rgb("#30383a"), sky, glass)
    lit = glass * tone * (1 - 0.7 * dirt) * (1 - blind) * 0.55
    return finish(color, 0.02 * (1 - glass), mix(0.5, 0.18 + 0.4 * dirt, glass), 0, lit)


def sheet():
    """Calamina ondulada con traslape, clavos y óxido."""
    wave = np.sin(2 * np.pi * X / 64)
    lap = step(0, 4, Y) * (1 - step(16, 20, Y))
    height = 0.018 * wave + 0.006 * lap
    nails = np.zeros((N, N), np.float32)
    for cx in range(16, N, 128):
        nails = np.maximum(nails, 1 - step(6, 8, np.hypot(X - cx, Y - 60)))
    broad = noise(1200, 2, 60, 1.1)
    color = rgb("#6f7a7c") * (1 + 0.08 * broad + 0.10 * wave)[..., None]
    color = mix(color, rgb("#3a3f41"), nails)
    return finish(*rusted(color, height + 0.008 * nails, 0.48 + 0.06 * broad, 0.75, 1201, 0.05))


def truss():
    """Celosía: cordones y aspas de ángulo sobre el vacío."""
    lines = []
    for k in range(2):
        a, b = 512 * k, 512 * (k + 1)
        for (x0, y0), (x1, y1) in (((a, 90), (b, 934)), ((b, 90), (a, 934))):
            lines.append([(x0 - 34, y0), (x0 + 34, y0), (x1 + 34, y1), (x1 - 34, y1)])
    bars = polygons(*lines)
    chords = boxes((0, 0, N, 130), (0, 894, N, N), (0, 0, 40, N), (472, 0, 552, N), (984, 0, N, N))
    solid = np.maximum(bars, chords)
    bolts = np.zeros((N, N), np.float32)
    for cx in (0, 512, N):
        for cy in (64, 960):
            bolts = np.maximum(bolts, 1 - step(20, 24, np.hypot(X - cx, Y - cy)))
    height = 0.03 * bars + 0.05 * chords + 0.012 * bolts
    color = mix(rgb("#0c1013"), rgb("#7c868b") * (1 + 0.07 * noise(1210, 4, 90, 1.0))[..., None],
                solid)
    return finish(*rusted(color, height, 0.5, 0.7 * solid, 1211, -0.2))


def tank_plate():
    """Plancha remachada del tanque: junta vertical y horizontal, óxido que chorrea."""
    height = np.zeros((N, N), np.float32)
    band = np.maximum(joints(X, 1024, 34), joints(Y, 512, 30))
    height += 0.010 * band
    rivets = np.zeros((N, N), np.float32)
    for off in (-20, 20):
        cx, cy = (X + 32) % 64 - 32, (Y - off) % 512
        rivets = np.maximum(rivets, 1 - step(7, 11, np.hypot(cx, np.minimum(cy, 512 - cy))))
        cx, cy = (X - off) % 1024, (Y + 32) % 64 - 32
        rivets = np.maximum(rivets, 1 - step(7, 11, np.hypot(np.minimum(cx, 1024 - cx), cy)))
    height += 0.012 * rivets + 0.004 * noise(1220, 2, 10, 1.2)
    broad = noise(1221, 3, 60, 1.1)
    paint = rgb("#4c7f8a") * (1 + 0.06 * broad)[..., None]
    edges = worn_edges(height, 0.004)
    out = rusted(paint, height, 0.45 + 0.05 * broad, 0.25, 1222, 0.35, edges)
    return finish(*out)


# --- Celdas, barandas y letreros ----------------------------------------------------------------
def _front(seed=1300):
    """Frente de 4 × 3 m con dos celdas de 2 m. Devuelve (color, relieve, rugosidad, hueco)."""
    color, height, rough = concrete(seed, "#8d8b85")
    holes = boxes((72, 190, 440, 990), (584, 190, 952, 990))
    jamb = boxes((48, 160, 464, 1024), (560, 160, 976, 1024))
    lintel, sill = boxes((0, 0, N, 70)), boxes((0, 992, N, N))
    height = height + 0.03 * jamb - 0.16 * holes + 0.05 * lintel + 0.03 * sill
    plates = boxes((186, 92, 326, 146), (698, 92, 838, 146))
    height += 0.01 * plates
    color = mix(color, rgb("#5b6165") * (1 + 0.06 * noise(seed + 5, 6, 120, 0.9))[..., None],
                jamb * (1 - holes))
    number = text([("0417", 256, 119), ("0418", 768, 119)], 44, 0)
    color = mix(color, rgb("#22282c"), plates)
    color = mix(color, rgb("#d9d4c4"), number)
    grime = step(700, 1000, Y) * step(-0.2, 1.4, noise(seed + 6, 4, 80, 1.0))
    color = color * (1 - 0.4 * grime * (1 - holes))[..., None]
    color = color * (1 - 0.35 * drips(seed + 7, 0.35) * (1 - holes))[..., None]
    return color, height, rough, holes


def _bars(sides=(0, 1), gone=()):
    items = []
    for side in sides:
        x0 = 72 + 512 * side
        for k in range(8):
            x = x0 + 24 + k * 46
            if (side, k) in gone:
                items += [(x - 9, 190, x + 9, 190 + 90 + 37 * (k % 3)), (x - 9, 880, x + 9, 990)]
            else:
                items.append((x - 9, 190, x + 9, 990))
        for y in (430, 760):
            items.append((x0, y - 13, x0 + (368 if not gone else 110), y + 13))
        items.append((x0 + 300, 560, x0 + 362, 660))  # chapa de la cerradura
    return boxes(*items)


def _locked(color, height, rough, holes, inside, glow, bars):
    iron = rgb("#565d61") * (1 + 0.1 * noise(1310, 10, 200, 0.7))[..., None]
    color = mix(color, inside, holes)
    color = mix(color, iron, bars)
    height = height + 0.13 * bars * holes
    return finish(color, height, mix(rough, 0.45, bars), bars * 0.6, glow * holes * (1 - bars),
                  0.6)


def cells_dark():
    color, height, rough, holes = _front()
    bunk = boxes((90, 640, 420, 700), (90, 880, 420, 940), (610, 700, 930, 760))
    inside = mix(rgb("#090b0d"), rgb("#1d2225"), bunk * 0.9)
    inside = inside * (1.6 - Y / N)[..., None]
    return _locked(color, height, rough, holes, inside, 0, _bars())


def _person(cx, foot, tall, wide):
    head = tall * 0.14
    return lambda draw, k: (
        draw.ellipse([v * k for v in (cx - head * 0.45, foot - tall, cx + head * 0.45,
                                      foot - tall + head * 1.15)], 255),
        draw.rounded_rectangle([v * k for v in (cx - wide / 2, foot - tall + head * 1.2,
                                                cx + wide / 2, foot - tall * 0.42)],
                               wide * 0.3 * k, 255),
        draw.rectangle([v * k for v in (cx - wide * 0.36, foot - tall * 0.5, cx - wide * 0.05,
                                        foot)], 255),
        draw.rectangle([v * k for v in (cx + wide * 0.05, foot - tall * 0.5, cx + wide * 0.36,
                                        foot)], 255))


def cells_lit():
    """Quien sigue despierto: uno de pie contra la reja; en la otra, un foco y la cama."""
    color, height, rough, holes = _front()
    lamp = np.exp(-np.hypot(X - 256, Y - 260) / 260) + np.exp(-np.hypot(X - 768, Y - 260) / 260)
    warm = mix(rgb("#8a3f10"), rgb("#ffc070"), np.clip(lamp * 1.1, 0, 1))
    dark = np.maximum(shape(_person(330, 985, 640, 150), 2.0),
                      boxes((600, 800, 930, 850), (610, 850, 636, 985), (890, 850, 916, 985)))
    dark = np.maximum(dark, shape(_person(800, 830, 330, 130), 2.0))
    bulb = 1 - step(16, 22, np.minimum(np.hypot(X - 200, Y - 262), np.hypot(X - 768, Y - 262)))
    inside = mix(mix(warm, rgb("#2a1408"), dark), rgb("#fff2d0"), bulb)
    glow = np.clip(0.25 + 0.6 * lamp, 0, 1) * (1 - 0.9 * dark) + bulb
    return _locked(color, height, rough, holes, inside, glow, _bars())


def cells_odd():
    """El hueco en la hilera: a la izquierda, la reja reventada; a la derecha, tapiada."""
    color, height, rough, holes = _front()
    right = holes * (X > N / 2)
    rows = (Y // 50).astype(int)
    shifted = (X + (rows % 2) * 46) % 92
    seam = np.maximum(joints(shifted, 92, 4), joints(Y, 50, 4))
    tone = np.random.default_rng(1320).uniform(0.75, 1.15, (32, 16))
    tone = tone[rows, ((X + (rows % 2) * 46) // 92).astype(int)]
    wall = mix(rgb("#8a7f72") * tone[..., None], rgb("#4c463f"), seam)
    inside = np.broadcast_to(rgb("#070809"), (N, N, 3))
    made = _locked(mix(color, wall, right), height + right * (0.14 - 0.012 * seam), rough,
                   holes - right, inside, 0, _bars((0,), {(0, 3), (0, 4), (0, 5), (0, 6)}))
    return made


BLANKETS = ((3, 19, 27, "#a5382d", "#e0c98f"), (24, 34, 21, "#2f6a68", "#dcd3b4"),
            (42, 60, 25, "#c1812f", "#5a2523"))


def rail():
    """Baranda de 4 × 1 m. Mitad de arriba, sola; mitad de abajo, con mantas tendidas."""
    half = Y % 512
    bars = np.maximum(joints(X + 20, 64, 7), np.maximum(step(0, 3, half) * (1 - step(58, 62, half)),
                      np.maximum(step(236, 240, half) * (1 - step(264, 268, half)),
                                 step(470, 474, half))))
    color = mix(rgb("#0b0d0f"), rgb("#6c767b") * (1 + 0.08 * noise(1330, 6, 160, 0.8))[..., None],
                bars)
    height, rough = 0.05 * bars, mix(0.9, 0.42, bars)
    metal = bars * 0.6
    weave = np.sin(X * np.pi / 4) * np.sin(Y * np.pi / 4)
    for x0, x1, low, base, accent in BLANKETS:
        a, b, top, end = x0 * 16, x1 * 16, 520, 512 + low * 16
        body = boxes((a, top, b, end), soft=1.2)
        fringe = boxes(*[(x, end, x + 7, end + 26) for x in range(a + 4, b - 6, 14)])
        v = (Y - top) / (end - top)
        stripes = (np.abs(v - 0.2) < 0.045) | (np.abs(v - 0.82) < 0.045) | (np.abs(v - 0.88) < 0.012)
        step_y = np.abs(v - 0.5) * (end - top) / 16
        step_x = np.abs((X - a) % 96 - 48) / 16
        diamond = (np.floor(step_x) + np.floor(step_y)) < 3
        tone = mix(rgb(base), rgb(accent), (stripes | diamond).astype(np.float32))
        fold = np.sin((X - a) / 26.0 + 0.8 * v)
        tone = tone * (0.9 + 0.14 * fold + 0.06 * weave)[..., None]
        cloth_ = np.maximum(body, fringe * 0.9)
        color = mix(color, tone, cloth_)
        height = mix(height, 0.075 + 0.012 * fold + 0.001 * weave, cloth_)
        rough, metal = mix(rough, 0.95, cloth_), metal * (1 - cloth_)
    return finish(color, height, rough, metal, cavity=0.5)


def stencil():
    """0–9 a plantilla sobre hormigón: cuatro por fila, en casillas de 1/4."""
    color, height, rough = concrete(1340, "#7f8588")
    ink = text([(str(d), d % 4 * 256 + 128, d // 4 * 256 + 128) for d in range(10)], 270, 16)
    worn = step(0.9, 1.6, noise(1341, 8, 200, 0.8))
    color = mix(color, rgb("#eef0ea"), ink * (1 - 0.7 * worn))
    return finish(color, height + 0.0006 * ink, rough - 0.2 * ink)


def signs():
    """Arriba, 0–9 a plantilla (12 × 16 casillas de 1/64). Abajo, la chakana verde de salida."""
    color, height, rough = concrete(1350, "#8d8b85")
    ink = text([(str(d), d % 5 * 192 + 92, d // 5 * 256 + 128) for d in range(10)], 236, 12)
    worn = step(0.9, 1.6, noise(1351, 8, 200, 0.8))
    color = mix(color, rgb("#2b2f31"), ink * (1 - 0.6 * worn))
    plate = boxes((0, 512, 512, N))
    outer, inner = (polygons(*chakana_at(256, 768, r)) for r in (212, 160))
    eye = 1 - step(46, 52, np.hypot(X - 256, Y - 768))
    tube = np.clip(outer - inner + eye, 0, 1)
    light = np.clip(tube + 0.5 * halo(tube, 26) * plate, 0, 1)
    color = mix(color, rgb("#0f1513"), plate)
    color = mix(color, rgb("#2fdc6c"), light)
    color = mix(color, rgb("#c9ffd9"), step(0.8, 1.0, blur(tube, 5)))
    return finish(color, height * (1 - plate) + 0.03 * tube, rough, 0, light)


def neon():
    """Tubo verde de la salida, en su canaleta."""
    far = np.abs(Y - N / 2)
    tube = 1 - step(56, 66, far)
    glow = np.clip(tube + 0.45 * np.exp(-np.maximum(far - 60, 0) / 70), 0, 1)
    color = mix(rgb("#141a18"), rgb("#27d765"), glow)
    color = mix(color, rgb("#d2ffe0"), 1 - step(14, 44, far))
    clamp = joints(X, 512, 16)
    color = mix(color, rgb("#1c211f"), clamp)
    return finish(color, 0.03 * tube, 0.4, 0, glow * (1 - clamp))


def tubes():
    """Luminaria de dos tubos fríos."""
    edge = np.minimum(np.minimum(X, N - X), np.minimum(Y, N - Y))
    far = np.minimum(np.abs(X - 320), np.abs(X - 704))
    tube = (1 - step(46, 54, far)) * step(60, 66, edge)
    glow = np.clip(tube + 0.42 * np.exp(-np.maximum(far - 50, 0) / 60), 0, 1) * step(26, 32, edge)
    color = mix(rgb("#b9c4c8"), rgb("#f2fbff"), glow)
    color = mix(rgb("#4e575b"), color, step(26, 32, edge))
    return finish(color, 0.02 * tube, 0.4, 0, glow)


def formation():
    """Losa con los puestos de formación: cuatro cuadros con su esquina y la línea."""
    color, height, rough = concrete(1360, "#6d7478")
    height -= 0.008 * np.maximum(joints(X, N, 4), joints(Y, N, 4))
    outer = boxes(*[(x, y, x + 200, y + 200) for x in (156, 668) for y in (156, 668)])
    inner = boxes(*[(x + 26, y + 26, x + 174, y + 174) for x in (156, 668) for y in (156, 668)])
    gaps = boxes(*[(x + 70, y - 4, x + 130, y + 204) for x in (156, 668) for y in (156, 668)])
    line = joints(X - 512, N, 15) * (((Y // 128) % 2) < 1)
    ink = np.maximum((outer - inner) * (1 - gaps), line)
    worn = step(0.6, 1.4, noise(1361, 6, 200, 0.8))
    color = mix(color, rgb("#dfe3e0"), np.clip(ink, 0, 1) * (1 - 0.7 * worn))
    return finish(color, height, rough - 0.2 * ink)


def letters():
    """A B / C D, una por cuarto: la letra de cada patio de la sala 4."""
    color, height, rough = concrete(1370, "#8a8f90")
    disc = np.zeros((N, N), np.float32)
    for cx in (256, 768):
        for cy in (256, 768):
            disc = np.maximum(disc, 1 - step(226, 230, np.hypot(X - cx, Y - cy)))
    ink = text([("A", 256, 262), ("B", 768, 262), ("C", 256, 774), ("D", 768, 774)], 380, 20)
    worn = step(0.9, 1.7, noise(1371, 6, 200, 0.8))
    color = mix(color, rgb("#3f7156"), disc * (1 - 0.6 * worn))
    color = mix(color, rgb("#efe9d2"), ink * (1 - 0.5 * worn))
    return finish(color, height, rough - 0.25 * disc)


def _window(guard):
    edge = np.minimum(np.minimum(X % 512, 512 - X % 512), np.minimum(Y, N - Y))
    glass = step(26, 30, edge) * (1 - joints(Y - 690, N, 12))
    lamp = np.exp(-np.hypot((X % 512 - 256) / 1.3, Y - 120) / 340)
    color = mix(rgb("#c96a1e"), rgb("#ffe0a6"), np.clip(lamp * 1.2, 0, 1))
    glow = 0.45 + 0.55 * lamp
    if guard:
        dark = np.maximum(shape(_person(740, 1010, 700, 190), 2.0),
                          boxes((655, 300, 825, 330), (610, 640, 950, 662)))
        color = mix(color, rgb("#1d0f06"), dark)
        glow = glow * (1 - 0.95 * dark)
    color = mix(rgb("#3b4043"), color, glass)
    return finish(color, 0.05 * (1 - glass), mix(0.5, 0.25, glass), 0, glow * glass)


def arrows():
    """Salida: tres flechas verdes de tubo que bajan."""
    def paint(draw, k):
        for y in (150, 440, 730):
            draw.line([(200 * k, y * k), (512 * k, (y + 170) * k), (824 * k, y * k)], 255, 62 * k,
                      joint="curve")
    tube = shape(paint, 2.0)
    light = np.clip(tube + 0.5 * halo(tube, 30), 0, 1)
    color = mix(rgb("#101614"), rgb("#2bd968"), light)
    color = mix(color, rgb("#cdffdc"), step(0.75, 1.0, blur(tube, 9)))
    return finish(color, 0.03 * tube, 0.4, 0, light)


# El orden manda: es el número de capa y va guardado en las mallas. Solo se agrega al final.
MORE = {0: formwork, 2: basalt, 53: limestone, 54: coffers, 21: dry_stone, 19: pitch, 25: ichu,
        26: water, 63: dado, 10: greca, 17: chakana, 14: louvers, 15: ribs, 40: machine,
        41: bobbins, 42: yarn, 43: cloth, 44: skylight, 47: sheet, 61: truss, 22: tank_plate,
        48: cells_dark, 49: cells_lit, 55: cells_odd, 50: rail, 32: stencil, 52: signs, 11: neon,
        12: tubes, 34: formation, 56: letters, 58: lambda: _window(False),
        59: lambda: _window(True), 60: arrows, 27: bronze}
