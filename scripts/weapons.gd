class_name Weapons
## Alle Waffenwerte an einer Stelle zum Tunen.
## Angriff: windup/recover in s, damage, mix (Anteile der Schadensarten, siehe damage.gd),
## stagger (Wucht), range, arc (Grad), lunge (Vorwärtsschritt in m), pose (Haltung in monarc.gd).
## cancel = per Ausweichen abbrechbar, interrupts = unterbricht aufgeladene Giant-Angriffe.

const SLASH := {"slash": 1.0}
const BREAK := {"break": 1.0}
const CORE := {"core": 1.0}
const SMASH := {"break": 0.75, "core": 0.25}

## move = Tempo mit gezogener Waffe, run = mit weggesteckter. crit = Grundchance, gain = Leiste je Treffer,
## skill = Beschriftung der Fähigkeit, chain = leichte und schwere Angriffe teilen sich eine Kombo.
const DEFS := {
	"blades": {
		"name": "Doppelklingen", "short": "Klingen", "element": "titan",
		"desc": "Kernschaden, immer in Bewegung. Ausweichen ist ein Schnitt-Dash: Er trennt Teile ab, schützt aber nicht. Trifft er, ist ein zweiter frei.\nFähigkeit: Überladen (schneller, mehr Krits).",
		"meter_name": "ÜBERLADUNG", "meter_max": 100.0, "gain": 3.0, "skill": "ÜBERLADEN",
		"move": 6.4, "run": 7.2, "crit": 0.2, "chain": false, "heavy": false,
	},
	"sword": {
		"name": "Trennschwert", "short": "Schwert", "element": "titan",
		"desc": "Leicht trennt ab, schwer bricht und unterbricht aufgeladene Angriffe. Nach der Rolle: Ausfallstoß oder Rollhieb.\nFähigkeit: drei Haltungen, wenn die Wut voll ist.",
		"meter_name": "WUT", "meter_max": 100.0, "gain": 2.5, "skill": "HALTUNG",
		"move": 6.0, "run": 6.6, "crit": 0.0, "chain": true, "heavy": true,
	},
	"hammer": {
		"name": "Stanzhammer", "short": "Hammer", "element": "titan",
		"desc": "Bricht Panzer. Schwer: halten und loslassen, das kostet Ausdauer. Die 3er-Kombo lädt Patronen für volle Schläge.\nFähigkeit: Impuls, unterbricht aufgeladene Angriffe.",
		"meter_name": "DRUCKPATRONEN", "meter_max": 3.0, "gain": 1.0, "skill": "IMPULS",
		"move": 5.8, "run": 5.8, "crit": 0.0, "chain": false, "heavy": true,
	},
}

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
}

## Der Hammer lädt stattdessen auf, siehe HAMMER_CHARGE. Die Klingen haben keinen.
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
const STANCES := {
	"attack": {"id": "speed", "name": "SPEED", "info": "leicht schneller, mehr Schnitt", "light_speed": 1.3, "slash": 1.3},
	"heavy": {"id": "rupture", "name": "RUPTURE", "info": "schwer wirft Wellen, mehr Bruch", "break": 1.3, "stagger": 1.3, "wave": 0.3},
	"skill": {"id": "energy", "name": "ENERGY", "info": "jeder Schlag zur Hälfte Kern", "core": 0.5},
}
## Die Wut sinkt erst nach einer Weile ohne Treffer.
const RAGE_CALM := 4.0
const RAGE_LOSS := 5.0

## Kleine Energiewelle der Rupture Stance, siehe wave.gd.
const WAVE := {"range": 7.5, "arc": 44.0}
const WAVE_SPEED := 22.0

## Ladestufen 0..3: benötigte Haltezeit und Schlagwerte. Aufladen kostet Ausdauer je s.
const HAMMER_CHARGE_COST := 24.0
const HAMMER_CHARGE_TIMES := [0.0, 0.5, 1.1, 1.8]
const HAMMER_CHARGE := [
	{"windup": 0.22, "recover": 0.5, "damage": 62, "mix": SMASH, "stagger": 28, "range": 3.0, "arc": 120, "lunge": 0.3, "pose": "hammer"},
	{"windup": 0.2, "recover": 0.55, "damage": 114, "mix": SMASH, "stagger": 54, "range": 3.2, "arc": 130, "lunge": 0.8, "pose": "hammer"},
	{"windup": 0.2, "recover": 0.65, "damage": 182, "mix": SMASH, "stagger": 90, "range": 3.4, "arc": 150, "lunge": 1.0, "pose": "hammer"},
	{"windup": 0.2, "recover": 0.8, "damage": 276, "mix": SMASH, "stagger": 140, "range": 3.8, "arc": 360, "lunge": 1.2, "pose": "hammer"},
]
const IMPULSE := {"cooldown": 18.0, "range": 6.0, "stagger": 90.0}
