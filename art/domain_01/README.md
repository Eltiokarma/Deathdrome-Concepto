# Arte del Dominio 1 en Blender

El nivel (`PenalAltiplanoGreybox`) manda en medidas, colisiones, rampas, navegación y reservas. Aquí se hace lo que se ve encima: una malla por zona con su luz horneada, hecha por código con Blender (`bpy`), y un atlas de 512 × 512.

```bash
pip install bpy numpy pillow                      # Blender 5.x como módulo de Python
godot --headless --path game res://tools/export_domain_layout.tscn   # si cambió la planta
python3 art/domain_01/build.py room2 --draft      # segundos: para componer
python3 art/domain_01/build.py room2              # lo que se sube
godot --path game res://tools/domain_shots.tscn -- --out=/tmp/fotos --zone=2   # cámaras fijas
```

Jugar o capturar con `--greybox` enseña las cajas de antes.

| Archivo | Qué hace |
|---|---|
| `layout.json` | Planta exportada del nivel. No se edita a mano |
| `kit.py` | Piezas (`quad`, `box`, `ramp`, `lamp`, `frieze`, `stepped_gate`…), luces, horneado y salida |
| `shell.py` | La planta de una sala vestida con losetas: todo lo que choca sale de aquí |
| `tiles_common.py`, `tiles_room<N>.py` | Losetas de 64 × 64: 0–31 comunes, 32–39 sala 1, 40–47 sala 2, 48–55 sala 3, 56–63 sala 4 |
| `hub.py`, `corridor.py`, `room<N>.py` | Una zona cada uno: `build()` y `BAKE` |
| `patios.py`, `tiles_patios.py` | Los cuatro patios (`patio5()`…`patio8()`), lo que comparten y sus losetas 19–25 |
| `surfaces.py`, `surfaces_zones.py` | Los 50 materiales: 15 de base y 35 propios de cada zona. **Una capa nueva va siempre al final** de `ZONES`: las mallas guardan el número |
| `fine.py` | Geometría curva: chimeneas, tubos, arcos, faroles, campanas, vigas |

## Reglas

1. **Una frase por zona antes de modelar:** «aquí pasa X». Lo que no ayuda a la frase sale.
2. **Orden: gris, luz, losetas, señales de uso,** mirando las capturas en cada paso.
3. **Una zona manda en cada vista:** es la más clara, medida y no a ojo. Ambiente frío y un punto cálido donde va la mirada. Las potencias solo cuentan entre ellas; `target` pone la exposición.
4. **Fondo oscuro, actores brillantes** ([docs/09 §2](../../docs/09_ARTE_Y_AUDIO.md)). El suelo tiene que dejar ver a un Runner a 100 m; sin ruido fuerte ni manchas del tamaño de una moto.
5. **Colores con dueño:** rojo con blanco es torre; amarillo con negro, rampa; naranja con flechas, rampa de salto; rojo pulsante, la Purga; los colores vivos, Runners y armas. El escenario vive en azul acero, gris y verde apagado, con sodio cálido en poca cantidad.
6. **El dibujo no miente sobre la colisión.** Lo que se pisa o frena va exacto. Un relieve sobresale 0,25 m como mucho hasta 9 m de altura. Por encima de 9 m es libre. Un bulto que no choca no puede estar donde se conduce.
7. **Nada en el mismo plano:** dos caras encimadas parpadean. Un adorno plano va a 0,02 m o más de la cara de abajo.
8. **Presupuesto:** zona ≤ 25 000 triángulos, dos mallas por zona (`base` y `ceiling`), un material.
9. **Marcas de lugar:** desde cualquier punto de la sala se sabe hacia dónde está la salida al hub.

## Zonas de alta calidad

Las diez zonas llevan `zone.fine = True`, que cambia de camino: cajas con canto biselado, normales suaves, materiales de `surfaces.py` y luz horneada en tres direcciones. Tope: 25 000 triángulos por zona.

- `python3 surfaces.py` rehace `surface_color.webp`, `surface_detail.webp` y `clouds.webp` (20 s). Solo hay material para las losetas de `SURFACES`; usar otra en una zona `fine` falla al hornear.
- **Piedra que se cuenta de lejos** (`dry_stone()`): lo que se lee a 11 m es el bloque, no el grano. Cada uno sale, se inclina (`finish(lean=…)`) y se aclara distinto; el detalle va al filo, roto a tramos (`bite()`), y la cara queda casi limpia. Las juntas miden lo mismo en todos porque usan la distancia real (`blocks()`), no la resta de `cells()`.
- **Tierra sobre losa:** la malla corta el parche recto y `domain_fine.gdshader` lo deshace: el pasto entra primero por la junta y se come a tramos la raya de cal. No suma llamadas ni triángulos. Si cambia `patches` de un patio con orilla rota, cambia también `DomainArt.EARTH_PATCHES`; una prueba lo avisa.
- `fine.py` trae las piezas: chimeneas y tubos lisos, bocas en arco con fondo, faroles, rieles y rejillas.
- El horneado final toma de 5 a 10 minutos por zona; `--draft`, 1 minuto. `--keep-surfaces` se salta rehacer los materiales (70 s) si no cambiaron.
- No importes ni captures mientras se escribe un `_light.png`: Godot lee el archivo a medias.
- La luz se compara entre zonas en `docs/09 §3.2`: antes de cambiar un color, mira que no se parezca a otra.
