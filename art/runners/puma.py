"""Puma: felino agazapado. Ancas anchas, orejas en el techo y zarpazos de luz atrás."""
from forge import *
from paint import *

NAME = "puma"


def build():
    v = Vehicle(NAME)
    front, rear = (-0.68, 0.225), (0.68, 0.265)

    def row(z, floor, belly, sill, wide, mid, shoulder, crown, deck, top, arm=None):
        """floor/belly: panza; wide: semiancho; shoulder: alto del guardabarros; top: lomo."""
        return (z, [(0, floor), (belly, floor), (wide * .97, sill), (wide, mid),
                    (wide * crown, shoulder), arm or (wide * .68, shoulder * .45 + deck * .55),
                    (wide * .50, deck), (0, top)])

    body = [
        row(-1.17, .13, .22, .14, .31, .17, .205, .93, .21, .215),
        row(-1.08, .10, .28, .12, .41, .19, .27, .94, .245, .25),
        row(-0.92, .09, .30, .11, .485, .25, .47, .84, .30, .305, (.30, .42)),
        row(-0.70, .09, .30, .11, .51, .30, .60, .78, .34, .345, (.285, .56)),
        row(-0.48, .09, .30, .11, .485, .27, .53, .80, .375, .39, (.29, .48)),
        row(-0.20, .09, .32, .11, .39, .23, .36, .93, .42, .43),
        row(0.12, .09, .32, .11, .375, .24, .385, .95, .44, .44),
        row(0.42, .09, .32, .12, .475, .30, .585, .80, .45, .45, (.30, .53)),
        row(0.68, .11, .30, .14, .53, .36, .705, .755, .455, .45, (.29, .665)),
        row(0.92, .16, .30, .19, .515, .36, .61, .79, .46, .455, (.31, .57)),
        row(1.12, .23, .30, .25, .455, .36, .50, .90, .485, .485),
    ]
    v.shell(body, BODY, crease={2: .5, 4: .25}, ends=.75, cuts=(
        arch(front[0], front[1], .248, .305), arch(rear[0], rear[1], .289, .30),
        notch((.455, .235, .235), (.17, .15, .30), (0, -14, 0), (1, .8)),      # toma lateral
        notch((0, .175, -1.17), (.40, .055, .16), both=False),                    # boca
        notch((0, .30, 1.14), (.66, .11, .12), both=False),                       # panel trasero
    ))
    # Cabina: gota de vidrio con techo de chapa, baja y corrida hacia atrás.
    glass = [(-0.40, .10, .17, .395), (-0.24, .215, .27, .475), (-0.02, .265, .31, .575),
             (0.22, .27, .31, .605), (0.46, .235, .29, .575), (0.72, .15, .22, .50)]
    v.shell([(z, [(0, .36), (low + .02, .36), (low, .41), (high * .80, top - .035),
                  (high * .42, top), (0, top + .006)]) for z, high, low, top in glass],
            GLASS, crease={3: .35}, ends=.2, thin=.45)
    roof = [(-0.05, .15, .582), (0.10, .19, .612), (0.28, .195, .622), (0.50, .16, .59),
            (0.80, .09, .51)]
    v.shell([(z, [(0, y - .03), (w, y - .035), (w * 1.02, y - .012), (w * .7, y + .004),
                  (0, y + .012)]) for z, w, y in roof], BODY, crease={2: .6}, ends=.6, thin=.5)
    # Orejas: tomas de aire del motor.
    ear = [(.30, .56), (.375, .665), (.47, .755), (.515, .75), (.60, .55)]
    v.plate(ear, .070, BODY, center=(.045, .02, 0), turn=(0, 0, -15), bevel=.012, segments=2)
    inner = [(.335, .60), (.392, .668), (.468, .728), (.482, .60)]
    v.plate(inner, .076, DARK, center=(.045, .02, -.014), turn=(0, 0, -15), bevel=.004)
    # Ojos rasgados con ceja, y colmillos del labio.
    v.stick(.300, -0.985, (.175, .030, .062), HEAD, lift=.004, yaw=-26, roll=6, bevel=.008)
    v.stick(.305, -0.945, (.215, .030, .040), SECOND, lift=.012, yaw=-26, roll=6, bevel=.006)
    v.slab([(0, -1.205), (.20, -1.185), (.36, -1.10), (.41, -.98), (.30, -.98), (0, -1.0)], .095,
           .018, SECOND, bevel=.005, both=True)
    v.box((.155, .125, -1.165), (.022, .07, .03), METAL, turn=(12, 0, 0), taper=(.5, .5), bevel=.004)
    # Bajos, faldón y difusor.
    v.slab([(.33, -.40), (.435, -.36), (.425, .30), (.46, .37), (.33, .40)], .095, .03, SECOND)
    for x in (.055, .165, .275):
        v.plate([(.86, .10), (1.16, .17), (1.17, .255), (.92, .22)], .016, SECOND, center=(x, 0, 0))
    v.box((0, .30, 1.085), (.62, .10, .03), DARK, both=False, density=.6)
    # Zarpazos: tres tajos rojos por lado.
    for k, x in enumerate((.135, .205, .275)):
        v.box((x, .30, 1.105), (.026, .118 - .012 * k, .03), TAIL, turn=(0, 0, 24), bevel=.006)
    # Escape doble al centro.
    can = [(.030, 0), (.042, 0), (.046, .10), (.040, .115), (.033, .105), (.028, .02)]
    v.lathe(can, METAL, center=(.052, .225, 1.05), axis="z", sides=20, both=True)
    v.lathe([(.003, 0), (.032, 0), (.032, .012), (.003, .012)], DARK, center=(.052, .225, 1.07),
            axis="z", sides=14)
    # Cola: alerón partido como cola levantada, y espejos.
    v.slab([(.07, 1.0), (.40, .97), (.44, 1.03), (.43, 1.14), (.07, 1.17)], .535, .016, BODY,
           turn=(0, 0, 0))
    v.plate([(.96, .47), (1.05, .47), (1.10, .515), (1.0, .518)], .02, SECOND, center=(.34, 0, 0))
    v.tube(curve([(.245, .455, -.20), (.305, .485, -.21), (.345, .49, -.20)], 3), .011, SECOND, 8)
    v.box((.365, .50, -.19), (.075, .045, .06), BODY, turn=(0, -14, 0), taper=(.9, .7), bevel=.010)
    # Dos rejillas del motor.
    for k in range(4):
        v.box((.10, .575 - k * .021, .56 + k * .066), (.12, .010, .034), SECOND, turn=(-20, 0, 0),
              bevel=.003, density=.6)
    fw = v.wheel_kind(front[1], .175, spokes=5)
    rw = v.wheel_kind(rear[1], .215, spokes=5)
    v.wheel(fw, .405, front[0], steer=True)
    v.wheel(rw, .415, rear[0])
    v.anchors = {"Muzzle": (0, .2, -1.2), "RearEmitter": (0, .3, 1.16), "SecondaryMount": (0, .62, .4),
                 "PilotEject": (0, .6, .15)}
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
        z0, y0 = .30 + k * .085, .60 - k * .012
        d = line(z, y, [(z0, y0), (z0 + .10, y0 - .16), (z0 + .13, y0 - .30)])
        thick = .019 * np.clip((y - (y0 - .31)) / .30, 0, 1) ** .6 * np.clip((y0 + .10 - y) / .10, 0, 1)
        s.fill(d - thick, (.022, .02, .022), where=(x > .33) & (z > .2))
    # Raya del lomo, partida en dos, hasta la nariz.
    s.fill(np.abs(x - .058) - .024, (.022, .02, .022), where=(~s.side) & (y > .15) & (s.n[..., 1] > .2))
    # Chapas: capó, puerta, guardafangos y tapa del motor.
    up = s.n[..., 1] > .35
    s.seam(line(x, z, [(0, -.98), (.20, -.96), (.235, -.80), (.235, -.50), (.17, -.40), (0, -.38)]), up & (z < -.3))
    s.seam(line(z, y, [(-.30, .42), (-.27, .15), (.13, .15), (.20, .30), (.17, .44)]), s.side)
    s.seam(np.abs(z + .43), (y < .60) & (x > .25))
    s.seam(line(z, y, [(.42, .62), (.40, .40), (.37, .10)]), s.side)
    s.seam(line(x, z, [(0, 1.0), (.26, .98), (.30, .56), (.24, .46)]), up & (z > .4) & (y < .6))
    s.bolts(x, z, [(.215, -.93), (.215, -.75), (.215, -.55), (.12, -.94)], up & (z < -.3))
    s.bolts(z, y, [(-.24, .19), (.09, .19), (-.255, .36), (.14, .36), (-.46, .20), (-.46, .30)], s.side, .0055)
    # Tapa de atrás: banda negra con huella, junta y pernos.
    back = (s.n[..., 2] > .5) & (s.part == BODY)
    s.fill(np.maximum(np.abs(y - .425) - .032, x - .40), (.022, .02, .022), where=back)
    s.seam(np.abs(y - .375), back & (x < .44))
    s.seam(np.abs(x - .425), back)
    s.bolts(x, y, [(.445, .45), (.445, .30), (.40, .235), (.18, .235)], back)
    pad = np.minimum(np.hypot(x / 1.35, y - .414) - .013, np.minimum(
        np.hypot(x - .010, (y - .441) * .8) - .0065, np.hypot(x - .026, (y - .432) * .8) - .006))
    s.fill(pad, (1, 1, 1), 1., where=back)
    s.louvers(z, x, (-.86, .33, -.62, .43), 5, up & (y > .3))
    s.finish()
