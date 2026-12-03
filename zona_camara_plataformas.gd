extends Area3D

func _ready() -> void:
	body_entered.connect(_al_entrar)
	body_exited.connect(_al_salir)


func _al_entrar(body: Node3D) -> void:
	if not body.is_in_group("Player"):
		return
	var camara := body.get_node_or_null("CameraPivot")
	if camara != null and camara.has_method("entrar_zona_camara"):
		camara.entrar_zona_camara(self)


func _al_salir(body: Node3D) -> void:
	if not body.is_in_group("Player"):
		return
	var camara := body.get_node_or_null("CameraPivot")
	if camara != null and camara.has_method("salir_zona_camara"):
		camara.salir_zona_camara(self)
