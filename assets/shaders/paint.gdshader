shader_type spatial;
// Painted and bare surfaces of things built in code: wood, cloth, concrete,
// steel. The colour comes from the vertices; a grey texture laid on by
// position in the world gives it grain, so that nothing is one flat colour.
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform float metres = 2.0;
uniform float rough = 0.85;

varying vec3 world_at;
varying vec3 world_normal;

void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 weight = abs(normalize(world_normal));
	weight = weight * weight;
	weight /= weight.x + weight.y + weight.z;
	vec3 at = world_at / metres;
	float grey = texture(grain, at.zy).r * weight.x + texture(grain, at.xz).r * weight.y
		+ texture(grain, at.xy).r * weight.z;
	// Vertex colours are written as they look on screen.
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * (0.45 + 1.1 * grey);
	ROUGHNESS = rough;
}
