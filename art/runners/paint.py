"""Pinta y da relieve por el lugar en el espacio: así una franja cruza varias piezas sin cortarse.

Entra la posición, la normal y la pieza de cada punto de la imagen; sale color, tinte, relieve,
sombra, rugosidad, metal y luz. Distancias en metros, ejes del juego.
"""
import numpy as np

from forge import BARE, BODY, DARK, GLASS, GLOW, HEAD, METAL, RIM, SECOND, TAIL, TYRE

_R = np.random.default_rng(11).random((64, 64, 64)).astype(np.float32)


def noise(p, f):
    q = p * f + 100
    i = np.floor(q).astype(np.int32)
    t = (q - i).astype(np.float32)
    t = t * t * (3 - 2 * t)
    i &= 63
    j = (i + 1) & 63
    flat = _R.ravel()
    near, far = [(i[..., 0] << 12, i[..., 1] << 6, i[..., 2]), (j[..., 0] << 12, j[..., 1] << 6, j[..., 2])]

    def mix(a, b, w):
        return a + (b - a) * w

    def edge(x, y):
        base = x + y
        return mix(flat[base + near[2]], flat[base + far[2]], t[..., 2])
    return mix(mix(edge(near[0], near[1]), edge(near[0], far[1]), t[..., 1]),
               mix(edge(far[0], near[1]), edge(far[0], far[1]), t[..., 1]), t[..., 0])


def fbm(p, f):
    return noise(p, f) * .55 + noise(p, f * 2.1) * .3 + noise(p, f * 4.3) * .15


def ramp(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def line(u, v, points, closed=False):
    """Distancia de cada punto a una línea quebrada."""
    points = list(points) + ([points[0]] if closed else [])
    best = np.full(u.shape, 9., np.float32)
    for (ax, ay), (bx, by) in zip(points, points[1:]):
        dx, dy = bx - ax, by - ay
        t = np.clip(((u - ax) * dx + (v - ay) * dy) / (dx * dx + dy * dy + 1e-12), 0, 1)
        best = np.minimum(best, np.hypot(u - ax - t * dx, v - ay - t * dy))
    return best


def inside(u, v, points):
    hit = np.zeros(u.shape, bool)
    n = len(points)
    for i in range(n):
        (ax, ay), (bx, by) = points[i], points[(i + 1) % n]
        if ay != by:
            hit ^= ((ay > v) != (by > v)) & (u < (bx - ax) * (v - ay) / (by - ay) + ax)
    return hit


def area(u, v, points):
    """Distancia con signo a un polígono: negativa adentro."""
    d = line(u, v, points, True)
    return np.where(inside(u, v, points), -d, d)


def chakana(u, v, r):
    """Cruz andina de lado 2r: distancia con signo aproximada."""
    a, b = np.abs(u) / r, np.abs(v) / r
    hi, lo = np.maximum(a, b), np.minimum(a, b)
    d = np.minimum(np.minimum(np.maximum(hi - 1, lo - 1 / 3), np.maximum(hi - 2 / 3, lo - 2 / 3)), 9)
    return np.maximum(d, .28 - np.hypot(a, b)) * r


def smear(a, mask, r):
    """Desenfoque sobre la propia imagen (radio `r` en puntos), sin traer nada de afuera de las islas."""
    def box(b, axis):
        c = np.cumsum(b, axis, dtype=np.float64)
        far, near = np.roll(c, -r, axis), np.roll(c, r + 1, axis)
        return (far - near).astype(np.float32)       # el borde de la imagen no lleva islas
    a, w = a * mask, mask.astype(np.float32)
    for axis in (0, 1, 0, 1):
        a, w = box(a, axis), box(w, axis)
    return np.where(mask, a / np.maximum(w, 1e-3), 0)


class Skin:
    def __init__(self, pos, normal, part, wheel, ao, wear, rim, piece, mask, body_color):
        self.p, self.n, self.part, self.wheel = pos, normal, part, wheel
        self.x, self.y, self.z = np.abs(pos[..., 0]), pos[..., 1], pos[..., 2]
        self.ao, self.wear, self.rim, self.piece, self.mask = ao, wear, rim, piece, mask
        self.body_color = np.asarray(body_color, np.float32)
        self.dots = pos.shape[0] / 2048        # los radios de abajo están en puntos de 2 048
        shape = part.shape
        self.color = np.zeros(shape + (3,), np.float32)
        self.tint = np.isin(part, (BODY, GLOW)).astype(np.float32)   # lo que sigue al color del Runner
        self.h = np.zeros(shape, np.float32)
        self.rough = np.full(shape, .6, np.float32)
        self.metal = np.zeros(shape, np.float32)
        self.glow = np.zeros(shape, np.float32)
        self.side = np.abs(normal[..., 0]) > .55      # mira al costado
        self.top = normal[..., 1] > .45                # mira arriba
        self.body = (wheel == 0)
        self.hit = np.zeros(shape, np.float32)         # golpe de un solo lado: + derecha, - izquierda
        self.paint_mask = np.zeros(shape, np.float32)  # dónde cayó el diseño
        self._base()

    def _base(self):
        def put(kind, color, rough, metal=0., tint=0., glow=0.):
            m = self.part == kind
            self.color[m], self.rough[m], self.metal[m] = self.dyed(color, tint), rough, metal
            self.glow[m] = glow
        put(BODY, (1, 1, 1), .30, .25, 1.)
        put(SECOND, (.075, .08, .09), .42, .25)
        put(DARK, (.028, .029, .032), .75)
        put(METAL, (.50, .48, .45), .34, .85)
        put(GLASS, (.012, .016, .022), .06, .1)
        put(HEAD, (1., .93, .78), .2, glow=1.)
        put(TAIL, (1., .02, .008), .3, glow=.8)
        put(TYRE, (.030, .030, .031), .82)
        put(RIM, (.33, .335, .35), .30, .8)
        put(GLOW, (1, 1, 1), .3, tint=1., glow=.9)
        put(BARE, (.20, .20, .205), .5, .6)

    def dyed(self, color, tint):
        """Color final: `tint` lo multiplica por el del Runner. Guardar color y tinte por separado en la
        imagen dejaba un halo plateado en cada borde de pintura."""
        return (np.array(color, np.float32) * (1 - tint + tint * self.body_color)).astype(np.float32)

    def over(self, mask, color, tint=0., rough=None, metal=None, k=1.):
        """Pintura encima, con bordes suaves (`mask` de 0 a 1)."""
        m = np.clip(mask * k, 0, 1)
        self.color = self.color * (1 - m[..., None]) + self.dyed(color, tint) * m[..., None]
        if rough is not None:
            self.rough = self.rough * (1 - m) + rough * m
        if metal is not None:
            self.metal = self.metal * (1 - m) + metal * m

    def fill(self, d, color, tint=0., where=None, soft=.0018, **more):
        """Diseño pintado donde la distancia con signo `d` es negativa."""
        m = np.clip(.5 - d / soft, 0, 1) * (self.part == BODY)
        if where is not None:
            m = m * where
        self.paint_mask = np.maximum(self.paint_mask, m)
        self.over(m, color, tint, **more)

    def seam(self, d, where, width=.0032, depth=.0022):
        """Junta entre dos chapas: surco oscuro con labio."""
        m = where * self.body
        cut = ramp(width, width * .35, d) * m
        self.h -= cut * depth
        self.h += ramp(width * 3, width * 1.2, d) * (1 - cut) * m * depth * .15
        self.color *= (1 - .86 * cut)[..., None]
        self.rough = self.rough * (1 - cut) + .8 * cut

    def bolts(self, u, v, points, where, r=.0065):
        for a, b in points:
            d = np.hypot(u - a, v - b)
            m = where * self.body
            self.h += (ramp(r, r * .75, d) * .0014 - ramp(r * .5, r * .3, d) * .0010) * m
            ring = ramp(r * 1.5, r * 1.05, d) * ramp(r * .8, r * 1.0, d) * m
            self.color *= (1 - .6 * ring)[..., None]
            self.over(ramp(r, r * .8, d) * m, (.33, .33, .34), rough=.4, metal=.6, k=.8)

    def dent(self, u, v, at, size, right, where, lean=.35):
        """Golpe puesto a mano, de un solo lado: pintura saltada con borde mordido y raspón de salida."""
        a, b = u - at[0], v - at[1]
        d = np.hypot(a, b * 1.5) + (fbm(self.p + 40, 30) - .5) * size * 1.5
        d = np.minimum(d, np.abs(b - lean * a) * 3.2 + np.abs(a - size * 1.1) * .55 + (noise(self.p, 90) - .5) * size)
        m = ramp(size * .56, size * .44, d) * where * self.body
        self.hit = np.where(m > .02, m * (1 if right else -1), self.hit)

    def louvers(self, u, v, box, count, where, along="u"):
        """Persiana de toma de aire dentro de la caja (u0, v0, u1, v1)."""
        u0, v0, u1, v1 = box
        s, t = (u - u0) / (u1 - u0), (v - v0) / (v1 - v0)
        if along == "v":
            s, t = t, s
        m = ((s > 0) & (s < 1) & (t > .03) & (t < .97)) * where * self.body
        phase = (s * count) % 1
        self.h += m * (phase - .6) * .006
        dark = ramp(.30, .10, phase) * m
        self.over(dark, (.012, .012, .014), rough=.8, metal=0)

    def finish(self, mud=1.0, mud_top=.30, dust=(.150, .108, .070), age=1.0):
        """Suciedad y desgaste, igual para todos: la misma mano pintó los ocho.

        `age` es cuán vieja está: 0,4 cuidada, 1 trajinada, 1,25 de batalla. Va por capas, de la pintura hacia afuera: tono por plancha, sol, canto, óxido, saltados,
        grasa, barro y polvo. Cada una tiene su causa y sale en unos sitios sí y en otros no.
        """
        p, body = self.p, self.body
        n0, n1, n2, n3 = fbm(p + 3, 2.3), fbm(p, 7), fbm(p, 24), noise(p, 120)
        painted = ((self.part == BODY) | (self.part == SECOND)) * 1.
        steel = ((self.part == METAL) | (self.part == BARE)) & body
        hollow, ridge = self._carved()
        self._panels(painted, n0, n1)
        core = self._edges(painted, n0, n1, n2, ridge, age)
        # Rayones que corren con la marcha.
        q = p * np.array([1, 1, .10], np.float32)
        scratch = ramp(.82, .88, noise(q, 190)) * ramp(.50, .66, n1) * painted
        self.over(scratch, (.45, .45, .46), rough=.5, metal=.5, k=.4)
        self.h -= scratch * .0002
        rust = self._rust(painted + steel * .6, n2, hollow, core, age)
        # Grasa en los rincones, a trechos, y nunca encima del óxido.
        grease = np.maximum(ramp(.62, .25, self.ao), hollow * .7) * (self.glow < .1)
        grease = grease * ramp(.30, .62, n0 * .5 + n2 * .5) * (1 - rust)
        self.over(grease, (.020, .018, .016), rough=.62, metal=.1, k=.70)
        # Barro abajo, polvo arriba: caen encima de todo.
        low = ramp(mud_top, .06, self.y) * body
        clay = ramp(.52, .74, low * .62 + n2 * .50) * mud * (self.glow < .1) * (self.part != GLASS)
        self.over(clay, np.array(dust), rough=.95, metal=0, k=.72)
        self.h += clay * n3 * .0009
        film = ramp(.45, .8, n1) * np.clip(self.n[..., 1], 0, 1) * body * (self.glow < .1)
        self.over(film, np.array(dust) * 2.0, rough=.75, metal=0, k=.10)
        # Mugre que no es igual a los dos lados: cada punto ensucia solo uno (el signo dice cuál).
        lean = fbm(p * np.array([1, .35, 1], np.float32) + 31, 5) - .5
        lean = np.sign(lean) * ramp(.05, .20, np.abs(lean)) * ramp(.02, .10, self.x) * .38 * painted * np.clip(1 - self.n[..., 1] * .6, 0, 1)
        self.hit = np.where(np.abs(self.hit) > .02, self.hit, lean) * (self.glow < .02) * self.mask
        self._rubber(n2, dust)
        self.rough = np.clip(self.rough + (n2 - .5) * .16, .05, 1)
        self.h += (n3 - .5) * .00012 * (self.part != GLASS)

    def blur(self, a, r):
        return smear(a, self.mask, max(1, round(r * self.dots)))

    def _carved(self):
        """Lo hundido y lo salido del relieve pintado: el horno no ve juntas ni pernos."""
        d = self.blur(self.h, 9) - self.h
        return np.clip(d / .0009, 0, 1), np.clip(-d / .0007, 0, 1)

    def lighten(self, m, k):
        """Pintura comida por el sol o el roce: sube de claridad y pierde un poco de color."""
        m = (k * m)[..., None]
        self.color = np.minimum(self.color * (1 + m) + .16 * m, 1)

    def _panels(self, painted, n0, n1):
        """Cada plancha con su tono y su brillo; pocas se distinguen, como repuestos repintados."""
        luck = np.random.default_rng(23).random(self.piece.max() + 1).astype(np.float32)[self.piece]
        tone = np.where(luck > .84, .15, np.where(luck < .14, -.18, (luck - .5) * .07)) * painted
        self.color *= (1 + np.minimum(tone, 0))[..., None]
        self.lighten(np.maximum(tone, 0), 1.6)
        self.rough -= tone * .6
        self.color *= (1 - .36 * ramp(.40, .72, n1) * painted)[..., None]
        # Manchas del mismo color, más hondo, y chapa comida por el sol donde mira arriba.
        deep = ramp(.52, .66, n0) * painted
        self.color *= (1 - .20 * deep)[..., None]
        sun = ramp(.48, .66, fbm(self.p + 9, 4)) * np.clip(self.n[..., 1], 0, 1) * painted
        self.lighten(sun, .22)
        self.rough += .22 * sun

    def _edges(self, painted, n0, n1, n2, ridge, age):
        """Canto en tres pasos: pintura aclarada, borde oscuro y, al centro, fierro."""
        size = self.wear.shape
        row, col = np.indices(size)
        push = 9 * self.dots
        dy = ((noise(self.p + 5, 60) - .5) * 2 * push).astype(int)
        dx = ((noise(self.p + 8, 60) - .5) * 2 * push).astype(int)
        r, c = np.clip(row + dy, 0, size[0] - 1), np.clip(col + dx, 0, size[1] - 1)
        torn = np.where(self.mask[r, c], self.rim[r, c], self.rim)
        worn = np.clip(torn * .95 + self.wear * .35 + ridge * .6, 0, 1.2) * painted
        zone = ramp(.46, .62, n0 + (age - 1) * .1)         # unos filos sí y otros no
        worn *= ramp(.26, .57, n2 * .6 + n1 * .4) * (.5 * age + (1 - .5 * age) * zone) * (.55 + .4 * age)
        worn *= ramp(.24, .40, noise(self.p + 60, 9))           # ningún filo pelado de punta a punta
        outer, middle, core = ramp(.10, .22, worn), ramp(.32, .42, worn), ramp(.46, .56, worn)
        self.lighten(outer * (1 - middle), .45)
        self.color *= (1 - .55 * middle * (1 - core))[..., None]
        self.rough += .14 * middle
        self.over(core, (.175, .125, .085), rough=.50, metal=.65)
        return core

    def _rust(self, where, n2, hollow, core, age):
        """Óxido oscuro que sale de juntas, pernos y rincones, y chorrea; en unos sitios sí y en otros no."""
        p = self.p
        spot = ramp(.50, .60, fbm(p + 21, 3.1) + .12 * (age - 1))
        seed = np.maximum(hollow * np.maximum(spot, .4 * age), ramp(.50, .25, self.ao) * .35 * spot) * where
        near = np.clip(self.blur(np.maximum(seed, core * spot * .5), 12) * 5, 0, 1)
        bloom = ramp(.44, .66, near * .62 + n2 * .50) * near ** .3
        run = np.clip(self.blur(seed, 36) * 9, 0, 1) * np.clip(1 - np.abs(self.n[..., 1]) * 1.4, 0, 1)
        drip = ramp(.52, .74, noise(p * np.array([1, .07, 1], np.float32), 62)) * run
        self.over(drip * where, (.090, .046, .028), rough=.78, metal=0, k=.75 * age)
        # Saltados: el óxido levanta la pintura en dos tamaños.
        chip = np.maximum(ramp(.80, .84, noise(p, 34)), ramp(.84, .87, noise(p + 2, 78)) * .9)
        chip = chip * ramp(.10, .45, near + run * .5) * where * (self.part == BODY)
        rust = np.clip(np.maximum(bloom, chip), 0, 1) * np.minimum(where, 1)
        dark = ramp(.35, .65, n2 * .7 + noise(p, 90) * .3)[..., None]
        tone = np.array([.092, .042, .026]) * (1 - dark) + np.array([.046, .029, .023]) * dark
        m = np.clip(rust, 0, 1)[..., None]
        self.color = (self.color * (1 - m) + tone * m).astype(np.float32)
        self.rough = self.rough * (1 - m[..., 0]) + .82 * m[..., 0]
        self.metal *= 1 - m[..., 0]
        self.h -= chip * .0005
        return m[..., 0]

    def _rubber(self, n2, dust):
        """Taco en flecha, costado con aro en relieve y polvo pegado."""
        m = self.part == TYRE
        if not m.any():
            return
        x, y, z = self.p[..., 0], self.p[..., 1], self.p[..., 2]
        r = np.hypot(y, z)
        ang = np.arctan2(z, y)
        for kind in np.unique(self.wheel[m]):
            w = m & (self.wheel == kind)
            big, half = r[w].max(), np.abs(x[w]).max()
            run = ang * big + np.abs(x) * .75
            pitch = 2 * np.pi * big / round(2 * np.pi * big / .062)
            t = np.abs((run / pitch) % 1 - .5) * pitch
            crown = ramp(big * .90, big * .955, r) * w
            groove = np.maximum(ramp(.0085, .0050, t), ramp(.0070, .0040, np.abs(np.abs(x) - half * .20)))
            self.h -= groove * crown * .008
            self.color *= (1 - .7 * groove * crown)[..., None]
            wall = w * (1 - crown)
            self.h += ramp(.004, .002, np.abs(r - big * .84)) * wall * .0025
            letters = ramp(.012, .010, np.abs(r - big * .765)) * (np.sin(ang * 34) > -.2)
            letters = letters * (np.sin(ang * 2) > .25) * wall
            self.h += letters * .0012
            self.over(letters, (.30, .29, .27), rough=.7, k=.55)
            self.over(crown * (1 - groove) * ramp(.3, .75, n2), np.array(dust) * .6, rough=.95, k=.45)


def relief(skin, mask):
    """Inclina la normal con la pendiente del relieve, medida sobre la propia imagen."""
    p, h, n = skin.p.astype(np.float64), skin.h.astype(np.float64), skin.n
    grad = np.zeros_like(p)

    def step(a, axis):
        ok = mask & np.roll(mask, -1, axis) & np.roll(mask, 1, axis)
        d = (np.roll(a, -1, axis) - np.roll(a, 1, axis)) / 2
        return d, ok
    pu, ok_u = step(p, 1)
    pv, ok_v = step(p, 0)
    hu, hv = step(h, 1)[0], step(h, 0)[0]
    long = 0.02
    ok = ok_u & ok_v & (np.abs(pu).max(-1) < long) & (np.abs(pv).max(-1) < long)
    a, b, c = (pu * pu).sum(-1), (pu * pv).sum(-1), (pv * pv).sum(-1)
    det = a * c - b * b
    ok &= det > 1e-16
    det = np.where(ok, det, 1)
    s, t = (c * hu - b * hv) / det, (a * hv - b * hu) / det
    grad = np.clip(pu * s[..., None] + pv * t[..., None], -1.2, 1.2) * ok[..., None]
    out = n - grad
    return out / (np.linalg.norm(out, axis=-1, keepdims=True) + 1e-9)
