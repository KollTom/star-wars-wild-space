shader_type spatial;
render_mode cull_disabled, unshaded;
// What the crowns of Virelia throw as shadow: solid ragged pieces without a texture, seen by the sun only. The shadow
// starts a little deeper than the crown, or the leaves would lie in their own shade.

void vertex() {
	VERTEX += transpose(mat3(MODEL_MATRIX)) * vec3(0.52, -0.66, -0.38) * 3.0 * step(3.0, VERTEX.y);
}
