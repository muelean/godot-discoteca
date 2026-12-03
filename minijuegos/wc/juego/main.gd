extends Node2D
## DESATASCA EL WC - minijuego del baño de la discoteca (Godot 4.2+)
##
## El váter está atascado: clica sin parar con la ventosa. Cuanto más rápido
## clicas, más rápido se desatasca. Si te paras, el váter revienta y te salpica.
## Si te cubres de mierda o se acaba el tiempo, pierdes.
##
## Para integrarlo en el juego grande: instancia main.tscn, escucha la señal
## `minijuego_terminado` y quítalo del árbol. Con `standalone = false` no
## cierra la aplicación al salir.

signal minijuego_terminado(pts: int, nivel_alcanzado: int, superado: bool)
signal easter_egg_encontrado

@export var standalone: bool = true

## --- Integración con el mapa de la discoteca ---
var salida_esc := false        # true si se ha salido con Esc (el mapa lo cuenta como abandonado)
var nivel_inicial := 1          # el mapa elige el tramo de niveles según la noche
var nivel_final := NIVEL_MAX

enum Fase { TITULO, JUGANDO, NIVEL_OK, FIN, EASTER }

const ANCHO := 1280.0
const ALTO := 720.0
const AGUA := Vector2(640.0, 516.0)       # centro del agua (coincide con el arte)
const POSTIT_POS := Vector2(190.0, 330.0)  # easter egg en la pared
const PLUNGER_X := 640.0
const PLUNGER_ARRIBA := 380.0
const PLUNGER_ABAJO := 530.0
const PLUNGER_ESCALA := 0.72
const PLUNGER_FUERA := -260.0
const GRAVEDAD := 1500.0
const SUCIEDAD_MAX := 100.0
const NIVEL_MAX := 10                     # al desatascar este nivel se supera el minijuego
const BONUS_FINAL := 500
const BPM := 124.0

const D_NOMBRES := ["FÁCIL", "NORMAL", "DIFÍCIL"]
const D_DECAY := [0.75, 1.0, 1.3]         # cuánto empuja el atasco hacia atrás
const D_GAP := [1.3, 1.0, 0.8]            # cuánto aguanta el váter si no clicas
const D_TIEMPO := [1.25, 1.0, 0.85]       # tiempo disponible por nivel
const D_SUCIO := [0.8, 1.0, 1.3]          # cuánto ensucia cada salpicadura


## Una mancha en la pantalla.
class Splat:
	var sp: Sprite2D
	var peso: float = 10.0
	var edad: float = 0.0
	var vel: float = 8.0


## Una gota que salta del váter.
class Gota:
	var sp: Sprite2D
	var vel: Vector2 = Vector2.ZERO
	var vida: float = 1.0


var fase: int = Fase.TITULO
var dif: int = 1
var nivel: int = 1
var puntos: int = 0
var mejor: int = 0
var motivo: String = ""
var victoria: bool = false
var superado: bool = false

var progreso: float = 0.0
var progreso_vis: float = 0.0
var suciedad: float = 0.0
var tiempo_restante: float = 30.0
var hueco: float = 1.0
var clics: Array = []
var cps: int = 0

var presion_activa: bool = false
var presion_t: float = 8.0
var presion_dur: float = 0.0
var presion_clics: int = 0
var presion_meta: int = 7
var presion_burbuja_t: float = 0.0

var nivel_ok_t: float = 0.0
var limpiando: bool = false
var blob_vida: float = 1.0
var blob_pulso: float = 0.0
var sacudida: float = 0.0
var t_global: float = 0.0
var fin_bloqueo: float = 0.0
var ultimo_tick: int = -1
var fase_previa: int = Fase.TITULO
var egg_visto: bool = false
var hover_postit: bool = false
var pos_base: Vector2 = Vector2.ZERO

var splats: Array = []
var gotas: Array = []
var tex: Dictionary = {}
var sonidos: Dictionary = {}

var fondo: Sprite2D
var agua_limpia: Sprite2D
var blob: Sprite2D
var swirl: Sprite2D
var plunger: Sprite2D
var postit: Sprite2D
var fx: Node2D
var splat_layer: Node2D
var luz: ColorRect
var tw_plunger: Tween
var ambiente: AudioStreamPlayer

var capa_hud: CanvasLayer
var flash_rect: ColorRect
var lbl_nivel: Label
var lbl_puntos: Label
var lbl_tiempo: Label
var lbl_cps: Label
var lbl_presion: Label
var lbl_centro: Label
var barra_prog: ColorRect
var barra_aguante: ColorRect
var barra_sucio: ColorRect
var barra_presion: ColorRect
var barra_presion_marco: ColorRect
var ultimo_marco: ColorRect
var egg: Control
var egg_boton: Button
var overlay: Control
var ov_titulo: Label
var ov_texto: Label


# ------------------------------------------------------------------ arranque
func _ready() -> void:
	randomize()
	pos_base = position
	_cargar_recursos()
	_crear_escena()
	_crear_hud()
	_crear_audio()
	_mostrar_titulo()


func _cargar_recursos() -> void:
	var nombres: Array = ["bg", "water_clean", "blob", "plunger", "bubble", "postit"]
	for i in range(8):
		nombres.append("swirl_%d" % i)
	for i in range(6):
		nombres.append("splat_%d" % i)
	for i in range(3):
		nombres.append("drop_%d" % i)
	for n in nombres:
		tex[n] = load("res://minijuegos/wc/juego/assets/%s.png" % n) as Texture2D
	for n in ["plunge", "burp", "splat", "gurgle", "flush", "win", "fail", "start", "ding", "tick"]:
		sonidos[n] = load("res://minijuegos/wc/juego/assets/audio/%s.wav" % n)


func _spr(nombre: String, pos: Vector2, centrado: bool) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.texture = tex[nombre]
	sp.centered = centrado
	sp.position = pos
	add_child(sp)
	return sp


func _crear_escena() -> void:
	fondo = _spr("bg", Vector2.ZERO, false)
	postit = _spr("postit", POSTIT_POS, true)
	postit.rotation = 0.07
	agua_limpia = _spr("water_clean", AGUA, true)
	agua_limpia.modulate.a = 0.0
	blob = _spr("blob", AGUA + Vector2(0.0, -3.0), true)
	swirl = _spr("swirl_0", AGUA, true)
	swirl.visible = false

	plunger = _spr("plunger", Vector2(PLUNGER_X, PLUNGER_ARRIBA), false)
	var pt: Texture2D = tex["plunger"]
	plunger.offset = Vector2(-pt.get_width() / 2.0, -float(pt.get_height()))
	plunger.scale = Vector2(PLUNGER_ESCALA, PLUNGER_ESCALA)

	fx = Node2D.new()
	add_child(fx)

	# luz de discoteca que late (aditiva)
	var mat_add := CanvasItemMaterial.new()
	mat_add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	luz = ColorRect.new()
	luz.size = Vector2(ANCHO, ALTO)
	luz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	luz.material = mat_add
	luz.color = Color(1.0, 0.0, 1.0, 0.0)
	add_child(luz)

	splat_layer = Node2D.new()
	add_child(splat_layer)


func _crear_hud() -> void:
	capa_hud = CanvasLayer.new()
	capa_hud.layer = 10
	add_child(capa_hud)

	flash_rect = ColorRect.new()
	flash_rect.size = Vector2(ANCHO, ALTO)
	flash_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_hud.add_child(flash_rect)

	var panel := ColorRect.new()
	panel.color = UI_PANEL
	panel.size = Vector2(ANCHO, 96.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_hud.add_child(panel)
	var filo := ColorRect.new()
	filo.color = Color(UI_ROSA, 0.75)
	filo.position = Vector2(0.0, 96.0)
	filo.size = Vector2(ANCHO, 3.0)
	filo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_hud.add_child(filo)

	lbl_nivel = _etiqueta("", 30, Color(1.0, 0.45, 0.8), Vector2(22.0, 6.0), 380.0, HORIZONTAL_ALIGNMENT_LEFT)
	lbl_puntos = _etiqueta("", 26, Color(0.5, 0.95, 1.0), Vector2(22.0, 50.0), 380.0, HORIZONTAL_ALIGNMENT_LEFT)
	capa_hud.add_child(lbl_nivel)
	capa_hud.add_child(lbl_puntos)

	capa_hud.add_child(_etiqueta("DESATASCO", 16, Color(0.9, 0.95, 1.0), Vector2(380.0, 0.0), 520.0, HORIZONTAL_ALIGNMENT_CENTER))
	barra_prog = _barra(Vector2(380.0, 24.0), Vector2(520.0, 26.0), Color(1.0, 0.3, 0.3))
	capa_hud.add_child(_etiqueta("AGUANTE DEL WC", 14, Color(0.8, 0.85, 0.9), Vector2(380.0, 50.0), 520.0, HORIZONTAL_ALIGNMENT_CENTER))
	barra_aguante = _barra(Vector2(380.0, 74.0), Vector2(520.0, 8.0), Color(0.3, 1.0, 0.4))

	lbl_tiempo = _etiqueta("30", 46, Color(0.5, 1.0, 1.0), Vector2(1060.0, 0.0), 196.0, HORIZONTAL_ALIGNMENT_RIGHT)
	capa_hud.add_child(lbl_tiempo)
	capa_hud.add_child(_etiqueta("SUCIEDAD", 16, Color(0.95, 0.8, 0.6), Vector2(960.0, 62.0), 100.0, HORIZONTAL_ALIGNMENT_LEFT))
	barra_sucio = _barra(Vector2(1072.0, 66.0), Vector2(184.0, 14.0), Color(0.45, 0.28, 0.1))

	lbl_cps = _etiqueta("", 30, Color(1.0, 0.95, 0.4), Vector2(390.0, 664.0), 500.0, HORIZONTAL_ALIGNMENT_CENTER)
	capa_hud.add_child(lbl_cps)

	lbl_presion = _titulo(_etiqueta("", 40, Color(1.0, 0.25, 0.3), Vector2(140.0, 118.0), 1000.0, HORIZONTAL_ALIGNMENT_CENTER), 40)
	lbl_presion.visible = false
	capa_hud.add_child(lbl_presion)
	barra_presion = _barra(Vector2(440.0, 215.0), Vector2(400.0, 18.0), Color(1.0, 0.3, 0.2))
	barra_presion_marco = ultimo_marco
	barra_presion.visible = false
	barra_presion_marco.visible = false

	lbl_centro = _titulo(_etiqueta("", 46, Color(0.6, 1.0, 0.7), Vector2(140.0, 230.0), 1000.0, HORIZONTAL_ALIGNMENT_CENTER), 46)
	lbl_centro.visible = false
	capa_hud.add_child(lbl_centro)

	# pantalla de título / fin
	overlay = Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	marco.position = Vector2(90.0, 80.0)
	marco.size = Vector2(1100.0, 560.0)
	marco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(marco)
	ov_titulo = _titulo(_etiqueta("", 46, Color(1.0, 0.4, 0.75), Vector2(40.0, 104.0), 1200.0, HORIZONTAL_ALIGNMENT_CENTER), 46)
	ov_texto = _etiqueta("", 30, Color(0.92, 0.97, 1.0), Vector2(40.0, 230.0), 1200.0, HORIZONTAL_ALIGNMENT_CENTER)
	overlay.add_child(ov_titulo)
	overlay.add_child(ov_texto)

	# easter egg: el post-it ampliado + botón para volver
	egg = Control.new()
	egg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	egg.visible = false
	capa_hud.add_child(egg)
	var egg_velo := ColorRect.new()
	egg_velo.color = Color(0.0, 0.0, 0.0, 0.86)
	egg_velo.size = Vector2(ANCHO, ALTO)
	egg_velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	egg.add_child(egg_velo)
	egg.add_child(_titulo(_etiqueta("¡EASTER EGG CONSEGUIDO!", 42, Color(1.0, 0.9, 0.3), Vector2(40.0, 20.0), 1200.0, HORIZONTAL_ALIGNMENT_CENTER), 42))
	var egg_img := Sprite2D.new()
	egg_img.texture = tex["postit"]
	egg_img.position = Vector2(640.0, 318.0)
	egg_img.scale = Vector2(2.2, 2.2)
	egg_img.rotation = 0.07
	egg.add_child(egg_img)
	egg.add_child(_etiqueta("El artista anónimo del baño asegura que es «proporcional».\nHas descubierto el secreto del váter. ¡No se lo cuentes a nadie!", 26, Color(0.92, 0.97, 1.0), Vector2(40.0, 512.0), 1200.0, HORIZONTAL_ALIGNMENT_CENTER))
	egg_boton = Button.new()
	egg_boton.text = "VOLVER AL JUEGO"
	egg_boton.add_theme_font_override("font", FUENTE_UI)
	egg_boton.add_theme_font_size_override("font_size", 30)
	var b_normal := _caja_ui(Color(0.16, 0.06, 0.22, 0.95), Color(UI_ROSA, 0.85), 12, 2, 10)
	var b_encima := _caja_ui(Color(0.32, 0.08, 0.36, 0.98), UI_CIAN, 12, 2, 10)
	var b_pulsado := _caja_ui(Color(0.5, 0.1, 0.45, 1.0), Color(UI_ROSA, 0.85), 12, 2, 10)
	egg_boton.add_theme_stylebox_override("normal", b_normal)
	egg_boton.add_theme_stylebox_override("hover", b_encima)
	egg_boton.add_theme_stylebox_override("pressed", b_pulsado)
	egg_boton.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	egg_boton.add_theme_color_override("font_color", Color.WHITE)
	egg_boton.add_theme_color_override("font_hover_color", Color.WHITE)
	egg_boton.position = Vector2(470.0, 624.0)
	egg_boton.size = Vector2(340.0, 64.0)
	egg_boton.pressed.connect(_cerrar_easter)
	egg.add_child(egg_boton)


func _barra(pos: Vector2, tam: Vector2, color: Color) -> ColorRect:
	var marco := ColorRect.new()
	marco.color = Color(0.0, 0.0, 0.0, 0.8)
	marco.position = pos - Vector2(3.0, 3.0)
	marco.size = tam + Vector2(6.0, 6.0)
	marco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_hud.add_child(marco)
	ultimo_marco = marco
	var relleno := ColorRect.new()
	relleno.color = color
	relleno.position = pos
	relleno.size = tam
	relleno.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_hud.add_child(relleno)
	return relleno


# Estilo común de los minijuegos (el de la barra): Outfit para textos, Boldonse para títulos.
const FUENTE_UI := preload("res://minijuegos/wc/juego/assets/fonts/Outfit-Bold.ttf")
const FUENTE_TITULO := preload("res://minijuegos/wc/juego/assets/fonts/Boldonse-Regular.ttf")
const UI_ROSA := Color(1.0, 0.32, 0.75)
const UI_CIAN := Color(0.35, 0.9, 1.0)
const UI_PANEL := Color(0.07, 0.03, 0.11, 0.9)


func _caja_ui(bg: Color, borde: Color, radio: int = 14, grosor: int = 2, margen: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = borde
	sb.set_border_width_all(grosor)
	sb.set_corner_radius_all(radio)
	sb.set_content_margin_all(margen)
	sb.anti_aliasing = true
	return sb


func _titulo(l: Label, tam: int) -> Label:
	l.add_theme_font_override("font", FUENTE_TITULO)
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_constant_override("outline_size", 12)
	l.add_theme_color_override("font_outline_color", Color(0.15, 0.0, 0.2))
	l.size.y = tam * 2.0
	return l


func _etiqueta(texto: String, tam: int, color: Color, pos: Vector2, ancho: float, alin: int) -> Label:
	var l := Label.new()
	l.text = texto
	l.position = pos
	l.size = Vector2(ancho, tam * 1.6)
	l.horizontal_alignment = alin as HorizontalAlignment
	l.add_theme_font_override("font", FUENTE_UI)
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.0, 0.1))
	l.add_theme_constant_override("outline_size", 9)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _crear_audio() -> void:
	ambiente = AudioStreamPlayer.new()
	var m := load("res://minijuegos/wc/juego/assets/audio/ambient.wav")
	if m is AudioStreamWAV:
		var w := m as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.data.size() / 2)
	ambiente.stream = m
	ambiente.volume_db = -7.0
	ambiente.finished.connect(ambiente.play)
	add_child(ambiente)
	# comentado por que se superpone el audio de muela
	# ambiente.play()


# ------------------------------------------------------------------ parámetros de dificultad
func _decay() -> float:
	# nivel 1: 5/s ... nivel 10: 32/s (hace falta ~7,5 clics/s solo para no retroceder)
	return (5.0 + 3.0 * float(nivel - 1)) * float(D_DECAY[dif])


func _gap() -> float:
	return maxf(1.25 - 0.08 * float(nivel - 1), 0.5) * float(D_GAP[dif])


func _tiempo_nivel() -> float:
	return maxf(32.0 - 1.5 * float(nivel - 1), 18.0) * float(D_TIEMPO[dif])


func _intervalo_presion() -> float:
	return maxf(4.5, randf_range(8.0, 12.0) - 0.6 * float(nivel))


# ------------------------------------------------------------------ pantallas
func _texto_titulo() -> String:
	return "El váter del baño de la discoteca está atascado.\n" \
		+ "¡CLICA SIN PARAR! Cuanto más rápido clicas, antes se desatasca.\n" \
		+ "Si te paras, el váter revienta y te salpica de mierda.\n" \
		+ "Si te cubres de mierda o se acaba el tiempo: fin.\n" \
		+ "Con PRESIÓN ALTA clica a toda mecha o explota.\n" \
		+ ("Son %d váteres, cada uno más atascado. ¡Supera el nivel %d!\n\n" % [NIVEL_MAX, NIVEL_MAX] if standalone else "Esta vez tocan los váteres del %d al %d. ¡Desatáscalos todos!\n\n" % [nivel_inicial, mini(nivel_final, NIVEL_MAX)]) \
		+ ("Dificultad:  [1] Fácil   [2] Normal   [3] Difícil     >>  %s\n\n" % D_NOMBRES[dif] if standalone else "") \
		+ "CLIC o ESPACIO para empezar"


func _texto_fin() -> String:
	return _texto_integrado("%s\n\nNivel alcanzado: %d / %d\nPuntos: %d      Mejor: %d\n\n" % [motivo, nivel, NIVEL_MAX, puntos, mejor] \
		+ "Dificultad: %s   ([1] [2] [3] para cambiar)\n" % D_NOMBRES[dif] \
		+ "CLIC o R para repetir   -   ESC para salir")


func _refrescar_overlay() -> void:
	if fase == Fase.TITULO:
		ov_texto.text = _texto_titulo()
	elif fase == Fase.FIN:
		ov_texto.text = _texto_fin()


func _mostrar_titulo() -> void:
	fase = Fase.TITULO
	ov_titulo.text = "¡DESATASCA EL WC!"
	ov_texto.text = _texto_titulo()
	overlay.visible = true
	lbl_nivel.text = "NIVEL %d/%d" % [clampi(nivel_inicial, 1, NIVEL_MAX), NIVEL_MAX]
	lbl_puntos.text = "PUNTOS 00000"


func _set_dif(d: int) -> void:
	if standalone and (fase == Fase.TITULO or fase == Fase.FIN):
		dif = d
		_refrescar_overlay()


func _iniciar() -> void:
	puntos = 0
	nivel = clampi(nivel_inicial, 1, NIVEL_MAX)
	superado = false
	_empezar_nivel()


func _empezar_nivel() -> void:
	progreso = 0.0
	progreso_vis = 0.0
	limpiando = false
	_borrar_splats()
	clics.clear()
	cps = 0
	tiempo_restante = _tiempo_nivel()
	hueco = _gap() + 1.2
	presion_activa = false
	presion_t = _intervalo_presion() + 2.0
	blob_vida = 0.0
	ultimo_tick = -1
	swirl.visible = false
	swirl.modulate.a = 1.0
	lbl_centro.visible = false
	overlay.visible = false
	victoria = false
	fase = Fase.JUGANDO
	if tw_plunger != null and tw_plunger.is_valid():
		tw_plunger.kill()
	plunger.position = Vector2(PLUNGER_X, PLUNGER_FUERA)
	plunger.rotation = 0.0
	tw_plunger = create_tween()
	tw_plunger.tween_property(plunger, "position:y", PLUNGER_ARRIBA, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_sfx("start")
	if nivel >= mini(nivel_final, NIVEL_MAX):
		_texto_flotante("¡NIVEL FINAL!", Vector2(640.0, 250.0), Color(1.0, 0.85, 0.3), 70)
	else:
		_texto_flotante("NIVEL %d / %d" % [nivel, NIVEL_MAX], Vector2(640.0, 250.0), Color(1.0, 0.5, 0.85), 64)


func _nivel_completado() -> void:
	if fase != Fase.JUGANDO:
		return
	fase = Fase.NIVEL_OK
	nivel_ok_t = 2.6
	limpiando = true
	presion_activa = false
	progreso = 100.0
	var base_p: int = 100 * nivel
	var bono_t: int = int(tiempo_restante) * 10
	var bono_l: int = int(maxf(0.0, SUCIEDAD_MAX - suciedad)) * 2
	var total: int = base_p + bono_t + bono_l
	puntos += total
	victoria = nivel >= mini(nivel_final, NIVEL_MAX)
	if victoria:
		lbl_centro.text = "¡ÚLTIMO ATASCO DESATASCADO!\n+%d" % total
	else:
		lbl_centro.text = "¡DESATASCADO!\n+%d" % total
	lbl_centro.visible = true
	swirl.visible = true
	swirl.modulate.a = 1.0
	_sfx("flush")
	_sfx("win")
	_flash(Color(1.0, 1.0, 1.0, 0.35))
	if tw_plunger != null and tw_plunger.is_valid():
		tw_plunger.kill()
	tw_plunger = create_tween()
	tw_plunger.tween_property(plunger, "position:y", PLUNGER_FUERA, 0.5).set_ease(Tween.EASE_IN)


func _ganar() -> void:
	fase = Fase.FIN
	fin_bloqueo = 1.0
	superado = true
	lbl_centro.visible = false
	swirl.visible = false
	puntos += BONUS_FINAL
	mejor = maxi(mejor, puntos)
	_sfx("win")
	ov_titulo.text = "¡MINIJUEGO SUPERADO!"
	ov_titulo.add_theme_color_override("font_color", Color(0.45, 1.0, 0.6))
	motivo = "¡Has desatascado los %d váteres que tocaban!\nBonus de limpieza final: +%d" % [nivel - clampi(nivel_inicial, 1, NIVEL_MAX) + 1, BONUS_FINAL]
	ov_texto.text = _texto_fin()
	overlay.visible = true
	minijuego_terminado.emit(puntos, nivel, true)


func _fallar(sucio: bool) -> void:
	if fase != Fase.JUGANDO:
		return
	fase = Fase.FIN
	fin_bloqueo = 0.8
	mejor = maxi(mejor, puntos)
	presion_activa = false
	_sfx("fail")
	ov_titulo.text = "FIN DEL ATASCO"
	ov_titulo.add_theme_color_override("font_color", Color(1.0, 0.4, 0.75))
	if sucio:
		motivo = "¡Estás cubierto de mierda!"
	else:
		motivo = "¡Se acabó el tiempo y el váter sigue atascado!"
	ov_texto.text = _texto_fin()
	overlay.visible = true
	minijuego_terminado.emit(puntos, nivel, false)


func _salir() -> void:
	salida_esc = fase != Fase.FIN
	if standalone:
		get_tree().quit()
	else:
		minijuego_terminado.emit(puntos, nivel, superado)


# ------------------------------------------------------------------ bucle
func _process(delta: float) -> void:
	t_global += delta
	fin_bloqueo = maxf(0.0, fin_bloqueo - delta)
	_actualizar_gotas(delta)
	if fase == Fase.JUGANDO or fase == Fase.NIVEL_OK:
		_actualizar_splats(delta)
	if fase == Fase.JUGANDO:
		_actualizar_juego(delta)
	elif fase == Fase.NIVEL_OK:
		_actualizar_nivel_ok(delta)
	_actualizar_visual(delta)
	_actualizar_hover()
	_actualizar_hud()
	if sacudida > 0.0:
		sacudida = maxf(0.0, sacudida - delta * 40.0)
		position = pos_base + Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * sacudida
	else:
		position = pos_base


func _actualizar_juego(delta: float) -> void:
	tiempo_restante -= delta
	progreso = maxf(0.0, progreso - _decay() * delta)
	# cuántos clics en el último segundo
	while clics.size() > 0 and t_global - float(clics[0]) > 1.0:
		clics.pop_front()
	cps = clics.size()
	hueco -= delta
	if not presion_activa and hueco <= 0.0:
		_erupcion(false)
		hueco = _gap()
	_actualizar_presion(delta)
	var seg: int = ceili(tiempo_restante)
	if tiempo_restante <= 6.0 and seg != ultimo_tick and seg > 0:
		ultimo_tick = seg
		_sfx("tick", -4.0)
	if suciedad >= SUCIEDAD_MAX:
		_fallar(true)
	elif tiempo_restante <= 0.0:
		tiempo_restante = 0.0
		_fallar(false)


func _actualizar_presion(delta: float) -> void:
	if not presion_activa:
		presion_t -= delta
		if presion_t <= 0.0:
			presion_activa = true
			presion_dur = 1.8
			presion_clics = 0
			presion_meta = mini(6 + nivel, 13)
			presion_burbuja_t = 0.0
			_sfx("gurgle")
		return
	presion_dur -= delta
	presion_burbuja_t -= delta
	sacudida = maxf(sacudida, 3.0)
	if presion_burbuja_t <= 0.0:
		presion_burbuja_t = 0.07
		_burbuja()
	if presion_clics >= presion_meta:
		presion_activa = false
		presion_t = _intervalo_presion()
		puntos += 25
		_sfx("ding")
		_texto_flotante("¡AGUANTÓ! +25", AGUA + Vector2(0.0, -200.0), Color(0.5, 1.0, 0.6), 40)
	elif presion_dur <= 0.0:
		presion_activa = false
		presion_t = _intervalo_presion()
		_erupcion(true)


func _actualizar_nivel_ok(delta: float) -> void:
	nivel_ok_t -= delta
	swirl.texture = tex["swirl_%d" % (int(t_global * 24.0) % 8)]
	if nivel_ok_t < 0.8:
		swirl.modulate.a = clampf(nivel_ok_t / 0.8, 0.0, 1.0)
	if nivel_ok_t <= 0.0:
		if victoria:
			_ganar()
		else:
			nivel += 1
			_empezar_nivel()


func _actualizar_visual(delta: float) -> void:
	progreso_vis = lerpf(progreso_vis, progreso, 1.0 - exp(-delta * 10.0))
	blob_vida = minf(1.0, blob_vida + delta * 1.4)
	blob_pulso = maxf(0.0, blob_pulso - delta * 7.0)
	var base: float = clampf(1.0 - progreso_vis / 100.0, 0.0, 1.0)
	var esc: float = maxf(base * blob_vida * (1.0 + 0.12 * blob_pulso), 0.01)
	blob.scale = Vector2(esc, esc)
	blob.rotation = sin(t_global * 9.0) * 0.025 * blob_pulso
	blob.visible = esc > 0.03
	agua_limpia.modulate.a = clampf(progreso_vis / 100.0, 0.0, 1.0) * 0.92
	var pulso: float = 0.5 + 0.5 * sin(t_global * TAU * BPM / 60.0)
	var hue: float = 0.5 + 0.4 * (0.5 + 0.5 * sin(t_global * 0.7))
	luz.color = Color.from_hsv(hue, 0.85, 1.0, 0.02 + 0.045 * pulso)


func _actualizar_hud() -> void:
	if fase != Fase.TITULO:
		lbl_nivel.text = ("NIVEL %d/%d  -  %s" % [nivel, NIVEL_MAX, D_NOMBRES[dif]]) if standalone else ("NIVEL %d/%d" % [nivel, NIVEL_MAX])
		lbl_puntos.text = "PUNTOS %05d" % puntos
	var r: float = clampf(progreso_vis / 100.0, 0.0, 1.0)
	barra_prog.size.x = 520.0 * r
	barra_prog.color = Color.from_hsv(0.33 * r, 0.85, 1.0)
	var ga: float = clampf(hueco / _gap(), 0.0, 1.0)
	barra_aguante.size.x = 520.0 * ga
	barra_aguante.color = Color.from_hsv(0.33 * ga, 0.85, 1.0)
	barra_sucio.size.x = 184.0 * clampf(suciedad / SUCIEDAD_MAX, 0.0, 1.0)
	lbl_tiempo.text = "%d" % maxi(ceili(tiempo_restante), 0)
	if tiempo_restante <= 6.0 and fase == Fase.JUGANDO:
		lbl_tiempo.add_theme_color_override("font_color", Color(1.0, 0.3, 0.35))
	else:
		lbl_tiempo.add_theme_color_override("font_color", Color(0.5, 1.0, 1.0))
	if fase == Fase.JUGANDO:
		lbl_cps.text = "CLICS/S: %d" % cps
	else:
		lbl_cps.text = ""
	lbl_presion.visible = presion_activa
	barra_presion.visible = presion_activa
	barra_presion_marco.visible = presion_activa
	if presion_activa:
		lbl_presion.text = "¡PRESIÓN ALTA!  %d / %d" % [presion_clics, presion_meta]
		lbl_presion.modulate.a = 0.65 + 0.35 * sin(t_global * 22.0)
		barra_presion.size.x = 400.0 * clampf(float(presion_clics) / float(presion_meta), 0.0, 1.0)


# ------------------------------------------------------------------ juego
func _golpe() -> void:
	clics.append(t_global)
	while clics.size() > 0 and t_global - float(clics[0]) > 1.0:
		clics.pop_front()
	cps = clics.size()
	var ganancia: float = 2.2 + 0.35 * minf(float(cps), 12.0)
	progreso = minf(100.0, progreso + ganancia)
	hueco = _gap()
	if presion_activa:
		presion_clics += 1
	blob_pulso = 1.0
	_animar_ventosa()
	_gotas_spawn(5 + mini(cps, 6), 0.7)
	_sfx("plunge", -3.0, randf_range(0.92, 1.1))
	sacudida = maxf(sacudida, 1.5)
	if progreso >= 100.0:
		_nivel_completado()


func _animar_ventosa() -> void:
	if tw_plunger != null and tw_plunger.is_valid():
		tw_plunger.kill()
	plunger.position.x = PLUNGER_X + randf_range(-10.0, 10.0)
	plunger.rotation = randf_range(-0.035, 0.035)
	tw_plunger = create_tween()
	tw_plunger.tween_property(plunger, "position:y", PLUNGER_ABAJO, 0.04).set_ease(Tween.EASE_IN)
	tw_plunger.tween_property(plunger, "position:y", PLUNGER_ARRIBA, 0.11).set_ease(Tween.EASE_OUT)


func _erupcion(grande: bool) -> void:
	var n: int = 1 + floori(nivel / 3.0)
	if grande:
		n += 1
	for i in range(n):
		_crear_splat(grande)
	if grande:
		progreso = maxf(0.0, progreso - 14.0)
	else:
		progreso = maxf(0.0, progreso - 8.0)
	blob_pulso = 2.0
	sacudida = 16.0
	_gotas_spawn(26, 1.5)
	_flash(Color(0.28, 0.15, 0.04, 0.5))
	_sfx("burp")
	_sfx("splat", -2.0)
	_texto_flotante("¡BLURP!", AGUA + Vector2(0.0, -200.0), Color(0.85, 0.6, 0.2), 54)


func _crear_splat(grande: bool) -> void:
	var s := Splat.new()
	s.sp = Sprite2D.new()
	s.sp.texture = tex["splat_%d" % (randi() % 6)]
	var escala: float = randf_range(0.6, 1.1)
	if grande:
		escala *= 1.2
	s.sp.position = Vector2(randf_range(140.0, ANCHO - 140.0), randf_range(130.0, ALTO - 110.0))
	s.sp.rotation = randf() * TAU
	s.sp.scale = Vector2(0.2, 0.2)
	s.peso = 12.0 * escala * float(D_SUCIO[dif])
	s.vel = randf_range(5.0, 13.0)
	splat_layer.add_child(s.sp)
	splats.append(s)
	var tw := create_tween()
	tw.tween_property(s.sp, "scale", Vector2(escala, escala), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _actualizar_splats(delta: float) -> void:
	var total: float = 0.0
	for i in range(splats.size() - 1, -1, -1):
		var s: Splat = splats[i]
		s.edad += delta
		s.sp.position.y += s.vel * delta
		var fade: float = 0.0
		if limpiando:
			fade = 1.6
		elif s.edad > 3.0:
			fade = 0.09
		s.sp.modulate.a -= fade * delta
		if s.sp.modulate.a <= 0.03:
			s.sp.queue_free()
			splats.remove_at(i)
			continue
		total += s.peso * s.sp.modulate.a
	suciedad = total


func _borrar_splats() -> void:
	for s in splats:
		s.sp.queue_free()
	splats.clear()
	suciedad = 0.0


func _gotas_spawn(n: int, fuerza: float) -> void:
	for i in range(n):
		var g := Gota.new()
		g.sp = Sprite2D.new()
		g.sp.texture = tex["drop_%d" % (randi() % 3)]
		g.sp.position = AGUA + Vector2(randf_range(-55.0, 55.0), randf_range(-14.0, 8.0))
		var e: float = randf_range(0.5, 1.2)
		g.sp.scale = Vector2(e, e)
		g.vel = Vector2(randf_range(-260.0, 260.0), randf_range(-760.0, -320.0)) * fuerza
		g.vida = 1.4
		fx.add_child(g.sp)
		gotas.append(g)


func _actualizar_gotas(delta: float) -> void:
	for i in range(gotas.size() - 1, -1, -1):
		var g: Gota = gotas[i]
		g.vel.y += GRAVEDAD * delta
		g.sp.position += g.vel * delta
		g.vida -= delta
		if g.vida <= 0.0 or g.sp.position.y > ALTO + 40.0:
			g.sp.queue_free()
			gotas.remove_at(i)


func _burbuja() -> void:
	var b := Sprite2D.new()
	b.texture = tex["bubble"]
	b.position = AGUA + Vector2(randf_range(-80.0, 80.0), randf_range(-26.0, 26.0))
	b.scale = Vector2(0.3, 0.3)
	fx.add_child(b)
	var objetivo: float = randf_range(0.7, 1.4)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(b, "scale", Vector2(objetivo, objetivo), 0.45)
	tw.tween_property(b, "position:y", b.position.y - 30.0, 0.45)
	tw.tween_property(b, "modulate:a", 0.0, 0.2).set_delay(0.3)
	tw.chain().tween_callback(b.queue_free)


# ------------------------------------------------------------------ entrada
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_clic()
	elif event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			match k.keycode:
				KEY_ESCAPE:
					if fase == Fase.EASTER:
						_cerrar_easter()
					else:
						_salir()
				KEY_SPACE:
					_clic()
				KEY_R:
					if fase == Fase.FIN and standalone:
						_iniciar()
				KEY_1:
					_set_dif(0)
				KEY_2:
					_set_dif(1)
				KEY_3:
					_set_dif(2)


func _clic() -> void:
	if fase != Fase.NIVEL_OK and fase != Fase.EASTER and _sobre_postit(get_viewport().get_mouse_position()):
		_abrir_easter()
		return
	match fase:
		Fase.TITULO:
			_iniciar()
		Fase.FIN:
			if fin_bloqueo <= 0.0 and standalone:
				_iniciar()
		Fase.JUGANDO:
			_golpe()


# ------------------------------------------------------------------ easter egg
func _sobre_postit(p: Vector2) -> bool:
	var tam: Vector2 = postit.texture.get_size() * 1.0
	return Rect2(POSTIT_POS - tam / 2.0, tam).has_point(p)


func _actualizar_hover() -> void:
	var permitido: bool = fase != Fase.NIVEL_OK and fase != Fase.EASTER
	var sobre: bool = permitido and _sobre_postit(get_viewport().get_mouse_position())
	if sobre != hover_postit:
		hover_postit = sobre
		if sobre:
			postit.scale = Vector2(1.07, 1.07)
			postit.modulate = Color(1.25, 1.2, 1.0)
			Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND)
		else:
			postit.scale = Vector2.ONE
			postit.modulate = Color.WHITE
			Input.set_default_cursor_shape(Input.CURSOR_ARROW)


func _abrir_easter() -> void:
	fase_previa = fase
	fase = Fase.EASTER
	egg.visible = true
	_sfx("win")
	if not egg_visto:
		egg_visto = true
		easter_egg_encontrado.emit()
	egg_boton.grab_focus()


func _cerrar_easter() -> void:
	if fase != Fase.EASTER:
		return
	egg.visible = false
	fase = fase_previa
	_sfx("ding")


# ------------------------------------------------------------------ efectos
func _flash(c: Color) -> void:
	flash_rect.color = c
	var tw := create_tween()
	tw.tween_property(flash_rect, "color:a", 0.0, 0.45)


func _texto_flotante(txt: String, pos: Vector2, color: Color, tam: int) -> void:
	var l := _etiqueta(txt, tam, color, pos - Vector2(300.0, 40.0), 600.0, HORIZONTAL_ALIGNMENT_CENTER)
	fx.add_child(l)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - 80.0, 0.9)
	tw.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.4)
	tw.chain().tween_callback(l.queue_free)


func _sfx(nombre: String, vol: float = 0.0, pitch: float = 1.0) -> void:
	if not sonidos.has(nombre) or sonidos[nombre] == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = sonidos[nombre]
	p.volume_db = vol -8.0
	p.pitch_scale = pitch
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
