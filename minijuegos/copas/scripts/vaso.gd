extends ColorRect
## Vaso: recibe lo que se le arrastra y avisa con una señal.
## Se dibuja con imágenes (foto según alcohol claro/oscuro, hielo y fruta) y, por detrás,
## pinta el líquido real que va subiendo, recortado a la forma de cada vaso.

signal bebida_soltada(datos: Dictionary)
signal utensilio_soltado(nombre: String)
signal tipo_cambiado

# Imágenes en res://minijuegos/copas/assets/vasos/<carpeta>/. El ancho sale de la proporción de la imagen.
const TIPOS: Array = [
	{"nombre": "Tubo", "carpeta": "tubo", "alto": 135.0},
	{"nombre": "Cubata", "carpeta": "cubata", "alto": 110.0},
	{"nombre": "Margarita", "carpeta": "margarita", "alto": 135.0},
	{"nombre": "Cachi", "carpeta": "cachi", "alto": 155.0},
	{"nombre": "Chupito", "carpeta": "chupito", "alto": 72.0},
]
const ALCOHOL_CLARO: Array = ["Vodka", "Ginebra"]   # el resto de alcoholes son oscuros
const FRUTA_DE: Dictionary = {"Rodaja de limón": "limon", "Rodaja de naranja": "naranja"}

var indice_tipo: int = 1
var adorno: String = ""    # rodaja puesta en el vaso (la pone el minijuego)
var aceptando: bool = true
var base: Vector2

var recorte: TextureRect   # máscara del interior: recorta el líquido
var capas: Control
var imagen: TextureRect
var marcas: Control
var derrame: Control
var guia: ColorRect        # línea de la medida objetivo (mejora "Vaso medidor")

var interior_arriba: float
var interior_abajo: float
var mascara_img: Image
var estado_actual: String = ""

func _ready() -> void:
	color = Color.TRANSPARENT   # el ColorRect solo es la zona donde soltar cosas
	base = position + Vector2(size.x / 2.0, size.y)
	recorte = TextureRect.new()
	recorte.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	recorte.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	recorte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(recorte)
	capas = crear_contenedor(recorte)
	imagen = TextureRect.new()
	imagen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	imagen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(imagen)
	marcas = crear_contenedor(self)
	derrame = crear_contenedor(self)
	guia = ColorRect.new()
	guia.color = Color(0.35, 1.0, 0.6, 0.95)
	guia.mouse_filter = Control.MOUSE_FILTER_IGNORE
	guia.visible = false
	add_child(guia)
	aplicar_tipo()

func crear_contenedor(padre: Node) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	padre.add_child(c)
	return c

# ---------- Tipo de vaso ----------

func tipo_actual() -> String:
	return TIPOS[indice_tipo].nombre

func carpeta() -> String:
	return "res://minijuegos/copas/assets/vasos/%s/" % TIPOS[indice_tipo].carpeta

func cambiar_tipo(paso: int) -> void:
	indice_tipo = wrapi(indice_tipo + paso, 0, TIPOS.size())
	aplicar_tipo()

func poner_tipo(nombre: String) -> void:
	for i in TIPOS.size():
		if TIPOS[i].nombre == nombre:
			indice_tipo = i
			aplicar_tipo()

func aplicar_tipo() -> void:
	var mascara: Texture2D = load(carpeta() + "mascara.png")
	mascara_img = mascara.get_image()
	var alto: float = TIPOS[indice_tipo].alto
	size = Vector2(alto * mascara.get_width() / mascara.get_height(), alto)
	position = base - Vector2(size.x / 2.0, size.y)
	pivot_offset = Vector2(size.x / 2.0, size.y)
	for c in [recorte, capas, imagen, marcas, derrame]:
		c.position = Vector2.ZERO
		c.size = size
	recorte.texture = mascara
	medir_interior()
	dibujar_marcas()
	estado_actual = ""
	tipo_cambiado.emit()

func medir_interior() -> void:
	var h: int = mascara_img.get_height()
	var arriba := 0
	var abajo := h - 1
	while arriba < h and borde_izquierdo_px(arriba) < 0:
		arriba += 1
	while abajo > 0 and borde_izquierdo_px(abajo) < 0:
		abajo -= 1
	var escala: float = size.y / h
	interior_arriba = arriba * escala
	interior_abajo = abajo * escala

func borde_izquierdo_px(y: int) -> int:
	for x in mascara_img.get_width():
		if mascara_img.get_pixel(x, y).a > 0.5:
			return x
	return -1

func y_de_nivel(nivel: float) -> float:
	return interior_abajo - nivel * (interior_abajo - interior_arriba)

func dibujar_marcas() -> void:
	for hijo in marcas.get_children():
		hijo.queue_free()
	var escala: float = size.y / mascara_img.get_height()
	for i in range(1, 10):
		var y: float = y_de_nivel(i / 10.0)
		var x: float = borde_izquierdo_px(int(y / escala)) * escala
		var marca := ColorRect.new()
		marca.color = Color(1, 1, 1, 0.75)
		marca.mouse_filter = Control.MOUSE_FILTER_IGNORE
		marca.size = Vector2(12 if i == 5 else 7, 2)
		marca.position = Vector2(x, y - 1)
		marcas.add_child(marca)

# Línea verde con la medida objetivo (o se oculta si nivel < 0)
func mostrar_guia(nivel: float) -> void:
	guia.visible = nivel >= 0.0
	if guia.visible:
		guia.position = Vector2(-6, y_de_nivel(minf(nivel, 1.0)) - 1.5)
		guia.size = Vector2(size.x + 12, 3)

# ---------- Soltar cosas ----------

func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	var ok: bool = aceptando and data is Dictionary and (data.has("nombre") or data.has("utensilio"))
	imagen.modulate = Color(1.35, 1.35, 1.35) if ok else Color.WHITE   # se ilumina al pasar por encima
	return ok

func _drop_data(_at_position: Vector2, data: Variant) -> void:
	imagen.modulate = Color.WHITE
	if data.has("utensilio"):
		utensilio_soltado.emit(data.utensilio)
	else:
		bebida_soltada.emit(data)

func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT or what == NOTIFICATION_DRAG_END:
		if imagen:
			imagen.modulate = Color.WHITE

# Pequeño "rebote" al poner un vaso nuevo
func rebote() -> void:
	scale = Vector2(0.85, 0.85)
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# ---------- Dibujo ----------

# cambiar_foto: false mientras se sirve, para que la foto cambie al soltar ESPACIO
func dibujar_capas(contenido: Array, hielo: bool, color_derrame: Color = Color.TRANSPARENT, cambiar_foto: bool = true) -> void:
	if cambiar_foto:
		var estado := calcular_estado(contenido, hielo)
		if estado != estado_actual:
			estado_actual = estado
			imagen.texture = load(carpeta() + estado + ".png")
	for hijo in capas.get_children():
		hijo.queue_free()
	var nivel := 0.0
	for chorro in contenido:
		var y_abajo := y_de_nivel(nivel)
		nivel += chorro.cantidad
		var y_arriba := y_de_nivel(minf(nivel, 1.0))
		var capa := ColorRect.new()
		capa.color = Color(chorro.color, 0.85)
		capa.mouse_filter = Control.MOUSE_FILTER_IGNORE
		capa.position = Vector2(0, y_arriba)
		capa.size = Vector2(size.x, y_abajo - y_arriba)
		capas.add_child(capa)
	for hijo in derrame.get_children():
		hijo.queue_free()
	if color_derrame.a > 0.0:
		for x in [-5.0, size.x - 1.0]:
			var hilo := ColorRect.new()
			hilo.color = color_derrame
			hilo.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hilo.position = Vector2(x, interior_arriba)
			hilo.size = Vector2(6, size.y - interior_arriba + 4)
			derrame.add_child(hilo)

# Nombre de la foto: <liquido>[_hielo][_fruta de la rodaja], p. ej. "oscuro_hielo_limon"
func calcular_estado(contenido: Array, hielo: bool) -> String:
	var claro := 0.0
	var oscuro := 0.0
	for chorro in contenido:
		if chorro.get("tipo") == "alcohol":
			if chorro.nombre in ALCOHOL_CLARO:
				claro += chorro.cantidad
			else:
				oscuro += chorro.cantidad
	var estado := "vacio"
	if claro + oscuro > 0.0:
		estado = "claro" if claro >= oscuro else "oscuro"
	if hielo:
		estado += "_hielo"
	if FRUTA_DE.has(adorno):
		estado += "_" + FRUTA_DE[adorno]
	return estado
