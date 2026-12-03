extends Node3D

@export_group("Sensibilidad")
@export_range(0.0, 1.0) var mouse_sens := 0.25
@export var joy_sens := 2.5
@export_range(0.0, 0.9) var camera_stick_deadzone := 0.15
@export var suavizado_stick := 12.0

@export_group("Límites")
@export var pitch_min_deg := -60.0
@export var pitch_max_deg := 60.0

@export_group("Seguimiento")
@export var altura_pivote := 1.5
@export var seguimiento_horizontal := 15.0
@export var seguimiento_vertical := 8.0
@export var yaw_follow_speed := 0.7
@export var move_deadzone := 0.15
@export var espera_control_manual := 1.2
@export var espera_movimiento := 0.6
@export_range(0.0, 180.0) var giro_automatico_max_deg := 35.0
@export var velocidad_recentrado := 12.0

@export_group("Zonas de plataformas")
@export var velocidad_zona := 1.5

var _input_dir := Vector2.ZERO
var _velocidad_stick := Vector2.ZERO
var _seguir_jugador := true
var _is_centering := false
var _espera_manual := 0.0
var _tiempo_movimiento := 0.0
var _direccion_movimiento := Vector2.ZERO
var _origen_seguimiento := 0.0
var _zonas_camara: Array[Area3D] = []
var _direccion_zona := Vector3.ZERO
var _pitch_manual := 0.0
var _recuperar_pitch := false

@onready var player: Node3D = get_parent()
@onready var skin: Node3D = %Sophia_Skin
@onready var camera_3d: Camera3D = $SpringArm3D/Camera3D
@onready var spring_arm: SpringArm3D = $SpringArm3D


func _ready() -> void:
	top_level = true
	global_position = player.global_position + Vector3.UP * altura_pivote
	_pitch_manual = rotation.x

	if player is CollisionObject3D:
		spring_arm.add_excluded_object(player.get_rid())

	spring_arm.collision_mask = 1
	spring_arm.margin = 0.2


func soltar() -> void:
	_seguir_jugador = false


func atar() -> void:
	_seguir_jugador = true
	if is_instance_valid(player):
		global_position = player.global_position + Vector3.UP * altura_pivote
		reset_physics_interpolation()


func entrar_zona_camara(zona: Area3D) -> void:
	if not _zonas_camara.has(zona):
		_zonas_camara.append(zona)
		_activar_zona(zona)


func salir_zona_camara(zona: Area3D) -> void:
	var era_activa: bool = not _zonas_camara.is_empty() and _zonas_camara.back() == zona
	_zonas_camara.erase(zona)
	if era_activa:
		_actualizar_zona()


func _activar_zona(zona: Area3D) -> void:
	var destino := zona.get_node_or_null("Destino") as Node3D
	if destino == null:
		push_warning("La zona de cámara no tiene un nodo Destino: %s" % zona.get_path())
		_zonas_camara.erase(zona)
		_actualizar_zona()
		return
	var direccion := destino.global_position - player.global_position
	direccion.y = 0.0
	_direccion_zona = direccion.normalized()


func _actualizar_zona() -> void:
	while not _zonas_camara.is_empty() and not is_instance_valid(_zonas_camara.back()):
		_zonas_camara.pop_back()
	if not _zonas_camara.is_empty():
		_activar_zona(_zonas_camara.back())


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("center_camera"):
		_is_centering = true
		_velocidad_stick = Vector2.ZERO


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		_acumular_raton(event.relative)


func _acumular_raton(desplazamiento: Vector2) -> void:
	_input_dir += desplazamiento


func _physics_process(delta: float) -> void:
	if _seguir_jugador and is_instance_valid(player):
		var destino := player.global_position + Vector3.UP * altura_pivote
		var peso_horizontal := 1.0 - exp(-seguimiento_horizontal * delta)
		var peso_vertical := 1.0 - exp(-seguimiento_vertical * delta)
		global_position.x = lerpf(global_position.x, destino.x, peso_horizontal)
		global_position.z = lerpf(global_position.z, destino.z, peso_horizontal)
		global_position.y = lerpf(global_position.y, destino.y, peso_vertical)

	var joy := Input.get_vector("camera_left", "camera_right", "camera_up", "camera_down", camera_stick_deadzone)
	var mouse := _input_dir
	_input_dir = Vector2.ZERO
	var control_manual := not joy.is_zero_approx() or not mouse.is_zero_approx()

	if control_manual:
		_is_centering = false
		_espera_manual = espera_control_manual
		_tiempo_movimiento = 0.0

	if _is_centering and is_instance_valid(skin):
		_recentrar(delta)
		return

	var peso_stick := 1.0 - exp(-suavizado_stick * delta)
	_velocidad_stick = _velocidad_stick.lerp(joy * joy_sens, peso_stick)
	if _velocidad_stick.length() < 0.01 and joy.is_zero_approx():
		_velocidad_stick = Vector2.ZERO

	rotation.x += _velocidad_stick.y * delta + deg_to_rad(mouse.y * mouse_sens)
	rotation.y -= _velocidad_stick.x * delta + deg_to_rad(mouse.x * mouse_sens)
	rotation.x = clampf(rotation.x, deg_to_rad(pitch_min_deg), deg_to_rad(pitch_max_deg))
	if not is_zero_approx(_velocidad_stick.y) or not is_zero_approx(mouse.y):
		_pitch_manual = rotation.x

	if control_manual or not _velocidad_stick.is_zero_approx():
		return
	if _espera_manual > 0.0:
		_espera_manual = maxf(_espera_manual - delta, 0.0)
		return

	if not _zonas_camara.is_empty():
		if not is_instance_valid(_zonas_camara.back()):
			_actualizar_zona()
		if not _zonas_camara.is_empty():
			_seguir_zona(delta)
			return

	if _recuperar_pitch:
		rotation.x = lerpf(rotation.x, _pitch_manual, 1.0 - exp(-velocidad_zona * delta))
		if absf(rotation.x - _pitch_manual) < 0.01:
			_recuperar_pitch = false
	_seguir_movimiento(delta)


func _seguir_zona(delta: float) -> void:
	var zona: Area3D = _zonas_camara.back()
	var destino := zona.get_node_or_null("Destino") as Node3D
	if destino == null:
		_activar_zona(zona)
		return
	var direccion := destino.global_position - player.global_position
	var horizontal := Vector3(direccion.x, 0.0, direccion.z)
	if horizontal.length() < 1.5 or horizontal.dot(_direccion_zona) <= 0.0:
		return
	var yaw_objetivo := Vector3.BACK.signed_angle_to(horizontal.normalized(), Vector3.UP)
	var punto_medio := player.global_position.lerp(destino.global_position, 0.5)
	var altura := global_position.y - punto_medio.y
	var pitch_objetivo := clampf(atan2(altura, horizontal.length() * 0.5), deg_to_rad(pitch_min_deg), deg_to_rad(pitch_max_deg))
	var peso := 1.0 - exp(-velocidad_zona * delta)
	rotation.y = lerp_angle(rotation.y, yaw_objetivo, peso)
	rotation.x = lerpf(rotation.x, pitch_objetivo, peso)
	_recuperar_pitch = true


func _recentrar(delta: float) -> void:
	var peso := 1.0 - exp(-velocidad_recentrado * delta)
	rotation.y = lerp_angle(rotation.y, skin.global_rotation.y, peso)
	_espera_manual = espera_control_manual
	_tiempo_movimiento = 0.0
	if absf(angle_difference(rotation.y, skin.global_rotation.y)) < 0.01:
		_is_centering = false


func _seguir_movimiento(delta: float) -> void:
	var movimiento := Input.get_vector("move_left", "move_right", "move_up", "move_down", move_deadzone)
	if movimiento.is_zero_approx() or movimiento.y > 0.1:
		_tiempo_movimiento = 0.0
		return
	if player is CharacterBody3D and Vector2(player.velocity.x, player.velocity.z).length() < 0.3:
		_tiempo_movimiento = 0.0
		return

	var direccion := movimiento.normalized()
	if _tiempo_movimiento == 0.0 or direccion.dot(_direccion_movimiento) < 0.95:
		_direccion_movimiento = direccion
		_origen_seguimiento = rotation.y
		_tiempo_movimiento = 0.0
	_tiempo_movimiento += delta
	if _tiempo_movimiento < espera_movimiento:
		return

	var forward := -camera_3d.global_basis.z
	var right := camera_3d.global_basis.x
	forward.y = 0.0
	right.y = 0.0
	if forward.length_squared() < 0.001 or right.length_squared() < 0.001:
		return

	var direccion_mundo := forward.normalized() * -movimiento.y + right.normalized() * movimiento.x
	var yaw_objetivo := Vector3.BACK.signed_angle_to(direccion_mundo.normalized(), Vector3.UP)
	var limite := deg_to_rad(giro_automatico_max_deg)
	var correccion := clampf(angle_difference(_origen_seguimiento, yaw_objetivo), -limite, limite)
	var peso := 1.0 - exp(-yaw_follow_speed * delta)
	rotation.y = lerp_angle(rotation.y, _origen_seguimiento + correccion, peso)
