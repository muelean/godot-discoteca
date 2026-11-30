class_name VipBackground
extends Node2D
## Pasillo con alfombra roja que lleva al reservado VIP (zona de sofás del mapa).
## layer = 0 dibuja el fondo; layer = 1 dibuja el poste delantero (por encima de la gente).

const OUT := Color(0.05, 0.03, 0.08)
const W := 1280.0
const H := 720.0
const FLOOR_Y := 480.0
const GOLD := Color(0.95, 0.75, 0.25)

var layer := 0
var gate_x := 980.0
var rope_open := 0.0
var rope_target := 0.0
var t := 0.0
var sparks: Array[Vector3] = []  # x, y, vida


func _process(delta: float) -> void:
	t += delta
	rope_open = move_toward(rope_open, rope_target, delta * 3.5)
	if layer == 0:
		_update_sparks(delta)
	queue_redraw()


func _draw() -> void:
	if layer == 1:
		_draw_post(Vector2(gate_x - 4.0, 668.0), 1.1)
		return
	_draw_wall()
	_draw_dance_door()
	_draw_wall_decor()
	_draw_vip_room()
	_draw_floor()
	_draw_lights()
	_draw_post(Vector2(gate_x + 36.0, 545.0), 0.9)
	_draw_rope()


# ------------------------------------------------------------------ Pared
func _draw_wall() -> void:
	draw_rect(Rect2(0.0, 0.0, W, FLOOR_Y), Color("1c1026"))
	var row := 0
	var brick := Color(1, 1, 1, 0.045)
	for y in range(0, int(FLOOR_Y), 26):
		draw_line(Vector2(0.0, y), Vector2(gate_x + 40.0, y), brick, 2.0)
		var off := 0 if row % 2 == 0 else 30
		for x in range(off, int(gate_x + 40.0), 60):
			draw_line(Vector2(x, y), Vector2(x, y + 26), brick, 2.0)
		row += 1
	draw_rect(Rect2(0.0, FLOOR_Y - 14.0, W, 14.0), Color("0d0812"))


func _draw_dance_door() -> void:
	# Arco hacia la pista, con luces que cambian de color y bailarines
	var rect := Rect2(50.0, 210.0, 200.0, 256.0)
	var col := Color.from_hsv(fmod(t * 0.12, 1.0), 0.75, 0.55)
	draw_rect(rect.grow(8.0), OUT)
	draw_circle(Vector2(150.0, 210.0), 108.0, OUT)
	draw_rect(rect, col)
	draw_circle(Vector2(150.0, 210.0), 100.0, col)
	for i in 6:
		var x := 75.0 + i * 30.0
		var jump := absf(sin(t * 7.5 + i * 1.3)) * 14.0
		var y := 440.0 - jump
		var sil := Color(0.04, 0.02, 0.06, 0.9)
		draw_circle(Vector2(x, y - 62.0), 11.0, sil)
		draw_rect(Rect2(x - 10.0, y - 50.0, 20.0, 50.0), sil)
		var arm := sin(t * 7.5 + i) * 0.6
		draw_line(Vector2(x, y - 45.0), Vector2(x, y - 45.0) + Vector2.from_angle(-PI * 0.5 + arm - 0.5) * 30.0, sil, 6.0)
	draw_rect(Rect2(50.0, 440.0, 200.0, 26.0), Color(0, 0, 0, 0.5))
	_neon_text(Vector2(150.0, 92.0), "PISTA", 30, Color(0.4, 0.9, 1.0))


func _draw_wall_decor() -> void:
	# Cartel de neón "SOLO VIP →" con parpadeo
	var flick := 1.0 if fmod(t, 4.0) > 0.15 else 0.35
	_neon_text(Vector2(560.0, 170.0), "SOLO VIP  >>>", 40, Color(1.0, 0.35, 0.8) * flick)
	# Apliques de pared
	for x in [400.0, 720.0]:
		draw_circle(Vector2(x, 270.0), 70.0, Color(1.0, 0.6, 0.3, 0.06))
		draw_circle(Vector2(x, 270.0), 40.0, Color(1.0, 0.6, 0.3, 0.08))
		draw_rect(Rect2(x - 14.0, 262.0, 28.0, 18.0), GOLD.darkened(0.3))
	# Cuadro con normas
	var r := Rect2(830.0, 230.0, 100.0, 130.0)
	draw_rect(r.grow(6.0), GOLD.darkened(0.2))
	draw_rect(r, Color("2b1838"))
	VipFx.draw_text_centered(self, r.get_center() + Vector2(0.0, -30.0), "VIP", 26, GOLD, 4)
	for i in 4:
		draw_line(r.position + Vector2(18.0, 70.0 + i * 14.0), r.position + Vector2(82.0, 70.0 + i * 14.0), Color(1, 1, 1, 0.25), 3.0)


# ------------------------------------------------------------------ Reservado
func _draw_vip_room() -> void:
	var x0 := gate_x + 20.0
	draw_rect(Rect2(x0, 0.0, W - x0, FLOOR_Y), Color("2a0b33"))
	for x in range(int(x0) + 10, int(W), 34):
		draw_rect(Rect2(x, 0.0, 14.0, FLOOR_Y), Color(0, 0, 0, 0.18))
	draw_rect(Rect2(x0, 150.0, W - x0, 6.0), GOLD.darkened(0.2))
	# Brillo morado del reservado
	draw_circle(Vector2(gate_x + 170.0, 360.0), 200.0, Color(0.8, 0.3, 1.0, 0.07))
	# Neón VIP grande
	var flick := 1.0 if fmod(t + 1.3, 5.0) > 0.12 else 0.4
	_neon_text(Vector2(gate_x + 165.0, 95.0), "VIP", 76, Color(1.0, 0.82, 0.3) * flick)
	# Sofá
	var sofa := Rect2(gate_x + 75.0, 372.0, 220.0, 96.0)
	var red := Color("8b0d2a")
	draw_rect(sofa.grow(3.0), OUT)
	draw_rect(sofa, red)
	draw_rect(Rect2(sofa.position.x - 18.0, sofa.position.y + 34.0, 30.0, 62.0), red.darkened(0.2))
	draw_rect(Rect2(sofa.end.x - 12.0, sofa.position.y + 34.0, 30.0, 62.0), red.darkened(0.2))
	draw_rect(Rect2(sofa.position.x, sofa.position.y + 50.0, sofa.size.x, 46.0), red.lightened(0.1))
	for i in 5:
		draw_circle(sofa.position + Vector2(25.0 + i * 42.0, 24.0), 3.0, red.darkened(0.45))
	# Mesa con botella, cubitera y bengala
	var tc := Vector2(gate_x + 185.0, 470.0)
	draw_rect(Rect2(tc.x - 50.0, tc.y - 24.0, 100.0, 10.0), OUT)
	draw_rect(Rect2(tc.x - 6.0, tc.y - 16.0, 12.0, 30.0), OUT)
	draw_rect(Rect2(tc.x - 26.0, tc.y - 62.0, 20.0, 40.0), Color(0.1, 0.4, 0.2))
	draw_rect(Rect2(tc.x - 20.0, tc.y - 80.0, 8.0, 20.0), Color(0.1, 0.4, 0.2))
	draw_rect(Rect2(tc.x + 8.0, tc.y - 50.0, 28.0, 28.0), Color(0.75, 0.78, 0.82))
	for s in sparks:
		draw_circle(Vector2(s.x, s.y), 2.0 + s.z * 2.0, Color(1.0, 0.85, 0.4, s.z))
	# Cortina
	var cur := Color("4a145c")
	var cpts := PackedVector2Array([Vector2(x0, 0.0), Vector2(x0 + 70.0, 0.0), Vector2(x0 + 22.0, 260.0),
		Vector2(x0 + 40.0, FLOOR_Y), Vector2(x0, FLOOR_Y)])
	draw_colored_polygon(cpts, cur)
	for i in 4:
		draw_line(Vector2(x0 + 8.0 + i * 14.0, 0.0), Vector2(x0 + 6.0 + i * 6.0, 260.0), cur.darkened(0.35), 3.0)
	draw_circle(Vector2(x0 + 20.0, 262.0), 8.0, GOLD)


func _update_sparks(delta: float) -> void:
	var src := Vector2(gate_x + 169.0, 390.0)
	if randf() < 0.7:
		sparks.append(Vector3(src.x, src.y, 1.0))
	var keep: Array[Vector3] = []
	for s in sparks:
		var n := Vector3(s.x + randf_range(-60.0, 60.0) * delta, s.y + randf_range(-90.0, 10.0) * delta, s.z - delta * 1.8)
		if n.z > 0.0:
			keep.append(n)
	sparks = keep


# ------------------------------------------------------------------ Suelo
func _draw_floor() -> void:
	draw_rect(Rect2(0.0, FLOOR_Y, W, H - FLOOR_Y), Color("140b1b"))
	for i in 8:
		var y := FLOOR_Y + pow(i / 8.0, 1.6) * (H - FLOOR_Y)
		draw_line(Vector2(0.0, y), Vector2(W, y), Color(1, 1, 1, 0.03), 2.0)
	# Alfombra roja hasta la cuerda
	var carpet := PackedVector2Array([Vector2(0.0, 528.0), Vector2(gate_x + 40.0, 528.0), Vector2(gate_x, 690.0), Vector2(0.0, 690.0)])
	draw_colored_polygon(carpet, Color("6e0d1c"))
	draw_line(Vector2(0.0, 532.0), Vector2(gate_x + 39.0, 532.0), GOLD, 3.0)
	draw_line(Vector2(0.0, 686.0), Vector2(gate_x + 1.0, 686.0), GOLD, 3.0)
	# Moqueta del VIP
	var vip := PackedVector2Array([Vector2(gate_x + 40.0, 528.0), Vector2(W, 528.0), Vector2(W, 690.0), Vector2(gate_x, 690.0)])
	draw_colored_polygon(vip, Color("3b1450"))
	for i in 10:
		var x := gate_x + 60.0 + i * 34.0
		draw_line(Vector2(x, 528.0), Vector2(x - 40.0, 690.0), Color(1, 1, 1, 0.04), 2.0)
	# Línea de control
	for i in 9:
		var a := Vector2(gate_x + 32.0, 534.0).lerp(Vector2(gate_x - 2.0, 684.0), i / 9.0)
		var b := Vector2(gate_x + 32.0, 534.0).lerp(Vector2(gate_x - 2.0, 684.0), (i + 0.5) / 9.0)
		draw_line(a, b, Color(1.0, 0.85, 0.2, 0.7), 4.0)


func _draw_lights() -> void:
	for i in 3:
		var apex := Vector2(250.0 + i * 300.0, -20.0)
		var ang := sin(t * 0.7 + i * 2.1) * 0.35
		var dir := Vector2.from_angle(PI * 0.5 + ang)
		var base := apex + dir * 760.0
		var side := dir.orthogonal() * 130.0
		var col := Color.from_hsv(fmod(t * 0.08 + i * 0.33, 1.0), 0.6, 1.0, 0.06)
		draw_colored_polygon(PackedVector2Array([apex, base + side, base - side]), col)


# ------------------------------------------------------------------ Cuerda
func _draw_post(base: Vector2, s: float) -> void:
	draw_set_transform(base, 0.0, Vector2(1.0, 0.3))
	draw_circle(Vector2.ZERO, 26.0 * s, OUT)
	draw_circle(Vector2.ZERO, 23.0 * s, GOLD.darkened(0.15))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var h := 80.0 * s
	draw_rect(Rect2(base.x - 7.0 * s, base.y - h, 14.0 * s, h).grow(2.5), OUT)
	draw_rect(Rect2(base.x - 7.0 * s, base.y - h, 14.0 * s, h), GOLD)
	draw_line(Vector2(base.x - 3.0 * s, base.y - h), Vector2(base.x - 3.0 * s, base.y), Color(1, 1, 1, 0.4), 2.0)
	draw_circle(Vector2(base.x, base.y - h - 6.0 * s), 11.0 * s, OUT)
	draw_circle(Vector2(base.x, base.y - h - 6.0 * s), 8.5 * s, GOLD)


func _draw_rope() -> void:
	var a := Vector2(gate_x + 36.0, 545.0 - 72.0)
	var closed_end := Vector2(gate_x - 4.0, 668.0 - 88.0)
	var open_end := a + Vector2(18.0 + sin(t * 3.0) * 5.0, 78.0)
	var b := closed_end.lerp(open_end, rope_open)
	var sag := lerpf(36.0, 8.0, rope_open)
	var ctrl := (a + b) * 0.5 + Vector2(-10.0 * rope_open, sag)
	var pts := PackedVector2Array()
	for i in 17:
		var k := i / 16.0
		pts.append(a.lerp(ctrl, k).lerp(ctrl.lerp(b, k), k))
	draw_polyline(pts, OUT, 13.0)
	draw_polyline(pts, Color("a3122a"), 9.0)
	draw_polyline(pts, Color(1, 1, 1, 0.18), 2.0)
	draw_circle(b, 6.0, GOLD)


func _neon_text(center: Vector2, text: String, size: int, col: Color) -> void:
	var font: Font = VipFx.FUENTE
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := center + Vector2(-w * 0.5, size * 0.35)
	var pulse := 0.85 + sin(t * 3.0) * 0.15
	for g in [14, 9, 5]:
		draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, g, Color(col, 0.12 * pulse))
	draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col.lightened(0.5))
