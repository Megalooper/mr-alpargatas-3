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

func _instanciar(ruta: String) -> CharacterBody3D:
	var escena := load(ruta) as PackedScene
	if escena == null:
		push_error("No se pudo cargar " + ruta)
		quit(1)
		return null
	var instancia := escena.instantiate() as CharacterBody3D
	if instancia == null or instancia.get_script() == null:
		push_error("No se pudo cargar el personaje de " + ruta)
		quit(1)
		return null
	return instancia

func _preparar_ataque(enemigo: CharacterBody3D) -> void:
	enemigo.set_physics_process(false)
	enemigo.global_position = Vector3.ZERO
	enemigo.velocity = Vector3.ZERO
	enemigo.rotation = Vector3.ZERO
	enemigo.anim_player.stop()
	enemigo._iniciar_carga()

func _golpear(enemigo: CharacterBody3D) -> void:
	enemigo.set_physics_process(true)
	for i in 180:
		await physics_frame
		if enemigo.estado_actual == enemigo.Estado.RECUPERACION:
			break
	enemigo.set_physics_process(false)

func _ejecutar() -> void:
	var mundo := Node3D.new()
	root.add_child(mundo)
	current_scene = mundo
	var piso := StaticBody3D.new()
	var colision := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = Vector3(12, 1, 12)
	colision.shape = forma
	piso.position.y = -0.5
	piso.add_child(colision)
	mundo.add_child(piso)

	var jugador = _instanciar("res://player_3d.tscn")
	var bateador = _instanciar("res://bateador.tscn")
	if jugador == null or bateador == null:
		return
	jugador.add_to_group("Player")
	jugador.position = Vector3(0, 0.1, -1.7)
	bateador.position = Vector3(0, 0.1, 0)
	mundo.add_child(jugador)
	mundo.add_child(bateador)
	jugador.get_node("CameraPivot").set_physics_process(false)
	bateador.set_physics_process(false)
	await _esperar_fisica(40)
	_comprobar(jugador.is_on_floor(), "El jugador real está de pie sobre el suelo")
	var frente_modelo: Vector3 = bateador.get_node("bateador").basis * Vector3.RIGHT
	_comprobar(frente_modelo.is_equal_approx(Vector3.FORWARD), "El frente del modelo coincide con la dirección de movimiento")

	_preparar_ataque(bateador)
	var vida_bateador: int = bateador.vida_actual
	bateador.recibir_dano_fisico()
	_comprobar(bateador.vida_actual == vida_bateador and bateador.estado_actual == bateador.Estado.CARGA, "La carga no se interrumpe al recibir daño")
	await _esperar_fisica(3)
	var vida_jugador: int = jugador.current_hp
	await _golpear(bateador)
	_comprobar(jugador.current_hp == vida_jugador - 1, "El batazo golpea una sola vez al jugador de pie")
	_comprobar(bateador.estado_actual == bateador.Estado.RECUPERACION, "El batazo deja una ventana de recuperación")

	jugador._invulnerability_timer = 0.0
	jugador.velocity = Vector3.ZERO
	jugador.global_position = Vector3(0, 0.1, -1.7)
	await _esperar_fisica(20)
	Input.action_press("crouch")
	await _esperar_fisica(3)
	_preparar_ataque(bateador)
	await _esperar_fisica(3)
	vida_jugador = jugador.current_hp
	await _golpear(bateador)
	_comprobar(jugador.current_hp == vida_jugador, "Agacharse esquiva el batazo con la colisión real del jugador")
	Input.action_release("crouch")
	await _esperar_fisica(5)

	jugador.global_position = Vector3(0, 0.1, -1.7)
	jugador.velocity = Vector3.ZERO
	await _esperar_fisica(15)
	_preparar_ataque(bateador)
	bateador.set_physics_process(true)
	await _esperar_fisica(17)
	var salto := InputEventAction.new()
	salto.action = "jump"
	salto.pressed = true
	Input.parse_input_event(salto)
	Input.flush_buffered_events()
	vida_jugador = jugador.current_hp
	var salto_alto := false
	for i in 100:
		await physics_frame
		salto_alto = salto_alto or jugador.global_position.y > 1.2
		if bateador.estado_actual == bateador.Estado.RECUPERACION:
			break
	bateador.set_physics_process(false)
	_comprobar(salto_alto and jugador.current_hp == vida_jugador, "Un salto suficiente esquiva el batazo con la colisión real")
	salto = InputEventAction.new()
	salto.action = "jump"
	salto.pressed = false
	Input.parse_input_event(salto)
	Input.flush_buffered_events()
	await _esperar_fisica(50)

	_preparar_ataque(bateador)
	bateador.estado_actual = bateador.Estado.RECUPERACION
	bateador.recibir_dano_fisico()
	_comprobar(bateador.vida_actual == vida_bateador - 1 and bateador.estado_actual == bateador.Estado.STUNNED, "El Bateador es vulnerable durante la recuperación")
	_comprobar(bateador.anim_player.current_animation == "hit1", "El primer golpe reproduce hit1")
	jugador.global_position = Vector3(0, 0.1, -4.5)
	jugador.velocity = Vector3.ZERO
	bateador.set_physics_process(true)
	await _esperar_fisica(45)
	_comprobar(bateador.estado_actual != bateador.Estado.STUNNED, "El Bateador se recupera al terminar la animación de daño")

	bateador.set_physics_process(false)
	jugador.global_position = Vector3(0, 0.1, -1.7)
	jugador.velocity = Vector3.ZERO
	await _esperar_fisica(20)
	var pared := StaticBody3D.new()
	var colision_pared := CollisionShape3D.new()
	var forma_pared := BoxShape3D.new()
	forma_pared.size = Vector3(4, 3, 0.2)
	colision_pared.shape = forma_pared
	pared.add_child(colision_pared)
	pared.position = Vector3(0, 1, -0.9)
	mundo.add_child(pared)
	_preparar_ataque(bateador)
	await _esperar_fisica(3)
	vida_jugador = jugador.current_hp
	await _golpear(bateador)
	_comprobar(jugador.current_hp == vida_jugador, "El batazo no atraviesa paredes")
	pared.queue_free()
	await _esperar_fisica(2)

	jugador.set_physics_process(false)
	jugador.global_position = Vector3(0, 0.1, -1.7)
	jugador._invulnerability_timer = 0.0
	bateador.global_position = Vector3.ZERO
	bateador.rotation = Vector3.ZERO
	bateador.velocity = Vector3.ZERO
	bateador._volver_a_patrulla()
	bateador.set_physics_process(true)
	var cargo_automaticamente := false
	for i in 150:
		await physics_frame
		if bateador.estado_actual == bateador.Estado.CARGA:
			cargo_automaticamente = true
			break
	vida_jugador = jugador.current_hp
	var anim_pos_inicial: float = bateador.anim_player.current_animation_position
	await _esperar_fisica(10)
	_comprobar(cargo_automaticamente and bateador.estado_actual == bateador.Estado.CARGA and jugador.current_hp == vida_jugador, "Detecta al jugador y muestra una carga antes del golpe")
	_comprobar(bateador.anim_player.is_playing() and bateador.anim_player.current_animation_position > anim_pos_inicial + 0.03, "La animación de ataque avanza continuamente durante la carga")
	await _esperar_fisica(50)
	_comprobar(jugador.current_hp == vida_jugador - 1, "Tras la carga, el ataque automático golpea al jugador en su alcance")
	bateador.set_physics_process(false)
	jugador.global_position = Vector3(0, 10, -20)
	jugador.velocity = Vector3.ZERO
	var blanco := CharacterBody3D.new()
	blanco.set_script(load("res://tests/enemigo_jugador_prueba.gd"))
	blanco.add_to_group("Player")
	var colision_blanco := CollisionShape3D.new()
	var forma_blanco := CapsuleShape3D.new()
	forma_blanco.radius = 0.3
	forma_blanco.height = 1.0
	colision_blanco.shape = forma_blanco
	colision_blanco.position.y = 0.5
	blanco.add_child(colision_blanco)
	blanco.position = Vector3(0, 0.1, -1.7)
	mundo.add_child(blanco)
	_preparar_ataque(bateador)
	await _esperar_fisica(3)
	await _golpear(bateador)
	_comprobar(blanco.vida == 9, "El mismo batazo solo aplica daño una vez incluso sin invulnerabilidad")
	blanco.global_position = Vector3(0, 0.1, -5)
	_preparar_ataque(bateador)
	bateador.set_physics_process(true)
	for i in 180:
		await physics_frame
		if bateador.estado_actual == bateador.Estado.RECUPERACION:
			break
	blanco.global_position = Vector3(0, 0.1, -1.7)
	await _esperar_fisica(4)
	_comprobar(bateador.anim_player.current_animation == "attack" and blanco.vida == 9, "La parte final del ataque continúa sin hacer daño")
	await _esperar_fisica(80)
	_comprobar(blanco.vida == 9, "Entrar después del barrido no provoca daño tardío")
	blanco.queue_free()
	await _esperar_fisica(2)
	bateador.global_position = Vector3(4.0, 0.1, 0)
	bateador.velocity = Vector3.ZERO
	bateador.estado_actual = bateador.Estado.WANDER
	bateador.direccion_patrulla = Vector3.RIGHT
	bateador.tiempo_patrulla = 8.0
	bateador.set_physics_process(true)
	await _esperar_fisica(180)
	_comprobar(bateador.global_position.y > -0.5 and absf(bateador.global_position.x) < 6.0 and absf(bateador.global_position.z) < 6.0, "El Bateador patrulla sin caerse de la plataforma")
	bateador.set_physics_process(false)
	bateador.global_position = Vector3(0, 45, 0)
	bateador.velocity = Vector3.ZERO
	bateador.vida_actual = 1
	bateador.estado_actual = bateador.Estado.RECUPERACION
	var aterrizaje := [false, 0.0]
	bateador.tree_exiting.connect(func() -> void:
		aterrizaje[0] = bateador.is_on_floor()
		aterrizaje[1] = bateador.global_position.y
	)
	bateador.recibir_dano_fisico()
	_comprobar(bateador.estado_actual == bateador.Estado.DEAD and bateador.anim_player.current_animation == "dead1", "Un golpe mortal reproduce dead1 y desactiva el combate")
	bateador.set_physics_process(true)
	await _esperar_fisica(125)
	_comprobar(is_instance_valid(bateador) and bateador.animacion_muerte_terminada and bateador.global_position.y > 0.1 and bateador.global_position.y < 45.0, "El Bateador sigue cayendo si la animación termina antes del aterrizaje")
	await _esperar_fisica(100)
	_comprobar(not is_instance_valid(bateador) and aterrizaje[0] and aterrizaje[1] > -0.1, "El Bateador se elimina después de tocar el suelo")

	var pisable = _instanciar("res://bateador.tscn")
	if pisable == null:
		return
	pisable.position = Vector3.ZERO
	mundo.add_child(pisable)
	jugador.global_position = Vector3(0, 2.5, 0)
	jugador.velocity = Vector3(0, -2, 0)
	jugador._gp_state = 0
	jugador.set_physics_process(true)
	pisable._iniciar_carga()
	var reboto := false
	for i in 80:
		await physics_frame
		if pisable.estado_actual == pisable.Estado.REBOTE:
			reboto = true
			break
	_comprobar(reboto and pisable.vida_actual == pisable.vida_maxima and pisable.anim_player.current_animation == "bounce" and jugador.velocity.y > 0.0, "Una caída normal interrumpe la carga y rebota sin dañar al Bateador")
	await _esperar_fisica(40)
	_comprobar(pisable.estado_actual != pisable.Estado.REBOTE, "El Bateador termina la animación bounce y recupera su comportamiento")

	jugador.set_physics_process(false)
	jugador.global_position = Vector3(0, 2.5, 0)
	jugador.velocity = Vector3(0, -1, 0)
	jugador._apagar_hitboxes()
	jugador._gp_state = 2
	jugador._shape_pisoton.disabled = false
	pisable.global_position = Vector3.ZERO
	pisable.velocity = Vector3.ZERO
	pisable._iniciar_carga()
	jugador.set_physics_process(true)
	var piso_fuerte := false
	for i in 90:
		await physics_frame
		if pisable.estado_actual == pisable.Estado.STUNNED:
			piso_fuerte = true
			break
	_comprobar(piso_fuerte and pisable.vida_actual == pisable.vida_maxima - 1 and pisable.anim_player.current_animation == "stomp", "El golpe contra el suelo real interrumpe la carga y causa un punto con stomp")
	await _esperar_fisica(15)
	_comprobar(pisable.vida_actual == pisable.vida_maxima - 1, "Una misma caída fuerte no causa daño repetido")
	jugador.set_physics_process(false)
	jugador._gp_state = 0
	jugador._apagar_hitboxes()
	pisable.vida_actual = 1
	pisable._iniciar_carga()
	pisable.recibir_golpe_suelo()
	_comprobar(pisable.estado_actual == pisable.Estado.DEAD and pisable.anim_player.current_animation == "stomp", "Un pisotón mortal reproduce stomp sin pasar por dead1")
	await _esperar_fisica(60)
	_comprobar(not is_instance_valid(pisable), "El Bateador desaparece al terminar stomp mortal")

	mundo.queue_free()
	await process_frame
	print("Fallos: ", fallos)
	quit(1 if fallos else 0)
