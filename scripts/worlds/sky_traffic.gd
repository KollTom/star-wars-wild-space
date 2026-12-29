class_name SkyTraffic
extends Node3D

# Real shootable, crashable, burnable ambient patrol starships using AAA GLB hulls.
# Zero dummy BoxMesh ships — every craft has collision shapes, shields/hull, probabilistic
# localized hull fires, explosive wreckage breakup, Force Telekinesis mass, and respawn loop.

class TrafficShip extends CharacterBody3D:
	var ship_id: String = "xwing"
	var display_name: String = "Patrol Craft"
	var max_hull: float = 130.0
	var hull: float = 130.0
	var max_shields: float = 60.0
	var shields: float = 60.0
	var hit_radius: float = 6.2
	var mass_kg: float = 5500.0
	var is_dead: bool = false
	var orbit_radius: float = 140.0
	var orbit_height: float = 78.0
	var orbit_speed: float = 0.14
	var phase: float = 0.0
	var _active_fires: Array[Dictionary] = []
	var _model: Node3D
	var _col: CollisionShape3D

	func configure(spec_d: Dictionary) -> void:
		ship_id = str(spec_d.get("id", "xwing"))
		display_name = str(spec_d.get("name", "Patrol Craft"))
		max_hull = float(spec_d.get("hull", 130.0))
		hull = max_hull
		max_shields = float(spec_d.get("shields", 60.0))
		shields = max_shields
		hit_radius = float(spec_d.get("hit_radius", 6.2))
		mass_kg = float(spec_d.get("mass_kg", 5500.0))
		orbit_radius = float(spec_d.get("radius", 140.0))
		orbit_height = float(spec_d.get("height", 78.0))
		orbit_speed = float(spec_d.get("speed", 0.14))
		phase = float(spec_d.get("phase", 0.0))

		add_to_group("targetable_ships")
		add_to_group("ambient_ships")
		collision_layer = (1 << 0) | (1 << 3)
		collision_mask = 0

		_col = CollisionShape3D.new()
		var sp := SphereShape3D.new()
		sp.radius = maxf(3.2, hit_radius * 0.72)
		_col.shape = sp
		add_child(_col)

		var mpath: String = str(spec_d.get("model_path", ""))
		if mpath != "" and ResourceLoader.exists(mpath):
			var ps := load(mpath) as PackedScene
			if ps != null:
				_model = ps.instantiate() as Node3D
				add_child(_model)
				for node in _model.find_children("*", "GeometryInstance3D", true, false):
					(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				for node in _model.find_children("*", "CollisionObject3D", true, false):
					var co := node as CollisionObject3D
					co.collision_layer = 0
					co.collision_mask = 0
				for node in _model.find_children("*", "RayCast3D", true, false):
					(node as RayCast3D).enabled = false

	func get_tk_mass_kg() -> float:
		return mass_kg

	func get_active_fire_count() -> int:
		return _active_fires.size()

	func receive_projectile_hit(raw_damage: float, world_hit_pos: Vector3, calibre: String = "small_arms") -> Dictionary:
		if is_dead:
			return {"effective_damage": 0.0, "hull_damage": 0.0, "ignited": false, "fire_count": 0, "destroyed": true}
		var dmg_mult: float = 0.35 if calibre == "small_arms" else (1.5 if calibre == "heavy_cannon" else 1.0)
		var ign_chance: float = 0.18 if calibre == "small_arms" else (0.40 if calibre == "heavy_cannon" else 0.30)
		var eff_dmg: float = maxf(0.5, raw_damage * dmg_mult)
		var shd_abs: float = minf(shields, eff_dmg)
		shields -= shd_abs
		var hull_dmg: float = eff_dmg - shd_abs
		hull = maxf(0.0, hull - hull_dmg)
		var ignited: bool = false
		if _active_fires.size() < 2 and randf() < (ign_chance if shields <= 0.0 else ign_chance * 0.35):
			var lpos: Vector3 = to_local(world_hit_pos)
			var fn: Node3D = VehicleCrashFX.spawn_local_fire_node(self, lpos, 0.95)
			_active_fires.append({"node": fn, "age": 0.0, "extinguish_time": randf_range(4.0, 8.5), "tick_timer": 1.4})
			ignited = true
		if hull <= 0.0:
			_destroy(world_hit_pos)
		return {"effective_damage": eff_dmg, "hull_damage": hull_dmg, "ignited": ignited, "fire_count": _active_fires.size(), "destroyed": is_dead}

	func apply_damage(amount: float) -> bool:
		var r: Dictionary = receive_projectile_hit(amount, global_position, "fighter_laser")
		return bool(r["destroyed"])

	func apply_ship_collision(impact_speed: float, hit_pos: Vector3) -> void:
		if is_dead:
			return
		receive_projectile_hit(clampf(impact_speed * 4.5, 45.0, 260.0), hit_pos, "heavy_cannon")

	func _clear_fires() -> void:
		for f in _active_fires:
			var fn: Node = f.get("node", null)
			if fn != null and is_instance_valid(fn):
				fn.queue_free()
		_active_fires.clear()

	func _destroy(hit_pos: Vector3) -> void:
		if is_dead:
			return
		is_dead = true
		collision_layer = 0
		visible = false
		_clear_fires()
		AudioDirector.play_sfx("ship_explosion", -3.0, 0.08)
		var p_n: Node = get_tree().current_scene if (get_tree() != null and get_tree().current_scene != null) else get_tree().root
		if p_n != null:
			VehicleCrashFX.spawn_impact_vfx(p_n, hit_pos, "catastrophic")
			VehicleCrashFX.spawn_wreckage_breakup(p_n, global_transform, velocity, Color(0.48, 0.46, 0.44), 0.95)
		if HolonetNet != null and not HolonetNet.active_hero.is_empty():
			var st := HeroStats.new()
			st.load_from_hero_dict(HolonetNet.active_hero)
			st.grant_xp(65, "space_combat")
			st.credits += 30
			HolonetNet.save_hero_progress(st.to_progress_dict())
			GameEvents.toast_message.emit("%s downed · +65 XP · +30 cr" % display_name)
		get_tree().create_timer(24.0).timeout.connect(func() -> void:
			if is_instance_valid(self):
				hull = max_hull
				shields = max_shields
				is_dead = false
				visible = true
				collision_layer = (1 << 0) | (1 << 3))

	func _physics_process(delta: float) -> void:
		if is_dead:
			return
		# Localized hull fires tick & mostly self-extinguish cleanly!
		if not _active_fires.is_empty():
			var rm: Array[int] = []
			for i in _active_fires.size():
				var f: Dictionary = _active_fires[i]
				f["age"] = float(f["age"]) + delta
				f["tick_timer"] = float(f["tick_timer"]) - delta
				if float(f["tick_timer"]) <= 0.0:
					f["tick_timer"] = 1.4
					hull = maxf(0.0, hull - 4.0)
					if hull <= 0.0:
						_destroy(global_position)
						return
				if float(f["age"]) >= float(f["extinguish_time"]):
					if randf() < 0.72:
						rm.append(i)
					else:
						f["extinguish_time"] = float(f["age"]) + randf_range(3.0, 5.5)
			for ri in range(rm.size() - 1, -1, -1):
				var idx: int = rm[ri]
				var fn: Node = _active_fires[idx].get("node", null)
				if fn != null and is_instance_valid(fn):
					fn.queue_free()
				_active_fires.remove_at(idx)

		phase += orbit_speed * delta
		var pos := Vector3(cos(phase) * orbit_radius, orbit_height + sin(phase * 2.0) * 5.0, sin(phase) * orbit_radius - 20.0)
		var next_pos := Vector3(cos(phase + 0.08) * orbit_radius, orbit_height + sin((phase + 0.08) * 2.0) * 5.0, sin(phase + 0.08) * orbit_radius - 20.0)
		velocity = (next_pos - pos) / maxf(0.08 / maxf(orbit_speed, 0.01), 0.1)
		position = pos
		look_at(global_position + (next_pos - pos).normalized(), Vector3.UP)


func _ready() -> void:
	var roster: Array[Dictionary] = [
		{"id": "xwing",            "name": "Frontier X-Wing",      "model_path": "res://assets/models/ships/ship_xwing.glb",            "hull": 140.0, "shields": 70.0,  "hit_radius": 6.4, "mass_kg": 5800.0,  "radius": 115.0, "height": 68.0,  "speed": 0.15, "phase": 0.0},
		{"id": "delta7",           "name": "Courier Delta-7",      "model_path": "res://assets/models/ships/ship_delta7.glb",           "hull": 110.0, "shields": 55.0,  "hit_radius": 5.4, "mass_kg": 3900.0,  "radius": 142.0, "height": 84.0,  "speed": 0.18, "phase": 1.3},
		{"id": "uwing",            "name": "Supply U-Wing",        "model_path": "res://assets/models/ships/ship_uwing.glb",            "hull": 210.0, "shields": 100.0, "hit_radius": 8.6, "mass_kg": 12800.0, "radius": 172.0, "height": 98.0,  "speed": 0.11, "phase": 2.5},
		{"id": "tie_ln",           "name": "Patrol TIE/ln",        "model_path": "res://assets/models/ships/ship_tie_ln.glb",           "hull": 105.0, "shields": 30.0,  "hit_radius": 5.4, "mass_kg": 4200.0,  "radius": 202.0, "height": 116.0, "speed": 0.17, "phase": 3.8},
		{"id": "wildspace_custom", "name": "Outrigger Freighter",  "model_path": "res://assets/models/ships/ship_wildspace_custom.glb", "hull": 195.0, "shields": 90.0,  "hit_radius": 7.8, "mass_kg": 13600.0, "radius": 232.0, "height": 132.0, "speed": 0.10, "phase": 5.1},
	]
	for i in roster.size():
		var ts := TrafficShip.new()
		ts.name = "TrafficShip_%d" % i
		add_child(ts)
		ts.configure(roster[i])
