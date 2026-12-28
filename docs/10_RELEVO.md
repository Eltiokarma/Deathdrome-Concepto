# Relevo de trabajo — Codex / Claude

## 2026-12-28 · Claude: práctica de escenario (piedra, tierra y aire)

**Rama:** `claude/practica-escenario`, sin pasar a `main`. Va aparte de `claude/practica-sonido`: cada una entra sola. El hub y la sala 1 no se tocaron.

- **Piedra de Andenes** (`dry_stone()`): se lee el bloque y no el grano. La receta del curso dejaba las caras lisas y parejas; faltaba inclinar cada una, y se hace en la normal para no abrir escalones entre piedras.
- **Cancha:** el pasto invade la losa por las juntas y gasta la raya de cal. Lo hace el shader, sin llamadas ni triángulos nuevos. El sonido de la llanta sigue usando el rectángulo recto: en la orilla puede no coincidir, hasta 3 m en algún dedo de pasto.
- **Contraste y niebla por zona:** mejora chica, medida en gris.
- **Pendiente:** el costo del shader en una tarjeta gráfica de verdad (son dos lecturas más, y solo junto al borde de la Cancha); la orilla de los surcos de Andenes sigue recta.
- **Ojo al fusionar:** `surface_color*.webp` y `surface_detail*.webp` son binarios. Si otra rama también las rehizo, se vuelve a correr `python3 art/domain_01/surfaces.py` con las dos versiones de los materiales juntas.

## 2026-12-27 · Claude: práctica de los cursos, uno por uno

**Rama:** `claude/practica-cursos`. Va a `main` con el sí de Karma del 28: «Pasar a main». Nadie lo jugó y el sonido no se probó en una partida de ocho.

**Pedido de Karma:** «tienes que practicar lo que aprendes hasta estar conforme». Conforme quiere decir pasar una prueba escrita antes de empezar.

### Chapa gastada (Plácido) y desgaste con dirección (Lunter), en los ocho Runners

**Qué cambió:**
- **Desgaste por capas** en `paint.finish()`, con una edad por Runner. La receta está en [`art/runners/README.md`](../art/runners/README.md), reglas 7 a 10.
- **Dirección:** piedrazos solo adelante, polvo solo en la cola, roce de muro en lo más ancho.
- **Hoja de reglas de cada Runner:** [03 §3.1](03_RUNNERS.md#31-hoja-de-reglas-de-cada-runner).
- **Filo ancho:** `build.py` hornea además una franja de 32 mm. La raya de 11 mm sola medía un píxel y desde la cámara no se veía.
- **Sin halo plateado:** el color del Runner se hornea en la imagen. **Sin cuadritos en el reflejo:** el relieve se guarda sin pérdida.
- **Golpes de un solo lado,** en el alfa del relieve: tres por Runner como mínimo.

**Medido por detrás, con la cámara de persecución:**

| Runner | Sigue en su color | Filo pelado | Tramo más largo | Titileo (antes = 1) |
|---|---|---|---|---|
| Kuntur | 98 % | 12 % | 17 cm | 0,96 |
| Illapa | 86 % | 12 % | 17 cm | 0,95 |
| Puma | 96 % | 13 % | 15 cm | 0,88 |
| Wik'uña | 90 % | 25 % | 20 cm | 1,00 |
| Amaru | 96 % | 18 % | 15 cm | 0,97 |
| Supay | 97 % | 19 % | 13 cm | 0,89 |
| Lloqlla | 94 % | 26 % | 20 cm | 0,88 |
| Chikchi | 82 % | 21 % | 9 cm | 1,06 |

En Kuntur, que es blanco, «su color» se mide por claridad: el tono de un blanco no significa nada.

**Costo que no se pudo evitar:** las tres imágenes de cada Runner pesan casi el doble en el repo (de unos 535 KB a 1 MB). En el juego ocupan lo mismo, con los mismos triángulos.

**Sin verificar:** nadie lo jugó y no hay fps.

### Una masa que manda (Novelletto), por detrás

- **Cambió el Kuntur:** las plumas suben en V, y cola, timones y turbinas son más chicos. Las alas pasan de empatar con el cuerpo (0,92) a mandar (1,54 veces). En negro se parece menos a los otros siete. Mide 1,36 m de ancho, 8 cm más; la colisión no cambia.
- **Cambió el Lloqlla:** sus estacas ahora son de madera. En fierro claro le quitaban atención a las tablas.
- **Los otros seis no cambian.** En Wik'uña mandan las ruedas solo si los tubos del chasis se cuentan aparte del cuerpo.
- **El reparto 57 / 33 / 10 no se cumple y no se fuerza:** sirvió para encontrar el tono que sobraba en Lloqlla, no como meta.
- **Sin rehacer:** la lámina [antes y ahora](runners/antes_ahora.jpg) muestra el Kuntur anterior.

### Golpe que avisa y hoja por arma (Monedero)

- **Hoja por arma:** [02 §5](02_COMBATE_Y_BALANCE.md#hoja-por-arma-contra-qué-sirve-y-contra-qué-no), con los números de `balance.json`. Todas tienen un punto débil. El látigo es la única que no avisa.
- **Embestida:** la víctima oye la fijación 0,37 s antes del golpe a 4 m y 0,77 s a 24 m. Verla era otra cosa: el impulso sale 0,03 s antes del golpe a 4 m. Ahora la cuña rosada crece sobre el atacante desde que empieza a fijar (`RunnerStatus._tick_threat`).
- **No cambió ningún número de balance.** Prueba nueva en `test_ram.gd`.

### Rodadura y derrape (foley, Gordillo)

- **Antes** las llantas no sonaban. Ahora ruedan (piedra o tierra) y derrapan (`ContactSynth`, `ContactVoice`); el director las mezcla.
- **Medido, no oído:** rodadura 11 dB debajo del motor, derrape 9 dB encima de la rodadura, avisos 14 dB o más por encima de las dos. Falta que alguien lo escuche jugando.
- **Un hallazgo:** doblando a tope, Lloqlla y Chikchi llegan a 4,9 m/s de costado. La vibración del derrape empieza en 5, así que con ellos no vibra nunca al doblar. No se tocó.
- **El suelo es el que pisa la llanta:** las manchas de tierra están en `DomainPatios.EARTH`, copiadas de `patios.py`. Si se mueven allá, hay que moverlas acá.

### Luz de cada zona sobre los Runners (Scaff)

- **Antes:** el sol y el ambiente eran iguales en las nueve zonas y el escenario horneado no alumbra a los Runners. Ahora cada uno toma la luz de la zona donde está, en medio segundo (`RunnerPose.set_light`, colores en `DomainArt.RUNNER_LIGHT`).
- **Quién la toma:** metal, goma, vidrio y barniz, entera; la pintura, un quinto; las luces rojas y el contorno, casi nada.
- **Descartado:** cambiar el sol y el ambiente de la escena (teñía portales y pickups), bajar el ambiente (los apagaba con el sol de frente) y teñir la pintura entera (el Amaru perdía su morado en Taller y Horno).

### Uniones y ruedas que no chocan (Passariello)

- **Wik'uña:** atrás, el amortiguador y los brazos terminan en una punta entre dos orejas, con perno y asiento; se distinguen desde la cámara del juego. El guardabarros estaba cortado al revés (en las ruedas de adelante casi no se veía desde atrás) y su soporte atravesaba la llanta.
- **Ruedas a tope de volante:** antes atravesaban el casco en Illapa, Lloqlla, Kuntur, Puma y Wik'uña. Ahora en ninguno, medido sobre el modelo. El tope de giro es de cada modelo (`steer` en `runners_rig.json`) y solo se ve: no cambia manejo ni colisión.
- **También con la rueda recta:** la caja y la cabina del Lloqlla, y la aleta del Illapa, se metían en la llanta.
- **Costo:** en Illapa y Puma la rueda gira poco (6 y 8 grados), porque más hueco abría un agujero en la chapa. La rueda de adelante del Puma salió 2,7 cm.

### Piso, muro y fondo en gris (Benítez), en las nueve zonas

- **Se midió con la cámara del juego:** claridad mediana de piso y muro, de 0 a 100. Siete zonas ya se separaban 10 puntos o más.
- **Tanque:** pasó de 3 a 10. Las entradas quedaban negras; ahora tienen luz celeste, el piso es más oscuro y las chapas, más claras.
- **Andenes:** pasó de 5 a 25. Los surcos son bastante más oscuros que los muros y la paja del suelo ya no salpica claro.
- **Vehículo contra el fondo, a 12 m:** los ocho pasan en las nueve zonas; en cada una, más de la mitad del contorno se separa 10 puntos o más. Antes fallaban Puma, Chikchi o Lloqlla en Andenes, Illapa en Taller y Galería, Puma y Kuntur en Ingreso, y Lloqlla en Tanque.
- **La causa era el contorno:** iba en un tono medio que no se separaba de casi ningún piso. Ahora va oscuro sobre piso claro y claro sobre piso oscuro (`RunnerPose.set_floor`, zonas en `DomainArt.DIM_FLOORS`), y mide 1,1 cm en vez de 0,7. Desde 24 m vuelve al color del Runner, porque detrás ya no hay piso sino muro.
- **Peligro:** la torre se reconoce en negro a 11 m y no se parece a ninguna arma del suelo. No se tocó.
- **Sin verificar:** fps y ojo de jugador.

## 2026-12-27 · Claude: práctica de los cursos en el Puma

**Rama:** `claude/dazzling-gates-75mvlu` (se hizo en `claude/practica-reglas-vehiculos`). Va a `main` junto con los ocho Runners, con el sí de Karma del 27.

**Pedido de Karma:** contrastar la teoría de los cursos con otras fuentes y practicarla. Vio el antes y el ahora, y pidió sumar el Puma. Después: «Primero la silueta».

**Qué cambió:**
- **Puma:** luz de atrás con contorno que alumbra en marcha y se llena al frenar, luz de costado, orejas en punta, cantos de un solo paso y placa con la huella. Las aletas ya no cruzan los escapes ni las rejillas el vidrio.
- **Sombreador del casco:** lo que lleva luz baja dentro del marco (`glow` de 0,02 a 0,8) se enciende con el freno. En los otros siete solo alcanza al filo de cada luz (unos cientos de píxeles de la imagen).
- **`Vehicle.slim_bevel`** en `forge.py`: canto mínimo en un paso. Solo lo usa el Puma; otro Runner lo activa con una línea.
- **`res://tools/runner_chase_shots.tscn`:** fotos de un Runner con la cámara de persecución, y en negro a 3,6, 12 y 30 m.
- **Silueta del Puma:** cuerpo bajo, nariz angosta y orejas en las esquinas, sobre las ancas; el lomo queda hundido entre ellas. Se cambió el Puma y no el Chikchi porque estaba en los dos pares más confundidos. No cambian manejo, balance ni colisión.
- **Costo:** 12 868 triángulos en vez de 15 274; de lejos, 2 390.

**Silueta medida por detrás y en negro** (área compartida con el Puma; 1 = iguales), primera versión de la práctica → ahora:

| Con | 3,6 m | 12 m | 30 m |
|---|---|---|---|
| Chikchi | 0,84 → 0,75 | 0,82 → 0,66 | 0,78 → 0,61 |
| Supay | 0,78 → 0,75 | 0,77 → 0,70 | 0,79 → 0,73 |
| Kuntur | 0,65 → 0,65 | 0,53 → 0,57 | 0,46 → 0,50 |
| Amaru | 0,64 → 0,58 | 0,62 → 0,48 | 0,59 → 0,45 |

Con Lloqlla, Illapa y Wik'uña también baja. Se repite con `runner_chase_shots.tscn -- --mask`.

**Medido y descartado:** cambiar la torreta del Chikchi (bajaba menos), cola levantada al centro del Puma (parecía torreta), sombra multiplicada en el color, volumen pintado en tres capas, dientes en la llanta y parachoques en U.

**Pendiente o sin verificar:**
- En la lámina de antes y ahora, el Puma nuevo está en el corredor 1; los otros siete, en el lugar de la primera toma.
- Nadie lo jugó y los fps no están medidos.

## 2026-12-27 · Claude: los ocho Runners, de nuevo

**Rama:** `claude/dazzling-gates-75mvlu`. Karma dijo «Sí, llévalos a main».

**Pedido de Karma:** «mejoremos los vehículos, con los skills». La vara es la del 26: nada pixeleado ni de 1996. No tiene Godot: lo visible se le muestra en video.

**Qué hay ahora:**
- **Ocho modelos nuevos** ([antes y ahora](runners/antes_ahora.jpg)) con pintura, juntas, pernos, barro y desgaste propios. Se hacen por código en [`art/runners/`](../art/runners/README.md); `runner_mesh_kit.gd` ya no existe.
- **Ruedas que giran y doblan, y suspensión** (`RunnerPose`). Solo se ve: manejo, colisión y balance no cambiaron.
- **Luz blanca adelante, roja atrás;** la roja sube al frenar.
- **Costo:** peor pico de 161 llamadas y 137 090 triángulos con ocho peleando (topes 300 y 150 000). La primera versión daba 185 362: el contorno y la sombra repetían el modelo fino. Ahora salen del simple.

**Pendiente o sin verificar:**
- **Nadie lo jugó y los fps no están medidos** en una tarjeta real. Las imágenes suman 24 de 1 024 px.
- La versión de navegador y de Windows que tiene Karma es la anterior.
- Las orugas del Chikchi no se mueven.

## 2026-12-27 · Claude: a `main`, versión para probar y pendientes de la tanda anterior

**Rama:** `claude/dazzling-gates-75mvlu`. Todo está en `main` (PR #22 y #23).

**Pedido de Karma:** llevar el arte a `main`, una versión que se juegue sin instalar Godot y en privado, un video del estado actual, y seguir con los pendientes.

**Qué hay ahora:**
- **Versión de navegador y de Windows:** presets en `game/export_presets.cfg` y pasos en el [README](../README.md#datos-y-exportación). Se entregan en privado: una *release* de este repo sería pública.
- **Para que ande en el navegador:** el banco de sonido escribe un sonido por fotograma si no hay hilos; el piso ya no se dibuja sobre la misma imagen que lee; flechas y ⚠ con letra propia; Barrera en Mayús, porque Ctrl + W cierra la pestaña, y sin botón «Salir».
- **Opciones → «Texturas detalladas»:** apagado, 118 MB menos para gráficos integrados.
- **Entrada de la sala 4:** no había nada que mover. El pilar solo tapa la torre en unos 8 m detrás de él, y ahí estaba mi cámara de capturas; por donde entra el jugador se ve entera.
- **Siluetas en negro a 50 px:** las ocho se distinguen ([lámina](runners/siluetas_negro.png)).
- **Qué arma remata:** ya se anota, y ninguna domina ([12 §10](12_LECCIONES_SKILLS.md#10-lo-medido-con-la-guía-de-diseño)).
- **CI:** los videos pasaban de 10 min con el arte nuevo. Ahora comparten la importación y se dibujan livianos; no se quitó ninguno.

**Qué mirar en una máquina real:**
1. **Fps** en el hub, la entrada de la sala 4 y una pelea de tres o más, con el modelo de la tarjeta.
2. **Si va lento:** apagar «Reflejos en el piso»; si no basta, «Texturas detalladas».
3. **Manejo:** girar a fondo en el corredor, caer derecho de una rampa y entrar a un portón sin frenar.
4. **Golpes:** si dan por la espalda, ¿se sabe de qué lado?
5. **Lectura:** ¿se distingue un rival de una torre y de una caja a media distancia?
6. **Sonido:** motor propio frente a los rivales, aviso de fijación y sirena de la Purga.

**Pendiente o sin verificar:**
- El navegador se probó sin tarjeta gráfica: arranca y entra a la partida. No se sabe a cuántos fps va. **El `.exe` no se pudo abrir aquí** (no hay Windows y Wine se cae solo).
- En el navegador el sonido no pasa por el limitador de cada bus: puede saturar con muchas explosiones juntas.
- Las salas 1 y 3 tienen las cosas más juntas de lo que pide la guía; se decide con jugadores.

## 2026-12-26 · Claude: todo el Dominio 1 en alta calidad, y revisión de diseño

**Rama:** `claude/dazzling-gates-75mvlu`. Sin PR: Karma pidió que se le pregunte antes de llevarla a `main`.

**Pedido de Karma:** llevar la calidad del Horno a hub, salas, patios, objetos y explosiones; que cada zona se reconozca sin letrero; revisar ritmo, rutas, armas y enemigos con la guía de diseño, midiendo antes y después; y corregir [12](12_LECCIONES_SKILLS.md).

**Qué hay ahora:**
- **Las nueve zonas y el corredor** con materiales, luz horneada y algo que se mueve, propios de cada una: [09 §3.2](09_ARTE_Y_AUDIO.md#32-las-nueve-zonas-para-que-ninguna-se-confunda). Antes y ahora: [hub y salas](dominios/img/01_calidad_hub_salas.jpg), [patios](dominios/img/01_calidad_patios.jpg). Colisiones, medidas y navegación no cambiaron.
- **Cajas, torres, portales y efectos** rehechos: [lámina](dominios/img/01_calidad_objetos.jpg).
- **Se ve la carga de la onda** (`ChargeRing`); antes solo sonaba. **Un arco dice de dónde vino el golpe** (`HitCompass`).
- **Las motos usan un casco simple** desde 16 m y en el reflejo. Sin eso, ocho juntas pasaban el tope de triángulos.
- **Ningún número del balance cambió.** Se midieron tres cambios y los tres se descartaron: [12 §10](12_LECCIONES_SKILLS.md#10-lo-medido-con-la-guía-de-diseño).

**Rendimiento** (`bench_domain01`, ocho motos peleando; topes 300 llamadas y 150 000 triángulos): pico de 176 llamadas y 124 882 triángulos. Por zona: [09 §3](09_ARTE_Y_AUDIO.md#3-presupuestos-técnicos).

**Verificado:** `scripts/check_project.py` → 624 pruebas, 20 520 aserciones, paquete aislado arranca; `check_gdscript.py` y `validate_data.py` limpios. Miré capturas de todas las zonas.

**Pendiente o sin verificar:**
- **Nadie lo jugó.** Que las zonas se distingan lo juzgué yo, en [capturas grises sin letreros](dominios/img/01_zonas_en_gris.jpg); la más floja es la entrada de la sala 4.
- **Fps en una tarjeta de video real:** sin medir. Texturas: 320 MB; en una GPU integrada puede doler.
- Las salas 1 y 3 tienen las cosas más juntas de lo que pide la guía; se decide con jugadores.
- El simulador no anota qué arma remata, solo el daño.
- `--greybox` y los menús no se tocaron.

## 2026-12-26 · Claude: piloto de calidad visual (Horno y Runners)

**Rama:** `claude/dazzling-gates-75mvlu`. Sin PR.

**Pedido de Karma:** «esperaba un aumento de calidad y no que se mantenga el arte pixeleado o arte como de 1996». Queda anulada la dirección de 1996 ([09 §1](09_ARTE_Y_AUDIO.md#1-dirección)).

**Qué hay ahora:**
- **Patio 7 rehecho:** 15 materiales con relieve y brillo, luz horneada en tres direcciones, piso mojado que refleja, chimenea redonda, bocas en arco con fuego, ductos, faroles, rieles, chispas y humo. Colisiones y medidas, iguales.
- **Los ocho Runners** con pintura metálica, cantos biselados y ruedas con tacos. El Amaru cambió de forma: serpiente blindada. Contorno más fino de cerca. Sombra de contacto.
- **Todo el nivel** recibe cielo nuevo, revelado AgX, resplandor, MSAA 4× y anisotropía.
- **Opciones → «Reflejos en el piso»** apaga el segundo dibujado.

**Pendiente o sin verificar:**
- **Fps en una tarjeta real:** sin medir. El reflejo duplica los triángulos: 100 209 contra 50 535 ([09 §3](09_ARTE_Y_AUDIO.md#3-presupuestos-técnicos)).
- Nadie lo jugó. Siete Runners conservan su forma y solo ganaron acabado.
- La vista `--greybox` y los menús no se tocaron.

## 2026-12-25 · Claude (segunda tanda): lecciones del repo de skills y cuatro patios nuevos

**Rama:** `claude/dazzling-gates-75mvlu`, sobre `main` (`e968610`). Sin PR: Karma pidió que se le pregunte antes de llevarla a `main`.

**Pedido de Karma:** aplicar a PURGA lo aprendido en su repo de skills, dejar una tabla de lecciones y ampliar los mapas («es muy importante»), ya con permiso para mover medidas y colisiones.

**Qué hay ahora:**
- **Tabla de lecciones:** [12_LECCIONES_SKILLS.md](12_LECCIONES_SKILLS.md). De los seis cursos de Domestika, solo tres dejaron rastro en el repo de skills; de worldbuilding, pixel art y diseño de videojuegos no hay nada con ese nombre.
- **Cuatro patios** en las esquinas del Dominio 1, con un hito y algo propio que hacer en cada uno: [ficha](dominios/01_penal_altiplano.md#patios-2026-12-25-pedido-de-karma). Un tercio más de piso; las salas forman un anillo.
- **Modelos propios** para cajas de armas, torre de fusión, portal de ascenso y portales de enlace: [`art/props/`](../art/props).
- **El cartel del portal dice lo que falta** («FALTAN 2 BAJAS», «PORTAL ABIERTO») y ya no se encima con «ÁREA 0».
- **Manejo:** se cae más rápido de lo que se sube, la tecla de dirección entra en 0,17 s y la palanca lleva curva. Vibración y sacudida cortas en golpes, con interruptor en Opciones.
- **Sonido:** música propia por capas, motor con cinco marchas, golpes por material y un ambiente por lugar. Todo sintetizado: [09 §5](09_ARTE_Y_AUDIO.md#5-audio).

**Medidas, antes y después.** 24 rondas solo de bots en cada lado (mismas 4 semillas, rondas de 300 s):

| Por ronda | Ronda 1 | Ronda 2 | Ronda 3 |
|---|---:|---:|---:|
| Bajas | 10,6 → 10,9 | 13,0 → 13,1 | 15,2 → 16,5 |
| Bots que cumplen la cuota, de 7 | 4,4 → 4,3 | 2,1 → 2,6 | 1,9 → 1,8 |
| Segundo en que la cumplen, de media | 157 → 156 | 198 → 205 | 235 → 212 |
| Tiempo con un rival a la vista | 27 → 30 % | 32 → 30 % | 29 → 29 % |
| Tiempo solo en su zona | 3 → 11 % | 6 → 12 % | 6 → 14 % |
| Tiempo en patios | 6 % | 10 % | 10 % |

- **El equilibrio no se movió:** las diferencias entran en el ruido de la muestra, menos el tiempo a solas, que sube, como toca en un mapa más grande. No se tocó ningún número de armas, cuota ni Purga.
- **Escapan los 69 bots que cumplieron la cuota** (antes, 65 de 67).
- **Huida desde el fondo de la sala 4:** 14,5 s hasta el hub y 14 m de ventaja en el peor momento, arrancando a 10 s de la sirena. Es la salida más justa del mapa; las demás van sobradas.
- **Rendimiento** (`bench_domain01`, 45 s, ronda 3): pico de 90 llamadas (antes 103; máximo 300) y 34 894 triángulos (antes 23 974; máximo 80 000). Armar el nivel tarda lo mismo, unos 80 ms.

**Fallo viejo arreglado de paso:** la malla de los bots guardaba el suelo encerrado dentro de bloques macizos. Un bot pegado a un muro grueso podía quedarse sin ruta varios segundos.

**Verificado:** `scripts/check_project.py` → 73 archivos, 606 pruebas, 20 381 aserciones, paquete aislado arranca; `check_gdscript.py` y `validate_data.py` limpios. La suite ya rozaba su tope de 5 minutos: ahora reparte las mismas pruebas en tres procesos y tarda la mitad. Miré capturas de todas las zonas; las láminas están en la ficha del Dominio.

**Decisiones chicas que Karma puede revertir:** están en [12 §8](12_LECCIONES_SKILLS.md#8-decisiones-chicas-de-esta-tanda).

**Pendiente o sin verificar:**
- **Nadie ha manejado los patios ni ha oído el sonido nuevo.** Los recorrieron bots y un piloto automático; el audio está medido, no escuchado. También falta sentir la caída y la dirección nuevas.
- **Fps en una GPU integrada.** Aquí se dibuja por software. Los patios suman cuatro imágenes de luz de 1024 × 1024.
- Los bots usan los patios sobre todo de paso.
- En la tabla quedan lecciones a medias: algo que se mueva en el hub y en las salas 1, 3 y 4, un descuido por lugar, desgaste en muros y rampas, suspensión.

## 2026-12-25 · Claude: arte del Dominio 1 hecho en Blender

**Rama:** `claude/dazzling-gates-75mvlu`, sobre `main` (`14c35dd`). Va a `main` por el PR #21, a pedido de Karma («llévalo a main»). Tutorial en video, en página privada: https://claude.ai/artifact/Xd8cxVgybUzP43EML4pf9J

**Pedido de Karma:** «diseña un mejor mapa en 3d con lo nuevo que sabemos de Blender» y avanzar en paralelo. Con esto se levanta la espera de no tocar arte ni mapas. Los vehículos van por otro canal.

**Qué hay ahora:**
- **Hub, corredores y las cuatro salas vestidos,** cada uno con lo que cuenta: [ficha del Dominio](dominios/01_penal_altiplano.md#arte-2026-12-25). La planta, las colisiones, la navegación y las reservas no cambiaron.
- **Sala 3 con los costados más claros,** también a pedido de Karma: la luz media del suelo pasa de 0,04 a 0,09 en el canal y de 0,06 a 0,12 en el mirador. La nave central sigue siendo lo más claro (0,13).
- **Taller de arte por código** en [`art/domain_01/`](../art/domain_01/README.md): Blender como módulo de Python, atlas de 512 × 512, una malla y una imagen de luz por zona. Rehacer una sala toma 4 minutos, o 10 segundos en borrador.
- **`DomainArt`** pone las mallas y deja de dibujar las cajas. `--greybox` las devuelve.
- **`DomainVisibility`** no dibuja lo que tapan los muros de otra sala. Solo cambia capas de dibujo, así que radar, bots y reglas no se enteran.
- **Menos dibujos por objeto:** el Runner pasa de 8 llamadas a 2 y se ve igual; antigravedad y portales de enlace, una malla cada uno. Los rótulos «T1» solo salen con `--greybox`; «TORRE CARGADA» se ve hasta 40 m y «ANTIGRAV», hasta 90 m.
- **Cielo de noche con nevados y niebla suave** desde 60 m.

**Medidas** (`bench_domain01`, 20 s, 8 Runners, ronda 3):

| | Antes (2026-12-24) | Ahora | Máximo |
|---|---:|---:|---:|
| Llamadas de dibujo, pico | 527 | 103 | 300 |
| Triángulos, pico | 77 998 | 23 766 | 80 000 |

**Decisiones que Karma puede revertir:**
- Verde neón es la señal de salida al hub en todas las salas.
- La sala 4 es a cielo abierto, con una red de cables donde está el techo que choca.
- Los patios de la sala 4 llevan letras (A–D), para no confundirlos con los números de sala.
- Los reflectores no se mueven: su luz está horneada.

**Verificado:** `scripts/check_project.py` → 66 scripts, 562 pruebas, 14 391 aserciones, paquete aislado arranca. Armar el nivel tarda lo mismo que antes del arte (0,07 s; las mallas y luces se leen una vez). Un clon limpio importa sin errores. Miré capturas de las seis zonas y una vuelta completa a cada sala en movimiento, con el piloto automático.

**Pendiente o sin verificar:**
- **Fps en una GPU integrada.** Aquí se dibuja por software. Las seis imágenes de luz van sin comprimir y ocupan entre 65 y 85 MB de memoria de video.
- Nadie ha jugado con el arte puesto.
- ~~Desde los patios del fondo de la sala 4 no se comprobó si se reconoce la salida.~~ Se midió la huida en la entrada de arriba; que una persona la reconozca sigue sin probarse.
- `--overview-preview --purge-preview` muestra un rato la cámara bajo el suelo del hub. Con `--greybox` pasa igual: es de antes y solo afecta a esa vista de demostración.

## 2026-12-24 · Claude (segunda tanda): la espera sigue a un bot, partida guardada, accesibilidad, inglés y benchmark

**Rama:** `claude/dazzling-gates-75mvlu`, sobre `main` (`35d23ff`, que ya lleva la tanda anterior por el PR #19). Sin PR: Karma no lo ha pedido.

**Pedido de Karma:** «Que siga a un bot» en la espera a ×4, y avanzar sin consultarle en lo que no haya que deshacer tras sus cursos de escenarios 3D, arquitectura, Blender, texturas y props. **Hasta que lo diga no se toca arte, modelos, texturas, iluminación ni la forma de los mapas** (PUR-072 y los Dominios nuevos esperan).

**Qué hay ahora:**
- **Espera a ×4 con cámara de bot** (`round/match_spectator.gd`). Sigue de cerca a un bot, prefiere al que pelea, y un aviso dice a quién miras.
- **Partida guardada y créditos (PUR-065).** `user://save.json` lleva créditos, Dominio más alto y mejor puntaje. Fallar una ronda cuesta 1 crédito; con 0, Game Over y vuelta a la ronda 1 del Dominio con 3. El menú tiene casillas de contraseña.
- **Accesibilidad (PUR-066).** HUD de 75 a 150 %, inicial del Runner para daltónicos, parpadeo, subtítulos de avisos y remapeo de teclado y mando. Detalle en [05 §5](05_HUD_Y_UI.md#5-accesibilidad-desde-m6).
- **Idioma.** Español de base e inglés, en `game/locale/purga.csv`.
- **Benchmark (PUR-074).** `godot --path game res://tools/bench_domain01.tscn` mide 60 s con 8 Runners, imprime el informe y lo guarda en `user://bench_domain01.json`.
- **Roadmap.** Marcados los criterios de M0–M4, M6 y la ficha del Dominio 1 que tienen prueba o archivo que los respalda, con la referencia al lado. Donde el diseño cambió después (láser, integridad, barrera que ya no mata) lo dice la nota. Lo que pide una persona, un mando o una GPU sigue sin marcar.
- **Documentos corregidos según el JSON:** 03 tenía la integridad y el TTK de antes del 2026-12-17, y el README, el misil a 40 PI (son 100).

**Decisiones que Karma puede revertir:**
- Reiniciar o salir con la ronda ya perdida también cobra el crédito; reiniciar antes de perderla es gratis. Está en `round/match_flow.gd`.
- El Game Over devuelve los 3 créditos y borra las rondas superadas del Dominio. Quien cierra el juego en el Game Over vuelve igual, con 3.
- Modo daltónico con **letras en vez de patrones**, y flotando sobre el rival en vez de en el contorno. Por eso PUR-066 sigue sin marcar.
- Una tecla ocupada se intercambia en vez de rechazarse.
- El idioma arranca siempre en español, sin mirar el del sistema.
- El benchmark está en `game/tools/`, no en `game/tests/` como decía 07.

**Verificado:** `scripts/check_project.py` → 64 scripts, 548 pruebas, 13 219 aserciones, paquete aislado arranca; `check_gdscript.py` y `validate_data.py` limpios. Miré capturas de menús, contraseña, Game Over, HUD al 75, 100 y 150 %, controles y todo en inglés. El sonido de la espera se grabó con audio real: −32 dB de media y picos de −10,8 dB, donde antes había silencio (−91 dB).

**Pendiente o sin verificar:**
- **Correr el benchmark en una GPU integrada.** Aquí se dibuja por software y no da veredicto. Una corrida de 20 s (ronda 3) sí mostró **527 llamadas de dibujo en el pico, con un presupuesto de 300**, y 77 998 triángulos de 80 000. No se optimizó: depende de cómo queden los mapas y el arte.
- Oír la espera a ×4: está medida, no escuchada por una persona.
- Mando físico, también en el remapeo y las casillas de contraseña.
- Que alguien revise el inglés. Los bancos de práctica están solo en español.
- La contraseña del Dominio 2 se reconoce, pero ese Dominio no existe.
- Siguen en pie los pendientes de juego de la entrada anterior.

## 2026-12-24 · Claude: bots que no llegan a la Purga sin cuota, armas nuevas equilibradas, contraseña y sonido a ×4

**Rama:** `claude/dazzling-gates-75mvlu`, sobre `main` (`9cc7167`). El PR #18 (los 44 commits de la tanda anterior) se fusionó con el CI en verde, sin nada que arreglar. Fusionada en `main` por el PR #19 (`35d23ff`). Desde esta entrada el repo lo lleva una sola cuenta.

**Pedido de Karma:** equilibrar embestida, látigo iónico y drenador y que los bots los aprovechen; contraseña al terminar el Dominio; sonido de la espera a ×4.

**Qué hay ahora:**
- **Purga sin cuota.** De 1,77 ± 0,21 a 0,69 ± 0,13 purgados por ronda (48 rondas por lado, ocho semillas; la meta era 0,9 o menos). Suben también los bots con cuota (2,21 → 2,98) y las bajas por bot (1,62 → 1,91). Tabla por variante y lo que no se sabe, en [06](06_IA.md#purga-sin-cuota-2026-12-24). Son cuatro cambios juntos:
  - Los bots usan el misil antes que la embestida y el drenador, y el drenador solo hasta 25 m (`BotArsenal.ORDER`, `DRAINER_RANGE_FRAC`).
  - Embestida 60 → 80 PI y empuje 14 → 9 m/s (el rival queda a 9,6 m, antes 23,5); látigo 20 → 30 PI; drenador 6 → 10 PI/s.
  - Salas con 15 misiles, 12 ondas y 6 armas nuevas (antes 12, 12 y 9); dos de cada nueva, las tres desde la ronda 1.
  - **Apuro final:** sin cuota y con menos de 90 s, el bot no se cura ni completa armas (`BotBrain._in_hurry`).
- **Contraseña (PUR-064, parte de PUR-065).** El resumen del Dominio da la clave del siguiente («RYX-MRF» para el Dominio 2 con 3 créditos). `round/domain_password.gd` codifica Dominio y créditos y rechaza cualquier clave con un signo mal copiado. No hay dónde ingresarla: falta el Dominio 2 y el guardado. Lleva los créditos iniciales, porque fallar una ronda todavía no los gasta.
- **Sonido a ×4.** Los reproductores se liberaban contando tiempo de juego y a ×4 cada sonido se cortaba a la cuarta parte: corregido. Además suenan 8 dB más bajo y el mismo no se repite antes de 0,3 s. Avisos e interfaz no cambian (`AudioDirector.FAST_*`). **Corrección:** aun así la espera quedó muda, porque la cámara miraba desde más de 500 m y los sonidos se cortan a 85–200 m; se arregló en la entrada de arriba.

**Decisiones que Karma puede revertir:**
- El apuro final no estaba en el pedido; se añadió porque los tres primeros cambios no llegaban a la meta. `ai.states.hurry_s` en 0 lo apaga.
- El reparto de armas está en `PenalAltiplanoGreybox.reserve_weapon`; los números, en `data/balance.json`.

**Medido y descartado:** 18 misiles, 9 ondas y 6 nuevas: igual que 15/12/6 dentro del ruido y con menos ondas.

**Verificado:** `scripts/check_project.py` → 58 scripts, 505 pruebas, 11 432 aserciones, paquete aislado arranca; `check_gdscript.py` y `validate_data.py` limpios. La base medida reproduce la tabla «final» de la entrada anterior. La rama da la misma línea `SIM` que la variante medida (semillas 1 y 5, primera ronda). Miré la captura del resumen del Dominio con la contraseña a 1280×720. 0 errores en los registros de las simulaciones.

**Pendiente o sin verificar:**
- Jugar con las tres armas y oír el sonido a ×4: nadie lo ha hecho. Los −8 dB y los 0,3 s son una primera elección.
- Por qué las armas nuevas suben los purgados: no es solo la falta de misiles. Tampoco está separado cuánto aporta cada uno de los cuatro cambios.
- Los bots pasan algo más de tiempo sin secundarias (22,0 → 26,7 %): en el apuro final gastan y no reponen.
- El látigo sigue siendo la que menos se dispara (3,7 por ronda; hay dos en el mapa).
- Tácticas `ram` y `whip_combo` de los perfiles 4 y 5: sin hacer; el Dominio 1 solo usa los perfiles 1 y 2.
- Siguen en pie los pendientes de la entrada anterior sobre las armas del hub, el mando físico, 1920×1080, ×4 en un equipo real y los miradores.

## 2026-12-23 · Claude (segunda tanda): tres armas nuevas, HUD del jugador, opciones, pausa y fin de ronda, armas al aparecer y bots que pisan las placas

**Rama:** `claude/great-newton-8awe68`, sobre `main` (`35b1cf4`). Sin PR abierto: a la pregunta de si abría uno, Karma eligió «Seguir mejorando». Seis frentes en paralelo (subagentes, cada uno en su worktree), integrados por cherry-pick según terminaban; lo demás lo hice sobre la rama.

**Estado de los seis frentes:** todos integrados. Pausa, fin de ronda y fin de Dominio; bots y placas de antigravedad; armas del hito M4 (Embestida, Látigo iónico y Drenador); HUD del jugador; pantalla de opciones; y armas sobre los puntos de aparición del hub. Encima van cuatro cosas mías: marcas de estado sobre el Runner, espera acelerada, lado de duelo estable y la regla de duelo por pareja.

**Decisiones que Karma puede revertir:**
- Embestida, drenador y látigo se recogen ya en el Dominio 1 (`unlock_domain` 3, 4 y 6 → 1), igual que se hizo con la onda, porque es el único Dominio que existe. Para devolverlas a su Dominio basta el campo en `data/balance.json`: `reserve_weapon` lo respeta y esas reservas vuelven a dar misil.
- Hay un arma sobre cada punto de aparición del hub, dentro de la zona segura: quien aparece sale armado, y quien vuelve al hub puede rearmarse a salvo. Para quitarlas basta dejar de añadirlas en `PenalAltiplanoGreybox._build_reserves` (las que da `spawn_weapons()`).
- La espera acelerada arranca sola a ×4 (`round.spectate_time_scale`).
- Opciones: los tres volúmenes empiezan en 100 %, mover un volumen suena un pitido de muestra y la ayuda tras tres muertes se puede apagar también a mitad de partida.
- El HUD muestra la integridad y la barrera en puntos (230 / 230), no en porcentaje.

**Pedido de Karma:** «Seguir mejorando», sin alcance. Los frentes los elegí yo del roadmap y de los pendientes de la entrada anterior.

**Qué hay ahora:**
- **Pausa, fin de ronda y fin de Dominio (PUR-064).** `round/match_flow.gd` (nuevo) recibe las órdenes de los menús (`restart_round`, `advance`, `quit_to_menu`) y pide cada ronda al nivel con `round_requested`; la UI no toca la ronda. `ui/menus/match_results_screen.gd` (nuevo) dibuja el fin de ronda y el resumen del Dominio. La pausa gana «Reiniciar ronda».
  - Las pantallas solo salen en partidas lanzadas desde el menú. `--round=N`, F7/F8, las vistas de revisión y `--bots-sim` siguen como estaban.
  - Una ronda fallida ofrece «Reintentar ronda», no la siguiente (GDD §3.2). Sin créditos todavía, los reintentos no tienen límite.
  - Solo las rondas superadas suman al total del Dominio.
  - `RoundManager.DOMAINS` y `RoundManager.ROUNDS_PER_DOMAIN` sustituyen al 8 y al 3 que estaban como literales.
- **HUD del jugador (PUR-060).** Las partidas del menú ya no llevan la etiqueta de depuración: `ui/hud/player_hud.gd` (nuevo) pone arriba al centro el panel de la ronda (reloj, bajas frente a cuota, vidas, puntos y una línea de estado: cuántas bajas faltan, portal abierto, reaparición, sin vidas) y abajo a la izquierda las tres secundarias y las barras de integridad y barrera. Detalle y medidas en [05](05_HUD_Y_UI.md#estado-de-la-implementación-pur-060-2026-12-23).
  - Lo vital y las armas solo salen con la cámara del jugador. El panel de la ronda sigue a la vista mientras la ronda corre aunque la cámara sea otra: quien ya escapó o se quedó sin vidas mira la vista general y necesita el reloj. Entonces dice «ESCAPASTE POR EL PORTAL» y deja de nombrar el área.
  - Los umbrales de color de la integridad están en `hud.integrity_ok_fraction` y `hud.integrity_critical_fraction`.
- **Opciones (PUR-063).** `ui/menus/options_screen.gd` (nuevo) se abre desde el menú principal y desde la pausa: volumen general, de efectos y de música, pantalla completa y la ayuda tras tres muertes. `autoload/user_settings.gd` (nuevo, autoload `UserSettings`) las guarda en `user://settings.json` y las aplica al arrancar; `BotDirector` lee de ahí la ayuda. El fondo es opaco también sobre la pausa.
- **Armas al aparecer.** Ocho pickups `A0-M1…M8`, uno sobre cada punto de aparición del hub (cuatro misiles, dos ondas y dos defensas, grupo `spawn_weapons`). Los bots no vuelven de las salas por ellos (`BotScout.candidates`) y la métrica de armas libres sigue contando solo las salas. `respawn.keep_secondaries` (nueva, en `false`) deja conservar las secundarias al reaparecer a mitad de ronda; se midió y no se activó.
- **Espera acelerada.** Cuando el jugador ya no puede hacer nada en la ronda (escapó, se quedó sin vidas o lo alcanzó la Purga), la ronda sigue para los bots y antes había que mirarla entera a velocidad normal. Ahora corre a ×4 (`round.spectate_time_scale`) con un aviso abajo, y Espacio alterna con la velocidad normal. `round/round_fast_forward.gd` (nuevo) sube `Engine.time_scale` y, en la misma proporción, los pasos de física por segundo: cada paso sigue simulando 1/60 s, así que la ronda acelerada se juega igual que la normal. Solo en partidas lanzadas desde el menú; vuelve a ×1 al cerrarse la ronda y al salir del nivel.
- **Bots y antigravedad (PUR-038).** `ai/bot_plates.gd` (nuevo) y `BotBrain._seek_plate`: un bot se desvía a una placa si la pelea a la que va cae en esa sección, la placa está lista, nadie más va a por ella y le queda de camino. Números en `ai.antigrav`. `--bots-sim` cuenta `metrics.plates_on_purpose` y `metrics.plates_passing`. Criterio completo en [06](06_IA.md#placas-de-antigravedad-2026-12-23).
- **Embestida, látigo iónico y drenador (PUR-045, 046 y 047).** Las tres se recogen, se disparan con la secundaria, puntúan y cuentan para la cuota. Reglas en [02](02_COMBATE_Y_BALANCE.md), con los números de diseño sin tocar.
  - `components/runner_status.gd` (nuevo, nodo `RunnerStatus` del Runner) lleva los estados pasajeros: impulso de embestida, lentitud por fallarla, aturdimiento con su inmunidad, drenaje y bloqueo de barrera.
  - De las 33 armas de ataque del Dominio, 12 son misiles, 12 ondas y 9 las nuevas (3 de cada una). La sala 1 tiene una de cada; las otras, dos de las tres.
  - Los bots las usan: `ai/bot_arsenal.gd` (nuevo, `BotArsenal`) elige cuál conviene y cuándo dispararla. Lo saqué de `BotBrain`, que pasaba de las 1000 líneas que admite el lint. Orden y condiciones en [06 §6](06_IA.md#6-estado-de-implementación-dominio-1), punto «Armas».
  - `--weapons-preview` (campo de armas) muestra ahora siete demostraciones: a las cuatro que había se suman embestida, látigo y drenador, y `test_weapons_preview` comprueba el resultado de cada una.
  - El HUD dice «látigo iónico», como los documentos de diseño (antes «látigo de iones»).
  - El estado se ve desde fuera mientras dura: tres chispas azules que giran sobre el Runner aturdido y un aro verde que se cierra sobre el drenado (`entities/fx/status_mark.gd`, que `RunnerStatus` pone y quita). Antes solo había un destello de 0,35 s al empezar.
- **Simulación repetible.** Al flanquear y al pelear pegado, el bot abría hacia un lado según la paridad de `get_instance_id()`, que cambia con cualquier objeto que el motor cree antes: el refactor de `BotArsenal`, sin tocar la conducta, daba otra simulación con la misma semilla. Ahora el director reparte el lado por orden de bot (`BotBrain.duel_side`), y contra otro bot se usa el producto de los dos lados (`_side_against`): con lados opuestos dos bots que se apuntaban se iban juntos contra la pared. Medido en [06](06_IA.md#duelo-pegado-hacia-qué-lado-abre-cada-bot-2026-12-23). **Consecuencia:** las simulaciones de antes de este cambio no se pueden comparar línea a línea con las de después, solo en agregado.
- **Plano.** `tools/domain_plan.gd` dibuja las 18 torres de fusión con un aro del radio real de la explosión (8 m), y la leyenda explica el color de pasarelas, miradores y muros. La leyenda de armas nombra las cinco.

**Medición conjunta** (`--bots-sim=6`, cuatro semillas por seis rondas en cada columna; media ± error estándar de 24 rondas; 0 errores en los registros). «Antes» es el árbol de la entrada anterior; «tanda» lleva todo lo de esta entrada menos las armas del hub; «final» es la rama como queda.

| | `main` | Antes | Tanda | Final |
|---|---|---|---|---|
| Bajas por bot | 1,93 ± 0,08 | 1,85 ± 0,07 | 1,67 ± 0,09 | 1,74 ± 0,09 |
| Bots con cuota por ronda | 3,00 ± 0,23 | 2,67 ± 0,25 | 2,29 ± 0,32 | 2,42 ± 0,31 |
| Purgados por ronda | 0,54 ± 0,13 | 0,79 ± 0,15 | 1,71 ± 0,28 | 1,58 ± 0,30 |
| Segundos vivo por bot | 218 ± 5 | 204 ± 5 | 240 ± 6 | 234 ± 8 |
| Tiempo sin secundarias | 44,7 ± 1,2 % | 39,6 ± 0,8 % | 34,3 ± 1,3 % | 23,1 ± 1,0 % |
| Segundos hasta la primera arma de cada vida | — | 16,3 ± 0,4 | 16,6 ± 0,4 | 0,4 ± 0,1 |
| Tiempo parado | 5,8 ± 0,2 % | 5,1 ± 0,2 % | 6,2 ± 0,4 % | 6,2 ± 0,2 % |
| Tiempo amontonados | 22,8 ± 0,9 % | 17,4 ± 0,5 % | 21,6 ± 1,1 % | 23,0 ± 1,2 % |
| Choques entre Runners por bot y minuto | 2,36 ± 0,26 | 2,43 ± 0,24 | 2,58 ± 0,19 | 3,01 ± 0,32 |
| Daño de armas por ronda (PI) | 4 770 ± 123 | 4 826 ± 132 | 4 750 ± 134 | 4 869 ± 169 |
| Misil y onda, parte del daño | 65 % | 68 % | 48 % | 51 % |
| Embestida, drenador y látigo, parte del daño | — | — | 12 % | 13 % |

Cómo leerla:
- **Mejoró el armado.** Con las armas del hub los bots pasan sin secundarias el 23 % del tiempo (34 % sin ellas, 40 % antes de la tanda) y tienen arma a los 0,4 s de aparecer en vez de a los 16.
- **No se matan más; si acaso, algo menos.** Frente a `main`, las bajas por bot quedan en −0,18 ± 0,12 y los bots con cuota en −0,58 ± 0,38: ninguna de las dos diferencias llega a dos errores estándar. Lo que sí se ve es que más bots llegan vivos y sin cuota al final: 1,58 purgados por ronda frente a 0,54 (+1,04 ± 0,33). El daño total de armas es el mismo.
- **Causa probable, sin aislar:** hay 12 misiles en vez de 21 y las armas nuevas hacen menos daño por disparo. En el árbol final: onda 58, misil 47, embestida 40, látigo 18 y drenador 10 PI por disparo (el drenador puede dar 30).
- **Parado y amontonados** quedan por encima de «antes» (5,1 → 6,2 % y 17,4 → 23,0 %) y al nivel de `main`. Los aturdimientos del látigo cuentan como tiempo parado: unos 7 por ronda de 1,5 s dan para 0,7 puntos, estimado, sin separarlo en la métrica.
- La regla de duelo por pareja bajó los choques entre Runners de 4,49 a 2,58 por bot y minuto sobre el mismo árbol (tabla en [06](06_IA.md#duelo-pegado-hacia-qué-lado-abre-cada-bot-2026-12-23)).

**Placas, antes y después** (lo midió el subagente en su árbol: `--bots-sim=3`, tres rondas por semilla; «antes» lleva el contador de placas pero no el desvío):

| | Placas a propósito | Placas de paso | Bajas por ronda | Bots con cuota por ronda |
|---|---|---|---|---|
| Semillas 1 y 2, antes | 0 | 3,2 | 12,7 | 2,5 |
| Semillas 1 y 2, después | 1,3 | 2,3 | 12,8 | 2,8 |
| Semillas 3 y 4, antes (`n_s3`, `n_s4`) | — | — | 13,7 | 2,7 |
| Semillas 3 y 4, después | 1,2 | 2,0 | 12,2 | 2,8 |

Son seis rondas por celda. La bajada de bajas con las semillas 3 y 4 (82 → 73) puede ser ruido o no; con las semillas 1 y 2 no hay (76 → 77).

**Armas nuevas en simulación** (árbol integrado, semilla 1, tres rondas; una sola semilla, sirve para ver que se usan, no para comparar):

| | Disparos | Runners dañados por disparo | Daño (parte del total) |
|---|---|---|---|
| Onda de choque | 79 | 0,60–0,84 | 4 286 PI (27 %) |
| Misil | 47 | 0,41–0,59 | 2 400 PI (15 %) |
| Embestida | 36 | 0,53–0,73 | 1 435 PI (9 %) |
| Drenador | 31 | 0,13–0,47 | 251 PI (2 %) |
| Látigo iónico | 16 | 0,89–1,00 | 300 PI (2 %) |

El láser hace el 39 %. Las tres rondas dieron 8, 15 y 15 bajas, con 3, 3 y 2 bots con cuota; la referencia de antes de esta tanda (`n_s1`), 10, 12 y 15, con 3, 2 y 2. El misil hace menos daño que antes (2 400 frente a 5 600 PI): hay 12 en vez de 21 y es la última en el orden de preferencia de los bots.

**Medido y descartado (no está en el código):** dentro de una sección encendida, saltar siempre en vez de tirar la agresividad del perfil. Con las semillas 1 y 2 dio 12,0 bajas y 1,8 bots con cuota por ronda.

**Verificado:** `scripts/check_project.py` sobre la rama con los seis frentes integrados → 57 scripts, 497 pruebas, 11 317 aserciones, paquete aislado arranca (la entrada anterior daba 47 y 402). `scripts/check_gdscript.py` y `scripts/validate_data.py` limpios.
- El frente de pausa no altera la simulación: con pausa y placas integradas (semilla 1, tres rondas), las líneas `SIM` y `LINK` son idénticas a las del árbol del subagente de las placas, con 0 errores.
- HUD, opciones, espera acelerada y el ajuste de pruebas tampoco: la rama justo antes de las armas del hub (`53b179d`) da las líneas `SIM` y `LINK` idénticas a las de la medición «tanda» (semilla 1, dos rondas). La diferencia entre «tanda» y «final» es solo de las armas del hub.
- El refactor de `BotArsenal` tampoco: con el lado de duelo estable en los dos árboles, antes y después dan las líneas `SIM` y `LINK` idénticas (semilla 1, tres rondas).
- Por mutación: sin dibujar las torres falla la prueba nueva del plano; sin el desvío en `BotBrain` falla la del cerebro en `test_bot_plates`; sin el reparto del director o sin usar el lado en el duelo falla `test_duel_side_comes_from_bot_order_and_opens_the_close_fight`; sin actualizar las marcas en `tick`, sin quitarlas en `reset` o sin girar las chispas falla `test_status_mark`; `test_round_fast_forward` falla con seis roturas distintas (no acelerar, no subir los pasos de física, no volver a ×1 al salir, ignorar la Purga, no rearmarse por ronda, alternar con el jugador en juego). Las de `test_match_flow` dependen de las clases nuevas. Las mutaciones de `test_ram`, `test_ion_whip` y `test_drainer` las hizo el subagente de armas; no las repetí.
- Espera acelerada en una partida real (no en prueba): tras escapar, el reloj de la ronda bajó 3,93 s en 60 fotogramas a 60 fps fijos, con `time_scale` 4 y 240 pasos de física; Espacio la devolvió a ×1 y 60. Miré las dos capturas: el aviso se lee abajo, centrado.
- **Partida completa del menú, de punta a punta y por guion** (tres rondas reales, sin atajos de cierre: las rondas las terminan los bots): en cada ronda el HUD está a la vista, el jugador sale con su arma, al hacer la cuota el HUD avisa del portal, cruzar el portal lo saca, la espera corre a ×4 con el reloj arriba, sale el fin de ronda con la velocidad de vuelta en ×1, y Enter pasa a la ronda siguiente sin arrastrar el estado de la anterior; tras la tercera sale el resumen del Dominio (27 060 puntos, puesto 1 de 8). 0 fallos en 43 comprobaciones y 0 errores en el registro. El guion queda en `scripts/dev/full_match_check.gd` (unos 15 minutos, necesita pantalla; su cabecera dice cómo lanzarlo); no forma parte de `check_project.py`. Las bajas del jugador las puso el guion (daño directo) y el portal lo cruzó por teletransporte: no prueba la conducción ni el combate a mano.
- El jugador sale armado en una partida real del menú: a los 20 fotogramas de empezar la ronda tiene el misil de su punto, y al reaparecer (muerte a los 15 s de ronda) lo recoge en medio segundo. Con una muerte a los 3 s reapareció sin arma: la del punto tarda 10 s en volver.
- HUD y opciones juntos, mirando las capturas a 1280×720: el reloj de la ronda sigue arriba con la vista general de la espera, Opciones tapa el HUD sobre la pausa y la pausa se lee sobre el HUD atenuado.
- Los ajustes del usuario no se cuelan en las pruebas: con `mercy_assist` apagado en el `user://settings.json` real, `test_bot_mercy` pasa con el gancho de `.gutconfig.json` y falla (5 de 10) sin él; el archivo real queda intacto.
- Por mutación, lo de esta parte: con el panel de la ronda atado a la cámara, visible también en la presentación, contando el escape de cualquier Runner o sin rearmarse por ronda falla `test_player_hud`; con el lado propio en el duelo pegado o en el flanqueo contra otro bot fallan las dos pruebas nuevas de `test_bot_brain`.
- Miré fotogramas del video del campo de armas: la cuña de la embestida, el arco del látigo, las chispas del aturdido y el aro del drenado se ven. El aro es fino (8 cm) y de lejos queda como una línea.

**Pendiente o sin verificar:**
- Las tres armas conservan sus números de diseño: sin rebalanceo y sin jugar por una persona. En el campo de armas la embestida empuja al blanco unos 23 m; puede ser demasiado.
- El drenador de los bots rinde poco: 10 PI por disparo de 30 posibles en la medición final.
- Los bots se matan algo menos que en `main` y más llegan a la Purga sin cuota (tabla de arriba). Sin aislar cuánto es por tener 12 misiles en vez de 21.
- Los bots no usan las tácticas `ram` y `whip_combo` de los perfiles 4 y 5; en el Dominio 1 solo hay perfiles 1 y 2.
- Contraseña al terminar el Dominio (va con PUR-065).
- La espera acelerada no toca el sonido: a ×4 los efectos suenan a su tono pero cuatro veces más seguidos. Sin oír.
- A ×4 la física da 240 pasos por segundo. En una máquina que no llegue, el motor se queda en lo que pueda (tope de 8 pasos por fotograma) y la ronda corre algo menos que ×4; sin medir en un equipo real.
- Las armas del hub dan un arma cada 10 s a quien se quede quieto sobre un punto de aparición, dentro de la zona segura. Sin decidir si se limita.
- Opciones: el pitido de muestra y el volumen real de cada bus, sin oír. La pantalla completa solo se probó con la ventana simulada de las pruebas.
- Mando físico, 1920×1080 y una partida completa jugada a mano: sin probar. La partida por guion de arriba recorre las pantallas, no el manejo.
- Que encender una sección dé ventaja al bot que la enciende: sin demostrar. Los números de `ai.antigrav` son la primera elección razonable, sin barrido.
- Los bots no usan el supersalto para subir a los miradores: la malla de navegación no tiene enlaces de salto.

## 2026-12-23 · Claude: bots que no sueltan el arma, portal 2→1 despejado, vueltas por portal y un frenazo del motor

**Rama:** `claude/great-newton-8awe68`, sobre `main` (`35b1cf4`, PR #17 ya fusionado). Sin PR abierto: Karma no lo ha pedido. Tres frentes en paralelo (armado de los bots, mapa, portales), cada uno en su worktree, integrados por cherry-pick. Después se midió todo junto con cuatro semillas y se quitó lo que no aportaba.

**Pedido de Karma:** «Seguir mejorando», con este alcance: bots que lleguen armados a la pelea, el portal 2→1 de la sala 2 y los rebotes por portal.

**Qué hay ahora:**
- **Bots y armas (PUR-056).** Tres arreglos en `BotBrain._seek_pickup`, `BotBrain._priority_state` y `BotScout.restore`:
  - Un bot tocado sin orbe a su alcance soltaba el arma que perseguía cada vez que volvía a buscar orbe. Cortaba la búsqueda antes de 1 s 6,5 veces por bot y minuto; ahora 1,8.
  - Si el pickup que perseguía ya no está, elige el siguiente en el acto en vez de esperar `rethink_s`.
  - La retirada dura un orbe. Con lo anterior encadenaban orbes por todo el mapa (RETIRADA 16 % del tiempo en la ronda 2 frente a 11 %).
- **Métricas nuevas de `--bots-sim`** (`ai/bot_sim_metrics.gd`): tiempo sin arma de ataque, con qué empieza cada pelea, primera arma de cada vida, puntos de arma disponibles y aciertos por secundaria. Están en la tabla de §6 de [06](06_IA.md).
- **Portal 2→1 de la sala 2 (PUR-037).** M8 y H2 estaban a 7 m y 13 m de la boca; pasan a 26 m y 19 m. Regla nueva con prueba: ningún pickup ni placa a menos de `link_portals.pickup_clear_m` (17,5 m) de una boca.
- **Vigilancia de bocas.** `BotBrain._avoid_mouths` y `DomainNavigation.mouth_ahead`: un bot que duela, esquiva o se desatasca ya no pisa una boca en la que su ruta no acaba.
- **Salto por portal.** `BotBrain._on_teleported` ya no reconsidera en el acto la pelea ni el pickup al salir de la boca (se había añadido con la vigilancia): recién salido, volver por el mismo portal es el camino corto a casi todo. De ahí salía el bot que cruzó cuatro veces en 7 s.
- **Motor.** `RunnerMotor.ground_normal`: Godot puede dar suelo sin normal durante un fotograma (pasó una vez en unas 430 rondas simuladas, en una rampa a 24 m/s) y el Runner se quedaba sin velocidad horizontal ese fotograma. Ahora usa la vertical, como en el aire.
- **Plano.** `docs/dominios/img/01_penal_altiplano_enlaces.svg` dibuja ahora armas, defensas y orbes de salud. Las torres siguen sin dibujarse.

**Medido y descartado (no está en el código):**
- Memoria de salto: vetar 12 s o encarecer 120 m el enlace recién usado. El veto quita también las vueltas con propósito (cruzar a curarse y volver); el recargo no cambia nada.
- Recordar las peleas ya revisadas para no cambiar de sala por una que solo se enfría (`0794630`, retirado en el commit siguiente): con la reconsideración quitada no cambia nada medible. Aplicado también dentro de la sala costaba bajas y cuota en la ronda 3.
- Tratar como desarmado al bot que solo lleva defensas y contarle las defensas 40 m más lejos. Sobre los tres arreglos no mejora ninguna medida.
- Llenar los huecos antes de pelear: baja «sin secundarias» a 31,5 % en la ronda 3 y cuesta bajas y cuota.
- Un misil y una onda en la entrada de cada sala: se las llevan los que ya están dentro.

**Verificado:** `scripts/check_project.py` → 47 scripts, 402 pruebas, 9 325 aserciones, paquete aislado arranca; `scripts/check_gdscript.py` y `scripts/validate_data.py` limpios. `main` daba 45 scripts y 382 pruebas. Las dos pruebas nuevas de esta tanda (`ground_normal` y el salto por portal) fallan si se deshace su arreglo. El código confirmado difiere de la variante medida solo en comentarios (`diff`).

**Bots, antes y después** (`--bots-sim=6 --bots-sim-quit --bots-seed=S --link-portals-log`, semillas 1 a 4, ocho rondas por celda; «`main`» es lo fusionado en el PR #17, «sin arreglos» es esta rama con el mapa y la vigilancia pero sin los tres arreglos, «tres arreglos» los suma y «final» quita además la reconsideración al salir de un portal):

| Ronda 3 | `main` | Sin arreglos | Tres arreglos | Final |
|---|---|---|---|---|
| Bajas por bot | 2,34 | 2,16 | 2,21 | 2,18 |
| Bots con cuota (de 7) | 2,00 | 1,50 | 1,62 | 1,38 |
| Sin arma de ataque | — | 62,4 % | 54,8 % | 53,9 % |
| Armas de ataque al empezar la pelea | — | 0,86 | 1,06 | 0,97 |
| Armas recogidas por bot | 13,0 | 13,6 | 16,8 | 14,9 |
| Misiles y ondas disparados por bot | 9,2 | 9,0 | 11,3 | 9,9 |
| Sin secundarias | 47,1 % | 41,2 % | 40,1 % | 40,2 % |
| En COMBATIR | 31,1 % | 30,3 % | 26,6 % | 27,0 % |
| Con rival a la vista | 31,0 % | 30,0 % | 26,4 % | 27,5 % |

Las tres rondas y el resto de métricas, en [06 · Llegar armados](06_IA.md#llegar-armados-2026-12-22-y-23). Rondas 1 y 2, de `main` a final: bajas por bot 1,52 → 1,50 y 1,93 → 1,86; bots con cuota 4,12 → 4,00 y 2,88 → 2,62. El error típico de cada media es de 0,04–0,14 bajas por bot y 0,2–0,3 bots con cuota. En la ronda 3 el árbol final queda por debajo de `main` en bajas por bot (2,18 frente a 2,34) y en bots con cuota (1,38 frente a 2,00), a 1,5–1,7 veces el error típico: ver «Pendiente técnico».

**Portales** (mismas 24 rondas): 115 saltos y 7 vueltas por el mismo enlace en menos de 10 s, sin cadenas de tres o más cruces seguidos del mismo bot (`main`: 130 y 17, con una cadena de 4 y otra de 3; con la reconsideración al salir del portal: 172 y 14, con una de 4 y dos de 3). Con la sonda, de las 7: en una el bot cruza a curarse con un orbe y vuelve, en otra recoge un arma al otro lado y en 5 no hace nada allí (vuelve a los 2,7–4,6 s): cambia de pelea nada más cruzar, porque la que perseguía dejó de contar o suena otra en la sala que dejó. Saltos no pedidos por la ruta: 2 de 80 con la vigilancia de bocas (antes, 14 de 68).

**Decisiones pendientes de Karma:**
- **Armarse o pelear.** Los bots llegan con más armas de ataque y disparan un 10–30 % más de misiles y ondas que sin los arreglos, con las mismas bajas, pero pasan 3–6 puntos menos de su tiempo en COMBATIR: ese tiempo lo gastan yendo por armas. Si se prefiere más pelea, el alcance con un rival a la vista está en `ai.pickups.combat_topup_route_m` (25 m) y `combat_unarmed_route_m` (60 m).
- **«Sin secundarias» sigue en 40 %** (se buscaba 30 %). Lo que queda es el viaje de cada vida: 16–17 s hasta la primera arma de una vida de unos 85 s. Tres palancas de diseño, ninguna medida: conservar secundarias al reaparecer (`respawn.keep_secondaries`), armas en el hub o reaparición de armas más corta (`inventory.weapon_pickup_respawn_s`, hoy 10 s).
- **Pickups movidos, no el portal.** M8 y H2 de la sala 2 cambiaron de sitio; el portal 2→1 sigue donde estaba. `pickup_clear_m` es 17,5 m y el pickup más cercano a una boca queda a 17,7 m (M9).
- Siguen abiertas del relevo anterior: `max_bots_per_room` 4 y `max_bots_per_target` 3; portales apagados durante la Purga; antigravedad 15 s activa y 20 s de enfriamiento; spawns del hub a 9,5 m del centro.

**Pendiente técnico:**
- Nadie ha jugado esto con mando ni lo ha oído con altavoces: solo pruebas, simulaciones y capturas.
- Bots y portales: quedan 5 vueltas sin provecho en 24 rondas, todas por un cambio de pelea nada más cruzar. Perilla sin medir: `ai.heat.sticky_mult` (1,5), que toca como mucho a una de las cinco.
- Bajas frente a `main`: mover M8 y H2 baja por sí solo las bajas con autor bot un 11 % (10,6 · 13,5 · 16,4 → 9,4 · 12,2 · 14,5 por ronda; medido con `main` más solo ese cambio, cuatro semillas). Con los arreglos de los bots el árbol final queda un 4 % por debajo de `main` (10,5 · 13,0 · 15,2), a 1,7 veces el error típico. No son la causa ni la vigilancia de bocas ni la reconsideración al salir del portal, que se midieron aparte. No se ha buscado por qué pesa tanto el sitio de esos dos pickups, ni se ha medido la alternativa de dejarlos donde estaban y mover la boca del portal.
- Los bots no pulsan a propósito las placas de antigravedad.
- Choques entre Runners por bot y minuto, rondas 1 a 3: 2,7 · 2,2 · 2,2 en `main` y 2,7 · 2,6 · 2,0 ahora, con un error típico de 0,2–0,6. La subida de la ronda 1 que se anotó en el relevo anterior (3,4) salía de cuatro rondas; con ocho no se distingue un cambio.

## 2026-12-22 · Claude: embudo en la ronda 3, bots que van a la pelea, portales de enlace y antigravedad

**Rama:** `claude/great-newton-8awe68`, sobre `main` (`16b1e4a`, PR #16 ya fusionado). Sin PR abierto: Karma no lo ha pedido. Tres frentes en paralelo (IA, portales, antigravedad), cada uno en su worktree, integrados por cherry-pick; después, arreglos de integración.

**Decisión de Karma:** la ronda 3 se queda como embudo (cuota 4, 3 vidas, sin tocar) y lo que cambia es la IA y el mapa: «que los bots capturen armas, vayan donde hay pelea» e «interconectar más cada área, con portales, botones de secciones antigravedad».

**Qué hay ahora:**
- **Bots (PUR-056).** Eligen los pickups por longitud de ruta y se los disputan (`ai/bot_scout.gd`, bloque `ai.pickups`). Sin blanco, van al foco de pelea con más calor por metro de ruta (`ai/combat_heat.gd`, bloque `ai.heat`); sin ruido, a la sala con más rivales. `ai.states.max_bots_per_room` pasa de 3 a 4 y cambia de sentido (tope de bots que acuden a una sala); `max_bots_per_target` de 2 a 3 (contra el jugador sigue en 2). `--bots-seed=S` hace repetible la simulación.
- **Portales de enlace (PUR-037).** Anillo 1↔2↔3↔4↔1, dos aros al fondo de cada sala (`entities/portal/link_portal.gd`, `levels/domain_01/domain_link_portals.gd`, bloque `link_portals`). Un enlace solo está encendido con sus dos salas abiertas (R1: 1↔2; R2: + 2↔3; R3: los cuatro) y todos se apagan en la Purga. Colores: cian, magenta, verde lima y blanco. Corte de cámara, sonido y rombo en el radar.
- **Secciones antigravedad (PUR-038).** Dos por sala, cada una con su placa: al pisarla, 15 s con la gravedad al 15 % hasta +6 m, y 20 s de enfriamiento (`entities/zones/antigrav_zone.gd`, `zone_button.gd`, `levels/domain_01/domain_antigrav.gd`, bloque `antigrav`). Un salto desde la placa llega a los miradores.
- **Plano de enlaces.** `godot --headless --path game --scene res://tools/domain_plan.tscn` dibuja `docs/dominios/img/01_penal_altiplano_enlaces.svg` con los datos del nivel; `test_domain_plan.gd` mide la planta contra el nivel y falla si el archivo queda desfasado.
- **Vistas de revisión nuevas:** `--antigrav-preview`, `--link-preview=S,D[,R]` (R = ronda; `4,1,3` muestra un enlace que se enciende en la tercera) y `--link-portals-log` (cada salto con su segundo). El CI graba las dos primeras.
- **Arreglos:**
  - Cámara: al aparecer en el hub el Runner tapaba la pantalla. Los spawns pasan a 9,5 m del centro y la cámara sube sobre obstáculos bajos (`camera.blocked_lift_m`).
  - Bots y portales: la ruta contaba un salto como los 336 m de recta entre las dos bocas; ahora cuenta su coste (`DomainNavigation.route_length`).
  - Bots y portales: cruzaban sin querer y volvían. La malla de navegación deja fuera las bocas (`DomainNavigation._block_link_mouths`).
  - Plano: salía con las salas de 36 m encima del hub (se dibujaba con un greybox sin preparar) y la prueba de desfase no lo veía.
  - Audio: el apagado espera pasadas reales del mezclador (bajo carga quedaban instancias sin liberar).

**Verificado:** `scripts/check_project.py` → 45 scripts, 382 pruebas, 8 874 aserciones, paquete aislado arranca; `scripts/check_gdscript.py` limpio. `main` daba 40 scripts y 322 pruebas.

**Bots, antes y después** (`--bots-sim=6 --bots-sim-quit --bots-seed=S`, semillas 1 y 2, cuatro rondas por celda; «todo» incluye portales y antigravedad):

| Ronda 3 | Antes | Solo IA | Todo |
|---|---|---|---|
| Bajas por bot | 1,32 | 2,07 | 2,46 |
| Bots con cuota (de 7) | 0,25 | 1,00 | 2,00 |
| Con rival a la vista | 21,9 % | 28,6 % | 30,9 % |
| Solo en la sala | 19,3 % | 7,9 % | 2,9 % |
| Sin secundarias | 23,5 % | 46,5 % | 48,7 % |

Las tres rondas y el resto de métricas, en [06 · Armas y peleas](06_IA.md#armas-y-peleas-2026-12-22). En la ronda 2: 1,50 → 2,04 bajas por bot y 1,50 → 3,00 bots con cuota. Portales: 68 saltos en doce rondas, tres de cada cuatro por 1↔2.

**Decisiones pendientes de Karma:**
- Bots: `max_bots_per_room` 4 y `max_bots_per_target` 3; saben dónde hay pelea en todo el Dominio, no solo en su sala.
- Bots: no van más armados (recogen lo mismo y gastan antes). Para que lleguen armados haría falta más armas junto a entradas y portales o reaparición más corta: es mapa o balance, no IA.
- Portales: apagados durante la Purga; la sala 3 los tiene asimétricos (por tráfico de las demos); en juego libre están todos encendidos; el enlace 4↔1 es blanco.
- Portal 2→1 de la sala 2: quedó entre el arma M8 (7 m) y el orbe H2 (13 m). Los bots ya lo rodean; un jugador que vaya por ellos puede saltar sin querer.
- Antigravedad: 15 s activa y 20 s de enfriamiento; solo la pulsan Runners vivos.
- Spawns del hub a 9,5 m del centro.

**Pendiente técnico:**
- Nadie ha jugado esto con mando ni lo ha oído con altavoces: solo pruebas, simulaciones y capturas.
- Bots y portales: quedan 12 vueltas por el mismo enlace en menos de 10 s en una hora de partida (antes, 15 en media hora). Un bot no recuerda que acaba de saltar y cada segundo vuelve a elegir arma y pelea.
- Ronda 1: los choques entre Runners suben de 2,2 a 3,4 por bot y minuto con todo junto.
- Los bots no buscan las placas de antigravedad: las pisan si les quedan de paso.
- Misiles ya en vuelo hacia un Runner que salta por un portal: sin probar (quien salta sí suelta su propia fijación).
- Cámara lejana (7 m) en el spawn del hub: sin revisar.
- `max_bots_per_target` no se midió por separado del cupo por sala.

## 2026-12-22 · Claude: jugar contra los bots (menú, HUD, radar, ayuda, audio y siluetas)

**Rama:** `claude/great-newton-8awe68`, construida sobre PR #15 (`37ddd51`, los siete bots). Seis frentes en paralelo, cada uno en su worktree, integrados por cherry-pick sin conflictos.

**Qué hay ahora:**
- **Menú (PUR-063, parcial).** F5 abre `res://ui/menus/main_menu.tscn`: «Jugar · Dominio 1», «Práctica de conducción», «Práctica de armas» y «Salir». Jugar lleva a la selección de Runner (silueta 3D girando, significado, barras de stats); aceptar deja el encargo en `MatchSetup` (`game/core/match_setup.gd`, sin autoload) y `penal_altiplano_sandbox.gd` lo consume en `_start_from_match_setup()`: Runner elegido, 7 bots que no lo repiten y ronda 1. Esc / Start pausa en el Dominio 1 y en las prácticas (`PauseMenu`: «Continuar», «Salir al menú»). Sin encargo, la escena del Dominio se comporta como antes.
- **HUD de partida (PUR-061, parcial).** `MatchHud` compone `MatchBoard` (Runner, bajas/cuota, vidas, estado; fila del jugador resaltada), `KillFeed` (5 líneas, 6 s) y `CenterMessages` (intro de ronda, ¡VAMOS!, recogidas, TE TIENEN FIJADO, CUOTA CUMPLIDA, PURGA, remate). Solo escuchan `EventBus`; también se ven en `--bots-preview`.
- **Radar (PUR-062).** `ui/hud/radar.gd`, abajo a la derecha: rota con el jugador, alcance `hud.radar_range_m` (150 m, bloque nuevo `hud` en balance y esquema), rivales en su color con triángulo de borde, pickups, portal cuando está abierto para el jugador y frente de la Purga. Tab lo amplía.
- **Ayuda al jugador (PUR-054).** Tras `ai.mercy_assist_deaths_without_kill` muertes seguidas del jugador humano sin baja, los bots juegan un nivel por debajo hasta su siguiente baja; los de nivel 1 usan `ai.mercy_assist_profile`. La cuenta no se reinicia entre rondas (con 3 vidas por ronda no llegaría nunca). Se apaga con `BotDirector.mercy_assist_enabled`. Las cuatro reglas de 06 §4 tienen prueba.
- **Audio (PUR-073).** `SfxSynth` sintetiza por código 20 efectos (sin ningún archivo de audio) y el autoload `GameAudio` (`audio/audio_director.gd`) los reproduce escuchando `EventBus` y leyendo el estado público de los Runners. `MusicPlayer` reproduce los OGG/MP3 de `user://music/`. Medido en `--bots-preview`: media −29,8 dB, pico −3,0 dB.
- **Siluetas (03 §2–§3).** `RunnerModel.build(id)` construye por código un modelo distinto para cada Runner (604–1 180 triángulos, contorno de color, cinco anclajes); `Runner.setup()` lo cuelga en `Model/Visual` y `runner.tscn` ya no trae malla. Colisión, láser, sondas y cámara no cambian.
- **Arreglos:** el piloto a pie usa el mismo cilindro de zona franca que los Runners (`SafeZone.protects_point()`); el director de audio apaga sus sonidos al salir (Godot avisaba de instancias sin liberar); el aviso de fijación ya no sale dos veces (se quitó de la etiqueta de estado).

**Verificado:** `scripts/check_project.py` → 40 scripts, 322 pruebas, 5 644 aserciones, paquete aislado arranca; `scripts/check_gdscript.py` limpio. La base (PR #15) daba 29 scripts y 229 pruebas.

**Diagnóstico de la ronda 3 (`--bots-sim=6`, una semilla, solo medición):**

| Ronda | Salas | Cuota | Bajas por bot | Bots con cuota | Rival a la vista | Solo en su sala |
|---|---|---|---|---|---|---|
| 1 | 2 | 2 | 1,36 | 3,5 | 34,7 % | 4,5 % |
| 2 | 3 | 3 | 1,57 | 1,5 | 24,9 % | 11,6 % |
| 3 | 4 | 4 | 1,50 | 1,5 | 15,7 % | 23,2 % |

Los bots hacen unas 1,5 bajas por cabeza en cualquier ronda; lo que sube es la cuota. El techo son las vidas: siete bots con 3 vidas son 21 muertes posibles y la cuota 4 para todos pide 28 bajas, así que como mucho cinco podrían cumplirla. Más tiempo o más daño ayudan poco. `--bots-sim` imprime ahora estas métricas (`ai/bot_sim_metrics.gd`; claves en 06 §6).

**Decisiones pendientes de Karma:**
- Ronda 3: bajar la cuota, subir las vidas o aceptar la cuota 4 como embudo y mejorar la caza hacia donde hay pelea.
- Radar: 05 lo pide cuadrado de 64×64; quedó como casilla cuadrada con dial circular.
- Registro de bajas: 05 lo pone en el centro alto; quedó a la derecha, bajo el marcador.
- Textos «BAJAS» y «REMATE +N» en vez de los literales «KILLS» y «MERCY KILL +500» de 05.
- Valores de `ai.mercy_assist_profile` (reacción 0,80 s, ±24°, esquiva 10 %): propuesta sin probar en partida.

**Pendiente técnico:**
- Nadie ha oído el audio con altavoces ni ha jugado con mando: solo pruebas y mediciones.
- El marcador conoce a un Runner cuando una señal lo nombra; bots añadidos a mitad de ronda aparecen con su primer evento. Hace falta una señal de registro de participante.
- Audio: faltan señales para el despliegue de barrera, la descarga de la onda y el inicio del ascenso (hoy por sondeo o al final), timbres de motor por clase, aviso de integridad baja y volúmenes en opciones.
- Menú: título, opciones (incluido el interruptor de la ayuda), selección de Dominio y bloqueo de Runners por `unlock`.
- Siluetas: textura de 256×256, ruedas que giren y anclajes conectados a armas y cámara; Puma y Kuntur son los más parecidos de perfil a 40 m.
- F4 muestra la dificultad base del bot, no la efectiva.

**Cómo probar:** F5 → Jugar → elegir Runner. Videos: `-- --menu-preview=select`, `-- --menu-preview=play`, `--pause-preview` y `--bots-preview`. Hoja de siluetas: `xvfb-run -a godot --path game --audio-driver Dummy --scene res://tools/runner_contact_sheet.tscn -- --out=/ruta/hoja.png`. Un solo script de GUT: `-gselect=<nombre>` (con `-gdir`, `-gtest` lanza toda la batería).

No hay tareas reservadas.

## 2026-12-17 (cierre, 3) · Claude: bots que usan más armas

Karma eligió que los bots usen más armas en vez de bajar la integridad.

**Cambios:** se desvían por un arma también con slots libres (≤ 25 m; desarmados ≤ 60 m) y lanzan el misil recto a menos de 25 m si el rival está de frente (±6°).

**Medido (`--bots-sim=6`, contra la tanda anterior):**
- bajas: 45 → 61;
- bots con cuota: 5 → 11, y escaparon todos;
- secundarias disparadas: 16–41 → 33–62 por ronda;
- las secundarias ya ponen más daño que el láser.

La cuota 4 de la ronda 3 sigue sin cumplirse; ahí lo que falta es tiempo o encuentros, no daño.

## 2026-12-17 (cierre, 2) · Claude: secundarias más fuertes y de dónde sale el daño

Karma eligió subir el daño de las armas, no bajar la cuota. Misil 70 → 100, onda 80 → 25 → 110 → 35 y torre 70 → 25 → 110 → 40: dos impactos matan a 200 PI.

**Medido (`--bots-sim=6`):** 45 bajas (antes 47, es ruido). Subir el daño no movió el ritmo.
**Por qué (`--bots-sim=3`, nuevo desglose):** por ronda los 8 bots disparan solo 16–41 secundarias (2–5 por bot) y el láser sigue poniendo la mitad del daño (1700–2300 PI). Se reparten 3100–4300 PI por ronda (unas 20 bajas posibles), pero salen 6–12: el daño queda repartido entre muchos y la reparación y los kits lo recuperan.

**Siguiente palanca (pendiente de Karma):** que los bots carguen y usen más secundarias: recoger armas aunque no tengan los slots vacíos, desviarse más lejos y lanzar el misil sin esperar la fijación completa a corta distancia. Alternativa: bajar la integridad de ×2 a ×1,5.

## 2026-12-17 (cierre) · Claude: armas fuertes, vidas contadas, defensas y triángulo

**Rama:** `claude/epic-rubin-yyyhoc` (PR #15). Karma pidió armas más fuertes y regadas, más vidas por bot, defensas, reparación mínima y un piedra-papel-tijera entre poderes. Eligió: vidas contadas, las cuatro defensas, el rebalance propuesto y «las tres» mecánicas de triángulo.

**Cambios (un commit cada uno):**
- Rebalance: láser 8 PI/s, barrera 5–35 por golpe, misil 70, onda 80 → 25, integridad ×2 (Runner medio 200 PI) y reparación por defecto de 2 PI/s tras 4 s sin daño. Las demos de láser del sandbox usan blancos con un tercio de PI y sin reparación (`HealthComponent.repairs`).
- Doble de pickups de arma en las cuatro salas (sala 1: 12; salas 2–4: 10), reaparición a 10 s y prueba de que cada pickup apoya en piso libre.
- Vidas contadas: 3 por ronda (`round.lives_per_round`); sin vidas no reapareces hasta la ronda siguiente y cuentas como resuelto.
- Defensas en el inventario: escudo, kit, señuelo y coraza (`defenses.*`), usadas por los bots. Triángulo A: escudo > misil, onda > escudo (lo rompe) y misil > onda (la onda carga 0,5 s y un misil la cancela).
- Ruta 4s centrada en su rampa de salto: los nodos nuevos cambiaron el orden de la física y el salto quedaba corto (falló en CI).
- `check_project.py`: tope de 300 s por paso (GUT ya tarda ~110 s).

**Medido (`--bots-sim=6`):** 47 bajas (antes 95), 80 muertes, 15 bots eliminados, 7 bots con cuota y los 7 escaparon. En las rondas 3 y 6 (cuota 4) ningún bot llegó. Defensas usadas: sobre todo señuelo (36) y kit (20); escudos rotos y ondas canceladas: 0.

**Lectura franca:** con el doble de integridad y el láser más débil, las bajas se partieron por la mitad y la cuota 4 de la ronda 3 quedó fuera del alcance de los bots. Hay que decidir entre bajar la cuota, subir el daño de las armas o dar más tiempo. El triángulo casi no aparece porque es raro que un bot tenga escudo y el rival onda a la vez.

**Pendiente:**
- Decidir el ajuste de cuota o de daño (arriba).
- Triángulos B (elementos fuego / hielo / descarga) y C (ataque / defensa / movilidad): necesitan armas y poderes nuevos; falta que Karma confirme el reparto.
- Video `previews/purga_bots_dominio1_v7.mp4` (no versionado).

## 2026-12-17 (noche) · Claude: bots fuera del hub y esquinas bien tomadas

**Rama:** `claude/epic-rubin-yyyhoc` (PR #15). Karma pidió seguir con los bots: peleas apretadas en corredores y bots que volvían al hub.

**Medido (`--bots-sim=6` con sonda, 3 primeras rondas):** el 14 % del tiempo de bot se iba en el hub, en COMBATIR (504 s) y CAZAR (317 s), disparando desde la zona franca, donde nadie hace daño. Tiempo amontonados (2+ bots a < 12 m): hub 230 s, corredores 208 s, salas 100 s.

**Cambios (un commit cada uno):**
- En el hub el bot no combate ni caza: sale a su sala (salvo escapar, huir de la Purga o retirarse por vida). Resultado: tiempo en el hub sin motivo 8,3 % → 0,6 %; amontonados en hub 230 s → 0 y en corredores 208 s → 37; choques 34,8 → 20,0 por minuto; impactos por segundo de disparo 5,0 → 7,2.
- Esquinas de la ruta a 1,5 m en vez de 3 m. La malla deja 2 m de margen, así que con 3 m cortaban cada esquina y raspaban rampas y pilares. Resultado: choques 21,5 → 15,9 por minuto; bajas en 6 rondas 84 → 95. Todos los bots con cuota escaparon.

**Pendiente:**
- Ahora las peleas de tres se concentran en las salas (unos 110 s de COMBATIR amontonados en 3 rondas). Es donde deben ocurrir, pero se pueden repartir con el límite de dos bots por rival o con flanqueo.
- La sonda está en `/tmp` y no se versiona. Si se repite la medición, convendría llevar estas métricas a `bot_simulation.gd`.

## 2026-12-17 (tarde) · Claude: barrera por golpe y bots menos torpes contra paredes

**Rama:** `claude/epic-rubin-yyyhoc` (PR #15). Pedidos de Karma tras el video v4: "los bots no deberían ser tan torpes" y "la barrera no debe matar al contacto, debe bajar la vida por golpe y velocidad".

**Barrera (revisa D-04):** cada golpe quita 10 PI + 2 PI por m/s de la velocidad con que el rival venía contra ella (medida antes de chocar), con tope de 70; un golpe por víctima cada 0,6 s. `weapons.barrier.lethal` = false: ahora respeta coraza y escudo de aparición. Las pruebas que la usaban como atajo para matar traen el daño en el golpe.

**Torpeza, medida con una sonda en `--bots-sim=6`:**
- Causa: unos 43 choques por bot y minuto. Eran de punta contra la pared del corredor al dar media vuelta a medio gas y, en combate, acelerando hacia donde apuntaban contra deflectores y muros.
- Cambios:
  - Con un giro de más de 70°, media vuelta en el sitio.
  - Apuntando, barrido del casco por delante: si chocaría, frena y termina de girar quieto.
- Resultado, antes → después:
  - Choques: 43,4 → 26,6 por minuto.
  - Vuelta al hub sin motivo: 9,1 % → 5,7 %.
  - Atascado: 4,5 % → 4,7 %.
  - Combate disparando: 31 % → 31 %.
  - Bajas: 93 → 96.
- Descartado (empeoraba): soltar el acelerador ante cualquier muro (bucle de giro y empuje) y seguir la ruta de navegación cuando no era recta (disparaban menos y había menos bajas).
- Ojo: una sola corrida de 5 min no sirve para comparar. Con el mismo código salieron 27 y 80 choques en el primer minuto. Hay que medir en varias rondas.

**Pendiente:** todavía hay roces con los costados de las rampas grandes al buscar pickups sobre las pasarelas (BUSCAR_ARMAS) y roces entre bots en combate.

## 2026-12-17 · Claude: más armas, planeo, salida desde arriba y cámara de grabación

**Rama:** `claude/epic-rubin-yyyhoc` (PR #15). Pedido de Karma: más tipos de armas, aprovechar la altura (saltos, planeo, disparo desde el aire), salir desde arriba en el hub y mejorar la cámara de los videos. Decisiones suyas: todo lo ya programado en D1 (onda adelantada), planeo = mantener el salto, salida cayendo desde arriba, y de cámaras solo la de grabación.

**Cambios (un commit cada uno):**
- Salida: los puntos de aparición están a 3 m (`respawn.spawn_drop_m`). Durante la intro los Runners quedan quietos en el aire y caen al empezar.
- Planeo: `movement.glide` (caída máx. 2,5 m/s, 50 % de control, 3 s por vuelo). `InputFrame.glide` = salto mantenido.
- Onda de choque en D1: `weapons.shockwave.unlock_domain` = 1; los pickups M pares dan onda (naranja), los impares misil (celeste).
- Bots: barrera y ataque aéreo en todas las dificultades, salto o esquive de barreras ajenas, desvío por armas si van desarmados. Detalle en docs/06 §6.
- Cámara de `--bots-preview`: persecución baja, lateral y plano alto con cortes, y rayo contra el mundo para no meterse en muros.

**Medido:**
- 7 bots, 5 min, escena del video: 9 bajas (base 5): barrera 5, láser 2, onda 1, misil 1. Secundarias disparadas: 11 (base 1).
- `--bots-sim=20`: 310 bajas (antes 283), 75 bots con cuota (antes 66), todos escaparon.

**Pendiente / a vigilar:**
- La barrera es ahora la primera causa de bajas entre bots: ajustar en playtest (enfriamiento, distancia de persecución o dificultad mínima).
- Algunos planos laterales de la cámara encuadran al bot chico o en el borde.
- Los techos ocultos del video siguen colisionando, así que la cámara queda bajo ellos.
- La cámara del jugador no se tocó: no acompaña el planeo con inclinación.

## 2026-12-16 · Claude: los bots ya no se pelean dentro de los corredores

**Rama:** `claude/epic-rubin-yyyhoc` (PR #15). Karma vio 3–4 bots trabados en la boca del corredor junto al hub (R1 4:29 y 4:11).

**Causa:** en un corredor de 8 m el duelo de cerca mete el costado y el bot choca con la pared (v = 0); el rival hace lo mismo y se encadenan.

**Cambio:** `BotDirector.is_corridor()` y `room_center()`. En COMBATIR, si el bot está en un corredor, no duela: sigue a su sala y dispara solo si alguien cae en el cono del láser.

**Medido en la escena exacta del video (60 s, 7 bots, muestras con 2+ bots a < 15 m):** corredor 173 → 5. El hub queda igual (126 → 111), pero solo en los primeros 10 s, que es la salida; después, cero.

## 2026-12-16 · Claude: bots menos torpes y video sin HUD del jugador

**Rama:** `claude/epic-rubin-yyyhoc` (PR #15). Pedido de Karma tras ver el video: los bots iban en fila india por un corredor.

**Medido antes (7 bots, 2 min):** 72 % del tiempo con dos o más bots a < 15 m, 58 % casi parados, disparo 7 % del tiempo y 2761 saltos COMBATIR/CAZAR. Causas:
- Otro Runner que cruza tapa la vista; el bot saltaba a CAZAR y volvía, y cada vuelta reiniciaba el tiempo de reacción.
- Todos podían perseguir al mismo rival: caravana.
- El error de puntería era un desvío fijo por objetivo. Con ±18° (dificultad 1) y un cono de ±15°, podía no acertar nunca.
- A más de 18 m perseguía por la ruta en vez de apuntar.

**Cambios:** objetivo pegajoso, 0,75 s de gracia en COMBATIR, máximo dos bots por rival, temblor de puntería cada 0,4 s, apuntar directo a < 60 m con más volante, duelo a 6 m/s bajo 25 m, apuntar a la última posición conocida sin visión, soltar rivales en zona franca. `balance.json`: `ai.states.max_bots_per_target` y `combat_grace_s`.

**Medido después:** 4–36 % en grupo (varía entre corridas), 10–29 % parados, ~150 transiciones. `--bots-sim=20`: 283 bajas (antes 224), 66 bots con cuota (antes 48), 65 escaparon (98,5 %).

**Video:** `--bots-preview` oculta la ayuda y el HUD del jugador aparcado; el rótulo de la cámara lleva ronda y reloj.

**Pendiente:** los bots aún pelean amontonados dentro de los corredores de 8 m cuando se cruzan entre sala y hub (19–32 % del tiempo en una de dos corridas medidas). Idea: salir del corredor antes de duelar o preferir rivales en la sala asignada. Sigue faltando playtest humano.

---

## 2026-12-15 · Claude: siete bots rivales en el Penal Altiplano

**Rama:** `claude/epic-rubin-yyyhoc`, desde `main` (`fa19d13`). Trabajo repartido en paralelo: percepción, navegación, capa F4 y video los hicieron subagentes en worktrees; contrato, cerebro, director y simulación, el hilo principal.

**Hecho:**
- `RunnerController`: base de `PlayerInput` y `BotBrain`. `balance.json` suma `ai.states` (retirada 30 / 60 %, caza 8 s, salto de esquiva 0,4 s, 3 bots por sala).
- `BotPerception`: cono ±70°, 150 m, visión con la máscara del láser; oye láser y secundarias a 25 m; memoria 4 s. `MissileProjectile.homing_target()` para saber quién lo persigue.
- `DomainNavigation`: horneado a pedido (≈ 0,7 s, 2364 polígonos, celda 1 m, radio 2 m). El podio y sus rampas quedan fuera; el bot con cuota se alinea con una rampa y sube recto. Con radio 1 m las rutas rozaban los marcos de compuerta y la moto se enganchaba.
- `BotBrain`: los ocho estados, frenada antes de curvas, desatasco sin marcha atrás (gira en el sitio 90° y sale recto), combate a media distancia girando sobre el blanco, separación si está pegado (el rayo nace dentro del casco rival), misil con fijación, onda a < 8 m, esquiva por perfil.
- `BotDirector`: siete Runners distintos al del jugador, mezcla de dificultad por dominio, reparto de salas y pickups, máximo dos bots contra el jugador, ignora rivales en la zona franca.
- Dominio 1: `--bots=N`, F8 (siete bots), F4 / `--bots-debug` (estado, ruta, cono), `--bots-log` (CSV), `--bots-preview` (video de CI en el grupo `bots`), `--bots-sim=N --bots-sim-quit`.

**Medido (`--bots-sim=20`, dificultades 1–2):** 48 de 48 bots con cuota escaparon. 224 bajas de bots en 20 rondas. Cinco bots con cuota murieron una vez antes de escapar y lo lograron tras reaparecer. Con cuota 4 (ronda 3) solo 0–2 bots la cumplen: los perfiles fáciles matan poco. Es dato para balance, no un fallo.

**Verificado en local:** 203 pruebas / 1712 aserciones, lint, datos y paquete aislado. 20 rondas ≈ 15 min en headless.

**Numeración:** los commits citan PUR-050 para la navegación y PUR-051 para la percepción; en el roadmap PUR-050 es percepción y PUR-051 el cerebro. Manda el roadmap.

**Pendiente real:**
- PUR-053: tácticas torre, barrera, embestida, látigo y salto de torre (solo hay flanqueo).
- PUR-054: regla de tres muertes sin kill.
- Playtest humano contra los bots: ¿son justos o demasiado pasivos?
- El video `--bots-preview` muestra el HUD del jugador aparcado (Área 0, cuota 0/2): confunde, conviene ocultarlo.
- Las rampas de salto no tienen enlaces de salto en la malla; los bots no las usan.
- Inconsistencia menor heredada sin tocar: `Pilot.is_safe()` mide en 3D y `SafeZone.protects()` en cilindro.

No hay tareas reservadas.

---

## 2026-12-15 · Claude: reconocimiento para los bots (sin código de juego todavía)

**Rama:** `claude/great-newton-8awe68`, partiendo del PR #13 (`6329808`), no de `main`. El PR #13 sigue abierto, con CI correcta y sin comentarios. Esta entrada solo deja escrito lo leído y medido; no cambia código ni balance.

**Verificado en local** (Godot 4.6.3, GUT 9.6.1): 177 pruebas / 1481 aserciones, lint y paquete aislado correctos en 48 s. Hay render por software (xvfb + ffmpeg): se pueden grabar las vistas previas y revisar fotogramas sin esperar a la CI.

**Siguiente bloque recomendado:** siete bots rivales en el Penal Altiplano (PUR-050/051/052/055). Hoy solo hay blancos quietos.

**Hallazgos que condicionan la implementación:**
- `Runner.controller` está tipado como `PlayerInput`; con `null` usa `runner.input_frame`. Propuesta: clase base `RunnerController` con `sample() -> InputFrame`, extendida por `PlayerInput` y `BotBrain`. El bot solo piensa cuando el Runner procesa física (queda congelado en intro, cuenta y ascenso sin código extra) y las órdenes de un solo fotograma (salto, secundaria, cambio de slot) no se repiten.
- No hay marcha atrás, pero se gira detenido: un bot atascado frena, gira y sale.
- Radio de giro a velocidad máxima ≈ 10 m (Amaru: 23.5 m/s a 130°/s) y las calles entre pilares miden 10 m: hay que frenar antes de las curvas cerradas (≈ 11 m/s, unos 7 m de frenada).
- **Malla de navegación medida:** horneada en ejecución sobre `Greybox` con colisionadores estáticos tarda 0.85 s con celda de 0.5 m (3500 polígonos) y 0.18 s con celda de 1 m. Es viable.
  - Godot avisa porque los CSG se leen desde el RenderingServer: construir la geometría fuente a mano (cajas y `bake_collision_shape()` de los CSG).
  - Excluir las losas de compuerta y hornear solo el subárbol `Greybox`, para que el `Gate` del portal no tape la cima del podio.
  - Limitar la altura horneada (−1 a 8.5 m) para no crear islas sobre los techos.
  - Las torres (capa 1) quedan como obstáculos, que es lo deseado: tocarlas las detona.
  - Las rampas de salto quedan como ramales sin salida; los bots no las usarían al principio.
  - Compuertas cerradas: basta una región única si los bots solo eligen destinos en áreas abiertas.
- Hornear solo cuando haya bots: las pruebas instancian la escena unas 30 veces.
- `balance.json` ya trae `ai.*` (percepción, cinco perfiles, dificultad por dominio). Faltan los umbrales de estados de docs/06: retirada 30 % / 60 %, caza 8 s, salto de esquiva 0.4 s.
- Las pruebas llaman a `start_round()` y esperan una ronda sin bots: añadir los bots por una vía aparte (`--bots=N`, F7 interactivo) y no cambiar ese comportamiento.
- El Dominio 1 no se abre desde F5: solo con `--scene`. Falta una tecla desde el banco de conducción.
- `Pilot.is_safe()` mide distancia 3D al centro de la zona franca; `SafeZone.protects()` usa cilindro con altura. Inconsistencia menor, sin corregir.

**Plan propuesto (no empezado):** navegación → percepción → `BotBrain` con los ocho estados → director (≤ 3 bots por sala, ≤ 2 contra el jugador), integración, F4 y CSV → simulación de 20 rondas (meta: escapa ≥ 90 % de los bots con cuota) → video en CI y documentación.

No hay tareas reservadas.

---

## 2026-11-22 — Misil, onda de choque y torres de fusión

Continuación del PR #13 sobre `b6b822d`. Primera tanda de armas secundarias jugables:

- `SecondaryWeapon` consume los tres slots mediante K/clic derecho y Q/E, con espera
  compartida de 0.6 s. Respeta zona franca, escudo, muerte, portal y fases de ronda.
- `MissileLock` y `MissileProjectile`: fijación por cono/visión, aviso en HUD, vuelo
  recto sin fijación, seguimiento limitado a 90°/s, colisión barrida y 40 PI directos.
- `BlastDamage`, `BlastPulse` y `FusionTower`: onda de 10 m, torres de 8 m, altura
  1.6 m, visión, atenuación, autodaño de torre y cadenas con atribución al detonador.
  Las reservas T del Dominio 1 ahora son peligros reales; recargan en 25 s.
- Se limpian misiles y pulsos, y se restablecen torres, fijación e inventario al
  reiniciar la ronda. Los proyectiles antiguos no atribuyen bajas a una vida nueva.
- F9 desde conducción o Dominio 1 abre un campo de armas con cargas, blancos y
  torres. Q/E y K prueban el arsenal; R reinicia y F7 vuelve a conducción.
- `--weapons-preview` muestra fijación, cadena, onda evadida con salto y detonación
  con láser. CI genera `weapons.avi`; las vistas anteriores se conservan en dos jobs
  paralelos y artefactos `combat-prototype-preview-legacy` / `-domain01`.

**Balance provisional:** misil 32 → 60 m/s; permite cerrar 189 m en 6 s contra
Kuntur a 28.5 m/s. No se hereda velocidad del Runner. Daño exclusivamente directo;
una torre impactada genera su propia explosión. La onda conserva desbloqueo D2.

**Verificación:** suites `test_missile.gd`, `test_fusion_tower.gd`,
`test_secondary_weapons.gd` y `test_weapons_preview.gd`, además de las regresiones
existentes. Godot/GUT, lint, paquete aislado y videos se validan en CI.

**Pendiente real:** playtest de evasión del misil y salto ante torres; embestida,
drenador, látigo, ítems restantes, IA, campaña y rendimiento en GPU integrada.
El indicador de camuflaje está preparado; no equivale al ítem completo.

---

## 2026-11-22 · Cierre de ronda y reinicio completo del Dominio 1

Continuación del PR #13 sobre `884c375`. La descripción antigua del PR aún enumeraba
reaparición e inventario como pendientes, aunque ambos ya estaban implementados.

**Corregido:**
- `RoundResolution` cierra la ronda cuando todos los participantes escaparon o quedaron
  destruidos durante la Purga, según docs/07. Una muerte con reaparición pendiente no
  termina la ronda. Los ascensos siguen contando hasta que acaba el portal; el cierre
  se difiere para que se contabilice el último puntaje.
- Tras escapar, el jugador ve el dominio sin techos y los participantes pendientes,
  sin quedar detrás del fundido negro ni volver a la arena. Al resolverse todos,
  aparece el resultado y F7 permite iniciar el siguiente ensayo.
- Cada nueva ronda recoloca a **todos** en los puntos del hub: vivos, muertos y
  escapados. Restaura integridad y barrera, vacía slots y cuotas, restablece pickups
  y control manual, limpia rutas y efectos; conserva el puntaje de sesión.
- Introducción, cuenta atrás y resultados suspenden conducción, armas y recogida.
  R y la recuperación por caída ya no reviven muertos ni eluden la Purga o el portal.
  F7 sigue siendo un control explícito de ensayo, no progresión de campaña.

**Pruebas:** nuevas suites `test_round_resolution.gd` y `test_domain_lifecycle.gd`,
además de las pruebas existentes de rutas, portal, cuota, muerte e inventario.
Los videos `domain01_purge.avi` y `domain01_quota.avi` de CI muestran la salida
del ascenso y la vista general. La validación de Godot/GUT se ejecuta en CI.

**Pendiente real:** bots, disparo de secundarias, campaña y menús, playtest humano
de las rampas y rendimiento con ocho Runners. PUR-071 continúa incompleto.

---

## 2026-11-06 · Puentes, túneles y rampas de salto (pedido de Gerson: «motos con poderes»)

**Greybox:**
- `slabs`: puentes y techos de túnel.
- `kickers`: rampas de salto de 23°.
- Los miradores se apoyan ahora sobre el nivel +3 (de 3 a 6 m), no desde el suelo.

**Por sala:**
- Sala 1: puentes a +3 desde la plataforma a las pasarelas y a +6 entre los miradores norte.
- Sala 2: puente sobre el hueco del anillo y 2 rampas de salto.
- Sala 3: túneles bajo las plataformas.
- Sala 4: 4 rampas de salto a la torre.

**Piloto automático:** pulsa salto en el labio de las rampas de salto. Nuevos eventos «vuelo», «aterriza en altura», «cruza un puente» y «pasa bajo puente o túnel», y rutas `1p`, `2s`, `3t` y `4s`.

**Verificado en local:** **137 pruebas**, lint, datos y paquete.

**Pendiente:**
- Más elementos en las salas 2–4: puentes a +6 y túneles largos.
- Revisar con playtest humano la dificultad de las rampas de salto.

---

## 2026-11-06 · Inventario y pickups (PUR-040)

- **`InventoryComponent`** en cada Runner: 3 slots repetibles, Q/E por `InputFrame.cycle_secondary`, `take_selected()` para las armas futuras. Se vacía en `reset_at`, o sea al reaparecer. Nueva señal `EventBus.inventory_changed`.
- **`Pickup`:** flota y gira. Arma: 20 s. Orbe de salud: +35 PI sin pasar el máximo, solo si hay daño, 25 s. `HealthComponent.heal()`.
- **Greybox:** las reservas M (misil) y H (salud) del Dominio 1 ya son pickups reales. Las torres (T) siguen como marcadores hasta PUR-044. M3 de la sala 1 pasa a la cima del mirador central.
- **Pendiente:** el botón secundario aún no dispara nada; el misil es PUR-041/042.
- **Verificado en local:** **135 pruebas**, lint, datos y paquete.

---

## 2026-11-06 · Tres niveles de altura por sala y tiro en marcha (pedido de Gerson)

**Reaparición:** Gerson recuerda que se reaparece «en el centro, donde se inicia». Ya es así: los 8 puntos de aparición están a 7 m del portal, igual que al empezar la ronda. No se cambió.

**Alturas:**
- Miradores a +6 m en las cuatro salas (`decks`), con rampas que arrancan a +3 m.
- Más rampas suelo → +3.
- Sala 4: puestos de vigilancia nuevos en las esquinas del fondo.
- Prueba nueva `test_three_height_levels_per_room_with_continuous_ramps`.

**Tiro en marcha:**
- `--strafe-preview`: ronda 2, sala 3, tres blancos.
- El piloto automático dispara mientras conduce cuando el auto-apuntado tiene blanco y modera el acelerador a 0.6. Solo frena para rematar si un blanco sobrevive a la pasada.
- Las tres bajas, a 12–14 m/s.
- Prueba nueva en `test_domain_rounds.gd`.

**Láser:** el rayo se dibuja como prisma de 0.12 m; la línea de 1 px no se veía en video. Dura un periodo de disparo, así que el fuego sostenido se ve continuo. Solo visual.

**Verificado en local:** **127 pruebas**, lint, datos y paquete.

---

## 2026-11-06 · Muerte, pira, piloto y reaparición de ronda (PUR-023/024)

**Nuevo:**
- **`entities/pilot/pilot.gd` (+ `.tscn`):** 10 PI; huye del atacante a 6 m/s durante 2.5 s y después lo recogen. Si lo derriban emite `mercy_kill`. Sin colisión con Runners y respeta la zona franca.
- **`entities/fx/pyre.gd`:** destello y pira animada por código durante 6 s.
- **`round/death_sequence.gd`:** pira + piloto en cada muerte; las muertes por Purga no eyectan piloto.
- **`round/round_respawner.gd`:**
  - 4 s (+2 s con mercy kill) hasta un punto de aparición libre del hub, con escudo de 3 s;
  - nada durante la Purga;
  - los caídos vuelven al empezar cada ronda.
- **`laser_weapon.gd`:** `acquire_pilot()`. Solo apunta pilotos si no hay Runner en la mira; los Runners no cambian.

**Escena del greybox:**
- `--death-preview`: un blanco artillado derriba al jugador y remata a su piloto.
- La caza de blancos ignora a los que reaparecen (cuenta la vida en la que se derribaron).
- El HUD muestra DESTRUIDO con la cuenta atrás y el escudo.

**Verificado en local:** **125 pruebas / 910 aserciones**, lint, datos y paquete.
- Muerte a los 6.5 s, piloto rematado a los 7.4 s, reaparición a los 12.5 s (+6.0 s).

**Pendiente:**
- Sprite de arte de la pira.
- Control del piloto por el jugador.
- Vaciado de slots, cuando exista el inventario (PUR-040).

---

## 2026-11-06 · Portal, cuota y puntaje en el Dominio 1

**Integración en la escena del greybox:** se reutilizan sin cambios `RoundPortal` (PUR-033), `RoundProgress`, `RoundScore` (PUR-035) y `SafeZone` (PUR-031).
- **Portal:** en la cima del podio.
- **Zona franca:** el hub completo, Ø120 m.
- **Cuota:** el jugador queda registrado como participante.

**Blancos de práctica:** `spawn_targets()` crea Runners quietos que participan en la ronda, así que sus bajas cuentan para la cuota.

**Vistas previas:**
- `--quota-preview`: entra en la sala 1, derriba dos blancos con el láser (12.6 s), vuelve y asciende por el portal a los 29 s.
- `--purge-preview`: la cuota se cumple de antemano por la vía normal de daño y el Runner huye por el portal (19.7 s).

**Rutas de exploración:** sin cuota, la barrera del portal impide subir a la cima. Ahora terminan al pie del portal (evento «llega al portal»).

**Verificado en local:** **121 pruebas / 880 aserciones**, lint, datos y paquete.

**Pendiente:**
- Respawn de ronda (PUR-023/024).
- Inventario y pickups reales (PUR-040).
- Bots (PUR-050+): hoy solo hay blancos quietos.

---

## 2026-11-06 · Áreas, compuertas por ronda y Purga por salas (PUR-032, 036, 034)

**Nuevo en `game/round/`:**
- **`area_tracker.gd`:** `area_changed` una vez por cruce; hay que penetrar 1 m en el área nueva, así que oscilar en el umbral no emite nada.
- **`gate_controller.gd`:** abre según `round.open_areas_by_round`. Añade `Balance.get_a()` para leer arrays.
- **`domain_purge_field.gd` (+ `.tscn`):** hereda de `PurgeField`, que ahora separa `_advance()` de la aplicación del daño, sin cambio de comportamiento. Un frente por sala desde el muro de fondo, después el cierre del hub. Las salas con compuerta cerrada son letales desde el inicio.

**Greybox:**
- `area_at(point, inset)`, `area_far_edge()`.
- Compuertas `GateN`: losa roja, luz roja, `set_gate_open`.
- En la escena:
  - `--round=N` activa reloj, compuertas y Purga;
  - `--purge-preview` muestra la huida desde el fondo de la sala 1;
  - F7 pasa a la ronda siguiente.

**Verificado en local:** **120 pruebas / 873 aserciones**, lint, datos y paquete.

**Pendiente:**
- Portal real en esta escena (PUR-033 existe en el sandbox de ronda). Ahora llegar al podio en la vista previa cuenta como escapar.
- Respawn de ronda (PUR-023/024), inventario/pickups (PUR-040), bots (PUR-050+).

---

## 2026-11-06 · Alcances a escala ×6 y salas 2–4 del Penal Altiplano

**Alcances (pedido de Gerson):**
- Visión de bots: 60 → **150 m**.
- Radar: 60 → **150 m**, solo en docs porque el HUD aún no existe.
- Fijación de misil: 70 → **175 m**, con vida del misil de 4 → **6 s** para que alcance a volar esa distancia.
- Docs 02, 05, 06 y 08 actualizados.

**Salas 2–4:**
- Construidas en el greybox (`LARGE_ROOMS`); las cuatro salas y conexiones abiertas, porque las compuertas por ronda (PUR-036) siguen pendientes.
- `room_layout(gate)`, `room_point(u, d, gate)` y `corridor_point()` generalizan la construcción.
- Rutas `--route-2/3/4` en la escena de prueba.
- Ficha con tabla, planos SVG por sala y resultados.

**Verificado en local:** **115 pruebas / 807 aserciones**, lint, datos y paquete.
- Recta libre máxima del dominio: 220.5 m.
- Rutas de las salas 2/3/4: 45/50/39 s.

**Siguiente bloque sugerido:**
- compuertas por ronda (PUR-036) y AreaTracker (PUR-032) sobre esta escena;
- después, Purga por salas (PUR-034) con 10 m/s.

---

## 2026-11-06 · Escala ×6 oficial, láser 150 m y Purga 10 m/s (decisión de Gerson)

**Decisión:** Gerson adoptó como oficial la sala grande (×6 en largo, hub ×3) y pidió subir láser y Purga.

**Cambios:**
- `balance.json`:
  - `weapons.laser.range_m` 60 → **150**;
  - `purge.speed_mps` 3.5 → **10** (15 en D8, por debajo del Runner más lento, 18.5 m/s).
- Greybox: `layout_scale = 6`, `hub_scale = 3` por defecto. La escala ×1 sigue disponible con `--layout-scale=1 --hub-scale=1`.
- Pruebas reescritas para la escala oficial. `test_purge` y `test_combat` leen ahora la velocidad y el alcance de `Balance` en vez de números fijos.
- Pilares de 4 × 4 m: con 2 × 2 m una diagonal de 241 m superaba la métrica.
- `check_project.py` corre GUT con `--fixed-fps 60`: las rutas simuladas tardan segundos, no minutos.
- Docs actualizados: 01, 02, 04 (métricas nuevas: línea ≤ 1.5 × láser), 08, 11, ficha y SVG. La CI graba la ruta A completa.

**Verificado en local:**
- **113 pruebas / 709 aserciones**, lint, datos y paquete.
- Recta libre máxima: 219.5 m.
- Rutas: A 52 s y B 43 s.

**Pendiente o a decidir (no tocado):**
- **Alcances que siguen en 60–70 m:**
  - visión de bots (`ai.vision_range_m` 60, docs/06);
  - radar (60 m, docs/05);
  - fijación de misil (70 m).

  Conviene revisarlos con la nueva escala; no se cambiaron porque no se pidió.
- **Salas 2–4:** necesitan interior a la nueva escala.
- **Playtest:** encuentros con 8 Runners y rendimiento.

---

## 2026-11-06 · Prototipo grande de la sala 1 (escala ×6 en largo, pedido por Gerson)

Gerson revisó la prueba a ×2.45 y pidió **otro ×2.45 (≈ ×6 en largo, ≈ ×36 en superficie)**, **llenando el espacio**. Aportó capturas del original como referencia de escala (salas-nave abiertas, techos altos, pasarelas elevadas perimetrales); se usan solo para escala, según las reglas clean-room.

**Implementado:**
- Uso: `--layout-scale=6 --hub-scale=3` (o variables `PURGA_LAYOUT_SCALE` / `PURGA_HUB_SCALE`).
- Con escala ≥ 3 la sala 1 usa un interior propio de **216 × 216 m** con techo de 12 m:
  - deflector a la entrada;
  - campo de pilares 2 × 2 m con calles de 12 m;
  - plataforma central de 40 × 40 m a +3 m con cuatro rampas;
  - muros bajos de 1.2 m (saltables) y bloques;
  - pasarelas perimetrales a +3 m con rampas;
  - tres cámaras al fondo tras un muro con tres huecos de 16 m.
- Hub Ø120 m; conexiones de 84 m.
- Por defecto todo sigue en escala 1: ficha, pruebas y balance sin cambios.

**Medido:**
- Ruta A (pasarelas, plataforma, cámaras): 52 s.
- Ruta B (suelo): 43 s.
- Sala 1 a 7.1 s del spawn.
- Sin roces salvo el pie de la rampa del podio.
- Reservas ocultas al hub.
- **Línea libre más larga: 223 m**, frente a 60 m del láser.

**Pendiente de decisión de Gerson:** si se adopta esta escala, actualizar `docs/04` (métricas), la ficha y el balance. Afecta a:
- alcance del láser/misil (o aceptar líneas largas sin daño);
- velocidad de Purga (a 3.5 m/s barrer 216 m tarda ~62 s);
- cuotas y encuentros con 8 Runners;
- rendimiento.

---

## 2026-11-06 · Prueba de escala pedida por Gerson (sin decisión todavía)

Gerson recuerda los mapas del original como unas **6 veces más grandes en superficie** (≈2.45× en largo). El greybox acepta ahora `layout_scale` (`--layout-scale=2.45` o `PURGA_LAYOUT_SCALE=2.45`). Escala la planta y conserva anchos de paso, alturas, pendientes, podio y portal. Por defecto vale 1.0: ficha, pruebas y balance no cambian.

**Medido a ×2.45:**
- Sala 1 a 4.4 s del spawn (antes 2.4 s); vuelta completa de las rutas en 20–22 s (antes 11).
- Línea libre más larga: 151 m frente a 60 m de alcance del láser.
- Reservas siguen ocultas al hub.
- Coberturas quedan a ~30 m entre sí: la sala se ve vacía.

**Pendiente de decisión de diseño de Gerson** antes de tocar `docs/04` o `balance.json`. Cosas que cambiarían: métricas de sala/hub/línea máxima, alcance del láser o cantidad de coberturas, velocidad de Purga, cuotas y rendimiento.

---

## 2026-11-06 · Claude: greybox hub + sala 1 (PUR-070 rev. 3, avance de PUR-071)

**Rama:** `claude/determined-heisenberg-jj3o54` (misma PR que la rev. 2).
**Archivos nuevos:**
- `game/levels/domain_01/penal_altiplano_greybox.gd`: geometría generada desde constantes, que son las mismas cotas de la ficha.
- `game/levels/domain_01/penal_altiplano_sandbox.{gd,tscn}`: escena jugable, piloto automático `--route-a`/`--route-b` y vista aérea `--overview-preview`.
- `game/tests/test_domain_01_greybox.gd`: 7 pruebas.

**Archivos modificados:** ficha, SVG y CI (graba un video de la ruta A).

**Hallazgos físicos que corrigieron el plano:**
- El deflector a 6 m era imposible de esquivar a velocidad máxima (radio de giro de 10–13 m). Pasó a 8 m, que se sostiene porque las rampas del podio también cortan líneas.
- Paso de 2 m entre el deflector y la rampa RA: P1 y RA retroceden 2 m.
- Juntas de suelo solapadas enganchaban al Runner: ahora hay un único suelo de colisión.

**Verificado:** suite completa en local con Godot 4.6.3: **112 pruebas / 679 aserciones**, lint, datos y paquete. Las cifras de líneas, rutas y spawns están en la ficha.

**Sin verificar:**
- playtest humano de la frenada ante D1;
- salto sobre el podio;
- torres reales, bots, rendimiento con ocho Runners;
- salas 2–4.

PUR-071 **no** está terminado.

**Siguiente bloque sugerido:** interiores de las salas 2 y 3 con el mismo método (plano → comprobación 2D → greybox → pruebas). En paralelo, AreaTracker PUR-032 sobre esta escena.

---

## 2026-11-06 · Claude: PUR-070 rev. 2 (hub, podio y sala 1)

**Rama:** `claude/determined-heisenberg-jj3o54`, partiendo de `main` en `3dc5618`. **Archivos:** `docs/dominios/01_penal_altiplano.md`, `docs/dominios/img/01_penal_altiplano.svg` y esta nota. Entrega solo documental: no cambia código ni balance.

**Decisiones:**
- Rampas del podio en los cuatro ejes cardinales, 4 × 4.5 m, 18.4°.
- Spawns pasan de ±22.5° a **±30°**: con ±22.5° la huella del Runner se solapaba con la rampa (−0.2 m); ahora quedan 0.52 m libres.
- Hub con techo de 6 m y óculo Ø12 sobre el portal (el ascenso de 12 m no cabía bajo 5 m).
- Sala 1: deflector de 20 × 2 m a 6 m de la entrada, plataforma oeste +2 m con rampa de 8 m, pilares C1 y C2, torres T1 y T2, reservas M1–M3 y H1, y dos rutas en lazo.

**Verificado (en planta, por muestreo en 2D):**
- Línea libre máxima de 59.4 m. Con el deflector 1–2 m más adentro daba 60.4–61.5 m.
- Ninguna torre ni pickup visible desde el hub.
- Anchos de 7–9 m, pendientes y separación de coberturas: valores en la ficha.

No se ejecutó la suite del juego (no hay cambios de código).

**Sin verificar:** giro en los 6 m antes del deflector, disparo saltando sobre el podio, colisiones reales y navegación. Salas 2–4 sin interior.

**Siguiente bloque:** greybox del hub + sala 1 en una escena separada. No declarar PUR-071 terminado.

---

## 2026-11-05 · Relevo para el próximo avance pequeño de Claude

**Pedido de Gerson:** dejar todo anotado y permitir un avance pequeño, cuidando el consumo de tokens. Codex termina aquí; no mantiene tareas reservadas ni trabajo en segundo plano.

### Estado al entregar
- Código de Purga integrado por PR #12; última verificación de gameplay: 105 pruebas / 612 aserciones y CI correcta. No se han ejecutado nuevas pruebas del juego por los cambios documentales posteriores.
- Ficha y plano inicial del Dominio 1 publicados en `main`, commit `5c522eb4962105924d81a1410d40866b746bfb12`. Son propuesta, no geometría construida.
- Leer primero [ficha PUR-070](dominios/01_penal_altiplano.md), [plano SVG](dominios/img/01_penal_altiplano.svg) y métricas de [docs/04](04_DOMINIOS_Y_NIVELES.md). La lista completa de pendientes está debajo; las entradas antiguas son historial.

### Siguiente entrega sugerida: cerrar detalles del plano, sin ampliar alcance
1. Actualizar desde `main` y comprobar PRs/reservas existentes. Registrar aquí la rama y los archivos tomados.
2. Revisar la propuesta PUR-070 y concretar **solo el hub, su acceso al podio y el interior de la sala 1**: coordenadas de rampas, deflectores, reservas de torres/pickups y dos rutas de paso.
3. Actualizar ficha y SVG juntos. Comprobar sobre el plano anchos, pendientes, espacio entre spawns/podio y corte de rectas a ≤60 m; señalar como pendientes las comprobaciones físicas. No extrapolar esa revisión a las cuatro salas.
4. Entregar un PR documental breve con decisiones, medidas y pendientes. No implementar todavía bots, arsenal, compuertas ni toda la geometría del dominio en esta entrega.
5. Terminar dejando aquí PR/commit, qué se verificó y cuál sería el siguiente bloque: greybox del hub + sala 1 en una escena separada. No declarar PUR-071 terminado.

**Cuidado:** los tiempos de la ficha son ideales a velocidad constante; las posiciones interiores, cobertura real de Purga, navegación y rendimiento todavía no están validados. Mantener el sandbox existente y los valores de Balance. Si la revisión descubre incompatibilidades, documentarlas y corregir el plano antes de construir.

Esta nota es el canal de coordinación; no implica que Claude ya haya leído o aceptado la tarea.

---

## 2026-11-05 · Propuesta de plano PUR-070 preparada por Codex

Para reducir trabajo de Claude se añadió [ficha del Penal Altiplano](dominios/01_penal_altiplano.md) y plano SVG de implantación. Incluye dimensiones, conexiones, aperturas por ronda, reservas de contenido, tiempos ideales y contrato propuesto de Purga. No cambia código ni balance.

**La recomendación anterior de empezar el plano desde cero queda sustituida:** Claude debe revisar esta propuesta, concretar interiores/deflectores y pasar al blockout por entregas. PUR-070 queda como propuesta documental pendiente de aprobación de diseño; no confundir el plano con geometría validada. No hay tareas reservadas. Revisión documental de medidas y enlaces; no se repite la suite del juego por esta entrega documental.

## 2026-11-05 · Pendientes vigentes y guía para Claude

**Punto de partida:** `main` en `79d5890744e576b9fa424a55e7b30ab3c7389005`, PR #12 integrado. Esta lista sustituye las recomendaciones de “siguiente bloque” de las entradas históricas inferiores. Es un inventario de implementación y validación, no una declaración de cierre de todos los criterios del roadmap.

### Lo que ya funciona y debe conservarse

Conducción de los ocho Runners con stats, salto y cámaras; salud/atribución; láser y barrera; blanco de práctica con reaparición; estados/reloj de ronda; cuota individual; portal selectivo con ascenso; zona franca; puntaje de sesión; Purga radial letal de ensayo. CI verificada en PR #12: **105 pruebas / 612 aserciones**, lint, importación, exportación y ejecución del PCK. Video real revisado: frente radial, muerte y RESULTS. Estos resultados no certifican mando físico, rendimiento real ni una partida completa contra siete bots.

### Orden recomendado de trabajo (una entrega acotada cada vez)

| Prioridad | Bloque / IDs | Qué falta y cómo comprobarlo |
|---|---|---|
| 1 | Dominio 1: plano, áreas y compuertas — PUR-070, 032, 036, 071 | Crear ficha/plano de Penal Altiplano; después hub y cuatro salas con métricas del diseño, umbrales sin parpadeo y aperturas R1:1–2 / R2:+3 / R3:+4. Validar recorridos, colisiones y futura navegación. No sustituir toda la arena en el mismo PR del plano. |
| 2 | Muerte y reaparición de ronda — PUR-023/024 | Piloto de 10 PI, ventana de 2.5 s, mercy kill, explosión/pira de 6 s. Después respawn real en hub a 4 s o 6 s tras mercy kill; escudo 3 s, integridad/barrera llenas, slots vacíos cuando exista inventario. Probar atribución, pausa y prohibición de respawn en Purga. PracticeRespawner no es el sistema definitivo. |
| 3 | Inventario y pickups — PUR-040 | Tres slots repetibles, selección Q/E, rechazo cuando están llenos y reaparición de pickups a 20 s. Es dependencia del BotBrain previsto; no declarar completa IA antes de resolverla. |
| 4 | Primer rival y luego siete bots — PUR-050/051/052/055 | Empezar por percepción y un bot que produzca InputFrame; después navegación, combate, búsqueda de armas y escape/Purga. Añadir depuración F4/log. Ampliar a siete y medir escapes en 20 rondas (objetivo ≥90% para bots con cuota). PUR-053/054 requieren además torres/tácticas; no cerrar toda IA con un perseguidor sencillo. |
| 5 | Purga del dominio — completar PUR-034 | Adaptar frentes a salas/compuertas y cubrir todo volumen jugable sin refugios accidentales, manteniendo 3.5 m/s, cierre del hub en 10 s y D8 ×1.5. El radial actual sigue disponible como ensayo. Depende de disponer de geometría real. |
| 6 | Arsenal y peligros — PUR-041–048 | Fijación, misil, onda, torres, embestida, drenador, látigo e ítems. Seguir dependencias del roadmap, pruebas de línea de visión, zona franca, atribución y salto sobre onda/torre. |
| 7 | Interfaz y campaña — PUR-025, 060–066 | Separar HUD de presentación del controlador de ensayo; HUD completo, mensajes, radar, menús, resumen desglosado, créditos/Game Over, guardado versionado y contraseñas. Puntaje actual solo vive en la instancia de sesión. Accesibilidad y traducción pendientes. |
| 8 | Arte, audio y demostración pública — PUR-015, 072–075 | Render retro conmutable, modelos/kit modular, VFX y audio completo (solo hay aviso sintético de Purga). Registrar licencias. Benchmark en GPU objetivo con ocho Runners y playtest ≥5 personas / ≥20 rondas antes de declarar vertical slice. |
| Después | LAN y dominios restantes — PUR-080–083, 090–096 | Servidor/lobby/sincronización y dominios 2–8, después de validar la demo y sus dependencias. No son tareas de acabado menores. |

### Implementado parcialmente o pendiente de validación

- **PUR-005/011/014:** greybox, conducción y cámaras utilizables; faltan medición en GPU integrada, suspensión completa/feel y playtest de cámaras. Las cuatro sondas actuales inclinan la malla, no equivalen a suspensión física del casco.
- **PUR-010:** entrada de teclado/mando cubierta con pruebas sintéticas; falta mando físico.
- **PUR-022:** barrera funcional y probada; falta playtest de esquiva/salto y coste real con ocho Runners.
- **PUR-031/033:** zona franca y portal funcionan en ensayo; integrar dimensiones y accesos en el dominio, pulir túnel/cámara/arte.
- **PUR-035:** reglas de puntaje y cuotas implementadas; mercy kill tiene tratamiento probado pero carece de piloto/emisor jugable, y el bonus de torre espera a la torre. Falta persistencia de campaña.
- **PUR-030/034:** ciclo de ensayo y Purga funcionales; todavía no representan una ronda completa con ocho participantes y progresión de campaña.

### Instrucciones de coordinación para Claude / Codex

1. Leer esta sección, `docs/08_ROADMAP.md` y los documentos de diseño del bloque elegido. Actualizar desde main con árbol limpio; revisar PRs abiertos antes de editar.
2. **Primera entrega recomendada para Claude: PUR-070, ficha y plano del Dominio 1.** Usar plantilla y métricas de `docs/04_DOMINIOS_Y_NIVELES.md`; dejar ubicaciones de hub, cuatro salas, compuertas, spawns, rutas y frentes de Purga. Cerrar con plano revisable y siguiente bloque concreto; no construir toda la campaña.
3. Registrar aquí agente, rama, alcance y archivos antes de implementar. Esta recomendación no reserva una tarea ni afirma que Claude ya la leyó. **Al cerrar esta anotación no hay bloques reservados por Codex.**
4. Reutilizar Balance, InputFrame, HealthComponent, RoundManager/Progress/Score, portal y zona franca. No duplicar sistemas ni cambiar números de balance sin documentar motivo y evidencia.
5. Cada PR debe indicar qué criterios cumple y cuáles siguen pendientes, pruebas realmente ejecutadas y video si cambia jugabilidad. Mantener al día esta lista y el relevo. Para cambios solo documentales, revisar enlaces/contenido; no hace falta repetir la suite del juego.
6. Evitar tomar el mismo conjunto de archivos simultáneamente. Si se dividen tareas, dejar explícitos los contratos compartidos antes de modificar Runner, EventBus o el sandbox.

**Referencia de verificación:** [PR #12](https://github.com/Eltiokarma/Deathdrome-Concepto/pull/12) · [CI aprobada](https://github.com/Eltiokarma/Deathdrome-Concepto/actions/runs/42094925073). El roadmap conserva criterios de aceptación de diseño; sus casillas históricas sin marcar no deben interpretarse como inventario actualizado de código.

---

## 2026-11-05 · Codex · Purga radial de ensayo (PUR-034)

Rama `feat/PUR-034-purge` desde main tras PR #11 integrado. El ensayo F7 ya ejecuta una Purga letal al llegar a 0:00, con aviso rojo y sirena original generada en PCM al cruzar 0:30.

- Campo radial centrado en el portal `(0,0,15)`: radio inicial 56 m (cubre la arena de 60×60), hasta radio 7 m a 3.5 m/s; dominio 8 usa ×1.5. El último radio 7 m se cierra en 10 s, también en D8. Geometría exportada en la escena, velocidades/tiempos del balance existente.
- La región exterior del frente es letal a cualquier altura; incluye el centro exacto al cerrar. Ignora zona franca, escudo y coraza mediante DamageType.PURGE y conserva atribución de HealthComponent. No depende de solapamientos de Area3D ni permite saltar el frente.
- Runner ya admitido al portal queda fuera de la lista de blancos y puede completar su ascenso aunque cierre todo. El resto no reaparece: se deshabilita explícitamente PracticeRespawner y se bloquean R/F2 y recuperación por caída en PURGE/RESULTS.
- Muerte del jugador durante Purga termina el ensayo en RESULTS, con penalización/atribución ya procesadas y modelo retirado. Enter inicia otro ensayo; F7 sale. F8, solo como herramienta de prueba, adelanta primero al aviso de 30 s y luego a Purga sin modificar balance.
- CI añade purge.avi (18 s), adelantando solo el reloj del ensayo para mostrar frente y muerte. Ver resultados finales y revisión visual en el PR. Validación local inicial: 105 pruebas / 612 aserciones, lint y paquete aislado correctos.
- PUR-034 sigue parcial respecto al dominio definitivo: el greybox no tiene las cuatro salas/compuertas. Falta sustituir este frente radial por geometría de salas y validar su cobertura; no presentar este ensayo como diseño final. Pendientes libres: dominio/áreas, bots, piloto, arte y guardado de campaña.

Las entradas siguientes conservan el historial.

## 2026-11-05 · Codex · Puntaje de sesión en el ensayo de ronda

Rama `feat/round-score` desde main tras PR #10 integrado. RoundScore vive bajo RoundProgress y consume eventos de participantes registrados; el HUD de F7 escucha score_changed.

- Bajas: 1000; primera baja atribuida de cada ronda +300; weapon_id barrier/tower añade +250. Muerte sin atribución/suicidio resta 250. Mercy kill da +500 una vez por vida, sin afectar cuota; su emisor jugable/piloto sigue pendiente.
- Escape con cuota: +2000 y 10 por segundo completo del reloj capturado al entrar. Entrada exactamente con reloj 0 da +1000 de Purga. Terminar el ascenso durante Purga no concede ese bonus si se entró antes. El resultado del ensayo incluye el total ya actualizado.
- Se deduplican muertes por life_id, mercy kill por vida y escapes por ronda; no se puntúa en intro/cuenta/resultados. La primera sangre es compartida por todos los participantes y se reinicia entre rondas.
- Los puntos sobreviven muerte, reset de vehículo y nuevas rondas/dominios dentro de la misma sesión/instancia. Volver con F7 y recrear la escena inicia otra sesión. No hay guardado, récords, créditos ni campaña persistente: el futuro gestor debe conservar o persistir RoundScore y la identidad de sus participantes.
- Los bonus usan balance.json existente, sin cambiar valores. IDs de armas admitidos para bonus: barrier y tower. Fuentes externas no registradas se ignoran.
- Ver pruebas/CI y revisión de round.avi en el PR. Siguientes bloques: muros de Purga, bots y piloto; quedan libres al cerrar esta entrega.

Las entradas siguientes conservan el historial.

## 2026-11-05 · Codex · Barrera con reserva de segmentos (PUR-022)

Rama `feat/PUR-022-barrier` desde main después del PR #9. Mantener L / Ctrl / botón X del mando activa la estela; el HUD muestra energía. No se cambian consumo, regeneración, altura ni duración originales.

- BarrierWeapon consume InputFrame.barrier: energía por stats, 30/s, regeneración 10/s tras 1.5 s de soltar/bloquear. Mantener el botón con energía agotada no regenera. Activar rompe el escudo salvo dentro de zona franca.
- Reserva de 96 segmentos por Runner, creada en ready. Sin instanciar segmentos durante juego; saturación no sustituye segmentos vivos. Cada segmento vive 3.5 s, queda fijo en mundo y mide 1.2 m de alto en suelo plano. En pendientes la caja cubre el desnivel.
- Colisión sólida en layer barrier, con excepción para su dueño. Runner resuelve daño letal tras move_and_slide; consulta adicional detecta rivales ya superpuestos. Se puede saltar por encima del volumen y bloquea hitscan. La estela persiste al morir el dueño y conserva atribución hasta caducar; reset manual limpia su reserva.
- Zona franca bloquea emisión. Una intersección con su volumen disipa el segmento completo, aun si ambos extremos quedan fuera. Se usa envolvente conservadora en coordenadas de la zona: puede disipar antes en bordes diagonales, nunca conservar un segmento que la cruza.
- Parámetros técnicos añadidos al balance: ancho 0.12 m, intervalo nominal 0.05 s, reserva 96, salida trasera 1.2 m y corte de continuidad 6 m para teletransportes. Las pausas congelan vida y energía.
- CI agrega barrier.avi: emisor avanza con cámara mirando atrás; perseguidor cruza la estela. Validación local: suite previa de 85 pruebas correcta; las 11 pruebas finales de barrera (137 aserciones) pasan, además del lint. Importación y paquete aislado verificados. Resultado completo de CI y revisión visual en el PR. No se certifica rendimiento con ocho Runners en hardware real.
- Próximo: playtest de feel/barrera, muros de Purga, bots y puntaje (bonus de barrera aún no se concede: el sistema de score sigue pendiente). Se cierra la dependencia funcional de disipación de PUR-031; arte/efectos siguen siendo greybox. No hay tareas reservadas al finalizar.

Las entradas siguientes conservan el historial.

## 2026-11-05 · Codex · Zona franca espacial (PUR-031)

Rama `feat/PUR-031-safe-zone` desde main tras PR #8 integrado. Volumen cilíndrico visible alrededor del portal en F7; consulta geométrica inmediata al disparar/recibir daño, sin esperar señales de solapamiento de física.

- `SafeZone` sigue `round.hub_safe_mode`: always / round_start / off. round_start protege intro/cuenta y los primeros 10 s de PLAYING; el reloj del gestor conserva la pausa. Sin gestor, round_start permanece inactivo.
- `HealthComponent.in_safe_zone` combina la bandera manual existente con los volúmenes activos. Los volúmenes se consultan por posición actual: reset, teletransporte, salida y eliminación de una zona no dejan estados obsoletos. Solapamientos suman protección.
- El punto de referencia es el origen del Runner (centro de la huella), no el casco completo. Radio y altura usan coordenadas locales, admiten transformación del volumen. Valores por defecto: radio 20 m y altura 12 m; el sandbox usa radio 7 m para conservar el combate fuera del portal. No es el Área 0 completa del dominio final.
- Dentro no hay daño normal ni láser, hacia dentro o hacia fuera. Disparar estando bloqueado no rompe el escudo de aparición; salir restaura disparo. PURGE sigue siendo letal. HUD indica protección y excepción de Purga.
- PUR-031 queda pendiente de disipar segmentos de barrera, porque PUR-022 todavía no implementa esos segmentos. Las futuras armas deben respetar la misma propiedad de salud antes de disparar.
- Validación local: 76 pruebas / 417 aserciones, lint, importación y exportación/arranque PCK correctos. CI y revisión visual en el PR. Próximos bloques: barrera, muros de Purga, bots y pulido del portal. No hay tareas reservadas al finalizar.

Las entradas siguientes conservan el historial.

## 2026-11-04 · Codex · Portal selectivo y ascenso de ensayo (PUR-033)

Rama `feat/round-portal` desde main, después de PR #7 integrado. Portal en `(0, 0, 15)`, a la derecha del punto de inicio de F7; podio de Ø 10 m, anillo del color del jugador cuando cumple cuota.

- Cada Runner con cuota recibe una excepción de colisión propia; los demás siguen bloqueados. Solo PLAYING/PURGE y Runners vivos pueden entrar.
- Entrada real por Area3D: bloquea control, apaga láser y retira al Runner de los blancos. Ascenso de 3 s por túnel octogonal con cámara inferior y fundido; emite una sola vez `runner_escaped` con el reloj capturado al entrar.
- En este ensayo, la salida del jugador termina en RESULTS. Enter reinicia en la ronda siguiente; se restauran grupo, colisión y cámara, y se revocan los permisos antiguos. Esc pausa el ascenso; F7 vuelve a práctica. Durante ascenso se bloquean reset/selección/finalización manual.
- PURGE permite conducir hasta el portal, pero desactiva reaparición; todavía no hay muros de Purga. No confundir esto con una ronda completa/campaña.
- Parámetros: `portal.ascent_s=3` cumple diseño; `portal.ascent_height_m=12` es altura visual del prototipo. No cambia cuota, daño ni duración de ronda.
- CI graba 35 s: combate, cuota, conducción al portal y ascenso mediante InputFrame real. Resultados de pruebas y revisión visual en el PR.
- Pendientes para Opus: playtest/cámara y arte final del túnel; zona franca física, barrera, muros de Purga, bots y puntaje. El estado de acceso es por participante, la presentación usa un único observador local. No hay tareas reservadas al terminar.

Las entradas siguientes conservan el historial.

## 2026-11-04 · Codex · Cuotas conectadas a las bajas

PR #6 integrado en main tras CI correcta (merge `d93eec0`). Esta entrega parte de ese main en `feat/round-quota`.

- RoundProgress, hijo de RoundManager, registra participantes explícitos y consume `runner_destroyed`. Cuenta la atribución decidida por HealthComponent; no recalcula el atacante.
- Cada vida tiene un identificador creciente en HealthComponent; una muerte cuenta como máximo una vez, incluso si se repite la señal. Reset manual y respawn generan una nueva vida. No hay crédito retroactivo de muertes sin atribución.
- Bajas de PLAYING/PURGE suman; intro/cuenta/resultados, suicidio, mercy kill y participantes ajenos no suman. La muerte propia no borra la cuota; una nueva intro sí reinicia el progreso.
- F7 muestra bajas/cuota y CUOTA CUMPLIDA; `quota_reached` sale una vez al cruzar el umbral. El futuro portal puede consultar `has_quota(runner)`. Cumplir cuota no termina la ronda automáticamente.
- CI genera 30 s de combate en el ensayo de ronda para mostrar el progreso. Validación local: 64 pruebas; suite completa con 355 aserciones más una aserción de suicidio añadida y verificada en los 7 tests de cuotas (26 aserciones). Lint y paquete aislado correctos. CI final en el PR.
- Pendientes: portal sólido/selectivo y ascenso PUR-033, barrera PUR-022, zona franca física, muros de Purga y bots. No se implementa puntaje de campaña ni se declara cerrado PUR-033. Ninguna tarea reservada al finalizar.

Las entradas siguientes son históricas.

## 2026-11-04 · Codex · PUR-030: gestor de ronda y ensayo F7

Rama `feat/PUR-030-round-manager`, desde `main`. Implementado el ciclo LOADING → INTRO → COUNTDOWN → PLAYING → PURGE → RESULTS, reloj y fórmula de cuota. Ensayo F7 separado de la práctica. Validación local: 57 pruebas / 330 aserciones, lint, importación y PCK aislado correctos. CI y captura de 10 s de intro/cuenta/inicio en el PR.

- Intro de 4 s existente; se explicita una cuenta inicial de 3 s en `round.countdown_s`. Los 300 s de juego empiezan después. No cambian cuotas ni duración de juego.
- `begin(domain, round)` valida D1–8/R1–3; `finish(result)` es responsabilidad del nivel. No termina automáticamente por alcanzar cuota ni inventa duración de Purga.
- El ensayo bloquea conducción antes del inicio y después del reloj; Enter termina manualmente / inicia la siguiente ronda. F7 vuelve a práctica. No representa una campaña completa.
- Sin muros de Purga, portal, puntaje ni seguimiento de cuotas por jugador; cuota solo informativa. Respawn sigue siendo el de práctica y se desactiva al llegar a Purga.
- Siguiente bloque libre: PUR-022 barrera o integración de cuota/portal con RoundManager. Mantener el playtest físico pendiente. No hay tareas reservadas al finalizar esta entrega.

Las entradas siguientes conservan el historial.

## 2026-11-04 · Codex · Integración en main y video comprobado

**Estado vigente:** todo el prototipo quedó integrado en `main` mediante [PR #5](https://github.com/Eltiokarma/Deathdrome-Concepto/pull/5), merge `74037d0ed7890b1ce03ee805c32f48e8ddc8530b`. Incluye las entregas #1–#4 y práctica continua. Las instrucciones antiguas de integrar la cadena quedan reemplazadas por esta entrada. No hay tareas reservadas.

- [CI del código integrado](https://github.com/Eltiokarma/Deathdrome-Concepto/actions/runs/41934549623): correcta en datos, lint, importación Godot, GUT, exportación y arranque de PCK aislado. Validación local: **50 pruebas / 269 aserciones**.
- Video real de Godot de 15 segundos descargado y revisado: destrucción del blanco, cuenta atrás, reaparición con escudo y daño después de terminar la protección. Disponible en el artefacto `combat-prototype-preview` de esa ejecución.
- Para continuar: partir de `main` actualizado (`git switch main` y `git pull --ff-only` con árbol limpio); usar Godot **4.6.3**, preparar datos con `python3 scripts/prepare_data.py` y abrir `game/project.godot` / F5. Consultar README para instalación de GUT y comandos de validación; controles en `docs/11_CONDUCCION.md`.
- Para Opus/Claude: primero playtest de conducción/cámara y mando físico; después escoger un bloque acotado, barrera PUR-022 o RoundManager, y anotar la reserva antes de modificarlo.
- Límites: greybox, blanco estacionario y respawn de práctica; faltan bots, ronda, efectos finales y suspensión física completa. PracticeRespawner no sustituye el sistema de ronda. No se certifican rendimiento en GPU integrada ni mando físico mediante CI.

Las entradas siguientes son históricas; prevalece esta sección.

## 2026-11-04 · Codex · Práctica continua y robustez del daño

**Rama:** `feat/practice-respawn`, basada en PR #4. Conservar el orden de revisión e integración de los PR anteriores. No hay tareas reservadas al cerrar esta entrega.

- Nuevo PracticeRespawner exclusivo del sandbox: demora/escudo desde Balance, cuenta atrás, pausa, bloqueo por ocupación y cancelación al reiniciar manualmente. Emite `runner_respawned` una vez por ciclo. No implementa respawn de ronda/Purga.
- Salud rechaza datos de daño y tiempos no finitos. Estado de muerte fijado antes de llamar listeners de daño para evitar una segunda muerte reentrante.
- Pruebas de demora/escudo, pausa, punto ocupado, reset, entradas inválidas y callback de daño; ver PR para número final y CI. La captura de combate de CI ahora dura 15 s para mostrar destrucción, reaparición y escudo.
- La CI de PR #4 ya pasó; su video fue descargado y revisado (daño y baja visibles). Eso no sustituye revisar el video de esta rama.
- Instrucciones de uso/playtest y límites en docs/11_CONDUCCION.md. No cambian cifras de balance.
- Siguientes prioridades: revisar/integrar los PR, probar conducción/mando real, y después barrera (PUR-022) o RoundManager. No usar PracticeRespawner como sustituto del sistema de ronda.

Las entradas siguientes conservan el historial.

## 2026-11-04 · Codex · Salud y láser de ensayo

**Rama:** `feat/PUR-020-021-combat`, basada en PR #3. Continúa la cadena #1 → #2 → #3 → esta entrega; sin merges automáticos.

- HealthComponent es fuente de integridad: zona franca en ambos lados, escudo, coraza, multiplicadores direccionales/stat de armas, autodaño y excepciones letales. Atribuye al último atacante válido en 5 s mediante referencia débil; entorno/autotorre conservan la atribución vigente. Emite daño/destrucción en EventBus; no modifica puntaje/cuota.
- LaserWeapon: 8 Hz, cono ±15°, alcance 60 m, selección por menor ángulo, desempate por distancia, rayo de visión que respeta mundo/barreras, rampa sobre el mismo blanco y reinicio tras 0,4 s. Trazo y triángulo visuales de prototipo.
- Sandbox: blanco estacionario, integridad y contador de bajas de ensayo. Clic/J/RB dispara; R reinicia ambos. `--combat-preview` dispara InputFrame real para video de CI.
- Aclaradas en docs/02 dos reglas: barrera ignora escudo/coraza salvo zona franca; TTK continuo no equivale a instantes discretos de disparo. Roadmap ajusta únicamente la tolerancia del test discreto; números de balance intactos.
- Las protecciones están implementadas como estado del componente: todavía no hay pickups, volúmenes de zona franca, respawn de ronda ni StatusEffects. Purga/barrera solo tienen reglas de daño; sus emisores no existen aún.
- El contador de bajas del sandbox no es puntuación/campaña. El blanco desaparece al destruirse y se restaura manualmente; efectos de explosión/piloto quedan pendientes.
- Validación y video: ver discusión del PR. Revisión siguiente: integración de los PR, feel de conducción, y PUR-022 (barrera) o ronda/respawn. Ningún bloque queda reservado por Codex al terminar.

Las secciones siguientes son históricas.

## 2026-11-04 · Codex · Primer Runner manejable

**Rama:** `feat/PUR-003-014-driving`, basada en PR #2. PR apilado: revisar/integrar en orden #1 → #2 → esta entrega, retargeteando las bases después. No quedan bloques reservados por Codex al terminar.

### Implementado
- PUR-003: enums, DamageInfo y las señales tipadas de EventBus. Contratos; no daño ni ronda todavía.
- PUR-010: InputFrame saneado, PlayerInput, acciones de teclado/mando en project.godot. El Runner no lee Input directamente.
- PUR-011/012/013: CharacterBody3D con aceleración/freno, giro, agarre lateral, cuatro sondas de suelo, stats derivados y salto de 2,5 m con recarga. F2 selecciona cualquiera de los ocho; F3 muestra stats.
- PUR-014: cámara cercana/lejana/cabina, mirar atrás y SpringArm con barrido de esfera. Reinicio R y pausa Esc en el sandbox.
- Escena principal ahora `driving_sandbox.tscn`; la arena orbital original sigue intacta y accesible por F6.

### Límites y pruebas
- `docs/11_CONDUCCION.md` documenta controles, parámetros nuevos, pruebas y playtest pendiente.
- Las cuatro sondas inclinan la malla; no constituyen suspensión física del casco. PUR-011 queda como prototipo, pendiente de feel y suspensión completa.
- Las pruebas cubren movimiento y colisiones reales, salto, rampa/cornisa, cámara, InputMap, teclado + mando sintético y pausa. Ver discusión del PR para resultado final de CI y video.
- No afirmar soporte de mando físico o rendimiento en GPU integrada sin probar ese hardware.
- Las acciones de armas/radar están preparadas, pero no implementan combate/radar. Salud es solo el valor inicial de stats.
- Próximo bloque sugerido: revisión de conducción con Opus; luego PUR-020 (HealthComponent/daño) y PUR-021 (láser), o PUR-015 para retro-render.

Las entradas siguientes son históricas; prevalece esta sección.

## 2026-11-04 · Codex · Balance, pruebas y arena

**Rama:** `feat/PUR-002-005-foundations`, basada en `feat/PUR-001-godot-foundation` (PR #1). Entrega pendiente de revisión; integrar primero PR #1 o conservar su base al reorganizar los PR.

### Implementado
- **PUR-002:** autoload Balance y catálogo validado; getters tipados y stats de los ocho Runners, con instantáneas que no alteran el catálogo. Claves obligatorias/tipos en `game/core/balance_schema.json`; datos faltantes/malformados detienen el arranque con error explícito.
- **PUR-004:** GUT 9.6.1 fijado a commit, lint solo de nuestro código, CI con Godot 4.6.3 y prueba de PCK aislado. Badge de CI y comandos en README.
- **PUR-005:** escena greybox como escena principal, luz y cámara orbital de inspección; no es cámara de Runner. Dimensiones y pendientes verificadas por consultas físicas.
- JSON fuente en raíz; `prepare_data.py` genera las copias exportables. `lock_reference_weapons=3` hace explícita la referencia de la fórmula de fijación; no modifica los valores derivados.

### Verificación y pendientes
- GUT cubre tablas de los ocho Runners, getters, datos inválidos, aislamiento de las instantáneas, recarga fallida, geometría y colisiones.
- Apertura y ejecución headless, lint y paquete PCK aislado comprobados localmente. Resultado final de CI y vista de arena: ver discusión del PR.
- **PUR-005 no se declara cerrado:** falta medir >120 fps en una GPU integrada concreta y el playtest con el futuro Runner. No inferir rendimiento del render por software de CI.
- PUR-003 sigue pendiente. Definir contratos Runner/DamageInfo con gameplay antes de declarar señales tipadas que los referencien.
- Tras integrar: PUR-003 → PUR-010 → PUR-011 para llegar a conducción. Codex no reserva esos bloques.
- No se sembraron issues en masa. No hay armas, bots, ronda ni combate implementados.

Las secciones siguientes conservan el historial; prevalece la entrada más reciente.

## 2026-11-03 · Codex · PUR-001 listo para revisión

**Rama:** `feat/PUR-001-godot-foundation`. **Estado:** implementado y validado en headless; pendiente de revisión e integración. Este bloque no está disponible para otra implementación.

### Cambios
- Proyecto `game/project.godot` con Godot **4.6.3.stable** (edición estándar), renderer Compatibility y nueve capas de física según arquitectura §7.
- Carpetas de arquitectura §2 con `.gitkeep`; incluida `levels/_test/` para PUR-005.
- README con versión exacta y comando de apertura. El campo de features de Godot declara 4.6; la revisión 4.6.3 queda documentada, no bloqueada automáticamente.
- Exclusiones de exportaciones y builds dentro de `game/`.

### Verificación realizada
- `godot --version`: `4.6.3.stable.official.7d41c59c4`.
- `godot --headless --editor --path game --quit`: salida 0, sin errores.
- Comprobación temporal con ProjectSettings dentro del motor: coinciden los nueve nombres de capas y `gl_compatibility`, salida 0.
- `git check-ignore`: excluye `game/.godot/`, builds y exportaciones de raíz y de `game/`.
- No se ha probado la ventana gráfica, rendimiento GPU ni exportación. CI se revisará en el PR.

### Para Claude
- Revisar/integrar este PR antes de partir de PUR-001; quedan libres PUR-002, PUR-003 y PUR-005 tras integración. Ninguno está tomado por Codex.
- No se han creado escenas, autoloads vacíos ni gameplay. F5 todavía no tiene escena principal; PUR-005 aporta la arena.
- **Atención para PUR-002:** `data/` vive fuera de `game/` y por tanto fuera de `res://`. Resolver carga y empaquetado para las exportaciones manteniendo los JSON de raíz como fuente de verdad; no asumir que `res://data/` existe.
- Mantener las pruebas GUT/CI headless completas dentro de PUR-004.

Las entradas siguientes son históricas; el estado vigente es el de esta sección.

## 2026-11-03 · Codex · Importación inicial

**Estado:** preparación documental terminada; ningún bloque de implementación reservado por Codex.

### Hecho

- Importado el contenido de `purga-docs.zip` a la raíz del repositorio, sin la carpeta envolvente `purga/`.
- Corregida la URL de clonación y el directorio del README para `Eltiokarma/Deathdrome-Concepto`.
- Ejecutado `python3 scripts/validate_data.py`: pasa, 8 Runners y TTK de referencia de 4,67 s.
- Conservados los documentos de diseño y los datos de balance del ZIP.

### Siguiente bloque disponible

**PUR-001 — Crear proyecto Godot y estructura de carpetas.** Fijar primero una versión exacta de Godot; seguir `docs/07_ARQUITECTURA.md` y los criterios de `docs/08_ROADMAP.md`. Entregar por rama y PR. No considerar completado hasta comprobar apertura del proyecto y las nueve capas de física.

### Pendientes y límites de esta entrega

- No hay proyecto Godot ni pruebas de jugabilidad todavía.
- La comprobación local valida los datos existentes; no certifica toda la coherencia documental ni la robustez del validador frente a datos malformados.
- El workflow de CI se importa tal como viene; verificar su ejecución en GitHub antes de dar CI por confirmada.
- No se ha ejecutado `scripts/seed_github.sh`: no se han creado masivamente issues ni milestones.
- La configuración `.gdlintrc` mencionada en CONTRIBUTING aún no está incluida en el ZIP.

### Cómo relevamos tareas

1. Leer esta nota y la última versión de la rama principal antes de editar.
2. Anotar el bloque tomado, agente, rama y archivos previstos. Trabajar en un bloque pequeño por entrega.
3. Al terminar, dejar cambios, pruebas realmente ejecutadas, pendientes y commit o PR.
4. Si el otro agente ya tomó el mismo bloque, elegir otro o coordinar con Gerson antes de duplicar cambios.

Esta nota es el canal de relevo dentro del repositorio; no implica que el otro agente ya la haya leído.

