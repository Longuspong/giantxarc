class_name Critter
extends Node3D
## "Schrottling": kleines Viehzeug im Rudel. Schwirrt herum, springt an, fällt schnell.
## Verwandt mit dem Rammbock (gelbe Schnauze), aber zweibeinig, flach, ohne Panzer.

const RADIUS := 0.45
const DAMAGE := 6.0

var game
var hp := 75.0
var state := "walk"   # walk, windup, leap, rest, dead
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
	body = Node3D.new()
	add_child(body)
	for x in [-0.28, 0.28]:
		Kit.box(body, Vector3(0.12, 0.45, 0.16), Kit.FRAME, Vector3(x, 0.22, -0.05), 0.025)
	Kit.box(body, Vector3(0.55, 0.32, 0.7), Kit.STEEL, Vector3(0, 0.55, 0), 0.03)
	var snout := PrismMesh.new()
	snout.size = Vector3(0.6, 0.45, 0.22)
	Kit.mesh(body, snout, Kit.F10, Vector3(0, 0.55, 0.52), 0.03).rotation.x = PI / 2
	eye = Kit.box(body, Vector3(0.3, 0.07, 0.05), Kit.DANGER, Vector3(0, 0.74, 0.34), 0.0, true)
	var antenna := Kit.cyl(body, 0.035, 0.55, Kit.CHROME, Vector3(0, 0.95, -0.28), 5, 0.015)
	antenna.rotation.x = -0.5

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
		"walk":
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
	position = game.confine(position, RADIUS)

func take_hit(from: Vector3, facing: Vector3, reach: float, arc: float, dmg: float) -> bool:
	if state == "dead":
		return false
	var to := Kit.flat(position - from)
	if to.length() - RADIUS > reach:
		return false
	if arc < 360 and to.length() > 1.0 and facing.angle_to(to) > deg_to_rad(arc * 0.5):
		return false
	hp -= dmg
	knock = to.normalized() * 7.0
	eye.visible = true
	state = "rest"
	timer = 0.35
	game.popup(position - Vector3(0, 1.2, 0), "%d" % dmg, Color.WHITE)
	if hp <= 0.0:
		state = "dead"
		game.burst(position + Vector3(0, 0.6, 0), Kit.STEEL, 8)
		game.critter_died(self)
		queue_free()
	return true
