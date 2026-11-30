extends Control
## Un cliente (o un grupo) al otro lado de la barra.
## Sabe cómo es, qué pide, cuánta paciencia le queda y cómo reacciona.
## No sabe nada de cómo se sirve ni de cómo se cobra: eso lo hace el minijuego.

signal pulsado(cliente)
signal se_fue(cliente, enfadado: bool)
signal aceitunas_recibidas(cliente)

const ANCHO := 240.0
const ALTO := 270.0

# Lo rellena el minijuego antes de añadirlo a la escena
var tipo := "solo"            # solo, doble, grupo, vip
var pedido: Array = []        # bebidas creadas con Recetas.crear_bebida
var paciencia_max := 45.0
var plaza := 0
var aceitunas_pedidas := false   # algunos piden también unas aceitunas
var aceitunas_dadas := false

var paciencia := 45.0
var estado := "llegando"      # llegando, esperando, contento, yendose
var seleccionado := false
var aviso_prisa_dado := false
var tiempo_bocadillo := 0.0   # si > 0, al acabarse el bocadillo vuelve al resumen del pedido

var caras: Array = []
var bocadillo: PanelContainer
var texto: Label
var cola: Polygon2D
var barra: ProgressBar
var relleno_barra: StyleBoxFlat
var insignia: Label
var brillo: TextureRect

# ---------- Aspecto ----------
const PIELES := [Color8(255, 224, 196), Color8(241, 194, 156), Color8(214, 160, 120), Color8(176, 120, 84), Color8(122, 82, 56), Color8(88, 60, 42)]
const PELOS := [Color8(30, 24, 22), Color8(70, 45, 30), Color8(120, 80, 45), Color8(205, 165, 95), Color8(165, 65, 40), Color8(225, 225, 230), Color8(230, 90, 170), Color8(80, 160, 230)]
const ROPAS := [Color8(225, 60, 95), Color8(60, 120, 225), Color8(40, 180, 140), Color8(245, 200, 70), Color8(135, 70, 205), Color8(45, 45, 55), Color8(240, 240, 240), Color8(250, 130, 60)]
const ESTILOS := ["camiseta", "camisa", "chaqueta", "sudadera", "tirantes"]
const PEINADOS := ["corto", "largo", "coleta", "rizado", "cresta", "mono", "gorra", "calvo"]
static var cache := {}

static func tex(nombre: String) -> Texture2D:
	if not cache.has(nombre):
		var ruta := "res://minijuegos/copas/assets/clientes/%s.png" % nombre
		cache[nombre] = load(ruta) if ResourceLoader.exists(ruta) else null
	return cache[nombre]

# ---------- Frases ----------
const SALUDOS := ["¡Buenas! ", "Ey, ", "Hola, ", "Perdona, ", "Oye, jefe, ", "¡Qué pasa! ", "", "Buenas noches, "]
const PIDE_SOLO := ["¿me pones {x}?", "ponme {x}, porfa.", "me apetece {x}.", "¿me haces {x}?", "{x}, cuando puedas.", "quiero {x}."]
const PIDE_DOBLE := ["ponme {x}... y para mi colega, {y}.", "¿me pones {x}? Y {y} para mi amiga, que está bailando.", "dos cosas: {x} y {y}."]
const PIDE_GRUPO := ["¡Somos {n}! Pues... {lista}.", "ronda para la peña: {lista}.", "venimos de cumple: {lista}, porfa."]
const PIDE_VIP := ["Rapidito, que tengo reservado: {lista}.", "Soy VIP, ¿eh? {lista}. Y que esté perfecto.", "{lista}. Y no me hagas esperar."]
const DE_LA_CASA := [" Como lo hacéis aquí.", " La receta de la casa.", " Como siempre."]
const PRISA := ["¿Para hoy?", "Ejem... sigo aquí.", "¿Me vas a poner algo o qué?", "Que se me pasa la noche..."]
const SE_VA := ["Paso, me voy a otro bar.", "Tardas más que el DJ. Adiós.", "Me piro. Vaya servicio...", "Nada, me voy a la pista sin beber."]
const MUY_BIEN := ["¡Buah, está buenísima! Eres un máquina.", "Uff, qué rica. ¡Así sí!", "Perfecta, justo como la quería. ¡Gracias!"]
const BIEN := ["Gracias.", "Vale, muchas gracias.", "Está bien, gracias."]
const REGULAR := ["Mmm... no me gusta mucho. No te la vuelvo a pedir.", "Pues no está muy allá... la próxima pido otra cosa.", "Meh. Esta no la repito."]
const MAL := ["¿Pero esto qué es? Es una mierda.", "Puaj, esto es una mierda. Devuélveme el dinero.", "Madre mía... qué mierda me has puesto."]
const NUMEROS := {2: "dos", 3: "tres", 4: "cuatro"}
const PIDE_ACEITUNAS := [" Y unas aceitunas, porfa.", " ¿Me pones aceitunas también?", " Y algo de picar... ¿aceitunas?"]
const GRACIAS_ACEITUNAS := ["¡Gracias por las aceitunas!", "Mmm, aceitunitas. ¡Gracias!", "¡Qué detalle!"]

func _ready() -> void:
	size = Vector2(ANCHO, ALTO)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	paciencia = paciencia_max
	# Brillo de selección detrás
	brillo = TextureRect.new()
	brillo.texture = load("res://minijuegos/copas/assets/ui/brillo.png")
	brillo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	brillo.size = Vector2(320, 300)
	brillo.position = Vector2(ANCHO / 2 - 160, 10)
	brillo.modulate = Color(PartidaBarra.ROSA, 0.6)
	brillo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brillo.visible = false
	add_child(brillo)
	crear_personas()
	crear_barra()
	crear_bocadillo()
	gui_input.connect(_on_gui_input)
	mouse_entered.connect(func(): modulate = Color(1.12, 1.12, 1.12) if estado != "yendose" else modulate)
	mouse_exited.connect(func(): modulate = Color.WHITE if estado != "yendose" else modulate)

# ---------- Construcción ----------

func crear_personas() -> void:
	var n := 1
	if tipo == "grupo":
		n = pedido.size()
	var escala := 1.0 if n == 1 else 0.8
	var desplaz: Array = [0.0]
	if n == 2: desplaz = [-48.0, 48.0]
	if n == 3: desplaz = [-74.0, 74.0, 0.0]   # el del centro, el último: queda delante
	for i in n:
		var p := Control.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.size = Vector2(200, 270) * escala
		p.position = Vector2(ANCHO / 2 - 100 * escala + desplaz[i], ALTO - 270 * escala)
		add_child(p)
		vestir(p, tipo == "vip")

func vestir(p: Control, vip: bool) -> void:
	var estilo: String = "chaqueta" if vip else ESTILOS.pick_random()
	var peinado: String = PEINADOS.pick_random()
	var piel: Color = PIELES.pick_random()
	var pelo: Color = PELOS.pick_random()
	var ropa: Color = Color8(30, 30, 35) if vip else ROPAS.pick_random()
	var barba := peinado in ["corto", "calvo", "cresta", "gorra", "rizado"] and randf() < 0.35
	var capas: Array = [["pelo_%s_detras" % peinado, pelo], ["piel", piel]]
	if estilo == "tirantes":
		capas.append(["piel_hombros", piel])
	capas.append_array([["ropa_" + estilo, ropa], ["ropa_%s_extra" % estilo, Color.WHITE], ["manos", piel], ["cara_neutral", Color.WHITE]])
	if barba:
		capas.append(["barba", pelo])
	capas.append(["pelo_" + peinado, pelo])
	if vip:
		capas.append_array([["gafas", Color.WHITE], ["cadena", Color.WHITE]])
	for c in capas:
		var t := tex(c[0])
		if t == null:
			continue
		var r := TextureRect.new()
		r.texture = t
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.size = p.size
		r.self_modulate = c[1]
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(r)
		if c[0] == "cara_neutral":
			caras.append(r)

func crear_barra() -> void:
	barra = ProgressBar.new()
	barra.show_percentage = false
	barra.max_value = 1.0
	barra.value = 1.0
	barra.position = Vector2(ANCHO / 2 - 55, 22)
	barra.size = Vector2(110, 10)
	barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	relleno_barra = PartidaBarra.caja(Color(0.3, 0.95, 0.5), Color(0, 0, 0, 0), 5, 0, 0)
	barra.add_theme_stylebox_override("fill", relleno_barra)
	add_child(barra)
	insignia = PartidaBarra.etiqueta("", 17, true, Color.WHITE, 6)
	insignia.position = Vector2(ANCHO / 2 - 55, 34)
	insignia.size = Vector2(110, 20)
	insignia.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(insignia)
	actualizar_insignia()

func actualizar_insignia() -> void:
	var t := "%d" % (plaza + 1)
	match tipo:
		"vip": t += " · VIP"
		"grupo": t += " · Grupo"
		"doble": t += " · x2"
	insignia.text = t
	insignia.add_theme_color_override("font_color", Color(1, 0.85, 0.3) if tipo == "vip" else (PartidaBarra.ROSA if seleccionado else Color.WHITE))

func crear_bocadillo() -> void:
	bocadillo = PanelContainer.new()
	var estilo := PartidaBarra.caja(Color(0.99, 0.97, 1.0, 0.97), Color(PartidaBarra.ROSA, 0.9), 16, 3, 10)
	estilo.content_margin_left = 14
	estilo.content_margin_right = 14
	estilo.shadow_color = Color(0, 0, 0, 0.35)
	estilo.shadow_size = 6
	bocadillo.add_theme_stylebox_override("panel", estilo)
	bocadillo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texto = Label.new()
	texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texto.custom_minimum_size = Vector2(236, 0)
	texto.add_theme_color_override("font_color", Color(0.12, 0.05, 0.15))
	texto.add_theme_font_size_override("font_size", 18)
	texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bocadillo.add_child(texto)
	add_child(bocadillo)
	cola = Polygon2D.new()
	cola.color = Color(0.99, 0.97, 1.0, 0.97)
	cola.polygon = PackedVector2Array([Vector2(ANCHO / 2 - 12, 8), Vector2(ANCHO / 2 + 12, 8), Vector2(ANCHO / 2, 20)])
	add_child(cola)

# ---------- Hablar ----------

func decir(frase: String, segundos: float = 0.0) -> void:
	texto.text = frase
	tiempo_bocadillo = segundos
	bocadillo.reset_size()
	ajustar_bocadillo.call_deferred()

func ajustar_bocadillo() -> void:
	# Si la frase es larga, bocadillo algo más ancho y letra más pequeña (para no meterse bajo la barra de arriba)
	for medida in [[236, 18], [262, 16], [284, 15]]:
		texto.custom_minimum_size.x = medida[0]
		texto.add_theme_font_size_override("font_size", medida[1])
		bocadillo.reset_size()
		if global_position.y + 10 - bocadillo.get_combined_minimum_size().y >= 68:
			break
	bocadillo.reset_size()
	var w := bocadillo.size.x
	var h := bocadillo.size.y
	var x := ANCHO / 2 - w / 2
	# que no se salga de la pantalla
	var gx := global_position.x + x
	if gx < 8: x += 8 - gx
	if gx + w > 1912: x -= gx + w - 1912
	bocadillo.position = Vector2(x, 10 - h)

func texto_resumen() -> String:
	var orden: Array = []
	var cuantas := {}
	for b in pedido:
		if not b.servida:
			var t: String = b.nombre + (" (" + Recetas.texto_variante(b.variante) + ")" if b.variante != "" else "")
			if not cuantas.has(t): orden.append(t)
			cuantas[t] = cuantas.get(t, 0) + 1
	var faltan := PackedStringArray()
	for t in orden:
		faltan.append(t if cuantas[t] == 1 else "%d× %s" % [cuantas[t], t])
	if aceitunas_pedidas and not aceitunas_dadas:
		faltan.append("aceitunas")
	if faltan.is_empty():
		return "¡Salud!"
	var total := 0
	for k in cuantas: total += cuantas[k]
	return ("Espero: " if total <= 1 else "Esperamos: ") + ", ".join(faltan)

static func mayuscula_inicial(frase: String) -> String:
	for i in frase.length():
		var c: String = frase[i]
		if c.to_upper() != c.to_lower():
			return frase.substr(0, i) + c.to_upper() + frase.substr(i + 1)
	return frase

static func lista_natural(cosas: Array) -> String:
	if cosas.size() == 1:
		return cosas[0]
	return ", ".join(PackedStringArray(cosas.slice(0, cosas.size() - 1))) + " y " + cosas[-1]

func frase_bebida(b: Dictionary) -> String:
	var f: String = b.frase
	if b.variante != "":
		f += " " + Recetas.texto_variante(b.variante)
	return f

# Junta las bebidas iguales: "tres chupitos de Jäger"
func cosas_pedidas() -> Array:
	var orden: Array = []
	var cuantas := {}
	for b in pedido:
		var clave: String = frase_bebida(b)
		if not cuantas.has(clave):
			orden.append(b)
		cuantas[clave] = cuantas.get(clave, 0) + 1
	var cosas: Array = []
	for b in orden:
		var n: int = cuantas[frase_bebida(b)]
		if n == 1:
			cosas.append(frase_bebida(b))
		else:
			var f: String = NUMEROS.get(n, str(n)) + " " + Recetas.PLURAL.get(b.id, b.nombre)
			if b.variante != "":
				f += " " + Recetas.texto_variante(b.variante)
			cosas.append(f)
	return cosas

func frase_pedido() -> String:
	var cosas: Array = cosas_pedidas()
	if pedido.size() == 2 and cosas.size() == 1 and tipo == "doble":
		cosas = [cosas[0], ""]
	var saludo: String = SALUDOS.pick_random()
	var cuerpo := ""
	match tipo:
		"doble":
			if cosas[1] == "":
				cuerpo = "ponme %s, que somos dos." % cosas[0]
			else:
				cuerpo = PIDE_DOBLE.pick_random().replace("{x}", cosas[0]).replace("{y}", cosas[1])
		"grupo":
			cuerpo = PIDE_GRUPO.pick_random().replace("{n}", NUMEROS.get(cosas.size(), str(cosas.size()))).replace("{lista}", lista_natural(cosas))
			saludo = ""
		"vip":
			cuerpo = PIDE_VIP.pick_random().replace("{lista}", lista_natural(cosas))
			saludo = ""
		_:
			cuerpo = PIDE_SOLO.pick_random().replace("{x}", cosas[0])
	if saludo == "" or saludo.ends_with("! "):
		cuerpo = mayuscula_inicial(cuerpo)
	var frase := saludo + cuerpo
	if pedido.any(func(b): return b.de_la_casa) and tipo != "grupo":
		frase += DE_LA_CASA.pick_random()
	if aceitunas_pedidas:
		frase += PIDE_ACEITUNAS.pick_random()
	return frase

# ---------- Ciclo de vida ----------

func llegar() -> void:
	var destino := position
	position.y += 50
	modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "position", destino, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 1.0, 0.35)
	tw.chain().tween_callback(func(): estado = "esperando")
	decir(frase_pedido(), 7.0)
	SonidoBarra.tocar("llegada", -6.0)

func _process(delta: float) -> void:
	if tiempo_bocadillo > 0.0:
		tiempo_bocadillo -= delta
		if tiempo_bocadillo <= 0.0 and estado == "esperando":
			decir(texto_resumen())
	if estado != "esperando":
		return
	paciencia -= delta
	var f := clampf(paciencia / paciencia_max, 0.0, 1.0)
	barra.value = f
	relleno_barra.bg_color = Color(0.3, 0.95, 0.5) if f > 0.5 else (Color(1, 0.8, 0.2) if f > 0.25 else Color(1, 0.3, 0.3))
	if tiempo_bocadillo <= 0.0:   # mientras reacciona a una copa, mantiene su cara
		poner_cara("neutral" if f > 0.5 else ("impaciente" if f > 0.2 else "enfadado"))
	if f < 0.3 and not aviso_prisa_dado:
		aviso_prisa_dado = true
		decir(PRISA.pick_random(), 3.0)
	if paciencia <= 0.0:
		decir(SE_VA.pick_random())
		irse(true)

func poner_cara(nombre: String) -> void:
	var t := tex("cara_" + nombre)
	for c in caras:
		c.texture = t

func seleccionar(si: bool) -> void:
	seleccionado = si
	brillo.visible = si
	actualizar_insignia()

func bebida_actual() -> Dictionary:
	for b in pedido:
		if not b.servida:
			return b
	return {}

func bebidas_servidas() -> Array:
	return pedido.filter(func(b): return b.servida)

func fraccion_paciencia() -> float:
	return clampf(paciencia / paciencia_max, 0.0, 1.0)

func pendientes() -> Array:
	return pedido.filter(func(b): return not b.servida)

# Le llega una bebida (b: cuál de las que pidió). Devuelve true si ya tiene todo lo que pidió.
func recibir(calidad: float, b: Dictionary = {}) -> bool:
	if b.is_empty():
		b = bebida_actual()
	b.servida = true
	b.calidad = calidad
	var frase := ""
	if calidad > 0.9:
		frase = MUY_BIEN.pick_random(); poner_cara("encantado")
	elif calidad >= 0.75:
		frase = BIEN.pick_random(); poner_cara("feliz")
	elif calidad >= 0.5:
		frase = REGULAR.pick_random(); poner_cara("impaciente")
	else:
		frase = MAL.pick_random(); poner_cara("enfadado")
	var terminado := bebida_actual().is_empty()
	if terminado:
		estado = "contento"
		decir(frase)
		get_tree().create_timer(2.6).timeout.connect(irse.bind(false))
	else:
		paciencia = minf(paciencia_max, paciencia + 12.0)   # recibir una copa les calma un poco
		decir(frase, 3.0)
	return terminado

func irse(enfadado: bool) -> void:
	if estado == "yendose":
		return
	estado = "yendose"
	if enfadado:
		poner_cara("enfadado")
	var tw := create_tween().set_parallel(true)
	tw.tween_interval(1.2 if enfadado else 0.0)
	tw.chain().tween_property(self, "modulate:a", 0.0, 0.6)
	tw.parallel().tween_property(self, "position:y", position.y + 40, 0.6)
	tw.chain().tween_callback(func():
		se_fue.emit(self, enfadado)
		queue_free())

# ---------- Aceitunas (se arrastran desde la bandeja) ----------

func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("tapa") and estado == "esperando" and not aceitunas_dadas

func _drop_data(_at_position: Vector2, _data: Variant) -> void:
	aceitunas_dadas = true
	paciencia = minf(paciencia_max, paciencia + (12.0 if aceitunas_pedidas else 15.0))
	aviso_prisa_dado = false
	poner_cara("feliz")
	decir(GRACIAS_ACEITUNAS.pick_random(), 2.5)
	aceitunas_recibidas.emit(self)

func _on_gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		pulsado.emit(self)
