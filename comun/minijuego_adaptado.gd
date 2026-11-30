extends Control
## ADAPTADOR para meter en el mapa los minijuegos que se hicieron como proyecto aparte
## (Control de Acceso, Acceso VIP, Tiro Taser, Pincha Bien, Desatasca el WC y Pota Express).
##
## Esos minijuegos están pensados para una ventana de 1280x720 y cada uno avisa de que ha
## acabado con su propia señal (minijuego_terminado / minigame_finished). Este nodo:
##   - los mete en un SubViewport de 1280x720 escalado a la pantalla del juego (1920x1080),
##   - les pasa la noche (dificultad) y elige el tramo de niveles que toca,
##   - traduce su señal a la del mapa:  terminado({"superada", "abandonada", "puntos"}),
##   - y al acabar deja ver su pantalla de resultados con un botón «Volver a la discoteca».
##   - Esc a media partida PAUSA (como en el mapa y en Copas): «Continuar» o «Abandonar».
##   - En cuanto el minijuego acaba, deja de recibir clics y teclas (así no se reinicia solo).
##
## Cada minijuego tiene su escena «puerta» en res://minijuegos/<id>/<id>.tscn, que es solo
## este script con 'id_minijuego' y 'escena' rellenos. El juego original está en
## res://minijuegos/<id>/juego/.

signal terminado(resultado: Dictionary)

@export var id_minijuego := ""
@export_file("*.tscn") var escena := ""     # la escena original del minijuego
@export var dificultad: int = 1              # la pone el mapa: la noche (1, 2 o 3)
var repeticion := 1                          # la pone el mapa: cuántas veces ha salido esta noche
var hora_inicio := 0                         # la pone el mapa (no la usan estos minijuegos)

const TAM := Vector2(1280, 720)              # resolución para la que se hicieron
const PANTALLA := Vector2(1920, 1080)        # resolución del juego de la discoteca

# ---------- Lo fácil de tocar ----------
# Qué niveles se juegan en cada alerta según la noche: [primero, último].
# (Los minijuegos completos son largos: 8 temas de DJ, 10 váteres, 5 borrachos.
#  Así cada alerta es un trozo y la noche 3 es la más difícil.)
const TRAMOS := {
	"dj":   {1: [1, 2], 2: [3, 5], 3: [6, 8]},
	"wc":   {1: [1, 3], 2: [4, 6], 3: [7, 10]},
	"pota": {1: [1, 1], 2: [2, 3], 3: [4, 5]},
}
# Segundos que dura el Acceso VIP en cada noche (la dificultad sube sola dentro del turno)
const DURACION_VIP := {1: 60.0, 2: 75.0, 3: 90.0}
# Táser: [segundos que dura, desde qué punto de su curva de dificultad empieza (0-1)]
const TASER := {1: [45.0, 0.0], 2: [50.0, 0.3], 3: [60.0, 0.5]}
# Acceso (abre a las 21:00 y cierra a las 23:00, cuando empieza el VIP):
#   segundos reales que dura y [minuto del turno (0-120), norma] que el jefe va activando.
const ACCESO := {
	1: {"segundos": 120.0, "normas": [[0, "edad"], [0, "caducidad"], [0, "foto"], [45, "vetados"]]},
	2: {"segundos": 150.0, "normas": [[0, "edad"], [0, "caducidad"], [0, "foto"], [0, "vetados"], [35, "cacheo"], [80, "chandal"]]},
	3: {"segundos": 180.0, "normas": [[0, "edad"], [0, "caducidad"], [0, "foto"], [0, "vetados"], [15, "cacheo"], [45, "chandal"], [75, "chanclas"], [100, "gorra"]]},
}
const ACCESO_APERTURA := 21 * 60
const ACCESO_MINUTOS := 120.0
# Si un minijuego sale varias veces en la misma noche, cada vez es un poco más difícil:
#   DJ y Baño: a partir de esta vez se juegan en su modo «difícil» (antes, «normal»).
#   En la noche 3 no: sus tramos ya son los más duros y en «difícil» el Baño pide más de 8 clics por segundo.
const REPETICION_DIFICIL := 3
#   Táser: cada vez que se repite empieza un poco más arriba en su curva de dificultad.
const TASER_SUBIDA_REPETICION := 0.1
# Minijuegos en pixel art: se ven con filtro «nearest» para que no salgan borrosos
const PIXEL_ART := ["taser"]
# Color de fondo de cada minijuego (el que tenían en su project.godot)
const FONDOS := {
	"acceso": Color(0.02, 0.02, 0.03),
	"acceso_vip": Color(0.04, 0.02, 0.06),
	"taser": Color(0.04, 0.02, 0.09),
	"dj": Color(0.04, 0.02, 0.09),
	"wc": Color(0.03, 0.02, 0.06),
	"pota": Color(0.02, 0.02, 0.03),
}
const ESPERA_RESULTADOS := 1.2   # segundos que se ve la pantalla de resultados del minijuego antes del botón

var juego: Node
var contenedor: SubViewportContainer
var vista_juego: SubViewport
var acabado := false
var resultado: Dictionary = {}
var panel_final: Control
var panel_pausa: Control
var raton_antes_pausa := Input.MOUSE_MODE_VISIBLE

# variables y constantes kick minijuegos
const KICK_ZOOM := 0.008
const KICK_DESTELLO := 0.08
var destello: ColorRect
var escala := 1.0

## El contenedor del juego: decide qué clics y teclas le llegan al minijuego.
class Contenedor extends SubViewportContainer:
	var adaptador
	func _propagate_input_event(ev: InputEvent) -> bool:
		return adaptador.dejar_pasar(ev)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Estilo.tema()
	var fondo := ColorRect.new()
	fondo.color = Color(0.02, 0.0, 0.04)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fondo)
	escala = minf(PANTALLA.x / TAM.x, PANTALLA.y / TAM.y)
	var fondo_juego := ColorRect.new()
	fondo_juego.color = FONDOS.get(id_minijuego, Color(0.03, 0.02, 0.06))
	fondo_juego.size = TAM * escala
	fondo_juego.position = (PANTALLA - TAM * escala) / 2.0
	fondo_juego.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fondo_juego)
	contenedor = Contenedor.new()
	contenedor.adaptador = self
	contenedor.stretch = false
	contenedor.size = TAM
	contenedor.scale = Vector2(escala, escala)
	contenedor.position = (PANTALLA - TAM * escala) / 2.0
	add_child(contenedor)
	
	# destellos
	destello = ColorRect.new()
	destello.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	destello.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var suma := CanvasItemMaterial.new()
	suma.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	destello.material = suma
	add_child(destello)
	
	vista_juego = SubViewport.new()
	vista_juego.size = Vector2i(TAM)
	vista_juego.transparent_bg = true
	vista_juego.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if id_minijuego in PIXEL_ART:
		vista_juego.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	contenedor.add_child(vista_juego)
	juego = (load(escena) as PackedScene).instantiate()
	configurar()
	vista_juego.add_child(juego)
	conectar()
	# que el ratón y el teclado vayan directos al minijuego
	contenedor.grab_focus.call_deferred()
	
	# para que se pueda escuchar con F6
	if get_parent() == get_tree().root:
		Musica.poner("id_minijuego")

func noche() -> int:
	return clampi(dificultad, 1, 3)


func _process(_delta: float) -> void:
	var g: float = Musica.golpe if not acabado and panel_pausa == null else 0.0
	var f := 1.0 + KICK_ZOOM * g
	contenedor.scale = Vector2(escala, escala) * f
	contenedor.position = (PANTALLA - TAM * escala * f) / 2.0
	var c := Estilo.ROSA if Musica.golpes % 2 == 0 else Estilo.CIAN
	destello.color = Color(c, KICK_DESTELLO * g)

func configurar() -> void:
	if "standalone" in juego:
		juego.standalone = false
	if TRAMOS.has(id_minijuego):
		var tramo: Array = TRAMOS[id_minijuego][noche()]
		juego.nivel_inicial = tramo[0]
		juego.nivel_final = tramo[1]
	if id_minijuego in ["dj", "wc"]:
		juego.dif = 2 if repeticion >= REPETICION_DIFICIL and noche() < 3 else 1
	if id_minijuego == "taser":
		juego.duracion = TASER[noche()][0]
		juego.dificultad_inicial = minf(TASER[noche()][1] + TASER_SUBIDA_REPETICION * (repeticion - 1), 0.8)
	if id_minijuego == "acceso":
		juego.duracion_turno = ACCESO[noche()].segundos
		juego.minutos_turno = ACCESO_MINUTOS
		juego.hora_apertura = ACCESO_APERTURA
		juego.calendario = ACCESO[noche()].normas
	if id_minijuego == "acceso_vip":
		juego.duration = DURACION_VIP[noche()]
		juego.free_on_finish = false

func conectar() -> void:
	if juego.has_signal("minigame_finished"):           # Acceso VIP
		juego.minigame_finished.connect(func(puntos: int, ok: bool):
			acabar({"superada": ok, "abandonada": false, "puntos": puntos}, false))
	elif id_minijuego in ["dj", "wc"]:                   # (puntos, nivel_alcanzado, superado)
		juego.minijuego_terminado.connect(func(puntos: int, nivel: int, ok: bool):
			acabar({"superada": ok, "abandonada": juego.salida_esc, "puntos": puntos, "nivel": nivel}))
	elif id_minijuego == "pota":                         # (puntos, vidas_restantes)
		juego.minijuego_terminado.connect(func(puntos: int, vidas: int):
			var ok: bool = vidas > 0 and juego.niveles_superados >= mini(juego.nivel_final, juego.NIVELES.size())
			acabar({"superada": ok, "abandonada": juego.salida_esc, "puntos": puntos, "vidas": vidas}))
	else:                                                # Acceso y Táser: (puntos, vidas_restantes)
		juego.minijuego_terminado.connect(func(puntos: int, vidas: int):
			acabar({"superada": vidas > 0, "abandonada": juego.salida_esc, "puntos": puntos, "vidas": vidas}))

# El minijuego ha acabado: se apunta el resultado (solo la primera vez) y se vuelve al mapa
func acabar(r: Dictionary, con_boton: bool = true) -> void:
	if acabado:
		return
	acabado = true
	resultado = r
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE   # el Táser esconde el ratón para enseñar su mirilla
	if r.get("abandonada", false) or not con_boton:
		# Esc o el minijuego ya ha enseñado su pantalla final: directos al mapa
		contenedor.process_mode = Node.PROCESS_MODE_DISABLED
		terminado.emit.call_deferred(resultado)
		return
	await get_tree().create_timer(ESPERA_RESULTADOS).timeout
	if not is_inside_tree():
		return
	contenedor.process_mode = Node.PROCESS_MODE_DISABLED   # el minijuego se queda quieto en sus resultados
	mostrar_panel_final()

func mostrar_panel_final() -> void:
	panel_final = Control.new()
	panel_final.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel_final)
	var velo := ColorRect.new()
	velo.color = Color(0.02, 0.0, 0.05, 0.35)
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel_final.add_child(velo)
	var ok: bool = resultado.get("superada", false)
	var color: Color = Estilo.VERDE if ok else Estilo.ROJO
	var barra := PanelContainer.new()
	barra.add_theme_stylebox_override("panel", Estilo.caja(Color(0.05, 0.02, 0.08, 0.96), color, 18, 3, 22))
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 36)
	barra.add_child(fila)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -2)
	col.add_child(Estilo.titulo("¡SUPERADO!" if ok else "FALLADO", 40, color))
	col.add_child(Estilo.etiqueta("Puntos: %d" % int(resultado.get("puntos", 0)), 24, true))
	fila.add_child(col)
	var b := Button.new()
	b.text = "Volver a la discoteca"
	b.custom_minimum_size = Vector2(380, 70)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 26)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(volver)
	fila.add_child(b)
	panel_final.add_child(barra)
	barra.reset_size()
	barra.position = Vector2((PANTALLA.x - barra.size.x) / 2.0, PANTALLA.y - barra.size.y - 40)
	var ayuda := Estilo.etiqueta("ENTER / ESPACIO / Esc", 16, false, Color(1, 1, 1, 0.6))
	ayuda.position = barra.position + Vector2(barra.size.x - 210, barra.size.y + 6)
	panel_final.add_child(ayuda)
	# entrada desde abajo
	var destino := barra.position
	barra.position.y = PANTALLA.y + 20
	barra.modulate.a = 0.0
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(barra, "position", destino, 0.45)
	tw.tween_property(barra, "modulate:a", 1.0, 0.25)

func volver() -> void:
	if panel_final == null or not is_instance_valid(panel_final) or panel_final.has_meta("pulsado"):
		return
	panel_final.set_meta("pulsado", true)
	terminado.emit(resultado)

# ====================== ENTRADA Y PAUSA ======================

# Lo que le llega al minijuego: nada cuando ya ha acabado o está en pausa; Esc abre nuestra pausa,
# salvo cuando el minijuego lo usa para cerrar algo suyo (menú de motivos de Acceso, post-it del Baño).
func dejar_pasar(ev: InputEvent) -> bool:
	if acabado or panel_pausa != null:
		return false
	if ev is InputEventKey and ev.keycode == KEY_ESCAPE:
		return esc_es_del_juego()
	return true

func esc_es_del_juego() -> bool:
	if id_minijuego == "acceso" and juego.paso == juego.Paso.MOTIVO:
		return true
	if id_minijuego == "wc" and juego.fase == juego.Fase.EASTER:
		return true
	return false

func _unhandled_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey and ev.pressed and not ev.echo):
		return
	if panel_final != null:
		if ev.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE]:
			get_viewport().set_input_as_handled()
			volver()
	elif acabado:
		return
	elif panel_pausa != null:
		if ev.keycode in [KEY_ESCAPE, KEY_P]:
			get_viewport().set_input_as_handled()
			reanudar()
	elif ev.keycode == KEY_ESCAPE and not esc_es_del_juego():
		get_viewport().set_input_as_handled()
		pausar()

func pausar() -> void:
	contenedor.process_mode = Node.PROCESS_MODE_DISABLED   # el minijuego (y su música) se queda quieto
	raton_antes_pausa = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE            # el Táser esconde el ratón
	panel_pausa = Control.new()
	panel_pausa.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel_pausa)
	var velo := ColorRect.new()
	velo.color = Color(0.02, 0.0, 0.05, 0.7)
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel_pausa.add_child(velo)
	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel_pausa.add_child(centro)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Estilo.caja(Estilo.FONDO, Estilo.ROSA, 24, 3, 36))
	centro.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	panel.add_child(col)
	var t := Estilo.titulo("PAUSA", 56)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(t)
	for b in [["Continuar", reanudar], ["Abandonar y volver a la discoteca", abandonar]]:
		var boton := Button.new()
		boton.text = b[0]
		boton.custom_minimum_size = Vector2(460, 58)
		boton.focus_mode = Control.FOCUS_NONE
		boton.add_theme_font_size_override("font_size", 24)
		boton.pressed.connect(b[1])
		col.add_child(boton)
	var ayuda := Estilo.etiqueta("Abandonar cuenta como «abandonado»  ·  Esc: continuar", 18, false, Color(1, 1, 1, 0.6))
	ayuda.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(ayuda)

func reanudar() -> void:
	if panel_pausa == null:
		return
	panel_pausa.queue_free()
	panel_pausa = null
	Input.mouse_mode = raton_antes_pausa
	contenedor.process_mode = Node.PROCESS_MODE_INHERIT

func abandonar() -> void:
	if panel_pausa != null:
		panel_pausa.queue_free()
		panel_pausa = null
	var puntos = juego.get("puntos")
	if puntos == null:
		puntos = juego.get("score")
	acabar({"superada": false, "abandonada": true, "puntos": int(puntos) if puntos != null else 0})
