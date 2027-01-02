extends Node
# Godot opens a hover box at the mouse and leaves it there. This moves every hover box along with the mouse.

const OFFSET := Vector2(16.0, 16.0)
const EDGE := 6.0

var _tip: PopupPanel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(func(n: Node) -> void:
		if n is PopupPanel and (n as PopupPanel).theme_type_variation == &"TooltipPanel":
			_tip = n)


func _process(_delta: float) -> void:
	if is_instance_valid(_tip) and _tip.visible:
		_tip.position = Vector2i(place(get_viewport().get_mouse_position(), Vector2(_tip.size), get_viewport().get_visible_rect().size))


# Right below the mouse, on its other side near the right and lower edge, never outside the screen
static func place(mouse: Vector2, box: Vector2, screen: Vector2) -> Vector2:
	var at: Vector2 = mouse + OFFSET
	for i in 2:
		if at[i] + box[i] > screen[i] - EDGE:
			at[i] = mouse[i] - OFFSET[i] - box[i]
	return at.clamp(Vector2(EDGE, EDGE), (screen - box - Vector2(EDGE, EDGE)).max(Vector2(EDGE, EDGE)))
