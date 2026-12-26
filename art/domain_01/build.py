#!/usr/bin/env python3
"""Hace el arte del Dominio 1. Requiere `pip install bpy numpy pillow` (Blender 5.x).

    python3 art/domain_01/build.py [zonas…] [--draft]

Zonas: hub corridor room1…room4 patio5…patio8 (todas si no se dice). `--draft` hornea en
segundos para mirar la composición; lo que se sube va sin él. `--keep-surfaces` usa las hojas ya
escritas (rehacerlas cuesta un minuto): sirve mientras no cambien los materiales.
"""
import importlib
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import atlas  # noqa: E402
import surfaces  # noqa: E402

ZONES = ["hub", "corridor", "room1", "room2", "room3", "room4", "patio5", "patio6",
         "patio7", "patio8"]


def main():
    draft, keep = "--draft" in sys.argv, "--keep-surfaces" in sys.argv
    names = [arg for arg in sys.argv[1:] if not arg.startswith("-")] or ZONES
    made = atlas.tiles()
    atlas.write(made)
    bounce = atlas.bounce_colors(made)
    fine = None
    for name in names:
        module = importlib.import_module("patios" if name.startswith("patio") else name)
        settings = dict(getattr(module, "BAKE", {}))
        if name in getattr(module, "AMBIENT", {}):
            settings["ambient"] = module.AMBIENT[name]
        if draft:
            settings["size"] = settings.get("size", 1024) // 2
            settings["samples"] = 8
        make = getattr(module, name, None) or module.build
        zone = make()
        if zone.fine:
            fine = fine or (surfaces.averages() if keep else surfaces.write())
            settings["size"] = 2 * settings.get("size", 1024)
        zone.build(fine if zone.fine else bounce, **settings)


if __name__ == "__main__":
    main()
