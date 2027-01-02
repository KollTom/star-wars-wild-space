shader_type spatial;
render_mode cull_disabled, unshaded, skip_vertex_transform;
// Plants and stones without cut-out cards: the graphics chip can skip what stands behind them.
#define SOLID
#include "virelia_field.gdshaderinc"
