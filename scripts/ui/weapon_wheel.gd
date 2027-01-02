class_name WeaponWheel
extends Control

# Radial Selected-Item / Weapon Wheel (Hold [B] or hold [Q] >= 0.18s; release to equip).
# Dynamically hides Lightsaber for non-Force heroes and includes TWO blaster slots!

signal weapon_selected(action_id: String)

const WHEEL_OUTER_R: float = 156.0
const WHEEL_INNER_R: float = 52.0

var has_force: bool = true
var has_blaster_1: bool = true
var has_blaster_2: bool = false
var active_mode: int = 0  # 0 saber, 1 blaster, 2 unarmed, 3 grenade
var active_blaster_slot: int = 0
var blaster_label: String = "DL-44 Blaster"
var blaster_2_label: String = "Secondary"
var grenade_label: String = "Thermal"
var grenade_count: int = 3
var saber_color: Color = Color(0.32, 0.80, 1.00)
var _hovered_idx: int = -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func _get_slices() -> Array[Dictionary]:
	var slices: Array[Dictionary] = []
	if has_force:
		slices.append({"id": "lightsaber", "label": "Lightsaber", "color": saber_color})
	slices.append({"id": "blaster_1", "label": "Blaster 1", "color": Color(0.95, 0.56, 0.24)})
	slices.append({"id": "blaster_2", "label": "Blaster 2", "color": Color(0.96, 0.72, 0.26)})
	slices.append({"id": "grenade", "label": "Grenade", "color": Color(0.96, 0.34, 0.22)})
	slices.append({"id": "unarmed", "label": "Holster", "color": Color(0.76, 0.72, 0.66)})
	return slices


func open_wheel(force_ok: bool, cur_mode: int, custom_blaster: String, g_name: String, g_cnt: int, kyber_col: Color = Color(0.32, 0.80, 1.00), b2_name: String = "", cur_b_slot: int = 0, b1_equipped: bool = true) -> void:
	has_force = force_ok
	has_blaster_1 = b1_equipped or (custom_blaster != "")
	has_blaster_2 = (b2_name != "")
	active_mode = cur_mode
	active_blaster_slot = cur_b_slot
	blaster_label = custom_blaster if custom_blaster != "" else "No Blaster"
	blaster_2_label = b2_name if b2_name != "" else "Empty Slot"
	grenade_label = g_name if g_name != "" else "Thermal"
	grenade_count = g_cnt
	saber_color = kyber_col
	_hovered_idx = -1
	visible = true
	queue_redraw()


func close_wheel(commit_hovered: bool = false) -> String:
	var slices: Array[Dictionary] = _get_slices()
	var picked: String = ""
	if commit_hovered and _hovered_idx >= 0 and _hovered_idx < slices.size():
		picked = select_index(_hovered_idx)
	visible = false
	_hovered_idx = -1
	return picked


func set_hovered_index(idx: int) -> void:
	var slices: Array[Dictionary] = _get_slices()
	_hovered_idx = clampi(idx, -1, slices.size() - 1)
	queue_redraw()


func _is_slice_locked(aid: String) -> bool:
	if aid == "blaster_1" and not has_blaster_1:
		return true
	if aid == "blaster_2" and not has_blaster_2:
		return true
	return false


func select_index(idx: int) -> String:
	var slices: Array[Dictionary] = _get_slices()
	if idx < 0 or idx >= slices.size():
		return ""
	var aid: String = str(slices[idx]["id"])
	if _is_slice_locked(aid):
		return ""
	weapon_selected.emit(aid)
	return aid


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	var slices: Array[Dictionary] = _get_slices()
	var count: int = slices.size()
	var ctr: Vector2 = size * 0.5
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var rel: Vector2 = mm.position - ctr
		if rel.length() < WHEEL_INNER_R * 0.72:
			_hovered_idx = -1
		else:
			var slice_ang: float = TAU / float(count)
			var ang: float = atan2(rel.y, rel.x) + PI * 0.5 + slice_ang * 0.5
			while ang < 0.0:
				ang += TAU
			ang = fmod(ang, TAU)
			_hovered_idx = clampi(int(floor(ang / slice_ang)), 0, count - 1)
		queue_redraw()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if _hovered_idx >= 0:
			select_index(_hovered_idx)
		visible = false
		_hovered_idx = -1
		accept_event()


func _draw() -> void:
	var slices: Array[Dictionary] = _get_slices()
	var count: int = slices.size()
	var ctr: Vector2 = size * 0.5
	var slice_ang: float = TAU / float(count)
	var start_base: float = -PI * 0.5 - slice_ang * 0.5
	var font: Font = ThemeDB.fallback_font

	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.04, 0.06, 0.48), true)
	draw_circle(ctr, WHEEL_OUTER_R + 12.0, FrontierTheme.COL_BG_DEEP)
	draw_arc(ctr, WHEEL_OUTER_R + 12.0, 0.0, TAU, 64, FrontierTheme.COL_BRASS, 2.0)
	draw_arc(ctr, WHEEL_OUTER_R + 7.0, 0.0, TAU, 64, FrontierTheme.COL_HAIRLINE, 1.0)

	for i in count:
		var def: Dictionary = slices[i]
		var aid: String = str(def["id"])
		var locked: bool = _is_slice_locked(aid)
		var is_active: bool = (
			(aid == "lightsaber" and active_mode == 0)
			or (aid == "blaster_1" and active_mode == 1 and active_blaster_slot == 0)
			or (aid == "blaster_2" and active_mode == 1 and active_blaster_slot == 1)
			or (aid == "unarmed" and active_mode == 2)
			or (aid == "grenade" and active_mode == 3)
		)
		var hovered: bool = (i == _hovered_idx) and not locked
		var a0: float = start_base + float(i) * slice_ang + 0.04
		var a1: float = start_base + float(i + 1) * slice_ang - 0.04
		var base_col: Color = def["color"] as Color
		var fill_col: Color
		if locked:
			fill_col = Color(0.06, 0.075, 0.105, 0.88)
		elif hovered:
			fill_col = Color(base_col.r, base_col.g, base_col.b, 0.46)
		elif is_active:
			fill_col = Color(base_col.r, base_col.g, base_col.b, 0.26)
		else:
			fill_col = FrontierTheme.COL_SURFACE

		var segs: int = 16
		var pts := PackedVector2Array()
		for s in segs + 1:
			var a: float = lerpf(a0, a1, float(s) / float(segs))
			pts.append(ctr + Vector2(cos(a), sin(a)) * (WHEEL_OUTER_R + (6.0 if hovered else 0.0)))
		for s in range(segs, -1, -1):
			var a: float = lerpf(a0, a1, float(s) / float(segs))
			pts.append(ctr + Vector2(cos(a), sin(a)) * WHEEL_INNER_R)
		draw_colored_polygon(pts, fill_col)
		var border_col: Color = FrontierTheme.COL_BRASS_BRIGHT if hovered else (base_col if is_active else FrontierTheme.COL_BRASS_DIM)
		pts.append(pts[0])
		draw_polyline(pts, border_col, 2.3 if hovered else (1.8 if is_active else 1.2))

		var mid_a: float = (a0 + a1) * 0.5
		var lbl_p: Vector2 = ctr + Vector2(cos(mid_a), sin(mid_a)) * ((WHEEL_INNER_R + WHEEL_OUTER_R) * 0.54)
		if font != null:
			var title: String = str(def["label"])
			var sub: String = ""
			match aid:
				"lightsaber":
					sub = "EQUIPPED" if is_active else "[1] Force Blade"
				"blaster_1":
					sub = "LOCKED" if locked else blaster_label.left(14)
				"blaster_2":
					sub = "LOCKED" if locked else blaster_2_label.left(14)
				"grenade":
					sub = "EQUIPPED x%d" % grenade_count if is_active else ("%s x%d [4]" % [grenade_label.split(" ")[0], grenade_count])
				"unarmed":
					sub = "EQUIPPED" if is_active else "Empty Hands"
			var tsz: Vector2 = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
			draw_string(font, lbl_p + Vector2(-tsz.x * 0.5, -2.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, FrontierTheme.COL_INK)
			var ssz: Vector2 = font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 9)
			draw_string(font, lbl_p + Vector2(-ssz.x * 0.5, 12.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, FrontierTheme.COL_BRASS_BRIGHT if (hovered or is_active) else FrontierTheme.COL_INK_MUTED)

	draw_circle(ctr, WHEEL_INNER_R - 2.0, FrontierTheme.COL_BG_DEEP)
	draw_arc(ctr, WHEEL_INNER_R - 2.0, 0.0, TAU, 40, FrontierTheme.COL_BRASS_BRIGHT, 2.0)
	draw_arc(ctr, WHEEL_INNER_R - 6.0, 0.0, TAU, 36, FrontierTheme.COL_HAIRLINE, 1.0)
	if font != null:
		var htitle: String = "WEAPONS"
		var hsub: String = "Tap a slice" if GameSettings.touch else "Hold %s / %s" % [InputPromptHelper.key_label(&"weapon_wheel", "B"), InputPromptHelper.key_label(&"weapon_swap", "Q")]
		if _hovered_idx >= 0 and _hovered_idx < count:
			htitle = str(slices[_hovered_idx]["label"]).to_upper()
			hsub = "Release to pick"
		var htsz: Vector2 = font.get_string_size(htitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
		var hssz: Vector2 = font.get_string_size(hsub, HORIZONTAL_ALIGNMENT_LEFT, -1, 9)
		draw_string(font, ctr + Vector2(-htsz.x * 0.5, -2.0), htitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, FrontierTheme.COL_INK)
		draw_string(font, ctr + Vector2(-hssz.x * 0.5, 12.0), hsub, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, FrontierTheme.COL_BRASS)
