// Gold gradient + moving shine for the title text. Bright pixels (the glyph fill) get the gradient,
// dark pixels (outline, shadow) are left untouched.
shader_type canvas_item;

uniform float height = 100.0;
uniform float width = 900.0;
uniform vec4 top_col : source_color = vec4(1.0, 0.93, 0.6, 1.0);
uniform vec4 bot_col : source_color = vec4(0.82, 0.38, 0.08, 1.0);
uniform float shine_speed = 0.22;

varying vec2 lpos;

void vertex() {
	lpos = VERTEX;
}

void fragment() {
	vec4 c = COLOR;
	float lum = dot(c.rgb, vec3(0.333));
	float t = clamp(lpos.y / height, 0.0, 1.0);
	vec3 g = mix(top_col.rgb, bot_col.rgb, t);
	float x = lpos.x / width + lpos.y / height * 0.25;
	float pos = fract(TIME * shine_speed) * 1.8 - 0.4;
	float band = 1.0 - smoothstep(0.0, 0.05, abs(x - pos));
	g += vec3(1.0, 0.95, 0.8) * band * 0.65;
	COLOR.rgb = mix(c.rgb, g, smoothstep(0.45, 0.7, lum));
}
