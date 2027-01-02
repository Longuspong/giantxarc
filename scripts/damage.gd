class_name Damage
## Eine Stelle für allen Schaden an Giants: Schadensart, Trefferort und Element.
## Merksatz: Schnitt und Bruch öffnen, Kern tötet.

const NAMES := {"slash": "Schnitt", "break": "Bruch", "core": "Kern"}
const COLORS := {"slash": Color("6cb4ff"), "break": Color("ffd93b"), "core": Color("ff6238")}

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

## Elemente: Ein Anteil des Schadens wird umgewandelt, es kommt nichts obendrauf. Nur dieser Anteil hängt von der Affinität ab.
## Titan ist gegen nichts stark oder schwach und hat dafür mehr Wucht.
const AFFINITY := {"titan": {}, "fire": {"fire": 0.5}}
const SHARE := 0.2           # so viel macht eine Elementwaffe davon
const TITAN_FORCE := 1.1
## Belastung: So viel Elementschaden, bis der Giant brennt; danach jedes Mal mehr. Feuer-Giants halten doppelt so viel aus.
const LOAD := {"fire": 480.0}
const LOAD_GROWTH := 1.5
## Brennt: so lange, und so viel seines Lebens kostet es je Sekunde.
const BURN := {"time": 8.0, "rate": 0.005}

## mix = Anteile der Schadensarten, z. B. {"break": 0.75, "core": 0.25}. share = Anteil, der Elementschaden wird.
## Ergebnis: life und part (Schaden), by (Leben je Schadensart), load (Belastung).
static func deal(amount: float, mix: Dictionary, place: String, kind := "", element := "titan", target := "titan", share := SHARE) -> Dictionary:
	var out := {"life": 0.0, "part": 0.0, "by": {}, "load": 0.0}
	var fit := 1.0
	if element != "titan":
		var match_: float = AFFINITY[element].get(target, 1.0)
		fit = 1.0 - share + share * match_
		out.load = amount * share * match_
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
