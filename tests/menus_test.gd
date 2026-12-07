extends SceneTree

var fallos := 0


func _initialize() -> void:
	call_deferred("_ejecutar")


func _comprobar(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("OK: ", mensaje)
	else:
		push_error("FALLO: " + mensaje)
		fallos += 1


func _mando(boton: JoyButton, presionado: bool) -> void:
	var evento := InputEventJoypadButton.new()
	evento.device = 0
	evento.button_index = boton
	evento.pressed = presionado
	Input.parse_input_event(evento)
	Input.flush_buffered_events()


func _tecla(codigo: Key, presionado: bool) -> void:
	var evento := InputEventKey.new()
	evento.keycode = codigo
	evento.pressed = presionado
	Input.parse_input_event(evento)
	Input.flush_buffered_events()


func _pulsar_mando(boton: JoyButton) -> void:
	_mando(boton, true)
	_mando(boton, false)


func _mover_stick(eje: JoyAxis, valor: float) -> void:
	var evento := InputEventJoypadMotion.new()
	evento.device = 0
	evento.axis = eje
	evento.axis_value = valor
	Input.parse_input_event(evento)
	Input.flush_buffered_events()


func _pulsar_tecla(codigo: Key) -> void:
	_tecla(codigo, true)
	_tecla(codigo, false)


func _ejecutar() -> void:
	var gestor = root.get_node("InputManager")
	var ajustes = root.get_node("Ajustes")
	var controles_anteriores: Dictionary = gestor.controles_actuales.duplicate(true)
	var ajustes_anteriores: Dictionary = ajustes.valores.duplicate(true)
	var ruta_controles_anterior: String = gestor.ruta_archivo
	var ruta_ajustes_anterior: String = ajustes.ruta_archivo
	var identificador := "%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var ruta_controles := "user://prueba_controles_%s.cfg" % identificador
	var ruta_ajustes := "user://prueba_ajustes_%s.cfg" % identificador
	gestor.ruta_archivo = ruta_controles
	ajustes.ruta_archivo = ruta_ajustes

	var antiguo := ConfigFile.new()
	antiguo.set_value("Input", "move_left", [KEY_Q, KEY_LEFT, JOY_BUTTON_DPAD_LEFT])
	_comprobar(antiguo.save(ruta_controles) == OK, "Se crea una configuración antigua aislada")
	gestor.cargar_controles()
	_comprobar(gestor.controles_actuales.move_left.teclado[0].codigo == KEY_Q, "Se migran los controles existentes")
	_comprobar(gestor.controles_actuales.move_left.mando[1].tipo == "eje", "La migración conserva el stick predeterminado")

	var derecha := {"tipo": "eje", "codigo": JOY_AXIS_LEFT_X, "valor": 1.0}
	_comprobar(gestor.asignar("move_left", "mando", 1, derecha), "Se guarda una reasignación de eje")
	_comprobar(gestor.controles_actuales.move_right.mando[1].valor == -1.0 and gestor.ultimo_intercambio == gestor.NOMBRES.move_right, "Los ejes repetidos se intercambian entre acciones")
	var eje_izquierdo := false
	for evento in InputMap.action_get_events("move_left"):
		if evento is InputEventJoypadMotion and evento.axis == JOY_AXIS_LEFT_X and evento.axis_value > 0.0:
			eje_izquierdo = true
	_comprobar(eje_izquierdo, "El eje reasignado se aplica al juego")
	var clic_central := {"tipo": "raton", "codigo": MOUSE_BUTTON_MIDDLE}
	_comprobar(gestor.asignar("jump", "teclado", 1, clic_central) and gestor.controles_actuales.crouch.teclado[1].codigo == MOUSE_BUTTON_LEFT, "Los clics repetidos también se intercambian")
	gestor.cargar_controles()
	_comprobar(gestor.controles_actuales.move_left.mando[1].valor == 1.0 and gestor.controles_actuales.jump.teclado[1].codigo == MOUSE_BUTTON_MIDDLE, "Los controles se conservan al volver a cargar")
	_comprobar(gestor.restaurar_controles(), "Se restauran los controles predeterminados")

	_comprobar(ajustes.cambiar("musica", 0.0), "Se guarda el volumen")
	_comprobar(AudioServer.is_bus_mute(AudioServer.get_bus_index("Musica")), "El volumen cero silencia el canal de música")
	_comprobar(ajustes.cambiar("calidad", 0) and is_equal_approx(root.scaling_3d_scale, 0.75), "La calidad baja reduce la resolución 3D")
	_comprobar(ajustes.cambiar("calidad", 2) and root.msaa_3d == Viewport.MSAA_2X, "La calidad alta activa MSAA")
	_comprobar(ajustes._resolucion_limitada(Vector2i(3840, 2160), Vector2i(1888, 1000)) == Vector2i(1777, 1000), "Una ventana grande se ajusta al monitor")
	_comprobar(ajustes._resolucion_limitada(Vector2i(1280, 720), Vector2i(1888, 1000)) == Vector2i(1280, 720), "Una ventana que cabe conserva su resolución")
	var copia_ajustes = load("res://ajustes.gd").new()
	copia_ajustes.ruta_archivo = ruta_ajustes
	copia_ajustes.cargar()
	_comprobar(copia_ajustes.valores.musica == 0.0 and copia_ajustes.valores.calidad == 2, "Los ajustes se conservan al volver a cargar")
	copia_ajustes.free()

	var menu = (load("res://menu_principal.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	current_scene = menu
	await process_frame
	var botones = menu.get_node("Margen/Distribucion/Columna/Tarjeta/Botones")
	_comprobar(root.gui_get_focus_owner() == botones.get_node("BtnInicio"), "El menú principal enfoca Jugar")
	_comprobar(botones.get_node("BtnInicio").texture_normal.resource_path == "res://Iniciar.png" and botones.get_node("BtnOpciones").texture_normal.resource_path == "res://Opciones.png" and botones.get_node("BtnSalir").texture_normal.resource_path == "res://Salir.png", "El menú conserva las texturas originales de los botones")
	_comprobar(menu.get_node("LogoEmpresa/Logo").texture.resource_path == "res://yellowing.png", "El menú muestra el logo original de la empresa")
	_comprobar(botones.get_node("BtnInicio").self_modulate != Color.WHITE, "El foco del mando resalta la textura seleccionada")
	_mover_stick(JOY_AXIS_LEFT_Y, 1.0)
	_mover_stick(JOY_AXIS_LEFT_Y, 0.0)
	await process_frame
	_comprobar(root.gui_get_focus_owner() == botones.get_node("BtnOpciones"), "El stick navega por el menú principal")
	_pulsar_mando(JOY_BUTTON_DPAD_UP)
	await process_frame
	_pulsar_mando(JOY_BUTTON_DPAD_DOWN)
	await process_frame
	_comprobar(root.gui_get_focus_owner() == botones.get_node("BtnOpciones"), "La cruceta navega hasta Opciones")
	_pulsar_mando(JOY_BUTTON_A)
	await process_frame
	var opciones = menu.get_node("PanelOpciones")
	_comprobar(opciones.visible and root.gui_get_focus_owner() == opciones.pestanas.get_node("Graficos"), "El mando abre y enfoca las opciones")
	_pulsar_mando(JOY_BUTTON_DPAD_RIGHT)
	await process_frame
	_comprobar(root.gui_get_focus_owner() == opciones.pestanas.get_node("Sonido"), "El mando navega entre categorías")
	_pulsar_mando(JOY_BUTTON_A)
	await process_frame
	_comprobar(opciones.categoria == "sonido", "El mando selecciona la categoría de sonido")
	var slider := opciones.pagina.get_child(0).get_child(1) as HSlider
	slider.grab_focus()
	var volumen_inicial := slider.value
	_pulsar_mando(JOY_BUTTON_DPAD_LEFT)
	_comprobar(slider.value < volumen_inicial and ajustes.valores.master == slider.value, "La cruceta ajusta y guarda el volumen")
	opciones._mostrar_categoria("graficos")
	await process_frame
	var modo := opciones.pagina.get_child(0).get_child(1) as OptionButton
	modo.grab_focus()
	_pulsar_mando(JOY_BUTTON_A)
	await process_frame
	_comprobar(modo.get_popup().visible, "El mando abre el selector de pantalla")
	_pulsar_mando(JOY_BUTTON_DPAD_DOWN)
	_pulsar_mando(JOY_BUTTON_A)
	await process_frame
	_comprobar(not modo.get_popup().visible and ajustes.valores.modo == modo.selected, "El mando confirma y guarda la selección de pantalla")
	opciones._mostrar_categoria("mando")
	await process_frame
	var primera: Button = opciones.botones_asignacion[0].boton
	primera.grab_focus()
	_pulsar_mando(JOY_BUTTON_A)
	_comprobar(not opciones.accion_pendiente.is_empty(), "El mando inicia una reasignación")
	var eje := InputEventJoypadMotion.new()
	eje.device = 0
	eje.axis = JOY_AXIS_RIGHT_X
	eje.axis_value = 1.0
	Input.parse_input_event(eje)
	Input.flush_buffered_events()
	_comprobar(opciones.accion_pendiente.is_empty() and gestor.controles_actuales.move_up.mando[0].tipo == "eje", "El panel captura un eje de mando")
	primera.pressed.emit()
	var asignacion_anterior: Dictionary = gestor.controles_actuales.move_up.mando[0].duplicate()
	_pulsar_tecla(KEY_ESCAPE)
	_comprobar(opciones.visible and opciones.accion_pendiente.is_empty() and gestor.controles_actuales.move_up.mando[0] == asignacion_anterior, "Esc cancela la captura sin cerrar opciones ni modificar el control")
	opciones._mostrar_categoria("teclado")
	await process_frame
	await process_frame
	var boton_teclado: Button = opciones.botones_asignacion[0].boton
	boton_teclado.pressed.emit()
	_pulsar_tecla(KEY_Q)
	_comprobar(opciones.accion_pendiente.is_empty() and gestor.controles_actuales.move_up.teclado[0].codigo == KEY_Q, "El panel captura una tecla")
	boton_teclado.pressed.emit()
	var clic := InputEventMouseButton.new()
	clic.button_index = MOUSE_BUTTON_XBUTTON1
	clic.pressed = true
	Input.parse_input_event(clic)
	Input.flush_buffered_events()
	_comprobar(opciones.accion_pendiente.is_empty() and gestor.controles_actuales.move_up.teclado[0].tipo == "raton" and gestor.controles_actuales.move_up.teclado[0].codigo == MOUSE_BUTTON_XBUTTON1, "El panel captura un botón de ratón")
	var ultimo: Button = opciones.botones_asignacion.back().boton
	ultimo.grab_focus()
	await process_frame
	await process_frame
	_comprobar(opciones.desplazamiento.scroll_vertical > 0, "El panel desplaza los controles al enfocar las últimas acciones")

	var tamano_original := root.size
	for tamano in [Vector2i(1280, 720), Vector2i(1024, 768), Vector2i(2560, 1080), Vector2i(720, 1280)]:
		root.size = tamano
		await process_frame
		await process_frame
		var area := root.get_visible_rect()
		var tarjeta: Rect2 = opciones.get_node("Centro/Tarjeta").get_global_rect()
		_comprobar(area.encloses(tarjeta), "El panel de opciones cabe en %d×%d" % [tamano.x, tamano.y])
		var tarjeta_menu: Rect2 = menu.get_node("Margen/Distribucion/Columna/Tarjeta").get_global_rect()
		_comprobar(area.encloses(tarjeta_menu), "El menú principal cabe en %d×%d" % [tamano.x, tamano.y])
	root.size = tamano_original
	await process_frame
	_pulsar_mando(JOY_BUTTON_B)
	await process_frame
	_comprobar(not opciones.visible and root.gui_get_focus_owner() == botones.get_node("BtnOpciones"), "Volver restaura el foco del menú principal")
	menu.queue_free()
	await process_frame

	var mundo := Node3D.new()
	root.add_child(mundo)
	current_scene = mundo
	var pausa = (load("res://menu_pausa.tscn") as PackedScene).instantiate()
	mundo.add_child(pausa)
	await process_frame
	_pulsar_tecla(KEY_P)
	_comprobar(paused and pausa.visible and root.gui_get_focus_owner() == pausa.reanudar, "La pausa se abre y enfoca Reanudar")
	_pulsar_mando(JOY_BUTTON_A)
	_comprobar(not paused and not pausa.visible, "El mando reanuda el juego")
	_pulsar_tecla(KEY_P)
	await process_frame
	_pulsar_mando(JOY_BUTTON_DPAD_DOWN)
	await process_frame
	_pulsar_mando(JOY_BUTTON_A)
	_comprobar(paused and pausa.panel_opciones.visible, "Las opciones funcionan durante la pausa")
	pausa.panel_opciones._mostrar_categoria("teclado")
	var boton_salto: Button
	for entrada in pausa.panel_opciones.botones_asignacion:
		if entrada.accion == "jump" and entrada.indice == 0:
			boton_salto = entrada.boton
			break
	boton_salto.pressed.emit()
	_pulsar_tecla(KEY_P)
	_comprobar(paused and pausa.panel_opciones.visible and gestor.controles_actuales.jump.teclado[0].codigo == KEY_P, "Reasignar la tecla de pausa no cierra el menú")
	_pulsar_mando(JOY_BUTTON_B)
	_comprobar(paused and not pausa.panel_opciones.visible and root.gui_get_focus_owner() == pausa.opciones, "Cerrar opciones mantiene la pausa y restaura el foco")
	_pulsar_mando(JOY_BUTTON_B)
	_comprobar(not paused and not pausa.visible, "Volver desde la pausa reanuda")

	var muerte = (load("res://pantalla_muerte.tscn") as PackedScene).instantiate()
	mundo.add_child(muerte)
	root.get_node("Global").hay_checkpoint = false
	muerte.mostrar()
	_comprobar(paused and root.gui_get_focus_owner() == muerte.btn_inicio, "La pantalla de muerte enfoca una opción disponible")
	paused = false
	var hud = (load("res://hud_alpargatas.tscn") as PackedScene).instantiate()
	mundo.add_child(hud)
	hud.actualizar_vida(6, 6)
	_comprobar(not hud.has_node("Margen/Fondo"), "El HUD no tiene un recuadro de fondo")
	for tamano in [Vector2i(1280, 720), Vector2i(1024, 768), Vector2i(2560, 1080), Vector2i(720, 1280)]:
		root.size = tamano
		await process_frame
		await process_frame
		var cara: Rect2 = hud.get_node("Margen/CaraMocasin").get_global_rect()
		var corazones: Rect2 = hud.get_node("Margen/ContenedorCorazones").get_global_rect()
		_comprobar(root.get_visible_rect().encloses(cara) and root.get_visible_rect().encloses(corazones), "El HUD cabe en %d×%d" % [tamano.x, tamano.y])
	root.size = tamano_original
	mundo.queue_free()
	await process_frame

	gestor.controles_actuales = controles_anteriores
	gestor.ruta_archivo = ruta_controles_anterior
	gestor._aplicar_controles_al_motor()
	ajustes.valores = ajustes_anteriores
	ajustes.ruta_archivo = ruta_ajustes_anterior
	ajustes.aplicar()
	for ruta in [ruta_controles, ruta_ajustes]:
		var error := DirAccess.remove_absolute(ProjectSettings.globalize_path(ruta))
		_comprobar(error == OK, "Se elimina la configuración temporal de prueba")
	print("Fallos: ", fallos)
	quit(1 if fallos > 0 else 0)
