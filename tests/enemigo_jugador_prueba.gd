extends CharacterBody3D

var _is_dead := false
var _secuestrador_actual: Node3D = null
var _is_kicking := false
var _is_crouch_kicking := false
var _is_kickspinning := false
var _is_long_jumping := false
var _invulnerability_timer := 0.0
var _gp_state := 0
var jump_velocity := 5.0
var vida := 10
var ultimo_impulso := Vector3.ZERO
var atacante_agarre: Node3D = null

func iniciar_aviso_agarre(secuestrador: Node3D) -> bool:
	if is_instance_valid(atacante_agarre) or _secuestrador_actual != null or _is_dead:
		return false
	atacante_agarre = secuestrador
	return true

func esta_en_aviso_agarre(secuestrador: Node3D) -> bool:
	return atacante_agarre == secuestrador

func terminar_aviso_agarre(secuestrador: Node3D) -> void:
	if atacante_agarre == secuestrador:
		atacante_agarre = null

func ser_secuestrado(secuestrador: Node3D) -> void:
	_secuestrador_actual = secuestrador

func ser_lanzado(impulso: Vector3) -> void:
	_secuestrador_actual = null
	ultimo_impulso = impulso

func take_damage(cantidad: int, _direccion: Vector3) -> void:
	vida -= cantidad
