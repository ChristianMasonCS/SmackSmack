extends Control

const MAX_PLAYERS := 4

var _slots: Array = []
var _pads: Array = []
var _joined: Array = [false, false, false, false]
var _selected_character: Array = [0, 0, 0, 0]
var _player_names: Array = ["Player 1", "Player 2", "Player 3", "Player 4"]

var _choosing_name: Array = [false, false, false, false]
var _name_choice_cursor: Array = [0, 0, 0, 0]

var _locked_in: Array = [false, false, false, false]
var _naming: Array = [false, false, false, false]
var _keyboard_cursor: Array = [0, 0, 0, 0]
var _typed_names: Array = ["", "", "", ""]

var _keyboard_letters := [
	"A", "B", "C", "D", "E", "F", "G",
	"H", "I", "J", "K", "L", "M", "N",
	"O", "P", "Q", "R", "S", "T", "U",
	"V", "W", "X", "Y", "Z", "DEL", "DONE"
]

var _device_to_slot := {}
var _slot_to_device := [-999, -999, -999, -999]

var _last_joy_move_time := {}
const JOY_MOVE_COOLDOWN := 0.25

const CARD_ASPECT_RATIO := 2.0

const KEYBOARD_COLUMNS := 7

var _characters := [
	{
		"name": "The Smiler",
		"card": preload("res://assets/UI/The smiler CARD.png")
	},
	{
		"name": "The Fox",
		"card": preload("res://assets/UI/The Fox CARD.png")
	},
	{
		"name": "The Bat",
		"card": preload("res://assets/UI/The Bat CARD.png")
	},
	{
		"name": "Hammy",
		"card": preload("res://assets/UI/The Hammer CARD.png")
	}
]

@onready var root_vbox: VBoxContainer = $MarginContainer/RootVBox
@onready var character_row: HBoxContainer = $MarginContainer/RootVBox/CharacterRow
@onready var message_label: Label = $MarginContainer/RootVBox/MessagePanel/MessageLabel


func _ready() -> void:
	NameSaveManager.load_names()
	print("Saved names: ", NameSaveManager.names)
	_setup_screen()
	_build_slots()
	await get_tree().process_frame
	_update_card_sizes()
	_detect_controllers()
	_refresh_all_slots()
	_set_message("Press A to join")
	print("SETUP MENU READY")
	print("Connected joypads: ", Input.get_connected_joypads())


func _setup_screen() -> void:
	anchor_left = 0
	anchor_top = 0
	anchor_right = 1
	anchor_bottom = 1

	$MarginContainer.anchor_left = 0
	$MarginContainer.anchor_top = 0
	$MarginContainer.anchor_right = 1
	$MarginContainer.anchor_bottom = 1
	$MarginContainer.offset_left = 56
	$MarginContainer.offset_top = 80
	$MarginContainer.offset_right = -56
	$MarginContainer.offset_bottom = -32

	root_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	root_vbox.add_theme_constant_override("separation", 32)

	character_row.alignment = BoxContainer.ALIGNMENT_CENTER
	character_row.add_theme_constant_override("separation", 20)


func _build_slots() -> void:
	_slots.clear()

	for i in range(MAX_PLAYERS):
		var slot := VBoxContainer.new()
		slot.name = "PlayerSlot%d" % i
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
		slot.add_theme_constant_override("separation", 12)

		var panel := PanelContainer.new()
		panel.name = "CharacterPanel"
		panel.custom_minimum_size = Vector2(180, 320)

		var card_texture := TextureRect.new()
		card_texture.name = "CharacterCard"
		card_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		card_texture.stretch_mode = TextureRect.STRETCH_SCALE
		card_texture.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card_texture.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card_texture.custom_minimum_size = Vector2(180, 320)

		panel.add_child(card_texture)
		
		var keyboard_label := Label.new()
		keyboard_label.name = "KeyboardLabel"
		keyboard_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		keyboard_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		keyboard_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		keyboard_label.visible = false
		keyboard_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		keyboard_label.size_flags_vertical = Control.SIZE_EXPAND_FILL

		panel.add_child(keyboard_label)

		var name_panel := PanelContainer.new()
		name_panel.name = "NamePanel"
		name_panel.custom_minimum_size = Vector2(320, 60)

		var name_label := Label.new()
		name_label.name = "NameLabel"
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_label.text = "-------"

		name_panel.add_child(name_label)

		slot.add_child(panel)
		slot.add_child(name_panel)

		character_row.add_child(slot)
		_slots.append(slot)


func _detect_controllers() -> void:
	_device_to_slot.clear()
	_slot_to_device = [-999, -999, -999, -999]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		_handle_keyboard_input(event)
		return

	if event is InputEventJoypadButton and event.pressed:
		_handle_controller_button(event)
		return
		
	if event is InputEventJoypadMotion:
		_handle_controller_motion(event)
		return
		
func _handle_controller_motion(event: InputEventJoypadMotion) -> void:
	if event.axis != JOY_AXIS_LEFT_X and event.axis != JOY_AXIS_LEFT_Y:
		return

	if abs(event.axis_value) < 0.75:
		return

	if not _device_to_slot.has(event.device):
		return

	var now := Time.get_ticks_msec() / 1000.0

	if _last_joy_move_time.has(event.device):
		if now - _last_joy_move_time[event.device] < JOY_MOVE_COOLDOWN:
			return

	_last_joy_move_time[event.device] = now

	var slot_index = _device_to_slot[event.device]

	if event.axis == JOY_AXIS_LEFT_X:
		if event.axis_value < 0:
			if _naming[slot_index]:
				_move_keyboard_cursor(slot_index, -1)
			else:
				_change_character(slot_index, -1)
		else:
			if _naming[slot_index]:
				_move_keyboard_cursor(slot_index, 1)
			else:
				_change_character(slot_index, 1)

	if event.axis == JOY_AXIS_LEFT_Y:

		if _choosing_name[slot_index]:
			if event.axis_value < 0:
				_move_name_choice_cursor(slot_index, -1)
			else:
				_move_name_choice_cursor(slot_index, 1)
			return

		if not _naming[slot_index]:
			return

		if event.axis_value < 0:
			_move_keyboard_cursor(slot_index, -KEYBOARD_COLUMNS)
		else:
			_move_keyboard_cursor(slot_index, KEYBOARD_COLUMNS)

func _handle_keyboard_input(event: InputEventKey) -> void:
	var keyboard_device_id := -1

	if event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
		if not _device_to_slot.has(keyboard_device_id):
			_assign_device_to_open_slot(keyboard_device_id)
			_set_message("Keyboard joined as Player 1")
			return

		var slot_index = _device_to_slot[keyboard_device_id]
		_confirm_slot(slot_index)
		return

	if not _device_to_slot.has(keyboard_device_id):
		return

	var slot_index = _device_to_slot[keyboard_device_id]

	if event.keycode == KEY_LEFT or event.keycode == KEY_A:
		if _naming[slot_index]:
			_move_keyboard_cursor(slot_index, -1)
		else:
			_change_character(slot_index, -1)
		return

	if event.keycode == KEY_RIGHT or event.keycode == KEY_D:
		if _naming[slot_index]:
			_move_keyboard_cursor(slot_index, 1)
		else:
			_change_character(slot_index, 1)
		return
		
	if event.keycode == KEY_UP or event.keycode == KEY_W:
		if _choosing_name[slot_index]:
			_move_name_choice_cursor(slot_index, -1)
			return

		if _naming[slot_index]:
			_move_keyboard_cursor(slot_index, -KEYBOARD_COLUMNS)
			return

	if event.keycode == KEY_DOWN or event.keycode == KEY_S:
		if _choosing_name[slot_index]:
			_move_name_choice_cursor(slot_index, 1)
			return

		if _naming[slot_index]:
			_move_keyboard_cursor(slot_index, KEYBOARD_COLUMNS)
			return


func _handle_controller_button(event: InputEventJoypadButton) -> void:
	var device_id := event.device

	if event.button_index == JOY_BUTTON_A:
		if not _device_to_slot.has(device_id):
			_assign_device_to_open_slot(device_id)
			return

		var slot_index = _device_to_slot[device_id]
		_confirm_slot(slot_index)
		return

	if not _device_to_slot.has(device_id):
		return

	var slot_index = _device_to_slot[device_id]

	if event.button_index == JOY_BUTTON_DPAD_LEFT:
		if _naming[slot_index]:
			_move_keyboard_cursor(slot_index, -1)
		else:
			_change_character(slot_index, -1)
		return

	if event.button_index == JOY_BUTTON_DPAD_RIGHT:
		if _naming[slot_index]:
			_move_keyboard_cursor(slot_index, 1)
		else:
			_change_character(slot_index, 1)
		return
		
	if event.button_index == JOY_BUTTON_DPAD_UP:
		if _choosing_name[slot_index]:
			_move_name_choice_cursor(slot_index, -1)
			return

		if _naming[slot_index]:
			_move_keyboard_cursor(slot_index, -KEYBOARD_COLUMNS)
			return

	if event.button_index == JOY_BUTTON_DPAD_DOWN:
		if _choosing_name[slot_index]:
			_move_name_choice_cursor(slot_index, 1)
			return

		if _naming[slot_index]:
			_move_keyboard_cursor(slot_index, KEYBOARD_COLUMNS)
			return

func _change_character(slot_index: int, direction: int) -> void:
	if not _joined[slot_index]:
		return
		
	if _locked_in[slot_index]:
		return

	_selected_character[slot_index] += direction

	if _selected_character[slot_index] < 0:
		_selected_character[slot_index] = _characters.size() - 1

	if _selected_character[slot_index] >= _characters.size():
		_selected_character[slot_index] = 0

	_refresh_slot(slot_index)
	
func _build_saved_name_text(slot_index: int) -> String:
	var options := ["Create New Name"]

	for n in NameSaveManager.names:
		options.append(n)

	var text := ""

	for i in range(options.size()):
		if i == _name_choice_cursor[slot_index]:
			text += "[ %s ]\n\n" % options[i]
		else:
			text += "  %s\n\n" % options[i]

	return text
	
func _confirm_slot(slot_index: int) -> void:
	if not _joined[slot_index]:
		return
		
	if _choosing_name[slot_index]:

		var options := ["Create New Name"]
		options.append_array(NameSaveManager.names)

		var selected = str(options[_name_choice_cursor[slot_index]])

		if selected == "Create New Name":
			_choosing_name[slot_index] = false
			_naming[slot_index] = true
			_typed_names[slot_index] = ""
			_keyboard_cursor[slot_index] = 0
			_refresh_slot(slot_index)
			return

		_player_names[slot_index] = selected
		_choosing_name[slot_index] = false

		_set_message("Player %d is ready" % [slot_index + 1])
		_refresh_slot(slot_index)
		_check_all_players_ready()
		return

	if not _locked_in[slot_index]:
		_locked_in[slot_index] = true

		_choosing_name[slot_index] = true
		_name_choice_cursor[slot_index] = 0

		_set_message("Player %d: choose a saved name or create a new one" % [slot_index + 1])
		_refresh_slot(slot_index)
		return

	if _naming[slot_index]:
		_select_keyboard_key(slot_index)
		
func _select_keyboard_key(slot_index: int) -> void:
	var key = _keyboard_letters[_keyboard_cursor[slot_index]]

	if key == "DEL":
		if _typed_names[slot_index].length() > 0:
			_typed_names[slot_index] = _typed_names[slot_index].substr(0, _typed_names[slot_index].length() - 1)

	elif key == "DONE":
		if _typed_names[slot_index].length() > 0:
			_player_names[slot_index] = _typed_names[slot_index]
			NameSaveManager.add_name(_typed_names[slot_index])

			_naming[slot_index] = false
			_set_message("Player %d is ready" % [slot_index + 1])
			_check_all_players_ready()

	else:
		if _typed_names[slot_index].length() < 10:
			_typed_names[slot_index] += key

	_refresh_slot(slot_index)
	
func _move_keyboard_cursor(slot_index: int, direction: int) -> void:
	if not _naming[slot_index]:
		return

	_keyboard_cursor[slot_index] += direction

	if _keyboard_cursor[slot_index] < 0:
		_keyboard_cursor[slot_index] += _keyboard_letters.size()

	if _keyboard_cursor[slot_index] >= _keyboard_letters.size():
		_keyboard_cursor[slot_index] -= _keyboard_letters.size()

	_refresh_slot(slot_index)
	
func _move_name_choice_cursor(slot_index: int, direction: int) -> void:
	if not _choosing_name[slot_index]:
		return

	var option_count := NameSaveManager.names.size() + 1

	_name_choice_cursor[slot_index] += direction

	if _name_choice_cursor[slot_index] < 0:
		_name_choice_cursor[slot_index] = option_count - 1

	if _name_choice_cursor[slot_index] >= option_count:
		_name_choice_cursor[slot_index] = 0

	_refresh_slot(slot_index)


func _refresh_all_slots() -> void:
	for i in range(MAX_PLAYERS):
		_refresh_slot(i)


func _refresh_slot(i: int) -> void:
	var slot = _slots[i]

	var card_texture: TextureRect = slot.get_node("CharacterPanel/CharacterCard")
	var keyboard_label: Label = slot.get_node("CharacterPanel/KeyboardLabel")
	var name_label: Label = slot.get_node("NamePanel/NameLabel")

	if not _joined[i]:
		card_texture.texture = null
		name_label.text = "-------"
		slot.modulate = Color(0.45, 0.45, 0.45, 1.0)
		return

	var character = _characters[_selected_character[i]]
	
	if _choosing_name[i]:
		card_texture.visible = false
		keyboard_label.visible = true
		keyboard_label.text = _build_saved_name_text(i)
		name_label.text = "Choose Name"
		slot.modulate = Color(1, 1, 1, 1)
		return
		
	if _naming[i]:
		card_texture.visible = false
		keyboard_label.visible = true
		keyboard_label.text = _build_keyboard_text(i)
		name_label.text = "Name: %s" % _typed_names[i]
		slot.modulate = Color(1, 1, 1, 1)
		return

	card_texture.visible = true
	keyboard_label.visible = false

	card_texture.texture = character["card"]
	if _naming[i]:
		var current_key = _keyboard_letters[_keyboard_cursor[i]]
		name_label.text = "%s\n< %s >" % [_typed_names[i], current_key]
	elif _locked_in[i]:
		name_label.text = "%s - READY" % _player_names[i]
	else:
		name_label.text = "%s - %s" % [_player_names[i], character["name"]]
	slot.modulate = Color(1, 1, 1, 1)


func _set_message(text: String) -> void:
	message_label.text = text
	
func _assign_device_to_open_slot(device_id: int) -> void:
	print("Trying to assign device: ", device_id)
	print("Current slot map before: ", _slot_to_device)

	for i in range(MAX_PLAYERS):
		if _slot_to_device[i] == -999:
			print("Assigning device ", device_id, " to player slot ", i)

			_slot_to_device[i] = device_id
			_device_to_slot[device_id] = i
			_joined[i] = true

			print("Joined array now: ", _joined)
			print("Slot map after: ", _slot_to_device)

			_set_message("Player %d joined" % [i + 1])
			_refresh_slot(i)
			return

	print("No open player slots")
	_set_message("No open player slots")
	
func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_update_card_sizes()


func _update_card_sizes() -> void:
	if _slots.is_empty():
		return

	var available_width := character_row.size.x
	var gap_total := character_row.get_theme_constant("separation") * float(MAX_PLAYERS - 1)
	var card_width := (available_width - gap_total) / float(MAX_PLAYERS)

	var max_card_height := root_vbox.size.y * 0.78
	var card_height := card_width * CARD_ASPECT_RATIO

	if card_height > max_card_height:
		card_height = max_card_height
		card_width = card_height / CARD_ASPECT_RATIO

	for slot in _slots:
		var panel: PanelContainer = slot.get_node("CharacterPanel")
		var card_texture: TextureRect = slot.get_node("CharacterPanel/CharacterCard")

		panel.custom_minimum_size = Vector2(card_width, card_height)
		card_texture.custom_minimum_size = Vector2(card_width, card_height)
		
func _build_keyboard_text(slot_index: int) -> String:
	var text := ""

	for i in range(_keyboard_letters.size()):
		var letter = _keyboard_letters[i]

		if i == _keyboard_cursor[slot_index]:
			text += "[ %s ] " % letter
		else:
			text += "  %s   " % letter

		if (i + 1) % KEYBOARD_COLUMNS == 0:
			text += "\n\n"

	return text

func _check_all_players_ready() -> void:
	var joined_count := 0
	var ready_count := 0

	for i in range(MAX_PLAYERS):
		if _joined[i]:
			joined_count += 1

			if _locked_in[i] and not _naming[i] and not _choosing_name[i]:
				ready_count += 1

	if joined_count > 0 and joined_count == ready_count:
		_start_game()
		
func _start_game() -> void:
	print("ALL PLAYERS READY")
	_set_message("Starting game...")

	GameData.selected_players.clear()

	for i in range(MAX_PLAYERS):
		if _joined[i]:
			var character = _characters[_selected_character[i]]

			GameData.selected_players.append({
				"player_index": i,
				"device_id": _slot_to_device[i],
				"name": _player_names[i],
				"character_name": character["name"]
			})

	print("Selected players: ", GameData.selected_players)

	get_tree().change_scene_to_file("res://scenes/main.tscn")
