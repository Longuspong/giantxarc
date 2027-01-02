extends SceneTree
## Regeln gegen Power Creep, siehe docs/plan.md. Rechnet nur mit den Daten, ohne Spiel:
## godot --headless -s tests/balance.gd
## Regel 1 (Fehler): Keine Waffe darf eine andere in jedem Wert erreichen und in einem schlagen.
## Haltungen (Fehler): Jede muss in ihrem Fach die beste sein, aber höchstens STANCE_MAX mal so gut wie ohne.
## Regel 4 (Warnung): Jagddauer mehr als 10 % neben dem Ziel. Kernwaffen sollen 15 % schneller erlegen.

## Übliche Schlagfolgen je Waffe: [Liste, Nummer]. "dash" = beide Dashs, "charge" = Ladestufe, Patronen, wievielter in Folge,
## "after" = leicht nach aufgeladen, "flurry" = eine Sekunde Serie, "hold" = gehalten.
const ROTATION := {
	"blades": [["light", 0], ["light", 1], ["light", 2], ["light", 3], ["light", 4], ["light", 0], ["light", 1], ["dash", 0], ["link", "whirl"], ["dash", 1], ["flurry", "cyclone"]],
	"sword": [["light", 0], ["light", 1], ["link", "up"], ["heavy", 0], ["link", "back"], ["light", 2], ["link", "thrust"], ["heavy", 0], ["heavy", 1], ["heavy", 2]],
	"hammer": [["light", 0], ["light", 1], ["light", 2], ["light", 3], ["light", 4], ["light", 0], ["light", 1], ["charge", 2, 2, 0], ["charge", 2, 2, 1], ["charge", 3, 3, 2], ["light", 0], ["light", 1], ["light", 2]],
	"axe": [["hold", 0], ["light", 1], ["light", 2], ["hold", 3], ["light", 0], ["light", 1], ["counter", 0]],
}
const AIM := 0.55        # so viel landet auf der passenden Stelle, der Rest verteilt sich
const UPTIME := 0.62     # Anteil der Zeit, in der man wirklich zuschlägt
const CORE_LEAD := 0.85
const WEAPON_LEVEL := 1.2    # gehärtet
const STANCE_MAX := 1.5
const WAVE_PLACES := 2.5     # so viele Stellen trifft eine Energiewelle im Mittel

## Schläge mit Dauer, Schaden je Art und Wucht.
func _strikes(weapon: String) -> Array:
	var out := []
	for step in ROTATION[weapon]:
		var a := {}
		var time := 0.0
		match step[0]:
			"light": a = Weapons.LIGHT[weapon][step[1]]
			"heavy": a = Weapons.HEAVY[weapon][step[1]]
			"link": a = Weapons.LINKS[step[1]]
			"dash":
				a = Weapons.DASH[step[1]]
				time = a.get("time", Weapons.DODGE[weapon].time)
			"hold":
				a = Weapons.LIGHT[weapon][step[1]].duplicate()
				a.damage *= 1.0 + Weapons.HOLD.more
				a.stagger *= 1.0 + Weapons.HOLD.more
				time = Weapons.HOLD.time
			"counter":
				a = Weapons.COUNTER
				time = 1.6  # blocken und auf den Treffer warten
			"charge":
				a = Weapons.HAMMER_CHARGE[step[1]].duplicate()
				a.damage *= Weapons.BLAST[step[2]] * Weapons.SMASHES[step[3]].more
				time = Weapons.HAMMER_CHARGE_TIMES[step[1]] / (Weapons.CHAIN_RATE if step[3] > 0 else 1.0)
			"after":
				a = Weapons.AFTER[step[1]].duplicate()
				if a.has("again"):
					a.damage *= 2.0
			"flurry":
				a = Weapons.FLURRY[step[1]].duplicate()
				a.damage *= 1.0 / a.every
				a.stagger *= 1.0 / a.every
				time = 1.0
		if a.has("windup"):
			time += a.windup + a.recover * 0.5
		out.append({"time": time, "damage": a.damage, "mix": a.mix, "stagger": a.stagger, "reach": a.range, "interrupts": a.get("interrupts", false), "single": a.damage if step[0] != "flurry" else 0.0})
	return out

## Mittlere Wirkung von Krit und Fähigkeit.
func _boost(weapon: String) -> float:
	var d: Dictionary = Weapons.DEFS[weapon]
	if weapon == "blades":
		var filling: float = d.meter_max / d.gain / 2.4   # Ziel: 2,4 Treffer je s
		var share: float = Weapons.OVERDRIVE.time / (Weapons.OVERDRIVE.time + filling)
		return (1.0 + d.crit + Weapons.OVERDRIVE.crit * share) * (1.0 + (Weapons.OVERDRIVE.speed - 1.0) * share)
	if weapon == "sword":
		return 1.0 + 0.2 * 0.45   # Haltung: im Schnitt +20 %, knapp die halbe Zeit
	if weapon == "axe":
		return 1.08  # Vergeltung, etwa alle 40 s
	return 1.0

func _metrics(weapon: String) -> Dictionary:
	var m := {"Schnitt/s": 0.0, "Bruch/s": 0.0, "Kern/s": 0.0, "Wucht/s": 0.0, "Reichweite": 0.0, "Tempo": Weapons.DEFS[weapon].move,
		"Schutz": Weapons.DODGE[weapon].safe, "Abbrechen": 0.0, "Unterbrechen": 0.0, "größter Schlag": 0.0}
	var strikes := _strikes(weapon)
	var time := 0.0
	for s in strikes:
		time += s.time
		for type in s.mix:
			m[Damage.NAMES[type] + "/s"] += s.damage * s.mix[type] * _boost(weapon)
		m["Wucht/s"] += s.stagger
		m["Reichweite"] += s.reach / strikes.size()
		m["Unterbrechen"] += float(s.interrupts) / strikes.size()
		m["größter Schlag"] = maxf(m["größter Schlag"], s.single)
	for k in ["Schnitt/s", "Bruch/s", "Kern/s", "Wucht/s"]:
		m[k] /= time
	for a in Weapons.LIGHT[weapon]:
		m["Abbrechen"] += float(a.get("cancel", false)) / Weapons.LIGHT[weapon].size()
	return m

## Was eine Haltung je Sekunde schafft, mit der jeweils besseren Taste: Leben am Rumpf und an offenen Stellen, Schaden an Teilen.
func _stance(stance: Dictionary) -> Dictionary:
	var out := {"Rumpf": 0.0, "offen": 0.0, "✂": 0.0, "◆": 0.0}
	for kind in ["attack", "heavy"]:
		var time := 0.0
		var sum := {"Rumpf": 0.0, "offen": 0.0, "✂": 0.0, "◆": 0.0}
		for a in Weapons.moves("sword", kind, stance):
			time += (a.windup + a.recover * 0.5) / (stance.get("light_speed", 1.0) if kind == "attack" else 1.0)
			var mix: Dictionary = stance.get("mix", a.mix)
			var n: float = 1.0 + (stance.get("wave", 0.0) * WAVE_PLACES if kind == "heavy" else 0.0)
			sum["Rumpf"] += Damage.deal(a.damage, mix, "body").life * n
			sum["offen"] += Damage.deal(a.damage, mix, "open").life * n
			sum["✂"] += Damage.deal(a.damage, mix, "part", "sever").part * n
			sum["◆"] += Damage.deal(a.damage, mix, "part", "break").part * n
		for k in out:
			out[k] = maxf(out[k], sum[k] / time)
	return out

## Jagddauer im Mittel: Jeder Schlag landet zu AIM auf dem passenden Ziel, sonst irgendwo.
func _hunt(weapon: String, id: String) -> Dictionary:
	var g := Giants.make(id, false)
	var hp: float = g.hp
	var strikes := _strikes(weapon)
	var t := 0.0
	var i := 0
	var lost := 0
	while hp > 0.0 and t < 900.0:
		var s: Dictionary = strikes[i % strikes.size()]
		i += 1
		t += s.time / UPTIME
		var type := Damage.main_type(s.mix)
		var seen: Array = g.parts.keys().filter(func(p): return not (g.parts[p].has("after") and g.parts[g.parts[p].after].hp > 0.0))
		var fits := seen.filter(func(p): return g.parts[p].hp <= 0.0 if type == "core" else (g.parts[p].hp > 0.0 and g.parts[p].kind == ("sever" if type == "slash" else "break")))
		var goal: String = fits[0] if fits else "body"
		var places := seen + ["body"]
		for place in places:
			var share: float = (AIM if place == goal else 0.0) + (1.0 - AIM) / places.size()
			var amount: float = s.damage * share * _boost(weapon) * WEAPON_LEVEL
			if place == "body":
				hp -= Damage.deal(amount, s.mix, "body").life
			elif g.parts[place].hp <= 0.0:
				hp -= Damage.deal(amount, s.mix, "open").life
			else:
				var d := Damage.deal(amount, s.mix, "part", g.parts[place].kind)
				hp -= d.life
				g.parts[place].hp -= d.part
				if g.parts[place].hp <= 0.0:
					hp -= g.hp * Damage.SHOCK
					lost += 1
	return {"time": t, "parts": lost}

func _rounded(d: Dictionary) -> String:
	return ", ".join(d.keys().map(func(k): return "%s %d/s" % [k, d[k]]))

func _initialize() -> void:
	var failed := false
	var all := {}
	for w in Weapons.DEFS:
		all[w] = _metrics(w)
		print("  %s: %s" % [Weapons.DEFS[w].short, ", ".join(all[w].keys().map(func(k): return "%s %.2f" % [k, all[w][k]] if all[w][k] < 10 else "%s %d" % [k, all[w][k]]))])
	for a in all:
		for b in all:
			if a == b:
				continue
			var keys: Array = all[a].keys()
			if keys.all(func(k): return all[a][k] >= all[b][k] - 0.001) and keys.any(func(k): return all[a][k] > all[b][k] + 0.001):
				print("Regel 1: %s ist in allem besser als %s: FEHLER" % [a, b])
				failed = true
	var plain := _stance({})
	print("  Ohne Haltung: %s" % [_rounded(plain)])
	var strong := {"speed": "✂", "rupture": "◆", "energy": "offen"}
	var got := {}
	for st in Weapons.STANCES.values():
		got[st.id] = _stance(st)
		print("  %s: %s" % [st.name, _rounded(got[st.id])])
	for id in strong:
		var job: String = strong[id]
		var gain: float = got[id][job] / plain[job]
		if got.values().any(func(o): return o[job] > got[id][job] + 0.1) or gain > STANCE_MAX or gain < 1.1:
			print("Haltung %s in ihrem Fach (%s) %.2f-mal so gut wie ohne: FEHLER" % [id, job, gain])
			failed = true
	for id in Giants.DEFS:
		var times := {}
		var base := 0.0
		for w in Weapons.DEFS:
			times[w] = _hunt(w, id)
			if w != "blades":
				base += times[w].time / (Weapons.DEFS.size() - 1)
		for w in times:
			var goal: float = base * (CORE_LEAD if w == "blades" else 1.0)
			var off: float = times[w].time / goal - 1.0
			print("  %s gegen %s: %d s, %d Teile (%+d %%)%s" % [Weapons.DEFS[w].short, id, times[w].time, times[w].parts, roundi(off * 100), "" if absf(off) <= 0.1 else "  Warnung: mehr als 10 % neben dem Ziel"])
	print("Teil balance: %s" % ("FEHLER" if failed else "bestanden"))
	quit(1 if failed else 0)
