extends CharacterBody2D

@export var move_speed: float = 680.0
@export var fire_cooldown: float = 0.16
@export var bullet_scene: PackedScene

@export var max_hp: int = 100
@export var respawn_time: float = 3.0
@export var health_bar_visible_time: float = 1.5

@export var muzzle_front_pistol: Vector2 = Vector2(20, -2)
@export var muzzle_back_pistol: Vector2 = Vector2(12, 3)
@export var spread_degrees: float = 5.5
@export var speed_variance: float = 35.0

@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var health_bar: ProgressBar = $HealthBar
@onready var hitbox: CollisionShape2D = get_node_or_null("hitbox")

const ANIM_DEATH := "death"
const ANIM_HIT := "hit"
const ANIM_IDLE := "idle"
const ANIM_SHOOT_IDLE := "shoot_idle"
const ANIM_SHOOT_RIGHT := "shoot_right"
const ANIM_WALK_RIGHT := "walk_right"

const COLOR_HEALTH_GREEN := Color(0.18, 0.85, 0.28)
const COLOR_HEALTH_RED := Color(0.95, 0.18, 0.18)

var current_hp: int = 100
var is_dead: bool = false
var is_hit: bool = false
var can_shoot: bool = true
var is_shooting: bool = false
var facing_left: bool = false
var use_front_pistol: bool = true

var _bar_hide_timer: float = 0.0
var _bar_red_timer: float = 0.0
var _fill_style: StyleBoxFlat
var _bg_style: StyleBoxFlat

func _ready() -> void:
	add_to_group("player")
	current_hp = max_hp
	_setup_health_bar()

func _setup_health_bar() -> void:
	if health_bar == null:
		return

	health_bar.min_value = 0
	health_bar.max_value = max_hp
	health_bar.value = current_hp
	health_bar.show_percentage = false
	health_bar.visible = false

	_bg_style = StyleBoxFlat.new()
	_bg_style.bg_color = Color(0.08, 0.08, 0.08, 0.75)
	_bg_style.set_corner_radius_all(2)

	_fill_style = StyleBoxFlat.new()
	_fill_style.bg_color = COLOR_HEALTH_GREEN
	_fill_style.set_corner_radius_all(2)

	health_bar.add_theme_stylebox_override("background", _bg_style)
	health_bar.add_theme_stylebox_override("fill", _fill_style)

func _physics_process(delta: float) -> void:
	_update_health_bar_timers(delta)

	if is_dead:
		velocity = Vector2.ZERO
		move_and_slide()
		_play_anim(ANIM_DEATH)
		return

	var input_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = input_dir * move_speed
	move_and_slide()

	var mouse_pos := get_global_mouse_position()
	facing_left = mouse_pos.x < global_position.x
	anim_sprite.flip_h = facing_left

	var wants_to_shoot := Input.is_action_pressed("shoot") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if wants_to_shoot and can_shoot:
		_shoot(mouse_pos)

	var is_moving := input_dir.length() > 0.01
	var shooting_now := wants_to_shoot or is_shooting

	if is_hit:
		_play_anim(ANIM_HIT)
	elif shooting_now and is_moving:
		_play_anim(ANIM_SHOOT_RIGHT)
	elif shooting_now:
		_play_anim(ANIM_SHOOT_IDLE)
	elif is_moving:
		_play_anim(ANIM_WALK_RIGHT)
	else:
		_play_anim(ANIM_IDLE)

func _update_health_bar_timers(delta: float) -> void:
	if health_bar == null or not health_bar.visible:
		return

	if _bar_red_timer > 0.0:
		_bar_red_timer -= delta
		if _bar_red_timer <= 0.0 and _fill_style != null:
			_fill_style.bg_color = COLOR_HEALTH_GREEN

	if _bar_hide_timer > 0.0:
		_bar_hide_timer -= delta
		if _bar_hide_timer <= 0.0:
			health_bar.visible = false

func _shoot(target_pos: Vector2) -> void:
	can_shoot = false
	is_shooting = true

	var active_anim := ANIM_SHOOT_RIGHT if velocity.length() > 1.0 else ANIM_SHOOT_IDLE
	_play_anim(active_anim)

	if bullet_scene != null:
		var active_offset := muzzle_front_pistol if use_front_pistol else muzzle_back_pistol
		use_front_pistol = not use_front_pistol

		var dir_x := -1.0 if facing_left else 1.0
		var spawn_pos := global_position + Vector2(active_offset.x * dir_x, active_offset.y)
		var base_dir := (target_pos - spawn_pos).normalized()

		var spread_rad := deg_to_rad(randf_range(-spread_degrees, spread_degrees))
		var final_dir := base_dir.rotated(spread_rad)

		var bullet := bullet_scene.instantiate()
		if "shooter" in bullet:
			bullet.shooter = self
		bullet.global_position = spawn_pos
		bullet.rotation = final_dir.angle()
		if "direction" in bullet:
			bullet.direction = final_dir
		if "speed" in bullet:
			bullet.speed += randf_range(-speed_variance, speed_variance)

		get_tree().current_scene.add_child(bullet)

	await get_tree().create_timer(fire_cooldown).timeout
	is_shooting = false
	can_shoot = true

func take_damage(amount: int = 25) -> void:
	if is_dead or is_hit:
		return

	current_hp = clamp(current_hp - amount, 0, max_hp)

	if health_bar != null:
		health_bar.value = current_hp
		health_bar.visible = true
		_bar_hide_timer = health_bar_visible_time
		_bar_red_timer = 0.25
		if _fill_style != null:
			_fill_style.bg_color = COLOR_HEALTH_RED

	if current_hp <= 0:
		die()
		return

	is_hit = true
	_play_anim(ANIM_HIT)
	await get_tree().create_timer(0.18).timeout
	is_hit = false

func die() -> void:
	if is_dead:
		return
	is_dead = true
	is_shooting = false
	is_hit = false
	velocity = Vector2.ZERO
	if hitbox != null:
		hitbox.set_deferred("disabled", true)
	if health_bar != null:
		health_bar.visible = false
	_play_anim(ANIM_DEATH)

	await get_tree().create_timer(respawn_time).timeout
	respawn()

func respawn() -> void:
	var spawn_marker := get_tree().current_scene.find_child("player_spawn", true, false)
	if spawn_marker == null:
		spawn_marker = get_tree().current_scene.find_child("player spawn", true, false)

	if spawn_marker is Node2D:
		global_position = spawn_marker.global_position
	else:
		global_position = Vector2.ZERO

	current_hp = max_hp
	is_dead = false
	is_hit = false
	is_shooting = false
	can_shoot = true

	if hitbox != null:
		hitbox.set_deferred("disabled", false)
	if health_bar != null:
		health_bar.value = current_hp
		health_bar.visible = false
		if _fill_style != null:
			_fill_style.bg_color = COLOR_HEALTH_GREEN

	_play_anim(ANIM_IDLE)

func _play_anim(anim_name: String) -> void:
	if anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation(anim_name):
		if anim_sprite.animation != anim_name:
			anim_sprite.play(anim_name)
