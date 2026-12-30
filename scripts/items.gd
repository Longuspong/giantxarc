class_name Items
## Daten: Waffen-Spezialisierung, Rezepte, versteckte Kombinationen.
## effect ändert die Werte der Spielfigur, siehe stats().

## Wirkung auf Teile: "break" = brechen (Panzer, Hörner), "sever" = abtrennen.
## Jede Waffe kann beides, die falsche braucht aber gut fünfmal so lange. Das Schwert liegt dazwischen.
const AFFINITY := {"blades": {"break": 0.2, "sever": 1.1}, "sword": {"break": 0.55, "sever": 0.75}, "hammer": {"break": 1.1, "sever": 0.2}}

const RECIPES := {
	"armor": {"name": "Rammpanzer", "type": "armor", "cost": {"Rammschild-Segment": 1, "Alpha-Servo": 1, "Schrott": 3}, "desc": "+30 Leben", "effect": {"hp": 30.0}},
	"saw": {"name": "Sägekante", "type": "module", "cost": {"Sägeblatt": 1, "Schrott": 2}, "desc": "Trennt besser", "effect": {"sever": 0.4}},
	"ram": {"name": "Rammkopf", "type": "module", "cost": {"Rammschild-Segment": 1, "Schrott": 2}, "desc": "Bricht besser", "effect": {"break": 0.4}},
	"servo": {"name": "Servo-Antrieb", "type": "module", "cost": {"Alpha-Servo": 2}, "desc": "Greift schneller an", "effect": {"speed": 1.12}},
	"cell": {"name": "Kondensator", "type": "module", "cost": {"Alpha-Kern": 1, "Schrott": 2}, "desc": "Impuls lädt schneller", "effect": {"impulse_cd": 0.65}},
	"spike": {"name": "Dornbesatz", "type": "module", "cost": {"Alpha-Dorn": 1, "Schrott": 4}, "desc": "+15 % Schaden", "effect": {"damage": 1.15}},
	"sickle": {"name": "Sichelschliff", "type": "module", "cost": {"Sichelklinge": 2}, "desc": "+10 % Chance auf kritische Treffer", "effect": {"crit": 0.1}},
	"whip": {"name": "Peitschenfeder", "type": "module", "cost": {"Peitschenspitze": 1, "Schrott": 2}, "desc": "Ausweichen kostet weniger", "effect": {"dodge_cost": 0.75}},
	"coil": {"name": "Drahtwicklung", "type": "module", "cost": {"Drahtspule": 1, "Schrott": 2}, "desc": "Waffenleiste lädt schneller", "effect": {"meter": 1.25}},
	"splinter": {"name": "Splitterspule", "type": "module", "cost": {"Maskensplitter": 1, "Schrott": 2}, "desc": "Impuls lähmt länger", "effect": {"impulse_stun": 1.3}},
	"runner": {"name": "Läuferkern", "type": "module", "cost": {"Marder-Kern": 1, "Schrott": 3}, "desc": "Läuft schneller", "effect": {"move": 1.08}},
}

## Werden erst beim Ausprobieren sichtbar.
const COMBOS := {
	"chainsaw": {"name": "Kettensäge", "needs": ["saw", "servo"], "desc": "Jeder 4. Treffer reißt doppelt an Teilen.", "effect": {"rip": 4}},
	"shockwave": {"name": "Stoßwelle", "needs": ["ram", "cell"], "desc": "Der Impuls beschädigt Teile.", "effect": {"impulse_part": 90.0}},
	"ambush": {"name": "Hinterhalt", "needs": ["sickle", "whip"], "desc": "Der erste Treffer nach dem Ausweichen ist immer kritisch.", "effect": {"ambush": 1}},
	"short": {"name": "Kurzschluss", "needs": ["splinter", "cell"], "desc": "Trifft der Impuls einen Giant, bist du 5 s schneller.", "effect": {"impulse_rush": 5.0}},
}

const SLOTS := 2
const DISMANTLE_COST := 10
const UPGRADE_MAX := 5

static func upgrade_cost(level: int) -> Dictionary:
	return {"Schrott": 3 + level * 2}

## Diese Werte multiplizieren, alle anderen werden addiert.
const FACTORS := ["speed", "impulse_cd", "damage", "dodge_cost", "meter", "impulse_stun", "move"]

## Alle Werte der Spielfigur aus Waffe, Stufe, Modulen, Kombinationen und Rüstung.
static func stats(weapon: String, level: int, mods: Array, combos: Array, owned: Array) -> Dictionary:
	var s := {"break": AFFINITY[weapon]["break"], "sever": AFFINITY[weapon]["sever"], "damage": 1.0 + 0.08 * level,
		"hp": 100.0, "speed": 1.0, "impulse_cd": 1.0, "impulse_part": 0.0, "rip": 0,
		"crit": Weapons.DEFS[weapon].crit, "dodge_cost": 1.0, "meter": 1.0, "impulse_stun": 1.0, "move": 1.0, "ambush": 0, "impulse_rush": 0.0}
	var sources: Array = mods.map(func(m): return RECIPES[m]) + combos.map(func(c): return COMBOS[c])
	sources += owned.filter(func(o): return RECIPES[o].type == "armor").map(func(o): return RECIPES[o])
	for source in sources:
		for k in source.effect:
			s[k] = s[k] * source.effect[k] if k in FACTORS else s[k] + source.effect[k]
	return s

static func active_combos(mods: Array) -> Array:
	return COMBOS.keys().filter(func(c): return COMBOS[c].needs.all(func(m): return m in mods))
