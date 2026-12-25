shader_type spatial;
// Corrugated sheet for shacks, sheds and lean-tos: ribs, sheets of
// different ages bolted side by side, and rust that gathers low down.
uniform vec3 base : source_color = vec3(0.5, 0.47, 0.43);

varying vec3 world_at;
varying vec3 world_normal;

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
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 n = normalize(world_normal);
	bool flat_on = abs(n.y) > 0.7;
	vec3 across = flat_on ? vec3(1.0, 0.0, 0.0) : normalize(cross(vec3(0.0, 1.0, 0.0), n));
	float u = dot(world_at, across);
	float v = flat_on ? world_at.z : world_at.y;
	float rib = u * 6.2831853 / 0.16;
	// Ribs fade out before they are too fine to draw.
	float fine = 1.0 - smoothstep(0.8, 2.5, fwidth(rib));
	vec3 bent = normalize(n + across * cos(rib) * 0.6 * fine);

	float column = floor(u / 1.9);
	vec2 sheet = vec2(column, floor((v + hash(vec2(column, 7.0)) * 1.3) / 2.6));
	sheet += dot(n.xz, vec2(13.0, 29.0));
	float pick = hash(sheet);
	vec3 colour = base * pow(COLOR.rgb, vec3(2.2));
	colour = mix(colour, vec3(0.16, 0.2, 0.2), step(0.8, pick) * 0.5);
	colour = mix(colour, vec3(0.2, 0.2, 0.19), step(pick, 0.14) * 0.6);
	colour *= 0.75 + 0.5 * hash(sheet + 3.0);
	float low = flat_on ? 0.25 : 1.0 - clamp(world_at.y / 2.6, 0.0, 1.0);
	float rust = noise(vec2(u * 2.6, v * 0.7)) * 0.6 + noise(vec2(u * 9.0, v * 4.0)) * 0.4;
	colour = mix(colour, vec3(0.16, 0.06, 0.025), smoothstep(0.55, 0.85, rust + 0.38 * low) * 0.8);
	float edge = fract(u / 1.9);
	colour *= 1.0 - 0.4 * smoothstep(0.025, 0.0, min(edge, 1.0 - edge));
	colour *= 0.9 + 0.1 * sin(rib) * fine;
	ALBEDO = colour;
	ROUGHNESS = 0.85;
	METALLIC = 0.0;
	NORMAL = normalize(mat3(VIEW_MATRIX) * bent);
}
