class_name Boss
extends Node3D
## Ein Giant. Alle Werte kommen aus giants.gd, der Körper aus models.gd.
## Brechbare Teile, Betäubung, angesagte Angriffe, Eigenarten je Giant.

const NOTICE := 13.0      # ab hier bemerkt er den Spieler
const GIVE_UP := 17.0
const LINE := 18.0        # Länge von Sturm und Strahl
const FALL := 6.0         # so lange liegt er nach einer Unterbrechung
const AIM_RANGE := 7.5    # bis hier dreht sich ein Schlag zu ihm
const TEACH := 3          # so oft zeigt ein neuer Angriff noch seine Fläche

var id := "rammbock"
var alpha := false
var def := {}
var parts := {}
var max_hp := 1.0
var size := 1.0
var radius := 2.0

var game
var room: Room
var hp := 1.0
var stagger := 0.0
var state := "roam"   # roam (ahnungslos), walk, hop, windup, active, recover, down, dead
var roam_goal := Vector3.ZERO
var lost := 0.0           # so lange ist der Spieler schon weg
var timer := 1.5
var attack := ""
var move := {}            # Daten des laufenden Angriffs
var last_attack := ""
var overclock := false
var heat := 0.0            # Restzeit im Overclock, danach Abklingzeit
var severed := 0
var repeats := 0           # noch folgende Wiederholungen eines Angriffs
var fresh := true          # erstes Ausholen; nur das lässt sich unterbrechen
var tried := false         # jemand hat versucht, das Aufladen zu unterbrechen
var passes := 0            # Schwenks des Strahls
var hop_wait := 2.0
var hop_dir := Vector3.ZERO
var orbit_side := 1.0
var pace := 0.0            # Lauftempo in diesem Bild, für die Bewegung des Modells
var lift := 0.0            # Sprunghöhe in diesem Bild
var telegraphs: Array = []
var zones: Array = []      # Mörser-/Strahlziele
var charge_left := 0.0
var charge_hit := false
var flash := 0.0
var rng := RandomNumberGenerator.new()

var body: Node3D
var core: MeshInstance3D
var base_ring: MeshInstance3D
var rig := {}              # bewegliche Glieder, siehe models.gd
var spots := {}            # Teil -> leuchtende offene Stelle
var glows := {}            # Stelle -> Leuchthülle {"mat", "nodes"}
var marks := {}            # Stelle -> Farbe: das träfe der nächste Schlag
var hits := 0
var open_hits := 0
var crits := 0
var fight_time := 0.0

func _ready() -> void:
	rng.randomize()
	def = Giants.make(id, alpha)
	parts = def.parts
	size = def.size
	radius = def.radius * size
	max_hp = def.hp
	hp = max_hp
	scale = Vector3.ONE * size
	roam_goal = position
	Kit.sector(self, 0.0, def.radius + 0.3, 360, Color(Kit.INK, 0.22)).position.y = 0.03
	base_ring = Kit.sector(self, def.radius + 0.5, def.radius + 0.75, 360, Kit.ENEMY)
	orbit_side = 1.0 if rng.randf() < 0.5 else -1.0
	body = Node3D.new()
	add_child(body)
	Models.build(self)
	for part in parts:
		if parts[part].get("open", false):
			_break(part, true)
	if def.has("practice"):
		state = "walk"

## Name im Spiel-Log.
func tag() -> String:
	return id + ("_alpha" if alpha else "")

func broken(part: String) -> bool:
	return parts[part].hp <= 0.0

## Sitzt noch unter einem anderen Teil und ist deshalb nicht treffbar.
func covered(part: String) -> bool:
	return parts[part].has("after") and not broken(parts[part].after)

## Ab, aber dahinter hängt noch ein Teil: hier ist nichts mehr zu treffen.
func gone(part: String) -> bool:
	return broken(part) and parts.values().any(func(p): return p.get("after", "") == part)

func _to_world(local: Vector3) -> Vector3:
	return position + local.rotated(Vector3.UP, rotation.y) * size

# ---------------------------------------------------------------- Treffer

## Treffbare Stellen: Name -> [Ort, Radius].
func _places() -> Dictionary:
	var out := {"body": [position, radius]}
	for part in parts:
		if not covered(part) and not gone(part):
			out[part] = [_to_world(parts[part].offset), 0.9 * size]
	return out

## Abstand eines Schlags zu einer Stelle; INF, wenn sie nicht im Schlagkegel liegt.
## hit.to = Ende einer Strecke (Schnitt-Dash), sonst zählt der Kegel vor from.
func _gap(place: Array, from: Vector3, dir: Vector3, hit: Dictionary) -> float:
	var to := Kit.flat(place[0] - from)
	if hit.has("to"):
		return Kit.flat(place[0] - Geometry3D.get_closest_point_to_segment(Kit.flat(place[0]), Kit.flat(from), Kit.flat(hit.to))).length() - place[1]
	var d := to.length()
	if hit.arc < 360 and d > place[1] and dir.angle_to(to) > deg_to_rad(hit.arc * 0.5) + asin(place[1] / d) * 0.6:
		return INF
	return d - place[1]

## Die Schadensart sucht sich ihr Ziel: Kern offene Stellen, Schnitt und Bruch ihre Teile.
func _suits(place: String, type: String) -> bool:
	if type == "core" and place == weak_spot():
		return true
	if place == "body":
		return false
	if type == "core":
		return broken(place)
	return not broken(place) and parts[place].kind == ("sever" if type == "slash" else "break")

func _score(place: String, type: String) -> float:
	if _suits(place, type):
		return -10.0
	if type == "core":
		return 0.0 if place == "body" else 1.5  # Kern prallt an heilen Teilen ab, lieber daran vorbei auf den Rumpf
	if place == "body":
		return 0.8  # Teile liegen außen, der Rumpf dahinter
	return -1.0 if broken(place) else 0.0

## Welche Stelle trifft dieser Schlag? "" = keine.
func pick(from: Vector3, dir: Vector3, hit: Dictionary, type: String) -> String:
	var best := ""
	var best_d := INF
	var places := _places()
	for place in places:
		var gap := _gap(places[place], from, dir, hit)
		if gap <= hit.reach and gap + _score(place, type) < best_d:
			best_d = gap + _score(place, type)
			best = place
	return best

func in_reach(from: Vector3, reach: float) -> bool:
	return state != "dead" and _places().values().any(func(p): return _gap(p, from, Vector3.ZERO, {"arc": 360}) <= reach)

## Zielhilfe: [Wertung, Ort] der besten Stelle; der Stick schränkt auf seine Richtung ein.
func aim_spot(from: Vector3, stick: Vector3, type: String, reach: float) -> Array:
	var best := []
	var places := _places()
	for place in places:
		var to := Kit.flat(places[place][0] - from)
		var gap: float = to.length() - places[place][1]
		if gap > AIM_RANGE:
			continue
		var score := gap + _score(place, type) if gap <= reach else 50.0 + gap + (0.0 if place == "body" else 1.0)
		if stick != Vector3.ZERO and to.length() > places[place][1]:
			if stick.angle_to(to) > deg_to_rad(65):
				continue
			score += stick.angle_to(to) * 2.0
		if best.is_empty() or score < best[0]:
			best = [score, places[place][0]]
	return best

## hit = Werte des Schlags, siehe Player._make_hit().
func take_hit(from: Vector3, dir: Vector3, hit: Dictionary) -> bool:
	if state == "dead":
		return false
	var type := Damage.main_type(hit.mix)
	var best := pick(from, dir, hit, type)
	if best == "":
		return false
	notice()
	hits += 1
	if _suits(best, type):
		game.count("passend")
	var intact: bool = best != "body" and not broken(best)
	# Ein aufladendes Teil zählt solange als offene Stelle.
	var open: bool = best == weak_spot() or (best != "body" and not intact)
	var where: Vector3 = _places()[best][0]
	var element: String = parts[best].element if intact else def.element
	var dealt := Damage.deal(hit.damage, hit.mix, "open" if open else ("part" if intact else "body"), parts[best].kind if intact else "", hit.element, element)
	var boost := 1.25 if state == "down" else 1.0
	for t in dealt.by:
		game.count(Damage.NAMES[t].to_lower(), dealt.by[t] * boost)
	var push: float = hit.stagger
	var color: Color = Damage.COLORS[type]
	if hit.get("interrupts", false) and charging():
		_interrupted()
	if intact:
		var p: Dictionary = parts[best]
		var rip: Dictionary = hit.get("part", {})
		p.hp -= Damage.deal(hit.damage, hit.mix, "part", p.kind, hit.element, element).part * rip.get(p.kind, 1.0) * rip.get("rip", 1.0)
		# Blass: Diese Schadensart taugt für dieses Teil kaum.
		if not open and Damage.PART[p.kind][type] < 0.5:
			color = color.lerp(Kit.STEEL, 0.6)
		if p.hp <= 0.0:
			_break(best)
			push += 110.0
	if open:
		open_hits += 1
		game.burst(where + Vector3(0, 1.6 * size, 0), Kit.ENEMY, 4)
	if hit.crit:
		crits += 1
	var total: float = dealt.life * boost
	_note(type, dealt.by, boost)
	hp -= total
	flash = 0.1
	game.popup(where + Vector3(rng.randf_range(-0.5, 0.5), 0, 0), ("%d!" if open or hit.crit else "%d") % maxf(1.0, total), color, 2 if hit.crit else (1 if open else 0))
	_add_stagger(push)
	_check_life()
	return true

func _break(part: String, silent := false) -> void:
	parts[part].hp = 0.0
	glows.erase(part)
	for n in parts[part].nodes:
		n.visible = false
	if parts[part].kind == "sever":
		severed += 1
	# Kaputte Stelle leuchtet als Schwachstelle.
	if not gone(part):
		var spot := Vector3(parts[part].offset.x * 0.8, def.get("spot_height", 1.7), parts[part].offset.z * 0.8)
		var w := Kit.box(body, Vector3(0.5, 0.5, 0.5), Kit.ENEMY, spot, 0.04, true)
		w.rotation = Vector3(0.7, 0.7, 0)
		spots[part] = w
	if silent:
		return
	game.part_broken(self, part)
	game.popup(_to_world(parts[part].offset), ("%s ABGETRENNT" if parts[part].kind == "sever" else "%s GEBROCHEN") % parts[part].name.to_upper(), Kit.F10)
	game.burst(_to_world(parts[part].offset) + Vector3(0, 1.5, 0), Kit.F10, 14)
	game.hitstop(0.18)
	game.shake(0.6)
	if def.has("practice"):
		return
	# Kernschock: Jedes verlorene Teil kostet ihn ein festes Stück Leben.
	var shock: float = max_hp * Damage.SHOCK
	hp -= shock
	game.count("kernschock", shock)
	game.popup(position + Vector3(0, 0.9, 0), "KERNSCHOCK %d" % shock, Damage.COLORS.core)

func _check_life() -> void:
	if def.has("practice"):
		hp = max_hp
	elif hp <= 0.0 and state != "dead":
		_die()

func _add_stagger(amount: float) -> void:
	if state == "down" or def.has("practice"):
		return
	stagger += amount
	if stagger >= def.stagger:
		game.count("betaeubt")
		knock_down(4.0, "BETÄUBT")

func knock_down(time: float, text: String) -> void:
	clear_telegraphs()
	# Liegt er schon, wird die Zeit nie kürzer.
	timer = max(time, timer) if state == "down" else time
	state = "down"
	stagger = 0.0
	repeats = 0
	game.popup(position, text, Kit.SHIELD)

# ---------------------------------------------------------------- Unterbrechen

## Lädt er gerade sichtbar auf? Nur dann lässt er sich unterbrechen.
func charging() -> bool:
	return state == "windup" and fresh and move.has("glow")

## Die leuchtende Stelle beim Aufladen, sonst "".
func shining() -> String:
	return move.glow if charging() else ""

## Diese Stelle zählt beim Aufladen als offen.
func weak_spot() -> String:
	return move.get("weak", move.glow) if charging() else ""

## Ein unterbrechender Schlag holt in der Nähe aus.
func tried_to_interrupt(from: Vector3) -> void:
	tried = tried or (charging() and Kit.flat(from - position).length() < radius + 6.0)

func _interrupted(longer := 1.0) -> void:
	var after := snappedf(move.windup - timer, 0.01)
	game.count("unterbrochen")
	GameLog.add("unterbrochen", {"gegner": tag(), "angriff": move.log, "nach": after})
	tried = false
	knock_down(def.get("fall", FALL) * longer, "UNTERBROCHEN")
	verdict = "Unterbrochen nach %.1f s" % after
	game.burst(position + Vector3(0, 1.8 * size, 0), Kit.PHASE, 22)
	game.ring(position, radius + 2.0, Kit.PHASE)
	game.shake(0.7)
	game.hitstop(0.16)
	game.vibrate(70)

## Das Aufladen ist durch: War ein Versuch dabei, kam er zu spät.
func _charge_done() -> void:
	if tried:
		tried = false
		game.count("zu_spaet")
		verdict = "Zu spät"
		if def.has("practice"):
			game.popup(position, "ZU SPÄT", Kit.STEEL)

## Impuls des Hammers: unterbricht Aufgeladenes, sonst gibt es nur viel Wucht.
func impulse(from: Vector3, reach: float, part_damage := 0.0, longer := 1.0) -> bool:
	if state == "dead" or Kit.flat(from - position).length() > reach + radius:
		return false
	notice()
	if part_damage > 0.0:
		for part in parts:
			if parts[part].hp > 0.0 and not covered(part):
				parts[part].hp -= part_damage
				if parts[part].hp <= 0.0:
					_break(part)
	if charging():
		_interrupted(longer)
	else:
		_add_stagger(Weapons.IMPULSE.stagger)
	_check_life()
	return true

# ---------------------------------------------------------------- Leuchten

## Leuchthülle über einem Teil, einer offenen Stelle oder einem anderen Bauteil (rig.glow).
func _shell(place: String) -> Dictionary:
	if not glows.has(place):
		var source: Array = [core]
		if spots.has(place):
			source = [spots[place]]
		elif parts.has(place):
			source = parts[place].nodes
		elif rig.get("glow", {}).has(place):
			source = rig.glow[place]
		var mat := Kit.mat(Color(Kit.PHASE, 0.5))
		mat.cull_mode = BaseMaterial3D.CULL_BACK
		mat.grow = true
		mat.grow_amount = 0.05
		var nodes := []
		for n in source:
			for m in ([n] if n is MeshInstance3D else []) + n.find_children("*", "MeshInstance3D", true, false):
				var shell := MeshInstance3D.new()
				shell.mesh = m.mesh
				shell.material_override = mat
				m.add_child(shell)
				nodes.append(shell)
		glows[place] = {"mat": mat, "nodes": nodes}
	return glows[place]

func _update_glow() -> void:
	var now := Time.get_ticks_msec() * 0.001
	var hot := shining()
	if hot != "":
		_shell(hot)
	for place in marks:
		_shell(place)
	for place in glows:
		var color := Color(Kit.PHASE, 0.0)
		if place == hot:
			var k := clampf(1.0 - timer / move.windup, 0.0, 1.0)
			color = Color(Kit.PHASE.lerp(Color.WHITE, k * 0.6), 0.35 + 0.5 * k + 0.12 * sin(now * (14.0 + 20.0 * k)))
		elif marks.has(place):
			color = Color(marks[place], 0.24 + 0.08 * sin(now * 6.0))
		for n in glows[place].nodes:
			n.visible = color.a > 0.0
		glows[place].mat.albedo_color = color
	for part in spots:
		spots[part].scale = Vector3.ONE * (1.0 + 0.25 * sin(now * 8.0) + (0.25 if marks.has(part) else 0.0))

# ---------------------------------------------------------------- Prüfstand

var verdict := ""          # letztes Ergebnis beim Unterbrechen
var noted := []            # Schaden der letzten Sekunden: [Zeit, Art, Menge]

func _note(_type: String, by: Dictionary, boost: float) -> void:
	if def.has("practice"):
		for t in by:
			noted.append([fight_time, t, by[t] * boost])

## Schaden je Sekunde und Art über die letzten Sekunden.
func readout() -> Dictionary:
	var out := {"slash": 0.0, "break": 0.0, "core": 0.0}
	noted = noted.filter(func(n): return fight_time - n[0] < 8.0)
	if noted:
		var time := maxf(2.0, fight_time - noted[0][0])
		for n in noted:
			out[n[1]] += n[2] / time
	return out

## Übungsgegner: steht still, lädt alle paar Sekunden auf, heilt sich und seine Teile.
func _practice(delta: float) -> void:
	fight_time += delta
	timer -= delta
	match state:
		"roam", "walk":
			if timer <= 0.0:
				begin_attack("pulse")
		"windup":
			if timer <= 0.0:
				_charge_done()
				game.ring(position, 3.4, Kit.ENEMY)
				state = "recover"
				timer = move.recover
		_:
			if timer <= 0.0:
				state = "walk"
				timer = def.pause[0]
	for part in parts:
		var p: Dictionary = parts[part]
		if broken(part) and not p.get("open", false):
			p["mend"] = p.get("mend", 6.0) - delta
			if p.mend <= 0.0:
				p.erase("mend")
				p.hp = p.full
				spots[part].queue_free()
				spots.erase(part)
				glows.erase(part)
				for n in p.nodes:
					n.visible = true
	var off := Kit.flat(game.player.position - position)
	if off.length() < radius + Player.RADIUS and game.player.state != "dodge":
		game.player.position = position + off.normalized() * (radius + Player.RADIUS)
	Models.animate(self, delta)

func _die() -> void:
	hp = 0.0
	clear_telegraphs()
	state = "dead"
	body.rotation.z = 0.35
	body.position.y = -0.5
	core.visible = false
	game.burst(position + Vector3(0, 2, 0), Kit.ENEMY, 40)
	game.shake(0.8)
	game.enemy_died(self)

# ---------------------------------------------------------------- Verhalten

func _physics_process(delta: float) -> void:
	if state == "dead":
		return
	flash = max(0.0, flash - delta)
	_update_glow()
	core.material_override.albedo_color = Color.WHITE if flash > 0.0 else (Kit.DANGER if overclock else Kit.ENEMY)
	if game.over:
		return
	base_ring.material_override.albedo_color = Kit.PHASE if charging() else Kit.ENEMY
	if def.has("practice"):
		_practice(delta)
		return
	if state != "roam":
		fight_time += delta
	hop_wait = max(0.0, hop_wait - delta)
	if def.has("overclock"):
		_update_overclock(delta)
	var rate: float = def.overclock.rate if overclock else 1.0
	var player: Player = game.player
	var to := Kit.flat(player.position - position)
	lift = 0.0
	pace = 0.0

	# Verliert er den Spieler durch einen Gang, streift er weiter.
	lost = lost + delta if to.length() > GIVE_UP and not room.contains(player.position, 0.0) else 0.0
	if lost > 2.5 and state in ["walk", "recover"]:
		state = "roam"
		roam_goal = position

	match state:
		"roam":
			_roam(delta)
			if to.length() < NOTICE and room.contains(player.position, -2.0):
				notice()
		"walk":
			if def.has("orbit"):
				_prowl(to, delta)
			else:
				_turn(to, def.turn * rate, delta)
				if to.length() > def.keep * size:
					_advance(def.speed * rate, delta)
			timer -= delta * rate
			if _wants_hop(to):
				_start_hop(to)
			elif timer <= 0.0:
				_choose_attack(to)
		"hop":
			timer -= delta
			if not room.blocked(position + hop_dir * 0.6, radius):
				position += hop_dir * 15.0 * delta
			pace = 8.0
			lift = sin(clampf(timer / 0.34, 0.0, 1.0) * PI) * 1.1
			if timer <= 0.0:
				state = "walk"
				timer = 0.45
		"windup":
			# Aufladen dauert auch im Overclock gleich lang, sonst wäre das Fenster zu knapp.
			timer -= delta * (1.0 if charging() else rate)
			if move.has("track") and timer > move.get("lock", 0.3):
				_turn(to, move.track, delta)
				_place_area()
			for t in telegraphs:
				t.material_override.albedo_color.a = 0.25 if timer > 0.3 else 0.6
			if timer <= 0.0:
				_execute()
		"active":
			_run_active(delta, rate, player)
		"recover":
			timer -= delta * rate
			if timer <= 0.0:
				state = "walk"
				timer = rng.randf_range(def.pause[0], def.pause[1])
		"down":
			timer -= delta
			if timer <= 0.0:
				state = "walk"
				timer = 0.8

	position = game.world.confine(position, radius, room)
	# Spieler nicht im Rumpf stehen lassen, aber zügig hinausschieben statt zu springen.
	var off := Kit.flat(player.position - position)
	if off.length() < radius + Player.RADIUS and player.state != "dodge":
		player.position = player.position.move_toward(position + off.normalized() * (radius + Player.RADIUS), 16.0 * delta)
	Models.animate(self, delta)

## Eigenart Rammbock: schneller, aber nur für eine Weile; danach überhitzt er kurz.
func _update_overclock(delta: float) -> void:
	heat -= delta
	if state == "roam" or heat > 0.0:
		return
	if overclock:
		overclock = false
		heat = def.overclock.rest
		knock_down(def.overclock.overheat, "ÜBERHITZT")
		game.burst(position + Vector3(0, 2.4 * size, 0), Kit.CHROME, 12)
		GameLog.add("overclock", {"gegner": tag(), "an": false})
	elif hp < max_hp * def.overclock.below:
		overclock = true
		heat = def.overclock.time
		game.popup(position, "OVERCLOCK!", Kit.DANGER)
		game.shake(0.5)
		GameLog.add("overclock", {"gegner": tag(), "an": true})

## Abgetrennte Teile machen flinke Giants langsamer.
func _agility() -> float:
	return maxf(0.4, 1.0 - def.get("lame", 0.0) * severed)

func _advance(speed: float, delta: float) -> void:
	position += _forward() * speed * delta
	pace = speed

## Umkreisen: läuft um den Spieler herum und dreht sich erst kurz vor dem Angriff zu ihm.
func _prowl(to: Vector3, delta: float) -> void:
	if timer < 0.35:
		_turn(to, 8.0 * _agility(), delta)
		return
	var away: float = to.length() - def.orbit * size
	var side := to.normalized().rotated(Vector3.UP, PI * 0.5 * orbit_side)
	var way := (side + to.normalized() * clampf(away * 0.5, -0.8, 1.5)).normalized()
	_turn(way, def.turn * _agility(), delta)
	var ahead := position + _forward() * 2.0
	if room.blocked(ahead, radius) or not room.contains(ahead, radius):
		orbit_side = -orbit_side if hop_wait < 4.0 else orbit_side
	_advance(def.speed * _agility(), delta)

## Rückt man ihm auf die Pelle, springt er weg. Mit drei abgetrennten Teilen geht das nicht mehr.
func _wants_hop(to: Vector3) -> bool:
	return def.has("hop") and severed < 3 and hop_wait <= 0.0 and to.length() < def.hop.near * size and timer > 0.35

func _start_hop(to: Vector3) -> void:
	state = "hop"
	timer = 0.34
	hop_wait = def.hop.wait / _agility()
	hop_dir = -to.normalized().rotated(Vector3.UP, rng.randf_range(0.5, 1.1) * orbit_side)

func notice() -> void:
	if state != "roam":
		return
	if not game.fighting():
		game.tally.clear()  # neue Jagd, neue Zählung
	state = "walk"
	timer = 1.4
	game.popup(position, "!", Kit.DANGER)
	GameLog.add("gegner", {"art": tag()})

func _roam(delta: float) -> void:
	var way := Kit.flat(roam_goal - position)
	timer -= delta
	if way.length() > 1.0 and timer > 0.0:
		_turn(way, 1.0, delta)
		if _forward().angle_to(way) < 0.6:
			_advance(1.7, delta)
	elif way.length() <= 1.0 and timer > 2.5:
		timer = rng.randf_range(1.0, 2.5)  # kurz stehen bleiben
	elif timer <= 0.0:
		timer = 14.0
		var a := rng.randf() * TAU
		roam_goal = game.world.confine(room.center + Vector3(sin(a), 0, cos(a)) * room.radius * rng.randf_range(0.1, 0.6), radius + 0.5, room)

func _forward() -> Vector3:
	return Vector3(0, 0, 1).rotated(Vector3.UP, rotation.y)

func _turn(to: Vector3, speed: float, delta: float) -> void:
	rotation.y = rotate_toward(rotation.y, Kit.yaw(to), speed * delta)

func _choose_attack(to: Vector3) -> void:
	var d := to.length() / size
	var behind := _forward().angle_to(to) > deg_to_rad(110)
	var options: Array = def.pattern["behind" if behind and d < 6.0 else ("near" if d < 5.5 else "far")].duplicate()
	if overclock:
		options += def.pattern.overclock
	# Stehen Pylonen im Raum, stürmt er öfter: so lockt man ihn hinein.
	if last_attack != "" and room.pylons and def.attacks[last_attack].has("then"):
		options = [def.attacks[last_attack].then]
	options = options.filter(_can_use)
	# Nicht zweimal hintereinander dasselbe, wenn es anders geht.
	var fresh := options.filter(func(a): return a != last_attack)
	if fresh:
		options = fresh
	begin_attack(options[rng.randi() % options.size()])

func _can_use(attack_: String) -> bool:
	var needs = def.attacks[attack_].get("needs", [])
	return (needs if needs is Array else [needs]).all(func(p): return not broken(p))

func begin_attack(name_: String) -> void:
	attack = name_
	last_attack = name_
	move = def.attacks[name_]
	repeats = (move.get("repeat_overclock", 1) if overclock else move.get("repeat", 1)) - 1
	fresh = true
	tried = false
	if move.has("glow"):
		game.count("aufgeladen")
	_wind_up(move.windup)

## Rote Fläche? Nur bei Flächenangriffen, solange ein Angriff neu ist oder auf Wunsch immer.
func _shows_area() -> bool:
	if def.get("show_all", false) or move.get("area", false) or game.save.settings.areas:
		return true
	var key := id + "." + attack
	if fresh:
		game.save.seen[key] = game.save.seen.get(key, 0) + 1
	return game.save.seen.get(key, 0) <= TEACH

func _wind_up(time: float) -> void:
	state = "windup"
	timer = time
	clear_telegraphs()
	if def.has("practice") or (not _shows_area() and move.shape != "rain"):
		return
	var red := Color(Kit.DANGER, 0.25)
	match move.shape:
		"circle":
			_tele(Kit.sector(game.world, 0.0, move.reach * size, 360, red), position)
		"cone":
			_tele(Kit.sector(game.world, 0.0, move.reach * size, move.arc, red), position)
			_place_area()
		"beam" when move.has("sweep"):
			_tele(Kit.sector(game.world, 0.0, LINE, move.sweep, red), position)
			_place_area()
		"dash", "beam":
			var wide := radius * 2.4 if move.shape == "dash" else 1.6
			for a in move.get("fan", [0.0]):
				_tele(Kit.box(game.world, Vector3(wide, 0.02, _length()), red, Vector3.ZERO, 0.0), position)
			_place_area()
		"rain":
			for i in (move.count_overclock if overclock else move.count):
				var p: Vector3 = game.player.position
				if i > 0:
					p += Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 6))
				p = game.world.walk(p, 0.5)
				zones.append(p)
				_tele(Kit.sector(game.world, 0.0, move.reach, 360, red), p)

func _tele(node: Node3D, pos: Vector3) -> void:
	node.position = Vector3(pos.x, 0.05 + telegraphs.size() * 0.002, pos.z)
	telegraphs.append(node)

func _length() -> float:
	return move.get("length", LINE)

## Richtungen des Angriffs: eine Linie, ein Fächer oder der schwenkende Strahl.
func _lines() -> Array:
	if move.has("sweep") and state == "active":
		var k := clampf(1.0 - timer / move.time, 0.0, 1.0)
		var side := -1.0 if passes % 2 == 0 else 1.0  # erst von seiner rechten zur linken Seite
		return [_forward().rotated(Vector3.UP, deg_to_rad(move.sweep * (k - 0.5) * -side))]
	return move.get("fan", [0.0]).map(func(a): return _forward().rotated(Vector3.UP, deg_to_rad(a)))

func _place_area() -> void:
	if telegraphs.is_empty():
		return
	if move.shape == "cone" or move.has("sweep"):
		telegraphs[0].rotation.y = rotation.y + (PI if move.get("back", false) else 0.0)
		return
	var dirs := _lines()
	for i in mini(telegraphs.size(), dirs.size()):
		telegraphs[i].position = position + dirs[i] * _length() * 0.5 + Vector3(0, 0.05 + i * 0.002, 0)
		telegraphs[i].rotation.y = Kit.yaw(dirs[i])

func clear_telegraphs() -> void:
	for t in telegraphs:
		t.queue_free()
	telegraphs.clear()
	zones.clear()

func _execute() -> void:
	var player: Player = game.player
	if charging():
		_charge_done()
	var to := Kit.flat(player.position - position)
	match move.shape:
		"circle":
			game.ring(position, move.reach * size, Kit.ENEMY)
			game.shake(0.5)
			if to.length() < move.reach * size + Player.RADIUS:
				_hurt(position)
		"cone":
			var back: bool = move.get("back", false)
			var dir := -_forward() if back else _forward()
			game.swing(position, dir, move.reach * size, move.arc, Kit.CHROME if back else Kit.DANGER)
			if to.length() < move.reach * size and dir.angle_to(to) < deg_to_rad(move.arc * 0.5):
				_hurt(position)
			if repeats > 0:
				repeats -= 1
				fresh = false
				_wind_up(move.again)
				return
		"dash":
			clear_telegraphs()
			state = "active"
			charge_left = _length()
			charge_hit = false
			return
		"beam":
			clear_telegraphs()
			state = "active"
			timer = move.get("time", 0.5)
			passes = 0
			repeats = 1 if overclock and move.has("sweep") else 0
			charge_hit = false
			for dir in _lines():
				var b := Kit.box(game.world, Vector3(1.4, 0.5, LINE) if not move.has("fan") else Vector3(0.7, 0.25, LINE), Kit.ENEMY, Vector3.ZERO, 0.0, true)
				telegraphs.append(b)
			_place_beams()
			return
		"rain":
			for p in zones:
				game.burst(p + Vector3(0, 0.5, 0), Kit.ENEMY, 10)
				game.ring(p, move.reach, Kit.ENEMY)
				if Kit.flat(player.position - p).length() < move.reach + Player.RADIUS * 0.5:
					_hurt(p)
			game.shake(0.35)
			_plant_pylons(move.get("pylons", 0))
	clear_telegraphs()
	state = "recover"
	timer = move.recover

## Einzelne Einschläge bleiben als Pylonen stehen, nie unter Spieler oder Giant.
func _plant_pylons(count: int) -> void:
	var spots := zones.slice(1) + zones.slice(0, 1)
	for p in spots:
		if count <= 0:
			return
		if Kit.flat(p - game.player.position).length() > 2.2 and Kit.flat(p - position).length() > radius + 1.8 and game.world.plant_pylon(p, room):
			count -= 1

func _place_beams() -> void:
	var dirs := _lines()
	for i in mini(telegraphs.size(), dirs.size()):
		telegraphs[i].position = position + dirs[i] * (LINE * 0.5 + 2.4 * size) + Vector3(0, 0.9 if move.has("fan") else 1.3, 0)
		telegraphs[i].rotation.y = Kit.yaw(dirs[i])

func _run_active(delta: float, rate: float, player: Player) -> void:
	if move.shape == "beam":
		timer -= delta * (rate if move.has("sweep") else 1.0)
		_place_beams()
		var rel := Kit.flat(player.position - position)
		for dir in _lines():
			var along := rel.dot(dir)
			if not charge_hit and along > 1.0 and along < LINE + 2.0 and (rel - dir * along).length() < 0.7 + Player.RADIUS:
				charge_hit = true
				_hurt(position)
		if timer <= 0.0 and repeats > 0:  # im Overclock schwenkt er auch zurück
			repeats -= 1
			passes += 1
			charge_hit = false
			timer = move.time
		elif timer <= 0.0:
			clear_telegraphs()
			state = "recover"
			timer = move.recover
		return
	# Sturmangriff
	var step: float = move.speed * rate * delta
	position += _forward() * step
	charge_left -= step
	pace = move.speed
	if not charge_hit and Kit.flat(player.position - position).length() < radius + 1.0:
		charge_hit = true
		_hurt(position - _forward())
	# Lockt man ihn in einen Pylon, betäubt er sich selbst.
	if game.world.smash_pylon(position + _forward() * radius, room):
		game.count("pylon")
		knock_down(4.5, "IN PYLON GERAMMT")
		game.shake(0.8)
	elif charge_left <= 0.0 or not room.contains(position + _forward() * 0.3, radius) or room.blocked(position + _forward() * 0.3, radius):
		if repeats > 0:
			repeats -= 1
			fresh = false
			_wind_up(move.again)
			return
		state = "recover"
		timer = move.recover

func _hurt(from: Vector3) -> void:
	game.player.damage(roundf(move.damage * def.damage), from, move.log)
