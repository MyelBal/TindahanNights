shader_type spatial;
render_mode unshaded, shadows_disabled;

// A burst of little cubes as one MultiMesh: each flies out along its own custom data and shrinks away. (Every
// cube used to be a node with its own mesh, material and tween.)
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float t = 0.0;

void vertex() {
	float k = 1.0 - (1.0 - t) * (1.0 - t);
	VERTEX = VERTEX * (1.0 - t * 0.95) + INSTANCE_CUSTOM.xyz * k;
}

void fragment() {
	ALBEDO = tint.rgb * 1.2;
}
