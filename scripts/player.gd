extends CharacterBody2D
class_name Player

@export var max_hp: float = 150.0
@export var move_speed: float = 275.0
@export var respawn_duration: float = 3.0

var team: String = "ally"
var is_alive: bool = true
var hp: float = 150.0
var respawn_timer: float = 0.0

var role_id: String = "cyber_skirmisher"
var weapon_id: String = "dual_blasters"
var ammo: int = 28
var is_reloading: bool = false
var reload_timer: float = 0.0
var fire_cd: float = 0.0
var _dual_toggle: int = 1
var _spawn_shield_timer: float = 0.0

# Cyber Skirmisher bullet-dodge dash
const DODGE_DURATION := 0.18
const DODGE_COOLDOWN := 1.05
var dodge_timer: float = 0.0
var dodge_cd: float = 0.0
var _dodge_dir: Vector2 = Vector2.RIGHT
var _dodge_afterimage_accum: float = 0.0

# Breach Vanguard melee swing animation
var _melee_swing_timer: float = 0.0
var _melee_swing_sign: float = 1.0

# Directional energy shield (Riot Specialist passive)
var shield_hp: float = 150.0
var shield_max_hp: float = 150.0
var _shield_regen_delay: float = 0.0
var _shield_broken: bool = false

# Visual feedback & animation
var _hit_flash: float = 0.0
var _shake_amount: float = 0.0
var _aim_angle: float = 0.0
var _recoil_offset: float = 0.0
var _current_anim: String = ""
var _weapon_base_offset: Vector2 = Vector2(13.0, 2.0)
var _weapon_muzzle_dist: float = 24.0
var _weapon_is_dual: bool = true

var arena: Node2D = null

@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var weapon_pivot: Node2D = $WeaponPivot
@onready var weapon_sprite: Sprite2D = $WeaponPivot/WeaponSprite
@onready var weapon_sprite2: Sprite2D = $WeaponPivot/WeaponSprite2
@onready var collider: CollisionShape2D = $CollisionShape2D
@onready var camera: Camera2D = $Camera2D


func _ready() -> void:
	hp = max_hp
	if anim_sprite:
		anim_sprite.sprite_frames = SpriteFactory.get_character_frames("player")
		anim_sprite.centered = true
		_set_anim("idle")
	equip_role(GameState.player_role)
	if not GameState.role_changed.is_connected(equip_role):
		GameState.role_changed.connect(equip_role)


func _exit_tree() -> void:
	if GameState.role_changed.is_connected(equip_role):
		GameState.role_changed.disconnect(equip_role)


func _set_anim(anim_name: String) -> void:
	if not anim_sprite or _current_anim == anim_name:
		return
	_current_anim = anim_name
	var fh := SpriteFactory.get_frame_height("player", anim_name)
	anim_sprite.offset = Vector2(0.0, -fh * 0.5)
	anim_sprite.play(anim_name)


func equip_role(new_role_id: String) -> void:
	if not GameState.ROLES.has(new_role_id):
		return
	role_id = new_role_id
	var r: Dictionary = GameState.ROLES[role_id]
	weapon_id = r["weapon_id"]
	ammo = int(r["mag_size"])
	is_reloading = false
	reload_timer = 0.0
	fire_cd = 0.0
	dodge_timer = 0.0
	dodge_cd = 0.0
	_melee_swing_timer = 0.0
	if r["has_shield"]:
		shield_hp = shield_max_hp
		_shield_broken = false
	_apply_weapon_visual()
	queue_redraw()


func _apply_weapon_visual() -> void:
	var wcfg := SpriteFactory.get_weapon_config(weapon_id)
	var tex := SpriteFactory.get_weapon_texture(weapon_id)
	_weapon_base_offset = wcfg["offset"]
	_weapon_muzzle_dist = float(wcfg["muzzle_dist"])
	_weapon_is_dual = bool(wcfg["dual"])
	if weapon_sprite and tex:
		weapon_sprite.texture = tex
		var s: float = float(wcfg["target_w"]) / maxf(float(tex.get_width()), 1.0)
		weapon_sprite.scale = Vector2(s, s)
		weapon_sprite.position = _weapon_base_offset
	if weapon_sprite2 and tex:
		weapon_sprite2.visible = _weapon_is_dual
		if _weapon_is_dual:
			weapon_sprite2.texture = tex
			var s2: float = float(wcfg["target_w"]) / maxf(float(tex.get_width()), 1.0)
			weapon_sprite2.scale = Vector2(s2, s2)


func is_invulnerable() -> bool:
	return _spawn_shield_timer > 0.0 or dodge_timer > 0.0 or not is_alive


func try_block_bullet(bullet_dir: Vector2, damage: float) -> bool:
	var r: Dictionary = GameState.get_role_data(role_id)
	if not r["has_shield"] or _shield_broken or shield_hp <= 0.0:
		return false
	var facing := Vector2.RIGHT.rotated(_aim_angle)
	var incoming := -bullet_dir.normalized()
	if facing.dot(incoming) >= 0.36: # ~69 deg frontal shield arc
		shield_hp = maxf(0.0, shield_hp - damage * 0.85)
		_shield_regen_delay = 2.4
		AudioManager.play_sfx("shield", -7.0, 0.12)
		if shield_hp <= 0.0:
			_shield_broken = true
			_shield_regen_delay = 3.2
			if arena and arena.has_method("get_vfx"):
				arena.get_vfx().spawn_popup(global_position, "SHIELD BROKEN!", Color(1.0, 0.5, 0.2))
		queue_redraw()
		return true
	return false


func add_screen_shake(amount: float) -> void:
	_shake_amount = minf(_shake_amount + amount, 14.0)


func _physics_process(delta: float) -> void:
	if _shake_amount > 0.0:
		_shake_amount = maxf(0.0, _shake_amount - delta * 34.0)
		if camera:
			camera.offset = Vector2(randf_range(-_shake_amount, _shake_amount), randf_range(-_shake_amount, _shake_amount))
	elif camera and camera.offset != Vector2.ZERO:
		camera.offset = Vector2.ZERO

	if not is_alive:
		respawn_timer -= delta
		if respawn_timer <= 0.0:
			_respawn()
		return

	if _hit_flash > 0.0:
		_hit_flash -= delta
		if _hit_flash <= 0.0 and anim_sprite and dodge_timer <= 0.0:
			anim_sprite.modulate = Color.WHITE

	if _spawn_shield_timer > 0.0:
		_spawn_shield_timer = maxf(0.0, _spawn_shield_timer - delta)
	if fire_cd > 0.0:
		fire_cd = maxf(0.0, fire_cd - delta)
	if dodge_cd > 0.0:
		dodge_cd = maxf(0.0, dodge_cd - delta)
	if _melee_swing_timer > 0.0:
		_melee_swing_timer = maxf(0.0, _melee_swing_timer - delta)
	if _recoil_offset > 0.0:
		_recoil_offset = maxf(0.0, _recoil_offset - delta * 32.0)

	var r: Dictionary = GameState.get_role_data(role_id)

	# Shield regen (Riot Specialist)
	if r["has_shield"] and shield_hp < shield_max_hp:
		if _shield_regen_delay > 0.0:
			_shield_regen_delay -= delta
		else:
			shield_hp = minf(shield_max_hp, shield_hp + 52.0 * delta)
			if _shield_broken and shield_hp >= shield_max_hp * 0.45:
				_shield_broken = false

	# Reloading (ranged roles only)
	if is_reloading and not r["is_melee"]:
		reload_timer -= delta
		if reload_timer <= 0.0:
			is_reloading = false
			ammo = int(r["mag_size"])

	# Aim toward mouse
	var mouse_world := get_global_mouse_position()
	_aim_angle = (mouse_world - global_position).angle()

	# Input vector
	var input_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")

	# Bullet-dodge dash (Cyber Skirmisher)
	if r["can_dodge"] and Input.is_action_just_pressed("dodge") and dodge_cd <= 0.0 and dodge_timer <= 0.0:
		_start_dodge(input_dir)

	# Manual Reload
	if not r["is_melee"] and Input.is_action_just_pressed("reload") and not is_reloading and ammo < int(r["mag_size"]):
		_start_reload()

	# Movement (either active dodge burst or standard role speed)
	if dodge_timer > 0.0:
		dodge_timer = maxf(0.0, dodge_timer - delta)
		velocity = _dodge_dir * move_speed * 2.85
		_dodge_afterimage_accum += delta
		if _dodge_afterimage_accum >= 0.04:
			_dodge_afterimage_accum = 0.0
			if arena and arena.has_method("get_vfx"):
				arena.get_vfx().spawn_dodge_afterimage(global_position, Color(0.22, 0.96, 1.0))
		if anim_sprite:
			anim_sprite.modulate = Color(0.55, 1.35, 1.6, 0.72) if dodge_timer > 0.0 else Color.WHITE
	else:
		var speed_mult: float = float(r["move_mult"])
		velocity = input_dir * move_speed * speed_mult

	move_and_slide()
	_update_visual_facing()

	# Chibi idle / run animation
	var speed_mag := velocity.length()
	if speed_mag > 14.0:
		_set_anim("run")
		if anim_sprite:
			anim_sprite.speed_scale = clampf(speed_mag / move_speed, 0.7, 1.5)
	else:
		_set_anim("idle")
		if anim_sprite:
			anim_sprite.speed_scale = 1.0

	# Attacking (melee or ranged)
	if Input.is_action_pressed("shoot") and fire_cd <= 0.0:
		if r["is_melee"]:
			_perform_melee_attack(r)
		else:
			if is_reloading:
				pass
			elif ammo <= 0:
				_start_reload()
			else:
				_fire_weapon(r)

	queue_redraw()


func _start_dodge(input_dir: Vector2) -> void:
	dodge_timer = DODGE_DURATION
	dodge_cd = DODGE_COOLDOWN
	_dodge_afterimage_accum = 0.0
	_dodge_dir = input_dir.normalized() if input_dir.length_squared() > 0.04 else Vector2.RIGHT.rotated(_aim_angle)
	AudioManager.play_sfx("dodge", -5.0, 0.1)
	if arena and arena.has_method("get_vfx"):
		var vfx: VFXManager = arena.get_vfx()
		vfx.spawn_ring(global_position, 36.0, Color(0.22, 0.96, 1.0), 0.22, 2.5)
		vfx.spawn_dodge_afterimage(global_position, Color(0.22, 0.96, 1.0))


func _update_visual_facing() -> void:
	var facing_left := cos(_aim_angle) < 0.0
	if anim_sprite:
		anim_sprite.flip_h = facing_left
	if weapon_pivot:
		var swing_offset := 0.0
		if _melee_swing_timer > 0.0:
			var frac := 1.0 - (_melee_swing_timer / 0.16)
			swing_offset = lerpf(-1.15 * _melee_swing_sign, 1.15 * _melee_swing_sign, frac)
		weapon_pivot.rotation = _aim_angle + swing_offset
	if weapon_sprite:
		weapon_sprite.flip_v = facing_left
		weapon_sprite.position = Vector2(_weapon_base_offset.x - _recoil_offset, -_weapon_base_offset.y if facing_left else _weapon_base_offset.y)
	if weapon_sprite2 and _weapon_is_dual:
		weapon_sprite2.flip_v = facing_left
		weapon_sprite2.position = Vector2(_weapon_base_offset.x - 3.0 - _recoil_offset * 0.6, 8.0 if facing_left else -8.0)


func _start_reload() -> void:
	is_reloading = true
	reload_timer = float(GameState.get_role_data(role_id)["reload_time"])


func _perform_melee_attack(r: Dictionary) -> void:
	fire_cd = float(r["fire_rate"])
	_melee_swing_timer = 0.16
	_melee_swing_sign = -_melee_swing_sign
	AudioManager.play_sfx(r["sfx"], -5.0, 0.1)
	if not arena:
		return

	var reach: float = float(r["melee_reach"])
	var arc_rad: float = float(r["melee_arc"])
	var half_arc: float = arc_rad * 0.5
	var base_dmg: float = float(r["damage"])
	var flag_dmg: float = base_dmg * float(r["flag_damage_mult"])
	var door_dmg: float = base_dmg * float(r["door_damage_mult"])
	var vfx: VFXManager = arena.get_vfx()

	if vfx:
		vfx.spawn_melee_slash(global_position, _aim_angle, reach, arc_rad, r["accent"])

	var hit_anything := false

	# 1. Objective flag (huge bonus damage!)
	var flag_node = arena.objective_flag
	if flag_node and flag_node.owner_team != team:
		var to_f: Vector2 = flag_node.global_position - global_position
		if to_f.length() <= reach + 36.0 and absf(angle_difference(_aim_angle, to_f.angle())) <= half_arc + 0.35:
			flag_node.take_damage(flag_dmg, team, true)
			hit_anything = true
			if vfx:
				vfx.spawn_hit_sparks(flag_node.global_position, r["accent"], 9)
				vfx.spawn_popup(flag_node.global_position, "-%d FLAG!" % int(flag_dmg), r["accent"])

	# 2. Breakable doors (high breach damage!)
	for d in get_tree().get_nodes_in_group("breakable_doors"):
		if not is_instance_valid(d) or d.is_broken:
			continue
		var to_d: Vector2 = d.global_position - global_position
		if to_d.length() <= reach + 34.0 and absf(angle_difference(_aim_angle, to_d.angle())) <= half_arc + 0.35:
			d.take_damage(door_dmg, team, true)
			hit_anything = true
			if vfx:
				vfx.spawn_hit_sparks(d.global_position, Color(1.0, 0.72, 0.25), 7)

	# 3. Hostile turrets
	for t in arena.get_active_turrets():
		if not is_instance_valid(t) or not t.is_alive or t.owner_team == team:
			continue
		var to_t: Vector2 = t.global_position - global_position
		if to_t.length() <= reach + 24.0 and absf(angle_difference(_aim_angle, to_t.angle())) <= half_arc + 0.25:
			t.take_damage(base_dmg * 1.25, team, true)
			hit_anything = true
			if vfx:
				vfx.spawn_hit_sparks(t.global_position, Color(1.0, 0.72, 0.25), 6)

	# 4. Hostile combatants
	for c in arena.get_active_combatants():
		if not is_instance_valid(c) or not c.is_alive or c.team == team:
			continue
		var to_c: Vector2 = c.global_position - global_position
		if to_c.length() <= reach + 18.0 and absf(angle_difference(_aim_angle, to_c.angle())) <= half_arc + 0.2:
			c.take_damage(base_dmg, true)
			hit_anything = true
			if vfx:
				vfx.spawn_hit_sparks(c.global_position, r["accent"], 6)

	if hit_anything:
		add_screen_shake(3.4)


func _fire_weapon(r: Dictionary) -> void:
	fire_cd = float(r["fire_rate"])
	ammo = maxi(0, ammo - 1)
	if ammo <= 0:
		_start_reload()
	var pellets: int = int(r["pellets"])
	var pierce: int = int(r["pierce"])
	_recoil_offset = 6.0 if pellets > 2 or pierce > 0 else 3.5

	if not arena:
		return
	var bm: BulletManager = arena.get_bullet_manager()
	var vfx: VFXManager = arena.get_vfx()
	var spread: float = float(r["spread"])
	var dmg: float = float(r["damage"])
	var spd: float = float(r["bullet_speed"])
	var rng: float = float(r["range"])
	var blen: float = float(r["bullet_len"])
	var bwid: float = float(r["bullet_width"])
	var fmult: float = float(r["flag_damage_mult"])
	var dmult: float = float(r["door_damage_mult"])

	var side_offset := Vector2.ZERO
	if weapon_id == "dual_blasters":
		_dual_toggle = -_dual_toggle
		side_offset = Vector2.RIGHT.rotated(_aim_angle + PI * 0.5) * (7.0 * _dual_toggle)

	var muzzle := global_position + Vector2(0, 3.0) + Vector2.RIGHT.rotated(_aim_angle) * _weapon_muzzle_dist + side_offset
	for i in range(pellets):
		var ang := _aim_angle + randf_range(-spread, spread)
		if weapon_id == "dual_blasters" and pellets == 2:
			var lat := Vector2.RIGHT.rotated(_aim_angle + PI * 0.5) * (6.5 if i == 0 else -6.5)
			var m2 := global_position + Vector2(0, 3.0) + Vector2.RIGHT.rotated(_aim_angle) * _weapon_muzzle_dist + lat
			bm.spawn_bullet(m2, Vector2.RIGHT.rotated(ang), spd, dmg, rng, team, true, pierce, blen, bwid, fmult, dmult)
		else:
			bm.spawn_bullet(muzzle, Vector2.RIGHT.rotated(ang), spd, dmg, rng, team, true, pierce, blen, bwid, fmult, dmult)

	if vfx:
		var mcol: Color = r["accent"]
		vfx.spawn_muzzle_flash(muzzle, _aim_angle, mcol, 1.5 if pellets > 2 or pierce > 0 else 1.1)
		if pierce > 0:
			var tracer_end := muzzle + Vector2.RIGHT.rotated(_aim_angle) * minf(rng, 680.0)
			vfx.spawn_rail_tracer(muzzle, tracer_end, mcol)
	AudioManager.play_sfx(r["sfx"], -6.0, 0.08)
	if pellets > 2 or pierce > 0:
		add_screen_shake(3.2)


func take_damage(amount: float, _from_player: bool = false) -> void:
	if not is_alive or is_invulnerable():
		return
	var r: Dictionary = GameState.get_role_data(role_id)
	var final_dmg: float = amount * float(r["damage_taken_mult"])
	hp = maxf(0.0, hp - final_dmg)
	_hit_flash = 0.09
	if anim_sprite:
		anim_sprite.modulate = Color(2.0, 0.6, 0.6)
	add_screen_shake(2.5)
	if hp <= 0.0:
		_die()


func _die() -> void:
	is_alive = false
	respawn_timer = respawn_duration
	dodge_timer = 0.0
	velocity = Vector2.ZERO
	if anim_sprite:
		anim_sprite.visible = false
	if weapon_pivot:
		weapon_pivot.visible = false
	if collider:
		collider.set_deferred("disabled", true)
	AudioManager.play_sfx("explosion", -6.0, 0.15)
	if arena and arena.has_method("get_vfx"):
		arena.get_vfx().spawn_smoky_explosion(global_position, 52.0, Color(0.25, 0.95, 1.0))
	queue_redraw()


func _respawn() -> void:
	is_alive = true
	hp = max_hp
	is_reloading = false
	var r: Dictionary = GameState.get_role_data(role_id)
	ammo = int(r["mag_size"])
	shield_hp = shield_max_hp
	_shield_broken = false
	dodge_timer = 0.0
	dodge_cd = 0.0
	_spawn_shield_timer = 1.0 # Brief spawn protection
	if arena and arena.has_method("get_respawn_position"):
		global_position = arena.get_respawn_position("ally")
	if anim_sprite:
		anim_sprite.visible = true
		anim_sprite.modulate = Color.WHITE
	if weapon_pivot:
		weapon_pivot.visible = true
	if collider:
		collider.set_deferred("disabled", false)
	if arena and arena.has_method("get_vfx"):
		arena.get_vfx().spawn_ring(global_position, 54.0, r["accent"], 0.35, 3.0)
	queue_redraw()


func _draw() -> void:
	if not is_alive:
		return
	var r: Dictionary = GameState.get_role_data(role_id)
	var accent: Color = r["accent"]

	# Ground shadow + role-colored leader locator ring at feet
	draw_circle(Vector2(0, 17), 13.0, Color(0.0, 0.0, 0.0, 0.35))
	var ring_col := Color(0.2, 1.0, 0.95, 0.95) if (_spawn_shield_timer > 0.0 or dodge_timer > 0.0) else Color(accent.r, accent.g, accent.b, 0.82)
	draw_arc(Vector2(0, 15), 21.0, 0.0, TAU, 24, ring_col, 2.6)

	# Front Directional Shield visual (Riot Specialist)
	if r["has_shield"] and not _shield_broken and shield_hp > 0.0:
		var pct := clampf(shield_hp / shield_max_hp, 0.25, 1.0)
		var scol := Color(0.28, 0.96, 0.65, 0.78 * pct)
		draw_arc(Vector2.ZERO, 31.0, _aim_angle - 1.12, _aim_angle + 1.12, 16, scol, 6.0)
		draw_arc(Vector2.ZERO, 31.0, _aim_angle - 1.06, _aim_angle + 1.06, 14, Color(0.88, 1.0, 0.94, 0.88 * pct), 2.2)

	# Reload progress arc under player
	if is_reloading and not r["is_melee"]:
		var req := float(r["reload_time"])
		var prog := clampf(1.0 - (reload_timer / maxf(req, 0.01)), 0.0, 1.0)
		draw_arc(Vector2(0, 15), 26.0, -PI * 0.5, -PI * 0.5 + TAU * prog, 18, Color(1.0, 0.85, 0.25, 0.9), 3.0)
