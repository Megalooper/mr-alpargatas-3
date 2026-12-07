extends SceneTree

const BOTONES := "Centro/Panel/Margen/Contenido/Botones/"
const OPCIONES := "Panel/Centro/Tarjeta/Margen/Botones/"
const CASOS := [
	["Sapito", "res://tests/arena_sapito.tscn", "res://sapito.tscn"],
	["Magosapo", "res://tests/arena_magosapo.tscn", "res://sapo_mago.tscn"],
	["Catcher", "res://tests/arena_catcher.tscn", "res://catcher.tscn"],
	["Bateador", "res://tests/arena_bateador.tscn", "res://bateador.tscn"],
	["Libelula", "res://tests/arena_libelula.tscn", "res://libelula.tscn"],
]

var fallos := 0


func _initialize() -> void:
	call_deferred("_ejecutar")


func _comprobar(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("OK: ", mensaje)
	else:
		push_error("FALLO: " + mensaje)
		fallos += 1


func _esperar_cambio() -> void:
	await process_frame
	await process_frame


func _enviar_mando(boton: JoyButton, presionado: bool) -> void:
	var evento := InputEventJoypadButton.new()
	evento.device = 0
	evento.button_index = boton
	evento.pressed = presionado
	Input.parse_input_event(evento)
	Input.flush_buffered_events()


func _pulsar_f1() -> void:
	var evento := InputEventKey.new()
	evento.physical_keycode = KEY_F1
	evento.pressed = true
	Input.parse_input_event(evento)
	Input.flush_buffered_events()
	var liberacion := InputEventKey.new()
	liberacion.physical_keycode = KEY_F1
	liberacion.pressed = false
	Input.parse_input_event(liberacion)
	Input.flush_buffered_events()


func _ejecutar() -> void:
	var global := root.get_node("Global")
	global.hay_checkpoint = true
	global.respawn_pos = Vector3(100, 10, 100)
	var selector := (load("res://tests/enemy_playtest.tscn") as PackedScene).instantiate()
	root.add_child(selector)
	current_scene = selector
	await process_frame
	_comprobar(root.gui_get_focus_owner() == selector.get_node(BOTONES + "Sapito"), "El selector ofrece foco inicial para el mando")
	_enviar_mando(JOY_BUTTON_DPAD_DOWN, true)
	_enviar_mando(JOY_BUTTON_DPAD_DOWN, false)
	await process_frame
	_comprobar(root.gui_get_focus_owner() == selector.get_node(BOTONES + "Magosapo"), "La cruceta navega entre enemigos")
	_enviar_mando(JOY_BUTTON_DPAD_UP, true)
	_enviar_mando(JOY_BUTTON_DPAD_UP, false)
	await process_frame
	_comprobar(root.gui_get_focus_owner() == selector.get_node(BOTONES + "Sapito"), "La cruceta vuelve al primer enemigo")

	for caso in CASOS:
		selector = current_scene
		var boton := selector.get_node(BOTONES + caso[0]) as Button
		if caso[0] == "Sapito":
			_enviar_mando(JOY_BUTTON_A, true)
			_enviar_mando(JOY_BUTTON_A, false)
		else:
			boton.pressed.emit()
		await _esperar_cambio()
		var arena := current_scene
		if arena == null or arena.scene_file_path != caso[1]:
			_comprobar(false, "%s abre su escena independiente (escena: %s)" % [caso[0], arena.scene_file_path if arena != null else "<ninguna>"])
			break
		var jugador := arena.get_node("Player3D") as CharacterBody3D
		var enemigo_escena: PackedScene = arena.enemigo
		_comprobar(enemigo_escena.resource_path == caso[2] and jugador.global_position.distance_to(Vector3(0, 0.1, 3)) < 0.2 and not global.hay_checkpoint, "%s aparece con el jugador en su arena aislada" % caso[0])
		var enemigo_encontrado := false
		for hijo in arena.get_children():
			if hijo.scene_file_path == caso[2]:
				enemigo_encontrado = true
		_comprobar(enemigo_encontrado, "%s está instanciado en el mundo" % caso[0])
		for i in 90:
			await physics_frame
		_comprobar(is_instance_valid(jugador) and not jugador._is_dead, "La arena de %s permanece jugable" % caso[0])

		var menu := arena.get_node("MenuArena")
		_enviar_mando(JOY_BUTTON_BACK, true)
		_enviar_mando(JOY_BUTTON_BACK, false)
		_comprobar(paused and menu.panel.visible and root.gui_get_focus_owner() == menu.continuar, "Select pausa y enfoca el menú de %s" % caso[0])
		if caso[0] == "Sapito":
			_enviar_mando(JOY_BUTTON_A, true)
			_enviar_mando(JOY_BUTTON_A, false)
			_comprobar(not paused and not menu.panel.visible, "El botón de salto del mando reanuda la partida")
			_pulsar_f1()
			_comprobar(paused and menu.panel.visible, "F1 abre el menú con teclado")
			await process_frame
			jugador.current_hp = 1
			var objeto_temporal := Node3D.new()
			objeto_temporal.name = "ObjetoTemporal"
			arena.add_child(objeto_temporal)
			_enviar_mando(JOY_BUTTON_DPAD_DOWN, true)
			_enviar_mando(JOY_BUTTON_DPAD_DOWN, false)
			_comprobar(root.gui_get_focus_owner() == menu.get_node(OPCIONES + "Reiniciar"), "La cruceta selecciona el reinicio")
			_enviar_mando(JOY_BUTTON_A, true)
			_enviar_mando(JOY_BUTTON_A, false)
			await _esperar_cambio()
			arena = current_scene
			jugador = arena.get_node("Player3D") as CharacterBody3D
			_comprobar(arena.scene_file_path == caso[1] and jugador.current_hp == jugador.max_hp and not paused and not arena.has_node("ObjetoTemporal"), "Reiniciar recarga la arena, limpia objetos y restaura al jugador")
			menu = arena.get_node("MenuArena")
			paused = true
			menu._abrir()
			menu._continuar()
			_comprobar(paused and not menu.panel.visible, "Cerrar el menú respeta una pausa previa")
		(menu.get_node(OPCIONES + "Volver") as Button).pressed.emit()
		await _esperar_cambio()
		_comprobar(current_scene.scene_file_path == "res://tests/enemy_playtest.tscn" and not paused and global.hay_checkpoint, "Volver desde %s restaura el selector y el checkpoint anterior" % caso[0])

	global.hay_checkpoint = false
	global.respawn_pos = Vector3.ZERO
	current_scene.queue_free()
	await process_frame
	print("Fallos: ", fallos)
	quit(1 if fallos else 0)
