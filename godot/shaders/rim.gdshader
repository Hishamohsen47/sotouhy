shader_type canvas_item;
// Rim light, a port of lit() in game/index.html: the edge of a sprite that faces the district's key light
// (the sun or moon, D.orb) gets the district's rim colour (D.rim). A pixel is on the rim when it is solid and
// its neighbour one step towards the light (and one up) is empty. Untextured draws are left alone.
uniform vec4 rim_col : source_color = vec4(1.0, 0.77, 0.55, 1.0);
uniform float dir = 1.0;   // 1: the light is to the right, -1: to the left
uniform float str = 1.0;   // 0 turns it off (Light graphics)

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	if (str > 0.0 && c.a > 0.5) {
		float n = texture(TEXTURE, UV + vec2(dir, -1.0) * TEXTURE_PIXEL_SIZE).a;
		if (n < 0.5) {
			c.rgb = mix(c.rgb, rim_col.rgb, 0.95 * str * rim_col.a);
		}
	}
	COLOR = c;
}
