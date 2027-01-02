// The light of Virelia worked out by hand, for plants that are too many for the real one (graphics time on a laptop: a
// third of it). Same formula and colours as VireliaLook.light(): wrapped sun and fill, sun through the leaf, ambient.
// Keep the numbers in step with it: colours are linear and already times their energy.

const vec3 TO_SUN = vec3(-0.5639, 0.7157, 0.4121);
const vec3 TO_FILL = vec3(-0.7034, 0.3404, 0.6240);
const vec3 SUN = vec3(1.9000, 1.6114, 0.9634);
const vec3 FILL = vec3(0.1792, 0.3310, 0.2695);
const vec3 AMBIENT = vec3(0.2501, 0.4256, 0.3735);

// n in world space, sun: 1 in the sun .. 0 in the shade, through: share of the light behind that shines through
vec3 leaf_light(vec3 n, float sun, vec3 through, float ao) {
	float a = (dot(n, TO_SUN) + 1.0) * 0.25;
	float b = (dot(n, TO_FILL) + 1.0) * 0.25;
	return SUN * sun * (a + (1.0 - a) * through) + FILL * (b + (1.0 - b) * through) + AMBIENT * ao;
}
