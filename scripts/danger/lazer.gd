extends Node2D

const PROJECTILE_SCENE: PackedScene = preload("res://scenes/danger/lazer_projectile.tscn")

@export var fire_interval: float = 3.0
@export var projectile_speed: float = 800.0
@export var projectile_lifetime: float = 2.0
@export var projectile_damage: int = 1
@export var projectile_knockback_speed: float = 1400.0
@export var projectile_knockback_duration: float = 0.12

@onready var gun_sprite: Sprite2D = $Sprite2D

var _cooldown: float = 0.0

func _ready() -> void:
	print("[LAZER] ready, projectile scene preloaded")
	_cooldown = 0.0

func _physics_process(delta: float) -> void:
	_cooldown -= delta
	if _cooldown <= 0.0:
		_cooldown += fire_interval
		print("[LAZER] firing")
		_shoot()

func _shoot() -> void:
	var proj: Area2D = PROJECTILE_SCENE.instantiate()
	

	# spawn in same world as the gun
	get_tree().current_scene.add_child(proj)

	# gun facing (+X)
	var dir: Vector2 = transform.x.normalized()
	if dir.length() == 0.0:
		dir = Vector2.RIGHT

	var muzzle_offset: float = 40.0
	proj.global_position = global_position + dir * muzzle_offset

	proj.direction = dir
	proj.speed = projectile_speed
	proj.lifetime = projectile_lifetime
	proj.damage = projectile_damage
	proj.knockback_speed = projectile_knockback_speed
	proj.knockback_duration = projectile_knockback_duration

	print("[LAZER] projectile at", proj.global_position, " dir=", dir)
