# Control de Acceso — minijuego de la puerta (Godot 4.2+)

Inspirado en *Papers, Please*. Eres el portero de la discoteca: cada cliente te da
su documento y tú decides si **pasa** o **no pasa**, siguiendo las normas de la
noche. El jefe te va pasando normas nuevas por el walkie durante el turno.
Estética cartoon común a todos los minijuegos (calle de noche con la puerta del club y la mesa de la garita),
sin interfaz arcade: casi toda la información está *en el mundo* (DNI, móvil,
portapapeles, walkie, bandeja).

## Cómo abrirlo
1. Godot 4.2 o superior → **Importar** → `project.godot`.
2. Espera a que importe los PNG/WAV/TTF y pulsa **F5**.

## Controles
| Acción | Control |
|---|---|
| Dejar pasar | Clic en el **sello** o `A` |
| No dejar pasar | Clic en el **botón rojo** o `X` → elige el motivo (clic o `1`–`6`) |
| Cachear (cuando el jefe lo pida) | Clic en el **detector** o `C` |
| Cerrar el menú de motivo | `Esc` |
| Empezar / repetir | Clic, `Espacio`, `Intro` o `R` |
| Salir | `Esc` |

## Qué hay que mirar
- **Edad**: fecha de nacimiento contra la fecha del móvil (≥ 18 años). Hay gente
  que cumple 18 justo esta semana… o la que viene.
- **Validez**: la fecha "VÁLIDO HASTA" no puede ser anterior a hoy.
- **Foto**: si el tono de piel, el peinado, el color de pelo o la barba no
  cuadran con la persona, el documento no es suyo. Las gafas no cuentan.
- **Vetados** (desde las 00:25): lista de nombres en el portapapeles. Ojo, hay
  gente que comparte apellido con un vetado y no lo es.
- **Cacheo** (desde la 01:10): el detector saca a la bandeja lo que llevan
  encima. Navaja, botella, bengala o spray = no pasa.
- **Vestimenta**: chándal (01:55), chanclas (02:40) y gorra (03:15).

## Puntuación
- Dejar pasar a quien cumple: **+100**.
- Rechazar a quien incumple, con el motivo correcto: **+150**; con otro motivo: **+50**.
- Bonus por rapidez: hasta **+50** si decides en menos de 14 s.
- Dejar pasar a quien no debía o echar a quien estaba en regla = **aviso del jefe**
  (LED rojo en el walkie). Con **3 avisos** estás despedido.
- El turno va de 00:00 a 04:00 (4 minutos reales).

## Integrarlo en el juego grande
```gdscript
var mini = preload("res://control_acceso/main.tscn").instantiate()
mini.standalone = false
mini.minijuego_terminado.connect(func(pts, vidas): print(pts, vidas); mini.queue_free())
add_child(mini)
```
Misma señal que *Tiro Taser*: `minijuego_terminado(pts, vidas_restantes)`, donde
`vidas_restantes = 3 - avisos`. Se emite al terminar el turno, al ser despedido y
al pulsar `Esc`.

> Si lo metéis en una subcarpeta, cambiad las rutas `res://assets/...` de
> `_cargar_recursos()` (o dejad la carpeta `assets` en la raíz).

## Ajustes rápidos (constantes arriba de `main.gd`)
- `DURACION_TURNO`, `MINUTOS_TURNO`, `AVISOS_MAX`, `PROB_INFRACCION`, puntos y bonus.
- `CALENDARIO`: a qué hora del reloj entra cada norma. Para quitar una norma,
  borra su línea; para que esté desde el principio, ponle minuto `0`.
- `NORMAS`: texto del portapapeles y mensaje del jefe de cada norma.
- Nombres, apellidos, paletas de piel/pelo/ropa y frases de los clientes.

## Arte y sonido
Estilo gráfico común con el resto de minijuegos (el de la barra de copas y el de las pulseras VIP): dibujo cartoon con contorno de tinta, sombreado suave, noche morada con neones rosa/cian y dorados, y fuentes Outfit (textos) y Boldonse (títulos). Las utilidades de dibujo compartidas están en `tools/estilo_disco.py`.

Todo está generado por código (`tools/`, Python + Pillow + numpy + scipy) para que
el proyecto funcione sin depender de nadie, pero está pensado para **sustituirlo
por vuestro arte** sin tocar el código:

- **Personajes por capas** (`assets/p_*.png`): todas comparten un lienzo de
  **300×640** con la cabeza centrada en (150, 62) y los pies en y≈617. Las capas
  de piel, pelo, cejas, barba, gorra y ropa están en **escala de grises** y se
  colorean en Godot con `modulate` (así salen cientos de combinaciones); las
  `*_det`, la cara, las gafas y los zapatos llevan su propio color. Si dibujáis
  capas nuevas con el mismo lienzo y nombre, el juego las usa tal cual.
- **Fondo** (`fondo.png`, 1280×720): la calle ocupa x < 632; la mesa, el resto.
- **Objetos de la mesa**: `dni.png` (360×228; los textos y la foto los pone
  Godot), `portapapeles.png`, `movil_mesa.png`, `bandeja.png`, `walkie.png`,
  `sello.png`, `boton_rojo.png`, `detector.png` y `obj_*.png` para el cacheo.

Para regenerar todo:
```
python3 tools/gen_people.py    # ~45 s
python3 tools/gen_scene.py
python3 tools/gen_audio.py
```

Las fuentes son DejaVu (licencia libre, incluida en `assets/fonts`).
