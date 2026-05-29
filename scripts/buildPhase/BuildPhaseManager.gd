extends Node

signal build_phase_finished
signal piece_placed(piece_name: String, pos: Vector2, rot: float)

const BLOCK_SCENE := preload("res://scenes/stage/Block.tscn")

const BLOCK_TEXT_SCENE := preload("res://scenes/BlockText.tscn")
var banner_layer: CanvasLayer = null

var building_banner: Control = null

var piece_catalog: Node = null
var stage_builder: Node = null
var player_manager: Node = null
var hud_manager: Node = null
var main_camera: Camera2D = null

var _rotate_left_prev: Dictionary = {}
var _rotate_right_prev: Dictionary = {}
var _flip_x_prev: Dictionary = {}

var _pending_builds: Array = []
var _current_build_index: int = 0
var _build_button_prev: Dictionary = {}

var _current_ghost: Node2D = null
var _ghost_raw_pos: Vector2 = Vector2.ZERO
var _ghost_speed: float = 800.0
var _ghost_rot_speed: float = 3.0

var grid_size: float = 64.0
var grid_origin: Vector2 = Vector2.ZERO

func set_dependencies(
	new_piece_catalog: Node,
	new_stage_builder: Node,
	new_player_manager: Node,
	new_hud_manager: Node,
	new_main_camera: Camera2D
) -> void:
	piece_catalog = new_piece_catalog
	stage_builder = new_stage_builder
	player_manager = new_player_manager
	hud_manager = new_hud_manager
	main_camera = new_main_camera
	
func update_building_banner(device_id: int) -> void:
	if banner_layer == null:
		return

	if building_banner == null:
		building_banner = BLOCK_TEXT_SCENE.instantiate()
		building_banner.name = "BuildingBanner"
		banner_layer.add_child(building_banner)

	var player_name := get_player_name_for_device(device_id)

	building_banner.visible = true
	building_banner.set_text("%s   IS   BUILDING" % player_name, Vector2(42, 42))

	if building_banner.has_method("set_text_color"):
		building_banner.set_text_color(Color(0.05, 0.08, 0.22))

	var vp := banner_layer.get_viewport().get_visible_rect().size
	building_banner.position = Vector2(vp.x * 0.10, vp.y * 0.06)
	building_banner.size = Vector2(vp.x * 0.80, vp.y * 0.08)
	
func get_player_name_for_device(device_id: int) -> String:
	for data in GameData.selected_players:
		if int(data.get("device_id", -999)) == device_id:
			return str(data.get("name", "PLAYER"))

	return "PLAYER"

func spawn_ghost_for_current_build(parent: Node, viewport_size: Vector2) -> void:
	if _current_ghost and is_instance_valid(_current_ghost):
		_current_ghost.queue_free()
	_current_ghost = null

	if _current_build_index >= _pending_builds.size():
		build_phase_finished.emit()
		return

	var build_entry = _pending_builds[_current_build_index]
	var piece_name: String = build_entry["piece_name"]
	var offer: Dictionary = build_entry["offer"]

	var ghost: Node2D

	if piece_name.begins_with("Block"):
		var pattern: Array = offer["pattern"]
		var textures: Array = offer["textures"]

		ghost = Node2D.new()
		ghost.name = piece_name + "_Ghost"

		for i in range(pattern.size()):
			var off = pattern[i]

			var b := BLOCK_SCENE.instantiate()

			var sprite := b.get_node_or_null("Sprite2D")
			if sprite and i < textures.size():
				sprite.texture = textures[i]

			b.position = off
			b.modulate = Color(1, 1, 1, 0.6)

			_disable_collisions_recursive(b)
			ghost.add_child(b)
	else:
		var piece_scene: PackedScene = piece_catalog._piece_scenes.get(piece_name, BLOCK_SCENE)
		ghost = piece_scene.instantiate()
		ghost.modulate = Color(1, 1, 1, 1)
		_disable_collisions_recursive(ghost)

	parent.add_child(ghost)

	var view_center := viewport_size * 0.5
	ghost.position = view_center
	ghost.position = Vector2(
		stage_builder.snap_scalar(ghost.position.x - grid_size * 0.5, grid_size, grid_origin.x) + grid_size * 0.5,
		stage_builder.snap_scalar(ghost.position.y - grid_size * 0.5, grid_size, grid_origin.y) + grid_size * 0.5
	)

	_ghost_raw_pos = ghost.global_position
	_current_ghost = ghost

	print("Spawned ghost for ", piece_name, " for device ", build_entry["device_id"])
	
func update_build_phase(parent: Node, viewport_size: Vector2, delta: float) -> void:
	if _current_build_index >= _pending_builds.size():
		build_phase_finished.emit()
		return

	if _current_ghost == null or not is_instance_valid(_current_ghost):
		spawn_ghost_for_current_build(parent, viewport_size)
		if _current_ghost == null:
			return

	var build_entry = _pending_builds[_current_build_index]
	var dev_id: int = build_entry["device_id"]
	var piece_name: String = build_entry["piece_name"]
	
	var flip_x_now := Input.is_joy_button_pressed(dev_id, JOY_BUTTON_X)

	var flip_x_prev: bool = _flip_x_prev.get(dev_id, false)

	var flip_x_pressed := flip_x_now and not flip_x_prev

	_flip_x_prev[dev_id] = flip_x_now
	if flip_x_pressed:
		_current_ghost.scale.x *= -1.0

	var move_x := Input.get_joy_axis(dev_id, JOY_AXIS_LEFT_X)
	var move_y := Input.get_joy_axis(dev_id, JOY_AXIS_LEFT_Y)
	var move_vec := Vector2(move_x, move_y)

	if move_vec.length() > 0.2:
		move_vec = move_vec.normalized()
		_ghost_raw_pos += move_vec * _ghost_speed * delta

	var rotate_left_now := Input.is_joy_button_pressed(dev_id, JOY_BUTTON_LEFT_SHOULDER)
	var rotate_right_now := Input.is_joy_button_pressed(dev_id, JOY_BUTTON_RIGHT_SHOULDER)

	var rotate_left_prev: bool = _rotate_left_prev.get(dev_id, false)
	var rotate_right_prev: bool = _rotate_right_prev.get(dev_id, false)

	var rotate_left_pressed := rotate_left_now and not rotate_left_prev
	var rotate_right_pressed := rotate_right_now and not rotate_right_prev

	_rotate_left_prev[dev_id] = rotate_left_now
	_rotate_right_prev[dev_id] = rotate_right_now

	if rotate_left_pressed:
		_current_ghost.rotation_degrees -= 90.0

	if rotate_right_pressed:
		_current_ghost.rotation_degrees += 90.0

	_current_ghost.rotation_degrees = round(_current_ghost.rotation_degrees / 90.0) * 90.0

	_ghost_raw_pos.x = clamp(_ghost_raw_pos.x, 0.0, viewport_size.x)
	_ghost_raw_pos.y = clamp(_ghost_raw_pos.y, 0.0, viewport_size.y)

	var snapped := Vector2(
		stage_builder.snap_scalar(_ghost_raw_pos.x - grid_size * 0.5, grid_size, grid_origin.x) + grid_size * 0.5,
		stage_builder.snap_scalar(_ghost_raw_pos.y - grid_size * 0.5, grid_size, grid_origin.y) + grid_size * 0.5
	)

	_current_ghost.position = snapped

	var prev_down: bool = _build_button_prev.get(dev_id, false)
	var now_down: bool = Input.is_joy_button_pressed(dev_id, JOY_BUTTON_A)
	var just_pressed: bool = now_down and not prev_down
	_build_button_prev[dev_id] = now_down

	if just_pressed:
		place_piece(
			parent,
			piece_name,
			_current_ghost.position,
			_current_ghost.rotation,
			build_entry["offer"],
			_current_ghost.scale
		)

		build_entry["placed"] = true
		print("Placed ", piece_name, " for device ", dev_id, " at ", _current_ghost.position)

		_current_ghost.queue_free()
		_current_ghost = null

		_current_build_index += 1
		spawn_ghost_for_current_build(parent, viewport_size)
		if _current_build_index < _pending_builds.size():
			update_building_banner(int(_pending_builds[_current_build_index]["device_id"]))
		else:
			if building_banner:
				building_banner.visible = false
		
func end_build_phase(parent: Node, selection_entries: Array, viewport_size: Vector2) -> void:

	# Clean up ghost if it still exists
	if _current_ghost and is_instance_valid(_current_ghost):
		_current_ghost.queue_free()
	_current_ghost = null

	# Clear build/select state
	_pending_builds.clear()
	selection_entries.clear()
	_current_build_index = 0
	_build_button_prev.clear()

	# Camera returns to normal follow mode
	if main_camera:
		main_camera.set_play_mode()

	# 🔥 Full respawn for the new round
	player_manager.reset_players_for_new_round(parent, viewport_size)
	hud_manager.refresh_huds(player_manager.players)
	_rotate_left_prev.clear()
	_rotate_right_prev.clear()
	_flip_x_prev.clear()
	
func start_build_phase(
	parent: Node,
	selection_entries: Array,
	selection_layer: CanvasLayer,
	viewport_size: Vector2
) -> void:
	print("--- BUILD PHASE ---")
	banner_layer = selection_layer
	if banner_layer:
		banner_layer.visible = true

		if selection_layer:
			selection_layer.visible = false

	if main_camera:
		var center := viewport_size * 0.5
		main_camera.set_fixed_mode(center, Vector2(0.6, 0.6))

	_pending_builds.clear()
	_current_build_index = 0

	for entry in selection_entries:
		var slot_index: int = entry["selected_index"]
		if slot_index < 0 or slot_index >= piece_catalog._round_piece_indices.size():
			continue

		var offer: Dictionary = entry["offer"]

		_pending_builds.append({
			"device_id": entry["device_id"],
			"piece_name": offer["piece_name"],
			"offer": offer,
			"placed": false
		})
	
	if not _pending_builds.is_empty():
		update_building_banner(int(_pending_builds[_current_build_index]["device_id"]))

	player_manager.set_players_visible_and_active(false)

	spawn_ghost_for_current_build(parent, viewport_size)


func _disable_collisions_recursive(node: Node) -> void:
	if node is CollisionShape2D:
		node.disabled = true
	if node is CollisionPolygon2D:
		node.disabled = true
	if "collision_layer" in node and "collision_mask" in node:
		node.collision_layer = 0
		node.collision_mask = 0

	for child in node.get_children():
		_disable_collisions_recursive(child)
		
func place_piece(parent: Node, piece_name: String, pos: Vector2, rot: float = 0.0, offer: Dictionary = {}, scale_vec: Vector2 = Vector2.ONE) -> void:
	if piece_name.begins_with("Block"):
		stage_builder.place_block_pattern(parent, pos, rot, offer["pattern"], offer["textures"], scale_vec)
		return

	var piece_scene: PackedScene = piece_catalog._piece_scenes.get(piece_name, BLOCK_SCENE)
	var inst = piece_scene.instantiate()
	inst.position = pos
	inst.rotation = rot
	inst.scale = scale_vec
	parent.add_child(inst)


func setup(new_grid_size: float, new_grid_origin: Vector2) -> void:
	grid_size = new_grid_size
	grid_origin = new_grid_origin
