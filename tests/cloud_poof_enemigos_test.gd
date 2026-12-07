extends SceneTree

var fallos := 0


func _initialize() -> void:
	call_deferred("_ejecutar")


func _comprobar(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("OK: ", mensaje)
	else:
		push_error("FALLO: " + mensaje)
		fallos += 1


func _esperar_fisica(cantidad: int) -> void:
	for i in cantidad:
		await physics_frame


func _crear_enemigo(mundo: Node3D, ruta: String, posicion: Vector3) -> CharacterBody3D:
	var escena := load(ruta) as PackedScene
	if escena == null:
		push_error("No se pudo cargar " + ruta)
		fallos += 1
		return null
	var enemigo := escena.instantiate() as CharacterBody3D
	if enemigo == null:
		push_error("La escena no contiene un enemigo: " + ruta)
		fallos += 1
		return null
	enemigo.position = posicion
	mundo.add_child(enemigo)
	return enemigo


func _comprobar_efecto(nombre: String, posicion: Vector3, tolerancia := 0.6) -> void:
	var nubes := get_nodes_in_group("cloud_poof_enemigo")
	_comprobar(nubes.size() == 1, nombre + ": aparece exactamente una nube")
	if nubes.size() != 1:
		return
	var nube := nubes[0] as Node3D
	var animador := nube.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_comprobar(nube.get_parent() == current_scene and nube.global_position.distance_to(posicion) < tolerancia, nombre + ": la nube permanece en la posición del enemigo")
	_comprobar(animador != null and animador.current_animation == "cloudpoof" and animador.is_playing(), nombre + ": se reproduce cloudpoof")
	if animador != null:
		_comprobar(animador.get_animation("cloudpoof").length / animador.speed_scale < 0.6, nombre + ": la animación dura menos de 0,6 segundos")
	await _esperar_fisica(40)
	_comprobar(not is_instance_valid(nube) and get_nodes_in_group("cloud_poof_enemigo").is_empty(), nombre + ": la nube se elimina al terminar")


func _probar_muerte(mundo: Node3D, ruta: String, tipo: String) -> void:
	var enemigo = _crear_enemigo(mundo, ruta, Vector3(0, 0.1, 0))
	if enemigo == null:
		return
	await _esperar_fisica(5)
	match tipo:
		"sapito_stomp":
			enemigo.probabilidad_drop = 0.0
			enemigo._morir("stomp", Vector3.ZERO)
		"sapito_hit":
			enemigo.probabilidad_drop = 0.0
			enemigo._morir("hit", Vector3.ZERO)
		"mago":
			enemigo.vida_actual = 0
			enemigo.morir()
		"catcher", "libelula":
			enemigo.hp_actual = 1
			enemigo.recibir_dano_fisico()
		"bateador":
			enemigo.vida_actual = 1
			enemigo.recibir_dano_fisico()

	await _esperar_fisica(10)
	_comprobar(is_instance_valid(enemigo) and get_nodes_in_group("cloud_poof_enemigo").is_empty(), tipo + ": no aparece la nube antes de desaparecer")
	var ultima_posicion: Vector3 = enemigo.global_position
	var muerte_terminada := false
	var sobre_suelo := false
	var nube_prematura := false
	for i in 400:
		if not is_instance_valid(enemigo):
			break
		if not enemigo.is_queued_for_deletion() and not get_nodes_in_group("cloud_poof_enemigo").is_empty():
			nube_prematura = true
		var colision := enemigo.get_node_or_null("CollisionShape3D") as CollisionShape3D
		ultima_posicion = colision.global_position if colision != null else enemigo.global_position
		if tipo in ["catcher", "bateador", "libelula"]:
			muerte_terminada = enemigo.animacion_muerte_terminada
			sobre_suelo = enemigo.is_on_floor()
		await physics_frame
	_comprobar(not is_instance_valid(enemigo), tipo + ": el enemigo desaparece")
	_comprobar(not nube_prematura, tipo + ": no aparece la nube mientras el enemigo sigue presente")
	if tipo in ["catcher", "bateador", "libelula"]:
		_comprobar(muerte_terminada and sobre_suelo, tipo + ": espera la animación y el suelo")
	await _comprobar_efecto(tipo, ultima_posicion)


func _ejecutar() -> void:
	var mundo := Node3D.new()
	root.add_child(mundo)
	current_scene = mundo
	var piso := StaticBody3D.new()
	var colision := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = Vector3(30, 1, 30)
	colision.shape = forma
	piso.position.y = -0.5
	piso.add_child(colision)
	mundo.add_child(piso)

	await _probar_muerte(mundo, "res://sapito.tscn", "sapito_stomp")
	await _probar_muerte(mundo, "res://sapito.tscn", "sapito_hit")
	await _probar_muerte(mundo, "res://sapo_mago.tscn", "mago")
	await _probar_muerte(mundo, "res://catcher.tscn", "catcher")
	await _probar_muerte(mundo, "res://bateador.tscn", "bateador")
	await _probar_muerte(mundo, "res://libelula.tscn", "libelula")

	var catcher = _crear_enemigo(mundo, "res://catcher.tscn", Vector3(100, 100, 0))
	catcher.hp_actual = 1
	catcher.recibir_dano_fisico()
	var tiempo_muerte := 0.0
	var posicion_catcher: Vector3 = catcher.global_position
	for i in 400:
		if not is_instance_valid(catcher):
			break
		tiempo_muerte = catcher.tiempo_muerte
		posicion_catcher = catcher.get_node("CollisionShape3D").global_position
		await physics_frame
	_comprobar(not is_instance_valid(catcher) and tiempo_muerte >= 4.9, "El Catcher sin suelo conserva el límite de seguridad")
	await _comprobar_efecto("Muerte sin suelo", posicion_catcher, 2.0)

	var sapo = _crear_enemigo(mundo, "res://sapito.tscn", Vector3(0, -11, 0))
	sapo.set_physics_process(false)
	var posicion: Vector3 = sapo.get_node("CollisionShape3D").global_position
	sapo.set_physics_process(true)
	await _esperar_fisica(2)
	_comprobar(not is_instance_valid(sapo), "El sapito que cae al vacío desaparece")
	await _comprobar_efecto("Caída al vacío", posicion)

	var spawner = load("res://sapo_spawner.gd").new()
	spawner.enemigo_escena = load("res://sapito.tscn")
	mundo.add_child(spawner)
	spawner._on_timer_timeout()
	sapo = spawner.sapos_paridos[0]
	posicion = sapo.get_node("CollisionShape3D").global_position
	spawner._limpiar_sapos_huerfanos()
	spawner._limpiar_sapos_huerfanos()
	await _esperar_fisica(2)
	_comprobar(not is_instance_valid(sapo) and spawner.enemigos_vivos == 0 and spawner.sapos_paridos.is_empty(), "El nido mantiene su conteo al retirar un sapito")
	await _comprobar_efecto("Limpieza del nido", posicion)
	spawner.queue_free()

	var contenedor := Node3D.new()
	mundo.add_child(contenedor)
	_crear_enemigo(contenedor, "res://catcher.tscn", Vector3.ZERO)
	contenedor.queue_free()
	await _esperar_fisica(2)
	_comprobar(get_nodes_in_group("cloud_poof_enemigo").is_empty(), "Eliminar un contenedor no crea nubes")

	_crear_enemigo(mundo, "res://bateador.tscn", Vector3.ZERO)
	current_scene = null
	mundo.queue_free()
	await process_frame
	_comprobar(get_nodes_in_group("cloud_poof_enemigo").is_empty(), "Descargar la escena no crea nubes")
	quit(1 if fallos > 0 else 0)
