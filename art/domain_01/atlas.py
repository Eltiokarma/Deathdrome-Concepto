"""Atlas único del Dominio 1: 512 × 512 px, 8 × 8 losetas de 64 px (docs/09 §3).

0–31 comunes (`tiles_common.py`), 32–39 sala 1, 40–47 sala 2, 48–55 sala 3, 56–63 sala 4
(`tiles_room<N>.py`, con su propio TILES). Godot lo importa como Texture2DArray de 64 capas:
así cada loseta se repite sin mezclarse con la vecina.
"""
import importlib
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parents[2] / "game/levels/domain_01/art/atlas.png"


def tiles():
    result = {}
    for name in ["tiles_common", "tiles_patios"] + [f"tiles_room{n}" for n in range(1, 5)]:
        try:
            module = importlib.import_module(name)
        except ModuleNotFoundError as error:
            if error.name != name:
                raise
            continue
        for index, make in module.TILES.items():
            assert index not in result, f"loseta {index} repetida"
            result[index] = make()
    return result


def bounce_colors(made):
    """Color medio de cada loseta, para el rebote de la luz al hornear."""
    return {index: (img ** 2.2).mean((0, 1)) for index, (img, _glow) in made.items()}


def write(made):
    sheet = np.zeros((512, 512, 4))
    sheet[..., :3] = 0.5
    for index, (img, glow) in made.items():
        y, x = index // 8 * 64, index % 8 * 64
        sheet[y:y + 64, x:x + 64, :3] = img
        sheet[y:y + 64, x:x + 64, 3] = glow
    OUT.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray((sheet * 255 + 0.5).astype(np.uint8), "RGBA").save(OUT)


if __name__ == "__main__":
    write(tiles())
