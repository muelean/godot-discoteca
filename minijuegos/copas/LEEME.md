# Minijuego de la barra

Minijuego de servir copas del simulador de discoteca (la parte de la barra). Hecho en **Godot 4** (probado en 4.5; se abre en 4.7).

## Cómo probarlo
1. Abre Godot → **Importar** → elige `project.godot` de esta carpeta.
2. Pulsa **F5**: arranca directamente en la noche que toque según el progreso guardado.
   Al probarlo solo, las noches se encadenan (resumen → tienda → siguiente noche).
3. Para empezar de cero, borra el guardado `user://barra.cfg`
   (en Godot: *Proyecto → Abrir carpeta de datos del usuario*).

## Meterlo en el juego de la discoteca
Cuando salte la "alarma" de la barra en el juego grande:
```gdscript
var barra = preload("res://scenes/minijuego_copas.tscn").instantiate()
barra.dificultad = 3                 # la noche/dificultad que toque (0 = según el progreso guardado)
barra.terminado.connect(_on_barra_terminada)
add_child(barra)

func _on_barra_terminada(r: Dictionary) -> void:
	# r = {noche, superada, abandonada, despedido, ganado, estrellas, copas, dinero_total, reputacion}
	barra.queue_free()
```
- Dentro del juego grande, al acabar aparece **«Volver a la discoteca»** (y en la pausa, «Dejar la barra»), que emite `terminado`.
- Copiad `scripts/`, `scenes/` y `assets/` y añadid los dos *autoloads* (`PartidaBarra` = `scripts/partida.gd`, `SonidoBarra` = `scripts/sonido.gd`).
- Todo lleva "barra" en el nombre (autoloads, acciones del teclado `barra_*`, guardado `barra.cfg`) para no chocar con lo demás. El estilo visual y la música solo afectan al minijuego.

## Cómo se juega
Cada **noche** dura 3 minutos (de 23:00 a 05:00 si se prueba sola; dentro de la discoteca, de 02:00 a 05:00) y tiene un **objetivo de dinero**.
¿Dónde está cada cosa? Botón **Guía (G)**: la imagen de la barra con todo señalado; al pasar el ratón por encima de cada cosa dice para qué sirve y en qué bebidas se usa.

**Copas** (en el vaso de la izquierda)
1. Haz clic en un cliente (o pulsa **1-4**) → su pedido sale en la **COMANDA** (derecha).
2. Elige el **vaso** con las flechas (o **A / D**), o haz clic en los vasos de la barra / los vasos de chupito.
3. **Arrastra** una botella, lata o el vino al vaso y **mantén ESPACIO**; suelta para parar. Las rayitas marcan cada 10%.
4. **Hielo** y **rodaja** (limón o naranja): se arrastran al vaso.
5. **Servir**: ENTER o el botón. **Tirar copa**: Retroceso.

**Cerveza** (grifo, mecánica propia): clic en los grifos (o **C**) → eliges cerveza (rubia, tostada, negra) y vaso (caña, jarra).
Mantén ESPACIO con el vaso **inclinado** (sale casi todo cerveza) y **enderézalo** con **W / ↑** (o la barra) al final para hacer la espuma.
Bien tirada = cerveza hasta la raya verde y espuma hasta la blanca. Si te pasas, se sale.

**Aceitunas**: la bandeja se arrastra **al cliente**. Si las pidió, las paga; si no, es un regalo que le da más paciencia.

Controles: Espacio echar · Enter servir · Retroceso tirar · A/D vaso · 1-4 cliente · C grifo · W/S inclinar la caña · G guía · R recetario · Esc pausa · M música.

### Qué aparece cada noche
| Noche | Nuevo |
|---|---|
| 1 | Ron-cola, Gin-limón, Vodka-naranja, Caña. Clientes de uno en uno. |
| 2 | Whisky-cola, Calimotxo, Caña tostada, Vodka-Sprite, chupitos (Jäger y 67). Gente que pide para dos, aceitunas, recetas de la casa, happy hour. |
| 3 | Mojito, Jägerbomb, Tinto de verano, Jarra, Vaso de agua, Sunset 67, Pinta negra. Grupos (a veces, ronda de chupitos) y VIPs. |
| 4+ | Más VIP y grupos de tres (solo al probarla sola: la discoteca tiene 3 noches). |

## Estructura
| Archivo | Qué hace |
|---|---|
| `scripts/recetas.gd` | La carta: recetas, precios, colores, qué noche aparece cada una, cálculo de la calidad. |
| `scripts/partida.gd` | *Autoload* `PartidaBarra`: dinero, noche, reputación, mejoras de la tienda, guardado, controles y tema visual. |
| `scripts/sonido.gd` | *Autoload* `SonidoBarra`: efectos y música. |
| `scripts/minijuego.gd` | El turno de noche: llegada de clientes, servir, cobrar, propinas, racha, reputación, happy hour, pistas, fin de noche. |
| `scripts/cliente.gd` | Un cliente o grupo: aspecto aleatorio por piezas, pedido, frases, paciencia, reacciones. |
| `scripts/vaso.gd` | El vaso: foto según el contenido + líquido real recortado a su forma, marcas y línea guía. |
| `scripts/medidor.gd` | El chorro: mientras se mantiene ESPACIO, sube el nivel. |
| `scripts/ingrediente.gd` | Botellas del cajón y zonas de la foto que se arrastran (neveras, vino, hielo, rodajas, aceitunas). |
| `scripts/grifo.gd` | El panel del grifo de cerveza: vaso inclinable, cerveza, espuma, rayas objetivo. |
| `scripts/guia.gd` | La guía: `assets/ui/guia.png` + zonas con explicación + pestañas de texto. |
| `scripts/hud.gd`, `comanda.gd`, `recetario.gd`, `pantallas.gd` | Interfaz. |

## Cosas fáciles de tocar
- **Recetas nuevas**: añade una línea en `Recetas.LISTA` (y su color en `Recetas.COLOR` si usa una bebida nueva). Para cervezas: `"tipo": "cerveza"`, `"cerveza"` y `"vaso"` (Caña o Jarra). Para adornos: `"adorno": "Rodaja de limón"`.
- **Cerveza**: velocidad de cada vaso en `grifo.gd` (`VASOS`), cuánta espuma sale según la inclinación en `_process`, y lo que se considera bien tirada en `Recetas.CERVEZA_LIQUIDO` / `ESPUMA_NORMAL`.
- **Guía**: si cambiáis la imagen `assets/ui/guia.png`, retocad los rectángulos de `ZONAS` en `guia.gd`.
- **Dificultad**: `DURACION`, `intervalo()`, `elegir_tipo()` y la paciencia en `nuevo_cliente()` (minijuego.gd); `objetivo()` y `velocidad_vertido()` (partida.gd).
- **Tienda**: `PartidaBarra.MEJORAS` (nombre, descripción y precios por nivel).
- **Frases de los clientes**: listas al principio de `cliente.gd`.
- **Posición de botellas y zonas**: en la escena `minijuego_copas.tscn`, nodo `Ingredientes` (se pueden arrastrar en el editor).

## Recursos
- Fondo, botellas, fotos del vaso tubo e imagen de la guía: del equipo. Latas, vino, agua, aceitunas: recortados del fondo.
- Vasos cubata/margarita/cachi/chupito, clientes, iconos, sonidos y música: generados por código para este proyecto.
- Fuentes **Outfit** y **Boldonse**: licencia SIL Open Font License (ver `assets/fuentes/*-OFL.txt`).
- Probándola sola, el progreso se guarda en `user://barra.cfg`. Dentro de la discoteca no: el dinero y las mejoras duran solo esa partida de 3 noches (se guardan solo los ajustes de música y pistas).
