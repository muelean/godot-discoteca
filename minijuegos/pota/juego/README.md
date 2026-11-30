# Pota Express — minijuego de la pista de baile (Godot 4.2+, pensado para 4.7)

Una noche con **cinco borrachos** a punto de echar la pota en mitad de la pista, uno
detrás de otro y cada vez más difícil. Los llevas en brazos, en **primera persona**, y
tienes que cruzar la pista esquivando a la gente hasta el **cubo de basura del fondo**
antes de que revienten.
Si te chocas con alguien hay cinemática: cámara lenta, el disco se raya, zoom a la
víctima, arcada… y se lo echa encima (con manchas que se le quedan en la ropa y
charco a los pies).

Mismo estilo y misma estructura que *Control de Acceso*: un solo `main.gd`, todo el
arte generado por código con las mismas utilidades (`tools/estilo_disco.py`) y las mismas
capas de personas (`p_*.png`).

## Cómo abrirlo
1. Godot 4.2 o superior → **Importar** → `project.godot`.
2. Espera a que importe los PNG/WAV/TTF y pulsa **F5**.

## Controles
| Acción | Control |
|---|---|
| Moverte de lado | `A` / `D` o `←` / `→` |
| Correr (llegas antes, pero le revuelve más) | `W` o `↑` |
| Frenar | `S` o `↓` |
| Guiar con el ratón | Mantén pulsado el botón izquierdo: vas hacia el lado del cursor |
| Empezar / repetir | Clic, `Espacio`, `Intro` o `R` |
| Salir | `Esc` |

## Los cinco borrachos (niveles)
| # | Borracho | Aguanta* | Novedades |
|---|---|---|---|
| 1 | **El novio** (camiseta «EL NOVIO», diadema) | 24 s | gente bailando, algún loco, una conga |
| 2 | **El guiri** (quemado, chanclas con calcetines, jarra de cerveza) | 22,5 s | **camareros** que cruzan la pista con bandeja cuando te acercas |
| 3 | **El cumpleañero** (corona de «30», matasuegras) | 21 s | **fans** que se te tiran encima («¡¡FELICIDADES, CAMPEÓN!!») y un **pogo** |
| 4 | **El de la cena de empresa** (corbata en la cabeza, copa de cava) | 19,5 s | **apagones**, dos congas, más camareros |
| 5 | **El plátano** (disfraz de plátano) | 18 s | todo a la vez y la pista a reventar |

\* Segundos andando a ritmo normal hasta que revienta; cruzar la pista andando lleva unos 15 s.
Además, en cada nivel hay filas más juntas y más llenas, huecos más estrechos, más
«locos», y el borracho se revuelve más a menudo y con más fuerza.

## Reglas
- **Náusea** (arriba a la derecha) = el tiempo de cada nivel. Sube sola, ×1,5 si corres,
  y +12 % por cada choque. Al 100 %: **¡POTA TOTAL!** (te pringa la pantalla) y se acaba la noche.
- Cada choque = **víctima**: −150 puntos y cinemática. Las víctimas cuentan para **toda la noche**:
  **3** y el jefe os echa a los dos.
- Pasar rozando a alguien sin tocarle: **+50** («¡POR LOS PELOS!»).
- Llegar al cubo (hay que llegar **centrado**): **+500 +150 por nivel** + **5 por cada % de náusea que te sobre**.
- El borracho **se revuelve** cada pocos segundos («¡SUÉLTAME, QUE BAILO!») y te desvía.
- Cada fila de gente deja siempre un hueco por el que se puede pasar (más estrecho en cada nivel).
- Entre borracho y borracho hay una pantalla con los puntos de la noche y el siguiente que viene.

## Integrarlo en el juego grande
```gdscript
var mini = preload("res://pota_express/main.tscn").instantiate()
mini.standalone = false
mini.minijuego_terminado.connect(func(pts, vidas): print(pts, vidas); mini.queue_free())
add_child(mini)
```
Misma señal que los otros minijuegos: `minijuego_terminado(pts, vidas_restantes)`, con
`vidas_restantes = 3 - víctimas`. Se emite al terminar la noche (los cinco al cubo), al
reventar uno, a la tercera víctima y al pulsar `Esc`. Si queréis que cada alerta del mapa
sea un solo borracho, podéis recortar `NIVELES` o emitir la señal en `_nivel_superado()`.

> Si lo metéis en una subcarpeta, cambiad las rutas `res://assets/...` de
> `_cargar_recursos()` y la de `res://sala.gdshader` en `_crear_mundo()`.

## Cómo está hecho
- **La sala** (`sala.gdshader`) es un shader sobre un `ColorRect`: traza en cada píxel
  el rayo de la cámara contra suelo, techo, paredes y pared del fondo. Así la pista LED
  (que parpadea a 124 bpm con tres patrones), la barra con el botellero, los reservados,
  los neones y los focos se mueven en 3D de verdad cuando avanzas o te mueves de lado.
  La pared del fondo es una textura (`pared_fondo.png`, 13 × 4,2 m a 100 px/m) con el
  cartel «VOMITAR AQUÍ ↓».
- **La gente** son las capas de *Control de Acceso* proyectadas en perspectiva
  (`_proyectar()`), ordenadas por profundidad con `z_index` y tintadas por la niebla y
  las luces. Bailan con bote, contoneo y desplazamiento lateral.
- **El borracho** (primer plano, `CanvasLayer` 5) son 4 piezas: cuerpo con tus brazos,
  cabeza (3 caras: `normal`, `arcada`, `vomito`), y el brazo con el cubata, que sigue
  brindando. Se pone verde con la náusea.
- **El vómito** son sprites con tiro parabólico calculado para caer justo en el objetivo
  (`_lanzar_gota()`); al llegar dejan una mancha pegada a la persona.
- **Cinemáticas** con `Tween` sobre `zoom`, `foco`, `escala_tiempo` (cámara lenta) y el
  `pitch_scale` de la música (efecto de disco que se para).

## Ajustes rápidos (constantes arriba de `main.gd`)
- **`NIVELES`**: un diccionario por borracho con toda su dificultad (náusea, separación de
  filas, probabilidad de filas de 2 y 3, locos, hueco mínimo, congas, camareros, fans, pogos,
  cada cuánto se revuelve, cuánto empuja, apagones) y sus textos (lema, mensaje del jefe,
  grito de los fans y frases propias). Para añadir un borracho: una entrada nueva aquí y otra
  en `BORRACHOS` de `tools/gen_pista.py`.
- Velocidades: `VEL_BASE`, `VEL_RAPIDO`, `VEL_LENTO`, `VEL_LATERAL`.
- Dificultad general: `NAUSEA_RAPIDO`, `NAUSEA_CHOQUE`, `VICTIMAS_MAX`,
  `ANCHO_CHOQUE` (lo ancho que eres con él en brazos).
- Longitud de la pista: `Z_LLEGADA`, `CUBO_Z`, `FONDO_Z` (si los cambiáis, cambiad también
  `fondo_z` y `pista_z1` en `sala.gdshader`).
- Cómo se mueve cada tipo de persona (baile, loco, conga, camarero, fan, pogo): `_mover_persona()`.
- Frases: `FRASES_BORRACHO`, `FRASES_MAREO`, `FRASES_REVOLVERSE`, `FRASES_PERDON`,
  `FRASES_VICTIMA`, `FRASES_GENTE`, `FRASES_GENTE_CERCA`, `FRASES_CAMARERO`.

## Arte y sonido
Estilo gráfico común con el resto de minijuegos (el de la barra de copas y el de las pulseras VIP): dibujo cartoon con contorno de tinta, sombreado suave, noche morada con neones rosa/cian y dorados, y fuentes Outfit (textos) y Boldonse (títulos). Las utilidades de dibujo compartidas están en `tools/estilo_disco.py`.

Todo generado por código (Python + Pillow + numpy + scipy), pensado para **sustituirlo
por vuestro arte** con el mismo nombre y tamaño:

| Archivo | Tamaño | Notas |
|---|---|---|
| `pared_fondo.png` | 1300×420 | pared del fondo, 100 px/m |
| `cubo.png` | 300×420 | la base del cubo en y=410 |
| `cuerpo_<id>.png` | 1280×340 | se dibuja en y=380 de la pantalla |
| `brazo_<id>.png` | 220×270 | el hombro en (50, 250) |
| `cabeza_<id>_normal/arcada/vomito.png` | 240×280 | el cuello en (120, 270), la boca en (120, 182) |
| `bandeja.png` | 200×110 | la bandeja de los camareros |
| `gota_1..3.png`, `mancha_1..2.png`, `charco.png` | — | el vómito |
| `haz.png` | 256×900 | haz de luz (se suma en modo ADD) |
| `p_*.png` | 300×640 | personas, las mismas capas que Control de Acceso |

Para regenerar todo:
```
python3 tools/gen_people.py    # personas (~45 s)
python3 tools/gen_pista.py     # sala, cubo, los 5 borrachos y vómito (~4 min)
python3 tools/gen_pista.py guiri   # solo un borracho
python3 tools/gen_audio.py     # música y efectos
```
Las fuentes son DejaVu (licencia libre, incluida en `assets/fonts`).
