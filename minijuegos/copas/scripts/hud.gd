extends Control
## Barra superior: noche y hora, dinero y objetivo, reputación, racha y botones.

signal recetario_pulsado
signal pausa_pulsada
signal musica_pulsada
signal guia_pulsada

var hora: Label
var dinero: Label
var objetivo: Label
var barra_objetivo: ProgressBar
var estrellas: Array = []
var racha: Label
var aviso: Label     # cartel "HAPPY HOUR", "ÚLTIMA RONDA"...
var boton_musica: Button

func _ready() -> void:
	position = Vector2.ZERO
	size = Vector2(1920, 64)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fondo := Panel.new()
	var estilo := PartidaBarra.caja(Color(0.05, 0.02, 0.08, 0.88), Color(PartidaBarra.ROSA, 0.8), 0, 0, 0)
	estilo.border_width_bottom = 3
	fondo.add_theme_stylebox_override("panel", estilo)
	fondo.size = size
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fondo)
	var fila := HBoxContainer.new()
	fila.position = Vector2(20, 6)
	fila.size = Vector2(1880, 52)
	fila.add_theme_constant_override("separation", 14)
	add_child(fila)
	fila.add_child(icono("reloj", 40))
	hora = PartidaBarra.etiqueta("NOCHE 1  ·  23:00", 26, true)
	fila.add_child(hora)
	fila.add_child(hueco())
	fila.add_child(icono("moneda", 40))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	dinero = PartidaBarra.etiqueta("0,00 €", 26, true, Color(1, 0.88, 0.4))
	col.add_child(dinero)
	barra_objetivo = ProgressBar.new()
	barra_objetivo.show_percentage = false
	barra_objetivo.custom_minimum_size = Vector2(260, 8)
	barra_objetivo.max_value = 1.0
	barra_objetivo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(barra_objetivo)
	fila.add_child(col)
	objetivo = PartidaBarra.etiqueta("Objetivo: 30 €", 18, false, Color(1, 1, 1, 0.8))
	fila.add_child(objetivo)
	fila.add_child(hueco())
	for i in 5:
		var e := icono("estrella_vacia", 30)
		estrellas.append(e)
		fila.add_child(e)
	racha = PartidaBarra.etiqueta("", 22, true, PartidaBarra.CIAN)
	racha.custom_minimum_size = Vector2(120, 0)
	fila.add_child(racha)
	fila.add_child(boton("Guía (G)", guia_pulsada))
	fila.add_child(boton("Recetario (R)", recetario_pulsado))
	boton_musica = boton("Música", musica_pulsada)
	fila.add_child(boton_musica)
	fila.add_child(boton("Pausa", pausa_pulsada))
	aviso = PartidaBarra.titulo("", 34, Color(1, 0.9, 0.3))
	aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aviso.position = Vector2(560, 552)
	aviso.size = Vector2(800, 50)
	add_child(aviso)

func icono(nombre: String, lado: int) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load("res://minijuegos/copas/assets/ui/%s.png" % nombre)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(lado, lado)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

func hueco() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

func boton(texto: String, senal: Signal) -> Button:
	var b := Button.new()
	b.text = texto
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(func(): senal.emit())
	return b

# fraccion: 0 = 23:00, 1 = 05:00
var hora_inicio := 23 * 60   # el mapa de la discoteca la cambia (la barra abre a las 02:00)

func poner_hora(noche: int, fraccion: float) -> void:
	var minutos := int(hora_inicio + fraccion * (29 * 60 - hora_inicio)) % (24 * 60)
	hora.text = "NOCHE %d  ·  %02d:%02d" % [noche, minutos / 60, minutos % 60]

func poner_dinero(ganado: float, meta: float, total: float) -> void:
	dinero.text = Recetas.euros(total)
	barra_objetivo.value = clampf(ganado / meta, 0.0, 1.0)
	objetivo.text = "Esta noche: %s / %s" % [Recetas.euros(ganado), Recetas.euros(meta)]
	objetivo.add_theme_color_override("font_color", Color(0.4, 1, 0.6) if ganado >= meta else Color(1, 1, 1, 0.8))

func poner_reputacion(r: float) -> void:
	for i in 5:
		var nombre := "estrella_llena" if r >= i + 0.75 else ("estrella_media" if r >= i + 0.25 else "estrella_vacia")
		estrellas[i].texture = load("res://minijuegos/copas/assets/ui/%s.png" % nombre)

func poner_racha(n: int) -> void:
	racha.text = "Racha x%.2f" % (1.0 + 0.05 * mini(n, 10)) if n >= 2 else ""

func poner_aviso(texto: String) -> void:
	aviso.text = texto

func poner_musica(activa: bool) -> void:
	boton_musica.text = "Música: sí" if activa else "Música: no"
