extends Control

@onready var background: TextureRect = $Background

var selected_index := 0

var menu_images := [
	preload("res://assets/menu/MainMenu_Play.png"),
	preload("res://assets/menu/MainMenu_GameMode.png"),
	preload("res://assets/menu/MainMenu_options.png"),
	preload("res://assets/menu/MainMenu_HowToPlay.png"),
	preload("res://assets/menu/MainMenu_Quit.png")
]

func _ready() -> void:
	_update_menu()

func _unhandled_input(event: InputEvent) -> void:

	if event.is_action_pressed("ui_down"):
		selected_index += 1

	if event.is_action_pressed("ui_up"):
		selected_index -= 1

	selected_index = wrapi(
		selected_index,
		0,
		menu_images.size()
	)

	_update_menu()

	if event.is_action_pressed("ui_accept"):
		_activate_selection()

	# WASD support
	if event is InputEventKey and event.pressed and not event.echo:

		if event.keycode == KEY_W:
			selected_index -= 1
			selected_index = wrapi(selected_index, 0, menu_images.size())
			_update_menu()

		if event.keycode == KEY_S:
			selected_index += 1
			selected_index = wrapi(selected_index, 0, menu_images.size())
			_update_menu()

func _update_menu() -> void:
	background.texture = menu_images[selected_index]

func _activate_selection() -> void:

	match selected_index:

		0: # PLAY
			get_tree().change_scene_to_file(
				("res://scenes/menus/play_type_menu.tscn")
			)

		1: # GAME MODE
			print("GAME MODE")

		2: # OPTIONS
			print("OPTIONS")

		3: # HOW TO PLAY
			print("HOW TO PLAY")

		4: # QUIT
			get_tree().quit()
