extends PanelContainer
## El recetario de la casa: todas las copas que hay en la carta esta noche.

signal cerrado

func _ready() -> void:
	position = Vector2(150, 80)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

func mostrar(noche: int) -> void:
	for h in get_children(): h.queue_free()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	add_child(col)
	var cab := HBoxContainer.new()
	cab.add_child(PartidaBarra.titulo("RECETARIO", 30))
	var hueco := Control.new()
	hueco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cab.add_child(hueco)
	var cerrar := Button.new()
	cerrar.text = "Cerrar (R)"
	cerrar.focus_mode = Control.FOCUS_NONE
	cerrar.pressed.connect(func(): cerrado.emit())
	cab.add_child(cerrar)
	col.add_child(cab)
	var rejilla := GridContainer.new()
	rejilla.columns = 3
	rejilla.add_theme_constant_override("h_separation", 26)
	rejilla.add_theme_constant_override("v_separation", 12)
	col.add_child(rejilla)
	for r in Recetas.disponibles(noche):
		var tarjeta := VBoxContainer.new()
		tarjeta.custom_minimum_size = Vector2(390, 0)
		tarjeta.add_theme_constant_override("separation", 0)
		tarjeta.add_child(PartidaBarra.etiqueta("%s   %s" % [r.nombre, Recetas.euros(r.precio)], 22, true, PartidaBarra.CIAN))
		var linea1 := ""
		var linea2 := ""
		if Recetas.es_cerveza(r):
			linea1 = "Grifo: cerveza %s" % r.cerveza.to_lower()
			linea2 = "%s  ·  dos dedos de espuma" % r.vaso
		else:
			var partes := PackedStringArray()
			for n in r.ingredientes:
				partes.append("%d%% %s" % [roundi(r.ingredientes[n] * 100), n])
			linea1 = "  ·  ".join(partes)
			linea2 = "%s  ·  %s" % [r.vaso, "con hielo" if r.hielo else "sin hielo"]
			if r.get("adorno", "") != "":
				linea2 += "  ·  " + r.adorno.to_lower()
		tarjeta.add_child(PartidaBarra.etiqueta(linea1, 18))
		tarjeta.add_child(PartidaBarra.etiqueta(linea2, 18, false, Color(1, 1, 1, 0.65)))
		rejilla.add_child(tarjeta)
	visible = true
	reset_size()
	position = Vector2(clampf(760 - size.x / 2.0, 10, 1515 - size.x), 80)   # sin tapar la comanda
