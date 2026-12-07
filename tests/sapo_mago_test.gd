extends SceneTree

var fallos := 0
var disparos: Array[Node] = []


func _initialize() -> void:
	call_deferred("_ejecutar")


func _comprobar(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("OK: ", mensaje)
	else:
		push_error("FALLO: " + mensaje)
		fallos += 1


func _registrar_disparo(nodo: Node) -> void:
	if nodo.get_script() == load("res://bola_fuego.gd"):
		disparos.append(nodo)
		nodo.set_physics_process(false)


func _esperar_fisica(cantidad: int) -> void:
	for i in cantidad:
		await physics_frame


func _ejecutar() -> void:
	var mundo := Node3D.new()
	root.add_child(mundo)
	current_scene = mundo
	var piso := StaticBody3D.new()
	var colision := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = Vector3(10, 1, 10)
	colision.shape = forma
	piso.position.y = -0.5
	piso.add_child(colision)
	mundo.add_child(piso)
	var jugador := CharacterBody3D.new()
	jugador.add_to_group("Player")
	jugador.position = Vector3(0, 0, -4)
	mundo.add_child(jugador)
	var mago = load("res://sapo_mago.tscn").instantiate()
	mago.position = Vector3(0, 2, 0)
	mundo.add_child(mago)
	mundo.child_entered_tree.connect(_registrar_disparo)
	await _esperar_fisica(2)
	mago.set_physics_process(false)
	mago.objetivo = jugador
	mago._cambiar_estado(mago.Estado.COMBATE, "levitate")
	mago._iniciar_carga()
	await create_timer(1.9).timeout
	_comprobar(disparos.size() == 1 and mago.estado_actual == mago.Estado.COMBATE, "El primer ataque dispara una bola")
	_comprobar(disparos[0].has_node("Orientacion/Efecto/Head"), "La bola utiliza el efecto visual importado")
	var efecto := disparos[0].get_node("Orientacion/Efecto") as Node3D
	_comprobar(efecto.get_script() != null and efecto.get_node("Head").material_override != null, "El efecto carga su controlador y materiales")
	disparos[0]._physics_process(0.01)
	_comprobar(disparos[0].orientacion.global_basis.z.dot(disparos[0].direccion.normalized()) < -0.99, "El efecto apunta en la dirección del proyectil")
	mago._iniciar_carga()
	await create_timer(3.0).timeout
	_comprobar(disparos.size() == 4 and mago.estado_actual == mago.Estado.COMBATE, "El segundo ataque lanza una ráfaga de tres bolas")
	mago._iniciar_carga()
	await create_timer(1.9).timeout
	_comprobar(disparos.size() == 5, "El patrón vuelve al disparo individual")
	mago._iniciar_carga()
	await create_timer(2.2).timeout
	var antes := disparos.size()
	mago.aturdir()
	await create_timer(0.9).timeout
	_comprobar(antes == 6 and disparos.size() == antes and mago.estado_actual == mago.Estado.MAREADO, "El aturdimiento interrumpe los disparos restantes de la ráfaga")
	for disparo in disparos:
		if is_instance_valid(disparo):
			disparo.queue_free()

	mago.set_physics_process(true)
	mago.global_position = Vector3(7, 2, 0)
	mago.velocity = Vector3.ZERO
	mago._cambiar_estado(mago.Estado.COMBATE, "levitate")
	mago.aturdir()
	_comprobar(mago.destino_aterrizaje != null and mago.destino_aterrizaje.x < 5.0, "Aturdido sobre el vacío busca una plataforma")
	await _esperar_fisica(150)
	_comprobar(mago.estado_actual == mago.Estado.MAREADO and mago.is_on_floor() and absf(mago.global_position.x) < 5.0, "Regresa a tierra y permanece vulnerable")
	mago.recibir_dano_fisico()
	_comprobar(mago.vida_actual == mago.vida_maxima - 1 and mago.estado_actual == mago.Estado.COMBATE, "El jugador puede dañarlo al regresar")

	mago.global_position = Vector3(100, 2, 0)
	mago.velocity = Vector3.ZERO
	mago.aturdir()
	_comprobar(mago.destino_aterrizaje == null and mago.tiempo_mareo > 0.0, "Sin plataforma cercana queda aturdido en el aire en vez de caer")
	mago.tiempo_mareo = 0.1
	await _esperar_fisica(10)
	_comprobar(mago.estado_actual == mago.Estado.COMBATE and mago.global_position.y > 1.5, "Sin plataforma se recupera sin caer al vacío")
	mago.set_physics_process(false)
	mago.global_position = Vector3(0, 2, 0)
	mago.objetivo = jugador
	mago.siguiente_rafaga = false
	mago._cambiar_estado(mago.Estado.COMBATE, "levitate")
	mago._iniciar_carga()
	var previo := disparos.size()
	paused = true
	await create_timer(2.0).timeout
	_comprobar(disparos.size() == previo and mago.estado_actual == mago.Estado.CARGANDO, "La carga no dispara mientras el juego está pausado")
	paused = false
	await create_timer(1.9).timeout
	_comprobar(disparos.size() == previo + 1, "La carga continúa al reanudar")
	mago._iniciar_carga()
	mago.objetivo = null
	mago._estado_cargando(0.0)
	_comprobar(mago.estado_actual == mago.Estado.IDLE, "Perder el objetivo durante la carga no deja al mago bloqueado")
	var temporal = load("res://bola_fuego.tscn").instantiate()
	temporal.tiempo_vida = 0.1
	mundo.child_entered_tree.disconnect(_registrar_disparo)
	mundo.add_child(temporal)
	await _esperar_fisica(12)
	_comprobar(not is_instance_valid(temporal), "El proyectil desaparece al agotar su tiempo de vida")
	mundo.queue_free()
	await create_timer(2.0).timeout
	await process_frame
	print("Fallos: ", fallos)
	quit(1 if fallos > 0 else 0)
