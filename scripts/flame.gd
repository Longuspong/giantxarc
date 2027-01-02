class_name Flame
extends Node3D
## Brennende Stelle am Boden (Kabelbrand des Drahtmarders). Wer hineinläuft, brennt; Ausweichen löscht.

const TIME := 3.5
const RADIUS := 0.9

var game
var time := TIME
var tongues := []

static func light(game_, at: Vector3) -> void:
	var f := Flame.new()
	f.game = game_
	f.position = Vector3(at.x, 0, at.z)
	game_.world.add_child(f)

func _ready() -> void:
	Kit.sector(self, 0.0, RADIUS, 360, Color("3a1a16", 0.55), 12).position.y = 0.05
	for i in 4:
		var b := Kit.Batch.new()
		b.cyl(0.26, 0.02, 0.9, Kit.FIRE, Vector3(0, 0.45, 0), 6)
		b.cyl(0.15, 0.01, 0.55, Color("ffd15c"), Vector3(0.02, 0.3, 0.16), 6)
		var n := b.commit(self, Kit.batch_mat("glow"))
		n.position = Vector3(0.45, 0, 0).rotated(Vector3.UP, TAU * i / 4.0 + 0.4) * (1.0 if i < 3 else 0.1)
		tongues.append(n)

func _physics_process(delta: float) -> void:
	time -= delta
	if time <= 0.0:
		queue_free()
		return
	var now := Time.get_ticks_msec() * 0.001
	var fade := minf(1.0, minf(time / 0.6, (TIME - time) / 0.25))
	for i in tongues.size():
		tongues[i].scale = Vector3(1, 0.75 + 0.35 * sin(now * 13.0 + i * 2.1), 1) * maxf(0.05, fade)
	var p: Player = game.player
	if fade > 0.8 and p.burning < 1.0 and p.invuln <= 0.0 and Kit.flat(p.position - position).length() < RADIUS:
		p.ignite(2.5)
