class_name CxMode
## Whether the game renders the **measured world** (ported from the reference via
## the metric project) instead of the hand-built procedural board.
##
## This started life as the `WD_CXWORLD=1` environment variable, which made the
## measured world invisible to anyone who pressed "run" in the editor.  It is now
## ON by default; `--procedural` (after Godot's `--`) restores the old board and
## `WD_CXWORLD=0` does the same from the environment, so both the player path and
## the A/B path stay available.
##
## The measured board is seed 1234 (the seed its 5 reference frames were recorded
## with); `CxField.build()` turns that into the reference's internal boardSeed
## 1235 itself (`seed * 9176 + 11`), so callers must pass the **game** seed.

static var _on := -1


static func measured() -> bool:
	if _on < 0:
		var args := OS.get_cmdline_user_args()
		if args.has("--procedural") or OS.get_environment("WD_CXWORLD") == "0":
			_on = 0
		else:
			_on = 1
	return _on == 1


## The measured board seed for a level.  Every level keeps the *same* measured
## skeleton (that is what the metric loop blessed) and only the biome changes,
## which is exactly how `docs/ref/<biome>/f1.png` was recorded: seed 1234, five
## biome indices.
static func board_seed(_level: int) -> int:
	return 1234
