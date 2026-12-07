extends Node

const RUTA_ARCHIVO := "user://ajustes.cfg"
const CALIDADES := ["Bajo", "Medio", "Alto"]
const MODOS := ["Ventana", "Maximizada", "Pantalla completa"]

var ruta_archivo := RUTA_ARCHIVO
var valores := {
	"master": 1.0,
	"musica": 1.0,
	"efectos": 1.0,
	"modo": 1,
	"resolucion": Vector2i(1920, 1080),
	"vsync": true,
	"calidad": 2,
}
var ultimo_error := ""
var ultimo_aviso := ""


func _ready() -> void:
	cargar()
	if valores.modo == 0:
		var resolucion_segura := _resolucion_limitada(valores.resolucion, limite_ventana())
		if resolucion_segura != valores.resolucion:
			valores.resolucion = resolucion_segura
			push_warning("La resolución guardada se ajustó al espacio disponible del monitor.")
			guardar()
	aplicar()


func _valor_valido(clave: String, valor: Variant) -> bool:
	match clave:
		"master", "musica", "efectos":
			return (valor is float or valor is int) and valor >= 0.0 and valor <= 1.0
		"modo":
			return valor is int and valor >= 0 and valor < MODOS.size()
		"resolucion":
			return valor is Vector2i and valor.x >= 640 and valor.y >= 360 and valor.x <= 7680 and valor.y <= 4320
		"vsync":
			return valor is bool
		"calidad":
			return valor is int and valor >= 0 and valor < CALIDADES.size()
	return false


func cargar() -> void:
	var config := ConfigFile.new()
	var error := config.load(ruta_archivo)
	if error == ERR_FILE_NOT_FOUND:
		return
	if error != OK:
		push_error("No se pudieron cargar los ajustes (%s)." % error_string(error))
		return
	for clave in valores:
		if config.has_section_key("Ajustes", clave):
			var valor: Variant = config.get_value("Ajustes", clave)
			if _valor_valido(clave, valor):
				valores[clave] = valor
			else:
				push_warning("El ajuste %s no es válido; se conserva el predeterminado." % clave)


func guardar() -> Error:
	var config := ConfigFile.new()
	var error := config.load(ruta_archivo)
	if error != OK and error != ERR_FILE_NOT_FOUND:
		push_error("No se pudieron leer los ajustes para guardarlos (%s)." % error_string(error))
		return error
	for clave in valores:
		config.set_value("Ajustes", clave, valores[clave])
	error = config.save(ruta_archivo)
	if error != OK:
		push_error("No se pudieron guardar los ajustes (%s)." % error_string(error))
	return error


func cambiar(clave: String, valor: Variant) -> bool:
	ultimo_error = ""
	ultimo_aviso = ""
	if not _valor_valido(clave, valor):
		ultimo_error = "El ajuste seleccionado no es válido."
		push_error(ultimo_error)
		return false
	var anteriores := valores.duplicate(true)
	valores[clave] = valor
	if clave in ["modo", "resolucion"] and valores.modo == 0:
		var solicitada: Vector2i = valores.resolucion
		valores.resolucion = _resolucion_limitada(solicitada, limite_ventana())
		if valores.resolucion != solicitada:
			ultimo_aviso = "La resolución de ventana se ajustó al espacio disponible del monitor."
	if guardar() != OK:
		valores = anteriores
		ultimo_error = "No se pudo guardar el ajuste."
		return false
	aplicar(clave)
	return true


func limite_ventana() -> Vector2i:
	if DisplayServer.get_name() == "headless":
		return Vector2i(7680, 4320)
	var pantalla := DisplayServer.window_get_current_screen()
	var disponible := DisplayServer.screen_get_usable_rect(pantalla).size
	return Vector2i(maxi(640, disponible.x - 32), maxi(360, disponible.y - 80))


func _resolucion_limitada(solicitada: Vector2i, limite: Vector2i) -> Vector2i:
	var escala := minf(1.0, minf(float(limite.x) / solicitada.x, float(limite.y) / solicitada.y))
	return Vector2i(maxi(640, floori(solicitada.x * escala)), maxi(360, floori(solicitada.y * escala)))


func aplicar(clave := "") -> void:
	for par in [["Master", "master"], ["Musica", "musica"], ["Efectos", "efectos"]]:
		if not clave.is_empty() and clave != par[1]:
			continue
		var indice := AudioServer.get_bus_index(par[0])
		if indice < 0:
			push_error("No existe el canal de audio %s." % par[0])
			continue
		var volumen: float = valores[par[1]]
		AudioServer.set_bus_volume_db(indice, linear_to_db(maxf(volumen, 0.0001)))
		AudioServer.set_bus_mute(indice, volumen <= 0.0)

	if clave.is_empty() or clave == "calidad":
		var viewport := get_viewport()
		match valores.calidad:
			0:
				viewport.scaling_3d_scale = 0.75
				viewport.msaa_3d = Viewport.MSAA_DISABLED
			1:
				viewport.scaling_3d_scale = 1.0
				viewport.msaa_3d = Viewport.MSAA_DISABLED
			2:
				viewport.scaling_3d_scale = 1.0
				viewport.msaa_3d = Viewport.MSAA_2X

	if DisplayServer.get_name() == "headless":
		return
	if clave.is_empty() or clave == "vsync":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if valores.vsync else DisplayServer.VSYNC_DISABLED)
	if clave.is_empty() or clave in ["modo", "resolucion"]:
		var ventana := get_window()
		match valores.modo:
			0:
				ventana.mode = Window.MODE_WINDOWED
				ventana.size = valores.resolucion
			1:
				ventana.mode = Window.MODE_MAXIMIZED
			2:
				ventana.mode = Window.MODE_FULLSCREEN
