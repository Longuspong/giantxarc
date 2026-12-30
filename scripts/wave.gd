class_name Wave
extends Node3D
## Druckwelle des Schwerts: läuft als breiter werdende Sichel nach vorn,
## trifft jeden Gegner einmal und macht Giants verwundbar.

var game
var dir := Vector3(0, 0, 1)
var hit := {}              # Werte aus Weapons.WAVE, Schaden schon mit Boni verrechnet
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
	# Drei aufrechte Klingen aus Licht, die mitlaufen.
	var mat := Kit.batch_mat("glow")
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for a in [-0.36, 0.0, 0.36]:
		var b := Kit.Batch.new()
		var tall: float = 1.0 if a == 0.0 else 0.75
		b.prism(PackedVector2Array([Vector2(-1.5, 0.0), Vector2(0.5, 0.0), Vector2(0.15, 1.1 * tall), Vector2(-0.7, 2.3 * tall), Vector2(-0.45, 1.0 * tall)]), 0.14, Kit.PHASE, Transform3D.IDENTITY)
		b.prism(PackedVector2Array([Vector2(-0.6, 0.0), Vector2(0.62, 0.0), Vector2(0.27, 1.05 * tall), Vector2(-0.5, 2.0 * tall), Vector2(-0.2, 1.0 * tall)]), 0.07, Color.WHITE, Transform3D.IDENTITY)
		var n := b.commit(self, mat)
		n.rotation.y = a
		shards.append(n)
	_grow()

func _grow() -> void:
	for s in blades:
		s.scale = Vector3(dist, 1, dist)
		s.material_override.albedo_color.a = 0.85 * (1.0 - 0.6 * dist / hit.range)
	for n in shards:
		n.position = Vector3(sin(n.rotation.y), 0, cos(n.rotation.y)) * dist
		n.scale = Vector3.ONE * minf(1.0, 0.35 + dist * 0.2) * (1.0 if dist < hit.range * 0.8 else maxf(0.05, (hit.range - dist) / (hit.range * 0.2)))

func _physics_process(delta: float) -> void:
	dist += Weapons.WAVE_SPEED * delta
	for t in game.critters.duplicate() + game.world.bosses:
		if t in done:
			continue
		if t is Boss:
			if t.take_hit(position, dir, dist, hit.arc, hit.damage, hit.part, hit.stagger, hit.crit):
				done.append(t)
				t.expose(Weapons.EXPOSE_TIME)
				game.hitstop(0.1)
				game.shake(0.4)
		elif t.take_hit(position, dir, dist, hit.arc, hit.damage, hit.crit):
			done.append(t)
	_grow()
	if dist >= hit.range:
		queue_free()
