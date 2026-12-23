shader_type canvas_item;
// Filtros del modo foto: pasa la luminosidad por dos tonos (sombra y papel).
uniform vec3 shade = vec3(0.0);
uniform vec3 paper = vec3(1.0);
uniform float amount = 0.0;
uniform float invert = 0.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	l = mix(l, 1.0 - l, invert);
	l = clamp((l - 0.12) * 1.25, 0.0, 1.0);
	COLOR = vec4(mix(c.rgb, mix(shade, paper, l), amount), 1.0);
}
