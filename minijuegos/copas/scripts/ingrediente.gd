extends Control
## Algo que se puede arrastrar (al vaso o a un cliente):
##  - una botella del cajón (tiene "textura_cajon": se dibuja y deja hueco al cogerla)
##  - una zona de la foto (neveras, vino, hielos, rodajas, aceitunas): invisible,
##    se ilumina al pasar el ratón.

@export var nombre_bebida: String = "Ron"     # el mismo nombre que en las recetas y en la guía
@export var es_hielo: bool = false            # la cubeta no se "echa": solo pone hielo
@export_enum("bebida", "adorno", "tapa") var clase: String = "bebida"   # adorno = rodaja al vaso; tapa = al cliente
@export var textura_cajon: Texture2D          # imagen en el cajón (solo las botellas)
@export var textura_arrastre: Texture2D       # lo que se ve al arrastrar y en la barra al servir
@export var escala_arrastre: float = 0.7      # tamaño de esa imagen al arrastrarla

var en_uso := false   # la botella está fuera del cajón (en la mano o sirviendo)
var imagen: TextureRect
var resalte: Panel
var nombre_label: Label

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if textura_cajon:
		imagen = TextureRect.new()
		imagen.texture = textura_cajon
		imagen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		imagen.mouse_filter = Control.MOUSE_FILTER_IGNORE
		imagen.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(imagen)
	# Recuadro de neón al pasar el ratón (solo en las zonas de la foto)
	resalte = Panel.new()
	resalte.add_theme_stylebox_override("panel", PartidaBarra.caja(Color(PartidaBarra.CIAN, 0.12), PartidaBarra.CIAN, 10, 3, 0))
	resalte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	resalte.set_anchors_preset(Control.PRESET_FULL_RECT)
	resalte.visible = false
	add_child(resalte)
	# Nombre flotante encima
	nombre_label = PartidaBarra.etiqueta(texto_nombre(), 18, true, Color.WHITE, 6)
	nombre_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nombre_label.position = Vector2(-60, -28)
	nombre_label.size = Vector2(size.x + 120, 24)
	nombre_label.visible = false
	add_child(nombre_label)
	mouse_entered.connect(iluminar.bind(true))
	mouse_exited.connect(iluminar.bind(false))

func texto_nombre() -> String:
	return "Hielo" if es_hielo else nombre_bebida

func iluminar(si: bool) -> void:
	if en_uso:
		si = false
	nombre_label.visible = si
	if imagen:
		imagen.modulate = Color(1.3, 1.3, 1.3) if si else Color.WHITE
	else:
		resalte.visible = si

func textura_vista() -> Texture2D:
	return textura_arrastre if textura_arrastre else textura_cajon

func _get_drag_data(_at_position: Vector2) -> Variant:
	if en_uso:
		return null
	# Vista previa centrada en el ratón (set_drag_preview pone la esquina en el ratón,
	# así que metemos la imagen en un Control vacío y la desplazamos media imagen)
	var vista := Control.new()
	var tex := textura_vista()
	if tex:
		var img := TextureRect.new()
		img.texture = tex
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.size = tex.get_size() * escala_arrastre
		img.position = -img.size / 2.0
		vista.add_child(img)
	set_drag_preview(vista)
	iluminar(false)
	if imagen:
		coger()
	SonidoBarra.tocar("seleccion", -10.0)
	return datos()

# Lo que recibe el vaso al soltar
func datos() -> Dictionary:
	if es_hielo:
		return {"utensilio": "Hielo", "fuente": self}
	if clase == "adorno":
		return {"utensilio": nombre_bebida, "adorno": true, "fuente": self}
	if clase == "tapa":
		return {"tapa": nombre_bebida, "fuente": self}
	return {
		"nombre": nombre_bebida,
		"tipo": "alcohol" if Recetas.es_alcohol(nombre_bebida) else "refresco",
		"color": Recetas.color_de(nombre_bebida),
		"fuente": self,
	}

# La botella "sale" del cajón (sin ocultar el nodo, para no cortar el arrastre)
func coger() -> void:
	en_uso = true
	if imagen:
		imagen.modulate.a = 0.0

func devolver() -> void:
	en_uso = false
	if imagen:
		imagen.modulate = Color.WHITE

# Si se suelta fuera de un sitio que la acepte, vuelve sola a su sitio
func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and en_uso and not get_viewport().gui_is_drag_successful():
		devolver()
