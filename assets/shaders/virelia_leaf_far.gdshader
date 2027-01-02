shader_type spatial;
render_mode cull_disabled, unshaded;
// Far crowns: no lamp or sun shadow reaches them, so their light is worked out by hand, which is much cheaper.
#define FAR
#include "virelia_light.gdshaderinc"
#include "virelia_leaf.gdshaderinc"
