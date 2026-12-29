class_name WeaponWheel
extends Control

# Radial Selected-Item / Weapon Wheel (Hold [U] or hold [Q] >= 0.18s; release to equip).
# 4 crisp sectors: Lightsaber (top), Blaster (right), Grenade (bottom), Unarmed (left).

signal weapon_selected(action_id: String)

const SLICE_DEFS: Array[Dictionary] = [
	{"id": "lightsaber", "label": "Lightsaber", "color": Color(0.32, 0.80, 1.00)},
	{"id": "blaster",    "label": "Blaster",    "color": Color(0.95, 0.56, 0.24)},
	{"id": "grenade",    "label": "Grenade",    "color": Color(0.96, 0.34, 0.22)},
	{"id": "unarmed",    "label": "Holster",    "color": Color(0.76, 0.72, 0.66)},
]

const WHEEL_OUTER_R: float = 152.0
const WHEEL_INNER_R: float = 52.0

var has_force: bool = true
var active_mode: int = 0  # 0 saber, 1 blaster, 2 unarmed, 3 grenade
var blaster_label: String = "DL-44 Blaster"
var grenade_label: String = "Thermal"
var grenade_count: int = 3
var saber_color: Color = Color(0.32, 0.80, 1.00)
var _hovered_idx: int = -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func open_wheel(force_ok: bool, cur_mode: int, custom_blaster: String, g_name: String, g_cnt: int, kyber_col: Color = Color(0.32, 0.80, 1.00)) -> void:
	has_force = force_ok
	active_mode = cur_mode
	blaster_label = custom_blaster if custom_blaster != "" else "DL-44 Blaster"
	grenade_label = g_name if g_name != "" else "Thermal"
	grenade_count = g_cnt
	saber_color = kyber_col
	_hovered_idx = -1
	visible = true
	queue_redraw()


func close_wheel(commit_hovered: bool = false) -> String:
	var picked: String = ""
	if commit_hovered and _hovered_idx >= 0 and _hovered_idx < SLICE_DEFS.size():
		picked = select_index(_hovered_idx)
	visible = false
	_hovered_idx = -1
	return picked


func set_hovered_index(idx: int) -> void:
	_hovered_idx = clampi(idx, -1, SLICE_DEFS.size() - 1)
	queue_redraw()


func select_index(idx: int) -> String:
	if idx < 0 or idx >= SLICE_DEFS.size():
		return ""
	var aid: String = str(SLICE_DEFS[idx]["id"])
	if aid == "lightsaber" and not has_force:
		GameEvents.toast_message.emit("Only Force-sensitive heroes can wield a lightsaber")
		return ""
	weapon_selected.emit(aid)
	return aid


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
			# Offset by +PI/4 so sector 0 (Lightsaber) sits centered at TOP (-PI/2)
			var ang: float = atan2(rel.y, rel.x) + PI * 0.75
			while ang < 0.0:
				ang += TAU
			ang = fmod(ang, TAU)
			_hovered_idx = clampi(int(floor(ang / (TAU / 4.0))), 0, 3)
		queue_redraw()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if _hovered_idx >= 0:
			select_index(_hovered_idx)
		visible = false
		_hovered_idx = -1
		accept_event()


func _draw() -> void:
	var ctr: Vector2 = size * 0.5
	var slice_ang: float = TAU / 4.0
	var font: Font = ThemeDB.fallback_font

	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.04, 0.06, 0.48), true)
	draw_circle(ctr, WHEEL_OUTER_R + 12.0, FrontierTheme.COL_BG_DEEP)
	draw_arc(ctr, WHEEL_OUTER_R + 12.0, 0.0, TAU, 64, FrontierTheme.COL_BRASS, 2.0)
	draw_arc(ctr, WHEEL_OUTER_R + 7.0, 0.0, TAU, 64, FrontierTheme.COL_HAIRLINE, 1.0)
	for k in 4:
		var ang_pin: float = float(k) * PI * 0.5
		var pp: Vector2 = ctr + Vector2(cos(ang_pin), sin(ang_pin)) * (WHEEL_OUTER_R + 12.0)
		draw_colored_polygon(PackedVector2Array([pp + Vector2(0, -4), pp + Vector2(4, 0), pp + Vector2(0, 4), pp + Vector2(-4, 0)]), FrontierTheme.COL_BRASS_BRIGHT)

	for i in 4:
		var def: Dictionary = SLICE_DEFS[i]
		var aid: String = str(def["id"])
		var locked: bool = (aid == "lightsaber" and not has_force)
		var is_active: bool = (aid == "lightsaber" and active_mode == 0) or (aid == "blaster" and active_mode == 1) or (aid == "unarmed" and active_mode == 2) or (aid == "grenade" and active_mode == 3)
		var hovered: bool = (i == _hovered_idx)
		var a0: float = -PI * 0.75 + float(i) * slice_ang + 0.04
		var a1: float = -PI * 0.75 + float(i + 1) * slice_ang - 0.04
		var base_col: Color = saber_color if aid == "lightsaber" else (def["color"] as Color)
		var fill_col: Color
		if locked:
			fill_col = Color(0.06, 0.075, 0.105, 0.90)
		elif hovered:
			fill_col = Color(base_col.r, base_col.g, base_col.b, 0.46)
		elif is_active:
			fill_col = Color(base_col.r, base_col.g, base_col.b, 0.26)
		else:
			fill_col = FrontierTheme.COL_SURFACE

		var segs: int = 18
		var pts := PackedVector2Array()
		for s in segs + 1:
			var a: float = lerpf(a0, a1, float(s) / float(segs))
			pts.append(ctr + Vector2(cos(a), sin(a)) * (WHEEL_OUTER_R + (6.0 if hovered else 0.0)))
		for s in range(segs, -1, -1):
			var a: float = lerpf(a0, a1, float(s) / float(segs))
			pts.append(ctr + Vector2(cos(a), sin(a)) * WHEEL_INNER_R)
		draw_colored_polygon(pts, fill_col)
		var border_col: Color = FrontierTheme.COL_BRASS_BRIGHT if hovered and not locked else (base_col if is_active and not locked else FrontierTheme.COL_BRASS_DIM)
		pts.append(pts[0])
		draw_polyline(pts, border_col, 2.3 if hovered else (1.8 if is_active else 1.2))

		var mid_a: float = (a0 + a1) * 0.5
		var lbl_p: Vector2 = ctr + Vector2(cos(mid_a), sin(mid_a)) * ((WHEEL_INNER_R + WHEEL_OUTER_R) * 0.54)
		if font != null:
			var title: String = str(def["label"])
			var sub: String = ""
			match aid:
				"lightsaber":
					sub = "LOCKED" if locked else ("EQUIPPED" if is_active else "[1] Force Blade")
				"blaster":
					sub = blaster_label.left(14)
				"grenade":
					sub = "EQUIPPED x%d" % grenade_count if is_active else ("%s x%d [6]" % [grenade_label.split(" ")[0], grenade_count])
				"unarmed":
					sub = "EQUIPPED" if is_active else "[3] Empty Hands"
			var tsz: Vector2 = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
			draw_string(font, lbl_p + Vector2(-tsz.x * 0.5, -2.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, FrontierTheme.COL_INK if not locked else FrontierTheme.COL_INK_SUBTLE)
			var ssz: Vector2 = font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 9)
			draw_string(font, lbl_p + Vector2(-ssz.x * 0.5, 12.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, FrontierTheme.COL_BRASS_BRIGHT if (hovered or is_active) and not locked else FrontierTheme.COL_INK_MUTED)

	draw_circle(ctr, WHEEL_INNER_R - 2.0, FrontierTheme.COL_BG_DEEP)
	draw_arc(ctr, WHEEL_INNER_R - 2.0, 0.0, TAU, 40, FrontierTheme.COL_BRASS_BRIGHT, 2.0)
	draw_arc(ctr, WHEEL_INNER_R - 6.0, 0.0, TAU, 36, FrontierTheme.COL_HAIRLINE, 1.0)
	if font != null:
		var htitle: String = "WEAPONS"
		var hsub: String = "Hold U / Q"
		if _hovered_idx >= 0:
			htitle = str(SLICE_DEFS[_hovered_idx]["label"]).to_upper()
			hsub = "Release to pick"
		var htsz: Vector2 = font.get_string_size(htitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
		var hssz: Vector2 = font.get_string_size(hsub, HORIZONTAL_ALIGNMENT_LEFT, -1, 9)
		draw_string(font, ctr + Vector2(-htsz.x * 0.5, -2.0), htitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, FrontierTheme.COL_INK)
		draw_string(font, ctr + Vector2(-hssz.x * 0.5, 12.0), hsub, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, FrontierTheme.COL_BRASS)
