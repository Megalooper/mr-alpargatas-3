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

func _esperar_fisica(cantidad: int) -> void:
	for i in cantidad:
		await physics_frame

func _crear_mundo() -> Node3D:
	var mundo := Node3D.new()
	root.add_child(mundo)
	current_scene = mundo
	var piso := StaticBody3D.new()
	var colision := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = Vector3(10, 1, 10)
	colision.shape = forma
	piso.position.y = -0.5
	piso.add_child(colision)
	mundo.add_child(piso)
	return mundo

func _crear_jugador(mundo: Node3D, posicion: Vector3) -> CharacterBody3D:
	var jugador := CharacterBody3D.new()
	jugador.set_script(load("res://tests/enemigo_jugador_prueba.gd"))
	jugador.add_to_group("Player")
	var colision := CollisionShape3D.new()
	var forma := CapsuleShape3D.new()
	forma.height = 1.0
	forma.radius = 0.3
	colision.shape = forma
	colision.position.y = 0.5
	jugador.add_child(colision)
	jugador.position = posicion
	mundo.add_child(jugador)
	return jugador

func _crear_enemigo(mundo: Node3D, ruta: String, posicion: Vector3) -> CharacterBody3D:
	var escena := load(ruta) as PackedScene
	if escena == null:
		push_error("No se pudo cargar " + ruta)
		quit(1)
		return null
	var enemigo := escena.instantiate() as CharacterBody3D
	if enemigo == null or enemigo.get_script() == null:
		push_error("No se pudo cargar el script de " + ruta)
		quit(1)
		return null
	enemigo.position = posicion
	mundo.add_child(enemigo)
	return enemigo

func _crear_blanco(mundo: Node3D, posicion: Vector3) -> Node3D:
	var blanco := Node3D.new()
	blanco.set_script(load("res://tests/enemigo_blanco_prueba.gd"))
	blanco.position = posicion
	var hurtbox := Area3D.new()
	hurtbox.name = "HurtBox"
	var colision := CollisionShape3D.new()
	var forma := SphereShape3D.new()
	forma.radius = 0.15
	colision.shape = forma
	colision.position.y = 0.55
	hurtbox.add_child(colision)
	blanco.add_child(hurtbox)
	mundo.add_child(blanco)
	return blanco

func _crear_pared(mundo: Node3D, posicion: Vector3, tamano: Vector3) -> StaticBody3D:
	var pared := StaticBody3D.new()
	var colision := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = tamano
	colision.shape = forma
	pared.add_child(colision)
	pared.position = posicion
	mundo.add_child(pared)
	return pared

func _capturar(catcher: CharacterBody3D, jugador: CharacterBody3D) -> bool:
	catcher.set_physics_process(false)
	catcher.global_position = Vector3(0, 0.1, 0)
	catcher.velocity = Vector3.ZERO
	catcher.rotation = Vector3.ZERO
	jugador.global_position = Vector3(0, 0.1, -0.7)
	jugador.velocity = Vector3.ZERO
	await _esperar_fisica(3)
	catcher.jugador_objetivo = jugador
	catcher.estado_actual = catcher.Estado.CHASE
	catcher._on_area_agarre_body_entered(jugador)
	catcher.set_physics_process(true)
	for i in 100:
		await physics_frame
		if catcher.estado_actual == catcher.Estado.HOLDING:
			return true
	return false

func _ejecutar() -> void:
	var mundo := _crear_mundo()
	var jugador = _crear_jugador(mundo, Vector3(7, 0, 0))
	var sapo = _crear_enemigo(mundo, "res://sapito.tscn", Vector3(3.2, 0.1, 0))
	if sapo == null:
		return
	sapo.decision_timer.stop()
	sapo.current_state = sapo.State.WANDER
	sapo.move_dir = Vector3.RIGHT
	await _esperar_fisica(180)
	_comprobar(is_instance_valid(sapo) and sapo.global_position.y > -0.5 and absf(sapo.global_position.x) < 5.0 and absf(sapo.global_position.z) < 5.0, "El sapito patrulla sin caerse de una plataforma")
	sapo.global_position = Vector3(3.0, 0.1, 0)
	sapo.velocity = Vector3.ZERO
	sapo.target_player = jugador
	sapo.current_state = sapo.State.CHASE
	await _esperar_fisica(120)
	_comprobar(sapo.global_position.y > -0.5 and sapo.global_position.x < 4.7, "El sapito frena al perseguir al jugador al otro lado del borde")
	_comprobar(not sapo._ruta_ataque_segura(Vector3.RIGHT), "El sapito rechaza un salto de ataque sin espacio para aterrizar")
	sapo.global_position = Vector3.ZERO
	sapo.velocity = Vector3.ZERO
	await _esperar_fisica(2)
	_comprobar(sapo._ruta_ataque_segura(Vector3.RIGHT), "El sapito puede atacar cuando dispone de suelo suficiente")
	jugador.global_position = Vector3(1.8, 0, 0)
	sapo.attack_cooldown = 0.0
	var sapo_ataco := false
	for i in 150:
		await physics_frame
		if sapo.current_state == sapo.State.ATTACK:
			sapo_ataco = true
			break
	_comprobar(sapo_ataco, "El sapito ejecuta su ataque cuando hay espacio suficiente")
	jugador.global_position = Vector3(7, 0, 0)
	sapo.current_state = sapo.State.IDLE
	sapo.velocity = Vector3.ZERO
	for centro in [20.0, 22.8]:
		var plataforma := StaticBody3D.new()
		var colision := CollisionShape3D.new()
		var forma := BoxShape3D.new()
		forma.size = Vector3(2, 1, 6)
		colision.shape = forma
		plataforma.add_child(colision)
		plataforma.position = Vector3(centro, -0.5, 0)
		mundo.add_child(plataforma)
	sapo.set_physics_process(false)
	sapo.global_position = Vector3(20.8, 0.1, 0)
	await _esperar_fisica(2)
	_comprobar(not sapo._direccion_segura(Vector3.RIGHT, sapo.chase_speed), "El sapito detecta un hueco incluso si hay otra plataforma detrás")
	sapo.global_position = Vector3.ZERO
	sapo.set_physics_process(true)
	var obstaculo := _crear_pared(mundo, Vector3(1.5, 1, 0), Vector3(0.3, 2, 2))
	jugador.global_position = Vector3(3.5, 0, 0)
	sapo.target_player = jugador
	sapo.current_state = sapo.State.CHASE
	sapo.velocity = Vector3.ZERO
	var desvio_sapo := 0.0
	for i in 150:
		await physics_frame
		desvio_sapo = maxf(desvio_sapo, absf(sapo.global_position.z))
		if desvio_sapo > 0.5:
			break
	_comprobar(desvio_sapo > 0.5, "El sapito busca un desvío al perseguir junto a una pared")
	obstaculo.queue_free()
	await _esperar_fisica(2)
	sapo.global_position = Vector3.ZERO
	sapo.probabilidad_drop = 0.0
	sapo.current_state = sapo.State.IDLE
	sapo.velocity = Vector3.ZERO
	jugador.global_position = Vector3(0, 0.8, 0)
	jugador.velocity.y = -2.0
	var captor := Node3D.new()
	mundo.add_child(captor)
	jugador._secuestrador_actual = captor
	await _esperar_fisica(6)
	_comprobar(not sapo.is_squashed and jugador.vida == 10, "Un jugador secuestrado no activa pisotones ni daño por contacto")
	jugador._secuestrador_actual = null
	await _esperar_fisica(6)
	_comprobar(sapo.is_squashed and jugador.velocity.y > 0.0, "La hitbox superior permite pisar al sapito y rebotar")
	captor.queue_free()
	await create_timer(2.2).timeout
	_comprobar(not is_instance_valid(sapo), "El sapito pisado completa su muerte")
	jugador.global_position = Vector3(7, 0, 0)
	await _esperar_fisica(2)
	var sapo_golpeado = _crear_enemigo(mundo, "res://sapito.tscn", Vector3(0, 0.1, 0))
	sapo_golpeado.probabilidad_drop = 0.0
	sapo_golpeado.recibir_dano_fisico()
	_comprobar(sapo_golpeado.current_state == sapo_golpeado.State.HURT and Vector2(sapo_golpeado.velocity.x, sapo_golpeado.velocity.z).length() > 5.0, "Una patada convierte al sapito en proyectil")
	await _esperar_fisica(140)
	_comprobar(not is_instance_valid(sapo_golpeado), "El sapito golpeado termina su fase de proyectil")

	var catcher = _crear_enemigo(mundo, "res://catcher.tscn", Vector3(3.0, 0.1, 0))
	if catcher == null:
		return
	catcher.jugador_objetivo = jugador
	catcher.estado_actual = catcher.Estado.CHASE
	await _esperar_fisica(120)
	_comprobar(catcher.global_position.y > -0.5 and catcher.global_position.x < 4.7, "El Catcher no persigue al jugador hacia el vacío")
	obstaculo = _crear_pared(mundo, Vector3(1.5, 1, 0), Vector3(0.3, 2, 2))
	catcher.global_position = Vector3.ZERO
	catcher.velocity = Vector3.ZERO
	jugador.global_position = Vector3(3.5, 0, 0)
	var desvio_catcher := 0.0
	for i in 150:
		await physics_frame
		desvio_catcher = maxf(desvio_catcher, absf(catcher.global_position.z))
		if desvio_catcher > 0.5:
			break
	_comprobar(desvio_catcher > 0.5, "El Catcher busca un desvío al perseguir junto a una pared")
	obstaculo.queue_free()
	jugador.global_position = Vector3(7, 0, 0)
	await _esperar_fisica(2)
	catcher.jugador_objetivo = null
	catcher.estado_actual = catcher.Estado.WANDER
	catcher.espera_reaccion = 10.0
	catcher.direccion_wander = Vector3.RIGHT
	catcher.timer_wander = 4.0
	await _esperar_fisica(180)
	_comprobar(catcher.global_position.y > -0.5 and absf(catcher.global_position.x) < 5.0 and absf(catcher.global_position.z) < 5.0, "El Catcher patrulla sin caerse de la plataforma")
	catcher.jugador_objetivo = jugador
	catcher.estado_actual = catcher.Estado.CHASE
	catcher._on_area_agarre_body_entered(jugador)
	_comprobar(catcher.estado_actual == catcher.Estado.GRAB_ATTEMPT and jugador._secuestrador_actual == null, "El Catcher inicia grab sin capturar inmediatamente al jugador")
	jugador.global_position = Vector3(-3, 0.1, 0)
	await _esperar_fisica(75)
	_comprobar(jugador._secuestrador_actual == null and catcher.estado_actual != catcher.Estado.HOLDING, "Un jugador desplazado fuera del área no es capturado")
	catcher.recibir_dano_fisico()
	_comprobar(catcher.estado_actual == catcher.Estado.STUNNED and catcher.anim_player.current_animation == "hit1", "Un golpe aturde al Catcher")
	catcher.recibir_dano_fisico()
	_comprobar(catcher.anim_player.current_animation == "hit2", "El Catcher alterna las animaciones de daño")
	catcher.hp_actual = catcher.hp_maximo
	var capturado := await _capturar(catcher, jugador)
	_comprobar(capturado and jugador._secuestrador_actual == catcher, "El Catcher captura al jugador durante grab y pasa a hold")
	var pared := _crear_pared(mundo, Vector3(2.0, 1.5, 0), Vector3(0.5, 3.0, 3.0))
	catcher.global_position = Vector3(1.0, 0.1, 0)
	catcher.direccion_huida = Vector3.RIGHT
	catcher.tiempo_cambio_huida = 0.0
	await _esperar_fisica(3)
	_comprobar(catcher.estado_actual == catcher.Estado.HOLDING and catcher._direccion_segura(catcher.direccion_huida, catcher.vel_secuestro), "El Catcher busca una ruta segura ante una pared")
	pared.queue_free()
	await _esperar_fisica(2)
	catcher.global_position = Vector3(3.4, 0.1, 0)
	catcher.velocity = Vector3.ZERO
	catcher.direccion_huida = Vector3.RIGHT
	catcher.tiempo_cambio_huida = 10.0
	catcher.tiempo_huida = 0.0
	for i in 60:
		await physics_frame
		if catcher.estado_actual == catcher.Estado.THROWING:
			break
	_comprobar(catcher.estado_actual == catcher.Estado.THROWING and catcher.global_position.x > 3.4 and catcher.global_position.x < 4.2, "El Catcher se aproxima al borde y prepara el lanzamiento sin caerse")
	await _esperar_fisica(30)
	_comprobar(jugador._secuestrador_actual == null and jugador.ultimo_impulso.length() > 5.0, "El lanzamiento libera al jugador con impulso")
	capturado = await _capturar(catcher, jugador)
	catcher.recibir_golpe_suelo()
	_comprobar(capturado and jugador._secuestrador_actual == null and catcher.hp_actual == catcher.hp_maximo - 1 and catcher.estado_actual == catcher.Estado.STUNNED and catcher.anim_player.current_animation == "stomp", "Un pisotón durante la huida libera al jugador y aturde al Catcher")
	catcher.hp_actual = catcher.hp_maximo
	capturado = await _capturar(catcher, jugador)
	catcher.soltar_por_forcejeo()
	_comprobar(capturado and jugador._secuestrador_actual == null and catcher.estado_actual == catcher.Estado.STUNNED and catcher.anim_player.current_animation == "realese", "El forcejeo libera al jugador y reproduce realese")
	capturado = await _capturar(catcher, jugador)
	catcher._iniciar_lanzamiento()
	catcher.hp_actual = 1
	catcher.recibir_dano_fisico()
	_comprobar(capturado and jugador._secuestrador_actual == null and catcher.hp_actual == 0 and catcher.estado_actual == catcher.Estado.DEAD and catcher.anim_player.current_animation == "dead", "Un golpe mortal libera al jugador y reproduce dead")
	await create_timer(0.5).timeout
	_comprobar(is_instance_valid(catcher), "El Catcher permanece mientras se reproduce su animación de muerte")
	await create_timer(0.8).timeout
	_comprobar(not is_instance_valid(catcher), "El Catcher se elimina tras completar la animación de muerte")
	jugador.queue_free()
	await _esperar_fisica(2)

	var jugador_mago = _crear_jugador(mundo, Vector3(30, 0, -8))
	var mago = _crear_enemigo(mundo, "res://sapo_mago.tscn", Vector3(0, 2, 0))
	if mago == null:
		return
	await _esperar_fisica(2)
	mago.espera_idle = 0.0
	var recorrido_idle := 0.0
	for i in 180:
		await physics_frame
		recorrido_idle = maxf(recorrido_idle, Vector2(mago.global_position.x, mago.global_position.z).length())
	_comprobar(recorrido_idle > 0.2 and recorrido_idle < 2.5, "El mago flota y se desplaza cerca de su posición inicial sin atacar")
	mago.global_position = Vector3(4, 2, 0)
	_comprobar(mago._direccion_vuelo_segura(Vector3.RIGHT), "El mago puede volar hacia un precipicio libre de obstáculos")
	mago.destino_idle = Vector3(7, 2, 0)
	await _esperar_fisica(150)
	_comprobar(mago.global_position.x > 5.0 and mago.global_position.y > 1.5, "El mago vuela sobre el borde sin caer")
	jugador_mago.global_position = Vector3(0, 0, -8)
	mago.global_position = Vector3(0, 2, 0)
	mago.velocity = Vector3.ZERO
	mago._on_jugador_detectado(jugador_mago)
	mago.timer_ataque.wait_time = 1000.0
	mago.timer_ataque.start()
	var posicion_mago: Vector3 = mago.global_position
	for i in 240:
		await physics_frame
	_comprobar(mago.global_position.distance_to(posicion_mago) > 0.2 and mago.global_position.y > 1.5, "El mago se mueve durante el combate sin perder altura")
	mago.global_position = Vector3(0, 2, 0)
	mago.velocity = Vector3.ZERO
	mago._cambiar_estado(mago.Estado.IDLE, "idle")
	mago._on_jugador_detectado(jugador_mago)
	mago._iniciar_carga()
	await create_timer(0.5).timeout
	mago._cambiar_estado(mago.Estado.COMBATE, "levitate")
	mago._iniciar_carga()
	await create_timer(0.9).timeout
	_comprobar(mago.estado_actual == mago.Estado.CARGANDO and mundo.get_node_or_null("BolaFuego") == null, "Una carga interrumpida no dispara durante una carga posterior")
	await create_timer(1.0).timeout
	var bola = mundo.get_node_or_null("BolaFuego")
	_comprobar(bola != null and bola.global_position.z < mago.global_position.z, "El mago dispara desde delante hacia el jugador")
	if bola != null:
		bola.set_physics_process(false)
		bola.monitoring = false
		var golpe := Area3D.new()
		golpe.name = "HitboxGolpe"
		bola._on_area_entered(golpe)
		_comprobar(bola.reflejada and bola.objetivo_actual == mago, "La patada refleja el proyectil hacia el mago")
		golpe.free()
	mago.aturdir()
	_comprobar(mago.estado_actual == mago.Estado.MAREADO and Vector2(mago.velocity.x, mago.velocity.z).is_zero_approx(), "Al quedar mareado, el mago detiene el desplazamiento horizontal")
	mago.set_physics_process(false)

	var spawner = load("res://sapo_spawner.tscn").instantiate()
	spawner.position = Vector3(0, 0.1, 0)
	mundo.add_child(spawner)
	spawner._on_timer_timeout()
	var sapo_nuevo = spawner.sapos_paridos[0]
	_comprobar(not sapo_nuevo.is_physics_processing(), "El sapito no pelea con la animación de aparición")
	await create_timer(0.7).timeout
	_comprobar(sapo_nuevo.is_physics_processing() and sapo_nuevo.global_position.y > -0.5, "El sapito recupera su física tras salir del nido")
	sapo_nuevo.queue_free()
	spawner.queue_free()
	await _esperar_fisica(2)

	var player = _crear_enemigo(mundo, "res://player_3d.tscn", Vector3(-2, 0.1, 0))
	if player == null:
		return
	player.get_node("CameraPivot").set_physics_process(false)
	await _esperar_fisica(35)
	var blanco_delante = _crear_blanco(mundo, player.global_position + Vector3(0.5, 0, 0))
	var blanco_detras = _crear_blanco(mundo, player.global_position + Vector3(-0.4, 0, 0))
	player._last_movement_direction = Vector3.RIGHT
	player._skin.rotation.y = PI / 2.0
	player._start_kick()
	await _esperar_fisica(6)
	_comprobar(blanco_delante.golpes == 1 and blanco_detras.golpes == 0, "La patada golpea delante del personaje y no detrás al girar")

	await create_timer(5.2).timeout
	mundo.queue_free()
	await process_frame

	mundo = _crear_mundo()
	var jugador_debajo := _crear_jugador(mundo, Vector3.ZERO)
	var libelula = _crear_enemigo(mundo, "res://libelula.tscn", Vector3(0, 5, 0))
	if libelula == null:
		return
	var aterrizaje := [false, 0.0]
	libelula.tree_exiting.connect(func() -> void:
		aterrizaje[0] = libelula.is_on_floor()
		aterrizaje[1] = libelula.global_position.y
	)
	libelula.hp_actual = 1
	libelula.recibir_dano_fisico()
	await _esperar_fisica(25)
	_comprobar(is_instance_valid(libelula) and libelula.animacion_muerte_terminada and libelula.global_position.y < 5.0 and libelula.global_position.y > 0.1, "La libélula sigue cayendo después de terminar su animación de muerte")
	await _esperar_fisica(70)
	_comprobar(not is_instance_valid(libelula) and aterrizaje[0] and aterrizaje[1] > -0.5, "La libélula atraviesa al jugador y desaparece al tocar el suelo")
	jugador_debajo.queue_free()

	libelula = _crear_enemigo(mundo, "res://libelula.tscn", Vector3(0, 1, 0))
	libelula.hp_actual = 1
	libelula.recibir_dano_fisico()
	libelula.anim_player.speed_scale = 0.1
	await _esperar_fisica(45)
	_comprobar(is_instance_valid(libelula) and libelula.is_on_floor() and not libelula.animacion_muerte_terminada, "La libélula permanece en el suelo hasta que termina su animación")
	await _esperar_fisica(140)
	_comprobar(not is_instance_valid(libelula), "La libélula desaparece después de terminar su animación en el suelo")

	libelula = _crear_enemigo(mundo, "res://libelula.tscn", Vector3(20, 2, 0))
	libelula.hp_actual = 1
	libelula.recibir_dano_fisico()
	await _esperar_fisica(315)
	_comprobar(not is_instance_valid(libelula), "Una libélula sin suelo se elimina tras el límite de seguridad")

	catcher = _crear_enemigo(mundo, "res://catcher.tscn", Vector3(0, 10, 0))
	catcher.hp_actual = 1
	var aterrizaje_catcher := [false]
	catcher.tree_exiting.connect(func() -> void: aterrizaje_catcher[0] = catcher.is_on_floor())
	catcher.recibir_dano_fisico()
	await _esperar_fisica(60)
	_comprobar(is_instance_valid(catcher) and catcher.animacion_muerte_terminada and catcher.global_position.y > 0.1, "El Catcher espera el aterrizaje si dead termina en el aire")
	await _esperar_fisica(60)
	_comprobar(not is_instance_valid(catcher) and aterrizaje_catcher[0], "El Catcher aterriza antes de desaparecer")
	mundo.queue_free()
	await process_frame
	print("Fallos: ", fallos)
	quit(1 if fallos else 0)
