"""Kuntur: cóndor planeando. Alas de plumas, collar blanco, pico y dos turbinas.

De atrás mandan las alas: las plumas suben en V y la cola, los timones y las turbinas quedan chicos (docs/03 §3).
"""
from forge import *
from paint import *

NAME = "kuntur"


def build():
    v = Vehicle(NAME)

    def row(z, floor, wide, belt, top, crown=.55):
        return (z, [(0, floor), (wide * .55, floor + .008), (wide * .93, floor + (belt - floor) * .55),
                    (wide, belt), (wide * .82, belt + (top - belt) * .62), (wide * crown, top - .01), (0, top)])

    body = [
        row(-1.20, .175, .022, .20, .215), row(-1.10, .165, .055, .235, .285),
        row(-0.95, .16, .095, .255, .335), row(-0.78, .15, .125, .265, .365),
        row(-0.55, .135, .155, .265, .385), row(-0.25, .125, .200, .265, .405),
        row(0.10, .12, .200, .27, .415), row(0.45, .13, .184, .275, .405),
        row(0.80, .16, .148, .285, .375), row(1.02, .20, .101, .285, .345),
    ]
    v.shell(body, BODY, crease={3: .6}, ends=.5, thin=.62, cuts=(
        notch((0, .16, -.70), (.180, .37, .37), both=False),
        notch((.222, .30, -.02), (.13, .085, .20), (0, 14, 0), (1, .8)),
        notch((0, .275, 1.02), (.17, .06, .10), both=False)))
    # Cabina larga de burbuja.
    v.shell([(z, [(0, .33), (w, .33), (w, y - .06), (w * .72, y - .018), (0, y)]) for z, w, y in (
        (-.66, .035, .375), (-.48, .098, .43), (-.24, .135, .478), (.04, .135, .482), (.26, .09, .435),
        (.38, .03, .405))], GLASS, ends=.3, thin=.5)
    v.tube(curve([(.0, .435, -.485), (.095, .405, -.47), (.12, .355, -.45)], 3), .008, SECOND, 8)
    v.tube(curve([(0, .488, -.10), (.10, .458, -.10), (.142, .38, -.10)], 3), .010, BODY, 8)
    # Pico curvo de metal.
    v.tube(curve([(0, .235, -1.10), (0, .235, -1.19), (0, .205, -1.245), (0, .150, -1.250)], 4),
           [.062, .058, .053, .048, .043, .038, .033, .028, .023, .017, .010, .004, .002], METAL, 14,
           tip=True, both=False, squash=.85)
    # Ala: raíz gruesa y seis plumas que se abren como dedos.
    root = [(.14, -.42), (.36, -.12), (.46, .10), (.47, .62), (.34, .70), (.14, .66)]
    v.slab(root, .292, .062, BODY, bevel=.014)
    wide = .085
    for k in range(6):
        t = k / 5
        p0 = np.array([.40 - .10 * t, .03 + .115 * k])
        reach = np.array([.665 - .02 * t - .16 * t * t, .16 + .84 * t]) - p0
        reach *= 1 + .35 * (1 - t) ** 1.5
        along = reach / np.linalg.norm(reach)
        across = np.array([-along[1], along[0]])
        outline = [-across * wide, reach * .62 - across * wide * .98, reach - across * wide * .42,
                   reach + along * .012, reach + across * wide * .30, reach * .60 + across * wide * .85,
                   across * wide]
        # Cada pluma gira en su raíz: la de adelante sube 42 grados y la última casi nada.
        v.slab([tuple(q) for q in outline], 0, .020, BODY, bevel=.006, turn=(-6, 0, 42 - 39 * t),
               center=(p0[0], .362 - .010 * k, p0[1]))
    # Turbinas bajo el ala, con toma, tobera y brillo.
    v.lathe([(.051, -.24), (.062, -.262), (.073, -.24), (.081, -.10), (.081, .30), (.072, .56),
             (.058, .70), (.050, .70), (.058, .52), (.051, .0)], BODY, center=(.335, .225, .22),
            axis="z", sides=26)
    v.lathe([(.002, -.20), (.020, -.16), (.055, -.14), (.055, -.08), (.002, -.08)], METAL,
            center=(.335, .225, .22), axis="z", sides=22)
    v.lathe([(.061, .56), (.075, .555), (.064, .715), (.055, .72)], METAL, center=(.335, .225, .22),
            axis="z", sides=26)
    v.lathe([(.002, .64), (.051, .64), (.051, .60), (.002, .60)], TAIL, center=(.335, .225, .22),
            axis="z", sides=20)
    v.lathe([(.002, .73), (.016, .66), (.022, .62), (.002, .60)], METAL, center=(.335, .225, .22),
            axis="z", sides=14)
    # Timones dobles y cola en abanico.
    v.plate([(.62, .352), (.86, .452), (1.02, .458), (1.06, .445), (1.02, .33), (.70, .325)], .026, BODY,
            center=(.10, .008, 0), turn=(0, 0, -16), bevel=.008)
    v.slab([(0, .86), (.12, .84), (.215, 1.10), (.15, 1.15), (.075, 1.12), (0, 1.175)], .315, .018,
           BODY, bevel=.005)
    v.box((0, .278, 1.0), (.14, .035, .05), TAIL, both=False, bevel=.006)
    # Ojos, garras y tren.
    v.box((.066, .285, -1.045), (.022, .024, .085), HEAD, turn=(-14, 16, 0), bevel=.005)
    v.box((.068, .306, -1.03), (.030, .012, .13), SECOND, turn=(-14, 16, 0), bevel=.004)
    v.tube([(.083, .17, -.70), (.083, .29, -.62)], .012, METAL, 8)
    v.tube(curve([(.22, .24, .36), (.33, .20, .44), (.405, .16, .50)], 3), .024, SECOND, 10)
    nose_w = v.wheel_kind(.165, .095, style="disc", rim=.60)
    main_w = v.wheel_kind(.165, .115, spokes=6, rim=.62)
    v.wheel(nose_w, .0, -.70, steer=.18)        # con más giro, la rueda atraviesa la nariz
    v.wheel(main_w, .43, .50)
    v.anchors = {"Muzzle": (0, .22, -1.26), "RearEmitter": (0, .28, 1.12),
                 "SecondaryMount": (0, .46, .3), "PilotEject": (0, .48, -.1)}
    return v


def livery(s):
    x, y, z = s.x, s.y, s.z
    up = s.n[..., 1] > .35
    black, red = (.020, .021, .024), (.42, .045, .03)
    wing = s.body & (x > .20) & (y > .245) & (z > -.45) & (z < 1.02)
    # Plumas: raya central, barbas y punta negra, como el cóndor adulto.
    reach = np.hypot(x, z - .18)
    s.fill(np.where(wing, .455 - reach + .02 * np.sin(z * 40), 9), black)
    s.fill(np.where(s.body & (x < .23) & (z > .90), .985 - z, 9), black)
    rib = np.abs(((z * .82 + x * .57) * 62) % 1 - .5)
    s.color *= (1 - .22 * ramp(.36, .5, rib) * wing * (reach > .30))[..., None]
    s.h -= ramp(.36, .5, rib) * wing * (reach > .30) * .0007
    fin = s.body & (y > .36) & (z > .60) & (x < .24)
    s.fill(np.where(fin, y - .425, 9), black)
    s.fill(np.where(fin, np.abs(y - .412) - .005, 9), red)
    # Collar blanco entre el cuello pelado, rojizo, y el cuerpo.
    neck = s.body & (z < -.72)
    ruff = -.80 + .022 * np.abs(((y * 26) % 1) - .5) * 2 + .10 * (y - .25)
    s.fill(np.where(neck, z - ruff, 9), red, rough=.5)
    s.fill(np.where(neck, np.abs(z - ruff - .012) - .012, 9), black)
    # Lomo negro con franja tejida.
    s.fill(np.where(s.body & (x < .10) & up, .42 - z, 9), black)
    step = np.abs(((x * 30) % 1) - .5) * .05
    s.fill(np.where(s.body & (x < .16) & up & (z > .1), np.abs(z - .56 - step) - .012, 9), red)
    # Cápsulas: aro negro y flecha.
    pod = s.body & (np.hypot(x - .335, y - .225) < .090) & (y < .30)
    s.fill(np.where(pod, np.abs(z - .10) - .020, 9), black)
    s.fill(np.where(pod, np.abs(z - .145) - .006, 9), red)
    s.seam(np.abs(z - .34), pod)
    s.seam(np.abs(z - .74), pod)
    # Tobera quemada: en fierro claro era un tercer tono que competía con las plumas.
    s.over((s.part == METAL) & (z > .70) & (y < .34), (.062, .056, .054), rough=.45, metal=.8)
    # Juntas del casco y pernos en la raíz del ala.
    for at in (-.52, -.10, .34, .74):
        s.seam(np.abs(z - at), (x < .25) & (y < .42) & ~wing)
    s.seam(line(x, z, [(.20, -.30), (.38, -.02), (.385, .60)]), up & wing)
    s.seam(np.abs(z - .22), up & wing & (x < .385))
    s.bolts(x, z, [(.225, -.18), (.25, .02), (.25, .42), (.36, .10), (.36, .50), (.29, .60)], up & wing, .0055)
    # Lo que le pasó: hollín del escape y golpes a la vista de quien persigue, cada uno de un solo lado.
    s.soot(.38, .24, .95, .20, .6)
    s.strike("side", .75, .40, .05, True)
    s.strike("top", .30, .45, .05, False)
    s.strike("side", -.2, .30, .045, False)
    s.finish(mud=.8, mud_top=.24, dust=(.17, .14, .105), age=0.6, nose_from=.02)
