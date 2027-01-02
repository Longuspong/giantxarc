class_name Impulse
extends Node3D
## Impuls des Hammers: eine Welle, die sichtbar nach außen läuft. Sie wirkt erst, wenn sie etwas erreicht.

var game
var reach := 1.0
var done := []
var rings := []

func _ready() -> void:
	for layer in [[0.72, 1.0, Color(Kit.SHIELD, 0.5)], [0.93, 1.0, Color(1, 1, 1, 0.95)]]:
		var s := Kit.sector(self, layer[0], layer[1], 360, layer[2], 56)
		s.position.y = 0.3 + 0.03 * rings.size()
		rings.append(s)
	_grow()

func _grow() -> void:
	for s in rings:
		s.scale = Vector3(reach, 1, reach)

func _physics_process(delta: float) -> void:
	var i: Dictionary = Weapons.IMPULSE
	reach = minf(reach + i.speed * delta, i.range)
	_grow()
	for c in game.critters.duplicate():
		if not c in done and c.take_hit(position, Vector3.BACK, {"damage": 30.0, "reach": reach, "arc": 360}):
			done.append(c)
	var p: Player = game.player
	for b in game.world.bosses:
		if not b in done and b.in_reach(position, reach):
			done.append(b)
			if b.impulse(p.stats.impulse_part, p.stats.impulse_stun):
				p.rush = p.stats.impulse_rush
	if reach >= i.range:
		set_physics_process(false)
		for s in rings:
			game._fade(s, 0.18)
		get_tree().create_timer(0.3).timeout.connect(queue_free)
