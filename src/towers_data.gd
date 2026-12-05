extends RefCounted
## Tower definitions, ported from 60-towers.js.

static var TOWER := {
	"archer": {
		"name": "弓箭塔", "short": "弓箭手",
		"cost": [70, 90, 140], "range": [6.2, 6.8, 7.4], "dmg": [9, 11, 14], "rate": [0.85, 0.78, 0.7],
		"n": [1, 2, 3], "air": true, "ground": true, "light": [80.0, 105.0, 140.0],
		"desc": ["快速箭雨，可对空。", "空中单位也逃不掉。"],
	},
	"bombard": {
		"name": "轰击炮", "short": "轰击",
		"cost": [120, 130, 190], "range": [7.4, 8.0, 8.6], "minRange": 2.3, "dmg": [36, 60, 98],
		"splash": [1.55, 1.8, 2.1], "rate": [2.9, 2.7, 2.5], "air": false, "ground": true,
		"light": [50.0, 62.0, 80.0], "desc": ["慢速炮弹，命中溅射。", "只打地面单位。"],
	},
	"spire": {
		"name": "风暴尖塔", "short": "尖塔",
		"cost": [110, 120, 180], "range": [5.5, 6.0, 6.5], "dmg": [17, 25, 35], "jumps": [3, 4, 6],
		"rate": [2.3, 2.1, 1.9], "slow": [0.36, 0.42, 0.48], "slowT": [1.3, 1.5, 1.7],
		"air": true, "ground": true, "light": [16.0, 20.0, 26.0],
		"desc": ["连锁闪电并减速。", "可打空中单位。"],
	},
	"guard": {
		"name": "守卫哨站", "short": "守卫",
		"cost": [80, 90, 150], "range": [3.4, 3.7, 4.0], "n": [2, 3, 3], "hp": [62, 90, 135],
		"dmg": [7, 10, 15], "rate": [7.0, 6.0, 5.0], "air": false, "ground": true,
		"light": [55.0, 70.0, 90.0], "desc": ["枪兵堵路并肉搏。", "挡住地面单位。"],
	},
}

static var KINDS := ["archer", "bombard", "spire", "guard"]
