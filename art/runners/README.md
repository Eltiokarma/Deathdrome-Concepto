# Runners

Los ocho vehículos, hechos por código con Blender (`bpy`), sin archivos `.blend`. Salen a `game/entities/runner/models/`; el juego los viste con `RunnerModel` y los mueve con `RunnerPose`.

```bash
python3 art/runners/look.py puma /tmp/puma.png     # vista rápida en arcilla, sin pintura
python3 art/runners/build.py puma --check          # cuenta triángulos y medidas
python3 art/runners/build.py puma                  # hornea y escribe (1 a 2 min por Runner)
python3 art/runners/build.py                       # los ocho
godot --headless --editor --path game --quit       # los importa
```

| Archivo | Qué hace |
|---|---|
| `forge.py` | Piezas: chapa curva (`shell`), placas, tubos, torneados, llantas y huecos |
| `paint.py` | Pintura por posición: franjas, juntas, pernos, barro, desgaste |
| `build.py` | Quita lo escondido, despliega, hornea y escribe malla, casco de lejos y tres imágenes |
| `puma.py` … `amaru.py` | Un vehículo cada uno: `build()` es la forma y `livery()` la pintura |

## Reglas

1. **Una forma que nadie más tiene.** Orejas en las esquinas, lomo hundido y ojos de gato (Puma), alas de plumas y pico (Kuntur), cañón y orugas (Chikchi), hoja y carga de piedras (Lloqlla), aleta en rayo sobre dos ruedas (Illapa), cuello y patas largas (Wik'uña), cuernos (Supay), cuerpo en anillos y seis ruedas (Amaru).
2. **Atrás y adelante se distinguen por la luz:** blanca adelante, roja atrás. La roja sube al frenar y llena lo que iba apagado adentro del marco (`glow` bajo en `livery()`).
3. **Solo se modela la mitad derecha.** El juego espeja la otra, así la imagen de 1 024 px rinde el doble.
4. **Una malla, una superficie.** `UV2.x` dice de qué rueda es cada punto (0 es el casco) y el sombreador la mueve. Hasta ocho ruedas; las del centro cuentan una vez.
5. **La rueda gira sobre su eje.** En la malla cada rueda está en su sitio; `runners_rig.json` guarda centro, radio y si dobla. Las orugas del Chikchi no se mueven.
6. **Tope:** 16 500 triángulos de cerca y 2 600 de lejos. El casco de lejos también hace el contorno, la sombra y el reflejo.
7. **El color del Runner se hornea.** Sale de `data/runners.json` y queda en la imagen de color; el alfa dice qué partes lo siguen. Si cambias un color, vuelve a hornear: una prueba avisa. Antes se guardaban color y tinte por separado y cada borde de pintura salía con un halo plateado.
8. **Cada uno con su edad.** `finish(age=…)`: 0,4 cuidado (Kuntur, Illapa), 0,55 a 0,8 trajinado, 1,2 de batalla (Chikchi, Lloqlla). El desgaste va por capas y cada una tiene su causa: tono por plancha, sol, filo, óxido que sale de juntas y pernos, saltados, grasa, barro y polvo. Ningún filo va pelado de punta a punta.
9. **Los dos lados comparten imagen, pero no los golpes.** El alfa de `_normal` lleva lo de un solo lado: `dent()` pone un golpe a la derecha o a la izquierda.
10. **El relieve va sin pérdida.** Con pérdida la normal se torcía 3° en promedio y el reflejo salía en cuadritos.
11. **Caben en su colisión:** 1,0 × 0,7 × 2,2 m, más lo que sobresale una pieza delgada (hasta 1,4 × 1,0 × 2,5 m).
