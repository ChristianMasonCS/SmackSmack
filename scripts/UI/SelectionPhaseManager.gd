extends Node

signal selection_finished

var selection_entries: Array = []

var selection_repeat_delay: float = 0.18
var selection_repeat_timer: float = 0.0

var piece_catalog: Node = null
var player_manager: Node = null

var selection_layer: CanvasLayer = null
var option_images: Array = []

const BLOCK_TEXT_SCENE := preload("res://scenes/BlockText.tscn")

var picking_banner: Control = null

var selector_textures := {
	"The Bat": preload("res://assets/selectors/selector_bat.png"),
	"The Smiler": preload("res://assets/selectors/selector_smiler.png"),
	"The Fox": preload("res://assets/selectors/selector_fox.png"),
	"Hammy": preload("res://assets/selectors/selector_hammy.png"),
}

var selector_nodes: Dictionary = {}
var active_entry_index := 0
var selection_confirm_prev: Dictionary = {}
var remembered_character_by_device: Dictionary = {}

var stage_builder: Node = null

func setup(
	new_piece_catalog: Node,
	new_player_manager: Node,
	new_stage_builder: Node,
	new_selection_layer: CanvasLayer,
	new_option_images: Array
) -> void:
	piece_catalog = new_piece_catalog
	player_manager = new_player_manager
	stage_builder = new_stage_builder
	selection_layer = new_selection_layer
	option_images = new_option_images
	
func remember_player_character(device_id: int, character_name: String) -> void:
	remembered_character_by_device[device_id] = character_name
	
func get_player_name_for_device(device_id: int) -> String:
	for data in GameData.selected_players:
		if int(data.get("device_id", -999)) == device_id:
			return str(data.get("name", "PLAYER"))

	return "PLAYER"
	
func update_picking_banner() -> void:
	if selection_layer == null:
		return

	if picking_banner == null:
		picking_banner = BLOCK_TEXT_SCENE.instantiate()
		picking_banner.name = "PickingBanner"
		selection_layer.add_child(picking_banner)

	if active_entry_index >= selection_entries.size():
		picking_banner.visible = false
		return

	var entry = selection_entries[active_entry_index]
	var player_name := str(entry.get("name", "PLAYER"))

	picking_banner.visible = true
	picking_banner.set_text("%s   IS   PICKING" % player_name, Vector2(42, 42))
	if picking_banner.has_method("set_text_color"):
		picking_banner.set_text_color(Color(0.05, 0.08, 0.22))

	var vp := selection_layer.get_viewport().get_visible_rect().size

	picking_banner.position = Vector2(vp.x * 0.30, vp.y * 0.06)
	picking_banner.size = Vector2(vp.x * 0.40, vp.y * 0.08)
	
func update_selectors() -> void:
	for node in selector_nodes.values():
		if is_instance_valid(node):
			node.queue_free()
	selector_nodes.clear()

	if active_entry_index >= selection_entries.size():
		return

	var entry = selection_entries[active_entry_index]

	var selected_index: int = entry["selected_index"]
	if selected_index < 0 or selected_index >= option_images.size():
		return

	var preview_root = option_images[selected_index]
	if preview_root == null:
		return

	var dev_id: int = entry["device_id"]
	var character_name: String = entry.get("character_name", "")

	if character_name == "":
		return

	var marker := Sprite2D.new()
	marker.texture = selector_textures.get(character_name, selector_textures.values()[0])
	marker.scale = Vector2(0.35, 0.35)

	selection_layer.add_child(marker)
	marker.global_position = preview_root.global_position + Vector2(-70, 20)

	selector_nodes[dev_id] = marker
	
func refresh_selection_ui() -> void:
	if piece_catalog._round_piece_offers.is_empty():
		for i in range(option_images.size()):
			if option_images[i]:
				option_images[i].visible = false
		return

	var highlight_index := 0
	for entry in selection_entries:
		if not entry["locked"]:
			highlight_index = entry["selected_index"]
			break

	for i in range(option_images.size()):
		var img = option_images[i]

		if i < piece_catalog._round_piece_offers.size():
			var offer: Dictionary = piece_catalog._round_piece_offers[i]
			var piece_name: String = offer["piece_name"]

			if img:
				img.visible = true

				if offer["piece_name"].begins_with("Block"):
					build_block_preview(img, offer)
				else:
					clear_children(img)

					var spr := Sprite2D.new()
					spr.texture = offer["icon"]
					spr.scale = Vector2(1.0, 1.0)
					spr.modulate = Color.WHITE
					img.add_child(spr)

				if i == highlight_index:
					img.scale = Vector2(1.25, 1.25)
					img.modulate = Color.WHITE
				else:
					img.scale = Vector2(1.0, 1.0)
					img.modulate = Color(0.35, 0.35, 0.35, 1.0)

		else:
			if img:
				img.visible = false

	position_options_resolution_independent()
	update_selectors()
	update_picking_banner()
	
func start_selection_phase(player_character_by_device: Dictionary) -> void:
	if piece_catalog._pieces.is_empty():
		return

	selection_entries.clear()
	selector_nodes.clear()
	selection_confirm_prev.clear()
	active_entry_index = 0

	piece_catalog.build_round_piece_offers(stage_builder)
	player_manager.set_players_visible_and_active(false)

	# Make the layer active BEFORE positioning.
	if selection_layer:
		selection_layer.visible = true

	# Hide the actual items so the player does not see the bad first layout.
	for img in option_images:
		if img:
			img.visible = false

	for dev_id in player_character_by_device.keys():
		var p = player_manager.players.get(dev_id, null)
		var player_name := get_player_name_for_device(dev_id)

		selection_entries.append({
			"player": p,
			"device_id": dev_id,
			"character_name": player_character_by_device[dev_id],
			"name": player_name,
			"selected_index": 0,
			"locked": false
		})

	await get_tree().process_frame

	position_options_resolution_independent()
	refresh_selection_ui()

	await get_tree().process_frame

	position_options_resolution_independent()
	refresh_selection_ui()
		
func update_selection_phase(delta: float) -> void:
	if selection_entries.is_empty():
		return
	if piece_catalog._round_piece_offers.is_empty():
		return

	if active_entry_index >= selection_entries.size():
		selection_finished.emit()
		return

	selection_repeat_timer = max(selection_repeat_timer - delta, 0.0)

	var entry = selection_entries[active_entry_index]
	var dev_id: int = entry["device_id"]

	var left := Input.get_joy_axis(dev_id, JOY_AXIS_LEFT_X) < -0.5
	var right := Input.get_joy_axis(dev_id, JOY_AXIS_LEFT_X) > 0.5
	var up := Input.get_joy_axis(dev_id, JOY_AXIS_LEFT_Y) < -0.5
	var down := Input.get_joy_axis(dev_id, JOY_AXIS_LEFT_Y) > 0.5
	var confirm_now := Input.is_joy_button_pressed(dev_id, JOY_BUTTON_A)
	var confirm_prev: bool = selection_confirm_prev.get(dev_id, false)
	var confirm := confirm_now and not confirm_prev
	selection_confirm_prev[dev_id] = confirm_now

	var slots_count: int = piece_catalog._round_piece_offers.size()

	if selection_repeat_timer == 0.0:
		if left:
			entry["selected_index"] = move_selection_grid(entry["selected_index"], Vector2i(-1, 0), slots_count)
			selection_repeat_timer = selection_repeat_delay
			refresh_selection_ui()

		elif right:
			entry["selected_index"] = move_selection_grid(entry["selected_index"], Vector2i(1, 0), slots_count)
			selection_repeat_timer = selection_repeat_delay
			refresh_selection_ui()

		elif up:
			entry["selected_index"] = move_selection_grid(entry["selected_index"], Vector2i(0, -1), slots_count)
			selection_repeat_timer = selection_repeat_delay
			refresh_selection_ui()

		elif down:
			entry["selected_index"] = move_selection_grid(entry["selected_index"], Vector2i(0, 1), slots_count)
			selection_repeat_timer = selection_repeat_delay
			refresh_selection_ui()

	if confirm:
		var slot_index: int = entry["selected_index"]
		var offer: Dictionary = piece_catalog._round_piece_offers[slot_index]
		var choice_name: String = offer["piece_name"]

		entry["offer"] = offer
		entry["locked"] = true

		print("Device ", dev_id, " locked in: ", choice_name)

		active_entry_index += 1
		refresh_selection_ui()
		
		
func position_options_resolution_independent() -> void:
	if selection_layer == null:
		return

	var viewport_size := selection_layer.get_viewport().get_visible_rect().size

	var positions := [
		Vector2(viewport_size.x * 0.33, viewport_size.y * 0.33),
		Vector2(viewport_size.x * 0.67, viewport_size.y * 0.33),
		Vector2(viewport_size.x * 0.33, viewport_size.y * 0.63),
		Vector2(viewport_size.x * 0.67, viewport_size.y * 0.63),
	]

	for i in range(option_images.size()):
		if i >= positions.size():
			continue

		var preview_root = option_images[i]
		if preview_root == null:
			continue

		preview_root.global_position = positions[i]
			
func clear_children(node: Node) -> void:
		for child in node.get_children():
			child.queue_free()

func build_block_preview(preview_root: Node, offer: Dictionary) -> void:
	clear_children(preview_root)

	var pattern: Array = offer["pattern"]
	var textures: Array = offer["textures"]

	var preview_block_scale := 0.24
	var preview_grid_spacing := 61.0

	for i in range(pattern.size()):
		var off: Vector2 = pattern[i]

		var spr := Sprite2D.new()
		spr.texture = textures[i]

		spr.scale = Vector2(
			preview_block_scale,
			preview_block_scale
		)

		spr.position = Vector2(
			(off.x / 64.0) * preview_grid_spacing,
			(off.y / 64.0) * preview_grid_spacing
		)

		spr.modulate = Color.WHITE

		preview_root.add_child(spr)
		
func move_selection_grid(current_index: int, direction: Vector2i, slots_count: int) -> int:
	var columns := 2
	var rows := int(ceil(float(slots_count) / float(columns)))

	var col := current_index % columns
	var row := current_index / columns

	col = wrapi(col + direction.x, 0, columns)
	row = wrapi(row + direction.y, 0, rows)

	var new_index := row * columns + col

	if new_index >= slots_count:
		return current_index

	return new_index
