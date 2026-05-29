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

const BLOCK_TEXT_SCENE := preload("res://scenes/BlockText.tscn")

var _gauge: TextureRect = null
var _name: Control = null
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

	_name = get_node_or_null("Name") as Control
	if _name == null:
		_name = BLOCK_TEXT_SCENE.instantiate()
		_name.name = "Name"
		add_child(_name)
		
	_apply_name_color()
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
	if _name and _name.has_method("set_text"):
		var letter_h := size.y * 0.24
		_name.set_text(n, Vector2(letter_h, letter_h))

func set_slot(slot_index: int) -> void:
	_slot_index = slot_index
	_apply_name_color()
	_on_viewport_resized()
	
func _apply_name_color() -> void:
	if _name == null:
		return

	if not _name.has_method("set_text_color"):
		return

	var colors := [
		Color.RED,
		Color.BLUE,
		Color.GREEN,
		Color.PURPLE
	]

	_name.set_text_color(colors[_slot_index])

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

	var player_name = _player.get("player_name")
	if player_name != null and str(player_name) != "":
		set_player_name(str(player_name))

	var v = _player.get("pressure_level")
	if v == null:
		v = _player.get("pressure_frac")
	_update_from_any(v)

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
	var vp := get_viewport_rect().size

	var hud_top_margin := vp.y * 0.015
	var hud_side_pad := vp.x * 0.005
	var slot_w := vp.x * 0.25
	var panel_h := vp.y * 0.12

	position = Vector2(
		float(_slot_index) * slot_w + hud_side_pad,
		hud_top_margin
	)

	size = Vector2(
		slot_w - hud_side_pad * 2.0,
		panel_h
	)

	custom_minimum_size = size

	_layout_nodes()
