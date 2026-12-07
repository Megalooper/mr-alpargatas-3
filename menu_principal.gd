extends Control

@onready var panel_opciones: Control = $PanelOpciones
@onready var botones: VBoxContainer = $Margen/Distribucion/Columna/Tarjeta/Botones
@onready var camara_menu: Camera3D = $SubViewportContainer/SubViewport/PivoteCamara/Camera3D
@onready var sub_viewport: SubViewport = $SubViewportContainer/SubViewport
@onready var pivote_camara: Node3D = $SubViewportContainer/SubViewport/PivoteCamara


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for boton: TextureButton in botones.get_children():
		boton.focus_entered.connect(_actualizar_resaltado.bind(boton))
		boton.focus_exited.connect(_actualizar_resaltado.bind(boton))
		boton.mouse_entered.connect(_actualizar_resaltado.bind(boton))
		boton.mouse_exited.connect(_actualizar_resaltado.bind(boton))
	panel_opciones.hide()
	panel_opciones.cerrado.connect(_cerrar_opciones)
	botones.get_node("BtnInicio").pressed.connect(_iniciar)
	botones.get_node("BtnOpciones").pressed.connect(_abrir_opciones)
	botones.get_node("BtnSalir").pressed.connect(get_tree().quit)
	camara_menu.make_current()
	var jugador := sub_viewport.find_child("Player3D", true, false)
	if jugador:
		jugador.queue_free()
	var menu_pausa_fondo := sub_viewport.find_child("MenuPausa", true, false)
	if menu_pausa_fondo:
		menu_pausa_fondo.queue_free()
	var entorno := sub_viewport.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if entorno and entorno.environment:
		entorno.environment.fog_enabled = false
		entorno.environment.volumetric_fog_enabled = false
	botones.get_node("BtnInicio").grab_focus()


func _actualizar_resaltado(boton: TextureButton) -> void:
	boton.self_modulate = Color(1.0, 0.78, 0.42) if boton.has_focus() or boton.is_hovered() else Color.WHITE


func _process(delta: float) -> void:
	pivote_camara.rotation.y += 0.15 * delta


func _iniciar() -> void:
	var error := get_tree().change_scene_to_file("res://level.tscn")
	if error != OK:
		push_error("No se pudo iniciar el nivel (%s)." % error_string(error))


func _abrir_opciones() -> void:
	for boton in botones.get_children():
		boton.focus_mode = Control.FOCUS_NONE
	panel_opciones.abrir()


func _cerrar_opciones() -> void:
	for boton in botones.get_children():
		boton.focus_mode = Control.FOCUS_ALL
	botones.get_node("BtnOpciones").grab_focus()
