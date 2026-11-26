class_name Perks
extends RefCounted
## 升级卡池。

const LIST := [
	{"id": "dmg", "name": "超频弹头", "en": "OVERCLOCK", "desc": "所有武器伤害 +15%", "glyph": "◆", "color": Color(1.0, 0.35, 0.45)},
	{"id": "rate", "name": "冷媒循环", "en": "CRYO CYCLE", "desc": "射速 +12%，枪口更稳", "glyph": "≫", "color": Color(0.35, 0.9, 1.0)},
	{"id": "reload", "name": "快拔套件", "en": "QUICKDRAW", "desc": "换弹速度 +25%", "glyph": "↻", "color": Color(1.0, 0.75, 0.3)},
	{"id": "mag", "name": "扩容弹匣", "en": "EXTENDED MAG", "desc": "弹匣容量 +30%", "glyph": "▤", "color": Color(0.6, 1.0, 0.6)},
	{"id": "move", "name": "肌腱强化", "en": "MYOMER", "desc": "移动速度 +9%，冲刺更快", "glyph": "➤", "color": Color(0.5, 0.85, 1.0)},
	{"id": "hp", "name": "纳米修复", "en": "NANO WEAVE", "desc": "最大生命 +25，并立即治疗", "glyph": "✚", "color": Color(0.35, 1.0, 0.65)},
	{"id": "armor", "name": "陶瓷插板", "en": "CERAMIC PLATE", "desc": "最大护甲 +30，并立即补满", "glyph": "▣", "color": Color(0.55, 0.75, 1.0)},
	{"id": "crit", "name": "弱点解析", "en": "WEAKPOINT", "desc": "暴击率 +12%（双倍伤害）", "glyph": "✧", "color": Color(1.0, 0.45, 0.9)},
	{"id": "leech", "name": "能量虹吸", "en": "SIPHON", "desc": "命中回复 3 点生命", "glyph": "◉", "color": Color(0.9, 0.3, 0.4)},
	{"id": "regen", "name": "肾上腺素", "en": "ADRENAL", "desc": "脱战回复更快、更早开始", "glyph": "⌁", "color": Color(1.0, 0.6, 0.35)},
	{"id": "spread", "name": "陀螺稳定", "en": "GYRO STAB", "desc": "腰射散布 -18%", "glyph": "◎", "color": Color(0.5, 0.95, 0.95)},
	{"id": "plating", "name": "反应装甲", "en": "REACTIVE", "desc": "受到伤害 -12%", "glyph": "⬢", "color": Color(0.75, 0.8, 0.9)},
]

static func random_three(player: Player) -> Array[Dictionary]:
	var pool: Array = LIST.duplicate()
	pool.shuffle()
	var out: Array[Dictionary] = []
	for i in mini(3, pool.size()):
		out.append(pool[i])
	return out

static func apply(player: Player, id: String) -> void:
	player.apply_perk(id)
