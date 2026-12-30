class_name Orders
## Aufträge als Folge von Etappen. Eine Etappe zählt Ereignisse, deren Angaben zu "match" passen:
##   kill {giant, alpha} · part {giant, alpha, part, item} · room {id} · critter {}

static var DEFS := {
	"ram": {"name": "Erlege einen Rammbock", "credits": 60, "steps": [
		{"text": "Erlege einen Rammbock", "event": "kill", "match": {"giant": "rammbock"}, "count": 1},
	]},
	"marder": {"name": "Erlege einen Drahtmarder", "credits": 70, "steps": [
		{"text": "Erlege einen Drahtmarder", "event": "kill", "match": {"giant": "marder"}, "count": 1},
	]},
}

static func begin(id: String) -> Dictionary:
	return {"id": id, "step": 0, "count": 0}

static func step(order: Dictionary) -> Dictionary:
	return DEFS[order.id].steps[order.step]

## Text für die Anzeige, bei mehreren Etappen mit Zähler.
static func text(order: Dictionary) -> String:
	var s := step(order)
	return s.text + (" %d/%d" % [order.count, s.count] if s.count > 1 else "")

## Ereignis einrechnen. Ergebnis: "" (nichts), "step" (Etappe geschafft), "done".
static func feed(order: Dictionary, event: String, data: Dictionary) -> String:
	var s := step(order)
	if s.event != event or s.match.keys().any(func(k): return data.get(k) != s.match[k]):
		return ""
	order.count += 1
	if order.count < s.count:
		return ""
	order.step += 1
	order.count = 0
	return "done" if order.step >= DEFS[order.id].steps.size() else "step"
