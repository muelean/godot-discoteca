# Desatasca el WC — minijuego del baño (Godot 4.2+)

El váter del baño de la discoteca está atascado. Clica sin parar con la
ventosa: cuanto más rápido clicas, más rápido se desatasca. Si te paras, el
váter revienta y te salpica la pantalla de mierda.

## Cómo abrirlo
1. Godot 4.2 o superior → **Importar** → `project.godot`.
2. Espera a que importe los PNG/WAV y pulsa **F5**.

## Controles
| Acción | Control |
|---|---|
| Dar ventosazo | Clic izquierdo o `Espacio` |
| Cambiar dificultad (título / fin) | `1` Fácil · `2` Normal · `3` Difícil |
| Repetir | Clic o `R` al terminar |
| Salir | `Esc` |

## Reglas
- Barra **DESATASCO**: cada clic suma más cuanto más clics/s llevas (último segundo). El atasco la empuja hacia atrás sin parar.
- **AGUANTE DEL WC**: si pasas más de ese tiempo sin clicar, el váter explota: salpicadura nueva y pierdes progreso.
- **PRESIÓN ALTA**: de vez en cuando burbujea; hay que meter N clics en 1,8 s o explota en grande. Si aguantas: +25.
- **SUCIEDAD**: cada salpicadura mancha la pantalla (se va limpiando despacio). Si llega al 100 %: fin.
- **10 niveles.** Al desatascar el décimo se supera el minijuego (pantalla de victoria + bonus de 500).
- Cada nivel es más duro: más empuje del atasco, menos aguante, menos tiempo y más salpicaduras por explosión.
  En Normal pasas de ~3 clics/s cómodos (nivel 1) a ~8 clics/s (nivel 10). Fácil y Difícil multiplican esos valores.
- Puntos por nivel: 100 × nivel + 10 por segundo sobrante + bonus por limpieza.

## Easter egg
Hay un post-it pegado en la pared, a la izquierda. Pulsándolo (clic) sale el
aviso «EASTER EGG CONSEGUIDO» y un botón **VOLVER AL JUEGO** (o `Esc`): la
partida se queda en pausa hasta que vuelves. Emite la señal
`easter_egg_encontrado` por si queréis darle un logro en el juego grande.
Se puede pulsar en el título, durante la partida y en la pantalla de fin.

## Integrarlo en el juego grande
```gdscript
var mini = preload("res://desatasco_wc/main.tscn").instantiate()
mini.standalone = false
mini.minijuego_terminado.connect(func(pts, nivel, superado): print(pts, nivel, superado); mini.queue_free())
add_child(mini)
```
La señal `minijuego_terminado(pts, nivel_alcanzado, superado)` se emite al perder, al superar el nivel 10 (`superado = true`) y con `Esc`.

## Ajustes rápidos (`main.gd`)
`NIVEL_MAX`, `BONUS_FINAL`, funciones `_decay()`, `_gap()`, `_tiempo_nivel()` y las tablas `D_*` de arriba
(dificultades), `PLUNGER_*` y `AGUA` (posiciones).

## Arte y sonido
Estilo gráfico común con el resto de minijuegos (el de la barra de copas y el de las pulseras VIP): dibujo cartoon con contorno de tinta, sombreado suave, noche morada con neones rosa/cian y dorados, y fuentes Outfit (textos) y Boldonse (títulos). Las utilidades de dibujo compartidas están en `tools/estilo_disco.py`.
Todo generado por código: `tools/gen_art.py` y `tools/gen_audio.py` (Python + numpy + scipy +
Pillow). Si cambias el tamaño o la posición del agua en el arte, actualiza
`AGUA` en `main.gd`.
