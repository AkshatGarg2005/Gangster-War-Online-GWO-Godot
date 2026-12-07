extends Node

signal coins_changed(new_coins: int)
signal role_changed(role_id: String)
signal squad_loadout_changed()
signal base_captured(new_owner: String)
signal flag_hp_changed(hp: float, max_hp: float, owner_team: String)
signal counter_offensive_started()
signal combat_feed(text: String, color: Color)

const SQUAD_SIZE := 24
const BASE_KILL_REWARD := 25
const BASE_ASSIST_REWARD := 10
const TURRET_KILL_REWARD := 35
const FLAG_CAPTURE_BONUS := 120

const ROLE_ORDER := [
	"cyber_skirmisher",
	"breach_vanguard",
	"riot_specialist",
	"rail_marksman",
]

const ROLES := {
	"cyber_skirmisher": {
		"id": "cyber_skirmisher",
		"name": "Cyber Skirmisher",
		"short_name": "SKIRMISHER",
		"weapon_id": "dual_blasters",
		"weapon_name": "Dual Pulse Blasters",
		"cost": 0,
		"is_melee": false,
		"can_dodge": true,
		"has_shield": false,
		"damage": 24.0,
		"fire_rate": 0.21,
		"pellets": 2,
		"spread": 0.06,
		"bullet_speed": 940.0,
		"range": 560.0,
		"mag_size": 28,
		"reload_time": 1.0,
		"pierce": 0,
		"melee_reach": 0.0,
		"melee_arc": 0.0,
		"move_mult": 1.14,
		"damage_taken_mult": 1.32,
		"flag_damage_mult": 1.0,
		"door_damage_mult": 1.0,
		"sfx": "pistol",
		"bullet_len": 17.0,
		"bullet_width": 3.2,
		"accent": Color(0.22, 0.96, 1.0),
		"stats_line": "FAST • FRAGILE • HIGH DMG • DODGE",
		"tag": "DUAL GUNS • HUNTER",
		"desc": "Futuristic dual blasters with high rapid-fire damage. Can dodge incoming bullets [SPACE / SHIFT].",
	},
	"breach_vanguard": {
		"id": "breach_vanguard",
		"name": "Breach Vanguard",
		"short_name": "VANGUARD",
		"weapon_id": "plasma_blade",
		"weapon_name": "Plasma Cleaver",
		"cost": 100,
		"is_melee": true,
		"can_dodge": false,
		"has_shield": false,
		"damage": 62.0,
		"fire_rate": 0.34,
		"pellets": 1,
		"spread": 0.0,
		"bullet_speed": 0.0,
		"range": 92.0,
		"mag_size": 0,
		"reload_time": 0.0,
		"pierce": 0,
		"melee_reach": 92.0,
		"melee_arc": 2.28,
		"move_mult": 1.18,
		"damage_taken_mult": 0.60,
		"flag_damage_mult": 2.4,
		"door_damage_mult": 2.1,
		"sfx": "melee",
		"bullet_len": 0.0,
		"bullet_width": 0.0,
		"accent": Color(1.0, 0.30, 0.78),
		"stats_line": "FAST • ARMORED • 2.4X FLAG DMG",
		"tag": "MELEE • FLAG BREACHER",
		"desc": "Wide-arc plasma energy blade. High durability & speed; rushes and deals massive damage to the Flag & doors.",
	},
	"riot_specialist": {
		"id": "riot_specialist",
		"name": "Riot Specialist",
		"short_name": "RIOT SPEC",
		"weapon_id": "shield_shotgun",
		"weapon_name": "Aegis Riot Shotgun",
		"cost": 180,
		"is_melee": false,
		"can_dodge": false,
		"has_shield": true,
		"damage": 14.0,
		"fire_rate": 0.60,
		"pellets": 6,
		"spread": 0.30,
		"bullet_speed": 780.0,
		"range": 370.0,
		"mag_size": 8,
		"reload_time": 1.45,
		"pierce": 0,
		"melee_reach": 0.0,
		"melee_arc": 0.0,
		"move_mult": 0.80,
		"damage_taken_mult": 0.62,
		"flag_damage_mult": 1.15,
		"door_damage_mult": 1.2,
		"sfx": "shotgun",
		"bullet_len": 13.0,
		"bullet_width": 3.2,
		"accent": Color(0.28, 0.96, 0.56),
		"stats_line": "SLOW • ARMORED • FRONT SHIELD",
		"tag": "SHIELD + SHOTGUN • GUARD",
		"desc": "Combined energy shield & 6-pellet shotgun. Guards the Flag when captured or pushes to seize it.",
	},
	"rail_marksman": {
		"id": "rail_marksman",
		"name": "Rail Marksman",
		"short_name": "MARKSMAN",
		"weapon_id": "railgun",
		"weapon_name": "Hyper-Rail Rifle",
		"cost": 260,
		"is_melee": false,
		"can_dodge": false,
		"has_shield": false,
		"damage": 108.0,
		"fire_rate": 0.88,
		"pellets": 1,
		"spread": 0.006,
		"bullet_speed": 1780.0,
		"range": 1040.0,
		"mag_size": 6,
		"reload_time": 1.5,
		"pierce": 3,
		"melee_reach": 0.0,
		"melee_arc": 0.0,
		"move_mult": 1.10,
		"damage_taken_mult": 1.35,
		"flag_damage_mult": 1.0,
		"door_damage_mult": 1.0,
		"sfx": "railgun",
		"bullet_len": 46.0,
		"bullet_width": 4.6,
		"accent": Color(1.0, 0.84, 0.22),
		"stats_line": "FAST • FRAGILE • EXTREME RANGE",
		"tag": "RAILGUN • PIERCE x3",
		"desc": "Long-range precision railgun firing piercing hyper-velocity beams to eliminate foes from afar.",
	},
}

var coins: int = 100
var owned_roles: Dictionary = {"cyber_skirmisher": true}
var player_role: String = "cyber_skirmisher"

# Count of each combat role across the 24 allied NPCs (must sum to 24)
var squad_loadout: Dictionary = {
	"cyber_skirmisher": 24,
	"breach_vanguard": 0,
	"riot_specialist": 0,
	"rail_marksman": 0,
}

var base_owner: String = "enemy" # "enemy" or "ally"
var flag_hp: float = 1200.0
var flag_max_hp: float = 1200.0

var player_kills: int = 0
var ally_kills: int = 0
var enemy_kills: int = 0
var captures: int = 0
var counter_offensive_active: bool = false


func reset_match() -> void:
	coins = 100
	owned_roles = {"cyber_skirmisher": true}
	player_role = "cyber_skirmisher"
	squad_loadout = {
		"cyber_skirmisher": SQUAD_SIZE,
		"breach_vanguard": 0,
		"riot_specialist": 0,
		"rail_marksman": 0,
	}
	base_owner = "enemy"
	flag_hp = flag_max_hp
	player_kills = 0
	ally_kills = 0
	enemy_kills = 0
	captures = 0
	counter_offensive_active = false
	emit_signal("coins_changed", coins)
	emit_signal("role_changed", player_role)
	emit_signal("squad_loadout_changed")
	emit_signal("flag_hp_changed", flag_hp, flag_max_hp, base_owner)


func get_role_data(role_id: String) -> Dictionary:
	return ROLES.get(role_id, ROLES["cyber_skirmisher"])


func get_coin_multiplier() -> int:
	return 2 if base_owner == "ally" else 1


func add_coins(base_amount: int, apply_multiplier: bool = true) -> int:
	var gained := base_amount * (get_coin_multiplier() if apply_multiplier else 1)
	coins += gained
	emit_signal("coins_changed", coins)
	return gained


func is_role_owned(role_id: String) -> bool:
	return owned_roles.get(role_id, false)


func buy_or_equip_role(role_id: String) -> bool:
	if not ROLES.has(role_id):
		return false
	if is_role_owned(role_id):
		player_role = role_id
		emit_signal("role_changed", player_role)
		return true
	var cost: int = ROLES[role_id]["cost"]
	if coins < cost:
		return false
	coins -= cost
	owned_roles[role_id] = true
	player_role = role_id
	emit_signal("coins_changed", coins)
	emit_signal("role_changed", player_role)
	emit_signal("combat_feed", "UNLOCKED %s!" % ROLES[role_id]["name"].to_upper(), ROLES[role_id]["accent"])
	return true


func set_all_squad_role(role_id: String) -> bool:
	if not is_role_owned(role_id):
		return false
	for k in ROLE_ORDER:
		squad_loadout[k] = SQUAD_SIZE if k == role_id else 0
	emit_signal("squad_loadout_changed")
	emit_signal("combat_feed", "SQUAD DEPLOYED: ALL %s" % ROLES[role_id]["name"].to_upper(), ROLES[role_id]["accent"])
	return true


func adjust_squad_role(role_id: String, delta: int) -> bool:
	if not is_role_owned(role_id):
		return false
	var cur: int = int(squad_loadout.get(role_id, 0))
	if delta > 0:
		var remaining := delta
		var donors := ["cyber_skirmisher"]
		for k in ROLE_ORDER:
			if k != role_id and k != "cyber_skirmisher":
				donors.append(k)
		var transferred := 0
		for d in donors:
			if remaining <= 0:
				break
			var avail: int = int(squad_loadout.get(d, 0))
			if avail > 0:
				var take := mini(avail, remaining)
				squad_loadout[d] = avail - take
				transferred += take
				remaining -= take
		if transferred <= 0:
			return false
		squad_loadout[role_id] = cur + transferred
	elif delta < 0:
		var give := mini(cur, -delta)
		if give <= 0:
			return false
		squad_loadout[role_id] = cur - give
		var target := "cyber_skirmisher"
		if role_id == "cyber_skirmisher":
			for k in ROLE_ORDER:
				if k != "cyber_skirmisher" and is_role_owned(k):
					target = k
					break
			if target == "cyber_skirmisher":
				squad_loadout[role_id] = cur
				return false
		squad_loadout[target] = int(squad_loadout.get(target, 0)) + give
	emit_signal("squad_loadout_changed")
	return true


func apply_balanced_squad_preset() -> void:
	var unlocked: Array[String] = []
	for k in ROLE_ORDER:
		if is_role_owned(k):
			unlocked.append(k)
	for k in ROLE_ORDER:
		squad_loadout[k] = 0
	var base_each := SQUAD_SIZE / unlocked.size()
	var rem := SQUAD_SIZE % unlocked.size()
	for i in range(unlocked.size()):
		squad_loadout[unlocked[i]] = base_each + (1 if i < rem else 0)
	emit_signal("squad_loadout_changed")
	emit_signal("combat_feed", "SQUAD PRESET: BALANCED ROLE MIX", Color(0.35, 0.95, 1.0))


func get_squad_role_list() -> Array[String]:
	var result: Array[String] = []
	for k in ROLE_ORDER:
		var count: int = int(squad_loadout.get(k, 0))
		for _i in range(count):
			result.append(k)
	while result.size() < SQUAD_SIZE:
		result.append("cyber_skirmisher")
	return result


func report_flag_damage(hp: float, max_hp: float, owner_team: String) -> void:
	flag_hp = hp
	flag_max_hp = max_hp
	emit_signal("flag_hp_changed", flag_hp, flag_max_hp, owner_team)


func capture_base(new_owner: String) -> void:
	base_owner = new_owner
	flag_hp = flag_max_hp
	if new_owner == "ally":
		captures += 1
		counter_offensive_active = true
		add_coins(FLAG_CAPTURE_BONUS, false)
		emit_signal("combat_feed", "BASE CAPTURED! 2X COINS ACTIVE! (+%d CR)" % FLAG_CAPTURE_BONUS, Color(0.2, 1.0, 0.85))
		emit_signal("counter_offensive_started")
	else:
		counter_offensive_active = false
		emit_signal("combat_feed", "IRON ENFORCERS RECLAIMED THE BASE!", Color(1.0, 0.42, 0.2))
	emit_signal("base_captured", new_owner)
	emit_signal("flag_hp_changed", flag_hp, flag_max_hp, base_owner)
