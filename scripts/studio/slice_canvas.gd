class_name SliceCanvas
extends Control

# Interactive orthographic 2D slice drafting canvas for VoxelBlueprintData.
# Features:
#   - Onion-skin ghost outlines of Z-1 (steel cyan) and Z+1 (warm amber)
#   - Shape-accurate glyphs (Cube, Bevel, Wedge 45°, Corner, Cylinder, Glasteel)
#   - Functional core badges & live conduit wire lines
#   - Click/drag paint, RMB erase, Box-Fill drag preview, Wire-Connect mode, Eyedropper
#   - X-Mirror symmetry preview & Stamp rotation (R)

signal blueprint_modified()
signal cell_eyedropped(shape: int, mat: int, rot: int, core: String)
signal hover_cell_changed(cell: Vector3i, valid: bool)

enum Tool { PAINT = 0, FILL = 1, WIRE = 2, EYEDROPPER = 3 }

const COL_BG := Color(0.055, 0.052, 0.048, 1.0)
const COL_GRID := Color(0.92, 0.87, 0.79, 0.08)
const COL_GRID_MAJOR := Color(0.92, 0.87, 0.79, 0.16)
const COL_MIRROR := Color(0.88, 0.61, 0.24, 0.55)
const COL_ONION_BELOW := Color(0.30, 0.68, 0.85, 0.34)
const COL_ONION_ABOVE := Color(0.95, 0.66, 0.26, 0.34)
const COL_WIRE_POWER := Color(0.98, 0.72, 0.24, 0.92)
const COL_WIRE_SIGNAL := Color(0.30, 0.86, 0.96, 0.92)

var blueprint: VoxelBlueprintData
var active_z: int = 4
var active_tool: Tool = Tool.PAINT
var active_shape: int = VoxelBlueprintData.Shape.CUBE
var active_mat: int = 0
var active_rot: int = 0
var active_core: String = ""
var mirror_x: bool = true
var onion_skin: bool = true

var _hover_cell: Vector2i = Vector2i(-1, -1)
var _painting: bool = false
var _erasing: bool = false
var _fill_start: Vector2i = Vector2i(-1, -1)
var _wire_start: Vector3i = Vector3i(-1, -1, -1)
var _grid_origin: Vector2 = Vector2.ZERO
var _cell_px: float = 24.0


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL


func set_blueprint(bp: VoxelBlueprintData) -> void:
	blueprint = bp
	active_z = clampi(active_z, 0, bp.grid_size.z - 1) if bp != null else 0
	_wire_start = Vector3i(-1, -1, -1)
	_fill_start = Vector2i(-1, -1)
	queue_redraw()


func _compute_grid_metrics() -> void:
	if blueprint == null:
		return
	var gw: float = float(blueprint.grid_size.x)
	var gh: float = float(blueprint.grid_size.y)
	var pad: float = 28.0
	var avail_w: float = maxf(64.0, size.x - pad * 2.0)
	var avail_h: float = maxf(64.0, size.y - pad * 2.0)
	_cell_px = floorf(minf(avail_w / gw, avail_h / gh))
	_cell_px = clampf(_cell_px, 10.0, 44.0)
	var total := Vector2(gw * _cell_px, gh * _cell_px)
	_grid_origin = (size - total) * 0.5


func _screen_to_cell(local_p: Vector2) -> Vector2i:
	if blueprint == null or _cell_px <= 0.0:
		return Vector2i(-1, -1)
	var cx: int = int(floor((local_p.x - _grid_origin.x) / _cell_px))
	# Flip Y so high Y (barrel tip / top of helmet) sits at top of 2D canvas
	var cy_raw: int = int(floor((local_p.y - _grid_origin.y) / _cell_px))
	var cy: int = (blueprint.grid_size.y - 1) - cy_raw
	if cx < 0 or cx >= blueprint.grid_size.x or cy < 0 or cy >= blueprint.grid_size.y:
		return Vector2i(-1, -1)
	return Vector2i(cx, cy)


func _cell_rect(cx: int, cy: int) -> Rect2:
	var ry: int = (blueprint.grid_size.y - 1) - cy
	return Rect2(_grid_origin + Vector2(float(cx) * _cell_px, float(ry) * _cell_px), Vector2(_cell_px, _cell_px))


func _cell_center(cx: int, cy: int) -> Vector2:
	return _cell_rect(cx, cy).get_center()


func _gui_input(event: InputEvent) -> void:
	if blueprint == null:
		return
	_compute_grid_metrics()

	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var c: Vector2i = _screen_to_cell(mm.position)
		if c != _hover_cell:
			_hover_cell = c
			hover_cell_changed.emit(Vector3i(c.x, c.y, active_z), c.x >= 0)
			if _painting and active_tool == Tool.PAINT and c.x >= 0:
				blueprint.set_voxel(Vector3i(c.x, c.y, active_z), active_shape, active_mat, active_rot, active_core, mirror_x, false)
				blueprint_modified.emit()
			elif _erasing and c.x >= 0:
				blueprint.erase_voxel(Vector3i(c.x, c.y, active_z), mirror_x, false)
				blueprint_modified.emit()
		queue_redraw()
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		var c: Vector2i = _screen_to_cell(mb.position)
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed and c.x >= 0:
				_erasing = true
				blueprint.erase_voxel(Vector3i(c.x, c.y, active_z), mirror_x, true)
				blueprint_modified.emit()
				queue_redraw()
			elif not mb.pressed:
				_erasing = false
			return

		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and c.x >= 0:
				match active_tool:
					Tool.PAINT:
						_painting = true
						blueprint.set_voxel(Vector3i(c.x, c.y, active_z), active_shape, active_mat, active_rot, active_core, mirror_x, true)
						blueprint_modified.emit()
					Tool.FILL:
						_fill_start = c
					Tool.WIRE:
						var p3 := Vector3i(c.x, c.y, active_z)
						if _wire_start.x < 0:
							if blueprint.voxels.has(p3):
								_wire_start = p3
						else:
							if p3 != _wire_start and blueprint.voxels.has(p3):
								blueprint.add_wire(_wire_start, p3, "power", true)
								blueprint_modified.emit()
							_wire_start = Vector3i(-1, -1, -1)
					Tool.EYEDROPPER:
						var pk := Vector3i(c.x, c.y, active_z)
						if blueprint.voxels.has(pk):
							var cell: Dictionary = blueprint.voxels[pk]
							cell_eyedropped.emit(int(cell["shape"]), int(cell["mat"]), int(cell["rot"]), str(cell["core"]))
			elif not mb.pressed:
				_painting = false
				if active_tool == Tool.FILL and _fill_start.x >= 0 and c.x >= 0:
					blueprint.box_fill(Vector3i(_fill_start.x, _fill_start.y, active_z), Vector3i(c.x, c.y, active_z), active_shape, active_mat, active_rot, mirror_x)
					blueprint_modified.emit()
				_fill_start = Vector2i(-1, -1)
			queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), COL_BG, true)
	if blueprint == null:
		return
	_compute_grid_metrics()

	var gw: int = blueprint.grid_size.x
	var gh: int = blueprint.grid_size.y
	var board_rect := Rect2(_grid_origin, Vector2(float(gw) * _cell_px, float(gh) * _cell_px))
	draw_rect(board_rect, Color(0.08, 0.076, 0.072, 1.0), true)

	# 1. Onion-skin ghost layers (Z-1 cyan, Z+1 warm amber)
	if onion_skin:
		for key in blueprint.voxels.keys():
			var p: Vector3i = key
			if p.z == active_z - 1:
				draw_rect(_cell_rect(p.x, p.y).grow(-1.5), COL_ONION_BELOW, false, 1.5)
			elif p.z == active_z + 1:
				draw_rect(_cell_rect(p.x, p.y).grow(-3.0), COL_ONION_ABOVE, false, 1.5)

	# 2. Active Z layer cells
	for key in blueprint.voxels.keys():
		var p: Vector3i = key
		if p.z != active_z:
			continue
		var cell: Dictionary = blueprint.voxels[p]
		_draw_cell(_cell_rect(p.x, p.y), cell)

	# 3. Grid hairlines
	for x in gw + 1:
		var px: float = _grid_origin.x + float(x) * _cell_px
		var col: Color = COL_GRID_MAJOR if (x % 4 == 0) else COL_GRID
		draw_line(Vector2(px, board_rect.position.y), Vector2(px, board_rect.end.y), col, 1.0)
	for y in gh + 1:
		var py: float = _grid_origin.y + float(y) * _cell_px
		var col: Color = COL_GRID_MAJOR if (y % 4 == 0) else COL_GRID
		draw_line(Vector2(board_rect.position.x, py), Vector2(board_rect.end.x, py), col, 1.0)

	# 4. X-Mirror symmetry guide line
	if mirror_x:
		var mid_x: float = _grid_origin.x + float(gw) * _cell_px * 0.5
		draw_line(Vector2(mid_x, board_rect.position.y - 6.0), Vector2(mid_x, board_rect.end.y + 6.0), COL_MIRROR, 1.5)

	# 5. Conduit wires (drawn brightly if either endpoint touches active Z, muted otherwise)
	for w in blueprint.wires:
		var f: Vector3i = w["from"]
		var t: Vector3i = w["to"]
		var on_layer: bool = (f.z == active_z or t.z == active_z)
		var wcol: Color = COL_WIRE_SIGNAL if str(w["kind"]) == "signal" else COL_WIRE_POWER
		if not on_layer:
			wcol.a = 0.20
		var fp: Vector2 = _cell_center(f.x, f.y)
		var tp: Vector2 = _cell_center(t.x, t.y)
		draw_line(fp, tp, wcol, 2.5 if on_layer else 1.2)
		if on_layer:
			draw_circle(fp, 3.2, wcol)
			draw_circle(tp, 3.2, wcol)

	# 6. Wire drag preview
	if active_tool == Tool.WIRE and _wire_start.x >= 0 and _hover_cell.x >= 0:
		draw_line(_cell_center(_wire_start.x, _wire_start.y), _cell_center(_hover_cell.x, _hover_cell.y), Color(1.0, 0.85, 0.35, 0.9), 2.0)

	# 7. Box-Fill preview
	if active_tool == Tool.FILL and _fill_start.x >= 0 and _hover_cell.x >= 0:
		var x0: int = mini(_fill_start.x, _hover_cell.x)
		var x1: int = maxi(_fill_start.x, _hover_cell.x)
		var y0: int = mini(_fill_start.y, _hover_cell.y)
		var y1: int = maxi(_fill_start.y, _hover_cell.y)
		var r0: Rect2 = _cell_rect(x0, y1)
		var r1: Rect2 = _cell_rect(x1, y0)
		var fill_rect := r0.merge(r1)
		draw_rect(fill_rect, Color(0.88, 0.61, 0.24, 0.20), true)
		draw_rect(fill_rect, Color(0.88, 0.61, 0.24, 0.85), false, 1.5)

	# 8. Hover cursor & X-mirror preview
	if _hover_cell.x >= 0:
		var hr: Rect2 = _cell_rect(_hover_cell.x, _hover_cell.y)
		draw_rect(hr, Color(0.95, 0.90, 0.82, 0.85), false, 2.0)
		if mirror_x and active_tool in [Tool.PAINT, Tool.FILL]:
			var mx: int = (gw - 1) - _hover_cell.x
			if mx != _hover_cell.x:
				draw_rect(_cell_rect(mx, _hover_cell.y), Color(0.88, 0.61, 0.24, 0.65), false, 1.5)


func _draw_cell(rect: Rect2, cell: Dictionary) -> void:
	var shape: int = int(cell["shape"])
	var mat_info: Dictionary = VoxelBlueprintData.MATERIALS[int(cell["mat"])]
	var col: Color = mat_info["color"]
	var core_id: String = str(cell["core"])
	var inset := rect.grow(-1.0)

	if shape == VoxelBlueprintData.Shape.GLASTEEL:
		draw_rect(inset, Color(0.28, 0.78, 0.95, 0.45), true)
		draw_rect(inset, Color(0.55, 0.90, 1.0, 0.85), false, 1.2)
		draw_line(inset.position, inset.end, Color(0.75, 0.96, 1.0, 0.6), 1.0)
	elif shape == VoxelBlueprintData.Shape.CYLINDER:
		draw_circle(inset.get_center(), inset.size.x * 0.46, col)
		draw_arc(inset.get_center(), inset.size.x * 0.46, 0.0, TAU, 16, col.lightened(0.25), 1.2)
	elif shape == VoxelBlueprintData.Shape.WEDGE:
		var pts := PackedVector2Array([
			Vector2(inset.position.x, inset.end.y),
			inset.end,
			Vector2(inset.position.x, inset.position.y),
		])
		draw_colored_polygon(pts, col)
	elif shape == VoxelBlueprintData.Shape.BEVEL:
		draw_rect(inset, col, true)
		draw_rect(inset.grow(-2.5), col.lightened(0.16), false, 1.0)
	elif shape == VoxelBlueprintData.Shape.CORNER_SLOPE:
		var pts := PackedVector2Array([
			inset.position,
			Vector2(inset.end.x, inset.position.y),
			inset.end,
			Vector2(inset.position.x + inset.size.x * 0.35, inset.end.y),
		])
		draw_colored_polygon(pts, col)
	else:
		draw_rect(inset, col, true)
		draw_rect(inset, Color(0.0, 0.0, 0.0, 0.22), false, 1.0)

	# Functional core badge overlay
	if core_id != "" and VoxelBlueprintData.CORE_CATALOG.has(core_id):
		var cinfo: Dictionary = VoxelBlueprintData.CORE_CATALOG[core_id]
		var ccol: Color = cinfo["color"]
		draw_rect(inset.grow(-2.0), ccol, false, 2.0)
		var font: Font = ThemeDB.fallback_font
		if font != null and _cell_px >= 16.0:
			var short_lbl: String = str(cinfo["short"])
			draw_string(font, inset.position + Vector2(1.0, inset.size.y * 0.66), short_lbl, HORIZONTAL_ALIGNMENT_CENTER, inset.size.x - 2.0, 10, Color(0.05, 0.05, 0.05, 0.96))
