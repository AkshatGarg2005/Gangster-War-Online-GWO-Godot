extends StaticBody2D
class_name AutoTurret

@export var max_hp: float = 65.0
@export var fire_range: float = 430.0
@export var fire_interval: float = 0.42
@export var bullet_damage: float = 12.0
@export var respawn_time: float = 26.0

var hp: float = 65.0
var is_alive: bool = true
var owner_team: String = "enemy"
var _fire_cd: float = 0.0
var _respawn_timer: float = 0.0
var _flash_timer: float = 0.0
var _aim_angle: float = 0.0

@onready var gun_sprite: Sprite2D = $GunSprite
@onready var collider: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	hp = max_hp
	owner_team = GameState.base_owner
	add_to_group("auto_turrets")
	_apply_team_tint()


func set_owner_team(new_team: String, revive: bool = true) -> void:
	owner_team = new_team
	if revive:
		_revive()
	else:
		_apply_team_tint()


func _apply_team_tint() -> void:
	if gun_sprite:
		gun_sprite.modulate = Color(0.65, 1.0, 1.15) if owner_team == "ally" else Color(1.15, 0.78, 0.68)


func _physics_process(delta: float) -> void:
	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			_apply_team_tint()

	if not is_alive:
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			_revive()
		return

	_fire_cd -= delta
	if _fire_cd > 0.0:
		return

	var arena := get_parent()
	if not arena or not arena.has_method("find_nearest_enemy"):
		return
	var target = arena.find_nearest_enemy(global_position, owner_team, fire_range)
	if target == null:
		return

	var to_target: Vector2 = target.global_position - global_position
	_aim_angle = to_target.angle()
	if gun_sprite:
		gun_sprite.rotation = _aim_angle

	# Verify line of sight
	var space_state := get_world_2d().direct_space_state
	var q := PhysicsRayQueryParameters2D.create(global_position + Vector2.RIGHT.rotated(_aim_angle) * 24.0, target.global_position, 1)
	var hit := space_state.intersect_ray(q)
	if not hit.is_empty():
		return

	_fire_cd = fire_interval
	var bm: BulletManager = arena.get_bullet_manager()
	var vfx: VFXManager = arena.get_vfx()
	var muzzle := global_position + Vector2.RIGHT.rotated(_aim_angle) * 26.0
	if bm:
		bm.spawn_bullet(muzzle, Vector2.RIGHT.rotated(_aim_angle), 740.0, bullet_damage, fire_range + 40.0, owner_team, false, 0, 14.0, 2.8)
	if vfx:
		var col := Color(0.25, 0.95, 1.0) if owner_team == "ally" else Color(1.0, 0.45, 0.18)
		vfx.spawn_muzzle_flash(muzzle, _aim_angle, col, 0.9)


func take_damage(amount: float, _attacker_team: String = "", is_player: bool = false) -> void:
	if not is_alive:
		return
	hp -= amount
	_flash_timer = 0.08
	if gun_sprite:
		gun_sprite.modulate = Color(2.0, 1.5, 1.5)
	if is_player:
		AudioManager.play_sfx("hit", -10.0, 0.1)
	queue_redraw()
	if hp <= 0.0:
		_detonate(is_player)


func _detonate(is_player: bool) -> void:
	is_alive = false
	hp = 0.0
	_respawn_timer = respawn_time
	if gun_sprite:
		gun_sprite.visible = false
	if collider:
		collider.set_deferred("disabled", true)
	AudioManager.play_sfx("explosion", -3.0, 0.12)
	var arena := get_parent()
	if arena and arena.has_method("get_vfx"):
		var vfx: VFXManager = arena.get_vfx()
		if vfx:
			vfx.spawn_smoky_explosion(global_position, 78.0, Color(1.0, 0.48, 0.15))
			if is_player and owner_team == "enemy":
				var gained := GameState.add_coins(GameState.TURRET_KILL_REWARD)
				AudioManager.play_sfx("coin", -7.0, 0.08)
				vfx.spawn_popup(global_position, "+%d CR (TURRET)" % gained, Color(1.0, 0.85, 0.25))
	queue_redraw()


func _revive() -> void:
	is_alive = true
	hp = max_hp
	if gun_sprite:
		gun_sprite.visible = true
	if collider:
		collider.set_deferred("disabled", false)
	_apply_team_tint()
	queue_redraw()


func _draw() -> void:
	# Base pad ring
	var ring_col := Color(0.18, 0.9, 1.0, 0.6) if owner_team == "ally" else Color(1.0, 0.35, 0.15, 0.6)
	if not is_alive:
		draw_circle(Vector2.ZERO, 18.0, Color(0.08, 0.08, 0.1, 0.8))
		draw_arc(Vector2.ZERO, 18.0, 0.0, TAU, 16, Color(0.35, 0.35, 0.4, 0.5), 2.0)
		return
	draw_circle(Vector2.ZERO, 22.0, Color(0.1, 0.12, 0.16, 0.9))
	draw_arc(Vector2.ZERO, 22.0, 0.0, TAU, 20, ring_col, 2.5)
	if hp < max_hp:
		var pct := clampf(hp / max_hp, 0.0, 1.0)
		draw_rect(Rect2(-20, -32, 40, 5), Color(0.04, 0.05, 0.08, 0.9))
		draw_rect(Rect2(-19, -31, 38 * pct, 3), Color(1.0, 0.4, 0.2))
