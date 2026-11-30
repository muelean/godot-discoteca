extends Node
## Autoload "PartidaBarra": lo que dura entre noches (dinero, noche, reputación, mejoras),
## el guardado en disco, los controles del teclado y el estilo visual (tema) del juego.

const RUTA_GUARDADO := "user://barra.cfg"

# Tienda: cada mejora tiene varios niveles con su precio
const MEJORAS: Dictionary = {
	"pulso": {"nombre": "Pulso de barman", "desc": "El líquido cae un 15% más despacio por nivel. Más fácil clavar las medidas.", "precios": [40, 90, 160]},
	"medidor": {"nombre": "Vaso medidor", "desc": "Mientras echas ves el % exacto y una línea con la medida que pide la comanda.", "precios": [100]},
	"musica": {"nombre": "Altavoces nuevos", "desc": "Con mejor música la gente espera más: +20% de paciencia por nivel.", "precios": [60, 130]},
	"bote": {"nombre": "Bote de propinas", "desc": "+25% de propinas por nivel.", "precios": [70, 150]},
	"pizarra": {"nombre": "Pizarra de recetas", "desc": "Las recetas de la casa salen siempre en la comanda. Adiós a mirar el recetario.", "precios": [120]},
	"barra": {"nombre": "Barra ampliada", "desc": "Cabe un cliente más en la barra: más ventas... y más jaleo.", "precios": [180]},
}

var dinero: float = 0.0
var noche: int = 1
var reputacion: float = 3.0        # de 0 a 5 estrellas
var mejoras: Dictionary = {}       # id -> nivel comprado
var record_noche: int = 0
var copas_totales: int = 0
var musica_activa: bool = true
var pistas_activas: bool = true

## Dentro del juego de la discoteca la barra NO usa el guardado: cada partida (y cada
## «Volver a empezar») arranca con 0 € y sin mejoras; el dinero y las mejoras solo duran
## esa partida de 3 noches. Solo se guardan los ajustes (música y pistas).
var sin_guardado := false

var tema: Theme
var fuente: Font
var fuente_negrita: Font
var fuente_titulo: Font

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	registrar_controles()
	crear_tema()
	cargar()

# ---------- Mejoras y reglas que dependen de ellas ----------

func nivel(id: String) -> int:
	return int(mejoras.get(id, 0))

func precio_siguiente(id: String) -> int:
	var precios: Array = MEJORAS[id].precios
	var n := nivel(id)
	return precios[n] if n < precios.size() else -1   # -1 = nivel máximo

func comprar(id: String) -> bool:
	var p := precio_siguiente(id)
	if p < 0 or dinero < p:
		return false
	dinero -= p
	mejoras[id] = nivel(id) + 1
	guardar()
	return true

# Fracción de vaso por segundo: cada noche un poco más rápido, el "pulso" lo frena
func velocidad_vertido() -> float:
	return (0.30 + 0.025 * mini(noche - 1, 8)) * pow(0.85, nivel("pulso"))

func mult_paciencia() -> float:
	return (1.0 + 0.2 * nivel("musica")) * maxf(0.7, 1.0 - 0.04 * (noche - 1))

func mult_propina() -> float:
	return 1.0 + 0.25 * nivel("bote")

func plazas() -> int:
	return 3 + nivel("barra")

func objetivo(n: int = noche) -> float:
	return 35.0 + 25.0 * (n - 1)

# ---------- Guardado ----------

func hay_partida() -> bool:
	return FileAccess.file_exists(RUTA_GUARDADO)

func nueva_partida() -> void:
	dinero = 0.0
	noche = 1
	reputacion = 3.0
	mejoras = {}
	copas_totales = 0
	guardar()

func empezar_partida_discoteca() -> void:
	sin_guardado = true
	dinero = 0.0
	noche = 1
	reputacion = 3.0
	mejoras = {}
	copas_totales = 0

func guardar() -> void:
	var c := ConfigFile.new()
	if sin_guardado:
		c.load(RUTA_GUARDADO)
		c.set_value("ajustes", "musica", musica_activa)
		c.set_value("ajustes", "pistas", pistas_activas)
		c.save(RUTA_GUARDADO)
		return
	c.set_value("partida", "dinero", dinero)
	c.set_value("partida", "noche", noche)
	c.set_value("partida", "reputacion", reputacion)
	c.set_value("partida", "mejoras", mejoras)
	c.set_value("partida", "copas_totales", copas_totales)
	c.set_value("ajustes", "record_noche", record_noche)
	c.set_value("ajustes", "musica", musica_activa)
	c.set_value("ajustes", "pistas", pistas_activas)
	c.save(RUTA_GUARDADO)

func cargar() -> void:
	var c := ConfigFile.new()
	if c.load(RUTA_GUARDADO) != OK:
		return
	dinero = c.get_value("partida", "dinero", 0.0)
	noche = c.get_value("partida", "noche", 1)
	reputacion = c.get_value("partida", "reputacion", 3.0)
	mejoras = c.get_value("partida", "mejoras", {})
	copas_totales = c.get_value("partida", "copas_totales", 0)
	record_noche = c.get_value("ajustes", "record_noche", 0)
	musica_activa = c.get_value("ajustes", "musica", true)
	pistas_activas = c.get_value("ajustes", "pistas", true)

# ---------- Controles ----------
# Se crean por código para no depender de la configuración del proyecto

const CONTROLES: Dictionary = {
	"barra_echar": [KEY_SPACE],
	"barra_servir": [KEY_ENTER, KEY_KP_ENTER],
	"barra_tirar": [KEY_BACKSPACE, KEY_DELETE],
	"barra_recetario": [KEY_R],
	"barra_pausa": [KEY_ESCAPE, KEY_P],
	"barra_vaso_ant": [KEY_LEFT, KEY_A],
	"barra_vaso_sig": [KEY_RIGHT, KEY_D],
	"barra_musica": [KEY_M],
	"barra_guia": [KEY_G],
	"barra_grifo": [KEY_C],
	"barra_enderezar": [KEY_W, KEY_UP],
	"barra_inclinar": [KEY_S, KEY_DOWN],
	"barra_cliente_1": [KEY_1, KEY_KP_1],
	"barra_cliente_2": [KEY_2, KEY_KP_2],
	"barra_cliente_3": [KEY_3, KEY_KP_3],
	"barra_cliente_4": [KEY_4, KEY_KP_4],
}

func registrar_controles() -> void:
	for accion in CONTROLES:
		if not InputMap.has_action(accion):
			InputMap.add_action(accion)
		for tecla in CONTROLES[accion]:
			var ev := InputEventKey.new()
			ev.physical_keycode = tecla
			InputMap.action_add_event(accion, ev)

# ---------- Estilo visual (tema) ----------

const ROSA := Color(1.0, 0.32, 0.75)
const CIAN := Color(0.35, 0.9, 1.0)
const FONDO_PANEL := Color(0.07, 0.03, 0.11, 0.9)

func caja(fondo: Color, borde: Color, radio: int = 14, grosor: int = 2, margen: int = 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fondo
	s.border_color = borde
	s.set_border_width_all(grosor)
	s.set_corner_radius_all(radio)
	s.set_content_margin_all(margen)
	s.anti_aliasing = true
	return s

func crear_tema() -> void:
	fuente = load("res://minijuegos/copas/assets/fuentes/Outfit-Regular.ttf")
	fuente_negrita = load("res://minijuegos/copas/assets/fuentes/Outfit-Bold.ttf")
	fuente_titulo = load("res://minijuegos/copas/assets/fuentes/Boldonse-Regular.ttf")
	tema = Theme.new()
	tema.default_font = fuente
	tema.default_font_size = 22
	# Paneles
	var panel := caja(FONDO_PANEL, Color(ROSA, 0.7), 16, 2, 16)
	panel.shadow_color = Color(0, 0, 0, 0.5)
	panel.shadow_size = 10
	tema.set_stylebox("panel", "PanelContainer", panel)
	tema.set_stylebox("panel", "Panel", panel)
	# Botones
	var normal := caja(Color(0.16, 0.06, 0.22, 0.95), Color(ROSA, 0.85), 12, 2, 10)
	normal.content_margin_left = 18
	normal.content_margin_right = 18
	var encima := normal.duplicate()
	encima.bg_color = Color(0.32, 0.08, 0.36, 0.98)
	encima.border_color = CIAN
	var pulsado := normal.duplicate()
	pulsado.bg_color = Color(0.5, 0.1, 0.45, 1)
	var apagado := normal.duplicate()
	apagado.bg_color = Color(0.12, 0.1, 0.14, 0.8)
	apagado.border_color = Color(0.4, 0.4, 0.45, 0.6)
	tema.set_stylebox("normal", "Button", normal)
	tema.set_stylebox("hover", "Button", encima)
	tema.set_stylebox("pressed", "Button", pulsado)
	tema.set_stylebox("disabled", "Button", apagado)
	tema.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	tema.set_font("font", "Button", fuente_negrita)
	tema.set_font_size("font_size", "Button", 22)
	tema.set_color("font_color", "Button", Color.WHITE)
	tema.set_color("font_hover_color", "Button", Color.WHITE)
	tema.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.4))
	# Textos con un poco de contorno para que se lean sobre el fondo
	tema.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.9))
	tema.set_constant("outline_size", "Label", 0)
	# Barras de progreso
	var bg := caja(Color(0, 0, 0, 0.55), Color(1, 1, 1, 0.25), 6, 1, 0)
	var fill := caja(CIAN, Color(0, 0, 0, 0), 6, 0, 0)
	tema.set_stylebox("background", "ProgressBar", bg)
	tema.set_stylebox("fill", "ProgressBar", fill)
	tema.set_constant("outline_size", "ProgressBar", 0)
	# El tema NO se aplica a toda la ventana (para no cambiar la interfaz del juego grande):
	# lo aplica el propio minijuego a su nodo raíz.

# Ayudas para crear etiquetas con estilo desde cualquier script
func etiqueta(texto: String, tam: int = 22, negrita: bool = false, color: Color = Color.WHITE, contorno: int = 0) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_size_override("font_size", tam)
	if negrita:
		l.add_theme_font_override("font", fuente_negrita)
	l.add_theme_color_override("font_color", color)
	if contorno > 0:
		l.add_theme_constant_override("outline_size", contorno)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func titulo(texto: String, tam: int = 48, color: Color = ROSA) -> Label:
	var l := etiqueta(texto, tam, false, color, 10)
	l.add_theme_font_override("font", fuente_titulo)
	l.add_theme_color_override("font_outline_color", Color(0.15, 0, 0.2, 1))
	return l
