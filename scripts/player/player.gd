extends CharacterBody2D
class_name Player

@export var character_name: String = "The Fox"
@export var fox_frames: SpriteFrames
@export var smiler_frames: SpriteFrames
@export var bat_frames: SpriteFrames
@export var hammy_frames: SpriteFrames

# Player characteristics
@export var device_id: int = 0
@export var player_radius: float = 47.0

# --- movement tuning ---
@export var run_speed: float = 900.0
@export var accel_ground: float = 2800.0
@export var accel_air: float = 2400.0
@export var friction: float = 100.0

# --- jump / gravity ---
@export var gravity: float = 1800.0
@export var max_fall_speed: float = 1600.0
@export var jump_speed: float = 1000.0

@export var max_air_dashes: int = 1
var _air_dashes_left: int = 0

var _attack_time_left: float = 0.0
var _attack_anim: String = ""
var _attack_btn_prev: bool = false

# --- bounce on impact (floor / walls) ---
@export_range(0.0, 1.0, 0.05) var bounce: float = 0.3
@export var min_bounce_speed: float = 60.0

# death mechanics
@export var death_y: float = 2000.0   # fall below this → die & respawn
@export var death_x_left: float = -2000.0
@export var death_x_right: float = 2000.0
@export var death_ceiling_y: float = -2000.0
var _spawn_position: Vector2          # where this player respawns

# Knockback state
var _kb_time: float = 0.0
var _kb_vel: Vector2 = Vector2.ZERO
@export var kb_dampen: float = 6000.0  # how fast knockback eases out
@export var punch_knockback_duration: float = 0.25

var _hitstop_time: float = 0.0


const PRESSURE_MAX := 8
const PRESSURE_DECAY_SECONDS := 4.0
const KNOCKBACK_MIN := 1	# knockback scalar at 0 pressure
const KNOCKBACK_MAX := 4	# knockback scalar at full pressure

var _pressure_timer: Timer


# --- punch / melee attack (right stick + B) ---
@export var punch_range: float = 200.0          # how far out the fist reaches
@export var punch_duration: float = 0.18       # total extend+retract time
@export var punch_cooldown: float = 0.40       # delay before you can punch again
@export var punch_knockback: float = 1600.0    # impulse given to hit bodies
@export var punch_deadzone: float = 0.25       # right-stick deadzone

@export var hitstop_min: float = 0.05
@export var hitstop_max: float = 0.40

# --- player-vs-player bump tuning ---
# vn is approach speed along the line between the two players
# shove_strength scales how much of that speed gets turned into "bounce"
@export var player_shove_strength: float = 1.00
@export var player_min_shove_speed: float = 0.0   # ignore tiny bumps

# --- dash (X button) ---
@export var dash_speed: float = 1450.0
@export var dash_duration: float = 0.15
@export var dash_cooldown: float = 0.55
@export var dash_gravity_scale: float = 0.6
@export var dash_air_control: float = 0.15

# slamming mechanics
@export var slam_floor_threshold: float = 1400.0    # px/s normal-component into floor
@export var slam_wall_threshold: float  = 1400.0    # px/s normal-component into wall
@export var slam_restitution: float     = 0.92     # 0..1; energy kept on reflect
@export var slam_min_speed: float       = 600.0    # never bounce out slower than this
@export var slam_grace_time: float      = 0.08     # seconds after big knockback to force “slam” handling

@export var land_bounce_speed_min: float = 420.0  # ignore tiny falls for normal bounce
@export var wall_bounce_speed_min: float = 520.0  # ignore tiny wall taps
# --- slam pop driven by RECENT HIT, not speed thresholds ---
@export var recent_hit_grace_default: float = 0.18   # seconds after a hit to treat next contact as a slam
@export var slam_min_normal: float = 700.0            # min away-from-surface normal speed after pop
@export var slam_tangent_keep: float = 0.85           # 0 = no slide, 1 = full slide on reflect
@export var slam_min_trigger_speed: float = 120.0     # tiny guard: ignore feather-light contacts


var _recent_hit_time: float = 0.0
var _punch_iframe_time: float = 0.0

var _slam_window_time: float = 0.0

# --- feel-good jump helpers ---
@export var coyote_time: float = 0.64          # grace after leaving ground
@export var jump_buffer_time: float = 0.64     # tap A slightly before landing
@export var spring_multiplier: float = 1.0     # >1.0 to make spring-jumps a tad stronger than normal

@export var max_air_jumps: int = 1    # 1 = double jump, 2 = triple, etc.

var _air_jumps_left: int = 0          # how many mid-air jumps remain

const DEADZONE: float = 0.2

@onready var spr: AnimatedSprite2D = $AnimatedSprite2D

signal died

# internal state
var _dash_time_left: float = 0.0
var _dash_cd_left: float = 0.0
var _facing: int = 1  # 1 = right, -1 = left

@onready var punch_area: Area2D = $PunchArea

signal pressure_changed(level: int)

@export_range(0, 8, 1) var pressure_level: int = 0:
	set(value):
		pressure_level = clampi(value, 0, 8)
		pressure_changed.emit(pressure_level)

@export var player_name: String = "Player"
@export var player_color: Color = Color.WHITE


var _kb_vec: Vector2 = Vector2.ZERO
var _kb_speed: float = 0.0

var _punch_time_left: float = 0.0
var _punch_cd_left: float = 0.0
var _punch_dir: Vector2 = Vector2.RIGHT
var _punch_btn_prev: bool = false
var _punch_hit_bodies: Array = []

var _coyote_left: float = 0.0
var _jumpbuf_left: float = 0.0
var _jump_prev: bool = false

# (optional for future use; not strictly needed by the bump logic below)
var _prev_vel: Vector2 = Vector2.ZERO

func _ready() -> void:
	
	if player_name == "Player":
		var defaults := ["P1","P2","P3","P4"]
		player_name = defaults[min(device_id, defaults.size()-1)]
		
	add_to_group("players")
	_apply_character_visuals()
	
	_pressure_timer = Timer.new()
	_pressure_timer.wait_time = PRESSURE_DECAY_SECONDS
	_pressure_timer.one_shot = false
	_pressure_timer.autostart = true
	add_child(_pressure_timer)
	_pressure_timer.timeout.connect(_on_pressure_tick)

	# emit initial so HUD syncs immediately
	emit_signal("pressure_changed", pressure_level)
	
	_spawn_position = global_position 
	
	punch_area.body_entered.connect(_on_punch_body_entered)
	punch_area.visible = false
	punch_area.monitoring = false
	
func _apply_character_visuals() -> void:
	if character_name == "The Smiler":
		spr.sprite_frames = smiler_frames
		spr.scale = Vector2(1.0, 1.0)
		spr.position = Vector2.ZERO

	elif character_name == "The Bat":
		spr.sprite_frames = bat_frames
		spr.scale = Vector2(0.65, 0.65)
		spr.position = Vector2(0, 0)
		
	elif character_name == "Hammy":
		spr.sprite_frames = hammy_frames
		spr.scale = Vector2(1.0, 1.0)
		spr.position = Vector2(0, -30)

	else:
		spr.sprite_frames = fox_frames
		spr.scale = Vector2(1.0, 1.0)
		spr.position = Vector2(0, 20)

	spr.play("default")
	
func start_attack(anim_name: String) -> void:
	_attack_anim = anim_name
	_attack_time_left = 1.2
	spr.play(anim_name)
	
func _on_pressure_tick() -> void:
	set_pressure_level(pressure_level - 1)

func get_pressure_ratio() -> float:
	var max_val: float = float(PRESSURE_MAX)
	if max_val <= 0.0:
		max_val = 1.0
	return float(pressure_level) / max_val

func get_pressure_step() -> int:
	return pressure_level
	
func set_pressure_level(level: int) -> void:
	var clamped := clampi(level, 0, PRESSURE_MAX)
	if clamped == pressure_level:
		return
	pressure_level = clamped
	emit_signal("pressure_changed", pressure_level)
	
# Scalar for how strong your knockback should be (based on your pressure)
func get_knockback_scalar() -> float:
	var frac := float(pressure_level) / float(PRESSURE_MAX)	# 0..1
	return lerpf(KNOCKBACK_MIN, KNOCKBACK_MAX, frac)
	
# Optional helper if landing hits should raise pressure:
func add_pressure(delta_level: int) -> void:
	set_pressure_level(pressure_level + delta_level)

func _respawn() -> void:
	# teleport back to spawn
	global_position = _spawn_position

	# clear motion
	velocity = Vector2.ZERO
	_prev_vel = Vector2.ZERO

	# reset jump / dash / punch state
	_air_jumps_left = max_air_jumps
	_coyote_left = 0.0
	_jumpbuf_left = 0.0
	_dash_time_left = 0.0
	_dash_cd_left = 0.0
	_punch_time_left = 0.0
	_punch_cd_left = 0.0

	punch_area.visible = false
	punch_area.monitoring = false
	
func apply_knockback(dir: Vector2, speed: float, duration: float) -> void:
	_kb_vel = dir.normalized() * speed
	_kb_time = duration
	mark_recent_hit(recent_hit_grace_default)


func _start_punch() -> void:
	_punch_iframe_time = punch_duration
	_punch_time_left = punch_duration
	_punch_cd_left = punch_cooldown
	_punch_hit_bodies.clear()

	punch_area.visible = true
	punch_area.monitoring = true

	# orient hitbox sprite toward direction
	punch_area.rotation = _punch_dir.angle()

	# immediately position it very close to the player
	punch_area.global_position = global_position
	
func mark_recent_hit(seconds: float) -> void:
	if seconds > _recent_hit_time:
		_recent_hit_time = seconds

func _physics_process(delta: float) -> void:
	if _hitstop_time > 0.0:
		_hitstop_time -= delta
		return
		
	if _punch_iframe_time > 0.0:
		_punch_iframe_time -= delta
		if _punch_iframe_time < 0.0:
			_punch_iframe_time = 0.0
		
	if _recent_hit_time > 0.0:
		_recent_hit_time -= delta
		if _recent_hit_time < 0.0:
			_recent_hit_time = 0.0

	# -------------------------------------------------
	# input (stick) + knockback prime  (NO early return)
	# -------------------------------------------------
	var in_kb: bool = false
	if _kb_time > 0.0:
		_kb_time -= delta
		in_kb = true

		# drive this frame by knockback velocity, but DON'T return yet
		velocity = _kb_vel
		velocity.y += gravity * delta
		_kb_vel = _kb_vel.move_toward(Vector2.ZERO, kb_dampen * delta)

	# left stick (disable steering while in knockback)
	var lx: float = Input.get_joy_axis(device_id, JOY_AXIS_LEFT_X)
	var move_axis: float = 0.0
	if absf(lx) >= DEADZONE and not in_kb:
		move_axis = lx

	# A button (still read even in knockback for buffered spring)
	var a_now: bool = Input.is_joy_button_pressed(device_id, JOY_BUTTON_A)
	var a_just_pressed: bool = a_now and (not _jump_prev)
	if a_just_pressed:
		_jumpbuf_left = jump_buffer_time


	# -------------------------------------------------
	# dash trigger (X button)
	# -------------------------------------------------
	if not in_kb:
		var dash_pressed: bool = Input.is_joy_button_pressed(device_id, JOY_BUTTON_X)
		var can_dash: bool = is_on_floor() or _air_dashes_left > 0

		if dash_pressed and can_dash and _dash_time_left <= 0.0 and _dash_cd_left <= 0.0:
			var dash_vec := Vector2(
				Input.get_joy_axis(device_id, JOY_AXIS_LEFT_X),
				Input.get_joy_axis(device_id, JOY_AXIS_LEFT_Y)
			)

			if dash_vec.length() < DEADZONE:
				dash_vec = Vector2(_facing, 0.0)
			else:
				dash_vec = dash_vec.normalized()

			if absf(dash_vec.x) > 0.1:
				_facing = -1 if dash_vec.x < 0.0 else 1

			_dash_time_left = dash_duration
			_dash_cd_left = dash_cooldown
			velocity = dash_vec * dash_speed

			if not is_on_floor():
				_air_dashes_left -= 1

		if _dash_cd_left > 0.0:
			_dash_cd_left -= delta
		if _dash_time_left > 0.0:
			_dash_time_left -= delta
			if _dash_time_left < 0.0:
				_dash_time_left = 0.0
				
				
	# -------------------------------------------------
	# right stick: punch direction
	# -------------------------------------------------
	var rx: float = Input.get_joy_axis(device_id, JOY_AXIS_RIGHT_X)
	var ry: float = Input.get_joy_axis(device_id, JOY_AXIS_RIGHT_Y)
	var aim_vec: Vector2 = Vector2(rx, ry)

	if aim_vec.length() >= punch_deadzone:
		_punch_dir = aim_vec.normalized()
	elif absf(velocity.x) > 1.0:
		# fall back to movement facing when the stick is neutral
		_punch_dir = Vector2(signf(velocity.x), 0.0)
	else:
		_punch_dir = Vector2(_facing, 0.0)
		
	# -------------------------------------------------
	# B button attack animation test
	# -------------------------------------------------
	if _attack_time_left > 0.0:
		_attack_time_left -= delta
		if _attack_time_left < 0.0:
			_attack_time_left = 0.0

	var attack_now: bool = Input.is_joy_button_pressed(device_id, JOY_BUTTON_B)
	var attack_just_pressed: bool = attack_now and not _attack_btn_prev

	if attack_just_pressed and _attack_time_left <= 0.0:
		var ly: float = Input.get_joy_axis(device_id, JOY_AXIS_LEFT_Y)

		if is_on_floor():
			if ly < -0.5:
				start_attack("ground_up")
			elif ly > 0.5:
				start_attack("ground_down")
			else:
				start_attack("ground_forward")
		else:
			if ly < -0.5:
				start_attack("jumping_up")
			elif ly > 0.5:
				start_attack("jumping_down")
			else:
				start_attack("jumping_forward")

	_attack_btn_prev = attack_now
		
	# -------------------------------------------------
	# punch animation: extend then retract
	# -------------------------------------------------
	if _punch_time_left > 0.0:
		var t := (punch_duration - _punch_time_left) / punch_duration
		# t goes 0 → 1 over the punch duration

		var dist: float
		if t < 0.5:
			# first half: extend 0 → punch_range
			dist = lerp(0.0, punch_range, t * 2.0)
		else:
			# second half: retract punch_range → 0
			dist = lerp(punch_range, 0.0, (t - 0.5) * 2.0)

		punch_area.global_position = global_position + _punch_dir * dist
	else:
		# keep it tucked in when not punching
		punch_area.global_position = global_position


	# -------------------------------------------------
	# punch trigger (Right Trigger)
	# -------------------------------------------------
	var rt: float = Input.get_joy_axis(device_id, JOY_AXIS_TRIGGER_RIGHT)
	var punch_now: bool = rt > 0.4   # pressed past threshold
	var punch_just_pressed: bool = punch_now and not _punch_btn_prev

	if _punch_cd_left > 0.0:
		_punch_cd_left -= delta
	if _punch_time_left > 0.0:
		_punch_time_left -= delta
		if _punch_time_left <= 0.0:
			_punch_time_left = 0.0
			punch_area.visible = false
			punch_area.monitoring = false

	if punch_just_pressed and _punch_cd_left <= 0.0 and _punch_time_left <= 0.0:
		_start_punch()

	_punch_btn_prev = punch_now


	# -------------------------------------------------
	# horizontal accel / friction (reduced control during dash)
	# -------------------------------------------------
	if not in_kb:
		var target_vx: float = move_axis * run_speed
		var base_accel: float = accel_ground if is_on_floor() else accel_air
		if _dash_time_left > 0.0 and not is_on_floor():
			base_accel *= dash_air_control

		if absf(target_vx - velocity.x) > 0.001:
			var dir: float = signf(target_vx - velocity.x)
			velocity.x += dir * base_accel * delta
			if (dir > 0.0 and velocity.x > target_vx) or (dir < 0.0 and velocity.x < target_vx):
				velocity.x = target_vx

		if _dash_time_left <= 0.0 and is_on_floor() and absf(move_axis) < DEADZONE:
			var f: float = friction * delta
			if absf(velocity.x) <= f:
				velocity.x = 0.0
			else:
				velocity.x -= signf(velocity.x) * f

	# -------------------------------------------------
	# gravity
	# -------------------------------------------------
	var g_scale: float = dash_gravity_scale if _dash_time_left > 0.0 else 1.0
	velocity.y += gravity * g_scale * delta
	if velocity.y > max_fall_speed:
		velocity.y = max_fall_speed

	# -------------------------------------------------
	# coyote time / jump buffering — pre-jump BEFORE moving
	# -------------------------------------------------
	if is_on_floor():
		_coyote_left = coyote_time
		_air_jumps_left = max_air_jumps
		_air_dashes_left = max_air_dashes
		
	else:
		if _coyote_left > 0.0:
			_coyote_left -= delta
			if _coyote_left < 0.0:
				_coyote_left = 0.0

		# Try to consume buffered jump (ground / coyote / air)
	if _jumpbuf_left > 0.0:
		if is_on_floor() or _coyote_left > 0.0:
			# normal or coyote jump
			velocity.y = -jump_speed
			_jumpbuf_left = 0.0
			_coyote_left = 0.0
			_air_jumps_left = max_air_jumps      # after a ground jump, you still keep full air jumps
		elif _air_jumps_left > 0:
			# 🌟 air jump (double jump)
			velocity.y = -jump_speed
			_jumpbuf_left = 0.0
			_air_jumps_left -= 1

	# If we *still* somehow have buffered time left, tick it down
	if _jumpbuf_left > 0.0:
		_jumpbuf_left -= delta
		if _jumpbuf_left < 0.0:
			_jumpbuf_left = 0.0

	# -------------------------------------------------
	# move and handle post-collision response
	# -------------------------------------------------
	
	
	_prev_vel = velocity
	var pre_move_vel: Vector2 = velocity

	if in_kb:
		var collision := move_and_collide(velocity * delta)

		if collision:
			var n: Vector2 = collision.get_normal()
			var incoming: Vector2 = pre_move_vel

			velocity = incoming.bounce(n) * slam_restitution
			_kb_vel = velocity
			_recent_hit_time = 0.0
			_air_dashes_left = max_air_dashes
	else:
		move_and_slide()

	if is_on_floor():
		if not in_kb and _recent_hit_time <= 0.0 and velocity.y > 0.0:
			velocity.y = 0.0
	

	# IMMEDIATE POP if we were just hit and touched something this frame
	if _recent_hit_time > 0.0:
		var col_count: int = get_slide_collision_count()
		if col_count > 0:
			var col = get_slide_collision(0)
			if col != null:
				var n: Vector2 = col.get_normal()          # surface normal (outward)
				# normal speed INTO the surface *before* slide resolution
				var vn_in: float = -pre_move_vel.dot(n)    # >0 means we were headed into it

				# if we actually impacted, reflect now, proportional to impact
				if vn_in > 0.0:
					# split velocity: normal-in + tangent
					var v_n_in: Vector2 = -vn_in * n
					var v_t: Vector2 = pre_move_vel - v_n_in

					# reflect: strong pop along normal, kill most slide
					var vn_out_mag: float = max(vn_in, slam_min_normal)  # proportional + minimum
					var v_n_out: Vector2 = vn_out_mag * n
					var new_v: Vector2 = v_n_out + v_t * slam_tangent_keep

					velocity = new_v
					_recent_hit_time = 0.0
					_air_dashes_left = max_air_dashes

					# commit rebound immediately so it feels instant (no one-frame delay)
					move_and_slide()
					return

	# ---------- NORMAL LANDING HELPERS (only for non-hit landings) ----------
	# If we were not in a recent-hit pop (timer consumed above), do the usual gentle behavior.
	if _recent_hit_time == 0.0:
		# Fresh floor impact? (we were falling)
		if is_on_floor() and _prev_vel.y > min_bounce_speed:
			if a_now or (_jumpbuf_left > 0.0):
				var spring: float = jump_speed * spring_multiplier
				_air_jumps_left = max_air_jumps + 1
				_air_dashes_left = max_air_dashes
				velocity.y = -spring
				_jumpbuf_left = 0.0
				_coyote_left = 0.0
				move_and_slide()
			else:
				var vy: float = _prev_vel.y * bounce
				_air_jumps_left = max_air_jumps + 1
				_air_dashes_left = max_air_dashes

				if vy >= min_bounce_speed:
					velocity.y = -vy
					move_and_slide()

		# Optional wall bounce (only if the impact mattered)
		if is_on_wall():
			var vn_wall: float = absf(_prev_vel.x)
			if vn_wall >= min_bounce_speed:
				var vx: float = vn_wall * bounce
				velocity.x = -signf(_prev_vel.x) * vx

	# player-vs-player bump
	#_handle_player_elastic_collisions_manual()

	# -------------------------------------------------
	# sprite facing + animation
	# -------------------------------------------------
	if spr:
		
		if _attack_time_left > 0.0:
			_jump_prev = a_now
			return

		if absf(velocity.x) > 1.0:
			_facing = -1 if velocity.x < 0.0 else 1
			spr.flip_h = (_facing < 0)

		if not is_on_floor():
			if velocity.y < 0.0:
				if spr.animation != "jump":
					spr.play("jump")
			else:
				if spr.animation != "air":
					spr.play("air")

		elif absf(velocity.x) > 20.0:
			if spr.animation != "run":
				spr.play("run")
		else:
			if spr.animation != "default":
				spr.play("default")

		# tilt only while running on the floor
		if is_on_floor() and absf(velocity.x) > 20.0:
			spr.rotation_degrees = 10.0 * _facing
		else:
			spr.rotation_degrees = 0.0

	_jump_prev = a_now
	
	# -------------------------------------------------
	# death by falling below threshold → respawn
	# -------------------------------------------------
	if (
		global_position.y > death_y
		or global_position.y < death_ceiling_y
		or global_position.x < death_x_left
		or global_position.x > death_x_right
	):
		emit_signal("died")
		queue_free()


func _handle_player_elastic_collisions_manual() -> void:
	# Equal-mass elastic collision between overlapping players,
	# resolved ONCE per pair by the lower instance_id.

	var players = get_tree().get_nodes_in_group("players")
	var radius_sum: float = player_radius * 2.0
	var radius_sum_sq: float = radius_sum * radius_sum

	for other in players:
		if other == self:
			continue

		var other_body: CharacterBody2D = other as CharacterBody2D
		if other_body == null:
			continue

		# 🔒 Gate: only the lower-id player resolves this pair
		if get_instance_id() > other_body.get_instance_id():
			continue

		# Distance check: are our circles overlapping?
		var offset: Vector2 = other_body.global_position - global_position
		var dist_sq: float = offset.length_squared()
		if dist_sq <= 0.0001:
			continue
		if dist_sq > radius_sum_sq:
			continue  # too far apart; no player-player impact

		# Normal from self -> other
		var n: Vector2 = offset.normalized()

		# Use PRE-move velocities for a clean elastic response
		var v1: Vector2 = _prev_vel
		var v2: Vector2 = other_body._prev_vel

		# Decompose into normal + tangential components
		var v1n: float = v1.dot(n)
		var v2n: float = v2.dot(n)
		var v1t: Vector2 = v1 - v1n * n
		var v2t: Vector2 = v2 - v2n * n

		# Relative speed along the line of centers
		var rel_n: float = v1n - v2n

		# Only resolve if they are moving *toward* each other
		if rel_n <= 0.0:
			continue

		# Ignore tiny bumps
		if rel_n < player_min_shove_speed:
			continue

		# 🎯 Equal-mass elastic collision along n:
		# swap normal components, scaled by shove strength
		var v1n_new: float = v2n * player_shove_strength
		var v2n_new: float = v1n * player_shove_strength

		var new_v1: Vector2 = v1t + v1n_new * n
		var new_v2: Vector2 = v2t + v2n_new * n

		# Apply new velocities to BOTH players
		velocity = new_v1
		other_body.velocity = new_v2

func _on_punch_body_entered(body: Node) -> void:
	if _punch_time_left <= 0.0:
		return
	if body == self:
		return
	if _punch_hit_bodies.has(body):
		return
	_punch_hit_bodies.append(body)

	# Resolve the true recipient (could be the body itself or a parent Player)
	var recipient: Node = _resolve_punch_target(body)
	if recipient == null:
		return
	
	if recipient.has_method("is_invincible") and recipient.is_invincible():
		return
	# Direction already computed from aim/move
	var dir: Vector2 = _punch_dir.normalized()
	if recipient is CharacterBody2D:
		var target_body := recipient as CharacterBody2D

		if target_body.is_on_floor() and dir.y > 0.2:
			dir = Vector2(dir.x * 0.85, -1.0).normalized()

		elif target_body.is_on_wall() and absf(dir.x) > 0.2:
			dir = Vector2(-signf(dir.x), dir.y * 0.85).normalized()

	# --- ONLY the RECIPIENT's pressure scales knockback ---
	var scalar: float = _recipient_knockback_scalar(recipient)
	var kb_speed: float = punch_knockback * scalar
	
	var freeze_time: float = recipient.get_hitstop_from_pressure()

	apply_hitstop(freeze_time)

	if recipient.has_method("apply_hitstop"):
		recipient.apply_hitstop(freeze_time)

	# Apply to the recipient
	if recipient.has_method("apply_knockback"):
		recipient.apply_knockback(dir, kb_speed, punch_knockback_duration)
		# after applying knockback to the recipient:
		if recipient.has_method("mark_recent_hit"):
			recipient.mark_recent_hit(recent_hit_grace_default)
	elif recipient is CharacterBody2D:
		var cb: CharacterBody2D = recipient as CharacterBody2D
		cb.velocity += dir * kb_speed
		# after applying knockback to the recipient:
		if recipient.has_method("mark_recent_hit"):
			recipient.mark_recent_hit(recent_hit_grace_default)

	# Attacker recoil (optional, unchanged)
	velocity -= dir * (kb_speed * 0.18)

	# If you want the drawback to compound, add pressure to the RECIPIENT, not the attacker
	if recipient.has_method("add_pressure"):
		recipient.add_pressure(1)

# Returns a knockback scalar (KNOCKBACK_MIN..KNOCKBACK_MAX) based on the RECIPIENT's pressure.
func _knockback_scalar_from_recipient(recipient: Node) -> float:
	if recipient == null:
		return 1.0

	# 1) If the recipient is a Player (or exposes the method), use their own mapping
	if recipient.has_method("get_knockback_scalar"):
		var s: float = float(recipient.get_knockback_scalar())
		if s > 0.0:
			return s

	# 2) Otherwise compute a ratio and map it linearly to your KNOCKBACK_MIN..MAX
	#    (keeps the same "numbers" feel you already tuned)
	var ratio_found: bool = false
	var r: float = 0.0

	if recipient.has_method("get_pressure_ratio"):
		r = float(recipient.get_pressure_ratio())
		ratio_found = true
	elif recipient.has_method("get_pressure_step"):
		var step_a: int = int(recipient.get_pressure_step())
		r = float(step_a) / float(PRESSURE_MAX)
		ratio_found = true
	else:
		var lvl = recipient.get("pressure_level")
		if lvl != null:
			r = float(int(lvl)) / float(PRESSURE_MAX)
			ratio_found = true
		else:
			var p = recipient.get("pressure")
			if p != null:
				var max_p: float = float(PRESSURE_MAX)
				var mp = recipient.get("max_pressure")
				if mp != null:
					max_p = float(mp)
				if max_p <= 0.0:
					max_p = 1.0
				r = float(p) / max_p
				ratio_found = true

	if ratio_found:
		if r < 0.0:
			r = 0.0
		if r > 1.0:
			r = 1.0
		return lerp(float(KNOCKBACK_MIN), float(KNOCKBACK_MAX), r)

	# 3) Fallback if no pressure data exists on the recipient
	return 1.0

# Find the node we will actually knock back (recipient)
func _resolve_punch_target(n: Node) -> Node:
	var cur: Node = n
	while cur != null:
		if cur.has_method("apply_knockback"):
			return cur
		if cur is CharacterBody2D:
			return cur
		cur = cur.get_parent()
	return null

# Map the RECIPIENT's pressure to a knockback scalar (KNOCKBACK_MIN..KNOCKBACK_MAX)
func _recipient_knockback_scalar(recipient: Node) -> float:
	if recipient == null:
		return 1.0

	# Best: recipient’s own mapping
	if recipient.has_method("get_knockback_scalar"):
		var s: float = float(recipient.get_knockback_scalar())
		if s > 0.0:
			return s

	# Ratios / steps / props
	var have_ratio: bool = false
	var r: float = 0.0

	if recipient.has_method("get_pressure_ratio"):
		r = float(recipient.get_pressure_ratio())
		have_ratio = true
	elif recipient.has_method("get_pressure_step"):
		var step_a: int = int(recipient.get_pressure_step())
		r = float(step_a) / float(PRESSURE_MAX)
		have_ratio = true
	else:
		var lvl = recipient.get("pressure_level")
		if lvl != null:
			r = float(int(lvl)) / float(PRESSURE_MAX)
			have_ratio = true
		else:
			var p = recipient.get("pressure")
			if p != null:
				var max_p: float = float(PRESSURE_MAX)
				var mp = recipient.get("max_pressure")
				if mp != null:
					max_p = float(mp)
				if max_p <= 0.0:
					max_p = 1.0
				r = float(p) / max_p
				have_ratio = true

	if have_ratio:
		if r < 0.0:
			r = 0.0
		if r > 1.0:
			r = 1.0
		return lerp(float(KNOCKBACK_MIN), float(KNOCKBACK_MAX), r)

	return 1.0
	
func get_hitstop_from_pressure() -> float:
	var ratio := get_pressure_ratio()
	return lerpf(hitstop_min, hitstop_max, ratio)
	
func apply_hitstop(seconds: float) -> void:
	_hitstop_time = seconds
	
func is_invincible() -> bool:
	return _punch_iframe_time > 0.0
