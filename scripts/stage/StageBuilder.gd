extends Node

var _grid_size: float = 64.0
var _grid_origin: Vector2 = Vector2.ZERO

var wood_textures: Array[Texture2D] = [
	preload("res://assets/stage/forest_stage/Wood_block_1.png"),
	preload("res://assets/stage/forest_stage/Wood_block_2.png"),
	preload("res://assets/stage/forest_stage/Wood_block_3.png"),
	preload("res://assets/stage/forest_stage/Wood_block_4.png"),
	preload("res://assets/stage/forest_stage/Wood_block_5.png"),
	preload("res://assets/stage/forest_stage/Wood_block_6.png"),
	preload("res://assets/stage/forest_stage/Wood_block_7.png"),
	preload("res://assets/stage/forest_stage/Wood_block_8.png"),
	preload("res://assets/stage/forest_stage/Wood_block_9.png"),
	preload("res://assets/stage/forest_stage/Wood_block_10.png"),
]

func setup(grid_size: float, grid_origin: Vector2) -> void:
	_grid_size = grid_size
	_grid_origin = grid_origin

func build_stage(level_path: String) -> Node:
	var level_scene = load(level_path)
	var level = level_scene.instantiate()
	return level

func snap_scalar(value: float, grid_size: float, origin: float = 0.0) -> float:
	return round((value - origin) / grid_size) * grid_size + origin

func snap_to_grid(pos: Vector2) -> Vector2:
	return Vector2(
		snap_scalar(pos.x, _grid_size, _grid_origin.x),
		snap_scalar(pos.y, _grid_size, _grid_origin.y)
	)

func place_block_pattern(
	parent: Node,
	pos: Vector2,
	rot: float,
	pattern: Array,
	textures: Array,
	scale_vec: Vector2 = Vector2.ONE
) -> void:
	print("placing block under parent: ", parent.name)

	for i in range(pattern.size()):
		var off: Vector2 = pattern[i]

		# Flip first, then rotate.
		off.x *= scale_vec.x

		var block := preload("res://scenes/stage/Block.tscn").instantiate()
		block.position = pos + off.rotated(rot)
		block.rotation = rot
		block.scale.x = scale_vec.x

		var sprite := block.get_node_or_null("Sprite2D")
		if sprite and i < textures.size():
			sprite.texture = textures[i]
			sprite.modulate = Color.WHITE

		parent.add_child(block)
