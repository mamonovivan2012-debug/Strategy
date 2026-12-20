class_name Data
extends RefCounted
## Все константы и баланс игры в одном месте.

const MAP_CELLS := 224            # размер карты в клетках навигации
const CELL := 2.0                 # размер клетки в метрах
const MAP_W := 448.0              # ширина карты (MAP_CELLS * CELL)
const WATER_LEVEL := 2.2
const HEIGHT_SCALE := 16.0
const BASE_HEIGHT := 4.2
const BASE_RADIUS := 22.0

const UNITS := {
	"goblin": {
		"name": "Гоблин-рабочий", "hp": 40, "dmg": 5, "range": 1.6, "speed": 6.0, "cd": 1.0,
		"gold": 50, "wood": 0, "time": 7.0, "height": 2.3, "radius": 0.7, "pop": 1,
		"tex": "res://assets/goblin.png",
		"desc": "Добывает золото и дерево. Слабый боец."
	},
	"orc": {
		"name": "Орк", "hp": 150, "dmg": 15, "range": 2.0, "speed": 4.6, "cd": 1.1,
		"gold": 90, "wood": 25, "time": 12.0, "height": 3.7, "radius": 0.9, "pop": 2,
		"tex": "res://assets/orc.png",
		"desc": "Основной воин. Хорош в массе."
	},
	"troll": {
		"name": "Тролль", "hp": 450, "dmg": 36, "range": 2.8, "speed": 3.8, "cd": 1.6,
		"gold": 250, "wood": 110, "time": 25.0, "height": 5.6, "radius": 1.3, "pop": 4,
		"tex": "res://assets/troll.png",
		"desc": "Тяжёлый гигант. Ломает здания."
	},
}

const BUILDINGS := {
	"hall": {
		"name": "Ратуша", "hp": 1700, "size": 5, "gold": 350, "wood": 200, "build": 40.0,
		"pop": 10, "produces": ["goblin"], "req": "", "key": "N",
		"color": Color(0.62, 0.55, 0.45),
		"desc": "Центр базы. Принимает ресурсы, растит гоблинов. Строится рядом с золотой шахтой."
	},
	"hut": {
		"name": "Хижина", "hp": 450, "size": 3, "gold": 0, "wood": 80, "build": 14.0,
		"pop": 8, "produces": [], "req": "", "key": "D",
		"color": Color(0.55, 0.42, 0.3),
		"desc": "+8 к лимиту населения."
	},
	"barracks": {
		"name": "Казармы", "hp": 1000, "size": 4, "gold": 150, "wood": 100, "build": 28.0,
		"pop": 0, "produces": ["orc"], "req": "", "key": "K",
		"color": Color(0.45, 0.3, 0.25),
		"desc": "Тренирует орков."
	},
	"den": {
		"name": "Логово троллей", "hp": 1300, "size": 5, "gold": 300, "wood": 220, "build": 45.0,
		"pop": 0, "produces": ["troll"], "req": "barracks", "key": "L",
		"color": Color(0.4, 0.4, 0.45),
		"desc": "Тренирует троллей. Нужны Казармы."
	},
	"tower": {
		"name": "Башня", "hp": 800, "size": 2, "gold": 120, "wood": 140, "build": 24.0,
		"pop": 0, "produces": [], "req": "", "key": "T",
		"color": Color(0.5, 0.5, 0.52),
		"dmg": 16.0, "range": 20.0, "cd": 1.2,
		"desc": "Стреляет по врагам на расстоянии."
	},
}

const UPGRADES := {
	"dmg": {"name": "Оружие +20%", "gold": 200, "wood": 100, "max": 3},
	"hp": {"name": "Броня +20% HP", "gold": 200, "wood": 150, "max": 3},
}

const TEAM_COLORS := [Color(0.25, 0.5, 1.0), Color(1.0, 0.2, 0.2)]
