extends RefCounted


static func trayecto_seguro(cuerpo: CharacterBody3D, direccion: Vector3, distancia: float, ancho: float = 0.3, profundidad: float = 2.5) -> bool:
	var avance := Vector3(direccion.x, 0.0, direccion.z).normalized()
	if avance.is_zero_approx():
		return false
	var lateral := Vector3(-avance.z, 0.0, avance.x)
	var espacio := cuerpo.get_world_3d().direct_space_state
	var excluir: Array[RID] = [cuerpo.get_rid()]
	for jugador in cuerpo.get_tree().get_nodes_in_group("Player"):
		if jugador is CollisionObject3D:
			excluir.append(jugador.get_rid())
	var pasos := maxi(1, ceili(distancia / 0.5))
	for paso in range(1, pasos + 1):
		for desplazamiento: float in [-ancho, 0.0, ancho]:
			var inicio: Vector3 = cuerpo.global_position + avance * (distancia * paso / pasos) + lateral * desplazamiento + Vector3.UP * 0.8
			var consulta := PhysicsRayQueryParameters3D.create(inicio, inicio + Vector3.DOWN * profundidad, cuerpo.collision_mask, excluir)
			var resultado := espacio.intersect_ray(consulta)
			if resultado.is_empty() or resultado.collider is CharacterBody3D:
				return false
			if resultado.normal.dot(Vector3.UP) < cos(cuerpo.floor_max_angle):
				return false
	return true


static func tiene_pared(cuerpo: CharacterBody3D, direccion: Vector3, distancia: float) -> bool:
	var avance := Vector3(direccion.x, 0.0, direccion.z).normalized()
	if avance.is_zero_approx():
		return false
	var excluir: Array[RID] = [cuerpo.get_rid()]
	for jugador in cuerpo.get_tree().get_nodes_in_group("Player"):
		if jugador is CollisionObject3D:
			excluir.append(jugador.get_rid())
	var inicio := cuerpo.global_position + Vector3.UP * 0.5
	var consulta := PhysicsRayQueryParameters3D.create(inicio, inicio + avance * distancia, cuerpo.collision_mask, excluir)
	return not cuerpo.get_world_3d().direct_space_state.intersect_ray(consulta).is_empty()


static func buscar_desvio(cuerpo: CharacterBody3D, direccion: Vector3, distancia_suelo: float, distancia_pared: float) -> Vector3:
	var opciones := [direccion.rotated(Vector3.UP, PI / 2.0), direccion.rotated(Vector3.UP, -PI / 2.0)]
	opciones.shuffle()
	for opcion: Vector3 in opciones:
		if trayecto_seguro(cuerpo, opcion, distancia_suelo) and not tiene_pared(cuerpo, opcion, distancia_pared):
			return opcion.normalized()
	return Vector3.ZERO
