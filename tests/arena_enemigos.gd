extends Node3D

@export var enemigo: PackedScene
@export var posicion_enemigo := Vector3(0, 0.1, -3)

var checkpoint_anterior := false


func _enter_tree() -> void:
	checkpoint_anterior = Global.hay_checkpoint
	Global.hay_checkpoint = false


func _ready() -> void:
	if enemigo == null:
		push_error("La arena no tiene un enemigo asignado.")
		return
	var instancia := enemigo.instantiate()
	if not instancia is Node3D:
		push_error("El enemigo de la arena no es un Node3D.")
		instancia.free()
		return
	instancia.position = posicion_enemigo
	add_child(instancia)


func _exit_tree() -> void:
	Global.hay_checkpoint = checkpoint_anterior
