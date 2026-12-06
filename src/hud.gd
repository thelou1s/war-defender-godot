extends CanvasLayer
## Pixel-plate HUD, ported from the reference game's canvas UI (72-ui.js):
## stats plate, wave plate with progress, command plate, square buttons,
## contextual pad menu, banners, monster bars and the defeat screen.
## Everything is drawn in one Control so the layout matches the original.

const TD := preload("res://src/towers_data.gd")
const UiTheme := preload("res://src/ui_theme.gd")

const COL := {
	"bg": Color(0.035, 0.043, 0.067, 0.86),
	"bg2": Color(0.094, 0.106, 0.149, 0.94),
	"bd": Color(0.365, 0.298, 0.208),
	"bdHi": Color(0.910, 0.690, 0.290),
	"tx": Color(0.937, 0.894, 0.804),
	"dim": Color(0.655, 0.620, 0.541),
	"amber": Color(0.910, 0.690, 0.290),
	"ember": Color(1.0, 0.541, 0.235),
	"cold": Color(0.561, 0.780, 1.0),
	"red": Color(0.898, 0.333, 0.235),
	"dark": Color(0.043, 0.051, 0.078),
	"ok": Color(0.624, 0.816, 0.541),
}

const ICONS := {
	"flame": ["..X....", ".XXX...", ".XXXX..", "XXXXX..", "XXXXXX.", "XXXXXX.", ".XXXX..", "..XX..."],
	"coin": ["..XXX..", ".XXXXX.", "XXX.XXX", "XX...XX", "XX...XX", "XXX.XXX", ".XXXXX.", "..XXX.."],
	"skull": [".XXXXX.", "XXXXXXX", "XX.X.XX", "XXXXXXX", "XXXXXXX", ".XXXXX.", ".X.X.X.", "......."],
	"banner": ["XXXXXX.", "XX...X.", "XX...X.", "XX...X.", "XX.....", "XX.....", "XX.....", "XX....."],
	"helm": ["..XXX..", ".XXXXX.", "XXXXXXX", "XX.X.XX", "XXXXXXX", ".XXXXX.", "..XXX..", "..X.X.."],
	"hand": ["...XX..", "...XXX.", "...XXX.", ".XXXXXX", "XXXXXXXX", "XXXXXXX.", "XXXXX...", ".XX....."],
	"star": ["...X...", "..XXX..", "XXXXXXX", ".XXXXX.", "..XXX..", ".XX.XX.", ".X...X.", "......."],
	"starE": ["...X...", "..X.X..", "XX...XX", ".X...X.", "..X.X..", ".X...X.", ".X...X.", "......."],
	"up": ["...X...", "..XXX..", ".XXXXX.", "XXXXXXX", "..XXX..", "..XXX..", "..XXX..", "......."],
	"down": ["..XXX..", "..XXX..", "..XXX..", "XXXXXXX", ".XXXXX.", "..XXX..", "...X...", "......."],
	"sound": ["...X...", "..XX.X.", ".XX..X.", "XX...X.", "XX...X.", ".XX..X.", "..XX.X.", "...X..."],
	"mute": ["...X...", ".X.XX.X", ".XX..X.", "XXX....", ".XX.X.X", ".X.X.XX", "...X...", "......."],
	"bow": ["....XX.", "...XXX.", "..XXX.X", ".XXX..X", "XXX....", "XXX....", ".XXX...", "..XXX.."],
	"shell": ["..XXX..", ".XXXXX.", "XXX.XXX", "XX...XX", "XXX.XXX", ".XXXXX.", "..XXX..", "......."],
	"bolt": ["...XX..", "..XXX..", ".XXX...", "XXXXXX.", "..XXX..", ".XXX...", "XXX....", "X......"],
	"shield": ["XXXXXXX", "XXXXXXX", "XX.X.XX", "XX...XX", "XXXXXXX", ".XXXXX.", "..XXX..", "...X..."],
}

const TOWER_ICON := {"archer": "bow", "bombard": "shell", "spire": "bolt", "guard": "shield"}

var G: Node
var ctl: Control
var font: Font

var s := 2.25
var pad := 11.0
var LH := 18.0
var fs := 15

var mouse := Vector2(-9999, -9999)
var inside := false
var btns: Array = []
var hud_rects: Array = []
var hot_id := ""
var press_id := ""
var t_now := 0.0
var deny_t := 0.0
var flash_lives := 0.0
var flash_gold := 0.0
var gold_shown := 0.0

var msg_text := ""
var msg_sub := ""
var msg_t := 0.0
var msg_dur := 0.0
var msg_big := false
var toasts: Array = []
var title_t := 0.0
var hinted := 0.0

func _ready() -> void:
	layer = 20
	G = get_node("/root/G")
	font = UiTheme.font()
	ctl = Control.new()
	ctl.name = "Plate"
	ctl.set_anchors_preset(Control.PRESET_FULL_RECT)
	ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ctl)
	ctl.draw.connect(_draw_all)
	G.banner.connect(_on_banner)
	G.toast.connect(_on_toast)
	gold_shown = float(G.gold)

func _on_banner(text: String, sub: String) -> void:
	msg_text = text
	msg_sub = sub
	msg_t = 0.0
	msg_dur = 3.4
	msg_big = text.begins_with("第 ") == false

func _on_toast(text: String) -> void:
	toasts.append({"text": text, "t": 0.0, "dur": 2.2})
	deny_t = 1.0 if text.contains("金币") else deny_t

func _process(dt: float) -> void:
	t_now += dt
	title_t += dt
	hinted += dt
	msg_t += dt
	deny_t = maxf(0.0, deny_t - dt * 3.0)
	flash_lives = maxf(0.0, flash_lives - dt * 1.6)
	flash_gold = maxf(0.0, flash_gold - dt * 5.0)
	if G == null:
		return
	gold_shown = minf(float(G.gold), gold_shown + maxf(1.0, (float(G.gold) - gold_shown) * 8.0 * dt))
	for i in range(toasts.size() - 1, -1, -1):
		toasts[i]["t"] += dt
		if toasts[i]["t"] > toasts[i]["dur"]:
			toasts.remove_at(i)
	mouse = ctl.get_local_mouse_position()
	inside = Rect2(Vector2.ZERO, ctl.size).has_point(mouse)
	ctl.queue_redraw()

# ---------------------------------------------------------------- input

func handle_click(pos: Vector2) -> bool:
	for b in btns:
		if Rect2(b["rect"]).grow(3).has_point(pos):
			(b["fn"] as Callable).call()
			return true
	for r in hud_rects:
		if Rect2(r).has_point(pos):
			return true
	return false

func handle_hover(pos: Vector2) -> void:
	mouse = pos

# ---------------------------------------------------------------- draw

func _draw_all() -> void:
	btns.clear()
	hud_rects.clear()
	hot_id = ""
	if G == null or ctl == null:
		return
	var W: float = ctl.size.x
	var H: float = ctl.size.y
	# scale from the PHYSICAL window so the plates keep their readable size in small windows
	var win: Vector2i = get_window().size
	var sy: float = H / maxf(float(win.y), 1.0)
	var sp: float = clampf(minf(float(win.y) / 430.0, float(win.x) / 225.0), 1.6, 4.0)
	s = clampf(sp * sy, 1.8, 6.0)
	pad = 5.0 * s
	LH = 8.0 * s
	fs = int(roundf(7.0 * s))
	_draw_monster_bars()
	_draw_stats()
	_draw_wave_plate()
	_draw_cmd_plate()
	_draw_buttons()
	_draw_pad_menu()
	_draw_banner()
	_draw_toasts()
	_draw_title()
	if G.phase == G.PH_DEAD:
		_draw_defeat()

func _plate(x: float, y: float, w: float, h: float, o := {}) -> void:
	var bd: Color = o.get("bd", COL["bd"])
	var bg: Color = o.get("bg", COL["bg"])
	var b := 2.0 * s
	ctl.draw_rect(Rect2(x + b, y, w - 2 * b, h), bd)
	ctl.draw_rect(Rect2(x, y + b, w, h - 2 * b), bd)
	ctl.draw_rect(Rect2(x + 2 * b, y + b, w - 4 * b, h - 2 * b), bg)
	ctl.draw_rect(Rect2(x + b, y + 2 * b, w - 2 * b, h - 4 * b), bg)
	if o.has("hi"):
		ctl.draw_rect(Rect2(x + 2 * b, y + b, w - 4 * b, b), o["hi"])

func _tw(str: String) -> float:
	return font.get_string_size(str, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x

func _th() -> float:
	return font.get_height(fs)

func _text(str: String, x: float, y: float, col: Color, align := 0, scale_mul := 1.0) -> void:
	var f := int(roundf(fs * scale_mul))
	var ox := x
	if align == 1:
		ox = x - font.get_string_size(str, HORIZONTAL_ALIGNMENT_LEFT, -1, f).x * 0.5
	elif align == 2:
		ox = x - font.get_string_size(str, HORIZONTAL_ALIGNMENT_LEFT, -1, f).x
	ctl.draw_string(font, Vector2(roundf(ox), roundf(y) + font.get_ascent(f)), str, HORIZONTAL_ALIGNMENT_LEFT, -1, f, col)

func _icon(name: String, x: float, y: float, mul := 1.0, col := Color.WHITE) -> Vector2:
	var rows: Array = ICONS.get(name, [])
	var k: float = s * mul
	for r in rows.size():
		var row: String = rows[r]
		for c in row.length():
			if row[c] == "X":
				ctl.draw_rect(Rect2(x + c * k, y + r * k, k, k), col)
	return Vector2(7.0 * k, 8.0 * k)

func _btn(id: String, x: float, y: float, w: float, h: float, fn: Callable, lit := false) -> Dictionary:
	var r := Rect2(x, y, w, h)
	var hot := inside and r.has_point(mouse)
	btns.append({"id": id, "rect": r, "fn": fn})
	if hot:
		hot_id = id
	_plate(x, y + (s if press_id == id else 0.0), w, h, {
		"bd": COL["bdHi"] if (hot or lit) else COL["bd"],
		"bg": COL["bg2"] if (hot or lit) else COL["bg"],
	})
	return {"rect": r, "hot": hot}

# --- top-left stats

func _draw_stats() -> void:
	var x0 := 5.0 * s
	var y0 := 5.0 * s
	var w := pad
	var stats := [["flame", str(G.lives), COL["red"] if flash_lives > 0.0 else COL["tx"]],
		["coin", str(int(gold_shown)), COL["red"] if deny_t > 0.0 else (Color(1.0, 0.886, 0.627) if flash_gold > 0.0 else COL["tx"])],
		["skull", str(G.kills), COL["tx"]]]
	for st in stats:
		w += 7.0 * s + 2.0 * s + maxf(_tw(st[1]), _tw("000")) + 6.0 * s
	w += pad - 6.0 * s
	var h := 10.0 * s + pad * 2.0 - 2.0 * s
	_plate(x0, y0, w, h, {"bd": COL["red"]} if flash_lives > 0.0 else {})
	var x := x0 + pad
	for st in stats:
		var iy := y0 + roundf((h - 8.0 * s) * 0.5)
		_icon(st[0], x, iy, 1.0, st[2])
		x += 9.0 * s
		_text(st[1], x, y0 + roundf((h - _th()) * 0.5), st[2])
		x += maxf(_tw(st[1]), _tw("000")) + 6.0 * s

# --- top-centre wave plate

func _draw_wave_plate() -> void:
	var W: float = ctl.size.x
	var y0 := 5.0 * s
	var title := "第 %d 波" % G.wave
	var sub := ""
	var frac := -1.0
	if G.phase == G.PH_BUILD:
		if G.wave_timer > 0.4:
			sub = "下一波 %d" % int(ceil(G.wave_timer))
			frac = 1.0 - G.wave_timer / 6.5
		else:
			sub = "准备进攻"
		frac = clampf(frac, 0.0, 1.0)
	elif G.phase == G.PH_BATTLE:
		sub = "路上 %d 只" % (G.monsters.size() + G.queue.size())
	elif G.phase == G.PH_DEAD:
		sub = "水晶熄灭"
	elif G.phase == G.PH_CLEAR or G.phase == G.PH_CRUMBLE:
		sub = "防线守住了"
	else:
		sub = "兴起的土地"
	var icon_w := 10.0 * s
	var w := maxf(icon_w + 4.0 * s + _tw(title), maxf(_tw(sub), _tw("下一波 00"))) + pad * 2.0 + 10.0 * s
	var h := LH * 2.0 + pad * 2.0 + s
	var x := roundf(W * 0.5 - w * 0.5)
	var can_call: bool = G.phase == G.PH_BUILD and G.wave_timer > 0.4
	var b := _btn("wave", x, y0, w, h, func(): _call_wave(), can_call)
	var hot: bool = b["hot"]
	if can_call and hot:
		sub = "点击提前召唤"
	_plate(x, y0, w, h, {"bd": COL["bdHi"] if (hot or can_call) else COL["bd"], "bg": COL["bg2"] if hot else COL["bg"]})
	_icon("banner", x + pad, y0 + pad - s, 1.1, COL["amber"])
	_text(title, x + pad + icon_w, y0 + pad, COL["amber"])
	_text(sub, x + pad, y0 + pad + LH + s, COL["dim"])
	if frac >= 0.0:
		ctl.draw_rect(Rect2(x + 3.0 * s, y0 + h - 3.0 * s, w - 6.0 * s, s), Color(0.165, 0.149, 0.125))
		ctl.draw_rect(Rect2(x + 3.0 * s, y0 + h - 3.0 * s, (w - 6.0 * s) * frac, s), COL["amber"])

func _call_wave() -> void:
	if G.phase == G.PH_BUILD and G.wave_timer > 0.4:
		G.wave_timer = 0.0
		AU.play("ui", -8.0)

# --- top-right command plate

func _draw_cmd_plate() -> void:
	var W: float = ctl.size.x
	var y0 := 5.0 * s
	var you: bool = not G.auto
	var title := "你指挥" if you else "AI 指挥"
	var sub := "点击台座接管" if not you else "点击台座放下塔"
	var ic := "hand" if you else "helm"
	var icon_w := 10.0 * s
	var w := maxf(icon_w + 4.0 * s + _tw(title), _tw(sub)) + pad * 2.0 + 4.0 * s
	var h := LH * 2.0 + pad * 2.0 + s
	var x := H_ui_right(w)
	var b := _btn("cmd", x, y0, w, h, func(): G.set_auto(not G.auto), you)
	var hot: bool = b["hot"]
	_plate(x, y0, w, h, {"bd": COL["bdHi"] if (hot or you) else COL["bd"], "bg": COL["bg2"] if hot else COL["bg"]})
	_icon(ic, x + pad, y0 + pad - s, 1.0, COL["amber"] if you else COL["tx"])
	_text(title, x + pad + icon_w, y0 + pad, COL["amber"] if you else COL["tx"])
	_text(sub, x + pad, y0 + pad + LH + s, COL["dim"])

func H_ui_right(w: float) -> float:
	return ctl.size.x - w - 5.0 * s

# --- bottom controls

func _draw_buttons() -> void:
	var H: float = ctl.size.y
	var W: float = ctl.size.x
	var g3 := 3.0 * s
	var zb := LH + pad * 2.0 - s
	var yb := H - zb - 5.0 * s
	# left: pause, speed, sound
	var x := 5.0 * s
	var b := _btn("pause", x, yb, zb, zb, func(): G.set_paused(not G.paused), G.paused)
	_draw_pause_glyph(b["rect"])
	x += zb + g3
	b = _btn("speed", x, yb, zb, zb, func(): G.set_speed((int(G.speed) % 3) + 1), G.speed > 1.0)
	_text("%dx" % int(G.speed), b["rect"].position.x + zb * 0.5, yb + zb * 0.5 - _th() * 0.5, COL["amber"] if G.speed > 1.0 else COL["tx"], 1, 0.95)
	x += zb + g3
	b = _btn("sound", x, yb, zb, zb, func(): AU.toggle_mute(), not AU.muted)
	_icon("sound" if not AU.muted else "mute", b["rect"].position.x + zb * 0.5 - 3.5 * s, yb + zb * 0.5 - 4.0 * s, 1.0, COL["tx"])
	# right: zoom out / in
	var xr := W - 5.0 * s - zb
	b = _btn("zin", xr, yb, zb, zb, func(): _zoom(1.0), false)
	_text("+", b["rect"].position.x + zb * 0.5, yb + zb * 0.5 - _th() * 0.62, COL["tx"], 1, 1.15)
	xr -= zb + g3
	b = _btn("zout", xr, yb, zb, zb, func(): _zoom(-1.0), false)
	_text("-", b["rect"].position.x + zb * 0.5, yb + zb * 0.5 - _th() * 0.55, COL["tx"], 1, 1.15)
	# hotkey hint line
	if hinted < 22.0 and G.phase != G.PH_DEAD:
		var hint := "1-4 选塔 · 点台座建造 · 空格暂停 · TAB 托管"
		var w := _tw(hint) + pad * 2.0
		var hh := LH + pad * 2.0 - s
		var hx := roundf(W * 0.5 - w * 0.5)
		var hy := yb - g3 - hh
		_plate(hx, hy, w, hh)
		_text(hint, W * 0.5, hy + pad, COL["dim"], 1)

func _draw_pause_glyph(r: Rect2) -> void:
	var u: float = s
	var c := COL["tx"]
	if G.paused:
		ctl.draw_rect(Rect2(r.position.x + r.size.x * 0.42 - u, r.position.y + r.size.y * 0.34, u * 1.2, r.size.y * 0.32), c)
		ctl.draw_rect(Rect2(r.position.x + r.size.x * 0.42 - u, r.position.y + r.size.y * 0.34, r.size.y * 0.1, r.size.y * 0.32), c)
		ctl.draw_rect(Rect2(r.position.x + r.size.x * 0.42 + u * 0.8, r.position.y + r.size.y * 0.34, u * 1.2, r.size.y * 0.32), c)
	else:
		ctl.draw_rect(Rect2(r.position.x + r.size.x * 0.42, r.position.y + r.size.y * 0.34, u * 1.1, r.size.y * 0.32), c)
		ctl.draw_rect(Rect2(r.position.x + r.size.x * 0.42 + u * 2.4, r.position.y + r.size.y * 0.34, u * 1.1, r.size.y * 0.32), c)

func _zoom(dir: float) -> void:
	if G.cam != null and G.cam.has_method("zoom_step"):
		G.cam.zoom_step(int(dir))

# --- contextual pad menu

func _draw_pad_menu() -> void:
	if G.phase != G.PH_BUILD and G.phase != G.PH_BATTLE:
		return
	if G.selected_pad < 0 or G.layout == null:
		return
	var pd: Dictionary = G.layout.pads[G.selected_pad]
	var wp: Vector3 = pd["pos"]
	var sp: Vector2 = G.cam.unproject_position(wp + Vector3(0, 1.15, 0)) * G.view_scale
	var tw = G.selected_tower
	if tw == null:
		_menu_build(sp)
	else:
		_menu_tower(sp, tw)

func _menu_place(sp: Vector2, w: float, h: float, mv := 30.0) -> Vector2:
	var W: float = ctl.size.x
	var H: float = ctl.size.y
	var x := clampf(sp.x - w * 0.5, 4.0 * s, W - w - 4.0 * s)
	var y := sp.y - h - 7.0 * s
	if y < 90.0 * s:
		y = sp.y + mv * s
	y = clampf(y, 12.0 * s, H - h - 96.0 * s)
	return Vector2(roundf(x), roundf(y))

func _menu_build(sp: Vector2) -> void:
	var kinds: Array = TD.KINDS
	var bwid := 31.0 * s
	var bh := 34.0 * s
	var gapb := 3.0 * s
	var rowW := 4.0 * bwid + 3.0 * gapb
	var textW := _tw("点击台座建造")
	var lines: Array = []
	for k in kinds:
		var d: Dictionary = TD.TOWER[k]
		textW = maxf(textW, _tw("%s  %s" % [d["name"], d["desc"][0]]))
		textW = maxf(textW, _tw(d["desc"][1]))
	var w := maxf(rowW, textW) + pad * 2.0
	var h := pad * 2.0 + LH + 4.0 * s + bh + 6.0 * s + LH * 2.0 + 6.0 * s
	var o := _menu_place(sp, w, h)
	var x := o.x
	var y := o.y
	hud_rects.append(Rect2(x, y, w, h))
	_plate(x, y, w, h)
	_text("建造防御塔", x + pad, y + pad, COL["amber"])
	var bx0 := x + roundf((w - rowW) * 0.5)
	var by := y + pad + LH + 3.0 * s
	var lit := ""
	for i in kinds.size():
		var kind: String = kinds[i]
		var d: Dictionary = TD.TOWER[kind]
		var can: bool = G.gold >= int(d["cost"][0])
		var bx: float = bx0 + i * (bwid + gapb)
		var b := _btn("k" + kind, bx, by, bwid, bh, func(): _pick_kind(kind), G.shop_kind == kind)
		var r: Rect2 = b["rect"]
		var ic: String = String(TOWER_ICON.get(kind, "star"))
		_icon(ic, r.position.x + roundf((bwid - 7.0 * s) * 0.5), r.position.y + 6.0 * s, 1.0, Color(1, 1, 1, 1.0 if can else 0.4))
		_text(str(i + 1), r.position.x + 3.0 * s, r.position.y + 1.5 * s, COL["dim"], 0, 0.8)
		var cost := str(int(d["cost"][0]))
		var cw := 9.0 * s + _tw(cost)
		var cx := r.position.x + roundf((bwid - cw) * 0.5)
		_icon("coin", cx, r.position.y + bh - LH - 3.0 * s, 0.85, COL["amber"] if can else Color(1, 1, 1, 0.4))
		_text(cost, cx + 9.0 * s, r.position.y + bh - LH - 2.0 * s, COL["amber"] if can else COL["red"], 0, 0.95)
		if b["hot"]:
			lit = kind
	var show: String = lit if lit != "" else G.shop_kind
	var d2: Dictionary = TD.TOWER[show]
	var ty := by + bh + 4.0 * s
	_text(d2["name"], x + pad, ty, COL["tx"])
	_text(d2["desc"][0], x + pad, ty + LH, COL["dim"])
	_text(d2["desc"][1], x + pad, ty + LH * 2.0, COL["dim"])

func _pick_kind(kind: String) -> void:
	G.shop_kind = kind
	if G.selected_pad >= 0 and G.tower_at_pad(G.selected_pad) == null:
		if G.try_build(G.selected_pad, kind):
			AU.play("build", -4.0)
			return
		deny_t = 1.0
		_on_toast("金币不足")
	AU.play("ui", -10.0)

func _menu_tower(sp: Vector2, tw) -> void:
	var lvl: int = tw.level
	var d: Dictionary = TD.TOWER[tw.kind]
	var maxed: bool = lvl >= 2
	var upc: int = 0 if maxed else int(d["cost"][lvl + 1])
	var can: bool = not maxed and G.gold >= upc and tw.active
	var refund := int(roundf(float(tw.spent) * 0.6))
	var ul := "已达满级" if maxed else "升级 %d" % upc
	var sl := "出售 %d" % refund
	var st := ""
	if tw.kind == "guard":
		st = "兵力 %d × %d 生命" % [int(d["n"][lvl]), int(d["hp"][lvl])]
	else:
		st = "伤害 %.0f  射程 %.1f" % [float(d["dmg"][lvl]), float(d["range"][lvl])]
	var nx := ""
	if maxed:
		nx = "击杀 %d" % int(tw.kills)
	elif tw.kind == "guard":
		nx = "下一级 兵力 %d × %d" % [int(d["n"][lvl + 1]), int(d["hp"][lvl + 1])]
	else:
		nx = "下一级 %.0f / %.1f" % [float(d["dmg"][lvl + 1]), float(d["range"][lvl + 1])]
	var btw := maxf(_tw(ul), _tw(sl)) + 17.0 * s
	var bw := btw * 2.0 + 3.0 * s
	var bh2 := 16.0 * s
	var h := pad * 2.0 + LH * 3.0 + 8.0 * s + bh2 + 4.0 * s
	var w := maxf(bw, maxf(_tw(d["name"]) + 26.0 * s, maxf(_tw(st), _tw(nx)))) + pad * 2.0 + 4.0 * s
	var o := _menu_place(sp, w, h)
	var x := o.x
	var y := o.y
	hud_rects.append(Rect2(x, y, w, h))
	_plate(x, y, w, h)
	_text(d["name"], x + pad, y + pad, COL["amber"])
	for i in 3:
		if i <= lvl:
			_icon("star", x + w - pad - (3 - i) * 7.0 * s, y + pad - s, 0.9, COL["amber"])
		else:
			_icon("starE", x + w - pad - (3 - i) * 7.0 * s, y + pad - s, 0.9, Color(1, 1, 1, 0.22))
	_text(st, x + pad, y + pad + LH + s, COL["tx"])
	_text(nx, x + pad, y + pad + LH * 2.0 + 2.0 * s, COL["dim"] if maxed else COL["ok"])
	var by := y + pad + LH * 3.0 + 8.0 * s
	var bh := bh2
	var bwf := floorf((w - pad * 2.0 - 3.0 * s) * 0.5)
	var b := _btn("up", x + pad, by, bwf, bh, func(): _upgrade(tw), can)
	_icon("up", b["rect"].position.x + 4.0 * s, by + roundf((bh - 8.0 * s) * 0.5), 0.9, Color(1, 1, 1, 0.9 if can else 0.35))
	_text(ul, b["rect"].position.x + 12.0 * s, by + bh * 0.5 - _th() * 0.45, COL["tx"] if can else (COL["dim"] if maxed else COL["red"]), 0, 0.95)
	b = _btn("sell", x + pad + bwf + 3.0 * s, by, bwf, bh, func(): _sell(tw), false)
	_icon("coin", b["rect"].position.x + 4.0 * s, by + roundf((bh - 8.0 * s) * 0.5), 0.85, COL["amber"])
	_text(sl, b["rect"].position.x + 12.0 * s, by + bh * 0.5 - _th() * 0.45, COL["tx"], 0, 0.95)

func _upgrade(tw) -> void:
	if G.try_upgrade(tw):
		AU.play("build", -6.0)
	else:
		deny_t = 1.0
		_on_toast("金币不足")

func _sell(tw) -> void:
	G.try_sell(tw)
	AU.play("coin", -6.0)

# --- banners / title / bars

func _draw_banner() -> void:
	if msg_dur <= 0.0 or msg_t > msg_dur:
		return
	var a: float = clampf(minf(msg_t * 3.0, (msg_dur - msg_t) * 2.0), 0.0, 1.0)
	var W: float = ctl.size.x
	var sc := 1.45 if msg_big else 1.0
	var w := maxf(_tw(msg_text) * sc, _tw(msg_sub)) + pad * 4.0
	var h := LH * sc + LH + pad * 2.0 + 2.0 * s
	var y := 46.0 * s
	var x := roundf(W * 0.5 - w * 0.5)
	_plate_alpha(x, y, w, h, a, COL["ember"] if msg_big else COL["bdHi"])
	_text_alpha(msg_text, W * 0.5, y + pad, Color(1.0, 0.851, 0.659) if msg_big else COL["tx"], a, 1, sc)
	_text_alpha(msg_sub, W * 0.5, y + pad + LH * sc + s, COL["dim"], a, 1, 1.0)

func _plate_alpha(x: float, y: float, w: float, h: float, a: float, bd: Color) -> void:
	var old_bd: Color = COL["bd"]
	_plate(x, y, w, h, {"bd": Color(bd.r, bd.g, bd.b, bd.a * a), "bg": Color(COL["bg"].r, COL["bg"].g, COL["bg"].b, COL["bg"].a * a)})

func _text_alpha(str: String, x: float, y: float, col: Color, a: float, align: int, sc: float) -> void:
	_text(str, x, y, Color(col.r, col.g, col.b, a), align, sc)

func _draw_toasts() -> void:
	var H: float = ctl.size.y
	var y := H - 5.0 * s - (LH + pad * 2.0 - s) - 5.0 * s
	for i in toasts.size():
		var tt: Dictionary = toasts[i]
		var a: float = clampf(minf(tt["t"] * 6.0, (tt["dur"] - tt["t"]) * 3.0), 0.0, 1.0)
		var w := _tw(tt["text"]) + pad * 2.0
		var h := LH + pad * 2.0 - s
		_plate_alpha(roundf(ctl.size.x * 0.5 - w * 0.5), y - i * (h + 2.0 * s), w, h, a, COL["bdHi"])
		_text_alpha(tt["text"], ctl.size.x * 0.5, y - i * (h + 2.0 * s) + pad, COL["tx"], a, 1, 1.0)

func _draw_title() -> void:
	if title_t > 9.0:
		return
	var a: float = clampf(minf((title_t - 0.4) * 1.5, (8.8 - title_t) * 1.2), 0.0, 1.0)
	if a <= 0.02:
		return
	var W: float = ctl.size.x
	var H: float = ctl.size.y
	var name := "守卫光之城"
	var sub: String = String(G.biome.get("name", "灰烬隘口")) + " · 第 %d 层" % (G.level + 1)
	var big := 2.4
	var w := maxf(_tw(name) * big, _tw(sub)) + pad * 5.0
	var h := LH * big + LH + pad * 2.0 + 3.0 * s
	var y: float = H - 96.0 * s - h
	var x := roundf(W * 0.5 - w * 0.5)
	_plate_alpha(x, y, w, h, a, COL["bdHi"])
	_text_alpha(name, W * 0.5, y + pad, Color(1.0, 0.851, 0.659), a, 1, big)
	_text_alpha(sub, W * 0.5, y + pad + LH * big + s, COL["dim"], a, 1, 1.0)

func _draw_monster_bars() -> void:
	if G.layout == null or G.monsters.is_empty():
		return
	var pix: float = maxf(1.0, roundf(s * 0.7))
	for m in G.monsters:
		if m.dead or m.node == null or not is_instance_valid(m.node):
			continue
		var f: float = m.hp_frac()
		if f >= 0.999:
			continue
		var p: Vector3 = m.node.global_position + Vector3(0, float(m.def.get("hitH", 1.4)) + 0.35, 0)
		var sp: Vector2 = G.cam.unproject_position(p) * G.view_scale
		var w: float = (60.0 if m.def.get("boss", false) else 15.0) * pix
		var h: float = (3.0 if m.def.get("boss", false) else 1.6) * pix
		var x := roundf(sp.x - w * 0.5)
		var y := roundf(sp.y)
		ctl.draw_rect(Rect2(x - pix, y - pix, w + 2.0 * pix, h + 2.0 * pix), COL["dark"])
		var col := Color(0.851, 0.631, 0.235) if f > 0.5 else (Color(0.878, 0.463, 0.173) if f > 0.25 else Color(0.878, 0.290, 0.196))
		ctl.draw_rect(Rect2(x, y, maxf(pix, roundf(w * f)), h), col)
		if m.def.get("boss", false):
			_text(String(m.def.get("name", "")), sp.x, y - 3.0 * pix - 2.0 * s, COL["tx"], 1, 0.95)

func _draw_defeat() -> void:
	var H: float = ctl.size.y
	var W: float = ctl.size.x
	ctl.draw_rect(Rect2(0, 0, W, H), Color(0.016, 0.02, 0.03, 0.74))
	var t := "防线失守"
	var sub := "第 %d 波被突破 · 水晶熄灭" % G.wave
	var big := 2.6
	var w := maxf(_tw(t) * big, _tw(sub)) + pad * 5.0
	var h := LH * big + LH + pad * 2.0 + 46.0 * s
	var x := roundf(W * 0.5 - w * 0.5)
	var y := roundf(H * 0.5 - h * 0.5)
	_plate(x, y, w, h, {"bd": COL["ember"]})
	_text(t, W * 0.5, y + pad + 4.0 * s, Color(1.0, 0.851, 0.659), 1, big)
	_text(sub, W * 0.5, y + pad + LH * big + 6.0 * s, COL["dim"], 1, 1.0)
	var bw := 200.0
	var bh := 34.0 * 0.9
	var b := _btn("restart", roundf(W * 0.5 - bw * 0.5), y + h - bh - pad, bw, bh, func(): _restart(), false)
	_text("新的战役", W * 0.5, b["rect"].position.y + bh * 0.5 - _th() * 0.5, COL["amber"], 1, 1.0)

func _restart() -> void:
	G.new_game(randi())
	title_t = 0.0
