extends CharacterBody2D

@export var speed: float = 680.0
@export var detect_range: float = 450.0
@export var stop_range: float = 220.0
@export var fire_rate: float = 0.5
@export var max_hp: int = 4
@export var bullet_scene: PackedScene = preload("res://scenes/bullet.tscn")

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var hp_bar: ProgressBar = $HealthBar
@onready var muzzle: Marker2D = $Muzzle
@onready var shoot_timer: Timer = $ShootTimer

var hp: int
var player: Node2D = null
var is_dead: bool = false
var is_shooting: bool = false

func _ready() -> void:
	add_to_group("enemies")
	hp = max_hp
	hp_bar.max_value = max_hp
	hp_bar.value = hp
	shoot_timer.wait_time = fire_rate
	shoot_timer.timeout.connect(_on_shoot_timer_timeout)
	anim.animation_finished.connect(_on_anim_finished)

func _physics_process(_delta: float) -> void:
	if is_dead:
		return

	if player == null:
		player = get_tree().get_first_node_in_group("player")
		return

	var to_player = player.global_position - global_position
	var dist = to_player.length()

	if dist <= detect_range:
		var facing_left = to_player.x < 0
		anim.flip_h = facing_left
		muzzle.position.x = -abs(muzzle.position.x) if facing_left else abs(muzzle.position.x)

		if dist > stop_range:
			velocity = to_player.normalized() * speed
			if not is_shooting:
				anim.play("run")
		else:
			velocity = Vector2.ZERO
			if not is_shooting:
				anim.play("idle")

		if shoot_timer.is_stopped():
			shoot_timer.start()
	else:
		velocity = Vector2.ZERO
		shoot_timer.stop()
		if not is_shooting:
			anim.play("idle")

	move_and_slide()

func _on_shoot_timer_timeout() -> void:
	if is_dead or player == null:
		return

	is_shooting = true
	if velocity.length() > 0:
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

func take_damage(amount: int) -> void:
	if is_dead:
		return

	hp -= amount
	hp_bar.value = hp

	if hp <= 0:
		die()
	else:
		anim.play("hurt")

func die() -> void:
	is_dead = true
	velocity = Vector2.ZERO
	shoot_timer.stop()
	$CollisionShape2D.set_deferred("disabled", true)
	anim.play("death")

func _on_anim_finished() -> void:
	if anim.animation == "shoot" or anim.animation == "run_shoot":
		is_shooting = false
	elif anim.animation == "death":
		queue_free()
