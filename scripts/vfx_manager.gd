extends Node2D
class_name VFXManager

var _particles: Array[Dictionary] = []
var _muzzles: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _slashes: Array[Dictionary] = []
var _tracers: Array[Dictionary] = []
var _afterimages: Array[Dictionary] = []
var _popups: Array[Dictionary] = []
var _font: Font


func _ready() -> void:
	z_index = 25
	_font = UITheme.bold_font()


func _process(delta: float) -> void:
	var dirty := false

	for i in range(_particles.size() - 1, -1, -1):
		var p := _particles[i]
		p["t"] += delta
		if p["t"] >= p["life"]:
			_particles.remove_at(i)
		else:
			p["pos"] += p["vel"] * delta
			p["vel"] *= pow(p["drag"], delta * 60.0)
			if p["grow"] != 0.0:
				p["size"] += p["grow"] * delta
		dirty = true

	for i in range(_muzzles.size() - 1, -1, -1):
		var m := _muzzles[i]
		m["t"] += delta
		if m["t"] >= m["life"]:
			_muzzles.remove_at(i)
		dirty = true

	for i in range(_rings.size() - 1, -1, -1):
		var r := _rings[i]
		r["t"] += delta
		if r["t"] >= r["life"]:
			_rings.remove_at(i)
		dirty = true

	for i in range(_slashes.size() - 1, -1, -1):
		var s := _slashes[i]
		s["t"] += delta
		if s["t"] >= s["life"]:
			_slashes.remove_at(i)
		dirty = true

	for i in range(_tracers.size() - 1, -1, -1):
		var tr := _tracers[i]
		tr["t"] += delta
		if tr["t"] >= tr["life"]:
			_tracers.remove_at(i)
		dirty = true

	for i in range(_afterimages.size() - 1, -1, -1):
		var af := _afterimages[i]
		af["t"] += delta
		if af["t"] >= af["life"]:
			_afterimages.remove_at(i)
		dirty = true

	for i in range(_popups.size() - 1, -1, -1):
		var pop := _popups[i]
		pop["t"] += delta
		if pop["t"] >= pop["life"]:
			_popups.remove_at(i)
		else:
			pop["pos"].y -= 34.0 * delta
		dirty = true

	if dirty or _particles.size() > 0 or _muzzles.size() > 0 or _rings.size() > 0 or _slashes.size() > 0 or _tracers.size() > 0 or _afterimages.size() > 0 or _popups.size() > 0:
		queue_redraw()


func spawn_melee_slash(pos: Vector2, angle: float, radius: float, arc_rad: float, color: Color) -> void:
	if _slashes.size() > 40:
		_slashes.remove_at(0)
	_slashes.append({
		"pos": pos,
		"angle": angle,
		"radius": radius,
		"arc": arc_rad,
		"color": color,
		"t": 0.0,
		"life": 0.18,
	})


func spawn_rail_tracer(from_pos: Vector2, to_pos: Vector2, color: Color) -> void:
	if _tracers.size() > 30:
		_tracers.remove_at(0)
	_tracers.append({
		"from": from_pos,
		"to": to_pos,
		"color": color,
		"t": 0.0,
		"life": 0.16,
	})


func spawn_dodge_afterimage(pos: Vector2, color: Color) -> void:
	if _afterimages.size() > 40:
		_afterimages.remove_at(0)
	_afterimages.append({
		"pos": pos,
		"color": color,
		"t": 0.0,
		"life": 0.22,
	})


func spawn_muzzle_flash(pos: Vector2, angle: float, color: Color, scale_mult: float = 1.0) -> void:
	_muzzles.append({
		"pos": pos,
		"angle": angle,
		"scale": scale_mult,
		"color": color,
		"t": 0.0,
		"life": 0.08,
	})
	for _i in range(3):
		var spread := randf_range(-0.42, 0.42)
		var spd := randf_range(95.0, 210.0) * scale_mult
		_particles.append({
			"pos": pos,
			"vel": Vector2.RIGHT.rotated(angle + spread) * spd,
			"size": randf_range(2.2, 4.0) * scale_mult,
			"grow": -12.0,
			"color": Color(1.0, 0.96, 0.78) if randf() < 0.5 else color,
			"t": 0.0,
			"life": randf_range(0.08, 0.16),
			"drag": 0.88,
			"smoke": false,
		})


func spawn_hit_sparks(pos: Vector2, color: Color, count: int = 5) -> void:
	for _i in range(count):
		var ang := randf() * TAU
		var spd := randf_range(70.0, 210.0)
		_particles.append({
			"pos": pos,
			"vel": Vector2.RIGHT.rotated(ang) * spd,
			"size": randf_range(2.5, 4.5),
			"grow": -4.0,
			"color": color,
			"t": 0.0,
			"life": randf_range(0.14, 0.28),
			"drag": 0.92,
			"smoke": false,
		})


func spawn_smoky_explosion(pos: Vector2, radius: float = 64.0, accent: Color = Color(1.0, 0.5, 0.15)) -> void:
	spawn_ring(pos, radius * 1.15, accent, 0.35, 4.0)
	for _i in range(14):
		var ang := randf() * TAU
		var spd := randf_range(25.0, 120.0)
		var shade := randf_range(0.12, 0.26)
		_particles.append({
			"pos": pos + Vector2.RIGHT.rotated(ang) * randf_range(0.0, 16.0),
			"vel": Vector2.RIGHT.rotated(ang) * spd,
			"size": randf_range(12.0, 22.0),
			"grow": randf_range(16.0, 28.0),
			"color": Color(shade, shade, shade + 0.04, 0.85),
			"t": 0.0,
			"life": randf_range(0.65, 1.25),
			"drag": 0.93,
			"smoke": true,
		})
	for _i in range(16):
		var ang := randf() * TAU
		var spd := randf_range(100.0, 290.0)
		_particles.append({
			"pos": pos,
			"vel": Vector2.RIGHT.rotated(ang) * spd,
			"size": randf_range(3.0, 6.0),
			"grow": -5.0,
			"color": accent if randf() < 0.65 else Color(1.0, 0.92, 0.55),
			"t": 0.0,
			"life": randf_range(0.22, 0.48),
			"drag": 0.91,
			"smoke": false,
		})


func spawn_ring(pos: Vector2, max_radius: float, color: Color, life: float = 0.28, width: float = 3.0) -> void:
	_rings.append({
		"pos": pos,
		"max_r": max_radius,
		"color": color,
		"t": 0.0,
		"life": life,
		"width": width,
	})


func spawn_popup(pos: Vector2, text: String, color: Color = Color.WHITE) -> void:
	if _popups.size() > 36:
		_popups.remove_at(0)
	_popups.append({
		"pos": pos + Vector2(randf_range(-10.0, 10.0), -18.0),
		"text": text,
		"color": color,
		"t": 0.0,
		"life": 0.85,
	})


func _draw() -> void:
	# 0. Dodge afterimages
	for af in _afterimages:
		var frac: float = 1.0 - (af["t"] / af["life"])
		var col: Color = af["color"]
		col.a = frac * 0.52
		draw_circle(af["pos"], 14.0 * (0.7 + 0.3 * frac), col)
		draw_arc(af["pos"], 17.0, 0.0, TAU, 16, Color(1.0, 1.0, 1.0, frac * 0.45), 1.8)

	# 1. Rings
	for r in _rings:
		var prog: float = r["t"] / r["life"]
		var col: Color = r["color"]
		col.a *= (1.0 - prog)
		draw_arc(r["pos"], lerpf(8.0, r["max_r"], prog), 0.0, TAU, 24, col, r["width"] * (1.0 - prog * 0.5))

	# 1b. Melee plasma slash arcs
	for s in _slashes:
		var prog: float = s["t"] / s["life"]
		var frac: float = 1.0 - prog
		var col: Color = s["color"]
		var half_arc: float = s["arc"] * 0.5
		var a0: float = s["angle"] - half_arc
		var a1: float = s["angle"] + half_arc
		var rad: float = s["radius"] * (0.78 + 0.24 * prog)
		draw_arc(s["pos"], rad, a0, a1, 18, Color(col.r, col.g, col.b, frac * 0.85), 12.0 * frac + 2.0)
		draw_arc(s["pos"], rad * 0.88, a0 + 0.08, a1 - 0.08, 16, Color(1.0, 1.0, 1.0, frac * 0.92), 4.0 * frac + 1.0)

	# 1c. Railgun lingering tracers
	for tr in _tracers:
		var frac: float = 1.0 - (tr["t"] / tr["life"])
		var col: Color = tr["color"]
		draw_line(tr["from"], tr["to"], Color(col.r, col.g, col.b, frac * 0.55), 7.0 * frac + 1.0)
		draw_line(tr["from"], tr["to"], Color(1.0, 1.0, 1.0, frac * 0.92), 2.4 * frac)

	# 2. Particles (smoke first, then bright pixel sparks)
	for p in _particles:
		if not p["smoke"]:
			continue
		var frac: float = 1.0 - (p["t"] / p["life"])
		var col: Color = p["color"]
		col.a *= frac
		var sz: float = maxf(2.0, p["size"])
		draw_circle(p["pos"], sz, col)

	for p in _particles:
		if p["smoke"]:
			continue
		var frac: float = 1.0 - (p["t"] / p["life"])
		var col: Color = p["color"]
		col.a *= frac
		var sz: float = maxf(1.5, p["size"])
		draw_rect(Rect2(p["pos"] - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), col)

	# 3. Crisp neon cyberpunk muzzle flashes
	for m in _muzzles:
		var frac: float = 1.0 - (m["t"] / m["life"])
		var s: float = m["scale"] * (0.65 + 0.55 * frac)
		var pos: Vector2 = m["pos"]
		var dir: Vector2 = Vector2.RIGHT.rotated(m["angle"])
		var perp: Vector2 = Vector2(-dir.y, dir.x)
		var col: Color = m["color"]
		col.a = frac * 0.92
		var tip := pos + dir * (16.0 * s)
		var side_a := pos + dir * (3.0 * s) + perp * (7.0 * s)
		var side_b := pos + dir * (3.0 * s) - perp * (7.0 * s)
		var back := pos - dir * (3.0 * s)
		draw_colored_polygon(PackedVector2Array([back, side_a, tip, side_b]), col)
		draw_circle(pos + dir * (3.0 * s), 5.5 * s, Color(1.0, 0.98, 0.88, frac))

	# 4. Floating popups
	if _font:
		for pop in _popups:
			var frac: float = 1.0 - (pop["t"] / pop["life"])
			var col: Color = pop["color"]
			col.a = clampf(frac * 1.5, 0.0, 1.0)
			var outline := Color(0.0, 0.0, 0.0, col.a * 0.85)
			var text: String = pop["text"]
			var pos: Vector2 = pop["pos"]
			draw_string_outline(_font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, -1, 14, 3, outline)
			draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, -1, 14, col)
