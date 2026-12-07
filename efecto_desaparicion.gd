extends RefCounted

const CLOUD_POOF := preload("res://cloud poof.blend")


static func eliminar(enemigo: Node3D) -> void:
	if enemigo.is_queued_for_deletion():
		return
	var escena := enemigo.get_tree().current_scene
	if not is_instance_valid(escena):
		push_error("No hay una escena activa para el efecto de desaparición.")
		enemigo.queue_free()
		return
	var efecto := CLOUD_POOF.instantiate()
	if not efecto is Node3D:
		push_error("El efecto cloud poof no es un Node3D.")
		efecto.free()
		enemigo.queue_free()
		return
	var animador := efecto.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if animador == null or not animador.has_animation("cloudpoof"):
		push_error("El efecto cloud poof no contiene la animación cloudpoof.")
		efecto.free()
		enemigo.queue_free()
		return
	var colision := enemigo.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var posicion := colision.global_position if colision != null else enemigo.global_position
	efecto.scale = Vector3.ONE * 0.5
	efecto.add_to_group("cloud_poof_enemigo")
	escena.add_child(efecto)
	efecto.global_position = posicion
	animador.animation_finished.connect(func(_nombre: String): efecto.queue_free(), CONNECT_ONE_SHOT)
	animador.speed_scale = 1.5
	animador.play("cloudpoof")
	enemigo.queue_free()
