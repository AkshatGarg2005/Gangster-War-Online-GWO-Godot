extends CharacterBody2D

@export var speed: float = 400.0
@export var max_health: int = 100
@export var bullet_scene: PackedScene
@export var fire_rate: float = 0.2

var health: int = max_health
var can_shoot: bool = true

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var health_bar: ProgressBar = $HealthBar

func _ready() -> void:
	health_bar.max_value = max_health
	health_bar.value = health

func _physics_process(_delta: float) -> void:
	var dir = Input.get_vector("left", "right", "up", "down")
	velocity = dir * speed
	move_and_slide()

	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and can_shoot:
		shoot()

	if Input.is_action_just_pressed("ui_accept"):
		take_damage(10)

	if dir == Vector2.ZERO:
		anim.stop()
		anim.frame = 0
		return

	if abs(dir.x) > abs(dir.y):
		anim.play("walk_left")
		anim.flip_h = dir.x > 0
	else:
		anim.flip_h = false
		if dir.y > 0:
			anim.play("walk_down")
		else:
			anim.play("walk_up")

func shoot() -> void:
	if bullet_scene == null:
		return
	can_shoot = false

	var bullet = bullet_scene.instantiate()
	var aim_dir = (get_global_mouse_position() - global_position).normalized()
	bullet.global_position = global_position + aim_dir * 30.0
	bullet.direction = aim_dir
	bullet.rotation = aim_dir.angle()
	get_tree().current_scene.add_child(bullet)

	await get_tree().create_timer(fire_rate).timeout
	can_shoot = true

func take_damage(amount: int) -> void:
	health = clamp(health - amount, 0, max_health)
	health_bar.value = health
	if health == 0:
		queue_free()
