extends CharacterBody2D

enum State { IDLE, IN_RANGE, CHASING, RETURNING }

@export var speed: float = 600.0
@export var fire_rate: float = 0.16
@export var max_hp: int = 100
@export var respawn_time: float = 3.0
@export var chase_duration: float = 3.0
@export var health_bar_visible_time: float = 1.5
@export var bullet_scene: PackedScene = preload("res://scenes/bullet.tscn")

# Dodge settings
@export var dodge_detect_radius: float = 240.0
@export var dodge_duration: float = 0.2
@export var dodge_cooldown: float = 0.45

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var hp_bar: ProgressBar = $HealthBar
@onready var muzzle: Marker2D = $Muzzle
@onready var shoot_timer: Timer = $ShootTimer
@onready var hitbox: CollisionShape2D = get_node_or_null("hitbox")
@onready var range_node: Node = get_node_or_null("range")
@onready var nav_agent: NavigationAgent2D = get_node_or_null("NavigationAgent2D")

const COLOR_HEALTH_GREEN := Color(0.18, 0.85, 0.28)
const COLOR_HEALTH_RED := Color(0.95, 0.18, 0.18)

var hp: int = 100
var player: Node2D = null
var is_dead: bool = false
var is_shooting: bool = false
var player_in_range: bool = false
var state: State = State.IDLE

var _initial_pos: Vector2
var _fallback_range_radius: float = 0.0
var _was_in_range: bool = false
var _chase_timer: float = 0.0

var _dodge_dir: Vector2 = Vector2.ZERO
var _dodge_timer: float = 0.0
var _dodge_cd_timer: float = 0.0

var _bar_hide_timer: float = 0.0
var _bar_red_timer: float = 0.0
var _fill_style: StyleBoxFlat
var _bg_style: StyleBoxFlat

func _ready() -> void:
	add_to_group("enemies")
	_initial_pos = global_position
	hp = max_hp
	_setup_health_bar()
	_setup_range()
	shoot_timer.wait_time = fire_rate
	shoot_timer.timeout.connect(_on_shoot_timer_timeout)
	anim.animation_finished.connect(_on_anim_finished)

func _setup_range() -> void:
	if range_node is Area2D:
		range_node.body_entered.connect(_on_range_body_entered)
		range_node.body_exited.connect(_on_range_body_exited)
	elif range_node is CollisionShape2D:
		range_node.disabled = true
		if range_node.shape is CircleShape2D:
			_fallback_range_radius = range_node.shape.radius
		elif range_node.shape is RectangleShape2D:
			_fallback_range_radius = range_node.shape.size.length() * 0.5

func _on_range_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player = body
		player_in_range = true

func _on_range_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_range = false

func _get_spawn_position() -> Vector2:
	var spawn_marker := get_tree().current_scene.find_child("ranger_spawn", true, false)
	if spawn_marker is Node2D:
		return spawn_marker.global_position
	return _initial_pos

func _setup_health_bar() -> void:
	if hp_bar == null:
		return

	hp_bar.min_value = 0
	hp_bar.max_value = max_hp
	hp_bar.value = hp
	hp_bar.show_percentage = false
	hp_bar.visible = false

	_bg_style = StyleBoxFlat.new()
	_bg_style.bg_color = Color(0.08, 0.08, 0.08, 0.75)
	_bg_style.set_corner_radius_all(2)

	_fill_style = StyleBoxFlat.new()
	_fill_style.bg_color = COLOR_HEALTH_GREEN
	_fill_style.set_corner_radius_all(2)

	hp_bar.add_theme_stylebox_override("background", _bg_style)
	hp_bar.add_theme_stylebox_override("fill", _fill_style)

func _physics_process(delta: float) -> void:
	_update_health_bar_timers(delta)

	if is_dead:
		return

	if player == null:
		player = get_tree().get_first_node_in_group("player")
		if player == null:
			return

	# Fallback distance check if "range" is a CollisionShape2D instead of an Area2D
	if _fallback_range_radius > 0.0:
		player_in_range = global_position.distance_to(player.global_position) <= _fallback_range_radius

	# State transitions based on "range"
	if player_in_range:
		state = State.IN_RANGE
		_chase_timer = 0.0
	elif _was_in_range and not player_in_range:
		# Player just left "range" -> stop shooting and chase for 3 seconds
		state = State.CHASING
		_chase_timer = chase_duration
		shoot_timer.stop()

	_was_in_range = player_in_range

	# Dodge timers
	if _dodge_cd_timer > 0.0:
		_dodge_cd_timer -= delta

	# Movement & shooting by state
	match state:
		State.IN_RANGE:
			if _has_line_of_sight():
				velocity = Vector2.ZERO
				_face_target(player.global_position)
				if shoot_timer.is_stopped():
					shoot_timer.start()
			else:
				shoot_timer.stop()
				_move_along_path(player.global_position)

		State.CHASING:
			shoot_timer.stop()
			_chase_timer -= delta
			_move_along_path(player.global_position)

			if _chase_timer <= 0.0:
				state = State.RETURNING

		State.RETURNING:
			shoot_timer.stop()
			var spawn_pos := _get_spawn_position()
			if global_position.distance_to(spawn_pos) <= 15.0:
				global_position = spawn_pos
				velocity = Vector2.ZERO
				state = State.IDLE
			else:
				_move_along_path(spawn_pos)

		State.IDLE:
			shoot_timer.stop()
			velocity = Vector2.ZERO

	# Bullet dodging overrides movement briefly
	if _dodge_timer > 0.0:
		_dodge_timer -= delta
		velocity = _dodge_dir * speed
	elif _dodge_cd_timer <= 0.0:
		_try_dodge_bullet()

	move_and_slide()

	# Animations
	if velocity.length() > 1.0:
		if not is_shooting:
			anim.play("run")
	else:
		if not is_shooting:
			anim.play("idle")

func _has_line_of_sight() -> bool:
	if player == null:
		return false

	var space_state := get_world_2d().direct_space_state
	var query := PhysicsRayQueryParameters2D.create(muzzle.global_position, player.global_position)
	query.exclude = [get_rid()]
	query.collide_with_areas = false
	query.collide_with_bodies = true

	var result := space_state.intersect_ray(query)
	if result.is_empty():
		return true
	return result.collider == player

func _move_along_path(target_pos: Vector2) -> void:
	if nav_agent != null:
		nav_agent.target_position = target_pos
		if nav_agent.is_navigation_finished():
			velocity = Vector2.ZERO
			return
		var next_point := nav_agent.get_next_path_position()
		var dir := (next_point - global_position).normalized()
		velocity = dir * speed
		_face_target(next_point)
	else:
		var to_target := target_pos - global_position
		if to_target.length() > 10.0:
			velocity = to_target.normalized() * speed
			_face_target(target_pos)
		else:
			velocity = Vector2.ZERO

func _face_target(target_pos: Vector2) -> void:
	var facing_left := target_pos.x < global_position.x
	anim.flip_h = facing_left
	muzzle.position.x = -abs(muzzle.position.x) if facing_left else abs(muzzle.position.x)

func _try_dodge_bullet() -> void:
	for node in get_tree().get_nodes_in_group("bullets"):
		if not (node is Node2D):
			continue
		if "is_enemy_bullet" in node and node.is_enemy_bullet:
			continue

		var to_ranger: Vector2 = global_position - node.global_position
		var dist: float = to_ranger.length()
		if dist > dodge_detect_radius or dist < 1.0:
			continue

		var bullet_dir: Vector2 = node.direction.normalized() if "direction" in node else Vector2.RIGHT
		var alignment: float = bullet_dir.dot(to_ranger / dist)

		if alignment > 0.75:
			var perp := Vector2(-bullet_dir.y, bullet_dir.x)
			var side := 1.0 if perp.dot(to_ranger) >= 0.0 else -1.0
			_dodge_dir = perp * side
			_dodge_timer = dodge_duration
			_dodge_cd_timer = dodge_cooldown
			velocity = _dodge_dir * speed
			return

func _update_health_bar_timers(delta: float) -> void:
	if hp_bar == null or not hp_bar.visible:
		return

	if _bar_red_timer > 0.0:
		_bar_red_timer -= delta
		if _bar_red_timer <= 0.0 and _fill_style != null:
			_fill_style.bg_color = COLOR_HEALTH_GREEN

	if _bar_hide_timer > 0.0:
		_bar_hide_timer -= delta
		if _bar_hide_timer <= 0.0:
			hp_bar.visible = false

func _on_shoot_timer_timeout() -> void:
	if is_dead or player == null or state != State.IN_RANGE or not _has_line_of_sight():
		return

	is_shooting = true
	if velocity.length() > 1.0:
		anim.play("run_shoot")
	else:
		anim.play("shoot")

	if bullet_scene:
		var b = bullet_scene.instantiate()
		var dir = (player.global_position - muzzle.global_position).normalized()
		b.shooter = self
		b.is_enemy_bullet = true
		b.direction = dir
		b.rotation = dir.angle()
		b.global_position = muzzle.global_position
		b.modulate = Color("#22ff49")
		get_tree().current_scene.add_child(b)

func take_damage(amount: int = 25) -> void:
	if is_dead:
		return

	hp = clamp(hp - amount, 0, max_hp)

	if hp_bar != null:
		hp_bar.value = hp
		hp_bar.visible = true
		_bar_hide_timer = health_bar_visible_time
		_bar_red_timer = 0.25
		if _fill_style != null:
			_fill_style.bg_color = COLOR_HEALTH_RED

	if hp <= 0:
		die()
	else:
		anim.play("hurt")

func die() -> void:
	if is_dead:
		return
	is_dead = true
	is_shooting = false
	_dodge_timer = 0.0
	_chase_timer = 0.0
	state = State.IDLE
	velocity = Vector2.ZERO
	shoot_timer.stop()
	if hitbox != null:
		hitbox.set_deferred("disabled", true)
	if has_node("CollisionShape2D"):
		$CollisionShape2D.set_deferred("disabled", true)
	if hp_bar != null:
		hp_bar.visible = false
	anim.play("death")

	await get_tree().create_timer(respawn_time).timeout
	respawn()

func respawn() -> void:
	global_position = _get_spawn_position()
	hp = max_hp
	is_dead = false
	is_shooting = false
	player_in_range = false
	_was_in_range = false
	state = State.IDLE
	_chase_timer = 0.0
	_dodge_timer = 0.0
	_dodge_cd_timer = 0.0

	if hitbox != null:
		hitbox.set_deferred("disabled", false)
	if has_node("CollisionShape2D"):
		$CollisionShape2D.set_deferred("disabled", false)
	if hp_bar != null:
		hp_bar.value = hp
		hp_bar.visible = false
		if _fill_style != null:
			_fill_style.bg_color = COLOR_HEALTH_GREEN

	anim.play("idle")

func _on_anim_finished() -> void:
	if anim.animation == "shoot" or anim.animation == "run_shoot":
		is_shooting = false
