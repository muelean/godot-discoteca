# Pincha Bien — minijuego del DJ (Godot 4.2+, probado en 4.7.2)

Eres el DJ de la discoteca. Van cayendo botones (flechas) por la mesa y hay que
pulsarlos justo cuando llegan a la línea. Si aciertas **suena la melodía** y la
pista se llena; si fallas el tema suena mal, el público se enfada y **se va**.
Si la pista se queda vacía, pierdes.

## Cómo abrirlo
1. Godot 4.2 o superior → **Importar** → `project.godot`.
2. Espera a que importe los PNG/WAV y pulsa **F5**.

## Controles
| Acción | Control |
|---|---|
| Pulsar carril | Flechas o `WASD` (A=izq, S=abajo, W=arriba, D=der), o **clic** en el carril |
| Empezar / siguiente nivel | Clic o `Espacio` |
| Cambiar dificultad (título / fin) | `1` Fácil · `2` Normal · `3` Difícil |
| Repetir | Clic o `R` al terminar |
| Salir | `Esc` |

## Reglas
- **PERFECTO** (±65 ms): 100 pts · **BIEN** (±130 ms): 60 pts · multiplicador por racha (x2 a 10, x3 a 20, x4 a 30).
- Barra **PÚBLICO** (0–100, empieza en 60 cada nivel): sube con aciertos, baja con notas falladas (−7) y pulsaciones en falso (−2,5).
  A menos de 45 % empiezan a enfadarse y la gente va saliendo de la pista (se ve y se oye); si vuelves a acertar, regresan.
  Si llega a 0 → **PISTA VACÍA** (fin).
- **Melodía**: al fallar se apaga la capa de melodía y el tema suena "pelado". Con 3 aciertos seguidos vuelve.
- **8 niveles** (3 temas distintos de 104 / 124 / 140 BPM). Cada nivel es más duro:

| Nivel | Nombre | Carriles | Caída | Notas |
|---|---|---|---|---|
| 1 | Calentando motores | 3 | lenta | solo al tiempo, con descansos |
| 2 | Primera copa | 3 | lenta | + medios tiempos |
| 3 | Se llena la pista | 4 | media | + dobles ocasionales |
| 4 | Hora punta | 4 | media | más medios tiempos y dobles |
| 5 | Noche loca | 4 | rápida | sin descansos |
| 6 | Madrugada | 4 | rápida | + semicorcheas (tema 140 BPM) |
| 7 | After horas | 4 | muy rápida | muy denso |
| 8 | DJ Leyenda | 4 | muy rápida | máximo (~185 notas) |

- **Dificultad** (1/2/3) cambia: ventana de acierto (±30 % / normal / −15 %), cuánto enfada cada fallo,
  velocidad de caída y cantidad de notas.
- Al superar un nivel: bonus de `200 × nivel + 5 × % público`. Al superar el 8: pantalla de victoria + **1000** de bonus.
- Los patrones se generan al empezar cada nivel (siempre alineados con el ritmo de la música), así que no hay dos partidas iguales.

## Integrarlo en el juego grande
```gdscript
var mini = preload("res://pincha_bien/main.tscn").instantiate()
mini.standalone = false
mini.minijuego_terminado.connect(func(pts, nivel, superado): print(pts, nivel, superado); mini.queue_free())
add_child(mini)
```
La señal `minijuego_terminado(pts, nivel_alcanzado, superado)` (misma forma que en *Desatasca el WC*)
se emite al perder, al superar el nivel 8 (`superado = true`) y con `Esc`.

## Ajustes rápidos (constantes arriba de `main.gd`)
`NIVEL_MAX`, `BONUS_FINAL`, `PUBLICO_INI`, `VENT_PERFECTO`, `VENT_BIEN`, `GANA_*` / `PIERDE_*`,
las tablas `D_*` (dificultades) y `NIVELES` (una línea por nivel: pista, carriles, velocidad de caída,
compases y probabilidades de nota).
Si el sonido te llega retrasado respecto a las notas (Bluetooth, etc.), sube `AJUSTE_AUDIO` (p. ej. `0.08`).

## Arte y sonido
Estilo gráfico común con el resto de minijuegos (el de la barra de copas y el de las pulseras VIP): dibujo cartoon con contorno de tinta, sombreado suave, noche morada con neones rosa/cian y dorados, y fuentes Outfit (textos) y Boldonse (títulos). Las utilidades de dibujo compartidas están en `tools/estilo_disco.py`.
Los sprites se dibujan a 4x de la rejilla original (`DETALLE` en `main.gd`). Todo generado por código:
`tools/gen_sprites.py` (Python + Pillow) y `tools/gen_audio.py` (Python + numpy + scipy).
Cada tema son dos WAV en bucle de 32 tiempos exactos (`pista_N_base.wav` y `pista_N_lead.wav`);
**si cambias los BPM en `gen_audio.py`, cambia también `BPM_PISTAS` en `main.gd`**.
