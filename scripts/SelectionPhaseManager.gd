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

func setup(
	new_piece_catalog: Node,
	new_player_manager: Node,
	new_selection_layer: CanvasLayer,
	new_option_images: Array,
	new_option_labels: Array
) -> void:
	piece_catalog = new_piece_catalog
	player_manager = new_player_manager
	selection_layer = new_selection_layer
	option_images = new_option_images
	option_labels = new_option_labels
	
func refresh_selection_ui() -> void:
	# If we have no pieces for this round, hide all slots
	if piece_catalog._round_piece_indices.is_empty():
		for i in range(option_images.size()):
			if option_images[i]:
				option_images[i].visible = false
			if option_labels[i]:
				option_labels[i].visible = false
		return

	# highlight index is still "which slot", NOT master index
	var highlight_index := 0
	for entry in selection_entries:
		if not entry["locked"]:
			highlight_index = entry["selected_index"]
			break

	for i in range(option_images.size()):
		var img = option_images[i]
		var lbl = option_labels[i]

		if i < piece_catalog._round_piece_indices.size():
			var piece_index: int = piece_catalog._round_piece_indices[i]
			var piece_name: String = piece_catalog._pieces[piece_index]

			if img:
				img.visible = true
				if piece_index < piece_catalog._piece_textures.size() and piece_catalog._piece_textures[piece_index] != null:
					img.texture = piece_catalog._piece_textures[piece_index]

				if i == highlight_index:
					img.modulate = Color(1, 1, 1, 1)
					img.scale = Vector2(1.4, 1.4)
				else:
					img.modulate = Color(0.25, 0.25, 0.25, 1)
					img.scale = Vector2(1, 1)

			if lbl:
				lbl.visible = true
				lbl.text = piece_name
		else:
			if img:
				img.visible = false
			if lbl:
				lbl.visible = false
				
func start_selection_phase() -> void:
	if piece_catalog._pieces.is_empty():
		print("--- SELECTION PHASE SKIPPED: no pieces defined yet ---")
		return

	selection_entries.clear()

	print("--- SELECTION PHASE ---")
	piece_catalog._pick_random_pieces_for_round()
	refresh_selection_ui()

	player_manager.set_players_visible_and_active(false)

	if selection_layer:
		selection_layer.visible = true

	var pads := Input.get_connected_joypads()
	for dev_id in pads:
		var player_for_pad = player_manager.players.get(dev_id, null)
		selection_entries.append({
			"player": player_for_pad,
			"device_id": dev_id,
			"selected_index": 0,
			"locked": false
		})
		
func update_selection_phase(delta: float) -> void:
	if selection_entries.is_empty():
		return
	if piece_catalog._round_piece_indices.is_empty():
		return

	selection_repeat_timer = max(selection_repeat_timer - delta, 0.0)

	for entry in selection_entries:
		if entry["locked"]:
			continue

		var dev_id: int = entry["device_id"]

		var left := Input.get_joy_axis(dev_id, JOY_AXIS_LEFT_X) < -0.5
		var right := Input.get_joy_axis(dev_id, JOY_AXIS_LEFT_X) > 0.5
		var confirm := Input.is_joy_button_pressed(dev_id, JOY_BUTTON_A)

		var slots_count: int = piece_catalog._round_piece_indices.size()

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
			entry["locked"] = true

			var slot_index: int = entry["selected_index"]
			var piece_index: int = piece_catalog._round_piece_indices[slot_index]
			var choice_name: String = piece_catalog._pieces[piece_index]

			print("Device ", dev_id, " locked in: ", choice_name)
			refresh_selection_ui()

	var all_locked := true
	for entry in selection_entries:
		if not entry["locked"]:
			all_locked = false
			break

	if all_locked and selection_entries.size() > 0:
		selection_finished.emit()
