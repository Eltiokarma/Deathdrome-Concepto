"""Illapa: rayo. Dos ruedas en línea, casi solo filo: aleta en zigzag y bobinas a los lados."""
from forge import *
from paint import *

NAME = "illapa"


def build():
    v = Vehicle(NAME)
    front, rear = (-.70, .255), (.62, .285)

    def row(z, low, wide, belt, top, foot=.45, crown=.50):
        return (z, [(0, low), (wide * foot, low + .004), (wide * .86, low + (belt - low) * .45), (wide, belt),
                    (wide * .80, belt + (top - belt) * .60), (wide * crown, top - .012), (0, top)])

    body = [row(-1.20, .235, .022, .275, .30), row(-1.10, .215, .070, .29, .355),
            row(-.92, .20, .120, .335, .475), row(-.70, .19, .145, .375, .560),
            row(-.46, .17, .150, .36, .555), row(-.20, .13, .165, .33, .500), row(.08, .115, .190, .32, .475),
            row(.34, .13, .195, .34, .500), row(.62, .19, .175, .40, .600), row(.88, .27, .120, .42, .560),
            row(1.05, .33, .060, .42, .480)]
    v.shell(body, BODY, crease={3: .75}, ends=.5, thin=.60, cuts=(
        _slot(front, .285, .100), _slot(rear, .315, .102),
        notch((.185, .335, -.30), (.10, .07, .22), (0, 12, 0), (1, .7))))
    # Burbuja: arranca sobre la rueda y muere en la aleta.
    v.shell([(z, [(0, y - .10), (w, y - .10), (w * 1.02, y - .06), (w * .72, y - .014), (0, y)])
             for z, w, y in ((-.58, .040, .588), (-.46, .085, .625), (-.24, .110, .645), (0, .108, .610),
                             (.22, .070, .545), (.32, .030, .515))], GLASS, ends=.3, thin=.5)
    # Aleta: un rayo cortado en chapa, con núcleo encendido.
    bolt = [(.18, .47), (.52, .74), (.47, .755), (.80, .985), (1.01, .985), (.80, .775), (.865, .765),
            (.70, .60), (.96, .50), (.90, .46), (.80, .545), (.62, .585), (.30, .56)]
    v.plate(bolt, .040, BODY, both=False, bevel=.009)
    core = [(.42, .575), (.615, .735), (.565, .752), (.84, .955), (.925, .955), (.70, .752), (.76, .742),
            (.60, .60)]
    v.plate(core, .050, GLOW, both=False, bevel=.003, density=.7)
    # Bobinas: dos rieles con anillos de cobre y punta encendida.
    v.tube([(.235, .255, -.86), (.235, .255, .50)], .019, METAL, 12)
    for k in range(13):
        big = .050 - .0016 * abs(k - 6) ** 1.4
        v.lathe([(.018, -.013), (big, -.013), (big + .004, 0), (big, .013), (.018, .013)], METAL,
                center=(.235, .255, -.46 + k * .044), axis="z", sides=16, density=.7)
    v.lathe([(.002, -.075), (.018, -.055), (.030, -.02), (.024, .02), (.002, .02)], GLOW,
            center=(.235, .255, -.87), axis="z", sides=16)
    v.lathe([(.020, -.03), (.046, -.03), (.050, .03), (.020, .03)], SECOND, center=(.235, .255, -.80),
            axis="z", sides=16)
    v.box((.235, .255, .30), (.100, .100, .34), SECOND, taper=(.8, .9), bevel=.014)
    for z in (-.62, .12):
        v.box((.180, .275, z), (.10, .026, .05), SECOND, turn=(0, 0, 10), bevel=.006)
    # Filos: quilla adelante, alerones bajos atrás.
    v.slab([(.13, .52), (.30, .80), (.345, 1.02), (.31, 1.04), (.10, .92)], .325, .020, BODY,
           turn=(0, 0, 0), bevel=.007)
    v.plate([(.78, .30), (1.04, .40), (1.06, .24), (.98, .20)], .018, BODY, center=(.325, 0, 0),
            bevel=.006)
    v.slab([(.085, -1.06), (.185, -.80), (.175, -.74), (.125, -.80)], .300, .014, SECOND, bevel=.004)
    # Horquillas, faro de rendija, estribos y luz de atrás en rayo.
    v.plate([(-.74, .23), (-.66, .23), (-.52, .47), (-.60, .49)], .022, METAL, center=(.108, 0, 0),
            bevel=.005)
    v.plate([(.58, .26), (.66, .26), (.62, .33), (.22, .30), (.22, .23)], .026, METAL,
            center=(.126, 0, 0), bevel=.005)
    v.box((.040, .372, -1.055), (.022, .070, .035), HEAD, turn=(-52, 30, -8), bevel=.005)
    v.box((.094, .425, .985), (.018, .035, .16), TAIL, turn=(-10, -20, 0), bevel=.005)
    v.lathe([(.024, 0), (.034, 0), (.038, .10), (.028, .10), (.024, .03), (.002, .03)], METAL,
            center=(.055, .335, .97), axis="z", sides=16)
    fw = v.wheel_kind(front[1], .140, style="glow", spokes=3, rim=.72)
    rw = v.wheel_kind(rear[1], .170, style="glow", spokes=3, rim=.70)
    v.wheel(fw, 0, front[0], steer=.10)         # la carena es angosta: con más giro, la rueda la atraviesa
    v.wheel(rw, 0, rear[0])
    v.anchors = {"Muzzle": (0, .28, -1.22), "RearEmitter": (0, .38, 1.10),
                 "SecondaryMount": (0, .65, -.1), "PilotEject": (0, .64, -.2)}
    return v


def _slot(wheel, radius, half, sides=36):
    """Ranura para una rueda en el centro: abre la carena de abajo hasta la goma."""
    def make(v):
        z, y = wheel
        ring = [(z + radius * math.sin(TAU * k / sides), y + radius * math.cos(TAU * k / sides))
                for k in range(sides)]
        return v.plate(ring, half * 2, DARK, both=False, bevel=0)
    return make


def livery(s):
    x, y, z = s.x, s.y, s.z
    black, blue = (.020, .021, .026), (.05, .16, .42)
    paint = s.part == BODY
    # Nube de tormenta abajo; el rayo la corta en zigzag por todo el costado.
    zig = np.abs(((z / .30) % 1) - .5) * 2
    edge = .315 + .075 * (zig - .5) + .03 * z
    low = paint & (y < .60) & (x < .24)
    s.fill(np.where(low, y - edge, 9), black)
    s.fill(np.where(low, np.abs(y - edge + .026) - .007, 9), blue)
    s.fill(np.where(paint & (y < .60) & (x > .24), .93 - z, 9), black)
    # Filo negro de la aleta y rayas de avispa en el lomo de atrás.
    s.fill(np.where(paint & (y > .60) & (z > .2), .945 - y, 9), black)
    hatch = ((z + np.abs(x) * 1.6) / .085) % 1
    s.fill(np.where(paint & (s.n[..., 1] > .3) & (z > .30) & (z < .60) & (y < .62), (np.abs(hatch - .5) - .22) * .085, 9), black)
    # Cobre en las bobinas.
    coil = (s.part == METAL) & (np.abs(x - .235) < .062) & (np.abs(y - .255) < .062) & (z > -.50) & (z < .10)
    s.over(coil * 1., (.62, .23, .08), rough=.28, metal=.9)
    for at in (-.52, -.12, .30):
        s.seam(np.abs(z - at - .04 * (y - .3)), low)
    s.seam(line(z, y, [(-.50, .47), (-.12, .43), (.30, .43)]), s.side & low)
    s.seam(line(z, y, [(.40, .645), (.90, .645)]), s.side & (y > .55))
    s.bolts(z, y, [(-.48, .43), (-.16, .39), (.26, .39), (.34, .45), (.76, .46)], s.side & low, .0058)
    s.bolts(z, y, [(.36, .56), (.76, .54), (.82, .90), (.94, .95)], s.side & (y > .5), .006)
    # Lo que le pasó: hollín del escape y golpes a la vista de quien persigue, cada uno de un solo lado.
    s.soot(.06, .30, 1.05, .16)
    s.strike("side", .55, .42, .05, True)
    s.strike("side", .75, .80, .05, False)
    s.strike("back", .06, .50, .035, False)
    s.finish(mud=.75, mud_top=.24, dust=(.15, .125, .09), age=0.65)
