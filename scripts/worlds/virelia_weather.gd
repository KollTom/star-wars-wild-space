class_name VireliaWeather
extends Node3D

# The Hush of Virelia: now and then the mist closes, the forest goes silent and only the crystals ring. Nobody sees far
# then, the enemies too. The clock decides, so co-op friends get it together. A mission keeps it going with force_hush().

const SLOT := 720  # seconds; one Hush in each, at a time that differs from slot to slot
const HUSH_SEC := 100.0
const NOTES: Array = [0.5, 0.625, 0.75, 1.0, 1.25]

static var sight := 1.0  # how far enemies on this planet see compared to a clear day

var world: Node3D  # MosVespera
var hush := 0.0  # 0..1

var _forced_t := 0.0
var _next_note := 0.0


func _init(a_world: Node3D) -> void:
	world = a_world
	name = "VireliaWeather"


func _exit_tree() -> void:
	sight = 1.0


## Whether the clock says that the mist is closed at this moment
static func plan(unix: float) -> bool:
	var slot: int = int(unix / SLOT)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(slot)
	var at: float = rng.randf_range(20.0, SLOT - HUSH_SEC - 20.0)
	var t: float = unix - float(slot * SLOT)
	return t >= at and t < at + HUSH_SEC


## Call it every frame while the Hush should go on
func force_hush() -> void:
	_forced_t = 0.5


func _process(delta: float) -> void:
	var here: bool = is_visible_in_tree() and not world._in_orbit_view
	_forced_t -= delta
	var closed: bool = here and (_forced_t > 0.0 or plan(Time.get_unix_time_from_system()))
	if closed and hush == 0.0 and world._player_mode != "pilot":
		GameEvents.toast_message.emit("The Hush. The mist closes, and nobody sees far, your enemies too.")
	hush = move_toward(hush, 1.0 if closed else 0.0, delta / 8.0 if here else 1.0)
	sight = lerpf(1.0, 0.45, hush)
	_next_note -= delta
	if hush > 0.5 and _next_note <= 0.0:
		_next_note = randf_range(2.0, 4.5)
		AudioDirector.play_sfx("crystal_chime", -17.0, 0.0, NOTES.pick_random())
