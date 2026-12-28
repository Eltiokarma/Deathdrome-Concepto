"""Lloqlla: huaico. Camión serrano con hoja de empuje, baranda de tablas y carga de piedras."""
from forge import *
from paint import *

NAME = "lloqlla"


def build():
    v = Vehicle(NAME)
    axle, radius = (-.46, .56), .315
    # Bastidor y trompa: capó alto y corto, de esquinas redondas.
    v.box((0, .30, .06), (.44, .14, 1.86), DARK, both=False, density=.7, bevel=.01)

    def row(z, low, wide, belt, top):
        return (z, [(0, low), (wide * .85, low), (wide, low + .04), (wide, belt), (wide * .93, top - .035),
                    (wide * .72, top - .004), (0, top)])

    v.shell([row(-.86, .30, .27, .50, .60), row(-.82, .28, .30, .52, .63), row(-.55, .28, .315, .54, .665),
             row(-.30, .28, .34, .56, .69), row(-.24, .28, .34, .56, .69)], BODY, crease={3: .4}, ends=.8,
            thin=.5, cuts=(notch((0, .455, -.86), (.42, .20, .07), both=False),
                             arch(axle[0], radius, radius + .012, .280, sides=24)))
    for k in range(6):
        v.box((0, .375 + k * .033, -.835), (.40, .012, .03), METAL, turn=(-24, 0, 0), both=False, bevel=0,
              density=.6)
    # Cabina angosta y baja, con visera.
    cab = [(-.30, .60), (-.20, .885), (.10, .905), (.12, .32), (-.30, .32)]
    v.plate(cab, .74, BODY, both=False, bevel=.030, segments=3, cuts=(
        notch((0, .745, -.27), (.60, .155, .10), (18, 0, 0), both=False),
        notch((.37, .745, -.055), (.06, .150, .20), (0, 0, 0)),
        arch(axle[0], radius, radius + .012, .280, sides=24)))
    v.box((0, .745, -.225), (.60, .165, .02), GLASS, turn=(19, 0, 0), both=False, bevel=0)
    v.box((.345, .745, -.055), (.02, .150, .20), GLASS, bevel=0)
    v.box((0, .878, -.27), (.72, .018, .15), SECOND, turn=(12, 0, 0), both=False, bevel=.006)
    for x in (.09, .24):
        v.lathe([(.002, -.03), (.030, -.03), (.036, 0), (.030, .035), (.002, .04)], HEAD,
                center=(x, .925, -.20), axis="z", sides=14)
    # Hoja de empuje: canal curvo con costillas, cuchilla y dientes.
    prof = [(-1.02, .035), (-.945, .16), (-.925, .32), (-.955, .47), (-1.015, .575), (-.985, .585),
            (-.915, .475), (-.885, .32), (-.905, .15), (-.975, .035)]
    v.plate(prof, 1.20, BODY, both=False, bevel=.006)
    v.box((0, .055, -1.035), (1.22, .085, .035), METAL, turn=(-24, 0, 0), both=False, bevel=.008)
    for k in range(4):
        v.box((.075 + k * .155, .040, -1.075), (.065, .036, .10), METAL, turn=(-10, 0, 0),
              taper=(.8, .8), bevel=.006)
    v.plate([(p[0] - .012, p[1]) for p in prof[:5]] + [(p[0] + .012, p[1]) for p in prof[5:]], .035,
            SECOND, center=(.592, 0, 0), bevel=.006)
    for x in (.16, .36):
        v.plate([(-.93, .12), (-.90, .47), (-.86, .30)], .030, SECOND, center=(x, 0, 0))
    v.tube([(.20, .40, -.90), (.20, .33, -.62)], .030, METAL, 12)
    v.tube([(.20, .34, -.68), (.20, .30, -.48)], .042, SECOND, 12)
    v.plate([(-.92, .18), (-.92, .26), (-.10, .27), (-.10, .19)], .040, SECOND, center=(.205, 0, 0))
    # Guardafangos: aros planos y gruesos sobre cada rueda.
    for z in axle:
        ring = [(z + (radius + r) * math.sin(a), radius + (radius + r) * math.cos(a))
                for r, turn in ((.060, 1), (.030, -1)) for a in np.linspace(-1.15 * turn, 1.15 * turn, 9)]
        v.plate(ring, .27, SECOND, center=(.475, 0, 0), bevel=.007)
    # Baranda de tablas: parantes de fierro y tres tablas pintadas por lado.
    for k in range(3):
        v.box((.515, .665 + k * .080, .60), (.030, .070, .94), BODY, turn=(0, 0, -3), bevel=.006)
        v.box((0, .665 + k * .080, 1.075), (.99, .070, .030), BODY, both=False, bevel=.006)
    for z in (.16, .45, .74, 1.04):
        v.box((.540, .765, z), (.024, .26, .042), METAL, turn=(0, 0, -3), bevel=.004)
    for x in (.18, .44):
        v.box((x, .745, 1.098), (.042, .30, .020), METAL, bevel=.004)
    v.box((0, .643, .60), (1.02, .020, .96), DARK, both=False, density=.6)
    v.box((0, .70, .135), (.96, .22, .03), SECOND, both=False)
    # Carga: piedras del huaico.
    rng = np.random.default_rng(4)
    for x, y, z, r in ((.0, .80, .38, .20), (.27, .77, .30, .16), (.24, .79, .62, .20), (.0, .82, .74, .19),
                       (.30, .76, .87, .14), (.0, .76, .90, .14), (.40, .76, .47, .11)):
        _rock(v, (x, y, z), r, rng, both=x > .01)
    # Atrás: parachoque, luces redondas, gancho y escapes altos detrás de la cabina.
    v.box((0, .36, 1.06), (.86, .11, .06), SECOND, both=False, bevel=.012)
    for x in (.24, .345):
        v.lathe([(.002, .040), (.034, .036), (.042, .02), (.042, -.01), (.002, -.01)], TAIL,
                center=(x, .365, 1.075), axis="z", sides=18)
    v.tube(curve([(0, .30, 1.06), (0, .27, 1.13), (0, .22, 1.11), (0, .235, 1.075)], 3), .016, METAL, 8,
           both=False)
    v.tube([(.415, .34, .10), (.415, .80, .10), (.422, .965, .135)], [.030, .036, .032], METAL, 14)
    v.tube([(.415, .50, .10), (.415, .74, .10)], .046, SECOND, 14)
    v.box((.27, .29, -.02), (.16, .16, .34), METAL, bevel=.020)
    big = v.wheel_kind(radius, .235, spokes=8, rim=.56)
    v.wheel(big, .475, axle[0], steer=.25)         # con más giro, la llanta se come el capó
    v.wheel(big, .475, axle[1])
    v.anchors = {"Muzzle": (0, .50, -1.06), "RearEmitter": (0, .36, 1.12),
                 "SecondaryMount": (0, .92, -.05), "PilotEject": (0, .92, -.05)}
    return v


def _rock(v, center, radius, rng, both):
    """Piedra: puntos sueltos envueltos en su casco convexo."""
    mesh = bmesh.new()
    for _ in range(22):
        d = rng.normal(size=3)
        d = d / np.linalg.norm(d) * radius * rng.uniform(.82, 1.0) * (1, .78, 1)
        mesh.verts.new(d)
    hull = bmesh.ops.convex_hull(mesh, input=mesh.verts)
    bmesh.ops.delete(mesh, geom=list({g for g in hull["geom_unused"] + hull["geom_interior"]
                                      if isinstance(g, bmesh.types.BMVert)}), context="VERTS")
    mesh.verts.index_update()
    points = [tuple(np.add(tuple(p.co), center)) for p in mesh.verts]
    faces = [[p.index for p in f.verts] for f in mesh.faces]
    mesh.free()
    v.solid(points, faces, BARE, both=both, bevel=.010, segments=1, density=.8)


def livery(s):
    x, y, z = s.x, s.y, s.z
    up = s.n[..., 1] > .45
    paint = s.part == BODY
    cream, red, blue, gold = (.78, .68, .48), (.40, .035, .025), (.03, .09, .26), (.75, .42, .05)
    # Piedras de cerro.
    rock = s.part == BARE
    grain = fbm(s.p, 9)
    s.over(rock * 1., (.23, .195, .16), rough=.95, metal=0)
    s.color *= (1 - .5 * rock * (grain - .3))[..., None]
    s.h += rock * (fbm(s.p, 26) - .5) * .010
    # Tablas pintadas a mano: fondo, filete, rombos y flor de ocho puntas, como camión de carretera.
    board = paint & (y > .62) & ((z > .12) & (x > .48) | (z > 1.05))
    row = np.clip(np.floor((y - .625) / .080), 0, 2)
    along = np.where(z > 1.055, x, z - .60)
    local = (y - .665) - row * .080
    edge = .030 - np.abs(local)
    s.fill(np.where(board & (row == 0), -1, 9), blue)
    s.fill(np.where(board & (row == 2), -1, 9), red)
    s.fill(np.where(board, np.abs(edge - .004) - .003, 9), gold)
    cell = .115
    c = (along / cell + .5) % 1 - .5
    diamond = (np.abs(c) * cell + np.abs(local) * 1.3)
    s.fill(np.where(board & (row != 1), diamond - .024, 9), cream)
    s.fill(np.where(board & (row != 1), diamond - .012, 9), red)
    ang = np.arctan2(local, c * cell)
    flower = np.hypot(c * cell, local) - (.015 + .009 * np.cos(ang * 8))
    s.fill(np.where(board & (row == 1), flower, 9), cream)
    s.fill(np.where(board & (row == 1), np.hypot(c * cell, local) - .007, 9), gold)
    s.seam(np.abs(y - .625 - np.round((y - .625) / .080) * .080), board, .004, .003)
    # Estacas de madera: en fierro claro competían con las tablas, que son las que mandan.
    stake = (s.part == METAL) & (y > .56) & ((z > 1.05) | (x > .50)) & (z > .12)
    s.over(stake * 1., (.17, .105, .062), rough=.85, metal=0)
    s.color *= (1 - .35 * stake * ramp(.4, .6, noise(s.p * np.array([1, .08, 1], np.float32), 60)))[..., None]
    # Hoja: franja de peligro abajo y acero pelado donde empuja.
    blade = paint & (z < -.88)
    stripe = ((x + y) / .13) % 1
    s.fill(np.where(blade & (y > .475), (np.abs(stripe - .5) - .25) * .13, 9), (.018, .017, .017))
    bare = ramp(.44, .10, y + (fbm(s.p, 11) - .5) * .30) * blade
    s.over(bare, (.34, .33, .32), rough=.42, metal=.75, k=.9)
    s.bolts(x, y, [(.08 + k * .125, .115) for k in range(5)], blade * 1., .010)
    # Cabina y capó: techo crema, filete y juntas.
    s.fill(np.where((y > .855) & (z < .14) & (z > -.33) & (x < .40), -1, 9), cream)
    s.fill(np.where(paint & (z < .13) & (z > -.86) & (x < .40), np.abs(y - .565) - .010, 9), cream)
    door = s.side & paint & (z < .13)
    s.seam(line(z, y, [(-.19, .36), (-.19, .84), (.07, .84), (.07, .36), (-.19, .36)]), door & (x > .33))
    s.fill(np.where(door & (x > .33), chakana(z + .06, y - .48, .060), 9), cream)
    s.fill(np.where(door & (x > .33), chakana(z + .06, y - .48, .036), 9), red)
    s.louvers(z, y, (-.72, .42, -.40, .52), 8, s.side & paint & (z < -.35))
    s.seam(np.abs(x - .155), up & (z < -.30) & (y < .75))
    s.bolts(x, z, [(.27, -.78), (.28, -.55), (.29, -.35)], up & (y < .75), .008)
    # Lo que le pasó: golpes a la vista de quien persigue, cada uno de un solo lado.
    s.strike("back", .35, .62, .07, True)
    s.strike("side", .55, .62, .08, False)
    s.strike("side", -.55, .60, .06, True)
    s.finish(mud=1.5, mud_top=.46, dust=(.17, .118, .070), age=1.05)
