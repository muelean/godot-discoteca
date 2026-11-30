extends Node
## Autoload "SonidoBarra": efectos y música. Todo sintetizado (ver assets/sonidos).

const EFECTOS := ["caja", "error", "exito", "hielo", "llegada", "moneda", "seleccion", "tirar", "vaso"]

var efectos: Dictionary = {}
var reproductores: Array = []
var musica: AudioStreamPlayer
var vertido: AudioStreamPlayer
var vertiendo := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for e in EFECTOS:
		efectos[e] = load("res://minijuegos/copas/assets/sonidos/%s.wav" % e)
	for i in 8:
		var r := AudioStreamPlayer.new()
		add_child(r)
		reproductores.append(r)
	musica = AudioStreamPlayer.new()
	musica.stream = load("res://minijuegos/copas/assets/sonidos/musica.wav")
	musica.volume_db = -10.0
	musica.finished.connect(musica.play)   # en bucle
	add_child(musica)
	vertido = AudioStreamPlayer.new()
	vertido.stream = load("res://minijuegos/copas/assets/sonidos/vertido.wav")
	vertido.volume_db = -6.0
	vertido.finished.connect(func(): if vertiendo: vertido.play())
	add_child(vertido)
	# La música no arranca sola: la enciende el minijuego al abrirse y la apaga al cerrarse

func parar_todo() -> void:
	parar_vertido()
	musica.stop()

func tocar(nombre: String, volumen_db: float = 0.0, variar_tono: bool = true) -> void:
	if not efectos.has(nombre):
		return
	for r in reproductores:
		if not r.playing:
			r.stream = efectos[nombre]
			r.volume_db = volumen_db
			r.pitch_scale = randf_range(0.94, 1.06) if variar_tono else 1.0
			r.play()
			return

func empezar_vertido() -> void:
	if not vertiendo:
		vertiendo = true
		vertido.pitch_scale = randf_range(0.9, 1.1)
		vertido.play()

func parar_vertido() -> void:
	vertiendo = false
	vertido.stop()

func cambiar_musica() -> void:
	PartidaBarra.musica_activa = not PartidaBarra.musica_activa
	PartidaBarra.guardar()
	actualizar_musica()

func actualizar_musica() -> void:
	if PartidaBarra.musica_activa and not musica.playing:
		musica.play()
	elif not PartidaBarra.musica_activa:
		musica.stop()
