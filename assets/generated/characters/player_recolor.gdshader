shader_type canvas_item;
// Palette-swap for the player sprite. The baked sheet paints hair in pure reds,
// the shirt (scarf) in greens and the pants (overalls) in blues. We replace each
// "key" colour with a shaded version of the colour the player chose in the creator.

uniform vec3 hair_col  : source_color = vec3(0.42, 0.26, 0.19);
uniform vec3 shirt_col : source_color = vec3(0.80, 0.20, 0.25);
uniform vec3 pants_col : source_color = vec3(0.20, 0.25, 0.42);

bool near(vec3 a, vec3 b) { return distance(a, b) < 0.08; }

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.a < 0.5) { COLOR = c; }
	else {
		vec3 o = c.rgb;
		vec3 white = vec3(1.0);
		// hair: dark (0.55,0,0), mid (0.78,0,0), light (1,0,0)
		if (near(o, vec3(0.549, 0.0, 0.0)))      o = hair_col * 0.6;
		else if (near(o, vec3(0.784, 0.0, 0.0))) o = hair_col * 0.85;
		else if (near(o, vec3(1.0, 0.0, 0.0)))   o = mix(hair_col, white, 0.22);
		// shirt: dark (0,0.47,0), mid (0,0.78,0), light (0,1,0)
		else if (near(o, vec3(0.0, 0.471, 0.0))) o = shirt_col * 0.7;
		else if (near(o, vec3(0.0, 0.784, 0.0))) o = shirt_col;
		else if (near(o, vec3(0.0, 1.0, 0.0)))   o = mix(shirt_col, white, 0.25);
		// pants: dark (0,0,0.47), light (0,0,0.78)
		else if (near(o, vec3(0.0, 0.0, 0.471))) o = pants_col * 0.7;
		else if (near(o, vec3(0.0, 0.0, 0.784))) o = pants_col;
		COLOR = vec4(o, c.a);
	}
}
