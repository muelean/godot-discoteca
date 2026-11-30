class_name VipPerson
extends Node2D
## Cliente que camina hacia la zona VIP. Todo el dibujo es procedural (_draw),
## así que no necesita sprites. Origen del nodo = pies del personaje.

signal reached_gate(person: VipPerson)
signal hat_lost(person: VipPerson, global_pos: Vector2, color: Color)
signal finished(person: VipPerson)

enum BandKind { NONE, VALID, FAKE }
enum State { WALK, CAUGHT, HIT, FLEE, ENTER, CELEBRATE }

enum { HAIR_SHORT, HAIR_AFRO, HAIR_LONG, HAIR_BALD, HAIR_SPIKY, HAIR_BUN }
enum { OUTFIT_TEE, OUTFIT_TRACKSUIT, OUTFIT_JACKET, OUTFIT_DRESS }
enum { EYES_NORMAL, EYES_WIDE, EYES_X, EYES_SPIRAL, EYES_ANGRY, EYES_HAPPY }
enum { MOUTH_SMILE, MOUTH_O, MOUTH_WAVY, MOUTH_GRIN }

const OUT := Color(0.05, 0.03, 0.08)
const HEAD_R := 30.0

const SKINS := [Color("f1c7a1"), Color("e0a97e"), Color("c68642"), Color("8d5524"), Color("5c3a1e"), Color("ffdbac")]
const HAIRS := [Color("1b1b1b"), Color("3b2414"), Color("6b4423"), Color("d9b25f"), Color("b5462f"), Color("9aa0a6"), Color("e86fb5")]
const SHIRTS := [Color("1f3a93"), Color("c0392b"), Color("2c3e50"), Color("8e44ad"), Color("16a085"), Color("f39c12"), Color("ecf0f1"), Color("1a1a1a"), Color("d35400"), Color("2980b9")]
const PANTS := [Color("1a1a2e"), Color("2d3436"), Color("34495e"), Color("4a3b2a"), Color("0b3d91"), Color("222222")]
const CAPS := [Color("c0392b"), Color("1a1a1a"), Color("f1c40f"), Color("2980b9"), Color("ecf0f1")]

const LINES_ANY := ["Estoy en la lista", "Soy primo del DJ", "Voy con ese de ahí", "Buenas noches", "¿Qué pasa, jefe?",
	"Tengo reserva", "Solo voy al baño", "¡Que soy influencer!", "Me espera mi novia", "Conozco al dueño", "Vengo a por hielo"]
const LINES_HIT := ["¡AY!", "¡Mi gorra!", "Vale, vale...", "¡Mamáaa!", "Yo solo pasaba...", "¡Me voy, me voy!",
	"¡Qué mano tienes!", "Ha merecido la pena", "¡Que me caigo!"]
const LINES_VIP_ANGRY := ["¿¡Tú sabes quién soy yo!?", "¡¡Que llevo pulsera!!", "¡Hablaré con tu jefe!", "¡Mi abogado se entera!"]
const LINES_SNEAK := ["¡Dentro!", "Je, je, je", "¡Ni se ha enterado!", "¡Easy!", "¡Barra libre!"]

# --- Reglas ---
var band_kind: int = BandKind.VALID
var valid_color: Color = Color(1.0, 0.82, 0.15)  # lo actualiza el minijuego
var fake_color: Color = Color.WHITE
var band_on_left := true
var decoy_watch := false   # reloj normal (no vale como pulsera)
var hides_wrist := false   # mete la mano en el bolsillo a ratos
var is_runner := false     # acelera al llegar a la cuerda
var speed := 100.0
var gate_x := 980.0
var exit_x := 1400.0

var state: int = State.WALK
var evaluated := false

# --- Aspecto ---
var skin := Color("f1c7a1")
var hair_color := Color("1b1b1b")
var hair_style := HAIR_SHORT
var outfit := OUTFIT_TEE
var shirt := Color("1f3a93")
var pants := Color("1a1a2e")
var accent := Color.WHITE
var has_cap := false
var cap_color := Color("c0392b")
var sunglasses := false
var body_w := 70.0
var height_scale := 1.0

# --- Animación ---
var t := 0.0
var walk_phase := 0.0
var face_dir := 1.0
var pocket := false
var pocket_timer := 0.0
var sprinting := false
var flee_speed := 330.0
var enter_speed := 120.0
var celebrate_time := 0.0
var head_off := Vector2.ZERO
var head_squash := 1.0
var bump := 0.0
var dizzy := 0.0
var eyes_mode := EYES_NORMAL
var mouth_mode := MOUTH_SMILE
var blink_timer := 2.0
var blink := 0.0
var bubble_text := ""
var bubble_time := 0.0
var say_timer := -1.0


func randomize_look() -> void:
	skin = SKINS.pick_random()
	hair_color = HAIRS.pick_random()
	hair_style = randi() % 6
	outfit = randi() % 4
	shirt = SHIRTS.pick_random()
	pants = PANTS.pick_random()
	accent = SHIRTS.pick_random()
	if outfit == OUTFIT_TRACKSUIT:
		pants = shirt
	if outfit == OUTFIT_DRESS and randf() < 0.7:
		hair_style = HAIR_LONG if randf() < 0.6 else HAIR_BUN
	has_cap = randf() < 0.3
	cap_color = CAPS.pick_random()
	sunglasses = randf() < 0.2
	body_w = randf_range(60.0, 86.0)
	height_scale = randf_range(0.92, 1.08)
	blink_timer = randf_range(1.0, 4.0)
	pocket_timer = randf_range(0.3, 1.2)
	if randf() < 0.35:
		say_timer = randf_range(0.5, 2.5)


# ------------------------------------------------------------------ API
func is_valid_vip() -> bool:
	return band_kind == BandKind.VALID


func is_slappable() -> bool:
	return state == State.WALK and not evaluated


func hit_test(local_p: Vector2) -> bool:
	var top := -_total_height() - 12.0
	return Rect2(-body_w * 0.5 - 26.0, top, body_w + 52.0, -top + 6.0).has_point(local_p)


func get_head_global() -> Vector2:
	return to_global(Vector2(0.0, -_total_height() + HEAD_R))


func say(text: String, time := 1.6) -> void:
	bubble_text = text
	bubble_time = time


## El portero le ha pillado: se queda congelado con cara de "uh-oh".
func catch() -> void:
	state = State.CAUGHT
	evaluated = true
	eyes_mode = EYES_WIDE
	mouth_mode = MOUTH_O
	pocket = false
	bubble_time = 0.0


## Momento exacto del impacto de la mano.
func receive_hit(kind: String, intruder: bool) -> void:
	state = State.HIT
	eyes_mode = EYES_X
	mouth_mode = MOUTH_O
	sunglasses = false
	dizzy = 1.0
	if has_cap:
		has_cap = false
		hat_lost.emit(self, to_global(Vector2(0.0, -_total_height() + 8.0)), cap_color)
	var tw := create_tween().set_parallel(true)
	if kind == "colleja":
		head_off = Vector2(26.0, 16.0)
		rotation = 0.28
		tw.tween_property(self, "head_off", Vector2.ZERO, 0.55).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(self, "rotation", 0.0, 0.55).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	else:
		head_squash = 0.5
		head_off = Vector2(0.0, 14.0)
		tw.tween_property(self, "head_squash", 1.0, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(self, "head_off", Vector2.ZERO, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(self, "bump", 1.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(_after_hit.bind(intruder)).set_delay(0.3)


func enter() -> void:
	state = State.ENTER
	enter_speed = maxf(speed, 110.0)
	mouth_mode = MOUTH_SMILE
	eyes_mode = EYES_HAPPY if randf() < 0.5 else EYES_NORMAL


func celebrate() -> void:
	state = State.CELEBRATE
	celebrate_time = 1.0
	eyes_mode = EYES_HAPPY
	mouth_mode = MOUTH_GRIN
	pocket = false
	say(LINES_SNEAK.pick_random(), 1.3)


# ------------------------------------------------------------------ Lógica
func _after_hit(intruder: bool) -> void:
	if intruder:
		eyes_mode = EYES_SPIRAL
		mouth_mode = MOUTH_WAVY
		say(LINES_HIT.pick_random(), 1.4)
		state = State.FLEE
	else:
		eyes_mode = EYES_ANGRY
		mouth_mode = MOUTH_WAVY
		dizzy = 0.0
		say(LINES_VIP_ANGRY.pick_random(), 2.0)
		state = State.ENTER
		enter_speed = 150.0


func _total_height() -> float:
	return 92.0 * height_scale + 90.0 * height_scale + 6.0 + HEAD_R * 2.0


func _process(delta: float) -> void:
	t += delta
	blink_timer -= delta
	if blink_timer <= 0.0:
		blink = 0.12
		blink_timer = randf_range(1.5, 4.5)
	blink = maxf(0.0, blink - delta)
	if bubble_time > 0.0:
		bubble_time -= delta
	if say_timer > 0.0:
		say_timer -= delta
		if say_timer <= 0.0 and state == State.WALK:
			say(LINES_ANY.pick_random(), 1.7)

	match state:
		State.WALK:
			_update_walk(delta)
		State.FLEE:
			face_dir = -1.0
			position.x -= flee_speed * delta
			walk_phase += delta * 18.0
			rotation = sin(t * 13.0) * 0.2
			dizzy = maxf(0.0, dizzy - delta * 0.35)
			if position.x < -160.0:
				_finish()
		State.ENTER:
			face_dir = 1.0
			position.x += enter_speed * delta
			walk_phase += delta * enter_speed * 0.055
			rotation = lerpf(rotation, 0.0, delta * 6.0)
			if position.x > exit_x:
				_finish()
		State.CELEBRATE:
			celebrate_time -= delta
			rotation = sin(t * 10.0) * 0.15
			if celebrate_time <= 0.0:
				state = State.ENTER
				enter_speed = 240.0
	queue_redraw()


func _update_walk(delta: float) -> void:
	if is_runner and not sprinting and position.x > gate_x - 330.0:
		sprinting = true
		speed *= 2.3
		pocket = false
		say("¡Corre, corre!", 0.9)
	position.x += speed * delta
	walk_phase += delta * speed * (0.045 if sprinting else 0.055)
	rotation = 0.14 if sprinting else 0.0
	if hides_wrist and not sprinting:
		pocket_timer -= delta
		if pocket_timer <= 0.0:
			pocket = not pocket
			pocket_timer = randf_range(1.0, 1.8) if pocket else randf_range(0.5, 0.9)
	if not evaluated and position.x >= gate_x:
		evaluated = true
		reached_gate.emit(self)


func _finish() -> void:
	finished.emit(self)
	queue_free()


func _arm_angles() -> Vector2:
	var s := sin(walk_phase)
	match state:
		State.CELEBRATE:
			return Vector2(-PI * 0.5 - 0.6 + sin(t * 18.0) * 0.35, -PI * 0.5 + 0.6 - sin(t * 18.0) * 0.35)
		State.FLEE:
			return Vector2(-PI * 0.5 - 0.9 + sin(t * 22.0) * 0.7, -PI * 0.5 + 0.9 + cos(t * 22.0) * 0.7)
		State.CAUGHT, State.HIT:
			return Vector2(PI * 0.5 + 0.75, PI * 0.5 - 0.75)
	if sprinting:
		return Vector2(PI * 0.5 + s * 1.0, PI * 0.5 - s * 1.0)
	return Vector2(PI * 0.5 + 0.12 + s * 0.4, PI * 0.5 - 0.12 - s * 0.4)


# ------------------------------------------------------------------ Dibujo
func _draw() -> void:
	var hs := height_scale
	var leg_len := 92.0 * hs
	var torso_len := 90.0 * hs
	var bw := body_w
	var s := sin(walk_phase)
	var moving := state == State.WALK or state == State.ENTER or state == State.FLEE
	var bob := 0.0
	var feet_y := 0.0
	if moving:
		bob = -absf(s) * 5.0
	elif state == State.CELEBRATE:
		bob = -absf(sin(t * 12.0)) * 22.0
		feet_y = bob
	var o := Vector2(0.0, bob)
	if state == State.CAUGHT:
		o.x += sin(t * 70.0) * 2.5

	# Sombra
	draw_set_transform(Vector2(0.0, 2.0), 0.0, Vector2(1.0, 0.22))
	draw_circle(Vector2.ZERO, bw * 0.8, Color(0, 0, 0, 0.35))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var hip := Vector2(0.0, -leg_len) + o
	var shoulder_y := hip.y - torso_len

	# Piernas
	var stride := 0.0
	if moving:
		stride = 20.0 if sprinting else 13.0
	var lf := Vector2(-11.0 + s * stride, feet_y)
	var rf := Vector2(11.0 - s * stride, feet_y)
	if moving:
		lf.y -= maxf(0.0, cos(walk_phase)) * 7.0
		rf.y -= maxf(0.0, -cos(walk_phase)) * 7.0
	var leg_col := skin if outfit == OUTFIT_DRESS else pants
	_limb(hip + Vector2(-11.0, 0.0), lf, 15.0, leg_col)
	_limb(hip + Vector2(11.0, 0.0), rf, 15.0, leg_col)
	_shoe(lf)
	_shoe(rf)

	# Torso
	if outfit == OUTFIT_DRESS:
		var pts := PackedVector2Array([
			Vector2(-bw * 0.45, shoulder_y), Vector2(bw * 0.45, shoulder_y),
			Vector2(bw * 0.75, hip.y + 45.0), Vector2(-bw * 0.75, hip.y + 45.0)])
		_poly_outlined(pts, shirt)
		draw_line(Vector2(-bw * 0.42, hip.y - 20.0), Vector2(bw * 0.42, hip.y - 20.0), accent, 5.0)
	else:
		_rect_outlined(Rect2(-bw * 0.5, shoulder_y, bw, torso_len + 10.0), shirt)
		match outfit:
			OUTFIT_TRACKSUIT:
				draw_line(Vector2(-bw * 0.5 + 6.0, shoulder_y + 6.0), Vector2(-bw * 0.5 + 6.0, hip.y + 8.0), Color.WHITE, 4.0)
				draw_line(Vector2(bw * 0.5 - 6.0, shoulder_y + 6.0), Vector2(bw * 0.5 - 6.0, hip.y + 8.0), Color.WHITE, 4.0)
				draw_line(Vector2(0.0, shoulder_y + 4.0), Vector2(0.0, hip.y + 8.0), Color(0.8, 0.8, 0.85), 2.0)
			OUTFIT_JACKET:
				draw_rect(Rect2(-bw * 0.17, shoulder_y + 2.0, bw * 0.34, torso_len + 6.0), accent)
				draw_line(Vector2(-bw * 0.17, shoulder_y + 2.0), Vector2(-bw * 0.05, shoulder_y + 40.0), OUT, 3.0)
				draw_line(Vector2(bw * 0.17, shoulder_y + 2.0), Vector2(bw * 0.05, shoulder_y + 40.0), OUT, 3.0)
			OUTFIT_TEE:
				draw_circle(Vector2(0.0, shoulder_y + torso_len * 0.38), 10.0, accent)
		draw_rect(Rect2(-bw * 0.5, hip.y - 2.0, bw, 8.0), Color(0.08, 0.08, 0.08))

	# Brazos
	var ang := _arm_angles()
	var arm_len := 84.0 * hs
	_draw_arm(Vector2(-bw * 0.5 + 4.0, shoulder_y + 10.0), ang.x, arm_len, true, hip, bw)
	_draw_arm(Vector2(bw * 0.5 - 4.0, shoulder_y + 10.0), ang.y, arm_len, false, hip, bw)

	# Cuello y cabeza
	draw_rect(Rect2(-8.0, shoulder_y - 12.0, 16.0, 16.0), skin.darkened(0.12))
	var hc := Vector2(0.0, shoulder_y - 6.0 - HEAD_R) + head_off
	draw_set_transform(hc, 0.0, Vector2(2.0 - head_squash, head_squash))
	_draw_head()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Estrellitas de mareo
	if dizzy > 0.05:
		for i in 3:
			var a := t * 6.0 + i * TAU / 3.0
			_star(hc + Vector2(cos(a) * 40.0, -HEAD_R - 6.0 + sin(a) * 9.0), 8.0 * dizzy, Color(1.0, 0.9, 0.2))

	if bubble_time > 0.0 and bubble_text != "":
		_draw_bubble(hc + Vector2(0.0, -HEAD_R - 26.0))


func _draw_arm(sh: Vector2, a: float, length: float, is_left: bool, hip: Vector2, bw: float) -> void:
	var side := -1.0 if is_left else 1.0
	var band_side := band_on_left == is_left
	var long_sleeve := outfit == OUTFIT_TRACKSUIT or outfit == OUTFIT_JACKET
	var sleeve := shirt if outfit != OUTFIT_DRESS else skin
	if pocket and band_side and state == State.WALK and not sprinting:
		var elbow_p := sh + Vector2(side * 20.0, 46.0)
		var pocket_p := Vector2(side * (bw * 0.5 - 8.0), hip.y + 8.0)
		_limb(sh, elbow_p, 15.0, sleeve)
		_limb(elbow_p, pocket_p, 13.0, sleeve if long_sleeve else skin)
		draw_line(pocket_p + Vector2(-11.0, -1.0), pocket_p + Vector2(11.0, -1.0), OUT, 4.0)
		return
	var dir := Vector2.from_angle(a)
	var hand := sh + dir * length
	var elbow := sh + dir * length * 0.52
	var cuff := sh + dir * length * 0.76
	_limb(sh, elbow, 15.0, sleeve)
	if long_sleeve:
		_limb(elbow, cuff, 14.0, sleeve)
		_limb(cuff, hand, 12.0, skin)
	else:
		_limb(elbow, hand, 12.0, skin)
	draw_circle(hand, 11.5, OUT)
	draw_circle(hand, 9.0, skin)

	var b0 := sh + dir * length * 0.80
	var b1 := sh + dir * length * 0.90
	var mid := (b0 + b1) * 0.5
	if band_side and band_kind != BandKind.NONE:
		var col := valid_color if band_kind == BandKind.VALID else fake_color
		var pulse := 0.8 + sin(t * 8.0) * 0.2
		draw_circle(mid, 24.0, Color(col, 0.16 * pulse))
		draw_circle(mid, 16.0, Color(col, 0.3 * pulse))
		_limb(b0, b1, 18.0, col)
		draw_line(b0.lerp(b1, 0.2) + dir.orthogonal() * 4.0, b0.lerp(b1, 0.8) + dir.orthogonal() * 4.0, Color(1, 1, 1, 0.8), 2.0)
	elif band_side and decoy_watch:
		_limb(b0, b1, 14.0, Color(0.15, 0.15, 0.15))
		draw_circle(mid, 7.5, OUT)
		draw_circle(mid, 5.5, Color(0.8, 0.8, 0.85))


func _draw_head() -> void:
	var r := HEAD_R
	var f := face_dir
	# Pelo por detrás
	if hair_style == HAIR_AFRO:
		draw_circle(Vector2(0.0, -8.0), r + 14.0, OUT)
		draw_circle(Vector2(0.0, -8.0), r + 11.5, hair_color)
	elif hair_style == HAIR_LONG:
		_rect_outlined(Rect2(-r - 4.0, -6.0, 2.0 * r + 8.0, r + 36.0), hair_color)
	# Oreja y cara
	draw_circle(Vector2(-f * (r - 3.0), 3.0), 9.0, OUT)
	draw_circle(Vector2(-f * (r - 3.0), 3.0), 6.5, skin)
	draw_circle(Vector2.ZERO, r + 2.5, OUT)
	draw_circle(Vector2.ZERO, r, skin)
	# Pelo por delante
	match hair_style:
		HAIR_SHORT, HAIR_LONG:
			_arc_poly(Vector2.ZERO, r + 2.5, PI + 0.42, TAU - 0.42, hair_color)
		HAIR_SPIKY:
			for i in 5:
				var x := -r * 0.8 + i * r * 0.4
				_poly_outlined(PackedVector2Array([Vector2(x - 9.0, -r * 0.7), Vector2(x + 2.0, -r - 18.0), Vector2(x + 9.0, -r * 0.7)]), hair_color)
			_arc_poly(Vector2.ZERO, r + 2.5, PI + 0.42, TAU - 0.42, hair_color)
		HAIR_BUN:
			draw_circle(Vector2(0.0, -r - 8.0), 15.0, OUT)
			draw_circle(Vector2(0.0, -r - 8.0), 12.5, hair_color)
			_arc_poly(Vector2.ZERO, r + 2.5, PI + 0.42, TAU - 0.42, hair_color)
		HAIR_AFRO:
			_arc_poly(Vector2.ZERO, r + 3.0, PI + 0.3, TAU - 0.3, hair_color)
		HAIR_BALD:
			draw_arc(Vector2(-6.0, -6.0), r * 0.7, PI + 0.6, PI + 1.4, 8, Color(1, 1, 1, 0.5), 4.0)
	# Gorra
	if has_cap:
		_arc_poly(Vector2(0.0, -2.0), r + 4.0, PI + 0.25, TAU - 0.25, cap_color)
		var bx := 0.0 if f > 0.0 else -r - 26.0
		_rect_outlined(Rect2(bx, -r * 0.45 - 6.0, r + 26.0, 8.0), cap_color.darkened(0.25))
		draw_circle(Vector2(0.0, -r - 3.0), 4.0, cap_color.darkened(0.3))

	# Ojos
	var e1 := Vector2(f * 4.0 - 11.0, -1.0)
	var e2 := Vector2(f * 4.0 + 11.0, -1.0)
	for e in [e1, e2]:
		_draw_eye(e, f)
	if eyes_mode == EYES_ANGRY:
		draw_line(e1 + Vector2(-7.0, -12.0), e1 + Vector2(6.0, -7.0), OUT, 3.5)
		draw_line(e2 + Vector2(7.0, -12.0), e2 + Vector2(-6.0, -7.0), OUT, 3.5)
	if sunglasses:
		for e in [e1, e2]:
			draw_rect(Rect2(e.x - 9.0, e.y - 6.0, 18.0, 12.0), Color(0.05, 0.05, 0.08))
			draw_line(e + Vector2(-5.0, -3.0), e + Vector2(-1.0, -3.0), Color(1, 1, 1, 0.6), 2.0)
		draw_line(e1 + Vector2(9.0, -2.0), e2 + Vector2(-9.0, -2.0), Color(0.05, 0.05, 0.08), 3.0)

	# Mofletes y gota de sudor
	if state == State.CAUGHT or state == State.HIT:
		draw_circle(e1 + Vector2(-3.0, 11.0), 5.0, Color(1.0, 0.4, 0.5, 0.45))
		draw_circle(e2 + Vector2(3.0, 11.0), 5.0, Color(1.0, 0.4, 0.5, 0.45))
	if state == State.CAUGHT:
		var dp := Vector2(-f * (r + 4.0), -r * 0.5)
		_poly_outlined(PackedVector2Array([dp + Vector2(0.0, -10.0), dp + Vector2(5.0, 2.0), dp + Vector2(0.0, 6.0), dp + Vector2(-5.0, 2.0)]), Color(0.6, 0.85, 1.0))

	# Boca
	var m := Vector2(f * 4.0, 14.0)
	match mouth_mode:
		MOUTH_SMILE:
			draw_arc(m + Vector2(0.0, -5.0), 8.0, 0.35, PI - 0.35, 10, OUT, 3.0)
		MOUTH_O:
			draw_circle(m, 7.0, OUT)
			draw_circle(m + Vector2(0.0, 1.5), 4.0, Color(0.6, 0.1, 0.15))
		MOUTH_WAVY:
			var pts := PackedVector2Array()
			for i in 7:
				pts.append(m + Vector2(-9.0 + i * 3.0, (2.5 if i % 2 == 0 else -2.5)))
			draw_polyline(pts, OUT, 3.0)
		MOUTH_GRIN:
			_rect_outlined(Rect2(m.x - 10.0, m.y - 5.0, 20.0, 10.0), Color.WHITE)
			draw_line(Vector2(m.x - 10.0, m.y), Vector2(m.x + 10.0, m.y), OUT, 1.5)

	# Chichón del capón
	if bump > 0.01:
		var bp := Vector2(4.0, -r - 2.0 - bump * 5.0)
		draw_circle(bp, 10.0 * bump + 2.5, OUT)
		draw_circle(bp, 10.0 * bump, skin.lerp(Color(1.0, 0.45, 0.45), 0.35))
		draw_circle(bp + Vector2(-3.0, -3.0) * bump, 2.5 * bump, Color(1, 1, 1, 0.6))


func _draw_eye(e: Vector2, f: float) -> void:
	match eyes_mode:
		EYES_NORMAL, EYES_ANGRY:
			if blink > 0.0 and eyes_mode == EYES_NORMAL:
				draw_line(e + Vector2(-5.0, 0.0), e + Vector2(5.0, 0.0), OUT, 2.5)
			else:
				draw_circle(e, 6.5, OUT)
				draw_circle(e, 5.0, Color.WHITE)
				draw_circle(e + Vector2(f * 1.8, 0.5), 2.8, OUT)
		EYES_WIDE:
			draw_circle(e, 9.0, OUT)
			draw_circle(e, 7.5, Color.WHITE)
			draw_circle(e + Vector2(sin(t * 30.0) * 1.5, 0.0), 2.0, OUT)
		EYES_X:
			draw_line(e + Vector2(-5.0, -5.0), e + Vector2(5.0, 5.0), OUT, 3.0)
			draw_line(e + Vector2(-5.0, 5.0), e + Vector2(5.0, -5.0), OUT, 3.0)
		EYES_SPIRAL:
			var pts := PackedVector2Array()
			for i in 22:
				pts.append(e + Vector2.from_angle(i * 0.6 + t * 10.0) * (7.5 * i / 21.0))
			draw_circle(e, 8.5, Color.WHITE)
			draw_polyline(pts, OUT, 2.0)
		EYES_HAPPY:
			draw_arc(e + Vector2(0.0, 3.0), 5.5, PI + 0.3, TAU - 0.3, 8, OUT, 3.0)


func _draw_bubble(anchor: Vector2) -> void:
	var font: Font = VipFx.FUENTE
	var fs := 18
	var tsz := font.get_string_size(bubble_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	draw_set_transform(anchor, -rotation, Vector2.ONE)
	var rect := Rect2(Vector2(-tsz.x * 0.5 - 10.0, -tsz.y - 18.0), tsz + Vector2(20.0, 12.0))
	draw_rect(rect.grow(2.5), OUT)
	draw_rect(rect, Color.WHITE)
	var tail := PackedVector2Array([Vector2(-8.0, rect.end.y - 1.0), Vector2(8.0, rect.end.y - 1.0), Vector2(0.0, rect.end.y + 12.0)])
	draw_colored_polygon(tail, Color.WHITE)
	draw_polyline(PackedVector2Array([tail[0], tail[2], tail[1]]), OUT, 2.5)
	draw_string(font, Vector2(rect.position.x + 10.0, rect.position.y + 6.0 + font.get_ascent(fs)), bubble_text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.1, 0.05, 0.12))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ------------------------------------------------------------------ Helpers
func _shoe(p: Vector2) -> void:
	var x0 := p.x - 9.0 if face_dir > 0.0 else p.x - 15.0
	_rect_outlined(Rect2(x0, p.y - 8.0, 24.0, 10.0), Color(0.12, 0.1, 0.12))


func _limb(a: Vector2, b: Vector2, w: float, col: Color) -> void:
	draw_line(a, b, OUT, w + 5.0)
	draw_circle(a, (w + 5.0) * 0.5, OUT)
	draw_circle(b, (w + 5.0) * 0.5, OUT)
	draw_line(a, b, col, w)
	draw_circle(a, w * 0.5, col)
	draw_circle(b, w * 0.5, col)


func _rect_outlined(r: Rect2, col: Color) -> void:
	draw_rect(r.grow(2.5), OUT)
	draw_rect(r, col)


func _poly_outlined(pts: PackedVector2Array, col: Color) -> void:
	draw_colored_polygon(pts, col)
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, OUT, 3.0)


func _arc_poly(c: Vector2, r: float, from: float, to: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var n := 18
	for i in n + 1:
		pts.append(c + Vector2.from_angle(lerpf(from, to, float(i) / n)) * r)
	_poly_outlined(pts, col)


func _star(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var rr := r if i % 2 == 0 else r * 0.45
		pts.append(c + Vector2.from_angle(-PI * 0.5 + i * TAU / 10.0 + t * 3.0) * rr)
	_poly_outlined(pts, col)
