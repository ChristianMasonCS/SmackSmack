extends Node

var _grid_size: float = 64.0

var _pieces: Array = []           
var _piece_textures: Array = []
var _piece_scenes: Dictionary = {}  # "Buzzsaw" -> PackedScene
var _round_piece_indices: Array = []   # e.g. [0, 3, 5, 7]
var _round_piece_offers: Array = []


func build_round_piece_offers(stage_builder: Node, max_count: int = 4) -> void:
	_pick_random_pieces_for_round(max_count)
	_round_piece_offers.clear()

	for piece_index in _round_piece_indices:
		var piece_name: String = _pieces[piece_index]

		var offer := {
			"piece_index": piece_index,
			"piece_name": piece_name,
			"scene": _piece_scenes[piece_name],
			"icon": _piece_textures[piece_index],
			"pattern": [],
			"textures": []
		}

		if piece_name.begins_with("Block"):
			var pattern: Array[Vector2] = _get_block_pattern(piece_name)
			offer["pattern"] = pattern

			for i in range(pattern.size()):
				offer["textures"].append(stage_builder.wood_textures.pick_random())

		_round_piece_offers.append(offer)


func add_piece(name: String, icon: Texture2D, scene: PackedScene) -> void:
	_pieces.append(name)
	_piece_textures.append(icon)
	_piece_scenes[name] = scene

func _pick_random_pieces_for_round(max_count: int = 4) -> void:
	_round_piece_indices.clear()

	var n := _pieces.size()
	if n == 0:
		return

	# if we have <= max_count pieces, just use all of them
	if n <= max_count:
		for i in range(n):
			_round_piece_indices.append(i)
		return

	# build a list of all indices, shuffle, take first max_count
	var all_indices: Array = []
	for i in range(n):
		all_indices.append(i)

	all_indices.shuffle()

	for i in range(max_count):
		_round_piece_indices.append(all_indices[i])

func _get_block_pattern(piece_name: String) -> Array[Vector2]:
	var s := _grid_size

	match piece_name:
		"Block":
			return [Vector2(0, 0)]

		"Block 2x2":
			return [
				Vector2(0, 0),
				Vector2(s, 0),
				Vector2(0, s),
				Vector2(s, s),
			]

		"Block Line 4":
			return [
				Vector2(0, 0),
				Vector2(s, 0),
				Vector2(2.0 * s, 0),
				Vector2(3.0 * s, 0),
			]

		"Block Line 6":
			return [
				Vector2(0, 0),
				Vector2(s, 0),
				Vector2(2.0 * s, 0),
				Vector2(3.0 * s, 0),
				Vector2(4.0 * s, 0),
				Vector2(5.0 * s, 0),
			]

		"Block L Small":
			return [
				Vector2(0, 0),
				Vector2(0, s),
				Vector2(s, s),
			]

		"Block L Big":
			return [
				Vector2(0, 0),
				Vector2(0, s),
				Vector2(s, s),
				Vector2(2.0 * s, s),
			]

		"Block T":
			return [
				Vector2(-s, 0),
				Vector2(0, 0),
				Vector2(s, 0),
				Vector2(0, s),
			]

		"Block Plus":
			return [
				Vector2(0, 0),
				Vector2(-s, 0),
				Vector2(s, 0),
				Vector2(0, -s),
				Vector2(0, s),
			]

		"Block Stairs 4":
			return [
				Vector2(0, 0),
				Vector2(s, 0),
				Vector2(s, -s),
				Vector2(2.0 * s, -s),
			]

		"Block Platform":
			return [
				Vector2(-2.0 * s, 0),
				Vector2(-s, 0),
				Vector2(0, 0),
				Vector2(s, 0),
				Vector2(2.0 * s, 0),
			]
		_:
			# fallback: just a single block
			return [Vector2(0, 0)]

	
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
