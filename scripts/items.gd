class_name Items
## Daten der Schmiede: Waffen, Stufen, Rüstungssets, Module und woher Material kommt.
## effect ändert die Werte der Spielfigur, siehe stats(). Kosten dürfen "Credits" enthalten.

## Stufe einer Waffe = Stärke. Den Sprung bezahlt man mit Systemkernen.
const TIERS := [{"name": "roh", "damage": 1.0}, {"name": "gehärtet", "damage": 1.2}, {"name": "veredelt", "damage": 1.4}]

## class = Bewegungen und Rolle (weapons.gd), element = fest je Waffe, cost = Herstellung (ohne: von Anfang an da),
## up = Kosten der nächsten Stufen, bars = grobe Einordnung 0..5 für die Schmiede.
## load = Belastung je Dash-Treffer (Klingen) oder Konter (Axt), boost = ersetzt Überladen.
const WEAPONS := {
	"blades": {"class": "blades", "name": "Doppelklingen", "element": "titan", "bars": [2, 1, 5, 2, 5],
		"up": [{"Sägeblatt": 6, "Legierung": 10, "Titan-Systemkern": 5, "Alpha-Servo": 2}, {"Alpha-Systemkern": 3, "Sägeblatt": 4, "Kristall": 10}]},
	"sword": {"class": "sword", "name": "Trennschwert", "element": "titan", "bars": [4, 4, 2, 3, 3],
		"up": [{"Alpha-Servo": 6, "Legierung": 10, "Titan-Systemkern": 5, "Sägeblatt": 2}, {"Alpha-Systemkern": 3, "Alpha-Servo": 4, "Kristall": 10}]},
	"axe": {"class": "axe", "name": "Klingenaxt", "element": "titan", "bars": [5, 1, 3, 4, 2],
		"up": [{"Sägeblatt": 6, "Kristall": 10, "Titan-Systemkern": 5, "Rammschild-Segment": 2}, {"Alpha-Systemkern": 3, "Sägeblatt": 4, "Legierung": 10}]},
	"hammer": {"class": "hammer", "name": "Stanzhammer", "element": "titan", "bars": [1, 5, 2, 5, 1],
		"up": [{"Rammschild-Segment": 6, "Legierung": 10, "Titan-Systemkern": 5, "Alpha-Servo": 2}, {"Alpha-Systemkern": 3, "Rammschild-Segment": 4, "Kristall": 10}]},
	"blades_fire": {"class": "blades", "name": "Kabelbrand-Klingen", "element": "fire", "bars": [2, 1, 5, 2, 5], "load": 3.0,
		"boost": {"speed": 1.15, "crit": 0.0, "share": 0.6, "name": "ENTZÜNDEN", "text": "ENTZÜNDET!"},
		"desc": "Aus Sicheln des Drahtmarders. Jeder Dash-Treffer heizt dreifach ein.\nFähigkeit: Entzünden, 8 s lang ist der meiste Schaden Feuer.",
		"cost": {"Sichelklinge": 6, "Kristall": 10, "Feuer-Systemkern": 5, "Panzersplitter": 2, "Credits": 60},
		"up": [{}, {"Alpha-Systemkern": 3, "Sichelklinge": 4, "Kristall": 10}]},
	"axe_fire": {"class": "axe", "name": "Kabelbrand-Axt", "element": "fire", "bars": [5, 1, 3, 4, 2], "load": 400.0,
		"desc": "Zwei Sicheln an glühendem Kabel. Ein Konter heizt dem Giant schlagartig ein.\nFähigkeit: Vergeltung, drehend vorwärts, und fast alles davon ist Feuer.",
		"cost": {"Drahtspule": 6, "Legierung": 10, "Feuer-Systemkern": 5, "Peitschenspitze": 2, "Credits": 60},
		"up": [{}, {"Alpha-Systemkern": 3, "Drahtspule": 4, "Legierung": 10}]},
}
const BARS := ["Schnitt", "Bruch", "Kern", "Wucht", "Tempo"]
const ELEMENTS := {"titan": "Titan", "fire": "Feuer"}

const ARMOR_SLOTS := {"head": "Kopf", "chest": "Harnisch", "legs": "Beine", "feet": "Füße"}
## Rüstungssets: two und four = Boni bei 2 und 4 Teilen, hp und move je Teil.
const SETS := {
	"scrap": {"name": "Bergungsset", "from": "Schrottplatz", "hp": 8.0, "move": 1.0,
		"two": {"text": "Fundstellen und Kleinvieh geben 1 Material mehr", "effect": {"scavenge": 1}},
		"four": {"text": "Ein Kit mehr, und jedes heilt 65 statt 45", "effect": {"kits": 1, "kit_heal": 20.0}},
		"pieces": {
			"head": {"name": "Bergungshelm", "cost": {"Schrott": 10, "Kristall": 6, "Credits": 30}},
			"chest": {"name": "Bergungsharnisch", "cost": {"Legierung": 12, "Schrott": 12, "Credits": 40}},
			"legs": {"name": "Bergungsschienen", "cost": {"Legierung": 10, "Kristall": 6, "Credits": 30}},
			"feet": {"name": "Bergungsstiefel", "cost": {"Legierung": 8, "Schrott": 10, "Credits": 30}}}},
	"ram": {"name": "Rammwerk", "from": "Rammbock", "hp": 12.0, "move": 0.99,
		"two": {"text": "Aufladen und Blocken kosten 30 % weniger Ausdauer", "effect": {"hold_cost": 0.7}},
		"four": {"text": "Beim Ausholen und Aufladen wirft dich kein Treffer um", "effect": {"poise": 1}},
		"pieces": {
			"head": {"name": "Rammhelm", "cost": {"Rammschild-Segment": 3, "Alpha-Servo": 3, "Legierung": 8, "Schrott": 6, "Credits": 35}},
			"chest": {"name": "Rammharnisch", "cost": {"Alpha-Servo": 5, "Sägeblatt": 3, "Legierung": 10, "Schrott": 8, "Credits": 40}},
			"legs": {"name": "Rammschürze", "cost": {"Sägeblatt": 4, "Alpha-Servo": 3, "Legierung": 8, "Kristall": 5, "Credits": 35}},
			"feet": {"name": "Rammstiefel", "cost": {"Rammschild-Segment": 3, "Alpha-Servo": 3, "Legierung": 6, "Schrott": 6, "Credits": 30}}}},
	"wire": {"name": "Kabelbrand", "from": "Drahtmarder", "hp": 6.0, "move": 1.01,
		"two": {"text": "Ausweichen kostet 25 % weniger Ausdauer", "effect": {"dodge_cost": 0.75}},
		"four": {"text": "Perfektes Ausweichen füllt ein Drittel der Waffenleiste", "effect": {"perfect": 0.34}},
		"pieces": {
			"head": {"name": "Kabelmaske", "cost": {"Panzersplitter": 3, "Sichelklinge": 3, "Kristall": 8, "Schrott": 6, "Credits": 35}},
			"chest": {"name": "Kabelharnisch", "cost": {"Sichelklinge": 5, "Drahtspule": 3, "Kristall": 10, "Schrott": 8, "Credits": 40}},
			"legs": {"name": "Kabelschienen", "cost": {"Drahtspule": 4, "Peitschenspitze": 3, "Kristall": 8, "Legierung": 5, "Credits": 35}},
			"feet": {"name": "Kabelläufer", "cost": {"Peitschenspitze": 3, "Sichelklinge": 3, "Kristall": 6, "Schrott": 6, "Credits": 30}}}},
}

## Module weichen ab 0.9 dem Schaltkreis, siehe docs/plan.md.
const RECIPES := {
	"saw": {"name": "Sägekante", "type": "module", "cost": {"Sägeblatt": 1, "Schrott": 2}, "desc": "+25 % Schaden an Teilen zum Abtrennen", "effect": {"sever": 0.25}},
	"ram": {"name": "Rammkopf", "type": "module", "cost": {"Rammschild-Segment": 1, "Schrott": 2}, "desc": "+25 % Schaden an Teilen zum Brechen", "effect": {"break": 0.25}},
	"servo": {"name": "Servo-Antrieb", "type": "module", "cost": {"Alpha-Servo": 2}, "desc": "Greift schneller an", "effect": {"speed": 1.12}},
	"cell": {"name": "Kondensator", "type": "module", "cost": {"Titan-Systemkern": 1, "Schrott": 2}, "desc": "Hammer: Impuls lädt schneller", "effect": {"impulse_cd": 0.65}},
	"spike": {"name": "Dornbesatz", "type": "module", "cost": {"Alpha-Dorn": 1, "Schrott": 4}, "desc": "+15 % Schaden", "effect": {"damage": 1.15}},
	"sickle": {"name": "Sichelschliff", "type": "module", "cost": {"Sichelklinge": 2}, "desc": "+10 % Chance auf kritische Treffer", "effect": {"crit": 0.1}},
	"whip": {"name": "Peitschenfeder", "type": "module", "cost": {"Peitschenspitze": 1, "Schrott": 2}, "desc": "Ausweichen kostet weniger", "effect": {"dodge_cost": 0.75}},
	"coil": {"name": "Drahtwicklung", "type": "module", "cost": {"Drahtspule": 1, "Schrott": 2}, "desc": "Waffenleiste lädt schneller", "effect": {"meter": 1.25}},
	"splinter": {"name": "Splitterspule", "type": "module", "cost": {"Panzersplitter": 1, "Schrott": 2}, "desc": "Hammer: nach dem Impuls liegt der Giant länger", "effect": {"impulse_stun": 1.3}},
	"runner": {"name": "Läuferkern", "type": "module", "cost": {"Feuer-Systemkern": 1, "Schrott": 3}, "desc": "Läuft schneller", "effect": {"move": 1.08}},
}

## Werden erst beim Ausprobieren sichtbar.
const COMBOS := {
	"chainsaw": {"name": "Kettensäge", "needs": ["saw", "servo"], "desc": "Jeder 4. Treffer reißt doppelt an Teilen.", "effect": {"rip": 4}},
	"shockwave": {"name": "Stoßwelle", "needs": ["ram", "cell"], "desc": "Hammer: Der Impuls beschädigt Teile.", "effect": {"impulse_part": 90.0}},
	"ambush": {"name": "Hinterhalt", "needs": ["sickle", "whip"], "desc": "Der erste Treffer nach dem Ausweichen ist kritisch, höchstens alle 5 s.", "effect": {"ambush": 1}},
	"short": {"name": "Kurzschluss", "needs": ["splinter", "cell"], "desc": "Hammer: Trifft der Impuls einen Giant, bist du 5 s schneller.", "effect": {"impulse_rush": 5.0}},
}

const SLOTS := 2
const DISMANTLE_COST := 10

## Material, das nicht an einem Giant-Teil hängt. Der Rest kommt aus giants.gd, siehe source().
const SOURCES := {
	"Schrott": "Schrottlinge und jeder Giant", "Legierung": "Blanke Wrackplatten in den Gebieten", "Kristall": "Türkise Kristalle in den Gebieten",
}

static func source(item: String) -> String:
	if SOURCES.has(item):
		return SOURCES[item]
	for id in Giants.DEFS:
		var d: Dictionary = Giants.DEFS[id]
		for group in [[d, d.name], [d.get("alpha", {}), d.get("alpha", {}).get("name", "")]]:
			for p in group[0].get("parts", {}).values():
				if p.drop == item:
					return "%s: %s %s" % [group[1], p.name.trim_suffix(" links").trim_suffix(" rechts"), "abtrennen" if p.kind == "sever" else "brechen"]
			if group[0].get("loot", {}).has(item):
				return "%s erlegen%s" % [group[1], " (im Nest)" if group[0] != d else ""]
	return ""

## Was ein gemerktes oder gewähltes Stück noch kostet; {} = fertig. goal = {"tab", "id"} wie in der Schmiede.
static func goal_cost(goal: Dictionary, save: Dictionary) -> Dictionary:
	if goal.is_empty():
		return {}
	var id: String = goal.id
	match goal.tab:
		"weapons":
			if WEAPONS[id].has("cost") and not id in save.owned:
				return WEAPONS[id].cost
			var level: int = save.levels[id]
			return WEAPONS[id].up[level] if level < WEAPONS[id].up.size() else {}
		"armor":
			return {} if id in save.owned else piece(id).cost
	return {} if id in save.owned else RECIPES[id].cost

static func goal_name(goal: Dictionary) -> String:
	match goal.tab:
		"weapons": return WEAPONS[goal.id].name
		"armor": return piece(goal.id).name
	return RECIPES[goal.id].name

## Diese Werte multiplizieren, alle anderen werden addiert.
const FACTORS := ["speed", "impulse_cd", "damage", "dodge_cost", "meter", "impulse_stun", "move", "hold_cost"]

static func piece(id: String) -> Dictionary:
	var at := id.split("_")
	return SETS[at[0]].pieces[at[1]]

## Wie viele Teile je Set? pieces = angelegte Teile, z. B. ["ram_head"].
static func set_counts(pieces: Array) -> Dictionary:
	var out := {}
	for p in pieces:
		var s: String = p.split("_")[0]
		out[s] = out.get(s, 0) + 1
	return out

## Alle Werte der Spielfigur aus Waffe, Stufe, Modulen, Kombinationen und angelegter Rüstung.
static func stats(weapon: String, level: int, mods: Array, combos: Array, pieces: Array) -> Dictionary:
	var s := {"break": 1.0, "sever": 1.0, "damage": TIERS[level].damage,
		"hp": 100.0, "speed": 1.0, "impulse_cd": 1.0, "impulse_part": 0.0, "rip": 0,
		"crit": Weapons.DEFS[WEAPONS[weapon].class].crit, "dodge_cost": 1.0, "meter": 1.0, "impulse_stun": 1.0, "move": 1.0, "ambush": 0, "impulse_rush": 0.0,
		"hold_cost": 1.0, "poise": 0, "perfect": 0.0, "scavenge": 0, "kits": 0, "kit_heal": 45.0}
	var effects: Array = mods.map(func(m): return RECIPES[m].effect) + combos.map(func(c): return COMBOS[c].effect)
	for p in pieces:
		var from: Dictionary = SETS[p.split("_")[0]]
		effects.append({"hp": from.hp, "move": from.move})
	var counts := set_counts(pieces)
	for id in counts:
		if counts[id] >= 2:
			effects.append(SETS[id].two.effect)
		if counts[id] >= 4:
			effects.append(SETS[id].four.effect)
	for e in effects:
		for k in e:
			s[k] = s[k] * e[k] if k in FACTORS else s[k] + e[k]
	return s

static func active_combos(mods: Array) -> Array:
	return COMBOS.keys().filter(func(c): return COMBOS[c].needs.all(func(m): return m in mods))

const RENAMED := {"Maskensplitter": "Panzersplitter"}  # seit 0.7.3

## Spielstände vor 0.7.2: Aufwertungen mit Schrott werden zu Stufen, alte Kerne zu Systemkernen, der Rammpanzer zum Harnisch.
static func convert(save: Dictionary) -> void:
	for w in save.levels:
		save.levels[w] = 2 if int(save.levels[w]) >= 5 else (1 if int(save.levels[w]) >= 1 else 0)
	for pair in [["Alpha-Kern", "Titan-Systemkern"], ["Marder-Kern", "Feuer-Systemkern"]]:
		if save.materials.has(pair[0]):
			save.materials[pair[1]] = save.materials.get(pair[1], 0) + save.materials[pair[0]]
			save.materials.erase(pair[0])
	if "armor" in save.owned:
		save.owned.erase("armor")
		save.owned.append("ram_chest")
		save.armor["chest"] = "ram_chest"
