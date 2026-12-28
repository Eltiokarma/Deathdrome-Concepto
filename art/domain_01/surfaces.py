"""Materiales de alta calidad del Dominio 1: 1024 × 1024 px por loseta de 4 m.

Cada material parte de un relieve en metros. De él salen la normal, el hueco sombreado y el
desgaste de los filos; encima van color, rugosidad, metal y brillo propio. Todo es periódico:
la loseta se repite sin costura. Los números son los mismos que usaban las losetas viejas.

Salida: dos hojas de 7 × 8 capas (color + brillo, y normal + rugosidad + metal) y `LAYERS`,
que dice en qué capa quedó cada loseta.
"""
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parents[2] / "game/levels/domain_01/art"
N = 1024
METERS = 4.0
Y, X = np.mgrid[0:N, 0:N].astype(np.float32)
_FREQ = np.hypot(np.fft.fftfreq(N)[:, None], np.fft.rfftfreq(N)[None]) * N


# --- Herramientas ---------------------------------------------------------------------------
def rgb(code):
    return np.array([int(code[i:i + 2], 16) / 255 for i in (1, 3, 5)], np.float32)


def noise(seed, low=2, high=256, slope=1.0):
    """Ruido periódico de media 0 y desviación 1, con ondas entre `low` y `high` por loseta."""
    rng = np.random.default_rng(seed)
    spectrum = np.fft.rfft2(rng.standard_normal((N, N)))
    keep = (_FREQ >= low) & (_FREQ <= high)
    spectrum *= keep / np.maximum(_FREQ, 1) ** slope
    field = np.fft.irfft2(spectrum, (N, N)).astype(np.float32)
    return field / field.std()


def blur(field, radius):
    kernel = np.exp(-2 * (np.pi * _FREQ / N * radius) ** 2)
    return np.fft.irfft2(np.fft.rfft2(field) * kernel, (N, N)).astype(np.float32)


def step(low, high, value):
    t = np.clip((value - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    if np.ndim(t) == 2 and (np.ndim(a) == 3 or np.shape(a) == (3,)):
        t = t[..., None]
    return a * (1 - t) + b * t


def cells(seed, count):
    """Distancias a los dos puntos más cercanos (periódico) y cuál es: grietas y piedras."""
    points = np.random.default_rng(seed).uniform(0, N, (count, 2))
    near, second = np.full((N, N), 1e9, np.float32), np.full((N, N), 1e9, np.float32)
    which = np.zeros((N, N), int)
    for index, (px, py) in enumerate(points):
        dx, dy = np.abs(X - px), np.abs(Y - py)
        d = np.hypot(np.minimum(dx, N - dx), np.minimum(dy, N - dy))
        closer = d < near
        second = np.where(closer, near, np.minimum(second, d))
        which[closer] = index
        near = np.where(closer, d, near)
    return near, second, which


def sample(field, y, x):
    """Lee la loseta en coordenadas con decimales, dando la vuelta en las orillas."""
    y0, x0 = np.floor(y).astype(int), np.floor(x).astype(int)
    fy, fx = (y - y0).astype(np.float32), (x - x0).astype(np.float32)
    y0, x0 = y0 % N, x0 % N
    y1, x1 = (y0 + 1) % N, (x0 + 1) % N
    return ((field[y0, x0] * (1 - fx) + field[y0, x1] * fx) * (1 - fy)
            + (field[y1, x0] * (1 - fx) + field[y1, x1] * fx) * fy)


def bite(field, cloth, pixels, steps=8):
    """Muerde los filos: baja cada punto a lo más hondo que encuentra siguiendo `cloth`."""
    gx = np.roll(cloth, -1, 1) - np.roll(cloth, 1, 1)
    gy = np.roll(cloth, -1, 0) - np.roll(cloth, 1, 0)
    size = max(np.hypot(gx, gy).std(), 1e-6) * steps / pixels
    y, x, low = Y.copy(), X.copy(), field.copy()
    for _ in range(steps):
        y, x = y + sample(gy, y, x) / size, x + sample(gx, y, x) / size
        low = np.minimum(low, sample(field, y, x))
    return low


def blocks(seed, count, at_y, at_x):
    """Como `cells`, con coordenadas ya empujadas y la distancia real a la junta en píxeles.
    Devuelve junta, cuál es, y a qué distancia del centro del bloque queda cada punto."""
    points = np.random.default_rng(seed).uniform(0, N, (count, 2))
    around = lambda value: (value + N / 2) % N - N / 2
    near, which = np.full((N, N), 1e9, np.float32), np.zeros((N, N), int)
    for index, (px, py) in enumerate(points):
        d = np.hypot(around(at_x - px), around(at_y - py))
        which = np.where(d < near, index, which)
        near = np.minimum(near, d)
    dx, dy = around(at_x - points[which, 0]), around(at_y - points[which, 1])
    edge = np.full((N, N), 1e9, np.float32)
    for index, (px, py) in enumerate(points):
        ox, oy = around(at_x - px), around(at_y - py)
        apart = np.maximum(np.hypot(dx - ox, dy - oy), 1e-3)
        half = (ox * ox + oy * oy - near * near) / (2 * apart)
        edge = np.where(which == index, edge, np.minimum(edge, half))
    return edge.astype(np.float32), which, dx, dy


def drips(seed, density=0.5, length=0.35):
    """Chorreados que bajan: columnas de ruido arrastradas hacia abajo."""
    rng = np.random.default_rng(seed)
    start = (noise(seed, 8, 200, 0.4) > 2.1 - density).astype(np.float32)
    tail = np.exp(-np.arange(N) / (N * length)).astype(np.float32)
    run = np.fft.irfft(np.fft.rfft(start, axis=0) * np.fft.rfft(tail)[:, None], N, axis=0)
    wide = rng.uniform(0.3, 1.0, N)
    run = blur(run * wide[None], 1.6)
    return step(1.2, 5.0, run / run.mean())


def finish(color, height, rough, metal=0.0, glow=0.0, cavity=1.0, lean=(0.0, 0.0)):
    """Suma al color la sombra de los huecos, y saca la normal del relieve. `lean` inclina
    además cada cara (pendiente en x, y) sin abrir escalones de altura entre vecinas."""
    height = height.astype(np.float32)
    pixel = METERS / N
    deep = blur(height, 9) - height
    occluded = np.clip(deep / 0.012, 0, 1) * 0.55 * cavity
    color = np.clip(color, 0, 1) * (1 - occluded[..., None])
    gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / (2 * pixel) + lean[0]
    gy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / (2 * pixel) + lean[1]
    size = np.sqrt(gx * gx + gy * gy + 1)
    full = lambda value: np.broadcast_to(np.asarray(value, np.float32), (N, N))
    return {"color": color.astype(np.float32), "normal": np.stack([-gx / size, gy / size], -1),
            "rough": np.clip(full(rough), 0.04, 1), "metal": np.clip(full(metal), 0, 1),
            "glow": np.clip(full(glow), 0, 1)}


def worn_edges(height, amount=0.004, radius=5):
    """Filos que sobresalen: donde se gasta la pintura y asoma lo de abajo."""
    return np.clip((height - blur(height, radius)) / amount, 0, 1)


# --- Hormigón y piedra ----------------------------------------------------------------------
def concrete(seed=10, tone="#6d747a"):
    grain, clouds = noise(seed, 60, 500, 0.3), noise(seed + 1, 2, 40, 1.4)
    pores = step(2.1, 2.9, noise(seed + 2, 50, 220, 0.3))
    height = 0.0005 * grain + 0.0012 * clouds - 0.004 * pores
    color = rgb(tone) * (1 + 0.10 * clouds + 0.035 * grain)[..., None]
    stain = step(0.5, 1.8, noise(seed + 3, 2, 24, 1.2))
    color = mix(color, color * rgb("#a08e7c") * 1.25, stain * 0.5)
    return color, height, 0.78 + 0.05 * clouds


def plain():
    color, height, rough = concrete(10, "#767c80")
    return finish(color, height, rough)


def slab():
    """Losa de 4 m vaciada en sitio, partida en cuatro: junta, grietas, aceite y llantas."""
    color, height, rough = concrete(30, "#5d6469")
    wobble = noise(31, 4, 60, 1.0) * 1.2
    for axis in (X, Y):
        for at in (0, N / 2):
            gap = np.abs((axis - at + N / 2) % N - N / 2) + wobble * 0.4
            wide = 5 if at == 0 else 2.5
            height -= 0.009 * (1 - step(wide * 0.5, wide * 1.6, gap))
            color = color * (1 - 0.42 * (1 - step(wide * 0.6, wide * 2.2, gap)))[..., None]
            color = color * (1 - 0.16 * np.exp(-gap / 26))[..., None]
    near, second, _which = cells(32, 6)
    bend = [(axis + 16 * noise(33 + k, 3, 40, 1.5)).astype(int) % N for k, axis in enumerate((Y, X))]
    crack = blur((second - near)[bend[0], bend[1]], 0.7)
    alive = step(0.3, 1.3, noise(37, 1, 5, 1.0))
    line = (1 - step(1.0, 4.0, crack)) * alive
    height -= 0.006 * line
    color = color * (1 - 0.65 * line)[..., None]
    chips = step(1.7, 2.3, noise(35, 14, 90, 0.8))
    height -= 0.005 * chips
    color = mix(color, rgb("#8a8b88"), chips * 0.5)
    oil = step(1.6, 3.2, noise(36, 2, 60, 1.3))
    color = color * (1 - 0.5 * oil)[..., None]
    rough = rough - 0.35 * oil + 0.1 * chips
    return finish(color, height, rough)


def ashlar():
    """Sillería fina: bloques de distinto largo, canto rebajado y picado de cincel."""
    rows = 6
    rh = N / rows
    row = (Y // rh).astype(int)
    rng = np.random.default_rng(180)
    fx, tone, lift = (np.zeros((N, N), np.float32) for _ in range(3))
    for r in range(rows):
        cuts = np.sort((np.array([0.02, 0.27, 0.49, 0.76]) + rng.uniform(-0.05, 0.05, 4)
                        + r * 0.37) % 1) * N
        band = row == r
        x = X[band]
        k = np.searchsorted(cuts, x, side="right") - 1
        left = np.where(k < 0, cuts[-1] - N, cuts[np.maximum(k, 0)])
        right = np.where(k + 1 < 4, cuts[np.minimum(k + 1, 3)], cuts[0] + N)
        fx[band] = np.minimum(x - left, right - x)
        tone[band] = rng.uniform(0.82, 1.14, 5)[k]
        lift[band] = rng.uniform(-1, 1, 5)[k]
    edge = np.minimum(fx, np.minimum(Y % rh, rh - Y % rh)) + noise(181, 8, 90, 0.9) * 1.8
    body = step(1.5, 13, edge)
    pick = noise(182, 50, 300, 0.4)
    broad = noise(183, 3, 60, 1.2)
    height = 0.022 * body + body * (0.0011 * pick + 0.0022 * broad + 0.003 * lift)
    color = rgb("#7d8084") * (tone * (1 + 0.05 * pick + 0.07 * broad))[..., None]
    color = mix(rgb("#3b3d3e"), color, step(1, 6, edge))
    lichen = step(1.2, 2.0, noise(184, 6, 70, 1.0)) * body
    color = mix(color, rgb("#8b8a68"), lichen * 0.45)
    color = color * (1 - 0.4 * drips(185, 0.4))[..., None]
    return finish(color, height, 0.8 - 0.08 * broad)


def brick():
    """Ladrillo artesanal de 25 × 12,5 cm: cada pieza con su cocción, su giro y sus golpes."""
    rows, columns = 32, 16
    rh, cw = N / rows, N / columns
    row = (Y // rh).astype(int)
    shifted = (X + (row % 2) * cw / 2) % N
    column = (shifted // cw).astype(int) % columns
    rng = np.random.default_rng(200)
    pick = lambda low, high: rng.uniform(low, high, (rows, columns))[row, column].astype(np.float32)
    bx, by = shifted % cw - cw / 2, Y % rh - rh / 2
    bx, by = bx + pick(-1.2, 1.2), by + pick(-0.8, 0.8) + bx * pick(-0.02, 0.02)
    ragged = noise(201, 20, 200, 0.7)
    inside = np.minimum(cw / 2 - 3.4 - np.abs(bx), rh / 2 - 3.0 - np.abs(by)) + ragged * 1.0
    body = step(-0.6, 3.4, inside)
    chipped = step(1.3, 2.2, noise(202, 24, 140, 0.7)) * (1 - step(2, 9, inside))
    fine, rough_noise = noise(203, 90, 500, 0.2), noise(204, 12, 140, 0.8)
    height = body * (0.011 + pick(-0.0028, 0.0028) + bx * pick(-1, 1) * 0.00006)
    height += 0.0009 * rough_noise * body + 0.0004 * fine - 0.007 * chipped * body
    kiln = pick(0, 1)
    color = mix(rgb("#74463a"), rgb("#93654f"), kiln)
    color = mix(color, rgb("#4a302a"), step(0.86, 0.98, pick(0, 1)))
    color = mix(color, rgb("#b98a68"), step(0.92, 1.0, pick(0, 1)) * 0.8)
    color = color * (1 + 0.09 * rough_noise + 0.05 * fine)[..., None]
    mortar = rgb("#6f675e") * (1 + 0.10 * noise(205, 40, 400, 0.4))[..., None]
    color = mix(mortar, color, body * (1 - 0.6 * chipped))
    salt = step(0.9, 2.2, noise(206, 3, 40, 1.1))
    color = mix(color, rgb("#a89c90"), salt * 0.28)
    color = color * (1 - 0.45 * drips(207, 0.3, 0.5))[..., None]
    return finish(color, height, 0.86 - 0.1 * kiln * body + 0.04 * rough_noise)


# --- Metal ----------------------------------------------------------------------------------
def rusted(color, height, rough, metal, seed, amount=0.0, edges=None):
    """Óxido: nace en los huecos y en los filos gastados, y chorrea."""
    field = noise(seed, 3, 160, 1.0) + amount
    if edges is not None:
        field = field + edges * 1.2
    rust = step(0.9, 1.7, field)
    crust = noise(seed + 1, 40, 400, 0.4)
    tone = mix(rgb("#6b3a20"), rgb("#9a5a2c"), step(-1, 1.5, noise(seed + 2, 8, 120, 0.8)))
    color = mix(color, tone * (1 + 0.12 * crust)[..., None], rust)
    run = drips(seed + 3, 0.35 + amount * 0.3, 0.25) * (1 - rust)
    color = mix(color, rgb("#6b3f26"), run * 0.55)
    return (color, height + rust * 0.0009 * crust, mix(rough, 0.92, rust) + 0.2 * run,
            metal * (1 - rust))


def panel():
    """Chapa pintada de 2 × 2 m con reborde, tornillos y pintura saltada."""
    px, py = X % 512, Y % 512
    edge = np.minimum(np.minimum(px, 512 - px), np.minimum(py, 512 - py))
    height = -0.010 * (1 - step(2, 6, edge)) + 0.005 * (step(30, 38, edge) - step(8, 12, edge))
    for cx in (22, 256, 490):
        for cy in (22, 256, 490):
            if cx == cy == 256:
                continue
            d = np.hypot(px - cx, py - cy)
            height = np.maximum(height, 0.009 * (1 - step(7, 9, d)) - 0.003 * (d < 3))
    dents = noise(70, 2, 14, 1.2)
    height += 0.0016 * dents
    edges = worn_edges(height, 0.0035)
    chips = step(1.35, 1.7, noise(71, 10, 160, 0.8) + edges * 1.1)
    paint = rgb("#4a5c69") * (1 + 0.05 * dents + 0.03 * noise(72, 100, 500, 0.2))[..., None]
    color = mix(paint, rgb("#8d9296"), chips)
    rough = mix(0.48 + 0.05 * dents, 0.38, chips)
    return finish(*rusted(color, height - 0.0006 * chips, rough, chips * 0.9, 73, -0.2, edges))


def tread():
    """Chapa estriada: lágrimas cruzadas, brillantes de tanto pisarlas."""
    cell = 64
    height = np.zeros((N, N), np.float32)
    for ox, oy, way in ((0, 0, 1), (32, 32, -1)):
        cx, cy = (X + ox) % cell - 32, (Y + oy) % cell - 32
        along, across = (cx + way * cy) / math.sqrt(2), (cx - way * cy) / math.sqrt(2)
        height = np.maximum(height, 0.006 * (1 - step(0.6, 1.15, np.hypot(along / 19, across / 5))))
    seam = np.minimum(np.minimum(X, N - X), np.minimum(Y, N - Y))
    height -= 0.012 * (1 - step(2, 5, seam))
    used = step(0.4, 1.0, height / 0.006)
    dirt = noise(80, 3, 80, 1.1)
    color = mix(rgb("#5f676d"), rgb("#a9afb3"), used) * (1 + 0.08 * dirt)[..., None]
    rough = mix(0.62, 0.30, used) + 0.05 * dirt
    return finish(*rusted(color, height, rough, 0.85, 81, -0.85))


def painted(pattern_dark, base, dark, seed):
    """Pintura vial gastada sobre chapa antideslizante."""
    grit = noise(seed, 120, 500, 0.1)
    height = 0.0008 * grit
    wear = noise(seed + 1, 6, 160, 0.9)
    lanes = 0.7 * np.exp(-((X - N * 0.3) / 90) ** 2) + 0.7 * np.exp(-((X - N * 0.7) / 90) ** 2)
    bare = step(1.2, 1.9, wear + lanes)
    color = mix(rgb(base), rgb(dark), pattern_dark) * (1 + 0.05 * wear + 0.04 * grit)[..., None]
    color = mix(color, rgb("#5a5e61") * (1 + 0.1 * grit)[..., None], bare)
    rubber = step(0.3, 1.6, lanes + noise(seed + 2, 3, 50, 1.0) * 0.5)
    color = color * (1 - 0.4 * rubber)[..., None]
    return finish(color, height - 0.0015 * bare, 0.52 + 0.2 * bare + 0.05 * grit, bare * 0.6)


def ramp():
    dy = np.abs((Y % 512) - 256)
    return painted(step(-3, 3, 230 - ((X + dy) % 512)), "#d99a12", "#191a1b", 40)


def kicker():
    d = np.abs(X - N / 2)
    arrow = (1 - step(150, 156, (Y - d) % 512)) * (1 - step(380, 386, d))
    return painted(arrow, "#d65a14", "#1b1917", 50)


def curb():
    """Orilla de curva: bloque claro y bloque oscuro."""
    color, height, rough = concrete(230, "#a7aaa8")
    dark = step(N / 2 - 3, N / 2 + 3, X) * (1 - step(N - 4, N - 1, X))
    wear = step(0.9, 1.6, noise(233, 6, 160, 0.9))
    color = mix(color, rgb("#23282c"), dark * (1 - 0.8 * wear))
    color = color * (1 - 0.25 * step(0.2, 1.5, noise(234, 3, 40, 1.0)))[..., None]
    for at in (0, N / 2):
        gap = np.abs((X - at + N / 2) % N - N / 2)
        height -= 0.01 * (1 - step(3, 8, gap))
    return finish(color, height, rough - 0.12)


def paint():
    """Pintura vieja sobre hormigón."""
    color, height, rough = concrete(570, "#c3c9cb")
    bare = step(0.7, 1.4, noise(573, 8, 200, 0.8))
    color = mix(color, rgb("#63696d"), bare * 0.85)
    return finish(color, height - 0.0008 * bare, rough - 0.15 * (1 - bare))


def cast_iron():
    """Fierro fundido negro: rejas, zunchos y tuberías."""
    grain, broad = noise(90, 60, 500, 0.3), noise(91, 3, 60, 1.1)
    color = rgb("#4a4c4e") * (1 + 0.08 * grain + 0.10 * broad)[..., None]
    height = 0.0005 * grain + 0.001 * broad
    return finish(*rusted(color, height, 0.5 + 0.06 * broad, 0.8, 92, 0.15))


# --- Tejido, fuego, letreros ----------------------------------------------------------------
def woven():
    """Faja de mosaico: teselas de cerámica con el rombo escalonado, en relieve."""
    count = 64
    size = N / count
    tx, ty = (X // size).astype(int), (Y // size).astype(int)
    dx = np.abs((tx % 32) - 15.5).astype(int)
    dy = (np.abs(ty - 31.5) / 1.6).astype(int)
    ring = dx + dy
    color = np.broadcast_to(rgb("#22394a"), (N, N, 3)).copy()
    for limit, tone in ((17, "#a5492f"), (14, "#22394a"), (10, "#d8c49a"), (6, "#a5492f"),
                        (3, "#3f8fa3")):
        color[ring < limit] = rgb(tone)
    for low, high, tone in ((0, 3, "#d8c49a"), (3, 7, "#a5492f"), (57, 61, "#a5492f"),
                            (61, 64, "#d8c49a")):
        color[(ty >= low) & (ty < high)] = rgb(tone)
    rng = np.random.default_rng(240)
    tone = rng.uniform(0.84, 1.12, (count, count))[ty, tx]
    lost = rng.random((count, count))[ty, tx] > 0.975
    edge = np.minimum(np.minimum(X % size, size - X % size), np.minimum(Y % size, size - Y % size))
    body = step(0.6, 3.0, edge + 0.4 * noise(241, 30, 300, 0.5))
    tilt = rng.uniform(-1, 1, (count, count))[ty, tx] * (X % size - size / 2) * 0.00005
    height = (0.005 + tilt) * body * (1 - lost)
    grout = rgb("#4c4740") * (1 + 0.1 * noise(242, 40, 400, 0.4))[..., None]
    color = mix(grout, color * tone[..., None], body * (1 - lost))
    color = color * (1 - 0.35 * drips(243, 0.4))[..., None]
    return finish(color, height, mix(0.85, 0.28, body * (1 - lost)))


def embers():
    """Brasas: carbones negros con el fuego entre ellos."""
    near, second, which = cells(450, 150)
    gap = (second - near) + noise(451, 8, 160, 0.8) * 5
    coal = step(2, 26, gap)
    heat = np.random.default_rng(452).random(150)[which]
    hot = np.clip((1 - coal) ** 2 * 0.95 + step(0.5, 1.0, heat) * 0.4
                  + 0.10 * noise(453, 4, 60, 1.0) * (1 - 0.6 * coal), 0, 1)
    color = mix(rgb("#1a0d08"), rgb("#e8430a"), step(0.1, 0.65, hot))
    color = mix(color, rgb("#ffb04a"), step(0.7, 1.05, hot))
    return finish(color, 0.05 * coal, 0.9, 0, hot, 0.2)


def lamp():
    """Vidrio esmerilado encendido, con marco."""
    edge = np.minimum(np.minimum(X, N - X), np.minimum(Y, N - Y))
    glass = step(60, 70, edge)
    hot = np.exp(-(((X - N / 2) / 420) ** 2 + ((Y - N / 2) / 420) ** 2))
    color = mix(rgb("#ff9a3c"), rgb("#ffe6bd"), hot)
    return finish(mix(rgb("#2b2a28"), color, glass), 0.01 * (1 - glass), 0.4, 0,
                  glass * (0.55 + 0.45 * hot))


DIGITS = ("abcdef", "bc", "abged", "abgcd", "fgbc", "afgcd", "afgedc", "abc", "abcdefg", "abcdfg")


def digits():
    """Números de siete tramos 0–8 en tubo cálido sobre chapa negra; 4 × 4 por hoja."""
    big = 2
    image = Image.new("L", (N * big, N * big), 0)
    draw = ImageDraw.Draw(image)
    for number, on in enumerate(DIGITS):
        x0, y0 = (number % 4) * 256 * big, (number // 4) * 256 * big
        l, r, t, m, b = (v * big for v in (74, 182, 38, 128, 218))
        lines = {"a": (l, t, r, t), "b": (r, t, r, m), "c": (r, m, r, b), "d": (l, b, r, b),
                 "e": (l, m, l, b), "f": (l, t, l, m), "g": (l, m, r, m)}
        for name in on:
            ax, ay, bx, by = lines[name]
            sx, sy = np.sign(bx - ax) * 17 * big, np.sign(by - ay) * 17 * big
            draw.line((x0 + ax + sx, y0 + ay + sy, x0 + bx - sx, y0 + by - sy), 255, 20 * big)
    tube = np.asarray(image.filter(ImageFilter.GaussianBlur(3 * big)).resize((N, N)),
                      np.float32) / 255
    halo = np.asarray(image.filter(ImageFilter.GaussianBlur(24 * big)).resize((N, N)),
                      np.float32) / 255
    color = mix(rgb("#17191b") * (1 + 0.1 * noise(331, 20, 300, 0.4))[..., None],
                rgb("#ff9d3a"), np.clip(tube * 1.2 + halo * 0.7, 0, 1))
    color = mix(color, rgb("#fff0cf"), step(0.8, 1.0, tube))
    return finish(color, 0.01 * tube, 0.35, 0, np.clip(tube + halo * 0.5, 0, 1))


SURFACES = {1: plain, 3: slab, 4: ramp, 5: kicker, 6: tread, 7: panel, 13: lamp, 18: ashlar,
            20: brick, 23: curb, 24: woven, 33: digits, 45: embers, 57: paint, 9: cast_iron}
# Capas de las hojas, en orden: las de base y, después, las de cada zona (`surfaces_zones.py`).
# El número de capa va guardado en las mallas: solo se agrega al final.
ZONES = (0, 2, 53, 54, 21, 19, 25, 26, 63, 10, 17, 14, 15, 40, 41, 42, 43, 44, 47, 61, 22, 48, 49,
         55, 50, 32, 52, 11, 12, 34, 56, 58, 59, 60,
         27)
LAYERS = {tile: layer for layer, tile in enumerate((*sorted(SURFACES), *ZONES))}
COLUMNS, ROWS = 7, 8  # igual que slices/* en los .import de las dos hojas


def write(size=N):
    """Escribe las dos hojas y devuelve el color medio de cada loseta, para el rebote."""
    from surfaces_zones import MORE
    makers = {**SURFACES, **MORE}
    color = np.zeros((ROWS * size, COLUMNS * size, 4), np.uint8)
    detail = np.zeros_like(color)
    color[..., :3], detail[..., :2], detail[..., 2] = 128, 128, 200
    average = {}
    for tile, layer in LAYERS.items():
        made = makers[tile]()
        y, x = layer // COLUMNS * size, layer % COLUMNS * size
        both = (np.dstack([made["color"], made["glow"]]),
                np.dstack([made["normal"] * 0.5 + 0.5, made["rough"], made["metal"]]))
        for sheet, data in zip((color, detail), both):
            data = data.reshape(size, N // size, size, N // size, 4).mean((1, 3))
            sheet[y:y + size, x:x + size] = (np.clip(data, 0, 1) * 255 + 0.5).astype(np.uint8)
        average[tile] = (made["color"] ** 2.2).mean((0, 1))
    OUT.mkdir(parents=True, exist_ok=True)
    for name, sheet in (("surface_color", color), ("surface_detail", detail)):
        Image.fromarray(sheet, "RGBA").save(OUT / f"{name}.webp", quality=92, exact=True)
        light(name)
    cloud = np.dstack([noise(900, 1, 9, 1.2), noise(901, 1, 24, 1.1), noise(902, 2, 80, 1.0)])
    cloud = np.clip(cloud * 0.17 + 0.5, 0, 1).reshape(512, 2, 512, 2, 3).mean((1, 3))
    Image.fromarray((cloud * 255).astype(np.uint8)).save(OUT / "clouds.webp", quality=95)
    return average


def light(name):
    """La hoja a la mitad de resolución, para gráficos integrados y navegador."""
    # A mano y no con `resize`: Pillow multiplica por el alfa, que aquí es brillo propio.
    sheet = np.asarray(Image.open(OUT / f"{name}.webp"), np.float32)
    half = sheet.reshape(sheet.shape[0] // 2, 2, sheet.shape[1] // 2, 2, 4).mean((1, 3))
    Image.fromarray((half + 0.5).astype(np.uint8), "RGBA").save(
        OUT / f"{name}_light.webp", quality=92, exact=True)


def averages():
    """El mismo color medio, leído de la hoja ya escrita."""
    sheet = Image.open(OUT / "surface_color.webp").convert("RGB")
    size = sheet.width // COLUMNS
    result = {}
    for tile, layer in LAYERS.items():
        x, y = layer % COLUMNS * size, layer // COLUMNS * size
        part = np.asarray(sheet.crop((x, y, x + size, y + size)), np.float32) / 255
        result[tile] = (part ** 2.2).mean((0, 1))
    return result


if __name__ == "__main__":
    from surfaces import write as run  # el mismo módulo que importa `surfaces_zones`
    run()
