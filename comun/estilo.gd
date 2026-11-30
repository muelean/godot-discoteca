class_name Estilo
extends RefCounted
## Colores, fuentes y piezas de interfaz comunes del juego de la discoteca (mapa y pantallas).
## Los minijuegos pueden usarlo para tener el mismo aspecto, pero no es obligatorio.

const ROSA := Color(1.0, 0.25, 0.75)
const CIAN := Color(0.3, 0.95, 1.0)
const AMARILLO := Color(1.0, 0.85, 0.3)
const VERDE := Color(0.4, 1.0, 0.55)
const ROJO := Color(1.0, 0.42, 0.42)
const FONDO := Color(0.06, 0.02, 0.09, 0.92)

static var fuente: Font = load("res://comun/fuentes/Outfit-Regular.ttf")
static var fuente_negrita: Font = load("res://comun/fuentes/Outfit-Bold.ttf")
static var fuente_titulo: Font = load("res://comun/fuentes/Boldonse-Regular.ttf")
static var _tema: Theme

static func caja(fondo: Color = FONDO, borde: Color = ROSA, radio: int = 16, grosor: int = 2, margen: int = 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fondo
	s.border_color = borde
	s.set_border_width_all(grosor)
	s.set_corner_radius_all(radio)
	s.set_content_margin_all(margen)
	s.anti_aliasing = true
	return s

static func etiqueta(texto: String, tam: int = 20, negrita: bool = false, color: Color = Color.WHITE, contorno: int = 0) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_override("font", fuente_negrita if negrita else fuente)
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	if contorno > 0:
		l.add_theme_constant_override("outline_size", contorno)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func titulo(texto: String, tam: int = 40, color: Color = ROSA) -> Label:
	var l := etiqueta(texto, tam, false, color)
	l.add_theme_font_override("font", fuente_titulo)
	return l

# Tema para botones y paneles (se aplica solo al nodo que lo pida, no a toda la ventana)
static func tema() -> Theme:
	if _tema != null:
		return _tema
	_tema = Theme.new()
	_tema.default_font = fuente
	_tema.default_font_size = 20
	_tema.set_stylebox("normal", "Button", caja(Color(0.12, 0.04, 0.16, 0.95), Color(ROSA, 0.9), 12, 2, 10))
	_tema.set_stylebox("hover", "Button", caja(Color(0.24, 0.06, 0.28, 0.95), ROSA, 12, 3, 10))
	_tema.set_stylebox("pressed", "Button", caja(Color(ROSA, 0.6), ROSA, 12, 3, 10))
	_tema.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	_tema.set_font("font", "Button", fuente_negrita)
	_tema.set_color("font_color", "Button", Color.WHITE)
	_tema.set_color("font_hover_color", "Button", Color.WHITE)
	_tema.set_stylebox("panel", "PanelContainer", caja())
	_tema.set_font("bold_font", "RichTextLabel", fuente_negrita)
	return _tema
