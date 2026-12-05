extends RefCounted
## Shared UI theme: one CJK font for every Control and 3D label.
## Godot's SystemFont lookup returns an unloadable face on this macOS build, so the
## font is loaded from a real file first and only then falls back to SystemFont.

static var _font: Font
static var _tried := false

const CANDIDATES := [
	"res://assets/fonts/cjk.ttc",
	"/System/Library/Fonts/Hiragino Sans GB.ttc",
	"/System/Library/Fonts/STHeiti Medium.ttc",
	"/System/Library/Fonts/Supplemental/Songti.ttc",
	"/Library/Fonts/Arial Unicode.ttf",
	"C:/Windows/Fonts/msyh.ttc",
	"C:/Windows/Fonts/simhei.ttf",
	"/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc",
	"/usr/share/fonts/truetype/noto/NotoSansCJK-Regular.ttc",
]

static func font() -> Font:
	if _tried:
		return _font
	_tried = true
	for path in CANDIDATES:
		var ok := FileAccess.file_exists(path)
		if not ok and path.begins_with("res://"):
			ok = ResourceLoader.exists(path)
		if not ok:
			continue
		var ff := FontFile.new()
		if ff.load_dynamic_font(path) == OK and ff.get_face_count() > 0:
			_font = ff
			return _font
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["PingFang SC", "Hiragino Sans GB", "Microsoft YaHei", "Noto Sans CJK SC", "Sans-Serif"])
	_font = sf
	return _font

static func make() -> Theme:
	var th := Theme.new()
	th.default_font = font()
	th.default_font_size = 15
	return th
