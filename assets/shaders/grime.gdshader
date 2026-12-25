shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;
// Dirt where things meet and wear on the ground: gutters, the foot of a
// wall, oil under a parked car, a patch in the road. The colour and how
// strong it is come from the vertices. It is strongest at the middle of
// the UV square and gone at its edges, so a strip that fades one way runs
// its UVs from the middle to one edge.

varying vec3 world_at;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 from_middle = UV * 2.0 - 1.0;
	float fall = (1.0 - from_middle.x * from_middle.x) * (1.0 - from_middle.y * from_middle.y);
	vec2 at = world_at.xz + world_at.y * vec2(0.7, 0.3);
	float mottle = noise(at * 1.3) * 0.6 + noise(at * 5.0) * 0.4;
	ALBEDO = pow(COLOR.rgb, vec3(2.2));
	ROUGHNESS = 0.95;
	ALPHA = COLOR.a * clamp(fall, 0.0, 1.0) * smoothstep(0.15, 0.7, mottle + fall * 0.35);
}
