extends CharacterBody3D

const TerrenoSeguro = preload("res://terreno_seguro.gd")
const EfectoDesaparicion = preload("res://efecto_desaparicion.gd")
const MOMENTO_AGARRE := 0.75
const MOMENTO_LANZAMIENTO := 0.75

enum Estado { WANDER, NOTICE, CHASE, GRAB_ATTEMPT, HOLDING, THROWING, STUNNED, DEAD }

@export_group("Movimiento")
@export var vel_caminar := 2.0
@export var vel_persecucion := 5.5
@export var vel_secuestro := 4.5
@export var gravedad := 15.0
@export var hp_maximo := 3

@export_group("Secuestro")
@export_range(0.05, 2.0, 0.05) var ventana_esquiva := 0.2
@export_range(1.0, 10.0, 0.1) var duracion_huida := 3.5
@export_range(1, 30, 1) var pulsaciones_escape := 9
@export var fuerza_lanzamiento := 22.0
@export var fuerza_minima_lanzamiento := 6.0
@export var impulso_vertical := 4.5

@onready var anim_player: AnimationPlayer = $catcher/AnimationPlayer
@onready var esqueleto: Skeleton3D = $catcher/Armature_002/Skeleton3D
@onready var zona_vision: Area3D = $ZonaVision
@onready var area_agarre: Area3D = $AreaAgarre
@onready var zona_cabeza: Area3D = $ZonaCabeza
@onready var punto_agarre: Marker3D = $PuntoAgarre

var estado_actual := Estado.WANDER
var jugador_objetivo: CharacterBody3D
var direccion_wander := Vector3.ZERO
var timer_wander := 0.0
var direccion_huida := Vector3.ZERO
var hp_actual := 3
var siguiente_hit := 1
var espera_reaccion := 0.0
var direccion_desvio := Vector3.ZERO
var tiempo_desvio := 0.0
var tiempo_huida := 0.0
var tiempo_cambio_huida := 0.0
var tiempo_aviso_agarre := 0.0
var agarrado := false
var pulsaciones_forcejeo := 0
var posicion_inicial_agarre := Vector3.ZERO
var tiempo_ajuste_agarre := 0.0
var hueso_mano := -1
var animacion_muerte_terminada := false
var tiempo_muerte := 0.0


func _ready() -> void:
	hp_actual = hp_maximo
	hueso_mano = esqueleto.find_bone("Bone.007.L")
	if hueso_mano < 0:
		push_error("El Catcher no encuentra el hueso de la mano para sujetar al jugador.")
	anim_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	anim_player.animation_finished.connect(_on_anim_finished)
	anim_player.play("idle")


func _physics_process(delta: float) -> void:
	espera_reaccion = maxf(espera_reaccion - delta, 0.0)
	if not is_on_floor():
		velocity.y -= gravedad * delta

	match estado_actual:
		Estado.WANDER:
			_procesar_wander(delta)
			if espera_reaccion <= 0.0:
				_buscar_jugador()
		Estado.NOTICE:
			_detener_horizontal(delta)
			if _jugador_disponible():
				_mirar(jugador_objetivo.global_position - global_position, delta)
		Estado.CHASE:
			_procesar_chase(delta)
		Estado.GRAB_ATTEMPT:
			_detener_horizontal(delta)
			tiempo_aviso_agarre += delta
			if not agarrado and tiempo_aviso_agarre + 0.000001 >= maxf(ventana_esquiva, 0.01):
				_intentar_agarrar()
				if not agarrado:
					_entrar_stun("realese")
		Estado.HOLDING:
			_procesar_huida(delta)
		Estado.THROWING:
			_detener_horizontal(delta)
			_mirar(direccion_huida, delta)
			if agarrado and anim_player.current_animation_position >= anim_player.get_animation("throw").length * MOMENTO_LANZAMIENTO:
				_lanzar_jugador()
		Estado.STUNNED, Estado.DEAD:
			_detener_horizontal(delta)

	if estado_actual != Estado.DEAD:
		_comprobar_pisada()
	move_and_slide()
	if agarrado:
		_colocar_jugador_agarrado(delta)
	if estado_actual == Estado.DEAD:
		tiempo_muerte += delta
		if animacion_muerte_terminada and is_on_floor():
			EfectoDesaparicion.eliminar(self)
		elif animacion_muerte_terminada and tiempo_muerte >= 5.0 and not is_on_floor():
			push_warning("El Catcher murió sin encontrar suelo; se elimina para evitar una caída indefinida.")
			EfectoDesaparicion.eliminar(self)


func _exit_tree() -> void:
	_liberar_aviso_agarre()
	if agarrado:
		_liberar_jugador(Vector3.ZERO)


func get_pulsaciones_escape() -> int:
	return maxi(pulsaciones_escape, 1)


func registrar_forcejeo(pulsaciones: int) -> void:
	if agarrado:
		pulsaciones_forcejeo = clampi(pulsaciones, 0, get_pulsaciones_escape() - 1)


func _jugador_disponible() -> bool:
	return is_instance_valid(jugador_objetivo) and not jugador_objetivo.get("_is_dead") and jugador_objetivo.get("_secuestrador_actual") == null


func _direccion_segura(direccion: Vector3, rapidez: float) -> bool:
	return TerrenoSeguro.trayecto_seguro(self, direccion, maxf(0.9, rapidez * 0.25)) \
		and not TerrenoSeguro.tiene_pared(self, direccion, 0.8)


func _mover_horizontal(direccion: Vector3, rapidez: float, delta: float) -> void:
	var actual := Vector3(velocity.x, 0.0, velocity.z)
	if not actual.is_zero_approx() and not _direccion_segura(actual, actual.length()):
		actual = Vector3.ZERO
	actual = actual.move_toward(direccion * rapidez, 10.0 * delta)
	if not actual.is_zero_approx() and not _direccion_segura(actual, actual.length()):
		actual = Vector3.ZERO
	velocity.x = actual.x
	velocity.z = actual.z
	if not direccion.is_zero_approx():
		_mirar(direccion, delta)


func _detener_horizontal(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)


func _mirar(direccion: Vector3, delta: float) -> void:
	direccion.y = 0.0
	if not direccion.is_zero_approx():
		rotation.y = lerp_angle(rotation.y, atan2(-direccion.x, -direccion.z), clampf(8.0 * delta, 0.0, 1.0))


func _procesar_wander(delta: float) -> void:
	timer_wander -= delta
	if timer_wander <= 0.0:
		timer_wander = randf_range(1.5, 3.5)
		if randf() < 0.3:
			direccion_wander = Vector3.ZERO
			anim_player.play("idle", 0.2)
		else:
			direccion_wander = Vector3.FORWARD.rotated(Vector3.UP, randf_range(-PI, PI))
			anim_player.play("walk", 0.2)
	if direccion_wander.is_zero_approx():
		_detener_horizontal(delta)
	elif _direccion_segura(direccion_wander, vel_caminar):
		_mover_horizontal(direccion_wander, vel_caminar, delta)
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		direccion_wander = Vector3.ZERO
		timer_wander = 0.3
		anim_player.play("idle", 0.2)


func _buscar_jugador() -> void:
	for body in zona_vision.get_overlapping_bodies():
		_on_zona_vision_body_entered(body)
		if estado_actual != Estado.WANDER:
			return


func _procesar_chase(delta: float) -> void:
	if not _jugador_disponible():
		_volver_a_wander()
		return
	if jugador_objetivo in area_agarre.get_overlapping_bodies():
		_iniciar_aviso_agarre()
		return
	var direccion := jugador_objetivo.global_position - global_position
	direccion.y = 0.0
	direccion = direccion.normalized()
	if tiempo_desvio > 0.0:
		tiempo_desvio = maxf(tiempo_desvio - delta, 0.0)
		if _direccion_segura(direccion_desvio, vel_caminar):
			_mover_horizontal(direccion_desvio, vel_caminar, delta)
			return
		tiempo_desvio = 0.0
	if not direccion.is_zero_approx() and _direccion_segura(direccion, vel_persecucion):
		_mover_horizontal(direccion, vel_persecucion, delta)
	elif not direccion.is_zero_approx() and TerrenoSeguro.tiene_pared(self, direccion, 0.8):
		direccion_desvio = TerrenoSeguro.buscar_desvio(self, direccion, 1.0, 0.8)
		if not direccion_desvio.is_zero_approx():
			tiempo_desvio = 0.8
		_detener_horizontal(delta)
	else:
		_detener_horizontal(delta)
		_mirar(direccion, delta)


func _iniciar_aviso_agarre() -> void:
	if estado_actual != Estado.CHASE or not _jugador_disponible():
		return
	if not jugador_objetivo.has_method("iniciar_aviso_agarre") or not jugador_objetivo.iniciar_aviso_agarre(self):
		return
	estado_actual = Estado.GRAB_ATTEMPT
	tiempo_aviso_agarre = 0.0
	velocity.x = 0.0
	velocity.z = 0.0
	var duracion_agarre := anim_player.get_animation("grab").length * MOMENTO_AGARRE
	anim_player.speed_scale = duracion_agarre / maxf(ventana_esquiva, 0.01)
	anim_player.play("grab", 0.05)


func _intentar_agarrar() -> void:
	if not _jugador_disponible() or not jugador_objetivo.has_method("ser_secuestrado"):
		return
	if not jugador_objetivo.esta_en_aviso_agarre(self):
		return
	if jugador_objetivo not in area_agarre.get_overlapping_bodies():
		return
	posicion_inicial_agarre = jugador_objetivo.global_position
	tiempo_ajuste_agarre = 0.0
	pulsaciones_forcejeo = 0
	agarrado = true
	_liberar_aviso_agarre()
	jugador_objetivo.ser_secuestrado(self)


func _liberar_aviso_agarre() -> void:
	if is_instance_valid(jugador_objetivo) and jugador_objetivo.has_method("terminar_aviso_agarre"):
		jugador_objetivo.terminar_aviso_agarre(self)


func cancelar_aviso_agarre(jugador: Node3D) -> void:
	if estado_actual == Estado.GRAB_ATTEMPT and not agarrado and jugador == jugador_objetivo:
		_volver_a_wander()


func _colocar_jugador_agarrado(delta: float) -> void:
	if not is_instance_valid(jugador_objetivo):
		agarrado = false
		_volver_a_wander()
		return
	var destino := punto_agarre.global_position
	if hueso_mano >= 0:
		destino = esqueleto.to_global(esqueleto.get_bone_global_pose(hueso_mano).origin) + Vector3.DOWN * 0.15
	tiempo_ajuste_agarre = minf(tiempo_ajuste_agarre + delta, 0.2)
	jugador_objetivo.global_position = posicion_inicial_agarre.lerp(destino, tiempo_ajuste_agarre / 0.2)
	jugador_objetivo.rotation = Vector3(0.0, rotation.y, 0.0)


func _elegir_huida() -> Vector3:
	var mejor := Vector3.ZERO
	var mejor_puntuacion := INF
	var angulo_base := randf_range(-PI, PI)
	for i in 12:
		var direccion := Vector3.FORWARD.rotated(Vector3.UP, angulo_base + TAU * float(i) / 12.0)
		if not _direccion_segura(direccion, vel_secuestro):
			continue
		var distancia_borde := 5.0
		for paso in range(2, 6):
			var distancia := float(paso) * 0.8
			if TerrenoSeguro.tiene_pared(self, direccion, distancia):
				distancia_borde = 6.0
				break
			if not TerrenoSeguro.trayecto_seguro(self, direccion, distancia):
				distancia_borde = distancia
				break
		var puntuacion := distancia_borde + randf_range(0.0, 0.8)
		if puntuacion < mejor_puntuacion:
			mejor_puntuacion = puntuacion
			mejor = direccion
	return mejor


func _procesar_huida(delta: float) -> void:
	if not agarrado or not is_instance_valid(jugador_objetivo):
		_volver_a_wander()
		return
	tiempo_huida += delta
	tiempo_cambio_huida -= delta
	if tiempo_huida >= duracion_huida:
		_iniciar_lanzamiento()
		return
	var pared_delante := not direccion_huida.is_zero_approx() and TerrenoSeguro.tiene_pared(self, direccion_huida, 0.8)
	var distancia_seguridad := maxf(0.9, vel_secuestro * 0.25)
	if not direccion_huida.is_zero_approx() and not pared_delante and not TerrenoSeguro.trayecto_seguro(self, direccion_huida, distancia_seguridad):
		_iniciar_lanzamiento()
		return
	if tiempo_cambio_huida <= 0.0 or direccion_huida.is_zero_approx() or pared_delante:
		direccion_huida = _elegir_huida()
		tiempo_cambio_huida = randf_range(0.45, 0.8)
		if direccion_huida.is_zero_approx():
			_iniciar_lanzamiento()
			return
	_mover_horizontal(direccion_huida, vel_secuestro, delta)


func _iniciar_lanzamiento() -> void:
	estado_actual = Estado.THROWING
	velocity.x = 0.0
	velocity.z = 0.0
	anim_player.play("throw", 0.1)


func _lanzar_jugador() -> void:
	var maximo_forcejeo := get_pulsaciones_escape() - 1
	var progreso := 0.0
	if maximo_forcejeo > 0:
		progreso = float(pulsaciones_forcejeo) / float(maximo_forcejeo)
	var fuerza := lerpf(fuerza_lanzamiento, fuerza_minima_lanzamiento, progreso)
	_liberar_jugador(-global_transform.basis.z * fuerza + Vector3.UP * impulso_vertical)


func _liberar_jugador(impulso: Vector3) -> void:
	var jugador := jugador_objetivo
	agarrado = false
	jugador_objetivo = null
	if is_instance_valid(jugador) and jugador.has_method("ser_lanzado") and jugador.get("_secuestrador_actual") == self:
		jugador.ser_lanzado(impulso)


func soltar_por_forcejeo() -> void:
	if agarrado and estado_actual in [Estado.GRAB_ATTEMPT, Estado.HOLDING, Estado.THROWING]:
		_liberar_jugador(global_transform.basis.z * 5.0 + Vector3.UP * 5.0)
		_entrar_stun("realese")


func _comprobar_pisada() -> void:
	for body in zona_cabeza.get_overlapping_bodies():
		if body is CharacterBody3D and body.is_in_group("Player") and not body.get("_is_dead") and body.get("_secuestrador_actual") == null:
			if body.get("_gp_state") == 0 and body.velocity.y <= 0.0 and body.global_position.y >= global_position.y + 0.9:
				body.velocity.y = body.jump_velocity * 0.8
				return


func recibir_dano_fisico() -> void:
	_recibir_golpe(false)


func recibir_golpe_suelo() -> void:
	_recibir_golpe(true)


func _recibir_golpe(pisoton: bool) -> void:
	if estado_actual == Estado.DEAD:
		return
	hp_actual -= 1
	if agarrado:
		_liberar_jugador(global_transform.basis.z * 5.0 + Vector3.UP * 5.0)
	if hp_actual <= 0:
		_morir(pisoton)
	else:
		var animacion := "stomp" if pisoton else "hit%d" % siguiente_hit
		if not pisoton:
			siguiente_hit = 2 if siguiente_hit == 1 else 1
		_entrar_stun(animacion)


func _entrar_stun(animacion: String) -> void:
	_liberar_aviso_agarre()
	estado_actual = Estado.STUNNED
	velocity.x = 0.0
	velocity.z = 0.0
	anim_player.speed_scale = 1.0
	anim_player.play(animacion, 0.1)


func _morir(pisoton: bool) -> void:
	_liberar_aviso_agarre()
	estado_actual = Estado.DEAD
	velocity.x = 0.0
	velocity.z = 0.0
	collision_layer = 0
	for jugador in get_tree().get_nodes_in_group("Player"):
		if jugador is PhysicsBody3D:
			add_collision_exception_with(jugador)
	$HurtBox/CollisionShape3D.set_deferred("disabled", true)
	$ZonaVision/CollisionShape3D.set_deferred("disabled", true)
	$AreaAgarre/CollisionShape3D.set_deferred("disabled", true)
	$ZonaCabeza/CollisionShape3D.set_deferred("disabled", true)
	anim_player.speed_scale = 1.0
	anim_player.play("stomp" if pisoton else "dead", 0.1)


func _on_anim_finished(nombre: String) -> void:
	if estado_actual == Estado.DEAD:
		if nombre == "stomp":
			anim_player.play("dead", 0.1)
		elif nombre == "dead":
			animacion_muerte_terminada = true
	elif nombre == "notice" and estado_actual == Estado.NOTICE:
		if _jugador_disponible():
			estado_actual = Estado.CHASE
			anim_player.play("run", 0.15)
		else:
			_volver_a_wander()
	elif nombre == "grab" and estado_actual == Estado.GRAB_ATTEMPT:
		anim_player.speed_scale = 1.0
		if agarrado:
			estado_actual = Estado.HOLDING
			tiempo_huida = 0.0
			tiempo_cambio_huida = 0.0
			direccion_huida = Vector3.ZERO
			anim_player.play("hold", 0.1)
		else:
			_entrar_stun("realese")
	elif nombre == "throw" and estado_actual == Estado.THROWING:
		if agarrado:
			_lanzar_jugador()
		_volver_a_wander()
	elif nombre in ["realese", "hit1", "hit2", "stomp"] and estado_actual == Estado.STUNNED:
		_volver_a_wander()


func _on_zona_vision_body_entered(body: Node3D) -> void:
	if estado_actual == Estado.WANDER and espera_reaccion <= 0.0 and body is CharacterBody3D and body.is_in_group("Player") and not body.get("_is_dead") and body.get("_secuestrador_actual") == null:
		jugador_objetivo = body
		estado_actual = Estado.NOTICE
		anim_player.play("notice", 0.1)


func _on_zona_vision_body_exited(body: Node3D) -> void:
	if body == jugador_objetivo and estado_actual in [Estado.CHASE, Estado.NOTICE]:
		_volver_a_wander()


func _on_area_agarre_body_entered(body: Node3D) -> void:
	if body == jugador_objetivo and estado_actual == Estado.CHASE:
		_iniciar_aviso_agarre()


func _volver_a_wander() -> void:
	_liberar_aviso_agarre()
	jugador_objetivo = null
	agarrado = false
	estado_actual = Estado.WANDER
	espera_reaccion = 1.25
	timer_wander = 0.5
	direccion_wander = Vector3.ZERO
	tiempo_desvio = 0.0
	anim_player.speed_scale = 1.0
	anim_player.play("idle", 0.2)
