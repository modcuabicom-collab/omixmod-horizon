shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, blend_mix;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_local_pos;
varying vec3 v_cam_local;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3d(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);
	float nxy0 = mix(nx00, nx10, f.y);
	float nxy1 = mix(nx01, nx11, f.y);
	return mix(nxy0, nxy1, f.z);
}

float fbm(vec3 p) {
	float v = 0.0;
	v += 0.55 * noise3d(p);
	v += 0.30 * noise3d(p * 2.07 + 7.1);
	v += 0.15 * noise3d(p * 4.13 + 13.7);
	return v;
}

vec2 intersect_box(vec3 ro, vec3 rd) {
	vec3 inv_rd = 1.0 / rd;
	vec3 t0 = (-vec3(1.0) - ro) * inv_rd;
	vec3 t1 = (vec3(1.0) - ro) * inv_rd;
	vec3 tmin = min(t0, t1);
	vec3 tmax = max(t0, t1);
	float t_near = max(max(tmin.x, tmin.y), tmin.z);
	float t_far = min(min(tmax.x, tmax.y), tmax.z);
	return vec2(t_near, t_far);
}

void vertex() {
	v_local_pos = VERTEX;
	v_cam_local = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	if (intensity <= 0.005) {
		discard;
	}
	vec3 ro = v_cam_local;
	vec3 rd = normalize(v_local_pos - v_cam_local);
	vec2 hit = intersect_box(ro, rd);
	float t_near = max(hit.x, 0.0);
	float t_far = hit.y;
	if (t_far <= t_near) {
		discard;
	}

	const int STEPS = 20;
	float dt = (t_far - t_near) / float(STEPS);
	float t = t_near + dt * 0.5;
	float accum_alpha = 0.0;
	vec3 accum_col = vec3(0.0);

	for (int i = 0; i < STEPS; i++) {
		vec3 p = ro + rd * t;
		float cz = p.z + 0.18;
		if (cz > 0.0 && cz < 1.05) {
			float cone_r = cz * 0.86;
			float r = length(p.xy);
			float thickness = 0.10 + cz * 0.11;
			float shell = exp(-pow((r - cone_r) / thickness, 2.0));
			float core_fill = exp(-pow(r / (cone_r + 0.08), 2.0)) * 0.22;
			float axial = smoothstep(0.0, 0.16, cz) * (1.0 - smoothstep(0.50, 0.98, cz));
			float turb = fbm(p * 4.2 + vec3(0.0, 0.0, -TIME * 9.5));
			float dens = (shell + core_fill) * axial * smoothstep(0.24, 0.78, turb) * intensity;
			if (dens > 0.004) {
				float step_a = 1.0 - exp(-dens * dt * 5.2);
				vec3 sample_col = mix(vec3(0.78, 0.88, 0.97), vec3(1.0, 1.0, 1.0), shell);
				accum_col += (1.0 - accum_alpha) * sample_col * step_a;
				accum_alpha += (1.0 - accum_alpha) * step_a;
				if (accum_alpha > 0.96) {
					break;
				}
			}
		}
		t += dt;
	}

	if (accum_alpha <= 0.005) {
		discard;
	}
	ALBEDO = accum_col / max(accum_alpha, 0.001);
	ALPHA = clamp(accum_alpha * 0.92, 0.0, 0.92);
}
