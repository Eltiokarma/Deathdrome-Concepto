# 05 · HUD y UI

## 1. Principios

1. **El HUD informa amenazas antes que estadísticas.** Lo que te puede matar va en rojo y en el centro de la pantalla.
2. **Teñido del Runner.** Barras, marcos y marcador de fijación usan el color del Runner del jugador.
3. **Marco delgado.** El original usaba un marco metálico que comía ~25 % de la pantalla. Nosotros: barras superior e inferior de ≤ 12 % de alto cada una, en 16:9.
4. **Escalado entero.** Todo el HUD se dibuja a 640×360 y se escala ×2/×3/×4 con filtro *nearest* para nitidez.

## 2. Distribución

```
┌──────────────────────────────────────────────────────────────────────┐
│ [LLAVES ●●●]   [ 4:56.8 ]   [ FALTAN 2 KILLS ]      [ 12 580 ] [3K] │  ← barra superior
│                                                                      │
│                ZURDO MATÓ A CHASKI CON MISIL                         │  ← kill feed (centro alto)
│                                                                      │
│                     ▼ (marcador sobre blanco)                        │
│                                                                      │
│                    ⚠ TE TIENEN FIJADO ⚠                              │  ← avisos críticos
│                                                                      │
│                         [ Runner ]                                   │
│ [≡][◯][◯][◯]  [▬▬▬▬ barrera ▬▬▬]  [ 84 % ]  [ÁREA 2]  [radar ▢]     │  ← barra inferior
│ [◆◆◆◇◇◇◇◇◇ créditos]               [ALERTA]                          │
└──────────────────────────────────────────────────────────────────────┘
```

## 3. Elementos

### Barra superior

| Elemento | Contenido | Comportamiento |
|---|---|---|
| **Llaves** | 3 casillas: roja, verde, azul | Se encienden al recogerlas; se vacían al terminar la ronda |
| **Reloj** | `M:SS.d` | Blanco; amarillo desde 1:00; rojo parpadeante desde 0:30; en la Purga muestra `PURGA` |
| **Estado** | `FALTAN N KILLS` / `AVANZA` | `AVANZA` en el color del Runner y con flecha al portal |
| **Puntaje** | Acumulado | Animación de conteo al sumar |
| **Kills** | `N K` en la ronda | — |

### Barra inferior

| Elemento | Contenido | Comportamiento |
|---|---|---|
| **Primaria** | Ícono del láser y estado de rampa (3 rayas que se llenan) | La rampa muestra el multiplicador ×1.0 → ×2.0 |
| **Slots secundarios** | 3 círculos con el ícono del arma | El seleccionado tiene marco brillante; vacío = círculo oscuro |
| **Barrera** | Barra horizontal en color del Runner | Parpadea al estar bloqueada por el drenador |
| **Integridad** | `NN %` | Verde > 60 %, amarillo 30–60 %, rojo < 30 %; sacudida al recibir daño |
| **ALERTA** | Etiqueta roja | Visible si: te fijaron un misil, integridad < 25 % o la Purga está a < 15 m |
| **Área** | `ÁREA N` | Cambia al cruzar un umbral de área |
| **Radar** | Cuadrado de 64×64 px, 150 m de alcance (igual al láser desde la escala ×6), rotado con el jugador | Enemigos como puntos de su color; fuera de rango, triángulos en el borde; pickups como cruces pequeñas; portal abierto en tu color; frente de la Purga como borde rojo |
| **Créditos** | Hasta 9 rombos | — |

### En el mundo (3D, sobre la escena)

| Elemento | Detalle |
|---|---|
| **Marcador de fijación** | Triángulo invertido sobre el blanco del láser, en tu color; se llena según la rampa |
| **Fijación de misil** | Cuadro que se cierra sobre el blanco durante los 0.6 s |
| **Indicador fuera de pantalla** | Flecha en el borde hacia el portal (solo en estado `AVANZA`) |
| **Nombres** | Sobre cada Runner a < 25 m, en su color |
| **Reloj diegético** | Sobre las compuertas del Área 0 |

### Mensajes centrales

| Mensaje | Color | Duración |
|---|---|---|
| `RONDA N — X KILLS PARA ESCAPAR` | Blanco | 4 s (intro) |
| `¡VAMOS!` | Color del Runner | 1 s |
| `X MATÓ A Y CON ARMA` | Color del atacante | 3 s, máx. 3 líneas en pila |
| `MISIL RECOGIDO` (y demás) | Blanco | 1.5 s |
| `TE TIENEN FIJADO` | Rojo parpadeante | Mientras dure la fijación |
| `CUOTA CUMPLIDA — VUELVE AL ÁREA 0` | Color del Runner | 3 s |
| `PURGA` | Rojo | 3 s al empezar |
| `MERCY KILL +500` | Dorado | 1.5 s |

### Estado de la implementación (PUR-060, 2026-12-23)

El HUD del jugador vive en `game/ui/hud/` (`player_hud.gd` y sus tres paneles) y solo aparece en las partidas lanzadas desde el menú; el banco de pruebas conserva su etiqueta de depuración. Se oculta cuando la cámara activa no es la del jugador, igual que el radar. Lo que hoy se aparta de las tablas de arriba:

| Zona | Qué hay | Diferencia con este documento |
|---|---|---|
| **Arriba al centro** (`hud_round_panel.gd`) | Rótulo `RONDA N · ÁREA N` (en un patio, `PATIO 1–2`: las dos salas que une), reloj `M:SS.d`, y debajo bajas / cuota, vidas y puntos; última línea de estado | Un panel centrado en vez de una barra de lado a lado. El estado dice `FALTAN N BAJAS` y `PORTAL ABIERTO · VUELVE AL ÁREA 0` (no `KILLS` ni `AVANZA`); las bajas de la ronda van junto a la cuota (`1 / 2`), sin el `N K` aparte; el área va en el rótulo de arriba y no en la barra inferior. Al reloj rojo parpadeante lo acompaña el rótulo `PURGA INMINENTE`; con el jugador destruido el estado dice `DESTRUIDO · REAPARECES EN N s`, `SIN VIDAS · FUERA DE LA RONDA` o `PURGADO` |
| **Arriba a la derecha** | Marcador de los 8 Runners y, debajo, el registro de bajas | El registro no va en el centro alto |
| **Abajo a la izquierda** (`hud_weapon_slots.gd` sobre `hud_vitals_panel.gd`) | Tres ranuras con el nombre del arma; integridad y barrera como barras con su cifra | Ranuras rectangulares con el nombre en español en vez de círculos con ícono (aún no hay íconos); la fijación propia (`FIJANDO NN %` / `FIJADO`) se lee en ese panel. La integridad se da en PI (`104 / 230`) y no en `NN %`; los umbrales de color son los de la tabla (`hud.integrity_ok_fraction`, `hud.integrity_critical_fraction`) y llevan palabra: `BAJA`, `CRÍTICA`. La barrera añade `BLOQUEADA` (drenador) y `AGOTADA` |
| **Abajo a la derecha** | Radar | — |

Los colores del reloj salen de `round.clock_yellow_at_s` y `round.warning_at_s`. Paneles, barra de barrera y ranura seleccionada llevan el color del Runner del jugador.

**Pendiente** (el juego aún no tiene el dato o no se ha hecho):

- Llaves: no existen en el juego. Créditos: existen desde el 2026-12-24 y se ven en el menú y en el fin de ronda, no en el HUD.
- Primaria: ícono del láser y rampa (la rampa no se expone fuera de `LaserWeapon`).
- Etiqueta `ALERTA` (misil fijado sobre ti, integridad < 25 %, Purga a < 15 m). Hoy avisan por separado `TE TIENEN FIJADO` y la palabra `CRÍTICA`.
- Animación de conteo del puntaje, sacudida al recibir daño y flecha hacia el portal.
- Íconos de arma en las ranuras.
- Escalado entero desde 640×360 con filtro *nearest* (principio 4): el HUD se dibuja a 1280×720 y se estira con la ventana.
- El panel de la ronda mide 146 px de alto a 720 (20 %), más que el 12 % del principio 3, aunque solo ocupa 360 px de ancho.

## 4. Menús

Todos los menús son navegables con teclado, mando y ratón. Fuente pixel monoespaciada de licencia libre (por ejemplo, de la familia OFL).

| Pantalla | Contenido |
|---|---|
| **Título** | Logo de PURGA, "PRESIONA CUALQUIER TECLA" |
| **Menú principal** | Empezar · Opciones · Controles · Guía de entrenamiento · Récords · Créditos · Salir |
| **Opciones de partida** | ¡VAMOS! · casillas de contraseña · Runner (vista 3D girando + stats en barras) · Dominio (emblema + nombre; bloqueados con candado) |
| **Guía de entrenamiento** | Una página por arma e ítem: ícono, video corto en bucle, números clave |
| **Fin de ronda** | Kills, tiempo restante, desglose de puntos, botón continuar |
| **Fin de Dominio** | Puntaje, tabla final y contraseña del siguiente Dominio (hecha el 2026-12-24: seis signos, «RYX-MRF»; sin I, O, 0 ni 1, que se confunden al copiar) |
| **Pausa** | Continuar · Reiniciar ronda · Opciones · Salir al menú |
| **Opciones** | Volumen general, de efectos y de música · Pantalla completa · Ayuda tras tres muertes · Idioma · Accesibilidad · Controles · Volver |
| **Contraseña** | Seis casillas; se escribe, se pega o se elige con la cruceta. Dice si la clave está mal o si su Dominio aún no existe |

**Opciones (hecho en PUR-063, `ui/menus/options_screen.gd`).** Se abre desde el menú principal y desde la pausa, y «Volver» (Esc / B) regresa a donde se abrió con el foco en «Opciones». Cada ajuste es una fila con la etiqueta a la izquierda y el valor en texto a la derecha («80 %», «Activada» / «Desactivada»); ↑ ↓ cambian de fila, ← → cambian el valor (pasos de 5 % en los volúmenes), y con ratón valen las flechas y la barra. Los cambios se aplican y se guardan al instante en `user://settings.json` (esquema versionado; autoload `UserSettings`). «Volumen de efectos» mueve los buses SFX, Avisos y UI; «Volumen de música», el bus Música; «Volumen general», Master.

## 5. Accesibilidad (desde M6)

- Escala del HUD 75–150 %.
- Modo daltónico: los colores de Runner se acompañan de un **patrón** (rayas, puntos, cuadros) en el contorno y en el radar.
- Opción para desactivar el parpadeo.
- Subtítulos para los avisos de audio.
- Remapeo total de controles.

**Estado (2026-12-24, PUR-066).** Las cinco están en Opciones → «Accesibilidad» y «Controles», y se guardan en `user://settings.json`:

- **Tamaño del HUD:** 75–150 %. Cada grupo crece desde su esquina; cuando el panel de la ronda chocaría con el marcador, pasa arriba a la izquierda.
- **Modo daltónico:** la **inicial del Runner** (las ocho son distintas) sobre cada rival y en lugar del punto del radar (`ui/hud/runner_letters.gd`). Se aparta de lo escrito arriba: letra en vez de patrón, y flotando en vez de en el contorno. Un patrón de rayas o puntos en un radar de este tamaño son manchas, y en el contorno toca el arte. Decisión por confirmar.
- **Parpadeo:** se puede apagar; el aviso queda fijo.
- **Subtítulos:** los avisos de interfaz salen escritos (`ui/hud/sound_subtitles.gd`), no los sonidos del mundo.
- **Controles:** 15 acciones, tecla y mando por separado (`controllers/control_bindings.gd`, `ui/menus/controls_screen.gd`). Una tecla ocupada se intercambia, así ninguna acción queda vacía. Esc cancela y F1–F35 no se asignan. Sin probar con un mando físico.

**Idioma.** Español de base e inglés, en `game/locale/purga.csv`: la frase en español es la clave. Un texto nuevo del HUD o de los menús lleva su fila, y `test_translation.gd` lo vigila. Los bancos de práctica están solo en español.

De accesibilidad sí se cumple ya en los menús: foco siempre visible, estados leídos en texto y no solo por color, y contraste de texto ≥ 4,5:1 (comprobado en `tests/test_options.gd`).

## 6. Controles por defecto

| Acción | Teclado | Mando |
|---|---|---|
| Acelerar / frenar | W / S | RT / LT |
| Girar | A / D | Stick izquierdo |
| Saltar / planear (mantener en caída) | Espacio | A |
| Láser | Clic izq. / J | RB |
| Secundaria | Clic der. / K | LB |
| Ciclar secundaria | Q / E | D-pad ← / → |
| Barrera | Ctrl / L | X |
| Cámara (cercana / lejana / cabina) | C | D-pad ↑ |
| Mirar atrás | V | Stick derecho clic |
| Radar ampliado | Tab | Back |
| Pausa | Esc | Start |
