extends Control

const MenuMando = preload("res://tests/menu_mando.gd")
const ARENAS := {
	"Sapito": "res://tests/arena_sapito.tscn",
	"Magosapo": "res://tests/arena_magosapo.tscn",
	"Catcher": "res://tests/arena_catcher.tscn",
	"Bateador": "res://tests/arena_bateador.tscn",
	"Libelula": "res://tests/arena_libelula.tscn",
}

@onready var botones: VBoxContainer = $Centro/Panel/Margen/Contenido/Botones


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for nombre in ARENAS:
		var boton := botones.get_node(nombre) as Button
		boton.pressed.connect(_abrir_arena.bind(ARENAS[nombre]))
	botones.get_node("Sapito").grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	MenuMando.activar_enfocado(event, get_viewport())


func _abrir_arena(ruta: String) -> void:
	var error := get_tree().change_scene_to_file(ruta)
	if error != OK:
		push_error("No se pudo abrir la arena %s (error %d)." % [ruta, error])
