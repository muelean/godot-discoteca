extends Control
## Una alerta en el mapa: chincheta que bota sobre el sitio, ondas en el suelo y cartel con
## el nombre del minijuego y el lugar. Al hacer clic, emite 'pulsada'.

signal pulsada(alerta)

const RADIO := 38.0
const ALTO_PIN := 92.0         # distancia del suelo al centro de la chincheta

var id := ""
var punto := Vector2.ZERO     # sitio en la imagen del mapa (el mapa la recoloca al mover la cámara)
var color := Color.WHITE
var t := 0.0
var aparicion := 0.0           # 0 → 1 al aparecer
var encima := false
var icono: Texture2D
var cartel: PanelContainer

func preparar(id_minijuego: String, datos: Dictionary, punto_pantalla: Vector2) -> void:
	id = id_minijuego
	color = datos.color
	# el Control es la zona clicable (la chincheta); el punto del mapa queda en (70, 150)
	size = Vector2(140, 170)
	position = punto_pantalla - Vector2(70, 150)
	pivot_offset = Vector2(70, 150)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	icono = load("res://mapa/iconos/%s.png" % id_minijuego)
	cartel = PanelContainer.new()
	cartel.add_theme_stylebox_override("panel", Estilo.caja(Color(0.05, 0.02, 0.08, 0.9), color, 10, 2, 8))
	cartel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -2)
	var n := Estilo.etiqueta(datos.nombre.to_upper(), 20, true, color)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(n)
	var l := Estilo.etiqueta(datos.lugar, 16, false, Color(1, 1, 1, 0.85))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(l)
	cartel.add_child(col)
	add_child(cartel)
	cartel.reset_size()
	cartel.position = Vector2(70 - cartel.size.x / 2.0, 158)
	mouse_entered.connect(func(): encima = true)
	mouse_exited.connect(func(): encima = false)

func colocar(punto_pantalla: Vector2) -> void:
	position = punto_pantalla - Vector2(70, 150)

func _process(delta: float) -> void:
	t += delta
	aparicion = minf(1.0, aparicion + delta * 3.0)
	queue_redraw()

func _has_point(p: Vector2) -> bool:
	# se puede pulsar la chincheta o el cartel
	var centro := Vector2(70, 150 - ALTO_PIN)
	return p.distance_to(centro) <= RADIO + 10 or Rect2(cartel.position, cartel.size).has_point(p)

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		pulsada.emit(self)

func _draw() -> void:
	var suelo := Vector2(70, 150)
	var a := ease(aparicion, -2.0)
	if a < 0.02:
		return   # recién creada: aún no hay nada que dibujar (y un polígono de tamaño 0 da error)
	# ondas en el suelo (elipses, para que parezca el suelo en perspectiva)
	for i in 3:
		var f := fposmod(t * 0.7 + i / 3.0, 1.0)
		var r := lerpf(14.0, 90.0, f) * a
		dibujar_elipse(suelo, Vector2(r, r * 0.5), Color(color, (1.0 - f) * 0.8), 3.0)
	dibujar_elipse(suelo, Vector2(16, 8) * a, Color(color, 0.9), 0.0)
	# chincheta que bota
	var bote := -absf(sin(t * 3.2)) * 10.0
	var escala := a * (1.12 if encima else 1.0)
	var c := Vector2(70, 150 - ALTO_PIN * a + bote)
	var r := RADIO * escala
	draw_line(suelo, c, Color(color, 0.6), 3.0)
	draw_circle(c, r + 12 + sin(t * 6.0) * 3.0, Color(color, 0.18))   # brillo
	var punta := PackedVector2Array([c + Vector2(-r * 0.55, r * 0.7), c + Vector2(r * 0.55, r * 0.7), c + Vector2(0, r * 1.45)])
	draw_colored_polygon(punta, color)
	draw_circle(c, r, color)
	draw_circle(c, r - 5, Color(0.08, 0.03, 0.12))
	if icono:
		var lado := r * 1.15
		draw_texture_rect(icono, Rect2(c - Vector2(lado, lado) / 2.0, Vector2(lado, lado)), false, color.lightened(0.25))
	# "!" que parpadea
	var e := c + Vector2(r * 0.8, -r * 0.8)
	draw_circle(e, 14 * a, Estilo.ROJO if fmod(t, 0.8) < 0.5 else Color.WHITE)
	draw_string(Estilo.fuente_negrita, e + Vector2(-4, 8), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.BLACK)
	cartel.modulate.a = a

func dibujar_elipse(centro: Vector2, radios: Vector2, col: Color, grosor: float) -> void:
	var pts := PackedVector2Array()
	for i in 33:
		var ang := TAU * i / 32.0
		pts.append(centro + Vector2(cos(ang) * radios.x, sin(ang) * radios.y))
	if grosor <= 0.0:
		draw_colored_polygon(pts, col)
	else:
		draw_polyline(pts, col, grosor, true)
