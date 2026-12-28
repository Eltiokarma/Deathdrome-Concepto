# 03 · Runners

Ocho motos de combate. Todas tienen **láser y barrera**; se diferencian en cuatro stats de 1 a 5 que **suman 12** en todos los Runners. Así ninguno es estrictamente mejor que otro.

Datos en [`data/runners.json`](../data/runners.json). Nombres en quechua: identidad propia y sin relación con el original.

## 1. Stats y fórmulas

Corrige el fallo F3 del original (velocidad y armas no se notaban): cada punto cambia algo que **se siente**.

| Stat | Afecta | Fórmula | 1 | 3 | 5 |
|---|---|---|---|---|---|
| **Velocidad** (S) | Velocidad máxima | `16 + 2.5·S` m/s | 18.5 | 23.5 | 28.5 |
|  | Aceleración (0 → máx.) | `2.6 − 0.2·S` s | 2.4 | 2.0 | 1.6 |
| **Blindaje** (B) | Integridad máxima | `110 + 30·B` PI | 140 | 200 | 260 |
|  | Masa (empuje recibido) | `0.8 + 0.1·B` | 0.9 | 1.1 | 1.3 |
| **Manejo** (M) | Giro | `70 + 20·M` °/s | 90 | 130 | 170 |
|  | Agarre lateral | `0.70 + 0.06·M` | 0.76 | 0.88 | 1.00 |
| **Armas** (A) | Multiplicador del láser | `0.85 + 0.05·A` | ×0.90 | ×1.00 | ×1.10 |
|  | Energía de barrera | `80 + 10·A` | 90 | 110 | 130 |
|  | Fijación de misil | `0.6 − 0.05·(A − 3)` s | 0.70 | 0.60 | 0.50 |

La referencia de armas 3 para fijación vive en `weapons.missile.lock_reference_weapons`; el tiempo base y la variación por punto permanecen en `data/balance.json`. No cambia ningún valor de la tabla.

## 2. Los ocho

| Runner | Significado | Vel. | Blind. | Manejo | Armas | Rol | Silueta | Color |
|---|---|---|---|---|---|---|---|---|
| **Puma** | puma | 4 | 2 | 4 | 2 | Cazador ágil: entra, golpea, sale | Baja y alargada, morro angosto, orejas sobre las ancas | Naranja `#FF8A1F` |
| **Kuntur** | cóndor | 5 | 2 | 3 | 2 | El más rápido; vive de la embestida y la huida | Alas laterales, perfil plano | Blanco `#E8EEF2` |
| **Chikchi** | granizo | 2 | 4 | 2 | 4 | Artillero: aguanta y castiga | Bloque angular con torreta alta | Celeste `#5EC8FF` |
| **Lloqlla** | huaico | 2 | 5 | 2 | 3 | Tanque: el más resistente | Ancha y pesada, placas frontales | Marrón `#A0673A` |
| **Illapa** | rayo | 3 | 2 | 3 | 4 | Daño puro, frágil | Delgada, aleta vertical | Amarillo `#FFE135` |
| **Wik'uña** | vicuña | 3 | 3 | 5 | 1 | El mejor manejo; esquiva misiles | Fina, ruedas expuestas | Verde `#3DDC68` |
| **Supay** | demonio andino | 4 | 3 | 2 | 3 | Agresivo, difícil de controlar | Cuernos frontales, morro largo | Rojo `#FF3B3B` |
| **Amaru** | serpiente sagrada | 3 | 3 | 3 | 3 | Equilibrado; el de inicio | Curvas suaves, segmentada | Magenta `#E040FB` |

Comprobación: todas las filas suman 12.

### Valores derivados

| Runner | Vel. máx. | Integridad | Giro | Láser | Barrera | TTK láser recibido (costado) |
|---|---|---|---|---|---|---|
| Puma | 26.0 m/s | 170 | 150°/s | ×0.95 | 100 | 11.12 s |
| Kuntur | 28.5 | 170 | 130 | ×0.95 | 100 | 11.12 s |
| Chikchi | 21.0 | 230 | 110 | ×1.05 | 120 | 14.88 s |
| Lloqlla | 21.0 | 260 | 110 | ×1.00 | 110 | 16.75 s |
| Illapa | 23.5 | 170 | 130 | ×1.05 | 120 | 11.12 s |
| Wik'uña | 23.5 | 200 | 170 | ×0.90 | 90 | 13.00 s |
| Supay | 26.0 | 200 | 110 | ×1.00 | 110 | 13.00 s |
| Amaru | 23.5 | 200 | 130 | ×1.00 | 110 | 13.00 s |

TTK medido con un atacante de armas 3 (×1.00).

## 3. Reglas de diseño para Runners

1. **Silueta primero.** A 40 m y a 640×360 tienen que distinguirse sin color. Prueba: render en escala de grises a 64×36 px; si dos se confunden, se rediseña.
2. **Color único y saturado** por Runner. Ese color se usa en: contorno del modelo, estela de barrera, marcador de fijación, HUD del jugador y nombre en el kill feed.
3. **Presupuesto:** hasta 16 500 triángulos de cerca y 2 600 desde 11 m; tres imágenes de 1 024 px (color, superficie y relieve).
4. **Puntos de anclaje** en el modelo: `Muzzle` (láser), `RearEmitter` (barrera), `SecondaryMount`, `PilotEject`, `CameraTarget`.

5. **Pilotos**: nombres de convicto generados por partida (lista en `data/convicts.json`, a crear en M5), mostrados en el kill feed como `NOMBRE (RUNNER)`.

**Estado (2026-12-27):** los ocho están modelados y pintados de nuevo en [`art/runners/`](../art/runners/README.md) ([antes y ahora](runners/antes_ahora.jpg)). Las ruedas giran con la velocidad real y las de adelante doblan; el casco se hunde al caer, cabecea al frenar y se ladea en la curva (`RunnerPose`). Es solo visual: no cambia ni el manejo ni la colisión. En negro y a 50 px se distinguen ([lámina](runners/siluetas_negro.png)); por detrás, los pares más parecidos son Puma con Supay y Chikchi con Supay; al Puma lo separan las orejas en las esquinas, con el lomo hundido. La hoja se repite con `res://tools/runner_contact_sheet.tscn` (necesita render: `xvfb-run`). Falta conectar los anclajes a armas y cámara.

### 3.1 Hoja de reglas de cada Runner

Quién lo armó, con qué, cómo une las piezas y qué forma repite. Sirve para decidir una pieza nueva: si no sale de su hoja, no va. La edad es la de `finish(age=…)` en [`art/runners/`](../art/runners/README.md).

| Runner | Quién lo armó | Con qué | Cómo une | Forma que repite | Edad y qué le pasó |
|---|---|---|---|---|---|
| Puma | Chapistero de carros de carrera | Chapa curva hecha a martillo | Juntas a ras y pernos embutidos | Triángulo afilado: orejas, ojos, zarpazos | 0,65 · roza muros con las ancas |
| Kuntur | Mecánico de aviones | Restos de avión y dos turbinas | Remaches; cada pluma tapa a la que sigue | Pluma larga | 0,6 · pico picado, turbinas ahumadas |
| Chikchi | Soldador de la maestranza | Plancha plana y orugas | Perno grande a la vista | Rombo de las hondas | 1,2 · golpes en torreta y tapa |
| Lloqlla | Camionero | Camión viejo, tablas y cuchilla de tractor | Estacas y tablas encajadas | Faja tejida | 1,05 · la cuchilla recibe todo |
| Illapa | Electricista | Carenado sobre dos ruedas y bobinas | Encaje en diente | Zigzag | 0,65 · nariz picada |
| Wik'uña | Herrero de tubos | Tubo soldado a la vista | Cordón de soldadura; lo que se mueve va entre orejas con perno | Arco: guardabarros, jaula, cuello | 0,85 · guardabarros golpeados |
| Supay | Carrocero de feria | Guardafangos gordos y cuernos | Abrazadera y tubo | Punta curva: cuernos, colmillos, llamas | 1,0 · labios de los guardafangos pelados |
| Amaru | Fontanero del penal | Anillos de chapa plegada | Cada anillo entra en el siguiente | Escama | 0,9 · anillos rozados |

**Una masa manda.** Visto de atrás y agrupado en masas (cuerpo, alas, ruedas, carga), la más grande ocupa por lo menos 1,5 veces lo que la segunda. En el Kuntur mandan las alas: por eso las plumas suben en V y la cola y las turbinas son chicas. En Wik'uña mandan las ruedas.

**El desgaste tiene dirección.** Lo que mira adelante recibe piedrazos; la cola junta polvo; lo más ancho roza el muro en el sentido de la marcha; el óxido nace en juntas y pernos. Ningún desgaste va sin causa.

**Lo que gira no toca nada.** Con el volante a tope, ningún punto de la llanta queda dentro del casco. Cada modelo dice cuánto giran sus ruedas de adelante (`steer=` en `v.wheel`, en radianes): 0,42 en Supay y Amaru, 0,30 en Wik'uña, 0,25 en Lloqlla, 0,18 en Kuntur, 0,14 en Puma y 0,10 en Illapa. Es solo lo que se ve: el manejo sale de `runners.json`.

## 4. Desbloqueo

- Inicio: Amaru, Puma, Chikchi, Wik'uña.
- Dominio 2 completado: Lloqlla.
- Dominio 4: Kuntur.
- Dominio 6: Illapa.
- Dominio 8: Supay.
