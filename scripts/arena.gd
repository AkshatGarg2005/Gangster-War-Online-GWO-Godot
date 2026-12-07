extends Node2D
class_name Arena

const WORLD_SIZE := Vector2(3200.0, 2200.0)
const BASE_RECT := Rect2(760.0, 480.0, 1680.0, 1240.0)
const GATES := [
	Vector2(760.0, 1100.0),  # West gate
	Vector2(2440.0, 1100.0), # East gate
	Vector2(1600.0, 480.0),  # North gate
	Vector2(1600.0, 1720.0), # South gate
]

const NPC_SCENE := preload("res://scenes/combatant_npc.tscn")

@onready var player: Player = $Player
@onready var objective_flag: ObjectiveFlag = $ObjectiveFlag
@onready var bullet_manager: BulletManager = $BulletManager
@onready var vfx_manager: VFXManager = $VFXManager
@onready var npc_container: Node2D = $NPCs
@onready var hud = $HUD
@onready var shop_modal = $ShopModal

var allies: Array[CombatantNPC] = []
var enemies: Array[CombatantNPC] = []
var _all_combatants: Array = []
var _turrets: Array = []
var _doors: Array = []
var _siren_repeat_timer: float = 0.0


func _ready() -> void:
	GameState.reset_match()
	bullet_manager.arena = self
	bullet_manager.vfx = vfx_manager
	player.arena = self
	player.global_position = Vector2(490.0, 1100.0)

	# Collect static arena turrets & doors
	for node in get_tree().get_nodes_in_group("auto_turrets"):
		_turrets.append(node)
	for node in get_tree().get_nodes_in_group("breakable_doors"):
		_doors.append(node)

	_spawn_teams()

	GameState.squad_loadout_changed.connect(_apply_squad_loadout)
	GameState.base_captured.connect(_on_base_captured)

	if hud and hud.has_method("bind_arena"):
		hud.bind_arena(self, player)
	if shop_modal and shop_modal.has_method("bind_arena"):
		shop_modal.bind_arena(self)


func _spawn_teams() -> void:
	_all_combatants.clear()
	_all_combatants.append(player)
	var squad_roles := GameState.get_squad_role_list()

	# 24 Allied NPCs (Neon Syndicate)
	for i in range(GameState.SQUAD_SIZE):
		var npc: CombatantNPC = NPC_SCENE.instantiate()
		npc_container.add_child(npc)
		npc.setup("ally", i, squad_roles[i], self)
		npc.global_position = get_respawn_position("ally")
		allies.append(npc)
		_all_combatants.append(npc)

	# 25 Rival NPCs (Iron Enforcers) fielding all 4 tactical roles
	var enemy_pool := [
		"breach_vanguard",
		"cyber_skirmisher",
		"cyber_skirmisher",
		"riot_specialist",
		"riot_specialist",
		"rail_marksman",
	]
	for i in range(25):
		var npc: CombatantNPC = NPC_SCENE.instantiate()
		npc_container.add_child(npc)
		var erole: String = enemy_pool[i % enemy_pool.size()]
		npc.setup("enemy", i, erole, self)
		# Half start defending inside base, half at East perimeter
		if i < 12:
			var ang := (float(i) / 12.0) * TAU
			npc.global_position = objective_flag.global_position + Vector2.RIGHT.rotated(ang) * randf_range(220.0, 440.0)
		else:
			npc.global_position = get_respawn_position("enemy")
		enemies.append(npc)
		_all_combatants.append(npc)


func _apply_squad_loadout() -> void:
	var roles := GameState.get_squad_role_list()
	for i in range(mini(allies.size(), roles.size())):
		if is_instance_valid(allies[i]):
			allies[i].set_role(roles[i])


func _on_base_captured(new_owner: String) -> void:
	for t in _turrets:
		if is_instance_valid(t):
			t.set_owner_team(new_owner, true)
	if new_owner == "ally":
		_siren_repeat_timer = 14.0
	else:
		_siren_repeat_timer = 0.0


func _process(delta: float) -> void:
	if GameState.counter_offensive_active and GameState.base_owner == "ally":
		_siren_repeat_timer -= delta
		if _siren_repeat_timer <= 0.0:
			_siren_repeat_timer = 18.0
			AudioManager.play_siren()
			GameState.emit_signal("combat_feed", "ENFORCER COUNTER-OFFENSIVE WAVE! DEFEND THE FLAG!", Color(1.0, 0.45, 0.16))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_shop"):
		toggle_shop()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if shop_modal and shop_modal.visible:
			toggle_shop()


func toggle_shop() -> void:
	if shop_modal and shop_modal.has_method("toggle_open"):
		shop_modal.toggle_open()


func get_bullet_manager() -> BulletManager:
	return bullet_manager


func get_vfx() -> VFXManager:
	return vfx_manager


func get_active_combatants() -> Array:
	return _all_combatants


func get_active_turrets() -> Array:
	return _turrets


func get_team_alive_counts() -> Vector2i:
	var a_alive := 1 if (is_instance_valid(player) and player.is_alive) else 0
	for a in allies:
		if is_instance_valid(a) and a.is_alive:
			a_alive += 1
	var e_alive := 0
	for e in enemies:
		if is_instance_valid(e) and e.is_alive:
			e_alive += 1
	return Vector2i(a_alive, e_alive)


func get_respawn_position(team: String) -> Vector2:
	# Always respawn outside the military base perimeter!
	if team == "ally":
		var zone := randi() % 3
		if zone == 0:
			return Vector2(randf_range(160.0, 580.0), randf_range(540.0, 1660.0))
		elif zone == 1:
			return Vector2(randf_range(760.0, 1420.0), randf_range(1820.0, 2060.0))
		else:
			return Vector2(randf_range(760.0, 1420.0), randf_range(140.0, 360.0))
	else:
		var zone := randi() % 3
		if zone == 0:
			return Vector2(randf_range(2620.0, 3040.0), randf_range(540.0, 1660.0))
		elif zone == 1:
			return Vector2(randf_range(1780.0, 2440.0), randf_range(140.0, 360.0))
		else:
			return Vector2(randf_range(1780.0, 2440.0), randf_range(1820.0, 2060.0))


func find_nearest_enemy(from_pos: Vector2, my_team: String, max_dist: float) -> Node2D:
	var best: Node2D = null
	var best_sq := max_dist * max_dist
	if my_team == "enemy":
		if is_instance_valid(player) and player.is_alive:
			var dsq := from_pos.distance_squared_to(player.global_position)
			if dsq < best_sq:
				best_sq = dsq
				best = player
		for a in allies:
			if not is_instance_valid(a) or not a.is_alive:
				continue
			var dsq := from_pos.distance_squared_to(a.global_position)
			if dsq < best_sq:
				best_sq = dsq
				best = a
	else:
		for e in enemies:
			if not is_instance_valid(e) or not e.is_alive:
				continue
			var dsq := from_pos.distance_squared_to(e.global_position)
			if dsq < best_sq:
				best_sq = dsq
				best = e
	return best


func find_nearest_hostile_turret(from_pos: Vector2, my_team: String, max_dist: float) -> Node2D:
	var best: Node2D = null
	var best_sq := max_dist * max_dist
	for t in _turrets:
		if not is_instance_valid(t) or not t.is_alive or t.owner_team == my_team:
			continue
		var dsq := from_pos.distance_squared_to(t.global_position)
		if dsq < best_sq:
			best_sq = dsq
			best = t
	return best


func find_blocking_door(from_pos: Vector2, max_dist: float) -> Node2D:
	var best: Node2D = null
	var best_sq := max_dist * max_dist
	for d in _doors:
		if not is_instance_valid(d) or d.is_broken:
			continue
		var dsq := from_pos.distance_squared_to(d.global_position)
		if dsq < best_sq:
			best_sq = dsq
			best = d
	return best


func get_nav_waypoint(from_pos: Vector2, goal_pos: Vector2) -> Vector2:
	var in_base := BASE_RECT.grow(-48.0).has_point(from_pos)
	var goal_in_base := BASE_RECT.has_point(goal_pos)
	if in_base or not goal_in_base:
		return goal_pos
	# Pick nearest perimeter gate to breach into the base
	var best_gate: Vector2 = GATES[0]
	var best_d := INF
	for g in GATES:
		var d := from_pos.distance_squared_to(g)
		if d < best_d:
			best_d = d
			best_gate = g
	if from_pos.distance_to(best_gate) < 95.0:
		return goal_pos
	return best_gate
