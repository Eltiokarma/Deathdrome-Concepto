"""Torre de fusión. Lo que choca es un cilindro de 0,8 m de radio y 1,6 m de alto: el dibujo
lo llena y solo sobresale por arriba. Rojo con blanco es suyo y de nadie más."""
from build import PLATE, STEEL, WORN, Prop, at, ngon

LIMIT = 2000
RED, WHITE = ((0.72, 0.03, 0.02), 0.0, 0.8), ((0.85, 0.83, 0.78), 0.0, 0.7)
DULL_RED, DULL_WHITE = ((0.2, 0.055, 0.05), 0.0, 0.3), ((0.3, 0.3, 0.3), 0.0, 0.3)
CORE, HEART = ((1.0, 0.28, 0.03), 0.0, 2.0), ((1.0, 0.72, 0.3), 0.0, 2.0)
COPPER = ((0.62, 0.17, 0.03), 0.0, 1.0)
ASH, DULL_COPPER = ((0.05, 0.05, 0.06), 0.0, 0.2), ((0.17, 0.1, 0.075), 0.0, 0.3)


def tower(name, charged):
    p = Prop(name, LIMIT)
    red, white = (RED, WHITE) if charged else (DULL_RED, DULL_WHITE)
    # Base pisada: el canto gastado va abajo, donde pegan las ruedas.
    p.loft([ngon(12, 0.8, 0.0, 0.5), ngon(12, 0.8, 0.24, 0.5), ngon(12, 0.7, 0.36, 0.5)],
           lambda step, _side: PLATE if step == 0 else WORN, open_below=True)
    # Núcleo: columna encendida, o ceniza hundida.
    top = 1.36 if charged else 0.86
    p.loft([ngon(8, 0.42, 0.34), ngon(8, 0.34, (0.34 + top) / 2), ngon(8, 0.42, top)],
           [CORE, HEART] if charged else ASH, open_below=True)
    # Bobina: tres vueltas; descargada, caídas y juntas.
    for index, z in enumerate((0.56, 0.85, 1.14) if charged else (0.45, 0.6, 0.78)):
        p.ring([(0.5, z), (0.62, z - 0.07), (0.64, z + 0.07)], 8,
               COPPER if charged else DULL_COPPER,
               at(rx=0 if charged else (4, -5, 9)[index]))
    # Cuatro montantes y collar a rayas, al ras de lo que choca.
    for turn in range(4):
        post = [(-0.1, 0.62), (0.1, 0.62), (0.1, 0.78), (-0.1, 0.78)]
        p.loft([[(x, y, 0.32 + 0.33 * k) for x, y in post] for k in range(4)],
               [(red, white)[(k + turn) % 2] for k in range(3)], at(rz=turn * 90 + 45),
               caps=False)
    p.ring([(0.8, 1.3), (0.8, 1.6), (0.46, 1.6), (0.52, 1.3)], 12,
           lambda i, s: STEEL if i in (2, 3) else (red, white)[s % 2], at(rz=15), skip=(3,))
    if charged:
        # Remate arriba y encendido: así se ve desde lejos que muerde.
        p.loft([ngon(6, 0.4, 1.56), ngon(6, 0.14, 1.96)], STEEL, open_below=True)
        p.loft([[(0, 0, 1.9)], ngon(6, 0.27, 2.14), ngon(6, 0.27, 2.32), [(0, 0, 2.62)]],
               [CORE, HEART, HEART])
        for turn in range(3):
            p.tube([(0.5, 0, 1.55), (0.62, 0, 1.95), (0.42, 0, 2.3)], [0.08, 0.07, 0], 3, white,
                   at(rz=turn * 120 + 30), tip=True)
    else:
        # Remate caído dentro del collar, con las púas abiertas.
        p.loft([ngon(6, 0.36, 0.0), ngon(6, 0.14, 0.34), [(0, 0, 0.5)]], ASH,
               at(x=0.1, z=1.34, ry=34))
        for turn in range(3):
            p.tube([(0.5, 0, 1.55), (0.7, 0, 1.7), (0.86, 0, 1.68)], [0.08, 0.07, 0], 3, PLATE,
                   at(rz=turn * 120 + 30), tip=True)
    return p


def build():
    return [tower("charged", True), tower("spent", False)]
