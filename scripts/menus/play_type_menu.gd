extends Control

@onready var background: TextureRect = $Background

var selected_index := 0

var menu_images := [
	preload("res://assets/menu/GameSelect_local.png"),
	preload("res://assets/menu/GameSelect_online.png")
]


func _ready() -> void:
	_update_menu()
	
	#Mouse function
	$Background/Local.mouse_entered.connect(func():
		selected_index = 0
		_update_menu()
	)
	$Background/Online.mouse_entered.connect(func():
		selected_index = 1
		_update_menu()
	)
	
	$Background/Local.pressed.connect(func():
		_activate_selection()
	)
	
	$Background/Online.pressed.connect(func():
		_activate_selection()
	)
	


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_right") or event.is_action_pressed("ui_down"):
		selected_index += 1

	if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_up"):
		selected_index -= 1

	selected_index = wrapi(selected_index, 0, menu_images.size())
	_update_menu()

	if event.is_action_pressed("ui_accept"):
		_activate_selection()


func _update_menu() -> void:
	background.texture = menu_images[selected_index]


func _activate_selection() -> void:
	match selected_index:
		0:
			get_tree().change_scene_to_file("res://scenes/menus/player_setup_menu.tscn")

		1:
			print("Online Play not implemented yet")
