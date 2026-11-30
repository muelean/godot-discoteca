extends Control
## Minijuego "de relleno" para los que todavía no están hechos.
## Sirve para probar el mapa: dice qué minijuego es y deja marcarlo como superado o fallado.
##
## CÓMO TIENE QUE SER UN MINIJUEGO DE VERDAD (igual que este):
##   - La raíz de su escena es un Control a pantalla completa (1920x1080).
##   - Tiene  signal terminado(resultado: Dictionary)  y la emite al acabar,
##     con al menos  {"superada": true/false}.
##   - Opcional:  @export var dificultad: int  → el mapa le pone el número de noche (1-3).
##   - Opcional:  var repeticion: int  → cuántas veces ha salido ya esta noche (1 = la primera).
##   - Opcional:  var hora_inicio: int  → minuto del reloj del mapa en que empieza (02:00 = 26*60).
##   - Su escena va en la ruta que pone ProgramaNoche.MINIJUEGOS (p. ej. res://minijuegos/taser/taser.tscn).

signal terminado(resultado: Dictionary)

@export var dificultad: int = 1
var repeticion := 1
var id_minijuego := ""

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Estilo.tema()
	var datos: Dictionary = ProgramaNoche.MINIJUEGOS.get(id_minijuego, {"nombre": "?", "lugar": "?", "color": Color.WHITE, "escena": "?"})
	var fondo := ColorRect.new()
	fondo.color = Color(0.03, 0.01, 0.06)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centro)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Estilo.caja(Estilo.FONDO, datos.color, 24, 3, 40))
	centro.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	panel.add_child(col)
	var icono := TextureRect.new()
	icono.texture = load("res://mapa/iconos/%s.png" % id_minijuego)
	icono.modulate = datos.color
	icono.custom_minimum_size = Vector2(110, 110)
	icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	col.add_child(icono)
	var t := Estilo.titulo(datos.nombre.to_upper(), 54, datos.color)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(t)
	for linea in [
		["%s  ·  noche %d  ·  %dª vez esta noche" % [datos.lugar, dificultad, repeticion], 24, true],
		["Este minijuego todavía no está hecho.", 22, false],
		["Cuando lo esté, su escena va en:  %s" % datos.escena, 18, false],
		["¿Cómo ha ido? (para probar el mapa)", 22, true],
	]:
		var l := Estilo.etiqueta(linea[0], linea[1], linea[2], Color(1, 1, 1, 0.9))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(l)
	var fila := HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	fila.add_theme_constant_override("separation", 20)
	for b in [["Superado", true], ["Fallado", false]]:
		var boton := Button.new()
		boton.text = b[0]
		boton.custom_minimum_size = Vector2(220, 60)
		boton.focus_mode = Control.FOCUS_NONE
		boton.add_theme_font_size_override("font_size", 26)
		boton.pressed.connect(func(): terminado.emit({"superada": b[1]}))
		fila.add_child(boton)
	col.add_child(fila)
