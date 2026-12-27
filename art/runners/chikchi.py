"""Chikchi: granizada. Tanque de placas a bisel, torreta alta, cañón largo y orugas."""
from forge import *
from paint import *

NAME = "chikchi"


def build():
    v = Vehicle(NAME)
    hull = [(-.98, .30), (-.74, .475), (.62, .475), (.98, .375), (.98, .20), (.86, .14), (-.86, .14)]
    v.plate(hull, .58, BODY, both=False, bevel=.014, cuts=(
        notch((0, .485, .80), (.42, .05, .22), (15, 0, 0), both=False),
        notch((0, .285, .985), (.46, .075, .06), both=False)))
    # Faldones: placas sueltas sobre la oruga, cada una con su canto.
    for k in range(4):
        z0 = -.84 + k * .425
        drop = .02 if k == 2 else 0
        v.plate([(z0, .27 - drop), (z0 + .03, .425), (z0 + .385, .425), (z0 + .405, .27 - drop),
                 (z0 + .33, .225 - drop), (z0 + .07, .225 - drop)], .030, BODY, center=(.535, 0, 0),
                turn=(0, 0, 5), bevel=.008)
    v.slab([(.27, -.93), (.52, -.88), (.545, -.80), (.545, .86), (.50, .96), (.27, .96)], .428, .026,
           SECOND, bevel=.006)
    # Oruga: cinta con eslabones y siete rodillos.
    loop = []
    for a in np.linspace(math.pi / 2, 3 * math.pi / 2, 9):
        loop.append((-.77 + .155 * math.cos(a), .175 + .155 * math.sin(a)))
    for a in np.linspace(-math.pi / 2, math.pi / 2, 9):
        loop.append((.77 + .155 * math.cos(a), .175 + .155 * math.sin(a)))
    v.plate(loop, .185, TYRE, center=(.42, 0, 0), bevel=.010, density=.9)
    links = 46
    ring = _along(loop, links)
    for z, y, angle in ring:
        if y > .30 and abs(z) < .74:
            continue
        v.box((.42, y, z), (.205, .022, .030), TYRE, turn=(math.degrees(angle), 0, 0), bevel=0, density=.6)
    for k, z in enumerate((-.77, -.46, -.153, .153, .46, .77)):
        big = .118 if 0 < k < 5 else .105
        v.lathe([(.002, .0), (big, .0), (big, .030), (big * .82, .036), (big * .74, .018),
                 (big * .36, .020), (big * .30, .044), (.002, .046)], RIM if k % 5 else SECOND,
                center=(.505, .160 if 0 < k < 5 else .180, z), axis="x", sides=20, density=.9)
    # Torreta: casco de ocho caras, cuello, mantelete y escotilla.
    v.lathe([(.002, .46), (.255, .46), (.255, .505), (.002, .505)], METAL, center=(0, 0, .16), axis="y",
            sides=30, both=False)
    low = [(.10, -.30), (.27, -.18), (.325, .10), (.30, .40), (.18, .56), (0, .58)]
    high = [(.09, -.12), (.17, -.06), (.205, .10), (.19, .34), (.12, .43), (0, .44)]
    points = [(x, .500, z) for x, z in low] + [(-x, .500, z) for x, z in low[-2::-1]]
    points += [(x, .735, z) for x, z in high] + [(-x, .735, z) for x, z in high[-2::-1]]
    n = len(points) // 2
    v.solid(points, [tuple(range(n)), tuple(range(n, 2 * n))] + [
        (i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)], BODY, both=False, bevel=.014,
        cuts=(notch((.265, .62, .27), (.09, .11, .17), (0, 6, -28)),))
    v.lathe([(.002, .73), (.125, .73), (.130, .752), (.112, .775), (.002, .785)], SECOND,
            center=(.0, 0, .20), axis="y", sides=24, both=False)
    v.lathe([(.090, .77), (.105, .77), (.105, .80), (.090, .80)], METAL, center=(0, 0, .20), axis="y",
            sides=24, both=False)
    v.box((0, .815, .10), (.14, .055, .05), GLASS, both=False, bevel=.010)
    v.box((0, .845, .115), (.16, .014, .09), BODY, both=False, bevel=.004)
    v.box((0, .610, -.255), (.24, .165, .14), SECOND, turn=(-8, 0, 0), taper=(.86, .9), both=False,
          bevel=.018)
    barrel = [(-.20, .066), (-.36, .062), (-.37, .052), (-.60, .048), (-.61, .064), (-.72, .064),
              (-.73, .046), (-.96, .042), (-.965, .062), (-1.075, .062), (-1.08, .046)]
    v.lathe([(.030, -1.06)] + [(r, z) for z, r in barrel[::-1]] + [(.030, -.20)], METAL,
            center=(0, .610, 0), axis="z", sides=22, both=False)
    v.lathe([(.002, -1.045), (.034, -1.045), (.034, -1.02), (.002, -1.02)], GLOW, center=(0, .610, 0),
            axis="z", sides=16, both=False)
    for z in (-1.045, -1.010):
        v.box((.058, .610, z), (.020, .050, .014), DARK, bevel=0, density=.5)
    # Lanzagranizo: dos racimos de tubos en los hombros de la torreta.
    for j in range(2):
        for k in range(2):
            c = (.262 + j * .052, .600 + k * .055 - j * .012, .15)
            v.lathe([(.017, 0), (.025, 0), (.025, .19), (.002, .19), (.002, .02), (.017, .02)], METAL,
                    center=c, axis="z", sides=12)
    # Faros, luces, cables, remolque, antena y bultos.
    v.box((.225, .400, -.862), (.085, .040, .05), HEAD, turn=(-36, 0, 0), bevel=.010)
    v.box((.225, .428, -.845), (.110, .014, .08), SECOND, turn=(-36, 0, 0), bevel=.004)
    v.box((.150, .285, .965), (.105, .042, .035), TAIL, bevel=.008)
    v.tube(curve([(.20, .455, -.70), (.235, .492, -.50), (.225, .492, .0), (.235, .492, .50)], 4), .012,
           METAL, 8)
    v.lathe([(.020, 0), (.030, 0), (.030, .07), (.002, .07), (.002, .02), (.020, .02)][::-1], METAL,
            center=(.10, .215, .965), axis="z", sides=14)
    v.lathe([(.062, -.13), (.070, -.12), (.070, .12), (.062, .13), (.002, .13), (.002, -.13)], SECOND,
            center=(.36, .505, .72), axis="x", sides=20)
    v.tube([(.155, .72, .40), (.166, .858, .520)], [.008, .004], DARK, 6, both=False)
    v.box((.41, .468, .30), (.14, .055, .26), SECOND, bevel=.010)
    for k in range(5):
        v.box((0, .478 - k * .009, .725 + k * .038), (.38, .010, .022), SECOND, turn=(-28, 0, 0), both=False,
              bevel=0, density=.6)
    v.anchors = {"Muzzle": (0, .61, -1.09), "RearEmitter": (0, .30, 1.0),
                 "SecondaryMount": (0, .84, .2), "PilotEject": (0, .80, .2)}
    return v


def _along(loop, count):
    """Reparte `count` puntos parejos por la cinta, con el ángulo de su cara."""
    pts = np.array(loop + [loop[0]])
    seg = np.linalg.norm(np.diff(pts, axis=0), axis=1)
    total, out = np.concatenate([[0], np.cumsum(seg)]), []
    for d in np.linspace(0, total[-1], count, endpoint=False):
        i = min(int(np.searchsorted(total, d, "right")) - 1, len(seg) - 1)
        p = pts[i] + (pts[i + 1] - pts[i]) * (d - total[i]) / seg[i]
        way = pts[i + 1] - pts[i]
        out.append((p[0], p[1], math.atan2(-way[1], way[0])))
    return out


def livery(s):
    x, y, z = s.x, s.y, s.z
    up = s.n[..., 1] > .45
    deep, white = (.055, .10, .15), (.86, .90, .92)
    plate = s.part == BODY
    # Camuflaje de invierno: manchas grandes de borde duro.
    blot = fbm(s.p * np.array([1, 1.4, 1], np.float32), 2.6)
    s.fill((.560 - blot) * .8, deep, where=plate)
    # Granizo: un rombo por placa, como las hondas tejidas, y una hilera en la torreta.
    middle = -.84 + .205 + np.round((z + .635) / .425) * .425
    hail = np.abs(z - middle) + np.abs(y - .335) * 1.25
    skirt = plate & s.side & (x > .5) & (y < .43)
    s.fill(np.where(skirt, hail - .070, 9), white)
    s.fill(np.where(skirt, hail - .044, 9), deep)
    s.fill(np.where(skirt, hail - .020, 9), white)
    turret = plate & (y > .50) & (y < .74) & s.side
    beads = np.abs(((z / .074) % 1) - .5) * .074 + np.abs(y - .555) * 1.1
    s.fill(np.where(turret, np.abs(y - .555) - .036, 9), deep)
    s.fill(np.where(turret, beads - .026, 9), white)
    # Junta y pernos de cada placa.
    s.seam(np.abs(z + .60), up & (x < .28))
    s.seam(np.abs(z - .58), up & (x < .28))
    s.seam(np.abs(x - .245), (s.n[..., 2] < -.3) & plate & (y < .5))
    s.bolts(z, y, [(-.80 + k * .425 + d, .395) for k in range(4) for d in (.02, .32)], s.side & (x > .5), .0085)
    s.bolts(z, y, [(-.74 + k * .425 + d, .250) for k in range(4) for d in (.02, .20)], s.side & (x > .5), .0065)
    s.bolts(x, y, [(.05, .20), (.16, .20), (.27, .20), (.27, .26)], (np.abs(s.n[..., 2]) > .3) & (np.abs(z) > .8), .008)
    s.bolts(z, y, [(-.02, .54), (.14, .54), (.42, .54)], s.side & (y > .5) & (x < .36), .008)
    # Hollín del escape y tapa de atrás con su junta: es lo que mira quien persigue.
    back = (s.n[..., 2] > .3) & plate & (z > .9)
    s.seam(np.abs(y - .392), back & (x < .30))
    s.seam(np.abs(x - .30), back & (y < .392) & (y > .16))
    s.bolts(x, y, [(.08, .415), (.22, .415), (.325, .36), (.325, .30)], back, .008)
    s.over(ramp(.13, .03, np.hypot(x - .16, (y - .235) * .8)) * back, (.02, .019, .018), rough=.85, k=.7)
    # Golpes a la vista de quien persigue, uno por lado.
    s.dent(x, y, (.20, .42), .085, True, (s.n[..., 2] > .3) & plate)
    s.dent(z, y, (.12, .64), .10, False, s.side & plate & (x < .36))
    s.dent(z, y, (.44, .33), .055, True, skirt)
    # Las orugas llevan metal gastado en el canto del eslabón.
    link = s.part == TYRE
    s.over(link * ramp(.45, .6, fbm(s.p, 30)), (.16, .15, .14), rough=.5, metal=.6, k=.7)
    s.finish(mud=1.35, mud_top=.36, age=1.2)
