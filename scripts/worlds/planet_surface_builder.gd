class_name PlanetSurfaceBuilder
extends RefCounted

# Modular facade delegating to the M6.4 Gold-Bar curved-world planet builders:
#   - IgnisTerrainBuilder (Cinderforge Citadel, Slag Harbor, Ashfall Refinery, lava rivers)
#   - VireliaTerrainBuilder (Sylvan Spire, Mistwood Village, Emerald Terraces, Kyber lagoon)

# A planet can also be built little by little while the game runs: start(), then build, then step() every frame.
# finish() does all that is left at once. Without start() a build runs in one go.

const FRAME_USEC := 3000  # a piece is never cut, so a frame can take longer than this

class Gate extends RefCounted:
	signal open

static var _gate: Gate  # null: in one go
static var _frame_start: int


static func start() -> void:
	_gate = Gate.new()
	_frame_start = Time.get_ticks_usec()


static func step() -> void:
	if _gate != null:
		_frame_start = Time.get_ticks_usec()
		_gate.open.emit()


static func finish() -> void:
	var gate: Gate = _gate
	_gate = null
	if gate != null:
		gate.open.emit()


# The builders call this between two pieces of work
static func breathe() -> void:
	if _gate != null and Time.get_ticks_usec() - _frame_start > FRAME_USEC:
		await _gate.open


# Reads the big files of a planet on other threads, they stay loaded as long as the returned array is kept
static func load_files(planet_id: String) -> Array:
	var paths: Array[String] = []
	for dir: String in ["res://assets/models/worlds/%s/" % planet_id, "res://assets/textures/%s/" % planet_id]:
		for file in ResourceLoader.list_directory(dir):
			if file.begins_with(planet_id + "_"):
				paths.append(dir + file)
				ResourceLoader.load_threaded_request(dir + file)
	var out: Array = []
	for path in paths:
		while _gate != null and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await _gate.open
		out.append(ResourceLoader.load_threaded_get(path))
	return out


static func build_ignis_surface(root: Node3D) -> Dictionary:
	return await IgnisTerrainBuilder.build_ignis_world(root)


static func build_virelia_surface(root: Node3D) -> Dictionary:
	return await VireliaTerrainBuilder.build_virelia_world(root)
