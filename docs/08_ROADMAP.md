# 08 · Roadmap

Cada milestone termina en algo **jugable y demostrable**. Los issues tienen ID `PUR-NNN`; `scripts/seed_github.sh` lee este archivo y los crea en GitHub (cada `### PUR-...` es un issue y cada `## M...` un milestone).

**Formato de cada issue:** título, etiquetas, dependencias, descripción y criterios de aceptación. Un issue está **terminado** cuando todos sus criterios están marcados en el PR que lo cierra.

Etiquetas: `infra`, `gameplay`, `combat`, `ai`, `ui`, `level`, `art`, `audio`, `network`, `balance`, `docs`, `research`, `good first issue`, `design-decision`.

---

## M0 · Fundaciones

Objetivo: proyecto que abre, carga datos y pasa CI.

### PUR-001 · Crear proyecto Godot y estructura de carpetas
**Etiquetas:** `infra`, `good first issue`  
**Depende de:** —

Crear `game/project.godot` con renderer `gl_compatibility`, la estructura de [07 §2](07_ARQUITECTURA.md#2-estructura-del-repositorio) con `.gitkeep` donde haga falta, y las capas de colisión con nombre de [07 §7](07_ARQUITECTURA.md#7-capas-de-colisión).

**Criterios de aceptación**
- [x] El proyecto abre sin errores en la versión de Godot fijada en el README. (Godot 4.6.3; `scripts/check_project.py` y el CI lo importan desde cero.)
- [x] Las 9 capas de física tienen nombre. (`game/project.godot`, `[layer_names]`.)
- [x] `.gitignore` excluye `.godot/` y exportaciones. (también `/build/` y `/game/exports/`.)

### PUR-002 · Autoload Balance
**Etiquetas:** `infra`  
**Depende de:** PUR-001

Autoload que lee `data/balance.json` y `data/runners.json`, valida que existan todas las claves requeridas y expone getters tipados y los valores derivados de los Runners.

**Criterios de aceptación**
- [x] `Balance.get_f("weapons.laser.damage_per_shot")` devuelve 1.5. (hoy devuelve 1.0: el láser bajó de 1.5, ver [02 §3](02_COMBATE_Y_BALANCE.md#3-arma-primaria-láser); `test_balance.gd`.)
- [x] `Balance.runner("amaru").max_integrity` devuelve 100. (hoy devuelve 200: la integridad se duplicó el 2026-12-17; `test_balance.gd`.)
- [x] Una clave faltante produce un error claro al arrancar, con la ruta de la clave. (`test_missing_key_reports_full_path`.)
- [x] Tests GUT para las fórmulas de stats de los 8 Runners contra la tabla de [03](03_RUNNERS.md). (`test_all_eight_runners_match_documented_values`; las tablas de 03 estaban con los números viejos y se corrigieron el 2026-12-24.)

### PUR-003 · EventBus y enums
**Etiquetas:** `infra`, `good first issue`  
**Depende de:** PUR-001

Implementar `event_bus.gd` con las señales de [07 §3](07_ARQUITECTURA.md#señales-de-eventbus) y `enums.gd` con `DamageType`, `AreaId` y estados de ronda.

**Criterios de aceptación**
- [x] Todas las señales declaradas con tipos. (`autoload/event_bus.gd`.)
- [x] Ningún script fuera de `autoload/` declara señales globales. (fuera de `autoload/` solo hay señales propias de cada nodo, escuchadas por quien lo crea.)

### PUR-004 · Integración continua
**Etiquetas:** `infra`  
**Depende de:** PUR-001

Workflow de GitHub Actions que valide los JSON (`scripts/validate_data.py`), corra `gdlint` y los tests GUT en modo headless.

**Criterios de aceptación**
- [x] El workflow corre en cada PR y en `main`. (`.github/workflows/ci.yml`.)
- [x] Un JSON inválido o una suma de stats ≠ 12 rompe el build. (comprobado a mano el 2026-12-24 con un JSON roto y con un Runner que suma 13: `validate_data.py` sale con 1.)
- [x] Badge de estado en el README.

### PUR-005 · Escena de prueba greybox
**Etiquetas:** `level`, `good first issue`  
**Depende de:** PUR-001

`game/levels/_test/test_arena.tscn`: piso de 60×60 m, rampas de 15° y 25°, plataforma de 3 m, pasillo de 7 m, muro bajo, techo a 5 m en una zona.

**Criterios de aceptación**
- [x] Métricas según [04 §1](04_DOMINIOS_Y_NIVELES.md#1-métricas-no-negociables-sin-issue). (piso, rampas, pasillo, muro, plataforma y techo medidos en `test_arena.gd`.)
- [ ] Luz y entorno simples; corre a > 120 fps en GPU integrada.

---

## M1 · Manejo y cámara

Objetivo: manejar un Runner y que se sienta bien.

### PUR-010 · InputFrame y PlayerInput
**Etiquetas:** `gameplay`, `good first issue`  
**Depende de:** PUR-003

Clase `InputFrame` y nodo `PlayerInput` que la llena desde teclado y mando con el mapeo de [05 §6](05_HUD_Y_UI.md#6-controles-por-defecto).

**Criterios de aceptación**
- [ ] Teclado y mando funcionan a la vez sin conflicto.
- [x] Acciones registradas en el `InputMap` del proyecto con los nombres del doc. (`test_all_documented_actions_are_mapped`.)

### PUR-011 · RunnerMotor arcade
**Etiquetas:** `gameplay`  
**Depende de:** PUR-010, PUR-005

Movimiento con `CharacterBody3D`: suspensión de 4 rayos, alineación a la normal del piso, aceleración, frenado, giro y agarre lateral, choque con pared (−60 % de velocidad).

**Criterios de aceptación**
- [x] Sube rampas de 25° sin perder el contacto. (`test_ramp_25_climbs_and_keeps_contact`.)
- [x] No atraviesa paredes ni pisos al bajar despacio por una cornisa (prueba del fallo F5). (`test_slow_ledge_descent_does_not_fall_through_floor` y `test_wall_blocks_runner_at_high_speed`.)
- [x] Todos los valores salen de `Balance`. (`runner_motor.gd`; el choque con pared, en `test_wall_hit_costs_sixty_percent_once_per_contact`.)
- [ ] Video corto en el PR.

### PUR-012 · Stats de Runner aplicados
**Etiquetas:** `gameplay`  
**Depende de:** PUR-002, PUR-011

`Runner.setup(id)` aplica velocidad, aceleración, giro, agarre e integridad derivados.

**Criterios de aceptación**
- [ ] Cambiar de Kuntur a Lloqlla se nota claramente en velocidad y giro.
- [x] Panel de debug (F3) muestra los valores derivados. (en la práctica de conducción, `levels/_test/driving_sandbox.gd`.)

### PUR-013 · Salto
**Etiquetas:** `gameplay`, `good first issue`  
**Depende de:** PUR-011

**Criterios de aceptación**
- [x] Apogeo de 2.5 m ± 0.1, recarga de 1.2 s, control aéreo del 20 %. (`test_driving.gd`: apogeo, recarga y control aéreo.)

### PUR-014 · Cámara de persecución
**Etiquetas:** `gameplay`  
**Depende de:** PUR-011

Tres modos (cercana, lejana, cabina) con `SpringArm3D`, retraso suave de giro y mirar atrás.

**Criterios de aceptación**
- [x] Modo cercano: offset (0, 1.4, 3.6) m, inclinación −7°, FOV vertical 60°. (`test_camera_modes_and_close_offset`; la inclinación, en `camera.near`.)
- [x] Nunca atraviesa paredes. (`test_driving.gd`: pared alta, techo bajo y obstáculo detrás.)
- [x] La cámara no contiene lógica de juego. (`runner_camera.gd` solo lee posición, giro y botones de cámara.)

### PUR-015 · Render retro
**Etiquetas:** `art`, `good first issue`  
**Depende de:** PUR-001

Descartada el 26-dic-2026: Karma no quiere aspecto pixelado ([docs/09 §1](09_ARTE_Y_AUDIO.md#1-dirección)). El render es nativo.

**Criterios de aceptación**
- [ ] Escalado entero sin bordes borrosos a 1280×720 y 1920×1080.
- [ ] Opción conmutable en tiempo de ejecución.

---

## M2 · Combate base

Objetivo: dos Runners se pueden destruir con láser y barrera.

### PUR-020 · HealthComponent y DamageInfo
**Etiquetas:** `combat`  
**Depende de:** PUR-002, PUR-003

Implementar el orden de aplicación de daño de [02 §2.1](02_COMBATE_Y_BALANCE.md#21-orden-de-aplicación), la atribución de kills (último atacante en 5 s) y las señales de daño y destrucción.

**Criterios de aceptación**
- [x] Tests GUT para cada paso del orden (zona franca, escudo de aparición, coraza, dirección, stat). (`test_combat.gd`.)
- [x] Tests de atribución: torre, entorno, suicidio. (`test_combat.gd` y `test_round_progress.gd`.)
- [x] `PURGE` mata incluso con coraza; nada daña dentro del Área 0 salvo `PURGE`. (`test_protections_and_lethal_exceptions`.)

### PUR-021 · Láser con auto-apuntado y rampa
**Etiquetas:** `combat`  
**Depende de:** PUR-020, PUR-012

**Criterios de aceptación**
- [x] Cono de ±15°, alcance 150 m, 8 disparos/s, 1.5 PI base. (hoy 1.0 PI base; `weapons.laser` y `test_combat.gd`.)
- [x] Rampa ×1.0 → ×2.0 en 2 s; se reinicia a los 0.4 s sin impacto. (`test_ramp_resets_after_gap_and_target_switch`.)
- [x] Multiplicadores direccionales ×0.7 / ×1.0 / ×1.2. (`test_direction_and_attacker_stats`.)
- [x] Test de la curva continua de [02 §3](02_COMBATE_Y_BALANCE.md#ttk-solo-láser-impacto-continuo) con error < 2 %; el TTK observado a 8 Hz admite un intervalo de tiro más un paso de física (ver discretización en 02). (`test_continuous_curve_matches_table_for_all_integrities_and_directions` y el TTK real a 8 Hz.)

### PUR-022 · Barrera
**Etiquetas:** `combat`  
**Depende de:** PUR-020, PUR-011

**Criterios de aceptación**
- [x] Energía, consumo y regeneración según `balance.json`. (`test_barrier.gd`.)
- [x] Segmentos de 1.2 m de alto que duran 3.5 s, en pool (sin instanciar en caliente). (reserva de 96 segmentos creada al inicio.)
- [x] Letal para rivales, inofensiva para el dueño; se puede saltar. (desde el 2026-12-17 **ya no es letal**: daña según la velocidad del golpe, con tope; ver [02 §4](02_COMBATE_Y_BALANCE.md#4-arma-primaria-barrera). Lo demás, en `test_barrier.gd`.)
- [x] No se activa dentro del Área 0. (`test_safe_zone_blocks_emission_without_breaking_shield`.)

### PUR-023 · Muerte, pira y piloto
**Etiquetas:** `combat`, `art`  
**Depende de:** PUR-020

**Criterios de aceptación**
- [ ] Explosión + pira de fuego (sprite billboard animado) durante 6 s. *Greybox hecho (`entities/fx/pyre.gd`: destello y billboard animado por código, 6 s); falta el sprite de arte.*
- [x] Piloto eyectado de 10 PI que se mueve 2.5 s; matarlo emite `mercy_kill`. (`entities/pilot/pilot.gd`; huye solo del atacante, control del jugador pendiente)

### PUR-024 · Reaparición y escudo de aparición
**Etiquetas:** `combat`  
**Depende de:** PUR-023

**Criterios de aceptación**
- [x] Reaparece en el Área 0 a los 4 s (6 s tras mercy kill). (`round/round_respawner.gd`)
- [x] Escudo de 3 s que se cancela al disparar.
- [x] Integridad y barrera llenas, slots vacíos.

### PUR-025 · HUD mínimo
**Etiquetas:** `ui`, `good first issue`  
**Depende de:** PUR-020

Integridad, barrera, marcador de fijación del láser. Solo escucha señales.

**Criterios de aceptación**
- [x] Ningún script del HUD modifica estado de juego. (revisado `ui/hud/` el 2026-12-24: solo lee y escucha.)

---

## M3 · La ronda

Objetivo: una ronda completa de principio a fin en la arena de prueba.

### PUR-030 · RoundManager
**Etiquetas:** `gameplay`  
**Depende de:** PUR-020

Estados `LOADING → INTRO → COUNTDOWN → PLAYING → PURGE → RESULTS`, reloj de 5:00, cuota por fórmula.

**Criterios de aceptación**
- [x] Test de la fórmula de cuota contra la tabla de [02 §10](02_COMBATE_Y_BALANCE.md#10-ronda). (`test_quota_matches_all_24_reference_values`.)
- [x] Mensaje de intro con cuota. (`test_match_hud.gd`: «RONDA 1 — 2 BAJAS PARA ESCAPAR».)

### PUR-031 · Zona franca (Área 0)
**Etiquetas:** `gameplay`, `design-decision`  
**Depende de:** PUR-030

Implementa D-01. Soporta `hub_safe_mode`: `always` (por defecto), `round_start` y `off`.

**Criterios de aceptación**
- [x] En modo `always`, ningún arma dispara dentro y nadie recibe daño dentro (salvo la Purga). (`test_safe_zone.gd`, `test_missile.gd` y `test_barrier.gd`.)
- [x] Los segmentos de barrera que entran se disipan. (`test_safe_zone_dissipates_crossing_segment_with_both_endpoints_outside`.)

### PUR-032 · AreaTracker
**Etiquetas:** `gameplay`, `good first issue`  
**Depende de:** PUR-030

**Criterios de aceptación**
- [x] `area_changed` se emite una sola vez al cruzar cada umbral, sin parpadeos en el borde. (`round/area_tracker.gd`, margen de 1 m; `tests/test_domain_rounds.gd`)

### PUR-033 · Portal y ascenso
**Etiquetas:** `gameplay`, `art`  
**Depende de:** PUR-030

Implementa D-07: se abre solo para quien cumplió la cuota, iluminado en su color. Secuencia de ascenso por túnel vertical de 3 s.

**Criterios de aceptación**
- [x] Para quien no cumplió, el portal es sólido. (`test_closed_gate_physically_blocks_unqualified_runner`.)
- [x] Al entrar: cámara de ascenso, fundido, `runner_escaped` con el tiempo restante. (`entities/portal/round_portal.gd`; el tiempo, en `test_portal.gd`.)

### PUR-034 · La Purga
**Etiquetas:** `gameplay`  
**Depende de:** PUR-030

**Criterios de aceptación**
- [x] Avance de 10 m/s desde los perímetros; cierre del Área 0 en 10 s. (`round/domain_purge_field.gd` en el Dominio 1)
- [x] Mata sin reaparición; cubre el 100 % del volumen jugable (prueba de cobertura del Dominio 1; salas cerradas letales desde el inicio). Falta verificarlo en los dominios 2–8 cuando existan.
- [x] Aviso a 0:30 (sirena, reloj rojo). (`test_warning_and_new_round_reset` y `test_player_hud.gd`.)

### PUR-035 · Puntaje y atribución
**Etiquetas:** `gameplay`  
**Depende de:** PUR-020, PUR-030

**Criterios de aceptación**
- [x] Todos los eventos de [02 §12](02_COMBATE_Y_BALANCE.md#12-puntaje) suman o restan lo indicado. (`test_score.gd`.)
- [x] Solo las kills atribuidas cuentan para la cuota. (`test_round_progress.gd`.)

### PUR-036 · Compuertas por ronda
**Etiquetas:** `level`, `good first issue`  
**Depende de:** PUR-030

**Criterios de aceptación**
- [x] R1 abre áreas 1–2, R2 suma la 3, R3 suma la 4; las cerradas tienen luz roja. (`round/gate_controller.gd`, lee `round.open_areas_by_round`)

### PUR-037 · Portales de enlace entre salas
**Etiquetas:** `level`, `ai`  
**Depende de:** PUR-036, PUR-050

Pedido de Karma (2026-12-22): «interconectar más cada área, con portales». Ficha en [dominios/01](dominios/01_penal_altiplano.md#portales-de-enlace-2026-12-22-pedido-de-gerson).

**Criterios de aceptación**
- [x] Anillo 1↔2↔3↔4↔1 con dos portales al fondo de cada sala; un enlace solo está encendido con sus dos salas abiertas y todos se apagan durante la Purga. (`entities/portal/link_portal.gd`, `levels/domain_01/domain_link_portals.gd`; números en `link_portals`)
- [x] Solo cruzan Runners vivos, con corte de cámara, sonido, marca en el radar y salida sin choques. (`Runner.teleport_to`, `RunnerCamera.snap`; tres puestos de salida)
- [x] Los bots lo usan: enlace de navegación por pareja y rutas que cuentan el salto por su coste. (`DomainNavigation.route_length`: del fondo de la sala 1 al de la 2, 658 m por el hub y 114 m por el portal)
- [x] Los bots no saltan sin querer: la malla de navegación deja fuera las bocas y solo entra la ruta que toma el enlace. (`DomainNavigation._block_link_mouths`; antes 1 de cada 3 saltos era una vuelta por el mismo enlace en menos de 10 s; ahora 12 de 68 en doce rondas)
- [x] Ningún pickup ni placa a menos de `link_portals.pickup_clear_m` (17,5 m) de una boca: M8 y H2 de la sala 2 estaban a 7 m y 13 m del portal 2→1 y se movieron. (`tests/test_link_portal_clearance.gd`; el plano dibuja ahora armas, defensas y orbes)
- [x] Los bots no pisan una boca sin querer duelando, esquivando o desatascándose. (`BotBrain._avoid_mouths`, `DomainNavigation.mouth_ahead`; con sonda, semillas 1 y 2: 2 saltos no pedidos por la ruta de 80, antes 14 de 68)
- [x] Al salir de un portal el bot no reconsidera en el acto la pelea ni el pickup: lo hacía desde que se añadió la vigilancia y daba la mitad más de saltos y el doble de vueltas. (`BotBrain._on_teleported`, con prueba; cuatro semillas: 172 saltos y 14 vueltas en menos de 10 s → 115 y 7, sin cadenas de tres o más cruces seguidos)
- [x] Vueltas por el mismo enlace en menos de 10 s: de 17 de 130 saltos en `main` a 7 de 115, sin cadenas de tres o más cruces seguidos del mismo bot (cuatro semillas, 24 rondas). Con sonda, de las 7: en una el bot cruza a curarse y vuelve, en otra recoge un arma al otro lado y en 5 cambia de pelea nada más cruzar, porque la que perseguía dejó de contar o suena otra en la sala que dejó. (`ai.heat.sticky_mult`, sin medir, toca como mucho a una de esas cinco)
- [x] Plano generado con los datos del nivel. (`tools/domain_plan.tscn` → `docs/dominios/img/01_penal_altiplano_enlaces.svg`; `test_domain_plan.gd` falla si queda desfasado)
- [ ] Probado por una persona con mando: si se lee adónde lleva cada portal, si el corte de cámara marea y si sirve demasiado bien para huir.

### PUR-038 · Secciones antigravedad con botón
**Etiquetas:** `level`, `gameplay`  
**Depende de:** PUR-036, PUR-011

Pedido de Karma (2026-12-22): «botones de secciones antigravedad». Ficha en [dominios/01](dominios/01_penal_altiplano.md#secciones-antigravedad-y-botones-2026-12-22-pedido-de-gerson).

**Criterios de aceptación**
- [x] Dos secciones por sala, cada una con su placa: al pisarla, 15 s con la gravedad al 15 % dentro de la sección y 20 s de enfriamiento. (`entities/zones/antigrav_zone.gd`, `entities/zones/zone_button.gd`, `levels/domain_01/domain_antigrav.gd`; números en `antigrav`)
- [x] Un salto desde la placa llega del suelo a los miradores de +6 m. (`test_antigrav.gd`, con el nivel real)
- [x] Aviso en pantalla y sonido de encendido y apagado. (`EventBus.antigrav_started/ended`)
- [x] Los bots pisan las placas a propósito: cuando la pelea a la que van cae en la sección y la placa les queda de camino. (`ai/bot_plates.gd`, números en `ai.antigrav`, `test_bot_plates.gd`; con las semillas 1 y 2, 1,3 placas a propósito por ronda donde antes ninguna. Sin demostrar que encenderla dé ventaja; no usan el supersalto para subir a los miradores.)
- [ ] Probado por una persona con mando.

---

## M4 · Armas, ítems y peligros

Objetivo: el arsenal completo funcionando en la arena de prueba.

### PUR-040 · Inventario y pickups
**Etiquetas:** `combat`  
**Depende de:** PUR-020

**Criterios de aceptación**
- [x] 3 slots, repetibles, ciclado con Q/E; con los slots llenos no se recoge. (`components/inventory_component.gd`)
- [x] Pickups flotando y girando; reaparecen a los 20 s. (`entities/pickups/pickup.gd`; también el orbe de salud, +35 PI, 25 s)

### PUR-041 — Sistema de fijación
**Etiquetas:** `combat`  
**Depende de:** PUR-040

**Criterios de aceptación**
- [x] Fijación por cono, distancia y línea de visión; emite `lock_started` / `lock_lost`. (`components/missile_lock.gd`, `tests/test_missile.gd`)
- [x] El indicador `cloaked` impide fijar y rompe el seguimiento; el ítem de camuflaje completo sigue pendiente de PUR-048.

### PUR-042 — Misil rastreador
**Etiquetas:** `combat`  
**Depende de:** PUR-041

**Criterios de aceptación**
- [x] Valores de [02 §5](02_COMBATE_Y_BALANCE.md#5-secundarias); sin fijación sale recto. Rayos por tramo, daño directo y detonación de torres; no atraviesa paredes ni barreras. Prueba de persecución de Kuntur desde 175 m con velocidad de misil ajustada a 60 m/s.
- [ ] Se puede esquivar con un giro cerrado a velocidad media (prueba humana con 10 intentos: ≥ 5 esquivas).

### PUR-043 — Onda de choque
**Etiquetas:** `combat`  
**Depende de:** PUR-040

**Criterios de aceptación**
- [x] Volumen cilíndrico (r 10 m, h 1.6 m) con línea de visión (D-06). Se usa cálculo analítico y rayos por candidato, adecuado para los ocho Runners previstos, en lugar de `ShapeCast3D`. Se comprueba el solapamiento vertical del colisionador completo.
- [x] Atenuación lineal 50 → 15 PI; detona torres. (`components/blast_damage.gd`, `tests/test_fusion_tower.gd`)

### PUR-044 — Torre de fusión
**Etiquetas:** `combat`, `level`  
**Depende de:** PUR-043

**Criterios de aceptación**
- [x] Estados cargada / descargada visibles; recarga de 25 s.
- [x] Detonación por láser, contacto, onda o misil; cadenas con 0.15 s de retraso.
- [x] **El truco del salto funciona:** el colisionador entero por encima de 1.6 m evita el daño; pruebas geométricas y demostración con salto real en el campo de armas. El ajuste de dificultad del salto sigue pendiente de playtest humano.

Las secundarias ya pasan por `InputFrame`, inventario, daño, puntaje y cuota. Las pruebas cubren consumo y espera, protecciones, pérdida de fijación, reaparición y limpieza entre rondas. `weapons_sandbox.tscn` permite ensayar ambas armas sin alterar los desbloqueos del Dominio 1.

### PUR-045 · Embestida
**Etiquetas:** `combat`  
**Depende de:** PUR-041

**Criterios de aceptación**
- [x] 60 PI (80 desde el 2026-12-24) + empuje proporcional a la masa; 5 PI al atacante; penalización de 1.5 s al fallar. (2026-12-23: `components/runner_status.gd` y `components/secondary_weapon.gd`; fija como el misil, con sus propios `weapons.ram.lock_*`; `tests/test_ram.gd`. Desbloqueo adelantado del Dominio 3 al 1, porque es el único que existe: decisión por revisar. Rebalanceada el 2026-12-24: 80 PI y empuje de 9 m/s, que deja al rival a 9,6 m en vez de 23,5; sin jugar por una persona.)

### PUR-046 · Drenador
**Etiquetas:** `combat`  
**Depende de:** PUR-040

**Criterios de aceptación**
- [x] 6 PI/s (10 desde el 2026-12-24) durante 5 s; vacía y bloquea la barrera del blanco. (2026-12-23: `entities/projectiles/drain_projectile.gd` y `RunnerStatus.drain`; proyectil recto de 40 m/s y 50 m; `tests/test_drainer.gd`. Desbloqueo adelantado del Dominio 4 al 1. Rebalanceado el 2026-12-24: 10 PI/s y los bots lo sueltan a 25 m o menos; en simulación rinde 25 PI por disparo donde rendía 10.)

### PUR-047 · Látigo iónico
**Etiquetas:** `combat`  
**Depende de:** PUR-040

**Criterios de aceptación**
- [x] Rayo de 15 m, 20 PI (30 desde el 2026-12-24), aturdimiento de 1.5 s, inmunidad de 3 s. (2026-12-23: `components/ion_whip.gd`, `entities/fx/ion_arc.gd` y `RunnerStatus.stun`; aturdido conserva el impulso; `tests/test_ion_whip.gd`. Desbloqueo adelantado del Dominio 6 al 1. El Runner aturdido lleva tres chispas que giran sobre el casco y el drenado, un aro verde que se cierra sobre él, mientras dura el estado: `entities/fx/status_mark.gd`, `tests/test_status_mark.gd`.)

### PUR-048 · Ítems
**Etiquetas:** `combat`, `good first issue`  
**Depende de:** PUR-040

Orbe de salud, coraza, camuflaje, llaves y crédito de vida.

**Criterios de aceptación**
- [ ] Valores y reapariciones de [02 §6](02_COMBATE_Y_BALANCE.md#6-ítems-uso-inmediato-no-ocupan-slot). (Parcial: el orbe de salud está hecho y probado, y la coraza pasó a ser una defensa. Faltan crédito de vida, llaves y camuflaje.)

---

## M5 · Inteligencia artificial

Objetivo: siete bots que completan rondas de forma creíble.

### PUR-050 · Percepción
**Etiquetas:** `ai`  
**Depende de:** PUR-021

**Criterios de aceptación**
- [x] Cono ±70°, 150 m, línea de visión; oído a 25 m; memoria de 4 s. (`ai/bot_perception.gd`; la navegación horneada vive en `ai/domain_navigation.gd`)

### PUR-051 · BotBrain y estados base
**Etiquetas:** `ai`  
**Depende de:** PUR-050, PUR-040

`SALIR_HUB`, `BUSCAR_ARMAS`, `COMBATIR`, `CAZAR`.

**Criterios de aceptación**
- [x] El bot solo produce `InputFrame`. (`ai/bot_brain.gd` extiende `RunnerController`)
- [x] Reparto de salas al salir del hub. (`ai/bot_director.gd`, `ai/bot_scout.gd`. Desde 2026-12-22 no se reparten parejo: van a la sala abierta con más rivales, con un tope de `ai.states.max_bots_per_room` = 4 bots acudiendo a la misma; solo si todas están vacías se reparten. Ver PUR-056)

### PUR-052 · Estados de supervivencia y objetivo
**Etiquetas:** `ai`  
**Depende de:** PUR-051, PUR-033, PUR-034

`ESQUIVAR`, `RETIRADA`, `ESCAPAR`, `HUIR_PURGA`.

**Criterios de aceptación**
- [x] En 20 rondas de prueba, los bots que cumplen cuota escapan en ≥ 90 % de los casos. (`--bots-sim=20`: 48 de 48 el 2026-12-15; 65 de 66 tras el ajuste de puntería del 2026-12-16; ver relevo)

### PUR-053 · Tácticas
**Etiquetas:** `ai`  
**Depende de:** PUR-052, PUR-044

**Criterios de aceptación**
- [ ] Las 6 tácticas de [06 §2](06_IA.md#tácticas-dentro-de-combatir), cada una activable por dificultad. (Parcial: faltan `ram` y `whip_combo`, de los perfiles 4 y 5, que el Dominio 1 no usa.)

### PUR-054 · Perfiles de dificultad
**Etiquetas:** `ai`, `balance`  
**Depende de:** PUR-053

**Criterios de aceptación**
- [x] Perfiles 1–5 desde `balance.json`; reglas anti-frustración de [06 §4](06_IA.md#4-reglas-anti-frustración). (Las cuatro reglas tienen prueba; la ayuda tras tres muertes se apaga con `BotDirector.mercy_assist_enabled` / `ai.mercy_assist_enabled`. Desde 2026-12-23 el interruptor está en la pantalla de opciones, «Ayuda tras tres muertes»: llega al `BotDirector` de cada partida nueva y de la que esté en curso; `test_options.gd`.)

### PUR-055 · Depuración de IA
**Etiquetas:** `ai`, `good first issue`  
**Depende de:** PUR-051

**Criterios de aceptación**
- [x] F4 muestra estado, ruta y cono; log CSV de transiciones. (`ai/bot_debug_overlay.gd`; CSV con la capa visible o `--bots-log`)

### PUR-056 · Bots: armas por ruta y acudir a las peleas
**Etiquetas:** `ai`, `balance`  
**Depende de:** PUR-051, PUR-037

Decisión de Karma (2026-12-22): la ronda 3 se queda como embudo (cuota 4, 3 vidas) y lo que cambia es la IA: «que los bots capturen armas, vayan donde hay pelea». Detalle y tablas en [06 · Armas y peleas](06_IA.md#armas-y-peleas-2026-12-22).

**Criterios de aceptación**
- [x] Los pickups se eligen por longitud de ruta (con los portales de enlace contados por lo que cuesta cruzarlos) y se disputan: cada uno es del bot que llega antes. (`ai/bot_scout.gd`, bloque `ai.pickups`)
- [x] Los bots sin blanco acuden al foco de pelea con más calor por metro de ruta; sin ruido, a la sala con más rivales. (`ai/combat_heat.gd`, bloque `ai.heat`)
- [x] Medido antes y después con semillas fijas (`--bots-seed`). Ronda 3, con portales y antigravedad: 1,32 → 2,46 bajas por bot, 0,25 → 2,00 bots con cuota, 21,9 → 30,9 % del tiempo con un rival a la vista y 19,3 → 2,9 % solo en la sala.
- [x] Los bots no sueltan el arma que persiguen y la retirada dura un orbe (2026-12-23; `BotBrain._seek_pickup`, `_priority_state`, `BotScout.restore`). Cuatro semillas, ronda 3: sin arma de ataque 62,4 → 54,8 % del tiempo, 0,86 → 1,06 armas de ataque al empezar la pelea, 9,0 → 11,3 misiles y ondas disparados por bot; bajas por bot sin cambio (2,16 → 2,21). Cuesta 4–6 puntos de tiempo en COMBATIR. Tablas en [06 · Llegar armados](06_IA.md#llegar-armados-2026-12-22-y-23).
- [x] El tiempo sin ninguna secundaria baja del 30 % que se buscaba (2026-12-23): 23,1 ± 1,0 % con un arma sobre cada punto de aparición del hub (`PenalAltiplanoGreybox.spawn_weapons`), 34,3 ± 1,3 % sin ellas; la primera arma de cada vida llega a los 0,4 s en vez de a los 16,6 (24 rondas por lado). Las bajas y la cuota no cambian. Las otras dos palancas siguen sin activar: `respawn.keep_secondaries` (existe, en `false`) e `inventory.weapon_pickup_respawn_s`. Coste: las armas están en la zona segura; lo decide Karma. Tabla en [06](06_IA.md#llegar-armados-2026-12-22-y-23).
- [ ] En la ronda 1 los choques entre Runners subían de 2,2 a 3,4 por bot y minuto (cuatro rondas). Con ocho rondas por celda (2026-12-23): 2,7 ± 0,6 en `main` y 2,0 ± 0,5 con los arreglos; en la ronda 3, 2,2 ± 0,2 y 3,3 ± 0,8. No se distingue un cambio; falta medirlo con más rondas. El 2026-12-23 se encontró una causa aparte: con los lados de duelo alternos, dos bots pegados se iban juntos contra la pared (4,49 ± 0,46 choques por bot y minuto en 24 rondas); con el lado por pareja, 2,58 ± 0,19. El árbol final da 3,01 ± 0,32.
- [ ] Jugado por una persona: si los bots que acuden en grupo se sienten injustos.

---

## M6 · HUD, menús y campaña

Objetivo: el juego completo envuelto en su interfaz.

### PUR-060 · HUD completo
**Etiquetas:** `ui`  
**Depende de:** PUR-025, PUR-040

**Criterios de aceptación**
- [ ] Todos los elementos de [05 §3](05_HUD_Y_UI.md#3-elementos), teñidos con el color del Runner. (Parcial: marcador de partida, registro de bajas, mensajes centrales y radar en `ui/hud/`. Desde 2026-12-23 las partidas del menú llevan el HUD del jugador, `ui/hud/player_hud.gd`: reloj con sus colores y fase de Purga, bajas / cuota con aviso de portal abierto, vidas, puntos y área arriba al centro; ranuras de secundarias, integridad y barrera abajo a la izquierda, todo con el color del Runner; `test_player_hud.gd` y `test_player_hud_match.gd`. En esas partidas se ocultan el título, las ayudas de teclas y la etiqueta de depuración del banco, que sigue igual sin menú. Los créditos se ven en el menú y en el fin de ronda, no en el HUD. Faltan llaves, rampa de la primaria, etiqueta ALERTA, íconos de arma y el escalado entero: lista en [05 §3](05_HUD_Y_UI.md#estado-de-la-implementación-pur-060-2026-12-23).)

### PUR-061 · Kill feed y mensajes
**Etiquetas:** `ui`, `good first issue`  
**Depende de:** PUR-060

**Criterios de aceptación**
- [ ] Mensajes de [05 §3](05_HUD_Y_UI.md#mensajes-centrales) con sus colores y duraciones. (Parcial: `ui/hud/center_messages.gd` muestra los que ya tienen señal en `EventBus` y `ui/hud/kill_feed.gd` lleva el registro de bajas. En las partidas del menú, sin el título del banco, marcador y registro suben al margen superior (`MatchHud.start_player_hud`). Pendiente de Karma: posición del registro y textos «BAJAS» / «REMATE» frente a los literales de 05.)

### PUR-062 · Radar
**Etiquetas:** `ui`  
**Depende de:** PUR-060

**Criterios de aceptación**
- [x] Rotado con el jugador, 150 m, marcadores de borde, pickups, portal y frente de la Purga. (`ui/hud/radar.gd`; alcance en `hud.radar_range_m`; Tab lo amplía.)

### PUR-063 · Menú principal y opciones de partida
**Etiquetas:** `ui`  
**Depende de:** PUR-002

**Criterios de aceptación**
- [ ] Flujo de [01 §3.3](01_GDD.md#33-flujo-de-pantallas) navegable con teclado, mando y ratón. (Parcial: menú principal, selección de Runner, partida contra 7 bots y pausa con salida al menú en `ui/menus/`. Desde 2026-12-23 hay pantalla de opciones desde el menú principal y desde la pausa —volumen general, de efectos y de música, pantalla completa y ayuda tras tres muertes—, guardada en `user://settings.json` con esquema versionado por el autoload `UserSettings`: `ui/menus/options_screen.gd`, `option_row.gd`, `autoload/user_settings.gd`, `test_options.gd`. Desde 2026-12-24 hay pantalla de controles con remapeo (`controls_screen.gd`) y casillas de contraseña (`password_screen.gd`). Faltan título, guía, récords, selección de Dominio y bloqueo de Runners; el mando no se probó con hardware, ni el cambio a pantalla completa en una ventana real, ni el volumen de oído.)
- [x] Vista 3D del Runner girando con barras de stats. (`ui/menus/runner_select.gd` con la silueta de `RunnerModel`.)

### PUR-064 · Pausa, fin de ronda y fin de Dominio
**Etiquetas:** `ui`  
**Depende de:** PUR-063, PUR-035

**Criterios de aceptación**
- [x] Resumen con desglose de puntos; contraseña al terminar un Dominio. (Pausa, fin de ronda y resumen del Dominio en `round/match_flow.gd`, `ui/menus/match_results_screen.gd` y `ui/menus/pause_menu.gd`; contraseña en `round/domain_password.gd`; `test_match_flow.gd`, `test_domain_password.gd`. Con el jugador fuera de la ronda, el juego corre a ×4 (`round/round_fast_forward.gd`) y desde 2026-12-24 la cámara sigue de cerca a un bot, `round/match_spectator.gd`, para que se vea y se oiga la pelea.)

### PUR-065 · Guardado, contraseñas y créditos
**Etiquetas:** `gameplay`  
**Depende de:** PUR-064

**Criterios de aceptación**
- [x] `user://save.json` con esquema versionado. (`autoload/game_state.gd`; se escribe aparte y se renombra, y un archivo ilegible se guarda como `.bak`; `test_game_state.gd`.)
- [ ] Contraseña válida restaura Dominio y créditos; inválida muestra error. (Parcial, 2026-12-24: las casillas están en el menú, `ui/menus/password_screen.gd`; la inválida avisa y la del Dominio 1 restaura sus créditos. La del Dominio 2 se reconoce, pero ese Dominio no existe.)
- [x] Fallar ronda cuesta 1 crédito; 0 créditos = Game Over. (reiniciar o salir con la ronda ya perdida también cobra; el Game Over vuelve a la ronda 1 del Dominio con 3 créditos; `test_match_flow.gd`.)

### PUR-066 · Accesibilidad y traducción
**Etiquetas:** `ui`  
**Depende de:** PUR-060

**Criterios de aceptación**
- [ ] Opciones de [05 §5](05_HUD_Y_UI.md#5-accesibilidad-desde-m6); textos en `.csv` de traducción (ES base, EN segundo). (Casi: están las cinco opciones y `game/locale/purga.csv`, con `test_accessibility.gd`, `test_control_bindings.gd` y `test_translation.gd`. No se marca porque el modo daltónico usa la inicial de cada Runner en vez de un patrón, y eso lo decide Karma. Falta también que alguien revise el inglés; los bancos de práctica siguen solo en español.)

---

## M7 · Vertical slice: Dominio 1 (Penal Altiplano)

Objetivo: **una demo pública** de un Dominio completo con arte, audio y bots.

### PUR-070 · Ficha y plano del Dominio 1
**Etiquetas:** `level`, `docs`  
**Depende de:** —

**Criterios de aceptación**
- [x] `docs/dominios/01_penal_altiplano.md` con la plantilla de [04 §3](04_DOMINIOS_Y_NIVELES.md#ficha-de-dominio-plantilla) y plano. (todas las secciones de la plantilla; planos en `docs/dominios/img/`.)

### PUR-071 · Blockout y navegación del Dominio 1
**Etiquetas:** `level`  
**Depende de:** PUR-070, PUR-036

**Criterios de aceptación**
- [ ] Checklist de [04 §5](04_DOMINIOS_Y_NIVELES.md#5-checklist-de-calidad-de-nivel) completo.

### PUR-072 · Kit modular y arte del Dominio 1
**Etiquetas:** `art`, `level`  
**Depende de:** PUR-071

**Criterios de aceptación**
- [ ] Assets originales con licencia registrada en `LICENSE-ASSETS.md`; presupuesto de [09](09_ARTE_Y_AUDIO.md). (Primera versión del 2026-12-25: hub, corredores y cuatro salas, `art/domain_01/`, `game/assets/LICENSE-ASSETS.md`, `test_domain_art.gd`. Cumple el presupuesto de triángulos. Pickups, torres y portales tienen modelo propio (`art/props/`, `test_props.gd`) y se sumaron cuatro patios. **Falta el visto bueno de Karma.**)

### PUR-073 · Audio base
**Etiquetas:** `audio`  
**Depende de:** PUR-042

**Criterios de aceptación**
- [x] SFX de motor, láser, barrera, misil, explosión, aviso de fijación, sirena, Purga, ascenso. (Sintetizados por código en `audio/sfx_synth.gd`, sin archivos de audio; los reproduce el autoload `GameAudio`. Nadie los ha oído aún con altavoces: solo se midió el volumen de la pista.)
- [x] Carpeta `user://music/` para la música del jugador (OGG/MP3), además de la propia. (`audio/music_player.gd` reproduce la carpeta; la propia es `audio/theme_synth.gd`.)

### PUR-074 · Benchmark y optimización
**Etiquetas:** `infra`  
**Depende de:** PUR-072, PUR-054

**Criterios de aceptación**
- [ ] `bench_domain01.tscn`: ≥ 60 fps medios y ≥ 45 mínimos en GPU integrada objetivo con 8 Runners. (La escena existe desde 2026-12-24: `game/tools/bench_domain01.tscn`, `test_bench_report.gd`. **Falta correrla en una GPU integrada**: sin GPU no emite veredicto. En 20 s de la ronda 3 llegó a 527 llamadas de dibujo y 77 998 triángulos el 2026-12-24, y a **90 y 34 894** el 2026-12-25, ya con el arte y los patios del Dominio 1; el máximo es 300 y 80 000, de [07 §8](07_ARQUITECTURA.md#8-rendimiento-presupuesto-en-gpu-integrada-60-fps).)

### PUR-075 · Playtest y primer pase de balance
**Etiquetas:** `balance`  
**Depende de:** PUR-074

**Criterios de aceptación**
- [ ] ≥ 5 testers, ≥ 20 rondas registradas; métricas de [02 §1](02_COMBATE_Y_BALANCE.md#1-metas-de-diseño-del-balance) medidas y ajustadas.
- [ ] Informe en `docs/playtests/2027-xx-xx.md`.

---

## M8 · Multijugador LAN

### PUR-080 · Servidor autoritativo
**Etiquetas:** `network`  
**Depende de:** PUR-075

**Criterios de aceptación**
- [ ] Clientes envían `InputFrame`, servidor simula y difunde a 30 Hz; predicción local e interpolación de 100 ms.

### PUR-081 · Lobby LAN
**Etiquetas:** `network`, `ui`  
**Depende de:** PUR-080

**Criterios de aceptación**
- [ ] Descubrimiento por broadcast en LAN, elección de Runner, listo/no listo, hasta 8 jugadores.

### PUR-082 · Combate sincronizado
**Etiquetas:** `network`, `combat`  
**Depende de:** PUR-080

**Criterios de aceptación**
- [ ] Daño, fijaciones, barrera y torres consistentes con 100 ms de latencia simulada.

### PUR-083 · Modo cuota en LAN
**Etiquetas:** `network`, `gameplay`  
**Depende de:** PUR-082

**Criterios de aceptación**
- [ ] Ronda completa con portal y Purga para 2–8 jugadores humanos, con bots de relleno.

---

## M9 · Campaña completa

### PUR-090 · Dominio 2 · Lago Negro (olas sólidas)
**Etiquetas:** `level`  
**Depende de:** PUR-075

**Criterios de aceptación**
- [ ] Superficie de olas jugable sin atascos; checklist de nivel completo.

### PUR-091 · Dominio 3 · Socavón
**Etiquetas:** `level`  
**Depende de:** PUR-090

**Criterios de aceptación**
- [ ] Ascensores y pozos; checklist de nivel completo.

### PUR-092 · Dominio 4 · Salar
**Etiquetas:** `level`  
**Depende de:** PUR-091

**Criterios de aceptación**
- [ ] Piso reflectante dentro del presupuesto; checklist completo.

### PUR-093 · Dominio 5 · Fragua
**Etiquetas:** `level`  
**Depende de:** PUR-092

**Criterios de aceptación**
- [ ] Magma de 20 PI/s; los bots lo evitan; checklist completo.

### PUR-094 · Dominio 6 · Glaciar
**Etiquetas:** `level`  
**Depende de:** PUR-093

**Criterios de aceptación**
- [ ] Zonas de hielo con agarre ×0.6; checklist completo.

### PUR-095 · Dominio 7 · Huaca
**Etiquetas:** `level`  
**Depende de:** PUR-094

**Criterios de aceptación**
- [ ] Terrazas verticales navegables por bots; checklist completo.

### PUR-096 · Dominio 8 · La Purga
**Etiquetas:** `level`  
**Depende de:** PUR-095

**Criterios de aceptación**
- [ ] Purga ×1.5, cuota máxima, cierre de campaña con créditos finales.

