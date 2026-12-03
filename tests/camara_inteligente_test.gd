extends SceneTree

const CAMERA_SCRIPT = preload("res://camara_inteligente.gd")
const INPUT_SCRIPT = preload("res://input_manager.gd")
const ZONA_SCENE = preload("res://zona_camara_plataformas.tscn")
const CAMERA_ACTIONS = ["camera_left", "camera_right", "camera_up", "camera_down"]
const MOVE_ACTIONS = ["move_left", "move_right", "move_up", "move_down"]

var fallos := 0


func _initialize() -> void:
	call_deferred("_ejecutar")


func _comprobar(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("OK: ", mensaje)
	else:
		push_error("FALLO: " + mensaje)
		fallos += 1


func _crear_camara() -> Node3D:
	var jugador := CharacterBody3D.new()
	jugador.add_to_group("Player")
	var colision := CollisionShape3D.new()
	var capsula := CapsuleShape3D.new()
	capsula.radius = 0.22
	capsula.height = 1.0
	colision.shape = capsula
	colision.position.y = 0.5
	jugador.add_child(colision)
	var skin := Node3D.new()
	skin.name = "Sophia_Skin"
	jugador.add_child(skin)
	skin.owner = jugador
	skin.unique_name_in_owner = true

	var pivote := Node3D.new()
	pivote.name = "CameraPivot"
	pivote.set_script(CAMERA_SCRIPT)
	jugador.add_child(pivote)
	pivote.owner = jugador

	var brazo := SpringArm3D.new()
	brazo.name = "SpringArm3D"
	brazo.rotation.y = PI
	brazo.spring_length = 6.0
	var esfera := SphereShape3D.new()
	esfera.radius = 0.2
	brazo.shape = esfera
	pivote.add_child(brazo)
	var camara := Camera3D.new()
	camara.name = "Camera3D"
	brazo.add_child(camara)
	root.add_child(jugador)
	pivote.set_physics_process(false)
	return pivote


func _pasos(pivote: Node3D, segundos: float, fps: int = 60) -> void:
	for i in roundi(segundos * fps):
		pivote._physics_process(1.0 / fps)


func _soltar_acciones() -> void:
	for accion in CAMERA_ACTIONS + MOVE_ACTIONS:
		Input.action_release(accion)


func _evento_raton(pivote: Node3D, desplazamiento: Vector2) -> void:
	pivote._acumular_raton(desplazamiento)


func _ejecutar() -> void:
	for accion in CAMERA_ACTIONS + MOVE_ACTIONS + ["center_camera"]:
		if not InputMap.has_action(accion):
			InputMap.add_action(accion)

	var gestor = INPUT_SCRIPT.new()
	gestor.controles_actuales = gestor.controles_por_defecto.duplicate(true)
	gestor._aplicar_controles_al_motor()
	var eje_derecho := false
	for evento in InputMap.action_get_events("camera_right"):
		if evento is InputEventJoypadMotion and evento.axis == JOY_AXIS_RIGHT_X and evento.axis_value > 0.0:
			eje_derecho = true
	_comprobar(eje_derecho, "El gestor conserva el stick derecho para la cámara")
	gestor.free()

	var pivote := _crear_camara()
	_evento_raton(pivote, Vector2(40, 0))
	_evento_raton(pivote, Vector2(60, 0))
	pivote._physics_process(1.0 / 30.0)
	var giro_raton: float = pivote.rotation.y
	_comprobar(is_equal_approx(giro_raton, -deg_to_rad(25.0)), "La cámara acumula desplazamientos del ratón")
	pivote.rotation.y = 0.0
	_evento_raton(pivote, Vector2(100, 0))
	pivote._physics_process(1.0 / 120.0)
	_comprobar(is_equal_approx(pivote.rotation.y, giro_raton), "El giro del ratón no depende de los FPS")
	_evento_raton(pivote, Vector2(0, 10000))
	pivote._physics_process(1.0 / 60.0)
	_comprobar(is_equal_approx(pivote.rotation.x, deg_to_rad(60.0)), "La inclinación respeta el límite superior")
	_evento_raton(pivote, Vector2(0, -10000))
	pivote._physics_process(1.0 / 60.0)
	_comprobar(is_equal_approx(pivote.rotation.x, deg_to_rad(-60.0)), "La inclinación respeta el límite inferior")

	pivote.get_parent().queue_free()
	await process_frame
	pivote = _crear_camara()
	Input.action_press("camera_right", 0.1)
	_pasos(pivote, 1.0)
	_comprobar(is_zero_approx(pivote.rotation.y), "El stick ignora el ruido dentro de la zona muerta")
	Input.action_release("camera_right")
	Input.action_press("camera_right", 0.3)
	_pasos(pivote, 1.0)
	_comprobar(pivote.rotation.y < -0.1, "El stick responde al movimiento parcial")
	_soltar_acciones()

	pivote.get_parent().queue_free()
	await process_frame
	pivote = _crear_camara()
	Input.action_press("camera_right")
	_pasos(pivote, 1.0, 60)
	var giro_60: float = pivote.rotation.y
	_soltar_acciones()
	pivote.get_parent().queue_free()
	await process_frame
	pivote = _crear_camara()
	Input.action_press("camera_right")
	_pasos(pivote, 1.0, 120)
	_comprobar(absf(pivote.rotation.y - giro_60) < 0.02, "La sensibilidad del stick es estable a 60 y 120 FPS")
	_soltar_acciones()
	_pasos(pivote, 1.0)

	var yaw_manual: float = pivote.rotation.y
	Input.action_press("move_right")
	_pasos(pivote, 0.5)
	_comprobar(absf(angle_difference(yaw_manual, pivote.rotation.y)) < 0.01, "El seguimiento espera tras el control manual")
	_pasos(pivote, 2.0)
	_comprobar(absf(angle_difference(yaw_manual, pivote.rotation.y)) < 0.01, "No gira automáticamente si el jugador está bloqueado")
	pivote.get_parent().velocity = Vector3.RIGHT * 3.0
	_pasos(pivote, 8.0)
	_comprobar(absf(angle_difference(yaw_manual, pivote.rotation.y)) > 0.1, "El seguimiento acompaña el movimiento sostenido")
	_comprobar(absf(angle_difference(yaw_manual, pivote.rotation.y)) <= deg_to_rad(35.1), "El seguimiento no gira sin límite")
	_soltar_acciones()
	var yaw_quieto: float = pivote.rotation.y
	_pasos(pivote, 3.0)
	_comprobar(absf(angle_difference(yaw_quieto, pivote.rotation.y)) < 0.001, "La cámara conserva su ángulo al detenerse")
	Input.action_press("move_down")
	_pasos(pivote, 3.0)
	_comprobar(absf(angle_difference(yaw_quieto, pivote.rotation.y)) < 0.001, "No gira al caminar hacia la cámara")
	_soltar_acciones()

	pivote.rotation.y = 2.0
	var evento_interrumpir := InputEventAction.new()
	evento_interrumpir.action = "center_camera"
	evento_interrumpir.pressed = true
	pivote._input(evento_interrumpir)
	Input.action_press("camera_right")
	_pasos(pivote, 0.2)
	_comprobar(not pivote._is_centering and pivote.rotation.y < 2.0, "El stick interrumpe el recentrado")
	_soltar_acciones()

	pivote.rotation.x = 0.35
	pivote.rotation.y = 2.0
	var evento_centrar := InputEventAction.new()
	evento_centrar.action = "center_camera"
	evento_centrar.pressed = true
	pivote._input(evento_centrar)
	_pasos(pivote, 0.5)
	_comprobar(absf(pivote.rotation.y) < 0.02, "El botón recentra detrás del personaje")
	_comprobar(is_equal_approx(pivote.rotation.x, 0.35), "Recentrar conserva la inclinación elegida")

	pivote.get_parent().position = Vector3(10, 4, 5)
	_pasos(pivote, 0.1)
	_comprobar(pivote.global_position.x > 0.0 and pivote.global_position.x < 10.0, "La posición sigue al jugador con suavidad")
	pivote.soltar()
	var posicion_suelta := pivote.global_position
	pivote.get_parent().position = Vector3(20, 4, 5)
	_pasos(pivote, 0.5)
	_comprobar(pivote.global_position.is_equal_approx(posicion_suelta), "Soltar conserva la cámara en su posición")
	pivote.atar()
	_comprobar(pivote.global_position.is_equal_approx(Vector3(20, 5.5, 5)), "Atar recupera la posición tras respawn")

	pivote.get_parent().queue_free()
	await process_frame
	await _probar_obstaculo()
	await process_frame
	await _probar_zona()
	_soltar_acciones()
	print("Fallos: ", fallos)
	quit(1 if fallos else 0)


func _probar_obstaculo() -> void:
	var pivote := _crear_camara()
	var pared := StaticBody3D.new()
	var colision := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(4, 4, 0.2)
	colision.shape = caja
	pared.add_child(colision)
	pared.position = Vector3(0, 1.5, -2)
	root.add_child(pared)
	for i in 5:
		await physics_frame
	var brazo: SpringArm3D = pivote.get_node("SpringArm3D")
	_comprobar(brazo.get_hit_length() < 3.0, "El brazo mantiene la cámara delante de una pared")
	pared.queue_free()
	for i in 5:
		await physics_frame
	_comprobar(brazo.get_hit_length() > 5.5, "La cámara recupera su distancia cuando la pared desaparece")
	pivote.get_parent().queue_free()


func _probar_zona() -> void:
	var pivote := _crear_camara()
	var jugador := pivote.get_parent() as CharacterBody3D
	var zona := ZONA_SCENE.instantiate() as Area3D
	root.add_child(zona)
	zona.get_node("Destino").position = Vector3(8, 4, 0)
	for i in 5:
		await physics_frame
	_comprobar(pivote._zonas_camara.has(zona), "Entrar en una zona activa su destino")
	_pasos(pivote, 3.0)
	_comprobar(pivote.rotation.y > 1.0, "La zona orienta suavemente hacia la plataforma")
	_comprobar(pivote.rotation.x < -0.1, "La zona ajusta la inclinación para mostrar el destino")

	var yaw_antes: float = pivote.rotation.y
	Input.action_press("camera_left")
	_pasos(pivote, 0.2)
	_comprobar(pivote.rotation.y > yaw_antes, "El stick mantiene prioridad dentro de la zona")
	_soltar_acciones()
	_pasos(pivote, 0.6)
	var yaw_manual: float = pivote.rotation.y
	_pasos(pivote, 0.3)
	_comprobar(absf(angle_difference(yaw_manual, pivote.rotation.y)) < 0.01, "La zona espera después del control manual")

	var zona2 := ZONA_SCENE.instantiate() as Area3D
	root.add_child(zona2)
	zona2.get_node("Destino").position = Vector3(-8, 4, 0)
	for i in 5:
		await physics_frame
	_comprobar(pivote._zonas_camara.back() == zona2, "La última zona activa tiene prioridad")
	zona2.position = Vector3(30, 0, 0)
	for i in 5:
		await physics_frame
	_comprobar(pivote._zonas_camara.back() == zona, "Al salir de una zona solapada vuelve a la anterior")

	_evento_raton(pivote, Vector2(0, 30))
	pivote._physics_process(1.0 / 60.0)
	var inclinacion_elegida: float = pivote.rotation.x
	jugador.position = Vector3(20, 0, 0)
	for i in 5:
		await physics_frame
	_comprobar(pivote._zonas_camara.is_empty(), "Salir de la zona restaura la cámara libre")
	_pasos(pivote, 4.0)
	_comprobar(absf(pivote.rotation.x - inclinacion_elegida) < 0.02, "Al salir se recupera la inclinación manual elegida")
	zona.queue_free()
	zona2.queue_free()
	jugador.queue_free()
