# Dominio 1 · Penal Altiplano

## Concepto (2 líneas)
Prisión de la meseta: hormigón, acero azul y señalética verde.
Cuatro patios cubiertos enseñan conducción, salto, cobertura y regreso al portal.

## Modificador
Ninguno. Tutorial implícito según [diseño de dominios](../04_DOMINIOS_Y_NIVELES.md).
**Estado: PUR-070 rev. 4 (2026-11-06), escala oficial.** Gerson adoptó la escala ×6 en largo para salas y conexiones (×3 para el hub) y subió láser (150 m) y Purga (10 m/s). El hub, el podio y la sala 1 están construidos como greybox en `game/levels/domain_01/` y verificados con física real. Las secciones «Base histórica» describen la escala ×1 anterior y solo sirven de referencia. Las salas 2–4 siguen siendo solo envolventes.

## Escala oficial (rev. 4)

![Sala 1 del Penal Altiplano, escala oficial](img/01_penal_altiplano.svg)

| Elemento | Medida |
|---|---|
| Hub | Ø120 m, techo 6 m, óculo Ø12 sobre el portal; podio y rampas del podio sin cambios; spawns a r = 9.5 m (ver «Hub y podio») |
| Conexiones | 84 m de largo, 8 m de ancho, 5 m de alto; compuertas de 8 × 5 m |
| Sala 1 | 216 × 216 m, techo 12 m; centro a 252 m del centro del hub |
| Rampas interiores | 9 m de desarrollo, 3 m de subida (18.4°) |

Interior de la sala 1, en coordenadas locales (u = X del mundo, d = metros desde la entrada hacia el fondo). Las listas exactas están en las constantes `LARGE_*` de `penal_altiplano_greybox.gd`.

| Zona (d) | Contenido |
|---|---|
| Entrada (0–24) | Deflector de 18 × 2 m a 8 m de la entrada; rampas a las pasarelas oeste y este en las esquinas |
| Campo de pilares (32–78) | Pilares de 4 × 4 m cada 14 m en 4 filas, con calles rectas de 10 m |
| Banda central (85–143) | Plataforma de 40 × 40 m a +3 m con cuatro rampas; seis muros bajos de 1.2 m (saltables); cuatro bloques de 4 × 4 m |
| Cámaras del fondo (150–204) | Muro a techo con tres huecos de 16 m; dos tabiques con paso de 16 m; un bloque por cámara |
| Perímetro | Pasarelas de 12 m de ancho a +3 m en los muros oeste, este y norte; rampas de bajada desde la norte |

**Reservas de diseño**, sin comportamiento hasta que existan sus sistemas:
- 6 torres (T1–T6);
- 12 pickups de arma (M1–M12; desde 2026-12-17, antes 6), dos de ellos en altura; los pares dan onda de choque y los impares misil;
- 2 orbes de salud (H1–H2).

### Verificación (greybox, `tests/test_domain_01_greybox.gd`)

| Comprobación | Resultado |
|---|---|
| Dimensiones | Hub Ø120 m, conexión de 84 m y sala de 216 m, comprobados en la escena |
| Alturas y pendientes | Pasarelas y plataforma a 3 m; rampas a 18.4° |
| Techos | Sala 12 m, con 9 m libres sobre las pasarelas; óculo libre sobre el portal |
| Spawns | Casco + 0.2 m sin tocar rampas ni podio |
| Reservas ocultas | Ningún rayo desde 240 puntos del hub, a 0.5 m ni a 3.2 m, alcanza las 14 reservas |
| Recta libre más larga (0.5 m) | **219.5 m**, bajo el límite de 225 m (1.5 × láser). Con pilares de 2 m daba 241 m: por eso son de 4 × 4 m |
| Rutas (piloto automático, Amaru) | **A:** entrada → pasarela oeste → pasarela norte → cámaras → plataforma central → pilares → portal, en 52 s. **B:** entrada → pilares (calle este) → muros bajos → cámaras → oeste → portal, en 43 s. Sala 1 a 7.1 s del spawn |

**Pendiente:**
- playtest humano de la escala, sobre todo cuántos encuentros hay con 8 Runners;
- disparo saltando sobre el podio;
- torres reales, bots y rendimiento con ocho Runners en salas de 216 m.

## Patios (2026-12-25, pedido de Karma)

![Plano con salas, patios y enlaces](img/01_penal_altiplano_enlaces.svg)

Cuatro patios de 128 × 128 m, uno por esquina, cierran la cruz en un anillo. Suman un tercio más de piso y llevan el Dominio de cinco lugares a nueve.

**Por qué sumar lugares y no estirar salas.** Cruzar una sala ya toma unos 9 s. Con ocho motos, más metros en la misma sala la dejan más vacía. Lo que faltaba era por dónde ir: pasar de una sala a la vecina obligaba a volver por el hub (unos 550 m, 22 s) o a usar el portal del fondo. Por el patio son unos 160 m, 6 o 7 s. Los portales unen los fondos; los patios, los frentes.

| Patio | Une | Aquí… | Qué se hace | Hito |
|---|---|---|---|---|
| 5 · Cancha | 1–2 | juegan cuando los dejan | Saltar de campo a campo sobre el muro de media cancha; tribuna a +3 | Torre de luz y marcador |
| 6 · Tanque | 2–3 | se reparte el agua | Pasar por debajo del tanque y del acueducto; ir por encima a +3 | Tanque de agua |
| 7 · Horno | 3–4 | se quema lo que sobra | Derrapar alrededor de la chimenea | Chimenea de 37 m, con humo |
| 8 · Andenes | 4–1 | siembran para comer | Subir terrazas de +3 y +6 | Chullpa |

- **Apertura:** un patio está abierto si lo están sus dos salas. Ronda 1, el 5; ronda 2, también el 6; ronda 3, los cuatro. No hay número nuevo en el balance.
- **Puertas:** de 16 × 8 m, con el número de la sala de destino encima. En la sala 1 se pasa también por la pasarela. Un deflector y dos alas de 12 m evitan que una recta cruce dos salas.
- **Cada patio lleva** 2 torres, 4 puntos de arma y 1 orbe de salud.
- **Purga:** el frente del patio es una escuadra que llega a cada puerta a la vez que el de esa sala.
- **Techo:** se dibuja el cielo, pero la colisión sigue a 12 m, como en la sala 4.
- **Salas:** cambiaron los muros laterales (puerta), las pasarelas laterales de la sala 1 (pasan por encima del vano), unas pantallas junto a las puertas en las salas 1, 3 y 4 y un pilar de la 4.
- **Datos:** `game/levels/domain_01/domain_patios.gd`.

**Huida de la Purga** (`test_domain_escape.gd`): un piloto parado, de espaldas a la salida, arranca a 10 s de la sirena, cuando ya perdió 20 s de aviso. Conduce con la física del juego.

| Desde | Llega al hub en | Ventaja mínima sobre el frente |
|---|---:|---:|
| Fondo de la sala 4, izquierda / derecha | 14,3 / 14,5 s | 20 / 14 m |
| Fondo de las salas 1, 2 y 3 | 8–12 s | más de 100 m |
| Rincón de cada patio | 9–10 s | más de 140 m |

## Arte (2026-12-25)

Va encima de la planta sin cambiar medidas, colisiones, rampas, reservas ni navegación. Lo que cuenta cada zona y cómo se hace está en [09 §3.1](../09_ARTE_Y_AUDIO.md#31-cómo-se-hace-el-arte-de-un-dominio). `--greybox` enseña las cajas.

| Zona | Triángulos | Motivo |
|---|---:|---|
| Hub | 7 920 | Cúpula de casetones con un ojo de cielo sobre el portal; basalto y bronce, avenidas con chakana |
| Corredor (×4) | 1 304 | Encofrado y piedra, tubos en el techo y filo verde: la única salida al hub |
| Sala 1 | 8 272 | Pilares numerados con capitel, tubos blancos y panel que cuenta |
| Sala 2 | 8 102 | Telar gigante, lana de colores, campanas de sodio y vitrales de la sierra |
| Sala 3 | 7 574 | Nave de caliza en gradas con el alba por la rendija; celdas con mantas |
| Sala 4 | 10 982 | Cielo abierto con malla, torre panóptica encendida, zócalo verde, patios A–D |
| Patios 5, 6, 7 y 8 | 4 756 · 9 540 · 17 206 · 6 168 | Ver [Patios](#patios-2026-12-25-pedido-de-karma) |

El techo sigue chocando a 12 m en todas las salas. La sierra, la bóveda, el cielo y la corona de la torre pasan de ahí, pero son solo dibujo. El supersalto más alto llega a 8 m, así que en juego normal nadie los toca.

**Calidad actual (26-dic-2026)**, antes y ahora desde las mismas cámaras: [hub y salas](img/01_calidad_hub_salas.jpg) · [patios](img/01_calidad_patios.jpg) · [objetos y efectos](img/01_calidad_objetos.jpg) · [las nueve zonas en gris y sin letreros](img/01_zonas_en_gris.jpg).

Primera versión del arte contra las cajas (`art/domain_01/cameras.json`): [hub](img/01_arte_hub.jpg) · [sala 1](img/01_arte_sala1.jpg) · [sala 2](img/01_arte_sala2.jpg) · [sala 3](img/01_arte_sala3.jpg) · [sala 4](img/01_arte_sala4.jpg) · [puertas a los patios](img/01_puertas_patios.jpg) · [cajas, torre y portales](img/01_props.jpg) · [todo el Dominio](img/01_ampliacion.jpg). Los patios son nuevos: [así se ven](img/01_arte_patios.jpg).

## Salas 2–4 (escala oficial, 2026-11-06)

Mismo formato que la sala 1: 216 × 216 m, techo de 12 m, deflector de 18 × 2 m a 8 m de la entrada, plataformas a +3 m con rampas de 9 m (18.4°). Coordenadas locales: u a la derecha mirando desde el hub, d desde la entrada. Las listas exactas están en `LARGE_ROOMS` de `penal_altiplano_greybox.gd`. Las compuertas por ronda (R1: 1–2 / R2: +3 / R3: +4) todavía no existen (PUR-036): en el greybox las cuatro salas están abiertas.

| Sala | Abre | Identidad | Altura | Coberturas | Reservas |
|---|---|---|---|---|---|
| 2 · Taller | R1 | Anillo elevado de 120 × 120 m (12 m de ancho) con huecos a ras de suelo en sus cuatro lados; máquinas (bloques de 6 × 6 m) alrededor | Anillo +3 m, 4 rampas exteriores | 13 pilares interiores del anillo, 11 bloques perimetrales, 2 muros bajos | 4 T, 10 M (2 en el anillo), 2 H |
| 3 · Galería | R2 | Dos plataformas laterales de 60 × 96 m unidas por una galería central de columnas; canales de 8 m junto a los muros | 2 plataformas +3 m, 6 rampas | 23 pilares en la galería, 3 bloques centrales, 2 muros bajos, 3 bloques al fondo | 4 T, 10 M (2 en altura), 2 H |
| 4 · Patio de vigilancia | R3 | Cruz de muros unida a una torre central de 24 × 24 m que divide cuatro patios. Se pasa entre patios por portones de 16 m junto a los muros laterales y por pasos de 9 m al pie de las rampas de la torre | Torre +3 m, 2 rampas | 18 pilares, 12 muros bajos alternados (horizontales y verticales) | 4 T, 10 M (1 en la torre), 2 H |

![Sala 2 · Taller](img/01_penal_altiplano_sala2.svg)
![Sala 3 · Galería](img/01_penal_altiplano_sala3.svg)
![Sala 4 · Patio de vigilancia](img/01_penal_altiplano_sala4.svg)

### Verificación de las salas 2–4

| Comprobación | Resultado |
|---|---|
| Recta libre más larga (barrido 3D de todo el dominio) | **220.5 m** ≤ 225 m. Por sala, en 2D: sala 2 221.6 m, sala 3 221.6 m, sala 4 218.3 m |
| Reservas ocultas desde el hub | Las 68 del dominio (47 antes de doblar las armas el 2026-12-17) |
| Pickups sobre piso libre (prueba) | Cada pickup apoya en su piso, sin muros a 1 m y a más de 8 m de cualquier otro |
| Contenido mínimo por sala (prueba) | 4–6 torres, ≥ 5 secundarias, ≥ 2 orbes de salud, zona de altura, ≥ 12 pilares |
| Rutas de piloto automático (Amaru) | Sala 2: 45 s · Sala 3: 50 s · Sala 4: 39 s. Las tres suben a altura y vuelven al portal; la sala correspondiente queda a 7.1 s del spawn |

**Cómo se diseñaron:** se iteró la planta con un cálculo 2D de rectas libres. Algunas coberturas se colocaron automáticamente en el punto medio de la recta más larga, siempre a ≥ 5 m de otros obstáculos y a ≥ 6 m de las rutas: 1 en la sala 2, 9 en la sala 3 y 2 en la sala 4. En la sala 4 no bastaba con pilares: hubo que unir la cruz de muros a la torre y llevar los portones junto a los muros laterales.

**Pendiente:**
- **Roces:** las rutas aún rozan el marco de la puerta al salir de cada sala.
- **Juego real:** compuertas por ronda, Purga por salas, bots y playtest de escala.

## Niveles de altura (2026-11-06, pedido de Gerson)

Cada sala tiene tres niveles:
- **suelo;**
- **+3 m:** pasarelas, anillo, plataformas o torre;
- **+6 m:** miradores sobre el nivel +3.

Todas las rampas suben 3 m en 9 m (18.4°). Las que llevan a un mirador arrancan a +3 m (quinto valor de la rampa en `LARGE_RAMPS` / `LARGE_ROOMS`). Los miradores están en `LARGE_DECKS` / `"decks"`.

| Sala | Miradores (+6 m) | Rampas nuevas |
|---|---|---|
| 1 | Dos sobre la pasarela norte (u ±12…24) y uno de 12 × 14 m sobre la plataforma central, en el camino de la ruta A | Suelo → pasarelas oeste y este a mitad de sala; pasarela norte → miradores; plataforma → mirador central |
| 2 | Tres esquinas del anillo (NO, NE, SE) | Cuatro rampas interiores del hueco del anillo al anillo; anillo → miradores |
| 3 | Uno sobre cada plataforma lateral (16 × 48 m) | Plataforma → mirador |
| 4 | Dos sobre los puestos de vigilancia de las esquinas del fondo (nuevos, +3 m) | Suelo → puesto → mirador, en línea |

**Verificado:**
- Cada mirador está a 6 m y cada rampa es continua de su base a su cima (prueba por sala).
- La ruta A cruza el mirador central.
- Las cinco rutas siguen completas, la recta libre máxima sigue en 220.5 m y las reservas siguen ocultas.

## Puentes, túneles y rampas de salto (2026-11-06, pedido de Gerson)

«Son como motos con poderes»: el nivel debe premiar el salto y el movimiento en tres dimensiones. Elementos nuevos del greybox:

- **Losas** (`slabs`, `LARGE_SLABS`): puentes y techos de túnel de 0.5 m de grosor. Por debajo se puede circular: en losas a +3 quedan 2.5 m libres; un Runner mide 0.7 m, pero ahí no se puede saltar.
- **Rampas de salto** (`kickers`): 1.5 m en 3.5 m (23°), en naranja. Lanzar desde una rampa de salto y pulsar salto en el labio sube a un Runner a +3 sin rampa, con 0.7 s de vuelo. Solo con la rampa, sin saltar, no llega: el salto es parte del poder.

| Sala | Puentes | Túneles | Rampas de salto |
|---|---|---|---|
| 1 | Plataforma central ↔ pasarelas oeste y este a +3 (d 120…128); entre los miradores norte a +6 | Bajo los puentes (paso de 2.5 m) | — |
| 2 | Cruza el hueco del anillo a +3 (u −60…60, d 104…116) y une los lados del anillo | Los pasos laterales del anillo quedan bajo el puente | Dos, desde la banda exterior al anillo |
| 3 | — | Uno bajo cada plataforma lateral, de la galería al canal (d 100…108) | — |
| 4 | — | — | Cuatro, desde los patios a la torre central |

**Verificado:**
- **Geometría (prueba):** cada losa está a su altura y deja paso por debajo; cada rampa de salto tiene 23°.
- **Rutas del piloto automático:**
  - `1p` cruza el puente a +3;
  - `2s` salta al anillo, recorre el puente y pasa por debajo de él;
  - `3t` atraviesa el túnel;
  - `4s` salta a la torre.
- **Lo anterior se mantiene:** las rutas previas siguen completas, la recta libre máxima no cambia y las reservas siguen ocultas.

## Secciones antigravedad y botones (2026-12-22, pedido de Gerson)

Pedido: «interconectar más cada área, con portales, botones de secciones antigravedad». Los portales de enlace tienen su propia sección; aquí van las secciones antigravedad, que unen los tres niveles de cada sala.

**Qué son.** Una sección (`AntigravZone`) es una caja apoyada en el suelo que llega hasta +6 m, la altura de los miradores. Apagada es solo una marca violeta en el piso. Su botón (`ZoneButton`) es una placa a ras de suelo con una baliza: al pisarla con un Runner vivo, la sección se enciende 15 s y la placa queda después 20 s en enfriamiento. El piloto a pie y los disparos no la pulsan, y pasar volando por encima tampoco.

**Qué hacen.** Dentro de una sección encendida la gravedad se multiplica por 0.15. No empuja hacia arriba: quien rueda sigue en el suelo. El impulso del salto no cambia, así que saltar dentro es un supersalto. Por encima de +6 m la gravedad vuelve a ser la normal; por eso el apogeo se queda lejos del techo de 12 m. Planear dentro limita la caída a la mitad (1.25 m/s en vez de 2.5 m/s). Al salir, o cuando la sección se apaga, la velocidad no cambia: solo vuelve la aceleración normal.

**Cómo se leen.** La placa pulsa en violeta cuando está lista; activa se pone casi blanca y su rótulo cuenta los segundos; en enfriamiento se apaga y cuenta lo que falta. La sección encendida se ve como un volumen translúcido con motas que suben. Quien pisa la placa recibe el mensaje central «ANTIGRAVEDAD · 15 s», y encender y apagar suenan en el sitio (`EventBus.antigrav_started` / `antigrav_ended`). Una ronda nueva apaga todas las secciones y deja las placas listas.

| Valor (`data/balance.json`) | |
|---|---:|
| `antigrav.gravity_mult` | 0.15 |
| `antigrav.ceiling_m` (cota hasta la que actúa) | 6 |
| `antigrav.glide_fall_mult` | 0.5 |
| `antigrav.active_s` | 15 |
| `antigrav.cooldown_s` | 20 |
| `antigrav.button_radius_m` | 2.2 |

**Alturas y alcances medidos** (física real, salto de 10 m/s):

| Medida | Salto normal | Supersalto |
|---|---:|---:|
| Apogeo desde el suelo | 2.5 m | 7.5 m |
| Cota del apogeo saltando desde el nivel +3 | 5.5 m | 8.0 m |
| Tiempo en el aire | 1.0 s | 2.1 s |
| Tiempo por encima de +6 m | — | 0.78 s (de 0.67 a 1.45 s tras saltar) |
| Alcance a velocidad punta, sin planear | 21–28 m | 45–52 m |
| Alcance a velocidad punta, planeando | — | 91–107 m |

**Dónde están** (`DomainAntigrav.SECTIONS`, coordenadas locales u, d). Cada sala tiene una sección «A» pegada a una estructura elevada y una «B» que es un corredor de vuelo. No hay ninguna en el hub ni en la franja lateral del fondo (|u| ≥ 80, d 145…209), reservada a los portales de enlace.

| Sección | Caja (u, d) | Placa (u, d) | Para qué sirve | Medido (Chikchi 21 · Amaru 23.5 · Kuntur 28.5 m/s) |
|---|---|---|---|---|
| 1-A | −29…−7, 172…204 | (−18, 175) | Del suelo al mirador noroeste (+6) o a la pasarela norte | Pisar y saltar en d 177 cae en el mirador, en d 209 · 212 · 215 |
| 1-B | −4.5…4.5, 14…84 | (0, 17) | Calle central del campo de pilares: de la entrada a la plataforma central por el aire | Saltar en d 60 cae en la plataforma (+3), en d 98–103; saltar en la placa y planear llega a su rampa o a la plataforma |
| 2-A | 46…62, 15…50 | (54, 19) | Del suelo al mirador sureste del anillo (+6) | Saltar en d 21 cae en el mirador, en d 51 · 55 · 63 |
| 2-B | −48…48, 83…93 | (0, 88) | Cruza el hueco del anillo de pasarela a pasarela; la placa está en el centro y sirve a los dos lados | Desde el centro, 45–52 m: al pie de la pasarela o encima; planeando, 91–107 m, por encima del anillo |
| 3-A | 55…84, 86…99, sobre la plataforma este (+3) | (60, 92.5) | De la plataforma al mirador este (+6), al desembarcar de la rampa de la galería | Saltar en u 63 cae en el mirador, en u 89 · 92 · 98 |
| 3-B | −46…46, 143.5…150.5 | (0, 147) | Cruza la galería de plataforma a plataforma (80 m) | Desde el borde oeste, planeando, cae en la plataforma este en u 40 · 49 · 60; sin planear se queda en el suelo, a media galería |
| 4-A | −12…−4.5, 58…120 | (−8.25, 61) | Del patio suroeste a la torre central o, por encima de ella, al patio noroeste: el único paso aéreo sobre la cruz de muros | Saltar en d 64 cae en la torre (d 103–117); saltar en d 84 la sobrevuela y cae en el patio noroeste (d 127–140) |
| 4-B | 86…98, 56…144 | (92, 59) | Vuela del patio sureste al noreste a través del portón este | Saltar en la placa cae en d 108–123, ya pasado el portón; planeando, d 151–187 |

Las placas de 1-A y 2-A quedan a 29–31 m de la cara del mirador y la de 3-A, a 24 m. A velocidad punta, pisar y saltar enseguida supera los 6 m antes de la cara y los pierde ya encima del mirador. Más despacio hay que saltar más tarde, dentro de la caja.

**Verificado** (`tests/test_antigrav.gd`, 10 pruebas):
- la gravedad baja solo dentro de una sección encendida y vuelve fuera, por encima de la caja y al apagarse, sin salto de velocidad;
- dos secciones solapadas no se acumulan, y liberar una sección con Runners dentro les devuelve la gravedad normal;
- la placa enciende, dura `active_s`, enfría `cooldown_s` y no se pulsa volando ni con un Runner destruido;
- un salto real dentro de la sección pasa de 7 m y fuera se queda en 2.5 m; rodar dentro no despega al Runner;
- en el nivel, un Runner pisa la placa 2-A, salta y aterriza en el mirador de +6 m;
- las ocho placas están sobre suelo libre, y ninguna caja contiene pickups, torres, rampas, rampas de salto, muros ni pilares, ni toca la franja de los portales de enlace.

**Bots.** Desde el 2026-12-23 pisan una placa a propósito cuando la pelea a la que van cae en esa sección y la placa les queda de camino (criterio y medidas en [06 · Placas de antigravedad](../06_IA.md#placas-de-antigravedad-2026-12-23)): 1,3 placas a propósito por ronda donde antes no había ninguna, además de las que pisan al pasar. No usan el supersalto para subir a los miradores: la malla de navegación no tiene enlaces de salto. Y no está demostrado que encender la sección le dé ventaja al bot que la enciende. Antes de este cambio, en 240 s de ronda 3 con siete bots pisaron una. Con las ocho secciones encendidas a la fuerza durante la misma ronda, los bots pasaron 15 s dentro, 1 s de ellos en el aire, y ninguno se quedó parado ni flotando. Una ronda de `--bots-sim=1` termina con normalidad (10 bajas, 3 de 7 bots escapan).

**Con los portales de enlace:** doce rondas de `--bots-sim` con las dos cosas juntas, sin errores (tabla en [06 · Armas y peleas](../06_IA.md#armas-y-peleas-2026-12-22)).

**Sin verificar:** la sensación del supersalto con mando y si 15 s y 20 s son los tiempos correctos en partida. Los miradores de 12 m de fondo (2-A) se sobrevuelan si se salta tarde a más de 26 m/s.

Vista de revisión: `--antigrav-preview` (sección 2-A: placa, supersalto y aterrizaje en el mirador).

## Portales de enlace (2026-12-22, pedido de Gerson)

«Interconectar más cada área, con portales»: las salas solo se comunicaban por el hub, así que ir del fondo de una sala al fondo de la vecina eran más de 500 m y el fondo era un callejón sin salida. Ahora cada sala tiene al fondo dos **portales de enlace** (`LinkPortal`, distinto del portal de ascenso del podio) que la unen con sus dos vecinas en anillo: 1↔2, 2↔3, 3↔4 y 4↔1.

![Plano de enlaces: portales en anillo, secciones antigravedad, armas, orbes de salud y torres de fusión](img/01_penal_altiplano_enlaces.svg)

El plano se dibuja con los datos del nivel (portales, secciones antigravedad, pickups, torres y salas que abre cada ronda): `godot --headless --path game --scene res://tools/domain_plan.tscn` lo regenera y `test_domain_plan.gd` falla si el archivo queda desfasado.

Desde el 2026-12-22 dibuja también los **50 pickups** en su posición real, para juzgar sin jugar si hay armas junto a las entradas y los portales: triángulo ámbar con la punta arriba para las armas de ataque (33 desde el 2026-12-24: 15 misiles, 12 ondas de choque, 2 embestidas, 2 drenadores y 2 látigos iónicos; la sala 1 tiene una de cada arma nueva y las otras tres salas, una de las tres), con la punta abajo para las defensas (9) y cruz verde para los orbes de salud (8). Ninguna otra marca del plano es un triángulo o una cruz. La leyenda cuenta cada tipo con los datos del nivel.

Desde el 2026-12-23 dibuja las **18 torres de fusión**: un punto rojo anaranjado en su sitio y un aro con el radio real de la explosión (8 m), para ver de un vistazo qué pasillos y pickups quedan dentro. La leyenda gana una tercera fila con la torre y con el color de las estructuras (pasarelas y puentes a +3 m, miradores a +6 m, muros y bloques).

Desde el 2026-12-23 hay además **8 armas en el hub**, una sobre cada punto de aparición (cuatro misiles, dos ondas y dos defensas; reaparecen como las demás): quien aparece cae sobre la suya y sale armado. Caben en 11 px de radio, así que el plano las cuenta bajo el rótulo del hub en vez de dibujarlas. Los bots no vuelven de las salas por ellas (`BotScout.candidates`).

**Dónde están** (`PenalAltiplanoGreybox.LINK_PORTALS`, coordenadas locales u, d). El del lado u > 0 lleva a la sala siguiente y el del lado u < 0 a la anterior; los dos miran hacia el eje de la sala, de espaldas al muro lateral.

| Sala | A la sala siguiente | A la sala anterior |
|---|---|---|
| 1 | (90, 186) → sala 2 | (−90, 186) → sala 4 |
| 2 | (96, 187) → sala 3 | (−96, 187) → sala 1 |
| 3 | (96, 176) → sala 4 | (−96, 164) → sala 2 |
| 4 | (96, 160) → sala 1 | (−96, 160) → sala 3 |

La sala 3 no es simétrica a propósito: en (−96, 176) el portal se tragaba un blanco de la demo de tiro en marcha y en (96, 164) la ruta `3` del piloto automático pasaba por dentro. Al mover un portal hay que correr la batería completa: las rutas de revisión y las demos cuentan como tráfico.

**Despeje de las bocas** (`link_portals.pickup_clear_m` = 17,5 m, `tests/test_link_portal_clearance.gd`). Ningún pickup (arma, defensa u orbe de salud) ni placa de antigravedad puede estar a menos de 17,5 m del centro de una boca, medido en planta: quien va por un arma no debe aparecer en otra sala sin quererlo. El número sale de `movement` y de las fichas de los Runners: a velocidad punta, frenar a fondo son 9,1–9,4 m y girar a tope hasta salirse de la boca (3 m de radio más medio casco) son 6,9–9,6 m. Un Runner que coge el pickup yendo recto hacia la boca lo recoge 2 m antes de su centro y tiene 16,5 m hasta el borde del cilindro: le quedan al menos 0,25 s para reaccionar además de la maniobra (Kuntur, el más justo: 9,1 m de frenado + 7,1 m recorridos en 0,25 s a 28,5 m/s = 16,2 m). Con 15 m solo quedaban 0,17 s.

Al medir las cuatro salas solo incumplía el portal 2→1, en (−96, 187): tenía el arma M8 a 7 m, en (−96, 180), y el orbe H2 a 13 m, en (−96, 200), los tres en el carril de 21 m entre el muro lateral y el pilar de (−84, 180). Se movieron los dos pickups y no el portal: M8 a **(−70, 187)** (26 m de la boca) y H2 a **(−84, 202)** (19,2 m). El portal se queda porque su sitio es el bueno (esquina del fondo, de espaldas al muro, pista de salida libre) y porque moverlo cambia la ruta de los bots, el hueco de la malla y la simetría con el portal 2→3. Los pickups, en cambio, quedan mejor: M8 está ahora en la línea de salida, 14 m más allá del último puesto, así que quien llega desde la sala 1 lo recoge sin desviarse y entra armado; H2 queda detrás del pilar, fuera del carril, como el arma M9 del otro lado (17,7 m de su portal, el pickup más cercano a una boca en todo el nivel). Entre M8 y H2 hay 20,5 m. Las demás distancias mínimas: sala 1, M11 a 18,9 m del portal 1→4 y M5 a 26,7 m del 1→2; sala 3, M8 a 26,7 m y M9 a 36,5 m; sala 4, M3 a 36,5 m y H1 a 36,0 m. Ninguna placa de antigravedad está a menos de 70 m de una boca.

**Cómo se ven.** Un aro vertical de 6 m de diámetro apoyado en el suelo, con un velo translúcido, luz propia y el rótulo «→ SALA n» encima. Cada enlace tiene su color, igual en sus dos extremos: 1↔2 cian, 2↔3 magenta, 3↔4 verde lima, 4↔1 blanco. Ninguno repite un color que ya signifique otra cosa en el nivel: el violeta es de las secciones antigravedad, el mostaza de las rampas, el naranja de las rampas de salto y el rojo de las compuertas cerradas y la Purga. Apagado, el aro queda gris, sin velo ni luz, y el rótulo dice «SALA n · APAGADO». En el radar, los portales encendidos son rombos de su color (el de ascenso es un círculo); fuera de alcance solo se marcan en el borde los de la sala del jugador.

**Reglas** (números en `link_portals` de `data/balance.json`):

- **Quién pasa:** solo Runners vivos, jugador o bot. El piloto a pie y los proyectiles no pasan: el aro no tiene colisión y lo atraviesan sin efecto.
- **Salto:** entra quien toca el cilindro de entrada (radio 3 m, 5 m de alto) desde cualquier lado. Sale 6 m por delante del portal pareado, mirando hacia fuera, con la misma rapidez (mínimo 8 m/s) y a la misma altura sobre el suelo. Conserva integridad, armas y energía; suelta su fijación de misil y la cámara corta.
- **Enfriamiento:** 1,5 s por Runner, para toda la red: no rebota de vuelta.
- **Salida ocupada:** hay tres puestos de salida en fila (a 6, 9 y 12 m). Se usa el primero sin otro Runner a menos de 3 m; si los tres están ocupados no hay salto.
- **Salas cerradas:** un enlace solo está encendido si sus dos salas están abiertas en la ronda. R1: solo 1↔2. R2: 1↔2 y 2↔3. R3: los cuatro. Nadie puede entrar así en una sala cerrada.
- **Purga:** todos los portales se apagan mientras dura la Purga. Los frentes barren todas las salas a la vez desde el fondo, justo donde están los portales; un salto dejaría a un Runner delante o detrás de un frente sin haberlo recorrido. La huida sigue siendo por la compuerta hacia el hub.
- **Bots:** cada enlace encendido es un enlace de navegación con coste fijo de 20 m, de un puesto de salida al otro; apagado, la ruta vuelve a ser la del hub. La malla de navegación no entra en las bocas (deja fuera el cilindro de entrada más los 2 m del agente): una ruta que no toma el portal lo rodea, y la que lo toma acaba dentro de la boca. Al saltar, el bot recalcula su ruta.

**Verificado** (`tests/test_link_portal.gd`):

- Los ocho portales están sobre suelo libre: no tocan bloques, pilares ni rampas (cilindro del aro + 1 m), no hay pickups ni torres a menos de 6 m y un casco barrido desde la salida recorre 16 m sin tocar nada (10 m por delante del último puesto).
- El salto conserva la rapidez, respeta el mínimo, orienta al Runner hacia fuera y el `AreaTracker` lo cuenta en la sala nueva.
- No hay rebote durante el enfriamiento; con la salida ocupada usa el siguiente puesto y nunca encaja dos Runners.
- Apagados con sala cerrada (rondas 1 y 2) y durante la Purga; ni el piloto, ni un misil, ni un Runner destruido saltan.
- La estela de barrera no dibuja ningún tramo entre salas, la cámara corta y las fijaciones de misil se pierden.
- La ruta de navegación del fondo de la sala 1 al de la 2 pasa por el portal y son menos de 150 m conducidos (más de 500 m por el hub). Un bot real la sigue, cruza una sola vez y llega a su destino en la sala 2 en unos 5 s.
- La malla de navegación no llega a ninguna boca y la ruta de un lado al otro del aro la rodea (7 de las 8 bocas; la octava tiene una plataforma a un lado). Un bot real recorre el carril del muro de la sala 2, de (−96, 172) a (−96, 200), con el portal 2→1 en medio (donde estaban el arma M8 y el orbe H2 hasta que se movieron), sin saltar: pasa a 5,4 m del centro. Quitando el hueco de la malla, esas pruebas fallan y el bot salta dos veces.
- Ningún pickup ni placa de antigravedad a menos de 17,5 m de una boca (`tests/test_link_portal_clearance.gd`, sobre las tablas del nivel: también vigila las reservas que se añadan). La prueba nombra el pickup y el portal: con M8 y H2 en su sitio anterior dice «Sala 2: M8 a 7.0 m del portal 2→1 (mínimo 17.5 m)» y «Sala 2: H2 a 13.0 m del portal 2→1».
- Partidas de siete bots con `--link-portals-log` (que ahora imprime el segundo de cada salto): antes del hueco, 1 de cada 3 saltos era una vuelta por el mismo enlace en menos de 10 s, casi siempre un bot que cruzaba sin querer. Después, 68 saltos en doce rondas y 12 vueltas rápidas; detalle en [06 · Armas y peleas](../06_IA.md#armas-y-peleas-2026-12-22).

**Sin verificar:** cómo se siente el salto con un jugador humano al volante (la orientación de salida, el corte de cámara y el sonido solo se comprobaron con pruebas y capturas).

## Base histórica rev. 2–3 (escala ×1, sustituida)
Las secciones siguientes, hasta «Purga», documentan la escala anterior (sala de 36 m) y cómo se llegó a ella. El greybox todavía la construye con `--layout-scale=1 --hub-scale=1` para comparar.

Vista superior: norte = −Z, este = +X; Y vertical. Centro del hub (0,0,0).
El dibujo fija envolventes y conexiones; coberturas, desvíos interiores y navegación quedan para blockout.
No hay pasajes secundarios ni puertas de llave en esta primera versión.

| Elemento | Coordenadas / dimensiones propuestas |
|---|---|
| Hub | Centro X/Z (0,0), diámetro 40 m |
| Portal | Centro (0,0), diámetro 10 m, podio 1.5 m; cuatro rampas en ejes cardinales (ver «Hub y podio») |
| Salas 1/2/3/4 | Centros (0,−52), (52,0), (0,52), (−52,0); cada una 36×36 m |
| Conexiones | Desde radio 20 hasta borde de sala a 34 m; longitud nominal 14 m, ancho 8 m |
| Compuertas | Umbrales cardinales del hub, 8×5 m; ajustar encuentro con pared curva sin grietas |
| Techo base | Conexiones 5 m; hub 6 m con óculo Ø12 m sobre el portal; sala 1 a 6 m en toda su planta |
| Alturas | Plataformas de 2 m; rampas de 6 m de desarrollo horizontal (18.4°), ancho 8 m |
| Spawns | Ocho puntos a radio 7 m, **±30°** respecto a cada eje cardinal, mirando afuera (rev. 2; antes ±22.5°) |

## Hub y podio (rev. 2)

| Elemento | Medida | Comprobación en planta |
|---|---|---|
| Rampas del podio | 4, una por eje cardinal (de frente a cada compuerta); 4 m de ancho, de r = 5 m a r = 9.5 m (4.5 m de desarrollo, 1.5 m de subida) | 18.4° ≤ 25° (docs/04) y ≤ 30° (`floor_max_angle_deg`) |
| Arranque de rampa | Rectángulo desde r = 4.6 m para enrasar con el borde curvo del podio (flecha de 0.4 m en cuerda de 4 m) | Sin escalón en planta; revisar soldadura en blockout |
| Spawns | 8 a r = 9.5 m, ±30° del eje de cada compuerta (r = 7 m hasta el 2026-12-22) | Huelgo mínimo de la huella del Runner (1 × 2.2 m) al borde de rampa: 1.77 m. Quedan 4.5 m libres hasta el podio y la compuerta del portal: la cámara de persecución necesita 4 m detrás del Runner y a r = 7 m (2 m libres) se aplastaba contra él en cada aparición |
| Separación entre spawns | 9.5 m dentro del par de cada compuerta y 4.9 m entre pares vecinos (centro a centro) | Salidas divergentes; medir con ocho Runners reales |
| Pie de rampa → umbral | 10.5 m de suelo llano | Espacio para girar hacia el portal al volver |
| Techo y óculo | Anillo a 6 m; óculo Ø12 m abierto ≥ 14 m sobre el portal (podio 1.5 m + ascenso 12 m) | Sobre la rampa a r = 6 m quedan ≈1.6 m libres por encima de un Runner en el ápice del salto |

Las rampas de frente a cada compuerta hacen recto el regreso al portal: umbral → rampa → portal. El borde del podio sin rampa (1.5 m) se puede saltar (ápice 2.5 m).

## Áreas
Pickups/torres son reservas de diseño hasta implementar sus sistemas; no usar nodos ficticios como si funcionaran.

| Área | Tema | Ronda que abre | Pickups | Torres | Llave | Notas |
|---|---|---|---|---|---|---|
| 0 | Patio central | Siempre | 0 | 0 | No | Sin coberturas; SafeZone hasta umbrales, relojes y portal visibles |
| 1 | Patio de ingreso | R1 | 3 de misil + 1 salud | 2 | No | Plataforma lateral, dos rutas alrededor de cobertura |
| 2 | Taller | R1 | 3 de misil + 1 salud | 2 | No | Pilares y circuito de rampas, sin callejones |
| 3 | Galería | R2 | 4 de misil + 1 salud | 3 | No | Dos plataformas conectadas por recorrido de suelo |
| 4 | Patio de vigilancia | R3 | 4 de misil + 1 salud | 3 | No | Cruces y cobertura alternada, regreso legible al hub |

Distribuir coberturas cada 10–15 m dentro de salas; mantener pasos de 7–9 m.
Torres alejadas de entradas, ocultas a rayos desde el hub por deflectores interiores.
Un deflector en cada sala debe cortar la recta axial antes de 60 m y ofrecer dos pasos laterales, sin tapar el número de área.
**Las coordenadas de deflectores, torres y pickups deben fijarse y probarse en el blockout:** este plano no certifica aún líneas de tiro.
Las coordenadas concretas de la sala 1 están en la sección siguiente; las salas 2–4 se resolverán en entregas aparte.
Compuertas cerradas sólidas y rojas; número ≥3 m visible desde hub; salida rotulada “SALIDA ↓ 0”.

## Sala 1 · Patio de ingreso: interior (rev. 3)

Coordenadas en metros del mundo. La sala ocupa X −18…18, Z −70…−34; su entrada (conexión de 8 m) desemboca en Z = −34, X −4…4. «Bloque» significa sólido hasta el techo (6 m), para que corte también la línea de tiro de un Runner que salta.

| Elemento | Posición (X; Z) | Notas |
|---|---|---|
| Deflector D1 | X −9…9; Z −44…−42 (18 × 2 m, bloque) | Cara frontal a 8 m de la entrada. Deja dos pasos de 9 m: oeste X −18…−9 y este X 9…18 |
| Plataforma P1 | X −18…−10; Z −70…−54, +2 m | Bordes este y sur abiertos (caída de 2 m), sin callejón |
| Rampa RA | X −18…−10; Z −54…−48, sube hacia el norte | 8 m de ancho, 6 m de desarrollo, 18.4°; 4 m de suelo entre D1 y su pie |
| Pilar C1 | X −2…0; Z −59…−57 (bloque 2 × 2) | 8 m hasta el borde de P1 y 9 m hasta C2 |
| Pilar C2 | X 9…11; Z −63…−61 (bloque 2 × 2) | 7 m hasta la pared este y 7 m hasta la pared norte |
| Torre T1 | (−7; −50) | Junto a la rampa RA, a 17 m de la entrada |
| Torre T2 | (14; −50) | Cruce del paso este con el suelo norte; a 21 m de T1 (sin cadena) |
| Misiles M1 / M2 / M3 | (−14; −64) en P1 · (4; −68) · (15; −62) | Reserva de diseño: el sistema de pickups (PUR-040) no existe todavía |
| Salud H1 | (−1; −66) | Detrás de C1 |

Separación entre coberturas (D1 → C1 → C2): 15.0 m y 11.7 m, dentro del rango de 10–15 m.

**Dos rutas de paso (lazos alrededor de D1):**
- **Ruta A, alta:** entrada → paso oeste → rampa RA → P1 (M1) → caída por el borde este → corredor norte entre C1/C2 y la pared → paso este → salida.
- **Ruta B, suelo:** entrada → paso este (T2) → franja Z −46…−56 entre D1 y C1 → junto a la rampa (T1) → paso oeste → salida.

Desde la entrada, ambos pasos laterales vuelven a la conexión; no hay callejones a menos de 10 m de la puerta.

### Comprobaciones en planta (2D, rev. 3)
Script de muestreo sobre el hub, las cuatro conexiones (cerradas en el borde de las salas 2–4) y la sala 1, con D1, C1, C2, el podio y sus rampas como obstáculos a ras de suelo.

| Criterio | Resultado |
|---|---|
| Línea recta libre más larga | **59.0 m** (cara frontal de D1 → por la conexión → pared del hub) ≤ 60 m. Contando las rampas del podio, D1 puede ir a 8 m de la entrada; a 10 m daba 61.2 m |
| Cono visible desde el hub | Cualquier línea hub→sala tiene \|ΔX/ΔZ\| ≤ 8/14; en Z = −42 alcanza \|X\| ≤ 8.6 m < 9 m (semiancho de D1). Nada al norte de D1 es visible desde el hub |
| Torres y pickups visibles desde el Área 0 | Ninguno (T1, T2, M1–M3, H1) |
| Anchos | Pasos laterales de 9 m, entre C1 y C2 9 m, de C2 a las paredes 7 m: dentro de 7–9 m |
| Pendientes | Rampas del podio y RA: 18.4° |
| Diagonal interior de la sala | 50.9 m ≤ 60 m |

### Greybox: verificación física (rev. 3)
Escena `res://levels/domain_01/penal_altiplano_sandbox.tscn`, construida por código desde las constantes de `penal_altiplano_greybox.gd` (mismas cotas que esta ficha). Pruebas en `tests/test_domain_01_greybox.gd`.

| Comprobación | Resultado |
|---|---|
| Alturas y pendientes (rayos) | Podio 1.5 m, P1 2 m, cuatro rampas del podio y RA a 18.4° |
| Techos | Hub 6 m, conexión 5 m, sala 1 6 m; óculo libre sobre el portal más allá de los 12 m de ascenso; holgura de salto sobre P1 |
| Spawns | Casco del Runner + 0.2 m por lado sin tocar rampas ni podio en los 8 puntos |
| Reservas ocultas | Ningún rayo desde 192 puntos del hub, a 0.5 m y a 3.2 m (ápice de salto), alcanza T1, T2, M1–M3 ni H1 |
| Línea libre más larga (3D, 0.5 m) | **59.1 m** < 60 m, barrido de 180 direcciones desde una malla de 2 m |
| Rutas A y B (piloto automático, Amaru) | Ambas completas; sala 1 a **2.3–2.4 s** del spawn (objetivo ≤ 6 s); ruta A sube a P1 y las dos vuelven al podio |

**Cambios respecto a la rev. 2, motivados por la prueba física:**
- **Deflector a 6 m: inviable sin frenar del todo.** El radio de giro a velocidad máxima es de 10–13 m según el Runner; el piloto chocaba cinco veces con D1. Pasó a 8 m de la entrada y 18 m de ancho; con frenada previa a la curva (hasta 14 m/s) ya no lo toca. Entrar a la sala exige frenar: es un cambio de ritmo buscado, a validar con jugadores.
- **Paso de 2 m entre D1 y la rampa RA:** la ruta B rozaba en él. P1 y RA retroceden 2 m (P1 queda de 8 × 16 m) y el paso es de 4 m.
- **Juntas de suelo:** las losas solapadas del hub, la conexión y la sala enganchaban el morro del Runner. Ahora hay un único suelo de colisión.

**Sigue pendiente:**
- **Roces del piloto:** el piloto aún roza el lateral de RA (ruta B) y el borde de P1 al caer (ruta A). Biselar el lateral de la rampa o poner bordillo cuando haya kit de arte.
- **Sin medir todavía:** disparo saltando sobre el podio, explosión real de las torres (no existen), navegación de bots, cámara lejana bajo techo de 6 m, mando físico y sensación de juego (requiere playtest humano), rendimiento con ocho Runners. Nada de esto se extrapola a las salas 2–4.

## Rutas principales (Área 0 → cada sala, tiempo a vel. 23.5 m/s)

Las cuatro rutas son simétricas en planta. Son cotas inferiores de distancia, sin aceleración, desvíos ni obstáculos.

| Tramo | Distancia nominal | Tiempo ideal |
|---|---:|---:|
| Centro del hub → umbral | 20 m | 0.85 s |
| Umbral → entrada de sala | 14 m | 0.60 s |
| Centro del hub → centro de sala | 52 m | 2.21 s |
| Spawn → centro de sala (distancia recta) | 45.61 m | 1.94 s |

El centro contiene el portal: las rutas reales lo rodean. Medir desde spawns con Runner real; aceptación: cada sala alcanzable en ≤6 s a velocidad media. No presentar estos tiempos ideales como playtest.

## Puntos calientes esperados
- Salas 1–2: combate inicial por misiles, salida rápida del hub.
- Rampas y cruces: barreras esquivables, torres como riesgo legible.
- Retorno al portal tras cuota: entradas visibles y sin torres con línea directa al hub.

## Purga: contrato para implementación
**Implementado (2026-11-06)**, con portal, cuota y puntaje integrados en la escena (`--quota-preview`: caza de dos blancos y ascenso; `--purge-preview`: huida y ascenso), en `round/domain_purge_field.gd`, con `AreaTracker` y `GateController` en la escena del greybox (`--round=N`, `--purge-preview`). Pruebas en `tests/test_domain_rounds.gd`. La huida de prueba, desde el fondo de la sala 1 hasta el hub, tarda 17.4 s; un Runner que se queda en la sala muere.

Propuesta (rev. 4):
- Un frente por sala abierta, desde el borde exterior de la sala hasta el umbral del hub: 216 m de sala + 84 m de conexión = 300 m a 10 m/s, unos 30 s.
- Después, cierre del hub en 10 s.
- Aviso a 0:30.
- Un Runner en el fondo de la sala necesita unos 13 s a 23.5 m/s para llegar al hub, y el frente avanza más despacio que el Runner más lento.
Cada frente debe barrer sala y conexión completas, incluidos rampas, pisos y plataformas; delimitar su volumen para no matar prematuramente en salas vecinas.
Salas cerradas no deben poder contener participantes ni generar refugios. El frente radial del sandbox queda separado.
La forma exacta, sincronización y cobertura deben verificarse con geometría física; no reutilizar radio 56/7 del ensayo como dimensiones del dominio.
D8 conserva su multiplicador previsto; no se aplica en Dominio 1.

## Riesgos (dónde se puede quedar atascado un bot o un jugador)
- Encuentros entre círculo del hub y conexiones rectangulares: soldar suelos, revisar esquinas.
- Podio: rampas y anillo de spawns no deben bloquearse mutuamente; probar ocho salidas.
- Deflectores: pueden crear callejones o rutas excesivas; ofrecer paso a ambos lados.
- Plataforma/techo: verificar salto y cámara con volumen real del Runner.
- Simetría: señalética y siluetas propias por sala para orientar al jugador.

## Entrega siguiente
1. ~~Greybox del hub + sala 1~~: hecho en rev. 3. Falta el playtest humano de la entrada a la sala 1 (frenada ante D1).
2. Después, interiores de las salas 2–4 con el mismo método (deflector a ≤6 m de la entrada o equivalente, comprobación de 60 m).
3. AreaTracker PUR-032 y compuertas PUR-036 por bloques separados; después navegación y Purga del dominio.
4. Bots, 20 partidas sin atascos y benchmark con ocho Runners siguen pendientes; no marcar PUR-071 completo antes de comprobarlos.

PUR-070 sigue siendo una propuesta documental: falta la aprobación de diseño y las salas 2–4 no tienen interior.
