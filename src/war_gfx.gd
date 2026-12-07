class_name CxGfx
extends RefCounted
## Detail-texture array and the lit material that consumes it, ported from
## ~/AIProjects/WarDefender/src/10-gfx.js:16-125 (makeDetailTextures) and
## :160-215 (litMaterial's colour/roughness/emission injection).
## Layers, in the reference's order: DIRT ROCK MASON WOOD COBBLE METAL SLATE
## CLOTH PLAIN BONE THATCH.

## Emissive strength multiplier; the benchmark tool drives it (`--emis`).
## Measured calibration (docs/report.md E36): our soup writes `emis` as an
## absolute-ish light value while the reference's litMaterial uses it as a small
## multiplier, so the same number lands ~4x too hot.  Sweep on ember f1:
## 1.0 -> 16.397 dB (1.74% clipped), 0.35 -> 16.664 (0.63%), 0.25 -> 16.692,
## 0.15 -> 16.715 (0%).  Adopted 0.25 (best compromise; 0.15 dims legitimate
## emissives such as the beacon bowl and fen shrooms).
static var emis_scale := 0.25
## E86: F0 scale on the surface shader.  The reference's snow shows blown-white
## specular highlights (top-5% pixels are 0.99/0.99/0.96) that mine lacks at the
## three.js default 0.2 -- the highlight has to exist before bloom can catch it.
static var spec_scale := 0.2
## E87: multiplier on the snow/ash cover tint (probe `--ccol`).
static var cover_col_mul := 1.0
static var cover_y_mul := 1.0
static var cover_z_mul := 1.0

const N := 64
const LAYERS := 11

static func _h2(x: int, y: int, s: int) -> float:
	## Must be CxUtil.h2 -- the detail texels have to land on the same values
	## as the reference's, otherwise the speckle is uncorrelated noise.
	return CxUtil.h2(x, y, s)

static func _pn(x: float, y: float, per_x: int, per_y: int, s: int) -> float:
	var xi := int(floor(x))
	var yi := int(floor(y))
	var xf := x - float(xi)
	var yf := y - float(yi)
	var u := xf * xf * (3.0 - 2.0 * xf)
	var v := yf * yf * (3.0 - 2.0 * yf)
	var a := _h2(posmod(xi, per_x), posmod(yi, per_y), s)
	var b := _h2(posmod(xi + 1, per_x), posmod(yi, per_y), s)
	var c := _h2(posmod(xi, per_x), posmod(yi + 1, per_y), s)
	var d := _h2(posmod(xi + 1, per_x), posmod(yi + 1, per_y), s)
	return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v

static func _pfbm(x: float, y: float, per: int, s: int, oct: int) -> float:
	var sum := 0.0
	var amp := 0.5
	var px := x
	var py := y
	for o in oct:
		sum += _pn(px, py, per, per, s + o) * amp
		px *= 2.0
		py *= 2.0
		amp *= 0.5
	return sum

## Builds the 11 RGBA layers: rgb = albedo multiplier, a = height (for bump).
static func detail_images() -> Array:
	var imgs: Array = []
	var data: Array = []
	data.resize(LAYERS)
	for l in LAYERS:
		var d := PackedByteArray()
		d.resize(N * N * 4)
		data[l] = d
	var put := func(layer: int, x: int, y: int, r: float, g: float, b: float, h: float) -> void:
		var d: PackedByteArray = data[layer]
		var i := (y * N + x) * 4
		d[i] = int(clampf(r * 127.5, 0.0, 255.0))
		d[i + 1] = int(clampf(g * 127.5, 0.0, 255.0))
		d[i + 2] = int(clampf(b * 127.5, 0.0, 255.0))
		d[i + 3] = int(clampf(h * 255.0, 0.0, 255.0))
		data[layer] = d   # PackedByteArray assignment copies; write it back
	var cg := 8
	var cs := float(N) / float(cg)
	var sites: Array = []
	for j in cg:
		for i in cg:
			sites.append([(float(i) + 0.2 + 0.6 * _h2(i, j, 11)) * cs, (float(j) + 0.2 + 0.6 * _h2(i, j, 12)) * cs, _h2(i, j, 13), _h2(i, j, 14)])
	for y in N:
		for x in N:
			# L_DIRT
			var n := _pfbm(float(x) / 8.0, float(y) / 8.0, 8, 1, 3)
			var sp := _h2(x, y, 3)
			var n2 := _pfbm(float(x) / 16.0, float(y) / 16.0, 4, 5, 2)
			var m := 0.78 + 0.34 * n + (n2 - 0.5) * 0.2
			var hh := 0.35 + 0.35 * n
			if sp > 0.985:
				m += 0.14
				hh += 0.4
			elif sp < 0.03:
				m -= 0.1
				hh -= 0.12
			put.call(0, x, y, m * 1.02, m, m * 0.97, hh)
			# L_ROCK
			var nr := _pfbm(float(x) / 8.0, float(y) / 8.0, 8, 21, 3)
			var n2r := _pfbm(float(x) / 16.0, float(y) / 16.0, 4, 23, 2)
			var n3r := _pfbm(float(x) / 16.0 + 9.0, float(y) / 16.0 + 3.0, 4, 27, 2)
			var crack := 1.0 if (absf(n2r - 0.5) < 0.022 or absf(n3r - 0.52) < 0.016) else 0.0
			var strata := sin((float(y) + n2r * 26.0) * TAU / 16.0) * 0.05
			var mr := 0.74 + 0.42 * nr + strata - crack * 0.34 + (_h2(x, y, 29) - 0.5) * 0.08
			put.call(1, x, y, mr, mr, mr * 1.03, 0.3 + 0.6 * nr - crack * 0.4)
			# L_MASON
			var row := int(float(y) / 8.0)
			var ox := 8 if (row & 1) else 0
			var bx := int(float(x + ox) / 16.0)
			var lx := (x + ox) % 16
			var ly := y % 8
			var id := _h2(bx % 4, row, 31)
			var id2 := _h2(bx % 4, row, 32)
			var mortar := (ly == 0 or lx == 0)
			var nm := _pn(float(x) / 2.0, float(y) / 2.0, 32, 32, 33) - 0.5
			var mm := 0.8 + 0.32 * id + nm * 0.2
			var hm := 0.66 + 0.2 * id2 + nm * 0.15
			if id2 > 0.86:
				mm -= 0.12
				hm -= 0.22
			if ly == 1 or lx == 1:
				mm += 0.09
			if ly == 7 or lx == 15:
				mm -= 0.1
			var cr := mm * (1.0 + (id - 0.5) * 0.06)
			var cg2 := mm
			var cb := mm * (1.0 - (id - 0.5) * 0.08)
			if mortar:
				cr = 0.46 + nm * 0.1
				cg2 = cr
				cb = cr
				hm = 0.12
			put.call(2, x, y, cr, cg2, cb, hm)
			# L_WOOD
			var pl := int(float(x) / 8.0)
			var lxw := x % 8
			var idw := _h2(pl, 0, 41)
			var grain := _pn(float(x) * 1.25, float(y) / 7.0, 80, 9, 42 + pl)
			var g2 := _pn(float(x) * 2.5, float(y) / 3.0, 160, 21, 44)
			var mw := 0.8 + 0.28 * idw + (grain - 0.5) * 0.34 + (g2 - 0.5) * 0.12
			var hw := 0.55 + grain * 0.25
			var joint := int(floor(8.0 + idw * 48.0))
			if lxw == 0 or y == joint:
				mw = 0.42
				hw = 0.1
			elif lxw == 1:
				mw += 0.06
			elif lxw == 7:
				mw -= 0.08
			if (y == (joint + 3) % N or y == (joint + N - 3) % N) and (lxw == 2 or lxw == 6):
				mw = 0.38
				hw = 0.8
			var knot := sqrt(pow(float(lxw) - 4.0, 2.0) + pow(float(y) - float((joint + 29) % N), 2.0))
			if knot < 5.0 and idw > 0.5:
				mw -= 0.2 * (1.0 - knot / 5.0)
			put.call(3, x, y, mw * 1.03, mw, mw * 0.95, hw)
			# L_COBBLE (voronoi cells)
			var d1 := 1e9
			var d2 := 1e9
			var s1: Array = []
			for s in sites:
				var dx := absf(float(x) + 0.5 - float(s[0]))
				var dy := absf(float(y) + 0.5 - float(s[1]))
				if dx > N / 2.0:
					dx = N - dx
				if dy > N / 2.0:
					dy = N - dy
				var dd := sqrt(dx * dx * 0.85 + dy * dy * 1.15)
				if dd < d1:
					d2 = d1
					d1 = dd
					s1 = s
				elif dd < d2:
					d2 = dd
			var edge := d2 - d1
			var nc := _pn(float(x) / 2.0, float(y) / 2.0, 32, 32, 51) - 0.5
			var rcc := 0.0
			var gcc := 0.0
			var bcc := 0.0
			var hcc := 0.0
			if edge < 1.15:
				var mc := 0.36 + nc * 0.1
				hcc = 0.04
				rcc = mc * 1.04
				gcc = mc
				bcc = mc * 0.95
			else:
				var dome := CxUtil.smooth(1.15, 4.2, edge)
				var mc2 := 0.7 + 0.42 * float(s1[2]) + nc * 0.16 + dome * 0.1
				hcc = 0.25 + 0.7 * dome + nc * 0.1
				var warm := (float(s1[3]) - 0.5) * 0.12
				rcc = mc2 * (1.0 + warm)
				gcc = mc2
				bcc = mc2 * (1.0 - warm)
				if float(s1[2]) > 0.9:
					rcc *= 0.8
					gcc *= 0.8
					bcc *= 0.82
					hcc *= 0.7
			put.call(4, x, y, rcc, gcc, bcc, hcc)
			# L_METAL
			var st := _pn(float(x) / 3.0, float(y) * 1.5, 21, 96, 61) - 0.5
			var rust := _pfbm(float(x) / 16.0, float(y) / 16.0, 4, 63, 2)
			var pit := _h2(x, y, 65)
			var mm2 := 0.92 + st * 0.22
			var rmet := mm2
			var gmet := mm2
			var bmet := mm2 * 1.03
			var hmet := 0.5 + st * 0.12
			if rust > 0.58:
				var kk := CxUtil.smooth(0.58, 0.72, rust)
				rmet = lerpf(rmet, mm2 * 1.05, kk)
				gmet = lerpf(gmet, mm2 * 0.74, kk)
				bmet = lerpf(bmet, mm2 * 0.55, kk)
				hmet -= 0.08 * kk
			if pit < 0.03:
				rmet *= 0.7
				gmet *= 0.7
				bmet *= 0.7
				hmet -= 0.2
			if (x % 16 == 2 or x % 16 == 13) and (y % 16 == 2 or y % 16 == 13):
				rmet *= 1.25
				gmet *= 1.25
				bmet *= 1.25
				hmet = 1.0
			put.call(5, x, y, rmet, gmet, bmet, hmet)
			# L_SLATE
			var rows := int(float(y) / 8.0)
			var oxs := 4 if (rows & 1) else 0
			var bxs := int(float(x + oxs) / 8.0)
			var lxs := (x + oxs) % 8
			var lys := y % 8
			var ids := _h2(bxs % 8, rows, 71)
			var ns := _pn(float(x) / 2.0, float(y) / 2.0, 32, 32, 73) - 0.5
			var ms := 0.78 + 0.34 * ids + ns * 0.14
			var hs := 0.3 + 0.55 * (float(lys) / 7.0)
			if lys == 7:
				ms += 0.1
			if lys == 0:
				ms -= 0.3
				hs = 0.1
			if lxs == 0:
				ms -= 0.2
				hs -= 0.2
			put.call(6, x, y, ms * 0.98, ms, ms * 1.05, hs)
			# L_CLOTH
			var wcl := 1.05 if ((x + y) & 1) else 0.95
			var ncl := _pfbm(float(x) / 16.0, float(y) / 16.0, 4, 81, 2)
			var stcl := _pfbm(float(x) / 8.0 + 3.0, float(y) / 8.0, 8, 83, 1)
			var mcl := wcl * (0.84 + 0.3 * ncl)
			if stcl > 0.66:
				mcl *= 0.78
			put.call(7, x, y, mcl, mcl, mcl, 0.5 + (wcl - 1.0) * 0.8)
			# L_PLAIN
			var np := _pn(float(x) / 2.0, float(y) / 2.0, 32, 32, 91) - 0.5
			put.call(8, x, y, 1.0 + np * 0.07, 1.0 + np * 0.07, 1.0 + np * 0.07, 0.5 + np * 0.1)
			# L_BONE
			var stb := _pn(float(x) / 2.0, float(y) / 6.0, 32, 11, 95) - 0.5
			var pitb := _h2(x, y, 97)
			var mb := 0.96 + stb * 0.2
			if pitb < 0.04:
				mb -= 0.22
			put.call(9, x, y, mb * 1.02, mb, mb * 0.94, 0.5 + stb * 0.25)
			# L_THATCH
			var stt := _pn(float(x) * 1.6, float(y) / 5.0, 103, 13, 101)
			var rowt := y % 16
			var mt := 0.76 + 0.42 * stt
			if rowt == 0:
				mt -= 0.3
			if rowt == 1:
				mt += 0.08
			put.call(10, x, y, mt * 1.04, mt, mt * 0.88, 0.3 + stt * 0.5 + (float(rowt) / 16.0) * 0.2)
	for l in LAYERS:
		var img := Image.create_from_data(N, N, false, Image.FORMAT_RGBA8, data[l])
		imgs.append(img)
	return imgs

static var _detail_tex: Texture2DArray = null

static func detail_array() -> Texture2DArray:
	if _detail_tex != null:
		return _detail_tex
	var tex := Texture2DArray.new()
	var err := tex.create_from_images(detail_images())
	if err != OK:
		push_error("Texture2DArray.create_from_images failed: %d" % err)
	_detail_tex = tex
	return tex

const SHADER_CODE := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform sampler2DArray detail : filter_nearest_mipmap, repeat_enable;
uniform vec3 sky_col : source_color = vec3(0.012, 0.022, 0.045);
uniform float bump_amount = 0.055;
uniform float wind = 1.0;
uniform float spec_scale = 0.2;
uniform float emis_scale = 0.25;
uniform vec4 u_cover = vec4(0.0);
uniform float dbg_cover = 0.0;
uniform float dbg_layer = 0.0;
uniform float dbg_pos = 0.0;   // E154: world position probe -> RGB = (pos*0.05+0.5)   // E152: one-shot probe -> R=layer/11 G=n.y B=cv   // E150: one-shot probe -> R=cv G=n.y B=v_surf.w A=t.a
uniform float layer_debug = 0.0;
// E99: per-layer gain on the baked detail texture (measured in E98/E99).
uniform float detail_gain[11];
uniform vec3 u_cover_col = vec3(1.0);
uniform vec4 u_cover_p = vec4(0.7, 0.6, 0.0, 0.0);
uniform float u_flat_albedo = 0.0;   // benchmark probe: 1.0 forces ALBEDO = 0.18
uniform vec4 wat = vec4(0.0, 1.0, 1.0, 0.0);       // kind, speed, x, heat
uniform vec3 watA = vec3(0.012, 0.02, 0.03);
uniform vec3 watB = vec3(0.3, 0.4, 0.5);
uniform bool is_water = false;
uniform float lava_glow = 1.0;
// E105: self-glow of non-lava water.  In the reference the pond near the gate
// reads about 2x brighter than our shaded water; the albedo alone cannot get
// there because the water term is multiplied down to ~0.001.
uniform float water_glow = 1.0;
uniform float cover_keep = 0.0;   // carry the baked base colour through the snow cover (E55)
uniform float cover_tex = 0.2;    // amplitude of the cover's own noise (E56)

varying vec4 v_surf;
varying vec4 v_warm;
varying vec3 v_wpos;
varying vec3 v_wnrm;
varying float v_layer;

void vertex() {
	v_surf = CUSTOM0;                  // (layer, rough, sway, emis)
	v_warm = CUSTOM1;                  // warm self-illum rgb*intensity (E60)
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_layer = floor(CUSTOM0.x + 0.5);
	float sway = v_surf.z;
	if (sway > 0.0) {
		float ph = TIME * 1.6 + VERTEX.x * 0.9 + VERTEX.z * 0.7;
		float g = sin(ph) * 0.6 + sin(ph * 2.3 + 1.7) * 0.4;
		VERTEX.x += g * 0.07 * sway * wind;
		VERTEX.z += cos(ph * 0.8) * 0.05 * sway * wind;
		VERTEX.y += sin(ph * 1.9) * 0.02 * sway * wind;
	}
}

float cwH(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
float cwN(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(cwH(i), cwH(i + vec2(1.0, 0.0)), f.x),
	           mix(cwH(i + vec2(0.0, 1.0)), cwH(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec4 t = texture(detail, vec3(UV, v_layer));
	int dli = int(clamp(floor(v_surf.x + 0.5), 0.0, 10.0));
	vec3 base = COLOR.rgb * t.rgb * detail_gain[dli] * 2.0;
	float rough = clamp(v_surf.y * (1.15 - 0.3 * t.a), 0.045, 1.0);
	vec3 emit = base * v_surf.w * emis_scale;
	float DBGCV = 0.0;
	if (u_cover.x > 0.001) {
		float cn1 = cwN(v_wpos.xz * 0.8 + 17.0);
		float cn2 = cwN(v_wpos.xz * 3.4 + v_wpos.y * 1.3);
		float cnn = cn1 * 0.62 + cn2 * 0.38;
		float cv = smoothstep(u_cover.y, u_cover.y + 0.2, v_wnrm.y + (cnn - 0.5) * u_cover.z);
		float cl = floor(v_surf.x + 0.5);
		if (cl > 3.5 && cl < 4.5) cv *= u_cover.w * smoothstep(0.8, 0.25, t.a - (cn1 - 0.5) * 0.9);
		cv *= u_cover.x * (1.0 - clamp(v_surf.w * 40.0, 0.0, 1.0));
		vec3 cov = u_cover_col * ((1.0 - cover_tex * 0.5) + cover_tex * cn1);
		cov = mix(cov, cov * (base * 2.2), cover_keep);
		DBGCV = cv;
		base = mix(base, cov, cv);
		rough = mix(rough, u_cover_p.x, cv);
		emit = mix(emit, base * v_surf.w * emis_scale, cv);
	}
	if (is_water) {
		float wMask = 0.0;
		float wHeat = 0.0;
		float wFlow = TIME * wat.y;
		float wn1 = cwN(UV * vec2(1.6, 0.8) + 3.0);
		float wn2 = cwN(UV * vec2(5.0, 2.6) + 11.0);
		vec3 col = watA;
		if (wat.x > 0.5 && wat.x < 1.5) {         // frost: ice plates
			float frost = smoothstep(0.4, 0.74, wn1 * 0.65 + wn2 * 0.35);
			float ck = smoothstep(0.035, 0.0, abs(cwN(UV * vec2(2.3, 1.2) + 40.0) - 0.5))
			         + smoothstep(0.03, 0.0, abs(cwN(UV * vec2(1.2, 2.7) + 71.0) - 0.48));
			wMask = clamp(frost * 0.85 + ck * 0.7, 0.0, 1.0);
			col = mix(watA * (0.7 + 0.6 * wn2), watB, wMask);
			rough = mix(0.09, 0.62, wMask);
		} else if (wat.x > 1.5 && wat.x < 2.5) {  // lava: cracks and pools
			float tt = wFlow * (0.16 + 0.34 * min(v_surf.z, 1.0));
			float c1 = cwN(vec2(UV.x * 2.1, UV.y * 1.1 - tt));
			float c2 = cwN(vec2(UV.x * 4.6 + 7.0, UV.y * 2.4 - tt * 1.7));
			float c3 = cwN(vec2(UV.x * 9.0 - 3.0, UV.y * 5.0 - tt * 2.3));
			float ra = 1.0 - abs(2.0 * c1 - 1.0);
			float rb = 1.0 - abs(2.0 * c2 - 1.0);
			float crack = max(pow(ra, 3.2), pow(rb, 4.4) * 0.8);
			float pool = smoothstep(0.56, 0.74, c1 * 0.55 + c3 * 0.45);
			wHeat = clamp(crack * 0.85 + pool, 0.0, 1.0);
			wMask = 1.0 - smoothstep(0.38, 0.7, wHeat);
			col = mix(watA, watB * (0.6 + 0.8 * c3), wMask);
			rough = mix(0.55, 0.96, wMask);
			// the reference lava is hot over the WHOLE surface (crust patches are the
			// dark parts), not just along the cracks (E52)
			emit += vec3(1.0, 0.34, 0.06) * (0.28 + 1.5 * wHeat) * lava_glow;
		} else if (wat.x > 2.5) {                 // water: ripples
			wMask = smoothstep(0.56, 0.68, wn1 * 0.55 + wn2 * 0.45 + 0.12 * (1.0 - min(v_surf.z, 1.0))) * step(0.01, v_surf.z);
			col = mix(watA, watB * (0.75 + 0.5 * wn2), wMask);
			rough = mix(0.09, 0.9, wMask);
		}
		if (wat.x < 1.5 || wat.x > 2.5) {   // ponds / stream / waterfall (not lava)
			emit += col * water_glow * 1.6;
		}
		ALBEDO = col;
		ROUGHNESS = rough;
		EMISSION = emit;
	} else {
		ALBEDO = base;
		ROUGHNESS = rough;
		EMISSION = emit;
	}
	if (u_flat_albedo > 0.5) { ALBEDO = vec3(0.18); ROUGHNESS = 0.9; }
	EMISSION *= emis_scale;
	EMISSION += v_warm.rgb * v_warm.a * emis_scale * 2.2;
	if (dbg_pos > 0.5) {
		// lit material: ALBEDO would be multiplied by the lighting again, so the
		// probe goes through EMISSION with ALBEDO zeroed (E150's lesson at 1x).
		ALBEDO = vec3(0.0);
		ROUGHNESS = 1.0; SPECULAR = 0.0;
		EMISSION = clamp(v_wpos * 0.05 + 0.5, vec3(0.0), vec3(1.0));
	}
	if (dbg_layer > 0.5) {
		ALBEDO = vec3(clamp(floor(v_surf.x + 0.5) / 11.0, 0.0, 1.0), v_wnrm.y, DBGCV);
		ROUGHNESS = 1.0; SPECULAR = 0.0; EMISSION = vec3(0.0);
	}
	if (dbg_cover > 0.5) {
		ALBEDO = vec3(DBGCV, v_wnrm.y, v_surf.w);
		ROUGHNESS = 1.0; SPECULAR = 0.0; EMISSION = vec3(0.0);
	}
	if (layer_debug > 0.5 && dbg_layer < 0.5 && dbg_cover < 0.5 && dbg_pos < 0.5) {
		vec3 lc[11] = vec3[11](
			vec3(0.35,0.25,0.15), vec3(0.55,0.55,0.60), vec3(0.80,0.78,0.72),
			vec3(0.45,0.30,0.18), vec3(0.25,0.45,0.70), vec3(0.70,0.70,0.75),
			vec3(0.30,0.35,0.55), vec3(0.75,0.20,0.25), vec3(0.90,0.90,0.90),
			vec3(0.95,0.90,0.70), vec3(0.85,0.70,0.35));
		int li = int(clamp(floor(v_surf.x + 0.5), 0.0, 10.0));
		ALBEDO = lc[li]; ROUGHNESS = 1.0; SPECULAR = 0.0; EMISSION = vec3(0.0);
	}
	METALLIC = 0.0;
	SPECULAR = spec_scale;
}
"""

static var lava_glow_mul := 1.0

## E105: per-biome water self-glow multiplier (see CxScene.water_glow_for).
static var water_glow := 1.0
static var cover_keep_mul := 0.0
static var cover_tex_mul := 0.2
## E90: multiplies the detail-texture term (probe `--texmul`).
static var tex_k_mul := 1.0
## E99: per-layer detail gain, index = L_* constant (0..10).
## E99: measured per-layer correction (E98 attribution): DIRT x1.18, ROCK x0.90,
## COBBLE x1.25; the other layers stayed within noise.
static var detail_gain := PackedFloat32Array([1.18, 0.90, 1.0, 1.0, 1.25, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0])

## E100: per-biome overrides.  frost's palette makes ROCK land 13% bright with the
## shared gain, so it gets its own ROCK term (measured in the E98/E100 tables).
static var detail_gain_by_key := {
	"frost": PackedFloat32Array([1.18, 0.72, 1.0, 1.0, 1.25, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]),
	"fen": PackedFloat32Array([1.61, 0.83, 1.0, 1.0, 1.53, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]),
	"ember": PackedFloat32Array([1.32, 0.90, 1.0, 1.0, 1.38, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]),
}


static func gain_for(key: String) -> PackedFloat32Array:
	return detail_gain_by_key.get(key, detail_gain)

static func material(water := false) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = SHADER_CODE
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("detail", detail_array())
	return m

## E98: unshaded layer-id pass.  Reads CUSTOM0.x (the baked surface layer) and
## writes a flat palette colour, so attribution is not contaminated by lighting,
## tonemapping or the grade pass (E92/E96/E97 all failed on that).
const LAYER_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;
varying float v_layer;
void vertex() { v_layer = CUSTOM0.x; }
void fragment() {
	int li = int(clamp(floor(v_layer + 0.5), 0.0, 10.0));
	vec3 lc[11] = vec3[11](
		vec3(0.35,0.25,0.15), vec3(0.55,0.55,0.60), vec3(0.80,0.78,0.72),
		vec3(0.45,0.30,0.18), vec3(0.25,0.45,0.70), vec3(0.70,0.70,0.75),
		vec3(0.30,0.35,0.55), vec3(0.75,0.20,0.25), vec3(0.90,0.90,0.90),
		vec3(0.95,0.90,0.70), vec3(0.85,0.70,0.35));
	ALBEDO = lc[li];
}
"""


static func layer_material() -> ShaderMaterial:
	var sm := Shader.new()
	sm.code = LAYER_SHADER
	var m := ShaderMaterial.new()
	m.shader = sm
	return m
