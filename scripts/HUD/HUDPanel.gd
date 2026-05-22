extends Control

# --- frames in order from empty -> full ---
const FRAMES := [
	preload("res://assets/HUD/pressureBar/Pressure bar.png"),
	preload("res://assets/HUD/pressureBar/Pressure1.png"),
	preload("res://assets/HUD/pressureBar/Pressure2.png"),
	preload("res://assets/HUD/pressureBar/Pressure3.png"),
	preload("res://assets/HUD/pressureBar/Pressure4.png"),
	preload("res://assets/HUD/pressureBar/Pressure5.png"),
	preload("res://assets/HUD/pressureBar/Pressure6.png"),
	preload("res://assets/HUD/pressureBar/Pressure7.png"),
	preload("res://assets/HUD/pressureBar/Pressure8.png"),
]

var _gauge: TextureRect = null
var _name: Label = null
var _slot_index := 0
var _level_idx := 0		# 0..FRAMES.size()-1
var _player: Node = null

func _ready() -> void:
	custom_minimum_size.y = 220

	# create / fetch nodes
	_gauge = get_node_or_null("Gauge") as TextureRect
	if _gauge == null:
		_gauge = TextureRect.new()
		_gauge.name = "Gauge"
		add_child(_gauge)

	_name = get_node_or_null("Name") as Label
	if _name == null:
		_name = Label.new()
		_name.name = "Name"
		_name.text = "Player"
		add_child(_name)

	_layout_nodes()
	_apply_frame()

	_on_viewport_resized()
	get_viewport().size_changed.connect(_on_viewport_resized)

# ---------------- LAYOUT (gauge full, name at bottom) ----------------
func _layout_nodes() -> void:
	_gauge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_gauge.offset_left = 0
	_gauge.offset_right = 0
	_gauge.offset_top = 0
	_gauge.offset_bottom = 0
	_gauge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gauge.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_gauge.custom_minimum_size = Vector2.ZERO
	_gauge.stretch_mode = TextureRect.STRETCH_SCALE
	_gauge.clip_contents = false
	move_child(_gauge, 0)

	var name_h := 28
	_name.size_flags_horizontal = Control.SIZE_FILL
	_name.size_flags_vertical = Control.SIZE_FILL
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name.anchor_left = 0.0
	_name.anchor_right = 1.0
	_name.anchor_top = 1.0
	_name.anchor_bottom = 1.0
	_name.offset_left = 12
	_name.offset_right = -12
	_name.offset_top = -name_h
	_name.offset_bottom = 0

# ---------------- PUBLIC API ----------------
func set_player_name(n: String) -> void:
	if _name: _name.text = n

func set_slot(slot_index: int) -> void:
	_slot_index = slot_index
	_on_viewport_resized()

# Set directly by frame index (0..8)
func set_level_idx(idx: int) -> void:
	var clamped := clampi(idx, 0, FRAMES.size() - 1)
	if clamped == _level_idx:
		return
	_level_idx = clamped
	_apply_frame()

# Set via fraction 0.0..1.0 (will map to 0..8)
func set_pressure_fraction(frac: float) -> void:
	var f := clampf(frac, 0.0, 1.0)
	var idx := int(round(f * float(FRAMES.size() - 1)))
	set_level_idx(idx)

# Wire to your player; listens for "pressure_changed"
# You can emit either an int (frame) or a float (0..1)
func attach_player(player: Node) -> void:
	_player = player
	if _player == null:
		return

	# Try to pull an initial value from either key (both are optional).
	var v = _player.get("pressure_level")
	if v == null:
		v = _player.get("pressure_frac")
	_update_from_any(v)

	# Connect to updates if the signal exists.
	if _player.has_signal("pressure_changed"):
		if not _player.pressure_changed.is_connected(_on_pressure_changed):
			_player.pressure_changed.connect(_on_pressure_changed)

# Accepts int (index) or float (fraction)
func _on_pressure_changed(value) -> void:
	_update_from_any(value)

# ---------------- INTERNAL ----------------
func _update_from_any(value) -> void:
	if typeof(value) == TYPE_INT:
		set_level_idx(value)
	elif typeof(value) == TYPE_FLOAT:
		set_pressure_fraction(value)
	else:
		# try to coerce
		if typeof(value) == TYPE_STRING:
			var s: String = value
			if s.find(".") != -1:
				set_pressure_fraction(float(s))
			else:
				set_level_idx(int(s))

func _apply_frame() -> void:
	if _gauge == null:
		return
	_gauge.texture = FRAMES[_level_idx]

func _on_viewport_resized() -> void:
	# container parents: let them size us; else manual 4-up
	if get_parent() is HBoxContainer or get_parent() is VBoxContainer:
#		anchors_preset = PRESET_TOP_WIDE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_stretch_ratio = 1.0
	else:
		var vp := get_viewport_rect().size
		var pad := 8.0
		var bar_h = max(custom_minimum_size.y, 220.0)
		var col_w := vp.x / 4.0

		anchors_preset = PRESET_TOP_LEFT
		anchor_left = 0.0
		anchor_top = 0.0
		anchor_right = 0.0
		anchor_bottom = 0.0

		position = Vector2(_slot_index * col_w + pad, 10.0)
		size = Vector2(col_w - pad * 2.0, bar_h)

	_layout_nodes()
