extends Node2D

const PLAYER_SCENE := preload("res://scenes/player/Player.tscn")
const BLOCK_SCENE  := preload("res://scenes/stage/Block.tscn")
const PIECE_CATALOG_SCRIPT := preload("res://scripts/buildPhase/PieceCatalog.gd")
const HUD_MANAGER_SCRIPT := preload("res://scripts/HUD/HUDManager.gd")
const PLAYER_MANAGER_SCRIPT := preload("res://scripts/player/PlayerManager.gd")
const STAGE_BUILDER_SCRIPT := preload("res://scripts/stage/StageBuilder.gd")
const BUILD_PHASE_MANAGER_SCRIPT := preload("res://scripts/buildPhase/BuildPhaseManager.gd")
const SELECTION_PHASE_MANAGER_SCRIPT := preload("res://scripts/UI/SelectionPhaseManager.gd")

@onready var phase_label: Label = $PhaseLabel

var _ghost_rot_speed: float = 3.0  # radians per second (~180°/sec)

var _selection_index: int = 0
var _selection_current_entry: int = 0  # whose turn

var piece_catalog: Node
var hud_manager: Node
var player_manager: Node
var stage_builder: Node
var build_phase_manager: Node
var selection_phase_manager: Node

# Use get_node_or_null so we don't crash if paths are off
@onready var selection_layer: CanvasLayer = $SelectionLayer

@onready var option_images: Array = [
	get_node_or_null("SelectionLayer/OptionsRow/Option0/PreviewRoot"),
	get_node_or_null("SelectionLayer/OptionsRow/Option1/PreviewRoot"),
	get_node_or_null("SelectionLayer/OptionsRow/Option2/PreviewRoot"),
	get_node_or_null("SelectionLayer/OptionsRow/Option3/PreviewRoot"),
]

@onready var option_labels: Array = [
	get_node_or_null("SelectionLayer/OptionsRow/Option0/Label"),
	get_node_or_null("SelectionLayer/OptionsRow/Option1/Label"),
	get_node_or_null("SelectionLayer/OptionsRow/Option2/Label"),
	get_node_or_null("SelectionLayer/OptionsRow/Option3/Label"),
]

const POINTS_TO_WIN := 5

var player_scores := {}

var _grid_size: float = 64.0  # world units; set to your tile size
var _ghost_raw_pos: Vector2 = Vector2.ZERO

enum GamePhase { PLAY, SELECT, BUILD }
var _phase: GamePhase = GamePhase.PLAY

@onready var main_camera: Camera2D = $Camera2D

var _play_zoom := Vector2(1.0, 1.0)   # normal view
var _build_zoom := Vector2(0.7, 0.7)  # zoomed out for build/select

@onready var hud_layer: CanvasLayer = $HUDLayer

var _selection_repeat_delay := 0.18  # seconds between moves
var _selection_repeat_timer := 0.0

@export var _grid_origin := Vector2.ZERO

var player_character_by_device: Dictionary = {}


func _ensure_hud_layer() -> void:
	if hud_layer == null:
		hud_layer = CanvasLayer.new()
		hud_layer.name = "HUDLayer"
		hud_layer.layer = 100
		add_child(hud_layer)

func _ready() -> void:
	
	piece_catalog = PIECE_CATALOG_SCRIPT.new()
	add_child(piece_catalog)
	
	_ensure_hud_layer()
	
	hud_manager = HUD_MANAGER_SCRIPT.new()
	add_child(hud_manager)
	hud_manager.setup(hud_layer)
	
	player_manager = PLAYER_MANAGER_SCRIPT.new()
	add_child(player_manager)
	player_manager.player_died.connect(_on_player_died)
	
	'''
	stage_builder = STAGE_BUILDER_SCRIPT.new()
	add_child(stage_builder)
	stage_builder.setup(_grid_size, _grid_origin)
	'''
	
	stage_builder = STAGE_BUILDER_SCRIPT.new()
	var level = stage_builder.build_stage("res://scenes/stage/level_01.tscn")
	add_child(level)

	var spawn_points: Array = level.get_node("SpawnPoints").get_children()
	
	build_phase_manager = BUILD_PHASE_MANAGER_SCRIPT.new()
	add_child(build_phase_manager)
	build_phase_manager.setup(_grid_size, _grid_origin)
	build_phase_manager.set_dependencies(
		piece_catalog,
		stage_builder,
		player_manager,
		hud_manager,
		main_camera
	)
	
	build_phase_manager.build_phase_finished.connect(_end_build_phase)
	
	selection_phase_manager = SELECTION_PHASE_MANAGER_SCRIPT.new()
	add_child(selection_phase_manager)
	selection_phase_manager.setup(
		piece_catalog,
		player_manager,
		stage_builder,
		selection_layer,
		option_images,
		option_labels
	)
	selection_phase_manager.selection_finished.connect(_start_build_phase)
	
	var block_icon := preload("res://assets/stage/Building block 1.png")
	
	# --- single + composite block pieces ---
	piece_catalog.add_piece("Block",          block_icon, BLOCK_SCENE)
	piece_catalog.add_piece("Block 2x2",      block_icon, BLOCK_SCENE)
	piece_catalog.add_piece("Block Line 4",   block_icon, BLOCK_SCENE)
	piece_catalog.add_piece("Block Line 6",   block_icon, BLOCK_SCENE)
	piece_catalog.add_piece("Block L Small",  block_icon, BLOCK_SCENE)
	piece_catalog.add_piece("Block L Big",    block_icon, BLOCK_SCENE)
	piece_catalog.add_piece("Block T",        block_icon, BLOCK_SCENE)
	piece_catalog.add_piece("Block Plus",     block_icon, BLOCK_SCENE)
	piece_catalog.add_piece("Block Stairs 4", block_icon, BLOCK_SCENE)
	piece_catalog.add_piece("Block Platform", block_icon, BLOCK_SCENE)

	piece_catalog.add_piece(
		"Buzzsaw",
		preload("res://assets/danger/Saw.png"),
		preload("res://scenes/danger/buzzsaw.tscn")
	)
	
	piece_catalog.add_piece(
		"Spikes",
		preload("res://assets/danger/Spikes.png"),
		preload("res://scenes/danger/spikes.tscn")
	)
	
	piece_catalog.add_piece(
		"Lazer",
		preload("res://assets/danger/Lazer.png"),
		preload("res://scenes/danger/lazer.tscn")
	)

	if selection_layer:
		selection_layer.visible = false

	player_manager.clear_manual_players(self)
	player_manager.spawn_players_for_connected_pads(
		self,
		get_viewport_rect().size,
		spawn_points
	)
	
	player_character_by_device.clear()
	for dev_id in player_manager.players.keys():
		var p = player_manager.players[dev_id]
		player_character_by_device[dev_id] = p.character_name
	
	for dev_id in player_manager.players.keys():
		player_scores[dev_id] = 0
	hud_manager.refresh_huds(player_manager.players)
	
	_update_phase_label()
	# optional hotplug support
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	

func _process(delta: float) -> void:
	match _phase:
		GamePhase.PLAY:
			_update_play_phase(delta)
		GamePhase.SELECT:
			_update_selection_phase(delta)
		GamePhase.BUILD:
			build_phase_manager.update_build_phase(self, get_viewport_rect().size, delta)

func _update_camera(delta: float) -> void:
	if not main_camera:
		return

	match _phase:
		GamePhase.PLAY:
			# follow the center of all alive players
			var positions: Array = []
			for p in player_manager.players.values():
				if p and is_instance_valid(p) and not p.is_queued_for_deletion():
					positions.append(p.global_position)

			if positions.size() > 0:
				var center := Vector2.ZERO
				for pos in positions:
					center += pos
				center /= positions.size()

				main_camera.global_position = center
				main_camera.zoom = _play_zoom

		GamePhase.SELECT, GamePhase.BUILD:
			# fixed, zoomed-out overview of the stage
			var rect := get_viewport_rect()
			main_camera.global_position = rect.size * 0.5
			main_camera.zoom = _build_zoom


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	player_manager.handle_joy_connection_changed(self, device, connected, get_viewport_rect().size)
	hud_manager.refresh_huds(player_manager.players)


func _update_phase_label() -> void:
	match _phase:
		GamePhase.PLAY:
			phase_label.text = "PLAY PHASE"
		GamePhase.SELECT:
			phase_label.text = "SELECTION PHASE"
		GamePhase.BUILD:
			phase_label.text = "BUILD PHASE"

func _on_player_died(device_id: int) -> void:
	var dead_player = player_manager.players.get(device_id, null)

	if dead_player != null:
		player_character_by_device[device_id] = dead_player.character_name

	player_manager.remove_player(device_id)
	_check_for_phase_transition()

func _check_for_phase_transition() -> void:
	if _phase != GamePhase.PLAY:
		return

	var alive_players: Array = []
	for dev_id in player_manager.players.keys():
		var p = player_manager.players[dev_id]
		if p != null and not p.is_queued_for_deletion():
			alive_players.append(p)

	if alive_players.size() == 1:
		var winner = alive_players[0]

		if player_scores.has(winner.device_id):
			player_scores[winner.device_id] += 1

		print(
			"Player ",
			winner.player_name,
			" score: ",
			player_scores[winner.device_id]
		)

		if player_scores[winner.device_id] >= POINTS_TO_WIN:
			_spawn_winner_confetti(winner)
			_game_over(winner)
			return
		
		_start_selection_phase(alive_players)
		
func _game_over(winner) -> void:
	print("WINNER: ", winner.player_name)

	phase_label.text = winner.player_name + " WINS THE MATCH"

	player_scores.clear()

	await get_tree().create_timer(5.0).timeout

	get_tree().change_scene_to_file("res://scenes/menus/player_setup_menu.tscn")

func _get_last_alive_player() -> Node:
	# Survivor is whatever is left in _players
	for dev_id in player_manager.players.keys():
		var p = player_manager.players[dev_id]
		if p != null and not p.is_queued_for_deletion():
			return p
	return
	
func _update_play_phase(delta: float) -> void:
	# Right now, we don't need to do anything special here from Main.
	# The players handle their own movement inside Player._physics_process.
	pass

func _start_selection_phase(alive_players: Array) -> void:
	if hud_layer:
		hud_layer.visible = false
	
	if piece_catalog._pieces.is_empty():
		_phase = GamePhase.PLAY
		_update_phase_label()
		return

	_phase = GamePhase.SELECT
	_update_phase_label()

	if main_camera:
		var center := get_viewport_rect().size * 0.5
		main_camera.set_fixed_mode(center, Vector2(0.6, 0.6))

	build_phase_manager._pending_builds.clear()
	selection_phase_manager.start_selection_phase(player_character_by_device)
	
func _update_selection_phase(delta: float) -> void:
	selection_phase_manager.update_selection_phase(delta)

func _start_build_phase() -> void:
	_phase = GamePhase.BUILD
	_update_phase_label()

	build_phase_manager.start_build_phase(
		self,
		selection_phase_manager.selection_entries,
		selection_layer,
		get_viewport_rect().size
	)


func _end_build_phase() -> void:
	if hud_layer:
		hud_layer.visible = true
		
	build_phase_manager.end_build_phase(
		self,
		selection_phase_manager.selection_entries,
		get_viewport_rect().size
	)

	_phase = GamePhase.PLAY
	_update_phase_label()

func _spawn_winner_confetti(winner: Node) -> void:
	var confetti := CPUParticles2D.new()
	confetti.name = "WinnerConfetti"
	confetti.global_position = winner.global_position

	confetti.amount = 250
	confetti.lifetime = 2.5
	confetti.one_shot = true
	confetti.explosiveness = 0.85
	confetti.randomness = 0.8

	confetti.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	confetti.emission_sphere_radius = 220.0

	confetti.direction = Vector2(0, -1)
	confetti.spread = 180.0
	confetti.gravity = Vector2(0, 900)

	confetti.initial_velocity_min = 250.0
	confetti.initial_velocity_max = 750.0
	confetti.scale_amount_min = 4.0
	confetti.scale_amount_max = 9.0

	add_child(confetti)
	confetti.emitting = true

	await get_tree().create_timer(3.0).timeout
	if is_instance_valid(confetti):
		confetti.queue_free()
