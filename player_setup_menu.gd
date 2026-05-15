extends Control

const MAX_PLAYERS := 4

var _slots: Array = []
var _pads: Array = []
var _joined: Array = [false, false, false, false]
var _selected_character: Array = [0, 0, 0, 0]
var _player_names: Array = ["Player 1", "Player 2", "Player 3", "Player 4"]

var _device_to_slot := {}
var _slot_to_device := [-999, -999, -999, -999]

var _characters := [
	"Orb",
	"Knight",
	"Fox Guy",
	"???"
]

@onready var root_vbox: VBoxContainer = $MarginContainer/RootVBox
@onready var character_row: HBoxContainer = $MarginContainer/RootVBox/CharacterRow
@onready var message_label: Label = $MarginContainer/RootVBox/MessagePanel/MessageLabel


func _ready() -> void:
	_setup_screen()
	_build_slots()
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
		slot.custom_minimum_size = Vector2(320, 760)
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.add_theme_constant_override("separation", 12)

		var panel := PanelContainer.new()
		panel.name = "CharacterPanel"
		panel.custom_minimum_size = Vector2(320, 640)

		var panel_label := Label.new()
		panel_label.name = "CharacterLabel"
		panel_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		panel_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		panel_label.text = "Not Joined"

		panel.add_child(panel_label)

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
	if event is InputEventJoypadButton and event.pressed:
		print("ACCEPT PRESSED")
		print("Event device: ", event.device)
		print("Event class: ", event.get_class())

		var device_id := event.device

		if not _device_to_slot.has(device_id):
			print("Device not assigned yet. Assigning device: ", device_id)
			_assign_device_to_open_slot(device_id)
			return

		print("Device already assigned to slot: ", _device_to_slot[device_id])


func _change_character(slot_index: int, direction: int) -> void:
	if not _joined[slot_index]:
		return

	_selected_character[slot_index] += direction

	if _selected_character[slot_index] < 0:
		_selected_character[slot_index] = _characters.size() - 1

	if _selected_character[slot_index] >= _characters.size():
		_selected_character[slot_index] = 0

	_refresh_slot(slot_index)


func _refresh_all_slots() -> void:
	for i in range(MAX_PLAYERS):
		_refresh_slot(i)


func _refresh_slot(i: int) -> void:
	var slot = _slots[i]

	var character_label: Label = slot.get_node("CharacterPanel/CharacterLabel")
	var name_label: Label = slot.get_node("NamePanel/NameLabel")

	if not _joined[i]:
		character_label.text = "Not Joined\n\nPress A"
		name_label.text = "-------"
		slot.modulate = Color(0.45, 0.45, 0.45, 1.0)
		return

	var character_name = _characters[_selected_character[i]]

	character_label.text = "<  %s  >" % character_name
	name_label.text = _player_names[i]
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
