extends SceneTree

var fallos := 0
var tiempo_captura_medido := -1.0


func _initialize() -> void:
	call_deferred("_ejecutar")


func _comprobar(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("OK: ", mensaje)
	else:
		push_error("FALLO: " + mensaje)
		fallos += 1


func _esperar_fisica(cantidad: int) -> void:
	for i in cantidad:
		await physics_frame


func _pulsar_salto(jugador: CharacterBody3D) -> void:
	var evento := InputEventAction.new()
	evento.action = "jump"
	evento.pressed = true
	jugador._input(evento)


func _pulsar_golpe(jugador: CharacterBody3D) -> void:
	var evento := InputEventAction.new()
	evento.action = "kick"
	evento.pressed = true
	jugador._input(evento)


func _preparar_captura(catcher: CharacterBody3D, jugador: CharacterBody3D) -> bool:
	catcher.set_physics_process(false)
	jugador.set_physics_process(false)
	catcher._volver_a_wander()
	jugador._terminar_combo(false)
	jugador._is_kickspinning = false
	catcher.global_position = Vector3(0, 0.1, 0)
	catcher.rotation = Vector3.ZERO
	catcher.velocity = Vector3.ZERO
	jugador.global_position = Vector3(0, 0.1, -0.7)
	jugador.velocity = Vector3.ZERO
	await _esperar_fisica(3)
	catcher.jugador_objetivo = jugador
	catcher.estado_actual = catcher.Estado.CHASE
	catcher._on_area_agarre_body_entered(jugador)
	catcher.set_physics_process(true)
	tiempo_captura_medido = -1.0
	for i in 100:
		await physics_frame
		if tiempo_captura_medido < 0.0 and jugador._secuestrador_actual == catcher:
			tiempo_captura_medido = float(i + 1) / float(Engine.physics_ticks_per_second)
		if catcher.estado_actual == catcher.Estado.HOLDING:
			return true
	return false


func _medir_lanzamiento(catcher: CharacterBody3D, jugador: CharacterBody3D, pulsaciones: int) -> float:
	var capturado := await _preparar_captura(catcher, jugador)
	if not capturado:
		_comprobar(false, "Se pudo capturar al jugador para medir el lanzamiento")
		return -1.0
	var antes := pulsaciones / 2
	for i in antes:
		_pulsar_salto(jugador)
	catcher._iniciar_lanzamiento()
	for i in pulsaciones - antes:
		_pulsar_salto(jugador)
	for i in 60:
		await physics_frame
		if jugador._secuestrador_actual == null:
			_comprobar(is_equal_approx(jugador.velocity.y, catcher.impulso_vertical) and jugador._masheo_secuestro == 0, "El lanzamiento conserva el arco y limpia el forcejeo")
			return Vector2(jugador.velocity.x, jugador.velocity.z).length()
	_comprobar(false, "El lanzamiento libera al jugador")
	return -1.0


func _ejecutar() -> void:
	var mundo := Node3D.new()
	root.add_child(mundo)
	current_scene = mundo
	var piso := StaticBody3D.new()
	var colision := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = Vector3(100, 1, 100)
	colision.shape = forma
	piso.position.y = -0.5
	piso.add_child(colision)
	mundo.add_child(piso)

	var jugador := (load("res://player_3d.tscn") as PackedScene).instantiate() as CharacterBody3D
	var catcher := (load("res://catcher.tscn") as PackedScene).instantiate() as CharacterBody3D
	jugador.add_to_group("Player")
	mundo.add_child(jugador)
	mundo.add_child(catcher)
	jugador.get_node("CameraPivot").set_physics_process(false)
	await _esperar_fisica(20)

	catcher.set_physics_process(false)
	jugador.set_physics_process(false)
	catcher.global_position = Vector3(0, 0.1, 0)
	catcher.rotation = Vector3.ZERO
	jugador.global_position = Vector3(0, 0.1, -0.85)
	jugador._last_movement_direction = Vector3.FORWARD
	await _esperar_fisica(3)
	catcher.jugador_objetivo = jugador
	catcher.estado_actual = catcher.Estado.CHASE
	catcher.set_physics_process(true)
	for i in 4:
		await physics_frame
		if catcher.estado_actual == catcher.Estado.GRAB_ATTEMPT:
			break
	_comprobar(catcher.estado_actual == catcher.Estado.GRAB_ATTEMPT and jugador._atacante_agarre == catcher, "El contacto real inicia el aviso y bloquea al jugador")
	var posicion_bloqueada: Vector3 = jugador.global_position
	jugador.set_physics_process(true)
	Input.action_press("move_right")
	_pulsar_salto(jugador)
	await _esperar_fisica(8)
	Input.action_release("move_right")
	var desplazamiento := jugador.global_position - posicion_bloqueada
	_comprobar(Vector2(desplazamiento.x, desplazamiento.z).length() < 0.02 and jugador.velocity.y <= 0.0 and jugador._jump_buffer_timer == 0.0 and jugador._atacante_agarre == catcher, "Durante el aviso no se puede caminar ni saltar")
	_pulsar_golpe(jugador)
	for i in 7:
		await physics_frame
		if catcher.estado_actual == catcher.Estado.STUNNED:
			break
	_comprobar(catcher.hp_actual == catcher.hp_maximo - 1 and catcher.estado_actual == catcher.Estado.STUNNED and catcher.anim_player.current_animation == "hit1" and jugador._atacante_agarre == null and jugador._secuestrador_actual == null, "Un golpe real interrumpe el agarre, hace daño y libera el movimiento")
	jugador._terminar_combo(false)
	jugador.velocity = Vector3.ZERO
	var posicion_liberada: Vector3 = jugador.global_position
	Input.action_press("move_right")
	await _esperar_fisica(12)
	Input.action_release("move_right")
	_comprobar(Vector2(jugador.global_position.x - posicion_liberada.x, jugador.global_position.z - posicion_liberada.z).length() > 0.05, "El jugador recupera el movimiento tras acertar")
	catcher.hp_actual = catcher.hp_maximo

	catcher.set_physics_process(false)
	jugador.set_physics_process(false)
	catcher._volver_a_wander()
	jugador._terminar_combo(false)
	catcher.global_position = Vector3(0, 0.1, 0)
	catcher.rotation = Vector3.ZERO
	jugador.global_position = Vector3(0, 0.1, -0.85)
	catcher.get_node("HurtBox/CollisionShape3D").set_deferred("disabled", true)
	await _esperar_fisica(3)
	catcher.jugador_objetivo = jugador
	catcher.estado_actual = catcher.Estado.CHASE
	catcher._on_area_agarre_body_entered(jugador)
	catcher.set_physics_process(true)
	jugador.set_physics_process(true)
	_pulsar_golpe(jugador)
	await _esperar_fisica(16)
	_comprobar(jugador._secuestrador_actual == catcher and catcher.hp_actual == catcher.hp_maximo, "Pulsar golpe sin alcanzar la hurtbox no evita la captura")
	catcher.get_node("HurtBox/CollisionShape3D").set_deferred("disabled", false)
	for i in catcher.get_pulsaciones_escape():
		_pulsar_salto(jugador)
	await _esperar_fisica(3)

	catcher.set_physics_process(false)
	jugador.set_physics_process(false)
	catcher._volver_a_wander()
	catcher.jugador_objetivo = jugador
	catcher.estado_actual = catcher.Estado.CHASE
	catcher._on_area_agarre_body_entered(jugador)
	var otro := (load("res://catcher.tscn") as PackedScene).instantiate() as CharacterBody3D
	mundo.add_child(otro)
	otro.set_physics_process(false)
	otro.jugador_objetivo = jugador
	otro.estado_actual = otro.Estado.CHASE
	otro._on_area_agarre_body_entered(jugador)
	_comprobar(jugador._atacante_agarre == catcher and otro.estado_actual == otro.Estado.CHASE, "Un segundo Catcher no puede bloquear al mismo jugador")
	otro.queue_free()
	await process_frame
	jugador._invulnerability_timer = 0.0
	jugador.take_damage(1, Vector3.RIGHT)
	_comprobar(jugador._atacante_agarre == null and catcher.estado_actual == catcher.Estado.WANDER, "El daño al jugador cancela el aviso y libera el bloqueo")
	jugador._invulnerability_timer = 0.0
	catcher.jugador_objetivo = jugador
	catcher.estado_actual = catcher.Estado.CHASE
	catcher._on_area_agarre_body_entered(jugador)
	catcher.hp_actual = 1
	catcher.recibir_dano_fisico()
	_comprobar(jugador._atacante_agarre == null and catcher.estado_actual == catcher.Estado.DEAD, "Un golpe mortal durante el aviso libera al jugador")
	catcher.queue_free()
	await process_frame
	otro = (load("res://catcher.tscn") as PackedScene).instantiate() as CharacterBody3D
	mundo.add_child(otro)
	otro.set_physics_process(false)
	otro.global_position = Vector3.ZERO
	jugador.global_position = Vector3(0, 0.1, -3)
	await _esperar_fisica(3)
	otro.jugador_objetivo = jugador
	otro.estado_actual = otro.Estado.CHASE
	jugador._gp_state = 2
	jugador._shape_pisoton.disabled = false
	jugador.global_position = Vector3(0, 0.1, -0.85)
	await _esperar_fisica(3)
	_comprobar(jugador._atacante_agarre == null and otro.estado_actual == otro.Estado.CHASE and jugador._gp_state == 2 and not jugador._shape_pisoton.disabled, "El intento de agarre no cancela un golpe al suelo activo")
	jugador._gp_state = 0
	jugador._shape_pisoton.disabled = true
	otro.set_physics_process(true)
	await _esperar_fisica(3)
	_comprobar(jugador._atacante_agarre == otro, "El Catcher puede intentar agarrar cuando termina el golpe al suelo")
	otro.queue_free()
	await process_frame
	_comprobar(jugador._atacante_agarre == null, "Eliminar al Catcher durante el aviso libera al jugador")
	catcher = (load("res://catcher.tscn") as PackedScene).instantiate() as CharacterBody3D
	mundo.add_child(catcher)

	var capturado := await _preparar_captura(catcher, jugador)
	_comprobar(capturado and jugador._secuestrador_actual == catcher, "El jugador real es capturado tras el aviso")
	_comprobar(absf(tiempo_captura_medido - 0.2) <= 2.0 / float(Engine.physics_ticks_per_second), "La ventana de esquiva dura 0,2 segundos con precisión de física (medida: %.3f s)" % tiempo_captura_medido)
	_comprobar(is_equal_approx(catcher.anim_player.speed_scale, 1.0), "Al terminar grab se restablece la velocidad de animación")
	await _esperar_fisica(15)
	var esqueleto: Skeleton3D = catcher.esqueleto
	var mano: Vector3 = esqueleto.to_global(esqueleto.get_bone_global_pose(catcher.hueso_mano).origin) + Vector3.DOWN * 0.15
	_comprobar(jugador.global_position.distance_to(mano) < 0.12, "El jugador acompaña la mano animada durante hold")
	for i in catcher.get_pulsaciones_escape() - 1:
		_pulsar_salto(jugador)
	_comprobar(jugador._secuestrador_actual == catcher and jugador._masheo_secuestro == catcher.get_pulsaciones_escape() - 1, "Ocho pulsaciones no liberan prematuramente al jugador")
	_pulsar_salto(jugador)
	_comprobar(jugador._secuestrador_actual == null and catcher.estado_actual == catcher.Estado.STUNNED and catcher.anim_player.current_animation == "realese", "La novena pulsación libera al jugador con realese")
	await _esperar_fisica(5)
	_comprobar(not jugador._collision_shape.disabled and jugador.is_physics_processing(), "El forcejeo restaura la física y colisión del jugador")

	var fuerza_sin_pulsar := await _medir_lanzamiento(catcher, jugador, 0)
	var fuerza_intermedia := await _medir_lanzamiento(catcher, jugador, 4)
	var fuerza_maximo_forcejeo := await _medir_lanzamiento(catcher, jugador, 8)
	_comprobar(absf(fuerza_sin_pulsar - 22.0) < 0.05 and absf(fuerza_intermedia - 14.0) < 0.05 and absf(fuerza_maximo_forcejeo - 6.0) < 0.05, "El lanzamiento reduce progresivamente la fuerza de 22 a 6 con el forcejeo")

	capturado = await _preparar_captura(catcher, jugador)
	catcher._iniciar_lanzamiento()
	for i in catcher.get_pulsaciones_escape():
		_pulsar_salto(jugador)
	_comprobar(capturado and jugador._secuestrador_actual == null and catcher.estado_actual == catcher.Estado.STUNNED and catcher.anim_player.current_animation == "realese", "La novena pulsación también permite escapar durante throw")

	catcher.jugador_objetivo = jugador
	catcher.estado_actual = catcher.Estado.CHASE
	catcher._on_area_agarre_body_entered(jugador)
	catcher.recibir_dano_fisico()
	_comprobar(catcher.estado_actual == catcher.Estado.STUNNED and is_equal_approx(catcher.anim_player.speed_scale, 1.0), "Un golpe durante grab restablece la velocidad de animación")
	catcher.hp_actual = catcher.hp_maximo

	catcher.set_physics_process(false)
	jugador.set_physics_process(false)
	forma.size = Vector3(10, 1, 10)
	catcher.global_position = Vector3(3, 0.1, 0)
	jugador.global_position = Vector3(0, 3, 0)
	await _esperar_fisica(3)
	var huida_borde: Vector3 = catcher._elegir_huida()
	_comprobar(huida_borde.x > 0.5 and catcher._direccion_segura(huida_borde, catcher.vel_secuestro), "El Catcher busca el borde más cercano sin abandonar terreno seguro")
	forma.size = Vector3(100, 1, 100)
	await _esperar_fisica(2)

	catcher.duracion_huida = 1.0
	capturado = await _preparar_captura(catcher, jugador)
	var direcciones: Array[Vector3] = []
	for i in 8:
		var direccion: Vector3 = catcher._elegir_huida()
		if direccion != Vector3.ZERO:
			direcciones.append(direccion)
	var cambio := false
	for direccion in direcciones:
		if direccion.distance_to(direcciones[0]) > 0.3:
			cambio = true
	_comprobar(capturado and direcciones.size() == 8 and cambio, "La huida elige y varía rutas seguras")
	var lanzo := false
	for i in 100:
		await physics_frame
		if catcher.estado_actual == catcher.Estado.THROWING:
			lanzo = true
			break
	_comprobar(lanzo, "La huida también termina por tiempo cuando no hay un borde cercano")
	await _esperar_fisica(40)
	_comprobar(jugador._secuestrador_actual == null and jugador._collision_shape.disabled == false and jugador.is_physics_processing(), "El lanzamiento restaura la física del jugador real")

	jugador.set_physics_process(false)
	catcher.set_physics_process(false)
	catcher.global_position = Vector3.ZERO
	catcher.velocity = Vector3.ZERO
	catcher._volver_a_wander()
	catcher.espera_reaccion = 10.0
	jugador.global_position = Vector3(0, 2.5, 0)
	jugador.velocity = Vector3(0, -2, 0)
	jugador._invulnerability_timer = 0.0
	jugador._gp_state = 0
	catcher.set_physics_process(true)
	jugador.set_physics_process(true)
	var reboto := false
	for i in 80:
		await physics_frame
		if jugador.velocity.y > 0.0:
			reboto = true
			break
	_comprobar(reboto and catcher.hp_actual == catcher.hp_maximo, "La pisada normal rebota sin dañar al Catcher")

	jugador.set_physics_process(false)
	jugador.global_position = Vector3(0, 2.5, 0)
	jugador.velocity = Vector3(0, -1, 0)
	jugador._apagar_hitboxes()
	jugador._gp_state = 2
	jugador._shape_pisoton.disabled = false
	catcher.global_position = Vector3.ZERO
	catcher.velocity = Vector3.ZERO
	catcher.estado_actual = catcher.Estado.CHASE
	catcher.jugador_objetivo = jugador
	jugador.set_physics_process(true)
	var piso_fuerte := false
	for i in 90:
		await physics_frame
		if catcher.estado_actual == catcher.Estado.STUNNED:
			piso_fuerte = true
			break
	_comprobar(piso_fuerte and catcher.hp_actual == catcher.hp_maximo - 1 and catcher.anim_player.current_animation == "stomp", "El golpe contra el suelo real causa un punto y reproduce stomp")
	await _esperar_fisica(15)
	_comprobar(catcher.hp_actual == catcher.hp_maximo - 1, "Un golpe contra el suelo no causa daño repetido")
	jugador.set_physics_process(false)
	jugador._gp_state = 0
	jugador._apagar_hitboxes()
	catcher.hp_actual = 1
	catcher.recibir_golpe_suelo()
	_comprobar(catcher.estado_actual == catcher.Estado.DEAD and catcher.anim_player.current_animation == "stomp", "Un pisotón mortal empieza con stomp")
	await _esperar_fisica(25)
	_comprobar(is_instance_valid(catcher) and catcher.anim_player.current_animation == "dead", "Después del pisotón mortal se reproduce dead")
	await _esperar_fisica(80)
	_comprobar(not is_instance_valid(catcher), "El Catcher desaparece al terminar su muerte")

	mundo.queue_free()
	await process_frame
	print("Fallos: ", fallos)
	quit(1 if fallos else 0)
