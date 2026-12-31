// Plants give way to people (Undergrowth sets `walkers`: feet and, in w, how far they push) and sway in the wind.
uniform vec4 walkers[4];
// Seconds, set by Undergrowth. Not TIME: Godot draws the shadows of every lamp again for each picture when something
// near it uses TIME.
uniform float wind_time = 0.0;
uniform float wind_strength = 0.02;

// `world` is a point of the plant and `root` the plant's foot; returns where the point is now.
vec3 bend(vec3 world, vec3 root) {
	float time = wind_time;
	float high = max(world.y - root.y, 0.0);
	float phase = dot(root, vec3(1.0, 0.0, 1.3));
	world.xz += vec2(1.0, 0.3) * wind_strength * high * (sin(time * 1.3 + phase) + 0.5 * sin(time * 3.1 + phase * 1.7 + world.y));
	for (int i = 0; i < 4; i++) {
		float reach = walkers[i].w;
		// The whole plant leans the same way: pushing each point on its own would stretch stems and leaves.
		vec2 away = root.xz - walkers[i].xz;
		float near = length(away);
		if (reach <= 0.0 || near > reach || abs(root.y - walkers[i].y) > 1.6) {
			continue;
		}
		float press = 1.0 - near / reach;
		world.xz += away / max(near, 0.2) * press * min(high, 1.2) * 0.9;
		world.y -= press * high * 0.6;
	}
	return world;
}
