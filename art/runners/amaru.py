"""Amaru: serpiente blindada. Cabeza con fauces, placas que se montan y cola de tobera."""
from forge import *
from paint import *

NAME = "amaru"


def build():
    v = Vehicle(NAME)
    zs, radius = (-.60, .06, .70), .200

    def ring(z, mid, wide, up, down, brow=.0):
        """Sección de cuerpo: lomo en arista suave, flanco lleno y panza plana."""
        return (z, [(0, mid - down), (wide * .62, mid - down), (wide * .97, mid - down * .45), (wide, mid + up * .15),
                    (wide * .86 + brow, mid + up * .62), (wide * .42, mid + up * .93), (0, mid + up)])

    # Cabeza de víbora: hocico chato, pómulos anchos y ceja dura.
    v.shell([ring(-1.20, .345, .120, .045, .035), ring(-1.14, .350, .190, .085, .055), ring(-1.00, .375, .240, .125, .075, .010),
             ring(-.82, .405, .305, .165, .095, .022), ring(-.62, .425, .365, .195, .115, .018),
             ring(-.46, .430, .345, .190, .125), ring(-.36, .425, .270, .160, .12)], BODY, crease={4: .75, 1: .3},
            ends=.35, thin=.42, cuts=(
        arch(zs[0], radius, .222, .235),
        notch((.255, .425, -.965), (.13, .058, .20), (-9, -17, 0), (1, .8)),       # cuenca del ojo
        notch((.055, .395, -1.20), (.026, .018, .05), (0, 20, 0))))                 # nariz
    # Quijada caída: se ve la boca.
    v.shell([ring(-1.11, .215, .105, .030, .030), ring(-1.02, .205, .175, .035, .045), ring(-.80, .205, .235, .045, .065),
             ring(-.50, .215, .225, .060, .075)], SECOND, crease={3: .6}, ends=.5, thin=.34)
    v.box((0, .275, -.90), (.32, .07, .34), DARK, both=False, density=.6)
    # Colmillos, dientes y lengua partida.
    v.tube(curve([(.115, .315, -1.125), (.120, .245, -1.150), (.110, .165, -1.125)], 3),
           [.022, .021, .019, .016, .012, .007, .002], BARE, 10, tip=True)
    for k in range(4):
        x, z = .165 + k * .022, -1.07 + k * .075
        v.tube([(x, .300, z), (x - .004, .258, z - .006)], [.011, .002], BARE, 6, tip=True)
    # Ojo rasgado con párpado.
    v.lathe([(.002, .020), (.022, .014), (.032, 0), (.002, -.01)], HEAD, center=(.243, .424, -.965),
            axis="x", sides=16)
    v.box((.226, .470, -.945), (.060, .020, .200), SECOND, turn=(-8, -17, -16), bevel=.007)
    # Visor del piloto en la frente.
    v.shell([(z, [(0, y - .06), (w, y - .06), (w, y - .03), (w * .6, y - .004), (0, y)]) for z, w, y in (
        (-.86, .045, .578), (-.74, .120, .640), (-.58, .150, .672), (-.44, .125, .665), (-.36, .070, .640))],
        GLASS, ends=.3, thin=.55)
    # Espinazo interno y placas: cada una monta sobre la de atrás.
    v.shell([ring(-.50, .385, .235, .15, .16), ring(.2, .365, .235, .14, .15), ring(.78, .345, .19, .12, .13),
             ring(1.02, .335, .11, .08, .08)], DARK, ends=.3, thin=.35, density=.7)
    plates = [(-.40, .430, .335, .205), (-.135, .422, .345, .205), (.130, .410, .330, .195), (.395, .392, .305, .180),
              (.655, .370, .265, .155)]
    for k, (z, mid, wide, high) in enumerate(plates):
        cut = [arch(at, radius, .222, .225) for at in zs[1:] if z - .28 < at < z + .52]
        v.shell([ring(z, mid - .012, wide * .84, high * .82, .10), ring(z + .045, mid - .004, wide * .92, high * .92, .115),
                 ring(z + .20, mid, wide, high, .125), ring(z + .300, mid + .004, wide * 1.03, high * 1.05, .125),
                 ring(z + .318, mid + .002, wide * .97, high * .97, .115)], BODY, crease={4: .55}, ends=.9, thin=.18,
                cuts=cut)
        top = mid + high
        v.plate([(z + .06, top - .05), (z + .19, top + .025), (z + .345, top + .085), (z + .315, top - .02)], .030,
                SECOND, both=False, bevel=.008)
    # Cola: anillos, tobera y luz.
    for z, r in ((.985, .125), (1.035, .110), (1.085, .096)):
        v.lathe([(r * .7, -.02), (r, -.02), (r * 1.04, .012), (r * .9, .028), (r * .7, .028)], METAL,
                center=(0, .335, z), axis="z", sides=26, both=False)
    v.lathe([(.002, 1.10), (.070, 1.10), (.070, 1.075), (.002, 1.075)], TAIL, center=(0, .335, 0), axis="z",
            sides=22, both=False)
    v.lathe([(.068, 1.06), (.098, 1.06), (.082, 1.165), (.072, 1.165)], METAL, center=(0, .335, 0), axis="z",
            sides=26, both=False)
    v.box((.175, .345, .985), (.035, .060, .04), TAIL, turn=(0, 0, 14), bevel=.008)
    # Franja de luz del flanco y brazos de rueda.
    for z in zs:
        v.tube([(.10, .25, z), (.34, radius, z)], .026, METAL, 10)
    kind = v.wheel_kind(radius, .150, spokes=4, rim=.62)
    v.wheel(kind, .385, zs[0], steer=True)
    v.wheel(kind, .385, zs[1])
    v.wheel(kind, .345, zs[2])
    v.anchors = {"Muzzle": (0, .29, -1.22), "RearEmitter": (0, .335, 1.18),
                 "SecondaryMount": (0, .70, -.2), "PilotEject": (0, .70, -.55)}
    return v


def livery(s):
    x, y, z = s.x, s.y, s.z
    paint = s.part == BODY
    gold, black, belly = (.74, .44, .07), (.022, .018, .026), (.70, .58, .42)
    head = paint & (z < -.36) & (z < -.42)
    s.over(((s.part == BARE)) * 1., (.80, .72, .56), rough=.4, metal=0)
    # Escamas: rombos en relieve que crecen del morro a la cola.
    around = np.arctan2(x, (y - .33)) * .30
    cell = .062
    u, w = (z + around) / cell, (z - around) / cell
    a, b = np.abs(u % 1 - .5), np.abs(w % 1 - .5)
    rim = .5 - np.maximum(a, b)
    zone = paint & (y > .30)
    s.h += ramp(0, .20, rim) * zone * .0030
    s.color *= (1 - .55 * ramp(.10, .02, rim) * zone)[..., None]
    tone = _R[np.floor(u).astype(int) % 64, np.floor(w).astype(int) % 64, 3]
    s.color *= (1 - .22 * tone * zone)[..., None]
    # Lomo: cadena de rombos negros con filo de oro, como serpiente de telar.
    period = .265
    c = ((z + .40) % period) / period - .5
    d = np.abs(c) * period * 1.05 + x * .92
    back = paint & (s.n[..., 1] > .25) & ~head
    s.fill(np.where(back, d - .150, 9), gold)
    s.fill(np.where(back, d - .137, 9), black)
    s.fill(np.where(back, d - .070, 9), gold)
    s.fill(np.where(back, d - .056, 9), (1, 1, 1), 1.)
    # Cabeza: antifaz negro que nace en el ojo y corre atrás.
    s.fill(np.where(head, np.abs(y - .425 - (z + .96) * .10) - .030 * ramp(-1.12, -.90, z), 9), black)
    s.fill(np.where(head, np.abs(y - .468 - (z + .96) * .13) - .006, 9), gold)
    s.fill(np.where(head & (s.n[..., 1] > .3), np.abs(x - .10 - (z + 1.2) * .10) - .007, 9), gold)
    # Panza clara en anillos.
    under = paint & (y < .345)
    s.fill(np.where(under, y - .320 + .012 * np.sin(z * 60), 9), belly)
    s.seam(np.abs(((z / .055) % 1) - .5) * .055, under & (y < .32), .003, .002)
    s.bolts(z, y, [(p + .27, .385) for p in (-.40, -.135, .130, .395, .655)], s.side & paint, .0085)
    # Lo que le pasó: hollín del escape y golpes a la vista de quien persigue, cada uno de un solo lado.
    s.soot(0, .34, 1.10, .22, .6)
    s.strike("side", .55, .46, .06, True)
    s.strike("side", .0, .46, .06, False)
    s.strike("top", .20, .70, .05, True)
    s.finish(mud=1.0, mud_top=.28, age=0.9)


from paint import _R  # noqa: E402
