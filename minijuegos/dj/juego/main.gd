extends Node2D
## PINCHA BIEN - minijuego del DJ de la discoteca (Godot 4.x)
##
## Eres el DJ: van cayendo botones (flechas) y hay que pulsarlos justo cuando
## llegan a la linea. Si aciertas suena la melodia y el publico se anima; si
## fallas el tema suena mal, el publico se enfada y se va de la pista.
## Si la pista se queda vacia, pierdes. 8 niveles cada vez mas dificiles.
##
## Para integrarlo en el juego grande: instancia main.tscn, escucha la senal
## `minijuego_terminado` y quitalo del arbol. Con `standalone = false` no
## cierra la aplicacion al salir.

signal minijuego_terminado(pts: int, nivel_alcanzado: int, superado: bool)

@export var standalone: bool = true

## --- Integración con el mapa de la discoteca ---
var salida_esc := false        # true si se ha salido con Esc (el mapa lo cuenta como abandonado)
var nivel_inicial := 1          # el mapa elige el tramo de niveles según la noche
var nivel_final := NIVEL_MAX

enum Fase { TITULO, INTRO, JUGANDO, NIVEL_OK, FIN }

const ANCHO := 1280.0
const ALTO := 720.0
const ESCALA := 4.0                        # tamaño en pantalla respecto a la rejilla original del arte
const DETALLE := 4.0                       # los sprites están dibujados a 4x (estilo común de los minijuegos)
const CENTRO_X := 640.0
const Y_HIT := 610.0                       # linea donde hay que pulsar
const Y_SPAWN := 250.0                     # donde nacen las notas
const SEP_CARRIL := 92.0
const NIVEL_MAX := 8                       # al superar este nivel se gana el minijuego
const BONUS_FINAL := 1000
const PUBLICO_INI := 60.0                  # animo del publico al empezar cada nivel (0-100)
const N_PERSONAS := 12
const VENT_PERFECTO := 0.065               # segundos
const VENT_BIEN := 0.13
const AJUSTE_AUDIO := 0.0                  # si notas el sonido retrasado, sube (p.ej. 0.05)
const BPM_PISTAS := [104.0, 124.0, 140.0]  # tienen que coincidir con tools/gen_audio.py
const BPM_MENU := 124.0
const VOL_MUSICA := -8.0

const GANA_PERFECTO := 2.4
const GANA_BIEN := 1.4
const PIERDE_FALLO := 7.0
const PIERDE_FALSA := 2.5

const COLORES := [Color(1.0, 0.24, 0.65), Color(0.16, 0.86, 1.0), Color(1.0, 0.88, 0.3), Color(0.62, 0.45, 1.0)]
const TECLAS := {
	KEY_LEFT: 0, KEY_A: 0, KEY_DOWN: 1, KEY_S: 1,
	KEY_UP: 2, KEY_W: 2, KEY_RIGHT: 3, KEY_D: 3,
}

# dificultad (1 Facil, 2 Normal, 3 Dificil)
const D_NOMBRES := ["FÁCIL", "NORMAL", "DIFÍCIL"]
const D_VENT := [1.3, 1.0, 0.85]           # tamano de la ventana de acierto
const D_PERD := [0.7, 1.0, 1.3]            # cuanto enfada cada fallo
const D_CAIDA := [1.2, 1.0, 0.88]          # tiempo que tarda una nota en caer
const D_DENS := [0.8, 1.0, 1.12]           # cantidad de notas

# Carriles: 0 izquierda, 1 abajo, 2 arriba, 3 derecha.
# p_tiempo/p_corchea/p_semi = probabilidad de nota en cada tiempo / mitad / cuarto.
const NIVELES := [
	{"nombre": "CALENTANDO MOTORES", "pista": 0, "carriles": [0, 2, 3], "caida": 2.0, "compases": 8,
		"p_tiempo": 0.80, "p_corchea": 0.00, "p_semi": 0.00, "p_doble": 0.00, "descansos": true},
	{"nombre": "PRIMERA COPA", "pista": 0, "carriles": [0, 2, 3], "caida": 1.9, "compases": 8,
		"p_tiempo": 0.90, "p_corchea": 0.25, "p_semi": 0.00, "p_doble": 0.00, "descansos": true},
	{"nombre": "SE LLENA LA PISTA", "pista": 1, "carriles": [0, 1, 2, 3], "caida": 1.8, "compases": 10,
		"p_tiempo": 0.90, "p_corchea": 0.35, "p_semi": 0.00, "p_doble": 0.05, "descansos": true},
	{"nombre": "HORA PUNTA", "pista": 1, "carriles": [0, 1, 2, 3], "caida": 1.7, "compases": 10,
		"p_tiempo": 1.00, "p_corchea": 0.50, "p_semi": 0.00, "p_doble": 0.10, "descansos": true},
	{"nombre": "NOCHE LOCA", "pista": 1, "carriles": [0, 1, 2, 3], "caida": 1.55, "compases": 12,
		"p_tiempo": 1.00, "p_corchea": 0.60, "p_semi": 0.00, "p_doble": 0.15, "descansos": false},
	{"nombre": "MADRUGADA", "pista": 2, "carriles": [0, 1, 2, 3], "caida": 1.5, "compases": 12,
		"p_tiempo": 1.00, "p_corchea": 0.65, "p_semi": 0.15, "p_doble": 0.20, "descansos": false},
	{"nombre": "AFTER HORAS", "pista": 2, "carriles": [0, 1, 2, 3], "caida": 1.35, "compases": 14,
		"p_tiempo": 1.00, "p_corchea": 0.75, "p_semi": 0.25, "p_doble": 0.25, "descansos": false},
	{"nombre": "DJ LEYENDA", "pista": 2, "carriles": [0, 1, 2, 3], "caida": 1.2, "compases": 16,
		"p_tiempo": 1.00, "p_corchea": 0.85, "p_semi": 0.35, "p_doble": 0.30, "descansos": false},
]


## Un boton que cae.
class Nota:
	var lane: int = 0
	var t: float = 0.0
	var sp: Sprite2D = null
	var resuelta: bool = false


## Un miembro del publico. estado: 0 en pista, 1 saliendo, 2 fuera, 3 entrando.
class Persona:
	var sp: Sprite2D = null
	var variante: int = 0
	var estado: int = 0
	var x0: float = 0.0
	var y0: float = 0.0
	var esc: float = 4.0
	var fase: float = 0.0
	var tw: Tween = null


var fase: int = Fase.TITULO
var dif: int = 1
var nivel: int = 1
var puntos: int = 0
var mejor: int = 0
var combo: int = 0
var mejor_combo: int = 0
var n_perfectos: int = 0
var n_buenos: int = 0
var n_fallos: int = 0
var publico: float = PUBLICO_INI
var lead_on: bool = true
var superado: bool = false

var bpm: float = 124.0
var spb: float = 0.4838
var caida: float = 1.8
var vent_perfecto: float = VENT_PERFECTO
var vent_bien: float = VENT_BIEN
var reloj: float = 0.0
var t_fin: float = 10.0
var idx_spawn: int = 0
var intro_t: float = 0.0
var cambio_t: float = 0.0
var carriles: Array = [0, 1, 2, 3]
var carril_x: Array = [-1000.0, -1000.0, -1000.0, -1000.0]
var pad_flash: Array = [0.0, 0.0, 0.0, 0.0]
var notas: Array = []
var activas: Array = []
var personas: Array = []
var haces: Array = []
var pads: Array = []
var tex: Dictionary = {}
var sonidos: Dictionary = {}
var pistas_base: Array = []
var pistas_lead: Array = []

var sacudida: float = 0.0
var t_global: float = 0.0
var fin_bloqueo: float = 0.0
var pos_base: Vector2 = Vector2.ZERO

var luz: ColorRect
var fx: Node2D
var carretera: Node2D
var capa_notas: Node2D
var dj: Sprite2D
var booth: Sprite2D
var musica_base: AudioStreamPlayer
var musica_lead: AudioStreamPlayer
var capa_hud: CanvasLayer
var lbl_puntos: Label
var lbl_nivel: Label
var lbl_dif: Label
var lbl_combo: Label
var lbl_melodia: Label
var lbl_publico: Label
var barra_pub_fondo: ColorRect
var barra_pub: ColorRect
var barra_prog: ColorRect
var overlay: Control
var velo: ColorRect
var ov_titulo: Label
var ov_texto: Label
var texto_fin: String = ""


# ------------------------------------------------------------------ arranque
func _ready() -> void:
	randomize()
	pos_base = position
	_cargar_recursos()
	_crear_escena()
	_crear_hud()
	_crear_audio()
	_colocar_carriles()
	_reset_publico()
	_mostrar_titulo()


func _cargar_recursos() -> void:
	var nombres: Array = ["bg", "booth", "spark", "dj_0", "dj_1"]
	for i in range(4):
		nombres.append("note_%d" % i)
		nombres.append("pad_%d" % i)
		for fr in ["a", "b", "angry"]:
			nombres.append("person_%d_%s" % [i, fr])
	for n in nombres:
		tex[n] = load("res://minijuegos/dj/juego/assets/%s.png" % n) as Texture2D
	var sfx: Array = ["perfect", "miss", "thud", "boo", "cheer", "pop", "start", "level_ok", "over", "win",
		"pluck_0", "pluck_1", "pluck_2", "pluck_3"]
	for n in sfx:
		sonidos[n] = load("res://minijuegos/dj/juego/assets/audio/%s.wav" % n)
	for i in range(BPM_PISTAS.size()):
		pistas_base.append(_bucle(load("res://minijuegos/dj/juego/assets/audio/pista_%d_base.wav" % i)))
		pistas_lead.append(_bucle(load("res://minijuegos/dj/juego/assets/audio/pista_%d_lead.wav" % i)))


func _bucle(res: Resource) -> AudioStream:
	if res is AudioStreamWAV:
		var w := res as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = floori(w.data.size() / 2.0)
	return res as AudioStream


func _crear_escena() -> void:
	var fondo := Sprite2D.new()
	fondo.texture = tex["bg"]
	fondo.centered = false
	fondo.scale = Vector2(ESCALA, ESCALA) / DETALLE
	add_child(fondo)

	var mat_add := CanvasItemMaterial.new()
	mat_add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	# haces de luz desde la bola de discoteca
	var cols: Array = [Color(1.0, 0.24, 0.65, 0.10), Color(0.16, 0.86, 1.0, 0.10),
		Color(0.62, 0.45, 1.0, 0.10), Color(1.0, 0.88, 0.3, 0.08)]
	for i in range(4):
		var b := Polygon2D.new()
		b.polygon = PackedVector2Array([Vector2(0.0, 0.0), Vector2(-70.0, 640.0), Vector2(70.0, 640.0)])
		b.color = cols[i]
		b.position = Vector2(CENTRO_X, 76.0)
		b.material = mat_add
		add_child(b)
		haces.append(b)

	# publico (de atras hacia delante para que se tapen bien)
	var huecos: Array = []
	var xs_atras: Array = [110.0, 215.0, 320.0]
	var xs_frente: Array = [150.0, 255.0, 360.0]
	for x in xs_atras:
		huecos.append({"x": x, "y": 520.0, "esc": 3.0})
		huecos.append({"x": ANCHO - x, "y": 520.0, "esc": 3.0})
	for x in xs_frente:
		huecos.append({"x": x, "y": 660.0, "esc": 4.0})
		huecos.append({"x": ANCHO - x, "y": 660.0, "esc": 4.0})
	var todas: Array = []
	for h in huecos:
		var p := Persona.new()
		p.variante = randi() % 4
		p.x0 = float(h["x"]) + randf_range(-14.0, 14.0)
		p.y0 = float(h["y"]) + randf_range(-12.0, 12.0)
		p.esc = float(h["esc"])
		p.fase = randf() * 6.0
		p.sp = Sprite2D.new()
		p.sp.centered = false
		p.sp.scale = Vector2(p.esc, p.esc) / DETALLE
		add_child(p.sp)
		_poner_textura(p.sp, tex["person_%d_a" % p.variante])
		p.sp.position = Vector2(p.x0, p.y0)
		todas.append(p)
	personas = todas.duplicate()
	personas.shuffle()    # orden aleatorio: asi se van y vuelven en cualquier sitio

	# DJ y cabina
	dj = Sprite2D.new()
	dj.centered = false
	dj.scale = Vector2(ESCALA, ESCALA) / DETALLE
	add_child(dj)
	_poner_textura(dj, tex["dj_0"])
	dj.position = Vector2(CENTRO_X, 226.0)
	booth = Sprite2D.new()
	booth.centered = false
	booth.scale = Vector2(ESCALA, ESCALA) / DETALLE
	add_child(booth)
	_poner_textura(booth, tex["booth"])
	booth.position = Vector2(CENTRO_X, 250.0)

	# carretera de notas (se dibuja por codigo)
	carretera = Node2D.new()
	add_child(carretera)
	carretera.draw.connect(_dibujar_carretera)

	# pads (objetivos) en la linea de pulsacion
	for i in range(4):
		var sp := Sprite2D.new()
		sp.texture = tex["pad_%d" % i]
		sp.scale = Vector2(ESCALA, ESCALA) / DETALLE
		sp.modulate = COLORES[i]
		sp.position = Vector2(CENTRO_X, Y_HIT)
		add_child(sp)
		pads.append(sp)

	capa_notas = Node2D.new()
	add_child(capa_notas)

	# luz de ambiente que late (aditiva)
	luz = ColorRect.new()
	luz.size = Vector2(ANCHO, ALTO)
	luz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	luz.material = mat_add
	luz.color = Color(1, 0, 1, 0.0)
	add_child(luz)

	fx = Node2D.new()
	add_child(fx)


func _poner_textura(sp: Sprite2D, t: Texture2D) -> void:
	sp.texture = t
	# el origen del sprite queda en el centro de su base
	sp.offset = Vector2(-t.get_width() / 2.0, -float(t.get_height()))


func _crear_hud() -> void:
	capa_hud = CanvasLayer.new()
	capa_hud.layer = 10
	add_child(capa_hud)

	var barra := ColorRect.new()
	barra.color = UI_PANEL
	barra.size = Vector2(ANCHO, 58.0)
	barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_hud.add_child(barra)

	# progreso de la cancion (fina, bajo la barra)
	barra_prog = ColorRect.new()
	barra_prog.color = Color(0.4, 0.95, 1.0, 0.9)
	barra_prog.position = Vector2(0.0, 55.0)
	barra_prog.size = Vector2(0.0, 3.0)
	barra_prog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_hud.add_child(barra_prog)

	lbl_puntos = _etiqueta("PUNTOS 00000", 34, Color(1.0, 0.45, 0.8), Vector2(24.0, 6.0), 420.0, HORIZONTAL_ALIGNMENT_LEFT)
	lbl_nivel = _etiqueta("", 30, Color(0.5, 1.0, 1.0), Vector2(ANCHO / 2.0 - 330.0, 8.0), 660.0, HORIZONTAL_ALIGNMENT_CENTER)
	lbl_dif = _etiqueta("NORMAL", 28, Color(1.0, 0.92, 0.3), Vector2(ANCHO - 324.0, 9.0), 300.0, HORIZONTAL_ALIGNMENT_RIGHT)
	lbl_combo = _etiqueta("", 28, Color(1.0, 0.92, 0.3), Vector2(24.0, 62.0), 420.0, HORIZONTAL_ALIGNMENT_LEFT)
	lbl_melodia = _etiqueta("", 22, Color(0.5, 1.0, 0.6), Vector2(24.0, 100.0), 420.0, HORIZONTAL_ALIGNMENT_LEFT)
	lbl_publico = _etiqueta("PÚBLICO", 24, Color(1.0, 0.7, 0.9), Vector2(ANCHO - 520.0, 66.0), 180.0, HORIZONTAL_ALIGNMENT_RIGHT)
	for l in [lbl_puntos, lbl_nivel, lbl_dif, lbl_combo, lbl_melodia, lbl_publico]:
		capa_hud.add_child(l)

	barra_pub_fondo = ColorRect.new()
	barra_pub_fondo.color = Color(0.0, 0.0, 0.0, 0.6)
	barra_pub_fondo.position = Vector2(ANCHO - 330.0, 68.0)
	barra_pub_fondo.size = Vector2(308.0, 24.0)
	barra_pub_fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_hud.add_child(barra_pub_fondo)
	barra_pub = ColorRect.new()
	barra_pub.position = Vector2(ANCHO - 326.0, 72.0)
	barra_pub.size = Vector2(300.0, 16.0)
	barra_pub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_hud.add_child(barra_pub)

	# pantalla de titulo / fin
	overlay = Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_hud.add_child(overlay)
	velo = ColorRect.new()
	velo.color = Color(0.04, 0.0, 0.1, 0.74)
	velo.size = Vector2(ANCHO, ALTO)
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(velo)
	ov_titulo = _etiqueta("", 56, UI_ROSA, Vector2(140.0, 96.0), 1000.0, HORIZONTAL_ALIGNMENT_CENTER)
	ov_titulo.add_theme_font_override("font", FUENTE_TITULO)
	ov_titulo.add_theme_color_override("font_outline_color", Color(0.15, 0.0, 0.2))
	ov_titulo.add_theme_constant_override("outline_size", 12)
	ov_texto = _etiqueta("", 30, Color(0.9, 0.97, 1.0), Vector2(140.0, 230.0), 1000.0, HORIZONTAL_ALIGNMENT_CENTER)
	overlay.add_child(ov_titulo)
	overlay.add_child(ov_texto)


# Estilo común de los minijuegos (el de la barra): Outfit para textos, Boldonse para títulos.
const FUENTE_UI := preload("res://minijuegos/dj/juego/assets/fonts/Outfit-Bold.ttf")
const FUENTE_TITULO := preload("res://minijuegos/dj/juego/assets/fonts/Boldonse-Regular.ttf")
const UI_ROSA := Color(1.0, 0.32, 0.75)
const UI_PANEL := Color(0.07, 0.03, 0.11, 0.9)


func _etiqueta(texto: String, tam: int, color: Color, pos: Vector2, ancho: float, alin: int) -> Label:
	var l := Label.new()
	l.text = texto
	l.position = pos
	l.size = Vector2(ancho, tam * 1.6)
	l.horizontal_alignment = alin as HorizontalAlignment
	l.add_theme_font_override("font", FUENTE_UI)
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.0, 0.2))
	l.add_theme_constant_override("outline_size", 10)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _crear_audio() -> void:
	musica_base = AudioStreamPlayer.new()
	musica_base.volume_db = VOL_MUSICA
	add_child(musica_base)
	musica_lead = AudioStreamPlayer.new()
	musica_lead.volume_db = -80.0
	add_child(musica_lead)


func _sonar_pista(idx: int, con_lead: bool, vol: float = VOL_MUSICA) -> void:
	musica_base.stream = pistas_base[idx]
	musica_lead.stream = pistas_lead[idx]
	musica_base.volume_db = vol
	musica_lead.volume_db = vol if con_lead else -80.0
	# las dos capas arrancan a la vez y tienen la misma duracion: no se desincronizan
	musica_base.play()
	musica_lead.play()


func _parar_musica() -> void:
	musica_base.stop()
	musica_lead.stop()


# ------------------------------------------------------------------ pantallas
func _dif_texto() -> String:
	var partes: Array = []
	for i in range(3):
		if i == dif:
			partes.append("[ %d  %s ]" % [i + 1, D_NOMBRES[i]])
		else:
			partes.append("%d  %s" % [i + 1, D_NOMBRES[i]])
	return "     ".join(partes)


func _mostrar_titulo() -> void:
	fase = Fase.TITULO
	velo.color.a = 0.74
	ov_titulo.text = "PINCHA BIEN"
	ov_texto.text = "El público se enfada si pinchas mal...\n\n" \
		+ "Cuando cada botón llegue a la línea, púlsalo:\n" \
		+ "FLECHAS o WASD, o clic en el carril.\n" \
		+ "Aciertas: suena la melodía y la pista se llena.\n" \
		+ "Fallas: suena fatal y la gente se va.\n\n" \
		+ ("Dificultad:  " + _dif_texto() + "\n\n" if standalone else "Esta vez: temas %d a %d.\n\n" % [clampi(nivel_inicial, 1, NIVEL_MAX), mini(nivel_final, NIVEL_MAX)]) \
		+ "CLIC o ESPACIO para empezar"
	overlay.visible = true
	carriles = [0, 1, 2, 3]
	_colocar_carriles()
	publico = PUBLICO_INI
	_reset_publico()
	_sonar_pista(1, false, -12.0)
	_actualizar_hud()


func _iniciar_juego() -> void:
	puntos = 0
	nivel = clampi(nivel_inicial, 1, NIVEL_MAX)
	combo = 0
	mejor_combo = 0
	n_perfectos = 0
	n_buenos = 0
	n_fallos = 0
	superado = false
	_mostrar_intro()


func _mostrar_intro() -> void:
	fase = Fase.INTRO
	intro_t = 2.0
	var cfg: Dictionary = NIVELES[nivel - 1]
	carriles = (cfg["carriles"] as Array).duplicate()
	_colocar_carriles()
	publico = PUBLICO_INI
	combo = 0
	_reset_publico()
	_limpiar_notas()
	_parar_musica()
	velo.color.a = 0.5
	ov_titulo.text = "NIVEL %d" % nivel
	ov_texto.text = "%s\n\n¡A PINCHAR!" % cfg["nombre"]
	overlay.visible = true
	_actualizar_hud()


func _empezar_nivel() -> void:
	fase = Fase.JUGANDO
	overlay.visible = false
	_generar_nivel()
	_colocar_carriles()
	_limpiar_notas()
	reloj = 0.0
	idx_spawn = 0
	publico = PUBLICO_INI
	combo = 0
	lead_on = true
	cambio_t = 0.0
	_reset_publico()
	var cfg: Dictionary = NIVELES[nivel - 1]
	_sonar_pista(int(cfg["pista"]), true)
	_sfx("start", -4.0)
	_actualizar_hud()


func _nivel_superado() -> void:
	if fase != Fase.JUGANDO:
		return
	fase = Fase.NIVEL_OK
	fin_bloqueo = 0.8
	_limpiar_notas()
	_parar_musica()
	var bonus: int = 200 * nivel + int(publico) * 5
	puntos += bonus
	mejor = maxi(mejor, puntos)
	_actualizar_hud()
	if nivel >= mini(nivel_final, NIVEL_MAX):
		_victoria()
		return
	_sfx("level_ok")
	_sfx("cheer", -3.0)
	velo.color.a = 0.6
	ov_titulo.text = "¡NIVEL %d SUPERADO!" % nivel
	ov_texto.text = "Puntos: %d\nPúblico: %d%%   -   Bonus: +%d\n\n" % [puntos, int(publico), bonus] \
		+ "CLIC o ESPACIO para el siguiente tema"
	overlay.visible = true


func _victoria() -> void:
	fase = Fase.FIN
	superado = true
	fin_bloqueo = 0.8
	puntos += BONUS_FINAL
	mejor = maxi(mejor, puntos)
	_actualizar_hud()
	_sfx("win")
	_sfx("cheer", -3.0)
	velo.color.a = 0.7
	ov_titulo.text = "¡DJ LEYENDA!" if nivel >= NIVEL_MAX else "¡SESIÓN SUPERADA!"
	ov_texto.text = "¡La discoteca entera te aplaude!\n\n" \
		+ "Puntos: %d  (bonus final +%d)\nMejor marca: %d\n" % [puntos, BONUS_FINAL, mejor] \
		+ "Perfectos: %d   Bien: %d   Fallos: %d   Mejor racha: %d\n\n" % [n_perfectos, n_buenos, n_fallos, mejor_combo] \
		+ "Dificultad:  %DIF%\n" \
		+ "CLIC o R para repetir  -  ESC para salir"
	texto_fin = ov_texto.text
	ov_texto.text = _texto_integrado(texto_fin.replace("%DIF%", _dif_texto()))
	overlay.visible = true
	minijuego_terminado.emit(puntos, nivel, true)


func _terminar() -> void:
	if fase != Fase.JUGANDO:
		return
	fase = Fase.FIN
	fin_bloqueo = 0.8
	superado = false
	mejor = maxi(mejor, puntos)
	_limpiar_notas()
	_parar_musica()
	_sfx("over")
	_actualizar_hud()
	velo.color.a = 0.74
	ov_titulo.text = "¡PISTA VACÍA!"
	ov_texto.text = "El público se ha ido a otra discoteca...\n\n" \
		+ "Nivel alcanzado: %d de %d\n" % [nivel, NIVEL_MAX] \
		+ "Puntos: %d   -   Mejor marca: %d\n" % [puntos, mejor] \
		+ "Perfectos: %d   Bien: %d   Fallos: %d   Mejor racha: %d\n\n" % [n_perfectos, n_buenos, n_fallos, mejor_combo] \
		+ "Dificultad:  %DIF%\n" \
		+ "CLIC o R para repetir  -  ESC para salir"
	texto_fin = ov_texto.text
	ov_texto.text = _texto_integrado(texto_fin.replace("%DIF%", _dif_texto()))
	overlay.visible = true
	minijuego_terminado.emit(puntos, nivel, false)


func _salir() -> void:
	salida_esc = fase != Fase.FIN
	if standalone:
		get_tree().quit()
	else:
		minijuego_terminado.emit(puntos, nivel, superado)


# ------------------------------------------------------------------ generacion del nivel
func _generar_nivel() -> void:
	var cfg: Dictionary = NIVELES[nivel - 1]
	bpm = BPM_PISTAS[int(cfg["pista"])]
	spb = 60.0 / bpm
	caida = float(cfg["caida"]) * float(D_CAIDA[dif])
	vent_perfecto = VENT_PERFECTO * float(D_VENT[dif])
	vent_bien = VENT_BIEN * float(D_VENT[dif])
	carriles = (cfg["carriles"] as Array).duplicate()
	notas.clear()

	var dens: float = D_DENS[dif]
	# la primera nota cae justo al empezar un compas (con margen para verla bajar)
	var primero: int = int(ceil((caida + 0.5) / spb / 4.0)) * 4
	var total: int = int(cfg["compases"]) * 4
	var ultimo_carril: int = -1
	var ultimo_t: float = -10.0
	for i in range(total):
		var compas: int = floori(i / 4.0)
		var en_compas: int = i % 4
		# descansos para respirar en los niveles faciles
		if bool(cfg["descansos"]) and compas % 4 == 3 and en_compas >= 2:
			continue
		var cands: Array = [
			[0.0, float(cfg["p_tiempo"])], [0.5, float(cfg["p_corchea"])],
			[0.25, float(cfg["p_semi"])], [0.75, float(cfg["p_semi"])],
		]
		for c in cands:
			var off: float = c[0]
			var p: float = minf(1.0, float(c[1]) * dens)
			if p <= 0.0 or randf() >= p:
				continue
			var t: float = (float(primero + i) + off) * spb
			var l: int = _elegir_carril(ultimo_carril, t - ultimo_t)
			_anadir_nota(l, t)
			if off == 0.0 and carriles.size() >= 3 and randf() < float(cfg["p_doble"]) * dens:
				var otros: Array = carriles.duplicate()
				otros.erase(l)
				_anadir_nota(int(otros.pick_random()), t)
			ultimo_carril = l
			ultimo_t = t
	notas.sort_custom(func(a, b): return a.t < b.t)
	var ultima: float = 0.0
	if notas.size() > 0:
		ultima = notas[notas.size() - 1].t
	t_fin = ultima + 1.4


func _anadir_nota(lane: int, t: float) -> void:
	var n := Nota.new()
	n.lane = lane
	n.t = t
	notas.append(n)


func _elegir_carril(prev: int, hueco: float) -> int:
	var opciones: Array = carriles.duplicate()
	# en pasajes rapidos no repetimos carril para que sea tocable
	if prev >= 0 and hueco < 0.45 and opciones.size() > 1:
		opciones.erase(prev)
	return int(opciones.pick_random())


func _colocar_carriles() -> void:
	for i in range(4):
		carril_x[i] = -1000.0
	var n: int = carriles.size()
	for j in range(n):
		carril_x[int(carriles[j])] = CENTRO_X + (float(j) - (n - 1) / 2.0) * SEP_CARRIL
	for i in range(4):
		var p: Sprite2D = pads[i]
		p.visible = float(carril_x[i]) > 0.0
		p.position = Vector2(float(carril_x[i]), Y_HIT)


func _limpiar_notas() -> void:
	for n in activas:
		if n.sp != null:
			n.sp.queue_free()
			n.sp = null
	activas.clear()


# ------------------------------------------------------------------ bucle
func _process(delta: float) -> void:
	t_global += delta
	fin_bloqueo = maxf(0.0, fin_bloqueo - delta)
	for i in range(4):
		pad_flash[i] = maxf(0.0, float(pad_flash[i]) - delta)
	if fase == Fase.INTRO:
		intro_t -= delta
		if intro_t <= 0.0:
			_empezar_nivel()
	elif fase == Fase.JUGANDO:
		_actualizar_partida(delta)
	_animar_decoracion()
	_actualizar_pads()
	_actualizar_publico(delta)
	carretera.queue_redraw()
	if sacudida > 0.0:
		sacudida = maxf(0.0, sacudida - delta * 30.0)
		position = pos_base + Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * sacudida
	else:
		position = pos_base


func _beat() -> float:
	if fase == Fase.JUGANDO:
		return reloj / spb
	return t_global * BPM_MENU / 60.0


func _actualizar_partida(delta: float) -> void:
	reloj += delta
	var tj: float = reloj - AJUSTE_AUDIO

	# nacen las notas que ya tocan
	while idx_spawn < notas.size() and float(notas[idx_spawn].t) - caida <= reloj:
		var n: Nota = notas[idx_spawn]
		var sp := Sprite2D.new()
		sp.texture = tex["note_%d" % n.lane]
		sp.scale = Vector2(ESCALA, ESCALA) / DETALLE
		sp.position = Vector2(float(carril_x[n.lane]), Y_SPAWN)
		var c0: Color = COLORES[n.lane]
		c0.a = 0.0
		sp.modulate = c0
		capa_notas.add_child(sp)
		n.sp = sp
		activas.append(n)
		idx_spawn += 1

	# notas que se han pasado de largo = fallo
	for n in activas:
		if not n.resuelta and tj - n.t > vent_bien + 0.02:
			_fallar(n)

	# mover las notas
	var i: int = activas.size() - 1
	while i >= 0:
		var n: Nota = activas[i]
		if n.sp == null:
			activas.remove_at(i)
		else:
			var y: float = Y_HIT - (n.t - reloj) / caida * (Y_HIT - Y_SPAWN)
			n.sp.position.y = y
			if not n.resuelta:
				var c: Color = COLORES[n.lane]
				c.a = clampf((reloj - (n.t - caida)) / 0.2, 0.0, 1.0)
				n.sp.modulate = c
			if y > ALTO + 60.0:
				n.sp.queue_free()
				n.sp = null
				activas.remove_at(i)
		i -= 1

	# la melodia suena solo mientras vas bien
	var obj_lead: float = VOL_MUSICA if lead_on else -80.0
	musica_lead.volume_db = move_toward(musica_lead.volume_db, obj_lead, delta * 220.0)
	var obj_base: float = VOL_MUSICA if lead_on else VOL_MUSICA - 5.0
	musica_base.volume_db = move_toward(musica_base.volume_db, obj_base, delta * 30.0)

	barra_prog.size.x = ANCHO * clampf(reloj / t_fin, 0.0, 1.0)
	_actualizar_barra_publico()

	if publico <= 0.0:
		publico = 0.0
		_terminar()
		return
	if reloj >= t_fin:
		_nivel_superado()


# ------------------------------------------------------------------ pulsaciones
func _pulsar(id: int) -> void:
	if fase != Fase.JUGANDO or float(carril_x[id]) < 0.0:
		return
	pad_flash[id] = 0.14
	var tj: float = reloj - AJUSTE_AUDIO
	var mejor_n: Nota = null
	var mejor_d: float = 99.0
	for n in activas:
		if n.lane == id and not n.resuelta:
			var d: float = absf(n.t - tj)
			if d < mejor_d:
				mejor_d = d
				mejor_n = n
	if mejor_n != null and mejor_d <= vent_bien:
		_acertar(mejor_n, mejor_d <= vent_perfecto)
	elif mejor_n == null or mejor_d > 0.4:
		_pulsacion_falsa(id)


func _acertar(n: Nota, perfecto: bool) -> void:
	n.resuelta = true
	var pos := Vector2(float(carril_x[n.lane]), Y_HIT)
	if n.sp != null:
		n.sp.queue_free()
		n.sp = null
	combo += 1
	mejor_combo = maxi(mejor_combo, combo)
	var mult: int = 1 + mini(floori(combo / 10.0), 3)
	if perfecto:
		n_perfectos += 1
		puntos += 100 * mult
		publico = minf(100.0, publico + GANA_PERFECTO)
		_texto_flotante("¡PERFECTO!", pos + Vector2(0.0, -70.0), Color(1.0, 0.92, 0.3), 36)
		_sfx("perfect", -9.0)
	else:
		n_buenos += 1
		puntos += 60 * mult
		publico = minf(100.0, publico + GANA_BIEN)
		_texto_flotante("BIEN", pos + Vector2(0.0, -70.0), Color(0.5, 1.0, 1.0), 30)
	_sfx("pluck_%d" % n.lane, -5.0)
	_chispa(pos)
	if combo >= 3 and not lead_on:
		lead_on = true
	if combo == 10 or combo == 25 or combo == 50 or combo == 100:
		_texto_flotante("¡RACHA %d!" % combo, Vector2(CENTRO_X, 430.0), Color(1.0, 0.45, 0.8), 54)
		_sfx("cheer", -10.0)
	_actualizar_hud()


func _fallar(n: Nota) -> void:
	n.resuelta = true
	if n.sp != null:
		n.sp.modulate = Color(0.4, 0.32, 0.5, 0.65)
	n_fallos += 1
	combo = 0
	lead_on = false
	publico = maxf(0.0, publico - PIERDE_FALLO * float(D_PERD[dif]))
	sacudida = 5.0
	_sfx("miss", -3.0)
	_texto_flotante("¡FALLO!", Vector2(float(carril_x[n.lane]), Y_HIT - 70.0), Color(1.0, 0.3, 0.4), 34)
	_actualizar_hud()


func _pulsacion_falsa(id: int) -> void:
	combo = 0
	lead_on = false
	publico = maxf(0.0, publico - PIERDE_FALSA * float(D_PERD[dif]))
	_sfx("thud", -3.0)
	_actualizar_hud()


# ------------------------------------------------------------------ entrada
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_clic(mb.position)
	elif event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return
		if k.keycode == KEY_ESCAPE:
			_salir()
		elif fase == Fase.JUGANDO:
			if TECLAS.has(k.keycode):
				_pulsar(int(TECLAS[k.keycode]))
		else:
			if standalone and (fase == Fase.TITULO or fase == Fase.FIN) and (k.keycode == KEY_1 or k.keycode == KEY_2 or k.keycode == KEY_3):
				dif = int(k.keycode) - int(KEY_1)
				_actualizar_hud()
				if fase == Fase.TITULO:
					_mostrar_titulo()
				else:
					ov_texto.text = texto_fin.replace("%DIF%", _dif_texto())
			elif k.keycode == KEY_SPACE or k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER:
				_confirmar()
			elif k.keycode == KEY_R and fase == Fase.FIN:
				_confirmar()


func _clic(pos: Vector2) -> void:
	if fase == Fase.JUGANDO:
		for id in carriles:
			if absf(pos.x - float(carril_x[id])) <= SEP_CARRIL * 0.5 and pos.y >= Y_SPAWN:
				_pulsar(int(id))
				return
	else:
		_confirmar()


func _confirmar() -> void:
	match fase:
		Fase.TITULO:
			_iniciar_juego()
		Fase.NIVEL_OK:
			if fin_bloqueo <= 0.0:
				nivel += 1
				_mostrar_intro()
		Fase.FIN:
			if fin_bloqueo <= 0.0 and standalone:
				_iniciar_juego()


# ------------------------------------------------------------------ publico
func _reset_publico() -> void:
	var objetivo: int = ceili(publico / 100.0 * N_PERSONAS)
	for i in range(personas.size()):
		var p: Persona = personas[i]
		if p.tw != null and p.tw.is_valid():
			p.tw.kill()
		p.sp.modulate = Color.WHITE
		p.sp.position = Vector2(p.x0, p.y0)
		if i < objetivo:
			p.estado = 0
			p.sp.visible = true
		else:
			p.estado = 2
			p.sp.visible = false


func _actualizar_publico(delta: float) -> void:
	var beat: float = _beat()
	var energia: float = 1.0
	if combo >= 10:
		energia += 1.0
	if combo >= 25:
		energia += 0.6

	# entran y salen de uno en uno segun el animo del publico
	cambio_t -= delta
	if fase == Fase.JUGANDO and cambio_t <= 0.0:
		var objetivo: int = ceili(publico / 100.0 * N_PERSONAS)
		var dentro: int = 0
		for p in personas:
			if p.estado == 0 or p.estado == 3:
				dentro += 1
		if dentro > objetivo:
			for j in range(personas.size() - 1, -1, -1):
				var q: Persona = personas[j]
				if q.estado == 0 or q.estado == 3:
					_persona_sale(q)
					break
			cambio_t = 0.55
		elif dentro < objetivo:
			for j in range(personas.size()):
				var q: Persona = personas[j]
				if q.estado == 2:
					_persona_vuelve(q)
					break
			cambio_t = 0.4

	for i in range(personas.size()):
		var p: Persona = personas[i]
		if p.estado == 2:
			continue
		var enfadada: bool = false
		if fase == Fase.JUGANDO:
			enfadada = publico < (45.0 if i % 2 == 0 else 30.0)
		var nombre: String
		if enfadada or p.estado == 1:
			nombre = "person_%d_angry" % p.variante
		else:
			nombre = "person_%d_%s" % [p.variante, "a" if (floori(beat * 2.0) + i) % 2 == 0 else "b"]
		var t: Texture2D = tex[nombre]
		if p.sp.texture != t:
			_poner_textura(p.sp, t)
		var dy: float = 0.0
		if enfadada or p.estado == 1:
			p.sp.rotation = sin(t_global * 16.0 + p.fase) * 0.05
			if p.estado == 1:
				dy = -absf(sin(t_global * 11.0 + p.fase)) * 6.0
		else:
			p.sp.rotation = 0.0
			dy = -absf(sin(beat * PI + p.fase)) * 5.0 * energia
		if p.estado == 0:
			p.sp.position = Vector2(p.x0, p.y0 + dy)
			p.sp.modulate = Color(1.0, 0.78, 0.78) if enfadada else Color.WHITE
		else:
			p.sp.position.y = p.y0 + dy


func _persona_sale(p: Persona) -> void:
	p.estado = 1
	var destino: float = -90.0 if p.x0 < CENTRO_X else ANCHO + 90.0
	p.tw = _fresco(p.tw)
	p.tw.set_parallel(true)
	p.tw.tween_property(p.sp, "position:x", destino, 1.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	p.tw.tween_property(p.sp, "modulate:a", 0.0, 0.5).set_delay(1.0)
	p.tw.chain().tween_callback(func():
		p.estado = 2
		p.sp.visible = false)
	_sfx("boo", -7.0)


func _persona_vuelve(p: Persona) -> void:
	p.estado = 3
	p.sp.visible = true
	p.sp.modulate = Color(1.0, 1.0, 1.0, 0.0)
	p.sp.position.x = -90.0 if p.x0 < CENTRO_X else ANCHO + 90.0
	p.tw = _fresco(p.tw)
	p.tw.set_parallel(true)
	p.tw.tween_property(p.sp, "position:x", p.x0, 1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	p.tw.tween_property(p.sp, "modulate:a", 1.0, 0.3)
	p.tw.chain().tween_callback(func(): p.estado = 0)
	_sfx("pop", -6.0)


func _fresco(viejo: Tween) -> Tween:
	if viejo != null and viejo.is_valid():
		viejo.kill()
	return create_tween()


# ------------------------------------------------------------------ dibujo y efectos
func _dibujar_carretera() -> void:
	var n: int = carriles.size()
	var w: float = n * SEP_CARRIL + 40.0
	var x0: float = CENTRO_X - w / 2.0
	var y0: float = Y_SPAWN - 12.0
	carretera.draw_rect(Rect2(x0, y0, w, ALTO - y0 + 4.0), Color(0.05, 0.0, 0.12, 0.64))
	# carriles tintados (se iluminan al pulsar)
	for id in carriles:
		var cx: float = carril_x[id]
		var col: Color = COLORES[id]
		var flash: float = float(pad_flash[id]) / 0.14
		col.a = 0.07 + 0.22 * flash
		carretera.draw_rect(Rect2(cx - SEP_CARRIL / 2.0 + 4.0, Y_SPAWN, SEP_CARRIL - 8.0, ALTO - Y_SPAWN), col)
	# lineas de tiempo (tiempos y compases)
	if fase == Fase.JUGANDO:
		var k0: int = int(ceil((reloj - 0.15) / spb))
		var k1: int = int(floor((reloj + caida) / spb))
		for k in range(k0, k1 + 1):
			var y: float = Y_HIT - (float(k) * spb - reloj) / caida * (Y_HIT - Y_SPAWN)
			var fuerte: bool = k % 4 == 0
			var a: float = 0.30 if fuerte else 0.11
			carretera.draw_line(Vector2(x0 + 4.0, y), Vector2(x0 + w - 4.0, y), Color(1.0, 1.0, 1.0, a), 3.0 if fuerte else 1.0)
	# linea de pulsacion
	carretera.draw_line(Vector2(x0 + 4.0, Y_HIT), Vector2(x0 + w - 4.0, Y_HIT), Color(1.0, 1.0, 1.0, 0.18), 2.0)
	# bordes de neon
	carretera.draw_line(Vector2(x0, y0), Vector2(x0, ALTO), Color(1.0, 0.24, 0.65, 0.35), 8.0)
	carretera.draw_line(Vector2(x0, y0), Vector2(x0, ALTO), Color(1.0, 0.6, 0.85, 1.0), 3.0)
	carretera.draw_line(Vector2(x0 + w, y0), Vector2(x0 + w, ALTO), Color(0.16, 0.86, 1.0, 0.35), 8.0)
	carretera.draw_line(Vector2(x0 + w, y0), Vector2(x0 + w, ALTO), Color(0.6, 0.95, 1.0, 1.0), 3.0)


func _actualizar_pads() -> void:
	var beat: float = _beat()
	var pulso: float = pow(1.0 - fmod(beat, 1.0), 2.0)
	for i in range(4):
		var p: Sprite2D = pads[i]
		if not p.visible:
			continue
		var k: float = float(pad_flash[i]) / 0.14
		var s: float = ESCALA / DETALLE * (1.0 + 0.18 * k + 0.04 * pulso)
		p.scale = Vector2(s, s)
		var c: Color = COLORES[i]
		p.modulate = Color(c.r * (1.0 + k), c.g * (1.0 + k), c.b * (1.0 + k), 1.0)


func _animar_decoracion() -> void:
	var beat: float = _beat()
	var pulso: float = pow(1.0 - fmod(beat, 1.0), 2.0)
	luz.color = Color.from_hsv(fmod(t_global * 0.05, 1.0), 0.8, 1.0, 0.02 + 0.06 * pulso)
	for i in range(haces.size()):
		var h: Polygon2D = haces[i]
		var base: float = (float(i) - 1.5) * 0.42
		h.rotation = base + sin(t_global * 0.9 + float(i) * 1.7) * 0.28
		h.modulate.a = 0.55 + 0.45 * pulso
	var fr: int = floori(beat) % 2
	var t: Texture2D = tex["dj_%d" % fr]
	if dj.texture != t:
		_poner_textura(dj, t)
	dj.position.y = 226.0 - pulso * 5.0


func _chispa(pos: Vector2) -> void:
	var sp := Sprite2D.new()
	sp.texture = tex["spark"]
	sp.position = pos
	sp.scale = Vector2(2.0, 2.0) / DETALLE
	fx.add_child(sp)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(sp, "scale", Vector2(7.0, 7.0) / DETALLE, 0.3)
	tw.tween_property(sp, "rotation", 1.5, 0.3)
	tw.tween_property(sp, "modulate:a", 0.0, 0.3)
	tw.chain().tween_callback(sp.queue_free)


func _texto_flotante(txt: String, pos: Vector2, color: Color, tam: int) -> void:
	var l := _etiqueta(txt, tam, color, pos - Vector2(150.0, 30.0), 300.0, HORIZONTAL_ALIGNMENT_CENTER)
	fx.add_child(l)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - 70.0, 0.8)
	tw.tween_property(l, "modulate:a", 0.0, 0.45).set_delay(0.35)
	tw.chain().tween_callback(l.queue_free)


func _actualizar_barra_publico() -> void:
	var r: float = clampf(publico / 100.0, 0.0, 1.0)
	barra_pub.size.x = 300.0 * r
	barra_pub.color = Color.from_hsv(0.33 * r, 0.85, 1.0)


func _actualizar_hud() -> void:
	lbl_puntos.text = "PUNTOS %05d" % puntos
	lbl_dif.text = D_NOMBRES[dif]
	lbl_dif.visible = standalone
	if fase == Fase.TITULO:
		lbl_nivel.text = ""
	else:
		var cfg: Dictionary = NIVELES[nivel - 1]
		lbl_nivel.text = "NIVEL %d/%d - %s" % [nivel, NIVEL_MAX, cfg["nombre"]]
	if combo >= 2:
		lbl_combo.text = "RACHA %d  (x%d)" % [combo, 1 + mini(floori(combo / 10.0), 3)]
	else:
		lbl_combo.text = ""
	if fase == Fase.JUGANDO:
		if lead_on:
			lbl_melodia.text = "MELODÍA: SUENA BIEN"
			lbl_melodia.add_theme_color_override("font_color", Color(0.5, 1.0, 0.6))
		else:
			lbl_melodia.text = "MELODÍA APAGADA - ¡ACIERTA 3 SEGUIDAS!"
			lbl_melodia.add_theme_color_override("font_color", Color(1.0, 0.4, 0.5))
	else:
		lbl_melodia.text = ""
	_actualizar_barra_publico()


# ------------------------------------------------------------------ sonido
func _sfx(nombre: String, vol: float = 0.0) -> void:
	if not sonidos.has(nombre) or sonidos[nombre] == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = sonidos[nombre]
	p.volume_db = vol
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
