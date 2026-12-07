extends Node2D
class_name BulletManager

const MAX_BULLETS := 420

var bullets: Array[Dictionary] = []
var arena: Node2D = null
var vfx: VFXManager = null


func _ready() -> void:
	z_index = 20


func spawn_bullet(
	origin: Vector2,
	dir: Vector2,
	speed: float,
	damage: float,
	max_range: float,
	team: String,
	shooter_is_player: bool,
	pierce: int = 0,
	bullet_len: float = 15.0,
	bullet_width: float = 3.0,
	flag_mult: float = 1.0,
	door_mult: float = 1.0
) -> void:
	if bullets.size() >= MAX_BULLETS:
		bullets.remove_at(0)
	var col := Color(0.22, 0.95, 1.0) if team == "ally" else Color(1.0, 0.42, 0.16)
	if pierce > 0:
		col = Color(1.0, 0.86, 0.24) if team == "ally" else Color(1.0, 0.28, 0.35)
	elif shooter_is_player:
		col = Color(0.28, 1.0, 0.95)
	bullets.append({
		"pos": origin,
		"prev": origin,
		"dir": dir.normalized(),
		"speed": speed,
		"damage": damage,
		"flag_mult": flag_mult,
		"door_mult": door_mult,
		"dist": 0.0,
		"max_range": max_range,
		"team": team,
		"is_player": shooter_is_player,
		"pierce": pierce,
		"hit_ids": {},
		"color": col,
		"len": bullet_len,
		"width": bullet_width,
	})


func find_incoming_threat(pos: Vector2, my_team: String, radius: float = 120.0) -> Vector2:
	var r_sq := radius * radius
	for b in bullets:
		if b["team"] == my_team:
			continue
		var to_me: Vector2 = pos - b["pos"]
		var d_sq := to_me.length_squared()
		if d_sq > r_sq or d_sq < 4.0:
			continue
		var dir: Vector2 = b["dir"]
		if dir.dot(to_me.normalized()) > 0.72:
			return dir
	return Vector2.ZERO


func _physics_process(delta: float) -> void:
	if bullets.is_empty() or arena == null:
		return

	var space_state := get_world_2d().direct_space_state
	var combatants: Array = arena.get_active_combatants()
	var turrets: Array = arena.get_active_turrets()
	var flag_node = arena.objective_flag

	for i in range(bullets.size() - 1, -1, -1):
		var b := bullets[i]
		var prev_pos: Vector2 = b["pos"]
		var step: float = b["speed"] * delta
		var next_pos: Vector2 = prev_pos + b["dir"] * step
		b["prev"] = prev_pos
		b["pos"] = next_pos
		b["dist"] += step

		var destroyed := false

		# 1. Check static walls & breakable doors (collision mask 1)
		var q := PhysicsRayQueryParameters2D.create(prev_pos, next_pos, 1)
		var wall_hit := space_state.intersect_ray(q)
		if not wall_hit.is_empty():
			var hit_pos: Vector2 = wall_hit["position"]
			var collider = wall_hit["collider"]
			if collider and collider.has_method("take_damage"):
				collider.take_damage(b["damage"] * b["door_mult"], b["team"], b["is_player"])
			if vfx:
				vfx.spawn_hit_sparks(hit_pos, b["color"], 3)
			destroyed = true

		# 2. Check objective flag
		if not destroyed and flag_node and flag_node.owner_team != b["team"]:
			if _segment_circle_hit(prev_pos, next_pos, flag_node.global_position, 34.0):
				var fid: int = flag_node.get_instance_id()
				if not b["hit_ids"].has(fid):
					b["hit_ids"][fid] = true
					flag_node.take_damage(b["damage"] * b["flag_mult"], b["team"], b["is_player"])
					if vfx:
						vfx.spawn_hit_sparks(next_pos, b["color"], 4)
					if b["pierce"] > 0:
						b["pierce"] -= 1
					else:
						destroyed = true

		# 3. Check fragile auto-turrets
		if not destroyed:
			for t in turrets:
				if not is_instance_valid(t) or not t.is_alive or t.owner_team == b["team"]:
					continue
				if _segment_circle_hit(prev_pos, next_pos, t.global_position, 24.0):
					var tid: int = t.get_instance_id()
					if not b["hit_ids"].has(tid):
						b["hit_ids"][tid] = true
						t.take_damage(b["damage"], b["team"], b["is_player"])
						if vfx:
							vfx.spawn_hit_sparks(next_pos, Color(1.0, 0.72, 0.25), 5)
						if b["pierce"] > 0:
							b["pierce"] -= 1
						else:
							destroyed = true
							break

		# 4. Check combatants (player + 49 NPCs)
		if not destroyed:
			for c in combatants:
				if not is_instance_valid(c) or not c.is_alive or c.team == b["team"]:
					continue
				var cid: int = c.get_instance_id()
				if b["hit_ids"].has(cid):
					continue
				if _segment_circle_hit(prev_pos, next_pos, c.global_position, 19.0):
					# Brief respawn protection check
					if c.has_method("is_invulnerable") and c.is_invulnerable():
						b["hit_ids"][cid] = true
						continue
					# Directional shotgun shield check!
					if c.has_method("try_block_bullet") and c.try_block_bullet(b["dir"], b["damage"]):
						if vfx:
							vfx.spawn_hit_sparks(c.global_position - b["dir"] * 18.0, Color(0.3, 0.95, 1.0), 6)
						destroyed = true
						break
					b["hit_ids"][cid] = true
					c.take_damage(b["damage"], b["is_player"])
					if vfx:
						vfx.spawn_hit_sparks(c.global_position, b["color"], 4)
					if b["pierce"] > 0:
						b["pierce"] -= 1
					else:
						destroyed = true
						break

		if destroyed or b["dist"] >= b["max_range"]:
			bullets.remove_at(i)

	queue_redraw()


func _segment_circle_hit(a: Vector2, b: Vector2, center: Vector2, radius: float) -> bool:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq < 0.0001:
		return a.distance_squared_to(center) <= radius * radius
	var t := clampf((center - a).dot(ab) / len_sq, 0.0, 1.0)
	var closest := a + ab * t
	return closest.distance_squared_to(center) <= radius * radius


func _draw() -> void:
	for b in bullets:
		var pos: Vector2 = b["pos"]
		var tail: Vector2 = pos - b["dir"] * b["len"]
		var col: Color = b["color"]
		var w: float = b["width"]
		# Outer neon glow
		draw_line(tail, pos, Color(col.r, col.g, col.b, 0.45), w * 2.2)
		# Crisp core
		draw_line(tail.lerp(pos, 0.35), pos, Color(1.0, 1.0, 1.0, 0.95), w * 0.85)
