extends StaticBody2D
class_name BreakableDoor

@export var max_hp: float = 220.0
@export var rebuild_time: float = 34.0

var hp: float = 220.0
var is_broken: bool = false
var _rebuild_timer: float = 0.0
var _flash_timer: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var collider: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	hp = max_hp
	add_to_group("breakable_doors")


func _process(delta: float) -> void:
	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0 and sprite:
			sprite.modulate = Color.WHITE
	if is_broken:
		_rebuild_timer -= delta
		if _rebuild_timer <= 0.0:
			restore_door()


func take_damage(amount: float, _team: String = "", is_player: bool = false) -> void:
	if is_broken:
		return
	hp -= amount
	_flash_timer = 0.08
	if sprite:
		sprite.modulate = Color(1.6, 1.2, 0.9)
	if is_player:
		AudioManager.play_sfx("hit", -10.0, 0.12)
	queue_redraw()
	if hp <= 0.0:
		_break_door(is_player)


func _break_door(is_player: bool) -> void:
	is_broken = true
	hp = 0.0
	_rebuild_timer = rebuild_time
	if sprite:
		sprite.visible = false
	if collider:
		collider.set_deferred("disabled", true)
	AudioManager.play_sfx("explosion", -4.0, 0.1)
	var arena := get_parent()
	if arena and arena.has_method("get_vfx"):
		var vfx: VFXManager = arena.get_vfx()
		if vfx:
			vfx.spawn_smoky_explosion(global_position, 72.0, Color(1.0, 0.65, 0.18))
			if is_player:
				vfx.spawn_popup(global_position, "DOOR BREACHED!", Color(1.0, 0.85, 0.25))
	queue_redraw()


func restore_door() -> void:
	is_broken = false
	hp = max_hp
	if sprite:
		sprite.visible = true
		sprite.modulate = Color.WHITE
	if collider:
		collider.set_deferred("disabled", false)
	queue_redraw()


func _draw() -> void:
	if is_broken:
		# Draw scorched doorway marks on ground
		draw_rect(Rect2(-42, -16, 84, 32), Color(0.06, 0.07, 0.09, 0.55))
		return
	if hp < max_hp:
		var pct := clampf(hp / max_hp, 0.0, 1.0)
		draw_rect(Rect2(-32, -32, 64, 6), Color(0.05, 0.06, 0.1, 0.85))
		draw_rect(Rect2(-31, -31, 62 * pct, 4), Color(1.0, 0.72, 0.2))
