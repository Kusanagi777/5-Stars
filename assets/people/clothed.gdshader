shader_type spatial;
// Dresses a Universal Base Character. The mask says which part of the skin
// texture is shirt (red), trousers (green), shoes (blue) or forearm (alpha).

uniform sampler2D skin : source_color, filter_linear_mipmap;
uniform sampler2D clothes : filter_linear;
uniform vec3 shirt : source_color = vec3(0.75);
uniform vec3 trousers : source_color = vec3(0.15, 0.18, 0.3);
uniform vec3 shoes : source_color = vec3(0.07);
uniform float long_sleeves = 1.0;

void fragment() {
	vec3 base = texture(skin, UV).rgb;
	vec4 mask = texture(clothes, UV);
	// A little of the skin's shading shows through as folds in the cloth.
	float folds = mix(0.8, 1.05, dot(base, vec3(0.33)));
	vec3 colour = base;
	colour = mix(colour, shirt * folds, smoothstep(0.42, 0.52, max(mask.r, mask.a * long_sleeves)));
	colour = mix(colour, trousers * folds, smoothstep(0.42, 0.52, mask.g));
	colour = mix(colour, shoes * folds, smoothstep(0.42, 0.52, mask.b));
	ALBEDO = colour;
	ROUGHNESS = 0.85;
}
