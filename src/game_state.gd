extends Node
## Game state singleton: biomes, waves, monsters, towers, economy and the
## commander AI. Visuals live under Main; this owns only the numbers.

const U := preload("res://src/util.gd")
const RNGSCRIPT := preload("res://src/rng.gd")
const LayoutScript := preload("res://src/layout.gd")
const CxWorldScript := preload("res://src/cx_world.gd")
const Biomes := preload("res://src/biomes.gd")
const TD := preload("res://src/towers_data.gd")
const MD := preload("res://src/monsters_data.gd")
const BoardScript := preload("res://src/board.gd")
const MonsterC := preload("res://src/monster.gd")
const TowerC := preload("res://src/tower.gd")
const FootmanC := preload("res://src/footman.gd")
const RigsT := preload("res://src/rigs_towers.gd")
const RigsM := preload("res://src/rigs_monsters.gd")
const FxC := preload("res://src/fx.gd")

signal state_changed
signal wave_started(n: int)

signal banner(text: String, sub: String)
signal toast(text: String)

enum { PH_BOOT, PH_BUILD, PH_BATTLE, PH_CLEAR, PH_CRUMBLE, PH_RISE, PH_DEAD }

var view_px := Vector2(720, 450)
var view_scale := Vector2(2, 2)
var world: Node
var board_root: Node3D
var towers_root: Node3D
var mobs_root: Node3D
var fx_root: Node3D
var cam: Camera3D

var board: Node3D
var layout   ## WarLayout (procedural) or CxWorld (measured; CxMode.measured())
var biome: Dictionary
var fx
var rng: WarRng

var level := 0
var wave := 1
var lives := 20
var max_lives := 20
var gold := 300
var press := 1.0
var phase: int = PH_BOOT
var phase_t := 0.0
var speed := 1.0
var paused := false
var auto := true
var clock := 0.0

var towers: Array = []
var monsters: Array = []
var footmen: Array = []
var queue: Array = []
var queue_t := 0.0
var hp_mul := 1.0
var bounty_mul := 1.0
var dmg_mul := 1.0
var wave_total := 0
var wave_done := 0

var selected_pad := -1
var selected_tower: WarTower = null
var shop_kind := "archer"
var ai_t := 0.0
var wave_timer := 0.0
var kills := 0
var leaked := 0

var _monster_rng: WarRng

func attach(p_world: Node, p_board_root: Node3D, p_towers_root: Node3D, p_mobs_root: Node3D, p_fx_root: Node3D, p_cam: Camera3D) -> void:
	world = p_world
	board_root = p_board_root
	towers_root = p_towers_root
	mobs_root = p_mobs_root
	fx_root = p_fx_root
	cam = p_cam
	fx = FxC.new()
	fx.setup(fx_root)
	rng = RNGSCRIPT.new(20260605)
	_monster_rng = RNGSCRIPT.new(991)

func new_game(seed_value := 0) -> void:
	var sd := seed_value if seed_value != 0 else int(Time.get_unix_time_from_system() * 1000.0) & 0x7FFFFFFF
	rng = RNGSCRIPT.new(sd)
	level = 0
	wave = 1
	lives = 20
	max_lives = 20
	gold = 300
	press = 1.0
	clock = 0.0
	kills = 0
	leaked = 0
	speed = 1.0
	paused = false
	_clear_units()
	_build_level()
	phase = PH_BUILD
	phase_t = 0.0
	wave_timer = 9.0
	banner.emit(biome["name"], "5 波来袭 · 先筑防线")
	emit_signal("state_changed")

func _clear_units() -> void:
	for m in monsters:
		if is_instance_valid(m.node):
			m.node.queue_free()
	for t in towers:
		if is_instance_valid(t.node):
			t.node.queue_free()
	for f in footmen:
		if is_instance_valid(f.node):
			f.node.queue_free()
	monsters.clear()
	towers.clear()
	footmen.clear()
	queue.clear()
	selected_pad = -1
	selected_tower = null

func _build_level() -> void:
	biome = Biomes.get_biome(level)
	var lseed := int(rng.next() * 100000.0) + level * 7919 + 11
	# the measured world is the default now (CxMode); `--procedural` restores the old board
	if CxMode.measured():
		# A.1: pass the **game** seed (CxField.build seeds `seed*9176+11` itself);
		# `1235 + level` was the reference's boardSeed and built a different board.
		layout = CxWorldScript.new(CxMode.board_seed(level), biome)
	else:
		layout = LayoutScript.new(lseed, biome)
	if board != null and is_instance_valid(board):
		board.clear()
		board.queue_free()
	board = BoardScript.new()
	board.name = "Board%d" % level
	board_root.add_child(board)
	board.build(layout, biome, level)

func kill_board_only() -> void:
	if board != null and is_instance_valid(board):
		board.clear()
		board.queue_free()
		board = null

# ---------------------------------------------------------------- economy ----

func set_paused(v: bool) -> void:
	paused = v
	emit_signal("state_changed")

func set_speed(v: int) -> void:
	speed = float(clampi(v, 1, 3))
	emit_signal("state_changed")

func set_auto(v: bool) -> void:
	auto = v
	emit_signal("state_changed")

func can_build(kind: String) -> bool:
	return gold >= int(TD.TOWER[kind]["cost"][0])

func try_build(pad_index: int, kind: String, quiet := false) -> bool:
	if pad_index < 0 or pad_index >= layout.pads.size():
		return false
	if layout.pads[pad_index]["used"]:
		return false
	var cost := int(TD.TOWER[kind]["cost"][0])
	if gold < cost:
		if not quiet:
			toast.emit("金币不足")
		return false
	gold -= cost
	layout.pads[pad_index]["used"] = true
	var t = TowerC.new()
	t.kind = kind
	t.level = 1
	t.pad = pad_index
	t.spent = cost
	t.pos = layout.pads[pad_index]["pos"]
	t.build = 0.0
	t.node = RigsT.make(kind, 1, board.col)
	t.node.position = t.pos
	towers_root.add_child(t.node)
	towers.append(t)
	fx.puff(t.pos + Vector3(0, 0.3, 0), board.col["stoneL"], 8, 1.0, 1.0)
	fx.ring(t.pos + Vector3(0, 0.2, 0), Color(0.55, 0.8, 1.0), 1.1, 0.5)
	emit_signal("state_changed")
	return true

func try_upgrade(t) -> bool:
	if t == null:
		return false
	if t.level >= 3:
		return false
	var cost: int = t.upgrade_cost()
	if gold < cost:
		toast.emit("金币不足")
		return false
	gold -= cost
	t.spent += cost
	t.level += 1
	var old = t.node
	var nl = RigsT.make(t.kind, t.level, board.col)
	nl.position = t.pos
	nl.build_p = 0.55
	towers_root.add_child(nl)
	nl.tick(0.0, 0.55, 0.0, false)
	t.node = nl
	if is_instance_valid(old):
		old.queue_free()
	fx.puff(t.pos + Vector3(0, 1.0, 0), board.col["stoneL"], 10, 1.1, 1.2)
	fx.ring(t.pos + Vector3(0, 0.3, 0), Color(1.0, 0.85, 0.4), 1.3, 0.55)
	if t.kind == "guard":
		_spawn_footmen(t)
	emit_signal("state_changed")
	return true

func try_sell(t) -> bool:
	if t == null:
		return false
	var refund := int(round(float(t.spent) * 0.6))
	gold += refund
	layout.pads[t.pad]["used"] = false
	_remove_tower(t)
	fx.puff(t.pos + Vector3(0, 0.5, 0), board.col["stoneD"], 8, 1.0, 0.8)
	fx.floater(t.pos + Vector3(0, 1.4, 0), "+%d" % refund, Color(1.0, 0.85, 0.3))
	selected_tower = null
	emit_signal("state_changed")
	return true

func _remove_tower(t) -> void:
	for f in t.footmen:
		if is_instance_valid(f.node):
			f.node.queue_free()
		footmen.erase(f)
	t.footmen.clear()
	if is_instance_valid(t.node):
		t.node.queue_free()
	towers.erase(t)

# ---------------------------------------------------------------- monsters ----

func _monster_tint(type: String) -> Color:
	var tints: Dictionary = biome.get("tints", {})
	return tints.get(type, Color(1, 1, 1))

func spawn_monster(type: String, hp_scale := 1.0, at_s := 0.0) -> WarMonster:
	var def: Dictionary = MD.MON[type]
	var m = MonsterC.new()
	m.type = type
	m.def = def
	m.max_hp = float(def["hp"]) * hp_mul * hp_scale
	m.hp = m.max_hp
	m.speed = float(def["spd"]) * (1.0 + 0.022 * float(wave - 1) + 0.05 * float(level))
	m.flying = def.get("fly", false)
	m.s = at_s
	m.lat = _monster_rng.range(-0.5, 0.5)
	m.lat_goal = m.lat
	if m.flying and def.has("alt"):
		var alt: Array = def["alt"]
		m.alt = _monster_rng.range(float(alt[0]), float(alt[1]))
	m.tint = _monster_tint(type)
	m.node = RigsM.make(type, def, m.tint, board.col)
	mobs_root.add_child(m.node)
	m.node.position = _monster_world(m)
	monsters.append(m)
	return m

func _monster_world(m) -> Vector3:
	var p: Vector2 = layout.offset_point(m.s, m.lat)
	var y: float = layout.height(p.x, p.y)
	if m.flying:
		var end_blend := U.smooth(layout.length - 8.0, layout.length - 1.0, m.s)
		y += m.alt * (1.0 - end_blend)
	if m.dead:
		y -= m.dying * 2.2
	m.path_prog = m.s / maxf(layout.length, 0.01)
	return Vector3(p.x, y, p.y)

func _hurt(m, amount: float, col: Color, src := "hit") -> void:
	if m == null or m.dead:
		return
	var dmg := amount
	if m.def.has("armor"):
		dmg *= (1.0 - float(m.def["armor"]))
	m.hp -= dmg
	m.hit_t = 0.0
	if is_instance_valid(m.node):
		m.node.hurt = 1.0
	var pos: Vector3 = m.node.global_position + Vector3(0, m.def.get("hitH", 0.6) * 0.5, 0)
	fx.spark(pos, col, 3, 0.8)
	fx.floater(pos + Vector3(0, 0.2, 0), str(int(round(dmg))), Color(1, 1, 1, 0.9))
	if m.hp <= 0.0:
		_kill(m)

func _kill(m) -> void:
	if m.dead:
		return
	m.dead = true
	m.dying = 0.42
	m.dead_t = 0.0
	kills += 1
	wave_done += 1
	var def: Dictionary = m.def
	var bounty := int(round(float(def["bounty"]) * bounty_mul))
	gold += bounty
	fx.floater(m.node.global_position + Vector3(0, 1.0, 0), "+%d" % bounty, Color(1.0, 0.86, 0.35))
	var pos: Vector3 = m.node.global_position
	match def.get("death", "flesh"):
		"bones":
			fx.spark(pos + Vector3(0, 0.5, 0), Color(0.92, 0.88, 0.76), 8, 1.0)
		"goo":
			fx.puff(pos + Vector3(0, 0.3, 0), Color(0.35, 0.72, 0.3), 7, 1.0, -0.4)
		"bat", "wisp":
			fx.puff(pos, Color(0.55, 0.35, 0.7), 6, 0.7, 0.2)
		"rock":
			fx.spark(pos + Vector3(0, 0.6, 0), Color(0.55, 0.55, 0.6), 10, 1.2)
		"ghost":
			fx.puff(pos + Vector3(0, 0.8, 0), Color(0.45, 0.6, 1.0), 8, 1.0, 0.6)
		_:
			fx.puff(pos + Vector3(0, 0.4, 0), Color(0.5, 0.14, 0.12), 6, 1.0, 0.2)
	if def.has("split"):
		var sp: Array = def["split"]
		var n := int(sp[1])
		for i in n:
			var child = spawn_monster(sp[0], 1.0, maxf(m.s - 0.35 + 0.25 * float(i), 0.0))
			child.lat = m.lat + (float(i) - float(n - 1) * 0.5) * 0.35
	if def.has("explode"):
		var ex: Dictionary = def["explode"]
		var r := float(ex["r"])
		var pos2: Vector3 = m.node.global_position
		fx.puff(pos2 + Vector3(0, 0.4, 0), Color(1.0, 0.6, 0.2), 12, 2.0, 1.4)
		fx.ring(pos2, Color(1.0, 0.6, 0.2), r, 0.5)
		fx.spark(pos2 + Vector3(0, 0.4, 0), Color(1.0, 0.75, 0.3), 12, 2.0)
		for other in monsters:
			if other != m and not other.dead and other.node.global_position.distance_to(pos2) <= r:
				_hurt(other, float(ex["dmg"]), Color(1.0, 0.6, 0.2))
		for f in footmen:
			if not f.dead and f.node.global_position.distance_to(pos2) <= r:
				f.hp -= float(ex["men"])
				fx.floater(f.node.global_position + Vector3(0, 1.0, 0), str(int(ex["men"])), Color(1.0, 0.55, 0.35))
	if def.has("boss"):
		_gold_bonus(60)
		fx.floater(pos + Vector3(0, 2.2, 0), "首领被击杀", Color(1.0, 0.85, 0.4), true)
	emit_signal("state_changed")

func _gold_bonus(n: int) -> void:
	gold += n

func _leak(m) -> void:
	m.dead = true
	m.dying = 0.0
	var loss := int(m.def["lives"])
	lives -= loss
	leaked += 1
	wave_done += 1
	fx.floater(layout.beacon + Vector3(0, 2.2, 0), "-%d" % loss, Color(1.0, 0.3, 0.25), true)
	fx.puff(layout.beacon + Vector3(0, 1.2, 0), Color(1.0, 0.35, 0.3), 10, 1.4, 1.0)
	if lives <= 0:
		lives = 0
		_game_over()
	emit_signal("state_changed")

func _game_over() -> void:
	phase = PH_DEAD
	phase_t = 0.0
	kill_board_only()

# ------------------------------------------------------------------ waves ----

func _wave_weight(type: String, k: int) -> float:
	var row: Array = MD.ROSTER[type]
	if k < int(row[4]):
		return 0.0
	var w := float(row[5])
	var mobs: Dictionary = biome.get("mobs", {})
	w *= float(mobs.get(type, 1.0))
	var early: Dictionary = biome.get("early", {})
	if early.has(type) and k <= int(early[type]):
		w *= 3.0
	return maxf(w, 0.0)

func build_wave(k: int) -> Array:
	var lv := float(level + 1)
	hp_mul = (1.0 + 0.19 * float(k - 1)) * (1.0 + 0.3 * float(level))
	var budget := (44.0 + 34.0 * float(k - 1)) * lv * press
	var out: Array = []
	var is_boss := (k % 5 == 0)
	var guard := 0
	while budget > 1.0 and out.size() < 6 and guard < 60:
		guard += 1
		var total := 0.0
		for type in MD.ROSTER.keys():
			total += _wave_weight(type, k)
		if total <= 0.0:
			break
		var pick: float = _monster_rng.range(0.0, total)
		var chosen := ""
		for type in MD.ROSTER.keys():
			pick -= _wave_weight(type, k)
			if pick <= 0.0:
				chosen = type
				break
		if chosen == "":
			break
		var row: Array = MD.ROSTER[chosen]
		var cost := float(row[0])
		var mn := int(row[1])
		var mx := int(row[2])
		var aff: float = budget * _monster_rng.range(0.25, 0.5)
		var n := int(clampf(round(aff / maxf(cost, 0.5)), mn, mx))
		budget -= cost * float(n)
		out.append({"type": chosen, "n": n, "gap": float(row[3]), "delay": _monster_rng.range(0.5, 1.4)})
	if is_boss:
		var bosses: Array = biome.get("boss", ["giant"])
		var btype: String = bosses[_monster_rng.rint(0, bosses.size() - 1)]
		out.append({"type": btype, "n": 1, "gap": 1.0, "delay": 1.2, "boss": true,
			"hp": 1.0 + 0.4 * float(level)})
		hp_mul = (1.0 + 0.13 * float(k - 1)) * (1.0 + 0.27 * float(level))
	return out

func start_wave() -> void:
	if phase != PH_BUILD and phase != PH_BOOT:
		return
	phase = PH_BATTLE
	phase_t = 0.0
	queue = build_wave(wave)
	queue_t = 0.0
	wave_total = 0
	wave_done = 0
	for g in queue:
		wave_total += int(g["n"])
	var boss := false
	for g in queue:
		if g.get("boss", false):
			boss = true
	banner.emit("第 %d 波" % wave, "首领来袭！" if boss else _wave_flavour())

func _wave_flavour() -> String:
	var lines := ["它们冲着水晶而来。", "守住这条路。", "加强两翼。", "弓已上弦。",
		"今夜很长。"]
	return lines[int(clock) % lines.size()]

func _tick_spawns(dt: float) -> void:
	if queue.is_empty():
		return
	var g: Dictionary = queue[0]
	g["delay"] = float(g["delay"]) - dt
	if float(g["delay"]) > 0.0:
		return
	g["gap"] = float(g["gap"]) - dt
	if float(g["gap"]) > 0.0:
		return
	var hp_scale := float(g.get("hp", 1.0))
	spawn_monster(g["type"], hp_scale)
	g["n"] = int(g["n"]) - 1
	g["gap"] = 0.0
	if int(g["gap"]) == 0:
		g["gap"] = _group_gap(g)
	if int(g["n"]) <= 0:
		queue.remove_at(0)

func _group_gap(g: Dictionary) -> float:
	var row: Array = MD.ROSTER.get(g["type"], [0, 1, 1, 0.5])
	return maxf(float(row[3]), 0.14)

# ------------------------------------------------------------------ update ----

func _process(delta: float) -> void:
	if paused:
		return
	var sdt := delta * speed
	clock += sdt
	phase_t += sdt
	if board != null and is_instance_valid(board):
		board.pulse_beacon(clock, float(lives) / float(max_lives))
	match phase:
		PH_BUILD:
			wave_timer -= sdt
			ai_t -= sdt
			if ai_t <= 0.0:
				ai_t = 0.45
				_ai_think()
			_tick_towers(sdt)
			_tick_monsters(sdt)
			if wave_timer <= 0.0:
				start_wave()
		PH_BATTLE:
			_tick_spawns(sdt)
			ai_t -= sdt
			if ai_t <= 0.0:
				ai_t = 0.6
				_ai_think()
			_tick_towers(sdt)
			_tick_monsters(sdt)
			if queue.is_empty() and _living_monsters() == 0:
				_end_wave()
		PH_CLEAR:
			_tick_monsters(sdt)
			_tick_towers(sdt)
			if phase_t > 2.4:
				next_wave()
		PH_CRUMBLE:
			_tick_monsters(sdt)
			if phase_t > 1.9:
				phase = PH_RISE
				phase_t = 0.0
				_clear_units()
				level += 1
				lives = max_lives
				gold += 260 + 60 * level
				_build_level()
				banner.emit(biome["name"], "金币 %d · 新的道路" % gold)
		PH_RISE:
			if phase_t > 2.2:
				phase = PH_BUILD
				phase_t = 0.0
				wave = 1
				wave_timer = 10.0
				banner.emit("第 1 波", "守住这条新路")
		PH_DEAD:
			pass
	if fx != null:
		fx.tick(sdt)

func _living_monsters() -> int:
	var n := 0
	for m in monsters:
		if not m.dead:
			n += 1
	return n

func _end_wave() -> void:
	phase = PH_CLEAR
	phase_t = 0.0
	var bonus := 24 + 9 * wave + 10 * level
	gold += bonus
	if leaked == 0:
		press = minf(press * 1.17, 2.6)
		toast.emit("完美防守 · 压力上升")
	elif leaked >= 6:
		press = maxf(press * 0.8, 0.6)
	fx.floater(layout.beacon + Vector3(0, 2.6, 0), "+%d" % bonus, Color(1.0, 0.86, 0.35), true)
	leaked = 0
	emit_signal("state_changed")

func next_wave() -> void:
	if phase == PH_DEAD:
		return
	if wave >= 5:
		phase = PH_CRUMBLE
		phase_t = 0.0
		banner.emit("大地移位", "新的战场升起")
		return
	wave += 1
	phase = PH_BUILD
	phase_t = 0.0
	wave_timer = 8.0
	banner.emit("第 %d 波" % wave, "先建造，再坚守")
	emit_signal("state_changed")

# ------------------------------------------------------------------ towers ----

func _nearest_s(pos: Vector3) -> float:
	var best := 0.0
	var bd := 1e9
	var i := 0
	while i < layout.road.size():
		var d := Vector2(layout.road[i].x - pos.x, layout.road[i].y - pos.z).length_squared()
		if d < bd:
			bd = d
			best = layout.cum[i]
		i += 2
	return best

func _spawn_footmen(t) -> void:
	var def: Dictionary = TD.TOWER[t.kind]
	var n := int(def["n"][t.level - 1])
	var base_s := _nearest_s(t.pos)
	var hp := float(def["hp"][t.level - 1])
	for i in n:
		var f = FootmanC.new()
		f.tower = t
		f.max_hp = hp * (1.0 + 0.15 * float(level))
		f.hp = f.max_hp
		f.dmg = float(def["dmg"][t.level - 1]) * dmg_mul
		f.s = clampf(base_s + (float(i) - float(n - 1) * 0.5) * 0.85, 0.5, layout.length - 0.6)
		f.lat = (float(i) - float(n - 1) * 0.5) * 0.45
		f.node = RigsM.make_footman(t.level, Color(0.19, 0.30, 0.44))
		mobs_root.add_child(f.node)
		f.node.position = _unit_world(f.s, f.lat)
		footmen.append(f)
		t.footmen.append(f)

func _unit_world(s: float, lat: float) -> Vector3:
	var p: Vector2 = layout.offset_point(s, lat)
	return Vector3(p.x, layout.height(p.x, p.y) + 0.0, p.y)

func _tick_towers(dt: float) -> void:
	dmg_mul = 1.55 + 0.2 * float(level)
	for t in towers:
		if not is_instance_valid(t.node):
			continue
		if t.build < 1.0:
			t.build = minf(t.build + dt * 1.35, 1.0)
			t.node.tick(dt, t.build, 0.0, false)
			if t.build >= 1.0:
				t.active = true
				fx.puff(t.pos + Vector3(0, 0.6, 0), board.col["stoneL"], 6, 0.9, 0.8)
				if t.kind == "guard":
					_spawn_footmen(t)
			continue
		if t.stun > 0.0:
			t.stun -= dt
			t.node.tick(dt, t.build, t.node.aim, false)
			continue
		t.cd -= dt
		var target = _find_target(t)
		var aim := 0.0
		if target != null:
			var d: Vector3 = target.node.global_position - t.pos
			aim = atan2(d.x, d.z)
		t.node.tick(dt, t.build, aim, target != null)
		if target != null and t.cd <= 0.0:
			t.cd = t.rate_of()
			_fire(t, target)
		if t.cd < 0.0:
			t.cd = 0.0
		if t.kind == "guard":
			_tick_guard(t, dt)

func _find_target(t):
	var best = null
	var best_prog := -1.0
	var rng2: float = t.range_of()
	var minr: float = float(TD.TOWER[t.kind].get("minRange", 0.0))
	var air: bool = TD.TOWER[t.kind]["air"]
	var ground: bool = TD.TOWER[t.kind]["ground"]
	for m in monsters:
		if m.dead or m.faded:
			continue
		if m.flying and not air:
			continue
		if not m.flying and not ground:
			continue
		var p: Vector3 = m.node.global_position
		var d: float = Vector2(p.x - t.pos.x, p.z - t.pos.z).length()
		if d > rng2 or d < minr:
			continue
		if m.path_prog > best_prog:
			best_prog = m.path_prog
			best = m
	return best

func _fire(t, target) -> void:
	var kind: String = t.kind
	var dmg: float = t.dmg_of() * dmg_mul
	match kind:
		"archer":
			var n := int(TD.TOWER[kind]["n"][t.level - 1])
			var muzzle: Vector3 = t.pos + Vector3(0, 2.45, 0)
			for i in n:
				var a := TAU * float(i) / float(n)
				var from: Vector3 = muzzle + Vector3(cos(a) * 0.32, 0.0, sin(a) * 0.32)
				fx.arrow(from, target, func(_p, m):
					if m != null and not m.dead:
						_hurt(m, dmg, Color(1.0, 0.75, 0.35)))
			fx.spark(muzzle, Color(1.0, 0.8, 0.4), 2, 0.6)
		"bombard":
			var muzzle2: Vector3 = t.pos + Vector3(0, 1.05, 0)
			var dest: Vector3 = target.node.global_position
			fx.shell(muzzle2, dest, func(p, _m):
				_explode(p, float(TD.TOWER[kind]["splash"][t.level - 1]), dmg, t)
			, 0.72)
			fx.puff(muzzle2, Color(0.8, 0.75, 0.7), 4, 0.7, 1.0)
		"spire":
			var jumps := int(TD.TOWER[kind]["jumps"][t.level - 1])
			var slow_amt := float(TD.TOWER[kind]["slow"][t.level - 1])
			var slow_t := float(TD.TOWER[kind]["slowT"][t.level - 1])
			var from2: Vector3 = t.pos + Vector3(0, 3.0, 0)
			var cur = target
			var hit_list: Array = []
			var drop := 1.0
			for j in jumps:
				if cur == null or cur.dead:
					break
				var p2: Vector3 = cur.node.global_position + Vector3(0, 0.7, 0)
				fx.bolt(from2 if j == 0 else (hit_list[hit_list.size() - 1].node.global_position + Vector3(0, 0.7, 0)), p2, Color(0.55, 0.8, 1.0), 0.075)
				_hurt(cur, dmg * drop, Color(0.6, 0.85, 1.0))
				var resist := float(cur.def.get("slowRes", 0.0))
				cur.slow_amt = maxf(cur.slow_amt, slow_amt * (1.0 - resist))
				cur.slow_t = maxf(cur.slow_t, slow_t)
				hit_list.append(cur)
				drop *= 0.86
				var next = null
				var bd := 1e9
				for m in monsters:
					if m.dead or m.faded or hit_list.has(m):
						continue
					var dd: float = m.node.global_position.distance_to(p2)
					if dd < 5.0 and dd < bd:
						bd = dd
						next = m
				cur = next
			from2.y = from2.y

func _explode(p: Vector3, radius: float, dmg: float, t) -> void:
	fx.ring(Vector3(p.x, p.y - 0.2, p.z), Color(1.0, 0.62, 0.25), radius, 0.4)
	fx.puff(p, Color(1.0, 0.6, 0.24), 10, 1.6, 1.2)
	fx.spark(p, Color(1.0, 0.8, 0.4), 8, 1.5)
	for m in monsters:
		if m.dead or m.faded:
			continue
		var d: float = m.node.global_position.distance_to(p)
		if d <= radius:
			var fall := lerpf(1.0, 0.45, clampf(d / maxf(radius, 0.01), 0.0, 1.0))
			_hurt(m, dmg * fall, Color(1.0, 0.66, 0.3))
	_shake(0.18)

func _tick_guard(t, dt: float) -> void:
	if t.respawn_cd > 0.0:
		t.respawn_cd -= dt
		if t.respawn_cd <= 0.0:
			_spawn_footmen(t)
		return
	var alive := 0
	for f in t.footmen:
		if not f.dead:
			alive += 1
	if alive == 0:
		t.respawn_cd = 6.0

# --------------------------------------------------------------- monsters ----

func _tick_monsters(dt: float) -> void:
	for mm in monsters:
		mm.aura_boost = 0.0
	var i := monsters.size() - 1
	while i >= 0:
		var m = monsters[i]
		if is_instance_valid(m.node) == false:
			monsters.remove_at(i)
			i -= 1
			continue
		if m.dead:
			m.dying -= dt
			if m.dying <= 0.0:
				if is_instance_valid(m.node):
					m.node.queue_free()
				monsters.remove_at(i)
			else:
				var s2: float = maxf(m.dying / 0.42, 0.05)
				m.node.scale = Vector3(s2, s2, s2) * 1.0
				m.node.rotation.z = (1.0 - s2) * 0.9
			i -= 1
			continue
		m.t += dt
		m.hit_t += dt
		if m.slow_t > 0.0:
			m.slow_t -= dt
		_tick_monster_abilities(m, dt)
		var spd: float = m.cur_speed()
		if m.block != null and is_instance_valid(m.block):
			if m.block.dead:
				m.block = null
			else:
				spd = 0.0
				m.atk_t += dt
				if m.atk_t >= float(m.def.get("atkT", 1.0)):
					m.atk_t = 0.0
					_attack_footman(m, m.block)
		else:
			m.block = null
		# separation from neighbours
		var lat_push := 0.0
		for other in monsters:
			if other == m or other.dead:
				continue
			if absf(other.s - m.s) < 0.55 and absf(other.lat - m.lat) < 0.52:
				lat_push += signf(m.lat - other.lat) * 0.35
		m.lat_goal = clampf(m.lat_goal + lat_push * dt * 4.0, -1.0, 1.0)
		m.lat = U.damp(m.lat, m.lat_goal, 5.0, dt)
		m.s += spd * dt
		if not m.flying:
			_block_check(m)
		# wraith fading
		if m.def.has("ghost"):
			var gh: Array = m.def["ghost"]
			var cyc := float(gh[0]) + float(gh[1])
			var ph := fmod(m.t, cyc)
			m.faded = ph > float(gh[1])
			pass
		if m.s >= layout.length:
			_leak(m)
			monsters.remove_at(i)
			i -= 1
			continue
		var wp: Vector3 = _monster_world(m)
		m.node.position = wp
		var dir: Vector2 = layout.dir_at(minf(m.s, layout.length - 0.1))
		m.facing = atan2(dir.x, dir.y)
		m.node.rotation.y = U.ang_damp(m.node.rotation.y, m.facing, 8.0, dt)
		m.node.tick(dt, spd)
		i -= 1
	_tick_footmen(dt)

func _block_check(m) -> void:
	if m.def.has("slip") or m.flying:
		return
	for f in footmen:
		if f.dead:
			continue
		if absf(f.s - m.s) < 0.62 and absf(f.lat - m.lat) < 0.95:
			m.block = f
			return

func _tick_monster_abilities(m, dt: float) -> void:
	if m.def.has("summon"):
		var su: Dictionary = m.def["summon"]
		m.summon_t += dt
		if m.summon_t >= float(su["every"]):
			m.summon_t = 0.0
			var n := int(su["n"])
			for i in n:
				var child = spawn_monster(String(su["type"]), float(su["hp"]), maxf(m.s - 0.4 + float(i) * 0.3, 0.0))
				child.lat = clampf(m.lat + (float(i) - float(n - 1) * 0.5) * 0.4, -0.9, 0.9)
			fx.puff(m.node.global_position + Vector3(0, 0.6, 0), Color(0.6, 0.5, 1.0), 6, 1.0, 0.8)
	if m.def.has("stomp"):
		var st: Dictionary = m.def["stomp"]
		m.stomp_t += dt
		if m.stomp_t >= float(st["every"]):
			m.stomp_t = 0.0
			var r := float(st["r"])
			fx.ring(m.node.global_position, Color(0.6, 0.8, 1.0), r, 0.6)
			_shake(0.25)
			for t in towers:
				if t.pos.distance_to(m.node.global_position) <= r:
					t.stun = float(st["stun"])
	if m.def.has("aura"):
		var au: Array = m.def["aura"]
		var r2 := float(au[0])
		var boost := float(au[1])
		for other in monsters:
			if other == m or other.dead:
				continue
			if other.node.global_position.distance_to(m.node.global_position) <= r2:
				other.aura_boost = maxf(other.aura_boost, boost)
		m.aura_t += dt
	if m.def.has("regen"):
		if m.hit_t > 1.6 and m.hp < m.max_hp:
			m.hp = minf(m.hp + m.max_hp * float(m.def["regen"]) * dt, m.max_hp)

func _attack_footman(m, f) -> void:
	var dmg := float(m.def.get("dmg", 0.0)) * 1.0
	f.hp -= dmg
	f.swing = 1.0
	fx.spark(f.node.global_position + Vector3(0, 0.9, 0), Color(1.0, 0.4, 0.3), 3, 0.7)
	if is_instance_valid(m.node):
		m.node.attack = 1.0
	if f.hp <= 0.0:
		f.dead = true
		f.dead_t = 0.0
		fx.puff(f.node.global_position + Vector3(0, 0.4, 0), board.col["stoneD"], 6, 1.0, 0.4)

func _tick_footmen(dt: float) -> void:
	var i := footmen.size() - 1
	while i >= 0:
		var f = footmen[i]
		if not is_instance_valid(f.node):
			footmen.remove_at(i)
			i -= 1
			continue
		if f.dead:
			f.dead_t += dt
			var k := maxf(1.0 - f.dead_t / 0.4, 0.02)
			f.node.scale = Vector3(k, k, k)
			if f.dead_t > 0.4:
				if f.tower != null:
					f.tower.footmen.erase(f)
				f.node.queue_free()
				footmen.remove_at(i)
			i -= 1
			continue
		# choose a target
		var target = null
		var best := 1e9
		for m in monsters:
			if m.dead or m.faded:
				continue
			var d: float = absf(m.s - f.s)
			if d < 1.15 and d < best and absf(m.lat - f.lat) < 1.2:
				best = d
				target = m
		f.atk_t -= dt
		if target != null:
			f.facing = atan2(target.node.global_position.x - f.node.global_position.x, target.node.global_position.z - f.node.global_position.z)
			f.node.rotation.y = U.ang_damp(f.node.rotation.y, f.facing, 10.0, dt)
			if f.atk_t <= 0.0:
				f.atk_t = 1.8 - 0.2 * float(f.tower.level) if f.tower != null else 1.4
				f.swing = 1.0
				_hurt(target, f.dmg, Color(0.9, 0.9, 0.95))
				if is_instance_valid(f.node):
					f.node.attack = 1.0
		else:
			var ahead := clampf(f.s + 2.0, 0.0, layout.length - 0.5)
			var dir: Vector2 = layout.dir_at(ahead)
			f.node.rotation.y = U.ang_damp(f.node.rotation.y, atan2(dir.x, dir.y), 6.0, dt)
		f.node.tick(dt, 0.0)
		i -= 1

# --------------------------------------------------------------------- ai ----

func _ai_think() -> void:
	if not auto:
		return
	if phase != PH_BUILD and phase != PH_BATTLE:
		return
	if layout == null:
		return
	var free_pads: Array = []
	for i in range(layout.pads.size()):
		if not layout.pads[i]["used"]:
			free_pads.append(i)
	if free_pads.is_empty() and towers.is_empty():
		return
	# upgrade first
	if towers.size() >= 3 and rng.chance(0.42):
		var upgradable: Array = []
		for t in towers:
			if t.level < 3 and gold >= t.upgrade_cost() * 1.1:
				upgradable.append(t)
		if not upgradable.is_empty():
			var pick = upgradable[int(rng.next() * upgradable.size())]
			try_upgrade(pick)
			return
	if free_pads.is_empty():
		return
	# desired composition
	var counts := {"archer": 0, "bombard": 0, "spire": 0, "guard": 0}
	for t in towers:
		counts[t.kind] += 1
	var total := float(maxf(towers.size(), 1))
	var ratios := {"archer": 0.36, "bombard": 0.22, "spire": 0.20, "guard": 0.22}
	if level == 0 and towers.size() < 2:
		ratios = {"archer": 0.5, "bombard": 0.2, "spire": 0.15, "guard": 0.15}
	var best_kind := "archer"
	var best_deficit := -9.0
	for k in ratios.keys():
		var deficit: float = float(ratios[k]) * (total + 1.0) - float(counts[k])
		if gold < int(TD.TOWER[k]["cost"][0]):
			continue
		if deficit > best_deficit:
			best_deficit = deficit
			best_kind = k
	if best_deficit <= 0.0:
		if not free_pads.is_empty() and towers.size() < 12:
			var affordable: Array = []
			for k in TD.KINDS:
				if gold >= int(TD.TOWER[k]["cost"][0]):
					affordable.append(k)
			if affordable.is_empty():
				return
			best_kind = affordable[int(rng.next() * affordable.size())]
		else:
			return
	# pad scoring: cover the road, prefer spread
	var pad_i: int = free_pads[0]
	var best_score := -1e9
	for pi in free_pads:
		var p: Vector3 = layout.pads[pi]["pos"]
		var score := 0.0
		var covered := 0
		var i2 := 0
		while i2 < layout.road.size():
			var rp: Vector2 = layout.road[i2]
			var d := Vector2(rp.x - p.x, rp.y - p.z).length()
			if d < 6.0:
				covered += 1
			i2 += 6
		score += float(covered) * 0.6
		for t in towers:
			score += clampf(t.pos.distance_to(p) - 4.0, 0.0, 6.0) * 0.12
		score += rng.range(0.0, 3.0)
		if score > best_score:
			best_score = score
			pad_i = pi
	try_build(pad_i, best_kind, true)

# ------------------------------------------------------------------ camera ----

func board_focus() -> Vector3:
	var sum := Vector3.ZERO
	var w := 0.0
	for m in monsters:
		if m.dead or not is_instance_valid(m.node):
			continue
		var weight := 1.0
		if m.def.get("boss", false):
			weight = 4.0
		sum += m.node.global_position * weight
		w += weight
	if w > 0.0:
		var c := sum / w
		return Vector3(c.x * 0.38, 0.0, c.z * 0.38)
	return Vector3.ZERO

func _shake(a: float) -> void:
	if cam != null and cam.has_method("add_shake"):
		cam.add_shake(a)

func pick_pad(screen_pos: Vector2) -> int:
	if cam == null or layout == null:
		return -1
	var vp := Vector2(screen_pos.x / maxf(view_scale.x, 0.001), screen_pos.y / maxf(view_scale.y, 0.001))
	var from: Vector3 = cam.project_ray_origin(vp)
	var dir: Vector3 = cam.project_ray_normal(vp)
	if absf(dir.y) < 0.0001:
		return -1
	if dir.y >= 0.0:
		return -1
	# march the ray against the terrain height field, then refine
	var t_plane := -from.y / dir.y
	var t := maxf(0.0, t_plane - 26.0)
	var t_end := t_plane + 26.0
	var step := 0.3
	var prev := t
	var hit_ok := false
	while t < t_end:
		var p: Vector3 = from + dir * t
		if p.y <= layout.height(p.x, p.z):
			hit_ok = true
			break
		prev = t
		t += step
	if not hit_ok:
		return -1
	var lo := prev
	var hi := t
	for k in 18:
		var mid := (lo + hi) * 0.5
		var p2: Vector3 = from + dir * mid
		if p2.y <= layout.height(p2.x, p2.z):
			hi = mid
		else:
			lo = mid
	var hit: Vector3 = from + dir * hi
	return layout.pad_at(hit.x, hit.z)

func tower_at_pad(pi: int):
	for t in towers:
		if t.pad == pi:
			return t
	return null

func select_pad(pi: int) -> void:
	selected_pad = pi
	selected_tower = tower_at_pad(pi) if pi >= 0 else null
	emit_signal("state_changed")
