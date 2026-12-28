"""Puma: gato agazapado visto de atrás. Cuerpo bajo, orejas en las esquinas y ojos de luz.

Las orejas van sobre las ancas, no en el techo: así el lomo queda hundido entre ellas y en negro
no se confunde con la torreta del Chikchi ni con los cuernos del Supay (docs/03 §3).
"""
from forge import *
from paint import *

NAME = "puma"


def ring(v, outer, inner, z0, z1, paint, **more):
    """Marco cerrado en el plano (x, y), de z0 a z1."""
    n = len(outer)
    points = [(x, y, z) for z in (z0, z1) for line_ in (outer, inner) for x, y in line_]
    faces = []
    for i in range(n):
        j = (i + 1) % n
        faces += [(i, j, n + j, n + i), (2 * n + i, 2 * n + j, 3 * n + j, 3 * n + i),
                  (i, j, 2 * n + j, 2 * n + i), (n + i, n + j, 3 * n + j, 3 * n + i)]
    v.solid(points, faces, paint, **more)


def build():
    v = Vehicle(NAME)
    v.slim_bevel = .009
    front, rear = (-0.68, 0.20), (0.68, 0.265)

    def row(z, floor, belly, sill, wide, mid, shoulder, crown, deck, top, arm=None):
        """floor/belly: panza; wide: semiancho; shoulder: alto del guardabarros; top: lomo."""
        return (z, [(0, floor), (belly, floor), (wide * .97, sill), (wide, mid),
                    (wide * crown, shoulder), arm or (wide * .68, shoulder * .45 + deck * .55),
                    (wide * .50, deck), (0, top)])

    body = [
        row(-1.17, .10, .20, .11, .27, .14, .170, .93, .175, .180),
        row(-1.08, .08, .25, .10, .37, .155, .230, .94, .200, .205),
        row(-0.92, .08, .26, .10, .43, .21, .40, .84, .235, .24, (.255, .355)),
        row(-0.70, .08, .26, .10, .455, .26, .535, .78, .265, .27, (.245, .500)),
        row(-0.48, .08, .26, .10, .43, .23, .455, .80, .29, .305, (.25, .405)),
        row(-0.20, .09, .29, .11, .35, .20, .315, .93, .32, .33),
        row(0.12, .09, .32, .11, .36, .21, .33, .95, .335, .335),
        row(0.42, .09, .32, .12, .485, .30, .575, .84, .335, .335, (.305, .50)),
        row(0.68, .11, .30, .14, .545, .36, .745, .80, .345, .34, (.29, .665)),
        row(0.92, .16, .30, .19, .530, .36, .62, .84, .36, .355, (.31, .55)),
        row(1.12, .23, .30, .25, .455, .34, .46, .90, .435, .435),
    ]
    v.shell(body, BODY, crease={2: .5, 4: .25}, ends=.75, cuts=(
        arch(front[0], front[1], .222, .262), arch(rear[0], rear[1], .289, .345),
        notch((.455, .235, .235), (.17, .15, .30), (0, -14, 0), (1, .8)),      # toma lateral
        notch((0, .175, -1.17), (.40, .055, .16), both=False),                    # boca
        notch((0, .345, 1.14), (.79, .145, .12), both=False),                       # panel trasero
    ))
    # Cabina: gota de vidrio con techo de chapa, baja y corrida hacia atrás.
    glass = [(-0.40, .09, .15, .285), (-0.24, .195, .245, .345), (-0.02, .245, .29, .42),
             (0.22, .255, .295, .445), (0.46, .225, .28, .425), (0.72, .14, .21, .375)]
    v.shell([(z, [(0, .24), (low + .02, .24), (low, .28), (high * .80, top - .030),
                  (high * .42, top), (0, top + .006)]) for z, high, low, top in glass],
            GLASS, crease={3: .35}, ends=.2, thin=.45)
    roof = [(-0.05, .14, .426), (0.10, .18, .452), (0.28, .185, .460), (0.50, .15, .436),
            (0.80, .08, .350)]
    v.shell([(z, [(0, y - .03), (w, y - .035), (w * 1.02, y - .012), (w * .7, y + .004),
                  (0, y + .012)]) for z, w, y in roof], BODY, crease={2: .6}, ends=.6, thin=.5)
    # Orejas sobre las ancas: triángulo ancho visto de atrás, aleta echada adelante de costado.
    def ear(line_, lift, deep, paint, back=.985, **more):
        """Contorno visto de atrás; se afina hacia la punta y se inclina hacia adelante."""
        n, points = len(line_), []
        for thick in (0, 1):
            for px, py in line_:
                t = min(max((py - .42) / .40, 0), 1)      # 0 en el anca, 1 en la punta
                points.append((px, py, back - .10 * t - thick * (.022 + deep * (1 - t) ** 1.4) - lift))
        v.solid(points, [tuple(range(n)), tuple(range(n, 2 * n))] +
                [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)], paint, **more)

    ear([(.215, .345), (.500, .345), (.518, .55), (.512, .69), (.485, .82), (.415, .735), (.31, .585)],
        0, .30, BODY, bevel=.012)
    # Ojos rasgados con ceja, y colmillos del labio.
    v.stick(.292, -0.985, (.150, .024, .058), HEAD, lift=.003, yaw=-26, roll=6, bevel=.008)
    v.stick(.294, -0.945, (.175, .024, .034), SECOND, lift=.008, yaw=-26, roll=6, bevel=.006)
    v.slab([(0, -1.205), (.20, -1.185), (.32, -1.10), (.36, -.98), (.30, -.98), (0, -1.0)], .095,
           .018, SECOND, bevel=.005, both=True)
    v.box((.155, .125, -1.165), (.022, .07, .03), METAL, turn=(12, 0, 0), taper=(.5, .5), bevel=.004)
    # Bajos, faldón y difusor.
    v.slab([(.33, -.40), (.435, -.36), (.425, .30), (.46, .37), (.33, .40)], .095, .03, SECOND)
    for x in (.135, .255):      # ninguna cruza el escape
        v.plate([(.86, .10), (1.16, .17), (1.17, .255), (.92, .22)], .016, SECOND, center=(x, 0, 0))
    # Ojo de gato: contorno que alumbra y tres tajos apagados adentro, en caja negra.
    v.box((0, .345, 1.085), (.78, .14, .03), DARK, both=False, density=.6)
    ring(v, [(.105, .295), (.33, .285), (.392, .345), (.388, .408), (.20, .385)],
         [(.150, .312), (.322, .305), (.366, .350), (.364, .380), (.212, .362)],
         1.095, 1.135, TAIL, bevel=.004)
    for x in (.215, .270, .325):
        v.box((x, .340, 1.108), (.018, .062, .02), TAIL, turn=(0, 0, 24), bevel=.004)
    lens = [(.150, .312), (.322, .305), (.366, .350), (.364, .380), (.212, .362)]
    v.solid([(x, y, z) for z in (1.098, 1.106) for x, y in lens],
            [tuple(range(5)), tuple(range(5, 10))] + [(i, (i + 1) % 5, (i + 1) % 5 + 5, i + 5)
                                                      for i in range(5)], TAIL, bevel=0)
    # La luz dobla la esquina: a ras de la chapa y en su caja negra.
    v.box((.450, .372, 1.072), (.026, .062, .112), DARK, turn=(0, -17, 0), bevel=.004)
    v.box((.454, .372, 1.072), (.026, .038, .088), TAIL, turn=(0, -17, 0), bevel=.004)
    v.box((0, .345, 1.10), (.165, .112, .016), BODY, both=False, density=1.6, bevel=.005)
    # Escape doble al centro.
    can = [(.030, 0), (.042, 0), (.046, .10), (.040, .115), (.033, .105), (.028, .02)]
    v.lathe(can, METAL, center=(.052, .225, 1.05), axis="z", sides=20, both=True)
    v.lathe([(.003, 0), (.032, 0), (.032, .012), (.003, .012)], DARK, center=(.052, .225, 1.07),
            axis="z", sides=14)
    # Labio de cola a ras del lomo, y espejos.
    v.slab([(-.40, 1.0), (0, 1.03), (.40, 1.0), (.44, 1.05), (.43, 1.155), (0, 1.18), (-.43, 1.155),
            (-.44, 1.05)], .452, .018, BODY, both=False)
    v.tube(curve([(.215, .315, -.20), (.285, .355, -.21), (.325, .365, -.20)], 3), .011, SECOND, 8)
    v.box((.345, .375, -.19), (.075, .045, .06), BODY, turn=(0, -14, 0), taper=(.9, .7), bevel=.010)
    # Rejillas del motor, apoyadas en el techo.
    for k in range(4):
        v.stick(.058 - .004 * k, .50 + k * .066, (.075 - .008 * k, .012, .030), SECOND, lift=.005,
                bevel=.003, density=.6)
    fw = v.wheel_kind(front[1], .175, spokes=5)
    rw = v.wheel_kind(rear[1], .215, spokes=5)
    v.wheel(fw, .382, front[0], steer=.14)        # más hueco para girar se abriría paso por el capó
    v.wheel(rw, .415, rear[0])
    v.anchors = {"Muzzle": (0, .2, -1.2), "RearEmitter": (0, .3, 1.16), "SecondaryMount": (0, .54, .4),
                 "PilotEject": (0, .54, .15)}
    return v


def livery(s):
    x, y, z = s.x, s.y, s.z
    side, top = s.side & (s.part == BODY), (~s.side) & (s.part == BODY)
    # Pecho y quijada en crema, como el puma; el borde baja en curva hacia atrás.
    edge = .185 + .05 * np.sin(z * 4.2 + .9)
    s.fill(np.where(y < .40, y - edge, 9), (.80, .69, .52), where=s.body)
    s.fill(np.abs(y - edge) - .009, (.022, .02, .022), where=s.body & (y < .4))
    # Zarpazos en las ancas: cuatro tajos que se afinan.
    for k in range(4):
        z0, y0 = .30 + k * .085, .66 - k * .012
        d = line(z, y, [(z0, y0), (z0 + .10, y0 - .16), (z0 + .13, y0 - .30)])
        thick = .019 * np.clip((y - (y0 - .31)) / .30, 0, 1) ** .6 * np.clip((y0 + .10 - y) / .10, 0, 1)
        s.fill(d - thick, (.022, .02, .022), where=(x > .33) & (z > .2))
    # Y tres en la espalda de cada oreja, para que no sea un triángulo liso.
    ear = (s.part == BODY) & (s.n[..., 2] > .4) & (z > .8) & (z < 1.0) & (y > .575) & (x > .2)
    for k in range(3):
        x0, y0, long = .474 - k * .052, .735 - k * .062, .20 - k * .03
        d = line(x, y, [(x0, y0), (x0 - .022, y0 - long * .5), (x0 - .060, y0 - long)])
        s.fill(d - .0125 * np.clip((y - y0 + long) / long, 0, 1) ** .6 * np.clip((y0 + .05 - y) / .05, 0, 1),
               (.022, .02, .022), where=ear)
    # Raya del lomo, partida en dos, hasta la nariz.
    s.fill(np.abs(x - .058) - .024, (.022, .02, .022), where=(~s.side) & (y > .15) & (s.n[..., 1] > .2))
    # Chapas: capó, puerta, guardafangos y tapa del motor.
    up = s.n[..., 1] > .35
    s.seam(line(x, z, [(0, -.98), (.20, -.96), (.235, -.80), (.235, -.50), (.17, -.40), (0, -.38)]), up & (z < -.3))
    s.seam(line(z, y, [(-.30, .42), (-.27, .15), (.13, .15), (.20, .30), (.17, .44)]), s.side)
    s.seam(np.abs(z + .43), (y < .60) & (x > .25))
    s.seam(line(z, y, [(.42, .62), (.40, .40), (.37, .10)]), s.side)
    s.seam(line(x, z, [(0, .97), (.19, .95), (.225, .62), (.19, .46)]), up & (z > .4) & (y < .45))
    s.bolts(x, z, [(.215, -.93), (.215, -.75), (.215, -.55), (.12, -.94)], up & (z < -.3))
    s.bolts(z, y, [(-.24, .19), (.09, .19), (-.255, .36), (.14, .36), (-.46, .20), (-.46, .30)], s.side, .0055)
    # Tapa de atrás: junta con filo claro abajo, y pernos.
    back = (s.n[..., 2] > .5) & (s.part == BODY) & (z > 1.0)
    s.seam(np.abs(y - .452), back & (x < .44), width=.0105, depth=.004)
    s.over(ramp(.004, .002, np.abs(y - .440)) * back * (x < .44), (1, .95, .85), 1., k=.5)
    s.seam(np.abs(x - .425), back)
    s.bolts(x, y, [(.445, .45), (.445, .30), (.40, .235), (.18, .235)], back)
    s.louvers(z, x, (-.86, .33, -.62, .43), 5, up & (y > .3))
    # Placa con la huella, entre los dos ojos.
    plate = (s.n[..., 2] > .5) & (s.part == BODY) & (x < .09) & (np.abs(y - .345) < .06)
    paw = np.minimum(np.hypot(x / 1.35, y - .328) - .021, np.minimum(
        np.hypot(x - .016, (y - .371) * .8) - .0100, np.hypot(x - .041, (y - .358) * .8) - .0092))
    s.fill(paw, (.022, .02, .022), where=plate)
    # Posición: manda el contorno. Al frenar el sombreador llena también lo de adentro.
    inner = (s.part == TAIL) & (z < 1.122) & (np.abs(y - .34) < .042) & (x > .14) & (x < .368)
    s.glow[inner], s.color[inner] = .05, (.30, .008, .004)
    # Lo que le pasó: hollín del escape y golpes a la vista de quien persigue, cada uno de un solo lado.
    s.soot(.055, .22, 1.13, .17)
    s.strike("back", .46, .50, .05, True)
    s.strike("side", .62, .58, .07, False)
    s.strike("top", .33, 1.05, .05, False)
    s.finish(age=0.65)
