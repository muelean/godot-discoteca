extends Control
## MAPA GENERAL de la discoteca: de aquí salen todos los minijuegos.
##
## Cómo funciona una noche (21:00 → 05:00):
##  - El reloj va RÁPIDO hasta que toca el siguiente minijuego (ver ProgramaNoche).
##  - Al llegar, frena hasta la velocidad normal y salta una ALERTA en su sitio del mapa.
##  - Clic en la alerta (o ENTER) → se abre el minijuego. Mientras se juega, el reloj se para.
##  - Al terminar, se vuelve al mapa y el reloj corre otra vez hasta la siguiente alerta.
##  - A las 05:00 se cierra: resumen de la noche y a por la siguiente (son 3).
##
## Cámara: rueda del ratón = zoom, arrastrar (o WASD / flechas) = moverse, Inicio = centrar.
##
## Archivos: programa_noche.gd (horario y reglas) · alerta.gd (la chincheta)
##           animacion_mapa.gd (gente, focos, neones) · este (reloj, cámara e interfaz).

const Alerta = preload("res://mapa/alerta.gd")
const Animacion = preload("res://mapa/animacion_mapa.gd")
const PantallaCarga = preload("res://comun/pantalla_carga.gd")
const ESCENA_PENDIENTE := "res://minijuegos/pendiente/pendiente.tscn"

# Velocidad del reloj, en MINUTOS DE JUEGO POR SEGUNDO REAL.
const VEL_RAPIDA := 8.0          # entre minijuegos (8 min/s → una hora de juego en 7,5 s)
const VEL_NORMAL := 1.0 / 60.0   # con una alerta esperando: tiempo real
const ACELERON := 4.0            # manteniendo ESPACIO, el tiempo rápido va aún más rápido
const FRENADA := 2.5             # cuanto más alto, más brusco frena al llegar la alerta

const TAM_IMAGEN := Vector2(1375, 768)   # tamaño de mapa/fondo_mapa.jpg

# Cámara
const ZOOM_MIN := 1.0
const ZOOM_MAX := 2.6
const ZOOM_INICIAL := 1.3
const CENTRO_INICIAL := Vector2(720, 300)   # punto de la imagen que se ve en el centro al empezar
const VEL_TECLADO := 900.0                  # píxeles por segundo al moverse con WASD / flechas
var zoom := ZOOM_INICIAL
var zoom_obj := ZOOM_INICIAL
var camara := Vector2.ZERO        # posición del mundo en pantalla
var camara_obj := Vector2.ZERO
var arrastrando := false
const ZONA_LIBRE := Rect2(70, 190, 1450, 800)   # la parte del mapa que no tapan la barra de arriba ni la agenda

var programa := ProgramaNoche.new()
var noche := 1
var minuto := float(ProgramaNoche.INICIO)
var velocidad := 0.0
var estado := "intro"            # intro, corriendo, alerta, jugando, fin_noche, pausa
var estado_antes_pausa := ""
var proximo: Dictionary = {}     # el próximo evento (minuto, id)
var alerta_actual = null         # el evento cuya alerta está en el mapa
var historial: Array = []        # esta noche: {minuto, id, resultado}
var resumen_noches: Array = []   # una entrada por noche acabada
var minijuego: Node = null

# nodos
var vista: Control
var mundo: Control                # lo que se mueve con la cámara (fondo + animación)
var animacion
var indicador: Control            # flecha en el borde si la alerta queda fuera de la pantalla
var fondo: TextureRect
var capa_alertas: Control
var reloj: Label
var etiqueta_noche: Label
var etiqueta_velocidad: Label
var barra_noche: Control
var agenda: VBoxContainer
var aviso: PanelContainer
var aviso_texto: Label
var capa_pantallas: CanvasLayer
var capa_minijuego: CanvasLayer
var fundido: ColorRect
var carga                         # transiciones y pantalla de carga (comun/pantalla_carga.gd)
var sonidos := {}
var musica: AudioStreamPlayer       # música de ambiente del mapa (se apaga durante los minijuegos)
const VOLUMEN_MUSICA := -6.0       # dB con el deslizador al 100 %
var volumen_musica := 1.0           # 0-1, se cambia en la pausa

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE   # el ratón sobre el mapa lo coge la cámara
	theme = Estilo.tema()
	vista = Control.new()
	vista.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vista.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vista)
	fondo = TextureRect.new()
	fondo.texture = load("res://mapa/fondo_mapa.jpg")
	fondo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fondo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mundo = Control.new()
	mundo.size = Vector2(1920, 1080)
	mundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vista.add_child(mundo)
	mundo.add_child(fondo)
	animacion = Animacion.new()
	animacion.transformar = a_pantalla
	mundo.add_child(animacion.suelo)
	mundo.add_child(animacion)
	mundo.add_child(animacion.aire)
	capa_alertas = Control.new()
	capa_alertas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	capa_alertas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vista.add_child(capa_alertas)
	indicador = Control.new()
	indicador.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	indicador.mouse_filter = Control.MOUSE_FILTER_IGNORE
	indicador.draw.connect(dibujar_indicador)
	vista.add_child(indicador)
	centrar_camara(CENTRO_INICIAL, ZOOM_INICIAL, true)
	crear_barra_superior()
	crear_agenda()
	crear_aviso()
	vista.move_child(indicador, -1)
	capa_minijuego = CanvasLayer.new()
	capa_minijuego.layer = 10
	add_child(capa_minijuego)
	capa_pantallas = CanvasLayer.new()
	capa_pantallas.layer = 20
	add_child(capa_pantallas)
	fundido = ColorRect.new()
	fundido.color = Color(0, 0, 0, 0)
	fundido.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fundido.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var capa_fundido := CanvasLayer.new()
	capa_fundido.layer = 30
	capa_fundido.add_child(fundido)
	add_child(capa_fundido)
	carga = PantallaCarga.new()
	add_child(carga)
	for n in ["alerta", "noche", "clic"]:
		var p := AudioStreamPlayer.new()
		p.stream = load("res://mapa/sonidos/%s.wav" % n)
		p.volume_db = -6.0
		add_child(p)
		sonidos[n] = p
	# nueva musica Muela
	musica = AudioStreamPlayer.new()
	var pista = load("res://mapa/musica/discoteca-principal.ogg")
	pista.loop = true
	pista.loop_offset = 19.2   # al acabar vuelve al compás 9 (8 compases de intro × 2,4 s)
	musica.stream = pista
	add_child(musica)
	poner_volumen_musica(volumen_musica)
	musica.play()
	
	PartidaBarra.empezar_partida_discoteca()   # la barra (Copas) empieza de cero en cada partida
	actualizar_hud()
	mostrar_inicio_noche()

# Pasa un punto de la imagen del mapa (1375x768) a la pantalla SIN zoom (la imagen cubre la pantalla)
func a_pantalla(p: Vector2) -> Vector2:
	var escala := maxf(1920.0 / TAM_IMAGEN.x, 1080.0 / TAM_IMAGEN.y)
	var desfase := (Vector2(1920, 1080) - TAM_IMAGEN * escala) / 2.0
	return desfase + p * escala

# Igual, pero con la cámara (zoom y desplazamiento): dónde se ve ahora en la pantalla
func a_camara(p: Vector2) -> Vector2:
	return camara + a_pantalla(p) * zoom

# ====================== CÁMARA ======================

# Pone la cámara para que el punto de la imagen 'p' quede en el centro de la pantalla
func centrar_camara(p: Vector2, z: float, al_momento: bool = false) -> void:
	zoom_obj = clampf(z, ZOOM_MIN, ZOOM_MAX)
	camara_obj = limitar(Vector2(960, 560) - a_pantalla(p) * zoom_obj, zoom_obj)
	if al_momento:
		zoom = zoom_obj
		camara = camara_obj
		aplicar_camara()

# Que nunca se vea fuera de la imagen
func limitar(pos: Vector2, z: float) -> Vector2:
	return Vector2(clampf(pos.x, 1920.0 - 1920.0 * z, 0.0), clampf(pos.y, 1080.0 - 1080.0 * z, 0.0))

func hacer_zoom(factor: float, alrededor: Vector2) -> void:
	var nuevo := clampf(zoom_obj * factor, ZOOM_MIN, ZOOM_MAX)
	var punto_mundo := (alrededor - camara_obj) / zoom_obj   # lo que hay bajo el ratón no se mueve
	zoom_obj = nuevo
	camara_obj = limitar(alrededor - punto_mundo * nuevo, nuevo)

func mover_camara(delta: float) -> void:
	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): dir.x += 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): dir.x -= 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): dir.y += 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): dir.y -= 1
	if dir != Vector2.ZERO:
		camara_obj = limitar(camara_obj + dir * VEL_TECLADO * delta, zoom_obj)
	# suavizado
	var k := 1.0 - exp(-delta * 10.0)
	zoom = lerpf(zoom, zoom_obj, k)
	camara = camara.lerp(camara_obj, k)
	camara = limitar(camara, zoom)
	aplicar_camara()

func aplicar_camara() -> void:
	mundo.scale = Vector2(zoom, zoom)
	mundo.position = camara
	for a in capa_alertas.get_children():
		a.colocar(a_camara(a.punto))

# Si la alerta queda fuera de la parte libre de la pantalla, la cámara va hacia ella
func enfocar_si_hace_falta(p: Vector2) -> void:
	if not ZONA_LIBRE.has_point(a_camara(p) - Vector2(0, 90)):
		centrar_camara(p, zoom_obj)

func dibujar_indicador() -> void:
	for a in capa_alertas.get_children():
		var p: Vector2 = a_camara(a.punto) - Vector2(0, 90)
		if ZONA_LIBRE.has_point(p):
			continue
		var c := ZONA_LIBRE.get_center()
		var borde := Vector2(clampf(p.x, ZONA_LIBRE.position.x + 30, ZONA_LIBRE.end.x - 30), clampf(p.y, ZONA_LIBRE.position.y + 30, ZONA_LIBRE.end.y - 30))
		var dir := (p - c).normalized()
		var latido := 1.0 + 0.15 * sin(Time.get_ticks_msec() / 120.0)
		indicador.draw_circle(borde, 34 * latido, Color(a.color, 0.9))
		indicador.draw_circle(borde, 28 * latido, Color(0.08, 0.03, 0.12))
		indicador.draw_texture_rect(a.icono, Rect2(borde - Vector2(18, 18), Vector2(36, 36)), false, a.color)
		var punta := borde + dir * 52.0
		indicador.draw_colored_polygon(PackedVector2Array([punta, borde + dir * 36.0 + dir.orthogonal() * 12.0, borde + dir * 36.0 - dir.orthogonal() * 12.0]), a.color)

# ====================== RELOJ ======================

func _process(delta: float) -> void:
	if vista.visible:
		mover_camara(delta)
		indicador.queue_redraw()
	match estado:
		"corriendo":
			var queda: float = proximo.minuto - minuto
			var rapida := VEL_RAPIDA * (ACELERON if Input.is_key_pressed(KEY_SPACE) else 1.0)
			# frena al acercarse la alerta: la velocidad baja según lo que falta
			velocidad = clampf(queda * FRENADA, VEL_NORMAL, rapida)
			minuto += velocidad * delta
			if minuto >= proximo.minuto:
				minuto = proximo.minuto
				llega_evento()
		"alerta":
			velocidad = VEL_NORMAL
			minuto += velocidad * delta
	actualizar_hud()

func llega_evento() -> void:
	if proximo.id == "fin":
		terminar_noche()
		return
	programa.apuntar(proximo)
	alerta_actual = proximo
	estado = "alerta"
	var datos: Dictionary = ProgramaNoche.MINIJUEGOS[proximo.id]
	var a := Alerta.new()
	a.preparar(proximo.id, datos, a_camara(datos.punto))
	a.punto = datos.punto
	enfocar_si_hace_falta(datos.punto)
	a.pulsada.connect(func(_a): lanzar_minijuego())
	capa_alertas.add_child(a)
	sonidos.alerta.play()
	aviso_texto.text = "¡ALERTA!  %s  ·  %s   —   haz clic en la alerta (o ENTER)" % [datos.nombre, datos.lugar]
	aviso.add_theme_stylebox_override("panel", Estilo.caja(Color(0.08, 0.02, 0.1, 0.95), datos.color, 14, 3, 12))
	reconstruir_agenda()

func _unhandled_input(ev: InputEvent) -> void:
	# --- cámara con el ratón
	if vista.visible and estado != "jugando":
		if ev is InputEventMouseButton:
			if ev.button_index == MOUSE_BUTTON_WHEEL_UP and ev.pressed:
				hacer_zoom(1.15, ev.position)
			elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN and ev.pressed:
				hacer_zoom(1.0 / 1.15, ev.position)
			elif ev.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
				arrastrando = ev.pressed
				mouse_default_cursor_shape = Control.CURSOR_DRAG if ev.pressed else Control.CURSOR_ARROW
		elif ev is InputEventMouseMotion and arrastrando:
			camara_obj = limitar(camara_obj + ev.relative, zoom_obj)
			camara = limitar(camara + ev.relative, zoom)   # al arrastrar, sin retraso
		elif ev is InputEventMagnifyGesture:
			hacer_zoom(ev.factor, ev.position)
		elif ev is InputEventPanGesture:
			camara_obj = limitar(camara_obj - ev.delta * 20.0, zoom_obj)
	if not (ev is InputEventKey and ev.pressed and not ev.echo):
		return
	match ev.keycode:
		KEY_HOME, KEY_C:
			centrar_camara(CENTRO_INICIAL, ZOOM_INICIAL)
		KEY_PLUS, KEY_KP_ADD, KEY_EQUAL:
			hacer_zoom(1.2, Vector2(960, 560))
		KEY_MINUS, KEY_KP_SUBTRACT:
			hacer_zoom(1.0 / 1.2, Vector2(960, 560))
		KEY_ENTER, KEY_KP_ENTER:
			if estado == "alerta":
				lanzar_minijuego()
		KEY_ESCAPE, KEY_P:
			if estado in ["corriendo", "alerta"]:
				pausar()
			elif estado == "pausa":
				reanudar()
		KEY_N:
			# atajo para probar: salta directamente a la siguiente alerta
			if OS.is_debug_build() and estado == "corriendo":
				minuto = proximo.minuto

# ====================== MINIJUEGOS ======================

func lanzar_minijuego() -> void:
	if estado != "alerta" or alerta_actual == null:
		return
	estado = "jugando"
	sonidos.clic.play()
	var id: String = alerta_actual.id
	var datos: Dictionary = ProgramaNoche.MINIJUEGOS[id]
	var ruta: String = datos.escena
	var pendiente := not ResourceLoader.exists(ruta)
	if pendiente:
		ruta = ESCENA_PENDIENTE
	# transición: barras de neón que tapan el mapa y tarjeta de carga del minijuego
	fundir_musica(false)
	await carga.cubrir()
	for a in capa_alertas.get_children():
		a.queue_free()
	aviso_texto.text = ""
	carga.mostrar_minijuego(id, datos, noche, ProgramaNoche.hora(alerta_actual.minuto), programa.veces_noche.get(id, 1))
	var escena: PackedScene = await carga.cargar(ruta, 0.0, 0.3, 0.0)
	minijuego = escena.instantiate()
	# los minijuegos adaptados (comun/minijuego_adaptado.gd) traen dentro el juego original: se carga aquí también
	var interior = minijuego.get("escena")
	var interior_cargado: PackedScene = null
	if interior is String and interior != "":
		interior_cargado = await carga.cargar(interior, 0.3, 1.0)
	else:
		await carga.cargar(ruta, 0.3, 1.0)
	if pendiente:
		minijuego.id_minijuego = id
	if "dificultad" in minijuego:
		minijuego.dificultad = noche
	if "hora_inicio" in minijuego:
		minijuego.hora_inicio = int(alerta_actual.minuto)
	if "repeticion" in minijuego:
		minijuego.repeticion = programa.veces_noche.get(id, 1)
	minijuego.terminado.connect(_on_minijuego_terminado)
	capa_minijuego.add_child(minijuego)
	interior_cargado = null
	vista.visible = false
	await carga.descubrir()

func _on_minijuego_terminado(resultado: Dictionary) -> void:
	if alerta_actual == null:
		return   # ya se está volviendo
	get_tree().paused = false
	var datos: Dictionary = ProgramaNoche.MINIJUEGOS[alerta_actual.id]
	await carga.cubrir()
	carga.mostrar_vuelta(resultado, datos)
	var r := "superado" if resultado.get("superada", false) else "fallado"
	if resultado.get("abandonada", false):
		r = "abandonado"
	historial.append({"minuto": alerta_actual.minuto, "id": alerta_actual.id, "resultado": r})
	if is_instance_valid(minijuego):
		minijuego.queue_free()
	minijuego = null
	alerta_actual = null
	vista.visible = true
	proximo = programa.siguiente(minuto)
	estado = "corriendo"
	aviso_texto.text = ""
	reconstruir_agenda()
	fundir_musica(true)
	await carga.esperar(1.1)
	await carga.descubrir()

func fundir(hasta: float) -> void:
	var tw := create_tween()
	tw.tween_property(fundido, "color:a", hasta, 0.35)
	await tw.finished

# ====================== NOCHES ======================

func empezar_noche() -> void:
	minuto = float(ProgramaNoche.INICIO)
	historial.clear()
	proximo = programa.empezar(noche)
	limpiar_pantallas()
	estado = "corriendo"
	reconstruir_agenda()

func terminar_noche() -> void:
	estado = "fin_noche"
	minuto = float(ProgramaNoche.FIN)
	var superados := historial.filter(func(h): return h.resultado == "superado").size()
	resumen_noches.append({"noche": noche, "jugados": historial.size(), "superados": superados})
	sonidos.noche.play()
	mostrar_fin_noche()

func mostrar_inicio_noche() -> void:
	estado = "intro"
	minuto = float(ProgramaNoche.INICIO)
	programa.noche = noche
	reconstruir_agenda()
	var col := panel_central(Estilo.ROSA)
	col.add_child(centrado(Estilo.titulo("NOCHE %d" % noche, 72)))
	col.add_child(centrado(Estilo.etiqueta("21:00  ·  Se abren las puertas", 28, true, Estilo.CIAN)))
	var textos := {
		1: "El tiempo pasa rápido hasta que salta una alerta en el mapa. Entonces vuelve a la velocidad normal: haz clic en la alerta para jugar ese minijuego.\nA las 21:00 empieza el acceso, a las 23:00 el acceso VIP y a las 02:00 la barra. Entre medias puede saltar cualquier cosa.",
		2: "Segunda noche: las alertas llegan más seguidas y, a partir de las 23:00, cada minijuego puede salir hasta dos veces por franja.",
		3: "Última noche: alertas a toda velocidad. Desde las 23:00 ya no hay máximo: puede salir lo que sea, las veces que sea.",
	}
	var t := Estilo.etiqueta(textos.get(noche, ""), 22, false, Color(1, 1, 1, 0.9))
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size = Vector2(820, 0)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(t)
	col.add_child(centrado(Estilo.etiqueta("Rueda: zoom  ·  Arrastrar o WASD: moverte  ·  Inicio: centrar  ·  ESPACIO: aún más rápido  ·  Esc: pausa", 18, false, Color(1, 1, 1, 0.6))))
	col.add_child(centrado(boton("Abrir la discoteca", func():
		sonidos.clic.play()
		await carga.cubrir()
		empezar_noche()
		await carga.esperar(0.15)
		await carga.descubrir())))

func mostrar_fin_noche() -> void:
	var col := panel_central(Estilo.CIAN)
	col.add_child(centrado(Estilo.titulo("FIN DE LA NOCHE %d" % noche, 54, Estilo.CIAN)))
	col.add_child(centrado(Estilo.etiqueta("05:00  ·  Se cierra la discoteca", 26, true)))
	var lista := VBoxContainer.new()
	lista.add_theme_constant_override("separation", 2)
	for h in historial:
		lista.add_child(linea_historial(h, 20))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(620, mini(historial.size() * 28 + 8, 420))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(lista)
	col.add_child(centrado(scroll))
	var r: Dictionary = resumen_noches[-1]
	col.add_child(centrado(Estilo.etiqueta("Minijuegos: %d  ·  Superados: %d" % [r.jugados, r.superados], 24, true, Estilo.AMARILLO)))
	if noche < ProgramaNoche.NOCHES:
		col.add_child(centrado(boton("Empezar la noche %d" % (noche + 1), func():
			sonidos.clic.play()
			noche += 1
			limpiar_pantallas()
			mostrar_inicio_noche())))
	else:
		var total := 0
		var bien := 0
		for x in resumen_noches:
			total += x.jugados
			bien += x.superados
		col.add_child(centrado(Estilo.titulo("¡HAS SOBREVIVIDO A LAS 3 NOCHES!", 30, Estilo.ROSA)))
		col.add_child(centrado(Estilo.etiqueta("En total: %d minijuegos, %d superados" % [total, bien], 22)))
		col.add_child(centrado(boton("Volver a empezar", func():
			noche = 1
			PartidaBarra.empezar_partida_discoteca()
			resumen_noches.clear()
			limpiar_pantallas()
			mostrar_inicio_noche())))

func pausar() -> void:
	estado_antes_pausa = estado
	estado = "pausa"
	var col := panel_central(Estilo.ROSA)
	col.add_child(centrado(Estilo.titulo("PAUSA", 56)))
	col.add_child(centrado(boton("Continuar", reanudar)))
	col.add_child(deslizador("Volumen general", db_to_linear(AudioServer.get_bus_volume_db(0)), func(v: float):
		AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v, 0.0001)))
		AudioServer.set_bus_mute(0, v <= 0.001)))
	col.add_child(deslizador("Música del mapa", volumen_musica, poner_volumen_musica))
	col.add_child(centrado(boton("Reiniciar la noche", func():
		for a in capa_alertas.get_children(): a.queue_free()
		alerta_actual = null
		aviso_texto.text = ""
		empezar_noche())))

func reanudar() -> void:
	limpiar_pantallas()
	estado = estado_antes_pausa

# ====================== INTERFAZ ======================

func crear_barra_superior() -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(16, 12)
	panel.add_theme_stylebox_override("panel", Estilo.caja(Color(0.05, 0.02, 0.08, 0.88), Color(Estilo.ROSA, 0.8), 16, 2, 12))
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 22)
	panel.add_child(fila)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -4)
	etiqueta_noche = Estilo.etiqueta("NOCHE 1 / 3", 20, true, Estilo.ROSA)
	col.add_child(etiqueta_noche)
	reloj = Estilo.etiqueta("21:00", 46, true)
	col.add_child(reloj)
	etiqueta_velocidad = Estilo.etiqueta("", 17, true, Estilo.CIAN)
	col.add_child(etiqueta_velocidad)
	col.custom_minimum_size = Vector2(150, 0)
	fila.add_child(col)
	barra_noche = Control.new()
	barra_noche.custom_minimum_size = Vector2(720, 92)
	barra_noche.draw.connect(dibujar_barra_noche)
	fila.add_child(barra_noche)
	vista.add_child(panel)

func crear_agenda() -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(1556, 12)
	panel.custom_minimum_size = Vector2(352, 0)
	panel.add_theme_stylebox_override("panel", Estilo.caja(Color(0.05, 0.02, 0.08, 0.88), Color(Estilo.CIAN, 0.7), 16, 2, 14))
	agenda = VBoxContainer.new()
	agenda.add_theme_constant_override("separation", 3)
	panel.add_child(agenda)
	vista.add_child(panel)

func crear_aviso() -> void:
	aviso = PanelContainer.new()
	aviso.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aviso_texto = Estilo.etiqueta("", 24, true)
	aviso.add_child(aviso_texto)
	vista.add_child(aviso)

func actualizar_hud() -> void:
	etiqueta_noche.text = "NOCHE %d / %d" % [noche, ProgramaNoche.NOCHES]
	reloj.text = ProgramaNoche.hora(minuto)
	match estado:
		"corriendo":
			var x := roundi(velocidad * 60.0)
			etiqueta_velocidad.text = ("»» ×%d" % x) if x > 1 else "» ×1"
			etiqueta_velocidad.add_theme_color_override("font_color", Estilo.CIAN)
		"alerta":
			etiqueta_velocidad.text = "» ×1   ¡ALERTA!"
			etiqueta_velocidad.add_theme_color_override("font_color", Estilo.ROJO if fmod(Time.get_ticks_msec() / 1000.0, 0.8) < 0.5 else Color.WHITE)
		"jugando":
			etiqueta_velocidad.text = "II  minijuego"
		"pausa":
			etiqueta_velocidad.text = "II  pausa"
		_:
			etiqueta_velocidad.text = ""
	aviso.visible = aviso_texto.text != ""
	if aviso.visible:
		aviso.reset_size()
		aviso.position = Vector2(960 - aviso.size.x / 2.0, 1000 - aviso.size.y / 2.0)
	barra_noche.queue_redraw()

# Barra de progreso de la noche (0% a las 21:00, 100% a las 05:00)
func dibujar_barra_noche() -> void:
	var w := barra_noche.size.x
	var dur := float(ProgramaNoche.FIN - ProgramaNoche.INICIO)
	var f := clampf((minuto - ProgramaNoche.INICIO) / dur, 0.0, 1.0)
	if estado == "intro":
		f = 0.0
	var seg := Time.get_ticks_msec() / 1000.0
	barra_noche.draw_string(Estilo.fuente_negrita, Vector2(4, 26), "PROGRESO DE LA NOCHE", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.7))
	var texto := "%d%%" % roundi(f * 100.0)
	barra_noche.draw_string(Estilo.fuente_titulo, Vector2(w - 110, 34), texto, HORIZONTAL_ALIGNMENT_RIGHT, 106, 30, Color.WHITE)
	var pista := Rect2(4, 46, w - 8, 30)
	barra_noche.draw_style_box(Estilo.caja(Color(0.1, 0.03, 0.14), Color(1, 1, 1, 0.18), 15, 2, 0), pista)
	if f <= 0.0:
		return
	var lleno := Rect2(pista.position + Vector2(4, 4), Vector2((pista.size.x - 8) * f, pista.size.y - 8))
	# relleno: degradado cian → morado → rosa, en tiras finas recortadas con forma de cápsula
	var r := lleno.size.y / 2.0
	var tiras := 120
	for i in tiras:
		var x0 := lleno.position.x + lleno.size.x * i / tiras
		var ancho := lleno.size.x / tiras + 0.6
		var xm := x0 + ancho / 2.0
		var dx := maxf(maxf(lleno.position.x + r - xm, xm - (lleno.end.x - r)), 0.0)
		if dx >= r:
			continue
		var h := sqrt(r * r - dx * dx)
		var u := (xm - pista.position.x) / pista.size.x
		var col := Estilo.CIAN.lerp(Color(0.6, 0.35, 1.0), clampf(u * 2.0, 0, 1)).lerp(Estilo.ROSA, clampf(u * 2.0 - 1.0, 0, 1))
		# brillo que recorre la barra
		var bx := lleno.position.x + fmod(seg * 260.0, lleno.size.x + 200.0) - 100.0
		col = col.lightened(0.35 * maxf(0.0, 1.0 - absf(xm - bx) / 40.0))
		barra_noche.draw_rect(Rect2(x0, lleno.position.y + r - h, ancho, 2.0 * h), col)
		barra_noche.draw_rect(Rect2(x0, lleno.position.y + r - h + 2.0, ancho, minf(4.0, h)), Color(1, 1, 1, 0.22))
	# punta luminosa
	var punta := Vector2(lleno.end.x, lleno.position.y + lleno.size.y / 2.0)
	var pulso := 1.0 + 0.2 * sin(seg * 6.0)
	barra_noche.draw_circle(punta, 16 * pulso, Color(1, 1, 1, 0.12))
	barra_noche.draw_circle(punta, 9, Color.WHITE)
	if estado == "alerta":
		barra_noche.draw_circle(punta, 6, Estilo.ROJO if fmod(seg, 0.6) < 0.35 else Color.WHITE)

func reconstruir_agenda() -> void:
	for h in agenda.get_children():
		h.queue_free()
	agenda.add_child(Estilo.titulo("AGENDA", 28, Estilo.CIAN))
	var actual := programa.franja if estado != "intro" else -1
	if estado == "fin_noche":
		actual = 99
	for i in ProgramaNoche.FRANJAS.size():
		var f: Dictionary = ProgramaNoche.FRANJAS[i]
		var pasada := i < actual
		var color_titulo := Color.WHITE if i == actual else Color(1, 1, 1, 0.45)
		var sep := HSeparator.new()
		sep.add_theme_constant_override("separation", 8)
		agenda.add_child(sep)
		var fijo: Dictionary = ProgramaNoche.MINIJUEGOS[f.fijo]
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 8)
		fila.add_child(icono(f.fijo, 26, fijo.color if not pasada else Color(fijo.color, 0.4)))
		fila.add_child(Estilo.etiqueta("%s  %s · %s" % [ProgramaNoche.hora(f.inicio), fijo.nombre, fijo.lugar], 19, true, color_titulo))
		agenda.add_child(fila)
		var rango := Estilo.etiqueta("%s – %s  pueden saltar:" % [ProgramaNoche.hora(f.inicio), ProgramaNoche.hora(f.fin)], 16, false, Color(1, 1, 1, 0.55 if i != actual else 0.8))
		agenda.add_child(rango)
		var rejilla := GridContainer.new()
		rejilla.columns = 2
		rejilla.add_theme_constant_override("h_separation", 14)
		rejilla.add_theme_constant_override("v_separation", 0)
		for id in f.extra:
			var d: Dictionary = ProgramaNoche.MINIJUEGOS[id]
			var celda := HBoxContainer.new()
			celda.add_theme_constant_override("separation", 6)
			celda.add_child(icono(id, 18, Color(d.color, 1.0 if i == actual else 0.45)))
			celda.add_child(Estilo.etiqueta("%s %s" % [d.nombre, programa.texto_cuenta(id, i)], 16, false, Color(1, 1, 1, 0.9 if i == actual else 0.45)))
			rejilla.add_child(celda)
		agenda.add_child(rejilla)
	var sep2 := HSeparator.new()
	agenda.add_child(sep2)
	agenda.add_child(Estilo.etiqueta("05:00  Cierre", 19, true, Color(1, 1, 1, 0.9 if actual == 99 else 0.45)))
	if not historial.is_empty():
		agenda.add_child(HSeparator.new())
		agenda.add_child(Estilo.etiqueta("ESTA NOCHE", 18, true, Estilo.ROSA))
		for h in historial.slice(maxi(0, historial.size() - 7)):
			agenda.add_child(linea_historial(h, 16))

func linea_historial(h: Dictionary, tam: int) -> HBoxContainer:
	var d: Dictionary = ProgramaNoche.MINIJUEGOS[h.id]
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	fila.add_child(Estilo.etiqueta(ProgramaNoche.hora(h.minuto), tam, true, Color(1, 1, 1, 0.7)))
	fila.add_child(icono(h.id, tam + 4, d.color))
	fila.add_child(Estilo.etiqueta("%s · %s" % [d.nombre, d.lugar], tam))
	var colores := {"superado": Estilo.VERDE, "fallado": Estilo.ROJO, "abandonado": Color(1, 1, 1, 0.5)}
	fila.add_child(Estilo.etiqueta(h.resultado, tam, true, colores.get(h.resultado, Color.WHITE)))
	return fila

func icono(id: String, lado: int, color: Color) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load("res://mapa/iconos/%s.png" % id)
	t.modulate = color
	t.custom_minimum_size = Vector2(lado, lado)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

# ---------- Pantallas (inicio de noche, fin de noche, pausa) ----------

func limpiar_pantallas() -> void:
	for h in capa_pantallas.get_children():
		h.queue_free()

func panel_central(borde: Color) -> VBoxContainer:
	limpiar_pantallas()
	var raiz := Control.new()
	raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	raiz.theme = Estilo.tema()
	var oscuro := ColorRect.new()
	oscuro.color = Color(0.02, 0, 0.05, 0.7)
	oscuro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	raiz.add_child(oscuro)
	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	raiz.add_child(centro)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Estilo.caja(Estilo.FONDO, borde, 24, 3, 36))
	centro.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	panel.add_child(col)
	capa_pantallas.add_child(raiz)
	return col

# Fila «texto + deslizador» de 0 a 1 para la pausa
func deslizador(texto: String, valor: float, al_cambiar: Callable) -> HBoxContainer:
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 18)
	var l := Estilo.etiqueta(texto, 20, true)
	l.custom_minimum_size = Vector2(200, 0)
	fila.add_child(l)
	var d := HSlider.new()
	d.min_value = 0.0
	d.max_value = 1.0
	d.step = 0.05
	d.value = valor
	d.custom_minimum_size = Vector2(260, 32)
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	d.focus_mode = Control.FOCUS_NONE
	d.value_changed.connect(al_cambiar)
	fila.add_child(d)
	return centrado(fila)

func poner_volumen_musica(v: float) -> void:
	volumen_musica = v
	musica.volume_db = VOLUMEN_MUSICA + linear_to_db(maxf(v, 0.0001))

# Baja la música al ir a un minijuego y la vuelve a subir al volver al mapa
func fundir_musica(encender: bool) -> void:
	var destino := VOLUMEN_MUSICA + linear_to_db(maxf(volumen_musica, 0.0001))
	var tw := create_tween()
	if encender:
		if musica.stream_paused:
			musica.stream_paused = false   # sigue donde se quedó
		elif not musica.playing:
			musica.volume_db = -60.0
			musica.play()
		tw.tween_property(musica, "volume_db", destino, 1.0)
	else:
		tw.tween_property(musica, "volume_db", -60.0, 0.6)
		tw.tween_callback(func(): musica.stream_paused = true)

func centrado(n: Control) -> Control:
	n.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if n is Label:
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return n

func boton(texto: String, accion: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size = Vector2(320, 58)
	b.focus_mode = Control.FOCUS_NONE   # que ESPACIO no pulse botones
	b.add_theme_font_size_override("font_size", 24)
	b.pressed.connect(accion)
	return b
