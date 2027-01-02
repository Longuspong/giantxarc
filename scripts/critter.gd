class_name Critter
extends Node3D
## "Schrottling": kleines Viehzeug im Rudel. Schwirrt herum, springt an, fällt schnell.
## Verwandt mit dem Rammbock (gelbe Schnauze), aber zweibeinig, flach, ohne Panzer.

const RADIUS := 0.45
const DAMAGE := 6.0
const NOTICE := 9.0
const GIVE_UP := 16.0

var game
var room: Room
var pack: Array = []      # Rudel: greift einer an, kommen alle
var den := Vector3.ZERO
var roam_goal := Vector3.ZERO
var hp := 75.0
var state := "roam"   # roam, walk, windup, leap, rest, dead
var timer := 1.0
var dir := Vector3.FORWARD
var knock := Vector3.ZERO
var bit := false
var side := 1.0

var body: Node3D
var eye: MeshInstance3D

func _ready() -> void:
	side = 1.0 if randf() < 0.5 else -1.0
	timer = randf_range(0.8, 2.2)
	roam_goal = position
	Kit.sector(self, 0.0, 0.5, 360, Color(Kit.INK, 0.22), 8).position.y = 0.03
	body = Node3D.new()
	add_child(body)
	# Kleiner Aasfresser aus Blech: bauchiger Panzer, Zangenschnauze, vier dünne Beine, Antenne.
	var l := Monarc.Limb.new()
	l.plate(Vector2(0.42, 0.56), Vector2(0.62, 0.74), 0.2, Kit.FRAME, Vector3(0, 0.44, 0))
	l.prism([Vector2(-0.44, 0.5), Vector2(-0.38, 0.72), Vector2(-0.06, 0.84), Vector2(0.28, 0.76), Vector2(0.42, 0.56)], 0.56, Kit.STEEL)
	l.plate(Vector2(0.36, 0.16), Vector2(0.3, 0.1), 0.07, Kit.F10, Vector3(0, 0.84, -0.1), Vector3(-0.1, 0, 0))
	for s in [-1.0, 1.0]:
		l.prism([Vector2(0.3, 0.5), Vector2(0.34, 0.66), Vector2(0.62, 0.62), Vector2(0.86, 0.44), Vector2(0.56, 0.5)], 0.13, Kit.F10, Vector3(s * 0.17, 0, 0), Vector3(0, -s * 0.16, 0))
		for z in [-0.24, 0.22]:
			l.box(Vector3(0.08, 0.3, 0.1), Kit.FRAME, Vector3(s * 0.36, 0.42, z), Vector3(0, 0, s * 0.5))
			l.box(Vector3(0.07, 0.34, 0.08), Kit.CHROME, Vector3(s * 0.42, 0.17, z), Vector3(0, 0, -s * 0.15))
	l.cyl(0.03, 0.02, 0.5, Kit.CHROME, Vector3(0.1, 1.0, -0.3), Vector3(-0.45, 0, 0), 5)
	l.commit(body, {"solid": Kit.batch_mat("toon"), "ink": Kit.batch_mat("ink"), "glow": Kit.batch_mat("glow")})
	eye = Kit.box(body, Vector3(0.34, 0.08, 0.05), Kit.DANGER, Vector3(0, 0.71, 0.36), 0.0, true)

func _physics_process(delta: float) -> void:
	if state == "dead" or game.over:
		return
	var player: Player = game.player
	var to := Kit.flat(player.position - position)
	position += knock * delta
	knock = knock.move_toward(Vector3.ZERO, 30.0 * delta)
	timer -= delta
	body.position.y = 0.0
	match state:
		"roam":
			_roam(delta)
			if to.length() < NOTICE and room.contains(player.position, -1.0):
				alarm()
		"walk":
			if to.length() > GIVE_UP:
				state = "roam"
				roam_goal = den
			# Umkreisen statt stumpf hinlaufen.
			var want := to.normalized()
			if to.length() < 3.5:
				want = want.rotated(Vector3.UP, PI * 0.5 * side)
			position += want * 3.2 * delta
			rotation.y = Kit.yaw(want)
			body.position.y = abs(sin(Time.get_ticks_msec() * 0.012 + side)) * 0.12
			if timer <= 0.0 and to.length() < 4.5:
				state = "windup"
				timer = 0.55
		"windup":
			dir = to.normalized()
			rotation.y = Kit.yaw(dir)
			body.position.y = -0.14
			eye.visible = int(timer * 14) % 2 == 0
			if timer <= 0.0:
				eye.visible = true
				state = "leap"
				timer = 0.28
				bit = false
		"leap":
			position += dir * 12.0 * delta
			body.position.y = sin((0.28 - timer) / 0.28 * PI) * 0.6
			if not bit and to.length() < RADIUS + Player.RADIUS + 0.2:
				bit = true
				player.damage(DAMAGE, position, "schrottling")
			if timer <= 0.0:
				state = "rest"
				timer = 0.8
		"rest":
			if timer <= 0.0:
				state = "walk"
				timer = randf_range(0.8, 2.2)
	position = game.world.confine(position, RADIUS, room)

func alarm() -> void:
	for c in pack:
		if c.state == "roam":
			c.state = "walk"
			c.timer = randf_range(0.6, 2.0)

func _roam(delta: float) -> void:
	var way := Kit.flat(roam_goal - position)
	if way.length() > 0.4:
		position += way.normalized() * 1.5 * delta
		rotation.y = Kit.yaw(way)
		body.position.y = abs(sin(Time.get_ticks_msec() * 0.009 + side)) * 0.08
	elif timer <= 0.0:
		timer = randf_range(1.0, 4.0)
		roam_goal = game.world.confine(den + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4)), RADIUS, room)

func in_reach(from: Vector3, reach: float) -> bool:
	return state != "dead" and Kit.flat(position - from).length() - RADIUS <= reach

## hit wie bei Giants; Kleinvieh hat keine Teile und nimmt von jeder Schadensart gleich viel.
func take_hit(from: Vector3, facing: Vector3, hit: Dictionary) -> bool:
	if state == "dead":
		return false
	var to := Kit.flat(position - from)
	if hit.has("to"):
		if Kit.flat(position - Geometry3D.get_closest_point_to_segment(position, from, hit.to)).length() - RADIUS > hit.reach:
			return false
	elif to.length() - RADIUS > hit.reach or (hit.arc < 360 and to.length() > 1.0 and facing.angle_to(to) > deg_to_rad(hit.arc * 0.5)):
		return false
	alarm()
	hp -= hit.damage
	knock = to.normalized() * 7.0
	eye.visible = true
	state = "rest"
	timer = 0.35
	game.popup(position - Vector3(0, 1.2, 0), "%d" % hit.damage, Color.WHITE, 1 if hit.get("crit", false) else 0)
	if hp <= 0.0:
		state = "dead"
		game.burst(position + Vector3(0, 0.6, 0), Kit.STEEL, 8)
		game.critter_died(self)
		queue_free()
	return true
