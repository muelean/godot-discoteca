# Tiro Taser — minijuego de feria (Godot 4.2+)

Minijuego 2D para la discoteca: tiro al blanco de feria con cartones.
Las chicas asoman por la barra y casi siempre aparece un viejo borracho a
molestarlas. Zúmbale con el taser antes de que se acabe su barra de tiempo.

## Cómo abrirlo
1. Godot 4.2 o superior → **Importar** → selecciona `project.godot`.
2. Espera a que importe los PNG/WAV y pulsa **F5**.

## Cómo se juega
| Acción | Control |
|---|---|
| Disparar taser | Clic izquierdo (recarga 0,42 s, la mira se pone roja) |
| Empezar / repetir | Clic (o `R` al terminar) |
| Salir | `Esc` |

- Zumbar al viejo: **+100** + bonus por rapidez, multiplicado por la racha (x2 cada 5 seguidos).
- Zumbar a una chica: **-200** y se pierde la racha.
- Si el viejo agota su barra: pierdes un corazón (3 vidas).
- Dura 60 s y se va acelerando (dentro de la discoteca: 45, 50 o 60 s según la noche, ver `comun/minijuego_adaptado.gd`).

## Integrarlo en el juego grande
Instancia `main.tscn` como hijo de la escena que quieras y desactiva
`standalone` para que no cierre la aplicación:

```gdscript
var mini = preload("res://tiro_taser/main.tscn").instantiate()
mini.standalone = false
mini.minijuego_terminado.connect(func(pts, vidas): print(pts, vidas); mini.queue_free())
add_child(mini)
```

La señal `minijuego_terminado(pts, vidas_restantes)` se emite al acabar cada
partida y al pulsar `Esc`.

## Ajustes rápidos (constantes arriba de `main.gd`)
`TIEMPO_PARTIDA`, `VIDAS_MAX`, `RECARGA_TASER`, `PUNTOS_ACOSADOR`,
`PENALIZACION_CHICA`, `SLOT_X` (huecos de la barra).

## Arte y sonido
Todo generado por código (pixel art 1/4, escala x4 en juego) con el estilo
neón de la discoteca. Los scripts están en `tools/` (Python + Pillow + numpy)
por si queréis cambiar colores o añadir variantes de chicas/viejos.
