class_name Wave
extends Node3D
## Energiewelle des Schwerts (Rupture Stance): läuft als breiter werdende Sichel nach vorn
## und trifft Kleinvieh einmal und beim Giant jede Stelle auf ihrem Weg einmal. Die große Druckwelle von 0.6 kommt mit einem späteren Schwert.

var game
var dir := Vector3(0, 0, 1)
var hit := {}              # Werte des Schlags, siehe Player._make_hit()
var far: float = Weapons.WAVE.range
var dist := 1.0
var done := []
var blades := []
var shards := []

func _ready() -> void:
	rotation.y = Kit.yaw(dir)
	# Sichel mit Radius 1, wächst mit der Strecke.
	for layer in [[0.5, 1.0, Color(Kit.PHASE, 0.7)], [0.86, 0.99, Color(1, 1, 1, 0.9)]]:
		var s := Kit.sector(self, layer[0], layer[1], hit.arc, layer[2], 16)
		s.position.y = 0.9 + 0.02 * blades.size()
		blades.append(s)
	# Zwei aufrechte Klingen aus Licht, die mitlaufen.
	var mat := Kit.batch_mat("glow")
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for a in [-0.2, 0.2]:
		var b := Kit.Batch.new()
		var tall := 0.55
		b.prism(PackedVector2Array([Vector2(-1.5, 0.0), Vector2(0.5, 0.0), Vector2(0.15, 1.1 * tall), Vector2(-0.7, 2.3 * tall), Vector2(-0.45, 1.0 * tall)]), 0.14, Kit.PHASE, Transform3D.IDENTITY)
		b.prism(PackedVector2Array([Vector2(-0.6, 0.0), Vector2(0.62, 0.0), Vector2(0.27, 1.05 * tall), Vector2(-0.5, 2.0 * tall), Vector2(-0.2, 1.0 * tall)]), 0.07, Color.WHITE, Transform3D.IDENTITY)
		var n := b.commit(self, mat)
		n.rotation.y = a
		shards.append(n)
	_grow()

func _grow() -> void:
	for s in blades:
		s.scale = Vector3(dist, 1, dist)
		s.material_override.albedo_color.a = 0.85 * (1.0 - 0.6 * dist / far)
	for n in shards:
		n.position = Vector3(sin(n.rotation.y), 0, cos(n.rotation.y)) * dist
		n.scale = Vector3.ONE * minf(1.0, 0.35 + dist * 0.2) * (1.0 if dist < far * 0.8 else maxf(0.05, (far - dist) / (far * 0.2)))

func _physics_process(delta: float) -> void:
	dist += Weapons.WAVE_SPEED * delta
	var now := hit.merged({"reach": dist}, true)
	for c in game.critters.duplicate():
		if not c in done and c.take_hit(position, dir, now):
			done.append(c)
	for b in game.world.bosses:
		for place in b.touched(position, dir, now):
			if not [b, place] in done:
				done.append([b, place])
				b.take_hit(position, dir, now.merged({"only": place}))
	_grow()
	if dist >= far:
		queue_free()
