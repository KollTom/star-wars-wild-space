class_name HelmetAbilityWheel
extends Control

# Radial emote-wheel-style Helmet Ability Menu (Hold [Y] or click to toggle).
# Shows every installed helmet chip as an active/inactive slice and unequipped slots as Locked.

signal ability_toggled(chip_id: String, enabled: bool)

const SLICE_DEFS: Array[Dictionary] = [
	{"id": "threat_tracker", "label": "Tactical Tracker", "sub": "Targets in view",   "color": Color(0.95, 0.42, 0.24)},
	{"id": "thermal_xray",   "label": "Thermal X-Ray",    "sub": "38m wall scan",  "color": Color(0.28, 0.90, 1.00)},
	{"id": "rangefinder",    "label": "Rangefinder",      "sub": "Eye distance",   "color": Color(0.42, 0.92, 0.58)},
	{"id": "minimap",        "label": "Holo Minimap",     "sub": "Radar overlay",  "color": Color(0.32, 0.72, 1.00)},
	{"id": "weakspot",       "label": "Weakspot Scan",    "sub": "+Crit overlay",  "color": Color(0.96, 0.72, 0.22)},
]

const WHEEL_OUTER_R: float = 148.0
const WHEEL_INNER_R: float = 54.0

var installed_chips: PackedStringArray = PackedStringArray()
var enabled_map: Dictionary = {}
var _hovered_idx: int = -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func open_wheel(chips: PackedStringArray, states: Dictionary) -> void:
	installed_chips = chips
	enabled_map = states.duplicate(true)
	_hovered_idx = -1
	visible = true
	queue_redraw()


func close_wheel(commit_hovered: bool = false) -> String:
	var toggled_id: String = ""
	if commit_hovered and _hovered_idx >= 0 and _hovered_idx < SLICE_DEFS.size():
		toggled_id = toggle_index(_hovered_idx)
	visible = false
	_hovered_idx = -1
	return toggled_id


func get_hovered_chip() -> String:
	if _hovered_idx >= 0 and _hovered_idx < SLICE_DEFS.size():
		return str(SLICE_DEFS[_hovered_idx]["id"])
	return ""


func set_hovered_index(idx: int) -> void:
	_hovered_idx = clampi(idx, -1, SLICE_DEFS.size() - 1)
	queue_redraw()


func toggle_index(idx: int) -> String:
	if idx < 0 or idx >= SLICE_DEFS.size():
		return ""
	var cid: String = str(SLICE_DEFS[idx]["id"])
	if not installed_chips.has(cid):
		GameEvents.toast_message.emit("%s not installed on current helmet" % str(SLICE_DEFS[idx]["label"]))
		return ""
	var next_on: bool = not bool(enabled_map.get(cid, true))
	enabled_map[cid] = next_on
	ability_toggled.emit(cid, next_on)
	queue_redraw()
	return cid


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	var ctr: Vector2 = size * 0.5
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var rel: Vector2 = mm.position - ctr
		if rel.length() < WHEEL_INNER_R * 0.72:
			_hovered_idx = -1
		else:
			var ang: float = atan2(rel.y, rel.x) + PI * 0.5
			if ang < 0.0:
				ang += TAU
			var slice_ang: float = TAU / float(SLICE_DEFS.size())
			_hovered_idx = clampi(int(floor(ang / slice_ang)), 0, SLICE_DEFS.size() - 1)
		queue_redraw()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if _hovered_idx >= 0:
			toggle_index(_hovered_idx)
		accept_event()


func _draw() -> void:
	var ctr: Vector2 = size * 0.5
	var n: int = SLICE_DEFS.size()
	var slice_ang: float = TAU / float(n)
	var font: Font = ThemeDB.fallback_font

	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.04, 0.06, 0.48), true)
	draw_circle(ctr, WHEEL_OUTER_R + 12.0, FrontierTheme.COL_BG_DEEP)
	draw_arc(ctr, WHEEL_OUTER_R + 12.0, 0.0, TAU, 64, FrontierTheme.COL_BRASS, 2.0)
	draw_arc(ctr, WHEEL_OUTER_R + 7.0, 0.0, TAU, 64, FrontierTheme.COL_HAIRLINE, 1.0)
	for k in 4:
		var ang_pin: float = float(k) * PI * 0.5
		var pp: Vector2 = ctr + Vector2(cos(ang_pin), sin(ang_pin)) * (WHEEL_OUTER_R + 12.0)
		draw_colored_polygon(PackedVector2Array([pp + Vector2(0, -4), pp + Vector2(4, 0), pp + Vector2(0, 4), pp + Vector2(-4, 0)]), FrontierTheme.COL_BRASS_BRIGHT)

	for i in n:
		var def: Dictionary = SLICE_DEFS[i]
		var cid: String = str(def["id"])
		var has_chip: bool = installed_chips.has(cid)
		var is_on: bool = has_chip and bool(enabled_map.get(cid, true))
		var hovered: bool = (i == _hovered_idx)
		var a0: float = -PI * 0.5 + float(i) * slice_ang + 0.035
		var a1: float = -PI * 0.5 + float(i + 1) * slice_ang - 0.035
		var base_col: Color = def["color"]
		var fill_col: Color
		if not has_chip:
			fill_col = Color(0.06, 0.075, 0.105, 0.90)
		elif is_on:
			fill_col = Color(base_col.r, base_col.g, base_col.b, 0.44 if hovered else 0.28)
		else:
			fill_col = FrontierTheme.COL_SURFACE_RAISED if hovered else FrontierTheme.COL_SURFACE

		var segs: int = 16
		var pts := PackedVector2Array()
		for s in segs + 1:
			var a: float = lerpf(a0, a1, float(s) / float(segs))
			pts.append(ctr + Vector2(cos(a), sin(a)) * (WHEEL_OUTER_R + (5.0 if hovered else 0.0)))
		for s in range(segs, -1, -1):
			var a: float = lerpf(a0, a1, float(s) / float(segs))
			pts.append(ctr + Vector2(cos(a), sin(a)) * WHEEL_INNER_R)
		draw_colored_polygon(pts, fill_col)
		var border_col: Color = FrontierTheme.COL_BRASS_BRIGHT if (hovered and has_chip) else (base_col if is_on else FrontierTheme.COL_BRASS_DIM)
		pts.append(pts[0])
		draw_polyline(pts, border_col, 2.2 if hovered else 1.2)

		var mid_a: float = (a0 + a1) * 0.5
		var lbl_p: Vector2 = ctr + Vector2(cos(mid_a), sin(mid_a)) * ((WHEEL_INNER_R + WHEEL_OUTER_R) * 0.52)
		if font != null:
			var short_lbl: String = str(def["label"]).replace("Tactical ", "").replace("Thermal ", "").replace("Holo ", "").replace(" Scan", "")
			var st_txt: String = "ON" if is_on else ("OFF" if has_chip else "LOCKED")
			var lsz: Vector2 = font.get_string_size(short_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
			draw_string(font, lbl_p + Vector2(-lsz.x * 0.5, -2.0), short_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, FrontierTheme.COL_INK if has_chip else FrontierTheme.COL_INK_SUBTLE)
			var ssz: Vector2 = font.get_string_size(st_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
			var scol: Color = FrontierTheme.COL_BRASS_BRIGHT if is_on else (FrontierTheme.COL_INK_MUTED if has_chip else FrontierTheme.COL_INK_SUBTLE)
			draw_string(font, lbl_p + Vector2(-ssz.x * 0.5, 12.0), st_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, scol)

	# Center readout hub
	draw_circle(ctr, WHEEL_INNER_R - 2.0, FrontierTheme.COL_BG_DEEP)
	draw_arc(ctr, WHEEL_INNER_R - 2.0, 0.0, TAU, 40, FrontierTheme.COL_BRASS_BRIGHT, 2.0)
	draw_arc(ctr, WHEEL_INNER_R - 6.0, 0.0, TAU, 36, FrontierTheme.COL_HAIRLINE, 1.0)
	if font != null:
		var hub_title: String = "HELMET"
		var hub_sub: String = "Release [Y]"
		if _hovered_idx >= 0:
			var hd: Dictionary = SLICE_DEFS[_hovered_idx]
			var hid: String = str(hd["id"])
			hub_title = str(hd["label"]).split(" ")[0]
			if not installed_chips.has(hid):
				hub_sub = "Not installed"
			else:
				hub_sub = "Disable" if bool(enabled_map.get(hid, true)) else "Enable"
		var tsz: Vector2 = font.get_string_size(hub_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
		var ssz2: Vector2 = font.get_string_size(hub_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 9)
		draw_string(font, ctr + Vector2(-tsz.x * 0.5, -2.0), hub_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, FrontierTheme.COL_INK)
		draw_string(font, ctr + Vector2(-ssz2.x * 0.5, 12.0), hub_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, FrontierTheme.COL_BRASS)
