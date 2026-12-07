extends ColorRect

signal cerrado

@onready var pestanas: HBoxContainer = $Centro/Tarjeta/Margen/Contenido/Pestanas
@onready var desplazamiento: ScrollContainer = $Centro/Tarjeta/Margen/Contenido/Desplazamiento
@onready var pagina: VBoxContainer = $Centro/Tarjeta/Margen/Contenido/Desplazamiento/Pagina
@onready var estado: Label = $Centro/Tarjeta/Margen/Contenido/Estado
@onready var volver: Button = $Centro/Tarjeta/Margen/Contenido/Volver

var categoria := "graficos"
var accion_pendiente := ""
var grupo_pendiente := ""
var indice_pendiente := 0
var tiempo_captura := 0.0
var ejes_bloqueados := {}
var botones_asignacion: Array[Dictionary] = []
var boton_captura: Button


func _ready() -> void:
	pestanas.get_node("Graficos").pressed.connect(_mostrar_categoria.bind("graficos"))
	pestanas.get_node("Sonido").pressed.connect(_mostrar_categoria.bind("sonido"))
	pestanas.get_node("Teclado").pressed.connect(_mostrar_categoria.bind("teclado"))
	pestanas.get_node("Mando").pressed.connect(_mostrar_categoria.bind("mando"))
	volver.pressed.connect(cerrar)
	set_process(false)
	_mostrar_categoria("graficos")


func abrir() -> void:
	show()
	_mostrar_categoria("graficos")
	pestanas.get_node("Graficos").grab_focus()


func cerrar() -> void:
	_cancelar_captura()
	hide()
	cerrado.emit()


func _mostrar_categoria(nueva: String) -> void:
	categoria = nueva
	for hijo in pagina.get_children():
		pagina.remove_child(hijo)
		hijo.queue_free()
	botones_asignacion.clear()
	desplazamiento.scroll_vertical = 0
	estado.text = "Los cambios se guardan automáticamente."
	match categoria:
		"graficos":
			_construir_graficos()
		"sonido":
			_construir_sonido()
		"teclado", "mando":
			_construir_controles(categoria)


func _fila(titulo: String) -> HBoxContainer:
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 20)
	var etiqueta := Label.new()
	etiqueta.text = titulo
	etiqueta.custom_minimum_size.x = 320
	etiqueta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(etiqueta)
	pagina.add_child(fila)
	return fila


func _nota(texto: String) -> void:
	var etiqueta := Label.new()
	etiqueta.text = texto
	etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	etiqueta.add_theme_font_size_override("font_size", 20)
	pagina.add_child(etiqueta)


func _cambiar_ajuste(clave: String, valor: Variant) -> bool:
	if not Ajustes.cambiar(clave, valor):
		estado.text = Ajustes.ultimo_error
		return false
	estado.text = Ajustes.ultimo_aviso if not Ajustes.ultimo_aviso.is_empty() else "Ajuste guardado."
	return true


func _construir_graficos() -> void:
	var modo := OptionButton.new()
	for nombre in Ajustes.MODOS:
		modo.add_item(nombre)
	modo.select(Ajustes.valores.modo)
	_fila("Modo de pantalla").add_child(modo)

	var resolucion := OptionButton.new()
	var resoluciones: Array[Vector2i] = []
	var limite: Vector2i = Ajustes.limite_ventana()
	for tamano in [Vector2i(640, 360), Vector2i(960, 540), Vector2i(1024, 576), Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]:
		if tamano.x <= limite.x and tamano.y <= limite.y:
			resoluciones.append(tamano)
	if not resoluciones.has(Ajustes.valores.resolucion):
		resoluciones.append(Ajustes.valores.resolucion)
	for tamano in resoluciones:
		resolucion.add_item("%d × %d" % [tamano.x, tamano.y])
	resolucion.select(resoluciones.find(Ajustes.valores.resolucion))
	resolucion.disabled = Ajustes.valores.modo != 0
	_fila("Resolución en ventana").add_child(resolucion)
	modo.item_selected.connect(func(indice: int):
		if _cambiar_ajuste("modo", indice):
			resolucion.disabled = indice != 0
			var actual: Vector2i = Ajustes.valores.resolucion
			if not resoluciones.has(actual):
				resoluciones.append(actual)
				resolucion.add_item("%d × %d" % [actual.x, actual.y])
			resolucion.select(resoluciones.find(actual))
		else:
			modo.select(Ajustes.valores.modo)
	)
	resolucion.item_selected.connect(func(indice: int):
		_cambiar_ajuste("resolucion", resoluciones[indice])
		var actual: Vector2i = Ajustes.valores.resolucion
		if not resoluciones.has(actual):
			resoluciones.append(actual)
			resolucion.add_item("%d × %d" % [actual.x, actual.y])
		resolucion.select(resoluciones.find(actual))
	)

	var calidad := OptionButton.new()
	for nombre in Ajustes.CALIDADES:
		calidad.add_item(nombre)
	calidad.select(Ajustes.valores.calidad)
	_fila("Calidad gráfica").add_child(calidad)
	calidad.item_selected.connect(func(indice: int):
		if not _cambiar_ajuste("calidad", indice):
			calidad.select(Ajustes.valores.calidad)
	)
	_nota("Bajo reduce la resolución 3D; Medio usa resolución completa; Alto añade suavizado MSAA 2×.")

	var vsync := CheckButton.new()
	vsync.button_pressed = Ajustes.valores.vsync
	_fila("Sincronización vertical").add_child(vsync)
	vsync.toggled.connect(func(activado: bool):
		if not _cambiar_ajuste("vsync", activado):
			vsync.set_pressed_no_signal(Ajustes.valores.vsync)
	)


func _construir_sonido() -> void:
	for par in [["Volumen general", "master"], ["Música", "musica"], ["Efectos", "efectos"]]:
		var fila := _fila(par[0])
		var control := HSlider.new()
		control.min_value = 0.0
		control.max_value = 1.0
		control.step = 0.05
		control.value = Ajustes.valores[par[1]]
		control.custom_minimum_size = Vector2(400, 40)
		control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		control.focus_mode = Control.FOCUS_ALL
		var porcentaje := Label.new()
		porcentaje.custom_minimum_size.x = 70
		porcentaje.text = "%d%%" % roundi(control.value * 100.0)
		fila.add_child(control)
		fila.add_child(porcentaje)
		var clave: String = par[1]
		control.value_changed.connect(func(valor: float):
			if _cambiar_ajuste(clave, valor):
				porcentaje.text = "%d%%" % roundi(valor * 100.0)
			else:
				control.set_value_no_signal(Ajustes.valores[clave])
		)
	_nota("El volumen de efectos se aplicará a los sonidos conectados al canal Efectos.")


func _construir_controles(grupo: String) -> void:
	_nota("Elige una casilla y pulsa una tecla o clic. Esc cancela." if grupo == "teclado" else "Elige una casilla y pulsa un botón o mueve un eje. Esc o esperar cancela.")
	var rejilla := GridContainer.new()
	rejilla.columns = 3
	rejilla.add_theme_constant_override("h_separation", 14)
	rejilla.add_theme_constant_override("v_separation", 10)
	pagina.add_child(rejilla)
	for accion in InputManager.NOMBRES:
		var etiqueta := Label.new()
		etiqueta.text = InputManager.NOMBRES[accion]
		etiqueta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		etiqueta.custom_minimum_size.x = 300
		rejilla.add_child(etiqueta)
		for i in 2:
			var boton := Button.new()
			boton.custom_minimum_size = Vector2(260, 55)
			boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			boton.clip_text = true
			boton.text = InputManager.texto_asignacion(accion, grupo, i)
			boton.tooltip_text = boton.text
			boton.pressed.connect(_preparar_captura.bind(accion, grupo, i, boton))
			rejilla.add_child(boton)
			botones_asignacion.append({"accion": accion, "grupo": grupo, "indice": i, "boton": boton})
	var restaurar := Button.new()
	restaurar.text = "Restaurar todos los controles"
	restaurar.pressed.connect(func():
		if InputManager.restaurar_controles():
			_actualizar_asignaciones()
			estado.text = "Controles predeterminados restaurados."
		else:
			estado.text = InputManager.ultimo_error
	)
	pagina.add_child(restaurar)


func _actualizar_asignaciones() -> void:
	for entrada in botones_asignacion:
		entrada.boton.text = InputManager.texto_asignacion(entrada.accion, entrada.grupo, entrada.indice)
		entrada.boton.tooltip_text = entrada.boton.text


func _preparar_captura(accion: String, grupo: String, indice: int, boton: Button) -> void:
	accion_pendiente = accion
	grupo_pendiente = grupo
	indice_pendiente = indice
	boton_captura = boton
	boton.text = "Pulsa una entrada…"
	tiempo_captura = 10.0
	ejes_bloqueados.clear()
	if grupo == "mando":
		for dispositivo in Input.get_connected_joypads():
			for eje in JOY_AXIS_MAX:
				if absf(Input.get_joy_axis(dispositivo, eje)) >= 0.35:
					ejes_bloqueados["%d:%d" % [dispositivo, eje]] = true
	estado.text = "Esperando entrada. Esc o 10 segundos para cancelar."
	set_process(true)


func _cancelar_captura() -> void:
	accion_pendiente = ""
	grupo_pendiente = ""
	set_process(false)
	_actualizar_asignaciones()


func _process(delta: float) -> void:
	tiempo_captura -= delta
	if tiempo_captura <= 0.0:
		_cancelar_captura()
		estado.text = "Asignación cancelada."
		if is_instance_valid(boton_captura):
			boton_captura.grab_focus()


func _input(evento: InputEvent) -> void:
	if not visible or accion_pendiente.is_empty():
		return
	if evento is InputEventKey and evento.pressed and (evento.keycode == KEY_ESCAPE or evento.physical_keycode == KEY_ESCAPE):
		_cancelar_captura()
		estado.text = "Asignación cancelada."
		get_viewport().set_input_as_handled()
		return
	if grupo_pendiente == "mando" and evento is InputEventJoypadMotion:
		var clave := "%d:%d" % [evento.device, evento.axis]
		if absf(evento.axis_value) < 0.25:
			ejes_bloqueados.erase(clave)
		elif ejes_bloqueados.has(clave):
			get_viewport().set_input_as_handled()
			return
	var entrada: Variant = InputManager.entrada_desde_evento(evento, grupo_pendiente)
	if entrada != null:
		var correcto := InputManager.asignar(accion_pendiente, grupo_pendiente, indice_pendiente, entrada)
		var mensaje: String = InputManager.ultimo_error
		if correcto:
			mensaje = "Asignación guardada."
			if not InputManager.ultimo_intercambio.is_empty():
				mensaje = "Asignación intercambiada con %s." % InputManager.ultimo_intercambio
		_cancelar_captura()
		estado.text = mensaje
		if is_instance_valid(boton_captura):
			boton_captura.grab_focus()
		get_viewport().set_input_as_handled()
	elif evento is InputEventKey or evento is InputEventMouseButton or evento is InputEventJoypadButton or evento is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()


func _unhandled_input(evento: InputEvent) -> void:
	if visible and accion_pendiente.is_empty() and evento.is_action_pressed("ui_cancel"):
		cerrar()
		get_viewport().set_input_as_handled()
