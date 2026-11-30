extends PanelContainer
## Panel de la derecha: lo que pide el cliente seleccionado comparado con lo que hay en el vaso.

signal servir_pulsado
signal tirar_pulsado

var titulo: Label
var lista: VBoxContainer
var nombre: Label
var aviso: Label
var tabla: GridContainer
var precio: Label
var boton_servir: Button

func _ready() -> void:
	position = Vector2(1530, 80)
	custom_minimum_size = Vector2(370, 0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	add_child(col)
	var cab := PartidaBarra.titulo("COMANDA", 26)
	col.add_child(cab)
	titulo = PartidaBarra.etiqueta("", 19, true, Color(1, 1, 1, 0.85))
	titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titulo.custom_minimum_size = Vector2(330, 0)
	col.add_child(titulo)
	lista = VBoxContainer.new()
	lista.add_theme_constant_override("separation", 0)
	col.add_child(lista)
	col.add_child(HSeparator.new())
	nombre = PartidaBarra.etiqueta("", 28, true, PartidaBarra.CIAN)
	col.add_child(nombre)
	aviso = PartidaBarra.etiqueta("", 17, false, Color(1, 0.85, 0.4))
	aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	aviso.custom_minimum_size = Vector2(330, 0)
	col.add_child(aviso)
	tabla = GridContainer.new()
	tabla.columns = 3
	tabla.add_theme_constant_override("h_separation", 14)
	tabla.add_theme_constant_override("v_separation", 2)
	col.add_child(tabla)
	precio = PartidaBarra.etiqueta("", 18, false, Color(1, 0.88, 0.4))
	col.add_child(precio)
	var botones := HBoxContainer.new()
	botones.add_theme_constant_override("separation", 10)
	boton_servir = Button.new()
	boton_servir.text = "Servir (Enter)"
	boton_servir.focus_mode = Control.FOCUS_NONE
	boton_servir.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boton_servir.pressed.connect(func(): servir_pulsado.emit())
	botones.add_child(boton_servir)
	var tirar := Button.new()
	tirar.text = "Tirar copa"
	tirar.focus_mode = Control.FOCUS_NONE
	tirar.add_theme_font_size_override("font_size", 18)
	tirar.pressed.connect(func(): tirar_pulsado.emit())
	botones.add_child(tirar)
	col.add_child(botones)

func celda(texto: String, color: Color = Color.WHITE, negrita: bool = false) -> Label:
	var l := PartidaBarra.etiqueta(texto, 19, negrita, color)
	tabla.add_child(l)
	return l

func color_acierto(pide: float, hay: float) -> Color:
	var d := absf(pide - hay)
	if d <= 0.04: return Color(0.4, 1, 0.55)
	if d <= 0.10: return Color(1, 0.85, 0.3)
	return Color(1, 0.45, 0.45)

# cliente: el seleccionado (o null). b: la bebida que estás preparando para él.
# servido: {bebida: fracción} de lo que hay en el vaso. grifo: el panel de cerveza.
func actualizar(cliente, b: Dictionary, servido: Dictionary, hielo: bool, vaso: String, adorno: String, pizarra: bool, grifo) -> void:
	for h in lista.get_children(): h.queue_free()
	for h in tabla.get_children(): h.queue_free()
	if cliente == null or not is_instance_valid(cliente):
		titulo.text = "Haz clic en un cliente (o pulsa 1-4) para ver qué quiere."
		nombre.text = ""
		aviso.text = ""
		precio.text = ""
		boton_servir.disabled = true
		return
	var tipos := {"solo": "Cliente", "doble": "Cliente (pide para dos)", "grupo": "Grupo", "vip": "Cliente VIP"}
	titulo.text = "%s  ·  sitio %d" % [tipos.get(cliente.tipo, "Cliente"), cliente.plaza + 1]
	for x in cliente.pedido:
		var marca := ("Hecha (%d%%)" % roundi(x.calidad * 100)) if x.servida else ""
		var es_esta := is_same(x, b)
		var flecha := "▸ " if es_esta else "·  "
		var color := Color(0.6, 0.6, 0.65) if x.servida else (PartidaBarra.CIAN if es_esta else Color.WHITE)
		lista.add_child(PartidaBarra.etiqueta((flecha + x.nombre + "   " + marca).strip_edges(), 18, es_esta, color))
	if cliente.aceitunas_pedidas:
		var hechas: bool = cliente.aceitunas_dadas
		lista.add_child(PartidaBarra.etiqueta("·  Aceitunas   " + ("Dadas" if hechas else "(arrastra la bandeja hasta él)"), 17, false, Color(0.6, 0.6, 0.65) if hechas else Color(0.75, 0.9, 0.5)))
	if b.is_empty():
		nombre.text = "¡Todo servido!"
		aviso.text = ""
		precio.text = ""
		boton_servir.disabled = true
		return
	boton_servir.disabled = false
	nombre.text = b.nombre
	aviso.text = ""
	if b.variante != "":
		aviso.text = "La quiere " + Recetas.texto_variante(b.variante) + "."
	celda("", Color.WHITE, true); celda("Pide", Color(1, 1, 1, 0.6), true); celda("Tienes", Color(1, 1, 1, 0.6), true)
	if Recetas.es_cerveza(b):
		tabla_cerveza(b, grifo)
	else:
		tabla_copa(b, servido, hielo, vaso, adorno, pizarra)
	precio.text = "Precio: " + Recetas.euros(b.precio * (1.5 if cliente.tipo == "vip" else 1.0)) + "  + propina"

func ok_o_no(bien: bool) -> Color:
	return Color(0.4, 1, 0.55) if bien else Color(1, 0.45, 0.45)

func tabla_cerveza(b: Dictionary, grifo) -> void:
	var abierto: bool = grifo != null and grifo.visible
	if not abierto:
		aviso.text = (aviso.text + " " if aviso.text != "" else "") + "Se tira en el grifo: haz clic en los grifos (C)."
	var gris := Color(1, 1, 1, 0.45)
	celda("Cerveza")
	celda(b.cerveza)
	celda(grifo.cerveza if abierto else "-", ok_o_no(grifo.cerveza == b.cerveza) if abierto else gris)
	celda("Vaso")
	celda(b.vaso)
	celda(grifo.vaso if abierto else "-", ok_o_no(grifo.vaso == b.vaso) if abierto else gris)
	var liq := Recetas.objetivo_liquido(b)
	celda("Líquido")
	celda("%d%%" % roundi(liq * 100))
	celda("%d%%" % roundi(grifo.liquido * 100) if abierto else "-", color_acierto(liq, grifo.liquido) if abierto else gris)
	celda("Espuma")
	celda("%d%%" % roundi(b.espuma * 100))
	celda("%d%%" % roundi(grifo.espuma * 100) if abierto else "-", color_acierto(b.espuma, grifo.espuma) if abierto else gris)

func tabla_copa(b: Dictionary, servido: Dictionary, hielo: bool, vaso: String, adorno: String, pizarra: bool) -> void:
	var oculta: bool = b.de_la_casa and not pizarra
	if oculta:
		aviso.text = "Receta de la casa: mírala en el recetario (R)."
	elif b.de_la_casa:
		aviso.text = "Receta de la casa (la tienes en la pizarra)."
	var gris := Color(1, 1, 1, 0.5)
	var nombres: Array = [] if oculta else b.ingredientes.keys()
	for n in servido:
		if not n in nombres: nombres.append(n)
	for n in nombres:
		var pide: float = b.ingredientes.get(n, 0.0)
		var hay: float = servido.get(n, 0.0)
		var fila := HBoxContainer.new()
		var muestra := ColorRect.new()
		muestra.color = Recetas.color_de(n)
		muestra.custom_minimum_size = Vector2(14, 14)
		muestra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fila.add_child(muestra)
		fila.add_child(PartidaBarra.etiqueta(n, 19))
		tabla.add_child(fila)
		celda("?" if oculta else "%d%%" % roundi(pide * 100))
		celda("%d%%" % roundi(hay * 100), gris if oculta else color_acierto(pide, hay))
	celda("Vaso")
	celda("?" if oculta else b.vaso)
	celda(vaso, gris if oculta else ok_o_no(vaso == b.vaso))
	celda("Hielo")
	celda("?" if oculta else ("Sí" if b.hielo else "No"))
	celda("Sí" if hielo else "No", gris if oculta else ok_o_no(hielo == b.hielo))
	if b.adorno != "" or adorno != "":
		celda("Rodaja")
		celda("?" if oculta else corto(b.adorno))
		celda(corto(adorno), gris if oculta else ok_o_no(adorno == b.adorno))

static func corto(adorno: String) -> String:
	return "No" if adorno == "" else adorno.replace("Rodaja de ", "").capitalize()
