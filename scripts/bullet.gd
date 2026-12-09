extends Area2D

@export var speed: float = 1100.0
@export var lifetime: float = 1.2
@export var damage: int = 25
@export var spawn_grace_time: float = 0.04

var direction: Vector2 = Vector2.RIGHT
var shooter: Node = null
var is_enemy_bullet: bool = false

var _has_hit: bool = false
var _age: float = 0.0

func _ready() -> void:
	add_to_group("bullets")
	body_shape_entered.connect(_on_body_shape_entered)
	area_shape_entered.connect(_on_area_shape_entered)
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

func _get_hit_shape_node(collider: CollisionObject2D, shape_index: int) -> Node:
	var owner_id := collider.shape_find_owner(shape_index)
	return collider.shape_owner_get_owner(owner_id)

func _handle_hit(collider: Node, shape_index: int, is_area: bool) -> void:
	if _is_self_or_friendly(collider):
		return

	var target: Node = null
	if collider.has_method("take_damage"):
		target = collider
	elif collider.get_parent() != null and collider.get_parent().has_method("take_damage"):
		target = collider.get_parent()

	if target != null:
		if collider is CollisionObject2D:
			var hit_shape := _get_hit_shape_node(collider, shape_index)
			if hit_shape == null or hit_shape.name != "hitbox":
				return
		target.take_damage(damage)
		_destroy_bullet()
	elif not is_area:
		# Hit a solid wall or non-damageable physics body
		_destroy_bullet()

func _on_body_shape_entered(_body_rid: RID, body: Node2D, body_shape_index: int, _local_shape_index: int) -> void:
	_handle_hit(body, body_shape_index, false)

func _on_area_shape_entered(_area_rid: RID, area: Area2D, area_shape_index: int, _local_shape_index: int) -> void:
	_handle_hit(area, area_shape_index, true)

func _destroy_bullet() -> void:
	if _has_hit or not is_inside_tree():
		return
	_has_hit = true
	queue_free()
