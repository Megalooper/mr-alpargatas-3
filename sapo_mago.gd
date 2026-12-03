extends CharacterBody3D

const TerrenoSeguro = preload("res://terreno_seguro.gd")

# =========================================================
# MÁQUINA DE ESTADOS
# =========================================================
enum Estado { IDLE, COMBATE, CARGANDO, MAREADO }
var estado_actual: Estado = Estado.IDLE

# =========================================================
# CONFIGURACIÓN DEL MAGO
# =========================================================
@export_category("Configuración del Mago")
@export var gravedad: float = 12.0
@export var velocidad_vuelo: float = 4.0
@export var velocidad_rotacion: float = 6.0
@export var distancia_mantener: float = 8.0 

# =========================================================
# VIDA Y COMBATE
# =========================================================
@export_category("Vida y Estado")
@export var vida_maxima: int = 3
var vida_actual: int = 3
var es_invulnerable: bool = false

@export_category("Ataque y Magia")
@export var bola_fuego_escena: PackedScene 
@export var cooldown_disparo: float = 3.0

# =========================================================
# NODOS (REFERENCIAS)
# =========================================================
@onready var timer_ataque: Timer = $TimerAtaque
@onready var anim_player: AnimationPlayer = $magosapo/AnimationPlayer
@onready var zona_deteccion: Area3D = $ZonaDeteccion
@onready var malla_visual: Node3D = $magosapo
@onready var hurtbox_area: Area3D = $HurtBox 

# =========================================================
# VARIABLES INTERNAS
# =========================================================
var objetivo: Node3D = null
var tiempo_flotacion: float = 0.0
var altura_vuelo_base: float = 0.0
var pos_inicio_malla: float = 0.0
var pos_inicial: Vector3 = Vector3.ZERO
var destino_idle: Vector3 = Vector3.ZERO
var espera_idle := 0.0
var revision_estado := 0

func _ready() -> void:
	vida_actual = vida_maxima
	altura_vuelo_base = global_position.y
	pos_inicial = global_position 
	destino_idle = pos_inicial
	espera_idle = randf_range(0.8, 1.8)
	if malla_visual:
		pos_inicio_malla = malla_visual.position.y
	
	if anim_player:
		anim_player.play("idle")
		
	if zona_deteccion:
		zona_deteccion.body_entered.connect(_on_jugador_detectado)
		zona_deteccion.body_exited.connect(_on_jugador_perdido)
	
	if timer_ataque:
		timer_ataque.wait_time = cooldown_disparo
		timer_ataque.timeout.connect(_iniciar_carga)

func _physics_process(delta: float) -> void:
	match estado_actual:
		Estado.IDLE: _estado_idle(delta)
		Estado.COMBATE: _estado_combate(delta)
		Estado.CARGANDO: _estado_cargando(delta)
		Estado.MAREADO: _estado_mareado(delta)

	move_and_slide()

# =========================================================
# LÓGICA DE ESTADOS
# =========================================================

func _estado_idle(delta: float) -> void:
	_procesar_flotacion(delta, 1.5, 0.2) 
	
	var pos_actual_plana = Vector3(global_position.x, 0, global_position.z)
	var destino_plano = Vector3(destino_idle.x, 0, destino_idle.z)
	var distancia_destino = pos_actual_plana.distance_to(destino_plano)
	
	if distancia_destino > 0.35:
		var direccion_destino = pos_actual_plana.direction_to(destino_plano)
		if not _direccion_vuelo_segura(direccion_destino):
			destino_idle = global_position
			espera_idle = randf_range(0.8, 1.8)
			_mover_vuelo(Vector3.ZERO, 0.0, delta)
		else:
			_mover_vuelo(direccion_destino, velocidad_vuelo * 0.45, delta)
		
		var target_pos = destino_idle
		target_pos.y = global_position.y 
		if not global_position.is_equal_approx(target_pos):
			var transform_mirada = global_transform.looking_at(target_pos, Vector3.UP)
			global_transform.basis = global_transform.basis.slerp(transform_mirada.basis, clampf(velocidad_rotacion * delta, 0.0, 1.0))
	else:
		_mover_vuelo(Vector3.ZERO, 0.0, delta)
		espera_idle -= delta
		if espera_idle <= 0.0:
			var angulo := randf_range(-PI, PI)
			var distancia := randf_range(0.5, 1.5)
			destino_idle = pos_inicial + Vector3(cos(angulo), 0.0, sin(angulo)) * distancia
			espera_idle = randf_range(1.0, 2.5)
		
	velocity.y = (altura_vuelo_base - global_position.y) * 4.0
	for body in zona_deteccion.get_overlapping_bodies():
		if body.is_in_group("Player"):
			_on_jugador_detectado(body)
			break

func _estado_combate(delta: float) -> void:
	_procesar_flotacion(delta, 4.0, 0.4)
	
	if not is_instance_valid(objetivo):
		_cambiar_estado(Estado.IDLE, "idle")
		timer_ataque.stop() 
		return
		
	if timer_ataque.is_stopped():
		timer_ataque.start()
		
	_mirar_hacia_objetivo(delta)
	
	var dir_hacia_jugador = global_position.direction_to(objetivo.global_position)
	dir_hacia_jugador.y = 0 
	dir_hacia_jugador = dir_hacia_jugador.normalized()
	
	var distancia = global_position.distance_to(objetivo.global_position)
	var dir_movimiento = Vector3.ZERO
	
	if distancia < distancia_mantener:
		dir_movimiento = -dir_hacia_jugador 
		
	var dir_orbita = dir_hacia_jugador.cross(Vector3.UP).normalized()
	dir_movimiento = (dir_movimiento + (dir_orbita * 0.8)).normalized()
	
	if not _direccion_vuelo_segura(dir_movimiento):
		var alternativa = -dir_orbita
		if distancia < distancia_mantener:
			alternativa = (-dir_hacia_jugador + alternativa * 0.8).normalized()
		if _direccion_vuelo_segura(alternativa):
			dir_movimiento = alternativa
		else:
			dir_movimiento = Vector3.ZERO
	_mover_vuelo(dir_movimiento, velocidad_vuelo, delta)
	velocity.y = (altura_vuelo_base - global_position.y) * 4.0

func _estado_cargando(delta: float) -> void:
	_procesar_flotacion(delta, 8.0, 0.1) 
	velocity = Vector3.ZERO 
	velocity.y = (altura_vuelo_base - global_position.y) * 4.0
	
	if is_instance_valid(objetivo):
		_mirar_hacia_objetivo(delta)

func _estado_mareado(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravedad * delta
	else:
		velocity.x = move_toward(velocity.x, 0, 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0, 8.0 * delta)
		
	if malla_visual:
		malla_visual.position.y = lerp(malla_visual.position.y, pos_inicio_malla, 10.0 * delta)

# =========================================================
# FUNCIONES AUXILIARES
# =========================================================
func _procesar_flotacion(delta: float, velocidad_onda: float, amplitud: float) -> void:
	tiempo_flotacion += delta
	if malla_visual:
		malla_visual.position.y = pos_inicio_malla + (sin(tiempo_flotacion * velocidad_onda) * amplitud)

func _mirar_hacia_objetivo(delta: float) -> void:
	var target_pos = objetivo.global_position
	target_pos.y = global_position.y 
	if global_position.is_equal_approx(target_pos): return
	
	var transform_mirada = global_transform.looking_at(target_pos, Vector3.UP)
	global_transform.basis = global_transform.basis.slerp(transform_mirada.basis, clampf(velocidad_rotacion * delta, 0.0, 1.0))

func _direccion_vuelo_segura(direccion: Vector3) -> bool:
	if direccion.is_zero_approx():
		return false
	return TerrenoSeguro.trayecto_seguro(self, direccion, maxf(1.0, velocidad_vuelo * 0.4), 0.45, 8.0) and not TerrenoSeguro.tiene_pared(self, direccion, 1.0)

func _mover_vuelo(direccion: Vector3, rapidez: float, delta: float) -> void:
	var actual := Vector3(velocity.x, 0.0, velocity.z)
	if not actual.is_zero_approx() and not _direccion_vuelo_segura(actual):
		actual = Vector3.ZERO
	var destino := Vector3.ZERO
	if not direccion.is_zero_approx() and _direccion_vuelo_segura(direccion):
		destino = direccion.normalized() * rapidez
	actual = actual.move_toward(destino, 6.0 * delta)
	velocity.x = actual.x
	velocity.z = actual.z

func _cambiar_estado(nuevo_estado: Estado, nombre_animacion: String, transicion: float = 0.2) -> void:
	revision_estado += 1
	estado_actual = nuevo_estado
	if nuevo_estado == Estado.IDLE:
		destino_idle = pos_inicial
		espera_idle = 0.0
	if anim_player and anim_player.has_animation(nombre_animacion):
		anim_player.play(nombre_animacion, transicion)

# =========================================================
# LÓGICA DE ATAQUE
# =========================================================
func _iniciar_carga() -> void:
	if estado_actual != Estado.COMBATE or not is_instance_valid(objetivo): return
		
	print("🐸 MAGO: ¡Cargando el ki...!")
	_cambiar_estado(Estado.CARGANDO, "attackcharge ")
	timer_ataque.stop() 
	var revision := revision_estado
	
	await get_tree().create_timer(1.5).timeout
	if estado_actual == Estado.CARGANDO and revision == revision_estado:
		_ejecutar_disparo(revision)

func _ejecutar_disparo(revision: int) -> void:
	if not is_instance_valid(objetivo):
		_cambiar_estado(Estado.IDLE, "idle")
		return
	if bola_fuego_escena == null:
		push_error("SapoMago: falta asignar la escena de la bola de fuego")
		_cambiar_estado(Estado.COMBATE, "levitate")
		return
		
	if anim_player and anim_player.has_animation("attack"):
		anim_player.play("attack", 0.1) 
		anim_player.queue("levitate")
	
	await get_tree().create_timer(0.4).timeout
	
	if estado_actual != Estado.CARGANDO or revision != revision_estado:
		return
	if not is_instance_valid(objetivo):
		_cambiar_estado(Estado.IDLE, "idle")
		return
	
	var proyectil = bola_fuego_escena.instantiate()
	get_parent().add_child(proyectil) 
	proyectil.global_position = global_position - (global_transform.basis.z * 1.5)
	
	var centro_jugador = objetivo.global_position + Vector3(0, 1.0, 0)
	proyectil.direccion = proyectil.global_position.direction_to(centro_jugador).normalized()
	proyectil.objetivo_actual = objetivo
	proyectil.creador = self
	
	revision_estado += 1
	estado_actual = Estado.COMBATE
	timer_ataque.start()

# =========================================================
# SISTEMA DE VIDA Y DOLOR
# =========================================================
func recibir_dano_fisico() -> void:
	if vida_actual <= 0 or es_invulnerable: 
		return

	# Si estaba volando, el primer coñazo lo tumba
	if estado_actual != Estado.MAREADO:
		aturdir(true)
	else:
		# Si ya está en el piso mareado, le rompemos la madre
		vida_actual -= 1
		es_invulnerable = true 
		
		if vida_actual <= 0:
			morir()
		else:
			print("🩸 MAGO: ¡Me reventaste la costilla! Me queda ", vida_actual, " de vida.")
			_cambiar_estado(Estado.COMBATE, "levitate")
			
		await get_tree().create_timer(1.0).timeout
		es_invulnerable = false

func aturdir(fue_por_patada: bool = false) -> void:
	if estado_actual == Estado.MAREADO: return
		
	if fue_por_patada: print("🐸 MAGO: ¡Agh, mis dientes! ¡Qué patadón!")
	else: print("🐸 MAGO: ¡Maldita sea, mi propio ki!")
		
	_cambiar_estado(Estado.MAREADO, "hitstun") 
	timer_ataque.stop()
	velocity.x = 0.0
	velocity.z = 0.0
	var revision := revision_estado
	
	await get_tree().create_timer(4.0).timeout
	if estado_actual == Estado.MAREADO and vida_actual > 0 and revision == revision_estado:
		print("🐸 MAGO: Me sacudí el polvo. ¡Voy por ti!")
		if is_instance_valid(objetivo):
			_cambiar_estado(Estado.COMBATE, "levitate")
		else:
			_cambiar_estado(Estado.IDLE, "idle")

func morir() -> void:
	print("☠️ MAGO: Me fuí pal hueco...")
	_cambiar_estado(Estado.MAREADO, "dead") 
	timer_ataque.stop()
	$HurtBox/CollisionShape3D.set_deferred("disabled", true)
	$ZonaDeteccion/CollisionShape3D.set_deferred("disabled", true)
	
	await get_tree().create_timer(3.0).timeout
	queue_free()

# =========================================================
# SEÑALES DEL RADAR
# =========================================================
func _on_jugador_detectado(body: Node3D) -> void:
	if body.is_in_group("Player") and estado_actual == Estado.IDLE and vida_actual > 0:
		objetivo = body
		print("🐸 MAGO: ¡PREPÁRATE PA'L FUEGO, ALPARGATAS!")
		_cambiar_estado(Estado.COMBATE, "levitate")

func _on_jugador_perdido(body: Node3D) -> void:
	if body == objetivo:
		objetivo = null
		if estado_actual != Estado.MAREADO:
			print("🐸 MAGO: Se fue pal coño...")
			_cambiar_estado(Estado.IDLE, "idle")
			timer_ataque.stop()
