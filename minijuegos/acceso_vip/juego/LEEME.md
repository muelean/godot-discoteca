# Minijuego: Control de la zona VIP

Los clientes avanzan por la alfombra roja hacia el reservado. **Haz clic** sobre quien no lleve
la pulsera del color de esta noche antes de que cruce la línea amarilla, y el portero le suelta
una **colleja** (mano abierta a la nuca, la gorra sale volando) o un **capón** (puño en la
coronilla, le sale un chichón). Los VIP de verdad pasan solos.

- Colado que cruza la línea → aviso del jefe.
- Colleja a un VIP con pulsera válida → aviso del jefe y -150 puntos.
- 3 avisos → fin del minijuego. Si aguantas los 90 s, ganas (+200 por aviso que te sobre).

## Instalación

1. Copia la carpeta a `res://minigames/vip_access/` (si usas otra ruta, cambia la ruta en `vip_minigame.tscn`).
2. Abre `vip_minigame.tscn` y pulsa **F6** para probarlo solo.
3. Está pensado para un viewport de **1280×720**. Si lo metéis dentro de un panel, escalad el nodo raíz.

## Integración con las alertas

```gdscript
var mini := preload("res://minigames/vip_access/vip_minigame.tscn").instantiate()
mini.duration = 60.0          # opcional
mini.free_on_finish = true
mini.minigame_finished.connect(func(score: int, success: bool):
    puntos_totales += score
    # volver a la pantalla principal...
)
add_child(mini)
```

`minigame_finished` se emite cuando el jugador hace clic en la pantalla de resultados.
Con `autostart = false` puedes llamar tú a `mini.start()`.

## Dificultad (va subiendo sola)

| Momento del turno | Qué cambia |
|---|---|
| 0 % | Gente lenta, pulsera bien visible |
| 18 % | **¡Más gente!** Algunos meten la mano en el bolsillo a ratos |
| 38 % | **¡Pulseras falsas!** Pulseras de otro color y relojes que despistan |
| 58 % | **¡Cambio de pulsera!** El color válido cambia y el antiguo pasa a ser falso |
| 78 % | **¡Hora punta!** Grupos de 2–3 personas y gente que esprinta al llegar a la cuerda |

Además, la velocidad y la frecuencia suben de forma continua. Todo se ajusta en `_params()` y en
`LEVELS` dentro de `vip_minigame.gd`.

## Archivos

| Archivo | Qué hace |
|---|---|
| `vip_minigame.gd` | Reglas, spawn, dificultad, puntuación, HUD y walkie del jefe |
| `vip_person.gd` | Cliente procedural (aspecto aleatorio, pulsera, reacciones, bocadillos) |
| `vip_slap_hand.gd` | Mano del portero y animaciones de colleja y capón |
| `vip_background.gd` | Pasillo con alfombra roja, cuerda que se abre, reservado con sofás y bengala |
| `vip_fx.gd` | Onomatopeyas "¡PLAF!" / "¡TOC!", textos flotantes y gorra voladora |
| `vip_sfx.gd` | Sonidos sintetizados por código (bofetada, toc, abucheo, ding…) |

Todo se dibuja por código; solo usa las fuentes de `fonts/` (Outfit y Boldonse, licencia OFL), las mismas que el resto de minijuegos. Para usar vuestro arte, sustituid
`_draw()` de `VipPerson` por un `AnimatedSprite2D` manteniendo la misma API (`catch()`,
`receive_hit()`, `enter()`, `celebrate()`), y cambiad los sonidos del diccionario `sounds` de
`VipSfx` por vuestros `AudioStream`.
