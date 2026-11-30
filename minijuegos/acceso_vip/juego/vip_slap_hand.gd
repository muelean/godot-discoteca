class_name VipSlapHand
extends Node2D
## La mano del portero. Entra en pantalla, coge impulso, golpea y se va.
## kind = "colleja" (mano abierta a la nuca) o "capon" (puño en la coronilla).

signal impact

const OUT := Color(0.05, 0.03, 0.08)

var kind := "colleja"
var target := Vector2.ZERO
var skin := Color("e8b48f")
var sleeve := Color("15151c")
var cuff := Color("f2f2f2")
var ring := Color(1.0, 0.8, 0.2)


func _ready() -> void:
	var tw := create_tween()
	var away: Vector2
	if kind == "colleja":
		position = target + Vector2(-480.0, -170.0)
		rotation = -0.4
		# Coger impulso
		tw.tween_property(self, "position", target + Vector2(-220.0, -95.0), 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(self, "rotation", -0.95, 0.13)
		# ¡Zasca!
		tw.tween_property(self, "position", target + Vector2(-50.0, 0.0), 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(self, "rotation", 0.25, 0.06)
		away = Vector2(-560.0, -280.0)
	else:
		position = target + Vector2(70.0, -470.0)
		rotation = PI * 0.5 - 0.2
		tw.tween_property(self, "position", target + Vector2(80.0, -210.0), 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(self, "rotation", PI * 0.5 - 0.75, 0.13)
		tw.tween_property(self, "position", target + Vector2(0.0, -34.0), 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(self, "rotation", PI * 0.5, 0.06)
		away = Vector2(90.0, -560.0)
	tw.tween_callback(func() -> void: impact.emit())
	tw.tween_property(self, "scale", Vector2(1.2, 0.8), 0.05)
	tw.tween_property(self, "scale", Vector2.ONE, 0.08)
	tw.tween_interval(0.07)
	tw.tween_property(self, "position", target + away, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)


func _draw() -> void:
	# Manga del portero (se extiende hacia -X, fuera de pantalla)
	draw_rect(Rect2(-700.0, -29.0, 660.0, 58.0), OUT)
	draw_rect(Rect2(-700.0, -26.0, 656.0, 52.0), sleeve)
	draw_line(Vector2(-700.0, -12.0), Vector2(-50.0, -12.0), Color(1, 1, 1, 0.06), 6.0)
	draw_rect(Rect2(-50.0, -27.0, 18.0, 54.0), OUT)
	draw_rect(Rect2(-48.0, -24.0, 14.0, 48.0), cuff)
	if kind == "colleja":
		_open_hand()
	else:
		_fist()


func _open_hand() -> void:
	var fingers := [Vector2(-19.0, 64.0), Vector2(-6.0, 70.0), Vector2(7.0, 66.0), Vector2(19.0, 56.0)]
	# Contorno
	_blob(Rect2(-36.0, -27.0, 54.0, 54.0), 12.0, OUT, 3.0)
	for fy in fingers:
		_capsule(Vector2(10.0, fy.x), Vector2(fy.y, fy.x), 9.5, OUT)
	_capsule(Vector2(-8.0, -20.0), Vector2(16.0, -42.0), 10.0, OUT)
	# Relleno
	_blob(Rect2(-36.0, -27.0, 54.0, 54.0), 12.0, skin, 0.0)
	for fy in fingers:
		_capsule(Vector2(10.0, fy.x), Vector2(fy.y, fy.x), 6.5, skin)
	_capsule(Vector2(-8.0, -20.0), Vector2(16.0, -42.0), 7.0, skin)
	# Anillo de oro y detalles
	draw_rect(Rect2(28.0, -11.0, 7.0, 10.0), ring)
	draw_line(Vector2(-20.0, 8.0), Vector2(4.0, 14.0), skin.darkened(0.2), 2.0)


func _fist() -> void:
	_blob(Rect2(-34.0, -30.0, 58.0, 60.0), 14.0, OUT, 3.0)
	for i in 4:
		draw_circle(Vector2(26.0, -21.0 + i * 14.0), 11.0, OUT)
	_blob(Rect2(-34.0, -30.0, 58.0, 60.0), 14.0, skin, 0.0)
	for i in 4:
		draw_circle(Vector2(26.0, -21.0 + i * 14.0), 8.0, skin)
		draw_line(Vector2(10.0, -14.0 + i * 14.0), Vector2(26.0, -14.0 + i * 14.0), skin.darkened(0.25), 2.0)
	# Pulgar cruzado
	_capsule(Vector2(-12.0, 20.0), Vector2(16.0, 24.0), 10.0, OUT)
	_capsule(Vector2(-12.0, 20.0), Vector2(16.0, 24.0), 7.0, skin)
	draw_rect(Rect2(20.0, -7.0, 10.0, 8.0), ring)


func _capsule(a: Vector2, b: Vector2, r: float, col: Color) -> void:
	draw_line(a, b, col, r * 2.0)
	draw_circle(a, r, col)
	draw_circle(b, r, col)


func _blob(rect: Rect2, corner: float, col: Color, grow: float) -> void:
	var r := rect.grow(grow)
	var c := corner + grow
	draw_rect(Rect2(r.position.x + c, r.position.y, r.size.x - 2.0 * c, r.size.y), col)
	draw_rect(Rect2(r.position.x, r.position.y + c, r.size.x, r.size.y - 2.0 * c), col)
	draw_circle(r.position + Vector2(c, c), c, col)
	draw_circle(r.position + Vector2(r.size.x - c, c), c, col)
	draw_circle(r.position + Vector2(c, r.size.y - c), c, col)
	draw_circle(r.position + Vector2(r.size.x - c, r.size.y - c), c, col)
