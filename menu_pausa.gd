extends CanvasLayer

@onready var panel_opciones = $PanelOpciones
@onready var botones: VBoxContainer = $Fondo/Centro/Tarjeta/Botones
@onready var reanudar: Button = $Fondo/Centro/Tarjeta/Botones/BtnReanudar
@onready var opciones: Button = $Fondo/Centro/Tarjeta/Botones/BtnOpciones
@onready var volver_menu: Button = $Fondo/Centro/Tarjeta/Botones/BtnVolverMenu


func _ready() -> void:
	hide()
	panel_opciones.hide()
	panel_opciones.cerrado.connect(_cerrar_opciones)
	reanudar.pressed.connect(_reanudar)
	opciones.pressed.connect(_abrir_opciones)
	volver_menu.pressed.connect(_volver_menu)


func _unhandled_input(evento: InputEvent) -> void:
	if not visible:
		if not get_tree().paused and evento.is_action_pressed("pause"):
			_abrir()
			get_viewport().set_input_as_handled()
	elif not evento.is_action("ui_accept") and (evento.is_action_pressed("pause") or evento.is_action_pressed("ui_cancel")):
		if panel_opciones.visible:
			panel_opciones.cerrar()
		else:
			_reanudar()
		get_viewport().set_input_as_handled()


func _abrir() -> void:
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show()
	reanudar.grab_focus()


func _reanudar() -> void:
	if panel_opciones.visible:
		panel_opciones.cerrar()
	hide()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _abrir_opciones() -> void:
	for boton in [reanudar, opciones, volver_menu]:
		boton.focus_mode = Control.FOCUS_NONE
	panel_opciones.abrir()


func _cerrar_opciones() -> void:
	for boton in [reanudar, opciones, volver_menu]:
		boton.focus_mode = Control.FOCUS_ALL
	opciones.grab_focus()


func _volver_menu() -> void:
	get_tree().paused = false
	var error := get_tree().change_scene_to_file("res://menu_principal.tscn")
	if error != OK:
		get_tree().paused = true
		push_error("No se pudo volver al menú principal (%s)." % error_string(error))
