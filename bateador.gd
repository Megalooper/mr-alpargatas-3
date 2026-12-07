extends CharacterBody3D

const TerrenoSeguro = preload("res://terreno_seguro.gd")
const EfectoDesaparicion = preload("res://efecto_desaparicion.gd")
const INICIO_GOLPE := 0.48
const FIN_GOLPE := 0.60

enum Estado { WANDER, NOTICE, CHASE, CARGA, ATAQUE, RECUPERACION, STUNNED, REBOTE, DEAD }

@export_group("Movimiento")
@export var velocidad_patrulla := 1.8
@export var velocidad_persecucion := 4.0
@export var aceleracion := 9.0
@export var velocidad_giro := 8.0
@export var gravedad := 15.0

@export_group("Combate")
@export var vida_maxima := 3
@export var distancia_ataque := 2.1
@export var tiempo_carga := 0.7
@export var tiempo_recuperacion := 0.8
@export var dano_ataque := 1

@onready var anim_player: AnimationPlayer = $bateador/AnimationPlayer
@onready var zona_vision: Area3D = $ZonaVision
@onready var zona_golpe: Area3D = $ZonaGolpe
@onready var zona_cabeza: Area3D = $ZonaCabeza

var estado_actual := Estado.WANDER
var vida_actual := 0
var objetivo: CharacterBody3D
var direccion_patrulla := Vector3.ZERO
var tiempo_patrulla := 0.0
var tiempo_estado := 0.0
var siguiente_hit := 1
var golpeados: Array[Node3D] = []
var direccion_desvio := Vector3.ZERO
var tiempo_desvio := 0.0
var animacion_muerte_terminada := false
var tiempo_muerte := 0.0


func _ready() -> void:
	vida_actual = vida_maxima
	anim_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	anim_player.animation_finished.connect(_on_anim_finished)
	zona_vision.body_entered.connect(_on_body_entered)
	zona_vision.body_exited.connect(_on_body_exited)
	anim_player.play("idle")


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravedad * delta

	match estado_actual:
		Estado.WANDER:
			_patrullar(delta)
			_buscar_objetivo()
		Estado.NOTICE:
			_frenar(delta)
			if is_instance_valid(objetivo):
				_mirar(objetivo.global_position - global_position, delta)
		Estado.CHASE:
			_perseguir(delta)
		Estado.CARGA:
			_frenar(delta)
			if _progreso_ataque() >= INICIO_GOLPE:
				estado_actual = Estado.ATAQUE
				_comprobar_golpe()
		Estado.ATAQUE:
			_frenar(delta)
			if _progreso_ataque() < FIN_GOLPE:
				_comprobar_golpe()
			else:
				estado_actual = Estado.RECUPERACION
				tiempo_estado = 0.0
		Estado.RECUPERACION:
			_frenar(delta)
			if anim_player.current_animation != "attack":
				tiempo_estado += delta
				if tiempo_estado >= tiempo_recuperacion:
					_recuperar_objetivo()
		Estado.STUNNED, Estado.REBOTE, Estado.DEAD:
			_frenar(delta)

	if estado_actual != Estado.DEAD:
		_comprobar_pisada()
	move_and_slide()
	if estado_actual == Estado.DEAD:
		tiempo_muerte += delta
		if animacion_muerte_terminada and is_on_floor():
			EfectoDesaparicion.eliminar(self)
		elif animacion_muerte_terminada and tiempo_muerte >= 5.0 and not is_on_floor():
			push_warning("El Bateador murió sin encontrar suelo; se elimina para evitar una caída indefinida.")
			EfectoDesaparicion.eliminar(self)


func _direccion_segura(direccion: Vector3, rapidez: float) -> bool:
	return TerrenoSeguro.trayecto_seguro(self, direccion, maxf(0.9, rapidez * 0.25)) \
		and not TerrenoSeguro.tiene_pared(self, direccion, 0.8)


func _mover(direccion: Vector3, rapidez: float, delta: float) -> void:
	var actual := Vector3(velocity.x, 0.0, velocity.z)
	if not actual.is_zero_approx() and not _direccion_segura(actual, actual.length()):
		actual = Vector3.ZERO
	actual = actual.move_toward(direccion * rapidez, aceleracion * delta)
	if not actual.is_zero_approx() and not _direccion_segura(actual, actual.length()):
		actual = Vector3.ZERO
	velocity.x = actual.x
	velocity.z = actual.z
	if not direccion.is_zero_approx():
		_mirar(direccion, delta)


func _frenar(delta: float) -> void:
	var actual := Vector3(velocity.x, 0.0, velocity.z)
	if not actual.is_zero_approx() and not _direccion_segura(actual, actual.length()):
		velocity.x = 0.0
		velocity.z = 0.0
		return
	velocity.x = move_toward(velocity.x, 0.0, aceleracion * delta)
	velocity.z = move_toward(velocity.z, 0.0, aceleracion * delta)


func _mirar(direccion: Vector3, delta: float) -> void:
	direccion.y = 0.0
	if not direccion.is_zero_approx():
		var angulo := atan2(-direccion.x, -direccion.z)
		rotation.y = lerp_angle(rotation.y, angulo, clampf(velocidad_giro * delta, 0.0, 1.0))


func _patrullar(delta: float) -> void:
	tiempo_patrulla -= delta
	if tiempo_patrulla <= 0.0:
		tiempo_patrulla = randf_range(1.2, 2.8)
		if randf() < 0.35:
			direccion_patrulla = Vector3.ZERO
			anim_player.play("idle", 0.2)
		else:
			direccion_patrulla = Vector3.FORWARD.rotated(Vector3.UP, randf_range(-PI, PI))
			anim_player.play("walk", 0.2)
	if direccion_patrulla.is_zero_approx():
		_frenar(delta)
	elif _direccion_segura(direccion_patrulla, velocidad_patrulla):
		_mover(direccion_patrulla, velocidad_patrulla, delta)
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		direccion_patrulla = Vector3.ZERO
		tiempo_patrulla = 0.3
		anim_player.play("idle", 0.2)


func _perseguir(delta: float) -> void:
	if not is_instance_valid(objetivo):
		_volver_a_patrulla()
		return
	var diferencia := objetivo.global_position - global_position
	var distancia_vertical := absf(diferencia.y)
	diferencia.y = 0.0
	var distancia := diferencia.length()
	var direccion := diferencia.normalized()
	if distancia <= distancia_ataque and distancia_vertical <= 1.5 and is_on_floor():
		if not direccion.is_zero_approx():
			rotation.y = atan2(-direccion.x, -direccion.z)
		_iniciar_carga()
		return
	if tiempo_desvio > 0.0:
		tiempo_desvio = maxf(tiempo_desvio - delta, 0.0)
		if _direccion_segura(direccion_desvio, velocidad_patrulla):
			_mover(direccion_desvio, velocidad_patrulla, delta)
			return
		tiempo_desvio = 0.0
	if not direccion.is_zero_approx() and _direccion_segura(direccion, velocidad_persecucion):
		_mover(direccion, velocidad_persecucion, delta)
	elif TerrenoSeguro.tiene_pared(self, direccion, 0.8):
		direccion_desvio = TerrenoSeguro.buscar_desvio(self, direccion, 0.9, 0.8)
		if not direccion_desvio.is_zero_approx():
			tiempo_desvio = 0.8
		velocity.x = 0.0
		velocity.z = 0.0
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		_mirar(direccion, delta)


func _iniciar_carga() -> void:
	estado_actual = Estado.CARGA
	tiempo_estado = 0.0
	golpeados.clear()
	velocity.x = 0.0
	velocity.z = 0.0
	var duracion_ataque := anim_player.get_animation("attack").length
	anim_player.speed_scale = duracion_ataque * INICIO_GOLPE / maxf(tiempo_carga, 0.01)
	anim_player.play("attack", 0.1)


func _progreso_ataque() -> float:
	return anim_player.current_animation_position / anim_player.get_animation("attack").length


func _comprobar_pisada() -> void:
	for body in zona_cabeza.get_overlapping_bodies():
		if body is CharacterBody3D and body.is_in_group("Player") and not body.get("_is_dead") and body.get("_secuestrador_actual") == null:
			if body.get("_gp_state") == 0 and body.velocity.y <= 0.0 and body.global_position.y >= global_position.y + 0.9:
				body.velocity.y = body.jump_velocity * 0.8
				estado_actual = Estado.REBOTE
				velocity.x = 0.0
				velocity.z = 0.0
				golpeados.clear()
				anim_player.speed_scale = 1.0
				anim_player.play("bounce", 0.1)
				return


func _comprobar_golpe() -> void:
	for body in zona_golpe.get_overlapping_bodies():
		if not body.is_in_group("Player") or not body.has_method("take_damage") or body in golpeados:
			continue
		var consulta := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP, body.global_position + Vector3.UP * 0.5, collision_mask)
		consulta.exclude = [get_rid(), body.get_rid()]
		if not get_world_3d().direct_space_state.intersect_ray(consulta).is_empty():
			continue
		golpeados.append(body)
		var empuje := body.global_position - global_position
		empuje.y = 0.0
		if empuje.is_zero_approx():
			empuje = -global_transform.basis.z
		body.take_damage(dano_ataque, empuje.normalized())


func recibir_dano_fisico() -> void:
	if estado_actual in [Estado.CARGA, Estado.DEAD]:
		return
	_recibir_golpe(false)


func recibir_golpe_suelo() -> void:
	if estado_actual == Estado.DEAD:
		return
	_recibir_golpe(true)


func _recibir_golpe(pisoton: bool) -> void:
	vida_actual -= 1
	velocity.x = 0.0
	velocity.z = 0.0
	golpeados.clear()
	if vida_actual <= 0:
		estado_actual = Estado.DEAD
		collision_layer = 0
		for jugador in get_tree().get_nodes_in_group("Player"):
			if jugador is PhysicsBody3D:
				add_collision_exception_with(jugador)
		$HurtBox/CollisionShape3D.set_deferred("disabled", true)
		$ZonaVision/CollisionShape3D.set_deferred("disabled", true)
		$ZonaGolpe/CollisionShape3D.set_deferred("disabled", true)
		$ZonaCabeza/CollisionShape3D.set_deferred("disabled", true)
	else:
		estado_actual = Estado.STUNNED
	anim_player.speed_scale = 1.0
	if pisoton:
		anim_player.play("stomp", 0.1)
	elif estado_actual == Estado.DEAD:
		anim_player.play("dead1", 0.1)
	else:
		anim_player.play("hit%d" % siguiente_hit, 0.1)
		siguiente_hit = 2 if siguiente_hit == 1 else 1


func _on_anim_finished(nombre: String) -> void:
	if nombre == "notice" and estado_actual == Estado.NOTICE:
		_recuperar_objetivo()
	elif nombre == "attack" and estado_actual in [Estado.ATAQUE, Estado.RECUPERACION]:
		estado_actual = Estado.RECUPERACION
		tiempo_estado = 0.0
		anim_player.speed_scale = 1.0
		anim_player.play("idle", 0.15)
	elif nombre in ["hit1", "hit2", "stomp", "dead1"]:
		if estado_actual == Estado.DEAD:
			animacion_muerte_terminada = true
		elif estado_actual == Estado.STUNNED:
			_recuperar_objetivo()
	elif nombre == "bounce" and estado_actual == Estado.REBOTE:
		_recuperar_objetivo()


func _buscar_objetivo() -> void:
	for body in zona_vision.get_overlapping_bodies():
		if body is CharacterBody3D and body.is_in_group("Player"):
			_on_body_entered(body)
			break


func _on_body_entered(body: Node3D) -> void:
	if estado_actual == Estado.WANDER and body is CharacterBody3D and body.is_in_group("Player"):
		objetivo = body
		estado_actual = Estado.NOTICE
		anim_player.play("notice", 0.1)


func _on_body_exited(body: Node3D) -> void:
	if body == objetivo:
		objetivo = null
		if estado_actual in [Estado.NOTICE, Estado.CHASE]:
			_volver_a_patrulla()


func _recuperar_objetivo() -> void:
	anim_player.speed_scale = 1.0
	objetivo = null
	for body in zona_vision.get_overlapping_bodies():
		if body is CharacterBody3D and body.is_in_group("Player"):
			objetivo = body
			break
	if is_instance_valid(objetivo):
		estado_actual = Estado.CHASE
		anim_player.play("run", 0.1)
	else:
		_volver_a_patrulla()


func _volver_a_patrulla() -> void:
	objetivo = null
	estado_actual = Estado.WANDER
	direccion_patrulla = Vector3.ZERO
	tiempo_patrulla = 0.5
	tiempo_desvio = 0.0
	anim_player.play("idle", 0.2)
