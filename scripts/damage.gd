class_name Damage
## Eine Stelle für allen Schaden an Giants: Schadensart, Trefferort und Element.
## Merksatz: Schnitt und Bruch öffnen, Kern tötet.

const NAMES := {"slash": "Schnitt", "break": "Bruch", "core": "Kern"}
const COLORS := {"slash": Color("8fe3f5"), "break": Color("ffd93b"), "core": Color("ff6238")}

## Anteil, der dem Giant Leben nimmt. "part" = heiles Teil, "open" = offene oder aufgeladene Stelle.
const LIFE := {
	"part": {"slash": 0.5, "break": 0.5, "core": 0.5},
	"body": {"slash": 0.6, "break": 0.6, "core": 1.0},
	"open": {"slash": 1.0, "break": 1.0, "core": 2.0},
}
## Anteil, der am heilen Teil ankommt, je nachdem wie es kaputtgeht (kind in giants.gd).
const PART := {
	"sever": {"slash": 1.0, "break": 0.25, "core": 0.1},
	"break": {"slash": 0.25, "break": 1.0, "core": 0.1},
}
## Kernschock: So viel seines Lebens kostet den Giant jedes verlorene Teil.
const SHOCK := 0.05

## Elemente folgen nach dem MVP: bisher ist alles Titan und damit neutral.
const AFFINITY := {"titan": {"titan": 1.0}}

## mix = Anteile der Schadensarten, z. B. {"break": 0.75, "core": 0.25}.
## Ergebnis: life und part (Schaden), by (Leben je Schadensart).
static func deal(amount: float, mix: Dictionary, place: String, kind := "", element := "titan", target := "titan") -> Dictionary:
	var out := {"life": 0.0, "part": 0.0, "by": {}}
	var fit: float = AFFINITY.get(element, {}).get(target, 1.0)
	for type in mix:
		var d: float = amount * mix[type] * fit
		out.by[type] = d * LIFE[place][type]
		out.life += out.by[type]
		if place == "part":
			out.part += d * PART[kind][type]
	return out

## Die Art mit dem größten Anteil; sie bestimmt Farbe und Ziel.
static func main_type(mix: Dictionary) -> String:
	var best := "slash"
	for type in mix:
		if mix[type] > mix.get(best, 0.0):
			best = type
	return best

## Haltung „Energy“: ein Teil jeder Art wird zu Kernschaden.
static func shift_to_core(mix: Dictionary, share: float) -> Dictionary:
	var out := {"core": 0.0}
	for type in mix:
		out[type] = out.get(type, 0.0) + mix[type] * (1.0 - share)
		out["core"] += mix[type] * share
	return out
