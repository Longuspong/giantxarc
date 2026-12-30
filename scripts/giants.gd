class_name Giants
## Daten aller Giants. Ein neuer Giant = Eintrag hier + Modell in models.gd.
## Teile: kind "break" (brechen) oder "sever" (abtrennen), offset in Metern (+Z = vorne),
## hp = Lebenspunkte des Teils, drop = garantiertes Material.
## after = erst treffbar, wenn dieses andere Teil ab ist.
## Angriffe: shape circle, cone, dash, beam, rain. needs = nur solange dieses Teil heil ist.
## heavy = schwere Fähigkeit: ein Impuls zur rechten Zeit betäubt deutlich länger.
## pylons = so viele Einschläge bleiben als Pylon stehen, then = folgt dann bevorzugt.
## repeat = so oft hintereinander, fan = Winkel mehrerer Strahlen, track = Drehtempo beim Zielen.
## Eigenarten: overclock (Rammbock), orbit/hop/lame (Drahtmarder), siehe boss.gd.

static var DEFS := {
	"rammbock": {
		"name": "Rammbock",
		"model": "rammbock",
		"color": Kit.ENEMY,  # Fußspuren
		"route": ["field", "grove", "crater", "pipes", "basin"],  # immer entlang der Gänge
		"hp": 6800.0, "size": 1.0, "damage": 1.0, "radius": 2.0,
		"speed": 2.5, "turn": 1.5, "pause": [0.8, 1.6], "keep": 4.2,  # keep = so nah kommt er heran
		"stagger": 420.0,
		# Unter 40 % Leben: 15 s schneller, dann überhitzt er und braucht 25 s bis zum nächsten Mal.
		"overclock": {"below": 0.4, "time": 15.0, "rate": 1.3, "overheat": 2.2, "rest": 25.0},
		"loot": {"Schrott": 5, "Alpha-Kern": 1}, "credits": 20,
		"parts": {
			"head": {"name": "Rammschild", "kind": "break", "offset": Vector3(0, 0, 2.3), "hp": 520.0, "drop": "Rammschild-Segment"},
			"left": {"name": "Schulter links", "kind": "break", "offset": Vector3(1.6, 0, 0.3), "hp": 420.0, "drop": "Alpha-Servo"},
			"right": {"name": "Schulter rechts", "kind": "break", "offset": Vector3(-1.6, 0, 0.3), "hp": 420.0, "drop": "Alpha-Servo"},
			"tail": {"name": "Schwanzsäge", "kind": "sever", "offset": Vector3(0, 0, -2.7), "hp": 380.0, "drop": "Sägeblatt"},
		},
		"attacks": {
			"slam": {"shape": "circle", "reach": 5.0, "windup": 1.1, "recover": 1.2, "damage": 28.0, "log": "stampfer"},
			"bite": {"shape": "cone", "reach": 5.2, "arc": 100.0, "windup": 0.8, "recover": 1.2, "damage": 22.0, "log": "biss"},
			"tail": {"shape": "cone", "reach": 6.0, "arc": 190.0, "back": true, "needs": "tail", "windup": 0.95, "recover": 1.1, "damage": 24.0, "log": "schwanz"},
			"charge": {"shape": "dash", "heavy": true, "speed": 17.0, "windup": 1.25, "recover": 1.5, "damage": 34.0, "log": "sturm"},
			"beam": {"shape": "beam", "heavy": true, "windup": 1.3, "recover": 1.3, "damage": 30.0, "log": "strahl"},
			"mortar": {"shape": "rain", "reach": 2.0, "count": 5, "count_overclock": 7, "pylons": 2, "then": "charge", "windup": 1.4, "recover": 1.0, "damage": 20.0, "log": "moerser"},
		},
		# Mehrfach genannt = häufiger.
		"pattern": {
			"behind": ["tail", "tail", "slam"],
			"near": ["slam", "slam", "bite", "charge", "mortar"],
			"far": ["charge", "charge", "beam", "mortar", "mortar"],
			"overclock": ["mortar"],
		},
		# Alpha im Nest: überschreibt Werte, parts kommen dazu.
		"alpha": {
			"name": "Alpha-Rammbock", "hp": 10500.0, "size": 1.2, "damage": 1.3,
			"parts": {
				"spike": {"name": "Alpha-Dorn", "kind": "break", "offset": Vector3(0, 0, 0.9), "hp": 450.0, "drop": "Alpha-Dorn"},
			},
		},
	},
	# Gast in dieser Welt: kein Nest, eigene Route gegen die des Rammbocks.
	"marder": {
		"name": "Drahtmarder",
		"model": "marder",
		"color": Color("c2408f"),
		"route": ["pipes", "crater", "wreck", "crater", "grove", "field", "basin"],
		"hp": 5200.0, "size": 1.0, "damage": 1.0, "radius": 1.6, "spot_height": 1.25,
		"speed": 6.4, "turn": 4.5, "pause": [0.9, 1.7], "keep": 3.0,
		"stagger": 330.0,
		"orbit": 6.0,                       # umkreist den Spieler in diesem Abstand
		"hop": {"near": 4.6, "wait": 5.0},  # springt weg, wenn man ihm auf die Pelle rückt
		"lame": 0.13,                       # je abgetrenntem Teil so viel langsamer
		"loot": {"Schrott": 5, "Marder-Kern": 1}, "credits": 25,
		"parts": {
			"mask": {"name": "Maske", "kind": "break", "offset": Vector3(0, 0, 2.3), "hp": 380.0, "drop": "Maskensplitter"},
			"left": {"name": "Sichel links", "kind": "sever", "offset": Vector3(1.5, 0, 0.9), "hp": 320.0, "drop": "Sichelklinge"},
			"right": {"name": "Sichel rechts", "kind": "sever", "offset": Vector3(-1.5, 0, 0.9), "hp": 320.0, "drop": "Sichelklinge"},
			"tip": {"name": "Schweifspitze", "kind": "sever", "offset": Vector3(0, 0, -4.0), "hp": 260.0, "drop": "Peitschenspitze"},
			"tail": {"name": "Schweifkabel", "kind": "sever", "after": "tip", "offset": Vector3(0, 0, -2.7), "hp": 340.0, "drop": "Drahtspule"},
		},
		"attacks": {
			"claw": {"shape": "cone", "reach": 4.6, "arc": 130.0, "windup": 0.6, "recover": 0.9, "damage": 18.0, "log": "kralle"},
			"spin": {"shape": "circle", "reach": 4.8, "needs": ["left", "right"], "windup": 0.8, "recover": 1.1, "damage": 24.0, "log": "sichelkreis"},
			"whip": {"shape": "cone", "reach": 7.0, "arc": 150.0, "back": true, "needs": "tail", "windup": 0.7, "recover": 0.9, "damage": 20.0, "log": "peitsche"},
			"leap": {"shape": "dash", "length": 10.0, "speed": 21.0, "track": 8.0, "windup": 0.75, "recover": 1.1, "damage": 22.0, "log": "hechtsprung"},
			"zigzag": {"shape": "dash", "heavy": true, "length": 10.0, "speed": 23.0, "track": 9.0, "repeat": 3, "again": 0.6, "windup": 1.0, "recover": 1.8, "damage": 22.0, "log": "zickzack"},
			"wires": {"shape": "beam", "heavy": true, "fan": [-28.0, 0.0, 28.0], "track": 5.0, "windup": 1.1, "recover": 1.2, "damage": 24.0, "log": "drahtfaecher"},
		},
		"pattern": {
			"behind": ["whip", "whip", "leap"],
			"near": ["claw", "claw", "spin", "leap", "zigzag", "wires"],
			"far": ["leap", "leap", "zigzag", "wires"],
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
