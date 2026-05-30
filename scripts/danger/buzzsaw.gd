extends Node2D

const L_ENV            := 1 << 1
const L_PLAYER         := 1 << 2
const L_HAZARD_SOLID   := 1 << 3
const L_HAZARD_DAMAGE  := 1 << 4

@export var knockback_speed: float = 1200.0
@export var knockback_duration: float = 0.12
@export var spin_speed_deg: float = 240.0
@export var wall_radius: float = 50.0
@export var dmg_radius: float = 60.0
@export var damage: int = 1
@export var hit_interval: float = 0.41

# aggressive scaling
@export var knockback_min_scale: float = 1.0
@export var knockback_max_scale: float = 3.0
@export var duration_min_scale: float = 1.0
@export var duration_max_scale: float = 1.6
@export var damage_min_scale: float = 1.0
@export var damage_max_scale: float = 3.0

# pressure config
@export var pressure_max_step: int = 8     # if your gauge is 0..8
@export var assumed_max_pressure: float = 8.0

@export var debug_knockback: bool = false

@onready var sprite: Sprite2D = $Sprite2D
@onready var body: StaticBody2D = $Solid
@onready var body_shape: CollisionShape2D = $Solid/CollisionShape2D
@onready var area: Area2D = $Damage
@onready var area_shape: CollisionShape2D = $Damage/CollisionShape2D

var _next_allowed: Dictionary = {}

func _ready() -> void:
	body.collision_layer = L_HAZARD_SOLID
	body.collision_mask  = L_PLAYER
	area.collision_layer = L_HAZARD_DAMAGE
	area.collision_mask  = L_PLAYER

	if body_shape.shape == null: body_shape.shape = CircleShape2D.new()
	if area_shape.shape == null: area_shape.shape = CircleShape2D.new()
	(body_shape.shape as CircleShape2D).radius = wall_radius
	(area_shape.shape as CircleShape2D).radius = dmg_radius

	area.body_entered.connect(_on_damage_body_entered)
	area.body_exited.connect(_on_damage_body_exited)

func _physics_process(delta: float) -> void:
	rotation_degrees += spin_speed_deg * delta
	
func _on_damage_body_entered(b: Node) -> void:
	var kb_target: Node = _resolve_kb_target(b)
	if kb_target == null:
		return

	var tid: int = kb_target.get_instance_id()
	var now_s: float = Time.get_ticks_msec() * 0.001
	var next_ok: float = 0.0
	if _next_allowed.has(tid):
		next_ok = float(_next_allowed[tid])
	if now_s < next_ok:
		return
	_next_allowed[tid] = now_s + hit_interval

	var dir: Vector2 = (kb_target.global_position - global_position).normalized()

	# *** ONLY the recipient’s pressure matters ***
	var scalar: float = _read_recipient_scalar(kb_target)

	# go hard at high recipient pressure (drawback)
	var kb_speed: float = knockback_speed * scalar * 1.0
	var kb_dur: float = knockback_duration * lerp(1.0, 1.6, clamp((scalar - 0.6) / 1.2, 0.0, 1.0))
	var dmg_amt: int = int(round(max(1.0, float(damage) * scalar)))

	# HITSTOP
	if kb_target.has_method("get_hitstop_from_pressure"):
		var freeze_time: float = kb_target.get_hitstop_from_pressure()

		if kb_target.has_method("apply_hitstop"):
			kb_target.apply_hitstop(freeze_time)

	if kb_target.has_method("apply_knockback"):
		kb_target.apply_knockback(dir, kb_speed, kb_dur)
	elif kb_target is CharacterBody2D:
		var cb: CharacterBody2D = kb_target as CharacterBody2D
		cb.velocity = dir * kb_speed

	_apply_damage_to(kb_target, dmg_amt)

	# Optional: increase the **recipient’s** pressure on hit (keeps it a drawback)
	if kb_target.has_method("add_pressure"):
		kb_target.add_pressure(1)

# Called when leaving the damage area
func _on_damage_body_exited(b: Node) -> void:
	var kb_target: Node = _resolve_kb_target(b)
	if kb_target == null:
		return
	var tid: int = kb_target.get_instance_id()
	if _next_allowed.has(tid):
		_next_allowed.erase(tid)
		
func _read_recipient_scalar(recipient: Node) -> float:
	if recipient == null:
		return 1.0

	# Prefer Player.get_knockback_scalar() (already maps 0..1 → 0.6..1.8)
	if recipient.has_method("get_knockback_scalar"):
		var s: float = float(recipient.get_knockback_scalar())
		if s > 0.0:
			return s

	# Ratio 0..1 → ease-out cubic → 0.6..1.8
	if recipient.has_method("get_pressure_ratio"):
		var r: float = float(recipient.get_pressure_ratio())
		if r < 0.0:
			r = 0.0
		if r > 1.0:
			r = 1.0
		var t: float = 1.0 - pow(1.0 - r, 3.0)
		return lerp(0.6, 1.8, t)

	# Step 0..8 → ratio
	if recipient.has_method("get_pressure_step"):
		var step_a: int = int(recipient.get_pressure_step())
		var r_a: float = float(step_a) / 8.0
		if r_a < 0.0:
			r_a = 0.0
		if r_a > 1.0:
			r_a = 1.0
		var t_a: float = 1.0 - pow(1.0 - r_a, 3.0)
		return lerp(0.6, 1.8, t_a)

	# Property fallbacks
	var lvl = recipient.get("pressure_level")
	if lvl != null:
		var r_b: float = float(int(lvl)) / 8.0
		if r_b < 0.0:
			r_b = 0.0
		if r_b > 1.0:
			r_b = 1.0
		var t_b: float = 1.0 - pow(1.0 - r_b, 3.0)
		return lerp(0.6, 1.8, t_b)

	var p = recipient.get("pressure")
	if p != null:
		var mp = recipient.get("max_pressure")
		var max_p: float = 8.0
		if mp != null:
			max_p = float(mp)
		if max_p <= 0.0:
			max_p = 1.0
		var r_c: float = float(p) / max_p
		if r_c < 0.0:
			r_c = 0.0
		if r_c > 1.0:
			r_c = 1.0
		var t_c: float = 1.0 - pow(1.0 - r_c, 3.0)
		return lerp(0.6, 1.8, t_c)

	# No pressure data → neutral
	return 1.0

# ----------------- helpers -----------------

func _read_pressure_ratio(target: Node) -> float:
	if target == null:
		return 0.0

	# 1) direct ratio
	if target.has_method("get_pressure_ratio"):
		var r := float(target.get_pressure_ratio())
		# in case someone returns 0..8 by mistake, normalize if >1 and <= max_step
		if r > 1.0 and r <= float(pressure_max_step + 0.001):
			return clamp(r / float(max(1, pressure_max_step)), 0.0, 1.0)
		return clamp(r, 0.0, 1.0)

	# 2) discrete step
	if target.has_method("get_pressure_step"):
		var step := int(target.get_pressure_step())
		return clamp(float(step) / float(max(1, pressure_max_step)), 0.0, 1.0)
	var step_prop = target.get("pressure_step")
	if step_prop != null:
		var step2 := int(step_prop)
		return clamp(float(step2) / float(max(1, pressure_max_step)), 0.0, 1.0)

	# 3) continuous pressure/max
	if target.has_method("get_pressure"):
		var p := float(target.get_pressure())
		var m := assumed_max_pressure
		if target.has_method("get_max_pressure"):
			var mm := float(target.get_max_pressure())
			if mm > 0.0: m = mm
		if m <= 0.0: m = assumed_max_pressure
		return clamp(p / m, 0.0, 1.0)

	var p_val = target.get("pressure")
	if p_val != null:
		var p2 := float(p_val)
		var m2 := assumed_max_pressure
		var mp_val = target.get("max_pressure")
		if mp_val != null:
			var mm2 := float(mp_val)
			if mm2 > 0.0: m2 = mm2
		return clamp(p2 / m2, 0.0, 1.0)

	return 0.0

func _ease_out_cubic(x: float) -> float:
	var t = clamp(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - t, 3.0)

func _apply_damage_to(target: Node, amt: int) -> void:
	if amt <= 0:
		return
	if target.has_method("take_damage"):
		target.take_damage(amt)
	elif target.has_method("apply_damage"):
		target.apply_damage(amt)
		
# --- helpers ---

# Returns just the node we will knock back (Player/CharacterBody2D)
func _resolve_kb_target(n: Node) -> Node:
	var cur: Node = n
	while cur != null:
		if cur.has_method("apply_knockback"):
			return cur
		if cur is CharacterBody2D:
			return cur
		cur = cur.get_parent()
	return null


func _has_pressure_api_or_props(x: Node) -> bool:
	if x == null:
		return false
	if x.has_method("get_knockback_scalar"):
		return true
	if x.has_method("get_pressure_ratio"):
		return true
	if x.has_method("get_pressure_step"):
		return true
	# property presence checks (safe)
	if x.get("pressure_level") != null:
		return true
	if x.get("pressure") != null:
		return true
	if x.get("max_pressure") != null:
		return true
	return false

# Returns a SCALAR (e.g., 0.6 .. 1.8) for knockback/damage
func _read_pressure_scalar(owner: Node) -> float:
	# 1) Prefer your built-in: Player.get_knockback_scalar()
	if owner != null and owner.has_method("get_knockback_scalar"):
		var s: float = float(owner.get_knockback_scalar())
		if s > 0.0:
			return s

	# 2) Ratio → remap to a strong curve if available
	if owner != null and owner.has_method("get_pressure_ratio"):
		var r_a: float = float(owner.get_pressure_ratio())  # 0..1
		if r_a < 0.0:
			r_a = 0.0
		if r_a > 1.0:
			r_a = 1.0
		# ease-out cubic then map to 0.6..1.8 (same as your KNOCKBACK_MIN/MAX)
		var t_a: float = 1.0 - pow(1.0 - r_a, 3.0)
		return lerp(0.6, 1.8, t_a)

	# 3) Step-based (0..8) if exposed
	if owner != null and owner.has_method("get_pressure_step"):
		var step_a: int = int(owner.get_pressure_step())
		var r_b: float = float(step_a) / 8.0
		if r_b < 0.0:
			r_b = 0.0
		if r_b > 1.0:
			r_b = 1.0
		var t_b: float = 1.0 - pow(1.0 - r_b, 3.0)
		return lerp(0.6, 1.8, t_b)

	# 4) Property fallbacks
	if owner != null:
		var lvl = owner.get("pressure_level")
		if lvl != null:
			var r_c: float = float(int(lvl)) / 8.0
			if r_c < 0.0:
				r_c = 0.0
			if r_c > 1.0:
				r_c = 1.0
			var t_c: float = 1.0 - pow(1.0 - r_c, 3.0)
			return lerp(0.6, 1.8, t_c)

		var p = owner.get("pressure")
		if p != null:
			var mp = owner.get("max_pressure")
			var max_p: float = 8.0
			if mp != null:
				max_p = float(mp)
			if max_p <= 0.0:
				max_p = 1.0
			var r_d: float = float(p) / max_p
			if r_d < 0.0:
				r_d = 0.0
			if r_d > 1.0:
				r_d = 1.0
			var t_d: float = 1.0 - pow(1.0 - r_d, 3.0)
			return lerp(0.6, 1.8, t_d)

	# 5) Nothing found → neutral scalar
	return 1.0
