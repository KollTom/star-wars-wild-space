extends RefCounted
class_name GpuMemoryReserve
# Integrated graphics chips can report only 256 MB of own memory and allow 4096 separate allocations.
# Once that memory is full, Godot (seen in 4.7.2) gives every new buffer its own allocation, so Kessara's
# many small meshes ran into the 4096 limit: missing model parts, thousands of errors, then a crash.
# Before anything big loads, this claims shared memory blocks for small buffers and keeps tiny pins in
# them, so the blocks stay alive and their gaps are too small for textures to take.

const TINY := 4096 # Godot keeps buffers up to this size in a pool of their own
const TINY_COUNT := 3000
const GAP := 68 * 1024
const GAP_COUNT := 1200

static var _pins: Array[RID] = []


static func claim() -> void:
	var rd := RenderingServer.get_rendering_device()
	if rd == null or not _pins.is_empty():
		return
	var gaps: Array[RID] = []
	for i in TINY_COUNT:
		(_pins if i % 100 == 0 else gaps).append(rd.vertex_buffer_create(TINY))
	for i in GAP_COUNT:
		gaps.append(rd.vertex_buffer_create(GAP))
		_pins.append(rd.vertex_buffer_create(TINY + 16))
	for b in gaps:
		rd.free_rid(b)


static func release() -> void:
	var rd := RenderingServer.get_rendering_device()
	for b in _pins:
		rd.free_rid(b)
	_pins.clear()
