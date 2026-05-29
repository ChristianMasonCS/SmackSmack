extends Node

signal selection_finished

var selection_entries: Array = []

var selection_repeat_delay: float = 0.18
var selection_repeat_timer: float = 0.0

var piece_catalog: Node = null
var player_manager: Node = null

var selection_layer: CanvasLayer = null
var option_images: Array = []
var option_labels: Array = []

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
	new_option_images: Array,
	new_option_labels: Array
) -> void:
	piece_catalog = new_piece_catalog
	player_manager = new_player_manager
	stage_builder = new_stage_builder
	selection_layer = new_selection_layer
	option_images = new_option_images
	option_labels = new_option_labels
	
func remember_player_character(device_id: int, character_name: String) -> void:
	remembered_character_by_device[device_id] = character_name
	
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
			if option_labels[i]:
				option_labels[i].visible = false
		return

	var highlight_index := 0
	for entry in selection_entries:
		if not entry["locked"]:
			highlight_index = entry["selected_index"]
			break

	for i in range(option_images.size()):
		var img = option_images[i]
		var lbl = option_labels[i]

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

			if lbl:
				lbl.visible = true
				lbl.text = piece_name
		else:
			if img:
				img.visible = false
			if lbl:
				lbl.visible = false

	position_options_resolution_independent()
	update_selectors()
	
func start_selection_phase(player_character_by_device: Dictionary) -> void:
	position_options_resolution_independent()
	if piece_catalog._pieces.is_empty():
		print("--- SELECTION PHASE SKIPPED: no pieces defined yet ---")
		return

	selection_entries.clear()
	selector_nodes.clear()
	selection_confirm_prev.clear()
	active_entry_index = 0

	print("--- SELECTION PHASE ---")
	piece_catalog.build_round_piece_offers(stage_builder)

	player_manager.set_players_visible_and_active(false)

	if selection_layer:
		selection_layer.visible = false

	for dev_id in player_character_by_device.keys():
		selection_entries.append({
			"player": player_manager.players.get(dev_id, null),
			"device_id": dev_id,
			"character_name": player_character_by_device[dev_id],
			"selected_index": 0,
			"locked": false
		})
	position_options_resolution_independent()
	refresh_selection_ui()

	await get_tree().process_frame

	position_options_resolution_independent()
	refresh_selection_ui()

	await get_tree().process_frame

	refresh_selection_ui()

	if selection_layer:
		selection_layer.visible = true
		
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
	var confirm_now := Input.is_joy_button_pressed(dev_id, JOY_BUTTON_A)
	var confirm_prev: bool = selection_confirm_prev.get(dev_id, false)
	var confirm := confirm_now and not confirm_prev
	selection_confirm_prev[dev_id] = confirm_now

	var slots_count: int = piece_catalog._round_piece_offers.size()

	if selection_repeat_timer == 0.0:
		if left:
			entry["selected_index"] = (entry["selected_index"] - 1 + slots_count) % slots_count
			selection_repeat_timer = selection_repeat_delay
			refresh_selection_ui()
		elif right:
			entry["selected_index"] = (entry["selected_index"] + 1) % slots_count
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
