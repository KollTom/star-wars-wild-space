class_name MissionDirector
extends Node3D

# Puts the active missions into the world: sets, enemies, things to use, consoles, races, boarding and radio lines.
# What to build comes from MissionScenarios; progress goes through MissionManager.record_event like everything else.
# shortcut: every co-op player runs their own enemies, a team mission (TeamMission) shares what they add up to; sync the
# enemies themselves if friends should fight side by side.

const NPC_SCENE := preload("res://scenes/npcs/frontier_npc.tscn")
const SPACE_BUILD_DIST: float = 6000.0
const SPACE_DROP_DIST: float = 9000.0
const DOCK_DIST: float = 170.0
const DOCK_SPEED: float = 60.0
const COMMS_SEC: float = 5.5
const MAX_TIES_ALIVE: int = 4
const PRIZE_MIN_Y: float = 1300.0
const REWARD_CARD_SEC: float = 7.0
# What to press for something the hero has just built for the first time; {action} becomes the player's own key
const KEY_HINTS: Dictionary = {
	"dl44_pistol": "Your first blaster. Draw it with {weapon_blaster}, fire with {attack_primary} and hold {block_deflect} to aim.",
	"e11s_carbine": "The carbine is ready. Draw it with {weapon_blaster}, fire with {attack_primary} and hold {block_deflect} to aim.",
	"dlt19x_sniper": "The long rifle is ready. Draw it with {weapon_blaster} and hold {block_deflect} to look through the scope.",
	"z6_repeater": "The machine gun is ready. Draw it with {weapon_blaster} and hold {attack_primary}: the barrels need a moment to spin up. Let go before the ring around your crosshair is full, or it overheats.",
	"exile_saber": "Your own lightsaber. Draw it with {weapon_saber}, strike with {attack_primary} and hold {block_deflect} to block. Block at the last moment to send bolts back.",
	"grappling_hook": "The Grappling Hook sits on your belt. Look at a ledge or a wall and press {grapple} to pull yourself over.",
	"thermal_detonator": "Detonators are on your belt. Take one with {throw_grenade}, aim with {block_deflect} and throw with {attack_primary}.",
	"ion_emp_grenade": "Ion grenades are on your belt. Take one with {throw_grenade}, aim with {block_deflect} and throw with {attack_primary}.",
	"cryo_concussion": "Cryo grenades are on your belt. Take one with {throw_grenade}, aim with {block_deflect} and throw with {attack_primary}.",
	"gas_filter": "The filter is in your helmet and works by itself. It lasts three minutes in gas, then it needs fresh air to clear.",
	"scout_visor": "The visor is on. Hold {helmet_wheel} to choose what it shows you.",
}


class Run:
	var mid: String
	var mission: Dictionary
	var sc: Dictionary
	var site: Vector2
	var root: Node3D  # moves with the wrapping planet or with the space sector
	var base_y: float = 0.0
	var step: int = -1
	var live: bool = false  # the current step's content exists
	var foes: Array[Dictionary] = []  # {npc, dead}
	var ties: Array[AIStarfighter] = []
	var points: Array[Dictionary] = []  # {node, def, done, kind}
	var spawned: Array = []  # everything this step put into the world, and every enemy so far; goes when the step starts over
	var holding: bool = false  # enemies wait until the lines (or the scene) that announce them are over
	var marker: Node3D
	var gate: Node3D
	var boss: Node3D
	var host: Node3D
	var timer: float = 0.0
	var wave_on: bool = false
	var race_idx: int = -1
	var spawned_ties: int = 0
	var pack: CalfPack
	var prize: bool = false  # the hacked host ship can be flown until the player leaves it
	var barge: Node3D
	var cork: Node3D  # the rescue capsule beside the canyon shelter
	var guest: FrontierNPC  # Hollis, while outside the door
	var signal_light: Node3D  # on the shelter's roof
	var song: Array[int] = []  # the crystals of this round, in the order they ring
	var heard: int = 0  # how many the hero has repeated
	var sing: int = -1  # the next one to ring, below 0 = the hero's turn
	var sailed: float = -1.0  # metres along the barge's route, below 0 while it waits for the hero


var world: Node  # mos_vespera.gd
var station: DeathStar  # only for "The Death Star Approaches"
var runs: Dictionary = {}
var docked: Run
var _docked_ship: SixDofShip
var _on_pad: bool = false
var _flying_prize: bool = false
var _prize_dock: Transform3D  # the player's own ship, relative to the hacked one
var _fell_in: Run
var _sync_t: float = 0.0
var _nila: CalfMind
var _nila_hint_t: float = 0.0
var _returned: Dictionary = {}  # name in RETURNED -> node
var _friend_barges: Dictionary = {}  # peer id -> {"root", "barge", "at" (metres), "heard" (msec), "ride", "crew" (peer ids)}
var _givers_t: float = 0.0
var _near: Dictionary = {}
var _comms: Array = []  # [speaker, line, mission id, step]
var _comms_now: Array = ["", "", "", -1]
const SONG_COLORS: Array[Color] = [Color(0.10, 0.85, 1.0), Color(1.0, 0.62, 0.12), Color(0.72, 0.35, 1.0), Color(0.35, 1.0, 0.35), Color(1.0, 0.3, 0.35)]
const MARK_LAST_FOES: int = 2  # the blue beam points at enemies once only this many are left
var _comms_t: float = 0.0
var _comms_seen: Dictionary = {}
var _res: Dictionary = {}
var _layer: CanvasLayer
var _panel: PanelContainer
var _title: Label
var _info: Label
var _bar: ProgressBar
var _comms_panel: PanelContainer
var _comms_lbl: RichTextLabel
var _fade: ColorRect
var _reward_layer: CanvasLayer
var _own_dialogue: bool = false  # the open dialogue belongs to a mission, the journal finds it there
var _wall_mat: ShaderMaterial
var _before_scene: Dictionary = {}


func _ready() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 7
	add_child(_layer)
	_panel = PanelContainer.new()
	FrontierTheme.apply_panel(_panel, false, 16, 8)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_panel.offset_top = 64.0
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(box)
	_title = _make_label(box, 17, FrontierTheme.COL_INK)
	_info = _make_label(box, 15, FrontierTheme.COL_BRASS_BRIGHT)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(380.0, 12.0)
	_bar.show_percentage = false
	FrontierTheme.apply_bar(_bar, FrontierTheme.COL_HP)
	box.add_child(_bar)
	_layer.add_child(_panel)
	_comms_panel = PanelContainer.new()
	FrontierTheme.apply_panel(_comms_panel, false, 18, 10)
	_comms_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_comms_panel.offset_top = -196.0
	_comms_panel.offset_bottom = -196.0
	_comms_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_comms_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_comms_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_comms_lbl = RichTextLabel.new()
	_comms_lbl.bbcode_enabled = true
	_comms_lbl.fit_content = true
	_comms_lbl.custom_minimum_size = Vector2(700.0, 0.0)
	_comms_lbl.add_theme_font_size_override("normal_font_size", 20)
	_comms_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_comms_panel.add_child(_comms_lbl)
	_layer.add_child(_comms_panel)
	_fade = ColorRect.new()
	_fade.color = Color(0.0, 0.0, 0.0, 0.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_fade)
	_panel.visible = false
	_comms_panel.visible = false
	_reward_layer = CanvasLayer.new()
	_reward_layer.layer = 12  # above the mission table
	add_child(_reward_layer)
	_wall_mat = ShaderMaterial.new()
	_wall_mat.shader = load("res://assets/shaders/seen_through_walls.gdshader")
	add_to_group("mission_director")
	station = DeathStar.new(self)
	add_child(station)
	HolonetNet.world_received.connect(_on_barge_news)
	if world._canyon_gas != null:
		world._canyon_gas.post_opened.connect(_on_post_opened)
	GameEvents.player_death_state_changed.connect(_on_hero_down)
	GameEvents.mission_completed.connect(_show_reward)
	GameEvents.dialogue_choice_requested.connect(func(who: String, role: String, lines: PackedStringArray, _answers: PackedStringArray, _picked: Callable) -> void:
		world._hero.stats.remember_talk(who, role, Array(lines)))
	GameEvents.dialogue_requested.connect(func(who: String, role: String, lines: PackedStringArray) -> void:
		if not _own_dialogue:
			world._hero.stats.remember_talk(who, role, Array(lines)))


func _make_label(parent: Node, size: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l


# ---------------------------------------------------------------- main loop

func _process(delta: float) -> void:
	var hero: Node3D = world._hero
	if hero == null or hero.get("stats") == null:
		return
	_sync_t -= delta
	if _sync_t <= 0.0:
		_sync_t = 0.25
		_keep_calf()
		_sync_runs()
	_givers_t -= delta
	if _givers_t <= 0.0:
		_givers_t = 2.0
		_mark_givers()
		_keep_returned()
	for run: Run in runs.values():
		if run.live:
			if _step_def(run.sc, run.step).has("eruption") and world._ignis_weather != null and _hero_dist(run) < 220.0:
				world._ignis_weather.force_eruption()
			if _step_def(run.sc, run.step).has("hush") and world._virelia_weather != null and _hero_dist(run) < 260.0:
				world._virelia_weather.force_hush()
			_tick_holding(run)
			_tick_step(run, delta)
		if run.sc.has("cork") and run.step >= 0:
			_tick_cork(run)
		if run.mid == DeathStar.MID:
			station.tick(run, delta)
	_tick_comms(delta)
	_update_panel()


func _physics_process(_delta: float) -> void:
	for run: Run in runs.values():
		if run.sc.has("space") and is_instance_valid(run.root):
			var want: Vector3 = _space_pos(run.sc)
			var shift: Vector3 = want - run.root.global_position
			if shift.length_squared() > 0.01:
				run.root.global_position = want
				for t in run.ties:
					if is_instance_valid(t):
						t.patrol_center += shift
	for run: Run in runs.values():
		if run.sailed >= 0.0:
			_sail(run, _delta)
	for pid: int in _friend_barges.keys():
		_sail_friend(pid, _delta)
	if _flying_prize:
		_tick_prize_flight()
	if docked != null:
		_keep_hero_on_deck()


func _sync_runs() -> void:
	var st: HeroStats = world._hero.stats
	var wanted: Dictionary = {}
	for m in st.active_missions:
		var sc: Dictionary = MissionScenarios.get_for(m)
		if sc.is_empty():
			continue
		var mid: String = str(m["mission_id"])
		var step: int = MissionManager.current_step(m)
		if step >= 0:
			var d: Dictionary = _step_def(sc, step)
			if str(m["steps"][step].get("kind", "")) == "planet_visit" and not world._in_orbit_view:
				world._mission_mgr.record_event(st, "planet_visit", {"planet": world._current_system_planet}, world._hero)  # may already be there
				continue
			if not d.has("type"):
				_say_step(mid, step, d)  # nothing to build here, e.g. "talk to someone in town"
		if not _should_exist(m, sc, runs.get(mid)):
			continue
		wanted[mid] = true
		var run: Run = runs.get(mid)
		if run == null:
			if not _models_loaded(sc):
				continue
			run = _build_run(m, sc)
			runs[mid] = run
		run.mission = m
		if step != run.step:
			_enter_step(run, step)
		if not run.live and step >= 0 and _hero_dist(run) < _spawn_range(run):
			_spawn_step(run)
	for mid in runs.keys():
		if not wanted.has(mid) and runs[mid] != docked:
			_drop_run(runs[mid])
			runs.erase(mid)


func _should_exist(m: Dictionary, sc: Dictionary, run: Run) -> bool:
	if sc.has("space"):
		if not world._in_orbit_view or (str(sc["space"]) == "death_star" and not UnifiedSpaceSector.station_here):
			return false
		var d: float = _space_pos(sc).distance_to(_observer())
		return d < (SPACE_BUILD_DIST if run == null else SPACE_DROP_DIST)
	if world._in_orbit_view or world._current_system_planet != str(sc["planet"]):
		return false
	# A finished site stays until the hero has collected the reward
	return MissionManager.is_mission_active(world._hero.stats, str(m["mission_id"]))


func _models_loaded(sc: Dictionary) -> bool:
	var paths: Array[String] = []
	for p in (sc.get("props", []) as Array):
		if not str(p["model"]).begins_with("ship:"):
			paths.append(_path(str(p["model"])))
	if sc.has("gate"):
		paths.append(_path(str(sc["gate"]["model"])))
	var host: Dictionary = sc.get("host", {})
	if host.has("model"):
		paths.append(_path(str(host["model"])))
	elif host.has("ship"):
		paths.append(str(ShipCatalog.get_spec(str(host["ship"]))["model_path"]))
	if DisplayServer.get_name() == "headless":
		return true
	var ready: bool = true
	for p in paths:
		if _res.has(p):
			continue
		match ResourceLoader.load_threaded_get_status(p):
			ResourceLoader.THREAD_LOAD_LOADED:
				_res[p] = ResourceLoader.load_threaded_get(p)
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				ready = false
			_:
				ready = ResourceLoader.load_threaded_request(p) != OK and ready
	return ready


# ---------------------------------------------------------------- building

func _build_run(m: Dictionary, sc: Dictionary) -> Run:
	var run := Run.new()
	run.mid = str(m["mission_id"])
	run.mission = m
	run.sc = sc
	run.root = Node3D.new()
	run.root.name = "Mission_" + run.mid.validate_node_name()
	if sc.has("space"):
		add_child(run.root)
		run.root.global_position = _space_pos(sc)
	else:
		run.site = MissionScenarios.site_of(sc, run.mid)
		run.base_y = _ground(run.site.x, run.site.y)
		_planet_group().add_child(run.root)
		run.root.position = Vector3(run.site.x, 0.0, run.site.y)
		_wrap_list().append({"node": run.root, "base_xz": run.site})
		world._last_wrap_obs_xz = Vector2(1e9, 1e9)  # puts the new site on the hero's side of the planet
	for p in (sc.get("props", []) as Array):
		_place(run, str(p["model"]), p["pos"], float(p.get("yaw", 0.0)), str(p.get("at", "")))
	for f in (sc.get("smoke", []) as Array):
		var fire: Node3D = VehicleCrashFX.spawn_local_fire_node(run.root, _local(run, f), 2.0)
		if fire != null:
			fire.name = "WreckFire"
	if sc.has("survivor"):
		var s := NPC_SCENE.instantiate() as FrontierNPC
		s.role = FrontierNPC.Role.CANTINA_PATRON
		s.display_name = "Survivor"
		s.visual_variant = "scout"
		s.planet_id = str(sc.get("planet", "kessara"))
		s.can_talk = true
		s.npc_role_title = "Stranded Pilot"
		s.dialogue_lines = PackedStringArray(["You came. I thought the only ones listening out here were raiders.", "The recorder has our last heading. If you can open it, they have a chance."])
		run.root.add_child(s)
		s.position = _local(run, sc["survivor"]) + Vector3.UP * 0.3
		s._home_local = s.position
	if sc.has("host"):
		_build_host(run)
	if sc.has("cork") and MissionManager.current_step(m) in range(0, CORK_STEP + 1):
		run.cork = _place(run, "rescue_cork", sc["cork"], 30.0)
	if sc.has("cork"):  # the light that the Canyon Watcher sees
		run.signal_light = CanyonGas.halo(9.0)
		((run.signal_light as MeshInstance3D).mesh.surface_get_material(0) as StandardMaterial3D).albedo_color = Color(1.0, 0.86, 0.5)
		run.root.add_child(run.signal_light)
		run.signal_light.position = _local(run, Vector3.ZERO) + Vector3(0.9, 4.96, 2.2).rotated(Vector3.UP, deg_to_rad(42.0))
	return run


func _build_host(run: Run) -> void:
	var h: Dictionary = run.sc["host"]
	if h.has("model"):
		run.host = _place(run, str(h["model"]), Vector3.ZERO, 0.0)
	else:
		run.host = _make_hull(run, str(h["ship"]), Vector3.ZERO, float(h.get("yaw", 0.0)))


# A whole ship from the game used as scenery you can walk through
func _make_hull(run: Run, ship_id: String, pos: Vector3, yaw: float) -> SixDofShip:
	var ship := SixDofShip.new()
	ship.name = "MissionHull"
	run.root.add_child(ship)
	ship.load_ship_spec(ShipCatalog.get_spec(ship_id))
	ship.set_parked_collision_state()
	ship.remove_from_group("targetable_ships")
	ship.hull = 1e9
	ship.max_hull = 1e9
	ship.is_landed = run.sc.has("planet")
	ship.position = _local(run, pos) + (Vector3.UP * ship.bottom_offset if run.sc.has("planet") or run.sc.get("host", {}).has("model") else Vector3.ZERO)
	ship.rotation.y = deg_to_rad(yaw)
	ship.set_physics_process(false)
	return ship


func _place(run: Run, model: String, pos: Vector3, yaw: float, at: String = "", solid: bool = true) -> Node3D:
	if model.begins_with("ship:"):
		return _make_hull(run, model.trim_prefix("ship:"), pos, yaw)
	var path: String = _path(model)
	var ps: PackedScene = _res.get(path, null)
	if ps == null:
		ps = load(path) as PackedScene
		_res[path] = ps
	var inst := ps.instantiate() as Node3D
	run.root.add_child(inst)
	inst.position = _local(run, pos, at)
	inst.rotation.y = deg_to_rad(yaw)
	if path.contains("/vehicles/"):
		inst.add_to_group(SaberCuts.GROUP)
	for n in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if solid and mi.mesh != null and not (path.contains("death_star_interior") and (mi.name.begins_with("Detail") or mi.name == "PipeFan")):
			mi.create_trimesh_collision()
			for b in mi.get_children():
				if b is StaticBody3D:
					b.collision_layer = 1 << 0
					b.collision_mask = 0
					for cs in b.get_children():
						if cs is CollisionShape3D and cs.shape is ConcavePolygonShape3D:
							cs.shape.backface_collision = true
	return inst


func _drop_run(run: Run) -> void:
	_drop_pack(run)
	for list in [world._wrap_entries, world._ignis_wrap_entries, world._virelia_wrap_entries]:
		for i in range(list.size() - 1, -1, -1):
			if not is_instance_valid(list[i]["node"]) or list[i]["node"] == run.root:
				list.remove_at(i)
	if is_instance_valid(run.root):
		run.root.queue_free()
	if _near.get("run") == run:
		_near = {}


# ---------------------------------------------------------------- steps

func _step_def(sc: Dictionary, step: int) -> Dictionary:
	var steps: Array = sc.get("steps", [])
	return steps[step] if step >= 0 and step < steps.size() else {}


func _enter_step(run: Run, step: int) -> void:
	if run.sailed >= 0.0 and step > run.step:  # a friend finished the ride for the team
		_put_on_spot("imperial_pier")
	run.step = step
	run.live = false
	run.wave_on = false
	run.race_idx = -1
	run.timer = 0.0
	run.spawned_ties = 0
	run.sailed = -1.0
	run.song.clear()
	run.foes.clear()  # leftovers of the last step stay in the world but no longer count
	for p in run.points:
		if is_instance_valid(p["node"]) and str(p["kind"]) == "collect":
			p["node"].queue_free()
	run.points.clear()
	run.spawned = run.spawned.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n is FrontierNPC)
	if is_instance_valid(run.marker):
		run.marker.queue_free()
	run.marker = null
	if bool(_step_def(run.sc, step).get("prize", false)):
		run.prize = true
		run.host.max_hull = float(run.host.ship_spec["hull"])
		run.host.hull = run.host.max_hull
	var g: Dictionary = run.sc.get("gate", {})
	if not g.is_empty():
		var closed: bool = step >= 0 and step < int(g["until"])
		if closed and run.gate == null:
			run.gate = _place(run, str(g["model"]), g["pos"], 0.0)
		elif not closed and is_instance_valid(run.gate):
			var gate: Node3D = run.gate
			run.gate = null
			AudioDirector.play_sfx_3d("sfoil_actuate", gate.global_position, 4.0, 0.0, 90.0)
			var tw := gate.create_tween()
			tw.tween_property(gate, "position:y", gate.position.y - 8.0, 2.2).set_trans(Tween.TRANS_SINE)
			tw.tween_callback(gate.queue_free)


func _spawn_step(run: Run) -> void:
	var d: Dictionary = _step_def(run.sc, run.step)
	run.live = true
	if not d.has("type"):
		return
	_say_step(run.mid, run.step, d)
	run.holding = d.has("comms") or _scene_due(run)
	var left: int = _step_target(run) - _step_progress(run)
	match str(d["type"]):
		"foes":
			var spots: Array = d["spots"]
			for i in maxi(left, spots.size() - _step_progress(run)):
				var extra := Vector3(1.6, 0.0, 1.6) * float(i / spots.size())
				_spawn_foe(run, d, (spots[i % spots.size()] as Vector3) + extra, true, bool(d.get("alert", false)))
		"use", "song", "infiltrate", "steer":
			_spawn_points(run, d)
		"massiffs":
			if _nila != null:
				_nila.back_to_start()
				run.pack = CalfPack.new()
				run.pack.calf = _nila.calf()
				_animals().add(run.pack, {"species": "massiff", "count": int(d["count"]), "home": run.site, "territory": 45.0}, "pack")
				for c in run.pack.members:
					for mi in c._skins:
						mi.material_overlay = _wall_mat
		"calm":
			if _nila != null:
				run.points.append({"node": _nila.calf(), "def": d, "done": false, "kind": "use"})
		"slice":
			var node: Node3D = _anchor(run, d["pos"])
			if not bool(d.get("bare", false)):
				var con: Node3D = _place(run, str(d.get("model", "imperial_terminal")), d["pos"], float(d.get("yaw", 0.0)))
				_move_to_host(run, con, d["pos"], float(d.get("yaw", 0.0)))
				node = con
			run.spawned.append(node)
			run.points.append({"node": node, "def": d, "done": false, "kind": "slice"})
		"collect":
			for i in (d["spots"] as Array).size():
				var pod: Node3D = _place(run, str(d["model"]), d["spots"][i], float(i) * 70.0, "", false)
				run.points.append({"node": pod, "def": d, "done": i < _step_progress(run), "kind": "collect"})
				pod.visible = i >= _step_progress(run)
				run.spawned.append(pod)
		"ride":
			_moor_barge(run, d)
		"flee":
			run.timer = float(d["secs"])
		"valves":
			for i in _step_target(run):
				run.points.append({"node": world._canyon_gas.posts[i], "def": d, "done": i < _step_progress(run), "kind": "valve"})
		"race":
			run.race_idx = 0
			_offer_loaner(run, d)
			_show_race_gate(run, d)
		"boss":
			var boss := FightSync.take(_foe_key(run, "boss"), run.root) as DarthVaderBoss
			var joined: bool = boss != null
			if not joined:
				boss = DarthVaderBoss.new()
				run.root.add_child(boss)
				boss.position = _local(run, d["pos"]) + Vector3.UP * 0.2
			boss.said.connect(func(line: String) -> void: say("Darth Vader", line, true))
			boss.waiting = run.holding and not joined
			run.boss = boss
			run.spawned.append(boss)
			if not joined:
				_share(run, boss, "boss")
	if bool(d.get("beam", false)):  # the light over the observatory burns from now on
		var beam := _light_beam(0.0)
		beam.position += _local(run, Vector3.ZERO, "observatory")
		run.root.add_child(beam)
		run.spawned.append(beam)
	if d.has("guards"):
		for s in (d["guards"]["spots"] as Array):
			_spawn_foe(run, d["guards"], s, false, bool(d["guards"].get("alert", false)))
	if run.mid == DeathStar.MID:
		station.after_spawn(run)


func _spawn_points(run: Run, d: Dictionary) -> void:
	var idx: int = 0
	for p in (d["points"] as Array):
		var node: Node3D
		if p.has("model"):
			node = _place(run, str(p["model"]), p["pos"], float(p.get("yaw", 0.0)), str(p.get("at", "")))
			_move_to_host(run, node, p["pos"], float(p.get("yaw", 0.0)))
		elif bool(p.get("crystal", false)):
			node = _place(run, "res://assets/models/worlds/virelia/virelia_kyber_spire.glb", p["pos"], float(idx) * 80.0, str(p.get("at", "")), false)
			node.scale = Vector3.ONE * 0.35
			var glow := OmniLight3D.new()
			glow.light_color = Color(0.35, 0.85, 1.0)
			glow.light_energy = 2.4
			glow.omni_range = 22.0
			glow.position.y = 3.0
			node.add_child(glow)
			if str(d["type"]) == "song":  # dark while silent, so that the one that rings stands out
				var stone := StandardMaterial3D.new()
				stone.emission_enabled = true
				stone.emission = SONG_COLORS[idx % SONG_COLORS.size()]
				stone.albedo_color = stone.emission.darkened(0.35)
				stone.roughness = 0.25
				stone.emission_energy_multiplier = 0.12
				glow.light_color = stone.emission
				glow.light_energy = 0.5
				for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
					mi.material_override = stone
				node.set_meta("stone", stone)
		else:
			node = _anchor(run, p["pos"], str(p.get("at", "")))
		run.spawned.append(node)
		var done: bool = idx < _step_progress(run)
		if p.has("prisoner") and not done:
			node.set_meta("prisoner", _lock_up(run, node, str(p["prisoner"])))
		if done and bool(p.get("hide", false)):
			node.visible = false
		run.points.append({"node": node, "def": p, "done": done and str(d["type"]) == "use", "kind": str(d["type"])})
		idx += 1


func _tick_step(run: Run, delta: float) -> void:
	var d: Dictionary = _step_def(run.sc, run.step)
	match str(d.get("type", "")):
		"foes":
			_count_kills(run)
			_free_stuck_foes(run, d, delta)
			if run.foes.all(func(f: Dictionary) -> bool: return bool(f["dead"]) or not is_instance_valid(f["npc"])):
				run.foes.clear()
				run.live = false  # someone was lost without dying (fell off the map), send new ones
		"use":
			if bool(d.get("ordered", false)):  # a friend may have done the first ones
				for i in mini(_step_progress(run), run.points.size()):
					run.points[i]["done"] = true
			if bool(d.get("chime", false)):
				run.timer -= delta
				var p: Dictionary = _first_open(run)
				if run.timer <= 0.0 and not p.is_empty():
					run.timer = 2.6
					AudioDirector.play_sfx_3d("torpedo_lock", p["node"].global_position, 2.0, 0.02, 160.0)
		"song":
			_tick_song(run, delta)
		"ties":
			_tick_ties(run, d, _step_target(run) - _step_progress(run), true)
		"defend":
			_tick_defend(run, d, delta)
		"race":
			_tick_race(run, d, delta)
		"collect":
			for p in run.points:
				if not bool(p["done"]) and p["node"].global_position.distance_to(_observer()) < float(d["radius"]):
					p["done"] = true
					p["node"].visible = false
					AudioDirector.play_sfx("torpedo_lock", -4.0)
					_progress(run)
					return
		"surge":
			_tick_surge(run, d, delta)
		"uplink":
			var c: Vector3 = run.root.to_global(d["pos"])
			var in_range: bool = world._player_mode != "foot" and c.distance_to(_observer()) < float(d["radius"])
			run.timer = maxf(0.0, run.timer + (delta if in_range else -delta * 0.5))
			if run.timer > 1.0:
				_tick_ties(run, {"pos": d["pos"]}, int(d["ties"]) if run.timer < float(d["secs"]) else 0, false)
			if run.timer >= float(d["secs"]):
				_progress(run)
		"reach":
			if run.root.to_global(_local(run, d["pos"], str(d.get("at", "")))).distance_to(_observer()) < float(d["radius"]):
				_progress(run)
		"massiffs":
			if run.pack != null and run.pack.is_beaten():
				_progress(run)
		"lead":
			_tick_lead(run, delta)
		"escape":
			_tick_escape(run, d, delta)
		"flee":
			_tick_flee(run, d, delta)
		"infiltrate":
			station.tick_infiltrate(run)
		"steer":
			station.tick_steer(run, delta)


func _animals() -> CreatureWorld:
	for zoo: CreatureWorld in get_tree().get_nodes_in_group("creature_world"):
		if zoo._planet == "kessara":  # the only planet whose missions use animals
			return zoo
	return null


# Nila exists while her mission runs. Afterwards she belongs to Jorru's herd for good, and the herd trusts the hero.
func _keep_calf() -> void:
	var zoo: CreatureWorld = _animals()
	if zoo == null or world._in_orbit_view or world._current_system_planet != "kessara":
		return
	var st: HeroStats = world._hero.stats
	var herd := zoo.herd_of("jorru") as HerdMind
	if MissionManager.is_mission_active(st, "q_lost_calf"):
		if _nila == null:
			_nila = CalfMind.new()
			zoo.add(_nila, {"species": "bantha", "count": 1, "young": 1, "home": KessaraPlaces.LOST_CALF}, "calf")
	elif MissionManager.is_mission_completed(st, "q_lost_calf"):
		if herd.trusts_player:
			return
		herd.trusts_player = true
		if _nila != null:
			var c: Creature = _nila.calf()
			c.health.invulnerable = false
			herd.take_in(c)
			_nila.members.clear()
			zoo.remove(_nila)
			_nila = null
		else:
			var c := Creature.new()
			zoo.add_child(c)
			c.setup(zoo, herd, herd.kind, true)
			herd.take_in(c)
			c.place(herd.centre())
			c.set_awake(herd.awake)
	elif _nila != null:
		zoo.remove(_nila)
		_nila = null


func _tick_lead(run: Run, delta: float) -> void:
	if _nila == null:
		return
	if _nila.state != CalfMind.FOLLOW:
		_animals().claim(_nila)  # she goes with whoever calmed her first
		_nila.state = CalfMind.FOLLOW
	var at: Vector3 = _nila.calf().global_position
	var camp: Vector3 = run.root.to_global(_local(run, Vector3.ZERO, "herder_camp"))
	if Vector2(at.x - camp.x, at.z - camp.z).length() < 14.0:
		_nila.state = CalfMind.SAFE
		_progress(run)
		return
	_nila_hint_t -= delta
	if _nila_hint_t <= 0.0 and at.distance_to(_observer()) > 45.0:
		_nila_hint_t = 25.0
		say("Jorru", "Wait for her! She has lost sight of you. Go back a little.", true, run.mid, run.step)


# A small "!" above people who have work for this hero
func _mark_givers() -> void:
	for n in get_tree().get_nodes_in_group("force_pushable"):
		var npc := n as FrontierNPC
		if npc == null or not npc.can_talk or not NpcDialogue.gives_work(npc.display_name):
			continue
		var sign := npc.get_node_or_null("WorkSign") as Label3D
		if sign == null:
			sign = Label3D.new()
			sign.name = "WorkSign"
			sign.text = "!"
			sign.font = FrontierTheme.make_title_font()
			sign.font_size = 96
			sign.outline_size = 22
			sign.pixel_size = 0.006
			sign.modulate = FrontierTheme.COL_BRASS_BRIGHT
			sign.outline_modulate = Color(0.05, 0.06, 0.09)
			sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			sign.position.y = 2.35
			sign.visibility_range_end = 70.0
			npc.add_child(sign)
		sign.visible = NpcDialogue.has_work(npc.display_name, world._hero.stats)


# An enemy wedged between rocks or wreckage could never be hit and would block the step: move it to a free spot
func _free_stuck_foes(run: Run, d: Dictionary, delta: float) -> void:
	for f in run.foes:
		var n: Variant = f["npc"]
		if bool(f["dead"]) or not is_instance_valid(n) or not n.is_physics_processing() or n.waiting:
			continue
		if n.brain == null or n.brain.sees_target or not (n.hunter or n.brain.is_alerted()) or n.global_position.distance_to(f.get("at", Vector3.INF)) > 1.0:
			f["at"] = n.global_position
			f["still"] = 0.0
			continue
		f["still"] = float(f["still"]) + delta
		if f["still"] < 12.0:
			continue
		f["still"] = 0.0
		var pos: Vector3
		if d.has("spots"):
			pos = (d["spots"] as Array).pick_random()
		else:
			var a: float = randf() * TAU
			pos = (d["pos"] as Vector3) + Vector3(cos(a), 0.0, sin(a)) * 30.0
		n.position = _local(run, pos, str(d.get("at", ""))) + Vector3.UP * 0.3
		n.velocity = Vector3.ZERO


func _count_kills(run: Run) -> void:
	for f in run.foes:
		# Knocked out of the open hangar or off the map: that is a win for the player
		if not bool(f["dead"]) and is_instance_valid(f["npc"]) and f["npc"].is_physics_processing() and not f["npc"].health_is_gone():
			if bool(run.sc.get("host", {}).get("inside", false)):
				var b: AABB = _bounds(run)  # a small cabin has no open hangar: nobody walks out through a wall
				var at: Vector3 = run.host.to_local(f["npc"].global_position)
				if not b.grow(0.2).has_point(at):
					f["npc"].global_position = run.host.to_global(at.clamp(b.position + Vector3.UP * 0.6, b.end))
					f["npc"].velocity = Vector3.ZERO
			var p: Vector3 = f["npc"].global_position
			if p.y < (run.host.global_position.y - 25.0 if run.host != null else _ground(p.x, p.z) - 15.0):
				f["npc"].health.take_damage(9999.0)
		if not bool(f["dead"]) and is_instance_valid(f["npc"]) and f["npc"].health_is_gone():
			f["dead"] = true
			if bool(f["counts"]):
				_progress(run, FightSync.death_of(f["npc"]))
				return  # the step may have ended, the rest is counted next frame


func _tick_ties(run: Run, d: Dictionary, needed: int, counts: bool) -> void:
	run.ties = run.ties.filter(func(t: Variant) -> bool: return is_instance_valid(t) and not t.is_dead)
	var ship: SixDofShip = world._controlled_ship
	for t in run.ties:
		t.set_target(ship if world._player_mode != "foot" and not run.holding else null, world)
	var center: Vector3 = _frame(run).to_global(d["pos"]) if run.prize else run.root.to_global(d["pos"])
	while run.ties.size() < mini(needed, MAX_TIES_ALIVE) and (counts or run.spawned_ties < 8):
		var key: String = "tie" if counts else "pest"
		var t := FightSync.take(_foe_key(run, key), run.root) as AIStarfighter
		if t != null:
			if counts:
				t.destroyed.connect(func(s: AIStarfighter) -> void: _progress.call_deferred(run, FightSync.death_of(s)))
			run.ties.append(t)
			run.spawned.append(t)
			run.spawned_ties += 1
			continue
		t = AIStarfighter.new()
		t.aggressive = true
		t.max_hull *= float(run.mission.get("enemy_hp_mult", 1.0))
		t.name = "MissionTIE"
		t.fire_interval = 2.0
		t.patrol_center = center
		t.orbit_radius = 150.0 + float(run.spawned_ties % 4) * 35.0
		t.cruise_speed = 55.0
		run.root.add_child(t)
		var ang: float = randf() * TAU
		t.global_position = center + Vector3(cos(ang) * t.orbit_radius, randf_range(-30.0, 60.0), sin(ang) * t.orbit_radius)
		if counts:
			t.destroyed.connect(func(s: AIStarfighter) -> void: _progress.call_deferred(run, FightSync.death_of(s)))
		run.ties.append(t)
		run.spawned.append(t)
		run.spawned_ties += 1
		_share(run, t, key)


func _tick_defend(run: Run, d: Dictionary, delta: float) -> void:
	var c: Vector3 = _frame(run).to_global(_local(run, d["pos"]))
	var hero: Node3D = world._hero
	if run.wave_on:
		_count_kills(run)
		_free_stuck_foes(run, d, delta)
		if run.foes.any(func(f: Dictionary) -> bool: return not bool(f["dead"]) and is_instance_valid(f["npc"])):
			return
		var lost: bool = run.foes.any(func(f: Dictionary) -> bool: return not bool(f["dead"]))
		var last: String = ""
		for f in run.foes:
			if is_instance_valid(f["npc"]):
				last = FightSync.death_of(f["npc"]) if FightSync.death_of(f["npc"]) > last else last
		run.foes.clear()
		run.wave_on = false
		run.timer = 5.0
		if lost:
			say("Mission Control", "They lost your trail. Get back there, they will come again.")
		else:
			_progress(run, last)
		return
	if hero.global_position.distance_to(c) > 34.0 or hero.get("is_downed") == true:
		return
	run.timer -= delta
	if run.timer > 0.0 or run.holding:
		return
	run.wave_on = true
	run.foes.clear()
	while _take_foe(run, "wave", false):
		pass  # a friend on the same step already fights this wave
	if not run.foes.is_empty():
		return
	var n: int = int(d["foes"]) + _step_progress(run)
	var imperial: bool = str(d["kind"]) != "raider"
	if bool(d.get("skiff", false)):
		var squad: Array[FrontierNPC] = []
		for i in n:
			var t: FrontierNPC = _make_foe(run, d, true)
			squad.append(t)
			run.foes.append({"npc": t, "dead": false, "counts": false})
		var landing: Vector3 = _skiff_landing(c)
		var ang: float = Vector2(landing.x - c.x, landing.z - c.z).angle()
		var skiff := ImperialTroopSkiff.new()
		run.root.add_child(skiff)
		run.spawned.append(skiff)
		skiff.setup(squad, landing, Vector3(-cos(ang), 0.0, -sin(ang)).rotated(Vector3.UP, 1.2), _ground)
		_share(run, skiff, "skiff")
		for t in squad:
			_share(run, t, "wave")
	else:
		var side: float = randf() * TAU
		for i in n:
			var pos: Vector3
			if d.has("spots"):
				pos = (d["spots"] as Array)[i % (d["spots"] as Array).size()]
			else:
				# Two groups from different sides
				var a: float = side + (0.0 if i % 2 == 0 else 2.2) + float(i) * 0.07
				pos = (d["pos"] as Vector3) + Vector3(cos(a), 0.0, sin(a)) * (38.0 + float(i) * 1.5)
			_spawn_foe(run, d, pos, false, true, "wave")
	GameEvents.toast_message.emit("Wave %d of %d%s" % [_step_progress(run) + 1, _step_target(run), " · troop skiff inbound" if imperial and d.has("skiff") else ""])


## A level, free place near c and as high as c, so that the squad never lands at the foot of the hill it should storm
func _skiff_landing(c: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var room := PhysicsShapeQueryParameters3D.new()
	room.shape = SphereShape3D.new()
	(room.shape as SphereShape3D).radius = 2.5
	room.collision_mask = 1
	var start: float = randf() * TAU
	for dist: float in [27.0, 20.0, 15.0]:
		for i in 16:
			var p: Vector3 = c + Vector3(cos(start + TAU * i / 16.0), 0.0, sin(start + TAU * i / 16.0)) * dist
			p.y = _ground(p.x, p.z)
			var level: bool = absf(p.y - _ground(c.x, c.z)) < 3.0
			for side: Vector3 in [Vector3(3, 0, 0), Vector3(-3, 0, 0), Vector3(0, 0, 3), Vector3(0, 0, -3)]:
				level = level and absf(_ground(p.x + side.x, p.z + side.z) - p.y) < 1.5
			room.transform.origin = p + Vector3.UP * 4.2
			if level and space.intersect_shape(room, 1).is_empty():
				return p
	var fallback: Vector3 = c + Vector3(cos(start), 0.0, sin(start)) * 27.0
	fallback.y = _ground(fallback.x, fallback.z)
	return fallback


func _tick_race(run: Run, d: Dictionary, delta: float) -> void:
	var gates: Array = d["gates"]
	if run.race_idx > 0:
		run.timer -= delta
		if run.timer <= 0.0:
			run.race_idx = 0
			say("Bounty Scout", "Too slow! Back to the first gate, the clock starts when you cross it.")
			_show_race_gate(run, d)
			return
	if world._player_mode != "vehicle":
		return
	var g: Vector3 = run.root.to_global(_local(run, gates[run.race_idx]))
	var v: Vector3 = _observer()
	if Vector2(g.x - v.x, g.z - v.z).length() > 9.0:
		return
	if run.race_idx == 0:
		run.timer = float(d["secs"])
	run.race_idx += 1
	AudioDirector.play_sfx("torpedo_lock", -3.0)
	if run.race_idx >= gates.size():
		_progress(run)
	else:
		_show_race_gate(run, d)


func _show_race_gate(run: Run, d: Dictionary) -> void:
	if is_instance_valid(run.marker):
		run.marker.queue_free()
	var gates: Array = d["gates"]
	run.marker = Node3D.new()
	run.root.add_child(run.marker)
	run.marker.position = _local(run, gates[run.race_idx]) + Vector3.UP * 3.0
	# The next ring is green, the ones after it blue
	for i in range(run.race_idx, mini(run.race_idx + 4, gates.size())):
		var is_next: bool = i == run.race_idx
		var tm := TorusMesh.new()
		tm.inner_radius = 5.4 if is_next else 6.0
		tm.outer_radius = 7.4 if is_next else 7.0
		tm.rings = 40
		tm.ring_segments = 12
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.disable_fog = true
		mat.albedo_color = Color(0.2, 1.0, 0.35) if is_next else Color(0.15, 0.5, 1.0)
		tm.material = mat
		var ring := MeshInstance3D.new()
		ring.mesh = tm
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		run.marker.add_child(ring)
		ring.position = _local(run, gates[i]) + Vector3.UP * 3.0 - run.marker.position
		var next: Vector3 = gates[mini(i + 1, gates.size() - 1)]
		var from: Vector3 = gates[maxi(i - 1, 0)]
		ring.rotation = Vector3(PI * 0.5, atan2(next.x - from.x, next.z - from.z), 0.0)


# The scout's loaner bike. Does not touch which speeder the player has selected in their save.
func _offer_loaner(run: Run, d: Dictionary) -> void:
	var spot: Vector3 = run.root.to_global(_local(run, d["start"]))
	if world._player_mode != "vehicle":
		world._deploy_speeder_by_id("speeder_74z", spot + Vector3.UP * 0.9, true)


func _tick_escape(run: Run, d: Dictionary, delta: float) -> void:
	if world._intro_cutscene.is_playing():
		return
	if run.timer <= 0.0:
		if docked != run:
			return
		run.timer = float(d["secs"])
	if docked != run and run.host.global_position.distance_to(_observer()) > float(d["dist"]) and station.may_blow(run):
		run.timer = 0.0
		_progress(run)
		return
	run.timer -= delta
	if fmod(run.timer, 6.0) < delta:
		GameEvents.request_shake.emit(0.35)
		AudioDirector.play_sfx("ship_explosion", -14.0, 0.1, 0.6)
	if run.timer <= 0.0:
		GameEvents.request_shake.emit(1.0)
		AudioDirector.play_sfx("ship_explosion", 0.0)
		if docked == run:
			world._hero.health.take_damage(55.0, false, world._hero.global_position, "explosion")
		elif is_instance_valid(world._controlled_ship) and run.host.global_position.distance_to(_observer()) < float(d["dist"]):
			world._controlled_ship.receive_projectile_hit(90.0, world._controlled_ship.global_position, "heavy_cannon")
		run.timer = float(d["secs"]) * 0.6
		say("Holonet Priority Alert", "The first blast was contained, but the reactor is still climbing. Move!")


func _blow_up(at: Vector3) -> void:
	for i in 5:
		get_tree().create_timer(0.25 * float(i)).timeout.connect(func() -> void:
			if is_instance_valid(world):
				VehicleCrashFX.spawn_impact_vfx(world, at + Vector3(randf_range(-16, 16), randf_range(-6, 8), randf_range(-10, 12)), "catastrophic"))
	AudioDirector.play_sfx("ship_explosion", 2.0, 0.0, 0.7)
	GameEvents.request_shake.emit(0.8)


# Out of a place on foot before something in it explodes
func _tick_flee(run: Run, d: Dictionary, delta: float) -> void:
	var at: Vector3 = run.root.to_global(_local(run, d["pos"], str(d.get("at", ""))))
	if Vector2(at.x - _observer().x, at.z - _observer().z).length() > float(d["dist"]):
		_blow_up(at)
		_progress(run)
		return
	run.timer -= delta
	if fmod(run.timer, 5.0) < delta:
		GameEvents.request_shake.emit(0.3)
	if run.timer <= 0.0:
		run.timer = float(d["secs"])
		_blow_up(at)
		world._hero.health.take_damage(55.0, false, at, "explosion")
		say(str(d["late"][0]), str(d["late"][1]), true, run.mid, run.step)


# ---------------------------------------------------------------- the canyon: air posts, the Cork and the climbing gas

const CORK_STEP := 5  # "rescue" in q_canyon_gas


# Opened by anybody: the air is there for everyone. opening: the same in every friend's game, so that a team counts it once.
func _on_post_opened(index: int, opening: String) -> void:
	for run: Run in runs.values():
		if run.live and str(_step_def(run.sc, run.step).get("type", "")) == "valves" and opening != "":
			for p in run.points:
				if p["node"] == world._canyon_gas.posts[index] and not bool(p["done"]):
					p["done"] = true
					_progress(run, "valve:" + opening)


# Follows the mission's progress, so it also happens when a friend opens the door or the Cork
func _tick_cork(run: Run) -> void:
	if is_instance_valid(run.signal_light):  # three short, three long, until Hollis is out
		var beat: float = fmod(Time.get_ticks_msec() / 1000.0, 8.0)
		run.signal_light.visible = run.step >= 0 and run.step <= CORK_STEP and (fmod(beat, 0.6) < 0.25 if beat < 1.8 else beat > 2.4 and beat < 5.7 and fmod(beat - 2.4, 1.1) < 0.75)
	var outside: bool = run.step == CORK_STEP and _step_progress(run) == 1
	if outside and not is_instance_valid(run.guest):
		var door: Vector3 = _step_def(run.sc, CORK_STEP)["points"][0]["pos"]
		run.guest = _make_hollis()
		run.root.add_child(run.guest)
		run.guest.position = _local(run, door) + Vector3.UP * 0.3
		run.guest._home_local = run.guest.position
		run.guest._waypoints = [run.sc["cork"] + Vector3(-2.0, 0.0, 3.2) - door] as Array[Vector3]
		run.guest._wait_timer = 1.0
		AudioDirector.play_sfx_3d("valve_hiss", run.guest.global_position, 2.0, 0.0, 50.0)
	elif not outside and is_instance_valid(run.guest):
		run.guest.queue_free()
		run.guest = null
	if run.step > CORK_STEP and is_instance_valid(run.cork):
		var cork: Node3D = run.cork
		run.cork = null
		world._set_subtree_collision(cork, false)
		var door := cork.find_child("Door", true, false) as Node3D
		var tw := cork.create_tween()
		if door != null:
			tw.tween_property(door, "visible", false, 0.0)
		var lamp := CanyonGas.halo(7.0)  # so that the hero sees it float up through the gas
		((lamp as MeshInstance3D).mesh.surface_get_material(0) as StandardMaterial3D).albedo_color = Color(0.75, 0.95, 1.0)
		cork.add_child(lamp)
		lamp.position.y = 3.2
		var rider := _make_hollis()
		cork.add_child(rider)
		rider.position = Vector3(0.0, 0.34, 0.45)
		rider.rotation.y = PI
		rider.set_physics_process(false)
		world._set_subtree_collision(rider, false)
		AudioDirector.play_sfx_3d("sfoil_actuate", cork.global_position, 4.0, 0.0, 90.0)
		tw.tween_property(cork, "position:y", cork.position.y + 5.0, 3.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_property(cork, "position:y", cork.position.y + 76.0, 24.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(cork, "rotation:y", cork.rotation.y + TAU, 24.0)
		tw.tween_callback(cork.queue_free)


func _make_hollis() -> FrontierNPC:
	var n := NPC_SCENE.instantiate() as FrontierNPC
	n.role = FrontierNPC.Role.CITIZEN_PATROL
	n.display_name = "Hollis Dray"
	n.visual_variant = "scout"
	n.planet_id = "kessara"
	n.gas_mask = true
	n.ready.connect(func() -> void: n.can_talk = false)  # the talk that counts is the one in town
	return n


# Out of the canyon while the gas comes after the hero. It starts as soon as they are at the shelter, and again if they
# die there and come back.
func _tick_surge(run: Run, d: Dictionary, delta: float) -> void:
	if run.holding or world._player_mode == "pilot" or world._hero.health.is_dead:
		return
	var at: Vector3 = _observer()
	if Vector2(at.x - run.root.global_position.x, at.z - run.root.global_position.z).length() < 45.0 and at.y < float(d["up"]):
		world._canyon_gas.surge()  # or a friend's game has started it
		if not is_instance_valid(run.marker):  # the way out
			run.marker = Node3D.new()
			run.root.add_child(run.marker)
			run.marker.position = _local(run, d["exit"])
	if is_instance_valid(run.marker) and at.y > float(d["up"]):
		run.timer += delta
		if run.timer > 1.0:
			_progress(run)
	else:
		run.timer = 0.0


# ---------------------------------------------------------------- Slag Harbor's barge

# It waits at the pier; "Board" puts the hero on deck, then it carries whoever stands on it along the route.
# Co-op: every game moves its own barge and tells the others how far it is. Friends who stand at the pier when it leaves
# come along: with the same step their own barge sails in time with it, without the mission they ride on their friend's.
const BARGE_SPEED := 4.6
const BARGE_THERE := 1e6
const BARGE_BACK := -1.0
const BARGE_TOGETHER := 12.0  # metres


func _tell_barge(metres: float, sure: bool = true) -> void:
	HolonetNet.send_world(&"barge", metres, sure)


# The live run that is at its barge ride right now
func _ride_run() -> Run:
	for run: Run in runs.values():
		if run.live and str(_step_def(run.sc, run.step).get("type", "")) == "ride" and is_instance_valid(run.barge):
			return run
	return null


func _on_barge_news(pid: int, kind: StringName, data: Variant) -> void:
	if kind != &"barge" or not data is float or world._current_system_planet != "ignis" or world._in_orbit_view:
		return
	var at: float = data
	var run: Run = _ride_run()
	var pier: Vector2 = IgnisPlaces.BARGE_ROUTE[0]
	var half: float = KessaraTerrainBuilder.WORLD_SIZE * 0.5
	var hero: Vector3 = world._hero.global_position
	var at_pier: bool = world._player_mode == "foot" and Vector2(wrapf(hero.x - pier.x, -half, half), wrapf(hero.z - pier.y, -half, half)).length() < 14.0
	var leaving: bool = at >= 0.0 and at < 4.0  # not only 0: that message can arrive after the next one
	if run != null and run.sailed < 0.0 and leaving and at_pier:
		_board_barge(run, false)
	if run != null and run.sailed >= 0.0:
		if at == BARGE_THERE and _barge_length() - run.sailed < BARGE_TOGETHER:
			_land_barge(run)
			return
		if absf(at - run.sailed) < BARGE_TOGETHER:
			run.sailed = maxf(run.sailed, at)
			for k: int in _friend_barges.keys():
				if absf(float(_friend_barges[k]["at"]) - at) < BARGE_TOGETHER:
					_drop_friend_barge(k)
			return
	# Friends who sail together are one barge here, "crew" says whose; it goes when the last of them has left it
	var key: int = pid
	for k: int in _friend_barges:
		if _friend_barges[k]["crew"].has(pid) or absf(float(_friend_barges[k]["at"]) - at) < BARGE_TOGETHER:
			key = k
			break
	var f: Dictionary = _friend_barges.get(key, {})
	if at == BARGE_BACK and not f.is_empty():
		f["crew"].erase(pid)
		if not f["crew"].is_empty():
			return
	if at == BARGE_THERE or at == BARGE_BACK:
		if bool(f.get("ride", false)):
			_put_on_spot("imperial_pier" if at == BARGE_THERE else "harbor_pier")
		_drop_friend_barge(key)
		return
	if f.is_empty():
		var site: Vector2 = IgnisPlaces.MISSION_SPOTS["harbor_pier"][0]
		var holder := Node3D.new()
		_planet_group().add_child(holder)
		holder.position = Vector3(site.x, 0.0, site.y)
		_wrap_list().append({"node": holder, "base_xz": site})
		world._last_wrap_obs_xz = Vector2(1e9, 1e9)
		var barge := (load(IgnisPlaces.BARGE_MODEL) as PackedScene).instantiate() as Node3D
		holder.add_child(barge)
		KessaraLook.paint(barge)
		for mi: MeshInstance3D in barge.find_children("*", "MeshInstance3D", true, false):
			mi.create_trimesh_collision()
		_put_barge(barge, site, 0.0)
		f = {"root": holder, "barge": barge, "at": at, "ride": false, "crew": {}}
		_friend_barges[key] = f
		if leaving and at_pier and run == null:
			f["ride"] = true
			f["fresh"] = true
	f["crew"][pid] = true
	f["heard"] = Time.get_ticks_msec()
	f["at"] = maxf(float(f["at"]), at)


func _sail_friend(pid: int, delta: float) -> void:
	var f: Dictionary = _friend_barges[pid]
	if Time.get_ticks_msec() - int(f["heard"]) > 3000 or world._current_system_planet != "ignis":
		if f["ride"] and world._current_system_planet == "ignis":
			_put_on_spot("harbor_pier")
		_drop_friend_barge(pid)
		return
	var barge: Node3D = f["barge"]
	if f.has("fresh"):  # one physics step later, when the wrapped world has put it in its place
		f.erase("fresh")
		_put_on_deck(barge)
	var on_deck: Vector3 = barge.to_local(world._hero.global_position)
	f["at"] = minf(float(f["at"]) + BARGE_SPEED * delta, _barge_length())
	_put_barge(barge, IgnisPlaces.MISSION_SPOTS["harbor_pier"][0], f["at"])
	f["ride"] = _is_on_deck(on_deck)
	if f["ride"]:
		world._hero.global_position = barge.to_global(on_deck)


func _drop_friend_barge(pid: int) -> void:
	if not _friend_barges.has(pid):
		return
	var holder: Node3D = _friend_barges[pid]["root"]
	_friend_barges.erase(pid)
	if not is_instance_valid(holder):
		return
	for list: Array in [world._ignis_wrap_entries]:
		for e: Dictionary in list.duplicate():
			if is_same(e["node"], holder):
				list.erase(e)
	holder.queue_free()


func _is_on_deck(p: Vector3) -> bool:
	return world._player_mode == "foot" and world._hero.get("is_downed") != true and absf(p.x) < 6.0 and absf(p.z) < 11.0 and p.y > -1.5 and p.y < 8.0


func _put_on_spot(spot: String) -> void:
	_flash()
	var at: Vector2 = IgnisPlaces.MISSION_SPOTS[spot][0] + Vector2(randf_range(-1.5, 1.5), randf_range(-1.5, 1.5))
	var half: float = KessaraTerrainBuilder.WORLD_SIZE * 0.5
	var near: Vector3 = world._hero.global_position
	world._hero.global_position = Vector3(near.x + wrapf(at.x - near.x, -half, half), _ground(at.x, at.y) + 0.4, near.z + wrapf(at.y - near.z, -half, half))
	world._hero.velocity = Vector3.ZERO


func _moor_barge(run: Run, d: Dictionary) -> void:
	run.barge = _place(run, IgnisPlaces.BARGE_MODEL, Vector3.ZERO, 0.0)
	KessaraLook.paint(run.barge)
	run.spawned.append(run.barge)
	run.sailed = -1.0
	_put_barge(run.barge, run.site, 0.0)
	var pier: Node3D = _anchor(run, Vector3(d["pos"]), str(d.get("at", "")))
	run.spawned.append(pier)
	run.points.append({"node": pier, "def": d, "done": false, "kind": "ride"})


func _barge_length() -> float:
	var route: Array = IgnisPlaces.BARGE_ROUTE
	var length: float = 0.0
	for i in range(1, route.size()):
		length += (route[i] as Vector2).distance_to(route[i - 1])
	return length


func _put_barge(barge: Node3D, site: Vector2, metres: float) -> void:
	var left: float = metres
	var route: Array = IgnisPlaces.BARGE_ROUTE
	var p: Vector2 = route[0]
	var way: Vector2 = route[1] - route[0]
	for i in range(1, route.size()):
		var part: Vector2 = route[i] - route[i - 1]
		if left > 0.0:
			p = route[i - 1] + part.limit_length(left)
			way = part
		left -= part.length()
	var y: float = IgnisPlaces.BARGE_Y
	var turn: float = atan2(-way.x, -way.y)
	barge.position = Vector3(p.x - site.x, y if metres <= 0.0 else lerpf(barge.position.y, y, 0.05), p.y - site.y)
	barge.rotation.y = turn if metres <= 0.0 else lerp_angle(barge.rotation.y, turn, 0.01)


func _put_on_deck(barge: Node3D) -> void:
	_flash()
	var top: Vector3 = barge.to_global(Vector3(randf_range(-1.2, 1.2), 14.0, randf_range(-1.5, 1.5)))
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 16.0, 1))
	world._hero.global_position = (hit["position"] if not hit.is_empty() else barge.global_position + Vector3.UP * 2.0) + Vector3.UP * 0.15
	world._hero.velocity = Vector3.ZERO
	AudioDirector.play_sfx("sfoil_actuate", -4.0)


func _board_barge(run: Run, tell: bool = true) -> void:
	_put_on_deck(run.barge)
	run.points[0]["done"] = true
	run.sailed = 0.0
	if tell:
		_tell_barge(0.0)


func _sail(run: Run, delta: float) -> void:
	var d: Dictionary = _step_def(run.sc, run.step)
	if str(d.get("type", "")) != "ride" or not is_instance_valid(run.barge):
		return
	var hero: Node3D = world._hero
	var on_deck: Vector3 = run.barge.to_local(hero.global_position)
	var before: float = run.sailed
	run.sailed += BARGE_SPEED * delta
	var length: float = _barge_length()
	_put_barge(run.barge, run.site, run.sailed)
	if int(run.sailed * 1.5) != int(before * 1.5):
		_tell_barge(run.sailed, false)
	if not _is_on_deck(on_deck):
		run.sailed = -1.0
		_put_barge(run.barge, run.site, 0.0)
		_tell_barge(BARGE_BACK)
		run.points[0]["done"] = false
		say("Harbor Factor", "You fell off? The barge comes back by itself. She always does. Try again from the pier.", true, run.mid, run.step)
		return
	hero.global_position = run.barge.to_global(on_deck)
	for w: Array in d["on_way"]:
		if before < length * float(w[0]) and run.sailed >= length * float(w[0]):
			say(str(w[1]), str(w[2]), false, run.mid, run.step)
	if run.sailed >= length:
		_land_barge(run)


func _land_barge(run: Run) -> void:
	run.sailed = -1.0
	_put_on_spot("imperial_pier")
	_tell_barge(BARGE_THERE)
	_progress(run)


# ---------------------------------------------------------------- people of Ignis Prime

func _lock_up(run: Run, cage: Node3D, who: String) -> FrontierNPC:
	var n := NPC_SCENE.instantiate() as FrontierNPC
	n.role = FrontierNPC.Role.CITIZEN_PATROL
	n.display_name = who
	n.visual_variant = "scout"
	n.planet_id = str(run.sc["planet"])
	run.root.add_child(n)
	n.can_talk = false  # first the door
	n.position = cage.position + Vector3.UP * 0.35
	n._home_local = n.position
	run.spawned.append(n)
	return n


# The cage is open: walk out and away
func _let_out(cage: Node3D) -> void:
	world._set_subtree_collision(cage, false)
	var n: Variant = cage.get_meta("prisoner")
	if not is_instance_valid(n):
		return
	n._waypoints = [Vector3(-3.0, 0.0, 14.0), Vector3(-10.0, 0.0, 40.0)] as Array[Vector3]
	n._wait_timer = 0.4
	n.get_tree().create_timer(30.0).timeout.connect(func() -> void:
		if is_instance_valid(n):
			n.queue_free())


# Who comes home for good once a mission is done: name -> [mission, planet, place, already from this step on, height of the floor if it is built]
const RETURNED: Dictionary = {
	"Tavi Brek": ["q_ignis_mine", "ignis", Vector2(-277.0, -254.5)],
	"Jun Marrin": ["q_virelia_names", "virelia", Vector2(-280.0, -233.0)],
	"Ana Farren": ["q_virelia_light", "virelia", Vector2(8.0, 20.4)],
	"Hollis Dray": ["q_canyon_gas", "kessara", Vector2(17.8, 25.8), 7, -2.6],
	HOMEWARD_LIGHT: ["q_virelia_light", "virelia", Vector2(270.0, 370.0)],
}
const HOMEWARD_LIGHT := "The Homeward Light"


func _keep_returned() -> void:
	for who: String in RETURNED:
		var e: Array = RETURNED[who]
		var home: bool = MissionManager.is_mission_completed(world._hero.stats, e[0])
		var m: Dictionary = MissionManager.find_active(world._hero.stats, e[0]) if e.size() > 3 else {}
		if not m.is_empty() and not home:
			home = MissionManager.current_step(m) == -1 or MissionManager.current_step(m) >= e[3]
		if is_instance_valid(_returned.get(who)):
			if not home:
				_returned[who].queue_free()
			continue
		if not home or world._current_system_planet != e[1] or world._in_orbit_view:
			continue
		var at: Vector2 = e[2]
		var root := Node3D.new()
		_returned[who] = root
		_planet_group().add_child(root)
		root.position = Vector3(at.x, 0.0, at.y)
		_wrap_list().append({"node": root, "base_xz": at})
		world._last_wrap_obs_xz = Vector2(1e9, 1e9)
		if who == HOMEWARD_LIGHT:
			root.add_child(_light_beam(_ground(at.x, at.y)))
			continue
		var n := NPC_SCENE.instantiate() as FrontierNPC
		n.role = FrontierNPC.Role.CANTINA_PATRON
		n.display_name = who
		n.visual_variant = "scout"
		n.planet_id = e[1]
		n.position.y = (e[4] if e.size() > 4 else _ground(at.x, at.y)) + 0.3
		NpcDialogue.apply_to(n)
		root.add_child(n)


# The light over the observatory, from the tip of the great crystal up into the mist
func _light_beam(ground: float) -> MeshInstance3D:
	var beam := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 7.0
	tube.bottom_radius = 0.6
	tube.height = 320.0
	tube.radial_segments = 24
	tube.rings = 1
	tube.cap_top = false
	tube.cap_bottom = false
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/homeward_light.gdshader")
	tube.material = m
	beam.mesh = tube
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position.y = ground + 24.0 + tube.height * 0.5
	return beam


# ---------------------------------------------------------------- enemies

func _make_foe(run: Run, d: Dictionary, hunter: bool) -> FrontierNPC:
	var kind: String = str(d["kind"])
	var u := NPC_SCENE.instantiate() as FrontierNPC
	u.role = FrontierNPC.Role.RAIDER_ENEMY
	u.planet_id = str(run.sc.get("planet", run.sc.get("space", "kessara")))
	u.respawn_delay = 999999.0
	u.hunter = hunter
	u.gas_mask = bool(d.get("gas_mask", false))
	var hp: float = 90.0 * float(d.get("hp", 1.0))
	# Bigger groups are mixed: locals with other guns among raiders, an officer leading a trooper squad
	var place: int = run.foes.size()
	if kind == "raider" and place % 3 == 2:
		u.visual_variant = "poacher" if u.planet_id == "virelia" else "scavenger"
	if kind != "raider":
		u.is_imperial = true
		u.display_name = "Stormtrooper"
		u.visual_variant = "magma_trooper" if u.planet_id == "ignis" else "stormtrooper"
		if place == 0:
			u.visual_variant = "officer"
			u.display_name = "Imperial Officer"
	if kind == "heavy":
		u.display_name = "Heavy Trooper"
		u.visual_variant = "heavy_trooper"
		u.fire_interval = 2.0
		u.bolt_damage = 10.0
		hp = 150.0
	hp *= float(run.mission.get("enemy_hp_mult", 1.0))
	(u.get_node("HealthComponent") as HealthComponent).max_hp = hp
	u.waiting = run.holding
	u.ready.connect(_show_through_walls.bind(u))
	run.spawned.append(u)
	return u


func _show_through_walls(u: FrontierNPC) -> void:
	for mi: MeshInstance3D in u.model_root.find_children("*", "MeshInstance3D", true, false):
		mi.material_overlay = _wall_mat
	u.health.died.connect(func() -> void:
		for mi: MeshInstance3D in u.model_root.find_children("*", "MeshInstance3D", true, false):
			mi.material_overlay = null)


# Fights start when the lines that announce them have been heard, or as soon as the player shoots first
func _tick_holding(run: Run) -> void:
	_tick_scene(run)
	if not run.holding:
		return
	var attacked: bool = run.foes.any(func(f: Dictionary) -> bool: return bool(f["dead"]) or is_instance_valid(f["npc"]) and not f["npc"].waiting)
	if not attacked and (_scene_due(run) or _lines_left(run) or world._intro_cutscene.is_playing()):
		return
	run.holding = false
	for f in run.foes:
		if is_instance_valid(f["npc"]):
			f["npc"].waiting = false
	if is_instance_valid(run.boss):
		run.boss.waiting = false


func _lines_left(run: Run) -> bool:
	var mine := func(c: Array) -> bool: return str(c[2]) == run.mid and int(c[3]) == run.step
	return world._hud.is_dialogue_open() or _comms.any(mine) or (_comms_t > 0.0 and mine.call(_comms_now))


# ---------------------------------------------------------------- scenes: short camera flights, "scene" in MissionScenarios

func _scene_due(run: Run) -> bool:
	return _step_def(run.sc, run.step).has("scene") and not (run.mission.get("scenes", []) as Array).has(str(run.step))


func _tick_scene(run: Run) -> void:
	if not _scene_due(run) or _window_open() or world._hud.is_dialogue_open() or world._hero.get("is_downed") == true or world._intro_cutscene.is_playing():
		return
	if world._player_mode != ("foot" if run.sc.has("planet") or docked == run else "pilot"):
		return
	var scene: Dictionary = _step_def(run.sc, run.step)["scene"]
	if _hero_dist(run) > float(scene.get("near", 1e9)):
		return
	run.mission["scenes"] = (run.mission.get("scenes", []) as Array) + [str(run.step)]
	if run.foes.any(func(f: Dictionary) -> bool: return is_instance_valid(f["npc"]) and not f["npc"].waiting):
		return  # the player opened the fight, do not take the camera away now
	var at: String = str(_step_def(run.sc, run.step).get("at", ""))
	var place := func(p: Vector3) -> Vector3:
		return run.host.to_global(p) if run.host != null else (run.root.to_global(p) if run.sc.has("space") else run.root.to_global(_local(run, p, at)))
	var shots: Array = []
	for s: Array in scene["shots"]:
		var shot := {"secs": s[4], "who": s[5], "caption": s[6]}
		for i in 4:
			if s[i] != null:
				shot[["from_pos", "to_pos", "look_from", "look_to"][i]] = place.call(s[i])
		shots.append(shot)
	play_scene(shots)


# Takes the controls away, flies the camera along the shots and gives everything back
func play_scene(shots: Array, done: Callable = Callable(), fades: bool = false) -> void:
	var hero: Node3D = world._hero
	var ship: SixDofShip = world._controlled_ship if world._player_mode == "pilot" else null
	_before_scene = {"studio": hero.studio_open, "hud": world._hud.visible, "flight_hud": world._flight_hud != null and world._flight_hud.visible, "safe": hero.health.invulnerable}
	hero.studio_open = true
	hero.velocity = Vector3.ZERO
	hero.health.invulnerable = true
	world._hud.visible = false
	if world._flight_hud != null:
		world._flight_hud.visible = false
	_layer.visible = false
	if ship != null:
		ship.set_physics_process(false)
	world._intro_cutscene.play(world, shots, func(_skipped: bool) -> void:
		hero.studio_open = _before_scene["studio"]
		hero.health.invulnerable = _before_scene["safe"]
		world._hud.visible = _before_scene["hud"]
		if world._flight_hud != null:
			world._flight_hud.visible = _before_scene["flight_hud"]
		_layer.visible = true
		if is_instance_valid(ship):
			ship.set_physics_process(true)
		if done.is_valid():
			done.call(), fades)


# The meditation a mission asks for is a vision. True when one starts; "done" is called after it.
func meditate(planet: String, done: Callable) -> bool:
	for m in world._hero.stats.active_missions:
		var step: int = MissionManager.current_step(m)
		if step >= 0 and str(m["steps"][step]["kind"]) == "meditate" and str(m["steps"][step].get("match_planet", planet)) == planet:
			world._close_m5_modals()
			var vision := MeditationVision.new()
			world.add_child(vision)
			play_scene(vision.shots(world._hero, planet), func() -> void:
				vision.finish()
				done.call(), true)
			return true
	return false


# ---------------------------------------------------------------- starting over

# whole = false: only the step the hero is on, with new enemies. whole = true: the mission from its first step.
func restart(mid: String, whole: bool) -> void:
	var run: Run = runs.get(mid)
	if whole:
		if run != null and run == docked:
			world._enter_pilot_mode(_docked_ship)
		MissionManager.reset_mission(world._hero.stats, mid)
		MissionManager.find_active(world._hero.stats, mid).erase("scenes")
		if run != null:
			_drop_run(run)
			runs.erase(mid)
	else:
		MissionManager.reset_current_step(world._hero.stats, mid)
		if run != null:
			_clear_step(run)
			run.step = -1
	for key: String in _comms_seen.keys():
		if key.begins_with(mid + ":") and (whole or key == "%s:%d" % [mid, MissionManager.current_step(MissionManager.find_active(world._hero.stats, mid))]):
			_comms_seen.erase(key)
	_comms = _comms.filter(func(c: Array) -> bool: return str(c[2]) != mid)
	world._bounty_hunt.restart(mid)
	_after_change()
	GameEvents.toast_message.emit("Mission restarted" if whole else "Step restarted")


func cancel(mid: String) -> bool:
	var run: Run = runs.get(mid)
	var ok: bool = MissionManager.can_cancel(MissionManager.find_active(world._hero.stats, mid))
	if ok:
		if run != null and run == docked:
			world._enter_pilot_mode(_docked_ship)
		world._mission_mgr.abandon_mission(world._hero.stats, mid)
		_after_change()
		GameEvents.toast_message.emit("Mission cancelled. You can take it again from %s." % ("Jorru" if mid == "q_lost_calf" else ("a Bounty Board" if mid.begins_with("bounty_") else "the Mission Table")))
	return ok


func _after_change() -> void:
	_sync_t = 0.0
	world._hero.commit_hero_progress()
	GameEvents.missions_updated.emit(world._hero.stats.active_missions.duplicate(true), world._hero.stats.completed_missions)


func _clear_step(run: Run) -> void:
	for n in run.spawned:
		if is_instance_valid(n):
			n.queue_free()
	run.spawned.clear()
	run.foes.clear()
	run.ties.clear()
	run.points.clear()
	run.boss = null
	_drop_pack(run)
	if _near.get("run") == run:
		_near = {}


func _drop_pack(run: Run) -> void:
	if run.pack != null and is_instance_valid(run.pack.world):
		run.pack.world.remove(run.pack)
	run.pack = null


# Co-op: what an enemy belongs to, the same in the game of every friend who is on this step
func _foe_key(run: Run, what: String) -> String:
	return "m:%s:%d:%s" % [run.mid, run.step, what]


func _share(run: Run, node: Node3D, what: String) -> void:
	FightSync.share(node, _foe_key(run, what), {"inside": run.host != null})


func _take_foe(run: Run, what: String, counts: bool) -> bool:
	var u := FightSync.take(_foe_key(run, what), _frame(run)) as FrontierNPC
	if u == null:
		return false
	_show_through_walls(u)
	run.spawned.append(u)
	run.foes.append({"npc": u, "dead": false, "counts": counts})
	return true


func _spawn_foe(run: Run, d: Dictionary, pos: Vector3, counts: bool, hunter: bool, what: String = "") -> void:
	if what == "":
		what = "foe" if counts else "guard"
		if _take_foe(run, what, counts):
			return
	var u: FrontierNPC = _make_foe(run, d, hunter)
	if run.host == null:
		pos = _out_of_the_rock(run, pos, str(d.get("at", "")))
	u.position = _local(run, pos, str(d.get("at", ""))) + Vector3.UP * 0.3
	u.rotation.y = randf() * TAU
	_frame(run).add_child(u)
	run.foes.append({"npc": u, "dead": false, "counts": counts})
	_share(run, u, what)


# A spot the map covers with a rock or a building could never be reached: come closer to the middle of the site until
# there is sky above. The mission's own tents and wrecks do not count.
func _out_of_the_rock(run: Run, pos: Vector3, at: String) -> Vector3:
	var free: Vector3 = pos
	for i in 8:
		var foot: Vector3 = _frame(run).to_global(_local(run, free, at))
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(foot + Vector3.UP * 80.0, foot + Vector3.UP * 0.8, 1))
		if hit.is_empty() or run.root.is_ancestor_of(hit["collider"]):
			return free
		free = Vector3(free.x * 0.8, free.y, free.z * 0.8)
	return pos


# Kills in a mission fight do not bring the regular Imperial patrols on top
func owns_fight(pos: Vector3) -> bool:
	for run: Run in runs.values():
		if run.live and is_instance_valid(run.root) and Vector2(run.root.global_position.x - pos.x, run.root.global_position.z - pos.z).length() < 160.0:
			return true
	return false


# ---------------------------------------------------------------- using things (called from the world's interact scan)

func offer_interactions(try_cand: Callable, hpos: Vector3) -> void:
	_near = {}
	for run: Run in runs.values():
		for p in run.points:
			if bool(p["done"]) or str(p["kind"]) in ["collect", "valve"] or not is_instance_valid(p["node"]):
				continue
			var d: Dictionary = _step_def(run.sc, run.step)
			if bool(d.get("ordered", false)) and not is_same(p, _first_open(run)):
				continue
			if str(p["kind"]) == "song" and (run.sing >= 0 or run.song.is_empty()):
				continue  # listen first
			var def: Dictionary = p["def"]
			var prompt: String = "Slice: " + str(def["label"]) if str(p["kind"]) == "slice" else str(def["prompt"])
			if try_cand.call("mission_use", prompt, hpos.distance_to(p["node"].global_position), 3.0):
				_near = {"run": run, "point": p}
	if docked != null and docked.prize and try_cand.call("mission_use", "Take the captain's helm", hpos.distance_to(_helm_pos(docked)), 3.0):
		_near = {"helm": true}
	if docked != null and not _on_pad:
		if try_cand.call("mission_use", "Return to your ship", hpos.distance_to(_entry_pos(docked)) + 1.2, 3.4):  # anything else in reach comes first
			_near = {"undock": true}


func near_node() -> Node3D:
	return _near["point"]["node"] if _near.has("point") and is_instance_valid(_near["point"]["node"]) else null


func use_near() -> void:
	if _near.has("helm"):
		world._enter_pilot_mode(docked.host)
		return
	if _near.has("undock"):
		world._enter_pilot_mode(_docked_ship)
		return
	if not _near.has("point"):
		return
	var run: Run = _near["run"]
	var p: Dictionary = _near["point"]
	var def: Dictionary = p["def"]
	if bool(p["done"]) or not is_instance_valid(p["node"]):
		return
	if str(p["kind"]) == "slice":
		var step: Dictionary = run.mission["steps"][run.step]
		world._slicing_ui.open_terminal(world._hero, [{"mission_id": "", "slicing_target": {
			"target_id": str(step["match_target"]), "mission_id": run.mid, "label": str(def["label"]),
			"ship_id": str(run.sc.get("host", {}).get("ship", "")), "subsystem": "mission", "difficulty": int(def["difficulty"]), "desc": str(def["desc"])}}])
		world._open_m5_modal(world._slicing_ui)
		return
	if str(p["kind"]) == "ride":
		_board_barge(run)
		return
	if str(p["kind"]) == "song":
		_touch_crystal(run, p)
		return
	if run.mid == DeathStar.MID and station.use(run, p):
		return
	p["done"] = true
	AudioDirector.play_sfx("force_push" if bool(def.get("crystal", false)) else "sfoil_actuate", -4.0)
	if bool(def.get("hide", false)):
		p["node"].visible = false
		world._set_subtree_collision(p["node"], false)
	var d: Dictionary = _step_def(run.sc, run.step)
	if bool(d.get("release", false)):
		_release_mistwing(run, p["node"])
	if p["node"].has_meta("prisoner"):
		_let_out(p["node"])
	if def.has("lore"):
		_own_dialogue = true
		GameEvents.dialogue_requested.emit(str(def["lore"][0]), str(def["lore"][1]), PackedStringArray(def["lore"][2]))
		_own_dialogue = false
	if d.has("event"):
		var payload: Dictionary = (d["event"][1] as Dictionary).duplicate()
		payload["mission_id"] = run.mid
		world._mission_mgr.record_event(world._hero.stats, str(d["event"][0]), payload, world._hero)
		var item: String = str(d["event"][1]["item"])
		world._hero.grant_reward(0, 0, {"durasteel" if item == "salvage" else item: 1}, "mission")
	else:
		_progress(run)


# The crystals ring one after the other, the hero touches them in the same order. Every round is one crystal longer.
func _tick_song(run: Run, delta: float) -> void:
	if run.holding or run.points.is_empty() or run.points[0]["node"].global_position.distance_to(_observer()) > 24.0:
		return
	run.timer -= delta
	if run.song.is_empty():
		for i in 3 + _step_progress(run):
			var next: int = randi() % run.points.size()
			run.song.append(next if i == 0 or next != run.song[i - 1] else (next + 1) % run.points.size())
		run.heard = 0
		run.sing = 0
		run.timer = 1.6
	if run.timer > 0.0:
		return
	if run.sing < 0:  # nobody touched anything for a while: once more
		run.heard = 0
		run.sing = 0
	_ring(run, run.song[run.sing])
	run.sing += 1
	run.timer = 0.8
	if run.sing == run.song.size():
		run.sing = -1
		run.timer = 14.0
		GameEvents.toast_message.emit("Your turn: touch the crystals in the same order.")


func _ring(run: Run, i: int) -> void:
	var node: Node3D = run.points[i]["node"]
	AudioDirector.play_sfx("crystal_chime", 0.0, 0.0, [1.0, 1.25, 1.5, 1.875, 2.25][i % 5])
	var glow := node.get_child(node.get_child_count() - 1) as OmniLight3D
	glow.light_energy = 9.0
	node.scale = Vector3.ONE * 0.45
	var tw := node.create_tween().set_parallel(true)
	tw.tween_property(glow, "light_energy", 0.5, 0.7)
	var stone: StandardMaterial3D = node.get_meta("stone")
	stone.emission_energy_multiplier = 3.0
	tw.tween_property(stone, "emission_energy_multiplier", 0.12, 0.7)
	tw.tween_property(node, "scale", Vector3.ONE * 0.35, 0.6)


func _touch_crystal(run: Run, p: Dictionary) -> void:
	var i: int = run.points.find(p)
	_ring(run, i)
	run.timer = 14.0
	if run.song[run.heard] != i:
		run.heard = 0
		run.sing = 0
		run.timer = 1.8
		GameEvents.toast_message.emit("That was not the song. Listen once more.")
		return
	run.heard += 1
	if run.heard == run.song.size():
		run.song.clear()
		_progress(run)


func _release_mistwing(run: Run, cage: Node3D) -> void:
	var bird: Node3D = CreatureCatalog.puppet("mistwing", &"run")
	run.root.add_child(bird)
	bird.global_position = cage.global_position + Vector3.UP * 0.9
	var away := Vector3(randf_range(-40, 40), 32.0, randf_range(-60, -30))
	bird.look_at(bird.global_position + Vector3(away.x, 0.0, away.z), Vector3.UP)
	bird.scale = Vector3.ONE * 0.3  # the wings are still folded in the cage
	bird.create_tween().tween_property(bird, "scale", Vector3.ONE * 0.85, 1.6)
	CreatureCatalog.cry(bird, "mistwing_cry.wav")
	var tw := bird.create_tween()
	tw.tween_property(bird, "position", bird.position + Vector3.UP * 3.0, 1.0).set_ease(Tween.EASE_OUT)
	tw.tween_property(bird, "position", bird.position + away, 3.6).set_ease(Tween.EASE_IN)
	tw.tween_callback(bird.queue_free)


# ---------------------------------------------------------------- boarding

# The run whose ship the player could board right now, or null
func dockable(ship: SixDofShip) -> Run:
	if docked != null:
		return null
	for run: Run in runs.values():
		if run.host == null or run.step < _dock_step(run) or ship == null:
			continue
		if ship.global_position.distance_to(_entry_pos(run)) < DOCK_DIST:
			return run
	return null


# Called when the pilot leaves the seat near a mission ship. False when they are too fast.
func try_dock(ship: SixDofShip) -> bool:
	var run: Run = dockable(ship)
	if ship.velocity.length() > DOCK_SPEED:
		GameEvents.toast_message.emit("Too fast to dock, slow down")
		return false
	docked = run
	_docked_ship = ship
	ship.moored = true
	var h: Dictionary = run.sc["host"]
	ship.velocity = Vector3.ZERO
	ship.throttle = 0.0
	ship.is_landed = true  # lets every ship type hand over the camera
	ship.exit_pilot_seat()
	ship.set_physics_process(false)
	_on_pad = not bool(h.get("inside", false)) and not bool(ship.ship_spec.get("capital_class", false)) and not bool(ship.ship_spec.get("walkable", false))
	if _on_pad:
		ship.global_transform = run.host.global_transform * Transform3D(Basis(Vector3.UP, 0.0), _pad(run) + Vector3.UP * (ship.bottom_offset + 0.05))
	else:
		ship.is_landed = false
		var big: bool = bool(ship.ship_spec.get("capital_class", false))
		ship.global_position = run.host.to_global(h["moor"] * (4.0 if big else 1.0) if h.has("moor") else Vector3(120.0 if big else 46.0, 4.0, 40.0))
	ship.reset_physics_interpolation()
	_flash()
	if str(_step_def(run.sc, run.step).get("type", "")) == "dock":
		_progress(run)
	return true


# After the world has put the hero on foot
func board_hero() -> void:
	var hero: Node3D = world._hero
	hero.set_ship_gravity_frame(null)
	hero.global_position = _entry_pos(docked)
	hero.velocity = Vector3.ZERO
	hero.reset_physics_interpolation()
	world._hero_aboard_ship = false
	world._boarded_ship = null


# Called when the hero takes a pilot seat
func before_pilot(ship: SixDofShip) -> void:
	if docked != null and ship == docked.host:
		_start_prize_flight()
		return
	if docked == null or ship != _docked_ship:
		return
	var run: Run = docked
	docked = null
	ship.moored = false
	if run.prize:
		run.prize = false
		_flying_prize = false
		run.host.reparent(run.root)
		say("Slicer Friend", "The Empire has locked her down again. It was fun while it lasted.", true)
	_near = {}
	ship.set_physics_process(true)
	ship.is_landed = false
	if is_instance_valid(run.host):
		var out: Vector3 = run.sc["host"].get("launch", Vector3(0.0, 9.0, _bounds(run).end.z + 70.0))
		if _on_pad:
			ship.global_transform = Transform3D(run.host.global_basis * Basis(Vector3.UP, PI), run.host.to_global(out))
			ship.velocity = -ship.global_basis.z * 30.0
	ship.stay_here()
	ship.reset_physics_interpolation()
	_flash()


# ---------------------------------------------------------------- flying the hacked ship
# Everything about it is here, plus Run.prize, "prize" in the scenario and the dyn_cruiser_hijack template.

func _helm_pos(run: Run) -> Vector3:
	return run.host.to_global(run.host.ship_spec["interior_stations"][0]["pos"])


func _start_prize_flight() -> void:
	var ship := docked.host as SixDofShip
	_flying_prize = true
	_near = {}
	_prize_dock = ship.global_transform.affine_inverse() * _docked_ship.global_transform
	if ship.get_parent() == docked.root:
		ship.reparent(world)  # the site stays where it is
		ship.ship_destroyed.connect(_on_prize_lost)
	# The parked ship, consoles, crates aboard and the crew left behind must not block her
	for b in docked.root.find_children("*", "PhysicsBody3D", true, false) + ship.find_children("*", "PhysicsBody3D", true, false) + _docked_ship.find_children("*", "PhysicsBody3D", true, false) + [_docked_ship]:
		ship.add_collision_exception_with(b)
	ship.is_landed = false
	ship.velocity = Vector3.ZERO
	ship.set_physics_process(true)


func _tick_prize_flight() -> void:
	var ship := docked.host as SixDofShip
	if ship.global_position.y < PRIZE_MIN_Y:
		ship.global_position.y = PRIZE_MIN_Y  # too big to land
		ship.velocity.y = maxf(ship.velocity.y, 0.0)
	if world._player_mode == "foot":
		_flying_prize = false
		ship.set_physics_process(false)
		ship.velocity = Vector3.ZERO
		ship.rotation = Vector3(0.0, ship.rotation.y, 0.0)
		world._hero.global_position = _helm_pos(docked) + ship.global_basis.z * 1.6
		world._hero.velocity = Vector3.ZERO
	_docked_ship.global_transform = ship.global_transform * _prize_dock


func _on_prize_lost() -> void:
	if docked == null or not docked.prize:
		return
	docked.host.visible = false
	world._enter_pilot_mode(_docked_ship)
	GameEvents.toast_message.emit("The cruiser is lost. You got out in your own ship.")


# ---------------------------------------------------------------- defeat

# Mission sites can be far from town, so a defeated hero comes back close to the fight
func _on_hero_down(is_down: bool, _t: float, _coop: bool) -> void:
	if is_down:
		_fell_in = null
		for run: Run in runs.values():
			if run.live and (run == docked or (run.sc.has("planet") and _hero_dist(run) < 160.0)):
				_fell_in = run
	elif _fell_in != null:
		_return_to_fight.call_deferred(_fell_in)
		_fell_in = null


func _return_to_fight(run: Run) -> void:
	if runs.get(run.mid) != run:
		return
	if run == docked:
		respawn_aboard()
	else:
		var c: Vector3 = _step_centre(run)
		var out: Vector3 = world._hero.global_position - c
		out.y = 0.0
		if out.length() < 160.0:
			return  # a squadmate revived them on the spot, or town is close anyway
		var spot: Vector3 = Vector3.INF
		for i in 12:
			var p: Vector3 = c + out.normalized().rotated(Vector3.UP, float((i + 1) / 2) * (0.5 if i % 2 == 0 else -0.5)) * 48.0
			p.y = _ground(p.x, p.z)
			var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 70.0, p + Vector3.DOWN * 6.0, 1))
			if not hit.is_empty() and absf(hit["position"].y - p.y) < 1.5:
				spot = p + Vector3.UP * 0.4
				break
		if _step_def(run.sc, run.step).has("back"):  # no free ground around it, e.g. on a volcano
			spot = run.root.to_global(_local(run, Vector3(0.0, 0.4, 0.0), str(_step_def(run.sc, run.step)["back"])))
		if not spot.is_finite():
			return
		world._hero.respawn_at_start(spot)
	GameEvents.toast_message.emit("Back at the mission. Your progress is kept.")


func respawn_aboard() -> bool:
	if docked == null:
		return false
	var d: Dictionary = _step_def(docked.sc, docked.step)
	world._hero.respawn_at_start(docked.host.to_global(d["respawn"]) if d.has("respawn") else _entry_pos(docked))
	return true


func _keep_hero_on_deck() -> void:
	var hero: Node3D = world._hero
	if world._player_mode != "foot" or not is_instance_valid(docked.host):
		return
	var b: AABB = _bounds(docked)
	var p: Vector3 = docked.host.to_local(hero.global_position)
	if b.has_point(p):
		return
	if p.y < b.position.y - 1.0 or p.distance_to(b.get_center()) > b.size.length():
		hero.global_position = _entry_pos(docked)
		hero.velocity = Vector3.ZERO
	else:
		hero.global_position = docked.host.to_global(p.clamp(b.position, b.end))


func _dock_step(run: Run) -> int:
	var steps: Array = run.sc["steps"]
	for i in steps.size():
		if str(steps[i].get("type", "")) == "dock":
			return i
	return 999


func _pad(run: Run) -> Vector3:
	var h: Dictionary = run.sc["host"]
	return h["pad"] if h.has("pad") else (run.host as SixDofShip).ship_spec["hangar_bay"]["pad_local"]


func _entry_pos(run: Run) -> Vector3:
	var h: Dictionary = run.sc["host"]
	if h.has("entry"):
		return run.host.to_global(h["entry"])
	var spec: Dictionary = (run.host as SixDofShip).ship_spec
	if bool(h.get("inside", false)):
		return run.host.to_global(spec["cabin_bounds"]["exit_local"])
	return run.host.to_global((spec["hangar_bay"]["pad_local"] as Vector3) + Vector3(-6.0, 0.3, 4.0))


func _bounds(run: Run) -> AABB:
	var h: Dictionary = run.sc["host"]
	var lo: Vector3
	var hi: Vector3
	if h.has("min"):
		lo = h["min"]
		hi = h["max"]
	else:
		var spec: Dictionary = (run.host as SixDofShip).ship_spec
		if bool(h.get("inside", false)):
			lo = (spec["cabin_bounds"]["min"] as Vector3) - Vector3(0.0, 0.5, 0.0)
			hi = (spec["cabin_bounds"]["max"] as Vector3) + Vector3(0.0, 0.8, 0.0)
		else:
			hi = spec["hangar_bay"]["bounds_max"]
			lo = Vector3(-hi.x, -1.0, -42.0)
			hi.y = 12.0
	return AABB(lo, hi - lo)


func _flash() -> void:
	_fade.color.a = 1.0
	create_tween().tween_property(_fade, "color:a", 0.0, 0.7)


# ---------------------------------------------------------------- waypoints and text

# Where the current step of a mission wants the player: {"pos", "planet"} or {"pos", "space"}; {} when there is no fixed place
func target_for(m: Dictionary) -> Dictionary:
	if m.has("bounty"):
		return world._bounty_hunt.target_for(m)
	var sc: Dictionary = MissionScenarios.get_for(m)
	var step: int = MissionManager.current_step(m)
	if step < 0:
		return {}
	var d: Dictionary = _step_def(sc, step)
	if d.has("type"):
		if sc.has("space"):
			return {"space": str(sc["space"]), "pos": _space_pos(sc)}
		var run: Run = runs.get(str(m["mission_id"]))
		if run != null and is_instance_valid(run.root):
			if is_instance_valid(run.marker):
				return {"planet": str(sc["planet"]), "pos": run.marker.global_position}
			var foe: Node3D = _nearest_foe(run)
			if foe != null:
				# No beam on a whole group that stands right in front of the player, only on the last few or to find them
				var group: bool = _alive_foes(run).size() > MARK_LAST_FOES and foe.global_position.distance_to(_observer()) < 80.0
				return {"planet": str(sc["planet"]), "pos": foe.global_position, "group": group}
			var p: Dictionary = _first_open(run)
			if not p.is_empty() and is_instance_valid(p["node"]):
				var singing: bool = str(p["kind"]) == "song" and p["node"].global_position.distance_to(_observer()) < 24.0  # no beam on one of them
				return {"planet": str(sc["planet"]), "pos": p["node"].global_position, "group": singing}
			if str(d["type"]) == "lead" and _nila != null and _nila.calf().global_position.distance_to(_observer()) > 30.0:
				return {"planet": str(sc["planet"]), "pos": _nila.calf().global_position}  # back to her first
		var site: Vector2 = MissionScenarios.site_of(sc, str(m["mission_id"]))
		if d.has("at"):
			site = MissionScenarios.SITES[d["at"]]
		return {"planet": str(sc["planet"]), "pos": Vector3(site.x, 0.0, site.y)}
	var wp: Variant = m["steps"][step].get("waypoint")
	if wp is String:
		wp = str_to_var("Vector3" + wp)  # a save file turns vectors into text
	return {"planet": str(m.get("planet", "kessara")), "pos": wp} if wp is Vector3 else {}


# The closest enemy still to be defeated, once the hero has come to the fight
func _nearest_foe(run: Run) -> Node3D:
	var best: Node3D = null
	var from: Vector3 = _observer()
	if str(_step_def(run.sc, run.step).get("type", "")) in ["foes", "defend"] and _hero_dist(run) < 150.0:
		for f in _alive_foes(run):
			if best == null or f["npc"].global_position.distance_to(from) < best.global_position.distance_to(from):
				best = f["npc"]
	return best


func _alive_foes(run: Run) -> Array[Dictionary]:
	return run.foes.filter(func(f: Dictionary) -> bool: return not bool(f["dead"]) and is_instance_valid(f["npc"]))


func space_waypoints(from: Vector3) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var tracked: String = MissionManager.tracked_id(world._hero.stats)
	for m in world._hero.stats.active_missions:
		var t: Dictionary = target_for(m)
		if t.has("space"):
			var now: bool = str(m["mission_id"]) == tracked
			out.append({"id": str(m["mission_id"]), "name": ("◆ " if now else "") + str(m["title"]), "pos": t["pos"], "dist": from.distance_to(t["pos"]), "color": FrontierTheme.COL_BRASS_BRIGHT if now else FrontierTheme.COL_INK_MUTED})
	return out


# In space a tracked mission on the ground points to its planet
func mark_planet(wps: Array[Dictionary], from: Vector3) -> void:
	var st: HeroStats = world._hero.stats
	if st.active_missions.is_empty():
		return
	var planet: String = str(target_for(st.active_missions[0]).get("planet", ""))
	if not UnifiedSpaceSector.LANDABLE_PLANETS.has(planet):
		return
	var mark: Dictionary = {}
	for wp in wps:
		if str(wp["id"]) == planet:
			mark = wp
	if mark.is_empty():
		var pos: Vector3 = world._unified_space.ball_pos(planet)
		mark = {"id": planet, "pos": pos, "dist": from.distance_to(pos)}
		wps.append(mark)
	mark["name"] = "◆ %s: %s" % [str(st.active_missions[0]["title"]), str(UnifiedSpaceSector.SECTOR_BODIES[planet]["name"])]
	mark["color"] = FrontierTheme.COL_BRASS_BRIGHT


# Lines with a mission and step are dropped when that step is over before their turn comes
func say(speaker: String, line: String, now: bool = false, mid: String = "", step: int = -1) -> void:
	if mid == "":
		world._hero.stats.remember_talk(speaker, "Radio", [line])
	if now:
		_comms.push_front([speaker, line, mid, step])
		_comms_t = 0.0
	else:
		_comms.append([speaker, line, mid, step])


# After building something for the first time
func hint_keys_for(template_id: String) -> void:
	var st: HeroStats = world._hero.stats
	if KEY_HINTS.has(template_id) and not st.seen_studio_guides.has("keys_" + template_id):
		st.seen_studio_guides.append("keys_" + template_id)
		say("Workbench", InputPromptHelper.format_tokens(KEY_HINTS[template_id].replace("{", "[{").replace("}", "}]")))


func _show_reward(_mid: String, title: String, rewards: Dictionary) -> void:
	for old in _reward_layer.get_children():
		old.queue_free()
	var card := PanelContainer.new()
	FrontierTheme.apply_panel(card, true, 18, 12)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	card.add_child(box)
	_make_label(box, 13, FrontierTheme.COL_BRASS_BRIGHT).text = "MISSION COMPLETE"
	_make_label(box, 18, FrontierTheme.COL_INK).text = title
	var list: Label = _make_label(box, 14, FrontierTheme.COL_INK)
	list.text = MissionTableUI.format_rewards(rewards).replace("  ·  ", "\n")
	if str(rewards.get("note", "")) != "":
		list.text += "\n\n" + str(rewards["note"])
	_reward_layer.add_child(card)
	card.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	card.offset_top = 24.0
	card.offset_right = -24.0
	card.modulate.a = 0.0
	AudioDirector.play_sfx("torpedo_lock", -6.0, 0.0, 1.3)
	var tw := card.create_tween()
	tw.tween_property(card, "modulate:a", 1.0, 0.3)
	tw.tween_interval(REWARD_CARD_SEC)
	tw.tween_property(card, "modulate:a", 0.0, 0.8)
	tw.tween_callback(card.queue_free)


func _say_step(mid: String, step: int, d: Dictionary) -> void:
	var key: String = "%s:%d" % [mid, step]
	if _comms_seen.has(key):
		return
	_comms_seen[key] = true
	for c in (d.get("comms", []) as Array):
		say(str(c[0]), str(c[1]), false, mid, step)


func _is_stale(c: Array) -> bool:
	if str(c[2]) == "":
		return false
	for m in world._hero.stats.active_missions:
		if str(m["mission_id"]) == str(c[2]):
			return MissionManager.current_step(m) != int(c[3])
	return true


func _window_open() -> bool:
	return world._modal_backdrop.visible or world._surface_map.visible or world._hud.is_level_up_open() \
		or (world._hero.studio_open and world._player_mode == "foot")


func _tick_comms(delta: float) -> void:
	if _window_open():
		_comms_panel.visible = false  # the line comes back with the rest of its time when the window closes
		return
	_comms_t -= delta
	if not _comms.is_empty() and _is_stale(_comms_now):
		_comms_t = minf(_comms_t, 1.2)  # the fight moved on, so the newer line comes sooner
	if _comms_t > 0.0:
		_comms_panel.visible = true
		return
	_comms = _comms.filter(func(c: Array) -> bool: return not _is_stale(c))
	# One text at a time: wait until the player has read the dialogue box
	if _comms.is_empty() or world._hud.is_dialogue_open():
		_comms_panel.visible = false
		return
	var c: Array = _comms.pop_front()
	_comms_now = c
	_comms_t = COMMS_SEC + float(str(c[1]).length()) * 0.02
	_comms_lbl.text = "[color=#%s]%s[/color]\n%s" % [FrontierTheme.COL_BRASS_BRIGHT.to_html(false), str(c[0]), str(c[1])]
	_comms_panel.visible = true
	AudioDirector.play_sfx("ui_click", -10.0, 0.02, 1.4)


func _update_panel() -> void:
	var best: Run = null
	var best_d: float = 1e9
	for run: Run in runs.values():
		if run.step < 0 or not _step_def(run.sc, run.step).has("type"):
			continue
		var dist: float = _hero_dist(run)
		var tracked: bool = run.mid == MissionManager.tracked_id(world._hero.stats)
		if dist < (SPACE_BUILD_DIST if run.sc.has("space") else (220.0 if tracked else 60.0)) and (tracked or dist < best_d):
			best = run
			best_d = dist
			if tracked:
				break  # another mission only shows here when the hero walks into it
	var tracked_best: bool = best != null and best.mid == MissionManager.tracked_id(world._hero.stats)
	var bounty: Dictionary = {} if tracked_best else world._bounty_hunt.panel_line()
	_panel.visible = (best != null or not bounty.is_empty()) and not (world._modal_backdrop.visible or world._surface_map.visible)
	if not _panel.visible:
		world._hud.set_messages_below(0.0)
		return
	_bar.visible = false
	if not bounty.is_empty():
		_fill_panel(bounty["step"], bounty["info"])
		return
	var s: Dictionary = best.mission["steps"][best.step]
	var d: Dictionary = _step_def(best.sc, best.step)
	var type: String = str(d["type"])
	var info: String = ""
	if best.host != null and docked != best and world._player_mode != "foot" and best.step >= _dock_step(best) and type != "escape":
		var gap: float = _entry_pos(best).distance_to(_observer())
		info = "Press %s to dock" % _key("force_push") if gap < DOCK_DIST else "Fly slowly up to %s  ·  %d m" % ["the open bay" if not bool(best.sc["host"].get("inside", false)) else "the airlock", int(gap)]
	elif type == "race":
		info = "Mount the loaner bike and cross the first gate" if best.race_idx <= 0 else "Gate %d/%d  ·  %.1f s" % [best.race_idx, (d["gates"] as Array).size(), best.timer]
	elif type == "escape" and best.timer > 0.0:
		info = "Reactor blows in %d s" % int(ceil(best.timer))
		if docked != best:
			var left: int = int(d["dist"]) - int(best.host.global_position.distance_to(_observer()))
			info += "  ·  %d m to go" % left if left > 0 else "  ·  waiting for your friends"
	elif type == "infiltrate":
		info = "Blow the blast door open, or find another way" if station.open_ways.is_empty() else ("Through the corridor and up the ramp" if station.open_ways.has("door") else "Crouch and crawl through the pipe")
	elif type == "steer":
		info = station.helm_info()
	elif type == "flee" and best.timer > 0.0:
		info = "Get away from here!  ·  %d s" % int(ceil(best.timer))
	elif type == "ride" and best.sailed >= 0.0:
		info = "Stay on the barge"
	elif type == "surge":
		info = "The gas is climbing! Get up to the rim" if world._canyon_gas.is_surging() else ("Go back to the shelter" if not is_instance_valid(best.marker) else "Get up to the rim")
	elif type == "uplink":
		info = "Slicing %d%%" % int(100.0 * best.timer / float(d["secs"])) if best.timer > 0.0 else "Fly closer"
	elif best == docked and best.prize and world._player_mode == "foot":
		info = "Take the captain's helm at the front of the bridge"
	elif type == "defend" and not best.wave_on:
		info = "Get ready" if best_d < 40.0 else "Return to the defense point"
	elif type == "boss" and is_instance_valid(best.boss):
		_bar.visible = best.boss.is_fighting()
		_bar.max_value = best.boss.health.max_hp
		_bar.value = best.boss.health.hp
	elif best_d > 60.0:
		info = "%d m" % int(best_d)
	_fill_panel(s, info)


func _fill_panel(s: Dictionary, info: String) -> void:
	_title.text = "%s  %d/%d" % [str(s["label"]), int(s.get("progress", 0)), int(s["target"])] if int(s["target"]) > 1 else str(s["label"])
	_info.text = info
	_info.visible = info != ""
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)  # shrinks back and stays centred when the text changes
	_panel.offset_top = 64.0
	_panel.offset_bottom = 64.0 + _panel.get_combined_minimum_size().y
	world._hud.set_messages_below(_panel.offset_top + _panel.get_combined_minimum_size().y + 8.0)


# ---------------------------------------------------------------- helpers

# death: in co-op, which enemy (or the last one of a wave) this was for. Friends count the same enemy too.
func _progress(run: Run, death: String = "") -> void:
	if runs.get(run.mid) != run or run.step < 0:
		return
	var s: Dictionary = run.mission["steps"][run.step]
	if s.has("objective") and not world._mission_mgr.team.is_counted(run.mid, death):
		world._mission_mgr.record_event(world._hero.stats, "objective", {"objective": str(s["objective"]), "mission_id": run.mid, "death": death}, world._hero)
		_sync_t = 0.0


func _step_progress(run: Run) -> int:
	return int(run.mission["steps"][run.step].get("progress", 0))


func _step_target(run: Run) -> int:
	return int(run.mission["steps"][run.step].get("target", 1))


func _first_open(run: Run) -> Dictionary:
	for p in run.points:
		if not bool(p["done"]):
			return p
	return {}


# What the scenario's positions are relative to: the site, or the hull on boarding missions
func _frame(run: Run) -> Node3D:
	return run.host if run.host != null else run.root


func _local(run: Run, pos: Vector3, at: String = "") -> Vector3:
	if run.sc.has("space"):
		return pos
	var p: Vector3 = pos
	if at != "":
		var other: Vector2 = _way_round(run.site, MissionScenarios.SITES[at])
		p += Vector3(other.x, 0.0, other.y)
	var ground: float = MissionScenarios.LEVELS.get(at if at != "" else str(run.sc.get("site", "")), _ground(run.site.x + p.x, run.site.y + p.z))
	p.y += maxf(run.base_y, ground - p.y) if bool(run.sc.get("floor", false)) else ground
	return p


# The short way from one place to another: whoever walks far enough comes round the planet
func _way_round(from: Vector2, to: Vector2) -> Vector2:
	var half: float = KessaraTerrainBuilder.WORLD_SIZE * 0.5
	return Vector2(wrapf(to.x - from.x, -half, half), wrapf(to.y - from.y, -half, half))


func _anchor(run: Run, pos: Vector3, at: String = "") -> Node3D:
	var n := Node3D.new()
	_frame(run).add_child(n)
	n.position = _local(run, pos, at)
	return n


func _move_to_host(run: Run, node: Node3D, pos: Vector3, yaw: float) -> void:
	if run.host != null:
		node.reparent(run.host, false)
		node.position = pos
		node.rotation.y = deg_to_rad(yaw)


func _path(model: String) -> String:
	return model if model.begins_with("res://") else MissionScenarios.M + model + ".glb"


func _ground(x: float, z: float) -> float:
	var planet: String = str(world._current_system_planet)
	var half: float = KessaraTerrainBuilder.WORLD_SIZE * 0.5
	x = wrapf(x, -half, half)
	z = wrapf(z, -half, half)
	for deck: Array in (IgnisPlaces.DECKS if planet == "ignis" else VireliaPlaces.DECKS if planet == "virelia" else []):
		if (deck[0] as Rect2).has_point(Vector2(x, z)):
			return deck[1]
	match planet:
		"ignis":
			return IgnisTerrainBuilder.sample_height(x, z)
		"virelia":
			return VireliaTerrainBuilder.sample_height(x, z)
	return KessaraTerrainBuilder.sample_height(x, z)


func _planet_group() -> Node3D:
	match str(world._current_system_planet):
		"ignis":
			return world._ignis_group
		"virelia":
			return world._virelia_group
	return world._surface_group


func _wrap_list() -> Array[Dictionary]:
	match str(world._current_system_planet):
		"ignis":
			return world._ignis_wrap_entries
		"virelia":
			return world._virelia_wrap_entries
	return world._wrap_entries


func _space_pos(sc: Dictionary) -> Vector3:
	var body: String = str(sc["space"])
	var arrival: Vector3 = UnifiedSpaceSector.SECTOR_BODIES[body]["orbit_arrival_vertical"]
	return world._unified_space.get_body_local_pos(body) + arrival + (sc["offset"] as Vector3)


func _observer() -> Vector3:
	match str(world._player_mode):
		"vehicle":
			return world._active_speeder.global_position
		"foot":
			return world._hero.global_position
	return world._controlled_ship.global_position


func _hero_dist(run: Run) -> float:
	if docked == run:
		return 0.0
	if not is_instance_valid(run.root):
		return 1e9
	if run.sc.has("space"):
		return run.root.global_position.distance_to(_observer())
	var c: Vector3 = _step_centre(run)
	var obs: Vector3 = _observer()
	return Vector2(c.x - obs.x, c.z - obs.z).length()


# Where on the planet the current step happens
func _step_centre(run: Run) -> Vector3:
	var c: Vector3 = run.root.global_position
	var d: Dictionary = _step_def(run.sc, run.step)
	if is_instance_valid(run.marker):
		c = run.marker.global_position
	else:
		var p: Dictionary = _first_open(run)
		if not p.is_empty() and is_instance_valid(p["node"]):
			c = p["node"].global_position
		elif d.has("at"):
			var o: Vector2 = _way_round(run.site, MissionScenarios.SITES[d["at"]])
			c += Vector3(o.x, 0.0, o.y)
	return c


func _spawn_range(run: Run) -> float:
	if run.sc.has("space"):
		var needs_boarding: bool = run.host != null and run.step > _dock_step(run)
		return -1.0 if needs_boarding and docked != run else 3500.0
	return 260.0


func _key(action: String) -> String:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:
			return OS.get_keycode_string(e.physical_keycode if e.physical_keycode != 0 else e.keycode)
	return action
