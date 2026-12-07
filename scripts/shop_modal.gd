extends CanvasLayer

var arena: Arena = null
var _root: Control
var _coins_lbl: Label
var _player_rows: Dictionary = {}
var _squad_rows: Dictionary = {}
var _squad_total_lbl: Label


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build_ui()
	GameState.coins_changed.connect(func(_c): _refresh())
	GameState.role_changed.connect(func(_r): _refresh())
	GameState.squad_loadout_changed.connect(_refresh)


func bind_arena(p_arena: Arena) -> void:
	arena = p_arena
	_refresh()


func toggle_open() -> void:
	visible = not visible
	get_tree().paused = visible
	if visible:
		_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("toggle_shop") or (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE):
		toggle_open()
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_root)

	var dimmer := ColorRect.new()
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.02, 0.03, 0.06, 0.80)
	_root.add_child(dimmer)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	_root.add_child(margin)

	var center := CenterContainer.new()
	margin.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(980, 540)
	panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.PANEL_DARK, UITheme.CYAN, 2, 8, 20, 16))
	center.add_child(panel)

	var main_vb := VBoxContainer.new()
	main_vb.add_theme_constant_override("separation", 12)
	panel.add_child(main_vb)

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	main_vb.add_child(hdr)

	var title := _make_label("SYNDICATE ROLES & SQUAD COMMAND", UITheme.display_font(), 20, UITheme.CYAN)
	hdr.add_child(title)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(sp)

	var coin_icon := TextureRect.new()
	coin_icon.texture = load("res://assets/sprites/icon_coin.png")
	coin_icon.custom_minimum_size = Vector2(24, 24)
	coin_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hdr.add_child(coin_icon)

	_coins_lbl = _make_label("100 CR", UITheme.bold_font(), 20, UITheme.GOLD)
	hdr.add_child(_coins_lbl)

	var close_btn := Button.new()
	close_btn.text = "RESUME [B]"
	UITheme.style_button(close_btn, UITheme.MAGENTA, 14)
	close_btn.pressed.connect(toggle_open)
	hdr.add_child(close_btn)

	# Two Columns
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 16)
	main_vb.add_child(cols)

	# LEFT COLUMN: Player Combat Roles
	var left_vb := VBoxContainer.new()
	left_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vb.size_flags_stretch_ratio = 1.2
	left_vb.add_theme_constant_override("separation", 8)
	cols.add_child(left_vb)

	left_vb.add_child(_make_label("COMBAT ROLES (UNLOCK FOR YOU & SQUAD)", UITheme.bold_font(), 14, UITheme.MAGENTA))

	for rid in GameState.ROLE_ORDER:
		var r: Dictionary = GameState.ROLES[rid]
		var accent: Color = r["accent"]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.07, 0.09, 0.15, 0.92), Color(0.24, 0.34, 0.48), 1, 4, 12, 8))
		left_vb.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 2)
		row.add_child(info)

		var name_hb := HBoxContainer.new()
		name_hb.add_theme_constant_override("separation", 8)
		info.add_child(name_hb)
		name_hb.add_child(_make_label(r["name"], UITheme.bold_font(), 16, accent))
		name_hb.add_child(_make_label(r["tag"], UITheme.bold_font(), 11, UITheme.TEXT_LIGHT))

		var stats := _make_label(r["stats_line"], UITheme.bold_font(), 11, UITheme.GOLD)
		info.add_child(stats)

		var desc := _make_label(r["desc"], UITheme.body_font(), 12, UITheme.TEXT_MUTED)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size = Vector2(310, 0)
		info.add_child(desc)

		var action_btn := Button.new()
		action_btn.custom_minimum_size = Vector2(118, 38)
		action_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		UITheme.style_button(action_btn, accent, 14)
		var captured_rid: String = rid
		action_btn.pressed.connect(func():
			if GameState.buy_or_equip_role(captured_rid):
				AudioManager.play_sfx("buy", -5.0, 0.05)
				_refresh()
		)
		row.add_child(action_btn)
		_player_rows[rid] = {"card": card, "btn": action_btn}

	# RIGHT COLUMN: 24-NPC Squad Loadout
	var right_vb := VBoxContainer.new()
	right_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vb.size_flags_stretch_ratio = 0.95
	right_vb.add_theme_constant_override("separation", 8)
	cols.add_child(right_vb)

	var sq_hdr := HBoxContainer.new()
	right_vb.add_child(sq_hdr)
	sq_hdr.add_child(_make_label("24-NPC SQUAD ROLES", UITheme.bold_font(), 14, UITheme.CYAN))
	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sq_hdr.add_child(sp2)
	_squad_total_lbl = _make_label("24 / 24 ASSIGNED", UITheme.bold_font(), 13, UITheme.GOLD)
	sq_hdr.add_child(_squad_total_lbl)

	for rid in GameState.ROLE_ORDER:
		var r: Dictionary = GameState.ROLES[rid]
		var accent: Color = r["accent"]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.06, 0.08, 0.14, 0.92), Color(0.22, 0.32, 0.45), 1, 4, 12, 10))
		right_vb.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)

		var role_vb := VBoxContainer.new()
		role_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		role_vb.add_theme_constant_override("separation", 1)
		row.add_child(role_vb)
		role_vb.add_child(_make_label(r["name"], UITheme.bold_font(), 15, accent))
		role_vb.add_child(_make_label(r["weapon_name"], UITheme.body_font(), 11, UITheme.TEXT_MUTED))

		var count_lbl := _make_label("0", UITheme.bold_font(), 18, UITheme.TEXT_LIGHT)
		count_lbl.custom_minimum_size = Vector2(32, 0)
		count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(count_lbl)

		var captured_rid: String = rid
		var minus_btn := Button.new()
		minus_btn.text = "-4"
		minus_btn.custom_minimum_size = Vector2(44, 34)
		UITheme.style_button(minus_btn, UITheme.ORANGE, 14)
		minus_btn.pressed.connect(func():
			if GameState.adjust_squad_role(captured_rid, -4):
				AudioManager.play_sfx("hit", -10.0, 0.05)
		)
		row.add_child(minus_btn)

		var plus_btn := Button.new()
		plus_btn.text = "+4"
		plus_btn.custom_minimum_size = Vector2(44, 34)
		UITheme.style_button(plus_btn, UITheme.CYAN, 14)
		plus_btn.pressed.connect(func():
			if GameState.adjust_squad_role(captured_rid, 4):
				AudioManager.play_sfx("hit", -10.0, 0.05)
		)
		row.add_child(plus_btn)

		var all_btn := Button.new()
		all_btn.text = "ALL 24"
		all_btn.custom_minimum_size = Vector2(72, 34)
		UITheme.style_button(all_btn, accent, 13)
		all_btn.pressed.connect(func():
			if GameState.set_all_squad_role(captured_rid):
				AudioManager.play_sfx("buy", -6.0, 0.05)
		)
		row.add_child(all_btn)

		_squad_rows[rid] = {
			"count": count_lbl,
			"minus": minus_btn,
			"plus": plus_btn,
			"all": all_btn,
		}

	# Quick Preset Row
	var preset_hb := HBoxContainer.new()
	preset_hb.add_theme_constant_override("separation", 10)
	right_vb.add_child(preset_hb)

	var bal_btn := Button.new()
	bal_btn.text = "BALANCED UNLOCKED MIX"
	bal_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(bal_btn, UITheme.CYAN, 14)
	bal_btn.pressed.connect(func():
		GameState.apply_balanced_squad_preset()
		AudioManager.play_sfx("buy", -6.0, 0.05)
	)
	preset_hb.add_child(bal_btn)

	var tip := _make_label("Tip: Breach Vanguards shred the Flag • Riot Specialists guard it • Capture for 2X Coins!", UITheme.body_font(), 13, UITheme.GOLD)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	main_vb.add_child(tip)


func _refresh() -> void:
	if not is_inside_tree() or not _coins_lbl:
		return
	_coins_lbl.text = "%d CR" % GameState.coins

	var unlocked_count: int = 0
	for k in GameState.ROLE_ORDER:
		if GameState.is_role_owned(k):
			unlocked_count += 1

	for rid in GameState.ROLE_ORDER:
		var r: Dictionary = GameState.ROLES[rid]
		var accent: Color = r["accent"]
		var owned: bool = GameState.is_role_owned(rid)
		var equipped: bool = (GameState.player_role == rid)
		var prow: Dictionary = _player_rows[rid]
		var btn: Button = prow["btn"]
		var card: PanelContainer = prow["card"]

		if equipped:
			btn.text = "ACTIVE"
			btn.disabled = true
			card.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.08, 0.14, 0.22, 0.95), accent, 2, 4, 12, 8))
		elif owned:
			btn.text = "EQUIP"
			btn.disabled = false
			UITheme.style_button(btn, accent, 14)
			card.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.07, 0.09, 0.15, 0.92), Color(0.24, 0.34, 0.48), 1, 4, 12, 8))
		else:
			var cost: int = int(r["cost"])
			btn.text = "BUY %d CR" % cost
			btn.disabled = (GameState.coins < cost)
			UITheme.style_button(btn, UITheme.GOLD, 14)
			card.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.06, 0.07, 0.11, 0.88), Color(0.2, 0.24, 0.32), 1, 4, 12, 8))

		var srow: Dictionary = _squad_rows[rid]
		var count: int = int(GameState.squad_loadout.get(rid, 0))
		srow["count"].text = str(count)
		srow["minus"].disabled = (not owned) or count <= 0 or unlocked_count <= 1
		srow["plus"].disabled = (not owned) or count >= GameState.SQUAD_SIZE
		srow["all"].disabled = (not owned) or count == GameState.SQUAD_SIZE


func _make_label(text: String, font: Font, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l
