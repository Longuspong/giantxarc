class_name Giants
## Daten aller Giants. Ein neuer Giant = Eintrag hier + Modell in models.gd.
## Teile: kind "break" (brechen) oder "sever" (abtrennen), offset in Metern (+Z = vorne),
## hp = Lebenspunkte des Teils, drop = garantiertes Material.
## Angriffe: shape circle, cone, dash, beam, rain. needs = nur solange dieses Teil heil ist.

static var DEFS := {
	"rammbock": {
		"name": "Rammbock",
		"model": "rammbock",
		"color": Kit.ENEMY,  # Fußspuren
		"route": ["field", "grove", "crater", "pipes", "basin"],  # immer entlang der Gänge
		"hp": 5500.0, "size": 1.0, "damage": 1.0, "radius": 2.0,
		"speed": 3.0, "turn": 1.9, "keep": 4.2,  # keep = so nah kommt er heran
		"stagger": 420.0, "overclock": 0.4,
		"loot": {"Schrott": 5, "Alpha-Kern": 1}, "credits": 20,
		"parts": {
			"head": {"name": "Rammschild", "kind": "break", "offset": Vector3(0, 0, 2.3), "hp": 520.0, "drop": "Rammschild-Segment"},
			"left": {"name": "Schulter links", "kind": "break", "offset": Vector3(1.6, 0, 0.3), "hp": 420.0, "drop": "Alpha-Servo"},
			"right": {"name": "Schulter rechts", "kind": "break", "offset": Vector3(-1.6, 0, 0.3), "hp": 420.0, "drop": "Alpha-Servo"},
			"tail": {"name": "Schwanzsäge", "kind": "sever", "offset": Vector3(0, 0, -2.7), "hp": 380.0, "drop": "Sägeblatt"},
		},
		"attacks": {
			"slam": {"shape": "circle", "reach": 5.0, "windup": 0.95, "recover": 1.0, "damage": 28.0, "log": "stampfer"},
			"bite": {"shape": "cone", "reach": 5.2, "arc": 100.0, "windup": 0.65, "recover": 1.0, "damage": 22.0, "log": "biss"},
			"tail": {"shape": "cone", "reach": 6.0, "arc": 190.0, "back": true, "needs": "tail", "windup": 0.8, "recover": 1.0, "damage": 24.0, "log": "schwanz"},
			"charge": {"shape": "dash", "speed": 17.0, "windup": 1.1, "recover": 1.3, "damage": 34.0, "log": "sturm"},
			"beam": {"shape": "beam", "windup": 1.2, "recover": 1.2, "damage": 30.0, "log": "strahl"},
			"mortar": {"shape": "rain", "reach": 2.0, "count": 4, "count_overclock": 7, "windup": 1.3, "recover": 0.8, "damage": 20.0, "log": "moerser"},
		},
		# Mehrfach genannt = häufiger.
		"pattern": {
			"behind": ["tail", "tail", "slam"],
			"near": ["slam", "slam", "bite", "charge"],
			"far": ["charge", "charge", "beam", "mortar"],
			"overclock": ["mortar"],
		},
		# Alpha im Nest: überschreibt Werte, parts kommen dazu.
		"alpha": {
			"name": "Alpha-Rammbock", "hp": 8500.0, "size": 1.2, "damage": 1.3,
			"parts": {
				"spike": {"name": "Alpha-Dorn", "kind": "break", "offset": Vector3(0, 0, 0.9), "hp": 450.0, "drop": "Alpha-Dorn"},
			},
		},
	},
}

## Eigene Kopie der Daten für ein Exemplar.
static func make(id: String, alpha: bool) -> Dictionary:
	var d: Dictionary = DEFS[id].duplicate(true)
	if alpha:
		var more: Dictionary = d.alpha
		d.parts.merge(more.get("parts", {}))
		more.erase("parts")
		d.merge(more, true)
	for p in d.parts.values():
		p["nodes"] = []
	return d
