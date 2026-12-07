extends StaticBody2D
class_name ObjectiveFlag

@export var max_hp: float = 1200.0

var hp: float = 1200.0
var owner_team: String = "enemy"
var _pulse_t: float = 0.0
var _flash_t: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	hp = max_hp
	owner_team = GameState.base_owner
	GameState.flag_max_hp = max_hp
	GameState.report_flag_damage(hp, max_hp, owner_team)
	_apply_team_visual()


func _process(delta: float) -> void:
	_pulse_t += delta * 2.6
	if _flash_t > 0.0:
		_flash_t -= delta
		if _flash_t <= 0.0:
			_apply_team_visual()
	queue_redraw()


func _apply_team_visual() -> void:
	if sprite:
		sprite.modulate = Color(0.55, 1.05, 1.25) if owner_team == "ally" else Color(1.25, 0.58, 0.35)


func take_damage(amount: float, attacker_team: String, is_player: bool = false) -> void:
	if attacker_team == owner_team:
		return
	hp = maxf(0.0, hp - amount)
	_flash_t = 0.09
	if sprite:
		sprite.modulate = Color(2.0, 2.0, 2.0)
	if is_player:
		AudioManager.play_sfx("hit", -8.0, 0.08)
	GameState.report_flag_damage(hp, max_hp, owner_team)

	if hp <= 0.0:
		_flip_owner(attacker_team)


func _flip_owner(new_owner: String) -> void:
	owner_team = new_owner
	hp = max_hp
	_apply_team_visual()
	GameState.capture_base(new_owner)
	AudioManager.play_sfx("capture", -3.0, 0.03)
	if new_owner == "ally":
		AudioManager.play_siren()
	var arena := get_parent()
	if arena and arena.has_method("get_vfx"):
		var vfx: VFXManager = arena.get_vfx()
		if vfx:
			var col := Color(0.2, 0.95, 1.0) if new_owner == "ally" else Color(1.0, 0.4, 0.15)
			vfx.spawn_ring(global_position, 220.0, col, 0.65, 6.0)
			vfx.spawn_smoky_explosion(global_position, 90.0, col)
			vfx.spawn_popup(global_position + Vector2(0, -36), "BASE CAPTURED! 2X COINS!" if new_owner == "ally" else "BASE LOST!", col)


func _draw() -> void:
	var col := Color(0.18, 0.95, 1.0) if owner_team == "ally" else Color(1.0, 0.42, 0.16)
	var pulse_r := 52.0 + sin(_pulse_t) * 6.0
	draw_arc(Vector2.ZERO, pulse_r, 0.0, TAU, 36, Color(col.r, col.g, col.b, 0.55), 3.0)
	draw_arc(Vector2.ZERO, 74.0, 0.0, TAU, 40, Color(col.r, col.g, col.b, 0.22), 2.0)

	# World-space HP bar above flag
	var pct := clampf(hp / max_hp, 0.0, 1.0)
	draw_rect(Rect2(-46, -58, 92, 9), Color(0.04, 0.05, 0.09, 0.92))
	draw_rect(Rect2(-45, -57, 90 * pct, 7), col)
	draw_rect(Rect2(-46, -58, 92, 9), Color(1.0, 1.0, 1.0, 0.4), false, 1.0)
