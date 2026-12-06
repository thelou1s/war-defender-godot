class_name WarCxProp
extends RefCounted

## Step 3 adapter: runs the ported PROP generators (codex src/war_props.gd +
## war_flora.gd, renamed Cx*) and hands back an ArrayMesh the game can instance.
## The soup's custom attributes (layer/rough/emis) are dropped for now: the
## game's material is the detail-texture one, not codex's 11-layer array.

static var enabled := OS.has_environment("WD_CXPROPS")

const KINDS := ["tree", "charred", "pine", "willow", "palm", "cactus", "log",
	"reeds", "lily", "shroom", "drift", "crystal", "basalt", "spire", "vent",
	"jar", "icicles", "barrel", "crate", "cairn", "stump", "grave", "fence",
	"palisade", "well", "bones", "skull", "ribcage", "web", "tuft", "banner",
	"signpost", "gibbet", "statue", "cart", "bones2", "skeleton"]

static func supported(kind: String) -> bool:
	return KINDS.has(kind)

static func build(kind: String, p_seed: int, h: float) -> ArrayMesh:
	var rng := CxRng.new(p_seed)
	var S := CxSoup.new()
	match kind:
		"tree": CxProps.tree(S, rng, h)
		"charred": CxProps.tree(S, rng, h, {"bark": CxUtil.mul_c(CxUtil.COL.bark, 0.72),
			"tip": Color(0.6, 0.16, 0.03), "tipEmis": 0.09})
		"pine": CxProps.pine(S, rng, h)
		"willow": CxProps.willow(S, rng, h)
		"palm": CxFlora.palm(S, rng, h)
		"barrel": CxProps.barrel(S, 0.0, 0.0, 0.0, h, rng)
		"crate": CxProps.crate(S, 0.0, 0.0, 0.0, h, rng)
		"cairn": CxProps.cairn(S, rng)
		"fence": CxProps.fence(S, rng, h)
		"tuft": CxProps.tuft(S, rng)
		"grave": CxProps.grave(S, rng)
		"log": CxFlora.log_prop(S, rng)
		"cactus": CxFlora.cactus(S, rng)
		"drift": CxFlora.drift(S, rng, h, CxUtil.COL.stoneL)
		"crystal": CxFlora.crystal(S, rng, CxUtil.c_hex(0x9fd6f0), 0.5)
		_:
			return null
	if S.verts() == 0:
		return null
	return S.to_mesh(null)
