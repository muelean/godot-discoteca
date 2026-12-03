extends Node
## Autoload "Musica": la banda sonora de todo el juego (mapa y minijuegos).
##
##   Musica.poner("mapa")     # cambia de ambiente: pista, volumen, filtro y si reacciona a la kick
##   Musica.poner("acceso")   # misma pista → sigue sonando sin cortes, solo cambia el filtro/volumen
##   Musica.golpe             # 1.0 justo en cada kick y baja solo a 0 (para animar cosas)
##   Musica.golpes            # cuántos golpes van (para alternar colores)
##   Musica.volumen(v)        # 0-1, el deslizador de la pausa
##
## Para añadir un tema: una entrada en PISTAS. Para un minijuego: una entrada en AMBIENTES
## con el mismo id que usa el mapa (acceso, acceso_vip, taser, dj, wc, pota, copas).
## Un minijuego que no esté en AMBIENTES deja la música en pausa y suena la suya propia.

const VOLUMEN_BASE := -6.0
const SIN_FILTRO := 20000.0      # Hz: lowpass abierto del todo
const TRANSICION := 1.0          # segundos que tarda en cambiar de ambiente

# kicks: una cifra por tiempo (1 = suena kick), un grupo de 4 por compás
const PISTAS := {
	"discoteca_principal": {
		"ruta": "res://mapa/musica/discoteca-principal.ogg",
		"bpm": 100.0,
		"loop_offset": 19.2,
		"kicks": (
			"0000 0000 0000 0000 0000 0000 0000 0000 " +   # compases 1-8
			"1111 1111 1111 1111 1111 1111 1111 1111 " +   # compases 9-16
			"1111 1111 1111 1111 1111 1111 1111 1111 " +   # compases 17-24
			"0000 0000 0000 0000 1111 1111 1111 1110 " +   # compases 25-32
			"1111 1111 1111 1111 1111 1111 1111 1111 " +   # compases 33-40
			"1111 1111 1111 1111 1111 1111 1111 1111 " +   # compases 41-48
			"1111 1111 1111 1111 1111 1111 0000 1111 " +   # compases 49-56
			"1111 1111 1111 1111 1111 1111 1111 1111"      # compases 57-64
		),
	},
	"discoteca_jungle": {
		"ruta": "res://mapa/musica/discoteca-jungle.ogg",
		"bpm": 172.0,
		"loop_offset": 7.15,
	},
	# 120 BPM, pero el patrón va en corcheas (2 cifras por tiempo), por eso bpm = 240
	"discoteca_crazyfrog": {
		"ruta": "res://mapa/musica/discoteca-crazyfrog.ogg",
		"bpm": 240.0,
		"loop_offset": 0.0,
		"kicks": (
			"1010 1011 1010 1110 1010 1011 1010 1110 " +   # compases 1-4
			"1010 1011 1010 1110 1010 1011 1010 1110 " +   # compases 5-8
			"0000 1010 1011 1010 1110 1010 1011 1010 " +   # compases 9-12
			"1110 1010 1011 1010 1110 1010 1011 1010 " +   # compases 13-16
			"1110 1010 1011 1010 1110 1010 1011 1010 " +   # compases 17-20
			"1110 1010 1011 1010 1110 1010 1011 1010 " +   # compases 21-24
			"1110 1010 1011 1010 1110 1010 1011 1010 " +   # compases 25-28
			"1110"      # compás 29 (medio)
		),
	},
}

# volumen: dB que se suman a VOLUMEN_BASE · lowpass: frecuencia de corte en Hz · reactiva: si da golpes
const AMBIENTES := {
	"mapa":   {"pista": "discoteca_principal", "volumen": 0.0,  "lowpass": SIN_FILTRO, "reactiva": true},
	"acceso": {"pista": "discoteca_principal", "volumen": 0.0, "lowpass": 1000.0,      "reactiva": false},
	"taser":  {"pista": "discoteca_jungle", "volumen": 3.0, "lowpass": SIN_FILTRO, "reactiva": false},
	"wc":     {"pista": "discoteca_crazyfrog", "volumen": 3.0, "lowpass": SIN_FILTRO, "reactiva": true},
}
const SILENCIO := {"pista": "", "volumen": 0.0, "lowpass": SIN_FILTRO, "reactiva": false}

var reproductor: AudioStreamPlayer
var filtro: AudioEffectLowPassFilter
var bus := -1
var pista_actual := ""
var ambiente: Dictionary = SILENCIO
var posiciones := {}             # dónde se quedó cada pista, para seguir por ahí al volver
var patron := ""
var bpm := 120.0
var golpe := 0.0
var golpes := 0
var ultimo_pulso := -1
var volumen_usuario := 1.0
var tween_volumen: Tween
var tween_filtro: Tween
var cambio := 0                  # para que un cambio rápido no pise al anterior

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	bus = AudioServer.get_bus_index("Musica")
	if bus == -1:
		AudioServer.add_bus()
		bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus, "Musica")
		AudioServer.set_bus_send(bus, "Master")
	filtro = AudioEffectLowPassFilter.new()
	filtro.cutoff_hz = SIN_FILTRO
	filtro.db = AudioEffectFilter.FILTER_24DB   # corte más marcado: suena «a través de la pared»
	AudioServer.add_bus_effect(bus, filtro)
	reproductor = AudioStreamPlayer.new()
	reproductor.bus = "Musica"
	reproductor.volume_db = -60.0
	add_child(reproductor)

# ====================== CAMBIAR DE AMBIENTE ======================

func poner(id: String, segundos: float = TRANSICION) -> void:
	cambio += 1
	var mi_cambio := cambio
	ambiente = AMBIENTES.get(id, SILENCIO)
	mover_filtro(ambiente.lowpass, segundos)
	var pista: String = ambiente.pista
	if pista == "":
		mover_volumen(-60.0, segundos * 0.6, true)   # baja y se queda en pausa
		return
	if pista != pista_actual:
		if reproductor.playing:
			mover_volumen(-60.0, 0.5)
			await tween_volumen.finished
			if mi_cambio != cambio:
				return
		if pista_actual != "":
			posiciones[pista_actual] = reproductor.get_playback_position()
		cargar(pista)
		reproductor.volume_db = -60.0
		reproductor.play(posiciones.get(pista, 0.0))
	elif reproductor.stream_paused:
		reproductor.stream_paused = false            # sigue donde se quedó
	elif not reproductor.playing:
		reproductor.volume_db = -60.0
		reproductor.play()
	mover_volumen(VOLUMEN_BASE + ambiente.volumen, segundos)
	print("Musica: ", id, " · pista ", pista_actual, " · stream ", reproductor.stream, " · sonando ", reproductor.playing)

func cargar(nombre: String) -> void:
	var datos: Dictionary = PISTAS[nombre]
	var s = load(datos.ruta)
	if s == null:
		push_error("Musica: no se encuentra " + datos.ruta)
		return
	s.loop = true
	s.loop_offset = datos.get("loop_offset", 0.0)
	reproductor.stream = s
	reproductor.stream_paused = false
	pista_actual = nombre
	bpm = datos.get("bpm", 120.0)
	patron = String(datos.get("kicks", "")).replace(" ", "")
	ultimo_pulso = -1

func mover_volumen(db: float, segundos: float, pausar_al_final: bool = false) -> void:
	if tween_volumen:
		tween_volumen.kill()
	tween_volumen = create_tween()
	tween_volumen.tween_property(reproductor, "volume_db", db, segundos)
	if pausar_al_final:
		tween_volumen.tween_callback(func(): reproductor.stream_paused = true)

# El filtro se mueve en escala logarítmica, que es como lo oye el oído
func mover_filtro(hz: float, segundos: float) -> void:
	if tween_filtro:
		tween_filtro.kill()
	tween_filtro = create_tween()
	tween_filtro.tween_method(func(x: float): filtro.cutoff_hz = exp(x), log(filtro.cutoff_hz), log(hz), segundos)

func volumen(v: float) -> void:
	volumen_usuario = v
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(v, 0.0001)))

# ====================== KICK ======================

func _process(delta: float) -> void:
	if reproductor.playing and ambiente.reactiva:
		# posición real de lo que suena, corrigiendo el retardo de la tarjeta de sonido
		var t := reproductor.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
		var pulso := floori(t * bpm / 60.0)
		if pulso != ultimo_pulso:
			ultimo_pulso = pulso
			if pulso >= 0 and pulso < patron.length() and patron[pulso] == "1":
				golpe = 1.0
				golpes += 1
	golpe = move_toward(golpe, 0.0, delta * 5.0)
