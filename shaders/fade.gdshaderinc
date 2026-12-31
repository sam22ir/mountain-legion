// Opens a soft hole in anything that stands between the camera and the hero, or the place he looks at from far off.
global uniform vec3 hero_at;
// How wide that hole is: 1 round a man, more where he looks through his binoculars.
global uniform float hole;

bool hides_hero(vec3 world, vec3 cam, vec2 frag) {
	vec3 to_hero = hero_at + vec3(0.0, 0.9, 0.0) - cam;
	float far = length(to_hero);
	vec3 dir = to_hero / far;
	vec3 p = world - cam;
	float along = dot(p, dir);
	if (along > far - 0.9 || world.y < hero_at.y + 1.15) {
		return false;
	}
	float off = length(p - dir * along);
	float keep = smoothstep(1.3, 3.0, off / hole);
	float dither = fract(52.9829189 * fract(dot(floor(frag), vec2(0.06711056, 0.00583715))));
	return dither > keep * 0.92 + 0.08;
}
