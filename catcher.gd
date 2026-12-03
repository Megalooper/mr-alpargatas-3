extends CharacterBody3D

const TerrenoSeguro = preload("res://terreno_seguro.gd")

enum Estado { WANDER, NOTICE, CHASE, GRAB_ATTEMPT, HOLDING, THROWING, STUNNED }
var estado_actual = Estado.WANDER

@export_group("Configuración del Catcher")
@export var vel_caminar := 2.0
@export var vel_persecucion := 5.5
@export var vel_secuestro := 4.5
@export var gravedad := 15.0
@export var hp_maximo := 3


# Ojo con la ruta del AnimationPlayer. Ajustala si es necesario.
@onready var anim_player: AnimationPlayer = $catcher/AnimationPlayer 
@onready var area_agarre: Area3D = $AreaAgarre
@onready var rayo_abismo: RayCast3D = $RayCastAbismo
@onready var punto_agarre: Marker3D = $PuntoAgarre 

var jugador_objetivo: CharacterBody3D = null
var direccion_wander := Vector3.ZERO
var timer_wander := 0.0
var direccion_huida := Vector3.ZERO
var hp_actual := 3
var siguiente_hit := 1
var espera_reaccion := 0.0
var direccion_desvio := Vector3.ZERO
var tiempo_desvio := 0.0

func _ready() -> void:
	hp_actual = hp_maximo
	rayo_abismo.target_position = Vector3(0, -2.0, 0)
	
	# Conectamos la señal para saber cuándo termina el Notice
	anim_player.animation_finished.connect(_on_anim_finished)
	
	# Nombre corregido según tu imagen
	if anim_player.has_animation("walk"):
		anim_player.play("walk")

func _physics_process(delta: float) -> void:
	espera_reaccion = maxf(espera_reaccion - delta, 0.0)
	if not is_on_floor():
		velocity.y -= gravedad * delta

	match estado_actual:
		Estado.WANDER:
			_procesar_wander(delta)
			if espera_reaccion <= 0.0:
				for body in $ZonaVision.get_overlapping_bodies():
					if body.is_in_group("Player"):
						_on_zona_vision_body_entered(body)
						break
		Estado.NOTICE:
			# Se queda quieto, pero gira para mirarte asustado/sorprendido
			velocity.x = 0
			velocity.z = 0
			if is_instance_valid(jugador_objetivo):
				var direccion = (jugador_objetivo.global_position - global_position).normalized()
				var angulo = atan2(-direccion.x, -direccion.z)
				rotation.y = lerp_angle(rotation.y, angulo, 10.0 * delta)
		Estado.CHASE:
			_procesar_chase(delta)
		Estado.HOLDING:
			_procesar_holding(delta)
		Estado.STUNNED:
			velocity.x = lerp(velocity.x, 0.0, 10.0 * delta)
			velocity.z = lerp(velocity.z, 0.0, 10.0 * delta)
		Estado.THROWING, Estado.GRAB_ATTEMPT:
			velocity.x = 0
			velocity.z = 0
			_colocar_jugador_agarrado()

	move_and_slide()

# --- LÓGICA DE ESTADOS ---
func _procesar_wander(delta: float) -> void:
	timer_wander -= delta
	if timer_wander <= 0.0:
		timer_wander = randf_range(1.5, 3.5)
		if randf() < 0.25:
			direccion_wander = Vector3.ZERO
			anim_player.play("idle", 0.2)
		else:
			direccion_wander = Vector3.BACK.rotated(Vector3.UP, randf_range(-PI, PI))
			anim_player.play("walk", 0.2)

	if direccion_wander.is_zero_approx():
		_mover_horizontal(Vector3.ZERO, delta)
		return
	if not _direccion_segura(direccion_wander, vel_caminar):
		velocity.x = 0.0
		velocity.z = 0.0
		_elegir_direccion_wander()
		return
	_mover_horizontal(direccion_wander * vel_caminar, delta)
	
	if velocity.length() > 0.1:
		# FIX: Los signos negativos le dicen que "adelante" es -Z
		var angulo = atan2(-velocity.x, -velocity.z) 
		rotation.y = lerp_angle(rotation.y, angulo, 5.0 * delta)

func _procesar_chase(delta: float) -> void:
	if is_instance_valid(jugador_objetivo):
		var direccion = (jugador_objetivo.global_position - global_position)
		direccion.y = 0 
		direccion = direccion.normalized()
		var direccion_movimiento = direccion
		if tiempo_desvio > 0.0:
			tiempo_desvio = maxf(tiempo_desvio - delta, 0.0)
			if _direccion_segura(direccion_desvio, vel_caminar):
				direccion_movimiento = direccion_desvio
			else:
				tiempo_desvio = 0.0
		if tiempo_desvio <= 0.0 and not _direccion_segura(direccion, vel_persecucion):
			direccion_movimiento = Vector3.ZERO
			if TerrenoSeguro.tiene_pared(self, direccion, 0.8):
				direccion_desvio = TerrenoSeguro.buscar_desvio(self, direccion, maxf(0.9, vel_caminar * 0.25), 0.8)
				if not direccion_desvio.is_zero_approx():
					tiempo_desvio = randf_range(0.7, 1.0)
					direccion_movimiento = direccion_desvio

		if not direccion_movimiento.is_zero_approx() and _direccion_segura(direccion_movimiento, vel_caminar if tiempo_desvio > 0.0 else vel_persecucion):
			var rapidez = vel_caminar if tiempo_desvio > 0.0 else vel_persecucion
			_mover_horizontal(direccion_movimiento * rapidez, delta)
		else:
			velocity.x = 0
			velocity.z = 0
		
		# Rotamos usando la dirección objetivo
		if not direccion.is_zero_approx():
			var angulo = atan2(-direccion.x, -direccion.z)
			rotation.y = lerp_angle(rotation.y, angulo, clampf(10.0 * delta, 0.0, 1.0))
		if jugador_objetivo in area_agarre.get_overlapping_bodies():
			_on_area_agarre_body_entered(jugador_objetivo)
	else:
		_volver_a_wander()

func _procesar_holding(delta: float) -> void:
	if not is_instance_valid(jugador_objetivo):
		_volver_a_wander()
		return
	_colocar_jugador_agarrado()

	if TerrenoSeguro.tiene_pared(self, direccion_huida, 0.8):
		direccion_huida = -direccion_huida
		velocity.x = 0.0
		velocity.z = 0.0

	if not TerrenoSeguro.trayecto_seguro(self, direccion_huida, maxf(0.9, vel_secuestro * 0.25)):
		estado_actual = Estado.THROWING
		anim_player.play("throw")
		velocity.x = 0
		velocity.z = 0
		return
	_mover_horizontal(direccion_huida * vel_secuestro, delta)
	
	if velocity.length() > 0.1:
		var angulo = atan2(-velocity.x, -velocity.z)
		rotation.y = lerp_angle(rotation.y, angulo, 8.0 * delta)

func _direccion_segura(direccion: Vector3, velocidad: float) -> bool:
	return TerrenoSeguro.trayecto_seguro(self, direccion, maxf(0.9, velocidad * 0.25)) and not TerrenoSeguro.tiene_pared(self, direccion, 0.8)

func _mover_horizontal(objetivo_velocidad: Vector3, delta: float) -> void:
	var actual := Vector3(velocity.x, 0.0, velocity.z)
	if not actual.is_zero_approx() and not _direccion_segura(actual, actual.length()):
		actual = Vector3.ZERO
	actual = actual.move_toward(objetivo_velocidad, 10.0 * delta)
	velocity.x = actual.x
	velocity.z = actual.z

func _elegir_direccion_wander() -> void:
	var opciones := [-direccion_wander, direccion_wander.rotated(Vector3.UP, PI / 2.0), direccion_wander.rotated(Vector3.UP, -PI / 2.0)]
	opciones.shuffle()
	for direccion in opciones:
		if _direccion_segura(direccion, vel_caminar):
			direccion_wander = direccion.normalized()
			timer_wander = randf_range(1.0, 2.5)
			return
	direccion_wander = Vector3.ZERO
	timer_wander = 0.5
	anim_player.play("idle", 0.2)

func _colocar_jugador_agarrado() -> void:
	if is_instance_valid(jugador_objetivo):
		jugador_objetivo.global_position = punto_agarre.global_position
		jugador_objetivo.rotation = Vector3(0.0, rotation.y, 0.0)

func _liberar_jugador(impulso: Vector3) -> void:
	rayo_abismo.clear_exceptions()
	if is_instance_valid(jugador_objetivo) and jugador_objetivo.has_method("ser_lanzado"):
		jugador_objetivo.ser_lanzado(impulso)
	jugador_objetivo = null
	espera_reaccion = 1.25

func _volver_a_wander() -> void:
	rayo_abismo.clear_exceptions()
	jugador_objetivo = null
	tiempo_desvio = 0.0
	estado_actual = Estado.WANDER
	timer_wander = 0.0
	anim_player.play("walk", 0.2)

# --- SEÑALES DE VISIÓN ---
func _on_zona_vision_body_entered(body: Node3D) -> void:
	if body is CharacterBody3D and body.is_in_group("Player") and estado_actual == Estado.WANDER and espera_reaccion <= 0.0 and not body.get("_is_dead") and body.get("_secuestrador_actual") == null:
		jugador_objetivo = body
		estado_actual = Estado.NOTICE # Pasamos a Notice primero
		anim_player.play("notice") # Animación de tu lista
		
func _on_anim_finished(anim_name: String) -> void:
	if anim_name == "notice" and estado_actual == Estado.NOTICE:
		estado_actual = Estado.CHASE
		anim_player.play("run")
	
	elif anim_name == "grab" and estado_actual == Estado.GRAB_ATTEMPT:
		estado_actual = Estado.HOLDING
		anim_player.play("hold")
		direccion_huida = -global_transform.basis.z.normalized()
		
		# Ya lo secuestramos al chocar, solo le decimos al rayo que lo ignore
		if is_instance_valid(jugador_objetivo):
			rayo_abismo.add_exception(jugador_objetivo)
			
	elif anim_name == "throw" and estado_actual == Estado.THROWING:
		_liberar_jugador((-global_transform.basis.z * 50.0) + (Vector3.UP * 8.0))
		_volver_a_wander()
		
	elif anim_name == "realese" and estado_actual == Estado.STUNNED:
		_volver_a_wander()
	
	elif (anim_name == "hit1" or anim_name == "hit2") and estado_actual == Estado.STUNNED:
		# Se soba el golpe y vuelve a buscar pelea
		if is_instance_valid(jugador_objetivo):
			estado_actual = Estado.CHASE
			anim_player.play("run")
		else:
			_volver_a_wander()

func _on_zona_vision_body_exited(body: Node3D) -> void:
	if body == jugador_objetivo:
		if estado_actual in [Estado.CHASE, Estado.NOTICE]:
			_volver_a_wander()
		elif estado_actual == Estado.STUNNED:
			jugador_objetivo = null

func _on_area_agarre_body_entered(body: Node3D) -> void:
	if body is CharacterBody3D and body.is_in_group("Player") and body.has_method("ser_secuestrado") and estado_actual == Estado.CHASE and not body.get("_is_dead") and body.get("_secuestrador_actual") == null:
		estado_actual = Estado.GRAB_ATTEMPT
		anim_player.play("grab")
		jugador_objetivo = body
		
		# FIX STUN INMEDIATO: Le apagamos los ataques a Mr. Alpargatas APENAS lo toca, 
		# así no puede hacerle daño al Catcher durante la animación de agarre.
		if body.has_method("ser_secuestrado"):
			body.ser_secuestrado(self)

func soltar_por_forcejeo() -> void:
	# FIX MASHEO: Ahora puedes zafarte tanto si ya te lleva corriendo (HOLDING) 
	# como si apenas te está agarrando (GRAB_ATTEMPT)
	if estado_actual == Estado.HOLDING or estado_actual == Estado.GRAB_ATTEMPT:
		estado_actual = Estado.STUNNED
		anim_player.play("realese") 
		
		_liberar_jugador((global_transform.basis.z * 5.0) + (Vector3.UP * 5.0))
			
# ======================
# SISTEMA DE DAÑO
# ======================
func recibir_dano_fisico() -> void:
	if hp_actual <= 0: return # Ya está muerto, déjalo en paz
	
	hp_actual -= 1
	
	# Si te tenía agarrado y por algún milagro le pegas (o le pega un rebote), te suelta
	if estado_actual in [Estado.GRAB_ATTEMPT, Estado.HOLDING, Estado.THROWING]:
		_liberar_jugador((global_transform.basis.z * 5.0) + (Vector3.UP * 5.0))
		
	if hp_actual <= 0:
		# Se murió el secuestrador
		_morir()
	else:
		# Le duele, cancela lo que esté haciendo y entra en Stun
		estado_actual = Estado.STUNNED
		velocity.x = 0
		velocity.z = 0
		
		anim_player.play("hit%d" % siguiente_hit)
		siguiente_hit = 2 if siguiente_hit == 1 else 1

func _morir() -> void:
	# Apagamos las físicas y colisiones para que no estorbe
	set_physics_process(false)
	$CollisionShape3D.set_deferred("disabled", true)
	$HurtBox/CollisionShape3D.set_deferred("disabled", true)
	$ZonaVision/CollisionShape3D.set_deferred("disabled", true)
	$AreaAgarre/CollisionShape3D.set_deferred("disabled", true)
	
	# Si tienes una animación de muerte, la pones aquí. 
	# Por ahora, lo destruimos después de medio segundo
	await get_tree().create_timer(0.5).timeout
	queue_free()
