# Cajas, torre de fusión y portales

Modelos hechos por código con Blender (`bpy`), sin texturas ni archivos `.blend`. Salen a `game/entities/props/models/`; el juego los lee con `PropModels`.

```bash
python3 art/props/build.py --check   # cuenta triángulos y medidas
python3 art/props/build.py           # escribe los GLB
godot --headless --editor --path game --quit   # los importa
```

| Archivo | Qué hace |
|---|---|
| `build.py` | Piezas (`loft`, `plate`, `tube`, `ring`…), pinturas y salida |
| `pickups.py` | Diez cajas: cinco armas, cuatro defensas y el orbe de salud y el misil en vuelo (≤ 1 000 triángulos cada una) |
| `tower.py` | Torre cargada y descargada (≤ 2 000) |
| `portals.py` | Portal de ascenso (aro + reja ≤ 4 800; la luz sustituye a la reja) y portal de enlace |

## Reglas

1. **Se reconoce en negro.** Cada caja tiene una silueta que no comparte con otra, desde cualquier giro y a 45 m. El color ayuda, no decide.
2. **Una malla, una superficie.** El color va por vértice. En el UV, U dice cuánto se tiñe con el color del objeto y V cuánto brilla solo.
3. **El dibujo no miente sobre la colisión.** La torre llena su cilindro (0,8 × 1,6 m) y solo sobresale por arriba. La reja llena el suyo (5 × 2 m). Lo que se cruza con el portal abierto es bajo o es luz.
4. **Colores con dueño:** rojo con blanco, torre; amarillo con negro, rampa; verde neón, la salida al hub. El candado va en hueso. El portal abierto toma el color del Runner.
5. **Detalle en un solo sitio y algo que rompe la simetría:** la llave del maletín, la abrazadera que falta en el aro.
6. **Canto gastado.** `build.py` bisela las aristas vivas (2,8 cm) y las pinta peladas; los redondos llevan el doble de lados. El desgaste fino, la piedra y el reflejo del metal los pone `prop_surface.gdshader`.
