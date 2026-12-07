extends Node

const RUTA_ARCHIVO := "user://controles.cfg"
const NOMBRES := {
	"move_up": "Avanzar",
	"move_down": "Retroceder",
	"move_left": "Izquierda",
	"move_right": "Derecha",
	"jump": "Saltar",
	"crouch": "Agacharse",
	"kick": "Patear",
	"kickspin": "Patada giratoria",
	"pause": "Pausa",
	"center_camera": "Centrar cámara",
	"camera_left": "Cámara izquierda",
	"camera_right": "Cámara derecha",
	"camera_up": "Cámara arriba",
	"camera_down": "Cámara abajo",
}

var controles_por_defecto := {
	"move_up": {"teclado": [{"tipo": "tecla", "codigo": KEY_W}, {"tipo": "tecla", "codigo": KEY_UP}], "mando": [{"tipo": "boton", "codigo": JOY_BUTTON_DPAD_UP}, {"tipo": "eje", "codigo": JOY_AXIS_LEFT_Y, "valor": -1.0}]},
	"move_down": {"teclado": [{"tipo": "tecla", "codigo": KEY_S}, {"tipo": "tecla", "codigo": KEY_DOWN}], "mando": [{"tipo": "boton", "codigo": JOY_BUTTON_DPAD_DOWN}, {"tipo": "eje", "codigo": JOY_AXIS_LEFT_Y, "valor": 1.0}]},
	"move_left": {"teclado": [{"tipo": "tecla", "codigo": KEY_A}, {"tipo": "tecla", "codigo": KEY_LEFT}], "mando": [{"tipo": "boton", "codigo": JOY_BUTTON_DPAD_LEFT}, {"tipo": "eje", "codigo": JOY_AXIS_LEFT_X, "valor": -1.0}]},
	"move_right": {"teclado": [{"tipo": "tecla", "codigo": KEY_D}, {"tipo": "tecla", "codigo": KEY_RIGHT}], "mando": [{"tipo": "boton", "codigo": JOY_BUTTON_DPAD_RIGHT}, {"tipo": "eje", "codigo": JOY_AXIS_LEFT_X, "valor": 1.0}]},
	"jump": {"teclado": [{"tipo": "tecla", "codigo": KEY_SPACE}, {"tipo": "raton", "codigo": MOUSE_BUTTON_LEFT}], "mando": [{"tipo": "boton", "codigo": JOY_BUTTON_A}, null]},
	"crouch": {"teclado": [{"tipo": "tecla", "codigo": KEY_CTRL}, {"tipo": "raton", "codigo": MOUSE_BUTTON_MIDDLE}], "mando": [{"tipo": "boton", "codigo": JOY_BUTTON_RIGHT_SHOULDER}, null]},
	"kick": {"teclado": [{"tipo": "tecla", "codigo": KEY_J}, {"tipo": "raton", "codigo": MOUSE_BUTTON_RIGHT}], "mando": [{"tipo": "boton", "codigo": JOY_BUTTON_X}, null]},
	"kickspin": {"teclado": [{"tipo": "tecla", "codigo": KEY_K}, {"tipo": "tecla", "codigo": KEY_E}], "mando": [{"tipo": "boton", "codigo": JOY_BUTTON_Y}, null]},
	"pause": {"teclado": [{"tipo": "tecla", "codigo": KEY_ENTER}, {"tipo": "tecla", "codigo": KEY_P}], "mando": [{"tipo": "boton", "codigo": JOY_BUTTON_START}, null]},
	"center_camera": {"teclado": [{"tipo": "tecla", "codigo": KEY_V}, {"tipo": "tecla", "codigo": KEY_C}], "mando": [{"tipo": "boton", "codigo": JOY_BUTTON_RIGHT_STICK}, null]},
	"camera_left": {"teclado": [null, null], "mando": [{"tipo": "eje", "codigo": JOY_AXIS_RIGHT_X, "valor": -1.0}, null]},
	"camera_right": {"teclado": [null, null], "mando": [{"tipo": "eje", "codigo": JOY_AXIS_RIGHT_X, "valor": 1.0}, null]},
	"camera_up": {"teclado": [null, null], "mando": [{"tipo": "eje", "codigo": JOY_AXIS_RIGHT_Y, "valor": -1.0}, null]},
	"camera_down": {"teclado": [null, null], "mando": [{"tipo": "eje", "codigo": JOY_AXIS_RIGHT_Y, "valor": 1.0}, null]},
}
var controles_actuales: Dictionary = {}
var ruta_archivo := RUTA_ARCHIVO
var ultimo_error := ""
var ultimo_intercambio := ""
var mando_conectado := false
var tipo_mando := "teclado"


func _ready() -> void:
	cargar_controles()
	_configurar_navegacion_mando()
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	_revisar_mandos_conectados()


func _configurar_navegacion_mando() -> void:
	for par in [
		["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B],
		["ui_up", JOY_BUTTON_DPAD_UP], ["ui_down", JOY_BUTTON_DPAD_DOWN],
		["ui_left", JOY_BUTTON_DPAD_LEFT], ["ui_right", JOY_BUTTON_DPAD_RIGHT],
	]:
		var evento := InputEventJoypadButton.new()
		evento.device = -1
		evento.button_index = par[1]
		if not InputMap.action_has_event(par[0], evento):
			InputMap.action_add_event(par[0], evento)
	for par in [
		["ui_up", JOY_AXIS_LEFT_Y, -1.0], ["ui_down", JOY_AXIS_LEFT_Y, 1.0],
		["ui_left", JOY_AXIS_LEFT_X, -1.0], ["ui_right", JOY_AXIS_LEFT_X, 1.0],
	]:
		var evento := InputEventJoypadMotion.new()
		evento.device = -1
		evento.axis = par[1]
		evento.axis_value = par[2]
		if not InputMap.action_has_event(par[0], evento):
			InputMap.action_add_event(par[0], evento)


func _entrada_valida(entrada: Variant, grupo: String) -> bool:
	if entrada == null:
		return true
	if not entrada is Dictionary or not entrada.has("tipo") or not entrada.has("codigo") or not entrada.codigo is int:
		return false
	if grupo == "teclado":
		return (entrada.tipo == "tecla" and entrada.codigo > 0) or (entrada.tipo == "raton" and entrada.codigo > 0)
	if entrada.tipo == "boton":
		return entrada.codigo >= 0 and entrada.codigo < JOY_BUTTON_MAX
	return entrada.tipo == "eje" and entrada.codigo >= 0 and entrada.codigo < JOY_AXIS_MAX \
		and entrada.has("valor") and entrada.valor in [-1.0, 1.0]


func _asignaciones_validas(valor: Variant) -> bool:
	if not valor is Dictionary:
		return false
	for grupo in ["teclado", "mando"]:
		if not valor.has(grupo) or not valor[grupo] is Array or valor[grupo].size() != 2:
			return false
		for entrada in valor[grupo]:
			if not _entrada_valida(entrada, grupo):
				return false
	return true


func cargar_controles() -> void:
	controles_actuales = controles_por_defecto.duplicate(true)
	var config := ConfigFile.new()
	var error := config.load(ruta_archivo)
	if error == OK:
		for accion in controles_actuales:
			if config.has_section_key("Asignaciones", accion):
				var valor: Variant = config.get_value("Asignaciones", accion)
				if _asignaciones_validas(valor):
					controles_actuales[accion] = valor
				else:
					push_warning("Asignaciones inválidas para %s; se usan las predeterminadas." % accion)
			elif config.has_section_key("Input", accion):
				_migrar_asignacion_antigua(accion, config.get_value("Input", accion))
	elif error != ERR_FILE_NOT_FOUND:
		push_error("No se pudieron cargar los controles (%s)." % error_string(error))
	_aplicar_controles_al_motor()


func _migrar_asignacion_antigua(accion: String, valores: Variant) -> void:
	if not valores is Array or valores.size() != 3:
		push_warning("Controles antiguos inválidos para %s; se usan los predeterminados." % accion)
		return
	for i in 3:
		var codigo: Variant = valores[i]
		if codigo == null:
			controles_actuales[accion]["mando" if i == 2 else "teclado"][0 if i == 2 else i] = null
			continue
		if not codigo is int:
			push_warning("Control antiguo inválido para %s; se conserva el predeterminado." % accion)
			continue
		var tipo := "boton" if i == 2 else ("raton" if codigo in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE] else "tecla")
		var entrada := {"tipo": tipo, "codigo": codigo}
		var grupo := "mando" if i == 2 else "teclado"
		if _entrada_valida(entrada, grupo):
			controles_actuales[accion][grupo][0 if i == 2 else i] = entrada
		else:
			push_warning("Control antiguo fuera de rango para %s; se conserva el predeterminado." % accion)


func guardar_controles() -> Error:
	var config := ConfigFile.new()
	var error := config.load(ruta_archivo)
	if error != OK and error != ERR_FILE_NOT_FOUND:
		push_error("No se pudieron leer los controles para guardarlos (%s)." % error_string(error))
		return error
	for accion in controles_actuales:
		config.set_value("Asignaciones", accion, controles_actuales[accion])
	error = config.save(ruta_archivo)
	if error != OK:
		push_error("No se pudieron guardar los controles (%s)." % error_string(error))
	return error


func _crear_evento(entrada: Dictionary) -> InputEvent:
	match entrada.tipo:
		"tecla":
			var evento := InputEventKey.new()
			evento.keycode = entrada.codigo
			return evento
		"raton":
			var evento := InputEventMouseButton.new()
			evento.button_index = entrada.codigo
			return evento
		"boton":
			var evento := InputEventJoypadButton.new()
			evento.button_index = entrada.codigo
			evento.device = -1
			return evento
		"eje":
			var evento := InputEventJoypadMotion.new()
			evento.axis = entrada.codigo
			evento.axis_value = entrada.valor
			evento.device = -1
			return evento
	return null


func _aplicar_controles_al_motor() -> void:
	for accion in controles_actuales:
		if not InputMap.has_action(accion):
			InputMap.add_action(accion)
		InputMap.action_erase_events(accion)
		for grupo in ["teclado", "mando"]:
			for entrada in controles_actuales[accion][grupo]:
				if entrada != null:
					InputMap.action_add_event(accion, _crear_evento(entrada))


func entrada_desde_evento(evento: InputEvent, grupo: String) -> Variant:
	if grupo == "teclado":
		if evento is InputEventKey and evento.pressed and not evento.echo:
			var codigo: int = evento.keycode if evento.keycode != 0 else evento.physical_keycode
			if codigo != 0:
				return {"tipo": "tecla", "codigo": codigo}
		if evento is InputEventMouseButton and evento.pressed and evento.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2]:
			return {"tipo": "raton", "codigo": evento.button_index}
	elif grupo == "mando":
		if evento is InputEventJoypadButton and evento.pressed:
			return {"tipo": "boton", "codigo": evento.button_index}
		if evento is InputEventJoypadMotion and absf(evento.axis_value) >= 0.75:
			return {"tipo": "eje", "codigo": evento.axis, "valor": 1.0 if evento.axis_value > 0.0 else -1.0}
	return null


func asignar(accion: String, grupo: String, indice: int, entrada: Dictionary) -> bool:
	ultimo_error = ""
	ultimo_intercambio = ""
	if not controles_actuales.has(accion) or grupo not in ["teclado", "mando"] or indice < 0 or indice >= 2 or not _entrada_valida(entrada, grupo):
		ultimo_error = "La asignación no es válida."
		push_error(ultimo_error)
		return false
	var anterior := controles_actuales.duplicate(true)
	var reemplazada: Variant = controles_actuales[accion][grupo][indice]
	for otra in controles_actuales:
		for i in 2:
			if (otra != accion or i != indice) and controles_actuales[otra][grupo][i] == entrada:
				controles_actuales[otra][grupo][i] = reemplazada
				ultimo_intercambio = NOMBRES[otra]
				break
		if not ultimo_intercambio.is_empty():
			break
	controles_actuales[accion][grupo][indice] = entrada.duplicate(true)
	if guardar_controles() != OK:
		controles_actuales = anterior
		ultimo_error = "No se pudieron guardar los controles; no se aplicó el cambio."
		return false
	_aplicar_controles_al_motor()
	return true


func restaurar_controles() -> bool:
	var anterior := controles_actuales
	controles_actuales = controles_por_defecto.duplicate(true)
	if guardar_controles() != OK:
		controles_actuales = anterior
		ultimo_error = "No se pudieron guardar los controles predeterminados."
		return false
	_aplicar_controles_al_motor()
	return true


func texto_asignacion(accion: String, grupo: String, indice: int) -> String:
	var entrada: Variant = controles_actuales[accion][grupo][indice]
	if entrada == null:
		return "Sin asignar"
	match entrada.tipo:
		"tecla":
			return OS.get_keycode_string(entrada.codigo)
		"raton":
			var nombres := {MOUSE_BUTTON_LEFT: "Clic izquierdo", MOUSE_BUTTON_RIGHT: "Clic derecho", MOUSE_BUTTON_MIDDLE: "Clic central", MOUSE_BUTTON_XBUTTON1: "Ratón lateral 1", MOUSE_BUTTON_XBUTTON2: "Ratón lateral 2"}
			return nombres.get(entrada.codigo, "Ratón %d" % entrada.codigo)
		"boton":
			var frontales := ["A", "B", "X", "Y"]
			if tipo_mando == "playstation":
				frontales = ["Cruz", "Círculo", "Cuadrado", "Triángulo"]
			elif tipo_mando == "nintendo":
				frontales = ["B", "A", "Y", "X"]
			if entrada.codigo >= JOY_BUTTON_A and entrada.codigo <= JOY_BUTTON_Y:
				return frontales[entrada.codigo]
			var nombres := {
				JOY_BUTTON_BACK: "Select / Back",
				JOY_BUTTON_GUIDE: "Guía",
				JOY_BUTTON_START: "Start",
				JOY_BUTTON_LEFT_STICK: "Pulsar stick izq.",
				JOY_BUTTON_RIGHT_STICK: "Pulsar stick der.",
				JOY_BUTTON_LEFT_SHOULDER: "Hombro izq.",
				JOY_BUTTON_RIGHT_SHOULDER: "Hombro der.",
				JOY_BUTTON_DPAD_UP: "Cruceta arriba",
				JOY_BUTTON_DPAD_DOWN: "Cruceta abajo",
				JOY_BUTTON_DPAD_LEFT: "Cruceta izquierda",
				JOY_BUTTON_DPAD_RIGHT: "Cruceta derecha",
			}
			return nombres.get(entrada.codigo, "Botón %d" % entrada.codigo)
		"eje":
			var nombres := {
				JOY_AXIS_LEFT_X: "Stick izq. X",
				JOY_AXIS_LEFT_Y: "Stick izq. Y",
				JOY_AXIS_RIGHT_X: "Stick der. X",
				JOY_AXIS_RIGHT_Y: "Stick der. Y",
				JOY_AXIS_TRIGGER_LEFT: "Gatillo izq.",
				JOY_AXIS_TRIGGER_RIGHT: "Gatillo der.",
			}
			return "%s %s" % [nombres.get(entrada.codigo, "Eje %d" % entrada.codigo), "+" if entrada.valor > 0 else "−"]
	return "Sin asignar"


func _revisar_mandos_conectados() -> void:
	var mandos := Input.get_connected_joypads()
	if mandos.is_empty():
		mando_conectado = false
		tipo_mando = "teclado"
	else:
		_on_joy_connection_changed(mandos[0], true)


func _on_joy_connection_changed(device_id: int, connected: bool) -> void:
	if not connected:
		_revisar_mandos_conectados()
		return
	mando_conectado = true
	var nombre := Input.get_joy_name(device_id).to_lower()
	if "ps" in nombre or "playstation" in nombre or "dualshock" in nombre or "dualsense" in nombre:
		tipo_mando = "playstation"
	elif "nintendo" in nombre or "switch" in nombre or "pro controller" in nombre:
		tipo_mando = "nintendo"
	else:
		tipo_mando = "xbox"
