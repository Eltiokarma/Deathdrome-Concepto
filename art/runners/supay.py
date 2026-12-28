"""Supay: carro de diablada. Morro largo, cuernos que salen de la frente y máscara adelante."""
from forge import *
from paint import *

NAME = "supay"


def build():
    v = Vehicle(NAME)
    front, rear = (-0.74, 0.205), (0.62, 0.31)

    def row(z, floor, low, wide, belt, shoulder, top, crown=.62):
        """Tina de carreras vieja: panza angosta, cintura marcada y lomo redondo."""
        return (z, [(0, floor), (low, floor), (wide * .93, floor + .05), (wide, belt),
                    (wide * .90, shoulder), (wide * crown, top - .012), (0, top)])

    nose = [
        row(-1.22, .175, .10, .150, .235, .29, .305),
        row(-1.12, .135, .12, .185, .235, .325, .345),
        row(-0.90, .115, .13, .205, .25, .355, .385),
        row(-0.60, .11, .14, .225, .27, .385, .425),
        row(-0.25, .11, .16, .260, .29, .415, .460),
        row(0.05, .11, .19, .305, .31, .440, .475),
        row(0.32, .12, .21, .335, .34, .475, .490),
        row(0.62, .14, .22, .325, .37, .500, .510),
        row(0.90, .19, .21, .290, .39, .490, .515),
        row(1.06, .26, .19, .245, .40, .470, .490),
    ]
    v.shell(nose, BODY, crease={3: .45}, ends=.6, thin=.42, cuts=(
        notch((0, .235, -1.20), (.19, .085, .14), both=False),                 # hocico
        notch((.30, .335, .02), (.16, .10, .30), (0, 10, 0), (1, .7)),         # toma del costado
        notch((0, .365, 1.06), (.36, .10, .14), both=False),                   # panel trasero
        notch((0, .56, .20), (.38, .17, .46), (0, 0, 0), (1, 1), both=False),  # puesto abierto
    ))
    # Guardafangos traseros: lomos sueltos que abrazan la rueda grande.
    haunch = [(-.02, .10, .30, .40), (.14, .115, .30, .60), (.36, .12, .33, .695), (.62, .12, .36, .72),
              (.86, .115, .36, .655), (1.04, .095, .36, .50), (1.10, .07, .37, .44)]
    _haunch(v, haunch, rear)
    # Parabrisas corto y jaula: el piloto va al aire.
    v.shell([(-.10, [(0, .42), (.20, .42), (.215, .46), (.15, .475), (0, .485)]),
             (.00, [(0, .42), (.215, .42), (.225, .50), (.15, .555), (0, .575)]),
             (.05, [(0, .42), (.215, .42), (.222, .50), (.15, .57), (0, .59)])], GLASS,
            crease={2: .4}, ends=.9, thin=.7)
    v.box((0, .47, .22), (.33, .03, .40), DARK, both=False)
    v.box((0, .565, .375), (.24, .20, .06), SECOND, turn=(-14, 0, 0), taper=(.7, .8), both=False,
          bevel=.018)
    v.tube(curve([(.165, .47, .45), (.165, .64, .43), (.12, .725, .42), (0, .745, .42)], 4), .016,
           METAL, 10)
    v.tube([(.15, .66, .43), (.14, .50, .80)], .012, METAL, 8)
    # Cuernos: nacen junto al parabrisas, salen, doblan adelante y suben en punta.
    horn = curve([(.15, .43, -.16), (.27, .52, -.22), (.385, .60, -.38), (.42, .69, -.62),
                  (.375, .80, -.83), (.30, .925, -.94)], 5)
    n = len(horn)
    radii = [.062 * (1 - (i / (n - 1)) ** 1.5) + .004 for i in range(n)]
    ringed = [r * (1.10 if i % 2 else .96) if i < n * .55 else r for i, r in enumerate(radii)]
    v.tube(horn, ringed, BARE, 14, tip=True, density=1.2)
    v.lathe([(.05, -.02), (.085, -.02), (.080, .02), (.055, .03)], METAL, center=(.20, .455, -.17),
            axis="y", sides=16)
    # Máscara: cejas, ojos saltones, colmillos y lengua.
    v.lathe([(.002, .022), (.026, .016), (.037, 0), (.034, -.02), (.002, -.02)], HEAD,
            center=(.098, .340, -1.110), axis="y", sides=18)
    v.lathe([(.034, -.028), (.049, -.022), (.047, .004), (.036, .006)], METAL,
            center=(.098, .340, -1.110), axis="y", sides=18)
    v.box((.105, .388, -1.115), (.125, .020, .120), SECOND, turn=(10, -12, 24), taper=(.8, .8),
          bevel=.008)
    v.box((.105, .405, -1.095), (.105, .016, .085), BODY, turn=(10, -12, 24), taper=(.7, .8),
          bevel=.006)
    for z, y0, y1 in ((.36, .40, .60), (.92, .42, .56)):
        v.tube([(.27, y0, z), (.36, y1, z)], .014, METAL, 8)
    v.tube(curve([(.092, .190, -1.205), (.112, .195, -1.250), (.112, .245, -1.268), (.098, .305, -1.255)], 3),
           [.021, .021, .020, .019, .017, .015, .012, .009, .005, .002], BARE, 12, tip=True)
    v.lathe([(.018, -.012), (.028, -.012), (.028, .012), (.018, .012)], METAL, center=(.094, .190, -1.212),
            axis="z", sides=14)
    # Brazos de la dirección a la vista.
    for y in (.17, .29):
        v.tube([(.16, y, -.80), (.33, .205 + (y - .23) * .6, -.74)], .013, METAL, 8)
        v.tube([(.17, y, -.56), (.33, .205 + (y - .23) * .6, -.73)], .013, METAL, 8)
    v.tube([(.17, .36, -.66), (.31, .22, -.73)], .024, SECOND, 10)
    # Tubos de escape por el costado, tres que se juntan en uno.
    for k in range(3):
        v.tube(curve([(.29, .30, -.02 + k * .09), (.355, .275, .0 + k * .09), (.372, .20, .08 + k * .06),
                      (.37, .165, .24)], 3), .021, METAL, 10)
    v.tube([(.37, .162, .20), (.372, .150, .34)], [.030, .034], METAL, 12)
    # Atrás: dos ojos rojos redondos y barra de tiro.
    v.lathe([(.002, .02), (.034, .016), (.046, 0), (.046, -.03), (.002, -.03)], TAIL,
            center=(.108, .365, 1.045), axis="z", sides=20)
    v.lathe([(.046, -.03), (.060, -.03), (.060, .012), (.048, .016)], METAL,
            center=(.108, .365, 1.045), axis="z", sides=20)
    v.tube([(0, .25, 1.0), (0, .25, 1.12)], [.045, .052], METAL, 16, both=False)
    v.tube([(0, .25, 1.121), (0, .25, 1.119)], [.040, .040], DARK, 16, both=False)
    # Rabo corto terminado en flecha.
    v.tube(curve([(0, .49, .92), (0, .56, 1.02), (0, .66, 1.06)], 4), [.022] * 5 + [.015] * 4, SECOND,
           10, both=False)
    v.plate([(1.00, .640), (1.062, .755), (1.125, .650), (1.062, .672)], .022, BODY, both=False,
            bevel=.005)
    fw = v.wheel_kind(front[1], .135, style="disc", rim=.62)
    rw = v.wheel_kind(rear[1], .20, style="disc", rim=.60)
    v.wheel(fw, .395, front[0], steer=True)
    v.wheel(rw, .435, rear[0])
    v.anchors = {"Muzzle": (0, .26, -1.24), "RearEmitter": (0, .32, 1.10),
                 "SecondaryMount": (0, .62, .55), "PilotEject": (0, .62, .25)}
    return v


def _haunch(v, rows, rear):
    """Lomo del guardafango: una piel cerrada en cada lado, con el hueco de la rueda."""
    points, faces, sides = [], [], 14
    path = curve([(z, w, b, t) for z, w, b, t in rows], 3)
    for z, w, b, t in path:
        for k in range(sides):
            a = TAU * k / sides
            c, s = math.cos(a), math.sin(a)
            px, py = (abs(c) ** .75) * (1 if c > 0 else -1), (abs(s) ** .8) * (1 if s > 0 else -1)
            points.append((.425 + w * px * (.92 if s > 0 else 1), (b + t) / 2 + (t - b) / 2 * py, z))
    n = len(path)
    for i in range(n - 1):
        for k in range(sides):
            j = (k + 1) % sides
            faces.append((i * sides + k, i * sides + j, (i + 1) * sides + j, (i + 1) * sides + k))
    faces += [tuple(range(sides)), tuple(range((n - 1) * sides, n * sides))]
    v.solid(points, faces, BODY, cuts=(arch(rear[0], rear[1], .334, .300, .60),), bevel=.006,
            segments=1)


def livery(s):
    x, y, z = s.x, s.y, s.z
    up = s.n[..., 1] > .35
    black, bone, gold = (.022, .018, .018), (.80, .70, .52), (.72, .42, .08)
    # Cuernos: hueso anillado que se oscurece hacia la punta.
    horn = (s.part == BARE) & (y > .40)
    s.over(horn * 1., bone, rough=.45, metal=0)
    s.over(horn * ramp(.66, .92, y), (.10, .05, .035), rough=.35, metal=0)
    s.over(((s.part == BARE) & (y < .35)) * 1., bone, rough=.4, metal=0)
    # Llamas negras con filo de oro que corren desde el hocico.
    def flames(u, base, rise):
        wave = np.abs(((u * 4.6) % 1) - .30) / np.where(((u * 4.6) % 1) < .30, .30, .70)
        return base + rise * (1 - wave) ** 1.6
    fade = np.clip((z + 1.25) / 1.3, 0, 1)
    edge = flames(z, .235 - .02 * fade, .115)
    low = s.body & (z < .30) & (x < .37)
    s.fill(y - edge - .012, gold, where=low)
    s.fill(y - edge, black, where=low)
    # Ancas: la misma llama, hacia atrás.
    hip = s.body & (x > .30) & (z > -.05)
    edge = flames(z + .08, .46, .14)
    s.fill(y - edge - .012, gold, where=hip)
    s.fill(y - edge, black, where=hip)
    # Raya de oro del lomo y chakana en la tapa.
    s.fill(np.maximum(np.abs(x - .040) - .007, -(z + 1.02)), gold, where=up & (z < -.12))
    s.fill(chakana(x, z - .80, .062), black, where=up)
    s.fill(np.abs(chakana(x, z - .80, .076)) - .005, gold, where=up)
    # Juntas, correas del capó y pernos.
    s.seam(np.abs(z + .955), y > .15)
    s.seam(np.abs(z + .30), y > .15)
    s.seam(line(z, y, [(-.95, .30), (-.30, .335), (.10, .36)]), s.side)
    s.seam(np.abs(z - .66), up & (x < .3))
    s.louvers(z, x, (-.86, .075, -.42, .175), 9, up)
    for z0 in (-.90, -.36):
        s.fill(np.maximum(np.abs(z - z0) - .017, .335 - y), (.10, .055, .03), where=s.body & (x < .3), rough=.8)
    s.bolts(z, y, [(-.93, .22), (-.33, .22), (-.33, .30), (.28, .24)], s.side)
    s.bolts(z, y, [(.12, .56), (.26, .635), (1.0, .50), (1.02, .42)], s.side & (x > .4))
    # Lo que le pasó: hollín del escape y golpes a la vista de quien persigue, cada uno de un solo lado.
    s.soot(0, .25, 1.12, .16)
    s.strike("back", .17, .50, .06, True)
    s.strike("back", .46, .42, .06, False)
    s.strike("side", .70, .60, .08, True)
    s.finish(mud=1.1, mud_top=.28, age=1.0, nose_from=-.17)
