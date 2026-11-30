shader_type canvas_item;
// POTA EXPRESS - la sala vista en primera persona.
// Trazado analítico de una caja (suelo, techo, paredes laterales y pared del fondo)
// desde la cámara del jugador. main.gd actualiza los uniforms cada frame.
// Coordenadas del mundo (metros): x lateral (+ derecha), y altura, z hacia el fondo.

uniform vec2 origen = vec2(-160.0, -160.0);   // posición del ColorRect en pantalla
uniform vec2 tam = vec2(1600.0, 1040.0);      // tamaño del ColorRect
uniform vec2 centro = vec2(640.0, 300.0);     // punto de fuga (centro óptico)
uniform float focal = 700.0;                  // distancia focal en píxeles
uniform float cam_x = 0.0;
uniform float cam_z = 0.0;
uniform float cam_h = 1.6;
uniform float medio_ancho = 7.5;              // paredes en x = ±medio_ancho
uniform float alto = 4.2;                     // altura del techo
uniform float fondo_z = 50.0;                 // pared del fondo
uniform float pista_x = 5.5;                  // la pista LED ocupa |x| < pista_x
uniform float pista_z0 = 1.0;
uniform float pista_z1 = 45.5;
uniform float tiempo = 0.0;                   // segundos (se para en las cinemáticas)
uniform float bpm = 124.0;
uniform float flash = 0.0;                    // destello global (choques)
uniform float verde = 0.0;                    // tinte de mareo (0..1)
uniform float oscuridad = 0.0;                // apagón (0..1): solo queda algo de la pista LED
uniform vec3 niebla = vec3(0.10, 0.04, 0.16);
uniform sampler2D tex_fondo : filter_linear, repeat_disable;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec3 color_led(float h) {
	if (h < 0.3) return vec3(1.0, 0.18, 0.78);   // magenta
	if (h < 0.55) return vec3(0.55, 0.2, 1.0);   // violeta
	if (h < 0.8) return vec3(0.2, 0.42, 1.0);    // azul
	return vec3(0.25, 0.9, 1.0);                 // cian
}

// Focos de color que barren el suelo.
vec3 focos(vec2 p) {
	vec3 c = vec3(0.0);
	for (int i = 0; i < 5; i++) {
		float fi = float(i);
		vec2 q = vec2(sin(tiempo * (0.45 + fi * 0.13) + fi * 2.1) * 4.2,
			cam_z + 5.0 + fi * 6.5 + sin(tiempo * 0.31 + fi) * 2.5);
		float d = length(p - q);
		c += color_led(fract(fi * 0.37 + 0.1)) * smoothstep(2.2, 0.0, d) * 0.55;
	}
	// luz "celestial" sobre el cubo
	float dc = length(p - vec2(0.0, fondo_z - 1.6));
	c += vec3(1.0, 0.95, 0.8) * smoothstep(2.6, 0.2, dc) * 1.2;
	return c;
}

vec3 suelo(vec2 p, float fw) {
	vec3 base = vec3(0.035, 0.03, 0.045);
	// hormigón pulido fuera de la pista
	float n = hash(floor(p * 3.0)) * 0.02;
	vec3 col = base + n;
	bool en_pista = abs(p.x) < pista_x && p.y > pista_z0 && p.y < pista_z1;
	if (en_pista) {
		vec2 celda = floor(p);
		vec2 f = fract(p);
		float h = hash(celda);
		float b = tiempo * bpm / 60.0;
		float compas = floor(b / 4.0);
		float pat = mod(compas, 3.0);
		float luz;
		if (pat < 1.0) {
			// parpadeo aleatorio a ritmo
			luz = step(0.55, hash(celda + floor(b)));
		} else if (pat < 2.0) {
			// ondas que vienen hacia ti
			luz = smoothstep(0.6, 1.0, sin(celda.y * 0.9 + b * 3.14159));
		} else {
			// tablero alterno
			luz = mod(celda.x + celda.y + floor(b), 2.0);
		}
		float pulso = exp(-fract(b) * 4.0);
		vec3 lc = color_led(fract(h + compas * 0.21));
		// baldosa con bordes redondeados y junta oscura
		vec2 e = abs(f - 0.5);
		float caja = smoothstep(0.47, 0.42, max(e.x, e.y));
		float brillo_centro = 1.0 - dot(e, e) * 1.6;
		vec3 apagada = vec3(0.05, 0.04, 0.08) + lc * 0.05;
		vec3 encendida = lc * (0.55 + 0.6 * pulso) * brillo_centro;
		vec3 tile = mix(apagada, encendida, luz);
		vec3 junta = vec3(0.015, 0.012, 0.02);
		vec3 detalle = mix(junta, tile, caja);
		// a lo lejos las baldosas son subpíxel: se promedia para evitar el muaré
		vec3 media = mix(apagada, lc * (0.45 + 0.4 * pulso), luz) * 0.75;
		col = mix(detalle, media, smoothstep(0.25, 0.9, fw));
	}
	float marco = 0.0;
	if (abs(abs(p.x) - pista_x) < 0.06 && p.y > pista_z0 && p.y < pista_z1) marco = 1.0;
	col = mix(col, vec3(0.6, 0.3, 0.9), marco * 0.7);
	col += focos(p) * (en_pista ? 0.6 : 1.0);
	// tira de neón a ras de pared
	float dpared = medio_ancho - abs(p.x);
	col += vec3(0.6, 0.15, 0.9) * exp(-dpared * 3.0) * 0.6;
	return col;
}

vec3 pared_lateral(float z, float y, float lado) {
	vec3 col = vec3(0.045, 0.035, 0.06);
	// paneles
	float panel = fract(z / 3.0);
	col *= 0.85 + 0.15 * smoothstep(0.0, 0.04, panel) * smoothstep(1.0, 0.96, panel);
	if (lado < 0.0) {
		// izquierda: barra con botellero iluminado
		if (y < 1.1) {
			vec3 madera = vec3(0.16, 0.07, 0.05) * (0.7 + 0.3 * hash(vec2(floor(z * 4.0), 0.0)));
			col = madera;
			col += vec3(1.0, 0.25, 0.8) * exp(-abs(y - 1.08) * 30.0) * 1.2;   // LED del borde
		} else if (y > 1.6 && y < 2.9) {
			float fila = floor((y - 1.6) / 0.42);
			float bx = floor(z * 7.0);
			float hb = hash(vec2(bx, fila));
			float fy = fract((y - 1.6) / 0.42);
			float botella = step(0.25, hb) * step(fy, 0.3 + hb * 0.55) * step(0.15, fract(z * 7.0)) * step(fract(z * 7.0), 0.8);
			vec3 cb = mix(vec3(0.2, 0.5, 0.2), vec3(0.9, 0.6, 0.2), hash(vec2(bx, fila + 7.0)));
			col = mix(vec3(0.07, 0.05, 0.09), cb * 0.9, botella);
			col += vec3(0.9, 0.3, 1.0) * exp(-fy * 8.0) * 0.25;   // luz de la balda
		}
	} else {
		// derecha: reservados con sofás rojos y neón vertical
		if (y < 0.9) {
			float sofa = fract(z / 4.0);
			vec3 rojo = vec3(0.32, 0.03, 0.08) * (0.6 + 0.4 * sin(sofa * 3.14159));
			col = mix(col, rojo, step(0.08, sofa) * step(sofa, 0.92));
		}
	}
	// neones verticales
	float dz = abs(fract(z / 6.0 + 0.5) - 0.5) * 6.0;
	vec3 neon = lado < 0.0 ? vec3(1.0, 0.2, 0.75) : vec3(0.35, 0.45, 1.0);
	col += neon * (smoothstep(0.08, 0.0, dz) * 1.5 + exp(-dz * 2.0) * 0.35) * step(1.2, y) * step(y, 3.8);
	// línea de neón superior
	col += neon * exp(-abs(y - 3.9) * 25.0) * 0.8;
	return col;
}

vec3 techo(float x, float z) {
	vec3 col = vec3(0.02, 0.015, 0.03);
	// trusses metálicos
	float t = min(abs(x - 2.4), abs(x + 2.4));
	col += vec3(0.12, 0.11, 0.14) * smoothstep(0.12, 0.0, t);
	float trav = abs(fract(z * 1.5) - 0.5);
	col += vec3(0.06) * smoothstep(0.06, 0.0, trav) * smoothstep(0.35, 0.0, t);
	// focos colgados
	float fz = abs(fract(z / 3.0) - 0.5) * 3.0;
	float foco = smoothstep(0.18, 0.0, length(vec2(t, fz)));
	col += color_led(hash(vec2(floor(z / 3.0), sign(x)))) * foco * 2.0;
	return col;
}

void fragment() {
	vec2 p = origen + UV * tam;
	vec3 d = vec3((p.x - centro.x) / focal, (centro.y - p.y) / focal, 1.0);
	float t = 1e6;
	int que = 0;   // 1 suelo, 2 techo, 3 pared lateral, 4 fondo
	if (d.y < -0.0001) { float tf = -cam_h / d.y; if (tf < t) { t = tf; que = 1; } }
	if (d.y > 0.0001) { float tc = (alto - cam_h) / d.y; if (tc < t) { t = tc; que = 2; } }
	if (abs(d.x) > 0.0001) {
		float tw = (sign(d.x) * medio_ancho - cam_x) / d.x;
		if (tw > 0.0 && tw < t) { t = tw; que = 3; }
	}
	float te = fondo_z - cam_z;
	if (te < t) { t = te; que = 4; }
	vec3 h = vec3(cam_x, cam_h, cam_z) + d * t;
	// derivadas fuera de cualquier if (control de flujo uniforme)
	float fw = max(fwidth(h.x), fwidth(h.z));
	vec3 col;
	if (que == 1) {
		col = suelo(h.xz, fw);
	} else if (que == 2) {
		col = techo(h.x, h.z);
	} else if (que == 3) {
		col = pared_lateral(h.z, h.y, sign(h.x));
	} else {
		vec2 uv = vec2((h.x + medio_ancho) / (2.0 * medio_ancho), 1.0 - h.y / alto);
		col = texture(tex_fondo, uv).rgb;
	}
	// apagón: la sala se queda a oscuras, la pista LED aguanta un poco
	col *= 1.0 - oscuridad * (que == 1 ? 0.7 : 0.92);
	// humo / niebla de la sala
	float dist = t * length(d);
	float k = 1.0 - exp(-dist * 0.03);
	col = mix(col, niebla * (1.0 - oscuridad * 0.8), k * 0.75);
	// un poco de bruma brillante cerca del techo
	col += niebla * 0.35 * smoothstep(0.0, 0.6, d.y);
	col += vec3(flash);
	// mareo: tinte verdoso y viñeta
	vec2 sc = (p - vec2(640.0, 360.0)) / vec2(640.0, 360.0);
	float vin = clamp(dot(sc, sc), 0.0, 1.5);
	col *= 1.0 - vin * (0.35 + 0.3 * verde);
	col = mix(col, col * vec3(0.75, 1.15, 0.55), verde * 0.6);
	COLOR = vec4(col, 1.0);
}
