extends RefCounted
## The five lands. Palette, light, weather and monster weighting, ported from
## the reference build's 29-biome.js.

const U := preload("res://src/util.gd")

static func _c(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		out[k] = U.hex(d[k])
	return out

static var DATA: Array = [
	{
		"key": "ashen", "index": 0, "name": "灰烬隘口",
		"col": _c({
			"stone": 0x767b88, "stoneD": 0x4c505c, "stoneL": 0x9499a4, "earth": 0x54473c,
			"earthD": 0x352d27, "grass": 0x55583f, "grassD": 0x3f4231, "moss": 0x48553a,
			"road": 0x8a8176, "roadD": 0x5e574e, "mud": 0x43362b, "bark": 0x3a3029,
			"leaf": 0x33492c, "leafL": 0x58703a, "tuftA": 0x55583f, "tuftB": 0x8a7646,
			"basalt": 0x30323c, "basaltL": 0x454856,
		}),
		"strata": [0x8f8474, 0x3c3f4c, 0x66564a, 0x767a86, 0x70503f, 0x4c4f5c, 0x9a8e7c, 0x55483e],
		"hemi_sky": 0x7d87a6, "hemi_ground": 0x22232b, "hemi_i": 1.05,
		"moon_col": 0xc6d0e6, "moon_i": 1.35, "fill_col": 0x4a5f96, "fill_i": 0.3,
		"moon_pos": Vector3(14, 44, -34),
		"bg": 0x05070e, "fog": 0x141c2a, "fog_amt": 0.55, "env": 0.7,
		"sat": 0.92, "expo": 1.0, "lift": Vector3(0.010, 0.016, 0.030), "lava": false, "water_glow": 0.10,
		"relief": Vector4(1.7, 0.5, 1.0, 0.0), "ponds": 1, "puddles": 11, "wind": 1.0, "beacon": 1.0,
		"wx": {"kind": "ash", "n": 120, "col": 0xb8c4dc, "size": 0.05, "vel": Vector3(0.35, -0.12, 0.18)},
		"mobs": {"ghoul": 1.6, "wraith": 1.6, "necro": 1.5},
		"early": {"wraith": 3, "necro": 5},
		"boss": ["giant", "ogre"], "tints": {"wisp": Color(0.75, 0.6, 1.3)},
		"wisp": Color(0.69, 0.56, 1.0),
		"trees": [["tree", 9, 2.4, 4.4], ["charred", 4, 3.0, 5.2]], "stumps": 6, "rocks": 70, "tufts": 320, "webs": 4,
	},
	{
		"key": "frost", "index": 1, "name": "霜落原",
		"col": _c({
			"stone": 0x6f7b90, "stoneD": 0x454e60, "stoneL": 0x9aa7b8, "earth": 0x4b4a50,
			"earthD": 0x2f3038, "grass": 0x5a6068, "grassD": 0x40454e, "moss": 0x55606a,
			"road": 0x7a808c, "roadD": 0x555a66, "mud": 0x3a3e48, "bark": 0x2e2a2a,
			"leaf": 0x1d382f, "leafL": 0x2c4f42, "tuftA": 0x6f7a80, "tuftB": 0xa9b4bc,
			"basalt": 0x30323c, "basaltL": 0x454856,
		}),
		"strata": [0x7d8aa0, 0x3a4254, 0x5d6678, 0x9fb4c8, 0x4b5468, 0x6a7890, 0xb8cadb, 0x475062],
		"hemi_sky": 0x86a8e0, "hemi_ground": 0x323c50, "hemi_i": 1.0,
		"moon_col": 0xc6dcff, "moon_i": 1.2, "fill_col": 0x5f7fb4, "fill_i": 0.28,
		"moon_pos": Vector3(16, 42, -34),
		"bg": 0x0a1220, "fog": 0x1b2838, "fog_amt": 0.6, "env": 0.85,
		"sat": 0.93, "expo": 1.0, "lift": Vector3(0.012, 0.020, 0.034), "lava": false, "water_glow": 0.14,
		"relief": Vector4(1.5, 0.4, 1.15, 0.0), "ponds": 2, "puddles": 8, "wind": 1.25, "beacon": 0.8,
		"wx": {"kind": "snow", "n": 420, "col": 0xe8f0ff, "size": 0.075, "vel": Vector3(0.55, -1.5, 0.3)},
		"mobs": {"wolf": 2.4, "golem": 1.8, "wraith": 1.3, "toad": 0.0, "wisp": 0.5, "slime": 0.6},
		"early": {"wolf": 2, "golem": 6},
		"boss": ["jotun"], "tints": {"wolf": Color(1.9, 2.0, 2.2), "golem": Color(0.8, 1.05, 1.5), "wisp": Color(0.5, 0.9, 1.5), "gargoyle": Color(0.9, 1.1, 1.4), "toad": Color(0.8, 1.1, 1.4), "brute": Color(1.3, 1.25, 3.0)},
		"wisp": Color(0.5, 0.75, 1.0),
		"trees": [["pine", 17, 2.8, 5.4], ["tree", 4, 2.6, 4.2]], "stumps": 4, "rocks": 52, "tufts": 110, "webs": 0,
	},
	{
		"key": "fen", "index": 2, "name": "腐泥沼泽",
		"col": _c({
			"stone": 0x5c6858, "stoneD": 0x384234, "stoneL": 0x84907a, "earth": 0x3b3a28,
			"earthD": 0x24261a, "grass": 0x40582c, "grassD": 0x2c3e22, "moss": 0x4c682e,
			"road": 0x6c6a56, "roadD": 0x48483a, "mud": 0x2a281c, "bark": 0x2c2820,
			"leaf": 0x2a4626, "leafL": 0x4c6c34, "tuftA": 0x486a30, "tuftB": 0x7a8a40,
			"basalt": 0x2a2e24, "basaltL": 0x3e4436,
		}),
		"strata": [0x5a5a40, 0x2c3226, 0x4a4030, 0x66705a, 0x3a3020, 0x44503a, 0x777a5c, 0x33382a],
		"hemi_sky": 0x4f9482, "hemi_ground": 0x1a2218, "hemi_i": 0.98,
		"moon_col": 0xa6e6c4, "moon_i": 1.15, "fill_col": 0x2f6f66, "fill_i": 0.3,
		"moon_pos": Vector3(10, 46, -32),
		"bg": 0x06120e, "fog": 0x0f241c, "fog_amt": 0.72, "env": 0.65,
		"sat": 0.90, "expo": 1.0, "lift": Vector3(0.012, 0.022, 0.014), "lava": false, "water_glow": 0.18,
		"relief": Vector4(1.0, 0.3, 0.7, 0.0), "ponds": 4, "puddles": 15, "wind": 0.7, "beacon": 1.0,
		"wx": {"kind": "fireflies", "n": 90, "col": 0xb8ff70, "size": 0.09, "vel": Vector3(0.1, 0.02, 0.08)},
		"mobs": {"toad": 3.5, "wisp": 2.4, "spider": 2.0, "brood": 2.0, "slime": 1.6, "mummy": 0.0, "bomber": 0.5},
		"early": {"toad": 2, "wisp": 3, "brood": 6},
		"boss": ["queen"], "tints": {"golem": Color(0.75, 1.0, 0.6), "wisp": Color(0.5, 1.4, 0.7), "wolf": Color(0.7, 0.75, 0.6), "gargoyle": Color(0.8, 1.0, 0.8)},
		"wisp": Color(0.44, 1.0, 0.63),
		"trees": [["willow", 9, 3.0, 4.6], ["tree", 5, 2.6, 4.4]], "stumps": 8, "rocks": 42, "tufts": 420, "webs": 3,
	},
	{
		"key": "ember", "index": 3, "name": "余烬裂谷",
		"col": _c({
			"stone": 0x403c42, "stoneD": 0x242228, "stoneL": 0x5e5a62, "earth": 0x2e2728,
			"earthD": 0x1c1819, "grass": 0x3a2f2c, "grassD": 0x261e1c, "moss": 0x3a3230,
			"road": 0x5e5652, "roadD": 0x3c3634, "mud": 0x1e1716, "bark": 0x15110f,
			"leaf": 0x2a1c18, "leafL": 0x3e2a20, "tuftA": 0x3a2c24, "tuftB": 0x6a4a30,
			"basalt": 0x24202a, "basaltL": 0x3a3440,
		}),
		"strata": [0x3a363c, 0x1c1a20, 0x5a2a22, 0x2a262c, 0x6e3a24, 0x242026, 0x4a4650, 0x301a18],
		"hemi_sky": 0x5c5470, "hemi_ground": 0x2c140e, "hemi_i": 1.1,
		"moon_col": 0xc0b0d0, "moon_i": 1.2, "fill_col": 0xd04a20, "fill_i": 0.22,
		"moon_pos": Vector3(18, 40, -32),
		"bg": 0x0d0403, "fog": 0x2a0f0a, "fog_amt": 0.6, "env": 0.6,
		"sat": 0.96, "expo": 1.0, "lift": Vector3(0.020, 0.011, 0.012), "lava": true,  "water_glow": 0.90,
		"relief": Vector4(1.9, 0.7, 1.1, 0.0), "ponds": 2, "puddles": 0, "wind": 0.9, "beacon": 1.0,
		"wx": {"kind": "ember", "n": 220, "col": 0xff8a30, "size": 0.05, "vel": Vector3(0.2, 0.85, 0.12)},
		"mobs": {"bomber": 2.4, "gargoyle": 2.0, "golem": 1.8, "toad": 0.0, "slime": 0.5, "wisp": 1.4},
		"early": {"bomber": 2, "gargoyle": 4, "golem": 6},
		"boss": ["colossus"], "tints": {"golem": Color(1.5, 0.5, 0.26), "wolf": Color(0.75, 0.45, 0.4), "wisp": Color(1.5, 0.6, 0.2), "gargoyle": Color(1.2, 0.7, 0.6), "toad": Color(1.2, 0.7, 0.5)},
		"wisp": Color(1.0, 0.5, 0.19),
		"trees": [["charred", 11, 2.6, 4.4]], "stumps": 4, "rocks": 80, "tufts": 40, "webs": 0,
	},
	{
		"key": "dunes", "index": 4, "name": "暮色台地",
		"col": _c({
			"stone": 0xb08e6c, "stoneD": 0x7a5c48, "stoneL": 0xd4b48c, "earth": 0xa88c66,
			"earthD": 0x7c6448, "grass": 0xbca27a, "grassD": 0x927856, "moss": 0x7a7444,
			"road": 0xa89478, "roadD": 0x786652, "mud": 0x64503a, "bark": 0x4c3a28,
			"leaf": 0x38582e, "leafL": 0x66863e, "tuftA": 0x8a8048, "tuftB": 0xc0a860,
			"basalt": 0x6a4a38, "basaltL": 0x8a6448,
		}),
		"strata": [0xb8845c, 0x8e5a40, 0xd6b080, 0x744a38, 0xc89866, 0x9c6a4c, 0xe4cca0, 0x805640],
		"hemi_sky": 0x6a6fc0, "hemi_ground": 0x3c3040, "hemi_i": 1.05,
		"moon_col": 0xd6c8ff, "moon_i": 1.35, "fill_col": 0x2f8f9a, "fill_i": 0.34,
		"moon_pos": Vector3(26, 24, -36),
		"bg": 0x101024, "fog": 0x2a2338, "fog_amt": 0.55, "env": 0.75,
		"sat": 0.95, "expo": 0.90, "lift": Vector3(0.014, 0.012, 0.030), "lava": false, "water_glow": 0.0,
		"relief": Vector4(1.4, 0.25, 0.8, 0.55), "ponds": 2, "puddles": 0, "wind": 1.2, "beacon": 0.62,
		"wx": {"kind": "dust", "n": 200, "col": 0xd8b894, "size": 0.045, "vel": Vector3(0.5, -0.05, 0.25)},
		"mobs": {"mummy": 3.0, "scarab": 2.4, "spider": 0.6, "bomber": 1.3, "ghoul": 1.3, "toad": 0.0, "slime": 0.4},
		"early": {"mummy": 4, "scarab": 2},
		"boss": ["king"], "tints": {"golem": Color(1.5, 1.1, 0.72), "wolf": Color(1.5, 1.2, 0.8), "wisp": Color(1.4, 1.0, 0.4), "gargoyle": Color(1.5, 1.2, 0.9), "toad": Color(1.3, 1.1, 0.7)},
		"wisp": Color(1.0, 0.75, 0.38),
		"trees": [["palm", 9, 3.0, 4.6], ["tree", 2, 2.4, 3.4]], "stumps": 2, "rocks": 44, "tufts": 150, "webs": 0,
	},
]

static func get_biome(index: int, start := 0) -> Dictionary:
	var i := posmod(index + start, DATA.size())
	return DATA[i]
