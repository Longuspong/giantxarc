extends "res://tests/bot.gd"
## Prüfstand fürs Balancing, spielt mit der echten Spielfigur. Aufruf über tests/arena.sh oder einzeln:
## godot --headless --fixed-fps 60 -s tests/arena.gd -- stand
## godot --headless --fixed-fps 60 -s tests/arena.gd -- <Waffe> <Giant> [Läufe] [Stufe]
## "stand" misst Schaden je Sekunde am Übungsgegner. Die Jagd spielt ein Bot mit menschlicher Verzögerung:
## Er sieht alles REACT später, weicht aus und trifft nicht jedes Zeitfenster.

const REACT := 18       # Bilder, 0,3 s
const LIMIT := 240.0

var tally := {}         # Zähler des Kampfs, der Sieg leert sie
var held := 0           # so viele Bilder lang bleibt SCHWER gedrückt
var luck := RandomNumberGenerator.new()

func _run() -> void:
	DirAccess.remove_absolute("user://save2.json")
	var a := OS.get_cmdline_user_args()
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.save.tutorial = true
	game.using_pad = true
	luck.seed = 7
	await _frames(5)
	if a[0] == "stand":
		for id in ["blades", "sword", "hammer", "axe"]:
			await _stand(id)
	else:
		await _hunt(a[0], a[1], int(a[2]) if a.size() > 2 else 3, int(a[3]) if a.size() > 3 else 1)
	quit()

func _arm(item: String, level: int) -> void:
	game.save.weapon = item
	game.save.levels[item] = level
	game._refit()
	game.player.drawn = true

func _sum(names: Array) -> float:
	return names.reduce(func(s, n): return s + tally.get(n, 0.0), 0.0)

# ---------------------------------------------------------------- Übungsgegner

func _stand(item: String) -> void:
	var b: Boss = game._stand()
	var line := []
	for side in {"Rumpf": Vector3(0, 0, 3.0), "◆ Platte": Vector3(3.4, 0, 0.1), "✂ Kabel": Vector3(-3.6, 0, 0.1)}:
		_arm(item, 0)
		var p: Player = game.player
		var at: Vector3 = {"Rumpf": Vector3(0, 0, 3.0), "◆ Platte": Vector3(3.4, 0, 0.1), "✂ Kabel": Vector3(-3.6, 0, 0.1)}[side]
		p.position = b._to_world(at)
		game.tally.clear()
		var part := 0.0
		var name: String = {"Rumpf": "", "◆ Platte": "plate", "✂ Kabel": "cable"}[side]
		for t in 60 * 20:
			_release()
			if p.state != "dodge":  # nach dem Dash gleich wieder an den Platz
				p.position = p.position.move_toward(b._to_world(at), 0.25)
			_play(p, b, t, true)
			var was: float = b.parts[name].hp if name != "" else 0.0
			await physics_frame
			if name != "":
				part += maxf(0.0, was - b.parts[name].hp)
				if b.broken(name):  # sofort nachwachsen lassen
					b.parts[name]["mend"] = 0.0
		_release()
		tally = game.tally
		line.append("%s %d/s Leben%s" % [side, _sum(["schnitt", "bruch", "kern"]) / 20.0, "" if name == "" else ", %d/s am Teil" % (part / 20.0)])
		await _frames(50)
	print("  %s: %s" % [Items.WEAPONS[item].name, " | ".join(line)])

# ---------------------------------------------------------------- Jagd

func _hunt(item: String, id: String, runs: int, level: int) -> void:
	var times := []
	var sums := {}
	for run in runs:
		game.new_trip()
		_arm(item, level)
		var w: World = game.world
		for g in w.giants:
			w.giants[g].dead = 9999.0
		w.giants[id].dead = 0.0
		w.giants[id].step = Giants.DEFS[id].route.find("field")
		w.giants[id].timer = 9999.0
		await _go(w.rooms.field)
		var b: Boss = game.boss
		var p: Player = game.player
		game.tally.clear()
		tally = {}
		var seen := []
		var t := 0
		var near := 0
		var lost := 0.0
		p.drawn = true
		while b.state != "dead" and t < 60 * LIMIT:
			lost += p.max_hp - p.hp
			p.hp = p.max_hp
			_release()
			seen.append([b.position, b.state, b.timer, b.attack, b.charging()])
			if seen.size() > REACT:
				seen.pop_front()
			_walk_to(p, b, seen[0])
			_play(p, b, t, false, seen[0])
			if not game.tally.is_empty():
				tally = game.tally.duplicate()
			near += int(b.in_reach(p.position, 2.6))
			await physics_frame
			t += 1
		_release()
		while Engine.time_scale < 1.0:
			await physics_frame
		times.append(roundi(t / 60.0))
		var now := {"Treffer": b.hits, "passend": tally.get("passend", 0), "Schaden/s": (b.max_hp - maxf(0.0, b.hp)) / (t / 60.0), "erlitten": lost,
			"nah %": 100.0 * near / t, "unterbrochen": _sum(["unterbrochen", "abgefangen"]), "betäubt": tally.get("betaeubt", 0),
			"Teile": b.parts.keys().filter(func(q): return b.broken(q)).size()}
		for k in now:
			sums[k] = sums.get(k, 0.0) + float(now[k]) / runs
	times.sort()
	print("  %-22s %-9s %s s   %s" % [Items.WEAPONS[item].name, id, times, ", ".join(sums.keys().map(func(k): return "%s %d" % [k, roundi(sums[k])]))])

## Läuft dem nach, was er vor 0,3 s gesehen hat. Klingen und Axt suchen den Schweif, der Hammer bleibt vorn.
func _walk_to(p: Player, b: Boss, seen: Array) -> void:
	var goal: Vector3 = seen[0]
	var near: float = b.radius + 1.3
	if p.weapon in ["blades", "axe"] and b.parts.has("tail") and not b.broken("tail"):
		goal = seen[0] + (b.spot_of("tail" if not b.covered("tail") else "tip") - b.position) * 1.1
		near = 1.6
	if _steer(goal) <= near:
		for q in ["left", "right", "up", "down"]:
			Input.action_release(q)

## Was ein ordentlicher Spieler mit dieser Waffe drückt.
func _play(p: Player, b: Boss, t: int, still: bool, seen := []) -> void:
	var near: bool = b.in_reach(p.position, 2.5)
	var beat := t % 6 == 0
	var danger: bool = not still and seen[1] == "windup" and seen[2] < 0.55 and seen[2] > 0.3
	var loading: bool = not still and seen[4] and b.can_interrupt()
	if held > 0:
		held -= 1
		if p.weapon == "axe":
			if b.state == "windup" and b.timer < 0.12 or not b.state in ["windup", "active"]:
				held = 0
		elif loading:
			held = 0
		if held > 0:
			Input.action_press("heavy")
		return
	if p.stance_pick > 0.0:
		if beat:
			Input.action_press(["attack", "heavy", "skill"][(t / 1200) % 3])
		return
	match p.weapon:
		"blades":
			if near and beat and p.skill_ready():
				Input.action_press("skill")
			elif near and beat and (p.dash_free > 0.0 or (p.stamina > 70.0 and (p.combo % 4 == 0 or danger))):
				Input.action_press("dodge")
			elif near and beat:
				Input.action_press("attack")
		"sword":
			if near and beat and p.skill_ready():
				Input.action_press("skill")
			elif loading and near:
				Input.action_press("heavy")
			elif danger and luck.randf() < 0.1:
				Input.action_press("dodge")
			elif near and beat:
				Input.action_press("heavy" if (t / 200) % 2 == 0 else "attack")
		"hammer":
			if loading and beat and p.skill_ready() and b.in_reach(p.position, 5.0):
				Input.action_press("skill")
			elif loading and near:
				Input.action_press("heavy")
			elif danger and luck.randf() < 0.1:
				Input.action_press("dodge")
			elif near and p.state == "idle" and p.meter >= 1.0 and p.stamina > 45.0 and beat:
				held = 74
				Input.action_press("heavy")
			elif near and beat:
				Input.action_press("attack")
		"axe":
			if near and beat and p.skill_ready():
				Input.action_press("skill")
			elif danger and p.state == "idle" and p.stamina > 30.0 and luck.randf() < 0.3:
				held = 60
				Input.action_press("heavy")
			elif near and (beat or p.state == "attack"):
				Input.action_press("attack")
