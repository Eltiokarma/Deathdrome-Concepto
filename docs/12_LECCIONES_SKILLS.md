# 12 · Lecciones del repo de skills aplicadas a PURGA

Comparación hecha el 2026-12-25 entre [`skills-de-gerson`](https://github.com/Eltiokarma/skills-de-gerson) y lo que hay en el juego, leyendo código y mirando capturas. Estados:

- **Ya estaba**: main la cumplía antes de esta tanda.
- **Aplicada**: se hizo en esta tanda.
- **A medias** o **Falta**: queda pendiente, con el motivo.
- **No aplica**: contradice una regla del juego o es de otro medio.

## 1. Los seis cursos de Domestika

El repo de skills no los cita por título. Tres se reconocen por el apellido del docente en su `MAPA.md`; de los otros tres no hay rastro. De esos, abajo solo van lecciones que el repo tiene **sobre el mismo tema**: no se dice que salgan del curso.

| Curso | Rastro en el repo de skills | Qué se usó aquí |
|---|---|---|
| Cyberpunk con Unreal (Leartes) | Sí | Luz con dueño, charcos cálidos sobre noche fría, detalle que sube por encima del jugador |
| Escenarios low poly (Daniel Gutiérrez) | Sí | Un objeto complejo por lugar, material por cara, tope de triángulos |
| Props realistas (Daniel Gutiérrez) | Sí | Desgaste donde algo toca; silueta antes que detalle |
| Worldbuilding | **No hay rastro** | Por tema: una frase por lugar y qué pasa ahí |
| Pixel art | **No hay rastro del curso** | Por tema: una rejilla, pocas rampas, sin píxeles sueltos |
| Diseño de videojuegos | **No hay rastro del curso** | Por tema: metros convertidos a segundos, rutas, aviso y respiro |

Si los apuntes de los tres últimos existen en otro lado, faltaría compararlos.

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
| Algo se mueve siempre | A medias | Fuego que titila (sala 2 y patio 7) y humo de la chimenea. Hub y salas 1, 3 y 4 siguen quietos |
| Pocas piezas, reordenadas | Ya estaba | Un módulo común para los cuatro patios y un atlas |
| Un descuido humano por lugar | A medias | Marcador de la cancha en 0000, nadie lo apagó. Falta en los otros tres |
| Niebla para dar distancia | No aplica dentro | Las salas ya la tienen por escena; más niebla escondería rivales |
| Prueba en gris y borrosa | Falta en patios | Solo se midió en las salas |

## 4. Props, texturas y pixel art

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
| Una rejilla, pocas rampas, sin píxeles sueltos | Ya estaba | Atlas de 64 px por loseta a 16 px por metro, filtro *nearest* |
| Materiales realistas y mapas normales | Aplicada en el piloto | Patio 7: 15 materiales con relieve, rugosidad y metal ([`surfaces.py`](../art/domain_01/surfaces.py)) y luz horneada con dirección. Falta el resto del Dominio. Antes decía «no aplica» por seguir el estilo de 1996, ya descartado |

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
| Suspensión con recorrido | Falta | La pose se suaviza, pero el chasis no se hunde al caer |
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
