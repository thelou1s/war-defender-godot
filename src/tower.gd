class_name WarTower
extends RefCounted
## Runtime state of one tower.

const TD := preload("res://src/towers_data.gd")

var kind := ""
var level := 1
var pad := -1
var node: Node3D
var build := 0.0
var spent := 0
var cd := 0.0
var target: WarMonster = null
var aim := 0.0
var active := false
var footmen: Array = []
var respawn_cd := 0.0
var shot_i := 0
var pos := Vector3.ZERO
var stun := 0.0

func def() -> Dictionary:
	return TD.TOWER[kind]

func range_of() -> float:
	return float(def()["range"][level - 1])

func dmg_of() -> float:
	return float(def()["dmg"][level - 1])

func rate_of() -> float:
	return float(def()["rate"][level - 1])

func next_cost() -> int:
	var c: Array = def()["cost"]
	if level >= c.size():
		return -1
	return int(c[level])

func upgrade_cost() -> int:
	var c: Array = def()["cost"]
	if level >= c.size():
		return -1
	return int(c[level])

func hp_of() -> float:
	if not def().has("hp"):
		return 0.0
	return float(def()["hp"][level - 1])

func upgrade_done() -> bool:
	return level >= 3
