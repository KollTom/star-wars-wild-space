class_name HelmDial
extends Control

# The instrument at the Death Star's helm: keep the needle in the green ring. Around it how far the station has been steered.

const GREEN: float = 0.34
const YELLOW: float = 0.72
const R: float = 92.0

var station: DeathStar
var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	custom_minimum_size = Vector2(R * 2.0 + 60.0, R * 2.0 + 70.0)
	size = custom_minimum_size
	offset_left = -size.x * 0.5
	offset_right = size.x * 0.5
	offset_top = -size.y - 14.0
	offset_bottom = -14.0
	_font = FrontierTheme.make_title_font()


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var c := Vector2(size.x * 0.5, R + 14.0)
	var col: Color = [FrontierTheme.COL_ERR, FrontierTheme.COL_BRASS_BRIGHT, FrontierTheme.COL_OK][0 if station.pace() <= 0.0 else (1 if station.pace() < 1.0 else 2)]
	draw_circle(c, R + 12.0, Color(0.02, 0.03, 0.05, 0.72))
	draw_arc(c, R + 7.0, -PI * 0.5, PI * 1.5, 96, Color(1, 1, 1, 0.14), 6.0, true)
	draw_arc(c, R + 7.0, -PI * 0.5, -PI * 0.5 + TAU * maxf(0.001, station.steered()), 96, FrontierTheme.COL_BRASS_BRIGHT, 6.0, true)
	draw_circle(c, R * YELLOW, Color(0.9, 0.7, 0.3, 0.07))
	draw_arc(c, R * YELLOW, 0.0, TAU, 72, Color(0.9, 0.7, 0.3, 0.45), 1.5, true)
	draw_circle(c, R * GREEN, Color(0.35, 0.9, 0.5, 0.16))
	draw_arc(c, R * GREEN, 0.0, TAU, 56, Color(0.4, 0.95, 0.55, 0.95), 2.5, true)
	for i in 12:
		var d := Vector2.from_angle(TAU * i / 12.0)
		draw_line(c + d * (R - 7.0), c + d * R, Color(1, 1, 1, 0.3), 1.5, true)
	var p: Vector2 = c + station.needle * (R - 6.0)
	draw_line(c, p, Color(col, 0.5), 3.0, true)
	draw_circle(p, 9.0, Color(0.0, 0.0, 0.0, 0.6))
	draw_circle(p, 7.0, col)
	var hint: String = InputPromptHelper.format_tokens("Keep it in the green: %s   ·   [{interact}] get up" % ("the stick" if GameSettings.touch else "[{move_forward}][{move_left}][{move_back}][{move_right}]"))
	draw_string_outline(_font, Vector2(-150.0, size.y - 8.0), hint, HORIZONTAL_ALIGNMENT_CENTER, size.x + 300.0, 17, 6, Color(0, 0, 0, 0.8))
	draw_string(_font, Vector2(-150.0, size.y - 8.0), hint, HORIZONTAL_ALIGNMENT_CENTER, size.x + 300.0, 17, FrontierTheme.COL_INK)
