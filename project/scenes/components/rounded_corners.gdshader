shader_type canvas_item;

// Rounded corners for the card images. Radius is a part of the width.
uniform float radius = 0.055;
uniform float ratio = 1.397;

// Cards on the table: a light white edge. 0 means no edge.
uniform float border = 0.0;

void fragment() {
	vec2 point = vec2(UV.x, UV.y * ratio);
	vec2 nearest = clamp(point, vec2(radius), vec2(1.0 - radius, ratio - radius));
	float edge = fwidth(point.x);
	COLOR.a *= 1.0 - smoothstep(radius - edge, radius, distance(point, nearest));
	if (border > 0.0) {
		// Signed distance to the rounded edge, negative inside.
		vec2 half_size = vec2(0.5, ratio * 0.5);
		vec2 q = abs(point - half_size) - (half_size - vec2(radius));
		float signed_edge = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
		COLOR.rgb = mix(COLOR.rgb, vec3(1.0), smoothstep(-border - edge, -border, signed_edge));
	}
}
