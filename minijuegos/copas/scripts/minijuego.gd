extends Control
## El turno de noche en la barra: llegan clientes, preparas sus copas, cobras y, al cerrar,
## ves el resumen y vas a la tienda. Aquí se coordina todo; cada pieza hace lo suyo:
##   vaso.gd (dibujar el vaso) · medidor.gd (el chorro) · cliente.gd (los clientes)
##   grifo.gd (el grifo de cerveza, con su propia mecánica) · guia.gd (la guía de la barra)
##   comanda.gd / hud.gd / recetario.gd / pantallas.gd (la interfaz) · recetas.gd (la carta)

## Para el juego grande de la discoteca:
##   var barra = preload("res://minijuegos/copas/scenes/minijuego_copas.tscn").instantiate()
##   barra.dificultad = 3                      # la "noche" que toca (0 = según el progreso guardado)
##   barra.terminado.connect(_on_barra_terminada)
##   add_child(barra)
## Al pulsar "Volver a la discoteca" se emite "terminado" con el resultado y el juego grande
## decide qué hacer (normalmente, quitar el minijuego con queue_free()).
signal terminado(resultado: Dictionary)

## Dificultad de esta sesión (1, 2, 3...). 0 = la que toque según el progreso guardado.
@export var dificultad: int = 0
## Hora (en minutos, 02:00 = 26*60) a la que empieza el turno: el mapa la pone. La barra cierra a las 05:00.
var hora_inicio: int = 23 * 60

var integrado := false   # true si lo ha abierto el juego grande; false si se ejecuta solo (pruebas)

const Cliente = preload("res://minijuegos/copas/scripts/cliente.gd")
const Hud = preload("res://minijuegos/copas/scripts/hud.gd")
const Comanda = preload("res://minijuegos/copas/scripts/comanda.gd")
const Recetario = preload("res://minijuegos/copas/scripts/recetario.gd")
const Pantallas = preload("res://minijuegos/copas/scripts/pantallas.gd")
const Grifo = preload("res://minijuegos/copas/scripts/grifo.gd")

const DURACION := 180.0            # segundos reales que dura el turno (en la discoteca, de 02:00 a 05:00)
const PLAZAS_X := [160.0, 445.0, 1110.0, 1385.0]   # centro de cada sitio de la barra
const Y_CLIENTES := 165.0
const LIMITE := 1.0                # el vaso entero = 100%
const ALTO_BOTELLA_BARRA := 130.0
const INCLINACION := 35.0
const COSTE_VASO := 3.0            # lo que cuesta tirar un vaso lleno (o derramarlo)
const COSTE_CERVEZA := 1.5         # lo mismo con la cerveza
const PRECIO_ACEITUNAS := 2.0      # si las piden, se cobran
const COSTE_ACEITUNAS := 0.5       # si se las regalas a alguien para que espere más
const HAPPY_INICIO := 75.0         # happy hour (desde la noche 2)
const HAPPY_FIN := 105.0

@onready var vaso = $Vaso
@onready var medidor = $Medidor
@onready var botella_servida: TextureRect = $BotellaServida
@onready var capa_clientes: Control = $Clientes
@onready var nombre_vaso: Label = $NombreVaso

var hud
var comanda
var recetario
var pantallas
var grifo
var capa_flotantes: Control
var pista_panel: PanelContainer
var pista: Label
var lectura: Label        # % en directo (mejora "Vaso medidor")

# Estado de la noche
var t := 0.0
var en_marcha := false
var abierto := false
var proxima_llegada := 1.5
var clientes: Array = [null, null, null, null]   # uno por sitio de la barra
var seleccionado = null
var racha := 0
var happy := false
var st: Dictionary = {}
var t_pista := 0.0
var t_pista_temporal := 0.0

# Estado del vaso
var contenido: Array = []          # chorros: {nombre, tipo, color, cantidad}
var tiene_hielo := false
var adorno := ""                   # rodaja que lleva el vaso
var bebida_actual: Dictionary = {}
var fuente_en_uso = null           # botella o lata que se está sirviendo
var centro_botella: Vector2

func _ready() -> void:
	theme = PartidaBarra.tema
	integrado = get_parent() != get_tree().root
	if dificultad > 0:
		PartidaBarra.noche = dificultad
	# Interfaz (creada por código, por encima del juego)
	hud = Hud.new(); add_child(hud)
	comanda = Comanda.new(); add_child(comanda)
	grifo = Grifo.new(); add_child(grifo)
	recetario = Recetario.new(); add_child(recetario)
	capa_flotantes = Control.new()
	capa_flotantes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(capa_flotantes)
	crear_pista()
	lectura = PartidaBarra.etiqueta("", 24, true, Color(0.4, 1, 0.6), 8)
	lectura.visible = false
	add_child(lectura)
	pantallas = Pantallas.new(); pantallas.integrado = integrado; add_child(pantallas)
	# Señales
	hud.recetario_pulsado.connect(alternar_recetario)
	hud.pausa_pulsada.connect(pausar)
	hud.guia_pulsada.connect(abrir_guia)
	hud.musica_pulsada.connect(func(): SonidoBarra.cambiar_musica(); hud.poner_musica(PartidaBarra.musica_activa))
	comanda.servir_pulsado.connect(servir)
	comanda.tirar_pulsado.connect(tirar)
	recetario.cerrado.connect(alternar_recetario)
	grifo.servir_pulsado.connect(servir)
	grifo.tirar_pulsado.connect(tirar_cerveza)
	grifo.derramado.connect(func(c): perder(c * COSTE_CERVEZA, "Cerveza derramada", grifo.position + Vector2(60, 120)))
	grifo.cambiado.connect(refrescar_comanda)
	# Zonas de la foto que se pulsan (no se arrastran)
	crear_zona_clic("Grifo de cerveza (C)", Rect2(785, 275, 180, 155), alternar_grifo)
	crear_zona_clic("Grifo de cerveza (C)", Rect2(752, 505, 356, 70), alternar_grifo)
	crear_zona_clic("Vasos (clic para cambiar)", Rect2(0, 552, 205, 196), vaso_normal_siguiente)
	crear_zona_clic("Vasos de chupito", Rect2(1212, 578, 120, 124), elegir_vaso.bind("Chupito"))
	pantallas.empezar.connect(empezar_noche)
	pantallas.continuar.connect(func(): get_tree().paused = false)
	pantallas.siguiente_noche.connect(func(): get_tree().reload_current_scene())
	pantallas.volver.connect(volver_a_discoteca)
	pantallas.guia_cerrada.connect(func(): get_tree().paused = pausado_antes_de_guia)
	vaso.bebida_soltada.connect(_on_bebida_soltada)
	vaso.utensilio_soltado.connect(_on_utensilio_soltado)
	vaso.tipo_cambiado.connect(actualizar)
	medidor.nivel_cambiado.connect(_on_nivel_cambiado)
	medidor.cantidad_elegida.connect(_on_cantidad_elegida)
	$FlechaIzq.pressed.connect(cambiar_vaso.bind(-1))
	$FlechaDer.pressed.connect(cambiar_vaso.bind(1))
	botella_servida.gui_input.connect(_on_botella_servida_input)
	centro_botella = botella_servida.position + Vector2(botella_servida.size.x / 2.0, botella_servida.size.y)
	botella_servida.hide()
	# Noche nueva
	get_tree().paused = false
	st = {"servidas": 0, "perfectas": 0, "perdidos": 0, "calidad_sum": 0.0, "ventas": 0.0, "propinas": 0.0,
		"perdidas": 0.0, "ganado": 0.0, "mejor_nombre": "", "mejor_calidad": 0.0, "objetivo": PartidaBarra.objetivo(),
		"superada": false, "despedido": false, "estrellas": 0, "calidad_media": 0.0,
		"noche": PartidaBarra.noche, "abandonada": false}
	hud.hora_inicio = hora_inicio
	hud.poner_hora(PartidaBarra.noche, 0.0)
	hud.poner_reputacion(PartidaBarra.reputacion)
	hud.poner_musica(PartidaBarra.musica_activa)
	actualizar_dinero()
	actualizar()
	SonidoBarra.actualizar_musica()
	pantallas.mostrar_intro(PartidaBarra.noche, PartidaBarra.objetivo(), novedades(PartidaBarra.noche))

func novedades(n: int) -> Array:
	var v: Array = []
	for r in Recetas.nuevas_en(n):
		v.append("Nueva en la carta: [b]%s[/b] (%s)" % [r.nombre, Recetas.descripcion(r)])
	match n:
		1:
			v.append("Esta noche, tranquila: solo clientes de uno en uno.")
			v.append("Las [b]cañas[/b] se tiran en el grifo: haz clic en los grifos (o pulsa C).")
			v.append("¿No sabes dónde está algo? Abre la [b]guía de la barra[/b] (G).")
		2:
			v.append("Llega gente que [b]pide para dos[/b] y alguno quiere [b]aceitunas[/b]: arrastra la bandeja hasta él.")
			v.append("Los [b]chupitos[/b] van en su vaso (haz clic en los vasos de chupito) y se llenan hasta arriba.")
			v.append("Algunos piden la [b]receta de la casa[/b] sin decirte las medidas: búscala en el recetario (R).")
			v.append("[b]Happy hour[/b] a mitad de noche: más gente y propinas x1,5.")
		3:
			v.append("Llegan [b]grupos[/b]: ronda para todos (a veces, de chupitos). Si todo sale bien, bonus de ronda.")
			v.append("Llegan los [b]VIP[/b]: pagan más y dan el doble de propina... pero esperan muy poco.")
		4: v.append("Más VIP, y los grupos ya pueden ser de tres.")
	if n >= 2:
		v.append("El líquido cae un poco más rápido cada noche.")
	return v

func empezar_noche() -> void:
	en_marcha = true
	abierto = true
	t = 0.0

# Vuelve al juego grande. Si se abandona a mitad de noche, cuenta como no superada.
func volver_a_discoteca() -> void:
	get_tree().paused = false
	if en_marcha:
		en_marcha = false
		st.abandonada = true
	SonidoBarra.parar_todo()
	terminado.emit(resultado())

# Lo que recibe el juego grande al terminar
func resultado() -> Dictionary:
	return {
		"noche": st.noche,                 # dificultad jugada
		"superada": st.superada,           # si se llegó al objetivo
		"abandonada": st.abandonada,
		"despedido": st.despedido,
		"ganado": st.ganado,               # dinero de esta sesión
		"estrellas": st.estrellas,         # 0-3
		"copas": st.servidas,
		"dinero_total": PartidaBarra.dinero,
		"reputacion": PartidaBarra.reputacion,
	}

func _exit_tree() -> void:
	SonidoBarra.parar_todo()

# ---------- Bucle de la noche ----------

func _process(delta: float) -> void:
	if not en_marcha:
		return
	t += delta
	hud.poner_hora(PartidaBarra.noche, minf(t / DURACION, 1.0))
	happy = PartidaBarra.noche >= 2 and t >= HAPPY_INICIO and t < HAPPY_FIN
	if abierto and t >= DURACION:
		abierto = false
		pista_temporal("¡Última ronda! Ya no entra nadie: atiende a los que quedan.", 4.0)
	hud.poner_aviso("¡HAPPY HOUR!" if happy else ("ÚLTIMA RONDA" if not abierto else ""))
	if abierto:
		proxima_llegada -= delta
		if proxima_llegada <= 0.0:
			if plaza_libre() >= 0:
				nuevo_cliente()
				proxima_llegada = intervalo()
			else:
				proxima_llegada = 0.5
	elif clientes_vivos().is_empty():
		if medidor.activo and not medidor.sirviendo:
			cancelar_vertido()   # una botella soltada sin echar no puede bloquear el cierre
		if not medidor.activo:
			terminar_noche(false)
			return
	t_pista_temporal -= delta
	t_pista -= delta
	if t_pista <= 0.0:
		t_pista = 0.25
		actualizar_pista()
		refrescar_comanda()

func _unhandled_input(ev: InputEvent) -> void:
	if not en_marcha or get_tree().paused:
		return
	if ev.is_action_pressed("barra_servir"): servir()
	elif ev.is_action_pressed("barra_tirar"): tirar()
	elif ev.is_action_pressed("barra_recetario"): alternar_recetario()
	elif ev.is_action_pressed("barra_pausa"): pausar()
	elif ev.is_action_pressed("barra_guia"): abrir_guia()
	elif ev.is_action_pressed("barra_grifo"): alternar_grifo()
	elif ev.is_action_pressed("barra_vaso_ant") and not grifo.visible: cambiar_vaso(-1)
	elif ev.is_action_pressed("barra_vaso_sig") and not grifo.visible: cambiar_vaso(1)
	elif ev.is_action_pressed("barra_musica"):
		SonidoBarra.cambiar_musica(); hud.poner_musica(PartidaBarra.musica_activa)
	else:
		for i in 4:
			if ev.is_action_pressed("barra_cliente_%d" % (i + 1)) and clientes[i] != null:
				seleccionar(clientes[i])

func pausar() -> void:
	if not en_marcha:
		return
	SonidoBarra.parar_vertido()
	get_tree().paused = true
	pantallas.mostrar_pausa()

var pausado_antes_de_guia := false

func abrir_guia() -> void:
	if pantallas.visible or not en_marcha:
		return
	SonidoBarra.parar_vertido()
	pausado_antes_de_guia = get_tree().paused
	get_tree().paused = true
	pantallas.mostrar_guia()

func alternar_grifo() -> void:
	if not en_marcha:
		return
	if grifo.visible:
		grifo.cerrar()
		return
	if medidor.activo:
		if medidor.sirviendo:
			return
		cancelar_vertido()
	recetario.visible = false
	grifo.abrir()
	refrescar_comanda()

func alternar_recetario() -> void:
	if recetario.visible:
		recetario.visible = false
	else:
		recetario.mostrar(PartidaBarra.noche)

# ---------- Clientes ----------

func plaza_libre() -> int:
	var libres: Array = []
	for i in PartidaBarra.plazas():
		if clientes[i] == null:
			libres.append(i)
	return libres.pick_random() if not libres.is_empty() else -1

func clientes_vivos() -> Array:
	return clientes.filter(func(c): return c != null and is_instance_valid(c))

func intervalo() -> float:
	var base := clampf(14.0 - 1.3 * (PartidaBarra.noche - 1), 6.5, 14.0)
	base *= 1.25 - 0.1 * PartidaBarra.reputacion   # con buena fama viene más gente
	if happy:
		base *= 0.55
	return base * randf_range(0.75, 1.25)

func elegir_tipo() -> String:
	var n := PartidaBarra.noche
	var pesos := {"solo": 1.0}
	if n >= 2: pesos = {"solo": 0.65, "doble": 0.35}
	if n >= 3: pesos = {"solo": 0.40, "doble": 0.20, "grupo": 0.25, "vip": 0.15}
	if n >= 4: pesos = {"solo": 0.35, "doble": 0.20, "grupo": 0.25, "vip": 0.20}
	var r := randf()
	for k in pesos:
		r -= pesos[k]
		if r <= 0.0:
			return k
	return "solo"

func nuevo_cliente() -> void:
	var plaza := plaza_libre()
	var tipo := elegir_tipo()
	var n := 1
	match tipo:
		"doble": n = 2
		"grupo": n = 3 if (PartidaBarra.noche >= 4 and randf() < 0.5) else 2
		"vip": n = 2 if (PartidaBarra.noche >= 5 and randf() < 0.4) else 1
	var prob_casa: float = [0.0, 0.0, 0.25, 0.4, 0.5][mini(PartidaBarra.noche, 4)]
	var prob_variante := 0.15 if PartidaBarra.noche == 1 else 0.3
	var pedido: Array = []
	var ronda_chupitos: Dictionary = {}
	if tipo == "grupo" and randf() < 0.3:
		ronda_chupitos = Recetas.al_azar(PartidaBarra.noche, true)
	for i in n:
		var receta: Dictionary = ronda_chupitos if not ronda_chupitos.is_empty() else Recetas.al_azar(PartidaBarra.noche)
		var de_la_casa: bool = randf() < prob_casa and receta.get("ingredientes", {}).size() > 1   # cañas, chupitos y agua no tienen "receta de la casa"
		var variante := ""
		var posibles := Recetas.variantes_posibles(receta)
		if not de_la_casa and not posibles.is_empty() and randf() < prob_variante:
			variante = posibles.pick_random()
		pedido.append(Recetas.crear_bebida(receta, variante, de_la_casa))
	var paciencia := 50.0
	match tipo:
		"doble": paciencia = 75.0
		"grupo": paciencia = 55.0 + 25.0 * n
		"vip": paciencia = 35.0 + 15.0 * (n - 1)
	if PartidaBarra.noche == 1:
		paciencia *= 1.25
	var c = Cliente.new()
	c.tipo = tipo
	c.pedido = pedido
	c.paciencia_max = paciencia * PartidaBarra.mult_paciencia()
	c.plaza = plaza
	c.aceitunas_pedidas = PartidaBarra.noche >= 2 and tipo in ["solo", "doble"] and randf() < 0.2
	c.position = Vector2(PLAZAS_X[plaza] - Cliente.ANCHO / 2.0, Y_CLIENTES)
	capa_clientes.add_child(c)
	c.pulsado.connect(seleccionar)
	c.se_fue.connect(_on_cliente_se_fue)
	c.aceitunas_recibidas.connect(_on_aceitunas)
	clientes[plaza] = c
	c.llegar()
	if seleccionado == null:
		seleccionar(c)

func seleccionar(c) -> void:
	if c == null or not is_instance_valid(c) or c.estado == "yendose":
		return
	if seleccionado != null and is_instance_valid(seleccionado):
		seleccionado.seleccionar(false)
	seleccionado = c
	c.seleccionar(true)
	SonidoBarra.tocar("seleccion", -12.0)
	refrescar_comanda()

func mas_urgente(excepto = null):
	var mejor = null
	for c in clientes_vivos():
		if c == excepto or c.estado == "yendose" or c.pendientes().is_empty():
			continue
		if mejor == null or c.fraccion_paciencia() < mejor.fraccion_paciencia():
			mejor = c
	return mejor

func _on_cliente_se_fue(c, enfadado: bool) -> void:
	clientes[c.plaza] = null
	if enfadado:
		st.perdidos += 1
		racha = 0
		hud.poner_racha(racha)
		flotante("¡Se ha ido sin beber!", c.position + Vector2(20, 120), Color(1, 0.4, 0.4))
		SonidoBarra.tocar("error", -4.0)
		cambiar_reputacion(-0.35 * (2.0 if c.tipo == "vip" else 1.0))
	elif c.aceitunas_pedidas and not c.aceitunas_dadas:
		flotante("«¿Y mis aceitunas?»", c.position + Vector2(20, 120), Color(1, 0.8, 0.4))
		cambiar_reputacion(-0.05)
	if seleccionado == c:
		seleccionado = null
		seleccionar(mas_urgente(c))
	refrescar_comanda()

func _on_aceitunas(c) -> void:
	SonidoBarra.tocar("seleccion", -6.0)
	if c.aceitunas_pedidas:
		ganar(PRECIO_ACEITUNAS, 0.0)
		cambiar_reputacion(0.03)
		flotante("Aceitunas +" + Recetas.euros(PRECIO_ACEITUNAS), c.position + Vector2(30, 120), Color(1, 0.88, 0.4), 22)
		SonidoBarra.tocar("caja", -8.0)
	else:
		perder(COSTE_ACEITUNAS, "Aceitunas de regalo", c.position + Vector2(10, 120))
		flotante("¡Esperará un poco más!", c.position + Vector2(10, 80), Color(0.6, 0.9, 1), 20)
	refrescar_comanda()

# Qué bebida de su pedido estás preparando ahora mismo para este cliente:
# con el grifo abierto, su cerveza; si no, la copa que mejor encaja con lo que hay en el vaso.
func bebida_foco(c) -> Dictionary:
	if c == null or not is_instance_valid(c):
		return {}
	var pend: Array = c.pendientes()
	if pend.is_empty():
		return {}
	var cervezas: Array = pend.filter(func(b): return Recetas.es_cerveza(b))
	var copas: Array = pend.filter(func(b): return not Recetas.es_cerveza(b))
	if grifo.visible and not cervezas.is_empty():
		return cervezas[0]
	if copas.is_empty():
		return cervezas[0]
	if total_servido() == 0.0 and not tiene_hielo and adorno == "":
		for b in copas:   # vaso vacío: la que va en el vaso que tienes puesto, o la primera
			if b.vaso == vaso.tipo_actual():
				return b
		return copas[0]
	var mejor: Dictionary = copas[0]
	var q_mejor := -1.0
	for b in copas:
		var q := Recetas.calidad(b, servido_por_bebida(), tiene_hielo, vaso.tipo_actual(), adorno)
		if q > q_mejor:
			q_mejor = q
			mejor = b
	return mejor

# ---------- Servir y cobrar ----------

func servir() -> void:
	if not en_marcha or medidor.activo:
		return
	var c = seleccionado
	if c == null or not is_instance_valid(c) or c.estado != "esperando":
		pista_temporal("¿Para quién es? Haz clic en un cliente.")
		SonidoBarra.tocar("error", -14.0)
		return
	if grifo.visible:
		servir_cerveza(c)
		return
	if total_servido() < 0.05 and not tiene_hielo:
		pista_temporal("El vaso está vacío.")
		return
	var b: Dictionary = bebida_foco(c)
	if b.is_empty():
		return
	if Recetas.es_cerveza(b):
		pista_temporal("Quiere %s: eso se tira en el grifo (clic en los grifos o C)." % b.nombre.to_lower(), 3.5)
		SonidoBarra.tocar("error", -14.0)
		return
	var q := Recetas.calidad(b, servido_por_bebida(), tiene_hielo, vaso.tipo_actual(), adorno)
	cobrar(c, b, q)
	animar_vaso_hacia(c)
	entregar(c, b, q)
	vaciar_vaso()
	vaso.rebote()
	SonidoBarra.tocar("vaso", -6.0)
	refrescar_comanda()

func servir_cerveza(c) -> void:
	if not grifo.hay_algo():
		pista_temporal("El vaso de cerveza está vacío: mantén ESPACIO para abrir el grifo.")
		return
	if grifo.abierto:
		return
	var b: Dictionary = bebida_foco(c)
	if b.is_empty():
		return
	if not Recetas.es_cerveza(b):
		pista_temporal("No ha pedido cerveza: quiere %s." % b.nombre)
		SonidoBarra.tocar("error", -14.0)
		return
	var q := Recetas.calidad_cerveza(b, grifo.cerveza, grifo.vaso, grifo.liquido, grifo.espuma)
	cobrar(c, b, q)
	entregar(c, b, q)
	grifo.vaciar()
	SonidoBarra.tocar("vaso", -6.0)
	refrescar_comanda()

# El cliente recibe la bebida; bonus de ronda si es un grupo que ya lo tiene todo
func entregar(c, b: Dictionary, q: float) -> void:
	var termino: bool = c.recibir(q, b)
	if termino and c.tipo == "grupo":
		var media := 0.0
		var total := 0.0
		for x in c.pedido:
			media += x.calidad / c.pedido.size()
			total += x.precio
		if media >= 0.75:
			var bonus := total * 0.15
			ganar(bonus, 0.0)
			flotante("Bonus de ronda +" + Recetas.euros(bonus), c.position + Vector2(10, 60), Color(1, 0.85, 0.3), 26)
	if termino:
		c.seleccionar(false)
		seleccionado = null
		seleccionar(mas_urgente(c))

func cobrar(c, b: Dictionary, q: float) -> void:
	var vip: bool = c.tipo == "vip"
	var precio: float = b.precio * (1.5 if vip else 1.0)
	var pago := 0.0
	var parte_propina := 0.0
	var palabra := ""
	var color := Color.WHITE
	var rep := 0.0
	if q > 0.9:
		pago = precio; parte_propina = 0.20; racha += 1; palabra = "¡PERFECTA!"; color = Color(0.4, 1, 0.6); rep = 0.12
	elif q >= 0.75:
		pago = precio; parte_propina = 0.08; racha = 0; palabra = "Bien"; color = Color(0.6, 0.9, 1); rep = 0.04
	elif q >= 0.5:
		pago = precio * 0.6; racha = 0; palabra = "Regular"; color = Color(1, 0.8, 0.3); rep = -0.10
	else:
		racha = 0; palabra = "Fatal"; color = Color(1, 0.4, 0.4); rep = -0.25
	if rep < 0 and vip:
		rep *= 2.0
	var propina: float = precio * parte_propina * PartidaBarra.mult_propina() * (0.6 + 0.16 * PartidaBarra.reputacion) * (1.0 + 0.5 * c.fraccion_paciencia())
	if q > 0.9:
		propina *= 1.0 + 0.05 * mini(racha, 10)
	if vip: propina *= 2.0
	if happy: propina *= 1.5
	ganar(pago, propina)
	st.servidas += 1
	st.calidad_sum += q
	if q > 0.9: st.perfectas += 1
	if q > st.mejor_calidad:
		st.mejor_calidad = q
		st.mejor_nombre = b.nombre
	cambiar_reputacion(rep)
	hud.poner_racha(racha)
	var pos: Vector2 = c.position + Vector2(30, 90)
	flotante("%s  %d%%" % [palabra, roundi(q * 100)], pos, color, 30)
	var dinero_txt := "+" + Recetas.euros(pago)
	if propina > 0.01:
		dinero_txt += "   propina +" + Recetas.euros(propina)
	flotante(dinero_txt if pago > 0 else "No te paga", pos + Vector2(0, 40), Color(1, 0.88, 0.4) if pago > 0 else Color(1, 0.4, 0.4), 22)
	if q > 0.9:
		SonidoBarra.tocar("exito", -4.0)
	if pago > 0:
		SonidoBarra.tocar("caja", -6.0)
		if propina > 0.01: SonidoBarra.tocar("moneda", -8.0)
	else:
		SonidoBarra.tocar("error", -4.0)

func ganar(pago: float, propina: float) -> void:
	st.ventas += pago
	st.propinas += propina
	st.ganado += pago + propina
	PartidaBarra.dinero += pago + propina
	actualizar_dinero()

func perder(cantidad: float, motivo: String, donde: Vector2 = Vector2(-1, -1)) -> void:
	if cantidad <= 0.005:
		return
	st.perdidas += cantidad
	st.ganado -= cantidad
	PartidaBarra.dinero = maxf(0.0, PartidaBarra.dinero - cantidad)
	actualizar_dinero()
	if donde.x < 0:
		donde = vaso.position + Vector2(-80, -60)
	flotante("%s  -%s" % [motivo, Recetas.euros(cantidad)], donde, Color(1, 0.5, 0.5), 20)

func actualizar_dinero() -> void:
	hud.poner_dinero(st.ganado, st.objetivo, PartidaBarra.dinero)

func cambiar_reputacion(d: float) -> void:
	PartidaBarra.reputacion = clampf(PartidaBarra.reputacion + d, 0.0, 5.0)
	hud.poner_reputacion(PartidaBarra.reputacion)
	if PartidaBarra.reputacion <= 0.0 and en_marcha:
		terminar_noche(true)

func tirar() -> void:
	if not en_marcha:
		return
	if grifo.visible and grifo.hay_algo():
		tirar_cerveza()
		return
	if medidor.activo and not medidor.sirviendo:
		cancelar_vertido()
		return
	if medidor.activo or (total_servido() <= 0.0 and not tiene_hielo and adorno == ""):
		return
	perder(total_servido() * COSTE_VASO, "Copa tirada")
	SonidoBarra.tocar("tirar", -4.0)
	vaciar_vaso()
	vaso.rebote()

func tirar_cerveza() -> void:
	if not grifo.hay_algo() or grifo.abierto:
		return
	perder((grifo.liquido + grifo.espuma * 0.3) * COSTE_CERVEZA, "Cerveza tirada", grifo.position + Vector2(60, 120))
	SonidoBarra.tocar("tirar", -4.0)
	grifo.vaciar()

func cambiar_vaso(paso: int) -> void:
	if not puede_cambiar_vaso():
		return
	vaso.cambiar_tipo(paso)
	vaso.rebote()
	SonidoBarra.tocar("vaso", -10.0)

func elegir_vaso(nombre: String) -> void:
	if vaso.tipo_actual() == nombre or not puede_cambiar_vaso():
		return
	vaso.poner_tipo(nombre)
	vaso.rebote()
	SonidoBarra.tocar("vaso", -10.0)

# Clic en los vasos normales: el siguiente que no sea de chupito
func vaso_normal_siguiente() -> void:
	if not puede_cambiar_vaso():
		return
	vaso.cambiar_tipo(1)
	if vaso.tipo_actual() == "Chupito":
		vaso.cambiar_tipo(1)
	vaso.rebote()
	SonidoBarra.tocar("vaso", -10.0)

# Cambiar de vaso tira lo que hubiera en el anterior
func puede_cambiar_vaso() -> bool:
	if not en_marcha or medidor.activo:
		return false
	if total_servido() > 0.0 or tiene_hielo or adorno != "":
		perder(total_servido() * COSTE_VASO, "Has tirado la copa")
		SonidoBarra.tocar("tirar", -6.0)
		vaciar_vaso()
	return true

func vaciar_vaso() -> void:
	contenido.clear()
	tiene_hielo = false
	adorno = ""
	actualizar()

# ---------- Preparar la copa ----------

func _on_bebida_soltada(datos: Dictionary) -> void:
	if grifo.visible:
		grifo.cerrar()
	bebida_actual = datos
	vaso.aceptando = false   # mientras se sirve no se acepta nada más
	fuente_en_uso = datos.get("fuente")
	if fuente_en_uso != null:
		mostrar_en_barra(fuente_en_uso.textura_vista())
	medidor.empezar(total_servido(), PartidaBarra.velocidad_vertido())
	# Línea de la medida objetivo (mejora "Vaso medidor")
	vaso.mostrar_guia(-1.0)
	if PartidaBarra.nivel("medidor") > 0:
		var obj := nivel_objetivo(datos.nombre)
		if obj > 0.0:
			vaso.mostrar_guia(obj)

# Hasta qué nivel del vaso habría que llegar con esta bebida (o -1 si no se sabe)
func nivel_objetivo(nombre: String) -> float:
	var b: Dictionary = bebida_foco(seleccionado)
	if b.is_empty() or not b.ingredientes.has(nombre) or (b.de_la_casa and PartidaBarra.nivel("pizarra") == 0):
		return -1.0
	var falta: float = b.ingredientes[nombre] - servido_por_bebida().get(nombre, 0.0)
	return total_servido() + maxf(0.0, falta)

func _on_utensilio_soltado(nombre: String) -> void:
	if nombre in Recetas.ADORNOS:
		if adorno == nombre:
			pista_temporal("Este vaso ya lleva %s." % nombre.to_lower())
		else:
			if adorno != "":
				pista_temporal("Cambias %s por %s." % [adorno.to_lower(), nombre.to_lower()])
			adorno = nombre
			SonidoBarra.tocar("hielo", -10.0)
		actualizar()
		return
	if nombre != "Hielo":
		return
	if tiene_hielo:
		pista_temporal("Este vaso ya tiene hielo.")
	else:
		tiene_hielo = true
		SonidoBarra.tocar("hielo", -2.0)
	actualizar()

func _on_nivel_cambiado(nivel: float) -> void:
	SonidoBarra.empezar_vertido()
	var cayendo: float = minf(nivel, LIMITE) - medidor.minimo
	var provisional: Array = contenido.duplicate()
	provisional.append({"nombre": bebida_actual.nombre, "tipo": bebida_actual.tipo, "color": bebida_actual.color, "cantidad": cayendo})
	var derrame: Color = bebida_actual.color if nivel > LIMITE else Color.TRANSPARENT
	vaso.dibujar_capas(provisional, tiene_hielo, derrame, false)   # la foto no cambia hasta soltar
	botella_servida.rotation_degrees = INCLINACION
	if PartidaBarra.nivel("medidor") > 0:
		lectura.visible = true
		lectura.text = "%d%%" % roundi(minf(nivel, LIMITE) * 100)
		lectura.position = vaso.position + Vector2(vaso.size.x + 8, vaso.y_de_nivel(minf(nivel, 1.0)) - 16)
	if nivel > LIMITE:
		pista_temporal("¡%s derramándose! Suelta ESPACIO." % bebida_actual.nombre, 0.5)

func _on_cantidad_elegida(cantidad: float) -> void:
	SonidoBarra.parar_vertido()
	guardar_botella()
	vaso.aceptando = true
	vaso.mostrar_guia(-1.0)
	lectura.visible = false
	var hueco: float = maxf(LIMITE - total_servido(), 0.0)
	if cantidad > hueco:
		perder((cantidad - hueco) * COSTE_VASO, "%s derramada" % bebida_actual.nombre)
		cantidad = hueco
	if cantidad > 0.0:
		contenido.append({"nombre": bebida_actual.nombre, "tipo": bebida_actual.tipo, "color": bebida_actual.color, "cantidad": cantidad})
	actualizar()

func cancelar_vertido() -> void:
	medidor.cancelar()
	SonidoBarra.parar_vertido()
	guardar_botella()
	vaso.aceptando = true
	vaso.mostrar_guia(-1.0)
	actualizar()

func _on_botella_servida_input(ev: InputEvent) -> void:
	# Clic en la botella de la barra antes de echar = devolverla
	if ev is InputEventMouseButton and ev.pressed and medidor.activo and not medidor.sirviendo:
		cancelar_vertido()

func mostrar_en_barra(tex: Texture2D) -> void:
	if tex == null:
		return
	botella_servida.texture = tex
	var alto := ALTO_BOTELLA_BARRA if tex.get_height() > tex.get_width() * 2.2 else 90.0   # latas y lima, más pequeñas
	var ancho: float = tex.get_width() * alto / tex.get_height()
	botella_servida.size = Vector2(ancho, alto)
	botella_servida.position = centro_botella - Vector2(ancho / 2.0, alto)
	botella_servida.pivot_offset = botella_servida.size / 2.0
	botella_servida.rotation_degrees = 0.0
	botella_servida.show()

func guardar_botella() -> void:
	botella_servida.hide()
	botella_servida.rotation_degrees = 0.0
	if fuente_en_uso != null and is_instance_valid(fuente_en_uso):
		fuente_en_uso.devolver()
	fuente_en_uso = null

# ---------- Contenido ----------

func total_servido() -> float:
	var total := 0.0
	for b in contenido:
		total += b.cantidad
	return total

func servido_por_bebida() -> Dictionary:
	var servido := {}
	for b in contenido:
		servido[b.nombre] = servido.get(b.nombre, 0.0) + b.cantidad
	return servido

func actualizar() -> void:
	vaso.adorno = adorno
	vaso.dibujar_capas(contenido, tiene_hielo)
	nombre_vaso.text = vaso.tipo_actual()
	refrescar_comanda()

func refrescar_comanda() -> void:
	var c = seleccionado if (seleccionado != null and is_instance_valid(seleccionado)) else null
	var b := bebida_foco(c)
	grifo.poner_objetivo(b)
	comanda.actualizar(c, b, servido_por_bebida(), tiene_hielo, vaso.tipo_actual(), adorno, PartidaBarra.nivel("pizarra") > 0, grifo)

# Zona de la foto que se pulsa con el ratón (grifos, vasos): se ilumina al pasar por encima
func crear_zona_clic(texto: String, rect: Rect2, accion: Callable) -> void:
	var z := Control.new()
	z.position = rect.position
	z.size = rect.size
	z.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var resalte := Panel.new()
	resalte.add_theme_stylebox_override("panel", PartidaBarra.caja(Color(PartidaBarra.ROSA, 0.10), PartidaBarra.ROSA, 10, 3, 0))
	resalte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	resalte.set_anchors_preset(Control.PRESET_FULL_RECT)
	resalte.visible = false
	z.add_child(resalte)
	var et := PartidaBarra.etiqueta(texto, 18, true, Color.WHITE, 6)
	et.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	et.position = Vector2(-80, -28)
	et.size = Vector2(rect.size.x + 160, 24)
	et.visible = false
	z.add_child(et)
	z.mouse_entered.connect(func(): resalte.visible = true; et.visible = true)
	z.mouse_exited.connect(func(): resalte.visible = false; et.visible = false)
	z.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			accion.call())
	$Ingredientes.add_child(z)

# ---------- Efectos visuales ----------

func animar_vaso_hacia(c) -> void:
	var copia := TextureRect.new()
	copia.texture = vaso.imagen.texture
	copia.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	copia.size = vaso.size
	copia.position = vaso.position
	copia.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_flotantes.add_child(copia)
	var destino: Vector2 = c.position + Vector2(Cliente.ANCHO / 2.0 - vaso.size.x / 2.0, 230 - vaso.size.y)
	var tw := create_tween()
	tw.tween_property(copia, "position", destino, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(copia, "modulate:a", 0.0, 0.5).set_delay(0.6)
	tw.tween_callback(copia.queue_free)

func flotante(texto: String, pos: Vector2, color: Color, tam: int = 24) -> void:
	var l := PartidaBarra.etiqueta(texto, tam, true, color, 8)
	l.position = pos
	capa_flotantes.add_child(l)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", pos.y - 70, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.6).set_delay(1.1)
	tw.chain().tween_callback(l.queue_free)

# ---------- Pistas ----------

func crear_pista() -> void:
	pista_panel = PanelContainer.new()
	pista_panel.add_theme_stylebox_override("panel", PartidaBarra.caja(Color(0.05, 0.02, 0.08, 0.85), Color(PartidaBarra.CIAN, 0.7), 22, 2, 10))
	pista_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pista = PartidaBarra.etiqueta("", 21, true)
	pista.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pista_panel.add_child(pista)
	pista_panel.visible = false
	add_child(pista_panel)

func pista_temporal(texto: String, segundos: float = 2.5) -> void:
	t_pista_temporal = segundos
	poner_pista(texto)

func poner_pista(texto: String) -> void:
	pista.text = texto
	pista_panel.visible = texto != ""
	pista_panel.reset_size()
	pista_panel.position = Vector2(960 - pista_panel.size.x / 2.0, 1020)

func actualizar_pista() -> void:
	if t_pista_temporal > 0.0:
		return
	if not PartidaBarra.pistas_activas:
		poner_pista("")
		return
	poner_pista(texto_pista())

func texto_pista() -> String:
	if medidor.activo:
		if medidor.sirviendo:
			return "Suelta ESPACIO para parar."
		return "Mantén ESPACIO para echar %s (clic en la botella para devolverla)." % bebida_actual.get("nombre", "")
	if clientes_vivos().is_empty():
		return "La barra está tranquila... ya vendrá gente." if abierto else ""
	if seleccionado == null or not is_instance_valid(seleccionado):
		return "Haz clic en un cliente (o pulsa 1-4) para ver qué quiere."
	var b: Dictionary = bebida_foco(seleccionado)
	if b.is_empty():
		return ""
	if Recetas.es_cerveza(b):
		return texto_pista_cerveza(b)
	if grifo.visible:
		return "Ahora quiere %s: cierra el grifo (C) y prepárala en el vaso." % b.nombre
	var oculta: bool = b.de_la_casa and PartidaBarra.nivel("pizarra") == 0
	var vacio := total_servido() == 0.0 and not tiene_hielo
	if oculta and vacio and not recetario.visible:
		return "«%s» de la casa: mira la receta en el recetario (R)." % b.nombre
	if oculta:
		return "Prepárala como dice el recetario y sirve con ENTER."
	if vaso.tipo_actual() != b.vaso and vacio:
		return "Este va en vaso %s: cámbialo con las flechas (o A / D)." % b.vaso
	var servido := servido_por_bebida()
	for n in b.ingredientes:
		if servido.get(n, 0.0) < b.ingredientes[n] - 0.03:
			if PartidaBarra.noche <= 2:
				return "Arrastra %s al vaso y mantén ESPACIO hasta la raya del %d%%." % [n, roundi((total_servido() + b.ingredientes[n] - servido.get(n, 0.0)) * 100)]
			return "Falta %s." % n
	if b.hielo and not tiene_hielo:
		return "Le falta el hielo: arrastra la cubeta de hielo al vaso."
	if b.adorno != "" and adorno != b.adorno:
		return "Le falta %s: arrástrala al vaso." % b.adorno.to_lower()
	if seleccionado.aceitunas_pedidas and not seleccionado.aceitunas_dadas and PartidaBarra.noche <= 3:
		return "¡Lista! Sirve con ENTER... y no olvides sus aceitunas (arrastra la bandeja hasta él)."
	return "¡Lista! Pulsa ENTER (o Servir) para dársela."

func texto_pista_cerveza(b: Dictionary) -> String:
	if not grifo.visible:
		return "Quiere %s: haz clic en los grifos de cerveza (o pulsa C)." % b.nombre.to_lower()
	if grifo.cerveza != b.cerveza or grifo.vaso != b.vaso:
		return "Elige cerveza %s y vaso %s en el panel del grifo." % [b.cerveza.to_lower(), b.vaso]
	if grifo.abierto:
		if grifo.angulo > 5.0 and grifo.liquido + grifo.espuma > 0.6:
			return "¡Endereza el vaso (W / ↑) para hacer la espuma!"
		return "Suelta ESPACIO cuando la espuma llegue a la raya blanca."
	if not grifo.hay_algo():
		return "Mantén ESPACIO para abrir el grifo. Con el vaso inclinado sale poca espuma."
	return "¿Bien tirada? Pulsa ENTER para servirla."

# ---------- Fin de la noche ----------

func terminar_noche(despedido: bool) -> void:
	if not en_marcha:
		return
	en_marcha = false
	abierto = false
	medidor.cancelar()
	SonidoBarra.parar_vertido()
	guardar_botella()
	grifo.activo = false
	grifo.visible = false
	recetario.visible = false
	poner_pista("")
	hud.poner_aviso("")
	for c in clientes_vivos():
		c.set_process(false)
	st.despedido = despedido
	st.calidad_media = st.calidad_sum / st.servidas if st.servidas > 0 else 0.0
	st.superada = not despedido and st.ganado >= st.objetivo
	st.estrellas = 0
	if st.superada:
		st.estrellas = 3 if st.calidad_media >= 0.9 else (2 if st.calidad_media >= 0.75 else 1)
	PartidaBarra.copas_totales += st.servidas
	if st.superada:
		PartidaBarra.record_noche = maxi(PartidaBarra.record_noche, PartidaBarra.noche)
		PartidaBarra.noche += 1
	if despedido:
		PartidaBarra.reputacion = 2.0   # el jefe te da otra oportunidad
	PartidaBarra.guardar()
	SonidoBarra.tocar("exito" if st.superada else "error")
	pantallas.mostrar_resumen(st)
