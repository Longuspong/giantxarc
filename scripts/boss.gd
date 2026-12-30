class_name Boss
extends Node3D
## Ein Giant. Alle Werte kommen aus giants.gd, der Körper aus models.gd.
## Brechbare Teile, Betäubung, angesagte Angriffe, Eigenarten je Giant.

const NOTICE := 13.0      # ab hier bemerkt er den Spieler
const GIVE_UP := 17.0
const OPEN_BONUS := 1.5   # Schaden auf Stellen, an denen ein Teil fehlt
const LINE := 18.0        # Länge von Sturm und Strahl
## Impuls: so lange liegt er. Eine schwere Fähigkeit zu unterbrechen lohnt sich am meisten.
const STUN_IMPULSE := 1.5
const STUN_LIGHT := 2.4
const STUN_HEAVY := 4.5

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
var exposed := 0.0         # verwundbar durch die Druckwelle
var severed := 0
var repeats := 0           # noch folgende Wiederholungen eines Angriffs
var hop_wait := 2.0
var hop_dir := Vector3.ZERO
var orbit_side := 1.0
var pace := 0.0            # Lauftempo in diesem Bild, für die Bewegung des Modells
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
var legs: Array = []
var spots: Array = []      # leuchtende offene Stellen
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

func take_hit(from: Vector3, dir: Vector3, reach: float, arc: float, dmg: float, part_mult: float, stag: float, crit := false) -> bool:
	if state == "dead":
		return false
	# Trefferpunkte: Körper plus Teile. Das nächste im Schlagkegel zählt.
	var best := ""
	var best_d := INF
	var near := ""  # was der Schlag wirklich zuerst berührt
	var near_d := INF
	var targets := {"body": [position, radius]}
	for part in parts:
		if covered(part) or gone(part):
			continue
		targets[part] = [_to_world(parts[part].offset), 0.9 * size]
	for part in targets:
		var to: Vector3 = Kit.flat(targets[part][0] - from)
		var d: float = to.length() - targets[part][1]
		if d > reach:
			continue
		if arc < 360 and to.length() > targets[part][1] and dir.angle_to(to) > deg_to_rad(arc * 0.5):
			continue
		# Teile haben Vorrang vor dem Körper.
		var score: float = d + (0.8 if part == "body" else 0.0)
		if score < near_d:
			near_d = score
			near = part
		# Heile Teile zählen vor offenen Stellen, sonst verdeckt der Kopf den Dorn.
		if part != "body" and parts[part].hp <= 0.0:
			score += 10.0 if _any_intact_in_reach(targets, part, from, dir, reach, arc) else 0.0
		if score < best_d:
			best_d = score
			best = part
	if best == "":
		return false

	notice()
	if exposed > 0.0:
		dmg *= Weapons.EXPOSE_FACTOR
	var total := dmg
	var color := Color.WHITE
	var where: Vector3 = targets[best][0]
	var just_broken := ""
	if best != "body" and parts[best].hp > 0.0:
		var p: Dictionary = parts[best]
		var fit: float = game.player.stats[p.kind]
		p.hp -= dmg * part_mult * fit
		# Grau statt gelb: diese Waffe taugt für dieses Teil kaum.
		color = Kit.F10 if fit >= 0.5 else Kit.STEEL
		if p.hp <= 0.0:
			just_broken = best
			_break(best)
			stag += 80.0
	# Offene Stelle getroffen: mehr Schaden, auch wenn der Schlag daneben noch ein Teil erwischt.
	hits += 1
	var open: bool = near != "body" and near in parts and parts[near].hp <= 0.0 and near != just_broken
	if open:
		open_hits += 1
		total *= OPEN_BONUS
		color = Kit.ENEMY
		where = targets[near][0]
		game.burst(where + Vector3(0, 1.6 * size, 0), Kit.ENEMY, 4)
	if state == "down":
		total *= 1.25
	if crit:
		crits += 1
		color = Kit.PHASE
	hp -= total
	flash = 0.1
	game.popup(where + Vector3(rng.randf_range(-0.5, 0.5), 0, 0), ("%d!" if open else "%d") % total, color, 2 if crit else (1 if open else 0))
	_add_stagger(stag)
	if hp <= 0.0:
		_die()
	return true

func _break(part: String, silent := false) -> void:
	parts[part].hp = 0.0
	for n in parts[part].nodes:
		n.visible = false
	if parts[part].kind == "sever":
		severed += 1
	# Kaputte Stelle leuchtet als Schwachstelle.
	if not gone(part):
		var spot := Vector3(parts[part].offset.x * 0.8, def.get("spot_height", 1.7), parts[part].offset.z * 0.8)
		var w := Kit.box(body, Vector3(0.5, 0.5, 0.5), Kit.ENEMY, spot, 0.04, true)
		w.rotation = Vector3(0.7, 0.7, 0)
		spots.append(w)
	if silent:
		return
	game.part_broken(self, part)
	game.popup(_to_world(parts[part].offset), ("%s ABGETRENNT" if parts[part].kind == "sever" else "%s GEBROCHEN") % parts[part].name.to_upper(), Kit.F10)
	game.burst(_to_world(parts[part].offset) + Vector3(0, 1.5, 0), Kit.F10, 14)
	game.hitstop(0.18)
	game.shake(0.6)

func _add_stagger(amount: float) -> void:
	if state == "down":
		return
	stagger += amount
	if stagger >= def.stagger:
		stagger = 0.0
		knock_down(4.0, "BETÄUBT")

func knock_down(time: float, text: String) -> void:
	clear_telegraphs()
	# Liegt er schon, wird die Zeit nie kürzer.
	timer = max(time, timer) if state == "down" else time
	state = "down"
	repeats = 0
	game.popup(position, text, Kit.SHIELD)

## Der Impuls schafft immer ein Zeitfenster. Ergebnis: hat er getroffen?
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
	var busy := state in ["windup", "active"]
	var what := "treffer"
	if busy and move.get("heavy", false):
		what = "schwer"
		knock_down(STUN_HEAVY * longer, "SCHWER UNTERBROCHEN")
		game.burst(position + Vector3(0, 1.8 * size, 0), Kit.SHIELD, 18)
		game.shake(0.6)
		game.hitstop(0.12)
	elif busy:
		what = "leicht"
		knock_down(STUN_LIGHT * longer, "UNTERBROCHEN")
	else:
		knock_down(STUN_IMPULSE * longer, "GELÄHMT")
	GameLog.add("impuls", {"gegner": tag(), "art": what, "angriff": move.log if busy else ""})
	return true

## Druckwelle des Schwerts: eine Weile mehr Schaden aus jeder Quelle.
func expose(time: float) -> void:
	if state == "dead":
		return
	if exposed <= 0.0:
		game.popup(position + Vector3(0, 0.8, 0), "VERWUNDBAR", Kit.PHASE)
	exposed = time
	GameLog.add("verwundbar", {"gegner": tag()})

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
	for w in spots:
		w.scale = Vector3.ONE * (1.0 + 0.25 * sin(Time.get_ticks_msec() * 0.008))
	core.material_override.albedo_color = Color.WHITE if flash > 0.0 else (Kit.DANGER if overclock else Kit.ENEMY)
	if game.over:
		return
	exposed = max(0.0, exposed - delta)
	if state != "roam":
		fight_time += delta
	base_ring.material_override.albedo_color = Kit.PHASE if exposed > 0.0 else Kit.ENEMY
	hop_wait = max(0.0, hop_wait - delta)
	if def.has("overclock"):
		_update_overclock(delta)
	var rate: float = def.overclock.rate if overclock else 1.0
	var player: Player = game.player
	var to := Kit.flat(player.position - position)
	body.rotation = Vector3.ZERO
	body.position = Vector3.ZERO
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
			body.position.y = sin(clampf(timer / 0.34, 0.0, 1.0) * PI) * 1.1
			if timer <= 0.0:
				state = "walk"
				timer = 0.45
		"windup":
			timer -= delta * rate
			if move.shape in ["dash", "beam"] and timer > 0.3:
				_turn(to, move.get("track", 2.4), delta)
				_place_line()
			if move.shape == "dash":
				body.position.z = -0.4
				body.rotation.x = -0.06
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
			body.rotation.z = 0.18
			body.position.y = -0.35 if def.model == "rammbock" else -0.2
			if timer <= 0.0:
				state = "walk"
				timer = 0.8

	position = game.world.confine(position, radius, room)
	# Spieler nicht im Rumpf stehen lassen.
	var off := Kit.flat(player.position - position)
	if off.length() < radius + Player.RADIUS and player.state != "dodge":
		player.position = position + off.normalized() * (radius + Player.RADIUS)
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
	_step_legs()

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

func _step_legs() -> void:
	var t := Time.get_ticks_msec() * 0.01
	for i in legs.size():
		legs[i].position.y = 0.6 + max(0.0, sin(t + i * 2.4)) * 0.25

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
	repeats = move.get("repeat", 1) - 1
	_wind_up(move.windup)

func _wind_up(time: float) -> void:
	state = "windup"
	timer = time
	clear_telegraphs()
	var red := Color(Kit.DANGER, 0.25)
	match move.shape:
		"circle":
			_tele(Kit.sector(game.world, 0.0, move.reach * size, 360, red), position)
		"cone":
			var s := Kit.sector(game.world, 0.0, move.reach * size, move.arc, red)
			s.rotation.y = rotation.y + (PI if move.get("back", false) else 0.0)
			_tele(s, position)
		"dash", "beam":
			var wide := radius * 2.4 if move.shape == "dash" else 1.6
			for a in move.get("fan", [0.0]):
				_tele(Kit.box(game.world, Vector3(wide, 0.02, _length()), red, Vector3.ZERO, 0.0), position)
			_place_line()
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

## Richtungen des Angriffs: eine Linie oder ein Fächer.
func _lines() -> Array:
	return move.get("fan", [0.0]).map(func(a): return _forward().rotated(Vector3.UP, deg_to_rad(a)))

func _place_line() -> void:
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
		"dash":
			clear_telegraphs()
			state = "active"
			charge_left = _length()
			charge_hit = false
			return
		"beam":
			clear_telegraphs()
			state = "active"
			timer = 0.5
			charge_hit = false
			for dir in _lines():
				var b := Kit.box(game.world, Vector3(1.4, 0.5, LINE) if not move.has("fan") else Vector3(0.7, 0.25, LINE), Kit.ENEMY, position + dir * 11.0 + Vector3(0, 1.4 if not move.has("fan") else 0.9, 0), 0.0, true)
				b.rotation.y = Kit.yaw(dir)
				_tele_keep(b)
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

func _tele_keep(node: Node3D) -> void:
	telegraphs.append(node)

func _run_active(delta: float, rate: float, player: Player) -> void:
	if move.shape == "beam":
		timer -= delta
		var rel := Kit.flat(player.position - position)
		for dir in _lines():
			var along := rel.dot(dir)
			if not charge_hit and along > 1.0 and along < 20.0 and (rel - dir * along).length() < 0.7 + Player.RADIUS:
				charge_hit = true
				_hurt(position)
		if timer <= 0.0:
			clear_telegraphs()
			state = "recover"
			timer = move.recover
		return
	# Sturmangriff
	var step: float = move.speed * rate * delta
	position += _forward() * step
	charge_left -= step
	pace = move.speed
	_step_legs()
	if not charge_hit and Kit.flat(player.position - position).length() < radius + 1.0:
		charge_hit = true
		_hurt(position - _forward())
	# Lockt man ihn in einen Pylon, betäubt er sich selbst.
	if game.world.smash_pylon(position + _forward() * radius, room):
		stagger = 0.0
		knock_down(4.5, "IN PYLON GERAMMT")
		game.shake(0.8)
	elif charge_left <= 0.0 or not room.contains(position + _forward() * 0.3, radius) or room.blocked(position + _forward() * 0.3, radius):
		if repeats > 0:
			repeats -= 1
			_wind_up(move.again)
			return
		state = "recover"
		timer = move.recover

func _hurt(from: Vector3) -> void:
	game.player.damage(roundf(move.damage * def.damage), from, move.log)

func _any_intact_in_reach(targets: Dictionary, skip: String, from: Vector3, dir: Vector3, reach: float, arc: float) -> bool:
	for part in targets:
		if part == skip or part == "body" or parts[part].hp <= 0.0:  # verdeckte Teile stehen nicht in targets
			continue
		var to: Vector3 = Kit.flat(targets[part][0] - from)
		if to.length() - targets[part][1] <= reach and (arc >= 360 or to.length() <= targets[part][1] or dir.angle_to(to) <= deg_to_rad(arc * 0.5)):
			return true
	return false
