extends CanvasLayer

const MenuMando = preload("res://tests/menu_mando.gd")
const MENU := "res://tests/enemy_playtest.tscn"

@onready var panel: Control = $Panel
@onready var continuar: Button = $Panel/Centro/Tarjeta/Margen/Botones/Continuar

var pausa_anterior := false


func _ready() -> void:
	panel.hide()


func _input(event: InputEvent) -> void:
	var teclado: bool = event is InputEventKey and event.physical_keycode == KEY_F1 and event.pressed and not event.echo
	var mando: bool = event is InputEventJoypadButton and event.button_index == JOY_BUTTON_BACK and event.pressed
	if teclado or mando:
		if panel.visible:
			_continuar()
		else:
			_abrir()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if panel.visible:
		MenuMando.activar_enfocado(event, get_viewport())


func _abrir() -> void:
	pausa_anterior = get_tree().paused
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	panel.show()
	continuar.grab_focus()


func _continuar() -> void:
	panel.hide()
	get_tree().paused = pausa_anterior
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if pausa_anterior else Input.MOUSE_MODE_CAPTURED


func _reiniciar() -> void:
	get_tree().paused = false
	var error := get_tree().reload_current_scene()
	if error != OK:
		get_tree().paused = true
		push_error("No se pudo reiniciar la arena (error %d)." % error)


func _volver() -> void:
	get_tree().paused = false
	var error := get_tree().change_scene_to_file(MENU)
	if error != OK:
		get_tree().paused = true
		push_error("No se pudo abrir el selector de arenas (error %d)." % error)
