extends Control
## Pantallas que tapan el juego: presentación de la noche, resumen, tienda, pausa y ayuda.

signal empezar          # cerrar la presentación y abrir la barra
signal continuar        # salir de la pausa
signal siguiente_noche  # desde la tienda
signal volver           # volver al juego grande de la discoteca
signal guia_cerrada     # se cerró la guía abierta durante la noche

const Guia = preload("res://minijuegos/copas/scripts/guia.gd")
const AYUDA: String = Guia.AYUDA

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

var en_pausa := false
var en_intro := false
var intro_args: Array = []
var integrado := false   # dentro del juego grande: se puede volver a la discoteca

func ocultar() -> void:
	visible = false
	en_pausa = false
	en_intro = false

# ESC también cierra la pausa
func _unhandled_input(ev: InputEvent) -> void:
	if en_intro and visible and ev.is_action_pressed("barra_guia"):
		get_viewport().set_input_as_handled()
		mostrar_guia(repetir_intro)
		return
	if en_pausa and visible and ev.is_action_pressed("barra_pausa"):
		get_viewport().set_input_as_handled()
		ocultar()
		continuar.emit()

# Limpia y prepara: fondo oscuro + panel centrado. Devuelve la columna donde meter cosas.
func preparar(ancho: float = 900.0) -> VBoxContainer:
	for h in get_children(): h.queue_free()
	en_intro = false
	var oscuro := ColorRect.new()
	oscuro.color = Color(0.02, 0, 0.05, 0.72)
	oscuro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(oscuro)
	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centro)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(ancho, 0)
	centro.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	panel.add_child(col)
	visible = true
	return col

func texto_rico(bbcode: String, tam: int = 21) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.text = bbcode
	r.add_theme_font_size_override("normal_font_size", tam)
	r.add_theme_font_size_override("bold_font_size", tam)
	r.add_theme_font_override("bold_font", PartidaBarra.fuente_negrita)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

func fila_botones(col: VBoxContainer, botones: Array) -> void:
	var fila := HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	fila.add_theme_constant_override("separation", 18)
	for b in botones:   # [texto, callable]
		var boton := Button.new()
		boton.text = b[0]
		boton.focus_mode = Control.FOCUS_NONE
		boton.custom_minimum_size = Vector2(220, 56)
		boton.add_theme_font_size_override("font_size", 24)
		boton.pressed.connect(b[1])
		fila.add_child(boton)
	col.add_child(fila)

func centrada(l: Control) -> Control:
	if l is Label:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

# ---------- Presentación de la noche ----------
func mostrar_intro(noche: int, objetivo: float, novedades: Array) -> void:
	intro_args = [noche, objetivo, novedades]
	var col := preparar(980)
	en_intro = true
	col.add_child(centrada(PartidaBarra.titulo("NOCHE %d" % noche, 56)))
	col.add_child(centrada(PartidaBarra.etiqueta("Objetivo: ganar %s antes de que cierre la barra (05:00)" % Recetas.euros(objetivo), 24, true, Color(1, 0.88, 0.4))))
	if not novedades.is_empty():
		col.add_child(texto_rico("[b]Novedades:[/b]\n· " + "\n· ".join(PackedStringArray(novedades))))
	if noche == 1:
		col.add_child(HSeparator.new())
		col.add_child(texto_rico("[b]Cómo va:[/b] haz clic en un cliente, mira la [b]COMANDA[/b] (derecha), elige vaso (flechas o A/D), arrastra botellas y latas al vaso y [b]mantén ESPACIO[/b] para echar. Hielo y rodajas se arrastran al vaso. [b]ENTER[/b] sirve.\nLas cañas, en el grifo (C). ¿Dónde está cada cosa? En la [b]guía (G)[/b], cuando quieras.", 19))
	fila_botones(col, [["Ver la guía (G)", mostrar_guia.bind(repetir_intro)], ["¡Abrir la barra!", func(): ocultar(); empezar.emit()]])

func repetir_intro() -> void:
	mostrar_intro.callv(intro_args)

# ---------- Guía de la barra ----------
# volver_a: qué enseñar al cerrarla (la presentación, la pausa...). Si no hay, se cierra todo.
func mostrar_guia(volver_a: Callable = Callable()) -> void:
	for h in get_children(): h.queue_free()
	en_pausa = false
	en_intro = false
	var g = Guia.new()
	g.noche = PartidaBarra.noche
	g.cerrada.connect(func():
		if volver_a.is_valid():
			volver_a.call()
		else:
			ocultar()
			guia_cerrada.emit())
	add_child(g)
	visible = true

# ---------- Resumen de la noche ----------
func mostrar_resumen(st: Dictionary) -> void:
	var col := preparar(820)
	var t := "¡NOCHE SUPERADA!"
	var c := Color(0.4, 1, 0.6)
	if st.despedido:
		t = "TE HAN ECHADO"; c = Color(1, 0.4, 0.4)
	elif not st.superada:
		t = "NO LLEGASTE"; c = Color(1, 0.7, 0.3)
	col.add_child(centrada(PartidaBarra.titulo(t, 48, c)))
	var fila := HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in 3:
		var e := TextureRect.new()
		e.texture = load("res://minijuegos/copas/assets/ui/estrella_llena.png" if i < st.estrellas else "res://minijuegos/copas/assets/ui/estrella_vacia.png")
		e.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		e.custom_minimum_size = Vector2(64, 64)
		fila.add_child(e)
	col.add_child(fila)
	var lineas := [
		"Copas servidas: [b]%d[/b]   (perfectas: %d)" % [st.servidas, st.perfectas],
		"Clientes que se fueron sin beber: [b]%d[/b]" % st.perdidos,
		"Calidad media: [b]%d%%[/b]" % roundi(st.calidad_media * 100),
	]
	if st.mejor_nombre != "":
		lineas.append("Mejor copa: [b]%s[/b] (%d%%)" % [st.mejor_nombre, roundi(st.mejor_calidad * 100)])
	lineas.append_array([
		"",
		"Ventas: [b]%s[/b]    Propinas: [b]%s[/b]    Pérdidas: [b]%s%s[/b]" % [Recetas.euros(st.ventas), Recetas.euros(st.propinas), "-" if st.perdidas > 0.005 else "", Recetas.euros(st.perdidas)],
		"Total de la noche: [b]%s[/b]  (objetivo %s)" % [Recetas.euros(st.ganado), Recetas.euros(st.objetivo)],
		"Dinero ahorrado: [b]%s[/b]" % Recetas.euros(PartidaBarra.dinero),
	])
	if st.despedido:
		lineas.append("\nTu reputación llegó a cero y el jefe te ha sacado de la barra." if integrado else "\nTu reputación llegó a cero y el jefe te ha mandado a casa. Podrás repetir la noche.")
	elif not st.superada:
		lineas.append("\nNo has llegado al objetivo, pero te quedas con lo ganado. ¡Mira la tienda!" if integrado else "\nTe quedas con lo ganado, pero toca repetir la noche. ¡Mira la tienda!")
	col.add_child(texto_rico("\n".join(PackedStringArray(lineas)), 22))
	fila_botones(col, [["Ir a la tienda", mostrar_tienda.bind(st.superada)]])

# ---------- Tienda ----------
func mostrar_tienda(superada: bool = true) -> void:
	var col := preparar(1100)
	col.add_child(centrada(PartidaBarra.titulo("TIENDA", 46)))
	col.add_child(centrada(PartidaBarra.etiqueta("Tienes " + Recetas.euros(PartidaBarra.dinero), 28, true, Color(1, 0.88, 0.4))))
	var rejilla := GridContainer.new()
	rejilla.columns = 2
	rejilla.add_theme_constant_override("h_separation", 24)
	rejilla.add_theme_constant_override("v_separation", 14)
	col.add_child(rejilla)
	for id in PartidaBarra.MEJORAS:
		var m: Dictionary = PartidaBarra.MEJORAS[id]
		var caja := VBoxContainer.new()
		caja.custom_minimum_size = Vector2(520, 0)
		var nivel := PartidaBarra.nivel(id)
		var max_nivel: int = m.precios.size()
		var cab := PartidaBarra.etiqueta("%s   %s" % [m.nombre, "●".repeat(nivel) + "○".repeat(max_nivel - nivel)], 22, true, PartidaBarra.CIAN)
		caja.add_child(cab)
		var d := PartidaBarra.etiqueta(m.desc, 17, false, Color(1, 1, 1, 0.8))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(500, 0)
		caja.add_child(d)
		var p := PartidaBarra.precio_siguiente(id)
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 18)
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		if p < 0:
			b.text = "Al máximo"
			b.disabled = true
		else:
			b.text = "Comprar · %d €" % p
			b.disabled = PartidaBarra.dinero < p
			b.pressed.connect(func():
				if PartidaBarra.comprar(id):
					SonidoBarra.tocar("caja")
					mostrar_tienda(superada))
		caja.add_child(b)
		rejilla.add_child(caja)
	if integrado:
		fila_botones(col, [["Volver a la discoteca", func(): ocultar(); volver.emit()]])
	else:
		# Sin el juego grande (para probar): se encadenan las noches
		var texto := ("Empezar noche %d" % PartidaBarra.noche) if superada else ("Repetir noche %d" % PartidaBarra.noche)
		fila_botones(col, [[texto, func(): ocultar(); siguiente_noche.emit()]])

# ---------- Pausa y ayuda ----------
func mostrar_pausa() -> void:
	var col := preparar(620)
	en_pausa = true
	col.add_child(centrada(PartidaBarra.titulo("PAUSA", 50)))
	var pistas := Button.new()
	pistas.text = "Pistas en pantalla: " + ("sí" if PartidaBarra.pistas_activas else "no")
	pistas.focus_mode = Control.FOCUS_NONE
	pistas.pressed.connect(func():
		PartidaBarra.pistas_activas = not PartidaBarra.pistas_activas
		PartidaBarra.guardar()
		mostrar_pausa())
	col.add_child(pistas)
	fila_botones(col, [["Continuar", func(): ocultar(); continuar.emit()], ["Guía de la barra", mostrar_guia.bind(mostrar_pausa)]])
	if integrado:
		fila_botones(col, [["Dejar la barra y volver a la discoteca", func(): ocultar(); volver.emit()]])

func mostrar_ayuda(volver: Callable) -> void:
	var col := preparar(1000)
	en_pausa = false
	col.add_child(centrada(PartidaBarra.titulo("CÓMO SE JUEGA", 40)))
	col.add_child(texto_rico(AYUDA, 19))
	fila_botones(col, [["Volver", volver]])
