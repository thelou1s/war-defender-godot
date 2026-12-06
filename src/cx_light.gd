class_name WarCxLight
extends RefCounted

## Step 2 of importing the measured pipeline: the light rig ported from
## war-defender-codex/src/war_scene.gd:105-150 (which is itself a line-by-line
## port of ~/AIProjects/WarDefender/src/29-biome.js). Values are the calibrated
## ones from report E79/E81/E215 (hi_mul 0.3, per-biome ambient, 2 directional
## lights) — the game was running on the Mobile renderer, which silently drops
## the second directional light, so `fill` never contributed.

const HI_MUL := 0.3
const FILL_MUL := 1.0

## [ambient scale, hemi sky, hemi ground, hemi intensity, moon col, moon i,
##  moon pos, fill col, fill i]
const LIGHTS := {
	"ashen": {"am": 0.45, "hs": Color(0.427, 0.514, 0.741), "hi": 1.15,
		"mc": Color(0.663, 0.753, 0.965), "mi": 1.55, "mp": Vector3(14, 44, -34),
		"fc": Color(0.290, 0.373, 0.588), "fi": 0.30},
	"frost": {"am": 0.45, "hs": Color(0.525, 0.659, 0.878), "hi": 1.10,
		"mc": Color(0.776, 0.863, 1.0), "mi": 1.38, "mp": Vector3(16, 42, -34),
		"fc": Color(0.373, 0.498, 0.706), "fi": 0.28},
	"fen": {"am": 0.70, "hs": Color(0.310, 0.580, 0.510), "hi": 1.05,
		"mc": Color(0.651, 0.902, 0.769), "mi": 1.30, "mp": Vector3(10, 46, -32),
		"fc": Color(0.184, 0.435, 0.400), "fi": 0.30},
	"ember": {"am": 0.45, "hs": Color(0.361, 0.329, 0.439), "hi": 1.18,
		"mc": Color(0.753, 0.690, 0.816), "mi": 1.32, "mp": Vector3(18, 40, -32),
		"fc": Color(0.816, 0.290, 0.125), "fi": 0.20},
	"dunes": {"am": 0.62, "hs": Color(0.416, 0.435, 0.753), "hi": 1.10,
		"mc": Color(0.839, 0.784, 1.0), "mi": 1.50, "mp": Vector3(26, 24, -36),
		"fc": Color(0.353, 0.353, 0.451), "fi": 0.26},
}

static var enabled := false

static func for_key(key: String) -> Dictionary:
	if LIGHTS.has(key):
		return LIGHTS[key]
	return LIGHTS["ashen"]

## Overrides the board's own rig; called after the board built its lights so
## the node set stays the game's own (only the values change).
static func apply(env: Environment, moon: DirectionalLight3D, fill: DirectionalLight3D, key: String) -> void:
	var L := for_key(key)
	env.ambient_light_color = L["hs"]
	env.ambient_light_energy = float(L["hi"]) * float(L["am"])
	env.ambient_light_sky_contribution = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.12
	env.glow_hdr_threshold = 0.85
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	moon.light_color = L["mc"]
	moon.light_energy = float(L["mi"]) * HI_MUL
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	var mp: Vector3 = L["mp"]
	moon.look_at_from_position(mp, Vector3.ZERO, Vector3.UP)
	fill.light_color = L["fc"]
	fill.light_energy = float(L["fi"]) * FILL_MUL
	fill.look_at_from_position(Vector3(-mp.z, mp.y * 0.6, mp.x), Vector3.ZERO, Vector3.UP)
