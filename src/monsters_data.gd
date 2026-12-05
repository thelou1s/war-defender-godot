extends RefCounted
## Monster definitions, ported from the reference 61-monsters.js.
## Every field the simulation reads lives here; the rig builders read
## `rig`, `scale`, `top` and `eye`.

static var MON := {
	"skel": {"name": "骷髅兵", "rig": "human", "hp": 34.0, "spd": 1.35, "rad": 0.27, "mass": 1.0, "bounty": 6.0, "lives": 1.0, "hitH": 0.75, "top": 1.45, "dmg": 6.0, "atkT": 0.95, "eye": [3.4, 0.9, 0.2], "scale": 1.0, "death": "bones", "blade": true},
	"rat": {"name": "巨鼠", "tip": "又快又脆，成群出现。", "rig": "quad", "hp": 13.0, "spd": 2.65, "rad": 0.2, "mass": 0.45, "bounty": 3.0, "lives": 1.0, "hitH": 0.2, "top": 0.5, "dmg": 3.0, "atkT": 0.6, "eye": [3.2, 0.4, 0.3], "scale": 1.0, "death": "fur", "cat": "swarm"},
	"slime": {"name": "史莱姆", "tip": "死亡时分裂成两只。", "rig": "slime", "hp": 95.0, "spd": 0.82, "rad": 0.42, "mass": 2.2, "bounty": 9.0, "lives": 1.0, "hitH": 0.3, "top": 0.75, "dmg": 8.0, "atkT": 1.2, "eye": [1.8, 2.8, 0.4], "scale": 1.0, "death": "goo", "hop": [0.95, 2.35], "split": ["slimelet", 2.0]},
	"slimelet": {"name": "小史莱姆", "rig": "slime", "hp": 30.0, "spd": 1.2, "rad": 0.26, "mass": 0.9, "bounty": 3.0, "lives": 1.0, "hitH": 0.2, "top": 0.48, "dmg": 4.0, "atkT": 1.0, "eye": [1.8, 2.8, 0.4], "scale": 0.58, "death": "goo", "hop": [1.25, 2.35], "cat": "swarm"},
	"knight": {"name": "骷髅骑士", "tip": "护甲能挡下大部分箭矢。", "rig": "human", "hp": 118.0, "spd": 1.0, "rad": 0.3, "mass": 2.2, "bounty": 15.0, "lives": 1.0, "hitH": 0.8, "top": 1.6, "dmg": 11.0, "atkT": 1.05, "eye": [0.5, 1.7, 3.4], "scale": 1.08, "armor": 0.35, "death": "bones", "blade": true, "cat": "armor", "tint": [0.74, 0.78, 0.9]},
	"bat": {"name": "蝙蝠", "tip": "飞越道路，只有弓箭与尖塔能打到。", "rig": "bat", "hp": 20.0, "spd": 2.3, "rad": 0.22, "mass": 0.3, "bounty": 6.0, "lives": 1.0, "hitH": 0.0, "top": 0.35, "dmg": 0.0, "atkT": 1.0, "eye": [3.2, 0.5, 0.3], "scale": 1.25, "fly": true, "death": "bat", "cat": "air", "alt": [2.9, 3.8], "flap": 21.0},
	"ghoul": {"name": "食尸鬼", "tip": "越受伤跑得越快。", "rig": "human", "hp": 40.0, "spd": 1.85, "rad": 0.27, "mass": 0.9, "bounty": 7.0, "lives": 1.0, "hitH": 0.5, "top": 0.95, "dmg": 9.0, "atkT": 0.7, "eye": [3.2, 2.8, 0.6], "scale": 0.62, "frenzy": 0.55, "death": "flesh", "tint": [1.24, 1.03, 1.9]},
	"spider": {"name": "洞穴蛛", "tip": "会溜过你的守卫。", "rig": "spider", "hp": 20.0, "spd": 2.25, "rad": 0.24, "mass": 0.4, "bounty": 3.0, "lives": 1.0, "hitH": 0.18, "top": 0.45, "dmg": 4.0, "atkT": 0.6, "eye": [3.4, 0.3, 0.2], "scale": 1.0, "slip": true, "death": "bug", "cat": "swarm", "tint": [0.6, 0.55, 0.6]},
	"scarab": {"name": "圣甲虫", "rig": "spider", "hp": 9.0, "spd": 2.5, "rad": 0.15, "mass": 0.2, "bounty": 1.0, "lives": 1.0, "hitH": 0.1, "top": 0.28, "dmg": 2.0, "atkT": 0.6, "eye": [1.2, 3.0, 2.6], "scale": 0.5, "slip": true, "death": "bug", "cat": "swarm", "tint": [1.5, 1.15, 0.45]},
	"wolf": {"name": "恐狼", "tip": "速度快，咬得狠。", "rig": "quad", "hp": 38.0, "spd": 2.7, "rad": 0.3, "mass": 0.9, "bounty": 7.0, "lives": 1.0, "hitH": 0.4, "top": 0.85, "dmg": 12.0, "atkT": 0.7, "eye": [3.4, 2.6, 0.3], "scale": 1.0, "death": "fur", "cat": "swarm", "tint": [0.8, 0.8, 0.9]},
	"bomber": {"name": "爆破手", "tip": "火药桶会炸伤敌我双方。", "rig": "human", "hp": 38.0, "spd": 1.55, "rad": 0.27, "mass": 1.0, "bounty": 8.0, "lives": 2.0, "hitH": 0.75, "top": 1.55, "dmg": 0.0, "atkT": 1.0, "eye": [3.6, 1.4, 0.2], "scale": 1.0, "explode": {"r": 1.7, "dmg": 46.0, "men": 30.0}, "death": "bones", "tint": [0.95, 0.85, 0.75]},
	"wraith": {"name": "幽魂", "tip": "虚化时箭矢与刀剑都打不中。", "rig": "wraith", "hp": 58.0, "spd": 1.3, "rad": 0.28, "mass": 1.0, "bounty": 11.0, "lives": 1.0, "hitH": 0.8, "top": 1.5, "dmg": 0.0, "atkT": 1.0, "eye": [0.8, 2.4, 3.6], "scale": 1.0, "ghost": [1.7, 3.0], "death": "ghost"},
	"toad": {"name": "沼泽蟾", "tip": "靠长距离跳跃前进。", "rig": "toad", "hp": 78.0, "spd": 1.0, "rad": 0.38, "mass": 1.8, "bounty": 9.0, "lives": 1.0, "hitH": 0.3, "top": 0.75, "dmg": 9.0, "atkT": 1.0, "eye": [3.0, 2.4, 0.3], "scale": 1.0, "hop": [1.2, 2.5], "death": "flesh"},
	"wisp": {"name": "鬼火", "tip": "飞行极快，好杀难追。", "rig": "wisp", "hp": 10.0, "spd": 3.0, "rad": 0.14, "mass": 0.1, "bounty": 2.0, "lives": 1.0, "hitH": 0.0, "top": 0.3, "dmg": 0.0, "atkT": 1.0, "eye": [1.0, 1.0, 1.0], "scale": 1.0, "fly": true, "death": "wisp", "cat": "air", "alt": [1.3, 2.3], "flap": 6.0, "glow": 8.0},
	"drummer": {"name": "战鼓手", "tip": "让周围的敌人加速。", "rig": "human", "hp": 92.0, "spd": 1.15, "rad": 0.3, "mass": 1.6, "bounty": 14.0, "lives": 1.0, "hitH": 0.8, "top": 2.35, "dmg": 6.0, "atkT": 1.0, "eye": [3.6, 0.6, 0.2], "scale": 1.05, "aura": [3.4, 0.3], "death": "bones"},
	"gargoyle": {"name": "石像鬼", "tip": "飞行的硬皮怪，箭矢效果差。", "rig": "bat", "hp": 90.0, "spd": 1.6, "rad": 0.32, "mass": 1.2, "bounty": 13.0, "lives": 1.0, "hitH": 0.0, "top": 0.6, "dmg": 0.0, "atkT": 1.0, "eye": [3.6, 1.2, 0.2], "scale": 1.15, "fly": true, "armor": 0.5, "death": "rock", "cat": "air", "alt": [2.4, 3.1], "flap": 9.0},
	"necro": {"name": "死灵法师", "tip": "边走边召唤骷髅。", "rig": "human", "hp": 105.0, "spd": 0.85, "rad": 0.3, "mass": 1.6, "bounty": 18.0, "lives": 1.0, "hitH": 0.8, "top": 1.8, "dmg": 5.0, "atkT": 1.2, "eye": [0.6, 3.4, 1.0], "scale": 1.08, "summon": {"type": "skel", "n": 2.0, "every": 7.5, "max": 3.0, "hp": 0.6}, "death": "bones", "tint": [0.7, 0.74, 0.7]},
	"mummy": {"name": "木乃伊", "tip": "倒下时爆出圣甲虫。", "rig": "human", "hp": 135.0, "spd": 0.9, "rad": 0.3, "mass": 2.0, "bounty": 14.0, "lives": 1.0, "hitH": 0.8, "top": 1.55, "dmg": 12.0, "atkT": 1.1, "eye": [0.6, 3.0, 2.6], "scale": 1.1, "split": ["scarab", 3.0], "death": "bones", "tint": [1.08, 0.95, 0.72]},
	"brute": {"name": "巨魔", "tip": "不持续攻击就会自愈。", "rig": "human", "hp": 360.0, "spd": 0.82, "rad": 0.5, "mass": 8.0, "bounty": 30.0, "lives": 2.0, "hitH": 1.0, "top": 1.95, "dmg": 24.0, "atkT": 1.4, "eye": [3.4, 2.4, 0.4], "scale": 1.5, "regen": 0.035, "death": "flesh", "cat": "armor", "tint": [0.83, 0.8, 2.0]},
	"golem": {"name": "石魔像", "tip": "免疫箭矢，极难减速。", "rig": "human", "hp": 470.0, "spd": 0.62, "rad": 0.5, "mass": 9.0, "bounty": 34.0, "lives": 2.0, "hitH": 1.1, "top": 2.1, "dmg": 26.0, "atkT": 1.5, "eye": [3.2, 2.6, 1.6], "scale": 1.5, "armor": 0.35, "slowRes": 0.5, "death": "rock", "cat": "armor"},
	"brood": {"name": "母巢蛛", "tip": "倒下时爆出一群蜘蛛。", "rig": "spider", "hp": 230.0, "spd": 0.92, "rad": 0.55, "mass": 5.0, "bounty": 24.0, "lives": 2.0, "hitH": 0.45, "top": 1.05, "dmg": 14.0, "atkT": 1.0, "eye": [3.4, 0.3, 0.2], "scale": 2.3, "split": ["spider", 5.0], "death": "bug", "tint": [0.7, 0.5, 0.6]},
	"giant": {"name": "骨巨像", "tip": "又慢又巨大，全力集火。", "rig": "human", "hp": 1250.0, "spd": 0.88, "rad": 0.92, "mass": 40.0, "bounty": 200.0, "lives": 5.0, "hitH": 2.2, "top": 4.0, "dmg": 46.0, "atkT": 1.7, "eye": [5.0, 0.9, 0.2], "scale": 2.7, "boss": true, "death": "bones", "blade": true, "cat": "armor"},
	"ogre": {"name": "食人魔", "tip": "会把守卫拍飞。", "rig": "human", "hp": 1400.0, "spd": 0.8, "rad": 1.0, "mass": 46.0, "bounty": 200.0, "lives": 5.0, "hitH": 1.9, "top": 3.4, "dmg": 52.0, "atkT": 1.8, "eye": [4.5, 2.2, 0.3], "scale": 2.6, "boss": true, "death": "flesh", "blade": true, "cat": "armor"},
	"jotun": {"name": "霜巨人", "tip": "跺地会冻结附近的塔。", "rig": "human", "hp": 1150.0, "spd": 0.8, "rad": 1.0, "mass": 46.0, "bounty": 200.0, "lives": 5.0, "hitH": 1.9, "top": 3.6, "dmg": 52.0, "atkT": 1.8, "eye": [0.8, 2.4, 4.0], "scale": 2.75, "boss": true, "stomp": {"every": 10.0, "r": 5.2, "stun": 1.8}, "death": "flesh", "blade": true, "cat": "armor", "tint": [1.0, 1.25, 3.4]},
	"queen": {"name": "蛛后", "tip": "不断孵出蜘蛛。", "rig": "spider", "hp": 1150.0, "spd": 0.85, "rad": 1.1, "mass": 40.0, "bounty": 200.0, "lives": 5.0, "hitH": 1.0, "top": 2.0, "dmg": 40.0, "atkT": 1.5, "eye": [3.8, 0.3, 0.9], "scale": 4.2, "boss": true, "summon": {"type": "spider", "n": 2.0, "every": 8.0, "max": 99.0, "hp": 1.0}, "death": "bug", "cat": "armor", "tint": [0.85, 0.55, 1.0]},
	"colossus": {"name": "熔岩巨像", "tip": "濒死时速度暴涨。", "rig": "human", "hp": 1250.0, "spd": 0.7, "rad": 1.05, "mass": 60.0, "bounty": 200.0, "lives": 5.0, "hitH": 2.2, "top": 4.3, "dmg": 60.0, "atkT": 2.0, "eye": [4.0, 1.6, 0.3], "scale": 3.0, "boss": true, "armor": 0.85, "slowRes": 0.3, "enrage": [0.3, 1.25], "death": "rock", "cat": "armor", "tint": [1.5, 0.5, 0.26]},
	"king": {"name": "地底之王", "tip": "会召唤木乃伊随行。", "rig": "human", "hp": 1250.0, "spd": 0.86, "rad": 0.92, "mass": 40.0, "bounty": 200.0, "lives": 5.0, "hitH": 2.2, "top": 4.2, "dmg": 46.0, "atkT": 1.7, "eye": [0.6, 3.0, 2.6], "scale": 2.7, "boss": true, "summon": {"type": "mummy", "n": 1.0, "every": 9.0, "max": 99.0, "hp": 0.7}, "death": "bones", "blade": true, "cat": "armor", "tint": [1.2, 1.0, 0.55]},
}

## Wave economy: type -> [cost, min, max, gap, unlockWave, weight]
static var ROSTER := {
	"skel": [4.0, 3.0, 6.0, 0.5, 1.0, 5.0],
	"rat": [1.7, 5.0, 9.0, 0.2, 2.0, 3.0],
	"bat": [4.2, 3.0, 5.0, 0.35, 2.0, 1.3],
	"ghoul": [5.5, 2.0, 4.0, 0.4, 2.0, 2.0],
	"slime": [9.5, 1.0, 3.0, 0.9, 3.0, 2.0],
	"spider": [3.0, 3.0, 6.0, 0.25, 3.0, 2.0],
	"scarab": [1.9, 5.0, 8.0, 0.18, 2.0, 0.0],
	"knight": [12.5, 1.0, 3.0, 0.5, 4.0, 2.0],
	"wolf": [5.5, 2.0, 4.0, 0.35, 4.0, 1.6],
	"bomber": [6.0, 1.0, 2.0, 0.8, 4.0, 1.2],
	"wraith": [9.0, 1.0, 3.0, 0.7, 5.0, 1.4],
	"toad": [8.0, 1.0, 3.0, 0.7, 5.0, 0.7],
	"wisp": [2.6, 4.0, 7.0, 0.22, 5.0, 0.8],
	"drummer": [13.0, 1.0, 1.0, 1.0, 6.0, 0.9],
	"gargoyle": [11.0, 1.0, 3.0, 0.6, 6.0, 0.9],
	"necro": [18.0, 1.0, 1.0, 1.2, 7.0, 0.9],
	"mummy": [15.0, 1.0, 2.0, 0.9, 7.0, 0.9],
	"brute": [32.0, 1.0, 1.0, 2.0, 8.0, 0.7],
	"golem": [40.0, 1.0, 1.0, 2.0, 8.0, 0.7],
	"brood": [30.0, 1.0, 1.0, 2.0, 9.0, 0.6],
}
