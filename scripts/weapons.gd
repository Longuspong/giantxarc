class_name Weapons
## Alle Waffenwerte an einer Stelle zum Tunen.
## Angriff: windup/recover in s, damage, mix (Anteile der Schadensarten, siehe damage.gd),
## stagger (Wucht), range, arc (Grad), lunge (Vorwärtsschritt in m), pose (Haltung in monarc.gd).
## cancel = per Ausweichen abbrechbar, interrupts = unterbricht aufgeladene Giant-Angriffe.
## aim = so viele Grad neben dem Stick zieht ein passendes Teil den Schlag noch zu sich.

## Jeder Schlag macht ein bisschen Schnitt und Bruch, damit jede Waffe jedes Teil abbekommt.
const SLASH := {"slash": 0.85, "break": 0.15}
const BREAK := {"break": 0.85, "slash": 0.15}
const CORE := {"core": 0.7, "slash": 0.2, "break": 0.1}
const SMASH := {"break": 0.6, "core": 0.2, "slash": 0.2}

## move = Tempo mit gezogener Waffe, run = mit weggesteckter. crit = Grundchance, gain = Leiste je Treffer,
## skill = Beschriftung der Fähigkeit, chain = leichte und schwere Angriffe teilen sich eine Kombo.
const DEFS := {
	"blades": {
		"name": "Doppelklingen", "short": "Klingen",
		"desc": "Kernschaden, immer in Bewegung. Ausweichen ist ein Schnitt-Dash: Er trennt Teile ab, schützt aber nicht. Trifft er, ist ein zweiter frei.\nFähigkeit: Überladen (schneller, mehr Krits).",
		"meter_name": "ÜBERLADUNG", "meter_max": 100.0, "gain": 3.0, "skill": "ÜBERLADEN",
		"move": 6.4, "run": 7.2, "crit": 0.2, "chain": false, "heavy": false, "aim": 55.0,
	},
	"sword": {
		"name": "Trennschwert", "short": "Schwert",
		"desc": "Leicht trennt ab, schwer bricht und unterbricht aufgeladene Angriffe. Nach der Rolle: Ausfallstoß oder Rollhieb.\nFähigkeit: drei Haltungen, wenn die Wut voll ist.",
		"meter_name": "WUT", "meter_max": 100.0, "gain": 2.5, "skill": "HALTUNG",
		"move": 6.0, "run": 6.6, "crit": 0.0, "chain": true, "heavy": true, "aim": 40.0,
	},
	"hammer": {
		"name": "Stanzhammer", "short": "Hammer",
		"desc": "Bricht Panzer. Schwer: halten und loslassen, unterbricht aufgeladene Angriffe. Die 3er-Kombo lädt Patronen für volle Schläge.\nFähigkeit: Impuls, unterbricht alles Aufgeladene im Umkreis.",
		"meter_name": "DRUCKPATRONEN", "meter_max": 3.0, "gain": 1.0, "skill": "IMPULS",
		"move": 5.8, "run": 5.8, "crit": 0.0, "chain": false, "heavy": true, "aim": 25.0,
	},
	"axe": {
		"name": "Klingenaxt", "short": "Axt",
		"desc": "Vier schwere Schnitte, gehalten sind der erste und letzte aufgeladen. SCHWER halten blockt. Lässt du genau beim Treffer los, konterst du.\nFähigkeit: Vergeltung, zwei Sekunden drehend vorwärts.",
		"meter_name": "VERGELTUNG", "meter_max": 100.0, "gain": 2.0, "skill": "VERGELTUNG",
		"move": 5.8, "run": 6.4, "crit": 0.0, "chain": false, "heavy": true, "aim": 35.0,
	},
}

## Klingenaxt: blocken und kontern. Kosten und Leiste je abgefangenem Schadenspunkt, parry = so früh darf man loslassen.
const AXE := {"block_cost": 0.9, "block_fill": 1.3, "parry": 0.24, "walk": 2.6}
const COUNTER := {"windup": 0.07, "recover": 0.5, "damage": 210, "mix": CORE, "stagger": 130, "range": 3.9, "arc": 200, "lunge": 1.2, "pose": "reap_r", "interrupts": true}
const RELEASE := {"windup": 0.34, "recover": 0.5, "damage": 84, "mix": SLASH, "stagger": 40, "range": 3.6, "arc": 360, "lunge": 0.5, "pose": "reap_r"}
const REVENGE := {"time": 2.0, "every": 0.28, "speed": 4.6, "share": 0.6, "damage": 62, "mix": SLASH, "stagger": 14, "range": 3.3, "arc": 360}
const HOLD := {"time": 0.5, "more": 0.6}  # gehaltener Schlag: so lange, so viel stärker

const CRIT_FACTOR := 2.0
const OVERDRIVE := {"time": 8.0, "speed": 1.3, "crit": 0.3}
const SPRINT := 1.35         # Rennen mit weggesteckter Waffe
const DRAW_TIME := 0.35
const HOLSTER_TIME := 0.5

## Ausweichen. safe = so lange unverwundbar.
const DODGE := {
	"blades": {"label": "DASH", "length": 5.5, "time": 0.34, "safe": 0.0, "pose": "spin"},
	"sword": {"label": "ROLLE", "length": 4.8, "time": 0.42, "safe": 0.3, "pose": "roll"},
	"hammer": {"label": "DASH", "length": 4.8, "time": 0.32, "safe": 0.27, "pose": "dash"},
	"axe": {"label": "SCHRITT", "length": 3.4, "time": 0.26, "safe": 0.22, "pose": "dash"},
}
## Schnitt-Dash der Klingen: geht durch den Gegner hindurch. Der zweite ist frei, wenn der erste trifft.
const DASH := [
	{"damage": 32, "mix": SLASH, "stagger": 7, "range": 1.7},
	{"damage": 48, "mix": SLASH, "stagger": 10, "range": 1.9, "length": 3.7, "time": 0.26},
]
const DASH_WINDOW := 0.9     # so lange bleibt der zweite Dash frei

const LIGHT := {
	"blades": [
		{"windup": 0.15, "recover": 0.28, "damage": 20, "mix": CORE, "stagger": 7, "range": 2.1, "arc": 110, "lunge": 0.5, "pose": "cut_r", "cancel": true},
		{"windup": 0.14, "recover": 0.28, "damage": 20, "mix": CORE, "stagger": 7, "range": 2.1, "arc": 110, "lunge": 0.5, "pose": "cut_l", "cancel": true},
		{"windup": 0.15, "recover": 0.3, "damage": 24, "mix": CORE, "stagger": 8, "range": 2.2, "arc": 110, "lunge": 0.6, "pose": "cut_r", "cancel": true},
		{"windup": 0.28, "recover": 0.46, "damage": 46, "mix": CORE, "stagger": 17, "range": 2.5, "arc": 130, "lunge": 0.9, "pose": "scissor", "cancel": true},
	],
	# Kleine Säbelschwünge, dann ein Stich.
	"sword": [
		{"windup": 0.2, "recover": 0.34, "damage": 30, "mix": SLASH, "stagger": 9, "range": 2.8, "arc": 120, "lunge": 0.7, "pose": "saber_r", "cancel": true},
		{"windup": 0.2, "recover": 0.34, "damage": 30, "mix": SLASH, "stagger": 9, "range": 2.8, "arc": 120, "lunge": 0.7, "pose": "saber_l", "cancel": true},
		{"windup": 0.28, "recover": 0.46, "damage": 52, "mix": SLASH, "stagger": 16, "range": 3.3, "arc": 50, "lunge": 1.3, "pose": "stab", "cancel": true},
	],
	"hammer": [
		{"windup": 0.34, "recover": 0.38, "damage": 56, "mix": SMASH, "stagger": 24, "range": 2.8, "arc": 120, "lunge": 0.4, "pose": "hammer"},
		{"windup": 0.36, "recover": 0.4, "damage": 66, "mix": SMASH, "stagger": 27, "range": 2.8, "arc": 140, "lunge": 0.4, "pose": "hammer"},
		{"windup": 0.54, "recover": 0.62, "damage": 106, "mix": SMASH, "stagger": 50, "range": 3.0, "arc": 120, "lunge": 0.8, "pose": "hammer", "loads": true},
	],
	# hold = lässt sich gehalten aufladen.
	"axe": [
		{"windup": 0.5, "recover": 0.46, "damage": 98, "mix": SLASH, "stagger": 38, "range": 3.5, "arc": 80, "lunge": 1.0, "pose": "over", "hold": true},
		{"windup": 0.4, "recover": 0.4, "damage": 74, "mix": SLASH, "stagger": 24, "range": 3.4, "arc": 230, "lunge": 0.9, "pose": "reap_r"},
		{"windup": 0.4, "recover": 0.42, "damage": 78, "mix": SLASH, "stagger": 26, "range": 3.4, "arc": 230, "lunge": 0.9, "pose": "reap_l"},
		{"windup": 0.56, "recover": 0.62, "damage": 124, "mix": SLASH, "stagger": 48, "range": 3.6, "arc": 90, "lunge": 1.3, "pose": "upper", "hold": true},
	],
}

## Der Hammer lädt stattdessen auf, siehe HAMMER_CHARGE, die Axt blockt. Die Klingen haben keinen.
const HEAVY := {
	"sword": [
		{"windup": 0.48, "recover": 0.46, "damage": 76, "mix": BREAK, "stagger": 32, "range": 3.1, "arc": 100, "lunge": 0.8, "pose": "chop", "interrupts": true},
		{"windup": 0.48, "recover": 0.46, "damage": 82, "mix": BREAK, "stagger": 34, "range": 3.1, "arc": 200, "lunge": 1.0, "pose": "sweep", "interrupts": true},
		{"windup": 0.62, "recover": 0.62, "damage": 128, "mix": BREAK, "stagger": 58, "range": 3.3, "arc": 110, "lunge": 1.4, "pose": "leap", "interrupts": true},
	],
}

## Übergänge des Schwerts: A A S, S A und die Schläge direkt aus der Rolle.
const LINKS := {
	"up": {"windup": 0.32, "recover": 0.5, "damage": 92, "mix": BREAK, "stagger": 40, "range": 3.1, "arc": 110, "lunge": 0.9, "pose": "rise", "interrupts": true},
	"back": {"windup": 0.15, "recover": 0.32, "damage": 34, "mix": SLASH, "stagger": 10, "range": 2.9, "arc": 140, "lunge": 0.6, "pose": "saber_l", "cancel": true},
	"thrust": {"windup": 0.14, "recover": 0.4, "damage": 58, "mix": CORE, "stagger": 14, "range": 3.4, "arc": 50, "lunge": 2.4, "pose": "stab", "cancel": true},
	"rollcut": {"windup": 0.34, "recover": 0.5, "damage": 88, "mix": BREAK, "stagger": 38, "range": 3.2, "arc": 110, "lunge": 1.6, "pose": "leap", "interrupts": true},
	# Klingen: aus dem Dash direkt in den Scherenschnitt.
	"scissor": {"windup": 0.14, "recover": 0.42, "damage": 42, "mix": CORE, "stagger": 13, "range": 2.5, "arc": 130, "lunge": 0.7, "pose": "scissor", "cancel": true},
}

## Haltungen des Schwerts: Taste nach der Fähigkeitstaste -> Wirkung.
const STANCE_TIME := 20.0
const STANCE_PICK := 2.0     # so lange darf man wählen
## mix = Schadensart aller Schläge, attack/heavy = eigene Schlagfolge statt der normalen.
const STANCES := {
	"attack": {"id": "speed", "name": "SPEED", "info": "alles Schnitt, schwer wird zu schnellen Katana-Schnitten", "mix": SLASH, "light_speed": 1.2, "heavy": [
		{"windup": 0.3, "recover": 0.28, "damage": 54, "mix": SLASH, "stagger": 24, "range": 3.3, "arc": 160, "lunge": 1.5, "pose": "iai", "interrupts": true},
		{"windup": 0.2, "recover": 0.28, "damage": 43, "mix": SLASH, "stagger": 20, "range": 3.0, "arc": 110, "lunge": 0.6, "pose": "kesa", "interrupts": true},
		{"windup": 0.2, "recover": 0.28, "damage": 43, "mix": SLASH, "stagger": 20, "range": 3.0, "arc": 110, "lunge": 0.6, "pose": "gyaku", "interrupts": true},
		{"windup": 0.32, "recover": 0.5, "damage": 80, "mix": SLASH, "stagger": 38, "range": 3.6, "arc": 150, "lunge": 2.6, "pose": "iai", "interrupts": true},
	]},
	"heavy": {"id": "rupture", "name": "RUPTURE", "info": "alles Bruch, leicht wird zu Sprungdrehungen, schwer wirft Wellen", "mix": BREAK, "stagger": 1.3, "wave": 0.15, "attack": [
		{"windup": 0.38, "recover": 0.32, "damage": 64, "mix": BREAK, "stagger": 28, "range": 3.2, "arc": 220, "lunge": 1.0, "pose": "whirl_r", "cancel": true},
		{"windup": 0.17, "recover": 0.28, "damage": 30, "mix": BREAK, "stagger": 10, "range": 2.8, "arc": 120, "lunge": 0.5, "pose": "saber_l", "cancel": true},
		{"windup": 0.38, "recover": 0.32, "damage": 64, "mix": BREAK, "stagger": 28, "range": 3.2, "arc": 220, "lunge": 1.0, "pose": "whirl_l", "cancel": true},
		{"windup": 0.17, "recover": 0.28, "damage": 30, "mix": BREAK, "stagger": 10, "range": 2.8, "arc": 120, "lunge": 0.5, "pose": "saber_r", "cancel": true},
	]},
	"skill": {"id": "energy", "name": "ENERGY", "info": "alles Kern, Stiche und Hiebe im Wechsel", "mix": CORE, "attack": [
		{"windup": 0.15, "recover": 0.24, "damage": 20, "mix": CORE, "stagger": 5, "range": 3.3, "arc": 50, "lunge": 0.7, "pose": "stab", "cancel": true},
		{"windup": 0.17, "recover": 0.26, "damage": 22, "mix": CORE, "stagger": 7, "range": 2.8, "arc": 120, "lunge": 0.5, "pose": "saber_r", "cancel": true},
		{"windup": 0.15, "recover": 0.24, "damage": 20, "mix": CORE, "stagger": 5, "range": 3.3, "arc": 50, "lunge": 0.7, "pose": "stab", "cancel": true},
		{"windup": 0.17, "recover": 0.26, "damage": 22, "mix": CORE, "stagger": 7, "range": 2.8, "arc": 120, "lunge": 0.5, "pose": "saber_l", "cancel": true},
	], "heavy": [
		{"windup": 0.5, "recover": 0.5, "damage": 68, "mix": CORE, "stagger": 38, "range": 3.7, "arc": 50, "lunge": 2.4, "pose": "pierce", "interrupts": true},
		{"windup": 0.54, "recover": 0.5, "damage": 74, "mix": CORE, "stagger": 46, "range": 3.2, "arc": 150, "lunge": 1.4, "pose": "cleave", "interrupts": true},
		{"windup": 0.64, "recover": 0.62, "damage": 104, "mix": CORE, "stagger": 66, "range": 3.8, "arc": 60, "lunge": 2.8, "pose": "pierce", "interrupts": true},
	]},
}

## Schlagfolge einer Taste (attack, heavy), in einer Haltung deren eigene.
static func moves(weapon: String, kind: String, stance: Dictionary) -> Array:
	return stance[kind] if stance.has(kind) else (LIGHT if kind == "attack" else HEAVY)[weapon]

## Die Wut sinkt erst nach einer Weile ohne Treffer.
const RAGE_CALM := 4.0
const RAGE_LOSS := 5.0

## Kleine Energiewelle der Rupture Stance, siehe wave.gd.
const WAVE := {"range": 7.5, "arc": 44.0}
const WAVE_SPEED := 22.0

## Ladestufen 0..3: benötigte Haltezeit und Schlagwerte. Aufladen kostet Ausdauer je s; ist sie leer, schlägt er zu.
## aim 0 = geht genau dahin, wohin man den Stick drückt.
const HAMMER_CHARGE_COST := 14.0
const HAMMER_CHARGE_TIMES := [0.0, 0.5, 1.1, 1.8]
const HAMMER_CHARGE := [
	{"windup": 0.36, "recover": 0.5, "damage": 62, "mix": SMASH, "stagger": 28, "range": 3.0, "arc": 120, "lunge": 0.3, "pose": "hammer", "interrupts": true, "aim": 0.0},
	{"windup": 0.2, "recover": 0.55, "damage": 114, "mix": SMASH, "stagger": 54, "range": 3.2, "arc": 130, "lunge": 0.8, "pose": "hammer", "interrupts": true, "aim": 0.0},
	{"windup": 0.2, "recover": 0.65, "damage": 182, "mix": SMASH, "stagger": 90, "range": 3.4, "arc": 150, "lunge": 1.0, "pose": "hammer", "interrupts": true, "aim": 0.0},
	{"windup": 0.2, "recover": 0.8, "damage": 276, "mix": SMASH, "stagger": 140, "range": 3.8, "arc": 360, "lunge": 1.2, "pose": "hammer", "interrupts": true, "aim": 0.0},
]
const IMPULSE := {"cooldown": 18.0, "range": 7.0, "speed": 20.0, "stagger": 90.0}  # Welle, siehe impulse.gd

## Kombo-Tabelle (Pause und Werkbank): [Eingabe, was passiert, Schadensart].
## L = SCHLAG, S = SCHWER, D = Ausweichen, F = Fähigkeit.
const GUIDE := {
	"blades": [
		["L L L L", "Drei Schnitte aus der Hüfte, dann Scherenschnitt", "core"],
		["D", "Schnitt-Dash durch den Giant hindurch, kein Schutz", "slash"],
		["D (trifft)  D", "Zweiter Dash: kostenlos, kürzer, stärker", "slash"],
		["D  L", "Aus dem Dash direkt in den Scherenschnitt", "core"],
		["F", "Überladen: 8 s schneller, mehr Krits", ""],
		["", "Alles jederzeit mit D abbrechbar.\nLädt der Giant auf, zählt die leuchtende Stelle als offen.", ""],
	],
	"sword": [
		["L L L", "Zwei Säbelschwünge, dann Stich", "slash"],
		["S S S", "Hieb, Rundumhieb, Sprunghieb. Jeder unterbricht", "break"],
		["L L S", "Schneller Aufwärtshieb, unterbricht", "break"],
		["S L", "Rückhandschnitt, hält die Kombo am Laufen", "slash"],
		["D  L", "Rolle, dann Ausfallstoß", "core"],
		["D  S", "Rolle, dann Rollhieb, unterbricht", "break"],
		["F  L", "SPEED, 20 s: schwer wird zu schnellen Katana-Schnitten,\ndie am leichtesten unterbrechen", "slash"],
		["F  S", "RUPTURE, 20 s: leicht wird zu Sprungdrehung und Zwischenhieb,\nschwer wirft Wellen durch mehrere Teile", "break"],
		["F  F", "ENERGY, 20 s: Stiche und Hiebe, leicht schnell, schwer mit vollem Körper", "core"],
	],
	"hammer": [
		["L L L", "Drei Schläge, der dritte lädt eine Druckpatrone", "break"],
		["S halten, loslassen", "Drei Ladestufen, unterbricht. Geht genau dahin, wohin du drückst", "break"],
		["", "Ab Stufe 2 zündet eine Patrone: +50 % Schaden.\nIst die Ausdauer leer, schlägt er von selbst zu.", ""],
		["D", "Kurzer Sprung mit Schutz", ""],
		["F", "Impuls: Die Welle unterbricht Aufgeladenes, sobald sie es erreicht", ""],
	],
	"axe": [
		["L L L L", "Überkopf, zwei Drehschläge, Aufwärtsschnitt", "slash"],
		["L gehalten", "Dieselbe Kombo, der erste und der letzte Schlag voll aufgeladen", "slash"],
		["S halten", "Block nach vorn. Jeder Treffer kostet Ausdauer und füllt die Leiste", ""],
		["S loslassen", "Rundumschlag", "slash"],
		["  genau beim Treffer", "Konter: kein Schaden für dich, viel Kernschaden, unterbricht", "core"],
		["D", "Kurzer Seitschritt mit Schutz", ""],
		["F", "Vergeltung: 2 s drehend vorwärts, du lenkst", "slash"],
	],
}
