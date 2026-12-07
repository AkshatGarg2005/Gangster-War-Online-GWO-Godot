extends RefCounted
class_name SpriteFactory

# Cached SpriteFrames per character role ("player", "ally", "enemy")
static var _frames_cache: Dictionary = {}
static var _weapon_tex_cache: Dictionary = {}

const SHEET_CONFIG := {
	"player": {
		"idle": {
			"path": "res://assets/sprites/player_idle_6x5.png",
			"cols": 6,
			"frame_w": 259,
			"frame_h": 259,
			"start": 0,
			"end": 17,
			"fps": 10.0,
		},
		"run": {
			"path": "res://assets/sprites/player_run_6x5.png",
			"cols": 6,
			"frame_w": 324,
			"frame_h": 324,
			"start": 6,
			"end": 17,
			"fps": 13.0,
		},
	},
	"ally": {
		"idle": {
			"path": "res://assets/sprites/ally_idle_6x5.png",
			"cols": 6,
			"frame_w": 240,
			"frame_h": 240,
			"start": 0,
			"end": 17,
			"fps": 10.0,
		},
		"run": {
			"path": "res://assets/sprites/ally_run_6x5.png",
			"cols": 6,
			"frame_w": 299,
			"frame_h": 299,
			"start": 4,
			"end": 15,
			"fps": 13.0,
		},
	},
	"enemy": {
		"idle": {
			"path": "res://assets/sprites/enemy_idle_6x5.png",
			"cols": 6,
			"frame_w": 253,
			"frame_h": 253,
			"start": 0,
			"end": 17,
			"fps": 10.0,
		},
		"run": {
			"path": "res://assets/sprites/enemy_run_5x5.png",
			"cols": 5,
			"frame_w": 311,
			"frame_h": 311,
			"start": 5,
			"end": 16,
			"fps": 13.0,
		},
	},
}

const WEAPON_VISUALS := {
	"dual_blasters": {
		"path": "res://assets/sprites/weapon_pistol.png",
		"target_w": 22.0,
		"offset": Vector2(13.0, 2.0),
		"muzzle_dist": 24.0,
		"dual": true,
	},
	"plasma_blade": {
		"path": "res://assets/sprites/weapon_plasma_blade.png",
		"target_w": 38.0,
		"offset": Vector2(18.0, 1.0),
		"muzzle_dist": 34.0,
		"dual": false,
	},
	"shield_shotgun": {
		"path": "res://assets/sprites/weapon_shotgun.png",
		"target_w": 30.0,
		"offset": Vector2(14.0, 1.0),
		"muzzle_dist": 29.0,
		"dual": false,
	},
	"railgun": {
		"path": "res://assets/sprites/weapon_railgun.png",
		"target_w": 40.0,
		"offset": Vector2(17.0, 0.0),
		"muzzle_dist": 38.0,
		"dual": false,
	},
}


static func get_character_frames(role: String) -> SpriteFrames:
	if _frames_cache.has(role):
		return _frames_cache[role]

	var cfg: Dictionary = SHEET_CONFIG.get(role, SHEET_CONFIG["ally"])
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")

	for anim_name in ["idle", "run"]:
		var acfg: Dictionary = cfg[anim_name]
		sf.add_animation(anim_name)
		sf.set_animation_speed(anim_name, float(acfg["fps"]))
		sf.set_animation_loop(anim_name, true)
		var sheet_tex: Texture2D = load(acfg["path"])
		if sheet_tex == null:
			continue
		var cols: int = int(acfg["cols"])
		var fw: int = int(acfg["frame_w"])
		var fh: int = int(acfg["frame_h"])
		var start_f: int = int(acfg["start"])
		var end_f: int = int(acfg["end"])
		for idx in range(start_f, end_f + 1):
			var col := idx % cols
			var row := idx / cols
			var atlas := AtlasTexture.new()
			atlas.atlas = sheet_tex
			atlas.region = Rect2(col * fw, row * fh, fw, fh)
			sf.add_frame(anim_name, atlas)

	_frames_cache[role] = sf
	return sf


static func get_frame_height(role: String, anim_name: String) -> float:
	var cfg: Dictionary = SHEET_CONFIG.get(role, SHEET_CONFIG["ally"])
	var acfg: Dictionary = cfg.get(anim_name, cfg["idle"])
	return float(acfg["frame_h"])


static func get_weapon_texture(weapon_id: String) -> Texture2D:
	if _weapon_tex_cache.has(weapon_id):
		return _weapon_tex_cache[weapon_id]
	var wcfg: Dictionary = WEAPON_VISUALS.get(weapon_id, WEAPON_VISUALS["dual_blasters"])
	var tex: Texture2D = load(wcfg["path"])
	_weapon_tex_cache[weapon_id] = tex
	return tex


static func get_weapon_config(weapon_id: String) -> Dictionary:
	return WEAPON_VISUALS.get(weapon_id, WEAPON_VISUALS["dual_blasters"])
