extends CharacterBody2D
class_name CombatantNPC

@export var team: String = "ally" # "ally" or "enemy"
@export var max_hp: float = 95.0
@export var move_speed: float = 205.0
@export var respawn_duration: float = 3.0

var is_alive: bool = true
var hp: float = 95.0
var respawn_timer: float = 0.0
var role_id: String = "cyber_skirmisher"
var weapon_id: String = "dual_blasters"
var squad_index: int = 0

var _fire_cd: float = 0.0
var _spawn_shield_timer: float = 0.0
var _ai_timer: float = 0.0
var _strafe_sign: float = 1.0
var _aim_angle: float = 0.0
var _hit_flash: float = 0.0
var _recoil_offset: float = 0.0
var _move_dir: Vector2 = Vector2.ZERO
var _target_node: Node2D = null

# Riot Specialist shield
var _shield_hp: float = 110.0
var _shield_max_hp: float = 110.0
var _shield_regen_delay: float = 0.0

# Cyber Skirmisher evasive bullet-dodge
var _dodge_timer: float = 0.0
var _dodge_cd: float = 0.0
var _dodge_dir: Vector2 = Vector2.ZERO

# Breach Vanguard melee swing visual
var _melee_swing_timer: float = 0.0
var _melee_swing_sign: float = 1.0

var _current_anim: String = ""
var _weapon_base_offset: Vector2 = Vector2(12.0, 2.0)
var _weapon_muzzle_dist: float = 22.0
var _weapon_is_dual: bool = false

var arena: Node2D = null

@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var weapon_pivot: Node2D = $WeaponPivot
@onready var weapon_sprite: Sprite2D = $WeaponPivot/WeaponSprite
@onready var weapon_sprite2: Sprite2D = $WeaponPivot/WeaponSprite2
@onready var collider: CollisionShape2D = $CollisionShape2D


func setup(p_team: String, p_index: int, p_role_id: String, p_arena: Node2D) -> void:
	team = p_team
	squad_index = p_index
	role_id = p_role_id if GameState.ROLES.has(p_role_id) else "cyber_skirmisher"
	weapon_id = GameState.ROLES[role_id]["weapon_id"]
	arena = p_arena
	_ai_timer = randf_range(0.0, 0.16)
	_strafe_sign = 1.0 if randf() < 0.5 else -1.0
	_dodge_cd = randf_range(0.4, 1.4)
	_apply_team_sprite()
	_apply_weapon_visual()
	queue_redraw()


func _ready() -> void:
	hp = max_hp
	_apply_team_sprite()
	_apply_weapon_visual()


func _apply_team_sprite() -> void:
	if not anim_sprite:
		return
	var sprite_key := "ally" if team == "ally" else "enemy"
	anim_sprite.sprite_frames = SpriteFactory.get_character_frames(sprite_key)
	anim_sprite.centered = true
	_current_anim = ""
	_set_anim("idle")


func _set_anim(anim_name: String) -> void:
	if not anim_sprite or _current_anim == anim_name:
		return
	_current_anim = anim_name
	var sprite_key := "ally" if team == "ally" else "enemy"
	var fh := SpriteFactory.get_frame_height(sprite_key, anim_name)
	anim_sprite.offset = Vector2(0.0, -fh * 0.5)
	anim_sprite.play(anim_name)


func _apply_weapon_visual() -> void:
	var wcfg := SpriteFactory.get_weapon_config(weapon_id)
	var tex := SpriteFactory.get_weapon_texture(weapon_id)
	_weapon_base_offset = wcfg["offset"] * 0.9
	_weapon_muzzle_dist = float(wcfg["muzzle_dist"]) * 0.9
	_weapon_is_dual = bool(wcfg["dual"])
	if weapon_sprite and tex:
		weapon_sprite.texture = tex
		var s: float = (float(wcfg["target_w"]) * 0.88) / maxf(float(tex.get_width()), 1.0)
		weapon_sprite.scale = Vector2(s, s)
		weapon_sprite.position = _weapon_base_offset
	if weapon_sprite2 and tex:
		weapon_sprite2.visible = _weapon_is_dual
		if _weapon_is_dual:
			weapon_sprite2.texture = tex
			var s2: float = (float(wcfg["target_w"]) * 0.88) / maxf(float(tex.get_width()), 1.0)
			weapon_sprite2.scale = Vector2(s2, s2)


func set_role(new_role_id: String) -> void:
	if GameState.ROLES.has(new_role_id):
		role_id = new_role_id
		var r: Dictionary = GameState.ROLES[role_id]
		weapon_id = r["weapon_id"]
		if r["has_shield"]:
			_shield_hp = _shield_max_hp
		_apply_weapon_visual()
		queue_redraw()


func is_invulnerable() -> bool:
	return _spawn_shield_timer > 0.0 or _dodge_timer > 0.0 or not is_alive


func try_block_bullet(bullet_dir: Vector2, damage: float) -> bool:
	var r: Dictionary = GameState.get_role_data(role_id)
	if not r["has_shield"] or _shield_hp <= 0.0:
		return false
	var facing := Vector2.RIGHT.rotated(_aim_angle)
	if facing.dot(-bullet_dir.normalized()) >= 0.40:
		_shield_hp = maxf(0.0, _shield_hp - damage * 0.85)
		_shield_regen_delay = 2.8
		return true
	return false


func _physics_process(delta: float) -> void:
	if not is_alive:
		respawn_timer -= delta
		if respawn_timer <= 0.0:
			_respawn()
		return

	if _hit_flash > 0.0:
		_hit_flash -= delta
		if _hit_flash <= 0.0 and anim_sprite and _dodge_timer <= 0.0:
			anim_sprite.modulate = Color.WHITE

	if _fire_cd > 0.0:
		_fire_cd -= delta
	if _spawn_shield_timer > 0.0:
		_spawn_shield_timer -= delta
	if _dodge_cd > 0.0:
		_dodge_cd -= delta
	if _melee_swing_timer > 0.0:
		_melee_swing_timer = maxf(0.0, _melee_swing_timer - delta)
	if _recoil_offset > 0.0:
		_recoil_offset = maxf(0.0, _recoil_offset - delta * 28.0)

	var r: Dictionary = GameState.get_role_data(role_id)
	if r["has_shield"] and _shield_hp < _shield_max_hp:
		if _shield_regen_delay > 0.0:
			_shield_regen_delay -= delta
		else:
			_shield_hp = minf(_shield_max_hp, _shield_hp + 32.0 * delta)

	# Cyber Skirmisher NPC bullet-dodge reflex
	if r["can_dodge"] and _dodge_timer <= 0.0 and _dodge_cd <= 0.0 and arena:
		var bm: BulletManager = arena.get_bullet_manager()
		if bm:
			var threat_dir := bm.find_incoming_threat(global_position, team, 115.0)
			if threat_dir != Vector2.ZERO:
				_dodge_timer = 0.16
				_dodge_cd = randf_range(1.9, 2.8)
				var side := 1.0 if randf() < 0.5 else -1.0
				_dodge_dir = threat_dir.rotated(PI * 0.5 * side).normalized()
				if arena.has_method("get_vfx"):
					arena.get_vfx().spawn_dodge_afterimage(global_position, r["accent"])

	# Throttled AI brain
	_ai_timer -= delta
	if _ai_timer <= 0.0:
		_ai_timer = randf_range(0.12, 0.20)
		_update_ai(r)

	if _dodge_timer > 0.0:
		_dodge_timer = maxf(0.0, _dodge_timer - delta)
		velocity = _dodge_dir * move_speed * 2.5
		if anim_sprite:
			anim_sprite.modulate = Color(0.6, 1.35, 1.55, 0.7) if _dodge_timer > 0.0 else Color.WHITE
	else:
		var spd: float = move_speed * float(r["move_mult"])
		if team == "enemy" and GameState.counter_offensive_active:
			spd *= 1.12
		velocity = _move_dir * spd
	move_and_slide()

	# Update directional facing & idle/run chibi animation
	var facing_left := cos(_aim_angle) < 0.0
	if anim_sprite:
		anim_sprite.flip_h = facing_left
		var speed_mag := velocity.length()
		if speed_mag > 14.0:
			_set_anim("run")
			anim_sprite.speed_scale = clampf(speed_mag / move_speed, 0.7, 1.45)
		else:
			_set_anim("idle")
			anim_sprite.speed_scale = 1.0
	if weapon_pivot:
		var swing_offset := 0.0
		if _melee_swing_timer > 0.0:
			var frac := 1.0 - (_melee_swing_timer / 0.16)
			swing_offset = lerpf(-1.1 * _melee_swing_sign, 1.1 * _melee_swing_sign, frac)
		weapon_pivot.rotation = _aim_angle + swing_offset
	if weapon_sprite:
		weapon_sprite.flip_v = facing_left
		weapon_sprite.position = Vector2(_weapon_base_offset.x - _recoil_offset, -_weapon_base_offset.y if facing_left else _weapon_base_offset.y)
	if weapon_sprite2 and _weapon_is_dual:
		weapon_sprite2.flip_v = facing_left
		weapon_sprite2.position = Vector2(_weapon_base_offset.x - 3.0 - _recoil_offset * 0.6, 7.0 if facing_left else -7.0)

	if r["has_shield"]:
		queue_redraw()


func _update_ai(r: Dictionary) -> void:
	if not arena:
		return
	match role_id:
		"breach_vanguard":
			_ai_breach_vanguard(r)
		"cyber_skirmisher":
			_ai_cyber_skirmisher(r)
		"riot_specialist":
			_ai_riot_specialist(r)
		"rail_marksman":
			_ai_rail_marksman(r)
		_:
			_ai_cyber_skirmisher(r)


func _ai_breach_vanguard(r: Dictionary) -> void:
	# Prioritizes rushing and smashing the objective flag & breakable doors!
	var flag_node = arena.objective_flag
	var attacking_base: bool = (flag_node != null and flag_node.owner_team != team)
	var reach: float = float(r["melee_reach"]) * 0.92

	# Break doors blocking the rush
	var blocking_door = arena.find_blocking_door(global_position, 130.0)
	if blocking_door != null:
		var to_d: Vector2 = blocking_door.global_position - global_position
		_aim_angle = to_d.angle()
		_move_dir = to_d.normalized() if to_d.length() > 62.0 else Vector2.ZERO
		if to_d.length() <= reach + 30.0:
			_try_melee(r)
		return

	if attacking_base and flag_node != null:
		var to_f: Vector2 = flag_node.global_position - global_position
		var dist_f := to_f.length()
		if dist_f <= reach + 34.0:
			_aim_angle = to_f.angle()
			_move_dir = to_f.normalized().rotated(PI * 0.5 * _strafe_sign) * 0.35
			_try_melee(r)
			return
		# Only divert to slash an enemy right in their face while rushing
		var close_enemy = arena.find_nearest_enemy(global_position, team, 115.0)
		if close_enemy != null:
			var to_e: Vector2 = close_enemy.global_position - global_position
			_aim_angle = to_e.angle()
			_move_dir = to_e.normalized()
			if to_e.length() <= reach + 16.0:
				_try_melee(r)
			return
		var waypoint: Vector2 = arena.get_nav_waypoint(global_position, flag_node.global_position)
		_move_dir = (waypoint - global_position).normalized()
		_aim_angle = _move_dir.angle()
	else:
		# Own team holds the flag: rush and intercept attackers near the base
		var enemy = arena.find_nearest_enemy(global_position, team, 540.0)
		if enemy != null:
			var to_e: Vector2 = enemy.global_position - global_position
			_aim_angle = to_e.angle()
			_move_dir = to_e.normalized()
			if to_e.length() <= reach + 18.0:
				_try_melee(r)
		elif flag_node != null:
			var ang := (float(squad_index) / 24.0) * TAU + (Time.get_ticks_msec() * 0.00025)
			var patrol_pos: Vector2 = flag_node.global_position + Vector2.RIGHT.rotated(ang) * 240.0
			var wp: Vector2 = arena.get_nav_waypoint(global_position, patrol_pos)
			var to_w := wp - global_position
			_move_dir = to_w.normalized() if to_w.length() > 32.0 else Vector2.ZERO
			if _move_dir != Vector2.ZERO:
				_aim_angle = _move_dir.angle()


func _ai_cyber_skirmisher(r: Dictionary) -> void:
	# Prioritizes hunting and eliminating enemy fighters!
	var weapon_range: float = float(r["range"]) * 0.88
	var flag_node = arena.objective_flag
	var attacking_base: bool = (flag_node != null and flag_node.owner_team != team)

	var enemy = arena.find_nearest_enemy(global_position, team, 700.0)
	var turret = arena.find_nearest_hostile_turret(global_position, team, weapon_range)
	_target_node = enemy if enemy != null else turret

	if _target_node != null and is_instance_valid(_target_node):
		var to_t := _target_node.global_position - global_position
		var dist := to_t.length()
		_aim_angle = to_t.angle()
		if dist <= weapon_range:
			var tangent := to_t.normalized().rotated(PI * 0.5 * _strafe_sign)
			var push := to_t.normalized() * (0.42 if dist > weapon_range * 0.58 else -0.22)
			_move_dir = (tangent * 0.78 + push).normalized()
			if randf() < 0.12:
				_strafe_sign = -_strafe_sign
			_try_fire(r)
		else:
			var wp: Vector2 = arena.get_nav_waypoint(global_position, _target_node.global_position)
			_move_dir = (wp - global_position).normalized()
		return

	var blocking_door = arena.find_blocking_door(global_position, 150.0)
	if blocking_door != null:
		var to_d: Vector2 = blocking_door.global_position - global_position
		_aim_angle = to_d.angle()
		_move_dir = to_d.normalized() * 0.45 if to_d.length() > 90.0 else Vector2.ZERO
		_try_fire(r)
		return

	var goal_pos: Vector2 = flag_node.global_position if flag_node else Vector2(1600, 1100)
	if not attacking_base:
		var angle := (float(squad_index) / 24.0) * TAU + (Time.get_ticks_msec() * 0.00022)
		goal_pos = goal_pos + Vector2.RIGHT.rotated(angle) * 320.0
	var waypoint: Vector2 = arena.get_nav_waypoint(global_position, goal_pos)
	if attacking_base and flag_node != null and global_position.distance_to(flag_node.global_position) <= weapon_range * 0.85:
		var to_f: Vector2 = flag_node.global_position - global_position
		_aim_angle = to_f.angle()
		_move_dir = to_f.normalized().rotated(PI * 0.5 * _strafe_sign) * 0.6
		_try_fire(r)
	else:
		var to_w := waypoint - global_position
		_move_dir = to_w.normalized() if to_w.length() > 36.0 else Vector2.ZERO
		if _move_dir != Vector2.ZERO:
			_aim_angle = _move_dir.angle()


func _ai_riot_specialist(r: Dictionary) -> void:
	# Protects the flag tightly when captured, or pushes to take over the flag when not captured!
	var weapon_range: float = float(r["range"]) * 0.90
	var flag_node = arena.objective_flag
	var attacking_base: bool = (flag_node != null and flag_node.owner_team != team)
	var flag_pos: Vector2 = flag_node.global_position if flag_node else Vector2(1600, 1100)

	if not attacking_base:
		# GUARD MODE: Hold tight defensive ring around the flag, facing threats with shield forward
		var angle := (float(squad_index) / 24.0) * TAU + (Time.get_ticks_msec() * 0.00010)
		var ring_r := 110.0 + float(squad_index % 3) * 42.0
		var guard_pos := flag_pos + Vector2.RIGHT.rotated(angle) * ring_r
		var waypoint: Vector2 = arena.get_nav_waypoint(global_position, guard_pos)
		var to_guard := waypoint - global_position
		var enemy = arena.find_nearest_enemy(global_position, team, weapon_range + 120.0)
		if enemy != null:
			var to_e: Vector2 = enemy.global_position - global_position
			_aim_angle = to_e.angle() # Keep frontal shield pointed at threat!
			if to_e.length() <= weapon_range:
				_try_fire(r)
			# Stay anchored near guard post while facing enemy
			_move_dir = to_guard.normalized() * 0.85 if to_guard.length() > 45.0 else to_e.normalized().rotated(PI * 0.5 * _strafe_sign) * 0.25
		else:
			if to_guard.length() > 30.0:
				_move_dir = to_guard.normalized()
				_aim_angle = _move_dir.angle()
			else:
				_move_dir = Vector2.ZERO
				_aim_angle = (global_position - flag_pos).angle() # Face outward from flag
	else:
		# PUSH MODE: Advance steadily toward the flag, shielding and clearing doors/enemies in path
		var blocking_door = arena.find_blocking_door(global_position, 145.0)
		var enemy = arena.find_nearest_enemy(global_position, team, weapon_range + 60.0)
		var waypoint: Vector2 = arena.get_nav_waypoint(global_position, flag_pos)
		var dist_f := global_position.distance_to(flag_pos)

		if blocking_door != null:
			var to_d: Vector2 = blocking_door.global_position - global_position
			_aim_angle = to_d.angle()
			_move_dir = to_d.normalized() * 0.55 if to_d.length() > 85.0 else Vector2.ZERO
			_try_fire(r)
		elif enemy != null and global_position.distance_to(enemy.global_position) <= weapon_range:
			var to_e: Vector2 = enemy.global_position - global_position
			_aim_angle = to_e.angle()
			# Slowly push toward flag while firing & shielding
			_move_dir = (waypoint - global_position).normalized() * 0.65
			_try_fire(r)
		elif dist_f <= weapon_range * 0.85 and flag_node != null:
			var to_f := flag_pos - global_position
			_aim_angle = to_f.angle()
			_move_dir = to_f.normalized() * 0.4 if dist_f > 140.0 else Vector2.ZERO
			_try_fire(r)
		else:
			_move_dir = (waypoint - global_position).normalized()
			_aim_angle = _move_dir.angle()


func _ai_rail_marksman(r: Dictionary) -> void:
	# Keeps long distance and picks off enemies from far away!
	var weapon_range: float = float(r["range"]) * 0.90
	var preferred_min: float = 430.0
	var flag_node = arena.objective_flag
	var attacking_base: bool = (flag_node != null and flag_node.owner_team != team)

	var enemy = arena.find_nearest_enemy(global_position, team, 980.0)
	var turret = arena.find_nearest_hostile_turret(global_position, team, weapon_range)
	_target_node = enemy if enemy != null else turret

	if _target_node != null and is_instance_valid(_target_node):
		var to_t := _target_node.global_position - global_position
		var dist := to_t.length()
		_aim_angle = to_t.angle()
		if dist <= weapon_range:
			if dist < preferred_min:
				# Kite backward to maintain safe long-range distance
				var retreat := -to_t.normalized()
				var tangent := to_t.normalized().rotated(PI * 0.5 * _strafe_sign) * 0.45
				_move_dir = (retreat + tangent).normalized()
			else:
				# Hold vantage distance with light strafing
				var tangent := to_t.normalized().rotated(PI * 0.5 * _strafe_sign) * 0.45
				_move_dir = tangent
			if randf() < 0.08:
				_strafe_sign = -_strafe_sign
			_try_fire(r)
		else:
			var wp: Vector2 = arena.get_nav_waypoint(global_position, _target_node.global_position)
			_move_dir = (wp - global_position).normalized()
		return

	var blocking_door = arena.find_blocking_door(global_position, 220.0)
	if blocking_door != null:
		var to_d: Vector2 = blocking_door.global_position - global_position
		_aim_angle = to_d.angle()
		_move_dir = Vector2.ZERO
		_try_fire(r)
		return

	var flag_pos: Vector2 = flag_node.global_position if flag_node else Vector2(1600, 1100)
	var angle := (float(squad_index) / 24.0) * TAU
	var vantage_pos := flag_pos + Vector2.RIGHT.rotated(angle) * 460.0
	var waypoint: Vector2 = arena.get_nav_waypoint(global_position, vantage_pos)
	if attacking_base and flag_node != null and global_position.distance_to(flag_pos) <= weapon_range * 0.85:
		_aim_angle = (flag_pos - global_position).angle()
		_move_dir = Vector2.ZERO
		_try_fire(r)
	else:
		var to_w := waypoint - global_position
		_move_dir = to_w.normalized() if to_w.length() > 40.0 else Vector2.ZERO
		if _move_dir != Vector2.ZERO:
			_aim_angle = _move_dir.angle()


func _try_melee(r: Dictionary) -> void:
	if _fire_cd > 0.0 or not arena:
		return
	_fire_cd = float(r["fire_rate"]) * randf_range(1.25, 1.55)
	_melee_swing_timer = 0.16
	_melee_swing_sign = -_melee_swing_sign
	var reach: float = float(r["melee_reach"]) * 0.90
	var arc_rad: float = float(r["melee_arc"])
	var half_arc: float = arc_rad * 0.5
	var base_dmg: float = float(r["damage"]) * 0.62
	var flag_dmg: float = base_dmg * float(r["flag_damage_mult"])
	var door_dmg: float = base_dmg * float(r["door_damage_mult"])
	var vfx: VFXManager = arena.get_vfx()

	if vfx:
		var col := Color(1.0, 0.30, 0.78) if team == "ally" else Color(1.0, 0.42, 0.16)
		vfx.spawn_melee_slash(global_position, _aim_angle, reach, arc_rad, col)

	var flag_node = arena.objective_flag
	if flag_node and flag_node.owner_team != team:
		var to_f: Vector2 = flag_node.global_position - global_position
		if to_f.length() <= reach + 36.0 and absf(angle_difference(_aim_angle, to_f.angle())) <= half_arc + 0.35:
			flag_node.take_damage(flag_dmg, team, false)
			if vfx:
				vfx.spawn_hit_sparks(flag_node.global_position, r["accent"], 4)

	for d in get_tree().get_nodes_in_group("breakable_doors"):
		if not is_instance_valid(d) or d.is_broken:
			continue
		var to_d: Vector2 = d.global_position - global_position
		if to_d.length() <= reach + 34.0 and absf(angle_difference(_aim_angle, to_d.angle())) <= half_arc + 0.35:
			d.take_damage(door_dmg, team, false)

	for t in arena.get_active_turrets():
		if not is_instance_valid(t) or not t.is_alive or t.owner_team == team:
			continue
		var to_t: Vector2 = t.global_position - global_position
		if to_t.length() <= reach + 24.0 and absf(angle_difference(_aim_angle, to_t.angle())) <= half_arc + 0.25:
			t.take_damage(base_dmg * 1.15, team, false)

	for c in arena.get_active_combatants():
		if not is_instance_valid(c) or not c.is_alive or c.team == team:
			continue
		var to_c: Vector2 = c.global_position - global_position
		if to_c.length() <= reach + 18.0 and absf(angle_difference(_aim_angle, to_c.angle())) <= half_arc + 0.2:
			c.take_damage(base_dmg, false)


func _try_fire(r: Dictionary) -> void:
	if _fire_cd > 0.0 or not arena:
		return
	_fire_cd = float(r["fire_rate"]) * randf_range(1.42, 1.92)
	_recoil_offset = 3.5
	var bm: BulletManager = arena.get_bullet_manager()
	var vfx: VFXManager = arena.get_vfx()
	if not bm:
		return
	var pellets: int = int(r["pellets"])
	var spread: float = float(r["spread"]) + 0.055
	var dmg: float = float(r["damage"]) * 0.62
	var spd: float = float(r["bullet_speed"]) * 0.85
	var rng: float = float(r["range"])
	var pierce: int = int(r["pierce"])
	var fmult: float = float(r["flag_damage_mult"])
	var dmult: float = float(r["door_damage_mult"])
	var muzzle := global_position + Vector2(0, 3.0) + Vector2.RIGHT.rotated(_aim_angle) * _weapon_muzzle_dist
	for _i in range(pellets):
		var ang := _aim_angle + randf_range(-spread, spread)
		bm.spawn_bullet(muzzle, Vector2.RIGHT.rotated(ang), spd, dmg, rng, team, false, pierce, float(r["bullet_len"]), float(r["bullet_width"]), fmult, dmult)
	if vfx:
		var mcol := Color(0.25, 0.95, 1.0) if team == "ally" else Color(1.0, 0.45, 0.16)
		if pierce > 0:
			mcol = Color(1.0, 0.86, 0.24) if team == "ally" else Color(1.0, 0.3, 0.35)
			vfx.spawn_rail_tracer(muzzle, muzzle + Vector2.RIGHT.rotated(_aim_angle) * minf(rng, 520.0), mcol)
		vfx.spawn_muzzle_flash(muzzle, _aim_angle, mcol, 0.85)


func take_damage(amount: float, from_player: bool = false) -> void:
	if not is_alive or is_invulnerable():
		return
	var r: Dictionary = GameState.get_role_data(role_id)
	var final_dmg: float = amount * float(r["damage_taken_mult"])
	hp -= final_dmg
	_hit_flash = 0.08
	if anim_sprite:
		anim_sprite.modulate = Color(2.0, 1.2, 1.2)
	if from_player:
		AudioManager.play_sfx("hit", -10.0, 0.12)
	if hp <= 0.0:
		_die(from_player)


func _die(killed_by_player: bool) -> void:
	is_alive = false
	respawn_timer = respawn_duration
	_dodge_timer = 0.0
	velocity = Vector2.ZERO
	if anim_sprite:
		anim_sprite.visible = false
	if weapon_pivot:
		weapon_pivot.visible = false
	if collider:
		collider.set_deferred("disabled", true)

	if team == "enemy":
		GameState.ally_kills += 1
		if killed_by_player:
			GameState.player_kills += 1
			var gained := GameState.add_coins(GameState.BASE_KILL_REWARD)
			AudioManager.play_sfx("coin", -8.0, 0.1)
			if arena and arena.has_method("get_vfx"):
				var tag := "+%d CR (2X!)" % gained if GameState.get_coin_multiplier() > 1 else "+%d CR" % gained
				arena.get_vfx().spawn_popup(global_position, tag, Color(1.0, 0.86, 0.24))
		else:
			if randf() < 0.35:
				GameState.add_coins(GameState.BASE_ASSIST_REWARD)
	else:
		GameState.enemy_kills += 1

	if arena and arena.has_method("get_vfx"):
		var col := Color(0.25, 0.95, 1.0) if team == "ally" else Color(1.0, 0.42, 0.16)
		arena.get_vfx().spawn_hit_sparks(global_position, col, 8)
	queue_redraw()


func _respawn() -> void:
	is_alive = true
	hp = max_hp
	_shield_hp = _shield_max_hp
	_dodge_timer = 0.0
	_spawn_shield_timer = 0.6
	if arena and arena.has_method("get_respawn_position"):
		global_position = arena.get_respawn_position(team)
	if anim_sprite:
		anim_sprite.visible = true
		anim_sprite.modulate = Color.WHITE
	if weapon_pivot:
		weapon_pivot.visible = true
	if collider:
		collider.set_deferred("disabled", false)
	queue_redraw()


func _draw() -> void:
	if not is_alive:
		return
	var r: Dictionary = GameState.get_role_data(role_id)
	var accent: Color = r["accent"]
	draw_circle(Vector2(0, 15), 11.0, Color(0.0, 0.0, 0.0, 0.32))
	# Subtle role-colored foot arc so roles are readable at a glance
	draw_arc(Vector2(0, 15), 13.0, 0.0, TAU, 16, Color(accent.r, accent.g, accent.b, 0.48), 1.8)

	if r["has_shield"] and _shield_hp > 0.0:
		var scol := Color(0.28, 0.96, 0.65, 0.7) if team == "ally" else Color(1.0, 0.45, 0.18, 0.7)
		draw_arc(Vector2.ZERO, 25.0, _aim_angle - 1.02, _aim_angle + 1.02, 12, scol, 4.5)
