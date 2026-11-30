extends Control
## Panel del grifo de cerveza. Se abre al hacer clic en los grifos de la barra.
## Mecánica distinta a las copas: el vaso empieza INCLINADO. Con el vaso inclinado cae casi
## todo cerveza; cuanto más recto, más espuma. Lo bien tirado: cerveza hasta la raya verde y
## "dos dedos" de espuma encima. Si te pasas, se sale por el borde.
## Controles: ESPACIO (o mantener el botón "Abrir grifo") abre el grifo,
##            W / ↑ endereza el vaso, S / ↓ lo inclina (o la barra de inclinación).

signal cerrado
signal servir_pulsado
signal tirar_pulsado
signal derramado(cantidad: float)   # cerveza que se ha salido del vaso (fracción de vaso)
signal cambiado                     # para refrescar la comanda

const VASOS := {
	"Caña": {"alto": 230.0, "arriba": 124.0, "abajo": 92.0, "asa": false, "velocidad": 0.85},
	"Jarra": {"alto": 250.0, "arriba": 170.0, "abajo": 162.0, "asa": true, "velocidad": 0.6},
}
const INCLINACION_MAX := 45.0
const VELOCIDAD_GIRO := 75.0        # grados por segundo con el teclado
const CX := 235.0                   # dónde cae el chorro (x, dentro del panel)
const Y_BOCA := 205.0               # altura de la boca del vaso
const Y_CANO := 150.0               # dónde acaba el caño del grifo

var cerveza := "Rubia"
var vaso := "Caña"
var liquido := 0.0
var espuma := 0.0
var angulo := INCLINACION_MAX
var abierto := false
var derrame_pendiente := 0.0
var derramando := 0.0               # para pintar la espuma cayendo
var activo := true                  # false cuando la noche no está en marcha
var objetivo_liquido := Recetas.CERVEZA_LIQUIDO
var objetivo_espuma := Recetas.ESPUMA_NORMAL

var burbujas: Array = []
var botones_cerveza := {}
var botones_vaso := {}
var lectura: Label
var deslizador: HSlider
var boton_abrir: Button
var boton_pulsado := false
var t := 0.0

func _ready() -> void:
	position = Vector2(690, 438)
	size = Vector2(820, 566)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	for i in 26:
		burbujas.append(Vector2(randf_range(-0.42, 0.42), randf()))
	crear_interfaz()

func crear_interfaz() -> void:
	var col := VBoxContainer.new()
	col.position = Vector2(470, 18)
	col.size = Vector2(330, 530)
	col.add_theme_constant_override("separation", 8)
	add_child(col)
	var cab := HBoxContainer.new()
	cab.add_child(PartidaBarra.titulo("GRIFO", 30))
	var hueco := Control.new()
	hueco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cab.add_child(hueco)
	cab.add_child(boton("Cerrar", func(): cerrar(), 17))
	col.add_child(cab)
	col.add_child(PartidaBarra.etiqueta("Cerveza", 18, true, Color(1, 1, 1, 0.7)))
	var fila_c := HBoxContainer.new()
	fila_c.add_theme_constant_override("separation", 6)
	for c in Recetas.CERVEZAS:
		var b := boton(c, elegir_cerveza.bind(c), 18)
		b.toggle_mode = true
		b.add_theme_color_override("font_color", Recetas.color_de(c).lightened(0.35))
		botones_cerveza[c] = b
		fila_c.add_child(b)
	col.add_child(fila_c)
	col.add_child(PartidaBarra.etiqueta("Vaso", 18, true, Color(1, 1, 1, 0.7)))
	var fila_v := HBoxContainer.new()
	fila_v.add_theme_constant_override("separation", 6)
	for v in VASOS:
		var b := boton(v, elegir_vaso.bind(v), 18)
		b.toggle_mode = true
		botones_vaso[v] = b
		fila_v.add_child(b)
	col.add_child(fila_v)
	var ayuda := PartidaBarra.etiqueta("Mantén ESPACIO con el vaso inclinado y enderézalo (W / ↑) al final para hacer la espuma: dos dedos, hasta la raya blanca.", 17, false, Color(1, 1, 1, 0.85))
	ayuda.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ayuda.custom_minimum_size = Vector2(320, 0)
	col.add_child(ayuda)
	lectura = PartidaBarra.etiqueta("", 20, true)
	col.add_child(lectura)
	boton_abrir = boton("Abrir grifo (Espacio)", func(): pass, 19)
	boton_abrir.button_down.connect(func(): boton_pulsado = true)
	boton_abrir.button_up.connect(func(): boton_pulsado = false)
	col.add_child(boton_abrir)
	var fila_s := HBoxContainer.new()
	fila_s.add_theme_constant_override("separation", 8)
	var servir := boton("Servir (Enter)", func(): servir_pulsado.emit(), 20)
	servir.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila_s.add_child(servir)
	fila_s.add_child(boton("Tirar", func(): tirar_pulsado.emit(), 17))
	col.add_child(fila_s)
	# Barra de inclinación (para jugar solo con el ratón)
	var et1 := PartidaBarra.etiqueta("◄ Inclinado", 16, false, Color(1, 1, 1, 0.65))
	et1.position = Vector2(40, 494)
	add_child(et1)
	var et2 := PartidaBarra.etiqueta("Recto ►", 16, false, Color(1, 1, 1, 0.65))
	et2.position = Vector2(370, 494)
	add_child(et2)
	var et3 := PartidaBarra.etiqueta("W / S", 16, true, Color(1, 1, 1, 0.65))
	et3.position = Vector2(212, 494)
	add_child(et3)
	deslizador = HSlider.new()
	deslizador.position = Vector2(40, 518)
	deslizador.size = Vector2(390, 24)
	deslizador.min_value = 0.0
	deslizador.max_value = INCLINACION_MAX
	deslizador.step = 0.5
	deslizador.focus_mode = Control.FOCUS_NONE
	deslizador.value_changed.connect(func(v): angulo = INCLINACION_MAX - v)
	add_child(deslizador)
	elegir_cerveza("Rubia")
	elegir_vaso("Caña")

func boton(texto: String, accion: Callable, tam: int) -> Button:
	var b := Button.new()
	b.text = texto
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", tam)
	b.pressed.connect(accion)
	return b

# ---------- Abrir / cerrar ----------

func abrir() -> void:
	visible = true
	SonidoBarra.tocar("seleccion", -10.0)
	cambiado.emit()

func cerrar() -> void:
	parar_chorro()
	visible = false
	cerrado.emit()
	cambiado.emit()

func elegir_cerveza(c: String) -> void:
	if abierto: return
	cerveza = c
	for k in botones_cerveza:
		botones_cerveza[k].button_pressed = k == c
	queue_redraw()
	cambiado.emit()

func elegir_vaso(v: String) -> void:
	if abierto: return
	if v != vaso and liquido + espuma > 0.02:
		tirar_pulsado.emit()   # cambiar de vaso = tirar lo que hay
	vaso = v
	for k in botones_vaso:
		botones_vaso[k].button_pressed = k == v
	queue_redraw()
	cambiado.emit()

func vaciar() -> void:
	parar_chorro()
	liquido = 0.0
	espuma = 0.0
	derramando = 0.0
	angulo = INCLINACION_MAX
	deslizador.set_value_no_signal(0.0)
	queue_redraw()
	cambiado.emit()

func hay_algo() -> bool:
	return liquido + espuma > 0.02

# La raya verde y la blanca se ajustan a lo que pide el cliente (más o menos espuma)
func poner_objetivo(bebida: Dictionary) -> void:
	if bebida.is_empty() or not Recetas.es_cerveza(bebida):
		objetivo_espuma = Recetas.ESPUMA_NORMAL
	else:
		objetivo_espuma = bebida.espuma
	objetivo_liquido = Recetas.CERVEZA_LIQUIDO + Recetas.ESPUMA_NORMAL - objetivo_espuma

# ---------- Física de la cerveza ----------

func _process(delta: float) -> void:
	if not visible:
		return
	t += delta
	var quiere_abrir := activo and (Input.is_action_pressed("barra_echar") or boton_pulsado)
	if quiere_abrir and not abierto:
		abierto = true
		SonidoBarra.empezar_vertido()
	elif not quiere_abrir and abierto:
		parar_chorro()
	# inclinación con el teclado
	if activo:
		if Input.is_action_pressed("barra_enderezar"):
			angulo = maxf(0.0, angulo - VELOCIDAD_GIRO * delta)
		if Input.is_action_pressed("barra_inclinar"):
			angulo = minf(INCLINACION_MAX, angulo + VELOCIDAD_GIRO * delta)
		deslizador.set_value_no_signal(INCLINACION_MAX - angulo)
	var recto := 1.0 - angulo / INCLINACION_MAX
	if abierto:
		var entra: float = PartidaBarra.velocidad_vertido() * VASOS[vaso].velocidad * delta
		var parte_espuma: float = lerpf(0.05, 0.7, pow(recto, 1.5))
		liquido += entra * (1.0 - parte_espuma)
		espuma += entra * parte_espuma * 1.6   # la espuma ocupa más
	# la espuma se va bajando poco a poco (y deja algo de cerveza)
	if espuma > 0.0:
		var baja := minf(espuma, 0.03 * delta)
		espuma -= baja
		liquido += baja * 0.3
	# un vaso inclinado se sale antes
	var cabe := 1.0 - 0.12 * (1.0 - recto)
	var total := liquido + espuma
	derramando = maxf(0.0, derramando - delta)
	if total > cabe:
		var sobra := total - cabe
		derrame_pendiente += sobra
		derramando = 0.4
		var de_espuma := minf(espuma, sobra)
		espuma -= de_espuma
		liquido -= sobra - de_espuma
	queue_redraw()
	actualizar_lectura()

func parar_chorro() -> void:
	if abierto:
		abierto = false
		SonidoBarra.parar_vertido()
	if derrame_pendiente > 0.005:
		derramado.emit(derrame_pendiente)
	derrame_pendiente = 0.0
	cambiado.emit()

func actualizar_lectura() -> void:
	var cl := Color(0.4, 1, 0.55) if absf(liquido - objetivo_liquido) <= 0.03 else Color(1, 0.85, 0.35)
	var ce := Color(0.4, 1, 0.55) if absf(espuma - objetivo_espuma) <= 0.03 else Color(1, 0.85, 0.35)
	lectura.text = "Cerveza %d%%   ·   Espuma %d%%" % [roundi(liquido * 100), roundi(espuma * 100)]
	lectura.add_theme_color_override("font_color", cl.lerp(ce, 0.5) if liquido + espuma > 0.02 else Color.WHITE)

# ---------- Dibujo ----------

func poligono_vaso(recto_del_todo: bool = false) -> PackedVector2Array:
	var v: Dictionary = VASOS[vaso]
	var pts := PackedVector2Array([
		Vector2(-v.arriba / 2.0, 0), Vector2(v.arriba / 2.0, 0),
		Vector2(v.abajo / 2.0, v.alto), Vector2(-v.abajo / 2.0, v.alto)])
	var rot := 0.0 if recto_del_todo else deg_to_rad(angulo)
	var res := PackedVector2Array()
	for p in pts:
		res.append(Vector2(CX, Y_BOCA) + p.rotated(rot))
	return res

static func area(poly: PackedVector2Array) -> float:
	var a := 0.0
	for i in poly.size():
		var p: Vector2 = poly[i]
		var q: Vector2 = poly[(i + 1) % poly.size()]
		a += p.x * q.y - q.x * p.y
	return absf(a) / 2.0

# Parte del vaso que queda por debajo de la altura y
func por_debajo(poly: PackedVector2Array, y: float) -> Array:
	var caja := PackedVector2Array([Vector2(-2000, y), Vector2(4000, y), Vector2(4000, 4000), Vector2(-2000, 4000)])
	return Geometry2D.intersect_polygons(poly, caja)

func area_debajo(poly: PackedVector2Array, y: float) -> float:
	var a := 0.0
	for p in por_debajo(poly, y):
		a += area(p)
	return a

# Altura (y de pantalla) a la que llega una fracción del vaso, con el líquido siempre horizontal
func altura_de(poly: PackedVector2Array, fraccion: float) -> float:
	var arriba := INF
	var abajo := -INF
	for p in poly:
		arriba = minf(arriba, p.y)
		abajo = maxf(abajo, p.y)
	var objetivo := clampf(fraccion, 0.0, 1.0) * area(poly)
	for i in 22:
		var medio := (arriba + abajo) / 2.0
		if area_debajo(poly, medio) > objetivo:
			arriba = medio
		else:
			abajo = medio
	return (arriba + abajo) / 2.0

func _draw() -> void:
	draw_style_box(PartidaBarra.caja(Color(0.06, 0.02, 0.09, 0.94), Color(PartidaBarra.CIAN, 0.8), 18, 3, 0), Rect2(Vector2.ZERO, size))
	var color: Color = Recetas.color_de(cerveza)
	# --- grifo (barra cromada, cuerpo, caño y palanca del color de la cerveza)
	var metal := Color(0.78, 0.8, 0.86)
	draw_style_box(PartidaBarra.caja(Color(0.5, 0.52, 0.58), Color(0.85, 0.87, 0.92), 8, 2, 0), Rect2(CX - 95, 62, 190, 22))
	draw_style_box(PartidaBarra.caja(metal, Color(1, 1, 1, 0.6), 10, 2, 0), Rect2(CX - 20, 80, 40, 44))
	draw_rect(Rect2(CX - 7, 122, 14, Y_CANO - 122), metal.darkened(0.2))
	draw_rect(Rect2(CX - 10, Y_CANO - 6, 20, 6), metal.darkened(0.35))
	var giro := 0.5 if abierto else 0.0   # la palanca se echa hacia delante al abrir
	var base_palanca := Vector2(CX, 82)
	var punta := base_palanca + Vector2(0, -62).rotated(giro)
	draw_line(base_palanca, punta, color.darkened(0.1), 16.0)
	draw_circle(punta, 13, color.lightened(0.2))
	draw_circle(base_palanca, 9, metal)
	draw_string(PartidaBarra.fuente_negrita, Vector2(30, 44), cerveza.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, color.lightened(0.4))
	# --- vaso
	var poly := poligono_vaso()
	draw_colored_polygon(poly, Color(0.85, 0.9, 1.0, 0.07))
	var y_liquido := altura_de(poly, liquido)
	var y_espuma := altura_de(poly, liquido + espuma)
	# chorro
	if abierto:
		var hasta := y_espuma if liquido + espuma > 0.01 else poly[2].y
		var onda := sin(t * 40.0) * 1.2
		draw_line(Vector2(CX + onda, Y_CANO), Vector2(CX, maxf(hasta, Y_BOCA)), Color(color, 0.95), 8.0)
	# cerveza
	if liquido > 0.002:
		for p in por_debajo(poly, y_liquido):
			draw_colored_polygon(p, Color(color, 0.92))
		dibujar_burbujas(poly, y_liquido)
	# espuma
	if espuma > 0.002:
		var caja := PackedVector2Array([Vector2(-2000, y_espuma), Vector2(4000, y_espuma), Vector2(4000, y_liquido), Vector2(-2000, y_liquido)])
		var crema := Color(1.0, 0.97, 0.88)
		for p in Geometry2D.intersect_polygons(poly, caja):
			draw_colored_polygon(p, crema)
		dibujar_corona(poly, y_espuma, crema)
	if derramando > 0.0:
		var d: Vector2 = poly[1]
		draw_line(d, d + Vector2(4, 120), Color(1.0, 0.97, 0.88, 0.9), 7.0)
	# rayas objetivo: hasta dónde tiene que llegar la cerveza (verde) y la espuma (blanca)
	dibujar_raya(poly, objetivo_liquido, Color(0.35, 1.0, 0.55, 0.95))
	dibujar_raya(poly, objetivo_liquido + objetivo_espuma, Color(1, 1, 1, 0.9))
	# contorno del cristal
	var borde := poly.duplicate()
	borde.append(poly[0])
	draw_polyline(borde, Color(0.9, 0.95, 1.0, 0.85), 4.0, true)
	if VASOS[vaso].asa:
		var rot := deg_to_rad(angulo)
		var v: Dictionary = VASOS[vaso]
		var asa := PackedVector2Array()
		for i in 13:
			var a := -PI / 2.0 + PI * i / 12.0
			asa.append(Vector2(CX, Y_BOCA) + (Vector2(v.arriba / 2.0 + 4, v.alto * 0.45) + Vector2(cos(a) * 42, sin(a) * 70)).rotated(rot))
		draw_polyline(asa, Color(0.9, 0.95, 1.0, 0.85), 9.0, true)
	# brillo del cristal
	var rot2 := deg_to_rad(angulo)
	var b0 := Vector2(CX, Y_BOCA) + Vector2(-VASOS[vaso].arriba / 2.0 + 16, 18).rotated(rot2)
	var b1 := Vector2(CX, Y_BOCA) + Vector2(-VASOS[vaso].abajo / 2.0 + 14, VASOS[vaso].alto - 20).rotated(rot2)
	draw_line(b0, b1, Color(1, 1, 1, 0.25), 6.0)

# Raya horizontal (discontinua) a la altura que tendría el líquido con esa fracción del vaso,
# con la inclinación de ahora: cuando la superficie toca la raya, llevas esa cantidad.
func dibujar_raya(poly: PackedVector2Array, fraccion: float, color: Color) -> void:
	var y := altura_de(poly, fraccion)
	var xs := cortes(poly, y)
	if xs.size() < 2:
		return
	var x0: float = xs.min() - 10.0
	var x1: float = xs.max() + 10.0
	var x := x0
	while x < x1:
		draw_line(Vector2(x, y), Vector2(minf(x + 10.0, x1), y), color, 3.0)
		x += 16.0

# Puntos donde la horizontal y corta el contorno del vaso
func cortes(poly: PackedVector2Array, y: float) -> Array:
	var xs: Array = []
	for i in poly.size():
		var p: Vector2 = poly[i]
		var q: Vector2 = poly[(i + 1) % poly.size()]
		if (p.y - y) * (q.y - y) <= 0.0 and absf(q.y - p.y) > 0.001:
			xs.append(lerpf(p.x, q.x, (y - p.y) / (q.y - p.y)))
	return xs

func dibujar_burbujas(poly: PackedVector2Array, y_liquido: float) -> void:
	var rot := deg_to_rad(angulo)
	var v: Dictionary = VASOS[vaso]
	for i in burbujas.size():
		var bu: Vector2 = burbujas[i]
		var fy := fposmod(bu.y - t * (0.25 + 0.15 * (i % 3)), 1.0)
		var local := Vector2(bu.x * lerpf(v.arriba, v.abajo, fy), fy * v.alto)
		var p := Vector2(CX, Y_BOCA) + local.rotated(rot)
		if p.y > y_liquido + 3 and Geometry2D.is_point_in_polygon(p, poly):
			draw_circle(p, 2.0 + (i % 3) * 0.7, Color(1, 1, 0.9, 0.55))

# Borde de espuma con "bolitas" a lo ancho del vaso
func dibujar_corona(poly: PackedVector2Array, y: float, crema: Color) -> void:
	var xs := cortes(poly, y)
	if xs.size() < 2:
		return
	var x0: float = xs.min()
	var x1: float = xs.max()
	var n := maxi(3, int((x1 - x0) / 14.0))
	for i in n + 1:
		var x := lerpf(x0 + 5, x1 - 5, float(i) / n)
		draw_circle(Vector2(x, y + 1 + sin(i * 2.3) * 1.5), 7.0 + 2.0 * absf(sin(i * 1.7)), crema)
