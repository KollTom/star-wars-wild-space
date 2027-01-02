class_name CreatureBurrow
extends RefCounted

# Heap of dug-out sand with a dark hole, drawn with the painted Kessera material (colour in the vertices).

static var _mesh: ArrayMesh


static func material() -> Material:
	return KessaraLook.material("clay")


static func mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	const RINGS := [[0.0, -0.02], [0.13, -0.01], [0.17, 0.11], [0.30, 0.17], [0.52, 0.08], [0.95, -0.10]]  # radius, height
	const SEG := 14
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wobble := RandomNumberGenerator.new()
	wobble.seed = 4
	for i in RINGS.size():
		for j in SEG:
			var a: float = TAU * j / SEG
			var r: float = float(RINGS[i][0]) * (1.0 if i < 2 else wobble.randf_range(0.86, 1.16))
			var sand: float = wobble.randf_range(0.92, 1.05)
			st.set_color(Color(0.05, 0.03, 0.03, 0.2) if i < 2 else Color(0.80 * sand, 0.55 * sand, 0.38 * sand, 1.0))
			st.add_vertex(Vector3(cos(a) * r, float(RINGS[i][1]) * (1.0 if i < 2 else wobble.randf_range(0.8, 1.25)), sin(a) * r))
	for i in RINGS.size() - 1:
		for j in SEG:
			var k: int = (j + 1) % SEG
			for v: int in [i * SEG + j, (i + 1) * SEG + j, (i + 1) * SEG + k, i * SEG + j, (i + 1) * SEG + k, i * SEG + k]:
				st.add_index(v)
	st.generate_normals()
	_mesh = st.commit()
	return _mesh
