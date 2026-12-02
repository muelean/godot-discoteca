extends Node2D
## CONTROL DE ACCESO - minijuego de la puerta de la discoteca (Godot 4.2+)
##
## Eres el portero. Cada cliente te da su documento: compruébalo contra las
## normas de la noche (edad, caducidad, foto, lista de vetados, vestimenta y
## cacheo) y decide: PASA o NO PASA. Si le rechazas, elige el motivo.
## El jefe te va pasando normas nuevas por el walkie durante el turno.
## Tres avisos del jefe y estás despedido.
##
## Integración: instancia main.tscn, pon `standalone = false`, escucha
## `minijuego_terminado(pts, vidas_restantes)` y quítalo del árbol.

signal minijuego_terminado(pts: int, vidas_restantes: int)

@export var standalone: bool = true

## --- Integración con el mapa de la discoteca ---
var salida_esc := false        # true si se ha salido con Esc (el mapa lo cuenta como abandonado)
## El mapa los cambia según la noche (ver comun/minijuego_adaptado.gd). Ejecutado solo: turno de 00:00 a 04:00.
var duracion_turno := 240.0     # segundos reales que dura el turno
var minutos_turno := 240.0      # minutos del reloj del juego que dura el turno
var hora_apertura := 0          # hora (en minutos) a la que abre la puerta: 21:00 = 21 * 60
var calendario: Array = CALENDARIO   # [minuto del turno en que se activa, id de norma]

enum Fase { TITULO, JUGANDO, FIN }
enum Paso { VACIO, LLEGANDO, REVISANDO, CACHEANDO, MOTIVO, SALIENDO }
enum Motivo { MENOR, CADUCADO, FOTO, VETADO, VESTIMENTA, OBJETO }

# ------------------------------------------------------------------ ajustes
const ANCHO := 1280.0
const ALTO := 720.0
const AVISOS_MAX := 3                  # errores permitidos (= vidas)
const PUNTOS_PASA := 100               # dejar pasar a quien debía pasar
const PUNTOS_RECHAZO := 150            # rechazar con el motivo correcto
const PUNTOS_RECHAZO_PARCIAL := 50     # rechazar bien pero con otro motivo
const BONUS_RAPIDEZ := 50              # bonus máximo por decidir rápido
const TIEMPO_BONUS := 14.0             # segundos durante los que se gana bonus
const PROB_INFRACCION := 0.5           # probabilidad de que un cliente incumpla algo
const TIEMPO_CACHEO := 1.1

# Normas: id -> [texto en el portapapeles, motivo, mensaje del jefe al activarla]
const NORMAS := {
	"edad": ["Solo mayores de 18 años.", Motivo.MENOR, ""],
	"caducidad": ["Documento en vigor (mira la fecha de validez).", Motivo.CADUCADO, ""],
	"foto": ["La cara tiene que coincidir con la foto del documento.", Motivo.FOTO, ""],
	"vetados": ["Nadie de la lista de vetados.", Motivo.VETADO,
		"Te he dejado la lista de vetados en el portapapeles. Esos no entran."],
	"cacheo": ["Cacheo: ni navajas, ni botellas, ni bengalas, ni sprays.", Motivo.OBJETO,
		"Ha habido movida dentro. Desde ya, cacheo a todo el mundo con el detector."],
	"chandal": ["Nada de chándal (ni arriba ni abajo).", Motivo.VESTIMENTA,
		"Viene gente del partido. Nada de chándal, ni chaqueta ni pantalón."],
	"chanclas": ["Nada de chanclas.", Motivo.VESTIMENTA,
		"¿Chanclas? Aquí no. Que no pase nadie en chanclas."],
	"gorra": ["Nadie con gorra.", Motivo.VESTIMENTA,
		"Orden del dueño: nadie con gorra en la sala."],
}
# [minuto del reloj en que se activa, id de norma]
const CALENDARIO := [
	[0, "edad"], [0, "caducidad"], [0, "foto"],
	[25, "vetados"], [70, "cacheo"], [115, "chandal"], [160, "chanclas"], [195, "gorra"],
]
const TEXTO_MOTIVO := {
	Motivo.MENOR: "Menor de edad",
	Motivo.CADUCADO: "Documento caducado",
	Motivo.FOTO: "No es la persona de la foto",
	Motivo.VETADO: "Está en la lista de vetados",
	Motivo.VESTIMENTA: "No cumple la vestimenta",
	Motivo.OBJETO: "Lleva un objeto prohibido",
}

# Escena
const PERSONA_X := 330.0
const PIES_Y := 694.0
const PIES_LIENZO := 617.0     # y de los pies dentro del lienzo de 300x640
const CENTRO_LIENZO := 150.0
const PUERTA_X := 481.0
const COLA := [Vector2(165.0, 668.0), Vector2(68.0, 660.0)]
const COLA_ESCALA := [0.8, 0.74]
const LUZ_CLIENTE := Color(0.93, 0.89, 0.9)
const LUZ_COLA := Color(0.3, 0.28, 0.34)

# Mesa
const POS_DNI := Vector2(655.0, 52.0)
const POS_PORTAPAPELES := Vector2(1030.0, 8.0)
const POS_MOVIL := Vector2(660.0, 312.0)
# Zona escribible del papel del portapapeles (sin la pinza ni el margen rojo)
const MARGEN_NORMAS := Vector2(44.0, 78.0)
const ANCHO_NORMAS := 168.0
const ALTO_NORMAS := 452.0
const POS_BANDEJA := Vector2(808.0, 318.0)
const POS_WALKIE := Vector2(812.0, 482.0)
const POS_SELLO := Vector2(668.0, 562.0)
const POS_BOTON := Vector2(848.0, 562.0)
const POS_DETECTOR := Vector2(1036.0, 584.0)

# Paletas
const PIELES := [Color(0.98, 0.84, 0.74), Color(0.93, 0.75, 0.61), Color(0.78, 0.58, 0.43),
	Color(0.58, 0.40, 0.28), Color(0.38, 0.25, 0.18)]
const PELOS := [Color(0.13, 0.11, 0.10), Color(0.36, 0.23, 0.15), Color(0.88, 0.72, 0.46),
	Color(0.68, 0.31, 0.16), Color(0.72, 0.72, 0.72)]
const GRUPO_PELO := [0, 0, 1, 2, 1]   # negro/castaño se parecen; rubio/canoso también
const ROPA := [Color(0.12, 0.12, 0.13), Color(0.85, 0.85, 0.82), Color(0.2, 0.23, 0.32),
	Color(0.45, 0.08, 0.12), Color(0.18, 0.3, 0.22), Color(0.5, 0.42, 0.32), Color(0.32, 0.32, 0.35),
	Color(0.55, 0.2, 0.4), Color(0.75, 0.7, 0.6)]
const VAQUEROS := [Color(0.3, 0.42, 0.62), Color(0.16, 0.2, 0.3), Color(0.12, 0.12, 0.13), Color(0.45, 0.55, 0.7)]
const CHANDAL := [Color(0.12, 0.14, 0.35), Color(0.1, 0.1, 0.11), Color(0.45, 0.08, 0.1), Color(0.35, 0.36, 0.38)]
const GORRAS := [Color(0.1, 0.1, 0.11), Color(0.8, 0.2, 0.2), Color(0.2, 0.25, 0.5), Color(0.85, 0.85, 0.82)]

const NOMBRES_H := ["Alejandro", "Daniel", "Pablo", "Hugo", "Álvaro", "Adrián", "David", "Javier", "Sergio",
	"Mario", "Iván", "Rubén", "Raúl", "Marcos", "Jorge", "Diego", "Carlos", "Víctor", "Manuel", "Óscar", "Iker", "Unai"]
const NOMBRES_M := ["Lucía", "María", "Paula", "Laura", "Marta", "Andrea", "Sara", "Carmen", "Irene", "Elena",
	"Claudia", "Nerea", "Alba", "Cristina", "Noelia", "Raquel", "Ainhoa", "Julia", "Sofía", "Lorena", "Aitana", "Inés"]
const APELLIDOS := ["García", "Fernández", "González", "Rodríguez", "López", "Martínez", "Sánchez", "Pérez",
	"Gómez", "Martín", "Jiménez", "Ruiz", "Hernández", "Díaz", "Moreno", "Muñoz", "Álvarez", "Romero",
	"Navarro", "Torres", "Domínguez", "Vázquez", "Ramos", "Gil", "Serrano", "Molina", "Ortega", "Delgado",
	"Castro", "Rubio", "Marín", "Iglesias", "Garrido", "Cano", "Prieto", "Calvo", "Gallego", "Vidal"]
const LETRAS_DNI := "TRWAGMYFPDXBNJZSQVHLCKE"
const DIAS_SEMANA := ["dom.", "lun.", "mar.", "mié.", "jue.", "vie.", "sáb."]
const MESES := ["ene.", "feb.", "mar.", "abr.", "may.", "jun.", "jul.", "ago.", "sept.", "oct.", "nov.", "dic."]
const OBJ_PERMITIDOS := ["movil", "cartera", "llaves", "mechero"]
const OBJ_PROHIBIDOS := ["navaja", "botella", "bengala", "spray"]
const NOMBRE_OBJ := {"movil": "móvil", "cartera": "cartera", "llaves": "llaves", "mechero": "mechero",
	"navaja": "navaja", "botella": "botella", "bengala": "bengala", "spray": "spray de pimienta"}

const SALUDOS := ["Buenas.", "Hola, ¿qué tal?", "Buenas noches.", "¿Se puede?", "Hola.", "Ey, ¿qué pasa?", "Toma."]
const FRASES_MENOR := ["Tengo dieciocho, eh.", "Que sí, que soy mayor.", "Vengo con mis amigos..."]
const FRASES_ESPERA := ["¿Hay algún problema?", "Venga, que hace frío...", "¿Todo bien?", "Es mi DNI, de verdad."]
const FRASES_RECHAZO := ["¿En serio?", "Venga ya...", "Pues vaya.", "¡Esto es una vergüenza!", "Me quejaré."]
const FRASES_PASA := ["Gracias.", "¡Gracias!", "Buenas noches.", "Genial."]


# ------------------------------------------------------------------ estado
var fase: int = Fase.TITULO
var paso: int = Paso.VACIO
var tex: Dictionary = {}
var snd: Dictionary = {}
var f_mono: Font
var f_mono_b: Font
var f_cond: Font
var f_cond_b: Font
var f_serif: Font
var f_serif_b: Font
var f_serif_i: Font
var f_fina: Font

var hoy: int = 0                    # día actual (días desde 1970-01-01)
var reloj: float = 0.0              # minutos desde que abre la puerta
var normas: Array = []              # ids activos
var idx_calendario: int = 0
var vetados: Array = []             # nombres completos
var cola: Array = []                # próximos clientes (Dictionary)
var cliente: Dictionary = {}
var t_revision: float = 0.0
var t_cacheo: float = 0.0
var cacheado: bool = false
var frases_dichas: int = 0
var fin_turno: bool = false

var puntos: int = 0
var avisos: int = 0
var atendidos: int = 0
var aciertos: int = 0
var dentro: int = 0
var mejor: int = 0
var fin_bloqueo: float = 0.0
var t_global: float = 0.0

# nodos
var capa_calle: Node2D
var nodo_cola: Node2D
var nodo_cliente: Node2D
var brillo_puerta: Sprite2D
var bocadillo: PanelContainer
var lbl_bocadillo: Label
var t_bocadillo: float = 0.0

var mesa: Control
var dni: Control
var dni_foto: Control
var dni_campos: Dictionary = {}
var dni_marca: TextureRect
var lista_normas: VBoxContainer
var lbl_hora: Label
var lbl_fecha: Label
var lbl_dentro: Label
var bandeja_items: Control
var leds: Array = []
var led_rx: Sprite2D
var btn_sello: TextureButton
var btn_boton: TextureButton
var btn_detector: TextureButton
var lbl_detector: Label
var menu_motivo: PanelContainer
var caja_motivos: VBoxContainer
var motivos_menu: Array = []

var lbl_puntos: Label
var radio_panel: Panel
var radio_sb: StyleBoxFlat
var lbl_radio_titulo: Label
var lbl_radio: Label
var cola_msgs: Array = []
var t_msg: float = 0.0
var overlay: Control
var ov_titulo: Label
var ov_texto: Label
var ambiente: AudioStreamPlayer


# ------------------------------------------------------------------ arranque
func _ready() -> void:
	randomize()
	_cargar_recursos()
	_crear_calle()
	_crear_mesa()
	_crear_hud()
	_crear_audio()
	_mostrar_titulo()


func _cargar_recursos() -> void:
	var nombres: Array = ["fondo", "cuerda", "dni", "dni_sombra", "portapapeles", "movil_mesa", "bandeja",
		"walkie", "led", "sello", "marca_ok", "marca_no", "boton_rojo", "detector",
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
	for o in OBJ_PERMITIDOS + OBJ_PROHIBIDOS:
		nombres.append("obj_" + o)
	for n in nombres:
		tex[n] = load("res://minijuegos/acceso/juego/assets/%s.png" % n) as Texture2D
	for n in ["ambiente", "puerta", "pasos", "tarjeta", "sello", "boton", "cacheo", "pitido",
			"radio", "error", "contador", "papel"]:
		snd[n] = load("res://minijuegos/acceso/juego/assets/audio/%s.wav" % n)
	f_mono = load("res://minijuegos/acceso/juego/assets/fonts/DejaVuSansMono.ttf") as Font
	f_mono_b = load("res://minijuegos/acceso/juego/assets/fonts/DejaVuSansMono-Bold.ttf") as Font
	# Estilo común de los minijuegos (el de la barra): Outfit para textos, Boldonse para títulos.
	# Las DejaVu Mono/Serif se quedan para lo "impreso" o manuscrito (DNI, firma, lista de vetados).
	f_cond = load("res://minijuegos/acceso/juego/assets/fonts/Outfit-Regular.ttf") as Font
	f_cond_b = load("res://minijuegos/acceso/juego/assets/fonts/Outfit-Bold.ttf") as Font
	f_serif = load("res://minijuegos/acceso/juego/assets/fonts/DejaVuSerif.ttf") as Font
	f_serif_b = load("res://minijuegos/acceso/juego/assets/fonts/Boldonse-Regular.ttf") as Font
	f_serif_i = load("res://minijuegos/acceso/juego/assets/fonts/DejaVuSerif-Italic.ttf") as Font
	f_fina = load("res://minijuegos/acceso/juego/assets/fonts/Outfit-Regular.ttf") as Font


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


# ------------------------------------------------------------------ calle
func _crear_calle() -> void:
	_sprite(self, "fondo", Vector2.ZERO)
	capa_calle = Node2D.new()
	add_child(capa_calle)
	brillo_puerta = Sprite2D.new()
	var grad := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.45, 0.85, 0.9))
	g.set_color(1, Color(1.0, 0.3, 0.7, 0.0))
	grad.gradient = g
	grad.fill = GradientTexture2D.FILL_RADIAL
	grad.fill_from = Vector2(0.5, 0.5)
	grad.fill_to = Vector2(1.0, 0.5)
	grad.width = 256
	grad.height = 256
	brillo_puerta.texture = grad
	brillo_puerta.position = Vector2(PUERTA_X, 420.0)
	brillo_puerta.scale = Vector2(1.1, 2.0)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	brillo_puerta.material = mat
	brillo_puerta.modulate.a = 0.0
	capa_calle.add_child(brillo_puerta)
	nodo_cola = Node2D.new()
	capa_calle.add_child(nodo_cola)
	_sprite(capa_calle, "cuerda", Vector2(8.0, 482.0))
	nodo_cliente = Node2D.new()
	capa_calle.add_child(nodo_cliente)

	bocadillo = PanelContainer.new()
	var sb_boca := _caja_ui(Color(0.99, 0.97, 1.0, 0.97), Color(UI_ROSA, 0.9), 16, 3, 9)
	sb_boca.shadow_color = Color(0, 0, 0, 0.35)
	sb_boca.shadow_size = 6
	bocadillo.add_theme_stylebox_override("panel", sb_boca)
	bocadillo.position = Vector2(PERSONA_X + 52.0, 44.0)
	bocadillo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bocadillo.visible = false
	add_child(bocadillo)
	lbl_bocadillo = Label.new()
	lbl_bocadillo.add_theme_font_override("font", f_cond)
	lbl_bocadillo.add_theme_font_size_override("font_size", 18)
	lbl_bocadillo.add_theme_color_override("font_color", UI_TINTA)
	bocadillo.add_child(lbl_bocadillo)


## Monta una persona por capas. Si `retrato` es true se usa para la foto del documento.
func _crear_persona(c: Dictionary, retrato: bool) -> Node2D:
	var root := Node2D.new()
	var fem: bool = c["fem"]
	var piel: Color = PIELES[c["piel"]]
	var col_pelo: Color = PELOS[c["color_pelo"]]
	var pelo: String = c["pelo"]
	if not retrato:
		var sh := _sprite(root, "p_sombra", Vector2(CENTRO_LIENZO - 110.0, PIES_LIENZO - 25.0))
		sh.modulate = Color(1, 1, 1, 0.8)
	if pelo != "" and tex.has("p_pelo_%s_atras" % pelo):
		_sprite(root, "p_pelo_%s_atras" % pelo, Vector2.ZERO, col_pelo)
	_sprite(root, "p_piel", Vector2.ZERO, piel)
	if retrato:
		_sprite(root, "p_top_camiseta", Vector2.ZERO, Color(0.22, 0.22, 0.25))
	else:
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
	if not retrato and c["gorra"]:
		_sprite(root, "p_gorra", Vector2.ZERO, c["col_gorra"])
	return root


func _transform_persona(n: Node2D, pies: Vector2, escala: float) -> void:
	n.scale = Vector2(escala, escala)
	n.position = pies - Vector2(CENTRO_LIENZO, PIES_LIENZO) * escala


func _reconstruir_cola() -> void:
	for h in nodo_cola.get_children():
		h.queue_free()
	# el último de la cola se dibuja primero (queda detrás)
	for i in range(mini(cola.size(), COLA.size()) - 1, -1, -1):
		var p := _crear_persona(cola[i], false)
		_transform_persona(p, COLA[i] + Vector2(-60.0, 0.0), COLA_ESCALA[i])
		p.modulate = LUZ_COLA
		nodo_cola.add_child(p)
		var tw := create_tween()
		tw.tween_property(p, "position:x", p.position.x + 60.0, 1.2)


# ------------------------------------------------------------------ mesa
func _crear_mesa() -> void:
	mesa = Control.new()
	mesa.size = Vector2(ANCHO, ALTO)
	mesa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(mesa)

	# --- portapapeles con normas y vetados
	var pp := TextureRect.new()
	pp.texture = tex["portapapeles"]
	pp.position = POS_PORTAPAPELES
	pp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mesa.add_child(pp)
	lista_normas = VBoxContainer.new()
	lista_normas.position = POS_PORTAPAPELES + MARGEN_NORMAS
	lista_normas.size = Vector2(ANCHO_NORMAS, ALTO_NORMAS)
	lista_normas.clip_contents = true   # si hay muchos vetados, que no se salgan del papel
	lista_normas.add_theme_constant_override("separation", 4)
	lista_normas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mesa.add_child(lista_normas)

	# --- móvil con la hora y la fecha
	var mv := TextureRect.new()
	mv.texture = tex["movil_mesa"]
	mv.position = POS_MOVIL
	mv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mesa.add_child(mv)
	lbl_fecha = _lbl(mesa, "", f_cond, 13, Color(0.85, 0.85, 0.92), POS_MOVIL + Vector2(8.0, 34.0), 112.0, HORIZONTAL_ALIGNMENT_CENTER)
	lbl_hora = _lbl(mesa, _hora_texto(0.0), f_fina, 40, Color(0.95, 0.95, 1.0), POS_MOVIL + Vector2(8.0, 50.0), 112.0, HORIZONTAL_ALIGNMENT_CENTER)
	lbl_dentro = _lbl(mesa, "", f_cond, 12, Color(0.75, 0.75, 0.85), POS_MOVIL + Vector2(14.0, 168.0), 100.0, HORIZONTAL_ALIGNMENT_LEFT)
	var cierre := _lbl(mesa, "Cierre de puerta\n" + _hora_texto(minutos_turno), f_cond, 11, Color(0.6, 0.6, 0.7), POS_MOVIL + Vector2(10.0, 206.0), 108.0, HORIZONTAL_ALIGNMENT_CENTER)
	cierre.size = Vector2(108.0, 32.0)

	# --- bandeja del cacheo
	var bj := TextureRect.new()
	bj.texture = tex["bandeja"]
	bj.position = POS_BANDEJA
	bj.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mesa.add_child(bj)
	bandeja_items = Control.new()
	bandeja_items.position = POS_BANDEJA + Vector2(12.0, 12.0)
	bandeja_items.size = Vector2(184.0, 130.0)
	bandeja_items.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mesa.add_child(bandeja_items)

	# --- walkie con los avisos (LEDs)
	var wk := TextureRect.new()
	wk.texture = tex["walkie"]
	wk.position = POS_WALKIE
	wk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mesa.add_child(wk)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for i in range(AVISOS_MAX):
		var l := Sprite2D.new()
		l.texture = tex["led"]
		l.position = POS_WALKIE + Vector2(106.0 + i * 16.0, 66.0)
		l.scale = Vector2(0.75, 0.75)
		l.material = mat
		add_child(l)
		leds.append(l)
	led_rx = Sprite2D.new()
	led_rx.texture = tex["led"]
	led_rx.position = POS_WALKIE + Vector2(89.0, 55.0)
	led_rx.scale = Vector2(0.6, 0.6)
	led_rx.material = mat
	led_rx.modulate = Color(0.2, 1.0, 0.3, 0.0)
	add_child(led_rx)
	var lw := _lbl(mesa, "AVISOS", f_cond_b, 10, Color(0.55, 0.55, 0.55), POS_WALKIE + Vector2(98.0, 76.0), 60.0, HORIZONTAL_ALIGNMENT_CENTER)
	lw.modulate.a = 0.8

	# --- documento
	dni = Control.new()
	dni.size = Vector2(360.0, 228.0)
	dni.position = POS_DNI
	dni.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mesa.add_child(dni)
	var sdni := TextureRect.new()
	sdni.texture = tex["dni_sombra"]
	sdni.position = Vector2(5.0, 8.0)
	sdni.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dni.add_child(sdni)
	var tdni := TextureRect.new()
	tdni.texture = tex["dni"]
	tdni.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dni.add_child(tdni)
	_lbl(dni, "DOCUMENTO DE IDENTIDAD", f_cond_b, 15, Color(0.95, 0.95, 0.92), Vector2(14.0, 8.0))
	_lbl(dni, "ESP", f_cond_b, 15, Color(0.85, 0.75, 0.4), Vector2(300.0, 8.0), 46.0, HORIZONTAL_ALIGNMENT_RIGHT)
	dni_foto = Control.new()
	dni_foto.position = Vector2(16.0, 48.0)
	dni_foto.size = Vector2(104.0, 132.0)
	dni_foto.clip_contents = true
	dni_foto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dni.add_child(dni_foto)
	var tinta := Color(0.12, 0.13, 0.16)
	var etiqueta := Color(0.3, 0.38, 0.42)
	var filas := [["APELLIDOS", "apellidos", 44.0], ["NOMBRE", "nombre", 80.0],
		["FECHA DE NACIMIENTO", "nacimiento", 116.0], ["VÁLIDO HASTA", "caducidad", 152.0]]
	for f in filas:
		_lbl(dni, f[0], f_cond, 10, etiqueta, Vector2(134.0, f[2]))
		dni_campos[f[1]] = _lbl(dni, "", f_mono_b, 15, tinta, Vector2(134.0, f[2] + 12.0))
	_lbl(dni, "SEXO", f_cond, 10, etiqueta, Vector2(250.0, 116.0))
	dni_campos["sexo"] = _lbl(dni, "", f_mono_b, 15, tinta, Vector2(250.0, 128.0))
	_lbl(dni, "DNI", f_cond, 10, etiqueta, Vector2(16.0, 186.0))
	dni_campos["num"] = _lbl(dni, "", f_mono_b, 15, tinta, Vector2(16.0, 198.0))
	_lbl(dni, "FIRMA", f_cond, 10, etiqueta, Vector2(134.0, 188.0))
	dni_campos["firma"] = _lbl(dni, "", f_serif_i, 17, Color(0.1, 0.15, 0.4), Vector2(134.0, 198.0))
	dni_marca = TextureRect.new()
	dni_marca.position = Vector2(120.0, 90.0)
	dni_marca.pivot_offset = Vector2(85.0, 40.0)
	dni_marca.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dni_marca.visible = false
	dni.add_child(dni_marca)
	dni.visible = false

	# --- controles: sello (pasa), botón rojo (no pasa) y detector (cachear)
	btn_sello = _boton("sello", POS_SELLO, _on_pasa)
	btn_boton = _boton("boton_rojo", POS_BOTON, _on_no_pasa)
	btn_detector = _boton("detector", POS_DETECTOR, _on_cachear)
	var l1 := _lbl(mesa, "PASA  [A]", f_cond_b, 15, Color(0.85, 0.95, 0.85), POS_SELLO + Vector2(0.0, 126.0), 150.0, HORIZONTAL_ALIGNMENT_CENTER)
	var l2 := _lbl(mesa, "NO PASA  [X]", f_cond_b, 15, Color(1.0, 0.8, 0.78), POS_BOTON + Vector2(0.0, 126.0), 150.0, HORIZONTAL_ALIGNMENT_CENTER)
	lbl_detector = _lbl(mesa, "CACHEAR  [C]", f_cond_b, 15, Color(0.95, 0.9, 0.7), POS_DETECTOR + Vector2(0.0, 106.0), 236.0, HORIZONTAL_ALIGNMENT_CENTER)
	for l in [l1, l2, lbl_detector]:
		_sombra_texto(l, 1.0)

	# --- menú de motivo del rechazo
	menu_motivo = PanelContainer.new()
	var sb := _caja_ui(Color(0.99, 0.97, 1.0, 0.98), Color(UI_ROSA, 0.9), 16, 3, 12)
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(4, 6)
	menu_motivo.add_theme_stylebox_override("panel", sb)
	menu_motivo.position = Vector2(808.0, 214.0)
	menu_motivo.visible = false
	mesa.add_child(menu_motivo)
	caja_motivos = VBoxContainer.new()
	caja_motivos.add_theme_constant_override("separation", 3)
	menu_motivo.add_child(caja_motivos)


func _boton(nombre: String, pos: Vector2, cb: Callable) -> TextureButton:
	var b := TextureButton.new()
	b.texture_normal = tex[nombre]
	b.position = pos
	b.pivot_offset = tex[nombre].get_size() / 2.0
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	b.mouse_entered.connect(_hover.bind(b, true))
	b.mouse_exited.connect(_hover.bind(b, false))
	mesa.add_child(b)
	return b


func _hover(b: TextureButton, sobre: bool) -> void:
	if b.disabled:
		return
	b.modulate = Color(1.15, 1.15, 1.15) if sobre else Color.WHITE


func _pulsar_visual(b: Control) -> void:
	var tw := create_tween()
	tw.tween_property(b, "scale", Vector2(0.92, 0.92), 0.06)
	tw.tween_property(b, "scale", Vector2.ONE, 0.12)


func _actualizar_botones() -> void:
	var activo := fase == Fase.JUGANDO and paso == Paso.REVISANDO
	for b in [btn_sello, btn_boton]:
		b.disabled = not activo
		b.modulate = Color.WHITE if activo else Color(0.6, 0.6, 0.6)
	var det := activo and normas.has("cacheo") and not cacheado
	btn_detector.disabled = not det
	btn_detector.modulate = Color.WHITE if det else Color(0.45, 0.45, 0.45)
	btn_detector.visible = normas.has("cacheo")
	lbl_detector.visible = normas.has("cacheo")
	if cacheado:
		lbl_detector.text = "CACHEADO"
	else:
		lbl_detector.text = "CACHEAR  [C]"


# ------------------------------------------------------------------ HUD
func _crear_hud() -> void:
	var capa := CanvasLayer.new()
	capa.layer = 10
	add_child(capa)
	lbl_puntos = _lbl(capa, "PUNTOS 0", f_cond_b, 24, Color(1.0, 0.85, 0.3), Vector2(18.0, 10.0), 300.0)
	lbl_puntos.add_theme_color_override("font_outline_color", UI_TINTA)
	lbl_puntos.add_theme_constant_override("outline_size", 7)
	_sombra_texto(lbl_puntos)

	radio_panel = Panel.new()
	var sb := _caja_ui(UI_PANEL, Color(UI_ROSA, 0.7), 16, 2, 0)
	sb.border_width_left = 6
	sb.border_color = Color(0.3, 0.8, 0.4)
	radio_panel.add_theme_stylebox_override("panel", sb)
	radio_sb = sb
	radio_panel.position = Vector2(14.0, 606.0)
	radio_panel.size = Vector2(600.0, 100.0)
	radio_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radio_panel.modulate.a = 0.0
	capa.add_child(radio_panel)
	lbl_radio_titulo = _lbl(radio_panel, "JEFE  ·  walkie", f_cond_b, 12, Color(0.55, 0.75, 0.6), Vector2(18.0, 8.0), 560.0)
	lbl_radio = _lbl(radio_panel, "", f_cond, 18, Color(0.93, 0.93, 0.9), Vector2(18.0, 26.0), 566.0)
	lbl_radio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_radio.size = Vector2(566.0, 70.0)

	overlay = Control.new()
	overlay.size = Vector2(ANCHO, ALTO)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.gui_input.connect(_on_overlay_input)
	capa.add_child(overlay)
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
	marco.position = Vector2(120.0, 50.0)
	marco.size = Vector2(1040.0, 620.0)
	marco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(marco)
	ov_titulo = _lbl(overlay, "", f_serif_b, 44, UI_ROSA, Vector2(140.0, 76.0), 1000.0, HORIZONTAL_ALIGNMENT_CENTER)
	ov_titulo.add_theme_color_override("font_outline_color", Color(0.15, 0.0, 0.2))
	ov_titulo.add_theme_constant_override("outline_size", 10)
	ov_texto = _lbl(overlay, "", f_cond, 21, Color(0.93, 0.9, 0.97), Vector2(190.0, 190.0), 900.0, HORIZONTAL_ALIGNMENT_CENTER)
	ov_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ov_texto.size = Vector2(900.0, 500.0)


func _crear_audio() -> void:
	ambiente = AudioStreamPlayer.new()
	var m = snd["ambiente"]
	if m is AudioStreamWAV:
		var w := m as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.data.size() / 2)
	ambiente.stream = m
	ambiente.volume_db = -6.0
	ambiente.finished.connect(ambiente.play)
	add_child(ambiente)
	ambiente.play()


func _sfx(nombre: String, vol: float = 0.0) -> void:
	if not snd.has(nombre) or snd[nombre] == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = snd[nombre]
	p.volume_db = vol
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


# ------------------------------------------------------------------ pantallas
func _mostrar_titulo() -> void:
	fase = Fase.TITULO
	ov_titulo.text = "CONTROL DE ACCESO"
	ov_texto.text = "Esta noche estás tú en la puerta.\n\n" \
		+ "Cada cliente te da su documento. Compruébalo con las normas del portapapeles: " \
		+ "edad, fecha de validez y que la foto sea de quien la trae. " \
		+ "El jefe te irá pasando normas nuevas por el walkie durante el turno.\n\n" \
		+ "SELLO = pasa  [A]      BOTÓN ROJO = no pasa  [X]      DETECTOR = cachear  [C]\n" \
		+ "Si rechazas a alguien, elige el motivo (1-6).\n\n" \
		+ "Tres avisos del jefe y te vas a casa.\n\n" \
		+ "Haz clic para empezar el turno"
	overlay.visible = true
	_fijar_hoy()
	_actualizar_hud()
	_actualizar_botones()


func _iniciar() -> void:
	puntos = 0
	avisos = 0
	atendidos = 0
	aciertos = 0
	dentro = 0
	reloj = 0.0
	idx_calendario = 0
	normas.clear()
	fin_turno = false
	cola_msgs.clear()
	t_msg = 0.0
	radio_panel.modulate.a = 0.0
	for h in lista_normas.get_children():
		lista_normas.remove_child(h)
		h.queue_free()
	var t := _lbl(lista_normas, "NORMAS DE LA PUERTA", f_cond_b, 15, Color(0.1, 0.1, 0.12), Vector2.ZERO, ANCHO_NORMAS)
	t.custom_minimum_size = Vector2(ANCHO_NORMAS, 22.0)
	_fijar_hoy()
	_generar_vetados()
	_activar_normas(false)
	cliente = {}
	cola.clear()
	for i in range(COLA.size()):
		cola.append(_generar_cliente())
	for h in nodo_cliente.get_children():
		h.queue_free()
	_reconstruir_cola()
	_vaciar_bandeja()
	dni.visible = false
	menu_motivo.visible = false
	bocadillo.visible = false
	paso = Paso.VACIO
	fase = Fase.JUGANDO
	overlay.visible = false
	_actualizar_hud()
	_actualizar_botones()
	_radio("Abrimos puerta. Mira bien los documentos, que esta noche hay inspección.", false)
	get_tree().create_timer(1.2).timeout.connect(_siguiente_cliente)


func _fijar_hoy() -> void:
	var d := Time.get_date_dict_from_system()
	hoy = _dias(int(d["year"]), int(d["month"]), int(d["day"]))


func _terminar(despedido: bool) -> void:
	if fase != Fase.JUGANDO:
		return
	fase = Fase.FIN
	paso = Paso.VACIO
	fin_bloqueo = 1.0
	mejor = maxi(mejor, puntos)
	menu_motivo.visible = false
	_actualizar_botones()
	_sfx("puerta", -8.0)
	if despedido:
		ov_titulo.text = "ESTÁS DESPEDIDO"
	else:
		ov_titulo.text = "FIN DEL TURNO"
	var precision := 0
	if atendidos > 0:
		precision = int(round(100.0 * aciertos / atendidos))
	ov_texto.text = "Hora: %s\n\nClientes atendidos: %d\nDecisiones correctas: %d (%d %%)\nAvisos del jefe: %d de %d\nGente dentro: %d\n\nPUNTOS: %d\nMejor marca: %d\n\nClic o R para repetir   ·   Esc para salir" \
		% [_hora_texto(), atendidos, aciertos, precision, avisos, AVISOS_MAX, dentro, puntos, mejor]
	ov_texto.text = _texto_integrado(ov_texto.text)
	overlay.visible = true
	minijuego_terminado.emit(puntos, AVISOS_MAX - avisos)


func _salir() -> void:
	salida_esc = fase != Fase.FIN
	if standalone:
		get_tree().quit()
	else:
		minijuego_terminado.emit(puntos, AVISOS_MAX - avisos)


# ------------------------------------------------------------------ normas
func _activar_normas(avisar: bool) -> void:
	while idx_calendario < calendario.size() and reloj >= float(calendario[idx_calendario][0]):
		var id: String = calendario[idx_calendario][1]
		idx_calendario += 1
		if normas.has(id):
			continue
		normas.append(id)
		var nueva := avisar and reloj > 0.5
		var l := _lbl(lista_normas, "• " + str(NORMAS[id][0]), f_serif_i if nueva else f_cond, 13,
			Color(0.55, 0.08, 0.08) if nueva else Color(0.12, 0.12, 0.15), Vector2.ZERO, ANCHO_NORMAS)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if id == "vetados":
			var cab := _lbl(lista_normas, "VETADOS:", f_cond_b, 13, Color(0.55, 0.08, 0.08), Vector2.ZERO, ANCHO_NORMAS)
			cab.custom_minimum_size = Vector2(ANCHO_NORMAS, 18.0)
			for v in vetados:
				_lbl(lista_normas, "   " + str(v), f_serif, 12, Color(0.15, 0.12, 0.12), Vector2.ZERO, ANCHO_NORMAS)
		if nueva:
			l.modulate = Color(1, 1, 1, 0)
			var tw := create_tween()
			tw.tween_property(l, "modulate:a", 1.0, 0.6)
			_sfx("papel", -4.0)
			var msg: String = NORMAS[id][2]
			if msg != "":
				_radio(msg, false)
	_actualizar_botones()


func _generar_vetados() -> void:
	vetados.clear()
	while vetados.size() < 5:
		var fem := randf() < 0.4
		var n: String = (NOMBRES_M if fem else NOMBRES_H).pick_random()
		var nom := "%s %s %s" % [n, APELLIDOS.pick_random(), APELLIDOS.pick_random()]
		if not vetados.has(nom):
			vetados.append(nom)


# ------------------------------------------------------------------ fechas
func _dias(y: int, m: int, d: int) -> int:
	var yy := y - (1 if m <= 2 else 0)
	var era := (yy if yy >= 0 else yy - 399) / 400
	var yoe := yy - era * 400
	var mp := (m + 9) % 12
	var doy := (153 * mp + 2) / 5 + d - 1
	var doe := yoe * 365 + yoe / 4 - yoe / 100 + doy
	return era * 146097 + doe - 719468


func _civil(z0: int) -> Array:
	var z := z0 + 719468
	var era := (z if z >= 0 else z - 146096) / 146097
	var doe := z - era * 146097
	var yoe := (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
	var y := yoe + era * 400
	var doy := doe - (365 * yoe + yoe / 4 - yoe / 100)
	var mp := (5 * doy + 2) / 153
	var d := doy - (153 * mp + 2) / 5 + 1
	var m := mp + 3 if mp < 10 else mp - 9
	if m <= 2:
		y += 1
	return [y, m, d]


func _edad(nac: int) -> int:
	var a := _civil(nac)
	var b := _civil(hoy)
	var e: int = int(b[0]) - int(a[0])
	if int(b[1]) < int(a[1]) or (int(b[1]) == int(a[1]) and int(b[2]) < int(a[2])):
		e -= 1
	return e


func _fecha_texto(dia: int) -> String:
	var c := _civil(dia)
	return "%02d/%02d/%04d" % [c[2], c[1], c[0]]


## Fecha que es el mismo día y mes que `dia` pero `anios` años antes.
func _anios_antes(dia: int, anios: int) -> int:
	var c := _civil(dia)
	var d: int = c[2]
	if int(c[1]) == 2 and d > 28:
		d = 28
	return _dias(int(c[0]) - anios, int(c[1]), d)


func _hora_texto(minutos: float = reloj) -> String:
	var m := (hora_apertura + int(minutos)) % (24 * 60)
	return "%02d:%02d" % [m / 60, m % 60]


# ------------------------------------------------------------------ clientes
func _rasgos_aleatorios(fem: bool) -> Dictionary:
	var r := {}
	r["fem"] = fem
	r["piel"] = randi() % PIELES.size()
	var cp := randi() % PELOS.size()
	if cp == 4 and randf() < 0.7:
		cp = randi() % 4
	r["color_pelo"] = cp
	if fem:
		r["pelo"] = ["largo", "largo", "coleta", "melena", "rizado", "corto"].pick_random()
		r["barba"] = ""
	else:
		r["pelo"] = ["corto", "corto", "rapado", "rizado", "", "largo"].pick_random()
		r["barba"] = ["", "", "barba", "barba_corta"].pick_random()
	r["gafas"] = randf() < 0.22
	return r


func _generar_cliente() -> Dictionary:
	var fem := randf() < 0.5
	var c := _rasgos_aleatorios(fem)
	# ropa
	if fem and randf() < 0.4:
		c["top"] = "vestido"
		c["bottom"] = ""
	else:
		c["top"] = ["camiseta", "camisa", "chaqueta", "camiseta"].pick_random()
		c["bottom"] = (["vaqueros", "pantalon", "falda"] if fem else ["vaqueros", "vaqueros", "pantalon"]).pick_random()
	c["col_top"] = ROPA.pick_random()
	c["col_bottom"] = VAQUEROS.pick_random() if c["bottom"] == "vaqueros" else ROPA.pick_random()
	c["zapatos"] = (["tacones", "zapatos", "zapatillas"] if fem else ["zapatos", "zapatillas"]).pick_random()
	c["gorra"] = false
	c["col_gorra"] = GORRAS.pick_random()
	# detalles que solo están permitidos mientras no haya norma
	if not normas.has("chandal") and randf() < 0.15:
		_poner_chandal(c)
	if not normas.has("chanclas") and randf() < 0.1:
		c["zapatos"] = "chanclas"
	if not normas.has("gorra") and randf() < 0.15:
		c["gorra"] = true
	# bolsillos
	var obj: Array = OBJ_PERMITIDOS.duplicate()
	obj.shuffle()
	c["objetos"] = obj.slice(0, randi_range(1, 3))
	# identidad
	var nombre: String = (NOMBRES_M if fem else NOMBRES_H).pick_random()
	c["nombre"] = nombre
	c["ap1"] = APELLIDOS.pick_random()
	c["ap2"] = APELLIDOS.pick_random()
	if normas.has("vetados") and randf() < 0.25:
		# se apellida como un vetado pero no es él (para despistar)
		var partes: PackedStringArray = str(vetados.pick_random()).split(" ")
		c["ap1"] = partes[1]
		c["ap2"] = APELLIDOS.pick_random()
	c["num"] = randi_range(10000000, 79999999)
	if randf() < 0.18:
		c["nacimiento"] = _anios_antes(hoy - randi_range(0, 45), 18)
	else:
		c["nacimiento"] = hoy - randi_range(19 * 365, 55 * 365)
	if randf() < 0.12:
		c["caducidad"] = hoy + randi_range(0, 15)
	else:
		c["caducidad"] = hoy + randi_range(60, 3650)
	c["impostor"] = false
	c["foto"] = {"fem": fem, "piel": c["piel"], "color_pelo": c["color_pelo"], "pelo": c["pelo"],
		"barba": c["barba"], "gafas": c["gafas"] if randf() < 0.75 else not c["gafas"]}
	# ¿incumple algo?
	c["infraccion"] = ""
	if randf() < PROB_INFRACCION and normas.size() > 0:
		var id: String = normas.pick_random()
		c["infraccion"] = id
		_aplicar_infraccion(c, id)
	return c


func _poner_chandal(c: Dictionary) -> void:
	var col: Color = CHANDAL.pick_random()
	var cual := randi() % 3
	if cual != 1 or c["top"] == "vestido":
		c["top"] = "chandal"
		c["col_top"] = col
	if cual != 0 or c["bottom"] == "":
		c["bottom"] = "chandal"
		c["col_bottom"] = col
	if c["zapatos"] == "tacones":
		c["zapatos"] = "zapatillas"


func _aplicar_infraccion(c: Dictionary, id: String) -> void:
	match id:
		"edad":
			if randf() < 0.45:
				c["nacimiento"] = _anios_antes(hoy + randi_range(1, 120), 18)
			else:
				c["nacimiento"] = hoy - randi_range(15 * 365 + 10, 17 * 365 + 300)
		"caducidad":
			c["caducidad"] = hoy - (randi_range(1, 20) if randf() < 0.4 else randi_range(21, 900))
		"foto":
			c["impostor"] = true
			var f: Dictionary = c["foto"]
			var cambios := ["piel", "pelo", "color"]
			if not c["fem"]:
				cambios.append("barba")
			cambios.shuffle()
			for k in cambios.slice(0, 2):
				match k:
					"piel":
						f["piel"] = (int(c["piel"]) + randi_range(2, 3)) % PIELES.size()
					"pelo":
						var opciones: Array = ["largo", "coleta", "melena", "rizado", "corto"] if c["fem"] else ["corto", "rapado", "rizado", "", "largo"]
						opciones.erase(c["pelo"])
						f["pelo"] = opciones.pick_random()
					"color":
						var otros: Array = []
						for i in range(PELOS.size()):
							if GRUPO_PELO[i] != GRUPO_PELO[int(c["color_pelo"])]:
								otros.append(i)
						f["color_pelo"] = otros.pick_random()
					"barba":
						f["barba"] = "barba" if c["barba"] == "" else ""
		"vetados":
			var partes: PackedStringArray = str(vetados.pick_random()).split(" ")
			c["nombre"] = partes[0]
			c["ap1"] = partes[1]
			c["ap2"] = partes[2]
			c["fem"] = NOMBRES_M.has(partes[0])
			var r := _rasgos_aleatorios(c["fem"])
			for k in r:
				c[k] = r[k]
			c["foto"] = {"fem": c["fem"], "piel": c["piel"], "color_pelo": c["color_pelo"], "pelo": c["pelo"],
				"barba": c["barba"], "gafas": c["gafas"]}
			if c["fem"] == false and (c["top"] == "vestido" or c["bottom"] == "falda" or c["zapatos"] == "tacones"):
				c["top"] = "camiseta"
				c["bottom"] = "vaqueros"
				c["col_bottom"] = VAQUEROS.pick_random()
				c["zapatos"] = "zapatillas"
		"cacheo":
			var o: Array = c["objetos"]
			o.append(OBJ_PROHIBIDOS.pick_random())
			o.shuffle()
		"chandal":
			_poner_chandal(c)
		"chanclas":
			c["zapatos"] = "chanclas"
		"gorra":
			c["gorra"] = true


## Lista de [motivo, explicación] que incumple el cliente con las normas activas.
func _infracciones(c: Dictionary) -> Array:
	var r: Array = []
	if normas.has("edad") and _edad(c["nacimiento"]) < 18:
		r.append([Motivo.MENOR, "¡Tenía %d años! Mira bien la fecha de nacimiento." % _edad(c["nacimiento"])])
	if normas.has("caducidad") and int(c["caducidad"]) < hoy:
		r.append([Motivo.CADUCADO, "El documento caducó el %s." % _fecha_texto(c["caducidad"])])
	if normas.has("foto") and c["impostor"]:
		r.append([Motivo.FOTO, "¡Ese documento no era suyo! Compara la cara con la foto."])
	if normas.has("vetados") and vetados.has(_nombre_completo(c)):
		r.append([Motivo.VETADO, "¡%s está en la lista de vetados!" % _nombre_completo(c)])
	if normas.has("chandal") and (c["top"] == "chandal" or c["bottom"] == "chandal"):
		r.append([Motivo.VESTIMENTA, "Iba en chándal. ¿No has visto la norma?"])
	if normas.has("chanclas") and c["zapatos"] == "chanclas":
		r.append([Motivo.VESTIMENTA, "¡Iba en chanclas!"])
	if normas.has("gorra") and c["gorra"]:
		r.append([Motivo.VESTIMENTA, "Llevaba gorra. Sin gorra, he dicho."])
	if normas.has("cacheo"):
		for o in c["objetos"]:
			if OBJ_PROHIBIDOS.has(o):
				r.append([Motivo.OBJETO, "Seguridad le ha pillado dentro con %s. ¡Hay que cachear!" % _articulo(o)])
				break
	return r


func _articulo(o: String) -> String:
	match o:
		"navaja", "botella", "bengala":
			return "una " + str(NOMBRE_OBJ[o])
		_:
			return "un " + str(NOMBRE_OBJ[o])


func _nombre_completo(c: Dictionary) -> String:
	return "%s %s %s" % [c["nombre"], c["ap1"], c["ap2"]]


# ------------------------------------------------------------------ flujo de cada cliente
func _siguiente_cliente() -> void:
	if fase != Fase.JUGANDO:
		return
	if fin_turno:
		_terminar(false)
		return
	cliente = cola.pop_front()
	cola.append(_generar_cliente())
	cacheado = false
	frases_dichas = 0
	_vaciar_bandeja()
	for h in nodo_cliente.get_children():
		h.queue_free()
	var p := _crear_persona(cliente, false)
	_transform_persona(p, COLA[0], COLA_ESCALA[0])
	p.modulate = LUZ_COLA
	nodo_cliente.add_child(p)
	_reconstruir_cola()
	paso = Paso.LLEGANDO
	_actualizar_botones()
	_sfx("pasos", -6.0)
	var destino_pos := Vector2(PERSONA_X, PIES_Y) - Vector2(CENTRO_LIENZO, PIES_LIENZO)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(p, "position", destino_pos, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(p, "scale", Vector2.ONE, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(p, "modulate", LUZ_CLIENTE, 1.4)
	tw.chain().tween_callback(_entregar_documento)


func _entregar_documento() -> void:
	if fase != Fase.JUGANDO:
		return
	var c := cliente
	dni_campos["apellidos"].text = ("%s %s" % [c["ap1"], c["ap2"]]).to_upper()
	dni_campos["nombre"].text = str(c["nombre"]).to_upper()
	dni_campos["nacimiento"].text = _fecha_texto(c["nacimiento"])
	dni_campos["caducidad"].text = _fecha_texto(c["caducidad"])
	dni_campos["sexo"].text = "F" if c["fem"] else "M"
	var n: int = c["num"]
	dni_campos["num"].text = "%08d%s" % [n, LETRAS_DNI[n % 23]]
	dni_campos["firma"].text = "%s %s" % [str(c["nombre"]).substr(0, 1), c["ap1"]]
	for h in dni_foto.get_children():
		h.queue_free()
	var fondo_foto := ColorRect.new()
	fondo_foto.color = Color(0.8, 0.84, 0.87)
	fondo_foto.size = dni_foto.size
	fondo_foto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dni_foto.add_child(fondo_foto)
	var rasgos: Dictionary = c.duplicate()
	var f: Dictionary = c["foto"]
	for k in f:
		rasgos[k] = f[k]
	var retrato := _crear_persona(rasgos, true)
	retrato.position = Vector2(52.0 - CENTRO_LIENZO, -8.0)
	retrato.modulate = Color(0.95, 0.93, 0.92)
	dni_foto.add_child(retrato)
	dni_marca.visible = false
	dni.visible = true
	dni.position = POS_DNI + Vector2(-140.0, 30.0)
	dni.rotation = -0.12
	dni.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(dni, "position", POS_DNI, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(dni, "rotation", randf_range(-0.025, 0.025), 0.35)
	tw.tween_property(dni, "modulate:a", 1.0, 0.15)
	_sfx("tarjeta")
	t_revision = 0.0
	paso = Paso.REVISANDO
	_actualizar_botones()
	if c["infraccion"] == "edad" and randf() < 0.4:
		_decir(FRASES_MENOR.pick_random())
	else:
		_decir(SALUDOS.pick_random())


func _on_cachear() -> void:
	if fase != Fase.JUGANDO or paso != Paso.REVISANDO or cacheado or not normas.has("cacheo"):
		return
	_pulsar_visual(btn_detector)
	paso = Paso.CACHEANDO
	t_cacheo = TIEMPO_CACHEO
	_sfx("cacheo")
	_actualizar_botones()


func _fin_cacheo() -> void:
	cacheado = true
	paso = Paso.REVISANDO
	var objs: Array = cliente["objetos"]
	var hay_prohibido := false
	var celdas := [Vector2(0, 0), Vector2(92, 0), Vector2(0, 64), Vector2(92, 64)]
	for i in range(mini(objs.size(), 4)):
		var o: String = objs[i]
		if OBJ_PROHIBIDOS.has(o):
			hay_prohibido = true
		var tr := TextureRect.new()
		tr.texture = tex["obj_" + o]
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size = Vector2(90.0, 52.0)
		tr.position = celdas[i] + Vector2(0.0, -20.0)
		tr.modulate.a = 0.0
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bandeja_items.add_child(tr)
		var et := _lbl(bandeja_items, str(NOMBRE_OBJ[o]), f_cond, 11, Color(0.8, 0.8, 0.8), celdas[i] + Vector2(0.0, 50.0), 90.0, HORIZONTAL_ALIGNMENT_CENTER)
		et.modulate.a = 0.0
		var tw := create_tween().set_parallel(true)
		tw.tween_property(tr, "position:y", celdas[i].y, 0.25).set_delay(i * 0.12).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tw.tween_property(tr, "modulate:a", 1.0, 0.15).set_delay(i * 0.12)
		tw.tween_property(et, "modulate:a", 1.0, 0.2).set_delay(i * 0.12 + 0.1)
	if hay_prohibido:
		_sfx("pitido", -4.0)
	_actualizar_botones()


func _vaciar_bandeja() -> void:
	for h in bandeja_items.get_children():
		h.queue_free()


func _on_pasa() -> void:
	if fase != Fase.JUGANDO or paso != Paso.REVISANDO:
		return
	_pulsar_visual(btn_sello)
	_sfx("sello")
	_decidir(true, -1)


func _on_no_pasa() -> void:
	if fase != Fase.JUGANDO or paso != Paso.REVISANDO:
		return
	_pulsar_visual(btn_boton)
	_sfx("boton")
	_abrir_menu_motivo()


func _abrir_menu_motivo() -> void:
	paso = Paso.MOTIVO
	_actualizar_botones()
	for h in caja_motivos.get_children():
		caja_motivos.remove_child(h)
		h.queue_free()
	motivos_menu.clear()
	var titulo := _lbl(caja_motivos, "Motivo del rechazo:", f_cond_b, 16, Color(0.15, 0.12, 0.1), Vector2.ZERO)
	titulo.custom_minimum_size = Vector2(250.0, 24.0)
	var vistos: Array = []
	for id in normas:
		var mot: int = NORMAS[id][1]
		if vistos.has(mot):
			continue
		vistos.append(mot)
	vistos.sort()
	for mot in vistos:
		motivos_menu.append(mot)
		var b := _boton_papel("%d.  %s" % [motivos_menu.size(), TEXTO_MOTIVO[mot]])
		var m: int = mot
		b.pressed.connect(func(): _elegir_motivo(m))
		caja_motivos.add_child(b)
	var cancelar := _boton_papel("Cancelar  (Esc)")
	cancelar.add_theme_color_override("font_color", Color(0.4, 0.38, 0.35))
	cancelar.pressed.connect(_cerrar_menu_motivo)
	caja_motivos.add_child(cancelar)
	menu_motivo.reset_size()
	menu_motivo.visible = true
	menu_motivo.modulate.a = 0.0
	create_tween().tween_property(menu_motivo, "modulate:a", 1.0, 0.12)


func _boton_papel(texto: String) -> Button:
	var b := Button.new()
	b.text = texto
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", f_cond)
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_color_override("font_color", UI_TINTA)
	b.add_theme_color_override("font_hover_color", Color(0.75, 0.08, 0.45))
	b.add_theme_color_override("font_pressed_color", Color(0.75, 0.08, 0.45))
	b.add_theme_color_override("font_focus_color", UI_TINTA)
	var n := _caja(Color(0, 0, 0, 0), 8, 4)
	var h := _caja(Color(UI_ROSA, 0.16), 8, 4)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.focus_mode = Control.FOCUS_NONE
	return b


func _cerrar_menu_motivo() -> void:
	menu_motivo.visible = false
	if paso == Paso.MOTIVO:
		paso = Paso.REVISANDO
	_actualizar_botones()


func _elegir_motivo(m: int) -> void:
	if paso != Paso.MOTIVO:
		return
	menu_motivo.visible = false
	_decidir(false, m)


func _decidir(pasa: bool, motivo: int) -> void:
	paso = Paso.SALIENDO
	_actualizar_botones()
	bocadillo.visible = false
	atendidos += 1
	var inf := _infracciones(cliente)
	var bonus := int(round(BONUS_RAPIDEZ * clampf(1.0 - t_revision / TIEMPO_BONUS, 0.0, 1.0)))
	var ganado := 0
	var error := ""
	if pasa:
		if inf.is_empty():
			ganado = PUNTOS_PASA + bonus
		else:
			error = inf[0][1]
	else:
		if inf.is_empty():
			error = "¿Por qué le has echado? Estaba todo en orden. Así perdemos clientes."
		else:
			var exacto := false
			for i in inf:
				if int(i[0]) == motivo:
					exacto = true
			if exacto:
				ganado = PUNTOS_RECHAZO + bonus
			else:
				ganado = PUNTOS_RECHAZO_PARCIAL
				_radio("Bien echado, pero el motivo era otro: %s" % str(TEXTO_MOTIVO[int(inf[0][0])]).to_lower() + ".", false)
	if error == "":
		aciertos += 1
		puntos += ganado
		_sfx("contador", -2.0)
		_puntos_flotantes("+%d" % ganado, Color(0.6, 1.0, 0.65))
	else:
		avisos += 1
		_radio(error, true)
		_puntos_flotantes("AVISO", Color(1.0, 0.45, 0.4))
	if pasa:
		dentro += 1
	_actualizar_hud()

	# marca sobre el documento y devolución
	dni_marca.texture = tex["marca_ok"] if pasa else tex["marca_no"]
	dni_marca.rotation = randf_range(-0.25, 0.1)
	dni_marca.scale = Vector2(1.4, 1.4)
	dni_marca.modulate.a = 0.0
	dni_marca.visible = true
	var tm := create_tween().set_parallel(true)
	tm.tween_property(dni_marca, "scale", Vector2.ONE, 0.1)
	tm.tween_property(dni_marca, "modulate:a", 1.0, 0.05)
	var td := create_tween()
	td.tween_interval(0.75)
	td.tween_property(dni, "position", POS_DNI + Vector2(-160.0, 20.0), 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	td.parallel().tween_property(dni, "modulate:a", 0.0, 0.3)
	td.tween_callback(dni.hide)

	var p: Node2D = nodo_cliente.get_child(0) if nodo_cliente.get_child_count() > 0 else null
	var tw := create_tween()
	tw.tween_interval(0.5)
	if pasa:
		tw.tween_callback(func(): _decir(FRASES_PASA.pick_random()))
		tw.tween_interval(0.5)
		if p:
			tw.tween_callback(func(): _sfx("pasos", -7.0))
			tw.tween_property(p, "position:x", PUERTA_X - CENTRO_LIENZO * 0.92, 1.0).set_trans(Tween.TRANS_SINE)
			tw.parallel().tween_property(p, "scale", Vector2(0.92, 0.92), 1.0)
			tw.parallel().tween_property(p, "position:y", PIES_Y - 6.0 - PIES_LIENZO * 0.92, 1.0)
			tw.tween_callback(_abrir_puerta)
			tw.tween_property(p, "modulate:a", 0.0, 0.45)
	else:
		tw.tween_callback(func(): _decir(FRASES_RECHAZO.pick_random()))
		tw.tween_interval(0.9)
		if p:
			tw.tween_callback(bocadillo.hide)
			tw.tween_callback(func(): _sfx("pasos", -7.0))
			tw.tween_property(p, "position:x", -320.0, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(bocadillo.hide)
	tw.tween_interval(0.4)
	tw.tween_callback(_despues_de_cliente)


func _despues_de_cliente() -> void:
	if fase != Fase.JUGANDO:
		return
	paso = Paso.VACIO
	cliente = {}
	_vaciar_bandeja()
	if avisos >= AVISOS_MAX:
		get_tree().create_timer(1.2).timeout.connect(func(): _terminar(true))
		return
	_siguiente_cliente()


func _abrir_puerta() -> void:
	_sfx("puerta", -3.0)
	var tw := create_tween()
	tw.tween_property(brillo_puerta, "modulate:a", 0.9, 0.12)
	tw.tween_interval(0.9)
	tw.tween_property(brillo_puerta, "modulate:a", 0.0, 0.5)


func _decir(texto: String) -> void:
	lbl_bocadillo.text = texto
	bocadillo.reset_size()
	bocadillo.visible = true
	t_bocadillo = 2.2


func _puntos_flotantes(txt: String, col: Color) -> void:
	var l := _lbl(lbl_puntos.get_parent(), txt, f_cond_b, 22, col, Vector2(150.0, 10.0))
	_sombra_texto(l)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", 40.0, 1.0)
	tw.tween_property(l, "modulate:a", 0.0, 0.6).set_delay(0.4)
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
	lbl_radio_titulo.text = "JEFE  ·  walkie  ·  AVISO %d/%d" % [avisos, AVISOS_MAX] if error else "JEFE  ·  walkie"
	t_msg = clampf(2.5 + texto.length() * 0.05, 3.5, 7.5)
	radio_panel.modulate.a = 0.0
	create_tween().tween_property(radio_panel, "modulate:a", 1.0, 0.15)
	_sfx("error" if error else "radio", -2.0)
	var tl := create_tween()
	for i in range(3):
		tl.tween_property(led_rx, "modulate:a", 1.0, 0.08)
		tl.tween_property(led_rx, "modulate:a", 0.15, 0.12)
	tl.tween_property(led_rx, "modulate:a", 0.0, 0.2)


# ------------------------------------------------------------------ bucle
func _process(delta: float) -> void:
	t_global += delta
	if fin_bloqueo > 0.0:
		fin_bloqueo -= delta
	# mensajes del walkie (también en la pantalla final)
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
	if fase != Fase.JUGANDO:
		return
	# reloj
	if not fin_turno:
		reloj += delta * minutos_turno / duracion_turno
		if reloj >= minutos_turno:
			reloj = minutos_turno
			fin_turno = true
			_radio("Son las %s, cerramos puerta. Termina con este y entra." % _hora_texto(), false)
			if paso == Paso.VACIO:
				_terminar(false)
				return
		_activar_normas(true)
	if paso == Paso.REVISANDO or paso == Paso.MOTIVO:
		t_revision += delta
		if frases_dichas == 0 and t_revision > 16.0:
			frases_dichas = 1
			_decir(FRASES_ESPERA.pick_random())
		elif frases_dichas == 1 and t_revision > 30.0:
			frases_dichas = 2
			_decir(FRASES_ESPERA.pick_random())
	if paso == Paso.CACHEANDO:
		t_revision += delta
		t_cacheo -= delta
		if nodo_cliente.get_child_count() > 0:
			var p: Node2D = nodo_cliente.get_child(0)
			p.rotation = sin(t_global * 30.0) * 0.006
		if t_cacheo <= 0.0:
			if nodo_cliente.get_child_count() > 0:
				(nodo_cliente.get_child(0) as Node2D).rotation = 0.0
			_fin_cacheo()
	_actualizar_reloj()


func _actualizar_reloj() -> void:
	lbl_hora.text = _hora_texto()
	var c := _civil(hoy)
	var ds := posmod(hoy + 4, 7)
	lbl_fecha.text = "%s %d %s %d" % [DIAS_SEMANA[ds], c[2], MESES[int(c[1]) - 1], c[0]]


func _actualizar_hud() -> void:
	lbl_puntos.text = "PUNTOS %d" % puntos
	lbl_dentro.text = "Dentro: %d\nAtendidos: %d" % [dentro, atendidos]
	for i in range(leds.size()):
		var l: Sprite2D = leds[i]
		l.modulate = Color(1.0, 0.15, 0.1, 1.0) if i < avisos else Color(0.25, 0.25, 0.25, 0.35)
	_actualizar_reloj()


# ------------------------------------------------------------------ entrada
func _on_overlay_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_pulsar_continuar()


func _pulsar_continuar() -> void:
	if fase == Fase.TITULO:
		_iniciar()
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
			if paso == Paso.MOTIVO:
				_cerrar_menu_motivo()
			else:
				_salir()
		KEY_R, KEY_ENTER, KEY_SPACE:
			if fase != Fase.JUGANDO:
				_pulsar_continuar()
		KEY_A:
			_on_pasa()
		KEY_X:
			_on_no_pasa()
		KEY_C:
			_on_cachear()
		_:
			if paso == Paso.MOTIVO:
				var n := int(k.keycode) - int(KEY_1)
				if n >= 0 and n < motivos_menu.size():
					_elegir_motivo(motivos_menu[n])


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
