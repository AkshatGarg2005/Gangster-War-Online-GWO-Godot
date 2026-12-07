extends CanvasLayer

var arena: Arena = null
var player: Player = null

var _root: Control
var _base_badge_panel: PanelContainer
var _base_status_lbl: Label
var _flag_hp_bar: ProgressBar
var _flag_hp_lbl: Label
var _forces_lbl: Label
var _coins_lbl: Label
var _mult_badge: Label
var _hp_bar: ProgressBar
var _hp_lbl: Label
var _shield_row: HBoxContainer
var _shield_bar: ProgressBar
var _dodge_row: HBoxContainer
var _dodge_bar: ProgressBar
var _dodge_lbl: Label
var _role_name_lbl: Label
var _ammo_lbl: Label
var _squad_summary_lbl: Label

# Alerts & overlays
var _siren_banner: PanelContainer
var _siren_lbl: Label
var _feed_vbox: VBoxContainer
var _respawn_overlay: PanelContainer
var _respawn_lbl: Label
var _minimap: Control
var _mute_btn: Button

var _siren_flash_t: float = 0.0
var _feed_items: Array[Dictionary] = []


func _ready() -> void:
	layer = 10
	_build_ui()
	GameState.coins_changed.connect(_on_coins_changed)
	GameState.flag_hp_changed.connect(_on_flag_hp_changed)
	GameState.base_captured.connect(_on_base_captured)
	GameState.squad_loadout_changed.connect(_refresh_squad_summary)
	GameState.combat_feed.connect(_push_feed)


func bind_arena(p_arena: Arena, p_player: Player) -> void:
	arena = p_arena
	player = p_player
	_on_coins_changed(GameState.coins)
	_on_flag_hp_changed(GameState.flag_hp, GameState.flag_max_hp, GameState.base_owner)
	_on_base_captured(GameState.base_owner)
	_refresh_squad_summary()


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_root)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	_root.add_child(margin)

	var main_vbox := VBoxContainer.new()
	main_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vbox.add_theme_constant_override("separation", 8)
	margin.add_child(main_vbox)

	# === TOP BAR ===
	var top_bar := HBoxContainer.new()
	top_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	top_bar.add_theme_constant_override("separation", 12)
	main_vbox.add_child(top_bar)

	# Left: Base Control + Flag HP
	_base_badge_panel = PanelContainer.new()
	_base_badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_base_badge_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.PANEL_BG, UITheme.ORANGE, 2, 4, 12, 6))
	top_bar.add_child(_base_badge_panel)

	var base_vb := VBoxContainer.new()
	base_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base_vb.add_theme_constant_override("separation", 4)
	_base_badge_panel.add_child(base_vb)

	_base_status_lbl = _make_label("IRON ENFORCER BASE", UITheme.bold_font(), 15, UITheme.ORANGE)
	base_vb.add_child(_base_status_lbl)

	var flag_hb := HBoxContainer.new()
	flag_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flag_hb.add_theme_constant_override("separation", 8)
	base_vb.add_child(flag_hb)

	var flag_tag := _make_label("FLAG HP", UITheme.bold_font(), 13, UITheme.TEXT_MUTED)
	flag_hb.add_child(flag_tag)

	_flag_hp_bar = ProgressBar.new()
	_flag_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flag_hp_bar.custom_minimum_size = Vector2(150, 14)
	_flag_hp_bar.show_percentage = false
	_flag_hp_bar.max_value = 1200.0
	_flag_hp_bar.value = 1200.0
	UITheme.style_progress_bar(_flag_hp_bar, UITheme.ORANGE)
	flag_hb.add_child(_flag_hp_bar)

	_flag_hp_lbl = _make_label("1200", UITheme.bold_font(), 13, UITheme.TEXT_LIGHT)
	flag_hb.add_child(_flag_hp_lbl)

	# Center: 25v25 Force Counter
	var center_spacer := Control.new()
	center_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(center_spacer)

	var force_panel := PanelContainer.new()
	force_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	force_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.PANEL_BG, Color(0.28, 0.36, 0.52), 2, 4, 14, 6))
	top_bar.add_child(force_panel)

	_forces_lbl = _make_label("SYNDICATE 25  VS  25 ENFORCERS", UITheme.bold_font(), 15, UITheme.TEXT_LIGHT)
	force_panel.add_child(_forces_lbl)

	var right_spacer := Control.new()
	right_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(right_spacer)

	# Right: Coins + Shop Button + Mute Button
	var coin_panel := PanelContainer.new()
	coin_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.PANEL_BG, UITheme.GOLD, 2, 4, 12, 6))
	top_bar.add_child(coin_panel)

	var coin_hb := HBoxContainer.new()
	coin_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin_hb.add_theme_constant_override("separation", 8)
	coin_panel.add_child(coin_hb)

	var coin_icon := TextureRect.new()
	coin_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin_icon.texture = load("res://assets/sprites/icon_coin.png")
	coin_icon.custom_minimum_size = Vector2(24, 24)
	coin_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin_hb.add_child(coin_icon)

	_coins_lbl = _make_label("100 CR", UITheme.bold_font(), 18, UITheme.GOLD)
	coin_hb.add_child(_coins_lbl)

	_mult_badge = _make_label("2X", UITheme.display_font(), 14, UITheme.CYAN)
	_mult_badge.visible = false
	coin_hb.add_child(_mult_badge)

	var shop_btn := Button.new()
	shop_btn.text = "ROLES & SQUAD [B]"
	shop_btn.focus_mode = Control.FOCUS_NONE
	UITheme.style_button(shop_btn, UITheme.CYAN, 14)
	shop_btn.pressed.connect(func():
		if arena:
			arena.toggle_shop()
	)
	top_bar.add_child(shop_btn)

	_mute_btn = Button.new()
	_mute_btn.text = "SFX"
	_mute_btn.focus_mode = Control.FOCUS_NONE
	UITheme.style_button(_mute_btn, Color(0.5, 0.65, 0.85), 14)
	_mute_btn.pressed.connect(func():
		AudioManager.toggle_mute()
		_mute_btn.text = "MUTE" if AudioManager.muted else "SFX"
	)
	top_bar.add_child(_mute_btn)

	# === SIREN ALERT BANNER ===
	_siren_banner = PanelContainer.new()
	_siren_banner.visible = false
	_siren_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_siren_banner.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_siren_banner.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.28, 0.05, 0.04, 0.92), UITheme.ORANGE, 2, 4, 18, 6))
	main_vbox.add_child(_siren_banner)

	_siren_lbl = _make_label("COUNTER-OFFENSIVE INBOUND — HOLD THE BASE FOR 2X COINS!", UITheme.bold_font(), 15, Color(1.0, 0.82, 0.35))
	_siren_banner.add_child(_siren_lbl)

	# === MIDDLE AREA (Feed Left + Minimap Right) ===
	var mid_hb := HBoxContainer.new()
	mid_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vbox.add_child(mid_hb)

	_feed_vbox = VBoxContainer.new()
	_feed_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feed_vbox.add_theme_constant_override("separation", 4)
	_feed_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_hb.add_child(_feed_vbox)

	# Minimap wrapper anchored top-right of mid area
	var map_panel := PanelContainer.new()
	map_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	map_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.03, 0.05, 0.09, 0.82), Color(0.2, 0.78, 0.92, 0.75), 2, 4, 4, 4))
	mid_hb.add_child(map_panel)

	_minimap = Control.new()
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap.custom_minimum_size = Vector2(168, 116)
	_minimap.draw.connect(_draw_minimap)
	map_panel.add_child(_minimap)

	# === BOTTOM BAR ===
	var bottom_bar := HBoxContainer.new()
	bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_bar.add_theme_constant_override("separation", 12)
	main_vbox.add_child(bottom_bar)

	# Bottom-Left: Player HP, Shield (Riot Specialist), Dodge (Cyber Skirmisher)
	var hp_panel := PanelContainer.new()
	hp_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_panel.custom_minimum_size = Vector2(236, 0)
	hp_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.PANEL_BG, UITheme.CYAN, 2, 4, 12, 8))
	bottom_bar.add_child(hp_panel)

	var hp_vb := VBoxContainer.new()
	hp_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_vb.add_theme_constant_override("separation", 5)
	hp_panel.add_child(hp_vb)

	var hp_hdr := HBoxContainer.new()
	hp_hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_vb.add_child(hp_hdr)
	hp_hdr.add_child(_make_label("LEADER HP", UITheme.bold_font(), 14, UITheme.CYAN))
	var sp1 := Control.new()
	sp1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_hdr.add_child(sp1)
	_hp_lbl = _make_label("150 / 150", UITheme.bold_font(), 14, UITheme.TEXT_LIGHT)
	hp_hdr.add_child(_hp_lbl)

	_hp_bar = ProgressBar.new()
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_bar.custom_minimum_size = Vector2(204, 16)
	_hp_bar.show_percentage = false
	_hp_bar.max_value = 150.0
	_hp_bar.value = 150.0
	UITheme.style_progress_bar(_hp_bar, Color(0.18, 0.92, 0.65))
	hp_vb.add_child(_hp_bar)

	_shield_row = HBoxContainer.new()
	_shield_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shield_row.visible = false
	_shield_row.add_theme_constant_override("separation", 6)
	hp_vb.add_child(_shield_row)
	_shield_row.add_child(_make_label("SHIELD", UITheme.bold_font(), 12, Color(0.28, 0.96, 0.56)))
	_shield_bar = ProgressBar.new()
	_shield_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shield_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shield_bar.custom_minimum_size = Vector2(120, 10)
	_shield_bar.show_percentage = false
	_shield_bar.max_value = 150.0
	_shield_bar.value = 150.0
	UITheme.style_progress_bar(_shield_bar, Color(0.28, 0.96, 0.56))
	_shield_row.add_child(_shield_bar)

	_dodge_row = HBoxContainer.new()
	_dodge_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dodge_row.visible = true
	_dodge_row.add_theme_constant_override("separation", 6)
	hp_vb.add_child(_dodge_row)
	_dodge_lbl = _make_label("DODGE [SPACE]", UITheme.bold_font(), 11, UITheme.CYAN)
	_dodge_row.add_child(_dodge_lbl)
	_dodge_bar = ProgressBar.new()
	_dodge_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dodge_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dodge_bar.custom_minimum_size = Vector2(96, 10)
	_dodge_bar.show_percentage = false
	_dodge_bar.max_value = 1.0
	_dodge_bar.value = 1.0
	UITheme.style_progress_bar(_dodge_bar, UITheme.CYAN)
	_dodge_row.add_child(_dodge_bar)

	# Bottom-Center: Controls hint
	var ab_spacer_l := Control.new()
	ab_spacer_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ab_spacer_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_bar.add_child(ab_spacer_l)

	var hint_panel := PanelContainer.new()
	hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_panel.size_flags_vertical = Control.SIZE_SHRINK_END
	hint_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.05, 0.07, 0.12, 0.78), Color(0.24, 0.36, 0.52, 0.7), 1, 4, 14, 6))
	bottom_bar.add_child(hint_panel)

	var hint_lbl := _make_label("WASD MOVE  •  LMB ATTACK  •  SPACE/SHIFT DODGE  •  R RELOAD  •  TAB/B ROLES", UITheme.bold_font(), 12, UITheme.TEXT_MUTED)
	hint_panel.add_child(hint_lbl)

	var ab_spacer_r := Control.new()
	ab_spacer_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ab_spacer_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_bar.add_child(ab_spacer_r)

	# Bottom-Right: Current Role & Ammo + Squad summary
	var wep_panel := PanelContainer.new()
	wep_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wep_panel.custom_minimum_size = Vector2(260, 0)
	wep_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.PANEL_BG, UITheme.MAGENTA, 2, 4, 12, 8))
	bottom_bar.add_child(wep_panel)

	var wep_vb := VBoxContainer.new()
	wep_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wep_vb.add_theme_constant_override("separation", 3)
	wep_panel.add_child(wep_vb)

	var wep_top := HBoxContainer.new()
	wep_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wep_vb.add_child(wep_top)
	_role_name_lbl = _make_label("CYBER SKIRMISHER", UITheme.bold_font(), 14, UITheme.CYAN)
	wep_top.add_child(_role_name_lbl)
	var wsp := Control.new()
	wsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wsp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wep_top.add_child(wsp)
	_ammo_lbl = _make_label("28 / 28", UITheme.bold_font(), 15, UITheme.TEXT_LIGHT)
	wep_top.add_child(_ammo_lbl)

	_squad_summary_lbl = _make_label("SQUAD (24): ALL SKIRMISHER", UITheme.body_font(), 12, UITheme.TEXT_MUTED)
	wep_vb.add_child(_squad_summary_lbl)

	# === RESPAWN OVERLAY ===
	_respawn_overlay = PanelContainer.new()
	_respawn_overlay.visible = false
	_respawn_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_respawn_overlay.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_respawn_overlay.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_respawn_overlay.grow_vertical = Control.GROW_DIRECTION_BOTH
	_respawn_overlay.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.PANEL_DARK, UITheme.MAGENTA, 2, 6, 26, 16))
	_root.add_child(_respawn_overlay)

	var r_vb := VBoxContainer.new()
	r_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r_vb.add_theme_constant_override("separation", 6)
	_respawn_overlay.add_child(r_vb)

	var r_title := _make_label("ELIMINATED — REDEPLOYING", UITheme.display_font(), 22, UITheme.MAGENTA)
	r_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r_vb.add_child(r_title)

	_respawn_lbl = _make_label("Respawning outside base perimeter in 3.0s...", UITheme.bold_font(), 16, UITheme.TEXT_LIGHT)
	_respawn_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r_vb.add_child(_respawn_lbl)

	var r_sub := _make_label("Coins, unlocked roles & squad loadout preserved", UITheme.body_font(), 13, UITheme.CYAN)
	r_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r_vb.add_child(r_sub)


func _make_label(text: String, font: Font, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("outline_size", 2)
	l.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	return l


func _process(delta: float) -> void:
	if player and is_instance_valid(player):
		_hp_bar.max_value = player.max_hp
		_hp_bar.value = player.hp
		_hp_lbl.text = "%d / %d" % [int(ceil(player.hp)), int(player.max_hp)]

		var r: Dictionary = GameState.get_role_data(player.role_id)
		_role_name_lbl.text = r["name"].to_upper()
		_role_name_lbl.add_theme_color_override("font_color", r["accent"])

		if r["is_melee"]:
			_ammo_lbl.text = "MELEE"
			_ammo_lbl.add_theme_color_override("font_color", r["accent"])
		elif player.is_reloading:
			_ammo_lbl.text = "RELOAD..."
			_ammo_lbl.add_theme_color_override("font_color", UITheme.GOLD)
		else:
			_ammo_lbl.text = "%d / %d" % [player.ammo, int(r["mag_size"])]
			_ammo_lbl.add_theme_color_override("font_color", UITheme.CYAN)

		_shield_row.visible = bool(r["has_shield"])
		if _shield_row.visible:
			_shield_bar.max_value = player.shield_max_hp
			_shield_bar.value = player.shield_hp

		_dodge_row.visible = bool(r["can_dodge"])
		if _dodge_row.visible:
			var ready_frac := 1.0 - clampf(player.dodge_cd / Player.DODGE_COOLDOWN, 0.0, 1.0)
			_dodge_bar.value = ready_frac
			_dodge_lbl.text = "DODGE READY" if player.dodge_cd <= 0.0 else "DODGE %.1fs" % player.dodge_cd

		# Respawn overlay
		_respawn_overlay.visible = not player.is_alive
		if not player.is_alive:
			_respawn_lbl.text = "Respawning outside perimeter in %.1fs..." % maxf(0.0, player.respawn_timer)

	if arena and is_instance_valid(arena):
		var counts := arena.get_team_alive_counts()
		_forces_lbl.text = "SYNDICATE %d  VS  %d ENFORCERS" % [counts.x, counts.y]
		_minimap.queue_redraw()

	# Counter-offensive siren banner pulse
	if GameState.counter_offensive_active and GameState.base_owner == "ally":
		_siren_banner.visible = true
		_siren_flash_t += delta * 4.5
		_siren_banner.modulate.a = 0.78 + 0.22 * sin(_siren_flash_t)
	else:
		_siren_banner.visible = false

	# Fade feed messages
	for i in range(_feed_items.size() - 1, -1, -1):
		_feed_items[i]["t"] -= delta
		if _feed_items[i]["t"] <= 0.0:
			var lbl: Label = _feed_items[i]["lbl"]
			if is_instance_valid(lbl):
				lbl.queue_free()
			_feed_items.remove_at(i)


func _on_coins_changed(new_coins: int) -> void:
	_coins_lbl.text = "%d CR" % new_coins


func _on_flag_hp_changed(hp: float, max_hp: float, owner_team: String) -> void:
	_flag_hp_bar.max_value = max_hp
	_flag_hp_bar.value = hp
	_flag_hp_lbl.text = "%d" % int(ceil(hp))
	var col := UITheme.CYAN if owner_team == "ally" else UITheme.ORANGE
	UITheme.style_progress_bar(_flag_hp_bar, col)


func _on_base_captured(new_owner: String) -> void:
	if new_owner == "ally":
		_base_status_lbl.text = "SYNDICATE BASE — 2X COINS!"
		_base_status_lbl.add_theme_color_override("font_color", UITheme.CYAN)
		_base_badge_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.PANEL_BG, UITheme.CYAN, 2, 4, 12, 6))
		_mult_badge.visible = true
	else:
		_base_status_lbl.text = "IRON ENFORCER BASE (DESTROY FLAG)"
		_base_status_lbl.add_theme_color_override("font_color", UITheme.ORANGE)
		_base_badge_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.PANEL_BG, UITheme.ORANGE, 2, 4, 12, 6))
		_mult_badge.visible = false


func _refresh_squad_summary() -> void:
	var parts: Array[String] = []
	for k in GameState.ROLE_ORDER:
		var c: int = int(GameState.squad_loadout.get(k, 0))
		if c > 0:
			var short: String = GameState.ROLES[k]["short_name"]
			if c == GameState.SQUAD_SIZE:
				_squad_summary_lbl.text = "SQUAD (24): ALL %s" % short
				return
			parts.append("%d %s" % [c, short])
	_squad_summary_lbl.text = "SQUAD: " + ", ".join(parts)


func _push_feed(text: String, color: Color) -> void:
	var lbl := _make_label(text, UITheme.bold_font(), 13, color)
	_feed_vbox.add_child(lbl)
	_feed_items.append({"lbl": lbl, "t": 4.2})
	while _feed_items.size() > 4:
		var old: Label = _feed_items[0]["lbl"]
		if is_instance_valid(old):
			old.queue_free()
		_feed_items.remove_at(0)


func _draw_minimap() -> void:
	if not arena or not is_instance_valid(arena):
		return
	var sz := _minimap.size
	var sx := sz.x / Arena.WORLD_SIZE.x
	var sy := sz.y / Arena.WORLD_SIZE.y

	_minimap.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.05, 0.07, 0.11, 0.95))
	var br := Rect2(Arena.BASE_RECT.position.x * sx, Arena.BASE_RECT.position.y * sy, Arena.BASE_RECT.size.x * sx, Arena.BASE_RECT.size.y * sy)
	_minimap.draw_rect(br, Color(0.11, 0.14, 0.2, 0.9))
	_minimap.draw_rect(br, Color(0.35, 0.48, 0.62, 0.85), false, 1.5)

	for a in arena.allies:
		if is_instance_valid(a) and a.is_alive:
			_minimap.draw_circle(Vector2(a.global_position.x * sx, a.global_position.y * sy), 2.0, UITheme.CYAN)
	for e in arena.enemies:
		if is_instance_valid(e) and e.is_alive:
			_minimap.draw_circle(Vector2(e.global_position.x * sx, e.global_position.y * sy), 2.0, UITheme.ORANGE)
	for t in arena.get_active_turrets():
		if is_instance_valid(t) and t.is_alive:
			var tp := Vector2(t.global_position.x * sx, t.global_position.y * sy)
			_minimap.draw_rect(Rect2(tp - Vector2(2, 2), Vector2(4, 4)), UITheme.GOLD)
	if arena.objective_flag:
		var fp := Vector2(arena.objective_flag.global_position.x * sx, arena.objective_flag.global_position.y * sy)
		var fcol := UITheme.CYAN if arena.objective_flag.owner_team == "ally" else UITheme.ORANGE
		_minimap.draw_circle(fp, 4.5, fcol)
		_minimap.draw_arc(fp, 6.0, 0.0, TAU, 12, Color.WHITE, 1.2)
	if player and is_instance_valid(player) and player.is_alive:
		var pp := Vector2(player.global_position.x * sx, player.global_position.y * sy)
		_minimap.draw_circle(pp, 3.6, Color.WHITE)
		_minimap.draw_arc(pp, 4.5, 0.0, TAU, 12, UITheme.MAGENTA, 1.5)
