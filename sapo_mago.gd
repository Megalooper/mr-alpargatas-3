extends CharacterBody3D

const EfectoDesaparicion = preload("res://efecto_desaparicion.gd")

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
@export var radio_persecucion: float = 16.0
@export var velocidad_regreso: float = 6.0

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
@export var tiempo_carga: float = 1.2
@export var tiempo_carga_rafaga: float = 1.7
@export var intervalo_rafaga: float = 0.35
@export var duracion_mareo: float = 4.0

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
var sentido_orbita := 1.0
var tiempo_orbita := 0.0
var siguiente_rafaga := false
var destino_aterrizaje: Variant = null
var tiempo_regreso := 0.0
var tiempo_mareo := 0.0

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
	
	var distancia := Vector2(global_position.x - objetivo.global_position.x, global_position.z - objetivo.global_position.z).length()
	var dir_movimiento = Vector3.ZERO
	
	if distancia < distancia_mantener - 1.0:
		dir_movimiento = -dir_hacia_jugador
	elif distancia > distancia_mantener + 2.0:
		dir_movimiento = dir_hacia_jugador
		
	tiempo_orbita -= delta
	if tiempo_orbita <= 0.0:
		sentido_orbita *= -1.0
		tiempo_orbita = randf_range(2.5, 4.0)
	var dir_orbita = dir_hacia_jugador.cross(Vector3.UP).normalized() * sentido_orbita
	dir_movimiento = (dir_movimiento + (dir_orbita * 0.8)).normalized()
	var desde_inicio := Vector3(global_position.x - pos_inicial.x, 0.0, global_position.z - pos_inicial.z)
	if desde_inicio.length() > radio_persecucion:
		dir_movimiento = -desde_inicio.normalized()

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
	_procesar_flotacion(delta, 12.0 if siguiente_rafaga else 8.0, 0.2 if siguiente_rafaga else 0.1)
	velocity = Vector3.ZERO 
	velocity.y = (altura_vuelo_base - global_position.y) * 4.0
	
	if is_instance_valid(objetivo):
		_mirar_hacia_objetivo(delta)
	else:
		_cambiar_estado(Estado.IDLE, "idle")
		timer_ataque.stop()

func _estado_mareado(delta: float) -> void:
	if destino_aterrizaje != null:
		tiempo_regreso += delta
		var direccion := Vector3(destino_aterrizaje.x - global_position.x, 0.0, destino_aterrizaje.z - global_position.z)
		if direccion.length() > 0.35 and tiempo_regreso < 8.0:
			_mover_vuelo(direccion.normalized(), velocidad_regreso, delta)
			velocity.y = 0.0
			return
		if direccion.length() > 0.35:
			push_warning("SapoMago: no pudo regresar a una plataforma; se recuperará en el aire.")
			destino_aterrizaje = null
			tiempo_mareo = duracion_mareo
			velocity = Vector3.ZERO
		else:
			destino_aterrizaje = null
			velocity.x = 0.0
			velocity.z = 0.0
	if tiempo_mareo > 0.0:
		velocity = Vector3.ZERO
		tiempo_mareo -= delta
		if tiempo_mareo <= 0.0 and vida_actual > 0:
			_cambiar_estado(Estado.COMBATE if is_instance_valid(objetivo) else Estado.IDLE, "levitate" if is_instance_valid(objetivo) else "idle")
		return
	if not is_on_floor():
		velocity.y -= gravedad * delta
	else:
		velocity.x = move_toward(velocity.x, 0, 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0, 8.0 * delta)
		if vida_actual > 0:
			tiempo_mareo = duracion_mareo
		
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
	return not TerrenoSeguro.tiene_pared(self, direccion, 1.0)


func _buscar_aterrizaje() -> Variant:
	var espacio := get_world_3d().direct_space_state
	var excluir: Array[RID] = [get_rid()]
	for jugador in get_tree().get_nodes_in_group("Player"):
		if jugador is CollisionObject3D:
			excluir.append(jugador.get_rid())
	for radio in [0.0, 2.0, 4.0, 6.0, 8.0, 12.0, 16.0, 24.0]:
		var muestras := 1 if radio == 0.0 else 16
		for i in muestras:
			var angulo := TAU * i / muestras
			var centro: Vector3 = global_position + Vector3(cos(angulo), 0.0, sin(angulo)) * radio
			var suelo_valido := true
			var altura := 0.0
			for offset in [Vector3.ZERO, Vector3(0.6, 0, 0), Vector3(-0.6, 0, 0), Vector3(0, 0, 0.6), Vector3(0, 0, -0.6)]:
				var inicio: Vector3 = centro + offset + Vector3.UP
				var consulta := PhysicsRayQueryParameters3D.create(inicio, inicio + Vector3.DOWN * 40.0, collision_mask, excluir)
				var resultado := espacio.intersect_ray(consulta)
				if resultado.is_empty() or resultado.collider is CharacterBody3D or resultado.normal.dot(Vector3.UP) < cos(floor_max_angle):
					suelo_valido = false
					break
				if offset == Vector3.ZERO:
					altura = resultado.position.y
				elif absf(resultado.position.y - altura) > 0.5:
					suelo_valido = false
					break
			if suelo_valido:
				return centro
	return null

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
	
	await get_tree().create_timer(tiempo_carga_rafaga if siguiente_rafaga else tiempo_carga, false).timeout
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
	
	await get_tree().create_timer(0.4, false).timeout
	
	if estado_actual != Estado.CARGANDO or revision != revision_estado:
		return
	if not is_instance_valid(objetivo):
		_cambiar_estado(Estado.IDLE, "idle")
		return
	
	var cantidad := 3 if siguiente_rafaga else 1
	siguiente_rafaga = not siguiente_rafaga
	for i in cantidad:
		if estado_actual != Estado.CARGANDO or revision != revision_estado or not is_instance_valid(objetivo):
			return
		var proyectil = bola_fuego_escena.instantiate()
		get_parent().add_child(proyectil)
		proyectil.global_position = global_position - (global_transform.basis.z * 1.5)
		var centro_jugador = objetivo.global_position + Vector3(0, 1.0, 0)
		proyectil.direccion = proyectil.global_position.direction_to(centro_jugador).normalized()
		proyectil.objetivo_actual = objetivo
		proyectil.creador = self
		if i < cantidad - 1:
			await get_tree().create_timer(intervalo_rafaga, false).timeout
	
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
			
		await get_tree().create_timer(1.0, false).timeout
		es_invulnerable = false

func aturdir(fue_por_patada: bool = false) -> void:
	if estado_actual == Estado.MAREADO: return
		
	if fue_por_patada: print("🐸 MAGO: ¡Agh, mis dientes! ¡Qué patadón!")
	else: print("🐸 MAGO: ¡Maldita sea, mi propio ki!")
		
	_cambiar_estado(Estado.MAREADO, "hitstun") 
	timer_ataque.stop()
	velocity = Vector3.ZERO
	destino_aterrizaje = _buscar_aterrizaje()
	tiempo_regreso = 0.0
	tiempo_mareo = 0.0
	if destino_aterrizaje == null:
		push_warning("SapoMago: no encontró una plataforma; se recuperará en el aire.")
		tiempo_mareo = duracion_mareo

func morir() -> void:
	print("☠️ MAGO: Me fuí pal hueco...")
	_cambiar_estado(Estado.MAREADO, "dead") 
	destino_aterrizaje = null
	tiempo_mareo = 0.0
	timer_ataque.stop()
	$HurtBox/CollisionShape3D.set_deferred("disabled", true)
	$ZonaDeteccion/CollisionShape3D.set_deferred("disabled", true)
	
	await get_tree().create_timer(3.0, false).timeout
	EfectoDesaparicion.eliminar(self)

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
