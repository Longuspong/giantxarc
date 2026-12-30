class_name Weapons
## Alle Waffenwerte an einer Stelle zum Tunen.
## Angriff: windup/recover in s, damage, part (Teileschaden-Faktor), stagger,
## range, arc (Grad), lunge (Vorwärtsschritt in m), pose (Haltung in monarc.gd),
## again (zweiter Treffer nach so vielen s).

## crit = Grundchance auf doppelten Schaden, gain = Leiste je Treffer,
## special = Beschriftung der schweren Taste bei voller Leiste,
## mix = leichte und schwere Angriffe teilen sich eine Kombo.
const DEFS := {
	"blades": {
		"name": "Doppelklingen", "short": "Klingen",
		"desc": "Sehr schnell, trifft kritisch. Schwer: Drehsprung.\nVolle Leiste: Überladen (8 s schneller, mehr Krits).",
		"meter_name": "ÜBERLADUNG", "meter_max": 100.0, "gain": 7.0, "special": "ÜBERLADEN",
		"move": 7.2, "crit": 0.2, "mix": false,
	},
	"sword": {
		"name": "Trennschwert", "short": "Schwert",
		"desc": "Leichte Drehschläge und schwere Hiebe, frei mischbar.\nVolle Leiste: Druckwelle, macht 30 s verwundbar.",
		"meter_name": "DRUCKWELLE", "meter_max": 100.0, "gain": 2.5, "special": "DRUCKWELLE",
		"move": 6.6, "crit": 0.0, "mix": true,
	},
	"hammer": {
		"name": "Stanzhammer", "short": "Hammer",
		"desc": "Langsam und hart. Schwer: halten und loslassen.\nDie 3er-Kombo lädt Patronen für volle Schläge.",
		"meter_name": "DRUCKPATRONEN", "meter_max": 3.0, "gain": 1.0, "special": "",
		"move": 5.8, "crit": 0.0, "mix": false,
	},
}

const CRIT_FACTOR := 2.0
const OVERDRIVE := {"time": 8.0, "speed": 1.3, "crit": 0.3}

const LIGHT := {
	"blades": [
		{"windup": 0.07, "recover": 0.13, "damage": 8, "part": 1.75, "stagger": 4, "range": 2.1, "arc": 110, "lunge": 0.5, "pose": "cut_r"},
		{"windup": 0.06, "recover": 0.13, "damage": 8, "part": 1.75, "stagger": 4, "range": 2.1, "arc": 110, "lunge": 0.5, "pose": "cut_l"},
		{"windup": 0.08, "recover": 0.15, "damage": 11, "part": 1.65, "stagger": 5, "range": 2.2, "arc": 130, "lunge": 0.6, "pose": "scissor"},
		{"windup": 0.16, "recover": 0.28, "damage": 20, "part": 1.8, "stagger": 10, "range": 2.6, "arc": 160, "lunge": 1.1, "pose": "whirl"},
	],
	# Drehschläge, die nach vorn tragen.
	"sword": [
		{"windup": 0.16, "recover": 0.24, "damage": 22, "part": 1.3, "stagger": 7, "range": 2.9, "arc": 200, "lunge": 1.5, "pose": "turn_r"},
		{"windup": 0.16, "recover": 0.24, "damage": 22, "part": 1.3, "stagger": 7, "range": 2.9, "arc": 200, "lunge": 1.5, "pose": "turn_l"},
		{"windup": 0.24, "recover": 0.36, "damage": 37, "part": 1.3, "stagger": 14, "range": 3.1, "arc": 360, "lunge": 2.0, "pose": "turn_r"},
	],
	## Mehr Schaden als die Klingen, weil der Hammer langsam und unbeweglich ist.
	"hammer": [
		{"windup": 0.26, "recover": 0.3, "damage": 50, "part": 0.80, "stagger": 16, "range": 2.8, "arc": 120, "lunge": 0.4, "pose": "hammer"},
		{"windup": 0.28, "recover": 0.32, "damage": 60, "part": 0.80, "stagger": 18, "range": 2.8, "arc": 140, "lunge": 0.4, "pose": "hammer"},
		{"windup": 0.42, "recover": 0.5, "damage": 98, "part": 0.96, "stagger": 34, "range": 3.0, "arc": 120, "lunge": 0.8, "pose": "hammer", "loads": true},
	],
}

## Der Hammer lädt stattdessen auf, siehe HAMMER_CHARGE.
const HEAVY := {
	"blades": [
		{"windup": 0.2, "again": 0.15, "recover": 0.38, "damage": 15, "part": 1.8, "stagger": 7, "range": 2.4, "arc": 360, "lunge": 1.4, "pose": "hop"},
	],
	# Je später in der Kombo, desto härter: leichte Schläge davor führen schneller zum dritten Hieb.
	"sword": [
		{"windup": 0.34, "recover": 0.36, "damage": 50, "part": 1.2, "stagger": 20, "range": 3.1, "arc": 100, "lunge": 0.7, "pose": "chop"},
		{"windup": 0.34, "recover": 0.36, "damage": 54, "part": 1.2, "stagger": 22, "range": 3.1, "arc": 130, "lunge": 0.7, "pose": "rise"},
		{"windup": 0.48, "recover": 0.5, "damage": 84, "part": 1.3, "stagger": 40, "range": 3.3, "arc": 110, "lunge": 1.1, "pose": "chop"},
	],
}

## Druckwelle des Schwerts: fliegt als Fächer nach vorn, trifft jeden Gegner einmal.
const WAVE := {"windup": 0.5, "recover": 0.45, "damage": 260, "part": 1.0, "stagger": 60, "range": 11.0, "arc": 56, "lunge": 0.4, "pose": "wave", "wave": true}
const WAVE_SPEED := 26.0
const EXPOSE_TIME := 30.0
const EXPOSE_FACTOR := 1.2

## Ladestufen 0..3: benötigte Haltezeit und Schlagwerte.
const HAMMER_CHARGE_TIMES := [0.0, 0.45, 1.0, 1.7]
const HAMMER_CHARGE := [
	{"windup": 0.18, "recover": 0.4, "damage": 56, "part": 0.96, "stagger": 20, "range": 3.0, "arc": 120, "lunge": 0.3, "pose": "hammer"},
	{"windup": 0.16, "recover": 0.45, "damage": 106, "part": 1.12, "stagger": 40, "range": 3.2, "arc": 130, "lunge": 0.8, "pose": "hammer"},
	{"windup": 0.16, "recover": 0.55, "damage": 169, "part": 1.28, "stagger": 70, "range": 3.4, "arc": 150, "lunge": 1.0, "pose": "hammer"},
	{"windup": 0.16, "recover": 0.7, "damage": 262, "part": 1.44, "stagger": 110, "range": 3.8, "arc": 360, "lunge": 1.2, "pose": "hammer"},
]
