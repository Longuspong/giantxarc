class_name Rooms
## Feste Oberwelt (Raster in Bildschirmrichtung: y+ = Norden) und prozedurales Nest.

const DIRS := {"n": Vector2i(0, 1), "e": Vector2i(1, 0), "s": Vector2i(0, -1), "w": Vector2i(-1, 0)}

const WORLD := {
	"home": {"name": "Zuhause", "pos": Vector2i(0, 0), "radius": 12.0, "ground": "d6c9a8", "landmark": "house", "pylons": 0},
	"field": {"name": "Schrottfeld", "pos": Vector2i(0, 1), "radius": 17.0, "ground": "c9bd9f", "landmark": "crane", "pylons": 2},
	"grove": {"name": "Pylonenhain", "pos": Vector2i(1, 1), "radius": 17.0, "ground": "c2c4a6", "landmark": "mast", "pylons": 4},
	"basin": {"name": "Kühlbecken", "pos": Vector2i(-1, 1), "radius": 15.0, "ground": "aebfc0", "landmark": "tank", "pylons": 1},
	"crater": {"name": "Kraterrand", "pos": Vector2i(1, 2), "radius": 17.0, "ground": "c4a892", "landmark": "rock", "pylons": 3},
}
const NEST_SPOTS := ["basin", "crater", "grove"]
const ROUTE := ["field", "grove", "crater", "grove", "field", "basin"]

static func neighbor(id: String, dir: String) -> String:
	var target: Vector2i = WORLD[id].pos + DIRS[dir]
	for other in WORLD:
		if WORLD[other].pos == target:
			return other
	return ""

## Nest: Kette aus 3 Räumen mit zufälligen Gängen; im letzten sitzt der Alpha.
static func build_nest(rng: RandomNumberGenerator) -> Array:
	var rooms: Array = []
	var back := "s"
	for i in 3:
		var exits: Array = ["n", "e", "w", "s"].filter(func(d): return d != back)
		var next: String = exits[rng.randi() % exits.size()] if i < 2 else ""
		rooms.append({"name": "Nest · Tiefe %d" % (i + 1), "radius": 13.0 if i < 2 else 17.0, "ground": "8d8494",
			"landmark": "", "pylons": rng.randi_range(1, 4), "back": back, "next": next, "enemy": "pack" if i < 2 else "alpha"})
		if next != "":
			back = {"n": "s", "s": "n", "e": "w", "w": "e"}[next]
	return rooms
