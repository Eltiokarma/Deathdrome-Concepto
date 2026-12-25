"""Sala 1 · Patio de ingreso (borrador: solo la planta)."""
from shell import shell


def build():
    zone = shell(1)
    for x in range(-90, 91, 45):
        for y in range(18, 210, 45):
            zone.part = "ceiling"
            zone.lamp(x - 5, x + 5, y - 5, y + 5, 11.9, 12, 1500)
            zone.part = "base"
    return zone


BAKE = {"size": 2048, "ambient": (0.19, 0.22, 0.27), "target": 0.5}
