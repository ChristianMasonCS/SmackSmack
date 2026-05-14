extends Control

const MAX_PLAYERS = 4

const COLOR_CHOICES = [
	{"label": "Red",    "color": Color(1.0, 0.3, 0.3)},
	{"label": "Blue",   "color": Color(0.3, 0.5, 1.0)},
	{"label": "Green",  "color": Color(0.3, 1.0, 0.4)},
	{"label": "Yellow", "color": Color(1.0, 0.9, 0.3)},
]

var _rows = []
var _pads = []
var _active_rows_count = 0

# focus: 0.._active_rows_count (last index = start button)
var _focus_row = 0
# inside a row: 0 = name, 1 = color
var _focus_column = 0

@onready var _start_button = $MarginContainer/RootVBox/StartButton


func _ready() -> void:
	# make sure root and margin are full screen
	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 1.0
	anchor_bottom = 1.0
	offset_left = 0.0
	offset_top = 0.0
	offset_right = 0.0
	offset_bottom = 0.0

	var mc = $MarginContainer
	if mc:
		mc.anchor_left = 0.0
		mc.anchor_top = 0.0
		mc.anchor_right = 1.0
		mc.anchor_bottom = 1.0
		mc.offset_left = 0.0
		mc.offset_top = 0.0
		mc.offset_right = 0.0
		mc.offset_bottom = 0.0

	_rows.clear()
	for i in range(MAX_PLAYERS):
		var path = "MarginContainer/RootVBox/PlayerRow%d" % i
		var row = get_node_or_null(path)
		if row:
			# give each row some vertical height
			row.custom_minimum_size = Vector2(0, 64)
		_rows.append(row)

	_pads = Input.get_connected_joypads()
	print("SetupMenu pads: ", _pads)

	var count = _pads.size()
	if count == 0:
		_pads = [0]
		count = 1

	if count > MAX_PLAYERS:
		count = MAX_PLAYERS

	_active_rows_count = count

	# configure visible rows
	for i in range(count):
		var row = _rows[i]
		if row == null:
			continue

		row.visible = true

		var label = row.get_node_or_null("Label")
		var name_edit = row.get_node_or_null("NameEdit")
		var color_opt = row.get_node_or_null("ColorOption")
		var dev_id = _pads[i]

		if label:
			label.text = "Player %d (Pad %d)" % [i + 1, dev_id]

		if name_edit:
			name_edit.text = "P%d" % [i + 1]
			name_edit.focus_mode = Control.FOCUS_ALL
			# make the name field wide
			name_edit.custom_minimum_size = Vector2(280, 0)

		if color_opt:
			color_opt.clear()
			var j = 0
			while j < COLOR_CHOICES.size():
				color_opt.add_item(COLOR_CHOICES[j]["label"])
				j += 1
			color_opt.focus_mode = Control.FOCUS_ALL
			color_opt.custom_minimum_size = Vector2(140, 0)

	# hide unused rows
	for i in range(count, _rows.size()):
		var row = _rows[i]
		if row:
			row.visible = false

	if _start_button:
		_start_button.focus_mode = Control.FOCUS_ALL
		# keep it from stretching
		_start_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_start_button.custom_minimum_size = Vector2(240, 48)
		_start_button.pressed.connect(_on_start_pressed)

	# initial focus: first row, name
	_focus_row = 0
	_focus_column = 0
	_update_focus()
	set_process_unhandled_input(true)


func _on_start_pressed() -> void:
	var count = _active_rows_count
	if count <= 0:
		return

	GameConfig.player_setups.clear()

	for i in range(count):
		var row = _rows[i]
		if row == null:
			continue

		var name_edit = row.get_node_or_null("NameEdit")
		var color_opt = row.get_node_or_null("ColorOption")

		var dev_id = _pads[i]

		var player_name = "P%d" % [i + 1]
		if name_edit:
			player_name = name_edit.text

		var color_index = 0
		if color_opt:
			color_index = color_opt.selected
		if color_index < 0 or color_index >= COLOR_CHOICES.size():
			color_index = 0

		var color = COLOR_CHOICES[color_index]["color"]

		GameConfig.player_setups.append({
			"device_id": dev_id,
			"player_name": player_name,
			"color": color
		})

	get_tree().change_scene_to_packed(preload("res://scenes/Main.tscn"))


func _unhandled_input(event: InputEvent) -> void:
	# D-pad / arrows drive ui_* by default.
	if event.is_action_pressed("ui_down"):
		_focus_row += 1
		if _focus_row > _active_rows_count:
			_focus_row = _active_rows_count
		_focus_column = 0
		_update_focus()

	elif event.is_action_pressed("ui_up"):
		_focus_row -= 1
		if _focus_row < 0:
			_focus_row = 0
		_focus_column = 0
		_update_focus()

	elif event.is_action_pressed("ui_left"):
		if _focus_row < _active_rows_count and _focus_column == 1:
			_focus_column = 0
			_update_focus()
		elif _focus_row < _active_rows_count and _focus_column == 0:
			_change_color(-1)

	elif event.is_action_pressed("ui_right"):
		if _focus_row < _active_rows_count and _focus_column == 0:
			_focus_column = 1
			_update_focus()
		elif _focus_row < _active_rows_count and _focus_column == 1:
			_change_color(1)

	elif event.is_action_pressed("ui_accept"):
		if _focus_row == _active_rows_count:
			_on_start_pressed()
		else:
			var row = _rows[_focus_row]
			if row == null:
				return
			if _focus_column == 0:
				var name_edit = row.get_node_or_null("NameEdit")
				if name_edit:
					name_edit.grab_focus()
			else:
				_change_color(1)


func _change_color(delta_dir: int) -> void:
	if _focus_row >= _active_rows_count:
		return

	var row = _rows[_focus_row]
	if row == null:
		return

	var color_opt = row.get_node_or_null("ColorOption")
	if color_opt == null:
		return

	var idx = color_opt.selected
	if idx < 0:
		idx = 0

	idx += delta_dir
	if idx < 0:
		idx = COLOR_CHOICES.size() - 1
	if idx >= COLOR_CHOICES.size():
		idx = 0

	color_opt.select(idx)


func _update_focus() -> void:
	# highlight rows/buttons and move focus caret
	for i in range(_rows.size()):
		var row = _rows[i]
		if row == null:
			continue
		if i >= _active_rows_count:
			row.visible = false
			continue

		var tint = Color(0.8, 0.8, 0.8, 1.0)
		if i == _focus_row:
			tint = Color(1.0, 1.0, 1.0, 1.0)
		row.modulate = tint

	if _focus_row < _active_rows_count:
		var row = _rows[_focus_row]
		if row:
			var name_edit = row.get_node_or_null("NameEdit")
			var color_opt = row.get_node_or_null("ColorOption")
			if _focus_column == 0 and name_edit:
				name_edit.grab_focus()
			elif _focus_column == 1 and color_opt:
				color_opt.grab_focus()
	else:
		if _start_button:
			_start_button.grab_focus()
