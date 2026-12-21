shader_type canvas_item;
render_mode unshaded;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.x, -p.y) + 6.2831853 + 0.392699;
	int sector = int(floor(mod(a, 6.2831853) / 0.785398));
	int cell = 0;
	if (sector == 1) { cell = 1; }
	if (sector == 2) { cell = 3; }
	if (sector == 3) { cell = 4; }
	if (sector == 4) { cell = 5; }
	if (sector == 5) { cell = 7; }
	if (sector == 6) { cell = 6; }
	if (sector == 7) { cell = 2; }
	vec2 base = vec2(float(cell % 4), floor(float(cell) / 4.0));
	vec2 uv = (base + UV * 0.92 + 0.04) / vec2(4.0, 2.0);
	vec3 terrain = texture(TEXTURE, uv).rgb;
	float z = sqrt(max(0.0, 1.0 - r * r));
	float light = 0.43 + max(0.0, dot(normalize(vec3(p, z)), normalize(vec3(-0.5, -0.7, 0.85)))) * 0.55;
	vec3 atmosphere = vec3(0.16, 0.48, 0.58) * pow(r, 8.0) * 0.45;
	COLOR = vec4(terrain * light + atmosphere, 1.0 - smoothstep(0.985, 1.0, r));
}
