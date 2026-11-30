class_name ProgramaNoche
extends RefCounted
## El "guion" de cada noche: qué minijuego salta, cuándo y dónde.
## Todo lo que hay que tocar para cambiar el ritmo del juego está en las constantes de arriba.
##
## Cada noche (21:00 → 05:00) tiene 3 franjas. Cada franja empieza con un minijuego FIJO
## (Acceso a las 21:00, Acceso VIP a las 23:00, Copas a las 02:00) y después, cada poco tiempo
## (aleatorio), salta uno de los minijuegos EXTRA de esa franja, respetando el máximo de veces.

# ---------- Catálogo de minijuegos ----------
# punto: dónde sale la alerta, en píxeles de la imagen del mapa (mapa/fondo_mapa.jpg, 1375x768).
# escena: la escena del minijuego. Si todavía no existe, se abre uno "pendiente" para poder probar.
const MINIJUEGOS: Dictionary = {
	"acceso":     {"nombre": "Acceso",     "lugar": "Taquilla",          "punto": Vector2(1046, 468), "color": Color(0.30, 0.95, 1.00), "escena": "res://minijuegos/acceso/acceso.tscn", "consejo": "Mira el DNI: mayor de 18, que no esté caducado y que la foto sea suya. Sello o A = pasa · Botón rojo o X = no pasa (y elige el motivo) · Detector o C = cachear."},
	"acceso_vip": {"nombre": "Acceso VIP", "lugar": "Lounge VIP",        "punto": Vector2(599, 196),  "color": Color(1.00, 0.82, 0.25), "escena": "res://minijuegos/acceso_vip/acceso_vip.tscn", "consejo": "Haz clic en quien NO lleve la pulsera de esta noche antes de que cruce la línea amarilla. A los VIP de verdad, ni tocarlos."},
	"taser":      {"nombre": "Táser",      "lugar": "Zona de mesas",     "punto": Vector2(560, 352),  "color": Color(1.00, 0.95, 0.30), "escena": "res://minijuegos/taser/taser.tscn", "consejo": "Zumba con el táser al viejo borracho antes de que se le acabe la barra. ¡A las chicas ni las toques! Clic para disparar."},
	"dj":         {"nombre": "DJ",         "lugar": "Mesa del DJ",       "punto": Vector2(858, 208),  "color": Color(0.65, 0.45, 1.00), "escena": "res://minijuegos/dj/dj.tscn", "consejo": "Pulsa cada flecha justo cuando llegue a la línea: flechas, WASD o clic en el carril. Si fallas, la gente se va de la pista."},
	"wc":         {"nombre": "Baño",       "lugar": "Baños",             "punto": Vector2(1052, 222), "color": Color(0.45, 0.80, 1.00), "escena": "res://minijuegos/wc/wc.tscn", "consejo": "Clic o ESPACIO sin parar con la ventosa. Si te paras, el váter revienta y te pringa la pantalla."},
	"pota":       {"nombre": "Pota",       "lugar": "Pista de baile",    "punto": Vector2(780, 300),  "color": Color(0.55, 1.00, 0.40), "escena": "res://minijuegos/pota/pota.tscn", "consejo": "Llévalo en brazos hasta el cubo del fondo sin chocarte con nadie. A / D para moverte, W corre, S frena."},
	"copas":      {"nombre": "Copas",      "lugar": "Barra",             "punto": Vector2(462, 238),  "color": Color(1.00, 0.30, 0.75), "escena": "res://minijuegos/copas/scenes/minijuego_copas.tscn", "consejo": "Clic en un cliente, elige el vaso, arrastra la botella y mantén ESPACIO para echar. ENTER para servir. G abre la guía."},
}

# ---------- Horario (en minutos desde las 00:00; las 02:00 del día siguiente = 26*60) ----------
const NOCHES := 3
const INICIO := 21 * 60
const FIN := 29 * 60          # 05:00
const FRANJAS: Array = [
	{"inicio": 21 * 60, "fin": 23 * 60, "fijo": "acceso",     "extra": ["taser", "wc"]},
	{"inicio": 23 * 60, "fin": 26 * 60, "fijo": "acceso_vip", "extra": ["taser", "wc", "dj"]},
	{"inicio": 26 * 60, "fin": 29 * 60, "fijo": "copas",      "extra": ["taser", "wc", "dj", "pota"]},
]
# Máximo de veces que puede salir CADA minijuego extra en cada franja (0 = sin máximo).
# LIMITES[noche] = [franja 21-23, franja 23-02, franja 02-05]
const LIMITES: Dictionary = {
	1: [1, 1, 1],
	2: [1, 2, 2],
	3: [2, 0, 0],
}
# Minutos de juego que pasan entre un minijuego y la siguiente alerta (mínimo, máximo).
# Cada noche más corto → los minijuegos salen cada vez más rápido.
const HUECOS: Dictionary = {
	1: [22.0, 40.0],
	2: [16.0, 30.0],
	3: [15.0, 27.0],
}
# Dentro de la noche también se acelera un poco en cada franja
const RITMO_FRANJA: Array = [1.0, 0.85, 0.7]
# No se lanza un extra si queda menos de esto para el minijuego fijo de la siguiente franja
const MARGEN_FINAL := 8.0

var noche := 1
var franja := 0                       # índice de la franja actual
var veces_franja: Array = [{}, {}, {}]   # por franja: id → veces que ha salido
var veces_noche: Dictionary = {}      # id → veces en toda la noche
var ultimo := ""

func empezar(n: int) -> Dictionary:
	noche = n
	franja = 0
	veces_franja = [{}, {}, {}]
	veces_noche.clear()
	ultimo = ""
	return fijo(0)

func fijo(i: int) -> Dictionary:
	return {"minuto": float(FRANJAS[i].inicio), "id": FRANJAS[i].fijo, "fijo": true, "franja": i}

static func limite(n: int, f: int) -> int:
	return LIMITES.get(n, LIMITES[NOCHES])[f]

# El evento que toca cuando ya ha empezado un minijuego que llega en el minuto 'ahora'.
# Se llama al LANZAR cada alerta, así el reloj sabe hasta cuándo puede ir rápido.
func apuntar(evento: Dictionary) -> void:
	var id: String = evento.id
	if evento.get("fijo", false):
		franja = evento.franja
	else:
		veces_franja[franja][id] = veces_franja[franja].get(id, 0) + 1
	veces_noche[id] = veces_noche.get(id, 0) + 1
	ultimo = id

# Qué va después. 'ahora' = minuto en el que ha terminado el último minijuego.
func siguiente(ahora: float) -> Dictionary:
	var f: Dictionary = FRANJAS[franja]
	var hueco: Array = HUECOS.get(noche, HUECOS[NOCHES])
	var t: float = ahora + randf_range(hueco[0], hueco[1]) * RITMO_FRANJA[franja]
	var candidatos := disponibles()
	if not candidatos.is_empty() and t <= f.fin - MARGEN_FINAL:
		return {"minuto": t, "id": elegir(candidatos), "fijo": false, "franja": franja}
	# no cabe otro extra: lo siguiente es el fijo de la próxima franja (o el cierre)
	if franja + 1 < FRANJAS.size():
		var e := fijo(franja + 1)
		e.minuto = maxf(e.minuto, ahora)
		return e
	return {"minuto": maxf(float(FIN), ahora), "id": "fin", "fijo": true, "franja": franja}

# Extras de la franja actual que aún no han llegado a su máximo
func disponibles() -> Array:
	var lim := limite(noche, franja)
	var v: Dictionary = veces_franja[franja]
	return FRANJAS[franja].extra.filter(func(id): return lim == 0 or v.get(id, 0) < lim)

# Al azar, pero mejor los que han salido menos y sin repetir el último si se puede
func elegir(candidatos: Array) -> String:
	var pesos: Array = []
	var total := 0.0
	for id in candidatos:
		var p: float = 1.0 / (1.0 + veces_franja[franja].get(id, 0))
		if id == ultimo and candidatos.size() > 1:
			p *= 0.25
		pesos.append(p)
		total += p
	var x := randf() * total
	for i in candidatos.size():
		x -= pesos[i]
		if x <= 0.0:
			return candidatos[i]
	return candidatos[-1]

# Texto "1/2", "0/1" o "3 · sin máx." para la agenda
func texto_cuenta(id: String, f: int) -> String:
	var lim := limite(noche, f)
	var n: int = veces_franja[f].get(id, 0)
	return "%d/%d" % [n, lim] if lim > 0 else "%d · sin máx." % n

static func hora(minuto: float) -> String:
	var m := int(floor(minuto))
	return "%02d:%02d" % [(m / 60) % 24, m % 60]
