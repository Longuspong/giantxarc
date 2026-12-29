class_name Items
## Daten: Waffen-Spezialisierung, Rezepte, versteckte Kombinationen.

## Wirkung auf Teile: "break" = brechen (Panzer, Hörner), "sever" = abtrennen.
const AFFINITY := {"blades": {"break": 0.55, "sever": 1.1}, "hammer": {"break": 1.1, "sever": 0.55}}

const RECIPES := {
	"armor": {"name": "Rammpanzer", "type": "armor", "cost": {"Rammschild-Segment": 1, "Alpha-Servo": 1, "Schrott": 3}, "desc": "+30 Leben"},
	"saw": {"name": "Sägekante", "type": "module", "cost": {"Sägeblatt": 1, "Schrott": 2}, "desc": "Trennt besser"},
	"ram": {"name": "Rammkopf", "type": "module", "cost": {"Rammschild-Segment": 1, "Schrott": 2}, "desc": "Bricht besser"},
	"servo": {"name": "Servo-Antrieb", "type": "module", "cost": {"Alpha-Servo": 2}, "desc": "Greift schneller an"},
	"cell": {"name": "Kondensator", "type": "module", "cost": {"Alpha-Kern": 1, "Schrott": 2}, "desc": "Impuls lädt schneller"},
	"spike": {"name": "Dornbesatz", "type": "module", "cost": {"Alpha-Dorn": 1, "Schrott": 4}, "desc": "+15 % Schaden"},
}

## Werden erst beim Ausprobieren sichtbar.
const COMBOS := {
	"chainsaw": {"name": "Kettensäge", "needs": ["saw", "servo"], "desc": "Jeder 4. Treffer reißt doppelt an Teilen."},
	"shockwave": {"name": "Stoßwelle", "needs": ["ram", "cell"], "desc": "Der Impuls beschädigt Teile."},
}

const SLOTS := 2
const DISMANTLE_COST := 10
const UPGRADE_MAX := 5

static func upgrade_cost(level: int) -> Dictionary:
	return {"Schrott": 3 + level * 2}
