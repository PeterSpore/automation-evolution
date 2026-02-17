extends Node
## Shared constants and tile atlas coordinates.
## Autoload name: GameData

const MAP_W := 80
const MAP_H := 80
const MOVE_SPEED := 60.0

# Tile atlas coordinates
const GRASS := [Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2)]
const DIRT := [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]
const DIRT_ROCKY := [Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)]
const WATER_OPEN := Vector2i(0, 10)
const BUSH := [Vector2i(0, 3), Vector2i(1, 3), Vector2i(2, 3)]
const ROCK_BROWN := [Vector2i(0, 5), Vector2i(1, 5), Vector2i(2, 5)]
const ROCK_GRAY := [Vector2i(0, 6)]
const WATER_BOULDER := [Vector2i(0, 7), Vector2i(1, 7)]

const SHORE_TILES := {
	"0000": Vector2i(0, 10),
	"1000": Vector2i(2, 10), "0100": Vector2i(1, 10),
	"0010": Vector2i(4, 10), "0001": Vector2i(3, 10),
	"1100": Vector2i(5, 10), "0011": Vector2i(6, 10),
	"1010": Vector2i(7, 10), "0101": Vector2i(8, 10),
	"1001": Vector2i(5, 10), "0110": Vector2i(6, 10),
	"1110": Vector2i(9, 10), "1101": Vector2i(9, 10),
	"1011": Vector2i(9, 10), "0111": Vector2i(9, 10),
	"1111": Vector2i(10, 10),
}

const WATER_SPARKLE_ATLAS := [Vector2i(5, 7), Vector2i(6, 7), Vector2i(7, 7), Vector2i(8, 7)]
const WATER_ANIM_SPEED := 0.4

# Tile catalog for the map editor palette
var TILE_CATALOG: Array[Dictionary] = [
	{"name": "Grass",         "category": "terrain", "coords": GRASS},
	{"name": "Dirt",          "category": "terrain", "coords": DIRT},
	{"name": "Dirt Rocky",    "category": "terrain", "coords": DIRT_ROCKY},
	{"name": "Bush",          "category": "decor",   "coords": BUSH},
	{"name": "Rock Brown",    "category": "decor",   "coords": ROCK_BROWN},
	{"name": "Rock Gray",     "category": "decor",   "coords": ROCK_GRAY},
	{"name": "Water",         "category": "water",   "coords": [WATER_OPEN]},
	{"name": "Water Boulder", "category": "water",   "coords": WATER_BOULDER},
]
