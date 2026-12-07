extends CharacterBody3D

const EfectoDesaparicion = preload("res://efecto_desaparicion.gd")

enum Estado { WANDER, NOTICE, CHASE, ATTACK, STUNNED, DEAD }
var estado_actual = Estado.WANDER

@export_group("Vuelo")
@export var vel_vuelo := 3.0
@export var vel_persecucion := 6.0
@export var radio_vuelo := 5.0
@export var hp_maximo := 2
@export var gravedad_muerte := 15.0

@export_group("Ataque")
@export var distancia_ataque := 3.5
@export var velocidad_embestida := 8.0
@export var espera_entre_ataques := 2.0
@export var dano_ataque := 1

@onready var anim_player: AnimationPlayer = $libelula/AnimationPlayer
@onready var zona_vision: Area3D = $ZonaVision
@onready var zona_ataque: Area3D = $ZonaAtaque

var hp_actual := 2
var jugador_objetivo: CharacterBody3D = null
var posicion_inicial := Vector3.ZERO
var punto_destino_wander := Vector3.ZERO
var timer_espera := 0.0
var timer_ataque := 0.0
var tiempo_ataque := 0.0
var direccion_embestida := Vector3.ZERO
var ataque_impacto := false
var siguiente_hit := 1
var tiempo_sin_avance := 0.0
var posicion_comprobacion := Vector3.ZERO
var distancia_comprobacion := 0.0
var tiempo_esquiva := 0.0
var direccion_esquiva := Vector3.ZERO
var animacion_muerte_terminada := false
var tiempo_muerte := 0.0

func _ready() -> void:
	hp_actual = hp_maximo
	posicion_inicial = global_position
	anim_player.animation_finished.connect(_on_anim_finished)
	_buscar_nuevo_punto_wander()
	anim_player.play("idle")

func _physics_process(delta: float) -> void:
	timer_ataque = maxf(timer_ataque - delta, 0.0)

	match estado_actual:
		Estado.WANDER:
			_procesar_wander(delta)
		Estado.NOTICE, Estado.STUNNED:
			_frenar(delta)
		Estado.DEAD:
			velocity.y -= gravedad_muerte * delta
		Estado.CHASE:
			_procesar_chase(delta)
		Estado.ATTACK:
			_procesar_ataque(delta)

	move_and_slide()
	if estado_actual == Estado.DEAD:
		tiempo_muerte += delta
		if animacion_muerte_terminada and is_on_floor():
			EfectoDesaparicion.eliminar(self)
		elif animacion_muerte_terminada and tiempo_muerte >= 5.0 and not is_on_floor():
			push_warning("La libélula murió sin encontrar suelo; se elimina para evitar una caída indefinida.")
			EfectoDesaparicion.eliminar(self)

func _frenar(delta: float) -> void:
	velocity = velocity.lerp(Vector3.ZERO, 1.0 - exp(-5.0 * delta))

func _procesar_wander(delta: float) -> void:
	if timer_espera > 0.0:
		timer_espera -= delta
		_frenar(delta)
		return

	var desplazamiento := punto_destino_wander - global_position
	var distancia := desplazamiento.length()
	if distancia < 0.35:
		timer_espera = randf_range(0.8, 2.0)
		_buscar_nuevo_punto_wander()
		return

	var velocidad_objetivo := desplazamiento.normalized() * vel_vuelo * clampf(distancia / 1.5, 0.25, 1.0)
	velocity = velocity.lerp(velocidad_objetivo, 1.0 - exp(-2.5 * delta))
	_rotar_hacia_movimiento(delta)

	tiempo_sin_avance += delta
	if tiempo_sin_avance >= 1.0:
		if distancia_comprobacion - distancia < 0.15:
			_buscar_nuevo_punto_wander()
		else:
			posicion_comprobacion = global_position
			distancia_comprobacion = distancia
			tiempo_sin_avance = 0.0

func _buscar_nuevo_punto_wander() -> void:
	var radio := maxf(radio_vuelo, 0.0)
	var direccion := Vector3(randf_range(-1.0, 1.0), randf_range(-0.4, 0.4), randf_range(-1.0, 1.0)).normalized()
	punto_destino_wander = posicion_inicial + direccion * randf_range(0.0, radio * 0.8)
	posicion_comprobacion = global_position
	distancia_comprobacion = global_position.distance_to(punto_destino_wander)
	tiempo_sin_avance = 0.0

func _procesar_chase(delta: float) -> void:
	if not is_instance_valid(jugador_objetivo):
		_volver_a_wander()
		return

	var desplazamiento := _centro_jugador() - (global_position + Vector3.UP * 0.8)
	var distancia := desplazamiento.length()
	if distancia <= distancia_ataque and timer_ataque <= 0.0:
		_iniciar_ataque(desplazamiento)
		return

	if tiempo_esquiva > 0.0:
		tiempo_esquiva -= delta
		velocity = velocity.lerp(direccion_esquiva * vel_persecucion * 0.7, 1.0 - exp(-3.0 * delta))
		_rotar_hacia_movimiento(delta)
		return

	tiempo_sin_avance += delta
	if tiempo_sin_avance >= 1.0:
		if distancia > distancia_ataque and global_position.distance_to(posicion_comprobacion) < 0.3 and get_slide_collision_count() > 0:
			var normal := get_slide_collision(0).get_normal()
			direccion_esquiva = normal.cross(Vector3.UP).normalized()
			if direccion_esquiva.is_zero_approx():
				direccion_esquiva = Vector3.RIGHT
			if randf() < 0.5:
				direccion_esquiva = -direccion_esquiva
			tiempo_esquiva = 1.0
		posicion_comprobacion = global_position
		tiempo_sin_avance = 0.0

	var velocidad_objetivo := desplazamiento.normalized() * vel_persecucion * clampf((distancia - 1.5) / 2.0, 0.0, 1.0)
	velocity = velocity.lerp(velocidad_objetivo, 1.0 - exp(-3.0 * delta))
	_rotar_hacia_movimiento(delta)

func _centro_jugador() -> Vector3:
	return jugador_objetivo.global_position + Vector3.UP * 0.5

func _rotar_hacia_movimiento(delta: float) -> void:
	if Vector2(velocity.x, velocity.z).length() > 0.1:
		var angulo := atan2(-velocity.x, -velocity.z)
		rotation.y = lerp_angle(rotation.y, angulo, 1.0 - exp(-8.0 * delta))

func _iniciar_ataque(desplazamiento: Vector3) -> void:
	estado_actual = Estado.ATTACK
	tiempo_ataque = 0.0
	ataque_impacto = false
	direccion_embestida = desplazamiento.normalized()
	if direccion_embestida.is_zero_approx():
		direccion_embestida = -global_transform.basis.z
	velocity = Vector3.ZERO
	anim_player.play("attack", 0.1)

func _procesar_ataque(delta: float) -> void:
	tiempo_ataque += delta
	var duracion := anim_player.get_animation("attack").length
	var progreso := tiempo_ataque / duracion
	if Vector2(direccion_embestida.x, direccion_embestida.z).length() > 0.1:
		var angulo := atan2(-direccion_embestida.x, -direccion_embestida.z)
		rotation.y = lerp_angle(rotation.y, angulo, 1.0 - exp(-8.0 * delta))
	if progreso >= 0.3 and progreso <= 0.8:
		velocity = direccion_embestida * velocidad_embestida
		_comprobar_impacto()
	else:
		_frenar(delta)

func _comprobar_impacto() -> void:
	if ataque_impacto:
		return
	for body in zona_ataque.get_overlapping_bodies():
		if body.is_in_group("Player") and body.has_method("take_damage"):
			var consulta := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.8, body.global_position + Vector3.UP * 0.5, collision_mask)
			consulta.exclude = [get_rid(), body.get_rid()]
			if not get_world_3d().direct_space_state.intersect_ray(consulta).is_empty():
				continue
			ataque_impacto = true
			var empujon := global_position.direction_to(body.global_position)
			empujon.y = 0.0
			if empujon.is_zero_approx():
				empujon = direccion_embestida
				empujon.y = 0.0
			body.take_damage(dano_ataque, empujon.normalized())
			return

func recibir_dano_fisico() -> void:
	if estado_actual == Estado.DEAD:
		return
	hp_actual -= 1
	velocity = Vector3.ZERO
	if hp_actual <= 0:
		estado_actual = Estado.DEAD
		motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
		collision_layer = 0
		for jugador in get_tree().get_nodes_in_group("Player"):
			if jugador is PhysicsBody3D:
				add_collision_exception_with(jugador)
		$HurtBox/CollisionShape3D.set_deferred("disabled", true)
		$ZonaVision/CollisionShape3D.set_deferred("disabled", true)
		$ZonaAtaque/CollisionShape3D.set_deferred("disabled", true)
		anim_player.play("dead", 0.1)
	else:
		estado_actual = Estado.STUNNED
		timer_ataque = espera_entre_ataques
		anim_player.play("hit%d" % siguiente_hit, 0.1)
		siguiente_hit = 2 if siguiente_hit == 1 else 1

func _volver_a_wander() -> void:
	jugador_objetivo = null
	estado_actual = Estado.WANDER
	timer_espera = 0.0
	_buscar_nuevo_punto_wander()
	anim_player.play("idle", 0.1)

func _recuperar_objetivo() -> void:
	jugador_objetivo = null
	for body in zona_vision.get_overlapping_bodies():
		if body is CharacterBody3D and body.is_in_group("Player"):
			jugador_objetivo = body
			break
	if is_instance_valid(jugador_objetivo):
		estado_actual = Estado.CHASE
		tiempo_sin_avance = 0.0
		tiempo_esquiva = 0.0
		posicion_comprobacion = global_position
		anim_player.play("idle", 0.1)
	else:
		_volver_a_wander()

func _on_zona_vision_body_entered(body: Node3D) -> void:
	if body is CharacterBody3D and body.is_in_group("Player") and estado_actual == Estado.WANDER:
		jugador_objetivo = body
		estado_actual = Estado.NOTICE
		anim_player.play("notice", 0.1)

func _on_zona_vision_body_exited(body: Node3D) -> void:
	if body == jugador_objetivo:
		jugador_objetivo = null
		if estado_actual == Estado.CHASE or estado_actual == Estado.NOTICE:
			_volver_a_wander()

func _on_anim_finished(anim_name: String) -> void:
	if anim_name == "dead" and estado_actual == Estado.DEAD:
		animacion_muerte_terminada = true
	elif anim_name == "notice" and estado_actual == Estado.NOTICE:
		_recuperar_objetivo()
	elif anim_name == "attack" and estado_actual == Estado.ATTACK:
		timer_ataque = espera_entre_ataques
		_recuperar_objetivo()
	elif (anim_name == "hit1" or anim_name == "hit2") and estado_actual == Estado.STUNNED:
		_recuperar_objetivo()
