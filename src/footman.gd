class_name WarFootman
extends RefCounted
## A guard-post soldier that stands on the road and blocks monsters.

var node: Node3D
var tower: WarTower
var hp := 60.0
var max_hp := 60.0
var dmg := 7.0
var s := 0.0
var lat := 0.0
var atk_t := 0.0
var target: WarMonster = null
var dead := false
var dead_t := 0.0
var swing := 0.0
var facing := 0.0
