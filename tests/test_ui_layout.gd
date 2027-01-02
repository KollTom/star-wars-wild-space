extends SceneTree

# Headless multi-resolution layout & gamepad-focus gate for HUD and Main Menu.
# Tests 1280x720, 1920x1080, and 2560x1080 (actual canvas_items+expand viewport sizes).

const SIZES: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1707, 720),
	Vector2i(1280, 960),
]


func _initialize() -> void:
	await process_frame
	var failed: int = 0
	failed += await _check_hud()
	failed += await _check_main_menu()
	failed += await _check_blueprint_studio()
	failed += await _check_flight_hud()
	failed += await _check_galaxy_map_and_settings()
	print("UI layout checks failed: %d" % failed)
	quit(1 if failed > 0 else 0)


func _check_hud() -> int:
	var fails: int = 0
	var ps := load("res://scenes/ui/hud.tscn") as PackedScene
	if ps == null:
		push_error("FAIL hud.tscn missing")
		return 1
	for sz in SIZES:
		var vp := SubViewport.new()
		vp.size = sz
		root.add_child(vp)
		var hud: CanvasLayer = ps.instantiate()
		vp.add_child(hud)
		await process_frame
		await process_frame

		var drawer := hud.find_child("ControlsDrawer", true, false) as Control
		if drawer != null:
			fails += 1
			push_error("FAIL HUD ControlsDrawer should be removed at %s" % sz)
		var vp_plaque := hud.find_child("HeroVitalsPlaque", true, false) as Control
		var wl_plaque := hud.find_child("WeaponLoadoutPlaque", true, false) as Control
		var cr_plaque := hud.find_child("CreditsPlaque", true, false) as Control
		if vp_plaque == null or not vp_plaque.is_visible_in_tree():
			fails += 1
			push_error("FAIL HUD HeroVitalsPlaque missing or hidden at %s" % sz)
		elif vp_plaque.get_global_rect().position.y < float(sz.y) * 0.5:
			fails += 1
			push_error("FAIL HUD HeroVitalsPlaque should be in bottom-left at %s: %s" % [sz, vp_plaque.get_global_rect()])
		if wl_plaque == null or not wl_plaque.is_visible_in_tree():
			fails += 1
			push_error("FAIL HUD WeaponLoadoutPlaque missing or hidden at %s" % sz)
		if cr_plaque == null or not cr_plaque.is_visible_in_tree():
			fails += 1
			push_error("FAIL HUD CreditsPlaque missing or hidden at %s" % sz)

		var screen := Rect2(Vector2.ZERO, Vector2(sz)).grow(1.0)
		for node in hud.find_children("*", "Control", true, false):
			var c := node as Control
			if not c.is_visible_in_tree():
				continue
			if c.name == "HUDRoot" or c.name == "PopupLayer" or c.name == "SafeMargin" or c.name == "Crosshair":
				continue
			var gr: Rect2 = c.get_global_rect()
			if gr.size.x < 1.0 or gr.size.y < 1.0:
				continue
			if not screen.encloses(gr):
				fails += 1
				push_error("FAIL HUD %s off-screen at %s: %s" % [c.name, sz, gr])
		vp.free()
	return fails


func _check_main_menu() -> int:
	var fails: int = 0
	var ps := load("res://scenes/ui/main_menu.tscn") as PackedScene
	if ps == null:
		push_error("FAIL main_menu.tscn missing")
		return 1
	for sz in SIZES:
		var vp := SubViewport.new()
		vp.size = sz
		root.add_child(vp)
		var menu := ps.instantiate() as Control
		vp.add_child(menu)
		await process_frame
		await process_frame

		if vp.gui_get_focus_owner() == null:
			fails += 1
			push_error("FAIL MainMenu has no focused control at %s" % sz)

		var screen := Rect2(Vector2.ZERO, Vector2(sz)).grow(1.0)
		for node in menu.find_children("*", "Control", true, false):
			var c := node as Control
			if not c.is_visible_in_tree():
				continue
			var par := c.get_parent()
			var clipped_by_parent: bool = false
			while par != null and par is Control:
				var pc := par as Control
				if pc.clip_contents and screen.encloses(pc.get_global_rect()):
					clipped_by_parent = true
					break
				par = pc.get_parent()
			if clipped_by_parent:
				continue
			var gr: Rect2 = c.get_global_rect()
			if gr.size.x < 1.0 or gr.size.y < 1.0:
				continue
			if not screen.encloses(gr):
				fails += 1
				push_error("FAIL MainMenu %s off-screen at %s: %s" % [c.name, sz, gr])
		vp.free()
	return fails


func _check_blueprint_studio() -> int:
	var fails: int = 0
	var ps := load("res://scenes/studio/blueprint_studio.tscn") as PackedScene
	if ps == null:
		push_error("FAIL blueprint_studio.tscn missing")
		return 1
	for sz in SIZES:
		var vp := SubViewport.new()
		vp.size = sz
		root.add_child(vp)
		var studio: CanvasLayer = ps.instantiate()
		vp.add_child(studio)
		await process_frame
		await process_frame

		if vp.gui_get_focus_owner() == null:
			fails += 1
			push_error("FAIL BlueprintStudio has no focused control at %s" % sz)

		var screen := Rect2(Vector2.ZERO, Vector2(sz)).grow(2.0)
		for node in studio.find_children("*", "Control", true, false):
			var c := node as Control
			if not c.is_visible_in_tree():
				continue
			# Skip children inside ScrollContainer (intentionally scrollable)
			var p: Node = c.get_parent()
			var inside_scroll: bool = false
			while p != null and p != studio:
				if p is ScrollContainer:
					inside_scroll = true
					break
				p = p.get_parent()
			if inside_scroll:
				continue
			var gr: Rect2 = c.get_global_rect()
			if gr.size.x < 1.0 or gr.size.y < 1.0:
				continue
			if not screen.encloses(gr):
				fails += 1
				push_error("FAIL Studio %s off-screen at %s: %s" % [c.name, sz, gr])
		vp.free()
	return fails


func _check_flight_hud() -> int:
	var fails: int = 0
	var ps := load("res://scenes/flight/flight_hud.tscn") as PackedScene
	if ps == null:
		push_error("FAIL flight_hud.tscn missing")
		return 1
	for sz in SIZES:
		var vp := SubViewport.new()
		vp.size = sz
		root.add_child(vp)
		var fhud: CanvasLayer = ps.instantiate()
		vp.add_child(fhud)
		await process_frame
		await process_frame

		var screen := Rect2(Vector2.ZERO, Vector2(sz)).grow(2.0)
		for node in fhud.find_children("*", "Control", true, false):
			var c := node as Control
			if not c.is_visible_in_tree():
				continue
			if c.name == "FlightHUDRoot" or c.name == "FlightMargin" or c.name == "VectorLayer" or c.name == "HyperspaceOverlay":
				continue
			var gr: Rect2 = c.get_global_rect()
			if gr.size.x < 1.0 or gr.size.y < 1.0:
				continue
			if not screen.encloses(gr):
				fails += 1
				push_error("FAIL FlightHUD %s off-screen at %s: %s" % [c.name, sz, gr])
		vp.free()
	return fails


func _check_galaxy_map_and_settings() -> int:
	var fails: int = 0
	var gmap_cls := load("res://scripts/flight/galaxy_map.gd") as GDScript
	var sp_cls := load("res://scripts/ui/settings_panel.gd") as GDScript
	if gmap_cls == null or sp_cls == null:
		push_error("FAIL galaxy_map.gd or settings_panel.gd missing")
		return 1
	for sz in SIZES:
		var vp := SubViewport.new()
		vp.size = sz
		root.add_child(vp)
		var gmap := gmap_cls.new() as Control
		vp.add_child(gmap)
		await process_frame
		await process_frame
		gmap.call("grab_initial_focus")
		var screen := Rect2(Vector2.ZERO, Vector2(sz)).grow(2.0)
		for node in gmap.find_children("*", "Control", true, false):
			var c := node as Control
			if not c.is_visible_in_tree():
				continue
			var par := c.get_parent()
			var clipped_by_parent: bool = false
			while par != null and par is Control:
				var pc := par as Control
				if pc.clip_contents and screen.encloses(pc.get_global_rect()):
					clipped_by_parent = true
					break
				par = pc.get_parent()
			if clipped_by_parent:
				continue
			var gr: Rect2 = c.get_global_rect()
			if gr.size.x < 1.0 or gr.size.y < 1.0:
				continue
			if not screen.encloses(gr):
				fails += 1
				push_error("FAIL GalaxyMap %s off-screen at %s: %s" % [c.name, sz, gr])
		gmap.free()

		var sp := sp_cls.new() as Control
		var cc := CenterContainer.new()
		cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vp.add_child(cc)
		cc.add_child(sp)
		await process_frame
		await process_frame
		if not screen.encloses(sp.get_global_rect()):
			fails += 1
			push_error("FAIL SettingsPanel off-screen at %s: %s" % [sz, sp.get_global_rect()])

		var ht_cls := load("res://scripts/ui/hacking_terminal_ui.gd") as GDScript
		if ht_cls == null:
			fails += 1
			push_error("FAIL hacking_terminal_ui.gd missing")
		else:
			sp.visible = false
			var ht := ht_cls.new() as Control
			cc.add_child(ht)
			await process_frame
			await process_frame
			if not screen.encloses(ht.get_global_rect()):
				fails += 1
				push_error("FAIL HackingTerminalUI off-screen at %s: %s" % [sz, ht.get_global_rect()])
			ht.free()

		var mt_cls := load("res://scripts/ui/mission_table_ui.gd") as GDScript
		if mt_cls == null:
			fails += 1
			push_error("FAIL mission_table_ui.gd missing")
		else:
			var mt := mt_cls.new() as Control
			cc.add_child(mt)
			await process_frame
			await process_frame
			mt.call("open_table", null, null, 2)
			await process_frame
			if not screen.encloses(mt.get_global_rect()):
				fails += 1
				push_error("FAIL MissionTableUI off-screen at %s: %s" % [sz, mt.get_global_rect()])
			mt.free()

		var bb := (load("res://scripts/ui/bounty_board_ui.gd") as GDScript).new() as Control
		cc.add_child(bb)
		var bb_hero := (load("res://scripts/player/hero_controller.gd") as GDScript).new() as Node
		if bb_hero.get("stats") == null:
			bb_hero.set("stats", (load("res://scripts/rpg/hero_stats.gd") as GDScript).new())
		bb.call("open_board", bb_hero, "kessara")
		await process_frame
		await process_frame
		if not screen.encloses(bb.get_global_rect()):
			fails += 1
			push_error("FAIL BountyBoardUI off-screen at %s: %s" % [sz, bb.get_global_rect()])
		bb.free()
		bb_hero.free()
		vp.free()
	return fails
