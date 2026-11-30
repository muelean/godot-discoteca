extends Node2D
## TIRO TASER - minijuego de feria para la discoteca (Godot 4.2+)
##
## Las chicas (cartones) asoman por la barra. Casi siempre aparece un viejo
## borracho a molestarlas: zúmbale con el taser (clic) antes de que se acabe
## su barra de tiempo. Si zumbas a una chica pierdes puntos y la racha.
##
## Para integrarlo en el juego grande: instancia main.tscn, escucha la señal
## `minijuego_terminado` y quítalo del árbol. Con `standalone = false` no
## cierra la aplicación al salir.

signal minijuego_terminado(pts: int, vidas_restantes: int)

@export var standalone: bool = true

## --- Integración con el mapa de la discoteca ---
var salida_esc := false        # true si se ha salido con Esc (el mapa lo cuenta como abandonado)
var duracion := TIEMPO_PARTIDA  # el mapa la elige según la noche
var dificultad_inicial := 0.0   # 0-1: desde qué punto de la curva de dificultad se empieza

enum Fase { TITULO, JUGANDO, FIN }
enum Estado { VACIO, CHICA, ACOSADOR, ZUMBADO, ASUSTADA, SALIENDO }

const ANCHO := 1280.0
const ALTO := 720.0
const ESCALA := 4.0                       # los sprites son pixel art a 1/4
const SLOT_X := [176.0, 483.0, 790.0, 1097.0]
const SUELO_Y := 562.0                    # borde superior del mostrador
const OCULTO := 300.0                     # desplazamiento Y para esconder un cartón
const CHICA_DX := -58.0
const ACOS_DX := 58.0
const BARRA_ANCHO := 96.0
const TIEMPO_PARTIDA := 60.0
const VIDAS_MAX := 3
const RECARGA_TASER := 0.42
const PUNTOS_ACOSADOR := 100
const PENALIZACION_CHICA := 200
const BPM := 124.0


## Un hueco de la barra: una chica y, a veces, un acosador.
class Slot:
	var idx: int = 0
	var estado: int = 0
	var timer: float = 0.0
	var tendra_acosador: bool = false
	var acos_restante: float = 0.0
	var acos_total: float = 1.0
	var acos_arriba: bool = false
	var variante_chica: int = 0
	var variante_acos: int = 0
	var fase: float = 0.0
	var root: Node2D
	var chica: Sprite2D
	var acos: Sprite2D
	var barra_fondo: ColorRect
	var barra: ColorRect
	var tw_chica: Tween
	var tw_acos: Tween


var fase: int = Fase.TITULO
var slots: Array = []
var bombillas: Array = []
var corazones: Array = []
var tex: Dictionary = {}
var sonidos: Dictionary = {}

var puntos: int = 0
var vidas: int = VIDAS_MAX
var combo: int = 0
var mejor: int = 0
var tiempo: float = 60.0
var spawn_timer: float = 0.0
var recarga: float = 0.0
var sacudida: float = 0.0
var t_global: float = 0.0
var fin_bloqueo: float = 0.0
var ultimo_tick: int = -1
var pos_base: Vector2 = Vector2.ZERO

var luz: ColorRect
var fx: Node2D
var taser: Sprite2D
var cursor: Sprite2D
var musica: AudioStreamPlayer
var capa_hud: CanvasLayer
var lbl_puntos: Label
var lbl_tiempo: Label
var lbl_combo: Label
var overlay: Control
var ov_titulo: Label
var ov_texto: Label


# ------------------------------------------------------------------ arranque
func _ready() -> void:
	randomize()
	pos_base = position
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_cargar_recursos()
	_crear_escena()
	_crear_hud()
	_crear_audio()
	_reset_slots()
	_mostrar_titulo()


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _cargar_recursos() -> void:
	var nombres: Array = ["bg", "counter", "taser", "crosshair", "heart", "spark", "bulb"]
	for v in range(4):
		nombres.append("girl_%d" % v)
		nombres.append("girl_%d_scared" % v)
	for v in range(2):
		nombres.append("creep_%d" % v)
		nombres.append("creep_%d_zap" % v)
	for n in nombres:
		tex[n] = load("res://minijuegos/taser/juego/assets/%s.png" % n) as Texture2D
	for n in ["zap", "ding", "pop", "bad", "scare", "over", "start", "tick"]:
		sonidos[n] = load("res://minijuegos/taser/juego/assets/audio/%s.wav" % n)


func _crear_escena() -> void:
	var fondo := Sprite2D.new()
	fondo.texture = tex["bg"]
	fondo.centered = false
	fondo.scale = Vector2(ESCALA, ESCALA)
	add_child(fondo)

	var mat_add := CanvasItemMaterial.new()
	mat_add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	# bombillas del toldo (parpadean)
	for i in range(20):
		var b := Sprite2D.new()
		b.texture = tex["bulb"]
		b.position = Vector2(i * 64.0 + 32.0, 92.0)
		b.scale = Vector2(3.0, 3.0)
		b.material = mat_add
		add_child(b)
		bombillas.append(b)

	# huecos de la barra
	for i in range(SLOT_X.size()):
		var s := Slot.new()
		s.idx = i
		s.root = Node2D.new()
		s.root.position = Vector2(SLOT_X[i], SUELO_Y)
		add_child(s.root)
		s.chica = _crear_carton(s.root)
		s.acos = _crear_carton(s.root)
		s.barra_fondo = ColorRect.new()
		s.barra_fondo.color = Color(0.08, 0.0, 0.15, 0.9)
		s.barra_fondo.position = Vector2(ACOS_DX - BARRA_ANCHO / 2.0 - 4.0, -292.0)
		s.barra_fondo.size = Vector2(BARRA_ANCHO + 8.0, 16.0)
		s.barra_fondo.visible = false
		s.root.add_child(s.barra_fondo)
		s.barra = ColorRect.new()
		s.barra.position = Vector2(ACOS_DX - BARRA_ANCHO / 2.0, -288.0)
		s.barra.size = Vector2(BARRA_ANCHO, 8.0)
		s.barra.visible = false
		s.root.add_child(s.barra)
		slots.append(s)

	# mostrador (tapa los cartones que están "abajo")
	var mostrador := Sprite2D.new()
	mostrador.texture = tex["counter"]
	mostrador.centered = false
	mostrador.scale = Vector2(ESCALA, ESCALA)
	mostrador.position = Vector2(0.0, 560.0)
	add_child(mostrador)

	# luz de ambiente que late (aditiva)
	luz = ColorRect.new()
	luz.size = Vector2(ANCHO, ALTO)
	luz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	luz.material = mat_add
	luz.color = Color(1, 0, 1, 0.0)
	add_child(luz)

	# taser del jugador (apunta al ratón)
	taser = Sprite2D.new()
	taser.texture = tex["taser"]
	taser.centered = false
	taser.scale = Vector2(ESCALA, ESCALA)
	taser.offset = Vector2(-tex["taser"].get_width() / 2.0, -float(tex["taser"].get_height()))
	taser.position = Vector2(ANCHO / 2.0, 735.0)
	add_child(taser)

	fx = Node2D.new()
	add_child(fx)


func _crear_carton(parent: Node2D) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.centered = false
	sp.scale = Vector2(ESCALA, ESCALA)
	parent.add_child(sp)
	return sp


func _poner_textura(sp: Sprite2D, t: Texture2D) -> void:
	sp.texture = t
	# el origen del sprite queda en el centro de su base
	sp.offset = Vector2(-t.get_width() / 2.0, -float(t.get_height()))


func _crear_hud() -> void:
	capa_hud = CanvasLayer.new()
	capa_hud.layer = 10
	add_child(capa_hud)

	var barra := ColorRect.new()
	barra.color = Color(0.05, 0.0, 0.12, 0.72)
	barra.size = Vector2(ANCHO, 58.0)
	barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_hud.add_child(barra)

	lbl_puntos = _etiqueta("PUNTOS 00000", 34, Color(1.0, 0.45, 0.8), Vector2(24.0, 6.0), 420.0, HORIZONTAL_ALIGNMENT_LEFT)
	lbl_tiempo = _etiqueta("60", 40, Color(0.5, 1.0, 1.0), Vector2(ANCHO / 2.0 - 100.0, 2.0), 200.0, HORIZONTAL_ALIGNMENT_CENTER)
	lbl_combo = _etiqueta("", 28, Color(1.0, 0.92, 0.3), Vector2(24.0, 62.0), 420.0, HORIZONTAL_ALIGNMENT_LEFT)
	capa_hud.add_child(lbl_puntos)
	capa_hud.add_child(lbl_tiempo)
	capa_hud.add_child(lbl_combo)

	for i in range(VIDAS_MAX):
		var h := Sprite2D.new()
		h.texture = tex["heart"]
		h.scale = Vector2(4.0, 4.0)
		h.position = Vector2(ANCHO - 50.0 - i * 56.0, 30.0)
		capa_hud.add_child(h)
		corazones.append(h)

	# pantalla de título / fin
	overlay = Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_hud.add_child(overlay)
	var velo := ColorRect.new()
	velo.color = Color(0.04, 0.0, 0.1, 0.74)
	velo.size = Vector2(ANCHO, ALTO)
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(velo)
	ov_titulo = _etiqueta("", 84, Color(1.0, 0.35, 0.75), Vector2(140.0, 110.0), 1000.0, HORIZONTAL_ALIGNMENT_CENTER)
	ov_texto = _etiqueta("", 32, Color(0.9, 0.97, 1.0), Vector2(140.0, 240.0), 1000.0, HORIZONTAL_ALIGNMENT_CENTER)
	overlay.add_child(ov_titulo)
	overlay.add_child(ov_texto)

	# mira (siempre encima de todo)
	cursor = Sprite2D.new()
	cursor.texture = tex["crosshair"]
	cursor.scale = Vector2(3.0, 3.0)
	capa_hud.add_child(cursor)


func _etiqueta(texto: String, tam: int, color: Color, pos: Vector2, ancho: float, alin: int) -> Label:
	var l := Label.new()
	l.text = texto
	l.position = pos
	l.size = Vector2(ancho, tam * 1.6)
	l.horizontal_alignment = alin as HorizontalAlignment
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.0, 0.2))
	l.add_theme_constant_override("outline_size", 10)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _crear_audio() -> void:
	musica = AudioStreamPlayer.new()
	var m := load("res://minijuegos/taser/juego/assets/audio/music.wav")
	if m is AudioStreamWAV:
		var w := m as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.data.size() / 2)
	musica.stream = m
	musica.volume_db = -9.0
	musica.finished.connect(musica.play)    # por si el bucle nativo no actúa
	add_child(musica)
	# musica.play()


# ------------------------------------------------------------------ pantallas
func _mostrar_titulo() -> void:
	fase = Fase.TITULO
	ov_titulo.text = "TIRO TASER"
	ov_texto.text = "Las chicas asoman por la barra...\n" \
		+ "¡y siempre aparece un viejo borracho a molestarlas!\n\n" \
		+ "CLIC = descarga del taser\n" \
		+ "Zumba al viejo antes de que se le acabe la barra.\n" \
		+ "Si zumbas a una chica: -%d puntos.\n\n" % PENALIZACION_CHICA \
		+ "CLIC para empezar"
	overlay.visible = true
	_actualizar_hud()


func _iniciar() -> void:
	puntos = 0
	vidas = VIDAS_MAX
	combo = 0
	tiempo = duracion
	spawn_timer = 0.8
	ultimo_tick = -1
	_reset_slots()
	fase = Fase.JUGANDO
	overlay.visible = false
	_actualizar_hud()
	_sfx("start")


func _terminar(sin_vidas: bool) -> void:
	if fase != Fase.JUGANDO:
		return
	fase = Fase.FIN
	fin_bloqueo = 0.8
	mejor = maxi(mejor, puntos)
	_sfx("over")
	if sin_vidas:
		ov_titulo.text = "¡DEMASIADO AGOBIO!"
	else:
		ov_titulo.text = "¡SE ACABÓ EL TIEMPO!"
	ov_texto.text = _texto_integrado("Puntos: %d\nMejor marca: %d\n\nCLIC o R para repetir  -  ESC para salir" % [puntos, mejor])
	overlay.visible = true
	minijuego_terminado.emit(puntos, vidas)


func _salir() -> void:
	salida_esc = fase != Fase.FIN
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if standalone:
		get_tree().quit()
	else:
		minijuego_terminado.emit(puntos, vidas)


func _reset_slots() -> void:
	for s in slots:
		if s.tw_chica != null and s.tw_chica.is_valid():
			s.tw_chica.kill()
		if s.tw_acos != null and s.tw_acos.is_valid():
			s.tw_acos.kill()
		s.estado = Estado.VACIO
		s.acos_arriba = false
		s.chica.position = Vector2(CHICA_DX, OCULTO)
		s.chica.rotation = 0.0
		s.chica.modulate = Color.WHITE
		s.acos.position = Vector2(ACOS_DX, OCULTO)
		s.acos.rotation = 0.0
		s.acos.modulate = Color.WHITE
		s.barra_fondo.visible = false
		s.barra.visible = false


# ------------------------------------------------------------------ bucle
func _process(delta: float) -> void:
	t_global += delta
	recarga = maxf(0.0, recarga - delta)
	fin_bloqueo = maxf(0.0, fin_bloqueo - delta)
	_animar_decoracion()
	_actualizar_taser()
	if fase == Fase.JUGANDO:
		_actualizar_partida(delta)
	if sacudida > 0.0:
		sacudida = maxf(0.0, sacudida - delta * 30.0)
		position = pos_base + Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * sacudida
	else:
		position = pos_base


func _dificultad() -> float:
	return clampf(dificultad_inicial + (1.0 - dificultad_inicial) * (1.0 - tiempo / duracion), 0.0, 1.0)


func _actualizar_partida(delta: float) -> void:
	tiempo -= delta
	spawn_timer -= delta
	if spawn_timer <= 0.0:
		_spawn()
		spawn_timer = lerpf(1.3, 0.7, _dificultad()) * randf_range(0.8, 1.2)
	for s in slots:
		_actualizar_slot(s, delta)
	var seg: int = ceili(tiempo)
	lbl_tiempo.text = "%d" % maxi(seg, 0)
	if tiempo <= 10.0:
		lbl_tiempo.add_theme_color_override("font_color", Color(1.0, 0.3, 0.4))
		if seg != ultimo_tick and seg > 0:
			ultimo_tick = seg
			_sfx("tick", -6.0)
	else:
		lbl_tiempo.add_theme_color_override("font_color", Color(0.5, 1.0, 1.0))
	if tiempo <= 0.0:
		tiempo = 0.0
		_terminar(false)


func _spawn() -> void:
	var libres: Array = []
	for s in slots:
		if s.estado == Estado.VACIO:
			libres.append(s)
	if libres.is_empty():
		return
	var elegido: Slot = libres.pick_random()
	elegido.variante_chica = randi() % 4
	elegido.variante_acos = randi() % 2
	_poner_textura(elegido.chica, tex["girl_%d" % elegido.variante_chica])
	_poner_textura(elegido.acos, tex["creep_%d" % elegido.variante_acos])
	elegido.tendra_acosador = randf() < lerpf(0.6, 0.92, _dificultad())
	if elegido.tendra_acosador:
		elegido.timer = randf_range(0.6, 1.1)
	else:
		elegido.timer = randf_range(1.3, 2.0)
	elegido.estado = Estado.CHICA
	elegido.fase = randf() * 10.0
	elegido.chica.rotation = 0.0
	elegido.chica.modulate = Color.WHITE
	elegido.chica.position = Vector2(CHICA_DX, OCULTO)
	elegido.tw_chica = _fresco(elegido.tw_chica)
	elegido.tw_chica.tween_property(elegido.chica, "position:y", 0.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_sfx("pop", -4.0)


func _actualizar_slot(s: Slot, delta: float) -> void:
	s.fase += delta
	# vaivén de cartón sobre su palo
	if s.estado == Estado.CHICA or s.estado == Estado.ACOSADOR:
		s.chica.rotation = sin(s.fase * 2.2) * 0.035
	if s.acos_arriba:
		s.acos.rotation = sin(s.fase * 6.0) * 0.07
	match s.estado:
		Estado.CHICA:
			s.timer -= delta
			if s.timer <= 0.0:
				if s.tendra_acosador:
					_acosador_entra(s)
				else:
					_chica_se_va(s)
		Estado.ACOSADOR:
			s.acos_restante -= delta
			var r: float = clampf(s.acos_restante / s.acos_total, 0.0, 1.0)
			s.barra.size.x = BARRA_ANCHO * r
			s.barra.color = Color.from_hsv(0.33 * r, 0.85, 1.0)
			if s.acos_restante <= 0.0:
				_acosador_gana(s)
		Estado.ZUMBADO:
			s.timer -= delta
			if s.timer <= 0.0:
				_chica_se_va(s)
		Estado.ASUSTADA:
			s.timer -= delta
			if s.timer <= 0.0:
				_chica_se_va(s)


func _fresco(viejo: Tween) -> Tween:
	if viejo != null and viejo.is_valid():
		viejo.kill()
	return create_tween()


# ------------------------------------------------------------------ eventos del juego
func _acosador_entra(s: Slot) -> void:
	s.estado = Estado.ACOSADOR
	s.acos_total = lerpf(2.5, 1.25, _dificultad())
	s.acos_restante = s.acos_total
	s.acos_arriba = true
	s.acos.position = Vector2(ACOS_DX, OCULTO)
	s.acos.rotation = 0.0
	s.acos.modulate = Color.WHITE
	s.tw_acos = _fresco(s.tw_acos)
	s.tw_acos.tween_property(s.acos, "position:y", 0.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_poner_textura(s.chica, tex["girl_%d_scared" % s.variante_chica])
	s.barra.size.x = BARRA_ANCHO
	s.barra.color = Color(0.3, 1.0, 0.4)
	s.barra_fondo.visible = true
	s.barra.visible = true
	_sfx("pop", -4.0)


func _acosador_gana(s: Slot) -> void:
	s.estado = Estado.ASUSTADA
	s.timer = 0.7
	s.barra_fondo.visible = false
	s.barra.visible = false
	vidas -= 1
	combo = 0
	_actualizar_hud()
	_sfx("scare")
	sacudida = 10.0
	_parpadeo_rojo(s.chica)
	_texto_flotante("¡AY!", s.root.position + Vector2(CHICA_DX, -210.0), Color(1.0, 0.35, 0.45), 44)
	if vidas <= 0:
		_terminar(true)


func _zumbar_acosador(s: Slot, pos: Vector2) -> void:
	s.estado = Estado.ZUMBADO
	s.timer = 0.75
	s.acos_arriba = false
	s.barra_fondo.visible = false
	s.barra.visible = false
	combo += 1
	var mult: int = 1 + floori(combo / 5.0)
	var bonus: int = int(50.0 * s.acos_restante / s.acos_total)
	var ganado: int = (PUNTOS_ACOSADOR + bonus) * mult
	puntos += ganado
	_actualizar_hud()
	_sfx("ding")
	sacudida = 4.0
	_chispa(pos)
	# Añadido por muela, destellos al acertar
	var intensidad := minf(0.25 + combo * 0.03, 0.5)
	var color := Color(1.0, 0.3, 0.8, intensidad) if combo % 2 == 0 else Color(0.3, 1.0, 1.0, intensidad)
	_destello(color)
	
	_texto_flotante("+%d" % ganado, pos + Vector2(0.0, -70.0), Color(1.0, 0.95, 0.3), 44)
	if combo >= 3:
		_texto_flotante("RACHA x%d" % combo, pos + Vector2(0.0, -120.0), Color(0.5, 1.0, 1.0), 30)

	# el viejo sale despedido
	_poner_textura(s.acos, tex["creep_%d_zap" % s.variante_acos])
	s.acos.modulate = Color(1.8, 1.8, 0.7)
	s.acos.rotation = 0.0
	s.tw_acos = _fresco(s.tw_acos)
	s.tw_acos.set_parallel(true)
	s.tw_acos.tween_property(s.acos, "position:x", s.acos.position.x + 460.0, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	s.tw_acos.tween_property(s.acos, "position:y", -140.0, 0.8).set_ease(Tween.EASE_OUT)
	s.tw_acos.tween_property(s.acos, "rotation", 4.0, 0.8)
	s.tw_acos.tween_property(s.acos, "modulate:a", 0.0, 0.5).set_delay(0.3)
	s.tw_acos.chain().tween_callback(func(): _acos_reset(s))

	# la chica respira aliviada y da un saltito
	_poner_textura(s.chica, tex["girl_%d" % s.variante_chica])
	s.tw_chica = _fresco(s.tw_chica)
	s.tw_chica.tween_property(s.chica, "position:y", -26.0, 0.12).set_ease(Tween.EASE_OUT)
	s.tw_chica.tween_property(s.chica, "position:y", 0.0, 0.18).set_ease(Tween.EASE_IN)


func _zumbar_chica(s: Slot, pos: Vector2) -> void:
	combo = 0
	puntos = maxi(0, puntos - PENALIZACION_CHICA)
	_actualizar_hud()
	_sfx("bad")
	sacudida = 8.0
	_parpadeo_rojo(s.chica)
	_texto_flotante("-%d  ¡NO!" % PENALIZACION_CHICA, pos + Vector2(0.0, -60.0), Color(1.0, 0.3, 0.4), 40)
	if s.estado == Estado.CHICA:
		_chica_se_va(s)


func _chica_se_va(s: Slot) -> void:
	s.estado = Estado.SALIENDO
	s.barra_fondo.visible = false
	s.barra.visible = false
	s.tw_chica = _fresco(s.tw_chica)
	s.tw_chica.tween_property(s.chica, "position:y", OCULTO, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	s.tw_chica.tween_callback(func(): _slot_libre(s))
	if s.acos_arriba:
		s.acos_arriba = false
		s.tw_acos = _fresco(s.tw_acos)
		s.tw_acos.tween_property(s.acos, "position:y", OCULTO, 0.25).set_ease(Tween.EASE_IN)


func _slot_libre(s: Slot) -> void:
	s.estado = Estado.VACIO
	s.chica.rotation = 0.0


func _acos_reset(s: Slot) -> void:
	s.acos.position = Vector2(ACOS_DX, OCULTO)
	s.acos.rotation = 0.0
	s.acos.modulate = Color.WHITE


# ------------------------------------------------------------------ entrada
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_clic(mb.position)
	elif event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			if k.keycode == KEY_ESCAPE:
				_salir()
			elif k.keycode == KEY_R and fase == Fase.FIN and standalone:
				_iniciar()


func _clic(pos: Vector2) -> void:
	match fase:
		Fase.TITULO:
			_iniciar()
		Fase.FIN:
			if fin_bloqueo <= 0.0 and standalone:
				_iniciar()
		Fase.JUGANDO:
			_disparar(pos)


func _disparar(pos: Vector2) -> void:
	if recarga > 0.0:
		return
	recarga = RECARGA_TASER
	_sfx("zap", -3.0)
	var impacto: bool = false
	# primero los acosadores (con un pequeño margen para que sea justo)
	for s in slots:
		if s.estado == Estado.ACOSADOR and _rect(s.acos).grow(12.0).has_point(pos):
			_zumbar_acosador(s, pos)
			impacto = true
			break
	# después las chicas (penalización)
	if not impacto:
		for s in slots:
			if (s.estado == Estado.CHICA or s.estado == Estado.ACOSADOR) and _rect(s.chica).has_point(pos):
				_zumbar_chica(s, pos)
				impacto = true
				break
	_arco(_boca_taser(), pos, impacto)


func _rect(sp: Sprite2D) -> Rect2:
	var tam: Vector2 = sp.texture.get_size() * ESCALA
	return Rect2(sp.global_position + sp.offset * ESCALA, tam)


func _boca_taser() -> Vector2:
	var largo: float = taser.texture.get_height() * ESCALA - 14.0
	return taser.position + Vector2.UP.rotated(taser.rotation) * largo


# ------------------------------------------------------------------ efectos visuales
func _actualizar_taser() -> void:
	var m: Vector2 = get_viewport().get_mouse_position()
	cursor.position = m
	if recarga <= 0.0:
		cursor.modulate = Color(0.4, 1.0, 1.0)
	else:
		cursor.modulate = Color(1.0, 0.35, 0.45, 0.7)
	var dir: Vector2 = m - taser.position
	taser.rotation = clampf(Vector2.UP.angle_to(dir), -1.3, 1.3)


func _animar_decoracion() -> void:
	for i in range(bombillas.size()):
		var b: Sprite2D = bombillas[i]
		var a: float = 0.55 + 0.45 * sin(t_global * 4.0 + i * 0.9)
		b.modulate = Color(1.0, 0.9, 0.5, a)
	var pulso: float = 0.5 + 0.5 * sin(t_global * TAU * BPM / 60.0)
	luz.color = Color.from_hsv(fmod(t_global * 0.05, 1.0), 0.8, 1.0, 0.02 + 0.05 * pulso)


func _arco(origen: Vector2, destino: Vector2, acierto: bool) -> void:
	var pasos: int = 9
	var normal: Vector2 = (destino - origen).orthogonal().normalized()
	var puntos_arco: Array = []
	for i in range(pasos + 1):
		var t: float = float(i) / float(pasos)
		var p: Vector2 = origen.lerp(destino, t)
		if i > 0 and i < pasos:
			p += normal * randf_range(-22.0, 22.0)
		puntos_arco.append(p)
	var capas: Array = [[11.0, Color(0.3, 0.9, 1.0, 0.45)], [4.0, Color(1.0, 1.0, 1.0, 1.0)]]
	if not acierto:
		capas = [[8.0, Color(0.4, 0.6, 1.0, 0.35)], [3.0, Color(0.8, 0.9, 1.0, 0.8)]]
	for c in capas:
		var linea := Line2D.new()
		linea.width = c[0]
		linea.default_color = c[1]
		for p in puntos_arco:
			linea.add_point(p)
		fx.add_child(linea)
		var tw := create_tween()
		tw.tween_property(linea, "modulate:a", 0.0, 0.2)
		tw.tween_callback(linea.queue_free)


func _chispa(pos: Vector2) -> void:
	var sp := Sprite2D.new()
	sp.texture = tex["spark"]
	sp.position = pos
	sp.scale = Vector2(2.0, 2.0)
	fx.add_child(sp)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(sp, "scale", Vector2(7.0, 7.0), 0.3)
	tw.tween_property(sp, "rotation", 1.5, 0.3)
	tw.tween_property(sp, "modulate:a", 0.0, 0.3)
	tw.chain().tween_callback(sp.queue_free)


func _parpadeo_rojo(sp: Sprite2D) -> void:
	var tw := create_tween()
	tw.tween_property(sp, "modulate", Color(1.7, 0.3, 0.3), 0.08)
	tw.tween_property(sp, "modulate", Color.WHITE, 0.3)


func _texto_flotante(txt: String, pos: Vector2, color: Color, tam: int) -> void:
	var l := _etiqueta(txt, tam, color, pos - Vector2(150.0, 30.0), 300.0, HORIZONTAL_ALIGNMENT_CENTER)
	fx.add_child(l)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - 80.0, 0.9)
	tw.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.4)
	tw.chain().tween_callback(l.queue_free)


func _actualizar_hud() -> void:
	lbl_puntos.text = "PUNTOS %05d" % puntos
	if fase != Fase.JUGANDO:
		lbl_tiempo.text = "%d" % int(duracion) if fase == Fase.TITULO else "0"
	if combo >= 2:
		lbl_combo.text = "RACHA %d  (x%d)" % [combo, 1 + floori(combo / 5.0)]
	else:
		lbl_combo.text = ""
	for i in range(corazones.size()):
		var h: Sprite2D = corazones[i]
		if i < vidas:
			h.modulate = Color.WHITE
		else:
			h.modulate = Color(0.25, 0.2, 0.32, 0.6)


# ------------------------------------------------------------------ sonido
func _sfx(nombre: String, vol: float = 0.0) -> void:
	if not sonidos.has(nombre) or sonidos[nombre] == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = sonidos[nombre]
	p.volume_db = vol - 8.0
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


## Dentro del mapa de la discoteca no se repite: se quitan del texto final
## la mejor marca, la dificultad y el «repetir / salir» (lo pone el mapa).
func _texto_integrado(t: String) -> String:
	if standalone:
		return t
	var re := RegEx.create_from_string("[ \\t]*[-·]?[ \\t]*Mejor( marca)?: *\\d+")
	t = re.sub(t, "", true)
	var lineas: PackedStringArray = []
	for l in t.split("\n"):
		if "repetir" in l or "Dificultad" in l or l.strip_edges() == "":
			if l.strip_edges() == "" and not lineas.is_empty() and lineas[-1] != "":
				lineas.append("")
			continue
		lineas.append(l.strip_edges(false, true))
	return "\n".join(lineas).strip_edges()
	
	
# Destellos para cada vez que le des a un viejo
func _destello(color: Color, duracion_fx: float = 0.25) -> void:
	var d := ColorRect.new()
	d.size = Vector2(ANCHO, ALTO)
	d.color = color
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	d.material = mat
	fx.add_child(d)
	var tw := create_tween()
	tw.tween_property(d, "modulate:a", 0.0, duracion_fx).set_ease(Tween.EASE_OUT)
	tw.tween_callback(d.queue_free)
