class_name WarMonster
extends RefCounted
## Runtime state of one monster.

var type := ""
var def: Dictionary = {}
var node: Node3D

var s := 0.0
var lat := 0.0
var lat_goal := 0.0
var hp := 1.0
var max_hp := 1.0
var speed := 1.0
var slow_t := 0.0
var slow_amt := 0.0
var flying := false
var alt := 0.0
var path_prog := 0.0
var t := 0.0
var dead := false
var dying := 0.0
var dead_t := 0.0

var block: WarFootman = null
var atk_t := 0.0
var summon_t := 0.0
var stomp_t := 0.0
var aura_t := 0.0
var hit_t := 0.0
var facing := 0.0
var tint := Color(1, 1, 1)
var faded := false

func hp_frac() -> float:
	return clampf(hp / maxf(max_hp, 0.001), 0.0, 1.0)

func cur_speed() -> float:
	var v := speed
	if slow_t > 0.0:
		v *= (1.0 - slow_amt)
	if def.has("frenzy"):
		var f: float = def["frenzy"]
		v *= 1.0 + (1.0 - hp_frac()) * f
	if def.has("enrage"):
		var e: Array = def["enrage"]
		if hp_frac() < float(e[0]):
			v *= float(e[1])
	v *= 1.0 + aura_boost
	return v

var aura_boost := 0.0
