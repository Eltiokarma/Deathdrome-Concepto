# 02 · Combate y balance

Todos los números de este documento están en [`data/balance.json`](../data/balance.json). **Si hay diferencia, manda el JSON.**

Unidades: metros (m), segundos (s), puntos de integridad (PI). Un Runner de blindaje medio tiene **200 PI** (desde 2026-12-17; antes 100); el HUD muestra la integridad como % de su máximo.

---

## 1. Metas de diseño del balance

| Meta | Valor objetivo | Por qué |
|---|---|---|
| TTK solo con láser, por los costados, Runner medio | **~13 s** (antes 4–5 s) | Desde 2026-12-17 el láser es daño bajo: hostiga y remata, no decide el duelo |
| TTK con láser de frente | **~18 s** | Encarar al rival es una defensa real |
| Kill con secundarias | **2 impactos** (misil 100, onda 110 → 35; subidos el 2026-12-17 tarde porque las bajas se partieron por la mitad) | Las armas son de daño medio a fulminante: deciden los duelos |
| Muerte instantánea | Solo Purga y combo torre + otro daño (la barrera dejó de serlo el 2026-12-17) | Lo instantáneo debe ser evitable y legible |
| Tiempo medio por kill del jugador | **40–70 s** en Dominio 1 | La cuota de 2 se cumple en ~2 min de 5 |

## 2. Reglas de daño

### 2.1 Orden de aplicación

Cada impacto produce un `DamageInfo { amount, type, source, direction, position }` y se procesa en este orden:

1. **Zona franca:** si el blanco o el atacante están en el Área 0 → daño = 0 (excepto tipo `PURGE`).
2. **Escudo de aparición** activo → daño = 0 (excepto `PURGE`).
3. **Coraza** activa → daño = 0 y sin efectos de estado (excepto `PURGE`).
4. **Multiplicador direccional** (solo tipo `LASER`): ver 2.2.
5. **Multiplicador del atacante** (stat de armas del Runner, solo `LASER`): ver [03](03_RUNNERS.md).
6. Restar de la integridad; si llega a 0 → destrucción.

**Precedencia de excepciones:** después de zona franca y autodaño, resolver los tipos letales antes del escudo/coraza. La regla letal siguiente prevalece sobre los pasos 2–3.

`PURGE` es daño **letal**: ignora todo excepto la zona franca. `BARRIER` solo es letal si `weapons.barrier.lethal` es true (hoy false: daño por golpe y velocidad); la barrera no existe dentro del Área 0, la Purga sí entra.

### 2.2 Dirección (láser)

Ángulo entre la dirección del impacto y el frente del blanco:

| Zona | Ángulo | Multiplicador |
|---|---|---|
| Frente | ±45° | ×0.70 |
| Costados | 45°–135° | ×1.00 |
| Espalda | ±45° por detrás | ×1.20 |

### 2.3 Atribución de kills

- La kill es de quien hizo el **último daño en los últimos 5 s**.
- Torre de fusión: la kill es de quien la **detonó**; si se detonó sola (por contacto del propio muerto), del último atacante en 5 s; si no hay, nadie.
- Purga: del último atacante en 5 s; si no hay, nadie.
- Suicidio o muerte sin atribución: no suma ni resta kills; −250 puntos.
- **Solo las kills atribuidas suman a la cuota.**

### 2.4 Autodaño

- Tus propias armas no te dañan, **excepto** la embestida (5 PI al impactar).
- Las torres dañan a todos, incluido quien las detona.
- Tu barrera no te daña; la de otros sí, según la velocidad del choque.

### 2.5 Reparación por defecto (2026-12-17)

- Todo Runner repara **2 PI/s** tras **4 s** sin recibir daño, sin pasar del máximo (`damage.repair.per_s`, `delay_s`). Cualquier golpe reinicia la espera.
- Es mínima a propósito: de 0 a 200 PI tarda 100 s. Sirve para que retirarse valga la pena, no para aguantar un duelo.
- Las demos de práctica del sandbox la apagan en sus blancos (`HealthComponent.repairs = false`).

## 3. Arma primaria: Láser

| Parámetro | Valor |
|---|---|
| Cadencia | 8 disparos/s (mantener botón) |
| Daño base | 1.0 PI por disparo → 8 DPS (antes 1.5 → 12) |
| Alcance | 150 m (desde 2026-11-06; antes 60 m, ajustado a la escala de dominios ×6) |
| Auto-apuntado | Cono de ±15° frente al Runner; elige el blanco más cercano al centro de la mira |
| Rampa | El multiplicador sube linealmente de ×1.0 a **×2.0** en 2 s de impacto continuo sobre el **mismo** blanco |
| Corte de rampa | Si pasan 0.4 s sin impactar a ese blanco, la rampa vuelve a ×1.0 |
| Munición | Infinita |
| Marcador | Triángulo sobre el blanco fijado, en el color del atacante |

**Daño acumulado** en impacto continuo, por los costados, multiplicador de armas 1.0:

- Durante la rampa (t ≤ 2 s): `D(t) = 8t + 2t²` → a los 2 s, 24 PI.
- Después: +16 PI/s.

### TTK solo láser (impacto continuo)

| Integridad del blanco | Costado | Espalda (×1.2) | Frente (×0.7) |
|---|---|---|---|
| 140 PI (blindaje 1) | 9.25 s | 7.79 s | 13.00 s |
| 170 PI (blindaje 2) | 11.12 s | 9.35 s | 15.68 s |
| **200 PI (blindaje 3)** | **13.00 s** | **10.92 s** | **18.36 s** |
| 230 PI (blindaje 4) | 14.88 s | 12.48 s | 21.04 s |
| 260 PI (blindaje 5) | 16.75 s | 14.04 s | 23.71 s |

Cálculo para el frente con 200 PI: hacen falta 200 / 0.7 = 285.7 PI "de costado" → 2 + (285.7 − 24) / 16 = 18.36 s.

### Discretización del prototipo (PUR-021)

La tabla anterior es continua. A 8 Hz, un impacto se resuelve cada 0,125 s; el primero ocurre tras un intervalo, no instantáneamente. Cada tiro integra la curva sobre su intervalo (multiplicador medio de la rampa), conservando exactamente el daño acumulado en los instantes de disparo. El tiempo real de destrucción se redondea al siguiente impacto: tolerancia de **un intervalo de tiro**, más el paso de física al observarlo. La curva continua conserva la comprobación numérica; exigir <2 % para todos los TTK discretos sería incompatible con esta cadencia. No se altera el DPS ni la tabla.

## 4. Arma primaria: Barrera

| Parámetro | Valor |
|---|---|
| Activación | Mantener botón; la moto deja una estela detrás |
| Energía máxima | 80 + 10 × stat de armas (110 con armas 3) |
| Consumo | 30 de energía/s |
| Duración con energía llena | ~3.7 s (armas 3) |
| Regeneración | 10/s, empieza 1.5 s después de soltar |
| Vida de cada segmento | 3.5 s |
| Altura del segmento | 1.2 m → **se puede saltar** (apogeo del salto 2.5 m) |
| Efecto (2026-12-17) | Ya no mata al contacto: cada golpe quita 5 PI + 1 PI por m/s de la velocidad con que el rival venía contra ella, con tope de 35 (antes 10 + 2/m/s, tope 70). Un golpe por rival cada 0,6 s. Rozarla de largo o quedar encima quita solo los 5 base (`weapons.barrier.impact_damage_*`, `hit_cooldown_s`, `lethal: false`) |
| Restricción | Deshabilitada en el Área 0; los segmentos que entren al Área 0 se disipan |
| Bonus | +250 puntos por kill con barrera |

Parámetros técnicos de la estela de prototipo: `segment_width_m=0.12`, `sample_interval_s=0.05`, `pool_size=96`, `rear_offset_m=1.2`, `max_gap_m=6`. La reserva no reemplaza segmentos vivos si se satura. La muestra conserva el resto temporal, con una emisión máxima por paso de física. El corte de continuidad evita unir teletransportes. En zona franca se disipa el segmento completo; en pendientes su caja cubre también el desnivel entre extremos.

## 5. Secundarias

Tres slots. Cada pickup llena un slot libre (se pueden repetir). Con los 3 llenos no recoges más. Ciclas con Q/E y disparas con el botón secundario.

| Arma | Dominio | Daño | Efecto | Detalle |
|---|---|---|---|---|
| **Misil rastreador** | 1 | 100 PI directo (antes 70; originalmente 40) | Sin daño radial | Fijación base de 0.6 s, modificada por la estadística de armas del Runner, en cono de ±20° hasta 175 m. Sin fijación sale recto. Velocidad 60 m/s, giro máximo 90°/s, vida 6 s. El HUD del Dominio 1 muestra el progreso y avisa al blanco desde que empieza la fijación. La eficacia de giros y saltos para esquivarlo requiere playtest |
| **Onda de choque** | 1 (antes 2; adelantada el 2026-12-17); carga 0,5 s antes de estallar | 110 PI en el centro → 35 PI en el borde (antes 80 → 25; originalmente 50 → 15) | Detona torres en el radio | Radio 10 m, altura 1.6 m, requiere línea de visión, no te daña |
| **Embestida** | 1 (antes 3; adelantada el 2026-12-23) | 80 PI + empuje (antes 60) | — | Fijación de 0.3 s a ≤ 25 m en cono de ±20°. Impulso de 1.0 s a ×2.2 de tu velocidad máxima, con dirección asistida. Si fallas, quedas lento 1.5 s. Te hace 5 PI |
| **Drenador** | 1 (antes 4; adelantado el 2026-12-23) | 50 PI en 5 s, 10 PI/s (antes 30, a 6 PI/s) | Vacía tu barrera y bloquea su regeneración 5 s | Proyectil de 40 m/s, alcance 50 m |
| **Látigo iónico** | 1 (antes 6; adelantado el 2026-12-23) | 30 PI (antes 20) | Aturde 1.5 s: sin dirección ni disparo, conserva el impulso | Rayo instantáneo de 15 m. Tras un aturdimiento, el blanco es inmune al aturdimiento 3 s |

### Hoja por arma: contra qué sirve y contra qué no

Cada arma tiene un punto débil. Si una nueva no lo tiene, sobra o está pasada. Los números salen de `balance.json`; el blanco de referencia tiene 200 PI.

| Arma | Úsala cuando | No sirve contra | Cómo avisa | Para destruir hacen falta |
|---|---|---|---|---|
| **Láser** | Lo tienes a la vista a menos de 150 m y puedes seguirlo 2 s o más | El de frente (×0,7), el escudo, quien se tapa cada 0,4 s | El haz se ve desde el primer tiro | 13 s seguidos de costado |
| **Barrera** | Te persiguen de cerca | Quien salta: mide 1,2 m y el salto llega a 2,5 m | La estela queda a la vista 3,5 s | 6 choques o más: 35 PI cada uno como máximo |
| **Misil** | Lo tienes de frente a menos de 175 m, sin nada en medio | Señuelo, escudo y muros | Pitido desde que empieza a fijar (0,6 s) y luego el viaje a 60 m/s | 2 |
| **Onda** | Te rodean, o el rival lleva escudo | Quien salta (1,6 m de alto), quien está a más de 10 m, un misil que te toque mientras carga | Carga 0,5 s | 2 en el centro; 6 en el borde |
| **Embestida** | Está a menos de 25 m, delante, y le queda la mitad o menos | Quien la esquiva: quedas a media velocidad 1,5 s. Al acertar pierdes 5 PI | Pitido y cuña que crece 0,3 s; después, el impulso | 3 |
| **Drenador** | Su barrera te molesta o huye herido | Coraza; más allá de 50 m no llega; no detiene a nadie | Proyectil a 40 m/s, sin guía | 4, sin que se repare |
| **Látigo** | Está a menos de 15 m y tienes otra arma lista | Quien está lejos, y el que acaba de ser aturdido (inmune 3 s) | No avisa: es la única. Por eso hace solo 30 PI | 7 |

**Cuánto avisa la embestida**, medido contra un rival quieto (`test_ram`): a 4 m, 0,37 s antes del golpe; a 12 m, 0,53 s; a 24 m, 0,77 s. Si se lanza sin fijar no hay aviso, pero sale recta.

### Implementación de misil y onda (2026-11-22)

- K/clic derecho consume una carga del slot seleccionado; Q/E cambia de slot. La espera compartida es `inventory.secondary_cooldown_s = 0.6`. Mantener pulsado dispara otra carga al terminar la espera. Zona franca, muerte, ascenso y fases sin combate impiden disparar y consumir cargas.
- La fijación exige un blanco vivo, visible, fuera de zona franca y no camuflado. Perder cono, alcance o línea de visión, cambiar a otra arma, morir o reaparecer reinicia el progreso. Una vez lanzado, el misil conserva su blanco mientras sea válido; si deja de serlo sigue recto, sin elegir otro automáticamente.
- El misil comprueba por rayos todo el tramo recorrido en cada paso de física para no atravesar paredes o barreras. Solo causa daño directo. Al golpear una torre la detona; el daño de esa explosión pertenece a la torre.
- La velocidad pasó de **32 a 60 m/s**. Contra Kuntur a 28.5 m/s, seis segundos permitían cerrar solo 21 m; ahora permiten cerrar 189 m y cubrir una persecución recta desde 175 m. Recorre como máximo 360 m respecto al mundo, sin heredar velocidad de la moto. Es un ajuste provisional comprobado en una persecución recta, no una medición de dificultad para esquivarlo.
- Las explosiones usan un cilindro analítico: distancia horizontal al centro del vehículo, solapamiento vertical de su colisionador y comprobación de visión. Suelo, plataformas y barreras pueden bloquearlas. Onda: 110 → 35 PI lineales, sin autodaño; torre: 110 → 40 PI, incluido el detonador. Ambas tienen 1.6 m de altura. Saltar evita el daño cuando el colisionador queda entero por encima.
- Disparar rompe escudo de aparición y camuflaje. El indicador `cloaked` ya es respetado por las armas, pero el ítem y sus efectos visuales siguen pendientes de PUR-048.
- En el Dominio 1 están disponibles misil y torres. La onda se prueba en `weapons_sandbox.tscn`; su desbloqueo de campaña sigue en Dominio 2.

### Implementación de embestida, látigo y drenador (2026-12-23)

- **Embestida.** Usa la misma fijación que el misil con sus propios `weapons.ram.lock_*`; sin fijación el impulso sale recto. Durante el impulso va a fondo, no dispara otra secundaria y, con blanco, la dirección lo busca sola al ritmo de giro del Runner. Al tocar a un rival: 80 PI, empuje de `push_mps` × (masa propia / masa del blanco) y 5 PI propios (pueden destruirte). Si el impulso se agota sin tocar a nadie, el tope de velocidad baja a `miss_slow_mult` durante `miss_slow_s`.
- **Látigo iónico.** El rayo va al rival más centrado dentro de 15 m y de un cono de ±25° (`aim_half_angle_deg`), con línea de visión; si no hay ninguno, se pierde y la carga se gasta. Aturdido, el Runner no gira, no salta ni dispara, y ni acelera ni frena; un aturdimiento corta una embestida en curso. La inmunidad de 3 s cuenta desde que termina el aturdimiento: en ese rato el látigo hace daño pero no aturde. Si el daño no entra (zona franca, coraza, escudo de aparición), tampoco aturde.
- **Drenador.** Proyectil recto, sin guía ni explosión; si hay un rival dentro de ±10° (`aim_half_angle_deg`) sale adelantado hacia donde estará. Al impactar vacía la barrera, bloquea su regeneración 5 s y deja 10 PI/s durante 5 s en dosis cada `tick_s` = 0,5 s (50 PI en total), atribuidos a quien disparó. Otro impacto reinicia la duración sin acumular. El escudo no lo para; la coraza y el escudo de aparición anulan cada dosis mientras duren.
- **Marca del estado.** Mientras dura el aturdimiento, tres chispas azules giran sobre el Runner; mientras dura el drenaje, un aro verde se cierra sobre él una y otra vez. Las ve cualquiera, no solo la víctima en su HUD, y se van con el estado o con la vida.
- Las reservas Mn con n = 3 (mód 4) de la sala 1 y las M3 de las demás reparten estas armas rotando con n y la sala: seis en total, dos de cada una. Las otras n = 3 y las n = 1 (mód 4) dan misil.

Combinaciones de referencia contra 200 PI (2026-12-17):
- Misil + misil.
- Onda en el centro + misil (o + ~1 s de láser).
- Torre (110 en el centro) + misil.
- Embestida + misil, o látigo + embestida + ~1 s de láser.

### Rebalanceo de embestida, látigo y drenador (2026-12-24)

| Arma | Antes | Ahora | Motivo |
|---|---|---|---|
| Embestida, daño | 60 PI | 80 PI | Es la de más riesgo (hay que chocar, cuesta 5 PI y fallar deja lento) y rendía 40 PI por disparo frente a 47 del misil |
| Embestida, empuje (`push_mps`) | 14 m/s | 9 m/s | Mandaba al rival a 23,5 m y lo sacaba de tiro; ahora, a 9,6 m (medido contra un Runner parado de masa estándar o ligera) |
| Látigo iónico, daño | 20 PI | 30 PI | Su valor es el aturdimiento; el daño solo acompaña |
| Drenador | 6 PI/s | 10 PI/s | Rendía 10 PI por disparo |

Reparto de las 33 armas de ataque de las salas: 15 misiles (antes 12), 12 ondas y 6 de las nuevas (antes 9). Lo medido está en [06](06_IA.md#purga-sin-cuota-2026-12-24). Sin jugar por una persona.

## 6. Ítems (uso inmediato, no ocupan slot)

| Ítem | Dominio | Efecto | Reaparición |
|---|---|---|---|
| **Orbe de salud** | 1 | +35 PI (sin pasar el máximo) | 25 s |
| **Crédito de vida** | 1 | +1 crédito (máx. 9). Uno por Dominio, en zona de llave | No reaparece en la ronda |
| **Llave** (roja / verde / azul) | 2 | Abre las puertas de su color en esa ronda | No reaparece en la ronda |
| **Camuflaje** | 7 | Invisible 6 s (destello a < 10 m); nadie te puede fijar; se rompe al disparar | 45 s |

Los pickups de arma reaparecen a los **10 s** de ser recogidos (antes 20).

## 6b. Defensas (2026-12-17)

Ocupan un slot de secundaria, como las armas, y se usan con el mismo botón (K / clic derecho); no rompen el escudo de aparición ni el camuflaje. Datos en `defenses.*`.

| Defensa | Efecto | Contra qué sirve |
|---|---|---|
| **Escudo** | 4 s que absorben láser y misil. La onda lo rompe y pega igual | Misil y láser |
| **Kit de reparación** | Cura 60 PI repartidos en 2 s, sin pasar del máximo | Desgaste |
| **Señuelo** | Bengala 6 m detrás, 3 s: los misiles que te persiguen van a ella y revientan; quien te estaba fijando empieza de cero | Misil fijado |
| **Coraza** | 3 s inmune a todo daño no letal (antes ítem del Dominio 5, 5 s) | Todo menos Purga |

Reparto en el Dominio 1: en cada sala, de cada cuatro pickups M, dos son misil (en seis sitios, un arma nueva ocupa el lugar de un misil), uno onda y uno defensa (`PenalAltiplanoGreybox.reserve_weapon`). Las salas 1 y 2, abiertas en la ronda 1, ya reúnen las cuatro defensas.

### Triángulo misil > onda > escudo > misil

- **Escudo > misil:** el escudo absorbe el misil (y el láser).
- **Onda > escudo:** la onda rompe el escudo y hace su daño completo.
- **Misil > onda:** la onda carga **0,5 s** antes de estallar (`weapons.shockwave.charge_s`); un misil que te alcance mientras carga la cancela y la carga se pierde.

Los bots usan señuelo, escudo o coraza (en ese orden) ante un misil encima o una fijación de más de la mitad; el kit, por debajo de la mitad de integridad; y coraza o escudo por debajo del 30 % con el rival a menos de 30 m. `--bots-sim` cuenta defensas usadas, escudos rotos y ondas canceladas.

Pendiente de decidir: elementos (fuego / hielo / descarga) y ataque / defensa / movilidad, que necesitan armas y poderes nuevos.

## 7. Torre de fusión

| Parámetro | Valor |
|---|---|
| Estado | Cargada (brilla) o descargada (apagada) |
| Detonación | Cualquier impacto de láser, contacto de un Runner, onda de choque o misil |
| Daño | 110 PI en el centro → 40 PI en el borde (antes 70 → 25) |
| Radio | 8 m |
| Altura de la explosión | 1.6 m → saltar en el momento justo la evita |
| Línea de visión | Requerida (no atraviesa paredes) |
| Recarga | 25 s |
| Cadena | Una torre puede detonar otra dentro de su radio, con 0.15 s de retraso |
| Bonus | +250 puntos por kill con torre |

## 8. Movilidad relevante para el combate

| Parámetro | Valor |
|---|---|
| Salto | Apogeo 2.5 m, tiempo de vuelo ~1.4 s, recarga 1.2 s |
| Sin control aéreo | Solo una corrección del 20 % de la dirección en el aire |
| Planeo (2026-12-17) | Salto mantenido en caída: cae a 2,5 m/s como máximo, 50 % de control, 3 s por vuelo (`movement.glide`) |
| Salida del hub | Los puntos de aparición están a 3 m (`respawn.spawn_drop_m`): se arranca cayendo |
| Choque contra pared | Sin daño; pierdes el 60 % de la velocidad |
| Choque Runner contra Runner | Sin daño (salvo embestida); rebote |

## 9. Muerte y reaparición

1. Integridad 0 → la moto explota y queda una **pira** 6 s.
2. El piloto se eyecta (pequeño, 10 PI, 6 m/s, sin armas) y tiene **2.5 s** para alejarse. *Implementado: huye en línea recta lejos del atacante; el láser solo lo apunta si no hay un Runner en la mira. El control del piloto por el jugador está pendiente.*
3. Si alguien lo mata: **mercy kill** (+500 puntos para el atacante, no suma a la cuota) y su reaparición tarda 2 s más.
4. Reaparición: **4 s** desde la muerte (6 s con mercy kill), en el Área 0, eyectado del portal.
5. **Escudo de aparición:** 3 s de invulnerabilidad; se cancela si disparas.
6. Reapareces con integridad completa, barrera llena y **slots vacíos**.
7. **Vidas contadas (2026-12-17):** 3 por ronda (`round.lives_per_round`). Sin vidas no reapareces hasta la ronda siguiente, que empieza con todos en pie y las vidas completas. El HUD y la cámara de grabación muestran `VIDAS n`; `--bots-sim` cuenta `bots_eliminated`.

## 10. Ronda

| Parámetro | Valor |
|---|---|
| Duración | 5:00 |
| Cuota | `min(2 + floor((dominio − 1) / 2) + (ronda − 1), 7)` |
| Áreas abiertas | Ronda 1: 1–2 · Ronda 2: 1–3 · Ronda 3: 1–4 |
| Inicio | 4 s de intro + cuenta inicial de 3 s (`round.countdown_s`); las compuertas abren a los 0:00 de la cuenta inicial |

Cuota por Dominio y ronda:

| Dominio | R1 | R2 | R3 |
|---|---|---|---|
| 1–2 | 2 | 3 | 4 |
| 3–4 | 3 | 4 | 5 |
| 5–6 | 4 | 5 | 6 |
| 7–8 | 5 | 6 | 7 |

## 11. Purga

| Parámetro | Valor |
|---|---|
| Inicio | Reloj en 0:00 |
| Aviso | Sirena y timer en rojo desde 0:30 |
| Avance en salas | 10 m/s desde el perímetro hacia las compuertas del Área 0 (15 m/s en el Dominio 8; siempre por debajo del Runner más lento, 18.5 m/s). Desde 2026-11-06; antes 3.5 m/s, ajustado a salas de 216 m |
| Cierre del Área 0 | El anillo se cierra hacia el portal en 10 s |
| Efecto | Muerte instantánea, sin reaparición en la ronda |
| Bots | Huyen hacia el Área 0 en cuanto la Purga empieza |

## 12. Puntaje

| Evento | Puntos |
|---|---|
| Kill | 1000 |
| Primera sangre de la ronda | +300 |
| Kill con barrera | +250 |
| Kill con torre | +250 |
| Mercy kill | +500 |
| Ronda superada | +2000 |
| Tiempo restante al escapar | +10 por segundo |
| Escapar durante la Purga | +1000 |
| Suicidio / muerte sin atribución | −250 |

El puntaje se acumula entre rondas y Dominios. El bonus temporal cuenta segundos completos (`floor`) del reloj capturado al entrar al portal; no resta los 3 s de ascenso. El bonus de Purga corresponde a entrar con reloj exactamente 0, aunque el ascenso termine después de comenzar la Purga.

## 13. Cómo balancear

1. **Toca el JSON, no el código.** Todo valor de este doc es una clave de `balance.json`.
2. **Mide antes de opinar.** El modo debug (F3) muestra DPS, rampa del láser y TTK real por duelo; el log de partida (`user://logs/match_*.csv`) registra cada impacto.
3. **Un cambio por PR**, con etiqueta `balance` y el antes/después de las métricas del punto 1.
4. Si un valor del JSON cambia, actualiza la tabla correspondiente de este doc en el mismo PR.


### Parámetros del ascenso de prototipo

`portal.ascent_s = 3` conserva la duración del GDD. `portal.ascent_height_m = 12` define únicamente el recorrido visual de ensayo. El tiempo restante de salida se captura al entrar al portal, antes del ascenso.

