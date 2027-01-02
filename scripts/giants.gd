class_name Giants
## Daten aller Giants. Ein neuer Giant = Eintrag hier + Modell in models.gd.
## Teile: kind "break" (brechen) oder "sever" (abtrennen), offset in Metern (+Z = vorne),
## hp = Lebenspunkte des Teils, drop = garantiertes Material.
## after = erst treffbar, wenn dieses andere Teil ab ist.
## Angriffe: shape circle, cone, dash, beam, rain. needs = nur solange dieses Teil heil ist.
## glow = lädt sichtbar auf und lässt sich dabei unterbrechen; hier leuchtet es (Teil oder rig.glow in models.gd).
## air = Sprung, lässt sich im Flug abfangen. Ohne glow und air gibt es kein Unterbrechen.
## high = trifft auch, wer mit dem Hammer in der Luft schwebt; bei air immer.
## weak = Stelle, die solange als offen gilt (sonst dieselbe wie glow).
## area = Flächenangriff, zeigt immer seine rote Fläche. Alle anderen nur die ersten Male, siehe Boss.TEACH.
## pylons = so viele Einschläge bleiben als Pylon stehen, then = folgt dann bevorzugt.
## repeat = so oft hintereinander (repeat_overclock nur im Overclock), again = Ausholen dazwischen.
## fan = Winkel mehrerer Strahlen, sweep = Schwenk des Strahls in Grad, time = Dauer eines Schwenks.
## track = Drehtempo beim Zielen, lock = so lange vor dem Angriff zielt er nicht mehr nach.
## element = Element der Teile und des Kerns (siehe damage.gd), ohne Angabe Titan.
## burns = setzt dich so viele Sekunden in Brand, Ausweichen löscht. flames = hinterlässt Flammen am Boden.
## show_all = alle Flächen immer zeigen (Drahtmarder, bis er in 0.7b neue Posen bekommt).
## Eigenarten: overclock (Rammbock), orbit/hop/lame (Drahtmarder), siehe boss.gd.

static var DEFS := {
	"rammbock": {
		"name": "Rammbock",
		"model": "rammbock",
		"color": Kit.ENEMY,  # Fußspuren
		"route": ["field", "grove", "crater", "pipes", "basin"],  # immer entlang der Gänge
		"hp": 12800.0, "size": 1.0, "damage": 1.0, "radius": 2.0,
		"speed": 2.5, "turn": 1.5, "pause": [0.8, 1.6], "keep": 4.2,  # keep = so nah kommt er heran
		"stagger": 620.0,
		# Unter 40 % Leben: 15 s schneller, dann überhitzt er und braucht 25 s bis zum nächsten Mal.
		"overclock": {"below": 0.4, "time": 15.0, "rate": 1.3, "overheat": 2.2, "rest": 25.0},
		"loot": {"Schrott": 5, "Titan-Systemkern": 1}, "credits": 20,
		"parts": {
			"head": {"name": "Rammschild", "kind": "break", "offset": Vector3(0, 0, 2.3), "hp": 1350.0, "drop": "Rammschild-Segment"},
			"left": {"name": "Schulter links", "kind": "break", "offset": Vector3(1.6, 0, 0.3), "hp": 1050.0, "drop": "Alpha-Servo"},
			"right": {"name": "Schulter rechts", "kind": "break", "offset": Vector3(-1.6, 0, 0.3), "hp": 1050.0, "drop": "Alpha-Servo"},
			"tail": {"name": "Schwanzsäge", "kind": "sever", "offset": Vector3(0, 0, -2.7), "hp": 950.0, "drop": "Sägeblatt"},
		},
		"attacks": {
			"slam": {"shape": "circle", "area": true, "reach": 5.0, "windup": 1.1, "recover": 1.2, "damage": 36.0, "log": "stampfer"},
			"bite": {"shape": "cone", "reach": 5.0, "arc": 58.0, "track": 1.5, "lock": 0.35, "repeat_overclock": 3, "again": 0.55, "windup": 0.85, "recover": 1.2, "damage": 22.0, "log": "biss"},
			"tail": {"shape": "cone", "reach": 6.0, "arc": 170.0, "back": true, "needs": "tail", "windup": 0.95, "recover": 1.1, "damage": 24.0, "log": "schwanz"},
			"charge": {"shape": "dash", "glow": "head", "speed": 17.0, "track": 2.4, "lock": 0.4, "windup": 1.3, "recover": 1.5, "damage": 44.0, "log": "sturm"},
			"beam": {"shape": "beam", "glow": "orb", "weak": "head", "sweep": 90.0, "time": 1.15, "track": 2.4, "lock": 0.7, "windup": 1.3, "recover": 1.4, "damage": 30.0, "log": "strahl"},
			"mortar": {"shape": "rain", "high": true, "area": true, "reach": 2.0, "count": 5, "count_overclock": 7, "pylons": 2, "then": "charge", "windup": 1.3, "recover": 1.0, "damage": 20.0, "log": "moerser"},
		},
		# Mehrfach genannt = häufiger.
		"pattern": {
			"behind": ["tail", "tail", "slam"],
			"near": ["slam", "slam", "bite", "bite", "charge", "beam", "mortar"],
			"far": ["charge", "charge", "beam", "beam", "mortar"],
			"overclock": ["bite", "beam"],
		},
		# Alpha im Nest: überschreibt Werte, parts kommen dazu.
		"alpha": {
			"name": "Alpha-Rammbock", "loot": {"Schrott": 8, "Titan-Systemkern": 1, "Alpha-Systemkern": 1}, "hp": 17800.0, "size": 1.2, "damage": 1.3,
			"parts": {
				"spike": {"name": "Alpha-Dorn", "kind": "break", "offset": Vector3(0, 0, 0.9), "hp": 1100.0, "drop": "Alpha-Dorn"},
			},
		},
	},
	# Gast in dieser Welt: kein Nest, eigene Route gegen die des Rammbocks. Kabelbrand: Seine Kabel glühen durch.
	"marder": {
		"name": "Drahtmarder",
		"model": "marder", "element": "fire",
		"color": Color("d4382a"),
		"route": ["pipes", "crater", "wreck", "crater", "grove", "field", "basin"],
		"hp": 10000.0, "show_all": true, "size": 1.0, "damage": 1.0, "radius": 1.6, "spot_height": 1.25,
		"speed": 6.4, "turn": 4.5, "pause": [0.9, 1.7], "keep": 3.0,
		"stagger": 380.0,                   # leicht gebaut: Wucht wirft ihn schneller um
		"orbit": 6.0,                       # umkreist den Spieler in diesem Abstand
		"hop": {"near": 4.6, "wait": 5.0},  # springt weg, wenn man ihm auf die Pelle rückt
		"lame": 0.13,                       # je abgetrenntem Teil so viel langsamer
		"loot": {"Schrott": 5, "Feuer-Systemkern": 1}, "credits": 25,
		"parts": {
			"mask": {"name": "Maske", "kind": "break", "offset": Vector3(0, 0, 2.3), "hp": 800.0, "drop": "Panzersplitter"},
			"crest": {"name": "Rückenkamm", "kind": "break", "offset": Vector3(0, 0, -0.3), "hp": 700.0, "drop": "Panzersplitter"},
			"left": {"name": "Sichel links", "kind": "sever", "offset": Vector3(1.5, 0, 0.9), "hp": 800.0, "drop": "Sichelklinge"},
			"right": {"name": "Sichel rechts", "kind": "sever", "offset": Vector3(-1.5, 0, 0.9), "hp": 800.0, "drop": "Sichelklinge"},
			"tip": {"name": "Schweifspitze", "kind": "sever", "offset": Vector3(0, 0, -4.0), "hp": 650.0, "drop": "Peitschenspitze"},
			"tail": {"name": "Schweifkabel", "kind": "sever", "after": "tip", "offset": Vector3(0, 0, -2.7), "hp": 850.0, "drop": "Drahtspule"},
		},
		"attacks": {
			"claw": {"shape": "cone", "reach": 4.6, "arc": 130.0, "windup": 0.6, "recover": 0.9, "damage": 18.0, "log": "kralle"},
			"spin": {"shape": "circle", "reach": 4.8, "needs": ["left", "right"], "windup": 0.8, "recover": 1.1, "damage": 24.0, "log": "sichelkreis"},
			"whip": {"shape": "cone", "reach": 7.0, "arc": 150.0, "back": true, "needs": "tail", "burns": 3.0, "windup": 0.7, "recover": 0.9, "damage": 16.0, "log": "peitsche"},
			"leap": {"shape": "dash", "air": true, "length": 10.0, "speed": 21.0, "track": 8.0, "windup": 0.75, "recover": 1.1, "damage": 22.0, "log": "hechtsprung"},
			"zigzag": {"shape": "dash", "air": true, "glow": "legs", "weak": "body", "length": 10.0, "speed": 23.0, "track": 9.0, "repeat": 3, "again": 0.6, "flames": true, "windup": 1.3, "recover": 1.8, "damage": 20.0, "log": "zickzack"},
			"wires": {"shape": "beam", "glow": "orb", "weak": "body", "fan": [-28.0, 0.0, 28.0], "track": 5.0, "burns": 4.0, "windup": 1.3, "recover": 1.2, "damage": 18.0, "log": "drahtfaecher"},
		},
		"pattern": {
			"behind": ["whip", "whip", "leap"],
			"near": ["claw", "claw", "spin", "leap", "zigzag", "wires"],
			"far": ["leap", "leap", "zigzag", "wires"],
		},
	},
}

## Übungsgegner zuhause: unzerstörbar, lädt ständig auf, siehe Boss._practice().
static var PRACTICE := {
	"name": "Prüfstand", "model": "pruefstand", "practice": true,
	"hp": 100000.0, "size": 1.0, "damage": 0.0, "radius": 1.3, "stagger": 1.0, "fall": 2.0, "spot_height": 1.5,
	"pause": [3.0, 3.0],  # dazu 1,3 s Aufladen und Nachlauf: etwa alle 5 s
	"parts": {
		"plate": {"name": "Panzerplatte", "kind": "break", "offset": Vector3(1.45, 0, 0.1), "hp": 700.0, "drop": ""},
		"cable": {"name": "Kabelarm", "kind": "sever", "offset": Vector3(-1.45, 0, 0.1), "hp": 700.0, "drop": ""},
		"leak": {"name": "Offene Stelle", "kind": "sever", "open": true, "offset": Vector3(0, 0, 1.3), "hp": 1.0, "drop": ""},
	},
	"attacks": {"pulse": {"shape": "circle", "glow": "ring", "weak": "body", "windup": 1.3, "recover": 0.7, "log": "pruefstand"}},
}

## Eigene Kopie der Daten für ein Exemplar.
static func make(id: String, alpha: bool) -> Dictionary:
	var d: Dictionary = (PRACTICE if id == "pruefstand" else DEFS[id]).duplicate(true)
	if alpha:
		var more: Dictionary = d.alpha
		d.parts.merge(more.get("parts", {}))
		more.erase("parts")
		d.merge(more, true)
	d.get_or_add("element", "titan")
	for p in d.parts.values():
		p["nodes"] = []
		p["full"] = p.hp
		p.get_or_add("element", d.element)
	return d
