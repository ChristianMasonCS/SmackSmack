extends Node

const PLAYER_SCENE := preload("res://scenes/player/Player.tscn")
var level_scene = load("res://scenes/stage/level_01.tscn")
var level = level_scene.instantiate()

var players := {}

var saved_spawn_points: Array = []

signal player_died(device_id: int)


func clear_manual_players(parent: Node) -> void:
	for child in parent.get_children():
		if child is CharacterBody2D and child.name.to_lower().contains("player"):
			child.queue_free()

func spawn_players_for_connected_pads(parent: Node, viewport_size: Vector2, spawn_points: Array = []) -> void:
	if not spawn_points.is_empty():
		saved_spawn_points = spawn_points
	
	if GameData.selected_players.size() > 0:
		spawn_players_from_character_select(parent, spawn_points)
		return

	var pads := Input.get_connected_joypads()
	print("Connected pads: ", pads)

	var center := viewport_size * 0.5
	var spacing := 120.0
	var i := 0

	for dev_id in pads:
		if not players.has(dev_id):
			var p := PLAYER_SCENE.instantiate()
			p.device_id = dev_id

			var setup := GameConfig.get_setup_for_device(dev_id)
			if setup.has("player_name"):
				p.player_name = setup["player_name"]
			if setup.has("color"):
				p.player_color = setup["color"]

			p.position = center + Vector2((i - 0.5 * (pads.size() - 1)) * spacing, -64)
			p.z_index = 10
			parent.add_child(p)
			players[dev_id] = p

			if p.has_signal("died"):
				p.died.connect(_on_player_died.bind(dev_id))

		i += 1

	if players.is_empty():
		var p := PLAYER_SCENE.instantiate()
		p.device_id = 0
		p.position = center
		p.z_index = 10
		parent.add_child(p)
		players[0] = p

		if p.has_signal("died"):
			p.died.connect(_on_player_died.bind(0))

func spawn_players_from_character_select(parent: Node, spawn_points: Array) -> void:
	print("Spawning from character select: ", GameData.selected_players)

	var total := GameData.selected_players.size()

	for i in range(total):
		var data = GameData.selected_players[i]

		var p := PLAYER_SCENE.instantiate()

		p.device_id = int(data.get("device_id", i))
		p.player_name = str(data.get("name", "Player %d" % [i + 1]))

		if data.has("character_name"):
			p.character_name = str(data["character_name"])
			
		if i < spawn_points.size():
			p.global_position = spawn_points[i].global_position
		else:
			p.global_position = Vector2(300 + i * 120, 200)
		p.z_index = 10
		parent.add_child(p)

		players[p.device_id] = p

		if p.has_signal("died"):
			p.died.connect(_on_player_died.bind(p.device_id))

func handle_joy_connection_changed(parent: Node, device: int, connected: bool, viewport_size: Vector2) -> void:
	if connected:
		if not players.has(device):
			var p := PLAYER_SCENE.instantiate()
			p.device_id = device

			var data := get_player_data_for_device(device)
			if not data.is_empty():
				p.player_name = str(data.get("name", "Player"))
				p.character_name = str(data.get("character_name", ""))

			p.position = viewport_size * 0.5
			p.z_index = 10
			parent.add_child(p)
			players[device] = p

			if p.has_signal("died"):
				p.died.connect(_on_player_died.bind(device))
	else:
		if players.has(device):
			players[device].queue_free()
			players.erase(device)

func reset_players_for_new_round(parent: Node, viewport_size: Vector2) -> void:
	for p in players.values():
		if p and is_instance_valid(p):
			p.queue_free()

	players.clear()
	spawn_players_for_connected_pads(parent, viewport_size, saved_spawn_points)

func remove_player(device_id: int) -> void:
	players.erase(device_id)

func set_players_visible_and_active(show: bool) -> void:
	for p in players.values():
		if p and is_instance_valid(p):
			p.visible = show
			p.set_physics_process(show)
			p.set_process(show)

func _on_player_died(device_id: int) -> void:
	print("Player with device_id ", device_id, " died")
	remove_player(device_id)
	player_died.emit(device_id)
	
func get_player_data_for_device(device_id: int) -> Dictionary:
	for data in GameData.selected_players:
		if int(data.get("device_id", -999)) == device_id:
			return data

	return {}
