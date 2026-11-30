extends Node
## Medidor: controla el chorro. Mientras se mantiene ESPACIO el nivel sube;
## al soltar, emite cuánto se ha echado. Lo que se ve es el líquido subiendo en el vaso.

signal nivel_cambiado(nivel: float)       # cada fotograma mientras se sirve
signal cantidad_elegida(cantidad: float)  # al soltar ESPACIO

@export var maximo: float = 1.15   # si se llega aquí sin soltar, se corta solo

var velocidad: float = 0.35  # fracción de vaso por segundo (la pone PartidaBarra según noche y mejoras)
var minimo: float = 0.0      # nivel del vaso al empezar este chorro
var nivel: float = 0.0       # nivel actual (puede pasar de 1.0: eso es derramar)
var activo: bool = false     # hay algo esperando a servirse
var sirviendo: bool = false  # ESPACIO pulsado y el líquido cae

func empezar(nivel_actual: float, vel: float) -> void:
	minimo = nivel_actual
	nivel = nivel_actual
	velocidad = vel
	activo = true
	sirviendo = false

func cancelar() -> void:
	activo = false
	sirviendo = false

func _process(delta: float) -> void:
	if not activo:
		return
	if Input.is_action_pressed("barra_echar"):
		sirviendo = true
		nivel = minf(nivel + velocidad * delta, maximo)
		nivel_cambiado.emit(nivel)
		if nivel >= maximo:
			terminar()
	elif sirviendo:
		terminar()

func terminar() -> void:
	activo = false
	sirviendo = false
	cantidad_elegida.emit(nivel - minimo)
