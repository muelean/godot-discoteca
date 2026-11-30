class_name VipFx
extends RefCounted
## Efectos de cómic: textos flotantes, onomatopeyas y gorras voladoras.

const OUT := Color(0.05, 0.03, 0.08)
# Estilo común de los minijuegos (el de la barra): Outfit para textos, Boldonse para títulos.
const FUENTE := preload("fonts/Outfit-Bold.ttf")
const FUENTE_TITULO := preload("fonts/Boldonse-Regular.ttf")


static func draw_text_centered(ci: CanvasItem, pos: Vector2, text: String, size: int, col: Color, outline := 8) -> void:
	var font: Font = FUENTE
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := pos + Vector2(-w * 0.5, size * 0.35)
	ci.draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, OUT)
	ci.draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


## "+100", "¡COLADO!", etc. Sube y se desvanece.
class FloatText extends Node2D:
	var text := ""
	var color := Color.WHITE
	var size := 30
	var life := 1.2
	var t := 0.0

	func _ready() -> void:
		scale = Vector2(0.4, 0.4)
		create_tween().tween_property(self, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _process(delta: float) -> void:
		t += delta
		position.y -= 55.0 * delta
		modulate.a = clampf((life - t) / 0.35, 0.0, 1.0)
		if t >= life:
			queue_free()

	func _draw() -> void:
		VipFx.draw_text_centered(self, Vector2.ZERO, text, size, color)


## Explosión tipo cómic con onomatopeya ("¡PLAF!", "¡TOC!").
class Burst extends Node2D:
	var text := "¡PLAF!"
	var color := Color(1.0, 0.85, 0.2)
	var t := 0.0
	var life := 0.6
	var seed_rot := 0.0

	func _ready() -> void:
		seed_rot = randf_range(-0.4, 0.4)
		rotation = seed_rot
		scale = Vector2(0.2, 0.2)
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector2(1.25, 1.25), 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(self, "scale", Vector2.ONE, 0.12)

	func _process(delta: float) -> void:
		t += delta
		modulate.a = clampf((life - t) / 0.2, 0.0, 1.0)
		queue_redraw()
		if t >= life:
			queue_free()

	func _draw() -> void:
		var pts := PackedVector2Array()
		var n := 14
		for i in n * 2:
			var r := 78.0 if i % 2 == 0 else 46.0
			r += sin(i * 7.3) * 8.0
			pts.append(Vector2.from_angle(i * PI / n) * Vector2(r * 1.25, r))
		var closed := pts.duplicate()
		closed.append(pts[0])
		draw_colored_polygon(pts, Color(1.0, 0.25, 0.2))
		draw_polyline(closed, VipFx.OUT, 5.0)
		var inner := PackedVector2Array()
		for p in pts:
			inner.append(p * 0.78)
		draw_colored_polygon(inner, color)
		# Líneas de impacto
		for i in 8:
			var d := Vector2.from_angle(i * TAU / 8.0 + 0.2)
			draw_line(d * (95.0 + t * 120.0), d * (120.0 + t * 160.0), Color.WHITE, 4.0)
		VipFx.draw_text_centered(self, Vector2.ZERO, text, 34, Color.WHITE, 10)


## Gorra que sale volando tras la colleja.
class FlyingCap extends Node2D:
	var color := Color.RED
	var vel := Vector2(150.0, -520.0)
	var spin := 12.0
	var ground_y := 610.0
	var landed := false
	var t := 0.0

	func _process(delta: float) -> void:
		t += delta
		if not landed:
			vel.y += 1500.0 * delta
			position += vel * delta
			rotation += spin * delta
			if position.y >= ground_y and vel.y > 0.0:
				position.y = ground_y
				if absf(vel.y) > 250.0:
					vel.y *= -0.35
					vel.x *= 0.6
					spin *= 0.5
				else:
					landed = true
					rotation = 0.15
		if t > 2.8:
			modulate.a = clampf((3.3 - t) / 0.5, 0.0, 1.0)
		if t > 3.3:
			queue_free()

	func _draw() -> void:
		var pts := PackedVector2Array()
		for i in 15:
			pts.append(Vector2.from_angle(lerpf(PI, TAU, i / 14.0)) * 30.0)
		var closed := pts.duplicate()
		closed.append(pts[0])
		draw_colored_polygon(pts, color)
		draw_polyline(closed, VipFx.OUT, 3.0)
		draw_rect(Rect2(0.0, -3.0, 52.0, 8.0).grow(2.5), VipFx.OUT)
		draw_rect(Rect2(0.0, -3.0, 52.0, 8.0), color.darkened(0.25))
		draw_circle(Vector2(0.0, -30.0), 4.0, color.darkened(0.3))
