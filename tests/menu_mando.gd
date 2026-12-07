extends RefCounted


static func activar_enfocado(event: InputEvent, viewport: Viewport) -> void:
	if event is InputEventJoypadButton and event.is_action_pressed("jump"):
		var boton := viewport.gui_get_focus_owner() as Button
		if boton != null and not boton.disabled:
			boton.pressed.emit()
			viewport.set_input_as_handled()
