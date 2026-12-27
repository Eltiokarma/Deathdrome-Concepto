"""Pinta y da relieve por el lugar en el espacio: así una franja cruza varias piezas sin cortarse.

Entra la posición, la normal y la pieza de cada punto de la imagen; sale color, tinte, relieve,
sombra, rugosidad, metal y luz. Distancias en metros, ejes del juego.
"""
import numpy as np

from forge import BARE, BODY, DARK, GLASS, GLOW, HEAD, METAL, RIM, SECOND, TAIL, TYRE

_R = np.random.default_rng(11).random((64, 64, 64)).astype(np.float32)


def noise(p, f):
    q = p * f + 100
    i = np.floor(q).astype(int)
    t = q - i
    t = t * t * (3 - 2 * t)
    i %= 64
    j = (i + 1) % 64
    out = 0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1):
                w = (np.where(a, t[..., 0], 1 - t[..., 0]) * np.where(b, t[..., 1], 1 - t[..., 1])
                     * np.where(c, t[..., 2], 1 - t[..., 2]))
                out = out + w * _R[(j if a else i)[..., 0], (j if b else i)[..., 1],
                                   (j if c else i)[..., 2]]
    return out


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


class Skin:
    def __init__(self, pos, normal, part, wheel, ao, wear):
        self.p, self.n, self.part, self.wheel = pos, normal, part, wheel
        self.x, self.y, self.z = np.abs(pos[..., 0]), pos[..., 1], pos[..., 2]
        self.ao, self.wear = ao, wear
        shape = part.shape
        self.color = np.zeros(shape + (3,), np.float32)
        self.tint = np.zeros(shape, np.float32)
        self.h = np.zeros(shape, np.float32)
        self.rough = np.full(shape, .6, np.float32)
        self.metal = np.zeros(shape, np.float32)
        self.glow = np.zeros(shape, np.float32)
        self.side = np.abs(normal[..., 0]) > .55      # mira al costado
        self.top = normal[..., 1] > .45                # mira arriba
        self.body = (wheel == 0)
        self.paint_mask = np.zeros(shape, np.float32)  # dónde cayó el diseño
        self._base()

    def _base(self):
        def put(kind, color, rough, metal=0., tint=0., glow=0.):
            m = self.part == kind
            self.color[m], self.rough[m], self.metal[m] = color, rough, metal
            self.tint[m], self.glow[m] = tint, glow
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

    def over(self, mask, color, tint=0., rough=None, metal=None, k=1.):
        """Pintura encima, con bordes suaves (`mask` de 0 a 1)."""
        m = np.clip(mask * k, 0, 1)
        self.color = self.color * (1 - m[..., None]) + np.array(color, np.float32) * m[..., None]
        if max(color) > .07:      # el negro es negro con cualquier tinte: así el borde no aclara
            self.tint = self.tint * (1 - m) + tint * m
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

    def finish(self, mud=1.0, mud_top=.30, dust=(.150, .108, .070)):
        """Suciedad y desgaste, igual para todos: la misma mano pintó los ocho."""
        p, body = self.p, self.body
        n1, n2, n3 = fbm(p, 7), fbm(p, 24), noise(p, 120)
        painted = (self.part == BODY) | (self.part == SECOND)
        # Tono que cambia apenas: chapa vieja repintada.
        self.color *= (1 - .16 * n1 * painted)[..., None]
        # Filos pelados hasta el imprimante, a parches.
        edge = np.clip(self.wear * 2.2, 0, 1) * ramp(.40, .62, n2 * .6 + n1 * .4) * painted
        self.over(edge, (.42, .42, .43), rough=.45, metal=.65, k=.85)
        halo = np.clip(self.wear * 3, 0, 1) * ramp(.30, .5, n2) * painted
        self.color *= (1 + .18 * halo * (1 - edge))[..., None]
        # Rayones que corren con la marcha.
        q = p * np.array([1, 1, .10], np.float32)
        scratch = ramp(.82, .88, noise(q, 190)) * ramp(.50, .66, n1) * painted
        self.over(scratch, (.45, .45, .46), rough=.5, metal=.5, k=.5)
        self.h -= scratch * .0002
        # Barro abajo, polvo arriba, grasa en los rincones.
        low = ramp(mud_top, .06, self.y) * body
        clay = ramp(.52, .74, low * .62 + n2 * .50) * mud * (self.glow < .1) * (self.part != GLASS)
        self.over(clay, np.array(dust), rough=.92, metal=0, k=.72)
        self.h += clay * n3 * .0009
        film = ramp(.45, .8, n1) * np.clip(self.n[..., 1], 0, 1) * body * (self.glow < .1)
        self.over(film, np.array(dust) * 2.0, rough=.75, metal=0, k=.10)
        grease = ramp(.62, .25, self.ao) * (self.glow < .1)
        self.over(grease, (.020, .018, .016), rough=.8, metal=.1, k=.65)
        self._rubber(n2, dust)
        self.rough = np.clip(self.rough + (n2 - .5) * .16, .05, 1)
        self.h += (n3 - .5) * .00012 * (self.part != GLASS)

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
