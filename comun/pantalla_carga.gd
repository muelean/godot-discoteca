extends CanvasLayer
## TRANSICIONES y PANTALLA DE CARGA entre el mapa y los minijuegos.
##
##   await carga.cubrir()                    # barras de neón que barren la pantalla hasta taparla
##   carga.mostrar_minijuego(id, datos, ...) # tarjeta: icono, nombre, lugar, consejo y barra de carga
##   var escena = await carga.cargar(ruta)   # carga en segundo plano moviendo la barra
##   await carga.descubrir()                 # las barras siguen su camino y destapan la pantalla
##
## La vuelta al mapa usa lo mismo con mostrar_vuelta(resultado).
## Lo fácil de tocar: COLORES_BARRAS, DURACION_*, TIEMPO_MINIMO.

const COLORES_BARRAS := [Color(1.0, 0.25, 0.75), Color(0.6, 0.35, 1.0), Color(0.3, 0.95, 1.0), Color(0.05, 0.02, 0.08)]
const INCLINACION := 380.0       # cuánto se tuercen las barras (px)
const RETRASO := 0.1             # cada barra sale un poco después que la anterior (fracción de la animación)
const DURACION_CUBRIR := 0.75    # segundos
const DURACION_DESCUBRIR := 0.75
const TIEMPO_MINIMO := 1.6       # la tarjeta de carga se ve al menos esto, para que dé tiempo a leerla

var avance := 0.0:              # 0 = destapado · 1 = tapado · 2 = destapado otra vez (las barras se han ido)
	set(v):
		avance = v
		cortina.queue_redraw()
var cortina: Control
var tarjeta: Control
var icono: TextureRect
var titulo: Label
var subtitulo: Label
var consejo: Label
var barra: Control
var disco: Control
var progreso := 0.0               # lo que de verdad se ha cargado (0-1)
var progreso_vis := 0.0           # lo que enseña la barra (va detrás, suave)
var color_tarjeta := Estilo.ROSA
var t := 0.0

func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	cortina = Control.new()
	cortina.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cortina.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cortina.draw.connect(dibujar_cortina)
	add_child(cortina)
	crear_tarjeta()
	visible = false

# ====================== CORTINA DE BARRAS ======================

func cubrir() -> void:
	visible = true
	cortina.mouse_filter = Control.MOUSE_FILTER_STOP   # mientras tapa, no se puede pulsar nada debajo
	avance = 0.0
	var tw := create_tween()
	tw.tween_property(self, "avance", 1.0, DURACION_CUBRIR)
	await tw.finished

func descubrir() -> void:
	await ocultar_tarjeta()
	var tw := create_tween()
	tw.tween_property(self, "avance", 2.0, DURACION_DESCUBRIR)
	await tw.finished
	visible = false
	cortina.mouse_filter = Control.MOUSE_FILTER_IGNORE

func dibujar_cortina() -> void:
	var w := cortina.size.x
	var h := cortina.size.y
	var n := COLORES_BARRAS.size()
	var dur := 1.0 - RETRASO * (n - 1)
	for i in n:
		# al tapar entran de la primera a la última (la oscura, la última, tapa del todo);
		# al destapar se va primero la oscura y las de color barren detrás
		var entra := ease(clampf((avance - i * RETRASO) / dur, 0.0, 1.0), 0.35)
		var sale := ease(clampf((avance - 1.0 - (n - 1 - i) * RETRASO) / dur, 0.0, 1.0), 2.4)
		var frente := lerpf(-INCLINACION, w, entra)
		var cola := lerpf(-INCLINACION, w, sale)
		if frente - cola <= 0.5:
			continue
		var pts := PackedVector2Array([
			Vector2(cola + INCLINACION, 0), Vector2(frente + INCLINACION, 0),
			Vector2(frente, h), Vector2(cola, h)])
		cortina.draw_colored_polygon(pts, COLORES_BARRAS[i])
		# filo de neón en el borde de delante
		if entra < 1.0:
			cortina.draw_line(Vector2(frente + INCLINACION, 0), Vector2(frente, h), Color(1, 1, 1, 0.85), 4.0, true)
			cortina.draw_line(Vector2(frente + INCLINACION + 6, 0), Vector2(frente + 6, h), Color(COLORES_BARRAS[i].lightened(0.5), 0.5), 10.0, true)
		if sale > 0.0 and sale < 1.0:
			cortina.draw_line(Vector2(cola + INCLINACION, 0), Vector2(cola, h), Color(1, 1, 1, 0.7), 3.0, true)

# ====================== TARJETA DE CARGA ======================

func crear_tarjeta() -> void:
	tarjeta = Control.new()
	tarjeta.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tarjeta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tarjeta.theme = Estilo.tema()
	tarjeta.modulate.a = 0.0
	tarjeta.visible = false
	add_child(tarjeta)
	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tarjeta.add_child(centro)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	centro.add_child(col)
	icono = TextureRect.new()
	icono.custom_minimum_size = Vector2(150, 150)
	icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icono.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(icono)
	titulo = Estilo.titulo("", 76)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(titulo)
	subtitulo = Estilo.etiqueta("", 28, true, Estilo.CIAN)
	subtitulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(subtitulo)
	consejo = Estilo.etiqueta("", 24, false, Color(1, 1, 1, 0.9))
	consejo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	consejo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	consejo.custom_minimum_size = Vector2(1000, 0)
	col.add_child(consejo)
	var hueco := Control.new()
	hueco.custom_minimum_size = Vector2(0, 26)
	col.add_child(hueco)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 26)
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(fila)
	disco = Control.new()
	disco.custom_minimum_size = Vector2(72, 72)
	disco.draw.connect(dibujar_disco)
	fila.add_child(disco)
	barra = Control.new()
	barra.custom_minimum_size = Vector2(760, 72)
	barra.draw.connect(dibujar_barra)
	fila.add_child(barra)

func mostrar_minijuego(id: String, datos: Dictionary, noche: int, hora: String, vez: int) -> void:
	color_tarjeta = datos.get("color", Estilo.ROSA)
	icono.texture = load("res://mapa/iconos/%s.png" % id)
	icono.modulate = color_tarjeta
	icono.visible = true
	titulo.text = String(datos.get("nombre", "")).to_upper()
	titulo.add_theme_color_override("font_color", color_tarjeta)
	var veces := "" if vez <= 1 else "  ·  %dª vez" % vez
	subtitulo.text = "%s  ·  Noche %d  ·  %s%s" % [datos.get("lugar", ""), noche, hora, veces]
	consejo.text = datos.get("consejo", "")
	progreso = 0.0
	progreso_vis = 0.0
	barra.visible = true
	disco.visible = true
	await ensenar_tarjeta()

func mostrar_vuelta(resultado: Dictionary, datos: Dictionary) -> void:
	var ok: bool = resultado.get("superada", false)
	var abandonado: bool = resultado.get("abandonada", false)
	color_tarjeta = Estilo.VERDE if ok else (Color(1, 1, 1, 0.7) if abandonado else Estilo.ROJO)
	icono.visible = false
	titulo.text = "¡SUPERADO!" if ok else ("ABANDONADO" if abandonado else "FALLADO")
	titulo.add_theme_color_override("font_color", color_tarjeta)
	subtitulo.text = "%s  ·  %s" % [datos.get("nombre", ""), datos.get("lugar", "")]
	consejo.text = "Volviendo a la discoteca..."
	barra.visible = false
	disco.visible = true
	await ensenar_tarjeta()

func ensenar_tarjeta() -> void:
	tarjeta.visible = true
	tarjeta.scale = Vector2(0.96, 0.96)
	tarjeta.pivot_offset = Vector2(960, 540)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(tarjeta, "modulate:a", 1.0, 0.25)
	tw.tween_property(tarjeta, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished

func ocultar_tarjeta() -> void:
	if not tarjeta.visible:
		return
	var tw := create_tween()
	tw.tween_property(tarjeta, "modulate:a", 0.0, 0.2)
	await tw.finished
	tarjeta.visible = false

# Carga una escena en segundo plano moviendo la barra entre 'desde' y 'hasta' (0-1).
# Con 'minimo' > 0 espera al menos esos segundos (contando desde que empieza esta carga).
func cargar(ruta: String, desde: float = 0.0, hasta: float = 1.0, minimo: float = TIEMPO_MINIMO) -> PackedScene:
	var inicio := Time.get_ticks_msec()
	var recurso: Resource = null
	if ResourceLoader.has_cached(ruta):
		recurso = load(ruta)
	elif ResourceLoader.load_threaded_request(ruta, "", true) == OK:
		var p := []
		while true:
			var st := ResourceLoader.load_threaded_get_status(ruta, p)
			if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				progreso = lerpf(desde, hasta, float(p[0]) if p.size() > 0 else 0.0)
				await get_tree().process_frame
				continue
			if st == ResourceLoader.THREAD_LOAD_LOADED:
				recurso = ResourceLoader.load_threaded_get(ruta)
			break
	if recurso == null:
		recurso = load(ruta)      # por si la carga en segundo plano no ha ido bien
	progreso = hasta
	# que la barra llegue y se vea la tarjeta un mínimo de tiempo
	while (Time.get_ticks_msec() - inicio) / 1000.0 < minimo or progreso_vis < progreso - 0.01:
		await get_tree().process_frame
	return recurso as PackedScene

func esperar(segundos: float) -> void:
	await get_tree().create_timer(segundos, true).timeout

func _process(delta: float) -> void:
	if not visible:
		return
	t += delta
	# la barra va un poco por detrás de la carga real, pero nunca se para del todo
	progreso_vis = move_toward(progreso_vis, progreso, delta * 1.4)
	progreso_vis = lerpf(progreso_vis, progreso, 1.0 - exp(-delta * 6.0))
	if tarjeta.visible:
		barra.queue_redraw()
		disco.queue_redraw()

func dibujar_barra() -> void:
	var w := barra.size.x
	var f := clampf(progreso_vis, 0.0, 1.0)
	barra.draw_string(Estilo.fuente_negrita, Vector2(4, 22), "CARGANDO" + ".".repeat(int(t * 3.0) % 4), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.75))
	barra.draw_string(Estilo.fuente_titulo, Vector2(w - 120, 28), "%d%%" % roundi(f * 100.0), HORIZONTAL_ALIGNMENT_RIGHT, 116, 26, Color.WHITE)
	var pista := Rect2(2, 38, w - 4, 30)
	barra.draw_style_box(Estilo.caja(Color(0.1, 0.03, 0.14), Color(1, 1, 1, 0.2), 15, 2, 0), pista)
	if f <= 0.0:
		return
	var lleno := Rect2(pista.position + Vector2(4, 4), Vector2((pista.size.x - 8) * f, pista.size.y - 8))
	barra.draw_style_box(Estilo.caja(color_tarjeta, Color(1, 1, 1, 0.0), 11, 0, 0), lleno)
	# rayas que se mueven dentro del relleno
	var paso := 28.0
	var x := lleno.position.x - paso + fmod(t * 90.0, paso)
	while x < lleno.end.x:
		var x0 := maxf(x, lleno.position.x)
		var x1 := minf(x + paso * 0.45, lleno.end.x)
		if x1 > x0:
			barra.draw_rect(Rect2(x0, lleno.position.y + 2, x1 - x0, lleno.size.y - 4), Color(1, 1, 1, 0.16))
		x += paso
	var punta := Vector2(lleno.end.x, lleno.get_center().y)
	barra.draw_circle(punta, 14 + 3 * sin(t * 8.0), Color(1, 1, 1, 0.15))
	barra.draw_circle(punta, 7, Color.WHITE)

# Un vinilo girando, que es una discoteca
func dibujar_disco() -> void:
	var c := disco.size / 2.0
	var r := minf(c.x, c.y) - 2
	disco.draw_circle(c, r, Color(0.04, 0.02, 0.06))
	for i in 4:
		disco.draw_arc(c, r * (0.55 + i * 0.12), 0, TAU, 40, Color(1, 1, 1, 0.08), 1.5, true)
	var ang := t * 5.0
	disco.draw_arc(c, r * 0.8, ang, ang + 0.9, 12, Color(1, 1, 1, 0.35), 3.0, true)
	disco.draw_arc(c, r * 0.8, ang + PI, ang + PI + 0.9, 12, Color(1, 1, 1, 0.35), 3.0, true)
	disco.draw_circle(c, r * 0.34, color_tarjeta)
	disco.draw_circle(c, r * 0.07, Color(0.04, 0.02, 0.06))
	disco.draw_arc(c, r, 0, TAU, 48, Color(color_tarjeta, 0.9), 2.5, true)
