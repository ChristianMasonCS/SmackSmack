extends Node2D

const PICKUP_SCENE := preload("res://scenes/Pickup.tscn")
@export var spawn_rect := Rect2(Vector2(-400, -250), Vector2(800, 500))
@export var per_tick: int = 1

func _ready():
	$Timer.timeout.connect(_on_tick)

func _on_tick():
	for i in per_tick:
		var p := PICKUP_SCENE.instantiate()
		var r := Vector2(
			randf() * spawn_rect.size.x + spawn_rect.position.x,
			randf() * spawn_rect.size.y + spawn_rect.position.y
		)
		p.position = global_position + r
		get_tree().current_scene.add_child(p)
