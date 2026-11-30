extends Control
## Vida en el mapa: gente bailando en la pista y paseando, focos que barren la pista,
## luces del suelo y neones que laten. Todo se dibuja en PÍXELES DE LA IMAGEN del mapa
## (1375x768) y se escala con ella, así que va con el zoom y el movimiento de la cámara.
##
## Capas: "suelo" (luces de la pista, por debajo de la gente) · la gente · "aire" (focos y neones).

const PISTA := [Vector2(600, 270), Vector2(772, 210), Vector2(967, 302), Vector2(797, 385)]
# Caminos por donde pasea la gente (ida y vuelta)
const CAMINOS := [
	[Vector2(360, 300), Vector2(425, 283), Vector2(495, 268), Vector2(560, 255)],      # delante de la barra
	[Vector2(882, 396), Vector2(930, 386), Vector2(985, 372), Vector2(1008, 380)],   # pasillo junto a la pista
	[Vector2(1038, 453), Vector2(1072, 455), Vector2(1100, 440), Vector2(1128, 426)],  # entrada
	[Vector2(262, 418), Vector2(305, 440), Vector2(352, 462), Vector2(392, 478)],      # terraza
]
# Gente apoyada en la barra
const EN_BARRA := [Vector2(432, 281), Vector2(470, 273), Vector2(512, 263)]
# Focos del techo de la pista (origen) y neones (centro, tamaño, color)
const FOCOS := [Vector2(712, 160), Vector2(810, 132), Vector2(935, 200)]
const NEONES := [
	[Vector2(992, 418), Vector2(150, 60), Color(1.0, 0.2, 0.7)],    # TAQUILLA
	[Vector2(893, 148), Vector2(230, 70), Color(0.3, 0.9, 1.0)],    # DANCE YOUR HEART OUT
	[Vector2(632, 112), Vector2(130, 50), Color(1.0, 0.5, 0.9)],    # LOUNGE VIP
	[Vector2(311, 218), Vector2(60, 60), Color(1.0, 0.25, 0.75)],   # copa de neón
	[Vector2(997, 140), Vector2(60, 60), Color(1.0, 0.3, 0.8)],     # baños
	[Vector2(230, 335), Vector2(110, 60), Color(1.0, 0.8, 0.4)],    # TACO TUESDAY
	[Vector2(612, 152), Vector2(40, 50), Color(1.0, 0.35, 0.8)],    # nota de neón
]
const ROPA := [Color(0.9, 0.2, 0.4), Color(0.2, 0.6, 1.0), Color(1.0, 0.85, 0.2), Color(0.95, 0.95, 0.95), Color(0.15, 0.15, 0.2), Color(0.5, 0.95, 0.4), Color(0.75, 0.35, 1.0), Color(1.0, 0.5, 0.2)]
const PIEL := [Color(0.98, 0.82, 0.68), Color(0.86, 0.64, 0.46), Color(0.62, 0.42, 0.28), Color(0.4, 0.26, 0.17)]
const PELO := [Color(0.1, 0.07, 0.05), Color(0.35, 0.2, 0.1), Color(0.85, 0.7, 0.35), Color(0.6, 0.15, 0.1)]

var transformar: Callable      # imagen → pantalla sin zoom (la pone el mapa)
var t := 0.0
var bailarines: Array = []
var paseantes: Array = []
var quietos: Array = []
var suelo: Control
var aire: Control
var brillo: Texture2D

# Las dos capas de luces se crean aquí; el mapa las añade: suelo, esta (gente), aire.
func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var aditivo := CanvasItemMaterial.new()
	aditivo.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	suelo = Control.new()
	aire = Control.new()
	for c in [suelo, aire]:
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.material = aditivo
	suelo.draw.connect(dibujar_suelo)
	aire.draw.connect(dibujar_aire)
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color(1, 1, 1, 1))
	g.gradient.set_color(1, Color(1, 1, 1, 0))
	brillo = g
	crear_gente()

func crear_gente() -> void:
	for i in 16:
		bailarines.append({"base": punto_en_pista(0.7), "fase": randf() * TAU, "ropa": ROPA.pick_random(), "piel": PIEL.pick_random(), "pelo": PELO.pick_random(), "brazos": randf() < 0.4, "deriva": Vector2(randf_range(-1, 1), randf_range(-1, 1))})
	for c in CAMINOS.size():
		for k in (2 if c == 0 else 1):
			paseantes.append({"camino": c, "d": randf() * longitud(CAMINOS[c]), "sentido": [-1, 1].pick_random(), "vel": randf_range(14, 22), "parado": randf() * 2.0, "ropa": ROPA.pick_random(), "piel": PIEL.pick_random(), "pelo": PELO.pick_random()})
	for p in EN_BARRA:
		quietos.append({"base": p, "fase": randf() * TAU, "ropa": ROPA.pick_random(), "piel": PIEL.pick_random(), "pelo": PELO.pick_random()})

func punto_en_pista(margen: float) -> Vector2:
	var c := (PISTA[0] + PISTA[1] + PISTA[2] + PISTA[3]) / 4.0
	var u := randf()
	var v := randf()
	var p: Vector2 = PISTA[0].lerp(PISTA[1], u).lerp(PISTA[3].lerp(PISTA[2], u), v)
	return c + (p - c) * margen

static func longitud(camino: Array) -> float:
	var l := 0.0
	for i in camino.size() - 1:
		l += camino[i].distance_to(camino[i + 1])
	return l

static func punto_camino(camino: Array, d: float) -> Vector2:
	for i in camino.size() - 1:
		var tramo: float = camino[i].distance_to(camino[i + 1])
		if d <= tramo:
			return camino[i].lerp(camino[i + 1], d / maxf(tramo, 0.001))
		d -= tramo
	return camino[-1]

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	t += delta
	for p in paseantes:
		if p.parado > 0.0:
			p.parado -= delta
			continue
		var l := longitud(CAMINOS[p.camino])
		p.d += p.vel * delta * p.sentido
		if p.d > l or p.d < 0.0:
			p.d = clampf(p.d, 0.0, l)
			p.sentido *= -1
			p.parado = randf_range(0.8, 3.0)   # se para un rato y se da la vuelta
	queue_redraw()
	suelo.queue_redraw()
	aire.queue_redraw()

func poner_transformacion(c: CanvasItem) -> void:
	var o: Vector2 = transformar.call(Vector2.ZERO)
	var k: float = (transformar.call(Vector2(100, 0)) - o).x / 100.0
	c.draw_set_transform(o, 0.0, Vector2(k, k))

# ---------- Gente ----------

func _draw() -> void:
	if transformar.is_null():
		return
	poner_transformacion(self)
	var ritmo := t * TAU * 2.0       # 120 pulsaciones por minuto
	# ordenados por altura para que los de delante tapen a los de detrás
	var todos: Array = []
	for b in bailarines:
		var p: Vector2 = b.base + b.deriva * sin(t * 0.4 + b.fase) * 6.0
		todos.append([p, b, absf(sin(ritmo / 2.0 + b.fase)) * 4.0, b.brazos and sin(ritmo / 4.0 + b.fase) > 0.0, 0.0])
	for w in paseantes:
		var p := punto_camino(CAMINOS[w.camino], w.d)
		var paso := 0.0 if w.parado > 0.0 else sin(t * 9.0 + w.d)
		todos.append([p, w, absf(paso) * 1.5, false, paso])
	for q in quietos:
		todos.append([q.base, q, absf(sin(ritmo / 2.0 + q.fase)) * 1.2, false, 0.0])
	todos.sort_custom(func(a, b): return a[0].y < b[0].y)
	for x in todos:
		dibujar_persona(x[0], x[1], x[2], x[3], x[4])

const TAM_PERSONA := 0.8   # tamaño de la gente (1 = 30 px de alto en la imagen)

func dibujar_persona(pie: Vector2, d: Dictionary, bote: float, brazos_arriba: bool, paso: float) -> void:
	var e := TAM_PERSONA
	var alto := 30.0 * e
	draw_circle(pie + Vector2(0, 0.5), 5.5 * e, Color(0, 0, 0, 0.35))
	var cadera := pie + Vector2(0, -alto * 0.42 - bote * e)
	var pierna := Color(0.12, 0.12, 0.18)
	draw_line(cadera + Vector2(-2, 0) * e, pie + Vector2(-2 + paso * 2.0, 0) * e, pierna, 3.0 * e)
	draw_line(cadera + Vector2(2, 0) * e, pie + Vector2(2 - paso * 2.0, 0) * e, pierna, 3.0 * e)
	var hombros := cadera + Vector2(0, -alto * 0.36)
	draw_colored_polygon(PackedVector2Array([cadera + Vector2(-4, 1) * e, cadera + Vector2(4, 1) * e, hombros + Vector2(5, 0) * e, hombros + Vector2(-5, 0) * e]), d.ropa)
	var c_brazo: Color = d.ropa.darkened(0.15)
	if brazos_arriba:
		draw_line(hombros + Vector2(-4, 1) * e, hombros + Vector2(-8, -9) * e, c_brazo, 2.5 * e)
		draw_line(hombros + Vector2(4, 1) * e, hombros + Vector2(8, -9) * e, c_brazo, 2.5 * e)
	else:
		draw_line(hombros + Vector2(-5, 1) * e, hombros + Vector2(-6 - paso, 10) * e, c_brazo, 2.5 * e)
		draw_line(hombros + Vector2(5, 1) * e, hombros + Vector2(6 + paso, 10) * e, c_brazo, 2.5 * e)
	var cabeza := hombros + Vector2(0, -5) * e
	draw_circle(cabeza, 4.2 * e, d.piel)
	draw_arc(cabeza, 4.2 * e, PI, TAU, 8, d.pelo, 3.0 * e)

# ---------- Luces del suelo de la pista (aditivas) ----------

func dibujar_suelo() -> void:
	if transformar.is_null():
		return
	poner_transformacion(suelo)
	var golpe := pow(absf(sin(t * TAU)), 6.0)        # destello en cada golpe de música
	var tono := fmod(t * 0.05, 1.0)
	suelo.draw_colored_polygon(PackedVector2Array(PISTA), Color.from_hsv(tono, 0.8, 0.25 + 0.2 * golpe, 1.0))
	for i in 7:
		var c := (PISTA[0] + PISTA[2]) / 2.0
		var p := c + Vector2(sin(t * (0.6 + i * 0.13) + i) * 120.0, cos(t * (0.5 + i * 0.11) + i * 2.0) * 50.0)
		var col := Color.from_hsv(fmod(tono + i * 0.14, 1.0), 0.9, 0.6)
		suelo.draw_texture_rect(brillo, Rect2(p - Vector2(40, 20), Vector2(80, 40)), false, col)

# ---------- Focos y neones (aditivos) ----------

func dibujar_aire() -> void:
	if transformar.is_null():
		return
	poner_transformacion(aire)
	var golpe := pow(absf(sin(t * TAU)), 6.0)
	for i in FOCOS.size():
		var origen: Vector2 = FOCOS[i]
		var c := (PISTA[0] + PISTA[1] + PISTA[2] + PISTA[3]) / 4.0
		var destino := c + Vector2(sin(t * (0.7 + i * 0.25) + i * 2.0) * 110.0, sin(t * (0.9 + i * 0.2) + i) * 45.0)
		var lado := (destino - origen).orthogonal().normalized() * 26.0
		var col := Color.from_hsv(fmod(0.55 + i * 0.25 + t * 0.03, 1.0), 0.7, 1.0)
		aire.draw_polygon(PackedVector2Array([origen, destino + lado, destino - lado]),
			PackedColorArray([Color(col, 0.55), Color(col, 0.0), Color(col, 0.0)]))
		aire.draw_texture_rect(brillo, Rect2(destino - Vector2(34, 16), Vector2(68, 32)), false, Color(col, 0.6))
	for i in NEONES.size():
		var n: Array = NEONES[i]
		var latido := 0.55 + 0.25 * sin(t * 2.2 + i * 1.3) + 0.2 * golpe
		if fmod(t * 1.7 + i * 3.1, 9.0) < 0.12:   # de vez en cuando un neón parpadea
			latido *= 0.2
		aire.draw_texture_rect(brillo, Rect2(n[0] - n[1] * 0.8, n[1] * 1.6), false, Color(n[2], latido * 0.55))
