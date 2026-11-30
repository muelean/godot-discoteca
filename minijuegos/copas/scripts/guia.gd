extends Control
## Guía de la barra: la imagen con todo señalado (assets/ui/guia.png) y, encima, zonas que
## al pasar el ratón explican para qué sirve cada cosa y en qué bebidas se usa.
## Tiene tres pestañas: el mapa de la barra, cómo se juega y cerveza / extras.
## Se abre con G o con el botón "Guía" (y desde la pausa y la presentación de la noche).

signal cerrada

const AYUDA := """[b]Objetivo:[/b] cada noche tienes que ganar un mínimo de dinero antes de que cierre la barra (05:00).

[b]1. Atiende:[/b] haz clic en un cliente (o pulsa 1-4). Lo que quiere sale en la [b]COMANDA[/b], a la derecha.
[b]2. Elige el vaso[/b] con las flechas que hay junto a él (o A / D), o haz clic en los vasos de la barra.
[b]3. Echa las bebidas:[/b] arrastra una botella o una lata al vaso y [b]mantén ESPACIO[/b]; suéltalo para parar. Las rayitas del vaso marcan cada 10%. Si te pasas, se derrama.
[b]4. Hielo y rodaja:[/b] arrastra la cubeta de hielo y la rodaja (limón o naranja) al vaso.
[b]5. Sirve[/b] con ENTER o el botón Servir. Si la lías, «Tirar copa» (Retroceso) vacía el vaso, pero pierdes lo que había.

[b]Dinero:[/b] cada bebida se cobra según lo bien hecha que esté. Rápido y bien = propina. Varias perfectas seguidas = [b]racha[/b] (más propina).
[b]Reputación:[/b] si la gente se va enfadada o le pones algo malo, pierdes estrellas: vendrá menos gente y dejará menos propina. Con 0 estrellas, te echan.
[b]Clientes:[/b] gente sola, gente que pide para dos, grupos y VIPs (pagan más pero esperan menos). Algunos piden «la receta de la casa»: búscala en el [b]recetario (R)[/b].
[b]Tienda:[/b] entre noches, gasta lo ganado en mejoras.

[b]Controles:[/b] Espacio echar · Enter servir · Retroceso tirar · A/D vaso · 1-4 cliente · C grifo · W/S inclinar la caña · R recetario · G guía · Esc pausa · M música"""

const EXTRAS := """[b]CERVEZA DE GRIFO[/b]
Haz clic en los grifos (o pulsa [b]C[/b]) y se abre el panel del grifo. Allí eliges la [b]cerveza[/b] (rubia, tostada o negra) y el [b]vaso[/b] (caña o jarra).
· [b]Mantén ESPACIO[/b] para abrir el grifo. El vaso empieza [b]inclinado[/b]: así cae casi todo cerveza.
· Cuanto más [b]recto[/b] pongas el vaso ([b]W / ↑[/b], o la barra de inclinación), más [b]espuma[/b] sale.
· Lo bien tirado: cerveza hasta la [b]raya verde[/b] y espuma hasta la [b]raya blanca[/b] (dos dedos). La espuma baja sola si esperas.
· Si te pasas, se sale por el borde y pierdes cerveza. Un vaso inclinado se sale antes.
· Algunos la quieren «con poca espuma» o «con mucha espuma»: las rayas se mueven solas.

[b]CHUPITOS[/b]
Haz clic en los [b]vasos de chupito[/b] para cogerlos. Un chupito es un solo licor hasta arriba (100%). Los grupos a veces piden una ronda.

[b]RODAJAS[/b]
La rodaja de limón (bandeja o tabla) y la de naranja (bandeja) se arrastran al vaso. Si la copa la lleva y no se la pones, se nota.

[b]ACEITUNAS[/b]
No van en el vaso: arrastra la bandeja [b]hasta el cliente[/b]. Si las ha pedido, te las paga. Si no, es un detalle de la casa: cuestan un poco, pero el cliente se calma y espera más. ¡Úsalas cuando alguien se está impacientando!

[b]VINO[/b]
Calimotxo (vino con refresco de cola) y tinto de verano (vino con refresco de limón)."""

# Zonas de la imagen (en coordenadas de pantalla 1920x1080: la imagen ocupa toda la pantalla).
# Si cambiáis la imagen de la guía, solo hay que retocar estos rectángulos.
# [título, [rectángulos], ingredientes para "se usa en", texto]
const ZONAS: Array = [
	["Grifo de cerveza", [Rect2(785, 270, 280, 165), Rect2(752, 505, 356, 70)], ["Rubia", "Tostada", "Negra"],
		"Haz clic en los grifos (o pulsa C) para abrir el panel de cerveza. Mantén ESPACIO con el vaso inclinado y enderézalo al final para hacer la espuma."],
	["Vino", [Rect2(1745, 440, 175, 265)], ["Vino"], "Arrástralo al vaso como cualquier botella y mantén ESPACIO."],
	["Vasos normales", [Rect2(0, 552, 205, 196)], [], "Haz clic para cambiar de vaso: Tubo, Cubata, Margarita y Cachi (también con las flechas junto al vaso o A / D). Cambiar de vaso tira lo que hubiera dentro."],
	["Hielos", [Rect2(505, 655, 400, 105)], ["*hielo"], "Arrastra la cubeta al vaso para echar hielo."],
	["Aceitunas", [Rect2(925, 595, 90, 85)], [], "Arrastra la bandeja hasta un cliente (no al vaso). Si las ha pedido, te las paga; si no, es un detalle de la casa y esperará más."],
	["Rodaja de naranja", [Rect2(1020, 595, 90, 85)], ["Rodaja de naranja"], "Arrástrala al vaso para adornar la copa."],
	["Rodaja de limón", [Rect2(1115, 595, 90, 85), Rect2(940, 688, 310, 82)], ["Rodaja de limón"], "Arrástrala al vaso (desde la bandeja o desde la tabla)."],
	["Vasos de chupito", [Rect2(1212, 578, 120, 124)], ["*chupito"], "Haz clic para coger un vaso de chupito: un solo licor, hasta arriba."],
	["Agua", [Rect2(178, 818, 237, 90)], ["Agua"], "Nevera de arriba. Arrástrala al vaso y mantén ESPACIO."],
	["Energética", [Rect2(178, 912, 237, 88)], ["Energética"], "Nevera de abajo. Arrástrala al vaso y mantén ESPACIO."],
	["Ron", [Rect2(457, 726, 71, 189)], ["Ron"], "Coge la botella del cajón, suéltala en el vaso y mantén ESPACIO."],
	["Vodka", [Rect2(533, 715, 64, 190)], ["Vodka"], "Coge la botella del cajón, suéltala en el vaso y mantén ESPACIO."],
	["Ginebra", [Rect2(600, 741, 72, 165)], ["Ginebra"], "Coge la botella del cajón, suéltala en el vaso y mantén ESPACIO."],
	["Whisky", [Rect2(677, 737, 68, 168)], ["Whisky"], "Coge la botella del cajón, suéltala en el vaso y mantén ESPACIO."],
	["Licor 67", [Rect2(746, 712, 76, 193)], ["Licor 67"], "Coge la botella del cajón, suéltala en el vaso y mantén ESPACIO."],
	["Jägermeister", [Rect2(825, 748, 80, 157)], ["Jägermeister"], "Coge la botella del cajón, suéltala en el vaso y mantén ESPACIO."],
	["Refresco de naranja", [Rect2(1448, 805, 210, 92)], ["Refresco de naranja"], "Nevera de arriba. Arrástrala al vaso y mantén ESPACIO."],
	["Refresco de cola", [Rect2(1448, 905, 210, 88)], ["Refresco de cola"], "Nevera de abajo. Arrástrala al vaso y mantén ESPACIO."],
	["Sprite", [Rect2(1705, 805, 202, 92)], ["Sprite"], "Nevera de arriba. Arrástrala al vaso y mantén ESPACIO."],
	["Refresco de limón", [Rect2(1705, 905, 202, 88)], ["Refresco de limón"], "Nevera de abajo. Arrástrala al vaso y mantén ESPACIO."],
]

var noche := 99          # para marcar qué bebidas aún no están en la carta
var pestanas := {}
var contenido: Control
var info: PanelContainer
var info_titulo: Label
var info_texto: Label

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var imagen := TextureRect.new()
	imagen.texture = load("res://minijuegos/copas/assets/ui/guia.png")
	imagen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	imagen.stretch_mode = TextureRect.STRETCH_SCALE
	imagen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	imagen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(imagen)
	contenido = Control.new()
	contenido.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	contenido.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(contenido)
	# Pestañas arriba
	var barra := PanelContainer.new()
	barra.add_theme_stylebox_override("panel", PartidaBarra.caja(Color(0.05, 0.02, 0.08, 0.92), Color(PartidaBarra.ROSA, 0.85), 16, 2, 8))
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 10)
	barra.add_child(fila)
	var titulo := PartidaBarra.titulo("GUÍA", 26)
	titulo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fila.add_child(titulo)
	for p in [["mapa", "Mapa de la barra"], ["juego", "Cómo se juega"], ["extras", "Cerveza y extras"]]:
		var b := Button.new()
		b.text = p[1]
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 19)
		b.pressed.connect(mostrar.bind(p[0]))
		pestanas[p[0]] = b
		fila.add_child(b)
	var cerrar := Button.new()
	cerrar.text = "Cerrar (G)"
	cerrar.focus_mode = Control.FOCUS_NONE
	cerrar.add_theme_font_size_override("font_size", 19)
	cerrar.pressed.connect(func(): cerrada.emit())
	fila.add_child(cerrar)
	add_child(barra)
	barra.reset_size()
	barra.position = Vector2(960 - barra.size.x / 2.0, 8)
	mostrar("mapa")

func _unhandled_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("barra_guia") or ev.is_action_pressed("barra_pausa"):
		get_viewport().set_input_as_handled()
		cerrada.emit()

func mostrar(cual: String) -> void:
	for k in pestanas:
		pestanas[k].button_pressed = k == cual
	for h in contenido.get_children():
		h.queue_free()
	info = null
	match cual:
		"mapa": crear_mapa()
		"juego": crear_texto(AYUDA, 20)
		"extras": crear_texto(EXTRAS, 20)

# ---------- Pestaña "Mapa de la barra" ----------

func crear_mapa() -> void:
	for i in ZONAS.size():
		for r in ZONAS[i][1]:
			var z := Control.new()
			z.position = r.position
			z.size = r.size
			z.mouse_filter = Control.MOUSE_FILTER_STOP
			var marco := Panel.new()
			marco.add_theme_stylebox_override("panel", PartidaBarra.caja(Color(PartidaBarra.CIAN, 0.14), PartidaBarra.CIAN, 10, 3, 0))
			marco.set_anchors_preset(Control.PRESET_FULL_RECT)
			marco.mouse_filter = Control.MOUSE_FILTER_IGNORE
			marco.visible = false
			z.add_child(marco)
			z.mouse_entered.connect(func(): marco.visible = true; mostrar_info(i, r))
			z.mouse_exited.connect(func(): marco.visible = false; ocultar_info())
			contenido.add_child(z)
	var aviso := PanelContainer.new()
	aviso.add_theme_stylebox_override("panel", PartidaBarra.caja(Color(0.05, 0.02, 0.08, 0.88), Color(PartidaBarra.CIAN, 0.7), 20, 2, 10))
	aviso.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aviso.add_child(PartidaBarra.etiqueta("Pasa el ratón por encima de cada cosa para ver para qué sirve y en qué bebidas se usa.", 20, true))
	contenido.add_child(aviso)
	aviso.reset_size()
	aviso.position = Vector2(960 - aviso.size.x / 2.0, 82)
	info = PanelContainer.new()
	info.add_theme_stylebox_override("panel", PartidaBarra.caja(Color(0.06, 0.02, 0.1, 0.96), Color(PartidaBarra.ROSA, 0.95), 14, 3, 14))
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.visible = false
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	info.add_child(col)
	info_titulo = PartidaBarra.etiqueta("", 26, true, PartidaBarra.CIAN)
	col.add_child(info_titulo)
	info_texto = PartidaBarra.etiqueta("", 19)
	info_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_texto.custom_minimum_size = Vector2(440, 0)
	col.add_child(info_texto)
	contenido.add_child(info)

func usos(claves: Array) -> Array:
	var v: Array = []
	for clave in claves:
		var lista: Array = []
		if clave == "*hielo":
			lista = Recetas.LISTA.filter(func(r): return r.get("hielo", false))
		elif clave == "*chupito":
			lista = Recetas.LISTA.filter(func(r): return r.get("vaso") == "Chupito")
		else:
			lista = Recetas.LISTA.filter(func(r): return r.get("ingredientes", {}).has(clave) or r.get("adorno", "") == clave or r.get("cerveza", "") == clave)
		for r in lista:
			var n: String = r.nombre if r.noche <= noche else "%s (noche %d)" % [r.nombre, r.noche]
			if not n in v:
				v.append(n)
	return v

func mostrar_info(i: int, r: Rect2) -> void:
	if info == null:
		return
	var z: Array = ZONAS[i]
	info_titulo.text = z[0]
	var t: String = z[3]
	var u := usos(z[2])
	if not u.is_empty():
		t += "\n\nSe usa en: " + ", ".join(PackedStringArray(u)) + "."
	info_texto.text = t
	info.visible = true
	info.reset_size()
	var pos := Vector2(r.get_center().x - info.size.x / 2.0, r.position.y - info.size.y - 12)
	if pos.y < 140:
		pos.y = r.end.y + 12
	pos.x = clampf(pos.x, 10, 1910 - info.size.x)
	pos.y = clampf(pos.y, 10, 1070 - info.size.y)
	info.position = pos

func ocultar_info() -> void:
	if info != null:
		info.visible = false

# ---------- Pestañas de texto ----------

func crear_texto(bbcode: String, tam: int) -> void:
	var oscuro := ColorRect.new()
	oscuro.color = Color(0.02, 0, 0.05, 0.8)
	oscuro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	oscuro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	contenido.add_child(oscuro)
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.custom_minimum_size = Vector2(1180, 0)
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.text = bbcode
	r.add_theme_font_size_override("normal_font_size", tam)
	r.add_theme_font_size_override("bold_font_size", tam)
	r.add_theme_font_override("bold_font", PartidaBarra.fuente_negrita)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.custom_minimum_size = Vector2(1150, 0)
	panel.add_child(r)
	contenido.add_child(panel)
	panel.position = Vector2(960 - 1180 / 2.0, 92)
	panel.set_deferred("size", Vector2(1180, 0))   # que se ajuste al texto ya colocado
