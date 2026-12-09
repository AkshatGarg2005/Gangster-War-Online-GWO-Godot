extends Area2D

@export var speed: float = 1100.0
@export var lifetime: float = 1.2
@export var damage: int = 20
@export var spawn_grace_time: float = 0.04

var direction: Vector2 = Vector2.RIGHT
var shooter: Node = null
var is_enemy_bullet: bool = false

var _has_hit: bool = false
var _age: float = 0.0

func _ready() -> void:
	if is_enemy_bullet:
		modulate = Color(0.2, 1.0, 0.3)
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	get_tree().create_timer(lifetime).timeout.connect(_destroy_bullet)

func _physics_process(delta: float) -> void:
	if _has_hit:
		return
	_age += delta
	position += direction * speed * delta

func _is_self_or_friendly(node: Node) -> bool:
	if node == null:
		return true
	if node == shooter or (shooter != null and shooter.is_ancestor_of(node)):
		return true
	if node.is_in_group("bullets"):
		return true
	if not is_enemy_bullet and node.is_in_group("player"):
		return true
	if is_enemy_bullet and node.is_in_group("enemies"):
		return true
	if _age < spawn_grace_time:
		return true
	return false

func _on_body_entered(body: Node2D) -> void:
	if _is_self_or_friendly(body):
		return
	if body.has_method("take_damage"):
		body.take_damage(damage)
	_destroy_bullet()

func _on_area_entered(area: Area2D) -> void:
	if _is_self_or_friendly(area):
		return
	if area.has_method("take_damage"):
		area.take_damage(damage)
	_destroy_bullet()

func _destroy_bullet() -> void:
	if _has_hit or not is_inside_tree():
		return
	_has_hit = true
	queue_free()
