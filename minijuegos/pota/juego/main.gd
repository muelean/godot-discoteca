extends Node2D
## POTA EXPRESS - minijuego de la pista de baile (Godot 4.2+, pensado para 4.7)
##
## Cinco borrachos a punto de echar la pota en mitad de la pista, uno detrás de otro
## y cada vez más difícil. Los llevas en brazos (vista en primera persona) y tienes
## que cruzar la pista esquivando a la gente hasta el cubo de basura del fondo antes
## de que revienten. Si te chocas con alguien... se lo echan encima.
## Tres víctimas en toda la noche y a la calle.
##
## Integración: instancia main.tscn, pon `standalone = false`, escucha
## `minijuego_terminado(pts, vidas_restantes)` y quítalo del árbol.

signal minijuego_terminado(pts: int, vidas_restantes: int)

@export var standalone: bool = true

## --- Integración con el mapa de la discoteca ---
var salida_esc := false        # true si se ha salido con Esc (el mapa lo cuenta como abandonado)
var nivel_inicial := 1          # primer borracho (1-5) y último del turno: el mapa los elige según la noche
var nivel_final := 5

enum Fase { TITULO, JUGANDO, ENTRE_NIVELES, FIN }
enum Estado { ANDANDO, CHOQUE, LLEGADA, POTA_TOTAL }

# ------------------------------------------------------------------ ajustes
const ANCHO := 1280.0
const ALTO := 720.0
const CENTRO := Vector2(640.0, 360.0)

# Cámara (debe coincidir con los uniforms de sala.gdshader)
const FOCAL := 700.0
const HORIZONTE := 300.0
const CAM_H := 1.6
const SALA_ORIGEN := Vector2(-160.0, -160.0)
const SALA_TAM := Vector2(1600.0, 1040.0)

# Sala (metros)
const MEDIO_ANCHO := 7.5
const LIMITE_X := 5.0                  # hasta dónde puedes moverte de lado
const FONDO_Z := 50.0
const CUBO_Z := 48.4
const Z_LLEGADA := 45.4                # aquí se para el jugador (a 3 m del cubo)
const ANCHO_LLEGADA := 1.5             # hay que llegar centrado al cubo

# Jugador
const VEL_BASE := 3.0                  # m/s hacia delante
const VEL_RAPIDO := 4.8                # con W / flecha arriba
const VEL_LENTO := 1.4                 # con S / flecha abajo
const VEL_LATERAL := 4.2
const ACEL_LATERAL := 14.0

# Náusea (el tiempo de cada nivel; cuánto aguanta cada borracho está en NIVELES)
const NAUSEA_RAPIDO := 1.5             # correr le revuelve más
const NAUSEA_CHOQUE := 12.0            # cada choque suma esto (%)
const VICTIMAS_MAX := 3                # = vidas, para toda la noche

# Puntos
const PUNTOS_LLEGAR := 500
const PUNTOS_POR_NIVEL := 150          # cada nivel da más por llegar
const PUNTOS_POR_ESTOMAGO := 5         # por cada % de náusea que te sobre al llegar
const PUNTOS_ESQUIVA := 50             # pasar rozando a alguien
const PUNTOS_CHOQUE := 150             # se restan

# Colisiones
const DZ_CHOQUE := 1.15                # profundidad a la que "llegas" a alguien
const ANCHO_CHOQUE := 0.72             # |dx| menor que esto = choque
const ANCHO_ESQUIVA := 1.2             # |dx| menor que esto = por los pelos

# Los borrachos de la noche, de más fácil a más difícil.
#  nausea: segundos andando a ritmo normal hasta que revienta (la pista se cruza en ~15 s)
#  sep: separación entre filas de gente (m) · p2/p3: prob. de filas de 2/3 personas
#  loco: prob. de que alguien cruce media pista bailando · hueco: hueco libre mínimo por fila (m)
#  congas/camareros/pogos: cuántos hay · fans: prob. de que alguien se te eche encima
#  revolverse: cada cuántos segundos se retuerce [mín, máx] · empuje: cuánto te desvía
#  apagones: la luz se va a ratos
const NIVELES := [
	{"id": "novio", "nombre": "EL NOVIO", "nausea": 24.0, "sep": [2.6, 3.4], "p2": 0.35, "p3": 0.08,
		"loco": 0.1, "hueco": 3.0, "congas": 1, "camareros": 0, "fans": 0.0, "pogos": 0,
		"revolverse": [6.0, 9.0], "empuje": 2.4, "apagones": false,
		"lema": "Despedida de soltero. Ha mezclado todo lo que había en la barra.",
		"radio": "El novio de la despedida está a punto de potar en mitad de la pista. Llévalo al cubo del fondo. ¡Y que no salpique!",
		"fan": "¡¡FOTO CON EL NOVIO!!",
		"frases": ["Me caso mañana, ¿sabes?", "¿Dónde está la novia?", "¡Vivan los novios! ...yo."]},
	{"id": "guiri", "nombre": "EL GUIRI", "nausea": 22.5, "sep": [2.4, 3.1], "p2": 0.45, "p3": 0.14,
		"loco": 0.16, "hueco": 2.7, "congas": 1, "camareros": 2, "fans": 0.0, "pogos": 0,
		"revolverse": [5.0, 8.0], "empuje": 2.8, "apagones": false,
		"lema": "Chanclas con calcetines. Se ha bebido la sangría como si fuera agua.",
		"radio": "Ahora un guiri: chanclas, calcetines y dos litros de sangría. Ojo, que hay camareros cruzando la pista con bandejas.",
		"fan": "¡¡SELFIE CON EL GUIRI!!",
		"frases": ["Very good this party...", "¿Dónde está... la playa?", "Sangría for everybody!", "Olé... paella... olé..."]},
	{"id": "cumple", "nombre": "EL CUMPLEAÑERO", "nausea": 21.0, "sep": [2.2, 2.9], "p2": 0.5, "p3": 0.22,
		"loco": 0.22, "hueco": 2.4, "congas": 1, "camareros": 2, "fans": 0.12, "pogos": 1,
		"revolverse": [4.5, 7.0], "empuje": 3.0, "apagones": false,
		"lema": "Cumple 30. Se ha tomado un chupito por año.",
		"radio": "El del cumpleaños: treinta chupitos, uno por año. Cuidado, que hay gente que se te tira encima a felicitarle. Y hay pogo.",
		"fan": "¡¡FELICIDADES, CAMPEÓN!!",
		"frases": ["Treinta tacos... estoy mayor...", "¡Cumpleaños feliiiz!", "Me quiero morir. Pero de fiesta.", "¿Y la tarta?"]},
	{"id": "corbata", "nombre": "EL DE LA CENA DE EMPRESA", "nausea": 19.5, "sep": [2.0, 2.7], "p2": 0.55, "p3": 0.3,
		"loco": 0.28, "hueco": 2.2, "congas": 2, "camareros": 3, "fans": 0.18, "pogos": 1,
		"revolverse": [4.0, 6.5], "empuje": 3.3, "apagones": true,
		"lema": "Cena de empresa. Corbata en la cabeza y barra libre de cava.",
		"radio": "Cena de empresa: el de la corbata en la cabeza está a punto. Y la luz de la pista está fallando, ojo con los apagones.",
		"fan": "¡¡JEFE, SUBIDA DE SUELDO!!",
		"frases": ["Mañana tengo reunión a las ocho...", "Soy el director regional...", "Que no se entere Recursos Humanos.", "¡Os quiero a todos! Menos a Contabilidad."]},
	{"id": "platano", "nombre": "EL PLÁTANO", "nausea": 18.0, "sep": [1.8, 2.5], "p2": 0.6, "p3": 0.38,
		"loco": 0.34, "hueco": 2.0, "congas": 2, "camareros": 3, "fans": 0.25, "pogos": 2,
		"revolverse": [3.5, 6.0], "empuje": 3.6, "apagones": true,
		"lema": "Disfrazado de plátano. Nadie sabe de qué fiesta viene.",
		"radio": "Último del turno y el peor: el disfrazado de plátano. La pista está a reventar. Que no salpique, por favor te lo pido.",
		"fan": "¡¡UN PLÁTANO!! ¡¡FOTO!!",
		"frases": ["Soy un plátano. Respétame.", "¿Habéis visto a mis amigos? Van de mono.", "Estoy maduro... muy maduro...", "Pélame... no, mejor no."]},
]

# Personas
const PX_POR_METRO := 337.0            # el lienzo de 300x640 mide 1,75 m de persona
const PIES_LIENZO := 617.0
const CENTRO_LIENZO := 150.0
const BPM := 124.0
const GRAVEDAD := Vector2(0.0, 1600.0)

const PIELES := [Color(0.98, 0.84, 0.74), Color(0.93, 0.75, 0.61), Color(0.78, 0.58, 0.43),
	Color(0.58, 0.40, 0.28), Color(0.38, 0.25, 0.18)]
const PELOS := [Color(0.13, 0.11, 0.10), Color(0.36, 0.23, 0.15), Color(0.88, 0.72, 0.46),
	Color(0.68, 0.31, 0.16), Color(0.72, 0.72, 0.72)]
const ROPA := [Color(0.12, 0.12, 0.13), Color(0.85, 0.85, 0.82), Color(0.2, 0.23, 0.32),
	Color(0.45, 0.08, 0.12), Color(0.18, 0.3, 0.22), Color(0.5, 0.42, 0.32), Color(0.32, 0.32, 0.35),
	Color(0.55, 0.2, 0.4), Color(0.75, 0.7, 0.6), Color(0.9, 0.75, 0.2), Color(0.2, 0.5, 0.75)]
const VAQUEROS := [Color(0.3, 0.42, 0.62), Color(0.16, 0.2, 0.3), Color(0.12, 0.12, 0.13), Color(0.45, 0.55, 0.7)]
const CHANDAL := [Color(0.12, 0.14, 0.35), Color(0.1, 0.1, 0.11), Color(0.45, 0.08, 0.1), Color(0.35, 0.36, 0.38)]
const GORRAS := [Color(0.1, 0.1, 0.11), Color(0.8, 0.2, 0.2), Color(0.2, 0.25, 0.5), Color(0.85, 0.85, 0.82)]
const LUCES := [Color(1.0, 0.55, 0.9), Color(0.75, 0.6, 1.0), Color(0.6, 0.7, 1.0), Color(0.6, 0.95, 1.0)]

# Textos
const FRASES_BORRACHO := ["Te quiero mucho, tío...", "Estoy bien... estoy bien...",
	"Ponme otro...", "Esta canción es mía...", "No me sueltes, eh...",
	"Qué bonitas las luces...", "Tú eres mi mejor amigo...", "¿Y mi chaqueta?", "Shhh... no se lo digas a nadie."]
const FRASES_MAREO := ["Ay... ay ay...", "Que viene... que viene...", "Para, para, PARA...", "Mmmmfff...",
	"No me encuentro bien...", "Glup."]
const FRASES_REVOLVERSE := ["¡SUÉLTAME, QUE BAILO!", "¡QUIERO BAILAR!", "¡ESA ES MI CANCIÓN!", "¡OTRA RONDA!"]
const FRASES_CAMARERO := ["¡Paso, paso!", "¡Que quema!", "¡Ojo, bandeja!", "¡Abran paso!"]
const FRASES_PERDON := ["...perdón.", "Eso no era mío.", "Ya estoy mejor... no.", "Te invito a una, ¿vale?",
	"Uy. Lo siento, cariño.", "Huele a gloria, ¿eh?"]
const FRASES_VICTIMA := ["¡¡MI CAMISA NUEVA!!", "¡¡TÍO, QUÉ ASCO!!", "¡¡EN EL PELO NO, EN EL PELO NO!!",
	"¡¡ME HA DADO EN LA BOCA!!", "¡¡LLAMAD A SEGURIDAD!!", "¡¡QUE ES ANTE, CHAVAL!!", "¿¿EN SERIO??",
	"¡¡QUE ME CASO YO TAMBIÉN!!", "¡¡ME VOY A CASA!!", "¡¡ESTO ES ALQUILADO!!"]
const FRASES_GENTE_CERCA := ["¡No, no, no, no!", "¡Aparta eso!", "¡Que vomita!", "¡Ni se te ocurra!",
	"¡Por ahí no!", "¡Que viene el novio!"]
const FRASES_GENTE := ["¡Temazo!", "¡Uuuuh!", "¿Ese no es el novio?", "Ánimo, campeón.", "¡Vivan los novios!",
	"Qué cruz...", "Jajajaja", "¡Grábalo, grábalo!"]


# ------------------------------------------------------------------ estado
var fase: int = Fase.TITULO
var nivel: int = 0
var cfg: Dictionary = {}              # NIVELES[nivel]
var niveles_superados: int = 0
var esquivas_noche: int = 0
var estado: int = Estado.ANDANDO
var tex: Dictionary = {}
var snd: Dictionary = {}
var f_cond: Font
var f_cond_b: Font
var f_serif_b: Font
var f_serif_i: Font

var cam_x: float = 0.0
var cam_z: float = 0.0
var vel_x: float = 0.0
var vel_z: float = 0.0
var corriendo: bool = false
var nausea: float = 0.0
var victimas: int = 0
var esquivas: int = 0
var puntos: int = 0
var mejor: int = 0
var invulnerable: float = 0.0
var t_mundo: float = 0.0               # reloj del mundo (se ralentiza en las cinemáticas)
var t_global: float = 0.0
var escala_tiempo: float = 1.0
var fase_paso: float = 0.0
var fin_bloqueo: float = 0.0
var avisado_verde: bool = false
var avisada_conga: bool = false
var avisado_centro: bool = false
var z_congas: Array = []
# apagones
var oscuridad: float = 0.0
var t_apagon: float = 0.0
var avisado_apagon: bool = false
var tw_apagon: Tween

# revolverse: el borracho se retuerce y te desvía
var t_revolverse: float = 0.0
var revolviendo: float = 0.0
var empuje_revolverse: float = 0.0

# cámara de las cinemáticas (propiedades para poder usar tweens)
var zoom: float = 1.0
var foco: Vector2 = CENTRO
var foco_destino: Vector2 = CENTRO
var temblor: float = 0.0
var flash: float = 0.0

var gente: Array = []                  # Dictionary por persona de la pista
var chorros: Array = []                # emisores de vómito activos
var gotas: Array = []                  # trozos de vómito en vuelo
var t_frase: float = 0.0
var t_frase_gente: float = 0.0

# nodos
var mundo: Node2D
var sala: ColorRect
var sala_mat: ShaderMaterial
var nodo_gente: Node2D
var cubo: Sprite2D
var luz_cubo: Sprite2D
var haces: Array = []
var porteo: Node2D
var cabeza: Sprite2D
var brazo: Sprite2D
var cuerpo: Sprite2D
var capa_vomito: CanvasLayer
var capa_hud: CanvasLayer
var lbl_puntos: Label
var lbl_victimas: Label
var lbl_distancia: Label
var barra_fondo: Panel
var barra_nausea: ColorRect
var lbl_nausea: Label
var bocadillo: PanelContainer
var lbl_bocadillo: Label
var t_bocadillo: float = 0.0
var radio_panel: Panel
var radio_sb: StyleBoxFlat
var lbl_radio_titulo: Label
var lbl_radio: Label
var cola_msgs: Array = []
var t_msg: float = 0.0
var lbl_grande: Label
var overlay: Control
var ov_titulo: Label
var ov_texto: Label
var ov_retrato: TextureRect
var lbl_nivel: Label
var musica: AudioStreamPlayer


# ------------------------------------------------------------------ arranque
func _ready() -> void:
	randomize()
	_cargar_recursos()
	_crear_mundo()
	_crear_porteo()
	_crear_hud()
	_crear_audio()
	_mostrar_titulo()


func _cargar_recursos() -> void:
	var nombres: Array = ["pared_fondo", "cubo", "gota_1", "gota_2", "gota_3", "mancha_1", "mancha_2",
		"charco", "haz", "bandeja",
		"p_piel", "p_cara_m", "p_cara_f", "p_cejas_m", "p_cejas_f", "p_barba", "p_barba_corta",
		"p_gafas", "p_gorra", "p_sombra"]
	for p in ["corto", "rapado", "largo", "coleta", "melena", "rizado"]:
		nombres.append("p_pelo_" + p)
	for p in ["largo", "coleta", "melena", "rizado"]:
		nombres.append("p_pelo_%s_atras" % p)
	for t in ["camiseta", "camisa", "chaqueta", "chandal", "vestido"]:
		nombres.append("p_top_" + t)
	for b in ["vaqueros", "pantalon", "chandal", "falda"]:
		nombres.append("p_bot_" + b)
	for z in ["zapatos", "zapatillas", "chanclas", "tacones"]:
		nombres.append("p_zap_" + z)
	for d in ["p_top_chandal_det", "p_top_chaqueta_det", "p_bot_chandal_det"]:
		nombres.append(d)
	for nv in NIVELES:
		var bid: String = nv["id"]
		nombres.append("cuerpo_" + bid)
		nombres.append("brazo_" + bid)
		for e in ["normal", "arcada", "vomito"]:
			nombres.append("cabeza_%s_%s" % [bid, e])
	for n in nombres:
		tex[n] = load("res://minijuegos/pota/juego/assets/%s.png" % n) as Texture2D
	for n in ["musica", "golpe", "rayada", "arcada", "vomito", "salpicadura", "ooh", "ovacion",
			"diana", "esquiva", "eructo", "radio", "error"]:
		snd[n] = load("res://minijuegos/pota/juego/assets/audio/%s.wav" % n)
	# Estilo común de los minijuegos (el de la barra): Outfit para textos, Boldonse para títulos.
	f_cond = load("res://minijuegos/pota/juego/assets/fonts/Outfit-Regular.ttf") as Font
	f_cond_b = load("res://minijuegos/pota/juego/assets/fonts/Outfit-Bold.ttf") as Font
	f_serif_b = load("res://minijuegos/pota/juego/assets/fonts/Boldonse-Regular.ttf") as Font
	f_serif_i = load("res://minijuegos/pota/juego/assets/fonts/DejaVuSerif-Italic.ttf") as Font


func _sprite(parent: Node, nombre: String, pos: Vector2, mod: Color = Color.WHITE) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex[nombre]
	s.centered = false
	s.position = pos
	s.modulate = mod
	parent.add_child(s)
	return s


func _lbl(parent: Node, texto: String, fuente: Font, tam: int, color: Color, pos: Vector2,
		ancho: float = 0.0, alin: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = texto
	l.position = pos
	l.add_theme_font_override("font", fuente)
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = alin as HorizontalAlignment
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ancho > 0.0:
		l.size = Vector2(ancho, tam * 1.5)
		l.custom_minimum_size = Vector2(ancho, 0.0)
	parent.add_child(l)
	return l


func _sombra_texto(l: Label, fuerza: float = 0.85) -> void:
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, fuerza))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 2)


func _caja(bg: Color, radio: int = 6, margen: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radio)
	sb.set_content_margin_all(margen)
	sb.anti_aliasing = true
	return sb


# Estilo común de los minijuegos (mismos colores que la barra y el VIP)
const UI_ROSA := Color(1.0, 0.32, 0.75)
const UI_CIAN := Color(0.35, 0.9, 1.0)
const UI_PANEL := Color(0.07, 0.03, 0.11, 0.9)
const UI_TINTA := Color(0.12, 0.05, 0.15)


func _caja_ui(bg: Color, borde: Color, radio: int = 16, grosor: int = 2, margen: int = 12) -> StyleBoxFlat:
	var sb := _caja(bg, radio, margen)
	sb.border_color = borde
	sb.set_border_width_all(grosor)
	return sb


func _material_suma() -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return m


# ------------------------------------------------------------------ mundo (sala + gente)
func _crear_mundo() -> void:
	mundo = Node2D.new()
	add_child(mundo)

	sala = ColorRect.new()
	sala.position = SALA_ORIGEN
	sala.size = SALA_TAM
	sala.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sala.z_index = -1000
	sala_mat = ShaderMaterial.new()
	sala_mat.shader = load("res://minijuegos/pota/juego/sala.gdshader") as Shader
	sala_mat.set_shader_parameter("tex_fondo", tex["pared_fondo"])
	sala_mat.set_shader_parameter("origen", SALA_ORIGEN)
	sala_mat.set_shader_parameter("tam", SALA_TAM)
	sala_mat.set_shader_parameter("centro", Vector2(CENTRO.x, HORIZONTE))
	sala_mat.set_shader_parameter("focal", FOCAL)
	sala_mat.set_shader_parameter("cam_h", CAM_H)
	sala_mat.set_shader_parameter("medio_ancho", MEDIO_ANCHO)
	sala_mat.set_shader_parameter("fondo_z", FONDO_Z)
	sala_mat.set_shader_parameter("bpm", BPM)
	sala.material = sala_mat
	mundo.add_child(sala)

	nodo_gente = Node2D.new()
	mundo.add_child(nodo_gente)

	cubo = _sprite(mundo, "cubo", Vector2.ZERO)
	luz_cubo = Sprite2D.new()
	luz_cubo.texture = tex["haz"]
	luz_cubo.centered = false
	luz_cubo.material = _material_suma()
	luz_cubo.modulate = Color(1.0, 0.95, 0.8, 0.35)
	mundo.add_child(luz_cubo)

	# haces de los focos (en el aire, delante de la gente)
	for i in range(4):
		var h := Sprite2D.new()
		h.texture = tex["haz"]
		h.offset = Vector2(-128.0, 0.0)
		h.centered = false
		h.position = Vector2(240.0 + i * 270.0, -40.0)
		h.material = _material_suma()
		h.z_index = 3800
		mundo.add_child(h)
		haces.append(h)


## Proyección: devuelve (x de pantalla, y de los pies en pantalla, píxeles por metro).
func _proyectar(x: float, z: float) -> Vector3:
	var dz := maxf(z - cam_z, 0.05)
	var k := FOCAL / dz
	return Vector3(CENTRO.x + (x - cam_x) * k, HORIZONTE + CAM_H * k, k)


func _z_index(z: float) -> int:
	return clampi(int(3000.0 - (z - cam_z) * 60.0), -900, 3700)


## Monta una persona por capas (las mismas capas que control_acceso).
func _crear_persona(c: Dictionary) -> Node2D:
	var root := Node2D.new()
	var fem: bool = c["fem"]
	var piel: Color = PIELES[c["piel"]]
	var col_pelo: Color = PELOS[c["color_pelo"]]
	var pelo: String = c["pelo"]
	var sh := _sprite(root, "p_sombra", Vector2(CENTRO_LIENZO - 110.0, PIES_LIENZO - 25.0))
	sh.modulate = Color(1, 1, 1, 0.8)
	if pelo != "" and tex.has("p_pelo_%s_atras" % pelo):
		_sprite(root, "p_pelo_%s_atras" % pelo, Vector2.ZERO, col_pelo)
	_sprite(root, "p_piel", Vector2.ZERO, piel)
	_sprite(root, "p_zap_" + str(c["zapatos"]), Vector2.ZERO)
	var bot: String = c["bottom"]
	if bot != "":
		_sprite(root, "p_bot_" + bot, Vector2.ZERO, c["col_bottom"])
		if tex.has("p_bot_%s_det" % bot):
			_sprite(root, "p_bot_%s_det" % bot, Vector2.ZERO)
	var top: String = c["top"]
	_sprite(root, "p_top_" + top, Vector2.ZERO, c["col_top"])
	if tex.has("p_top_%s_det" % top):
		_sprite(root, "p_top_%s_det" % top, Vector2.ZERO)
	_sprite(root, "p_cara_f" if fem else "p_cara_m", Vector2.ZERO)
	_sprite(root, "p_cejas_f" if fem else "p_cejas_m", Vector2.ZERO, col_pelo)
	var barba: String = c["barba"]
	if barba != "":
		_sprite(root, "p_" + barba, Vector2.ZERO, col_pelo)
	if pelo != "":
		_sprite(root, "p_pelo_" + pelo, Vector2.ZERO, col_pelo)
	if c["gafas"]:
		_sprite(root, "p_gafas", Vector2.ZERO)
	if c["gorra"]:
		_sprite(root, "p_gorra", Vector2.ZERO, c["col_gorra"])
	return root


func _rasgos_aleatorios() -> Dictionary:
	var c := {}
	var fem := randf() < 0.5
	c["fem"] = fem
	c["piel"] = randi() % PIELES.size()
	var cp := randi() % PELOS.size()
	if cp == 4 and randf() < 0.8:
		cp = randi() % 4
	c["color_pelo"] = cp
	if fem:
		c["pelo"] = ["largo", "largo", "coleta", "melena", "rizado", "corto"].pick_random()
		c["barba"] = ""
	else:
		c["pelo"] = ["corto", "corto", "rapado", "rizado", "", "largo"].pick_random()
		c["barba"] = ["", "", "barba", "barba_corta"].pick_random()
	c["gafas"] = randf() < 0.15
	if fem and randf() < 0.45:
		c["top"] = "vestido"
		c["bottom"] = ""
	else:
		c["top"] = ["camiseta", "camisa", "chaqueta", "camiseta", "camisa"].pick_random()
		c["bottom"] = (["vaqueros", "pantalon", "falda"] if fem else ["vaqueros", "vaqueros", "pantalon"]).pick_random()
	c["col_top"] = ROPA.pick_random()
	c["col_bottom"] = VAQUEROS.pick_random() if c["bottom"] == "vaqueros" else ROPA.pick_random()
	c["zapatos"] = (["tacones", "zapatos", "zapatillas"] if fem else ["zapatos", "zapatillas"]).pick_random()
	if randf() < 0.08:
		var col: Color = CHANDAL.pick_random()
		c["top"] = "chandal"
		c["col_top"] = col
		if c["bottom"] != "":
			c["bottom"] = "chandal"
			c["col_bottom"] = col
		c["zapatos"] = "zapatillas"
	c["gorra"] = randf() < 0.1
	c["col_gorra"] = GORRAS.pick_random()
	return c


# ------------------------------------------------------------------ población de la pista
func _poblar_pista() -> void:
	for g in gente:
		var n: Node2D = g["nodo"]
		n.queue_free()
	gente.clear()
	var hueco: float = cfg["hueco"]
	var sep: Array = cfg["sep"]
	# zonas reservadas: congas y pogos (no se mezclan con las filas normales)
	z_congas.clear()
	var n_congas: int = cfg["congas"]
	for i in range(n_congas):
		z_congas.append(lerpf(16.0, 38.0, (i + 0.5) / n_congas) + randf_range(-3.0, 3.0))
	var z_pogos: Array = []
	var n_pogos: int = cfg["pogos"]
	for i in range(n_pogos):
		z_pogos.append(lerpf(12.0, 40.0, (i + 0.5) / n_pogos) + randf_range(-2.0, 2.0))
	var reservadas: Array = z_congas + z_pogos
	var z := 6.0
	while z < Z_LLEGADA - 3.0:
		var libre := true
		for zr in reservadas:
			if absf(z - float(zr)) < 2.2:
				libre = false
		if not libre:
			z += 1.5
			continue
		var progreso := z / Z_LLEGADA
		var n_fila := 1
		var r := randf()
		if r < float(cfg["p2"]) + progreso * 0.25:
			n_fila = 2
		if r < float(cfg["p3"]) + progreso * 0.15:
			n_fila = 3
		var xs := _posiciones_fila(n_fila, hueco)
		var pareja := n_fila < 3 and randf() < 0.3
		for x in xs:
			var tipo := "baile"
			if randf() < float(cfg["loco"]) * (0.5 + progreso):
				tipo = "loco"
			elif randf() < float(cfg["fans"]):
				tipo = "fan"
			_anadir_persona(x, z + randf_range(-0.4, 0.4), tipo)
		if pareja:
			var x0: float = xs[0]
			var lado := 0.62 if x0 < 3.5 else -0.62
			_anadir_persona(x0 + lado, z + randf_range(-0.2, 0.2), "baile")
		z += randf_range(float(sep[0]), float(sep[1]))
	# congas de la despedida: cruzan la pista de pared a pared
	for i in range(z_congas.size()):
		var largo := randi_range(5, 6 + nivel)
		var vel := randf_range(1.2, 1.5) + nivel * 0.1
		var desfase := randf() * 13.2
		for k in range(largo):
			var g := _anadir_persona(0.0, float(z_congas[i]) + randf_range(-0.1, 0.1), "conga")
			g["indice"] = k
			g["vel_conga"] = vel
			g["desfase"] = desfase
	# pogos: corrillo saltando y empujándose en el centro de la fila
	for zp in z_pogos:
		var cx := randf_range(-2.5, 2.5)
		for k in range(4 + randi() % 2):
			var g := _anadir_persona(cx + randf_range(-0.9, 0.9), float(zp) + randf_range(-0.5, 0.5), "pogo")
			g["salto"] = randf_range(0.15, 0.25)
			g["x0"] = cx
	# camareros: cruzan de lado a lado cuando te acercas
	var n_cam: int = cfg["camareros"]
	for i in range(n_cam):
		var zc := randf_range(10.0, Z_LLEGADA - 5.0)
		var dir := 1.0 if randf() < 0.5 else -1.0
		var g := _anadir_persona(-6.8 * dir, zc, "camarero")
		g["dir"] = dir
		g["x0"] = -6.8 * dir


## Posiciones x para una fila dejando siempre un hueco mínimo por donde pasar.
func _posiciones_fila(n: int, hueco: float) -> Array:
	for _intento in range(40):
		var xs: Array = []
		for i in range(n):
			xs.append(randf_range(-LIMITE_X, LIMITE_X))
		xs.sort()
		var ok := true
		for i in range(1, xs.size()):
			if float(xs[i]) - float(xs[i - 1]) < 1.0:
				ok = false
		var bordes: Array = [-LIMITE_X - 0.6] + xs + [LIMITE_X + 0.6]
		var max_hueco := 0.0
		for i in range(1, bordes.size()):
			max_hueco = maxf(max_hueco, float(bordes[i]) - float(bordes[i - 1]))
		if ok and max_hueco >= hueco:
			return xs
	return [randf_range(-LIMITE_X, LIMITE_X)]


func _anadir_persona(x: float, z: float, tipo: String) -> Dictionary:
	var c := _rasgos_aleatorios()
	if tipo == "camarero":
		# uniforme: camisa negra y pantalón negro
		c["top"] = "camisa"
		c["col_top"] = Color(0.1, 0.1, 0.11)
		c["bottom"] = "pantalon"
		c["col_bottom"] = Color(0.1, 0.1, 0.11)
		c["zapatos"] = "zapatos"
		c["gorra"] = false
	var pivote := Node2D.new()
	var persona := _crear_persona(c)
	persona.position = -Vector2(CENTRO_LIENZO, PIES_LIENZO)
	pivote.add_child(persona)
	if tipo == "camarero":
		var bj := _sprite(persona, "bandeja", Vector2(CENTRO_LIENZO - 100.0, 232.0))
		bj.scale = Vector2(1.0, 1.0)
	nodo_gente.add_child(pivote)
	var g := {
		"x": x, "z": z, "x0": x, "tipo": tipo, "nodo": pivote, "persona": persona,
		"amp": randf_range(0.15, 0.45), "frec": randf_range(0.5, 1.1), "fase": randf() * TAU,
		"altura": randf_range(0.93, 1.07) * (0.96 if c["fem"] else 1.0),
		"salto": randf_range(0.02, 0.07), "contoneo": randf_range(0.03, 0.08),
		"luz": randi() % LUCES.size(), "golpeado": false, "pasado": false, "retroceso": 0.0,
		"indice": 0, "vel_conga": 0.0, "desfase": 0.0, "activo": false, "dir": 1.0,
	}
	if tipo == "loco":
		g["amp"] = randf_range(1.2, 2.2)
		g["frec"] = randf_range(0.5, 0.9)
		g["salto"] = 0.12
		g["x0"] = clampf(x, -LIMITE_X + 2.0, LIMITE_X - 2.0)
	elif tipo == "camarero":
		g["contoneo"] = 0.01
		g["salto"] = 0.0
	gente.append(g)
	return g


## Movimiento lateral de cada tipo de persona. Devuelve la x en metros.
func _mover_persona(g: Dictionary, delta_mundo: float) -> float:
	var tipo: String = g["tipo"]
	var z: float = g["z"]
	var dz := z - cam_z
	var x0: float = g["x0"]
	var fs: float = g["fase"]
	match tipo:
		"conga":
			var idx: int = g["indice"]
			var vc: float = g["vel_conga"]
			var df: float = g["desfase"]
			return -6.6 + pingpong(t_mundo * vc + df - idx * 0.85, 13.2)
		"camarero":
			# espera junto a la pared y cruza a toda prisa cuando te acercas
			if not g["activo"] and dz < 9.0 and fase == Fase.JUGANDO:
				g["activo"] = true
				_bocadillo_persona(g, FRASES_CAMARERO.pick_random(), 1.2, false)
			if g["activo"]:
				var dir: float = g["dir"]
				x0 = clampf(x0 + dir * 2.7 * delta_mundo, -6.8, 6.8)
				g["x0"] = x0
			return x0
		"fan":
			# se lanza hacia ti cuando estás cerca
			if not g["activo"] and dz < 6.0 and dz > DZ_CHOQUE and fase == Fase.JUGANDO and not g["golpeado"]:
				g["activo"] = true
				_bocadillo_persona(g, str(cfg.get("fan", "¡¡FOTO!!")), 1.4, true)
			if g["activo"] and not g["pasado"]:
				x0 = move_toward(x0, cam_x, 1.25 * delta_mundo)
				g["x0"] = x0
		"pogo":
			return x0 + sin(t_mundo * 3.1 + fs) * 0.9 + sin(t_mundo * 5.3 + fs * 2.0) * 0.4
	var amp: float = g["amp"]
	var frec: float = g["frec"]
	var x := x0 + amp * sin(t_mundo * frec + fs)
	if g["golpeado"]:
		# la víctima se aparta del camino, chorreando
		var ret: float = g["retroceso"]
		g["retroceso"] = minf(ret + delta_mundo * 0.6, 1.0)
		x += (1.6 if x0 >= cam_x else -1.6) * ret
	return x


func _actualizar_gente(delta_mundo: float) -> void:
	var latido := t_mundo * BPM / 60.0
	var golpe := exp(-fmod(latido, 1.0) * 4.0)
	for g in gente:
		var n: Node2D = g["nodo"]
		var z: float = g["z"]
		var tipo: String = g["tipo"]
		var golpeado: bool = g["golpeado"]
		var x := _mover_persona(g, delta_mundo)
		g["x"] = x
		var dz := z - cam_z
		if dz < 0.35 or dz > FONDO_Z:
			n.visible = false
			continue
		n.visible = true
		var pr := _proyectar(x, z)
		var alt: float = g["altura"]
		var s := pr.z * alt / PX_POR_METRO
		var fs2: float = g["fase"]
		var salto: float = g["salto"]
		var bote := absf(sin(latido * PI + fs2)) * salto * pr.z
		if tipo == "conga":
			bote = absf(sin(latido * PI * 2.0 + fs2)) * 0.05 * pr.z
		n.position = Vector2(pr.x, pr.y - bote)
		n.scale = Vector2(s, s)
		var cont: float = g["contoneo"]
		n.rotation = sin(latido * PI + fs2) * cont
		if golpeado:
			n.rotation *= 0.3
		n.z_index = _z_index(z)
		# luz de la sala: niebla con la distancia, color de los focos y destello
		var niebla := 1.0 - exp(-dz * 0.045)
		var luz: Color = LUCES[(int(g["luz"]) + int(latido / 4.0)) % LUCES.size()]
		var col := Color(1, 1, 1).lerp(luz, 0.35 + 0.15 * golpe)
		col = col.lerp(Color(0.3, 0.2, 0.42), niebla * 0.85)
		col = col * (0.95 + 0.15 * golpe) + Color(flash, flash, flash, 0.0)
		if golpeado:
			col = col * Color(0.85, 1.0, 0.7)
		if oscuridad > 0.0:
			# apagón: solo se intuyen siluetas a contraluz de la pista
			col = col * (1.0 - oscuridad * 0.88)
		# los que ya has pasado se desvanecen antes de "atravesar" la cámara
		var alfa := 1.0
		var pasado: bool = g["pasado"]
		if pasado:
			alfa = clampf((dz - 0.4) / 0.55, 0.0, 1.0)
		col.a = alfa
		n.modulate = col


# ------------------------------------------------------------------ primer plano: el borracho
func _crear_porteo() -> void:
	var capa := CanvasLayer.new()
	capa.layer = 5
	add_child(capa)
	porteo = Node2D.new()
	porteo.position = Vector2(640.0, 620.0)
	capa.add_child(porteo)
	var base := -Vector2(640.0, 620.0)
	brazo = Sprite2D.new()
	brazo.texture = tex["brazo_novio"]
	brazo.centered = false
	brazo.offset = -Vector2(50.0, 250.0)
	brazo.position = base + Vector2(428.0, 566.0)
	porteo.add_child(brazo)
	cabeza = Sprite2D.new()
	cabeza.texture = tex["cabeza_novio_normal"]
	cabeza.centered = false
	cabeza.offset = -Vector2(120.0, 270.0)
	cabeza.position = base + Vector2(372.0, 606.0)
	cabeza.scale = Vector2(0.92, 0.92)
	cabeza.rotation = -1.42
	porteo.add_child(cabeza)
	cuerpo = Sprite2D.new()
	cuerpo.texture = tex["cuerpo_novio"]
	cuerpo.centered = false
	cuerpo.position = base + Vector2(0.0, 380.0)
	porteo.add_child(cuerpo)
	capa_vomito = CanvasLayer.new()
	capa_vomito.layer = 6
	add_child(capa_vomito)


func _boca_pantalla() -> Vector2:
	# punto de la boca en la textura de la cabeza (120, 182) -> pantalla
	return cabeza.get_global_transform() * (Vector2(120.0, 182.0) + cabeza.offset)


## estado: "normal", "arcada" o "vomito"
func _poner_cara(estado_cara: String) -> void:
	cabeza.texture = tex["cabeza_%s_%s" % [str(cfg.get("id", "novio")), estado_cara]]


func _poner_borracho() -> void:
	var bid: String = cfg["id"]
	cuerpo.texture = tex["cuerpo_" + bid]
	brazo.texture = tex["brazo_" + bid]
	_poner_cara("normal")


func _actualizar_porteo(delta: float) -> void:
	var andando := estado == Estado.ANDANDO and fase == Fase.JUGANDO
	if andando:
		fase_paso += delta * (2.2 + vel_z * 0.9)
	var bote := absf(sin(fase_paso)) * (6.0 if andando else 0.0)
	var tiembla := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * temblor * 18.0
	porteo.position = Vector2(640.0, 620.0 + bote) + tiembla
	var giro := -vel_x * 0.018 + sin(fase_paso * 0.5) * 0.012
	if revolviendo > 0.0:
		giro += sin(t_global * 22.0) * 0.05
	porteo.rotation = lerpf(porteo.rotation, giro, minf(delta * 8.0, 1.0))
	# cabeza: cabeceo de borracho, más fuerte con la náusea
	var n := nausea / 100.0
	var cab := -1.42 + sin(t_global * 1.3) * 0.1 + sin(t_global * 3.7) * 0.04 * n
	if revolviendo > 0.0:
		cab += sin(t_global * 17.0) * 0.25
	if estado == Estado.ANDANDO:
		cabeza.rotation = lerpf(cabeza.rotation, cab, minf(delta * 6.0, 1.0))
	# el brazo del cubata sigue brindando
	var br := sin(t_global * 2.1) * 0.12 + sin(t_global * 0.7) * 0.08
	if revolviendo > 0.0:
		br += sin(t_global * 13.0) * 0.35
	brazo.rotation = lerpf(brazo.rotation, br, minf(delta * 5.0, 1.0))
	# cada vez más verde
	var verde := Color(1, 1, 1).lerp(Color(0.72, 1.0, 0.55), clampf((n - 0.3) / 0.7, 0.0, 1.0))
	cabeza.modulate = verde + Color(flash, flash, flash, 0.0)
	brazo.modulate = Color(1, 1, 1).lerp(verde, 0.5)
	cuerpo.modulate = Color(1, 1, 1) * (1.0 + flash * 0.5 - oscuridad * 0.45)
	cabeza.modulate = cabeza.modulate * (1.0 - oscuridad * 0.45)
	brazo.modulate = brazo.modulate * (1.0 - oscuridad * 0.45)
	if estado == Estado.ANDANDO and fase == Fase.JUGANDO:
		if n > 0.8:
			_poner_cara("arcada" if fmod(t_global, 1.4) < 0.35 else "normal")
		else:
			_poner_cara("normal")


# ------------------------------------------------------------------ HUD
func _crear_hud() -> void:
	capa_hud = CanvasLayer.new()
	capa_hud.layer = 10
	add_child(capa_hud)
	lbl_puntos = _lbl(capa_hud, "PUNTOS 0", f_cond_b, 24, Color(1.0, 0.85, 0.3), Vector2(18.0, 10.0), 300.0)
	lbl_puntos.add_theme_color_override("font_outline_color", UI_TINTA)
	lbl_puntos.add_theme_constant_override("outline_size", 7)
	_sombra_texto(lbl_puntos)
	lbl_victimas = _lbl(capa_hud, "", f_cond_b, 18, Color(0.95, 0.85, 0.5), Vector2(18.0, 40.0), 300.0)
	_sombra_texto(lbl_victimas)
	lbl_distancia = _lbl(capa_hud, "", f_cond_b, 20, Color(0.95, 0.93, 0.88), Vector2(490.0, 26.0), 300.0, HORIZONTAL_ALIGNMENT_CENTER)
	_sombra_texto(lbl_distancia)
	lbl_nivel = _lbl(capa_hud, "", f_cond_b, 14, Color(0.85, 0.7, 0.95), Vector2(390.0, 6.0), 500.0, HORIZONTAL_ALIGNMENT_CENTER)
	_sombra_texto(lbl_nivel)

	# medidor de náusea
	barra_fondo = Panel.new()
	var sb := _caja_ui(Color(0, 0, 0, 0.55), Color(UI_ROSA, 0.8), 8, 2, 0)
	barra_fondo.add_theme_stylebox_override("panel", sb)
	barra_fondo.position = Vector2(1000.0, 34.0)
	barra_fondo.size = Vector2(262.0, 26.0)
	barra_fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_hud.add_child(barra_fondo)
	barra_nausea = ColorRect.new()
	barra_nausea.position = Vector2(4.0, 4.0)
	barra_nausea.size = Vector2(0.0, 18.0)
	barra_nausea.mouse_filter = Control.MOUSE_FILTER_IGNORE
	barra_fondo.add_child(barra_nausea)
	lbl_nausea = _lbl(capa_hud, "NÁUSEA", f_cond_b, 15, Color(0.85, 0.95, 0.75), Vector2(1000.0, 10.0), 262.0)
	_sombra_texto(lbl_nausea)

	# bocadillo del borracho
	bocadillo = PanelContainer.new()
	bocadillo.add_theme_stylebox_override("panel", _caja_ui(Color(0.99, 0.97, 1.0, 0.97), Color(UI_ROSA, 0.9), 16, 3, 9))
	bocadillo.position = Vector2(40.0, 380.0)
	bocadillo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bocadillo.visible = false
	capa_hud.add_child(bocadillo)
	lbl_bocadillo = Label.new()
	lbl_bocadillo.add_theme_font_override("font", f_cond_b)
	lbl_bocadillo.add_theme_font_size_override("font_size", 18)
	lbl_bocadillo.add_theme_color_override("font_color", UI_TINTA)
	bocadillo.add_child(lbl_bocadillo)

	# walkie del jefe (arriba, la parte de abajo la tapa el novio)
	radio_panel = Panel.new()
	var rsb := _caja_ui(UI_PANEL, Color(UI_ROSA, 0.7), 16, 2, 0)
	rsb.border_width_left = 6
	rsb.border_color = Color(0.3, 0.8, 0.4)
	radio_panel.add_theme_stylebox_override("panel", rsb)
	radio_sb = rsb
	radio_panel.position = Vector2(340.0, 60.0)
	radio_panel.size = Vector2(600.0, 92.0)
	radio_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radio_panel.modulate.a = 0.0
	capa_hud.add_child(radio_panel)
	lbl_radio_titulo = _lbl(radio_panel, "JEFE  ·  walkie", f_cond_b, 12, Color(0.55, 0.75, 0.6), Vector2(18.0, 8.0), 560.0)
	lbl_radio = _lbl(radio_panel, "", f_cond, 18, Color(0.93, 0.93, 0.9), Vector2(18.0, 26.0), 566.0)
	lbl_radio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_radio.size = Vector2(566.0, 62.0)

	# texto grande de las cinemáticas
	lbl_grande = _lbl(capa_hud, "", f_serif_b, 56, Color(1.0, 0.85, 0.3), Vector2(0.0, 200.0), ANCHO, HORIZONTAL_ALIGNMENT_CENTER)
	lbl_grande.add_theme_color_override("font_outline_color", Color(0.15, 0.0, 0.2))
	lbl_grande.add_theme_constant_override("outline_size", 12)
	lbl_grande.pivot_offset = Vector2(ANCHO / 2.0, 50.0)
	_sombra_texto(lbl_grande, 1.0)
	lbl_grande.add_theme_constant_override("shadow_offset_x", 3)
	lbl_grande.add_theme_constant_override("shadow_offset_y", 4)
	lbl_grande.modulate.a = 0.0

	overlay = Control.new()
	overlay.size = Vector2(ANCHO, ALTO)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.gui_input.connect(_on_overlay_input)
	capa_hud.add_child(overlay)
	var velo := ColorRect.new()
	velo.color = Color(0.04, 0.01, 0.07, 0.8)
	velo.size = Vector2(ANCHO, ALTO)
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(velo)
	var marco := Panel.new()
	var sb_marco := _caja_ui(UI_PANEL, Color(UI_ROSA, 0.7), 18, 2, 0)
	sb_marco.shadow_color = Color(0, 0, 0, 0.5)
	sb_marco.shadow_size = 10
	marco.add_theme_stylebox_override("panel", sb_marco)
	marco.position = Vector2(120.0, 40.0)
	marco.size = Vector2(1040.0, 640.0)
	marco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(marco)
	ov_titulo = _lbl(overlay, "", f_serif_b, 44, UI_ROSA, Vector2(140.0, 66.0), 1000.0, HORIZONTAL_ALIGNMENT_CENTER)
	ov_titulo.add_theme_color_override("font_outline_color", Color(0.15, 0.0, 0.2))
	ov_titulo.add_theme_constant_override("outline_size", 10)
	ov_texto = _lbl(overlay, "", f_cond, 21, Color(0.93, 0.9, 0.97), Vector2(190.0, 170.0), 900.0, HORIZONTAL_ALIGNMENT_CENTER)
	ov_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ov_texto.size = Vector2(900.0, 520.0)
	# retrato del siguiente borracho (pantalla entre niveles)
	ov_retrato = TextureRect.new()
	ov_retrato.position = Vector2(560.0, 236.0)
	ov_retrato.size = Vector2(160.0, 187.0)
	ov_retrato.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ov_retrato.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ov_retrato.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov_retrato.visible = false
	overlay.add_child(ov_retrato)


func _actualizar_hud() -> void:
	lbl_puntos.text = "PUNTOS %d" % puntos
	lbl_victimas.text = "VÍCTIMAS  " + _marcas_victimas()
	lbl_nivel.text = "BORRACHO %d/%d  ·  %s" % [nivel + 2 - _primero(), _total_turno(), str(cfg.get("nombre", ""))]
	var resta := maxf(Z_LLEGADA - cam_z, 0.0)
	lbl_distancia.text = "CUBO  %d m" % int(ceil(resta))
	var n := clampf(nausea / 100.0, 0.0, 1.0)
	barra_nausea.size = Vector2(254.0 * n, 18.0)
	var col := Color(0.35, 0.85, 0.3).lerp(Color(0.95, 0.85, 0.2), clampf(n * 2.0, 0.0, 1.0))
	col = col.lerp(Color(0.95, 0.2, 0.15), clampf(n * 2.0 - 1.0, 0.0, 1.0))
	if n > 0.75:
		col = col * (0.8 + 0.3 * absf(sin(t_global * 9.0)))
	barra_nausea.color = col
	lbl_nausea.text = "NÁUSEA  %d %%" % int(nausea)


func _crear_audio() -> void:
	musica = AudioStreamPlayer.new()
	var m = snd["musica"]
	if m is AudioStreamWAV and (m as AudioStreamWAV).format == AudioStreamWAV.FORMAT_16_BITS:
		var w := m as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.data.size() / 2)
	musica.stream = m
	musica.volume_db = -5.0
	musica.finished.connect(musica.play)
	add_child(musica)
	musica.play()


func _sfx(nombre: String, vol: float = 0.0, tono: float = 1.0) -> void:
	if not snd.has(nombre) or snd[nombre] == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = snd[nombre]
	p.volume_db = vol
	p.pitch_scale = tono
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


# ------------------------------------------------------------------ pantallas
func _mostrar_titulo() -> void:
	fase = Fase.TITULO
	nivel = clampi(nivel_inicial, 1, NIVELES.size()) - 1
	cfg = NIVELES[nivel]
	ov_titulo.text = "POTA EXPRESS"
	ov_texto.text = "Esta noche te toca a ti sacar a los que no aguantan.\n\n" \
		+ ("Cinco borrachos, uno detrás de otro y cada vez peor. " if nivel_final - nivel_inicial >= 4 else ("Esta vez te toca %d borracho. " % 1 if nivel_final <= nivel_inicial else "Esta vez te tocan %d borrachos, cada vez peor. " % (nivel_final - nivel_inicial + 1))) + "Llévalos en brazos hasta el cubo " \
		+ "del fondo antes de que revienten. Esquiva a la gente: si te chocas con alguien... se lo echan encima.\n\n" \
		+ "A / D  o  ← / →  = moverte de lado      W / ↑ = correr (les revuelve más)      S / ↓ = frenar\n" \
		+ "(también puedes mantener pulsado el ratón y guiarles con el cursor)\n\n" \
		+ "Pasar rozando a alguien da puntos. Tres víctimas " + ("en toda la noche" if standalone else "en este turno") + " y te echan a ti.\n\n" \
		+ "Haz clic para empezar el turno"
	ov_retrato.visible = false
	overlay.visible = true
	cam_z = 0.0
	cam_x = 0.0
	_poner_borracho()
	_poblar_pista()
	_actualizar_hud()


## Empieza la noche desde el primer borracho.
func _iniciar() -> void:
	puntos = 0
	victimas = 0
	esquivas_noche = 0
	niveles_superados = 0
	_empezar_nivel(clampi(nivel_inicial, 1, NIVELES.size()) - 1)


func _empezar_nivel(n: int) -> void:
	nivel = n
	cfg = NIVELES[n]
	esquivas = 0
	nausea = 0.0
	cam_x = 0.0
	cam_z = 0.0
	vel_x = 0.0
	vel_z = 0.0
	invulnerable = 0.0
	escala_tiempo = 1.0
	zoom = 1.0
	foco = CENTRO
	temblor = 0.0
	flash = 0.0
	_encender_luz()
	t_apagon = randf_range(6.0, 9.0)
	revolviendo = 0.0
	t_revolverse = _intervalo_revolverse()
	t_frase = 2.5
	t_frase_gente = 3.0
	avisado_verde = false
	avisada_conga = false
	avisado_centro = false
	avisado_apagon = false
	cola_msgs.clear()
	t_msg = 0.0
	radio_panel.modulate.a = 0.0
	lbl_grande.modulate.a = 0.0
	_limpiar_vomito()
	_poner_borracho()
	_poblar_pista()
	musica.pitch_scale = 1.0
	musica.volume_db = -5.0
	estado = Estado.ANDANDO
	fase = Fase.JUGANDO
	overlay.visible = false
	_actualizar_hud()
	_radio(str(cfg["radio"]), false)
	_decir("¿Adónde vamos...? Te quiero, tío...")


func _intervalo_revolverse() -> float:
	var r: Array = cfg["revolverse"]
	return randf_range(float(r[0]), float(r[1]))


## Ha llegado al cubo: pantalla entre niveles (o final de la noche si era el último).
func _nivel_superado() -> void:
	if fase != Fase.JUGANDO:
		return
	niveles_superados = nivel + 1
	esquivas_noche += esquivas
	if nivel >= mini(nivel_final, NIVELES.size()) - 1:
		_terminar("noche")
		return
	fase = Fase.ENTRE_NIVELES
	fin_bloqueo = 1.0
	var sig: Dictionary = NIVELES[nivel + 1]
	ov_titulo.text = "¡AL CUBO!"
	ov_texto.text = "%s despachado (%d de %d).   Náusea al llegar: %d %%   ·   Por los pelos: %d\n" \
		% [str(cfg["nombre"]), _hechos(), _total_turno(), int(nausea), esquivas] \
		+ (("PUNTOS DE LA NOCHE: %d" if standalone else "PUNTOS DEL TURNO: %d") + "      VÍCTIMAS: %s\n\n\n\n\n\n\n\n") % [puntos, _marcas_victimas()] \
		+ "SIGUIENTE (%d/%d): %s\n%s\n\nClic para cogerlo en brazos" \
		% [_hechos() + 1, _total_turno(), str(sig["nombre"]), str(sig["lema"])]
	ov_retrato.texture = tex["cabeza_%s_normal" % str(sig["id"])]
	ov_retrato.visible = true
	overlay.visible = true
	overlay.modulate.a = 0.0
	create_tween().tween_property(overlay, "modulate:a", 1.0, 0.5)


func _marcas_victimas() -> String:
	var marcas := ""
	for i in range(VICTIMAS_MAX):
		marcas += "● " if i < victimas else "○ "
	return marcas.strip_edges()


func _terminar(motivo: String) -> void:
	if fase != Fase.JUGANDO:
		return
	fase = Fase.FIN
	fin_bloqueo = 1.2
	if motivo != "noche":
		esquivas_noche += esquivas
	puntos = maxi(puntos, 0)
	mejor = maxi(mejor, puntos)
	var titulo := ""
	var linea := ""
	match motivo:
		"noche":
			titulo = "¡NOCHE PERFECTA!"
			linea = "Todos al cubo. La pista sigue limpia(ish). El jefe te invita a una (sin hielo)."
		"pota":
			titulo = "¡POTA TOTAL!"
			linea = "%s no ha aguantado: ha regado media pista... y a ti." % str(cfg["nombre"])
		_:
			titulo = "A LA CALLE"
			linea = "Tres clientes potados. El jefe os ha sacado a los dos por la puerta de atrás."
	ov_titulo.text = titulo
	ov_texto.text = "%s\n\nBorrachos al cubo: %d de %d\nPasadas por los pelos: %d\nVíctimas: %d de %d\n\nPUNTOS: %d\nMejor marca: %d\n\nClic o R para repetir   ·   Esc para salir" \
		% [linea, _hechos(), _total_turno(), esquivas_noche, victimas, VICTIMAS_MAX, puntos, mejor]
	ov_texto.text = _texto_integrado(ov_texto.text)
	ov_retrato.visible = false
	overlay.visible = true
	overlay.modulate.a = 0.0
	create_tween().tween_property(overlay, "modulate:a", 1.0, 0.5)
	minijuego_terminado.emit(puntos, VICTIMAS_MAX - victimas)


func _salir() -> void:
	salida_esc = fase != Fase.FIN
	if standalone:
		get_tree().quit()
	else:
		minijuego_terminado.emit(maxi(puntos, 0), VICTIMAS_MAX - victimas)


# ------------------------------------------------------------------ juego
func _leer_entrada() -> Vector2:
	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		dir.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		dir.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		dir.y += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		dir.y -= 1.0
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		var mx := get_global_mouse_position().x
		# el ratón marca hacia dónde quieres ir respecto al centro de la pantalla
		dir.x = clampf((mx - CENTRO.x) / 260.0, -1.0, 1.0)
	return dir


func _jugar(delta: float) -> void:
	var dir := _leer_entrada()
	corriendo = dir.y > 0.5
	var objetivo_z := VEL_BASE
	if dir.y > 0.5:
		objetivo_z = VEL_RAPIDO
	elif dir.y < -0.5:
		objetivo_z = VEL_LENTO
	vel_z = move_toward(vel_z, objetivo_z, delta * 6.0)
	var objetivo_x := dir.x * VEL_LATERAL
	# el novio se revuelve y te desvía
	t_revolverse -= delta
	if t_revolverse <= 0.0 and revolviendo <= 0.0:
		revolviendo = randf_range(0.8, 1.2)
		var empuje: float = cfg["empuje"]
		empuje_revolverse = (1.0 if randf() < 0.5 else -1.0) * randf_range(empuje * 0.8, empuje * 1.15)
		t_revolverse = _intervalo_revolverse()
		_decir(FRASES_REVOLVERSE.pick_random())
		_sfx("eructo", -4.0, randf_range(0.9, 1.15))
	if revolviendo > 0.0:
		revolviendo -= delta
		objetivo_x += empuje_revolverse
	vel_x = move_toward(vel_x, objetivo_x, delta * ACEL_LATERAL)
	cam_x = clampf(cam_x + vel_x * delta, -LIMITE_X, LIMITE_X)
	if absf(cam_x) >= LIMITE_X:
		vel_x = 0.0
	cam_z = minf(cam_z + vel_z * delta, Z_LLEGADA)
	# náusea
	nausea += delta * 100.0 / float(cfg["nausea"]) * (NAUSEA_RAPIDO if corriendo else 1.0)
	if nausea >= 100.0:
		nausea = 100.0
		_pota_total()
		return
	if nausea > 78.0 and not avisado_verde:
		avisado_verde = true
		_radio("¡Que le veo verde desde aquí! ¡Corre al cubo!", false)
	if not avisada_conga and not z_congas.is_empty() and float(z_congas[0]) - cam_z < 11.0:
		avisada_conga = true
		_radio("Ojo, que viene una conga. Espera a que pase o cuélate por el hueco.", false)
	_apagones(delta)
	if invulnerable > 0.0:
		invulnerable -= delta
	_comprobar_choques()
	if estado != Estado.ANDANDO:
		return
	# ¿llegada?
	if cam_z >= Z_LLEGADA - 0.01:
		if absf(cam_x) < ANCHO_LLEGADA:
			_llegada()
			return
		elif not avisado_centro:
			avisado_centro = true
			_decir("El cubo... está ahí en medio...")
	# charla
	t_frase -= delta
	if t_frase <= 0.0:
		t_frase = randf_range(4.5, 7.5)
		if nausea > 65.0:
			_decir(FRASES_MAREO.pick_random())
		else:
			var pool: Array = FRASES_BORRACHO + (cfg["frases"] as Array)
			_decir(pool.pick_random())
	t_frase_gente -= delta
	if t_frase_gente <= 0.0:
		_frase_gente()


## La luz se va a ratos (niveles con "apagones").
func _apagones(delta: float) -> void:
	if not cfg["apagones"]:
		return
	t_apagon -= delta
	if t_apagon > 0.0:
		return
	t_apagon = randf_range(6.0, 9.5)
	if not avisado_apagon:
		avisado_apagon = true
		_radio("¡Se nos va la luz! Tira por intuición, que ahora vuelve.", false)
	tw_apagon = create_tween()
	tw_apagon.tween_property(self, "oscuridad", 1.0, 0.15)
	tw_apagon.tween_interval(randf_range(1.2, 1.9))
	tw_apagon.tween_property(self, "oscuridad", 0.0, 0.25)


## En las cinemáticas vuelve la luz.
func _encender_luz() -> void:
	if tw_apagon and tw_apagon.is_valid():
		tw_apagon.kill()
	oscuridad = 0.0


func _comprobar_choques() -> void:
	for g in gente:
		var pasado: bool = g["pasado"]
		var golpeado: bool = g["golpeado"]
		if pasado or golpeado:
			continue
		var dz: float = float(g["z"]) - cam_z
		if dz > DZ_CHOQUE:
			continue
		g["pasado"] = true
		var dx := absf(float(g["x"]) - cam_x)
		if dx < ANCHO_CHOQUE and invulnerable <= 0.0:
			_choque(g)
			return
		elif dx < ANCHO_ESQUIVA:
			esquivas += 1
			puntos += PUNTOS_ESQUIVA
			_sfx("esquiva", -3.0, randf_range(0.9, 1.1))
			_puntos_flotantes("¡POR LOS PELOS!  +%d" % PUNTOS_ESQUIVA, Color(0.6, 1.0, 0.65))
			_actualizar_hud()


func _frase_gente() -> void:
	t_frase_gente = randf_range(2.0, 3.5)
	var mejor_g: Dictionary = {}
	var cerca := false
	for g in gente:
		if g["golpeado"] or g["pasado"]:
			continue
		var dz: float = float(g["z"]) - cam_z
		var dx := absf(float(g["x"]) - cam_x)
		if dz > 2.0 and dz < 4.5 and dx < 2.2:
			mejor_g = g
			cerca = true
			break
		if dz > 4.0 and dz < 11.0 and randf() < 0.15:
			mejor_g = g
	if mejor_g.is_empty():
		return
	var texto: String = FRASES_GENTE_CERCA.pick_random() if cerca else FRASES_GENTE.pick_random()
	_bocadillo_persona(mejor_g, texto, 1.6, false)


# ------------------------------------------------------------------ cinemática: choque
func _choque(g: Dictionary) -> void:
	estado = Estado.CHOQUE
	_encender_luz()
	g["golpeado"] = true
	victimas += 1
	puntos -= PUNTOS_CHOQUE
	nausea = minf(nausea + NAUSEA_CHOQUE, 99.0)
	vel_z = 0.0
	vel_x = 0.0
	revolviendo = 0.0
	_actualizar_hud()
	_puntos_flotantes("-%d" % PUNTOS_CHOQUE, Color(1.0, 0.45, 0.4))
	_sfx("golpe", 0.0)
	_sfx("rayada", -4.0)
	temblor = 1.0
	flash = 0.35
	var persona: Node2D = g["persona"]
	_bocadillo_persona(g, "¡EH!", 1.0, true)
	var tw := create_tween()
	# disco rayado + cámara lenta
	tw.tween_property(musica, "pitch_scale", 0.55, 0.35)
	tw.parallel().tween_property(self, "escala_tiempo", 0.08, 0.3)
	tw.parallel().tween_property(self, "temblor", 0.0, 0.4)
	tw.parallel().tween_property(self, "flash", 0.0, 0.3)
	# el empujón le manda un par de metros atrás, para que se le vea entero
	tw.parallel().tween_method(_empujar_victima.bind(g), DZ_CHOQUE, 2.9, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# arcada y zoom a la víctima
	tw.tween_callback(_choque_arcada)
	tw.tween_callback(_fijar_foco.bind(persona))
	tw.tween_method(_poner_zoom, 1.0, 1.18, 0.5).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_method(_acercar, 0.0, 1.0, 0.5).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(cabeza, "rotation", -1.05, 0.5)
	tw.tween_interval(0.2)
	# ¡bluargh!
	tw.tween_callback(_choque_vomito.bind(persona))
	tw.tween_property(cabeza, "rotation", -0.95, 0.85).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(_reaccion_victima.bind(g))
	tw.tween_interval(1.1)
	tw.tween_callback(_decir_perdon)
	tw.tween_method(_poner_zoom, 1.18, 1.0, 0.5).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_method(_alejar, 0.0, 1.0, 0.5)
	tw.parallel().tween_property(musica, "pitch_scale", 1.0, 0.5)
	tw.parallel().tween_property(self, "escala_tiempo", 1.0, 0.5)
	tw.tween_callback(_fin_choque)


func _empujar_victima(v: float, g: Dictionary) -> void:
	g["z"] = cam_z + v


func _poner_zoom(v: float) -> void:
	zoom = v


## La cámara se acerca a la víctima: su pecho queda cerca del centro de la pantalla.
func _fijar_foco(persona: Node2D) -> void:
	foco_destino = CENTRO.lerp(_pecho_mundo(persona), 0.7)


func _acercar(v: float) -> void:
	foco = CENTRO.lerp(foco_destino, v)


func _alejar(v: float) -> void:
	foco = foco_destino.lerp(CENTRO, v)


func _choque_arcada() -> void:
	_poner_cara("arcada")
	_sfx("arcada", -1.0)
	_decir("Uy... uy uy uy...")
	temblor = 0.25


func _choque_vomito(persona: Node2D) -> void:
	_poner_cara("vomito")
	_sfx("vomito", 0.0)
	temblor = 0.15
	_chorro(persona, 0.85, 26.0)


func _decir_perdon() -> void:
	_decir(FRASES_PERDON.pick_random())


func _pecho_pantalla(persona: Node2D) -> Vector2:
	if not is_instance_valid(persona):
		return CENTRO
	return persona.get_global_transform() * Vector2(CENTRO_LIENZO, 210.0)


## El mismo punto en coordenadas del mundo (sin el zoom de la cámara): es lo que usa `foco`.
func _pecho_mundo(persona: Node2D) -> Vector2:
	return mundo.transform.affine_inverse() * _pecho_pantalla(persona)


func _reaccion_victima(g: Dictionary) -> void:
	_poner_cara("normal")
	var n: Node2D = g["nodo"]
	var persona: Node2D = g["persona"]
	_sfx("ooh", -2.0)
	_bocadillo_persona(g, FRASES_VICTIMA.pick_random(), 2.2, true)
	# charco a sus pies
	var ch := Sprite2D.new()
	ch.texture = tex["charco"]
	ch.position = Vector2(randf_range(-20.0, 20.0), -12.0)
	ch.scale = Vector2(0.75, 0.75)
	ch.modulate.a = 0.0
	n.add_child(ch)
	n.move_child(ch, 0)
	create_tween().tween_property(ch, "modulate:a", 0.9, 0.4)
	# respingo
	var tw := create_tween()
	tw.tween_property(persona, "scale", Vector2(1.08, 0.9), 0.08)
	tw.tween_property(persona, "scale", Vector2(0.95, 1.06), 0.1)
	tw.tween_property(persona, "scale", Vector2.ONE, 0.15)


func _fin_choque() -> void:
	if fase != Fase.JUGANDO:
		return
	zoom = 1.0
	foco = CENTRO
	escala_tiempo = 1.0
	musica.pitch_scale = 1.0
	invulnerable = 1.2
	if victimas >= VICTIMAS_MAX:
		_radio("¡Tres clientes potados! Fuera. Los dos. A la calle.", true)
		_terminar("victimas")
		return
	if victimas == 1:
		_radio("¿Le ha potado a un cliente? ¡Esquívalos, hombre!", true)
	else:
		_radio("Otro más... Como haya un tercero te vas a la calle con él.", true)
	estado = Estado.ANDANDO


# ------------------------------------------------------------------ cinemática: llegada al cubo
func _llegada() -> void:
	estado = Estado.LLEGADA
	_encender_luz()
	vel_z = 0.0
	vel_x = 0.0
	_decir("¿Esto es... para mí?")
	var tw := create_tween()
	tw.tween_method(_poner_zoom, 1.0, 1.25, 0.8).set_trans(Tween.TRANS_SINE)
	foco_destino = CENTRO.lerp(cubo.transform * Vector2(150.0, 112.0), 0.5)
	tw.parallel().tween_method(_acercar, 0.0, 1.0, 0.8).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(musica, "volume_db", -14.0, 0.8)
	tw.tween_callback(_choque_arcada)
	tw.tween_property(cabeza, "rotation", -1.0, 0.6)
	tw.tween_callback(_llegada_vomito)
	tw.tween_property(cabeza, "rotation", -0.9, 1.3)
	tw.tween_callback(_llegada_diana)
	tw.tween_interval(1.0)
	tw.tween_callback(_decir.bind(["Ya estoy mejor. ¿Otra ronda?", "Qué alivio... ¿dónde estoy?", "Te debo una, tío."].pick_random()))
	tw.tween_interval(1.8)
	tw.tween_property(musica, "volume_db", -5.0, 0.6)
	tw.tween_callback(_nivel_superado)


func _llegada_vomito() -> void:
	_poner_cara("vomito")
	_sfx("vomito", 0.0)
	_chorro(null, 1.3, 30.0)


func _llegada_diana() -> void:
	_poner_cara("normal")
	_sfx("diana", 0.0)
	_sfx("ovacion", -2.0)
	_texto_grande("¡DIANA!")
	var resto := int(round(100.0 - nausea))
	var bonus := PUNTOS_LLEGAR + nivel * PUNTOS_POR_NIVEL + resto * PUNTOS_POR_ESTOMAGO
	puntos += bonus
	_puntos_flotantes("+%d" % bonus, Color(0.6, 1.0, 0.65))
	_actualizar_hud()


func _boca_cubo() -> Vector2:
	return cubo.get_global_transform() * Vector2(150.0, 112.0)


# ------------------------------------------------------------------ cinemática: pota total
func _pota_total() -> void:
	estado = Estado.POTA_TOTAL
	_encender_luz()
	vel_z = 0.0
	vel_x = 0.0
	_decir("¡¡BLUAAARGH!!")
	_poner_cara("vomito")
	_sfx("vomito", 2.0)
	_sfx("vomito", -2.0, 0.8)
	_sfx("rayada", -3.0)
	temblor = 0.6
	var tw := create_tween()
	tw.tween_property(musica, "pitch_scale", 0.5, 0.6)
	tw.parallel().tween_property(self, "temblor", 0.0, 1.5)
	tw.parallel().tween_property(cabeza, "rotation", -0.6, 0.6)
	tw.tween_callback(_chorro.bind(null, 1.6, 45.0, true))
	tw.tween_interval(0.5)
	tw.tween_callback(_pringar_pantalla)
	tw.tween_interval(1.4)
	tw.tween_callback(_texto_grande.bind("¡POTA TOTAL!"))
	tw.tween_interval(1.6)
	tw.tween_property(musica, "pitch_scale", 1.0, 0.4)
	tw.tween_callback(_terminar.bind("pota"))


func _pringar_pantalla() -> void:
	_sfx("ooh", 0.0)
	for i in range(7):
		_mancha_pantalla()


# ------------------------------------------------------------------ vómito (partículas a mano)
## Lanza vómito durante `dur` segundos. Si `objetivo` es una persona, la pringa;
## si es null va al cubo (o a todas partes si `a_lo_loco`).
func _chorro(objetivo: Node2D, dur: float, ritmo: float, a_lo_loco: bool = false) -> void:
	chorros.append({"objetivo": objetivo, "resta": dur, "ritmo": ritmo, "acum": 0.0, "loco": a_lo_loco})


func _actualizar_vomito(delta: float) -> void:
	for ch in chorros.duplicate():
		var resta: float = ch["resta"]
		resta -= delta
		ch["resta"] = resta
		var acum: float = float(ch["acum"]) + delta * float(ch["ritmo"])
		while acum >= 1.0:
			acum -= 1.0
			_lanzar_gota(ch)
		ch["acum"] = acum
		if resta <= 0.0:
			chorros.erase(ch)
	for gt in gotas.duplicate():
		var s: Sprite2D = gt["nodo"]
		var t: float = float(gt["t"]) + delta
		gt["t"] = t
		var dur: float = gt["dur"]
		var p0: Vector2 = gt["p0"]
		var v0: Vector2 = gt["v0"]
		var k := clampf(t / dur, 0.0, 1.0)
		s.position = p0 + v0 * t + 0.5 * GRAVEDAD * t * t
		var e0: float = gt["e0"]
		var e1: float = gt["e1"]
		var e := lerpf(e0, e1, k)
		s.scale = Vector2(e, e)
		s.rotation += float(gt["giro"]) * delta
		if t >= dur:
			_impacto_gota(gt)
			s.queue_free()
			gotas.erase(gt)


func _lanzar_gota(ch: Dictionary) -> void:
	var origen := _boca_pantalla() + Vector2(randf_range(-6, 6), randf_range(-6, 6))
	var destino: Vector2
	var obj: Variant = ch["objetivo"]
	var persona: Node2D = null
	var mancha := false
	var dur := randf_range(0.32, 0.45)
	var e1 := 0.45
	if ch["loco"]:
		destino = Vector2(randf_range(-100, ANCHO + 100), randf_range(80, ALTO))
		dur = randf_range(0.35, 0.8)
		e1 = randf_range(0.6, 1.6)
	elif is_instance_valid(obj):
		persona = obj as Node2D
		var punto := Vector2(CENTRO_LIENZO + randf_range(-45, 45), randf_range(150, 300))
		if randf() < 0.3:
			punto = Vector2(CENTRO_LIENZO + randf_range(-20, 20), randf_range(50, 95))   # a la cara
		if randf() < 0.15:
			punto = Vector2(CENTRO_LIENZO + randf_range(-60, 60), randf_range(330, 560))  # a las piernas
		destino = persona.get_global_transform() * punto
		mancha = true
		e1 = 0.32 * persona.get_global_transform().get_scale().x * 3.0
	else:
		destino = _boca_cubo() + Vector2(randf_range(-18, 18), randf_range(-4, 10))
		e1 = 0.18 * cubo.get_global_transform().get_scale().x * 3.0
	var v0 := (destino - origen) / dur - 0.5 * GRAVEDAD * dur
	var s := Sprite2D.new()
	s.texture = tex["gota_%d" % randi_range(1, 3)]
	s.position = origen
	s.rotation = randf() * TAU
	capa_vomito.add_child(s)
	gotas.append({"nodo": s, "p0": origen, "v0": v0, "t": 0.0, "dur": dur, "e0": randf_range(0.7, 1.1),
		"e1": clampf(e1, 0.12, 1.6), "giro": randf_range(-12.0, 12.0), "persona": persona, "mancha": mancha,
		"destino": destino})
	if randf() < 0.25:
		_sfx("salpicadura", -14.0, randf_range(0.8, 1.3))


func _impacto_gota(gt: Dictionary) -> void:
	if not gt["mancha"]:
		return
	var obj: Variant = gt["persona"]
	if not is_instance_valid(obj):
		return
	var persona := obj as Node2D
	var destino: Vector2 = gt["destino"]
	var m := Sprite2D.new()
	m.texture = tex["mancha_%d" % randi_range(1, 2)]
	m.position = persona.get_global_transform().affine_inverse() * destino
	m.rotation = randf_range(-0.4, 0.4)
	var e := randf_range(0.22, 0.42)
	m.scale = Vector2(e, e)
	persona.add_child(m)
	if randf() < 0.3:
		_sfx("salpicadura", -8.0, randf_range(0.85, 1.2))


## Pegote en "la lente": se queda en pantalla y escurre.
func _mancha_pantalla() -> void:
	var m := Sprite2D.new()
	m.texture = tex["mancha_%d" % randi_range(1, 2)]
	m.position = Vector2(randf_range(80, ANCHO - 80), randf_range(80, ALTO - 200))
	var e := randf_range(0.9, 2.0)
	m.scale = Vector2(e, e) * 0.3
	m.rotation = randf_range(-0.5, 0.5)
	capa_vomito.add_child(m)
	_sfx("salpicadura", -4.0, randf_range(0.8, 1.1))
	var tw := create_tween()
	tw.tween_property(m, "scale", Vector2(e, e), 0.08)
	tw.tween_property(m, "position:y", m.position.y + randf_range(60, 160), 4.0).set_ease(Tween.EASE_IN)


func _limpiar_vomito() -> void:
	chorros.clear()
	gotas.clear()
	for h in capa_vomito.get_children():
		h.queue_free()


# ------------------------------------------------------------------ bocadillos y textos
func _decir(texto: String) -> void:
	lbl_bocadillo.text = texto
	bocadillo.reset_size()
	bocadillo.visible = true
	t_bocadillo = 2.4


func _bocadillo_persona(g: Dictionary, texto: String, dur: float, grito: bool) -> void:
	var persona: Node2D = g["persona"]
	if not is_instance_valid(persona):
		return
	var cabeza_p := persona.get_global_transform() * Vector2(CENTRO_LIENZO, 10.0)
	var b := PanelContainer.new()
	var col := Color(1.0, 0.9, 0.45, 0.97) if grito else Color(0.99, 0.97, 1.0, 0.95)
	b.add_theme_stylebox_override("panel", _caja_ui(col, Color(UI_ROSA, 0.9), 14, 2, 7))
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.text = texto
	l.add_theme_font_override("font", f_cond_b if grito else f_cond)
	l.add_theme_font_size_override("font_size", 22 if grito else 16)
	l.add_theme_color_override("font_color", UI_TINTA)
	b.add_child(l)
	capa_hud.add_child(b)
	b.reset_size()
	var pos := cabeza_p - Vector2(b.size.x / 2.0, b.size.y + 6.0)
	pos.x = clampf(pos.x, 10.0, ANCHO - b.size.x - 10.0)
	pos.y = clampf(pos.y, 70.0, ALTO - 300.0)
	b.position = pos
	b.pivot_offset = b.size / 2.0
	b.scale = Vector2(0.6, 0.6)
	var tw := create_tween()
	tw.tween_property(b, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(dur)
	tw.tween_property(b, "modulate:a", 0.0, 0.3)
	tw.tween_callback(b.queue_free)


func _texto_grande(texto: String) -> void:
	lbl_grande.text = texto
	lbl_grande.modulate.a = 1.0
	lbl_grande.scale = Vector2(2.0, 2.0)
	var tw := create_tween()
	tw.tween_property(lbl_grande, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.4)
	tw.tween_property(lbl_grande, "modulate:a", 0.0, 0.4)


func _puntos_flotantes(txt: String, col: Color) -> void:
	var l := _lbl(capa_hud, txt, f_cond_b, 22, col, Vector2(150.0, 10.0))
	_sombra_texto(l)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", 44.0, 1.0)
	tw.tween_property(l, "modulate:a", 0.0, 0.6).set_delay(0.5)
	tw.chain().tween_callback(l.queue_free)


# ------------------------------------------------------------------ walkie
func _radio(texto: String, error: bool) -> void:
	cola_msgs.append([texto, error])


func _mostrar_siguiente_mensaje() -> void:
	var m: Array = cola_msgs.pop_front()
	var texto: String = m[0]
	var error: bool = m[1]
	lbl_radio.text = texto
	radio_sb.border_color = Color(0.95, 0.3, 0.25) if error else Color(0.3, 0.8, 0.4)
	lbl_radio_titulo.add_theme_color_override("font_color", Color(1.0, 0.55, 0.5) if error else Color(0.55, 0.75, 0.6))
	lbl_radio_titulo.text = "JEFE  ·  walkie  ·  VÍCTIMA %d/%d" % [victimas, VICTIMAS_MAX] if error else "JEFE  ·  walkie"
	t_msg = clampf(2.5 + texto.length() * 0.05, 3.5, 7.0)
	radio_panel.modulate.a = 0.0
	create_tween().tween_property(radio_panel, "modulate:a", 1.0, 0.15)
	_sfx("error" if error else "radio", -2.0)


# ------------------------------------------------------------------ bucle
func _process(delta: float) -> void:
	t_global += delta
	if fin_bloqueo > 0.0:
		fin_bloqueo -= delta
	var dm := delta * escala_tiempo
	t_mundo += dm
	# mensajes del walkie
	if t_msg > 0.0:
		t_msg -= delta
		if t_msg <= 0.0:
			create_tween().tween_property(radio_panel, "modulate:a", 0.0, 0.3)
	elif not cola_msgs.is_empty():
		_mostrar_siguiente_mensaje()
	if t_bocadillo > 0.0:
		t_bocadillo -= delta
		if t_bocadillo <= 0.0:
			bocadillo.visible = false
	if fase == Fase.JUGANDO and estado == Estado.ANDANDO:
		_jugar(delta)
	elif fase == Fase.TITULO:
		# en el título la pista "respira" sola
		cam_z = 0.0
	_actualizar_gente(dm)
	_actualizar_escena(delta)
	_actualizar_porteo(delta)
	_actualizar_vomito(delta)
	if fase == Fase.JUGANDO:
		_actualizar_hud()


func _actualizar_escena(delta: float) -> void:
	# cubo y su luz celestial
	var pc := _proyectar(0.0, CUBO_Z)
	var sc := pc.z / 352.0
	cubo.scale = Vector2(sc, sc)
	cubo.position = Vector2(pc.x, pc.y) - Vector2(150.0, 410.0) * sc
	cubo.z_index = _z_index(CUBO_Z)
	var alto_techo := pc.z * (4.2 - 0.0)
	luz_cubo.scale = Vector2(pc.z * 2.4 / 256.0, alto_techo / 900.0)
	luz_cubo.position = Vector2(pc.x - 128.0 * luz_cubo.scale.x, pc.y - alto_techo)
	luz_cubo.z_index = _z_index(CUBO_Z) + 1
	cubo.modulate = Color(1, 1, 1) * (1.0 - oscuridad * 0.6)
	# haces de los focos
	var latido := t_mundo * BPM / 60.0
	for i in range(haces.size()):
		var h: Sprite2D = haces[i]
		h.rotation = sin(t_mundo * (0.5 + i * 0.17) + i * 1.7) * 0.55
		var col: Color = LUCES[(i + int(latido / 4.0)) % LUCES.size()]
		col.a = (0.1 + 0.08 * exp(-fmod(latido, 1.0) * 3.0)) * (1.0 - oscuridad)
		h.modulate = col
	# cámara: inclinación al moverte, bote al andar, temblor y zoom de cinemática
	if temblor > 0.0 and estado == Estado.ANDANDO:
		temblor = maxf(temblor - delta * 2.0, 0.0)
	if flash > 0.0 and estado == Estado.ANDANDO:
		flash = maxf(flash - delta * 2.0, 0.0)
	var bote := 0.0
	if fase == Fase.JUGANDO and estado == Estado.ANDANDO:
		bote = absf(sin(fase_paso)) * 4.0
	var giro := -vel_x * 0.01
	var tb := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * temblor * 14.0
	var f := Vector2(clampf(foco.x, 480.0, 800.0), clampf(foco.y, 260.0, 460.0))
	var t := Transform2D(giro, Vector2(zoom, zoom), 0.0, Vector2.ZERO)
	t.origin = CENTRO + Vector2(0.0, bote) + tb - t.basis_xform(f)
	mundo.transform = t
	# uniforms de la sala
	sala_mat.set_shader_parameter("cam_x", cam_x)
	sala_mat.set_shader_parameter("cam_z", cam_z)
	sala_mat.set_shader_parameter("tiempo", t_mundo)
	sala_mat.set_shader_parameter("flash", flash)
	sala_mat.set_shader_parameter("oscuridad", oscuridad)
	sala_mat.set_shader_parameter("verde", clampf((nausea - 50.0) / 50.0, 0.0, 1.0))


# ------------------------------------------------------------------ entrada
func _on_overlay_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_pulsar_continuar()


func _pulsar_continuar() -> void:
	if fase == Fase.TITULO:
		_iniciar()
	elif fase == Fase.ENTRE_NIVELES and fin_bloqueo <= 0.0:
		_empezar_nivel(nivel + 1)
	elif fase == Fase.FIN and fin_bloqueo <= 0.0 and standalone:
		_iniciar()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if not k.pressed or k.echo:
		return
	match k.keycode:
		KEY_ESCAPE:
			_salir()
		KEY_R, KEY_ENTER, KEY_SPACE:
			if fase != Fase.JUGANDO:
				_pulsar_continuar()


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


## Borrachos de este turno (el mapa elige el tramo según la noche): el primero,
## cuántos tocan y cuántos van ya al cubo. Ejecutado solo, son los cinco.
func _primero() -> int:
	return clampi(nivel_inicial, 1, NIVELES.size())


func _total_turno() -> int:
	return maxi(1, mini(nivel_final, NIVELES.size()) - _primero() + 1)


func _hechos() -> int:
	return clampi(niveles_superados - (_primero() - 1), 0, _total_turno())
