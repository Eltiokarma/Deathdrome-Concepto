# 09 · Arte y audio

## 1. Dirección

**Penal industrial nocturno con identidad andina, con calidad de juego actual.** Materiales creíbles (ladrillo, piedra labrada, concreto mojado, fierro oxidado) con relieve y brillo, luz horneada con dirección, reflejos en el piso, humo, chispas y resplandor. Curvas lisas y cantos biselados. **No se busca aspecto pixelado ni de 1996**: Karma lo descartó el 26-dic-2026; de esa época queda la inspiración del juego, no la imagen.

El patio 7 (Horno) y los ocho Runners fueron el piloto. Desde el 26-dic-2026 todo el Dominio 1 lleva esta calidad, por pedido de Karma: hub, corredores, cuatro salas, cuatro patios, cajas, torres, portales y efectos.

Referencias de *sensación* (no de copia): arcades 3D de mediados de los 90, la arquitectura brutalista de penales, la geometría escalonada de las huacas, los colores de los tejidos del altiplano.

## 2. Reglas de legibilidad

1. **Fondo oscuro, actores brillantes.** Los Runners, pickups, torres y la Purga siempre más saturados y claros que el escenario.
2. **Un color = un significado.**

| Color | Significa | Nunca se usa para |
|---|---|---|
| Rojo con blanco | Peligro explosivo (torres) | Decoración |
| Amarillo y negro | Rampa / desnivel | Peligro de daño |
| Rojo pulsante | La Purga | Otra cosa |
| Color del Runner | Ese Runner y lo que emite | Escenario |
| Verde HUD | Información propia | Enemigos |

3. **Siluetas únicas** por Runner (prueba de escala de grises de [03 §3](03_RUNNERS.md#3-reglas-de-diseño-para-runners)).
4. **Cada sala tiene un motivo visual** (piso, luz o estructura) además de su número.

## 3. Presupuestos técnicos

| Asset | Triángulos | Textura | Notas |
|---|---|---|---|
| Runner | ≤ 16 500 de cerca; ≤ 2 600 desde 11 m y en contorno, sombra y reflejo | Tres de 1 024 px por Runner | Pintura, metal, vidrio y caucho en un solo dibujo ([art/runners](../art/runners/README.md)). Contorno de color desde 4 m |
| Piloto | ≤ 200 | 64×64 | — |
| Pickup | ≤ 1 000 | Color por vértice y desgaste por código | Gira y flota; una silueta por arma y defensa, una superficie ([art/props](../art/props/README.md)) |
| Torre de fusión | ≤ 2 000 | Color por vértice y desgaste por código | Cargada: núcleo encendido y remate arriba. Descargada: apagada y con el remate caído |
| Portal de ascenso o de enlace | ≤ 4 800 | Color por vértice | Dos llamadas como mucho: aro, y reja o luz |
| Módulo de kit (4×4 m) | ≤ 300 | atlas 512×512 por Dominio | — |
| Sala completa | ≤ 25 k | Materiales de 1024 px cada 4 m (256 px por metro) | Vale para las diez zonas: hub, corredor, salas y patios |
| Efectos | Una o dos mallas con shader y hasta tres emisores | Ruido generado una vez | Explosión, onda, rayo, barrera y estelas (`FxKit`). Lo que se ve llega justo hasta donde daña |

- Filtrado de texturas: con mipmaps y anisotropía 8×; MSAA 4×.
- **Texturas detalladas** (Opciones): apagado, los materiales del escenario van a 512 px en vez de 1 024 y la memoria baja 118 MB, de unos 320 a 200. Es para gráficos integrados y vale desde la siguiente partida. Las hojas livianas (`*_light.webp`) las escribe `surfaces.py`.
- Posproceso: AgX, resplandor suave y contraste leve. El reflejo del piso se apaga en Opciones.
- Iluminación: horneada en Blender (Dominio 1, ver [§3.1](#31-cómo-se-hace-el-arte-de-un-dominio)) + luces emisivas; máximo 4 luces dinámicas a la vez.
- Niebla de distancia por Dominio para ocultar el fin del dibujado y dar atmósfera.

**Costo con todo el Dominio en alta calidad** (vista de juego, medido el 26-dic-2026). Topes por fotograma: 300 llamadas y 150 000 triángulos. Texturas: unos 320 MB en memoria (249 MB con solo el Horno). Los fotogramas por segundo **no** están medidos en una tarjeta de video real.

| Zona | Con reflejo: llamadas / triángulos | Sin reflejo |
|---|---:|---:|
| Hub | 68 / 99 071 | 48 / 79 361 |
| Sala 1 | 67 / 71 031 | 57 / 55 223 |
| Sala 2 | 60 / 74 755 | 47 / 61 585 |
| Sala 3 | 72 / 66 767 | 57 / 51 499 |
| Sala 4 | 61 / 88 047 | 49 / 70 373 |
| Cancha | 31 / 46 065 | 23 / 33 945 |
| Tanque | 38 / 67 699 | 27 / 43 961 |
| Horno | 60 / 95 737 | 53 / 71 439 |
| Andenes | 37 / 83 159 | 29 / 61 263 |

Es una vista por zona, sin combate. Con ocho motos peleando, el pico es de **176 llamadas y 124 882 triángulos** (`bench_domain01`, unos 90 s de juego por ronda, rondas 2 y 3). Con los Runners nuevos (27-dic, tres peleas distintas) el peor pico es de **161 llamadas y 137 090 triángulos**. La primera medición daba 171 492 y pasaba el tope. Lo que lo bajó: casco simple de las motos de lejos (hoy, desde 11 m) y en el reflejo; reflejo solo de las zonas a menos de 45 m; y esferas con pocos segmentos en chispas, piloto y proyectiles.

### 3.1 Cómo se hace el arte de un Dominio

El nivel de cajas (`PenalAltiplanoGreybox`) sigue mandando en medidas, colisiones, navegación y reservas; el arte solo se dibuja encima. Todo sale por código de [`art/domain_01/`](../art/domain_01/README.md) con Blender como módulo de Python, sin archivos `.blend` ni programas de pago:

| Pieza | Qué es |
|---|---|
| Malla por zona | Hub, corredor (una, repetida en los cuatro) y cada sala; una parte `base` y otra `ceiling`, que se quita en las vistas aéreas |
| Atlas de 512 × 512 | 64 losetas de 64 × 64 px a 16 px por metro; el alfa dice qué píxeles alumbran solos |
| Luz horneada | Una imagen por zona, calculada con Cycles; en el juego no cuesta luces |
| `domain_surface.gdshader` | Loseta × luz horneada. El sol de la escena no lo toca; explosiones y portales, sí |
| `DomainArt` | Coloca las mallas y deja de dibujar las cajas, que siguen chocando |

**Zonas de alta calidad** (`zone.fine = True`; hoy, todas): los materiales salen de `surfaces.py` (color, relieve, rugosidad y metal), la geometría curva de `fine.py`, y la luz se hornea en tres direcciones (`<zona>_dir.webp`) para que el relieve reaccione. Las dibuja `domain_fine.gdshader`; `FloorMirror` hace el reflejo del piso y `DomainLife` pone lo que se mueve, el color del aire y el resplandor del horizonte de cada zona.

`--greybox` después de `--` (o `PURGA_GREYBOX=1`) enseña las cajas de antes. `tests/test_domain_art.gd` avisa si la planta cambia y el arte no se volvió a hornear.

**Verde neón es la salida al hub** en las cuatro salas: el deflector tapa la compuerta y hay que verla desde lejos.

| Zona del Dominio 1 | Lo que cuenta |
|---|---|
| Hub | Aquí esperan todos bajo una sola luz: el óculo sobre el portal |
| Sala 1 · Patio de ingreso | Aquí los cuentan: columnas numeradas y el panel con la cuenta |
| Sala 2 · Taller | Aquí trabajan: telares que nunca se apagan |
| Sala 3 · Galería | Aquí duermen: una calle de celdas como una nave |
| Sala 4 · Patio de vigilancia | Aquí los miran: cuatro patios a cielo abierto bajo una torre |
| Patio 5 · Cancha | Aquí juegan cuando los dejan: una torre de luz y un marcador en cero |
| Patio 6 · Tanque | Aquí se reparte el agua: todo pasa por debajo |
| Patio 7 · Horno | Aquí se quema lo que sobra: una chimenea que no para |
| Patio 8 · Andenes | Aquí siembran para comer: terrazas hasta una chullpa |

### 3.2 Las nueve zonas, para que ninguna se confunda

Regla: **dos zonas no coinciden en más de dos columnas**. Se comprueba de dos maneras: el hito de cada una en negro a 50 px, y una captura de cada una en gris y sin letreros. Es una hipótesis: falta probarla con jugadores.

| Zona | Qué pasa aquí | Silueta de lejos | Recorrido | Peligro propio | Hora y luz | Material que manda | Qué se mueve |
|---|---|---|---|---|---|---|---|
| Hub | Todos esperan | Rueda baja con un ojo en el techo | Cuatro radios | Encontrarse en el centro | Un rayo blanco del cielo; lo demás, penumbra | Basalto pulido con filos de bronce | Polvo en el rayo |
| 1 Ingreso | Los cuentan | Filas de pilares gruesos con número | Parrilla | Te cruzan entre pilares | Tubos blancos, pareja, sin hora | Hormigón de encofrado con pintura blanca | El panel cuenta |
| 2 Taller | Trabajan | Dientes de sierra y un telar | Anillo alto sobre un pozo | Te disparan desde arriba | Sodio ámbar sobre noche verdosa | Fierro pintado y lana | Volantes que giran |
| 3 Galería | Duermen | Nave alta en gradas con una rendija | Una recta larga | Tiro largo sin tapar | Alba pálida por la rendija | Caliza clara y mantas rojas | Polvo que cae por la rendija |
| 4 Vigilancia | Los miran | Torre de gradas con corona encendida | Cuatro cuartos | El foco te señala | Noche con reflectores | Hormigón con zócalo verde, malla y cable | El foco barre los patios |
| 5 Cancha | Juegan | Dos mástiles de luz y un marcador | Campo abierto | Saltar te deja en el aire | Blanco de estadio | Pasto pisado y cal | Bichos en los focos |
| 6 Tanque | Reparten el agua | Un tanque en patas | Por debajo | Paso bajo y angosto | Reflejo celeste del agua | Chapa remachada con óxido | Agua que gotea y tiembla |
| 7 Horno | Queman lo que sobra | Chimenea redonda | Dar la vuelta | No ves quién viene por la curva | Fuego naranja | Ladrillo | Humo y chispas |
| 8 Andenes | Siembran | Chullpa sobre terrazas | Subir | Caer a la terraza de abajo | Atardecer violeta con faroles | Piedra seca e ichu | El ichu al viento |

**Luz de los Runners.** La luz del escenario viene horneada y no los alcanza, así que cada zona tiene la suya para ellos: lámpara que manda y rebote (`DomainArt.RUNNER_LIGHT`). Metal, goma, vidrio y barniz la toman entera; la pintura, solo un quinto, para que cada Runner se reconozca por su color en cualquier zona. No agrega luces a la escena.

Lo que **no** cambia de una a otra: verde neón es la salida al hub, amarillo con negro es rampa y rojo con blanco es torre.

## 4. Paletas por Dominio

| Dominio | Base | Acento | Piso |
|---|---|---|---|
| 1 Penal Altiplano | `#1B2838` | `#3DDC68` | Patrón tech azul |
| 2 Lago Negro | `#0A1A2A` | `#00E5FF` | Olas negras con reflejo cian |
| 3 Socavón | `#1A120A` | `#E0A030` | Roca y rieles |
| 4 Salar | `#E8E4DC` | `#FF5FA2` | Blanco cuarteado |
| 5 Fragua | `#140808` | `#FF4A1C` | Metal con ríos de magma |
| 6 Glaciar | `#0E2233` | `#B8F0FF` | Hielo translúcido |
| 7 Huaca | `#2A160C` | `#E8B04A` | Adobe con grecas |
| 8 La Purga | `#160A22` | `#FF2050` | Ajedrezado morado y blanco |

## 5. Audio

Todo se sintetiza en código (`game/audio/`); no hay ningún archivo de sonido en el repositorio.

| Categoría | Lineamiento |
|---|---|
| Motores | Tres capas (ralentí, medio, alto) que se cruzan según las revoluciones y cinco marchas: el tono sube, cae al cambiar y vuelve a subir; en el aire se suelta. Más grave cuanto más pesado el Runner. Más de la mitad de la energía va sobre 250 Hz, para oírse en un portátil (`EngineSynth`) |
| Llantas | Rodadura de 10 a 13 dB debajo del motor, distinta en piedra y en tierra (`DomainPatios.EARTH`): acompaña, no llama. El derrape asoma a 3 m/s de costado y manda desde 5, cuando vibra el mando. En el aire no rueda (`ContactSynth`, `ContactVoice`) |
| Golpes | Material (chapa, piedra, tierra, energía) y fuerza, que sale del daño o de la velocidad del choque; cuatro versiones por caso y tono variable, nunca dos iguales seguidas (`ImpactSynth`). También suenan los choques contra muros (desde 6 m/s) y las caídas (desde 5 m/s). Un golpe cerca del jugador aparta los motores 0,2 s |
| Lejanía | A más de 35 m las explosiones y disparos grandes suenan en su versión lejana: menos agudos, comienzo blando y más sala (`SfxSynth.FAR_IDS`) |
| Armas | Cada arma reconocible a ciegas; el láser sube de tono con la rampa |
| Avisos | Fijación (pitido acelerado), integridad baja, Purga, cuota cumplida: siempre audibles por encima de la música |
| Música | Tema propio de cuatro compases, re menor pentatónico, galope de huayno a 112 pulsos por minuto; da cuatro vueltas y en cada una cambia una sola cosa, los acordes o el final (`ThemeSynth`). Capas según la partida, en la tabla de abajo (`ThemePlayer`) |
| Música del jugador | Carpeta `user://music/` (homenaje a cuando el original tocaba el CD que pusieras). Si hay alguna pista legible, la música propia calla |
| Ambiente | Un bucle de 8 s por área, con fundido de 1,2 s al cruzar (`AmbienceSynth`, `AmbiencePlayer`); tabla de abajo |
| Mezcla | Buses: Master → Música, SFX, Avisos, UI; los avisos ducken la música. Motor, golpes y ambiente van a SFX, que tiene limitador |
| Hacer sitio | Una explosión a menos de 30 m no suena más fuerte: música y ambiente bajan 6 dB en una décima y vuelven en curva en un segundo. Con un aviso a la vez manda el que más baja, no se suman |
| Quién se calla | Los sonidos sin posición comparten seis lugares. Cede el que menos importa: botón, golpe propio, aviso, y al final la sirena de la Purga, que nadie corta (`AudioDirector.Rank`) |
| Graves | Un solo dueño: en la explosión y en la torre manda el tono grave. Al quitarles el ruido, lo que hay bajo 120 Hz cambia 0,1 dB o menos |
| Eco | Uno solo para todos los sonidos sueltos del mundo (`RoomEcho`, bus `Sala`), según la zona de quien escucha. Bajo techo, cola de 1,1 a 2,5 s; a cielo abierto, 0,8 s y casi nada. Motores, llantas, ambiente, avisos y botones no pasan por él. En la web no se ha comprobado |
| Generación | `SoundBank` escribe todo en un hilo al arrancar y `SoundCache` lo guarda; lo que se pida antes se fabrica en el acto. La música y el ambiente esperan callados a estar listos |
| Bucles | Llevan repetidas detrás del final sus 8 primeras muestras (`SfxSynth.LOOP_GUARD`): sin ellas Godot hacía un clic por vuelta |
| Espera acelerada (×4) | Los sonidos duran lo mismo y a su tono, 8 dB más bajos, y el mismo no se repite antes de 0,3 s; avisos e interfaz no cambian (`AudioDirector.FAST_*`, 2026-12-24; valores sin oír por una persona). Los sonidos del mundo se cortan a 85–200 m, así que la cámara sigue de cerca a un bot (`MatchSpectator`): grabación de −32 dB de media, antes silencio |

**Tabla de arreglo.** Crecer es sumar a alguien, no subir el volumen: el nivel de cada capa es fijo. En el peor momento se quita el ritmo.

| Capa | Calma (menú, presentación, resultados) | Cuenta atrás | Ronda | Pelea | Cuota | Cuota y pelea | Destruido | Purga |
|---|---|---|---|---|---|---|---|---|
| Zampoñas graves | x | x | x | | x | | x | |
| Quena (el tema) | x | x | | x | | x | | |
| Quena lejana | | | | | | | x | x |
| Charango | | x | x | x | x | x | | |
| Bombo | | | x | x | x | x | | |
| Bajo electrónico | | | | x | | x | | |
| Zampoñas que contestan | | | | | x | x | | |
| Nota larga | | | | | | | | x |

La pelea dura en la música 7 s desde el último golpe dado o recibido.

| Área | Rasgo del ambiente |
|---|---|
| 0 Hub | El óculo sopla como la boca de una botella |
| 1 Patio de ingreso | Tubos de luz y el panel que cuenta, un clic por segundo |
| 2 Taller | Telares que no paran |
| 3 Galería | Rejas y cadenas lejos, con eco de nave |
| 4 Patio de vigilancia | Viento y el motor del reflector, que va y vuelve |
| 5 Cancha | Viento; la malla y los fierros del arco tintinean |
| 6 Tanque de agua | Viento; gotas dentro de la chapa |
| 7 Chimenea | Viento; el tiro canta grave, con su quinta |
| 8 Andenes | Viento; el ichu silba en agudo |

Niveles y timbres están medidos (2026-12-25), no oídos: falta que una persona los escuche.

## 6. Licencias de assets

- Solo assets **originales del equipo** o con licencia **CC0 / CC-BY / OFL** compatible con distribución.
- Cada asset externo se registra en `game/assets/LICENSE-ASSETS.md`: archivo, autor, licencia, URL.
- **Prohibido:** extraer, trazar o "inspirarse de cerca" en modelos, texturas, sonidos o música del juego original o de cualquier otro juego.
