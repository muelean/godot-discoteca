# Discoteca — mapa general

Proyecto principal del juego (Godot 4, probado en 4.5). Al pulsar **F5** arranca en el **mapa de la discoteca**, de donde saltan todos los minijuegos.

## Cómo va una noche
- Hay **3 noches** y cada una va de **21:00 a 05:00**.
- El reloj va **rápido** (×480: una hora de juego en 7,5 segundos) hasta que toca un minijuego. Justo antes, **frena** hasta la velocidad normal y salta una **alerta** en su sitio del mapa.
- Al hacer **clic en la alerta** (o pulsar ENTER) se abre el minijuego, y mientras se juega el reloj se para. Al acabar, vuelves al mapa y el tiempo corre otra vez.
- A las **05:00** sale el resumen de la noche y pasas a la siguiente.
- **Cámara:** rueda del ratón para el zoom, arrastrar con el ratón (o WASD / flechas) para moverse, **Inicio** o **C** para centrar. Si salta una alerta fuera de la vista, la cámara va hacia ella, y si te alejas, una flecha en el borde te indica dónde está.
- **Animación del mapa:** gente bailando en la pista, paseando y en la barra, focos que barren la pista, luces del suelo y neones que laten.
- Arriba, una barra de **progreso de la noche** (0 % a las 21:00, 100 % a las 05:00).
- **Música:** suena una música de ambiente en el mapa (se apaga durante los minijuegos). En la pausa hay deslizadores de **volumen general** y **música del mapa**.
- Controles: mantener **ESPACIO** hace que el tiempo rápido vaya aún más rápido. **Esc** pausa (también dentro de los minijuegos). **N** salta a la siguiente alerta, pero solo funciona al ejecutar desde el editor (en una versión exportada no).

| Hora | Qué pasa | Noche 1 | Noche 2 | Noche 3 |
|---|---|---|---|---|
| 21:00 | **Acceso** (Taquilla) | | | |
| 21:00–23:00 | Pueden saltar Táser y Baño | 1 vez cada uno | 1 vez cada uno | máx. 2 cada uno |
| 23:00 | **Acceso VIP** (Taquilla) | | | |
| 23:00–02:00 | Táser, Baño y DJ | 1 vez cada uno | máx. 2 cada uno | sin máximo |
| 02:00 | **Copas** (Barra) | | | |
| 02:00–05:00 | Táser, Baño, DJ y Pota | 1 vez cada uno | máx. 2 cada uno | sin máximo |

- Los máximos cuentan **por franja**: en la noche 1, por ejemplo, el Táser puede salir una vez entre las 21 y las 23, otra entre las 23 y las 02, y otra después de las 02.
- Cada noche los huecos entre alertas son más cortos, y dentro de cada noche también se acortan un poco en cada franja.
- Con los valores actuales salen **12 alertas en la noche 1, 19 en la 2 y entre 25 y 30 en la 3**.

**Dónde sale cada alerta:**
- Acceso: Taquilla
- Acceso VIP: Lounge VIP
- Táser: zona de mesas
- DJ: mesa del DJ
- Baño: baños
- Pota: pista de baile
- Copas: barra

## Añadir un minijuego nuevo
Ahora mismo están todos hechos. Si se añade uno nuevo y aún no existe su escena, el mapa abre uno **«pendiente»** con los botones *Superado* y *Fallado*, para poder probar las noches enteras. Para meter el de verdad:

1. Poned su escena en la ruta que pone `ProgramaNoche.MINIJUEGOS` (`mapa/programa_noche.gd`). Son estas:
   - `res://minijuegos/acceso/acceso.tscn`
   - `res://minijuegos/acceso_vip/acceso_vip.tscn`
   - `res://minijuegos/taser/taser.tscn`
   - `res://minijuegos/dj/dj.tscn`
   - `res://minijuegos/wc/wc.tscn`
   - `res://minijuegos/pota/pota.tscn`
   
   Cada minijuego va en su carpeta y con sus rutas `res://minijuegos/<nombre>/...`, para que no choquen entre sí.
2. La raíz de la escena tiene que tener:
   ```gdscript
   signal terminado(resultado: Dictionary)     # emitidla al acabar: terminado.emit({"superada": true})
   @export var dificultad: int = 1              # opcional: el mapa pone la noche (1, 2 o 3)
   var repeticion := 1                          # opcional: cuántas veces ha salido esta noche
   var hora_inicio := 0                         # opcional: hora del mapa al empezar (02:00 = 26*60)
   ```
3. Y ya está: el mapa lo detecta solo. Mirad `minijuegos/pendiente/pendiente.gd` como ejemplo.

El de **Copas** ya está dentro (`minijuegos/copas/`). Recibe la noche como dificultad, su reloj empieza a las 02:00 como el del mapa, y al acabar vuelve al mapa con «Volver a la discoteca».

## Minijuegos ya conectados
| Alerta | Minijuego | Carpeta |
|---|---|---|
| Acceso | Control de Acceso | `minijuegos/acceso/` |
| Acceso VIP | Control de la zona VIP | `minijuegos/acceso_vip/` |
| Táser | Tiro Taser | `minijuegos/taser/` |
| DJ | Pincha Bien | `minijuegos/dj/` |
| Baño | Desatasca el WC | `minijuegos/wc/` |
| Pota | Pota Express | `minijuegos/pota/` |
| Copas | Minijuego de la barra | `minijuegos/copas/` |

Los seis primeros se hicieron como proyectos aparte a 1280×720 y con su propia señal de fin, así que van **envueltos**:
- El juego original está tal cual en `minijuegos/<id>/juego/` (solo se han cambiado las rutas `res://` y lo indicado abajo).
- `minijuegos/<id>/<id>.tscn` es la escena que abre el mapa: usa `comun/minijuego_adaptado.gd`, que mete el juego en un SubViewport de 1280×720 escalado a 1920×1080, le pasa la noche y traduce su señal a `terminado({"superada", "abandonada", "puntos"})`.
- Al acabar se ve su pantalla de resultados con una barra **«Volver a la discoteca»** (también ENTER, ESPACIO o Esc). En cuanto acaba, el minijuego deja de recibir clics y teclas, para que no se reinicie solo.
- **Esc** a media partida (o en su pantalla de título) **pausa**, igual que en el mapa y en Copas: *Continuar* o *Abandonar y volver a la discoteca* (cuenta como *abandonado*). Excepciones: en Acceso, Esc sigue cerrando el menú de motivos, y en el Baño, el post-it.
- Dentro de la discoteca los minijuegos no enseñan «repetir», «mejor marca» ni el selector de dificultad (DJ y Baño): eso lo decide el mapa.
- **Tramo de niveles por noche** (en `comun/minijuego_adaptado.gd`, `TRAMOS` y `DURACION_VIP`), para que cada alerta sea corta y la noche 3 la más difícil:
  - DJ: noche 1 → temas 1-2 · noche 2 → 3-5 · noche 3 → 6-8
  - Baño: noche 1 → váteres 1-3 · noche 2 → 4-6 · noche 3 → 7-10
  - Pota: noche 1 → borracho 1 · noche 2 → 2-3 · noche 3 → 4-5
  - Acceso VIP: 60 / 75 / 90 segundos
  - Táser (`TASER`): noche 1 → 45 s empezando tranquilo · noche 2 → 50 s empezando al 30 % de su dificultad · noche 3 → 60 s empezando al 50 %
  - Acceso (`ACCESO`): el turno va de 21:00 a 23:00 en su reloj. Noche 1 → 2 min, normas básicas y la lista de vetados a mitad · noche 2 → 2,5 min, + cacheo y chándal · noche 3 → 3 min, todas las normas.
- **Repeticiones:** si un minijuego sale varias veces en la misma noche, cada vez es algo más difícil: DJ y Baño pasan a su modo difícil a partir de la 3ª vez en las noches 1 y 2 (`REPETICION_DIFICIL`; en la 3 ya van al máximo) y el Táser empieza un 10 % más arriba en su curva cada vez que se repite (`TASER_SUBIDA_REPETICION`).
- Cambios dentro de los juegos originales: `salida_esc` (para saber si se ha salido con Esc) y, en DJ, Baño y Pota, `nivel_inicial` / `nivel_final` (para el tramo); en Táser, `duracion` y `dificultad_inicial`; en Acceso, `duracion_turno`, `minutos_turno`, `hora_apertura` y `calendario`. Con `standalone = false` no se puede repetir la partida y se quitan los textos de «repetir», «mejor marca» y dificultad; en Pota, las cuentas («2 de 2», víctimas) son las del turno. Ejecutados solos siguen funcionando igual que antes.

## Transiciones y pantalla de carga
`comun/pantalla_carga.gd` (la crea el mapa):
- Al pulsar una alerta, unas **barras de neón** (rosa, morado, cian) barren la pantalla, sale la **tarjeta de carga** del minijuego (icono, nombre, lugar, noche, hora y un consejo de cómo se juega) con una barra de progreso, y el minijuego se carga **en segundo plano** mientras tanto. Después las barras siguen su camino y destapan el minijuego.
- Al volver, las barras tapan el minijuego, sale **¡SUPERADO!** / **FALLADO** / **ABANDONADO** con «Volviendo a la discoteca…» y se destapa el mapa.
- También al pulsar «Abrir la discoteca».
- Los consejos de cada minijuego están en `ProgramaNoche.MINIJUEGOS` (clave `consejo`). Colores, velocidades y tiempo mínimo de la tarjeta: constantes de arriba de `pantalla_carga.gd`.

## Cosas fáciles de tocar
- **`mapa/programa_noche.gd`:**
  - `FRANJAS`: horas de cada franja, el minijuego fijo y los que pueden saltar.
  - `LIMITES`: máximo de veces por noche y franja (0 = sin máximo).
  - `HUECOS`: minutos de juego entre alertas en cada noche (más pequeño = más seguido).
  - `MINIJUEGOS`: nombre, lugar, color, escena y **posición de la alerta**, en píxeles de `mapa/fondo_mapa.jpg` (1375×768).
- **`mapa/mapa.gd`:** `VEL_RAPIDA` (minutos de juego por segundo real cuando no hay alerta), `ACELERON` (lo que acelera ESPACIO) y `FRENADA` (lo brusco que frena al llegar la alerta). Cámara: `ZOOM_MIN`, `ZOOM_MAX`, `ZOOM_INICIAL` y `CENTRO_INICIAL`.
- **`mapa/animacion_mapa.gd`:** la pista, los caminos por donde pasea la gente, los focos y los neones (en píxeles de la imagen), y `TAM_PERSONA`.

## Estructura
| Ruta | Qué es |
|---|---|
| `mapa/mapa.tscn`, `mapa/mapa.gd` | Escena principal: reloj, cámara, alertas, barra de progreso, agenda y pantallas de inicio y fin de noche. |
| `mapa/programa_noche.gd` | Las reglas: qué minijuego salta, cuándo y dónde. |
| `mapa/alerta.gd` | La chincheta animada de cada alerta. |
| `mapa/animacion_mapa.gd` | Gente, focos, luces de la pista y neones. |
| `mapa/iconos/`, `mapa/sonidos/` | Iconos de cada minijuego, sonidos y música de ambiente (hechos por código). |
| `comun/estilo.gd`, `comun/fuentes/` | Colores, fuentes y estilo de botones y paneles para todo el juego. |
| `minijuegos/copas/` | El minijuego de la barra (ver su `LEEME.md`). |
| `minijuegos/acceso/`, `acceso_vip/`, `taser/`, `dj/`, `wc/`, `pota/` | Los otros minijuegos: la escena puerta `<id>.tscn` y el juego original en `juego/` (cada uno con su README). |
| `comun/minijuego_adaptado.gd` | El adaptador que mete esos minijuegos en el mapa. |
| `comun/pantalla_carga.gd` | Transiciones y pantalla de carga. |
| `minijuegos/pendiente/` | El minijuego de relleno y la «plantilla» de cómo tiene que ser uno. |

Los *autoloads* `PartidaBarra` y `SonidoBarra` son del minijuego de copas. Dentro de la discoteca la barra no usa su guardado (`user://barra.cfg`): el dinero, la reputación y las mejoras de la tienda duran solo esa partida de 3 noches y vuelven a cero con «Volver a empezar».
