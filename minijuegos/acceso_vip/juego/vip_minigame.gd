class_name VipMinigame
extends Node2D
## MINIJUEGO: CONTROL DE LA ZONA VIP
## Los clientes caminan por la alfombra roja hacia el reservado.
## Haz CLIC sobre quien NO lleve la pulsera válida para soltarle una colleja o un capón
## antes de que cruce la línea amarilla. Si le das a un VIP de verdad, o se te cuela
## alguien, el jefe te da un aviso. Con 3 avisos, fuera.
##
## Señal para integrarlo en el juego principal:
##   minigame_finished(score, success)

signal minigame_finished(score: int, success: bool)

@export var duration: float = 90.0
@export var max_strikes: int = 3
@export var autostart: bool = true
@export var free_on_finish: bool = false
@export var gate_x: float = 980.0

const VIEW := Vector2(1280.0, 720.0)
const LANE_Y := [612.0, 574.0]
const LANE_SCALE := [1.0, 0.86]
const LANE_Z := [20, 10]
const MAX_PEOPLE := 10

const BAND_COLORS := {
	"DORADA": Color(1.0, 0.82, 0.15),
	"ROSA": Color(1.0, 0.3, 0.75),
	"VERDE": Color(0.25, 1.0, 0.45),
	"AZUL": Color(0.25, 0.65, 1.0),
}

## Momentos (fracción del turno) en los que sube la dificultad.
const LEVELS := [
	{"at": 0.0, "title": "", "msg": ""},
	{"at": 0.18, "title": "¡MÁS GENTE!", "msg": "Ojo, que alguno esconde la mano en el bolsillo. Espera a que la saque."},
	{"at": 0.38, "title": "¡PULSERAS FALSAS!", "msg": "Circulan pulseras de otro color. Solo vale la de esta noche. Y un reloj NO es una pulsera."},
	{"at": 0.58, "title": "¡CAMBIO DE PULSERA!", "msg": ""},
	{"at": 0.78, "title": "¡HORA PUNTA!", "msg": "Vienen en grupo y alguno va a intentar colarse corriendo. ¡Ni uno!"},
]

const BOSS_SNEAK := ["¡Se te ha colado uno! Espabila.", "¿Ese llevaba pulsera? Porque yo no la he visto.",
	"Otro colado en el VIP... el dueño me mata.", "¡Que el VIP no es la cola del súper!"]
const BOSS_VIP_HIT := ["¡¡Que ese era VIP!! Pídele perdón.", "Le has dado una colleja a un cliente de reservado...",
	"¡Ese ha pagado 300 pavos de botella!", "Mira la pulsera ANTES de soltar la mano."]
const BOSS_GOOD := ["Así me gusta. Mano dura.", "Bien visto.", "Ese no vuelve en un mes.", "Je, je. Ese se lo ha ganado."]

enum Phase { INTRO, PLAYING, ENDED }

var phase: int = Phase.INTRO
var elapsed := 0.0
var score := 0
var strikes := 0
var combo := 0
var best_combo := 0
var stats := {"caught": 0, "sneaked": 0, "vip_hit": 0, "vip_ok": 0}
var spawn_timer := 0.5
var level := 0
var valid_name := "DORADA"
var old_name := ""
var flash := 0.0
var shake := 0.0
var success := false
var end_ready := false
var last_in_lane: Array = [null, null]

var world: Node2D
var bg: VipBackground
var bg_front: VipBackground
var people: Node2D
var fx: Node2D
var hud: Node2D
var sfx: VipSfx

var lbl_score: Label
var lbl_combo: Label
var lbl_time: Label
var lbl_band_name: Label
var lbl_walkie: Label
var lbl_banner: Label
var walkie_tween: Tween
var banner_tween: Tween


func _ready() -> void:
	valid_name = BAND_COLORS.keys().pick_random()
	_build_scene()
	_build_hud()
	_boss_say("Esta noche la pulsera buena es la %s. Sin pulsera no entra nadie al VIP... y si lo intentan: colleja." % valid_name)
	_update_band_card()
	if autostart:
		get_tree().create_timer(3.0).timeout.connect(start)


func start() -> void:
	if phase != Phase.INTRO:
		return
	phase = Phase.PLAYING
	_banner("¡A CURRAR!", Color(1.0, 0.9, 0.3))
	sfx.play("ding", 1.3, false)


# ================================================================== Construcción
func _build_scene() -> void:
	world = Node2D.new()
	add_child(world)
	bg = VipBackground.new()
	bg.gate_x = gate_x
	world.add_child(bg)
	people = Node2D.new()
	world.add_child(people)
	bg_front = VipBackground.new()
	bg_front.layer = 1
	bg_front.gate_x = gate_x
	bg_front.z_index = 50
	world.add_child(bg_front)
	fx = Node2D.new()
	fx.z_index = 150
	world.add_child(fx)
	sfx = VipSfx.new()
	add_child(sfx)


func _build_hud() -> void:
	hud = Node2D.new()
	hud.z_index = 300
	add_child(hud)
	hud.draw.connect(_draw_hud)
	lbl_score = _label("PUNTOS 0", 26, Color.WHITE, Vector2(18.0, 10.0))
	lbl_combo = _label("", 18, Color(1.0, 0.85, 0.2), Vector2(240.0, 16.0))
	lbl_time = _label("", 22, Color.WHITE, Vector2(490.0, 4.0), HORIZONTAL_ALIGNMENT_CENTER, 300.0)
	_label("AVISOS", 16, Color(1, 1, 1, 0.7), Vector2(1040.0, 17.0))
	_label("PULSERA VÁLIDA", 14, Color(1, 1, 1, 0.8), Vector2(1082.0, 70.0))
	lbl_band_name = _label("", 22, Color.WHITE, Vector2(1168.0, 98.0))
	_label("JEFE · walkie", 14, Color(0.4, 1.0, 0.5), Vector2(32.0, 626.0))
	lbl_walkie = _label("", 19, Color.WHITE, Vector2(32.0, 646.0), HORIZONTAL_ALIGNMENT_LEFT, 570.0)
	lbl_walkie.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_banner = _label("", 44, Color.YELLOW, Vector2(0.0, 240.0), HORIZONTAL_ALIGNMENT_CENTER, VIEW.x)
	lbl_banner.label_settings.font = VipFx.FUENTE_TITULO
	lbl_banner.label_settings.outline_color = Color(0.15, 0.0, 0.2)
	lbl_banner.pivot_offset = Vector2(VIEW.x * 0.5, 45.0)
	lbl_banner.modulate.a = 0.0


func _label(text: String, size: int, col: Color, pos: Vector2, align := HORIZONTAL_ALIGNMENT_LEFT, width := 0.0) -> Label:
	var l := Label.new()
	var ls := LabelSettings.new()
	ls.font = VipFx.FUENTE
	ls.font_size = size
	ls.font_color = col
	ls.outline_size = maxi(4, size / 4)
	ls.outline_color = Color(0, 0, 0, 0.9)
	l.label_settings = ls
	l.text = text
	l.position = pos
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if width > 0.0:
		l.size = Vector2(width, size * 1.6)
	hud.add_child(l)
	return l


# ================================================================== Bucle
func _process(delta: float) -> void:
	shake = maxf(0.0, shake - delta * 2.5)
	world.position = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * shake * 16.0
	flash = maxf(0.0, flash - delta * 2.0)
	_update_rope()
	hud.queue_redraw()
	if phase != Phase.PLAYING:
		return
	elapsed += delta
	_update_difficulty()
	_spawn_tick(delta)
	var left := maxf(0.0, duration - elapsed)
	lbl_time.text = "CIERRE VIP  %d:%02d" % [int(left) / 60, int(left) % 60]
	lbl_time.label_settings.font_color = Color(1.0, 0.35, 0.35) if left < 10.0 and fmod(left, 1.0) > 0.5 else Color.WHITE
	if elapsed >= duration:
		_end(true)


func _unhandled_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if phase == Phase.ENDED:
		if end_ready:
			_close()
		return
	if phase == Phase.PLAYING:
		_try_slap()
		get_viewport().set_input_as_handled()


# ================================================================== Dificultad y spawn
func _params() -> Dictionary:
	var d := clampf(elapsed / duration, 0.0, 1.0)
	return {
		"speed_min": lerpf(80.0, 185.0, d),
		"speed_max": lerpf(105.0, 245.0, d),
		"interval": lerpf(2.2, 0.8, d),
		"no_band": lerpf(0.38, 0.5, d),
		"hide": 0.0 if d < 0.18 else lerpf(0.3, 0.55, (d - 0.18) / 0.82),
		"fake": 0.0 if d < 0.38 else lerpf(0.35, 0.55, (d - 0.38) / 0.62),
		"decoy": 0.0 if d < 0.38 else 0.35,
		"group": 0.0 if d < 0.78 else 0.4,
		"runner": 0.0 if d < 0.78 else 0.3,
	}


func _update_difficulty() -> void:
	var d := elapsed / duration
	while level + 1 < LEVELS.size() and d >= float(LEVELS[level + 1]["at"]):
		level += 1
		_banner(str(LEVELS[level]["title"]), Color(1.0, 0.4, 0.7))
		sfx.play("boing", 1.4, false)
		if level == 3:
			_change_band_color()
		else:
			_boss_say(str(LEVELS[level]["msg"]))


func _spawn_tick(delta: float) -> void:
	spawn_timer -= delta
	if spawn_timer > 0.0:
		return
	var p := _params()
	if randf() < float(p["group"]):
		var lane := randi() % 2
		var n := randi_range(2, 3)
		for i in n:
			_spawn_person(p, -i * 95.0, lane)
	else:
		_spawn_person(p)
	spawn_timer = float(p["interval"]) * randf_range(0.75, 1.25)


func _spawn_person(p: Dictionary, x_offset := 0.0, lane := -1) -> void:
	if people.get_child_count() >= MAX_PEOPLE:
		return
	if lane < 0:
		lane = randi() % 2
	var per := VipPerson.new()
	per.randomize_look()
	if randf() < float(p["no_band"]):
		if randf() < float(p["fake"]):
			per.band_kind = VipPerson.BandKind.FAKE
			per.fake_color = _pick_fake_color()
		else:
			per.band_kind = VipPerson.BandKind.NONE
			per.decoy_watch = randf() < float(p["decoy"])
	else:
		per.band_kind = VipPerson.BandKind.VALID
	per.valid_color = BAND_COLORS[valid_name]
	per.band_on_left = randf() < 0.5
	per.hides_wrist = randf() < float(p["hide"])
	per.is_runner = randf() < float(p["runner"])
	per.speed = randf_range(float(p["speed_min"]), float(p["speed_max"]))
	var start_x := -90.0 + x_offset
	var prev = last_in_lane[lane]
	if is_instance_valid(prev) and prev.state == VipPerson.State.WALK and prev.position.x < gate_x:
		per.speed = minf(per.speed, prev.speed)  # que no se atropellen
		start_x = minf(start_x, prev.position.x - 110.0)
	per.gate_x = gate_x
	per.exit_x = VIEW.x + 120.0
	per.position = Vector2(start_x, float(LANE_Y[lane]))
	per.scale = Vector2.ONE * float(LANE_SCALE[lane])
	per.z_index = int(LANE_Z[lane])
	per.reached_gate.connect(_on_reached_gate)
	per.hat_lost.connect(_on_hat_lost)
	people.add_child(per)
	last_in_lane[lane] = per


func _pick_fake_color() -> Color:
	if old_name != "" and randf() < 0.6:
		return BAND_COLORS[old_name]  # la pulsera de antes del cambio
	var opts: Array = BAND_COLORS.keys()
	opts.erase(valid_name)
	return BAND_COLORS[opts.pick_random()]


func _change_band_color() -> void:
	old_name = valid_name
	var opts: Array = BAND_COLORS.keys()
	opts.erase(valid_name)
	valid_name = opts.pick_random()
	var new_col: Color = BAND_COLORS[valid_name]
	for c in people.get_children():
		var per := c as VipPerson
		if per == null:
			continue
		per.valid_color = new_col
		if per.band_kind == VipPerson.BandKind.FAKE and per.fake_color.is_equal_approx(new_col):
			per.fake_color = BAND_COLORS[old_name]
	_update_band_card()
	_boss_say("¡Cambio de pulsera! Ahora la buena es la %s. La %s ya NO vale." % [valid_name, old_name])


# ================================================================== Collejas
func _try_slap() -> void:
	var best: VipPerson = null
	for c in people.get_children():
		var per := c as VipPerson
		if per == null or not per.is_slappable():
			continue
		if not per.hit_test(per.get_local_mouse_position()):
			continue
		if best == null or per.z_index > best.z_index or (per.z_index == best.z_index and per.position.x > best.position.x):
			best = per
	if best == null:
		_float(world.get_local_mouse_position(), "¡FIUU!", Color(0.7, 0.7, 0.8), 22)
		sfx.play("whoosh", 1.3)
		return
	best.catch()
	var kind := "colleja" if randf() < 0.55 else "capon"
	var head := world.to_local(best.get_head_global())
	var hand := VipSlapHand.new()
	hand.kind = kind
	if kind == "colleja":
		hand.target = head + Vector2(-22.0, 14.0) * best.scale.x
	else:
		hand.target = head + Vector2(0.0, -26.0) * best.scale.x
	hand.z_index = 100
	hand.impact.connect(_on_impact.bind(best, kind))
	world.add_child(hand)
	sfx.play("whoosh")


func _on_impact(per: VipPerson, kind: String) -> void:
	if not is_instance_valid(per):
		return
	var intruder := not per.is_valid_vip()
	per.receive_hit(kind, intruder)
	var head := world.to_local(per.get_head_global())
	sfx.play("slap" if kind == "colleja" else "bonk")
	shake = 0.55
	var burst := VipFx.Burst.new()
	burst.text = "¡PLAF!" if kind == "colleja" else "¡TOC!"
	burst.position = head + Vector2(-50.0 if kind == "colleja" else 0.0, -20.0)
	fx.add_child(burst)
	_float(head + Vector2(60.0, -95.0), "¡COLLEJA!" if kind == "colleja" else "¡CAPÓN!", Color(1.0, 0.9, 0.3), 26)
	if phase != Phase.PLAYING:
		return
	if intruder:
		combo += 1
		best_combo = maxi(best_combo, combo)
		stats["caught"] += 1
		var pts := 100 + (combo - 1) * 25
		score += pts
		_float(head + Vector2(0.0, -140.0), "+%d" % pts, Color(0.4, 1.0, 0.5), 32)
		if randf() < 0.2:
			_boss_say(BOSS_GOOD.pick_random())
	else:
		stats["vip_hit"] += 1
		combo = 0
		score = maxi(0, score - 150)
		_float(head + Vector2(0.0, -140.0), "¡ERA VIP!  -150", Color(1.0, 0.3, 0.3), 32)
		sfx.play("buzz")
		_boss_say(BOSS_VIP_HIT.pick_random())
		_strike()
	_update_score()


func _on_reached_gate(per: VipPerson) -> void:
	if phase != Phase.PLAYING:
		per.enter()
		return
	var head := world.to_local(per.get_head_global())
	if per.is_valid_vip():
		stats["vip_ok"] += 1
		score += 25
		_float(head + Vector2(0.0, -80.0), "+25", Color(0.6, 0.9, 1.0), 22)
		sfx.play("ding", 1.0)
		per.enter()
	else:
		stats["sneaked"] += 1
		combo = 0
		_float(head + Vector2(0.0, -90.0), "¡COLADO!", Color(1.0, 0.3, 0.3), 34)
		sfx.play("buzz")
		_boss_say(BOSS_SNEAK.pick_random())
		per.celebrate()
		_strike()
	_update_score()


func _on_hat_lost(per: VipPerson, gpos: Vector2, col: Color) -> void:
	var cap := VipFx.FlyingCap.new()
	cap.position = world.to_local(gpos)
	cap.color = col
	cap.vel = Vector2(randf_range(-60.0, 240.0), randf_range(-620.0, -480.0))
	cap.ground_y = per.position.y + 6.0
	cap.z_index = 30
	fx.add_child(cap)
	sfx.play("boing")


func _strike() -> void:
	strikes += 1
	flash = 1.0
	shake = maxf(shake, 0.4)
	if strikes >= max_strikes:
		_end(false)


func _update_rope() -> void:
	var want := 0.0
	for c in people.get_children():
		var per := c as VipPerson
		if per == null:
			continue
		var going_in := per.state == VipPerson.State.ENTER or per.state == VipPerson.State.CELEBRATE
		if going_in and per.position.x > gate_x - 90.0 and per.position.x < gate_x + 140.0:
			want = 1.0
			break
	bg.rope_target = want


# ================================================================== Final
func _end(won: bool) -> void:
	if phase == Phase.ENDED:
		return
	phase = Phase.ENDED
	success = won
	if won:
		score += (max_strikes - strikes) * 200
		_banner("¡TURNO SUPERADO!", Color(0.4, 1.0, 0.5))
		_boss_say("Buen turno. El VIP está limpio. Te has ganado un descanso... de 5 minutos.")
		sfx.play("win", 1.0, false)
	else:
		_banner("¡FUERA DEL VIP!", Color(1.0, 0.3, 0.3))
		_boss_say("Tres avisos. Vete a la puerta de atrás a recoger vasos.")
		sfx.play("lose", 1.0, false)
	_update_score()
	get_tree().create_timer(1.4).timeout.connect(_show_end_panel)


func _show_end_panel() -> void:
	var title := "TURNO SUPERADO" if success else "TE HAN QUITADO EL VIP"
	var lt := _label(title, 30, Color(0.4, 1.0, 0.5) if success else Color(1.0, 0.35, 0.35), Vector2(340.0, 184.0), HORIZONTAL_ALIGNMENT_CENTER, 600.0)
	lt.label_settings.font = VipFx.FUENTE_TITULO
	lt.label_settings.outline_color = Color(0.15, 0.0, 0.2)
	var lines := "Collejas bien dadas: %d\nColados: %d\nVIPs ofendidos: %d\nVIPs atendidos: %d\nMejor combo: x%d" % [
		stats["caught"], stats["sneaked"], stats["vip_hit"], stats["vip_ok"], best_combo]
	var l := _label(lines, 24, Color.WHITE, Vector2(340.0, 260.0), HORIZONTAL_ALIGNMENT_CENTER, 600.0)
	l.size.y = 200.0
	_label("PUNTOS: %d" % score, 36, Color(1.0, 0.85, 0.2), Vector2(340.0, 440.0), HORIZONTAL_ALIGNMENT_CENTER, 600.0)
	_label("Haz clic para continuar", 18, Color(1, 1, 1, 0.7), Vector2(340.0, 500.0), HORIZONTAL_ALIGNMENT_CENTER, 600.0)
	end_ready = true


func _close() -> void:
	end_ready = false
	minigame_finished.emit(score, success)
	if free_on_finish:
		queue_free()


# ================================================================== HUD
func _draw_hud() -> void:
	hud.draw_rect(Rect2(0.0, 0.0, VIEW.x, 54.0), Color(0.07, 0.03, 0.11, 0.9))
	hud.draw_rect(Rect2(0.0, 54.0, VIEW.x, 3.0), Color(1.0, 0.32, 0.75, 0.75))
	# Barra de tiempo
	var frac := clampf(1.0 - elapsed / duration, 0.0, 1.0)
	hud.draw_rect(Rect2(490.0, 38.0, 300.0, 8.0), Color(1, 1, 1, 0.15))
	hud.draw_rect(Rect2(490.0, 38.0, 300.0 * frac, 8.0), Color(0.3, 1.0, 0.5).lerp(Color(1.0, 0.3, 0.3), 1.0 - frac))
	# Avisos
	for i in max_strikes:
		var c := Vector2(1130.0 + i * 42.0, 27.0)
		var used := i < strikes
		hud.draw_circle(c, 15.0, Color(0, 0, 0, 0.85))
		hud.draw_circle(c, 12.0, Color(1.0, 0.2, 0.25) if used else Color(0.25, 0.25, 0.3))
		if used:
			hud.draw_line(c + Vector2(-6, -6), c + Vector2(6, 6), Color.WHITE, 3.0)
			hud.draw_line(c + Vector2(-6, 6), c + Vector2(6, -6), Color.WHITE, 3.0)
	# Tarjeta con la pulsera válida
	var col: Color = BAND_COLORS[valid_name]
	var card := Rect2(1070.0, 62.0, 198.0, 78.0)
	hud.draw_rect(card, Color(0.05, 0.03, 0.08, 0.88))
	hud.draw_rect(card, Color(col, 0.6 + sin(Time.get_ticks_msec() * 0.006) * 0.3), false, 3.0)
	var bc := Vector2(1118.0, 112.0)
	hud.draw_circle(bc, 30.0, Color(col, 0.15))
	hud.draw_line(bc + Vector2(-30.0, 0.0), bc + Vector2(30.0, 0.0), Color(0.05, 0.03, 0.08), 20.0)
	hud.draw_line(bc + Vector2(-28.0, 0.0), bc + Vector2(28.0, 0.0), col, 15.0)
	hud.draw_line(bc + Vector2(-20.0, -4.0), bc + Vector2(16.0, -4.0), Color(1, 1, 1, 0.7), 2.0)
	# Walkie del jefe
	hud.draw_rect(Rect2(16.0, 620.0, 600.0, 88.0), Color(0.07, 0.03, 0.11, 0.9))
	hud.draw_rect(Rect2(16.0, 620.0, 600.0, 88.0), Color(1.0, 0.32, 0.75, 0.7), false, 2.0)
	hud.draw_rect(Rect2(16.0, 620.0, 5.0, 88.0), Color(0.3, 1.0, 0.4))
	# Flash rojo al recibir aviso
	if flash > 0.0:
		hud.draw_rect(Rect2(Vector2.ZERO, VIEW), Color(1.0, 0.0, 0.0, flash * 0.3))
	if phase == Phase.ENDED and end_ready:
		hud.draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0, 0, 0, 0.55))
		hud.draw_rect(Rect2(320.0, 160.0, 640.0, 380.0), Color(0.08, 0.04, 0.12, 0.95))
		hud.draw_rect(Rect2(320.0, 160.0, 640.0, 380.0), Color(1.0, 0.4, 0.8), false, 3.0)


func _update_score() -> void:
	lbl_score.text = "PUNTOS %d" % score
	lbl_combo.text = "COMBO x%d" % combo if combo >= 2 else ""


func _update_band_card() -> void:
	lbl_band_name.text = valid_name
	lbl_band_name.label_settings.font_color = BAND_COLORS[valid_name]


func _boss_say(text: String) -> void:
	if text == "":
		return
	lbl_walkie.text = text
	lbl_walkie.visible_ratio = 0.0
	if walkie_tween:
		walkie_tween.kill()
	walkie_tween = create_tween()
	walkie_tween.tween_property(lbl_walkie, "visible_ratio", 1.0, text.length() * 0.022)


func _banner(text: String, col: Color) -> void:
	if text == "":
		return
	lbl_banner.text = text
	lbl_banner.label_settings.font_color = col
	lbl_banner.scale = Vector2(0.3, 0.3)
	lbl_banner.modulate.a = 1.0
	if banner_tween:
		banner_tween.kill()
	banner_tween = create_tween()
	banner_tween.tween_property(lbl_banner, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	banner_tween.tween_interval(1.2)
	banner_tween.tween_property(lbl_banner, "modulate:a", 0.0, 0.4)


func _float(pos: Vector2, text: String, col: Color, size := 28) -> void:
	var ft := VipFx.FloatText.new()
	ft.text = text
	ft.color = col
	ft.size = size
	ft.position = pos
	fx.add_child(ft)
