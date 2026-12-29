class_name Boss
extends Node3D
## "Rammbock": verwilderter Alpha-ARC. Brechbare Teile, Betäubung,
## angesagte Angriffe, Overclock unter 40 %.

const VARIANTS := {
	"giant": {"name": "Rammbock", "size": 1.0, "hp": 5500.0, "damage": 1.0},
	"alpha": {"name": "Alpha-Rammbock", "size": 1.2, "hp": 8500.0, "damage": 1.3},
}
const STAGGER_MAX := 420.0
const NOTICE := 13.0      # ab hier bemerkt er den Spieler
const GIVE_UP := 17.0

var variant := "giant"
var max_hp := 5500.0
var size := 1.0
var radius := 2.0

## Teile: offset in Boss-Koordinaten (+Z = vorne), hp = Teile-Lebenspunkte.
var parts := {
	"head": {"name": "Rammschild", "kind": "break", "offset": Vector3(0, 0, 2.3), "hp": 520.0, "drop": "Rammschild-Segment", "nodes": []},
	"left": {"name": "Schulter links", "kind": "break", "offset": Vector3(1.6, 0, 0.3), "hp": 420.0, "drop": "Alpha-Servo", "nodes": []},
	"right": {"name": "Schulter rechts", "kind": "break", "offset": Vector3(-1.6, 0, 0.3), "hp": 420.0, "drop": "Alpha-Servo", "nodes": []},
	"tail": {"name": "Schwanzsäge", "kind": "sever", "offset": Vector3(0, 0, -2.7), "hp": 380.0, "drop": "Sägeblatt", "nodes": []},
}

var game
var room: Room
var hp := 1.0
var stagger := 0.0
var state := "roam"   # roam (ahnungslos), walk, windup, active, recover, down, dead
var roam_goal := Vector3.ZERO
var lost := 0.0           # so lange ist der Spieler schon weg
var timer := 1.5
var attack := ""
var last_attack := ""
var overclock := false
var telegraphs: Array = []
var zones: Array = []      # Mörser-/Strahlziele
var charge_left := 0.0
var charge_hit := false
var flash := 0.0
var rng := RandomNumberGenerator.new()

var body: Node3D
var core: MeshInstance3D
var tail: Node3D
var legs: Array = []

func _ready() -> void:
	rng.randomize()
	var v: Dictionary = VARIANTS[variant]
	size = v.size
	radius = 2.0 * size
	max_hp = v.hp
	hp = max_hp
	scale = Vector3.ONE * size
	roam_goal = position
	Kit.sector(self, 0.0, 2.3, 360, Color(Kit.INK, 0.22)).position.y = 0.03
	Kit.sector(self, 2.5, 2.75, 360, Kit.ENEMY)
	body = Node3D.new()
	add_child(body)
	for x in [-1.3, 1.3]:
		for z in [-1.1, 1.2]:
			legs.append(Kit.box(body, Vector3(0.6, 1.2, 0.7), Kit.FRAME, Vector3(x, 0.6, z), 0.05))
	Kit.box(body, Vector3(2.5, 1.2, 3.4), Kit.STEEL, Vector3(0, 1.6, 0), 0.06)
	Kit.box(body, Vector3(2.54, 0.22, 3.44), Kit.F10, Vector3(0, 1.3, 0), 0.0)
	Kit.box(body, Vector3(1.3, 0.9, 1.0), Kit.FRAME, Vector3(0, 1.55, 2.0), 0.05)
	Kit.box(body, Vector3(0.9, 0.16, 0.08), Kit.DANGER, Vector3(0, 1.75, 2.52), 0.0, true)
	for x in [-0.6, 0.6]:
		Kit.cyl(body, 0.28, 1.1, Kit.FRAME, Vector3(x, 2.6, -1.0), 8, 0.05)
	core = Kit.cyl(body, 0.55, 0.3, Kit.ENEMY, Vector3(0, 2.32, 0.2), 6, 0.05, true)
	parts.head.nodes = [
		Kit.box(body, Vector3(2.3, 1.3, 0.45), Kit.F10, Vector3(0, 1.2, 2.75), 0.05),
		Kit.box(body, Vector3(0.3, 0.3, 0.9), Kit.CHROME, Vector3(0.95, 1.9, 2.8), 0.04),
		Kit.box(body, Vector3(0.3, 0.3, 0.9), Kit.CHROME, Vector3(-0.95, 1.9, 2.8), 0.04),
	]
	for side in ["left", "right"]:
		var x := 1.55 if side == "left" else -1.55
		parts[side].nodes = [
			Kit.box(body, Vector3(0.6, 1.3, 1.8), Kit.STEEL, Vector3(x, 2.0, 0.4), 0.05),
			Kit.box(body, Vector3(0.64, 0.2, 1.84), Kit.F10, Vector3(x, 2.35, 0.4), 0.0),
		]
	tail = Node3D.new()
	tail.position = Vector3(0, 1.6, -1.7)
	body.add_child(tail)
	Kit.box(tail, Vector3(0.45, 0.45, 1.6), Kit.FRAME, Vector3(0, 0, -0.6), 0.05)
	var saw := Kit.cyl(tail, 0.95, 0.18, Kit.CHROME, Vector3(0, 0, -1.6), 10, 0.05)
	saw.rotation.z = PI / 2
	parts.tail.nodes = [saw]
	if variant == "alpha":
		var horn := Kit.cyl(body, 0.22, 1.6, Kit.DANGER, Vector3(0, 3.0, 0.9), 5, 0.05)
		horn.rotation.x = 0.6
		parts["spike"] = {"name": "Alpha-Dorn", "kind": "break", "offset": Vector3(0, 0, 0.9), "hp": 450.0, "drop": "Alpha-Dorn", "nodes": [horn]}

func broken(id: String) -> bool:
	return parts[id].hp <= 0.0

func _to_world(local: Vector3) -> Vector3:
	return position + local.rotated(Vector3.UP, rotation.y) * size

# ---------------------------------------------------------------- Treffer

func take_hit(from: Vector3, dir: Vector3, reach: float, arc: float, dmg: float, part_mult: float, stag: float, weapon: String) -> bool:
	if state == "dead":
		return false
	# Trefferpunkte: Körper plus Teile. Das nächste im Schlagkegel zählt.
	var best := ""
	var best_d := INF
	var targets := {"body": [position, radius]}
	for id in parts:
		targets[id] = [_to_world(parts[id].offset), 0.9 * size]
	for id in targets:
		var to: Vector3 = Kit.flat(targets[id][0] - from)
		var d: float = to.length() - targets[id][1]
		if d > reach:
			continue
		if arc < 360 and to.length() > targets[id][1] and dir.angle_to(to) > deg_to_rad(arc * 0.5):
			continue
		# Teile haben Vorrang vor dem Körper.
		var score: float = d + (0.8 if id == "body" else 0.0)
		# Heile Teile zählen vor offenen Stellen, sonst verdeckt der Kopf den Dorn.
		if id != "body" and parts[id].hp <= 0.0:
			score += 10.0 if _any_intact_in_reach(targets, id, from, dir, reach, arc) else 0.0
		if score < best_d:
			best_d = score
			best = id
	if best == "":
		return false

	notice()
	var total := dmg
	var color := Color.WHITE
	var where: Vector3 = targets[best][0]
	if best != "body":
		var p: Dictionary = parts[best]
		if p.hp > 0.0:
			p.hp -= dmg * part_mult * game.part_factor(weapon, p.kind)
			color = Kit.F10
			if p.hp <= 0.0:
				_break(best)
				stag += 80.0
		else:
			total *= 1.5  # offene Schwachstelle
			color = Kit.ENEMY
	if state == "down":
		total *= 1.25
	hp -= total
	flash = 0.1
	game.popup(where + Vector3(rng.randf_range(-0.5, 0.5), 0, 0), "%d" % total, color)
	_add_stagger(stag)
	if hp <= 0.0:
		_die()
	return true

func _break(id: String, silent := false) -> void:
	parts[id].hp = 0.0
	for n in parts[id].nodes:
		n.visible = false
	# Kaputte Stelle leuchtet als Schwachstelle.
	var spot := Vector3(parts[id].offset.x * 0.8, 1.7, parts[id].offset.z * 0.8)
	var w := Kit.box(body, Vector3(0.5, 0.5, 0.5), Kit.ENEMY, spot, 0.04, true)
	w.rotation = Vector3(0.7, 0.7, 0)
	if silent:
		return
	game.part_broken(self, id)
	game.popup(_to_world(parts[id].offset), ("%s ABGETRENNT" if parts[id].kind == "sever" else "%s GEBROCHEN") % parts[id].name.to_upper(), Kit.F10)
	game.burst(_to_world(parts[id].offset) + Vector3(0, 1.5, 0), Kit.F10, 14)
	game.hitstop(0.18)
	game.shake(0.6)

func _add_stagger(amount: float) -> void:
	if state == "down":
		return
	stagger += amount
	if stagger >= STAGGER_MAX:
		stagger = 0.0
		knock_down(4.0, "BETÄUBT")

func knock_down(time: float, text: String) -> void:
	clear_telegraphs()
	state = "down"
	timer = time
	game.popup(position, text, Kit.SHIELD)

func impulse(from: Vector3, reach: float, part_damage := 0.0) -> void:
	if state == "dead" or Kit.flat(from - position).length() > reach + radius:
		return
	notice()
	if part_damage > 0.0:
		for id in parts:
			if parts[id].hp > 0.0:
				parts[id].hp -= part_damage
				if parts[id].hp <= 0.0:
					_break(id)
	if state == "windup":
		knock_down(1.8, "UNTERBROCHEN")
	else:
		_add_stagger(90.0)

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
	core.material_override.albedo_color = Color.WHITE if flash > 0.0 else (Kit.DANGER if overclock else Kit.ENEMY)
	if game.over:
		return
	if not overclock and hp < max_hp * 0.4:
		overclock = true
		game.popup(position, "OVERCLOCK!", Kit.DANGER)
		game.shake(0.5)
	var rate := 1.3 if overclock else 1.0
	var player: Player = game.player
	var to := Kit.flat(player.position - position)
	body.rotation = Vector3.ZERO
	body.position = Vector3.ZERO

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
			_turn(to, 1.9 * rate, delta)
			if to.length() > 4.2 * size:
				position += _forward() * 3.0 * rate * delta
				_step_legs()
			timer -= delta * rate
			if timer <= 0.0:
				_choose_attack(to)
		"windup":
			timer -= delta * rate
			if attack in ["charge", "beam"] and timer > 0.3:
				_turn(to, 2.4, delta)
				_place_line()
			if attack == "charge":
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
				timer = rng.randf_range(0.5, 1.2)
		"down":
			timer -= delta
			body.rotation.z = 0.18
			body.position.y = -0.35
			if timer <= 0.0:
				state = "walk"
				timer = 0.8

	position = game.world.confine(position, radius, room)
	# Spieler nicht im Rumpf stehen lassen.
	var off := Kit.flat(player.position - position)
	if off.length() < radius + Player.RADIUS and player.state != "dodge":
		player.position = position + off.normalized() * (radius + Player.RADIUS)

func notice() -> void:
	if state != "roam":
		return
	state = "walk"
	timer = 1.4
	game.popup(position, "!", Kit.DANGER)
	GameLog.add("gegner", {"art": variant})

func _roam(delta: float) -> void:
	var way := Kit.flat(roam_goal - position)
	timer -= delta
	if way.length() > 1.0 and timer > 0.0:
		_turn(way, 1.0, delta)
		if _forward().angle_to(way) < 0.6:
			position += _forward() * 1.7 * delta
			_step_legs()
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
	var options: Array = []
	if behind and d < 6.0:
		options = ["tail", "tail", "slam"] if not broken("tail") else ["slam"]
	elif d < 5.5:
		options = ["slam", "slam", "bite", "charge"]
	else:
		options = ["charge", "charge", "beam", "mortar"]
	if overclock:
		options.append("mortar")
	if options.size() > 1:
		options = options.filter(func(a): return a != last_attack) if options.any(func(a): return a != last_attack) else options
	begin_attack(options[rng.randi() % options.size()])

func begin_attack(id: String) -> void:
	attack = id
	last_attack = id
	state = "windup"
	clear_telegraphs()
	var red := Color(Kit.DANGER, 0.25)
	match attack:
		"slam":
			timer = 0.95
			_tele(Kit.sector(game.world, 0.0, 5.0 * size, 360, red), position)
		"bite":
			timer = 0.65
			var s := Kit.sector(game.world, 0.0, 5.2 * size, 100, red)
			s.rotation.y = rotation.y
			_tele(s, position)
		"tail":
			timer = 0.8
			var s := Kit.sector(game.world, 0.0, 6.0 * size, 190, red)
			s.rotation.y = rotation.y + PI
			_tele(s, position)
		"charge":
			timer = 1.1
			_tele(Kit.box(game.world, Vector3(radius * 2.4, 0.02, 18.0), red, Vector3.ZERO, 0.0), position)
			_place_line()
		"beam":
			timer = 1.2
			_tele(Kit.box(game.world, Vector3(1.6, 0.02, 18.0), red, Vector3.ZERO, 0.0), position)
			_place_line()
		"mortar":
			timer = 1.3
			var count := 7 if overclock else 4
			for i in count:
				var p: Vector3 = game.player.position
				if i > 0:
					p += Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 6))
				p = game.world.walk(p, 0.5)
				zones.append(p)
				_tele(Kit.sector(game.world, 0.0, 2.0, 360, red), p)

func _tele(node: Node3D, pos: Vector3) -> void:
	node.position = Vector3(pos.x, 0.05 + telegraphs.size() * 0.002, pos.z)
	telegraphs.append(node)

func _place_line() -> void:
	if telegraphs.is_empty():
		return
	telegraphs[0].position = position + _forward() * 9.0 + Vector3(0, 0.05, 0)
	telegraphs[0].rotation.y = rotation.y

func clear_telegraphs() -> void:
	for t in telegraphs:
		t.queue_free()
	telegraphs.clear()
	zones.clear()

func _execute() -> void:
	var player: Player = game.player
	var to := Kit.flat(player.position - position)
	var angle := _forward().angle_to(to)
	var recover := 1.0
	match attack:
		"slam":
			game.ring(position, 5.0 * size, Kit.ENEMY)
			game.shake(0.5)
			if to.length() < 5.0 * size + Player.RADIUS:
				_hurt(28, position, "stampfer")
		"bite":
			game.swing(position, _forward(), 5.2 * size, 100, Kit.DANGER)
			if to.length() < 5.2 * size and angle < deg_to_rad(50):
				_hurt(22, position, "biss")
		"tail":
			game.swing(position, -_forward(), 6.0 * size, 190, Kit.CHROME)
			if to.length() < 6.0 * size and angle > deg_to_rad(85):
				_hurt(24, position, "schwanz")
		"charge":
			clear_telegraphs()
			state = "active"
			charge_left = 18.0
			charge_hit = false
			return
		"beam":
			clear_telegraphs()
			state = "active"
			timer = 0.5
			charge_hit = false
			var b := Kit.box(game.world, Vector3(1.4, 0.5, 18.0), Kit.ENEMY, position + _forward() * 11.0 + Vector3(0, 1.4, 0), 0.0, true)
			b.rotation.y = rotation.y
			_tele_keep(b)
			return
		"mortar":
			for p in zones:
				game.burst(p + Vector3(0, 0.5, 0), Kit.ENEMY, 10)
				game.ring(p, 2.0, Kit.ENEMY)
				if Kit.flat(player.position - p).length() < 2.0 + Player.RADIUS * 0.5:
					_hurt(20, p, "moerser")
			game.shake(0.35)
			recover = 0.8
	clear_telegraphs()
	state = "recover"
	timer = recover

func _tele_keep(node: Node3D) -> void:
	telegraphs.append(node)

func _run_active(delta: float, rate: float, player: Player) -> void:
	if attack == "beam":
		timer -= delta
		var rel := Kit.flat(player.position - position)
		var along := rel.dot(_forward())
		if not charge_hit and along > 1.0 and along < 20.0 and (rel - _forward() * along).length() < 0.7 + Player.RADIUS:
			charge_hit = true
			_hurt(30, position, "strahl")
		if timer <= 0.0:
			clear_telegraphs()
			state = "recover"
			timer = 1.2
		return
	# Sturmangriff
	var step := 17.0 * rate * delta
	position += _forward() * step
	charge_left -= step
	_step_legs()
	if not charge_hit and Kit.flat(player.position - position).length() < radius + 1.0:
		charge_hit = true
		_hurt(34, position - _forward(), "sturm")
	# Lockt man ihn in einen Pylon, betäubt er sich selbst.
	if game.world.smash_pylon(position + _forward() * radius, room):
		stagger = 0.0
		knock_down(4.5, "IN PYLON GERAMMT")
		game.shake(0.8)
	elif charge_left <= 0.0 or not room.contains(position + _forward() * 0.3, radius) or room.blocked(position + _forward() * 0.3, radius):
		state = "recover"
		timer = 1.3

func _hurt(amount: float, from: Vector3, source: String) -> void:
	game.player.damage(roundf(amount * VARIANTS[variant].damage), from, source)

func _any_intact_in_reach(targets: Dictionary, skip: String, from: Vector3, dir: Vector3, reach: float, arc: float) -> bool:
	for id in targets:
		if id == skip or id == "body" or parts[id].hp <= 0.0:
			continue
		var to: Vector3 = Kit.flat(targets[id][0] - from)
		if to.length() - targets[id][1] <= reach and (arc >= 360 or to.length() <= targets[id][1] or dir.angle_to(to) <= deg_to_rad(arc * 0.5)):
			return true
	return false
