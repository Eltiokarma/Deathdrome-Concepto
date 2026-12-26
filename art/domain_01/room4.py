"""Sala 4 · Patio de vigilancia.

Aquí los miran siempre: cuatro patios bajo una torre que ve todo. La corona de la torre es lo
más claro y desde ella salen los muros, los cables de la red y las sombras. Cada patio tiene su
letra y su dibujo de formación; la salida es la portada verde que asoma sobre el muro.
"""
import numpy as np

from shell import GATE_HALF, GATE_TOP, HALF, LEDGE, SIZE, TOP, layout, patio_doors, shell

LETTER, PAINT, WINDOW, GUARD, EXIT, TRUSS, FLOOD, DADO = range(56, 64)
CX, CY, BODY = 0.0, 108.0, 12.0  # centro y medio lado de la torre
WARM, COLD = (1.0, 0.68, 0.36), (0.62, 0.78, 1.0)
UP = np.array([0.0, 0.0, 1.0])
SIDES = [(0, -1), (1, 0), (0, 1), (-1, 0)]


# --- Ayudas ---------------------------------------------------------------------------------
def vec(x, y, z=0.0):
    return np.array([x, y, z], float)


def coarse(zone, start, factor):
    """Menos mapa de luz para las caras nuevas desde `start` (cables, remates lejanos)."""
    for face in zone.faces[start:]:
        face["flat"] = [(a * factor, b * factor) for a, b in face["flat"]]
        face["size"] = tuple(s * factor for s in face["size"])


def split(zone, longest=54.0):
    """Parte las caras largas: caben mejor en el mapa de luz y este sale más fino."""
    done = []
    for face in zone.faces:
        axis = 0 if face["size"][0] >= face["size"][1] else 1
        count = int(np.ceil(face["size"][axis] / longest))
        if count == 1 or len(face["p"]) != 4:
            done.append(face)
            continue
        p, uv = (np.array(face[key], float) for key in ("p", "uv"))
        flat = np.array(face["flat"], float)
        # Esquinas unidas por un lado del eje largo: 0–1 y 3–2, o 0–3 y 1–2.
        along = abs(flat[1] - flat[0])[axis] > 1e-6
        ends = ((0, 1), (3, 2)) if along else ((0, 3), (1, 2))
        for k in range(count):
            piece = {**face, "p": p.copy(), "uv": uv.copy()}
            local = flat.copy()
            for a, b in ends:
                for i, f in ((a, k / count), (b, (k + 1) / count)):
                    piece["p"][i] = p[a] + (p[b] - p[a]) * f
                    piece["uv"][i] = uv[a] + (uv[b] - uv[a]) * f
                    local[i] = flat[a] + (flat[b] - flat[a]) * f
            if face.get("smooth"):
                n = np.array(face["smooth"], float)
                piece["smooth"] = [n[i] for i in range(4)]
                for a, b in ends:
                    for i, f in ((a, k / count), (b, (k + 1) / count)):
                        piece["smooth"][i] = n[a] + (n[b] - n[a]) * f
            low = local.min(0)
            piece["p"], piece["uv"] = list(piece["p"]), list(piece["uv"])
            piece["flat"] = [tuple(q - low) for q in local]
            piece["size"] = tuple(local.max(0) - low)
            done.append(piece)
    zone.faces = done


def panel(zone, center, out, width, height, tile, tint=1.0, uv=None, **args):
    """Placa vertical derecha para quien la mira de frente. `center` es su centro."""
    n = vec(*out)
    right = np.cross(UP, n)
    c = np.array(center, float)
    r, u = right * width / 2, UP * height / 2
    if uv is None and not args:
        args = {"fit": True}
    zone.quad([c - r - u, c + r - u, c + r + u, c - r + u], tile, tint, n, uv=uv, **args)


def strip(zone, a, b, z0, z1, out, tile, tint=1.0, scale=4.0, base=None, lip=0.0, lip_tint=1.0):
    """Banda pegada a un muro que va de `a` a `b`, ya separada; `lip` dibuja su canto de arriba."""
    n = vec(*out)
    a, b = vec(*a), vec(*b)
    if np.cross(UP, n).dot(b - a) < 0:
        a, b = b, a
    length = np.linalg.norm(b - a)
    uv = None
    if base is not None:  # la loseta arranca en `base` de alto
        uv = [(0, 1 - (z0 - base) / scale), (length / scale, 1 - (z0 - base) / scale),
              (length / scale, 1 - (z1 - base) / scale), (0, 1 - (z1 - base) / scale)]
    zone.quad([a + UP * z0, b + UP * z0, b + UP * z1, a + UP * z1], tile, tint, n, scale=scale,
              uv=uv)
    if lip:
        zone.quad([a + UP * z1, b + UP * z1, b + UP * z1 - n * lip, a + UP * z1 - n * lip], 1,
                  lip_tint, UP)


def tier(zone, x, y, half, z0, z1, tile=18, tint=1.0, skip="b", scale=4.0, **args):
    zone.box(x - half, x + half, y - half, y + half, z0, z1, tile, 1, tint, skip=skip + "t",
             scale=scale, **args)
    if "t" not in skip:  # de la tapa solo asoma el canto: basta con poca luz
        start = len(zone.faces)
        zone.floor(x - half, x + half, y - half, y + half, z1, 1, tint)
        coarse(zone, start, 0.3)


def cable(zone, a, b, w=0.08, tint=1.0):
    """Cable en V: se ve desde cualquier punto de abajo."""
    a, b = np.array(a, float), np.array(b, float)
    t = (b - a) / np.linalg.norm(b - a)
    s = np.cross(UP, t)
    s = s / np.linalg.norm(s) * w
    low = UP * w
    for side in (-1, 1):
        zone.quad([a + s * side, b + s * side, b - low, a - low], 9, tint, s * side - low)


def line(zone, x0, y0, x1, y1, w=0.5, tint=0.45, z=0.02):
    """Raya pintada en el piso, paralela a un eje."""
    x0, x1, y0, y1 = min(x0, x1), max(x0, x1), min(y0, y1), max(y0, y1)
    if x1 - x0 > y1 - y0:
        zone.floor(x0, x1, y0 - w / 2, y0 + w / 2, z, PAINT, tint)
    else:
        zone.floor(x0 - w / 2, x0 + w / 2, y0, y1, z, PAINT, tint)


# --- Partes ---------------------------------------------------------------------------------
def yards(zone):
    """Un dibujo de formación por patio: filas, puestos, cuadros y cruz escalonada."""
    for y in range(28, 85, 8):  # A
        line(zone, -90 if y > 48 else -76, y, -14, y)
    for x in range(14, 95, 10):  # B
        for y in range(28, 85, 8):
            zone.floor(x - 0.7, x + 0.7, y - 0.7, y + 0.7, 0.02, PAINT, 0.45)
    for r in (10, 20, 30):  # C
        for side in (-1, 1):
            line(zone, -52 - r, 160 + side * r, -52 + r, 160 + side * r)
            line(zone, -52 + side * r, 160 - r + 0.25, -52 + side * r, 160 + r - 0.25)
    path = [(-10, -30), (10, -30), (10, -20), (20, -20), (20, -10), (30, -10), (30, 10), (20, 10),
            (20, 20), (10, 20), (10, 30), (-10, 30), (-10, 20), (-20, 20), (-20, 10), (-30, 10),
            (-30, -10), (-20, -10), (-20, -20), (-10, -20)]
    for a, b in zip(path, path[1:] + path[:1]):  # D
        trim = 0.0 if a[1] == b[1] else 0.36 * np.sign(b[1] - a[1])
        line(zone, 52 + a[0], 160 + a[1] + trim, 52 + b[0], 160 + b[1] - trim, 0.7)


def letters(zone):
    """La letra de cada patio, grande, en la cruz de muros y en el muro de enfrente."""
    def sign(at, out, index, size=7.0):
        u, v = index % 2 / 2, index // 2 / 2
        panel(zone, at, out, size, size, LETTER,
              uv=[(u, v + 0.5), (u + 0.5, v + 0.5), (u + 0.5, v), (u, v)])
    y0, y1 = CY - 0.62, CY + 0.62
    sign((-48, y0, 5.6), (0, -1), 0)
    sign((48, y0, 5.6), (0, -1), 1)
    sign((-48, y1, 5.6), (0, 1), 2)
    sign((48, y1, 5.6), (0, 1), 3)
    sign((-45, SIZE - 0.2, 5.8), (0, -1), 2, 7.8)
    sign((45, SIZE - 0.2, 5.8), (0, -1), 3, 7.8)
    sign((-HALF + 0.2, 63, 5.8), (1, 0), 0, 7.8)
    sign((HALF - 0.2, 63, 5.8), (-1, 0), 1, 7.8)


def perimeter(zone):
    """Zócalo verde, machones escalonados, ventanucos, greca; arriba, alambrada y garitas."""
    e = 0.06
    runs = [((-HALF, SIZE), (HALF, SIZE), (0, -1)), ((-HALF, 0), (-HALF, SIZE), (1, 0)),
            ((HALF, 0), (HALF, SIZE), (-1, 0)), ((-HALF, 0), (-GATE_HALF, 0), (0, 1)),
            ((GATE_HALF, 0), (HALF, 0), (0, 1))]
    for a, b, out in runs:
        n = np.array(out, float)
        a, b = np.array(a, float), np.array(b, float)
        t = (b - a) / np.linalg.norm(b - a)
        length = np.linalg.norm(b - a)
        p, q = a + n * e, b + n * e
        if out == (0, 1):  # el zócalo termina donde empieza la portada
            p, q = (p, q - t * 3.6) if a[0] < 0 else (p + t * 3.6, q)
        strip(zone, p, q, 0, 4, out, DADO, 1.0, base=0)
        cut = t * 0.17 if out[1] else t * 0  # sin encimarse en las esquinas
        zone.frieze(*(a + cut), *(b - cut), 9.6, 1.2, vec(*out), tint=1.05, depth=0.16)
        for k in range(int(length // 18) + 1):  # machones: tres gradas de ancho
            c = a + t * (k * 18 + (length % 18) / 2)
            if np.linalg.norm(c - a) < 3 or np.linalg.norm(c - b) < 3:
                continue
            for w, top, d in ((2.6, 3.2, 0.24), (1.8, 6.4, 0.2), (1.0, 9.5, 0.16)):
                p, q = c - t * w + n * d, c + t * w + n * d
                low = {3.2: 0.0, 6.4: 3.2, 9.5: 6.4}[top]
                strip(zone, p, q, low, top, out, 18, 1.15, lip=d)
                for end, s in ((p, -t), (q, t)):
                    zone.quad([vec(*end, low), vec(*(end - n * d), low), vec(*(end - n * d), top),
                               vec(*end, top)], 18, 0.8, vec(*s))
            if k * 18 + 9 < length - 6:
                for j in (6, 12):
                    m = c + t * j + n * 0.05
                    lit = (k * 7 + j + int(length)) % 11 == 0
                    panel(zone, (*m, 7.6), out, 1.6, 2.2, 49 if lit else 48, 1.0,
                          uv=[(0, 1), (0.5, 1), (0.5, 0), (0, 0)])
    # Alambrada: postes, hilos y concertina en aspas, sobre el muro y hacia fuera.
    start = len(zone.faces)
    for a, b, out in runs[:3] + [((-HALF, 0), (-16, 0), (0, 1)), ((16, 0), (HALF, 0), (0, 1))]:
        n = np.array(out, float)
        a, b = np.array(a, float), np.array(b, float)
        t = (b - a) / np.linalg.norm(b - a)
        length = np.linalg.norm(b - a)
        steps = round(length / 6)
        for k in range(steps + 1):
            c = a + t * length * k / steps
            panel(zone, (*c, 13.3), out, 0.28, 2.6, PAINT, 0.7)
        for z in (12.7, 13.4, 14.1):
            panel(zone, (*((a + b) / 2 - n * 0.03), z), out, length, 0.1, PAINT, 0.7,
                  scale=4.0)
        half = length / (steps * 2)
        for k in range(steps * 2):
            p, q = a + t * half * k - n * 0.06, a + t * half * (k + 1) - n * 0.06
            for lo, hi, back in ((14.2, 15.2, 0.0), (15.2, 14.2, 0.04)):
                zone.quad([vec(*(p - n * back), lo), vec(*(q - n * back), hi),
                           vec(*(q - n * back), hi + 0.16), vec(*(p - n * back), lo + 0.16)],
                          PAINT, 0.8, vec(*out))
    coarse(zone, start, 0.2)
    # Garitas: por fuera del muro y sobre 12 m.
    for x, y, out in ((-54, 0, (0, 1)), (54, 0, (0, 1)), (-108, 54, (1, 0)), (108, 54, (-1, 0)),
                      (-108, 162, (1, 0)), (108, 162, (-1, 0)), (-54, 216, (0, -1)),
                      (54, 216, (0, -1))):
        c = np.array([x, y]) - np.array(out) * 1.6
        tier(zone, *c, 2.2, 12.0, 13.2, tint=1.1)
        tier(zone, *c, 2.7, 13.2, 14.0, tint=1.25, skip="")
        tier(zone, *c, 2.3, 14.0, 16.4, 1, 0.8)
        for side in SIDES:
            p = c + np.array(side) * 2.33
            if side != (-out[0], -out[1]):
                panel(zone, (*p, 15.2), side, 4.0, 1.7,
                      GUARD if side == tuple(out) else WINDOW, 0.9)
        tier(zone, *c, 2.9, 16.4, 17.0, tint=1.2, skip="")
        tier(zone, *c, 1.7, 17.0, 17.8, tint=1.1)
        at = np.array([x, y]) + np.array(out) * 1.6
        zone.spot(*at, 14.6, 5000, (out[0] * 0.35, out[1] * 0.35, -1), 95, WARM, 0.4)


def cross_walls(zone):
    """La cruz de muros: zócalo, machones y greca en relieve; encima, el adarve a la torre."""
    for x0, x1, y0, y1, height in layout(4)["blocks"]:
        if height > 0:
            continue
        zone.floor(x0, x1, y0, y1, TOP, 1, 0.8)
        if y0 == 8:  # el deflector se viste en exit_gate()
            continue
        long_x = x1 - x0 > y1 - y0
        length = max(x1 - x0, y1 - y0)
        for side in (-1, 1):
            if long_x:
                out, n = (0, side), y1 if side > 0 else y0
                at = lambda s, d: (x0 + s, n + side * d)
            else:
                out, n = (side, 0), x1 if side > 0 else x0
                at = lambda s, d: (n + side * d, y0 + s)
            strip(zone, at(0, 0.06), at(length, 0.06), 0, 4, out, DADO, 1.0, base=0)
            strip(zone, at(0, 0.14), at(length, 0.14), 9.6, 10.8, out, 10, 1.05, 1.2, lip=0.14)
            strip(zone, at(0, 0.2), at(length, 0.2), 10.8, TOP, out, 1, 1.1)
            for s, way in ((0, -1), (length, 1)):  # cantos de las bandas en los extremos
                for z0, z1, d in ((0, 4, 0.06), (9.6, 10.8, 0.14), (10.8, TOP, 0.2)):
                    a, b = at(s, 0), at(s, d)
                    zone.quad([vec(*a, z0), vec(*b, z0), vec(*b, z1), vec(*a, z1)], 1, 1.0,
                              vec(way, 0) if long_x else vec(0, way))
            count = int(length // 12)
            for k in range(count):
                s = (k + 0.5) * length / count
                if abs(s - length / 2) < 5 and long_x and length > 20:
                    continue  # ahí va la letra
                for w, low, top, d in ((1.5, 0, 4.6, 0.24), (0.8, 4.6, 9.6, 0.18)):
                    a, b = at(s - w, d), at(s + w, d)
                    strip(zone, a, b, low, top, out, 18, 1.15, lip=d)
                    for c, back, sign in ((a, at(s - w, 0), -1), (b, at(s + w, 0), 1)):
                        way = (sign, 0) if long_x else (0, sign)
                        zone.quad([vec(*c, low), vec(*back, low), vec(*back, top), vec(*c, top)],
                                  18, 0.8, vec(*way))
    # Adarve con baranda: del perímetro a la torre por encima de los muros.
    zone.part = "ceiling"
    for x0, x1, y0, y1 in ((-108, -17, 107, 109), (17, 108, 107, 109), (-1, 1, 20, 91),
                           (-1, 1, 125, 216)):
        zone.box(x0, x1, y0, y1, 12.0, 12.5, TRUSS, 6, 1.1, skip="", scale=2.0, bottom=1)
        start = len(zone.faces)
        long_x = x1 - x0 > y1 - y0
        for side in (-1, 1):
            out = (0, side) if long_x else (side, 0)
            for face in (out, (-out[0], -out[1])):
                m = ((x0 + x1) / 2, y0 if side < 0 else y1) if long_x else (
                    x0 if side < 0 else x1, (y0 + y1) / 2)
                length = max(x1 - x0, y1 - y0)
                panel(zone, (*m, 13.5), face, length, 0.14, PAINT, 0.8, scale=4.0)
                for k in range(int(length // 6) + 1):
                    p = (x0 + 0.1 + k * 6, m[1]) if long_x else (m[0], y0 + 0.1 + k * 6)
                    panel(zone, (*p, 12.96), face, 0.14, 0.92, PAINT, 0.7)
        coarse(zone, start, 0.2)
    zone.part = "base"


def pillars(zone):
    """Pilares de sillería: basa en gradas y, sobre 9 m, capitel que se abre hacia las vigas."""
    for x, y, half in layout(4)["pillars"]:
        tier(zone, x, y, half + 0.24, 0, 0.9, tint=1.2)
        tier(zone, x, y, half + 0.12, 0.9, 1.8, tint=1.1)
        for z0, z1, d in ((9.6, 10.4, 0.45), (10.4, 11.15, 0.9)):
            tier(zone, x, y, half + d, z0, z1, tint=1.2, skip="")
        zone.floor(x - half, x + half, y - half, y + half, TOP, 1, 0.8)
        for side in SIDES:  # greca bajo el capitel
            p = np.array([x, y]) + np.array(side) * (half + 0.08)
            panel(zone, (*p, 8.6), side, half * 2 + 0.16, 1.0, 10, 1.1, scale=1.0)


def exit_gate(zone):
    """La salida: portada escalonada verde que asoma sobre el deflector y el muro."""
    zone.stepped_gate(0, 0, (0, 1), GATE_HALF * 2, GATE_TOP, steps=4, step=0.9, depth=0.22,
                      tint=1.3)
    panel(zone, (0, 0.245, 7.6), (0, 1), 8, 0.5, 11, 1.0,
          uv=[(0, 0.7), (6, 0.7), (6, 0.3), (0, 0.3)])
    # Remate sobre el muro: gradas y flecha hacia abajo.
    for w, z0, z1, d in ((16, 12.0, 14.0, 0.6), (12, 14.0, 16.4, 0.4), (8, 16.4, 18.8, 0.2),
                         (5, 18.8, 21.0, 0.0)):
        zone.box(-w, w, -2.4, d, z0, z1, 18, 1, 1.35, skip="b")
        for side in (-1, 1):  # filo verde en cada grada
            inner = {16: 12, 12: 8, 8: 5, 5: 0}[w]
            panel(zone, (side * (w + inner) / 2, d + 0.05, z1 - 0.32), (0, 1), w - inner, 0.6, 11,
                  1.0, uv=[(0, 0.68), (3, 0.68), (3, 0.32), (0, 0.32)])
    panel(zone, (0, 0.72, 15.6), (0, 1), 7, 7, EXIT, 1.0)
    for side in (-1, 1):  # guía verde a lo largo del muro de la salida
        panel(zone, (side * 21, 0.2, 9.2), (0, 1), 26, 0.5, 11, 1.0,
              uv=[(0, 0.68), (9, 0.68), (9, 0.32), (0, 0.32)])
    # Deflector: por dentro, la misma flecha; por fuera, sillería.
    y0, y1 = 8, 10
    for z0, z1, d, tile, scale in ((0, 2.0, 0.24, 18, 4.0), (9.6, 10.8, 0.16, 10, 1.2)):
        zone.box(-9 - d, 9 + d, y0 - d, y1 + d, z0, z1, tile, 1, 1.2, scale=scale, bottom=1,
                 skip="b" if z0 == 0 else "")
    for side in (-1, 1):
        panel(zone, (side * 6.4, y1 + 0.1, 5.8), (0, 1), 3.2, 6.4, EXIT, 0.9,
              uv=[(0, 1), (1, 1), (1, -1), (0, -1)])
        # Flechas en el piso, a los dos lados del deflector.
        for y in (14, 20, 26):
            for w in (-1, 1):  # cheurón de pintura verde, dos brazos
                x = side * 14
                zone.quad([(x, y - 1.6, 0.03), (x + w * 1.6, y, 0.03), (x + w * 1.6, y + 0.9, 0.03),
                           (x, y - 0.7, 0.03)], 11, 0.8, UP,
                          uv=[(0, 0.44), (1, 0.44), (1, 0.39), (0, 0.39)])
    zone.area(0, 3.5, 9, 14, 2, 3000, (0.42, 1.0, 0.62), (0, -0.4, -1))
    zone.area(0, 11.6, 9.4, 14, 1, 900, (0.42, 1.0, 0.62), (0, 0.6, -1))
    zone.area(0, 4, 17, 14, 3, 5000, (0.55, 1.0, 0.72), (0, -1, -0.15))


def tower(zone):
    """El panóptico: cuerpo de huaca, corona colgada de los muros en cruz y sus reflectores."""
    for half, z0, z1 in ((BODY + 0.24, 0, 1.0), (BODY + 0.16, 1.0, 1.9), (BODY + 0.08, 1.9, 2.6)):
        tier(zone, CX, CY, half, z0, z1, tint=1.35, scale=3.0)
    z = LEDGE + 0.02
    for x0, x1, y0, y1 in ((-12, 12, 96, 97), (-12, 12, 119, 120), (-12, -11, 97, 119),
                           (11, 12, 97, 119)):
        zone.floor(x0, x1, y0, y1, z, 18, 1.5, 2.0)
    zone.quad([(-5, 103, z), (5, 103, z), (5, 113, z), (-5, 113, z)], 17, 1.4, UP, fit=True)

    zone.part = "ceiling"
    lower = ((9.0, 10.4, 11.2), (11.6, 11.2, 12.2), (14.5, 12.2, 13.6))
    for index, (half, z0, z1) in enumerate(lower):  # gradas al revés
        tier(zone, CX, CY, half, z0, z1, tint=1.45, skip="t", scale=3.0)
    for side in SIDES:  # greca en la grada que da a los patios
        n = np.array(side)
        panel(zone, (*(np.array([CX, CY]) + n * 14.56), 12.9), side, 29.12, 1.1, 10, 1.4,
              scale=1.1)
    tier(zone, CX, CY, 17, 13.6, 19.2, 1, 1.5, skip="t")
    for side in SIDES:
        n, t = np.array(side, float), np.cross(UP, vec(*side))[:2]
        for k in range(8):  # ventanal corrido, con guardias
            c = np.array([CX, CY]) + n * 17.08 + t * (k - 3.5) * 4.1
            panel(zone, (*c, 16.6), side, 3.9, 3.9, GUARD if k in (1, 4, 6) else WINDOW, 1.0)
    tier(zone, CX, CY, 18.2, 19.2, 20.2, tint=1.6, skip="")
    tier(zone, CX, CY, 13.5, 20.2, 23.6, tint=1.5)
    tier(zone, CX, CY, 10.5, 23.6, 27.0, tint=1.5)
    tier(zone, CX, CY, 7.5, 27.0, 32.0, 1, 1.4)
    for side in SIDES:  # la linterna: el ojo que se ve desde todas partes
        n, t = np.array(side, float), np.cross(UP, vec(*side))[:2]
        for k in (-1, 0, 1):
            c = np.array([CX, CY]) + n * 7.58 + t * k * 4.4
            panel(zone, (*c, 29.6), side, 4.2, 4.2, GUARD if k == 0 else WINDOW, 1.0)
    tier(zone, CX, CY, 8.6, 32.0, 33.0, tint=1.6, skip="")
    tier(zone, CX, CY, 5.4, 33.0, 34.8, tint=1.5)
    tier(zone, CX, CY, 2.8, 34.8, 36.4, tint=1.5)
    tier(zone, CX, CY, 0.25, 36.4, 44, PAINT, 0.9)
    for side in SIDES:  # baña las gradas de arriba
        zone.point(CX + side[0] * 16.5, CY + side[1] * 16.5, 22.5, 3500, WARM, 0.8)

    for sx in (-1, 1):
        for sy in (-1, 1):
            # Reflector de esquina: caja girada hacia su patio.
            aim = vec(sx, sy) / np.sqrt(2)
            across = np.cross(UP, aim)
            c = vec(CX + sx * 16.6, CY + sy * 16.6, 21.8)
            for k in (-1, 1):
                m = c + across * k * 1.7
                f = m + aim * 0.9
                r, u = across * 1.5, UP * 1.5
                zone.quad([f - r - u, f + r - u, f + r + u, f - r + u], FLOOD, 1.0, aim, fit=True)
                b = -aim * 1.6
                for p, q, o in ((r - u, r + u, across), (-r - u, -r + u, -across),
                                (-r - u, r - u, -UP), (-r + u, r + u, UP)):
                    zone.quad([f + p, f + q, f + q + b, f + p + b], 7, 0.9, o)
                zone.quad([f + b - r - u, f + b + r - u, f + b + r + u, f + b - r + u], 7, 0.8,
                          -aim)
            # Baño general del patio y, encima, el haz que se lee en el piso.
            zone.spot(*(c + aim * 1.5), 500000, (sx * 36, sy * 36, -20), 88, (1.0, 0.82, 0.58),
                      0.8)
            zone.spot(*(c + aim * 1.5), 1500000, (sx * 36, sy * 36, -32), 36, (1.0, 0.8, 0.52),
                      0.3)
            # Bañador cálido sobre la corona.
            zone.point(CX + sx * 25, CY + sy * 25, 14, 5000, WARM, 1.0)
    for side in SIDES:  # luz del vientre: la plataforma es el escenario
        x, y = CX + side[0] * 10.3, CY + side[1] * 10.3
        w, d = (12, 1.0) if side[0] == 0 else (1.0, 12)
        zone.lamp(x - w / 2, x + w / 2, y - d / 2, y + d / 2, 11.18, 13, 800, WARM)
    zone.part = "base"


def net(zone):
    """La tapa: vigas de pilar a pilar y una red de cables que cuelga de la torre."""
    zone.part = "ceiling"
    start = len(zone.faces)
    for y in (30, 85, 131, 186):
        zone.box(-HALF, HALF, y - 0.5, y + 0.5, 11.2, 12.2, TRUSS, 1, 1.2, skip="ew", scale=1.0,
                 bottom=PAINT)
    for x in (-70, -25, 25, 70):
        zone.box(x - 0.5, x + 0.5, 0, SIZE, 11.32, 12.1, TRUSS, 1, 1.2, skip="ns", scale=0.78,
                 bottom=PAINT)
    coarse(zone, start, 0.5)
    start = len(zone.faces)

    def sag(r):
        k = (r - 14.5) / (HALF - 14.5)
        return 12.5 - 1.1 * 4 * k * (1 - k)

    for r in range(24, 108, 12):
        z = sag(r)
        for side in (-1, 1):
            cable(zone, (-r, CY + side * r, z), (r, CY + side * r, z), tint=0.8)
            cable(zone, (side * r, CY - r, z), (side * r, CY + r, z), tint=0.8)
    for k in range(-8, 8):
        s = k / 8
        stops = [14.5, 48, 78, 108] if k % 2 == 0 else [48, 78, 108]
        for a, b in zip(stops, stops[1:]):
            for p, q in (((a, a * s), (b, b * s)), ((-a, -a * s), (-b, -b * s)),
                         ((-a * s, a), (-b * s, b)), ((a * s, -a), (b * s, -b))):
                cable(zone, (p[0], CY + p[1], sag(a)), (q[0], CY + q[1], sag(b)),
                      tint=0.55 if a < 48 else 0.8)
    coarse(zone, start, 0.15)
    zone.part = "base"


def build():
    court = (3, 1.25)
    zone = shell(4, floor=(3, 1.0), wall=(0, 1.0), pillar=(18, 1.05), block=(0, 1.05),
                 low=(18, 0.9), ledge=(18, 1.3), ledge_top=(6, 1.0), deck=(18, 1.1),
                 ramp_side=(18, 1.1), ceiling=None,
                 patches=[(sx * 52 - 42, sx * 52 + 42, y0, y1, *court)
                          for sx in (-1, 1) for y0, y1 in ((24, 88), (128, 192))])
    yards(zone)
    perimeter(zone)
    cross_walls(zone)
    letters(zone)
    pillars(zone)
    exit_gate(zone)
    tower(zone)
    net(zone)
    patio_doors(zone, 4, energy=5000)
    split(zone)
    # La luna: alta, fría, desde la izquierda de la entrada; y el cielo, muy suave.
    zone.spot(-190, -70, 300, 1.7e6, (190, 178, -300), 60, COLD, 5.0)
    zone.area(0, CY, 60, 200, 200, 45000, COLD)
    return zone


BAKE = {"size": 1280, "ambient": (0.20, 0.23, 0.29), "target": 0.56, "samples": 20}
