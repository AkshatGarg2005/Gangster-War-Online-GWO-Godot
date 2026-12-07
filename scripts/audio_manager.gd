extends Node

const SFX_PATHS := {
	"pistol": "res://assets/audio/sfx_pistol.wav",
	"smg": "res://assets/audio/sfx_smg.wav",
	"shotgun": "res://assets/audio/sfx_shotgun.wav",
	"railgun": "res://assets/audio/sfx_railgun.wav",
	"minigun": "res://assets/audio/sfx_minigun.wav",
	"melee": "res://assets/audio/sfx_melee.wav",
	"dodge": "res://assets/audio/sfx_dodge.wav",
	"hit": "res://assets/audio/sfx_hit.wav",
	"explosion": "res://assets/audio/sfx_explosion.wav",
	"siren": "res://assets/audio/sfx_siren.wav",
	"capture": "res://assets/audio/sfx_capture.wav",
	"coin": "res://assets/audio/sfx_coin.wav",
	"buy": "res://assets/audio/sfx_buy.wav",
	"shield": "res://assets/audio/sfx_shield_block.wav",
}

const SFX_MIN_INTERVAL := {
	"pistol": 0.06,
	"smg": 0.05,
	"shotgun": 0.08,
	"railgun": 0.09,
	"minigun": 0.05,
	"melee": 0.07,
	"dodge": 0.08,
	"hit": 0.05,
	"shield": 0.06,
	"explosion": 0.12,
}

var _streams: Dictionary = {}
var _last_play_time: Dictionary = {}
var _sfx_pool: Array[AudioStreamPlayer] = []
var _pool_idx: int = 0
var _bgm_player: AudioStreamPlayer
var _siren_player: AudioStreamPlayer
var _bgm_started: bool = false
var muted: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for key in SFX_PATHS:
		var res = load(SFX_PATHS[key])
		if res:
			_streams[key] = res

	for _i in range(14):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_sfx_pool.append(p)

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.volume_db = -10.0
	var bgm = load("res://assets/audio/bgm_cyberpunk.ogg")
	if bgm:
		if bgm is AudioStreamOggVorbis:
			bgm.loop = true
		_bgm_player.stream = bgm
	add_child(_bgm_player)

	_siren_player = AudioStreamPlayer.new()
	_siren_player.volume_db = -5.0
	if _streams.has("siren"):
		_siren_player.stream = _streams["siren"]
	add_child(_siren_player)

	_deferred_start_bgm()


func _deferred_start_bgm() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_inside_tree():
		return
	if _bgm_player.stream and not _bgm_player.playing and not muted:
		_bgm_player.play()
		_bgm_started = true


func _input(event: InputEvent) -> void:
	if muted:
		return
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch:
		if event.is_pressed() and _bgm_player and _bgm_player.stream and not _bgm_player.playing:
			_bgm_player.play()
			_bgm_started = true


func play_sfx(sfx_name: String, volume_db: float = -6.0, pitch_jitter: float = 0.08) -> void:
	if muted or not _streams.has(sfx_name):
		return
	var now := Time.get_ticks_msec() / 1000.0
	var min_dt: float = SFX_MIN_INTERVAL.get(sfx_name, 0.03)
	if now - float(_last_play_time.get(sfx_name, -10.0)) < min_dt:
		return
	_last_play_time[sfx_name] = now

	var p := _sfx_pool[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _sfx_pool.size()
	p.stream = _streams[sfx_name]
	p.volume_db = volume_db
	p.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	p.play()


func play_siren() -> void:
	if muted or not _siren_player or not _siren_player.stream:
		return
	_siren_player.pitch_scale = 1.0
	_siren_player.play()


func toggle_mute() -> void:
	muted = not muted
	if muted:
		if _bgm_player.playing:
			_bgm_player.stop()
	else:
		if _bgm_player.stream and not _bgm_player.playing:
			_bgm_player.play()
