extends SceneTree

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


func _esperar_fisica(cantidad: int) -> void:
	for i in cantidad:
		await physics_frame


func _soltar_movimiento() -> void:
	for accion in MOVE_ACTIONS:
		Input.action_release(accion)


func _pulsar_salto(jugador: CharacterBody3D) -> void:
	var evento := InputEventAction.new()
	evento.action = "jump"
	evento.pressed = true
	jugador._input(evento)


func _enviar_salto(presionado: bool) -> void:
	var evento := InputEventAction.new()
	evento.action = "jump"
	evento.pressed = presionado
	Input.parse_input_event(evento)
	Input.flush_buffered_events()


func _medir_salto(jugador: CharacterBody3D) -> float:
	var altura_inicial := jugador.global_position.y
	var altura_maxima := altura_inicial
	var en_aire := false
	var solto_boton := false
	_enviar_salto(true)
	for i in 240:
		await physics_frame
		altura_maxima = maxf(altura_maxima, jugador.global_position.y)
		if not jugador.is_on_floor():
			en_aire = true
		if en_aire and jugador.velocity.y <= 0.0 and not solto_boton:
			_enviar_salto(false)
			solto_boton = true
		if en_aire and jugador.is_on_floor():
			break
	if not solto_boton:
		_enviar_salto(false)
	return altura_maxima - altura_inicial


func _ejecutar() -> void:
	var mundo := Node3D.new()
	root.add_child(mundo)
	current_scene = mundo
	var piso := StaticBody3D.new()
	var colision := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(1000, 1, 1000)
	colision.shape = caja
	piso.add_child(colision)
	piso.position.y = -0.5
	mundo.add_child(piso)

	var escena := load("res://player_3d.tscn") as PackedScene
	if escena == null:
		push_error("No se pudo cargar la escena del jugador")
		quit(1)
		return
	var jugador = escena.instantiate()
	if jugador.get_script() == null:
		push_error("No se pudo cargar el script del jugador")
		jugador.free()
		quit(1)
		return
	jugador.add_to_group("Player")
	jugador.position = Vector3(0, 0.1, 0)
	mundo.add_child(jugador)
	jugador.get_node("CameraPivot").set_physics_process(false)
	await _esperar_fisica(40)
	_comprobar(jugador.is_on_floor(), "El jugador real se apoya en el suelo de prueba")
	var particulas := jugador.get_node("ParticulasCarrera") as GPUParticles3D
	_comprobar(particulas != null and not particulas.emitting and not particulas.local_coords, "El polvo empieza apagado y permanece en coordenadas del mundo")
	_comprobar(particulas.process_material is ParticleProcessMaterial and particulas.draw_pass_1 != null and particulas.lifetime > 0.0, "El polvo tiene material de partículas y malla")

	Input.action_press("move_right")
	var velocidades: Array[float] = []
	var intensidad_inicial := 0.0
	for i in 7:
		await _esperar_fisica(6)
		velocidades.append(Vector2(jugador.velocity.x, jugador.velocity.z).length())
		if i == 1:
			intensidad_inicial = particulas.amount_ratio
			_comprobar(particulas.emitting, "La carrera comienza a emitir polvo al ganar velocidad")
	_comprobar(velocidades[0] < velocidades[1] and velocidades[1] < velocidades[2] and velocidades[2] < velocidades[3] and velocidades[2] - velocidades[1] > velocidades[1] - velocidades[0], "La carrera acelera progresivamente y gana velocidad cada vez más rápido")
	_comprobar(velocidades[5] < jugador.move_speed - 0.5 and absf(velocidades[6] - jugador.move_speed) < 0.4, "La carrera alcanza la velocidad máxima en aproximadamente 0,7 segundos")
	_comprobar(particulas.emitting and particulas.amount_ratio > intensidad_inicial and particulas.amount_ratio > 0.95, "La emisión de polvo aumenta con la velocidad de carrera")
	_comprobar(get_nodes_in_group("cloud_poof_enemigo").is_empty() and get_nodes_in_group("cloud_poof_jugador").is_empty(), "La carrera no crea efectos cloud poof")
	_soltar_movimiento()
	await _esperar_fisica(2)
	_comprobar(not particulas.emitting, "El polvo deja de emitirse al soltar el movimiento")
	Input.action_press("move_right")
	await _esperar_fisica(55)
	Input.action_press("crouch")
	await _esperar_fisica(2)
	_comprobar(not particulas.emitting, "Agacharse detiene el polvo de carrera")
	Input.action_release("crouch")
	await _esperar_fisica(30)
	_enviar_salto(true)
	await _esperar_fisica(4)
	_comprobar(not jugador.is_on_floor() and not particulas.emitting, "El salto detiene el polvo de carrera")
	_enviar_salto(false)
	_soltar_movimiento()
	await _esperar_fisica(70)

	Input.action_press("move_right")
	await _esperar_fisica(55)
	var captor_aviso := Node3D.new()
	mundo.add_child(captor_aviso)
	var aviso_aceptado: bool = jugador.iniciar_aviso_agarre(captor_aviso)
	_comprobar(aviso_aceptado and not particulas.emitting, "El aviso de agarre detiene inmediatamente el polvo")
	jugador.terminar_aviso_agarre(captor_aviso)
	captor_aviso.queue_free()
	await _esperar_fisica(55)
	jugador.take_damage(1, Vector3.RIGHT)
	await _esperar_fisica(2)
	_comprobar(not particulas.emitting, "El impulso por daño no produce polvo de carrera")
	_soltar_movimiento()
	await _esperar_fisica(90)

	Input.action_press("move_right", 0.4)
	await _esperar_fisica(60)
	var velocidad_parcial := Vector2(jugador.velocity.x, jugador.velocity.z).length()
	var intensidad_parcial := Input.get_vector("move_left", "move_right", "move_up", "move_down").length()
	var polvo_parcial := particulas.amount_ratio
	_comprobar(intensidad_parcial > 0.0 and absf(velocidad_parcial - jugador.move_speed * intensidad_parcial) < 0.1, "El stick parcial produce velocidad proporcional")
	_comprobar(particulas.emitting, "El stick parcial también genera polvo")
	Input.action_press("move_right", 0.7)
	await _esperar_fisica(60)
	var velocidad_intermedia := Vector2(jugador.velocity.x, jugador.velocity.z).length()
	var intensidad_intermedia := Input.get_vector("move_left", "move_right", "move_up", "move_down").length()
	_comprobar(velocidad_intermedia > velocidad_parcial and absf(velocidad_intermedia - jugador.move_speed * intensidad_intermedia) < 0.1, "La velocidad aumenta gradualmente con la inclinación")
	Input.action_press("move_right", 1.0)
	await _esperar_fisica(60)
	var velocidad_maxima := Vector2(jugador.velocity.x, jugador.velocity.z).length()
	_comprobar(absf(velocidad_maxima - jugador.move_speed) < 0.2, "El stick completo conserva la velocidad máxima")
	_comprobar(particulas.amount_ratio > polvo_parcial, "El stick completo emite más polvo que una inclinación parcial")
	_soltar_movimiento()

	jugador.get_node("CameraPivot").rotation.x = deg_to_rad(60.0)
	Input.action_press("move_right")
	Input.action_press("move_up")
	await _esperar_fisica(60)
	var diagonal := Vector2(jugador.velocity.x, jugador.velocity.z)
	_comprobar(absf(absf(diagonal.x) - absf(diagonal.y)) < 0.3, "La inclinación de cámara no deforma el movimiento diagonal")
	_soltar_movimiento()
	jugador.get_node("CameraPivot").rotation.x = 0.0
	await _esperar_fisica(20)

	Input.action_press("move_right")
	await _esperar_fisica(55)
	var altura_primero: float = await _medir_salto(jugador)
	var altura_segundo: float = await _medir_salto(jugador)
	var altura_tercero: float = await _medir_salto(jugador)
	await _esperar_fisica(2)
	_comprobar(altura_primero > 0.5 and altura_segundo > altura_primero and altura_tercero > altura_segundo, "Tres saltos corriendo aumentan progresivamente la altura")
	_comprobar(jugador._triple_jump_stage == 0, "La secuencia termina al aterrizar después del tercer salto")
	_soltar_movimiento()
	await _esperar_fisica(40)
	Input.action_press("crouch")
	await _esperar_fisica(35)
	var altura_agachado: float = await _medir_salto(jugador)
	Input.action_release("crouch")
	_comprobar(altura_tercero > altura_agachado, "El tercer salto supera la altura del salto agachado")
	await _esperar_fisica(5)

	Input.action_press("move_right")
	await _esperar_fisica(55)
	await _medir_salto(jugador)
	await _esperar_fisica(25)
	_comprobar(jugador._triple_jump_stage == 0, "La secuencia caduca al esperar demasiado entre saltos")
	await _medir_salto(jugador)
	_soltar_movimiento()
	await _esperar_fisica(2)
	_comprobar(jugador._triple_jump_stage == 0, "Frenar cancela la secuencia de triple salto")
	await _esperar_fisica(20)

	Input.action_press("move_right")
	await _esperar_fisica(55)
	_enviar_salto(true)
	await _esperar_fisica(3)
	_enviar_salto(false)
	jugador.global_position = Vector3(0, 0.4, 0)
	jugador.velocity.y = -5
	_pulsar_salto(jugador)
	var segundo_anticipado := false
	for i in 20:
		await physics_frame
		if jugador._triple_jump_stage == 2 and jugador.velocity.y > jugador.jump_velocity:
			segundo_anticipado = true
			break
	_comprobar(segundo_anticipado, "El salto anticipado también encadena el segundo salto al aterrizar")
	_soltar_movimiento()
	jugador.global_position = Vector3(0, 0.1, 0)
	jugador.velocity = Vector3.ZERO
	await _esperar_fisica(20)

	jugador.global_position = Vector3(0, 0.4, 0)
	jugador.velocity = Vector3(0, -5, 0)
	await _esperar_fisica(1)
	_pulsar_salto(jugador)
	var salto_registrado := false
	for i in 20:
		await physics_frame
		if jugador.velocity.y > 1.0:
			salto_registrado = true
			break
	_comprobar(salto_registrado, "Un salto pulsado justo antes de aterrizar se ejecuta al tocar suelo")
	_comprobar(jugador._jump_buffer_timer == 0.0 and jugador._coyote_timer == 0.0, "El salto anticipado se consume sin renovar el coyote time")
	_pulsar_salto(jugador)
	await _esperar_fisica(2)
	_comprobar(jugador.velocity.y < jugador.jump_velocity - 0.1, "No se puede repetir el salto de suelo en el aire")

	jugador.global_position = Vector3(0, 5, 0)
	jugador.velocity = Vector3.ZERO
	jugador._coyote_timer = 0.0
	jugador._was_on_floor = false
	await _esperar_fisica(2)
	_pulsar_salto(jugador)
	await _esperar_fisica(12)
	_comprobar(jugador._jump_buffer_timer == 0.0, "El salto anticipado caduca si se pulsa demasiado pronto")
	jugador.global_position = Vector3(0, 0.4, 0)
	jugador.velocity = Vector3(0, -5, 0)
	var salto_tardio := false
	for i in 15:
		await physics_frame
		if jugador.velocity.y > 1.0:
			salto_tardio = true
	_comprobar(not salto_tardio and jugador.is_on_floor(), "Un salto caducado no se ejecuta al aterrizar")

	jugador.global_position = Vector3(499.5, 0.1, 0)
	jugador.velocity = Vector3.ZERO
	await _esperar_fisica(10)
	Input.action_press("move_left")
	var abandono_borde := false
	for i in 40:
		await physics_frame
		if not jugador.is_on_floor():
			abandono_borde = true
			break
	_soltar_movimiento()
	_pulsar_salto(jugador)
	await _esperar_fisica(2)
	_comprobar(abandono_borde and jugador.velocity.y > 1.0, "El coyote time permite saltar justo después de abandonar una plataforma")

	var pared := StaticBody3D.new()
	var colision_pared := CollisionShape3D.new()
	var forma_pared := BoxShape3D.new()
	forma_pared.size = Vector3(0.5, 10, 10)
	colision_pared.shape = forma_pared
	pared.add_child(colision_pared)
	pared.position = Vector3(2.5, 5, 0)
	mundo.add_child(pared)
	jugador.global_position = Vector3(1.7, 4, 0)
	jugador.velocity = Vector3(0, -2, 0)
	jugador._coyote_timer = 0.0
	Input.action_press("move_left", 0.4)
	var agarre_pared := false
	for i in 40:
		await physics_frame
		if jugador._is_wall_sliding:
			agarre_pared = true
			break
	_comprobar(agarre_pared, "La inclinación parcial permite agarrarse a una pared")
	var evento_salto := InputEventAction.new()
	evento_salto.action = "jump"
	evento_salto.pressed = true
	Input.parse_input_event(evento_salto)
	Input.flush_buffered_events()
	var salto_pared := false
	for i in 6:
		await physics_frame
		if jugador.velocity.y > 1.0 and jugador._consecutive_wall_jumps > 0 and jugador._jump_buffer_timer == 0.0:
			salto_pared = true
			break
	_comprobar(salto_pared, "El salto de pared consume la pulsación sin dejar un salto pendiente")
	var evento_soltar := InputEventAction.new()
	evento_soltar.action = "jump"
	evento_soltar.pressed = false
	Input.parse_input_event(evento_soltar)
	Input.flush_buffered_events()
	_soltar_movimiento()
	pared.queue_free()

	jugador.global_position = Vector3(0, 0.4, 0)
	jugador.velocity = Vector3(0, -5, 0)
	jugador._was_on_floor = false
	jugador._jump_buffer_timer = 0.0
	jugador._start_kickspin()
	jugador.velocity.y = -5
	await _esperar_fisica(8)
	_comprobar(jugador.is_on_floor() and jugador._is_kickspinning and not jugador._shape_kickspin.disabled, "Aterrizar no cancela el kickspin ni su hitbox")
	_comprobar(not particulas.emitting, "El kickspin no produce polvo de carrera")
	_pulsar_salto(jugador)
	_comprobar(jugador._jump_buffer_timer == 0.0, "Una pulsación durante kickspin no queda pendiente")
	await _esperar_fisica(40)
	_comprobar(not jugador._is_kickspinning and jugador._shape_kickspin.disabled, "El kickspin termina y desactiva su hitbox")
	jugador._start_kickspin()
	jugador._triple_jump_stage = 2
	particulas.emitting = true
	jugador._start_ground_pound()
	_comprobar(not jugador._is_kickspinning and jugador._shape_kickspin.disabled and jugador._gp_state == 1 and jugador._triple_jump_stage == 0, "El golpe al suelo cancela el kickspin y el triple salto")
	_comprobar(not particulas.emitting, "El golpe al suelo detiene inmediatamente el polvo")
	jugador._gp_state = 0

	jugador._start_crouch_kick()
	jugador._invulnerability_timer = 0.0
	jugador._triple_jump_stage = 2
	jugador.take_damage(1, Vector3.RIGHT)
	_comprobar(not jugador._is_crouch_kicking and jugador._triple_jump_stage == 0, "El daño cancela la patada agachada y el triple salto")

	var catcher := Node3D.new()
	mundo.add_child(catcher)
	jugador._jump_buffer_timer = 0.1
	jugador._triple_jump_stage = 2
	jugador._invulnerability_timer = 0.0
	particulas.emitting = true
	jugador.ser_secuestrado(catcher)
	_comprobar(not particulas.emitting and not jugador.is_physics_processing(), "El secuestro detiene el polvo antes de desactivar la física")
	var vida_antes_secuestro: int = jugador.current_hp
	jugador.take_damage(1, Vector3.RIGHT)
	_comprobar(jugador.current_hp == vida_antes_secuestro, "El jugador no recibe daño accidental mientras está secuestrado")
	_pulsar_salto(jugador)
	_pulsar_salto(jugador)
	_comprobar(jugador._jump_buffer_timer == 0.0 and jugador._triple_jump_stage == 0 and jugador._masheo_secuestro == 2, "El secuestro limpia los saltos y registra el forcejeo")
	jugador.ser_lanzado(Vector3(8, 4, 0))
	_comprobar(jugador._masheo_secuestro == 0 and jugador._skin.position == Vector3.ZERO and jugador._jump_buffer_timer == 0.0, "El lanzamiento limpia el forcejeo y la posición visual")
	await _esperar_fisica(4)
	_comprobar(jugador.velocity.x > 5.0, "El lanzamiento conserva el impulso horizontal tras recuperar la física")

	jugador.set_physics_process(false)
	jugador._invulnerability_timer = 0.3
	jugador._gp_state = 1
	await physics_frame
	jugador._physics_process(0.1)
	_comprobar(jugador._invulnerability_timer < 0.25, "La invulnerabilidad avanza durante el golpe al suelo")
	jugador._is_kickspinning = true
	jugador._jump_buffer_timer = 0.1
	jugador._triple_jump_stage = 2
	jugador._skin.visible = false
	particulas.emitting = true
	jugador._respawn()
	_comprobar(not jugador._is_kickspinning and jugador._jump_buffer_timer == 0.0 and jugador._triple_jump_stage == 0 and jugador._invulnerability_timer == 0.0 and jugador._skin.visible, "El respawn limpia estados de ataque, salto e invulnerabilidad")
	_comprobar(not particulas.emitting, "El respawn detiene el polvo")

	mundo.queue_free()
	_soltar_movimiento()
	print("Fallos: ", fallos)
	quit(1 if fallos else 0)
