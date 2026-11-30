class_name Recetas
extends RefCounted
## La carta del bar: recetas, colores de cada bebida y qué se desbloquea cada noche.
## Todo lo que sea "dato" de las bebidas está aquí, en un solo sitio.
## Los nombres de los ingredientes son los mismos que en la guía de la barra.

# Color del líquido de cada bebida (lo usan las botellas, el vaso y la comanda)
const COLOR: Dictionary = {
	"Ron": Color(0.55, 0.30, 0.10),
	"Vodka": Color(0.80, 0.90, 1.00),
	"Ginebra": Color(0.78, 0.95, 0.93),
	"Whisky": Color(0.80, 0.50, 0.15),
	"Licor 67": Color(0.95, 0.75, 0.15),
	"Jägermeister": Color(0.28, 0.16, 0.08),
	"Vino": Color(0.45, 0.05, 0.12),
	"Refresco de cola": Color(0.32, 0.10, 0.05),
	"Refresco de naranja": Color(1.00, 0.55, 0.10),
	"Refresco de limón": Color(0.97, 0.93, 0.55),
	"Sprite": Color(0.85, 0.97, 0.80),
	"Energética": Color(0.60, 0.85, 0.30),
	"Agua": Color(0.80, 0.92, 1.00),
	# cervezas (grifo)
	"Rubia": Color(0.98, 0.72, 0.15),
	"Tostada": Color(0.78, 0.38, 0.10),
	"Negra": Color(0.20, 0.09, 0.04),
}
const ALCOHOLES: Array = ["Ron", "Vodka", "Ginebra", "Whisky", "Licor 67", "Jägermeister", "Vino"]
const ADORNOS: Array = ["Rodaja de limón", "Rodaja de naranja"]
const CERVEZAS: Array = ["Rubia", "Tostada", "Negra"]

# tipo: "copa" (se prepara en el vaso) o "cerveza" (se tira en el grifo)
# precio en euros; "noche": a partir de qué noche aparece en la carta; "peso": lo que se pide
const LISTA: Array = [
	# ---- Noche 1
	{"id": "roncola", "nombre": "Ron-cola", "frase": "un ron-cola", "ingredientes": {"Ron": 0.3, "Refresco de cola": 0.7}, "hielo": true, "vaso": "Cubata", "precio": 7.0, "noche": 1},
	{"id": "ginlimon", "nombre": "Gin-limón", "frase": "un gin con limón", "ingredientes": {"Ginebra": 0.3, "Refresco de limón": 0.7}, "hielo": true, "adorno": "Rodaja de limón", "vaso": "Cubata", "precio": 8.0, "noche": 1},
	{"id": "vodkanaranja", "nombre": "Vodka-naranja", "frase": "un vodka con naranja", "ingredientes": {"Vodka": 0.3, "Refresco de naranja": 0.7}, "hielo": true, "adorno": "Rodaja de naranja", "vaso": "Tubo", "precio": 7.0, "noche": 1},
	{"id": "cana", "tipo": "cerveza", "nombre": "Caña", "frase": "una caña", "cerveza": "Rubia", "vaso": "Caña", "precio": 3.0, "noche": 1, "peso": 1.5},
	# ---- Noche 2
	{"id": "whiskycola", "nombre": "Whisky-cola", "frase": "un whisky-cola", "ingredientes": {"Whisky": 0.3, "Refresco de cola": 0.7}, "hielo": true, "vaso": "Cachi", "precio": 8.0, "noche": 2},
	{"id": "calimotxo", "nombre": "Calimotxo", "frase": "un calimotxo", "ingredientes": {"Vino": 0.5, "Refresco de cola": 0.5}, "hielo": true, "vaso": "Cachi", "precio": 6.0, "noche": 2},
	{"id": "tostada", "tipo": "cerveza", "nombre": "Caña tostada", "frase": "una tostada", "cerveza": "Tostada", "vaso": "Caña", "precio": 3.5, "noche": 2},
	{"id": "chupjager", "nombre": "Chupito de Jäger", "frase": "un chupito de Jäger", "ingredientes": {"Jägermeister": 1.0}, "hielo": false, "vaso": "Chupito", "precio": 3.0, "noche": 2, "peso": 0.7},
	{"id": "chup67", "nombre": "Chupito de 67", "frase": "un chupito de 67", "ingredientes": {"Licor 67": 1.0}, "hielo": false, "vaso": "Chupito", "precio": 3.0, "noche": 2, "peso": 0.7},
	# ---- Noche 3
	{"id": "mojito", "nombre": "Mojito", "frase": "un mojito", "ingredientes": {"Ron": 0.3, "Sprite": 0.7}, "hielo": true, "adorno": "Rodaja de limón", "vaso": "Tubo", "precio": 9.0, "noche": 3},
	{"id": "jagerbomb", "nombre": "Jägerbomb", "frase": "un Jägerbomb", "ingredientes": {"Jägermeister": 0.3, "Energética": 0.7}, "hielo": false, "vaso": "Tubo", "precio": 9.0, "noche": 3},
	{"id": "tinto", "nombre": "Tinto de verano", "frase": "un tinto de verano", "ingredientes": {"Vino": 0.5, "Refresco de limón": 0.5}, "hielo": true, "adorno": "Rodaja de limón", "vaso": "Cubata", "precio": 6.0, "noche": 3},
	{"id": "jarra", "tipo": "cerveza", "nombre": "Jarra", "frase": "una jarra de cerveza", "cerveza": "Rubia", "vaso": "Jarra", "precio": 5.0, "noche": 3},
	{"id": "agua", "nombre": "Vaso de agua", "frase": "un vaso de agua, que voy fatal", "ingredientes": {"Agua": 1.0}, "hielo": false, "vaso": "Tubo", "precio": 1.5, "noche": 3, "peso": 0.5},
	# ---- Noche 4
	{"id": "vodkasprite", "nombre": "Vodka-Sprite", "frase": "un vodka con Sprite", "ingredientes": {"Vodka": 0.3, "Sprite": 0.7}, "hielo": true, "adorno": "Rodaja de limón", "vaso": "Tubo", "precio": 8.0, "noche": 2},
	{"id": "sunset", "nombre": "Sunset 67", "frase": "un Sunset 67", "ingredientes": {"Licor 67": 0.4, "Vodka": 0.2, "Refresco de naranja": 0.4}, "hielo": false, "adorno": "Rodaja de naranja", "vaso": "Margarita", "precio": 10.0, "noche": 3},
	{"id": "negra", "tipo": "cerveza", "nombre": "Pinta negra", "frase": "una pinta de negra", "cerveza": "Negra", "vaso": "Jarra", "precio": 5.5, "noche": 3},
]

# Para cuando piden varias iguales ("tres chupitos de Jäger")
const PLURAL: Dictionary = {
	"roncola": "ron-colas", "ginlimon": "gin-limones", "vodkanaranja": "vodkas con naranja", "cana": "cañas",
	"whiskycola": "whisky-colas", "calimotxo": "calimotxos", "tostada": "tostadas", "chupjager": "chupitos de Jäger",
	"chup67": "chupitos de 67", "mojito": "mojitos", "jagerbomb": "Jägerbombs", "tinto": "tintos de verano",
	"jarra": "jarras de cerveza", "agua": "vasos de agua", "vodkasprite": "vodkas con Sprite", "sunset": "Sunsets 67",
	"negra": "pintas de negra",
}

# Cerveza bien tirada: este % de cerveza líquida y este de espuma ("dos dedos")
const CERVEZA_LIQUIDO := 0.84
const ESPUMA_NORMAL := 0.12

static func disponibles(noche: int) -> Array:
	return LISTA.filter(func(r): return r.noche <= noche)

static func nuevas_en(noche: int) -> Array:
	return LISTA.filter(func(r): return r.noche == noche)

# Una receta al azar de la carta, teniendo en cuenta lo que más se pide
static func al_azar(noche: int, solo_chupitos: bool = false) -> Dictionary:
	var lista := disponibles(noche)
	if solo_chupitos:
		lista = lista.filter(func(r): return r.get("vaso") == "Chupito")
	var total := 0.0
	for r in lista:
		total += r.get("peso", 1.0)
	var x := randf() * total
	for r in lista:
		x -= r.get("peso", 1.0)
		if x <= 0.0:
			return r
	return lista[-1]

static func es_cerveza(b: Dictionary) -> bool:
	return b.get("tipo", "copa") == "cerveza"

static func es_alcohol(nombre: String) -> bool:
	return nombre in ALCOHOLES

static func color_de(nombre: String) -> Color:
	return COLOR.get(nombre, Color(0.6, 0.6, 0.6))

# Crea una bebida concreta para un cliente a partir de una receta, con una posible
# variante ("cargado", "suave", "sin_hielo", "con_hielo", "poca_espuma", "mucha_espuma")
# o como "receta de la casa".
static func crear_bebida(receta: Dictionary, variante: String, de_la_casa: bool) -> Dictionary:
	if es_cerveza(receta):
		var espuma := ESPUMA_NORMAL
		if variante == "poca_espuma": espuma = 0.05
		elif variante == "mucha_espuma": espuma = 0.2
		else: variante = ""
		return {
			"id": receta.id, "tipo": "cerveza", "nombre": receta.nombre, "frase": receta.frase,
			"cerveza": receta.cerveza, "vaso": receta.vaso, "precio": receta.precio, "espuma": espuma,
			"ingredientes": {}, "hielo": false, "adorno": "",
			"variante": variante, "de_la_casa": false, "servida": false, "calidad": 0.0,
		}
	var ing: Dictionary = receta.ingredientes.duplicate()
	var hielo: bool = receta.hielo
	var precio: float = receta.precio
	if variante == "cargado" or variante == "suave":
		var alcohol := ""
		var mezcla := ""
		for n in ing:
			if es_alcohol(n):
				if alcohol == "" or ing[n] > ing[alcohol]: alcohol = n
			elif mezcla == "" or ing[n] > ing[mezcla]:
				mezcla = n
		if alcohol != "" and mezcla != "":
			var paso := 0.1 if variante == "cargado" else -0.1
			ing[alcohol] = snappedf(ing[alcohol] + paso, 0.01)
			ing[mezcla] = snappedf(ing[mezcla] - paso, 0.01)
			if variante == "cargado": precio += 1.0
		else:
			variante = ""
	elif variante == "sin_hielo":
		hielo = false
	elif variante == "con_hielo":
		hielo = true
	return {
		"id": receta.id, "tipo": "copa", "nombre": receta.nombre, "frase": receta.frase,
		"ingredientes": ing, "hielo": hielo, "adorno": receta.get("adorno", ""), "vaso": receta.vaso, "precio": precio,
		"variante": variante, "de_la_casa": de_la_casa and variante == "",
		"servida": false, "calidad": 0.0,
	}

# Qué variantes tienen sentido para una receta
static func variantes_posibles(receta: Dictionary) -> Array:
	if es_cerveza(receta):
		return ["poca_espuma", "mucha_espuma"]
	if receta.vaso == "Chupito":
		return []
	var v: Array = []
	if receta.ingredientes.size() > 1:
		v.append_array(["cargado", "suave"])
	v.append("sin_hielo" if receta.hielo else "con_hielo")
	return v

static func texto_variante(variante: String) -> String:
	match variante:
		"cargado": return "bien cargadito"
		"suave": return "suavecito"
		"sin_hielo": return "sin hielo"
		"con_hielo": return "con hielo"
		"poca_espuma": return "con poca espuma"
		"mucha_espuma": return "con mucha espuma"
	return ""

# Puntuación de una copa: 1.0 = perfecta. Error = diferencias de cada bebida + penalizaciones.
const PENALIZACION_HIELO := 0.2
const PENALIZACION_VASO := 0.2
const PENALIZACION_ADORNO := 0.15
static func calidad(bebida: Dictionary, servido: Dictionary, hielo: bool, vaso: String, adorno: String = "") -> float:
	if es_cerveza(bebida):
		return 0.0   # una cerveza no se hace en el vaso de las copas
	var ing: Dictionary = bebida.ingredientes
	var nombres: Array = ing.keys()
	for n in servido:
		if not n in nombres: nombres.append(n)
	var error := 0.0
	for n in nombres:
		error += absf(servido.get(n, 0.0) - ing.get(n, 0.0))
	if hielo != bebida.hielo: error += PENALIZACION_HIELO
	if vaso != bebida.vaso: error += PENALIZACION_VASO
	if adorno != bebida.get("adorno", ""): error += PENALIZACION_ADORNO
	return clampf(1.0 - error, 0.0, 1.0)

# Puntuación de una cerveza: cerveza correcta, vaso correcto, líquido y espuma en su sitio
static func objetivo_liquido(bebida: Dictionary) -> float:
	return CERVEZA_LIQUIDO + ESPUMA_NORMAL - bebida.espuma

static func calidad_cerveza(bebida: Dictionary, cerveza: String, vaso: String, liquido: float, espuma: float) -> float:
	if not es_cerveza(bebida):
		return 0.0
	var error := 0.0
	error += 2.5 * maxf(0.0, absf(liquido - objetivo_liquido(bebida)) - 0.03)
	error += 3.0 * maxf(0.0, absf(espuma - bebida.espuma) - 0.03)
	if cerveza != bebida.cerveza: error += 0.4
	if vaso != bebida.vaso: error += PENALIZACION_VASO
	return clampf(1.0 - error, 0.0, 1.0)

# Texto corto de una receta (recetario, novedades, guía)
static func descripcion(r: Dictionary) -> String:
	if es_cerveza(r):
		return "En el grifo: %s · %s · dos dedos de espuma" % [r.cerveza.to_lower(), r.vaso]
	var partes := PackedStringArray()
	for n in r.ingredientes:
		partes.append("%d%% %s" % [roundi(r.ingredientes[n] * 100), n])
	var extra := [r.vaso, "con hielo" if r.hielo else "sin hielo"]
	if r.get("adorno", "") != "":
		extra.append(r.adorno.to_lower())
	return ", ".join(partes) + " · " + " · ".join(PackedStringArray(extra))

# Recetas de la carta que llevan este ingrediente / adorno / cerveza
static func que_lo_usan(nombre: String, noche: int = 99) -> Array:
	var v: Array = []
	for r in disponibles(noche):
		if r.get("ingredientes", {}).has(nombre) or r.get("adorno", "") == nombre or r.get("cerveza", "") == nombre:
			v.append(r.nombre)
	return v

static func euros(x: float) -> String:
	return ("%.2f €" % x).replace(".", ",")
