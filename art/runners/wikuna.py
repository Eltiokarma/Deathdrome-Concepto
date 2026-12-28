"""Wik'uña: tubular liviano. Patas largas a la vista y un cuello de toma de aire con orejas."""
from forge import *
from paint import *

NAME = "wikuna"


def build():
    v = Vehicle(NAME)
    front, rear, radius = -.66, .62, .270

    def row(z, low, wide, belt, top):
        return (z, [(0, low), (wide * .70, low), (wide, low + .03), (wide * 1.02, belt), (wide * .80, top - .018),
                    (wide * .42, top - .002), (0, top)])

    v.shell([row(-1.08, .215, .055, .265, .295), row(-.98, .195, .085, .275, .325), row(-.70, .175, .115, .30, .375),
             row(-.40, .16, .150, .325, .430), row(-.12, .15, .185, .35, .465), row(.16, .15, .200, .37, .475),
             row(.40, .16, .190, .38, .470), row(.66, .20, .150, .38, .450), row(.84, .26, .100, .38, .430)],
            BODY, crease={2: .4, 4: .35}, ends=.6, thin=.55, cuts=(
                notch((0, .50, .06), (.25, .20, .40), both=False),
                notch((0, .255, -1.08), (.075, .035, .10), both=False)))
    # Puesto abierto: butaca, volante y parabrisas de labio.
    v.box((0, .455, .265), (.22, .24, .045), SECOND, turn=(-17, 0, 0), taper=(.8, .8), both=False,
          bevel=.016)
    v.box((0, .39, .11), (.22, .03, .26), DARK, both=False)
    v.lathe([(.056, -.007), (.070, -.007), (.070, .007), (.056, .007)], DARK, center=(0, .485, -.085),
            axis="z", sides=18, both=False)
    v.slab([(0, -.27), (.085, -.24), (.135, -.13), (.125, -.10), (.075, -.20), (0, -.225)], .490, .055,
           GLASS, turn=(0, 0, 0), bevel=.006)
    # Jaula de tubos: arco, tirantes y barra lateral.
    v.tube(curve([(.175, .36, .30), (.165, .58, .29), (.105, .665, .28), (0, .685, .28)], 4), .014, METAL, 8)
    v.tube([(.115, .655, .285), (.155, .42, .72)], .012, METAL, 8)
    v.tube(curve([(.165, .56, .285), (.195, .47, .0), (.165, .42, -.26)], 4), .012, METAL, 8)
    v.tube(curve([(.13, .22, -.50), (.265, .20, -.22), (.265, .20, .28), (.15, .24, .54)], 4), .015, METAL, 8)
    # Cuello: snorkel del motor que sube y mira adelante. Dos orejas.
    neck = curve([(0, .43, .60), (0, .56, .53), (0, .74, .475), (0, .875, .440), (0, .925, .375),
                  (0, .925, .275)], 4)
    fat = np.interp(np.linspace(0, 1, len(neck)), [0, .3, .62, .80, 1], [.080, .054, .042, .054, .046])
    v.tube(neck, list(fat), BODY, 18, both=False, squash=1.15)
    v.lathe([(.030, -.012), (.050, -.012), (.050, .010), (.030, .010)], SECOND, center=(0, .925, .272),
            axis="z", sides=18, both=False)
    v.lathe([(.002, .012), (.034, .012), (.034, .0), (.002, .0)], DARK, center=(0, .925, .272), axis="z",
            sides=14, both=False)
    v.plate([(.375, .955), (.395, 1.0), (.425, .995), (.430, .945)], .020, BODY, center=(-.290, .052, 0),
            turn=(0, 0, -20), bevel=.006)
    v.box((.046, .940, .315), (.010, .016, .032), HEAD, bevel=.003)
    # Motor a la vista: bloque, aletas, trompetas y escape al centro.
    v.box((0, .395, .64), (.25, .17, .24), SECOND, both=False, bevel=.014)
    for k in range(5):
        v.box((.140, .335 + k * .030, .64), (.055, .011, .20), METAL, bevel=0, density=.7)
    v.tube(curve([(.10, .33, .74), (.15, .27, .82), (.10, .30, .92), (.055, .335, .98)], 3),
           [.022] * 7 + [.030] * 3, METAL, 12)
    # Suspensión: dos trapecios, amortiguador con resorte y tensor por rueda. Cada extremo termina
    # en una punta redonda entre dos orejas, con su asiento: se ve por dónde se arma.
    for z in (front, rear):
        hub, inner = (.405, radius, z), (.10 if z < 0 else .13)
        for dz in (-.13, .13):
            for low, high, r in ((.215, radius - .055, .012), (.345, radius + .055, .011)):
                near = (inner + .035, low, z + dz * (1 if low < .3 else .8))
                v.tube([near, (.385, high, z + dz * .16)], r, METAL, 6)
                if z > 0 and dz > 0:          # las de adentro y las de adelante no las ve quien persigue
                    _ears(v, near, .044, seat=(-.034, 0))
        if z > 0:
            _ears(v, (.385, radius - .055, z), .050)
            _ears(v, (.385, radius + .055, z), .050)
        v.box((.412, radius, z), (.034, .17, .075), SECOND, bevel=.010)
        a, b = np.array([.335, radius - .02, z + .03]), np.array([.150, .475 if z > 0 else .43, z + .03])
        v.tube([a, b], .012, METAL, 8)
        v.tube([a + (b - a) * .50, a + (b - a) * .92], .026, SECOND, 10)
        coil = TAU * (3.5 if z > 0 else 2.5)
        spring = [a + (b - a) * (.14 + .62 * t) + .036 * np.array([
            math.sin(t * coil) * .62, math.sin(t * coil) * .62, math.cos(t * coil)])
            for t in np.linspace(0, 1, 22 if z > 0 else 15)]
        v.tube(spring, .009, RIM, 4, density=.6)
        if z > 0:
            _ears(v, a, .050, seat=(0, -.034))
            _ears(v, b, .050, seat=(-.034, 0))
        v.tube([(.05, .255, z), (.38, radius, z)], .017, DARK, 8)
        # Guardabarros angosto: no gira con la rueda, así que lleva aire para que ella sí.
        ring = [(z + (radius + r) * math.sin(a), radius + (radius + r) * math.cos(a))
                for r, start, end in ((.052, -.35, 1.25), (.038, 1.25, -.35))
                for a in np.linspace(start, end, 8)]
        v.plate(ring, .115, BODY, center=(.49, 0, 0), bevel=0)
        v.tube([(.392, radius + .06, z + .02), (.365, radius * 2 - .06, z + .08), (.440, radius * 2 + .045, z + .10)], .009, METAL, 6)
    # Nariz: aletas delanteras, faros y luces.
    v.slab([(.03, -1.10), (.30, -1.02), (.325, -.93), (.05, -.96)], .205, .016, BODY, turn=(4, 0, 0),
           bevel=.005)
    v.plate([(-1.05, .165), (-1.05, .245), (-.92, .255), (-.92, .165)], .014, SECOND, center=(.320, 0, 0))
    v.lathe([(.002, -.028), (.024, -.024), (.030, 0), (.026, .04), (.002, .05)], HEAD,
            center=(.125, .345, -.80), axis="z", sides=16)
    v.lathe([(.029, -.030), (.037, -.028), (.036, .03), (.020, .06), (.029, .0)], SECOND,
            center=(.125, .345, -.80), axis="z", sides=16)
    v.box((.105, .455, .80), (.060, .030, .035), TAIL, bevel=.008)
    v.box((0, .325, .845), (.26, .035, .02), SECOND, both=False)
    kind = v.wheel_kind(radius, .165, spokes=7, rim=.60)
    v.wheel(kind, .490, front, steer=.30)        # con más giro, la rueda toca el guardabarros
    v.wheel(kind, .490, rear)
    v.anchors = {"Muzzle": (0, .26, -1.10), "RearEmitter": (0, .33, 1.0),
                 "SecondaryMount": (0, .70, .28), "PilotEject": (0, .62, .15)}
    return v


def _ears(v, at, size, seat=None):
    """Horquilla: punta redonda entre dos orejas, con su perno y, si va contra la chapa, su asiento."""
    x, y, z = at
    v.lathe([(.002, -.009), (size * .42, -.009), (size * .42, .009), (.002, .009)], METAL, center=at, axis="z",
            sides=8)
    for side in (-1, 1):
        v.box((x, y, z + side * .017), (size, size, .010), SECOND, bevel=0)
    v.lathe([(.002, -.029), (.009, -.029), (.009, .029), (.002, .029)], RIM, center=at, axis="z", sides=5)
    if seat:
        dx, dy = seat
        v.box((x + dx, y + dy, z), (.014 if dx else size * 1.5, .014 if dy else size * 1.5, .070), SECOND,
              bevel=0)


def livery(s):
    x, y, z = s.x, s.y, s.z
    paint = s.part == BODY
    up = s.n[..., 1] > .4
    wool, black, red, gold = (.86, .83, .74), (.022, .022, .022), (.46, .04, .05), (.78, .46, .06)
    # Pechera de lana: blanca abajo y en el frente del cuello, con borde de mechones.
    tuft = .018 * np.abs(((z * 17) % 1) - .5) * 2
    s.fill(np.where(paint & (y < .5) & (x < .3), y - (.262 + .04 * z) - tuft, 9), wool, rough=.6)
    throat = paint & (y > .50) & (x < .10) & (z > .25)
    front_side = (z - (.60 - (y - .43) * .36))
    s.fill(np.where(throat & (y < .885), front_side + .022 + .012 * np.sin(y * 90), 9), wool, rough=.6)
    # Faja tejida: chumpi de rombos alrededor del casco.
    belt = paint & (x < .24) & (y < .5)
    b = z + .47
    s.fill(np.where(belt, np.abs(b) - .060, 9), red)
    s.fill(np.where(belt, np.abs(np.abs(b) - .050) - .004, 9), gold)
    run = np.where(up, x, y * 1.0 + .07)
    c = ((run / .062) % 1 - .5) * .062
    s.fill(np.where(belt, np.abs(c) + np.abs(b) - .027, 9), wool)
    s.fill(np.where(belt, np.abs(c) + np.abs(b) - .013, 9), black)
    # Guardabarros con punta clara; orejas con interior oscuro.
    guard = paint & (x > .42)
    s.fill(np.where(guard, .035 - np.abs(((z + .66 + .64) % 1.28) - .64 - .22), 9), (1, 1, 1), 1.)
    s.fill(np.where(guard, np.abs(np.abs(x - .49) - .040) - .005, 9), wool)
    for at in (-.88, -.28, .42):
        s.seam(np.abs(z - at), belt)
    s.seam(line(z, y, [(-.88, .30), (-.28, .37), (.42, .41)]), s.side & belt)
    s.bolts(z, y, [(-.85, .24), (-.31, .24), (-.25, .24), (.38, .24), (.38, .35), (-.25, .34)], s.side & belt, .0058)
    for k in range(4):
        s.seam(np.abs(y - .56 - k * .085), throat, .003, .0018)
    # Lo que le pasó: hollín del escape y golpes a la vista de quien persigue, cada uno de un solo lado.
    s.soot(.08, .30, .90, .16)
    s.strike("top", .50, .65, .05, True)
    s.strike("back", .50, .50, .045, False)
    s.strike("side", .05, .36, .05, True)
    s.finish(mud=1.3, mud_top=.33, age=0.85)
