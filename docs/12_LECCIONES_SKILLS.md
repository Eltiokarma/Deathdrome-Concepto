# 12 · Lecciones del repo de skills aplicadas a PURGA

Comparación hecha el 2026-12-25 entre [`skills-de-gerson`](https://github.com/Eltiokarma/skills-de-gerson) y lo que hay en el juego, leyendo código y mirando capturas. Estados:

- **Ya estaba**: main la cumplía antes de esta tanda.
- **Aplicada**: se hizo en esta tanda.
- **A medias** o **Falta**: queda pendiente, con el motivo.
- **No aplica**: contradice una regla del juego o es de otro medio.

## 1. Qué se estudió y qué no

Corregido el 2026-12-26 con el `MAPA.md` del repo de skills. La versión anterior decía que «Props realistas» era de Daniel Gutiérrez y que había rastro de tres cursos que nunca se estudiaron.

| Curso | Docente | Estado del estudio | Qué se usa en PURGA |
|---|---|---|---|
| Entorno cyberpunk con Unreal | Leartes Studios | 6 de 19 lecciones | Luz con dueño, charcos cálidos sobre noche fría, detalle que sube por encima del jugador |
| Modelado de escenarios low poly | Daniel Gutiérrez | 7 de 15 lecciones | Un objeto complejo por lugar, material por cara, tope de triángulos |
| Diseño de videojuegos | Arturo Monedero | 5 de 21 lecciones; tiene skill propia | Dos listas por nivel, ritmo de 2 a 4 s, dificultad, rivales (§9) |
| Props realistas | Paula Sánchez-Ferrero | **No estudiado** | Nada. El desgaste donde algo toca sale de otras fuentes |
| Worldbuilding | Titus Lunter | **No estudiado** | Nada. Las nueve zonas salen de otras fuentes (§3) |
| Pixel art | Daniel Benítez | **No estudiado** | Nada, y ya no hace falta: el estilo pixelado se descartó |

La guía de zonas distintas y la de objetos con pocos triángulos (`diseno-de-videojuegos/references/`) vienen de **otras fuentes, no de los cursos**. Ninguna lección está probada en PURGA con jugadores: son hipótesis.

## 2. Diseño de niveles

| Lección | Estado | Dónde |
|---|---|---|
| Agrandar es agregar razones para ir, no metros | Aplicada | Cuatro patios con verbo propio en vez de salas estiradas: [`domain_patios.gd`](../game/levels/domain_01/domain_patios.gd) |
| El mapa se dibuja en segundos; entre cosas distintas, de 2 a 4 s | Aplicada | De una sala a la vecina, unos 160 m por el patio (6–7 s); antes, unos 550 m por el hub (22 s) |
| De una a tres rutas grandes entre dos lugares | Aplicada | Tres entre salas vecinas: hub, patio (une los frentes) y portal (une los fondos) |
| Un hito que se vea de lejos | Aplicada | Torre de luz, tanque, chimenea y chullpa, de 26 a 37 m; los muros miden 12 |
| Tres alturas de juego | Ya estaba | Suelo, +3 y +6 en las salas; el patio 8 también |
| Una ruta corta ahorra 2–3 s y pide mirar | Aplicada | Salto por el muro de media cancha (5) y paso por debajo del tanque (6) |
| Un paso angosto antes de abrir | Aplicada | Antesala de cada puerta: deflector y alas de 12 m |
| Nada de rectas largas que solo se aceleran | A medias | Ninguna línea libre pasa de 225 m (prueba). Los corredores del hub siguen de 84 m: son 3,4 s y dan respiro |
| O se pasa o está cerrado: nada de huecos que atrapan | Ya estaba | Ningún paso mide menos de 7 m (`test_domain_01_greybox.gd`) |
| Dos segundos de aviso antes de una curva | Aplicada | Rayas en el piso a 15 y 30 m de cada puerta |
| Flechas o letreros donde la gente se pierde | Aplicada | Número de la sala de destino sobre cada puerta; el HUD dice «PATIO 1–2» |
| Juntas en el piso para leer la velocidad | Ya estaba | Losas de 4 m |
| Curva marcada con orilla de dos tonos | Aplicada | Rotonda de la chimenea y borde del tanque. Sin rojo y blanco: es de las torres |
| Postes por fuera de la curva cada 5 m | Falta | La rotonda no los lleva: estorbarían al derrape |
| Dos pilotos automáticos antes que una persona | A medias | Uno huye de la Purga desde diez rincones (`test_domain_escape.gd`) y los bots juegan rondas completas. No hay un segundo estilo de manejo |
| Que lo pruebe una persona | **Falta** | Nadie ha manejado los patios |

## 3. Entornos, luz y sombra

| Lección | Estado | Dónde |
|---|---|---|
| Una frase por lugar antes de modelar | Aplicada | [docs/09 §3.1](09_ARTE_Y_AUDIO.md#31-cómo-se-hace-el-arte-de-un-dominio) y `art/domain_01/patios.py` |
| Cada luz con nombre y tarea | Ya estaba; aplicada en patios | Luna, reflector de la cancha, vientre del tanque, bocas del horno, faroles de la subida |
| Noche: ambiente frío y débil, luna de costado, un punto cálido | Aplicada | Los cuatro patios |
| Luces chicas en fila guían | Aplicada | Patio 8, de terraza en terraza |
| La puerta entre dos zonas comparte luz | Aplicada | Misma portada y misma luz cálida por los dos lados del muro (`shell.door`) |
| Color guardado: el verde neón es solo la salida al hub | Ya estaba | Los patios no usan verde encendido |
| Frente, medio y fondo | Ya estaba; aplicada en patios | Murete, hito y nevados |
| Ningún costado casi negro | Aplicada | Sala 2 con más ambiente; la 3 se aclaró en la tanda anterior |
| Algo se mueve siempre | Aplicada | `DomainLife`: polvo en el rayo, panel que cuenta, volantes, foco que barre, bichos, agua, ichu, humo |
| Pocas piezas, reordenadas | Ya estaba | Un módulo común para los cuatro patios y un atlas |
| Dos zonas no coinciden en más de dos rasgos de siete | Aplicada en el plano | Tabla de las nueve zonas en [docs/09 §3.2](09_ARTE_Y_AUDIO.md#32-las-nueve-zonas-para-que-ninguna-se-confunda) |
| Ocho siluetas negras de 50 px, juntas, se distinguen | Aplicada | [Las ocho, en cuatro vistas](runners/siluetas_negro.png), con el casco simple que se dibuja a esa distancia. Los pares más parecidos son Puma con Supay y Chikchi con Supay, por detrás. Lo que separó al Puma del Chikchi fue cambiar el bulto del cuerpo, no agregar adornos |
| Ocho capturas en gris y sin letreros, se distinguen | Aplicada | [Las nueve](dominios/img/01_zonas_en_gris.jpg). La entrada de la sala 4 salía floja por una cámara mal puesta: el pilar solo tapa la torre en una franja de unos 8 m detrás de él, y ahí estaba. Por donde entra el jugador, se ve entera. Lo juzgué yo, no un jugador |
| Cambiar solo la luz no hace otra zona | Aplicada en el plano | Cada zona tiene su material, su hito y su movimiento |
| El color que guía es el mismo en todas y no adorna | Ya estaba | Verde: salida al hub. Amarillo con negro: rampa. Rojo con blanco: torre |
| Una pieza de tamaño real a la vista | A medias | Puertas de celda de 2 m; falta en los patios |
| Un descuido humano por lugar | A medias | Marcador de la cancha en 0000, nadie lo apagó. Falta en los otros tres |
| Niebla para dar distancia | No aplica dentro | Las salas ya la tienen por escena; más niebla escondería rivales |
| Prueba en gris y borrosa | Falta en patios | Solo se midió en las salas |

## 4. Objetos y materiales

| Lección | Estado | Dónde |
|---|---|---|
| Silueta que se reconoce en negro a 50 px | Aplicada | Diez cajas de armas y defensas con forma propia: [`art/props/`](../art/props) |
| Lo que cambia de estado cambia de forma, no solo de color | Aplicada | Torre descargada con el remate caído; portal cerrado con reja y candados |
| Tope de triángulos por objeto | Aplicada | Caja 250, torre 500, portal 1 200 ([docs/09 §3](09_ARTE_Y_AUDIO.md)) |
| Un solo objeto complejo por lugar | Aplicada | El hito de cada patio |
| Romper la simetría | A medias | Los patios sí; los muros repiten el machón cada 16 m |
| Desgaste donde algo pasa | A medias | Óxido que chorrea en el tanque, huellas de llanta en la cancha. Falta en muros y rampas |
| Grupos de tres alturas | Aplicada | Horno grande, hornos chicos y muretes en el patio 7 |
| Suelo que cuenta qué pasó | Aplicada | Tierra pisada (5), surcos sembrados (8) |
| El acabado habla antes que el color | Aplicada en el piloto | Mate, satinado y mojado por material: [`surfaces.py`](../art/domain_01/surfaces.py) |
| Aristas duras matadas en lo construido | Aplicada en el piloto | Bisel de 7 cm en toda caja fina: [`kit.py`](../art/domain_01/kit.py) |
| Borrar lo que no cambia la silueta | Aplicada | Runners y cajas, con tope de triángulos |
| Materiales realistas y mapas normales | Aplicada en el piloto | Patio 7: 15 materiales con relieve, rugosidad y metal ([`surfaces.py`](../art/domain_01/surfaces.py)) y luz horneada con dirección. Falta el resto del Dominio |

## 5. Letreros

| Lección | Estado | Dónde |
|---|---|---|
| El letrero dice lo que falta, no una orden fija | Aplicada | «FALTAN 2 BAJAS», «FALTA 1 BAJA», «PORTAL ABIERTO»: [`round_portal.gd`](../game/entities/portal/round_portal.gd) |
| Un solo letrero por lugar | Aplicada | «ÁREA 0» ya no se encima con el del portal |

## 6. Física, mando y cámara

| Lección | Estado | Dónde |
|---|---|---|
| Vehículo calculado a mano, no el de fábrica | Ya estaba | `runner_motor.gd` |
| Agarre y freno son dos números | Ya estaba | `movement.grip_damping`, `lateral_grip` y `brake_mult` |
| Se cae más rápido de lo que se sube | Aplicada | `movement.fall_gravity_mult` 1,4. No vale al planear ni en antigravedad |
| Zona muerta de 0,15 | Ya estaba | `project.godot` |
| La tecla sube en 0,17 s y la palanca lleva curva de 1,5 | Aplicada | `player_input.gd` |
| Vibración solo en golpes y derrapes, con interruptor | Aplicada | `impact_feedback.gd` y Opciones |
| Sacudida de menos de medio segundo, apagable | Aplicada | 0,35 s como máximo; mismo archivo |
| Cámara con pereza | Ya estaba | `camera.turn_response` |
| La inclinación manda el giro | No aplica | Los Runners giran como naves; cambiarlo es otro juego y otro equilibrio |
| Suspensión con recorrido | Aplicada | El casco se hunde al caer y cada rueda busca su suelo: `runner_pose.gd` |
| Paso fijo | Ya estaba | 60 por segundo |

## 7. Música y sonido

| Lección | Estado | Dónde |
|---|---|---|
| Tema corto que vuelve con un cambio por vuelta | Aplicada | `theme_synth.gd` |
| Crecer es sumar instrumentos | Aplicada | Ocho capas según la partida: `theme_player.gd` |
| En el peor momento, se quita el ritmo | Aplicada | `theme_player.gd` |
| Motor de tres capas con marchas | Aplicada | `engine_synth.gd`; sobre 250 Hz pasó de 3–8 % a 64–92 % de la energía |
| El motor se aparta 0,2 s con los golpes | Aplicada | `audio_director.gd` |
| Golpes por velocidad y material, nunca dos iguales | Aplicada | `impact_synth.gd` |
| Cada lugar suena a algo | Aplicada | Nueve ambientes: `ambience_synth.gd` |
| Lejos: menos agudos y más sala | Aplicada | `sfx_synth.gd`, desde 35 m |
| La música del jugador manda | Ya estaba | `user://music/` |
| Escucharlo | **Falta** | Está medido con números; nadie lo ha oído |

## 8. Decisiones chicas de esta tanda

- Los patios se abren solos cuando están abiertas sus dos salas. No hay regla nueva que aprender ni número nuevo en el balance.
- En la Purga, el frente del patio es una escuadra: llega a cada puerta a la vez que el de esa sala.
- La colisión del techo sigue a 12 m también en los patios; el cielo abierto es solo dibujo.
- Los muros de los patios se dibujan hasta 13,6 m para tapar el revés de los techos vecinos.
- Cajas de armas más grandes (1,3–2,1 m); el radio para recogerlas no cambió.
- La torre pasó de naranja a rojo con blanco, el color que docs/09 le reservaba.

**Del 26-dic-2026:**

- El techo del hub sube a cúpula solo como dibujo; choca donde siempre.
- El verde salió del piso del hub: queda para la salida. Las compuertas llevan número.
- Luz horneada con 20–24 muestras y limpieza de ruido; las salas, a 2 560 px.
- El reflejo del piso llega a 95 m, solo repite las zonas a menos de 45 m, no repite partículas y se apaga en Opciones.
- Cajas, torres y portales gastan más triángulos ([09 §3](09_ARTE_Y_AUDIO.md#3-presupuestos-técnicos)).
- Los Andenes viven al atardecer y el resto de noche: es lo que más los separa.
- De lejos (11 m) y en el reflejo, las motos usan un casco simple con la misma silueta.
- El arco de golpe sale para cualquier daño y dura 1,4 s.

## 9. Diseño: ritmo, rutas, armas y rivales

De la skill `diseno-de-videojuegos` (Monedero, 5 de 21 lecciones). Todo es hipótesis hasta medirlo.

| Lección | Estado | Dónde |
|---|---|---|
| Primero con cajas, después el arte | Ya estaba | `PenalAltiplanoGreybox` manda; el arte se hornea encima |
| Meta y avance siempre a la vista | Ya estaba | Bajas que faltan, en el HUD y en el portal |
| Una idea nueva por nivel | Aplicada | Un verbo por patio: saltar, pasar por debajo, dar la vuelta, subir |
| Entre dos cosas únicas, de 2 a 4 s; respiro de 3 s | A medias | Los patios cumplen; las salas 1 y 3 van más apretadas. §10 |
| El aviso dura más que la peor escapatoria | Aplicada en la onda | `ChargeRing`: antes solo sonaba. §10 |
| Un rival no es más complejo que el jugador; varía cuándo frena, cuánto falla y qué ruta toma | Probada y descartada | §10, experimentos B y C |
| Color propio por rival y silueta distinta en gris | Aplicada | Los ocho Runners |
| Un dato del HUD se queda solo si se decide con él | Ya estaba | Centro libre |
| Arma fuerte en sitio expuesto y de un solo acceso; comunes donde cruza la gente; salud en lugar tranquilo | Probada y descartada | §10, experimento A. **No sale de un curso**: es propuesta de la skill |
| Ninguna arma gana más de la mitad de las bajas | Ya estaba, medida por daño | §10 |
| Perder enseña y no borra lo ganado | A medias | `HitCompass`: un arco dice de dónde vino el golpe. Al reaparecer sí se pierden las secundarias (`respawn.keep_secondaries` es `false`) |

## 10. Lo medido con la guía de diseño

Base: 24 rondas de bots (semillas 1–4). Son bots, no jugadores: sirve para ver si algo se rompe, no si divierte.

**Armas.** Parte del daño: onda 35 %, láser 30 %, misil 21 %, embestida 6 %, barrera 3 %, drenador 2 %, látigo 2 %, torre 1 %. Ninguna pasa de la mitad.

**Qué remata** (27-dic, mismas semillas, 24 rondas, 374 muertes): onda 30 %, láser 25 %, misil 21 %, Purga 14 %, embestida 4 %, drenador 3 %, el resto 2 %. El orden es el del daño: ninguna arma se queda con las bajas que otra trabajó. No se cambió ningún número. El simulador lo da en `metrics.finishers`.

**Ritmo.** Segundos entre dos cosas con las que se hace algo (caja, torre, rampa, salto), a 23,5 m/s y con 16 m a cada lado de la ruta:

| Ruta | Segundos |
|---|---|
| Patios, de puerta a puerta | 0,6–4,1 |
| Sala 2, por el pozo | 0,6–4,1 |
| Sala 4, por el centro | 0,9–3,7 |
| Sala 1, por el centro | 3,6 al entrar y luego 0,1–1,3 |
| Sala 3, por la nave | 0,2–2,4 |

Las salas 1 y 3 van por debajo de los 2 s de la guía. No se tocaron: la guía habla de cosas únicas, y ahí varias son cajas repetidas. Se decide con jugadores.

**Aviso de la onda.** Carga 0,5 s y llega a 10 m. Desde parado no se sale rodando a tiempo; saltando sí: a 1,6 m de altura se llega en unos 0,2 s, y quedan 0,3 s para reaccionar. El fallo era que la carga solo se oía. Lo cuida `test_hit_warnings.gd`.

**Experimento A, descartado: arma rara en los patios en vez de misil.** Buscaba dar un motivo para ir. Los bots no fueron más (patio 5 en ronda 1: 6 → 4 %), y en la ronda 3 quedaron eliminados más por ronda (4,4 ± 0,3 → 5,3 ± 0,3).

**Experimentos B y C, descartados: rivales que se desvían más por un arma** (`topup_route_m`, hoy 60 m).

- **95 m:** menos tiempo sin arma ofensiva (48 → 38 % en la ronda 3), pero las bajas de esa ronda caen de 16,5 a 14,0. Empeora.
- **78 m, semillas 1–4:** mejoraba lo mismo (48 → 40 %) sin perder bajas (16,5 → 17,1).
- **78 m, semillas nuevas 5–8:** la mejora no volvió a salir. Era suerte de la muestra:

| 24 rondas, semillas 5–8 | Ronda 1 | Ronda 2 | Ronda 3 |
|---|---:|---:|---:|
| Tiempo sin arma ofensiva | 52 → 49 % | 46 → 46 % | 43 → 44 % |
| Bajas | 10,4 → 10,8 | 13,5 → 14,6 | 15,0 → 15,8 |
| Bots que cumplen la cuota | 4,1 → 4,9 | 3,0 → 3,4 | 1,3 → 1,6 |

Tampoco empeora nada; si jugando se ve a los rivales pasivos, 78 m es lo primero que se prueba. **De paso queda una regla:** un cambio elegido mirando unas semillas se confirma con otras.
