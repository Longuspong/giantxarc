class_name Rooms
## Karte der festen Oberwelt. Positionen in Metern in Bildschirmrichtung
## (x = Osten, y = Norden). Nur die Nester sind prozedural.

## at = Mitte, mark = Landmarke, nest = möglicher Nestplatz (beides relativ zur Mitte).
const WORLD := {
	"home": {"name": "Zuhause", "biome": "home", "at": Vector2(0, 0), "radius": 14.0,
		"ground": "d8c9a4", "patch": "c3cc9b", "sky": "9b9075", "glow": "ffd76a", "mark": Vector2(-5.5, 5.5), "pylons": 0, "solids": 2, "packs": 0},
	"field": {"name": "Schrottfeld", "biome": "scrap", "at": Vector2(6, 55), "radius": 25.0,
		"ground": "cdb98f", "patch": "b99f78", "sky": "8f7f62", "glow": "f59a2f", "mark": Vector2(-10, 9), "pylons": 2, "solids": 5, "packs": 2},
	"grove": {"name": "Pylonenhain", "biome": "grove", "at": Vector2(66, 82), "radius": 26.0,
		"ground": "a9b983", "patch": "8fa86e", "sky": "66775a", "glow": "7de8d2", "mark": Vector2(9, 11), "pylons": 4, "solids": 4, "packs": 1, "nest": Vector2(13, -7)},
	"basin": {"name": "Kühlbecken", "biome": "basin", "at": Vector2(-54, 84), "radius": 22.0,
		"ground": "a9bcbf", "patch": "c3d3d3", "sky": "5f7680", "glow": "8fe3f5", "mark": Vector2(-9, 8), "pylons": 1, "solids": 4, "packs": 1, "nest": Vector2(-11, -6)},
	"crater": {"name": "Kraterrand", "biome": "crater", "at": Vector2(36, 146), "radius": 26.0,
		"ground": "bd9680", "patch": "a67c69", "sky": "6e4d45", "glow": "ff7a3c", "mark": Vector2(-6, 13), "pylons": 3, "solids": 5, "packs": 1, "nest": Vector2(-14, -8)},
	"pipes": {"name": "Röhrenwerk", "biome": "pipes", "at": Vector2(-32, 140), "radius": 23.0,
		"ground": "a8a499", "patch": "938f88", "sky": "5d5c5c", "glow": "e8b923", "mark": Vector2(8, 10), "pylons": 2, "solids": 6, "packs": 2},
	"wreck": {"name": "Frachterwrack", "biome": "wreck", "at": Vector2(96, 170), "radius": 20.0,
		"ground": "b7b09c", "patch": "9da08f", "sky": "5b6370", "glow": "29b6d8", "mark": Vector2(2, 9), "pylons": 1, "solids": 3, "packs": 1, "nest": Vector2(9, -5)},
}
## [Raum, Raum, Krümmung]. Ring um die Mitte, das Wrack ist eine Sackgasse.
const LINKS := [["home", "field", 3.0], ["field", "grove", 6.0], ["field", "basin", -6.0], ["grove", "crater", 5.0],
	["basin", "pipes", -5.0], ["pipes", "crater", 6.0], ["crater", "wreck", -5.0]]
const NEST_SPOTS := ["basin", "crater", "grove", "wreck"]
## Rundweg des Giants, immer entlang der Gänge.
const ROUTE := ["field", "grove", "crater", "pipes", "basin"]

const DIRS := [Vector2(0, 1), Vector2(1, 0), Vector2(0, -1), Vector2(-1, 0)]

## Nest: Kette aus 3 Höhlen mit zufälliger Form und Richtung; in der letzten sitzt der Alpha.
static func build_nest(rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	var at := Vector2.ZERO
	var came := Vector2(0, 1)  # Richtung, aus der man kommt
	var entry: Vector2 = came
	for i in 3:
		var r := rng.randf_range(14.0, 17.0) if i < 2 else 20.0
		if i > 0:
			at += -came * (out[i - 1].radius + r + rng.randf_range(12.0, 18.0))
		out.append({"name": "Nest · Tiefe %d" % (i + 1), "biome": "nest", "at": at, "radius": r,
			"ground": "7d7389", "patch": "6a5f7a", "sky": "332b40", "glow": "b48cff", "seed": rng.randi(),
			"pylons": rng.randi_range(1, 3) if i < 2 else 3, "solids": rng.randi_range(2, 4),
			"packs": 1 if i < 2 else 0, "alpha": i == 2, "entry": entry * (r - 4.5) if i == 0 else Vector2.ZERO})
		# Nächste Höhle: jede Richtung außer zurück.
		var next: Array = DIRS.filter(func(d): return d != came)
		came = -next[rng.randi() % next.size()]
	return out
