class_name Weapons
## Alle Waffenwerte an einer Stelle zum Tunen.
## Angriff: windup/recover in s, damage, part (Teileschaden-Faktor), stagger,
## range, arc (Grad), lunge (Vorwärtsschritt in m).

const DEFS := {
	"blades": {
		"name": "Trennklingen",
		"desc": "Schnell. 4er-Kombo, lädt Überladung auf.\nSchwer: Kreuzschnitt. Bei voller Leiste: Überladen (8 s schneller).",
		"meter_name": "ÜBERLADUNG",
		"move": 7.2,
		"material": "Phasenlegierung",
	},
	"hammer": {
		"name": "Stanzhammer",
		"desc": "Hart. 3er-Kombo lädt Druckpatronen.\nSchwer: halten und loslassen (3 Stufen). Bricht Teile, betäubt.",
		"meter_name": "DRUCKPATRONEN",
		"move": 5.8,
		"material": "Fabrikstahl",
	},
}

const BLADE_LIGHT := [
	{"windup": 0.07, "recover": 0.13, "damage": 14, "part": 1.2, "stagger": 4, "range": 2.3, "arc": 110, "lunge": 0.5},
	{"windup": 0.06, "recover": 0.13, "damage": 14, "part": 1.2, "stagger": 4, "range": 2.3, "arc": 110, "lunge": 0.5},
	{"windup": 0.08, "recover": 0.15, "damage": 18, "part": 1.2, "stagger": 5, "range": 2.4, "arc": 130, "lunge": 0.6},
	{"windup": 0.16, "recover": 0.28, "damage": 34, "part": 1.3, "stagger": 10, "range": 2.8, "arc": 160, "lunge": 1.1},
]
const BLADE_HEAVY := {"windup": 0.22, "recover": 0.3, "damage": 46, "part": 1.5, "stagger": 12, "range": 2.7, "arc": 140, "lunge": 1.4}

## Mehr Schaden als die Klingen, weil der Hammer langsam und unbeweglich ist.
const HAMMER_LIGHT := [
	{"windup": 0.26, "recover": 0.3, "damage": 50, "part": 0.80, "stagger": 16, "range": 2.8, "arc": 120, "lunge": 0.4},
	{"windup": 0.28, "recover": 0.32, "damage": 60, "part": 0.80, "stagger": 18, "range": 2.8, "arc": 140, "lunge": 0.4},
	{"windup": 0.42, "recover": 0.5, "damage": 98, "part": 0.96, "stagger": 34, "range": 3.0, "arc": 120, "lunge": 0.8},
]
## Ladestufen 0..3: benötigte Haltezeit und Schlagwerte.
const HAMMER_CHARGE_TIMES := [0.0, 0.45, 1.0, 1.7]
const HAMMER_CHARGE := [
	{"windup": 0.18, "recover": 0.4, "damage": 56, "part": 0.96, "stagger": 20, "range": 3.0, "arc": 120, "lunge": 0.3},
	{"windup": 0.16, "recover": 0.45, "damage": 106, "part": 1.12, "stagger": 40, "range": 3.2, "arc": 130, "lunge": 0.8},
	{"windup": 0.16, "recover": 0.55, "damage": 169, "part": 1.28, "stagger": 70, "range": 3.4, "arc": 150, "lunge": 1.0},
	{"windup": 0.16, "recover": 0.7, "damage": 262, "part": 1.44, "stagger": 110, "range": 3.8, "arc": 360, "lunge": 1.2},
]
