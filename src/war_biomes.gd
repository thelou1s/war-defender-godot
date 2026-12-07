class_name CxBiomes
extends RefCounted
## The numeric half of ~/AIProjects/WarDefender/src/29-biome.js, in the same order
## (biomeFor(index) = BIOMES[index % 5]).  Colours/palettes are intentionally not
## here yet: L2 only reads relief / ponds / wind, and L3 will add the full table.

const BIOMES := [
	{"key": "ashen", "sat": 0.92, "expo": 1.00, "relief": Vector4(1.7, 0.5, 1.0, 0.0), "puddles": 11, "ponds": 1, "sway": 1.0, "wind": 1.0,
		"trees": [["tree", 13, 2.6, 4.6]], "stumps": 6, "rocks": 70, "tufts": 320, "webs": 4,
		"coverCol": Color(1, 1, 1), "strata": [0x8f8474, 0x3c3f4c, 0x66564a, 0x767a86, 0x70503f, 0x4c4f5c, 0x9a8e7c, 0x55483e]},
	{"key": "frost", "col": {"stone": 0x6f7b90, "stoneD": 0x454e60, "stoneL": 0x9aa7b8, "earth": 0x4b4a50, "earthD": 0x2f3038, "grass": 0x5a6068, "grassD": 0x40454e, "moss": 0x55606a, "road": 0x7a808c, "roadD": 0x555a66, "mud": 0x3a3e48, "bark": 0x2e2a2a, "tuftA": 0x6f7a80, "tuftB": 0xa9b4bc, "leaf": 0x1d382f, "leafL": 0x2c4f42}, "sat": 0.90, "expo": 0.86, "relief": Vector4(1.5, 0.4, 1.15, 0.0), "puddles": 8, "ponds": 2, "sway": 0.8, "wind": 1.25, "beacon": 0.8,
		"trees": [["pine", 17, 2.8, 5.4], ["tree", 4, 2.6, 4.2]], "stumps": 4, "rocks": 52, "tufts": 110, "webs": 0,
		"coverCol": Color(0.5, 0.56, 0.66), "strata": [0x7d8aa0, 0x3a4254, 0x5d6678, 0x9fb4c8, 0x4b5468, 0x6a7890, 0xb8cadb, 0x475062]},
	{"key": "fen", "col": {"stone": 0x5c6858, "stoneD": 0x384234, "stoneL": 0x84907a, "earth": 0x3b3a28, "earthD": 0x24261a, "grass": 0x40582c, "grassD": 0x2c3e22, "moss": 0x4c682e, "road": 0x6c6a56, "roadD": 0x48483a, "mud": 0x2a281c, "bark": 0x2c2820, "tuftA": 0x486a30, "tuftB": 0x7a8a40, "leaf": 0x2a4626, "leafL": 0x4c6c34}, "sat": 0.94, "expo": 1.02, "relief": Vector4(1.0, 0.3, 0.7, 0.0), "puddles": 15, "ponds": 4, "sway": 0.6, "wind": 0.7,
		"trees": [["willow", 9, 3.0, 4.6], ["tree", 5, 2.6, 4.4]], "stumps": 8, "rocks": 42, "tufts": 420, "webs": 3,
		"coverCol": Color(0.075, 0.125, 0.05), "strata": [0x5a5a40, 0x2c3226, 0x4a4030, 0x66705a, 0x3a3020, 0x44503a, 0x777a5c, 0x33382a]},
	{"key": "ember", "col": {"stone": 0x403c42, "stoneD": 0x242228, "stoneL": 0x5e5a62, "earth": 0x2e2728, "earthD": 0x1c1819, "grass": 0x3a2f2c, "grassD": 0x261e1c, "moss": 0x3a3230, "road": 0x5e5652, "roadD": 0x3c3634, "mud": 0x1e1716, "bark": 0x15110f, "tuftA": 0x3a2c24, "tuftB": 0x6a4a30}, "sat": 0.96, "expo": 1.00, "relief": Vector4(1.9, 0.7, 1.1, 0.0), "puddles": 0, "ponds": 2, "sway": 0.7, "wind": 0.9, "bankGlow": 1, "vein": 1,
		"trees": [["charred", 11, 2.6, 4.4]], "stumps": 4, "rocks": 80, "tufts": 40, "webs": 0,
		"coverCol": Color(0.1, 0.092, 0.1), "strata": [0x3a363c, 0x1c1a20, 0x5a2a22, 0x2a262c, 0x6e3a24, 0x242026, 0x4a4650, 0x301a18]},
	{"key": "dunes", "col": {"stone": 0xb08e6c, "stoneD": 0x7a5c48, "stoneL": 0xd4b48c, "earth": 0xa88c66, "earthD": 0x7c6448, "grass": 0xbca27a, "grassD": 0x927856, "moss": 0x7a7444, "road": 0xa89478, "roadD": 0x786652, "mud": 0x64503a, "bark": 0x4c3a28, "tuftA": 0x8a8048, "tuftB": 0xc0a860, "leaf": 0x38582e, "leafL": 0x66863e}, "sat": 0.95, "expo": 0.90, "relief": Vector4(1.4, 0.25, 0.8, 0.55), "puddles": 0, "ponds": 2, "sway": 1.3, "wind": 1.2, "beacon": 0.62,
		"trees": [["palm", 9, 3.0, 4.6], ["tree", 2, 2.4, 3.4]], "stumps": 2, "rocks": 44, "tufts": 150, "webs": 0,
		"coverCol": Color(0.42, 0.33, 0.22), "strata": [0xb8845c, 0x8e5a40, 0xd6b080, 0x744a38, 0xc89866, 0x9c6a4c, 0xe4cca0, 0x805640]},
]

static func for_index(i: int) -> Dictionary:
	return BIOMES[i % BIOMES.size()]
