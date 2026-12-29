class_name World
extends Node3D
## Die zusammenhängende Welt: alle Räume liegen an echten Orten, dazwischen laufen
## Gänge. Gezeichnet wird nur, was die Kamera sieht; belebt (Gegner, Pylonen) sind
## nur der aktuelle Raum und der, auf den man gerade zuläuft.

const NEST_ORIGIN := Vector3(2000, 0, 0)
const WAKE := 20.0          # Abstand Kamera–Raumrand, ab dem ein Raum belebt wird
const SLEEP := 28.0
const GIANT_STAY := 45.0
const GIANT_RESPAWN := 90.0
const PACK_RESPAWN := 60.0
const NEST_RESPAWN := 90.0

var game
var rooms := {}             # feste Oberwelt
var nest_rooms: Array = []
var room: Room              # hier ist der Spieler
var boss: Boss
var critters: Array = []
var clock := 0.0
var giant := {}             # wandert auch, wenn ihn niemand sieht
var alpha := {}
var nest_spot := ""
var nest_state := "open"    # open, cleared
var nest_timer := 0.0
var portals: Array = []     # {"pos", "range", "action", "armed", "node"}
var tracks: Node3D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	for id in Rooms.WORLD:
		var r := Room.new()
		r.setup(id, Rooms.WORLD[id])
		rooms[id] = r
	for l in Rooms.LINKS:
		Room.connect_rooms(rooms[l[0]], rooms[l[1]], l[2])
	for id in rooms:
		add_child(rooms[id])
		rooms[id].build()

# ---------------------------------------------------------------- Ausflug

func start_trip() -> void:
	for r in all_rooms():
		_sleep(r)
		r.cleared = false
		r.respawn_at = 0.0
	_clear_nest()
	giant = {"step": game.rng.randi() % Rooms.ROUTE.size(), "timer": GIANT_STAY, "hp": -1.0, "broken": [], "dead": 0.0}
	_place_nest(Rooms.NEST_SPOTS[game.rng.randi() % Rooms.NEST_SPOTS.size()])
	_draw_tracks()

func all_rooms() -> Array:
	return rooms.values() + nest_rooms

func in_nest() -> bool:
	return room != null and room.data.biome == "nest"

func depth() -> int:
	return nest_rooms.find(room)

func enter(r: Room) -> void:
	room = r
	game.room_entered(r)

func update(delta: float, focus: Vector3) -> void:
	clock += delta
	for r in all_rooms():
		var d: float = Kit.flat(focus - r.center).length() - r.radius
		if not r.live and (d < WAKE or r == room):
			_wake(r)
		elif r.live and d > SLEEP and r != room:
			_sleep(r)
	var pos: Vector3 = game.player.position
	if not room.contains(pos, 0.5):
		for l in room.links:
			var next := room.other(l)
			if next.contains(pos, 1.0):
				enter(next)
				break
	_update_giant(delta, focus)
	_update_nest(delta)
	for p in portals:
		var d: float = Kit.flat(pos - p.pos).length()
		if d > p.range + 1.0:
			p.armed = true
		elif p.armed and d < p.range:
			p.armed = false
			p.action.call(p)
			return

# ---------------------------------------------------------------- Laufen und Kollision

## Spieler: Raum, Nachbarräume und alle Gänge dazwischen sind eine Fläche.
func walk(pos: Vector3, r: float) -> Vector3:
	pos = Kit.flat(pos)
	pos = room.push_out(pos, r)
	var best := room.clamp_in(pos, r)
	var best_d := best.distance_to(pos)
	for l in room.links:
		if best_d < 0.001:
			break
		var near := Room.nearest(l.pts, Vector2(pos.x, pos.z))
		var on := Vector3(near[0].x, 0, near[0].y)
		var next := room.other(l)
		for q in [on + (pos - on).limit_length(Room.HALF_WIDTH - r), next.clamp_in(next.push_out(pos, r), r)]:
			var d: float = q.distance_to(pos)
			if d < best_d:
				best_d = d
				best = q
	return best

## Gegner bleiben in ihrem Raum.
func confine(pos: Vector3, r: float, home: Room) -> Vector3:
	return home.clamp_in(home.push_out(Kit.flat(pos), r), r)

func smash_pylon(pos: Vector3, home: Room) -> bool:
	for n in home.pylons:
		if Kit.flat(pos - n.position).length() < 1.9:
			game.burst(n.position + Vector3(0, 1.5, 0), Kit.SHIELD, 20)
			home.pylons.erase(n)
			n.queue_free()
			return true
	return false

## Weg nach Hause in Bildschirmrichtung; im Nest zeigt er zum Aufstieg.
func home_direction() -> Vector2:
	if room == rooms.home:
		return Vector2.ZERO
	var goal: Vector3 = nest_rooms[0].center + Room.to_world(nest_rooms[0].data.entry) if in_nest() else rooms.home.center
	var v := Kit.flat(goal - game.player.position).rotated(Vector3.UP, -game.CAM_YAW)
	return Vector2(v.x, -v.z)

# ---------------------------------------------------------------- Beleben

func _wake(r: Room) -> void:
	r.live = true
	for p in r.pylon_spots:
		var n := Node3D.new()
		n.position = p
		add_child(n)
		Kit.cyl(n, 1.0, 2.6, Kit.FRAME, Vector3(0, 1.3, 0), 6, 0.06)
		Kit.cyl(n, 1.04, 0.3, Kit.SHIELD, Vector3(0, 2.2, 0), 6, 0.0, true)
		r.pylons.append(n)
	if r.data.get("alpha", false):
		if not r.cleared:
			_spawn_boss("alpha", r, _far_side(r), alpha)
		return
	# Im Raum des Giants hält sich kein Kleinvieh auf.
	if _giant_room() == r and giant.dead <= 0.0:
		return
	if r.cleared and (r.data.biome == "nest" or clock < r.respawn_at):
		return
	r.cleared = false
	for p in r.pack_spots:
		_spawn_pack(r, p)

func _sleep(r: Room) -> void:
	r.live = false
	for n in r.pylons:
		n.queue_free()
	r.pylons.clear()
	for c in critters.filter(func(c): return c.room == r):
		critters.erase(c)
		c.queue_free()
	if boss and boss.room == r:
		boss.clear_telegraphs()
		if boss.state != "dead":
			var state := alpha if boss.variant == "alpha" else giant
			state["hp"] = boss.hp
			state["broken"] = boss.parts.keys().filter(func(id): return boss.broken(id))
		boss.queue_free()
		boss = null

## Punkt auf der dem Spieler abgewandten Seite.
func _far_side(r: Room) -> Vector3:
	var away := Kit.flat(r.center - game.player.position).normalized()
	return confine(r.center + away * r.radius * 0.3, 2.6, r)

func _spawn_boss(variant: String, r: Room, pos: Vector3, state: Dictionary) -> void:
	boss = Boss.new()
	boss.game = game
	boss.room = r
	boss.variant = variant
	boss.position = pos
	boss.rotation.y = game.rng.randf() * TAU
	add_child(boss)
	for id in state.get("broken", []):
		boss._break(id, true)
	if state.get("hp", -1.0) > 0.0:
		boss.hp = state.hp

func _spawn_pack(r: Room, at: Vector3) -> void:
	var count: int = game.rng.randi_range(3, 5)
	var pack := []
	for i in count:
		var c := Critter.new()
		c.game = game
		c.room = r
		c.pack = pack
		var a: float = TAU * i / count + game.rng.randf()
		c.den = at
		c.position = confine(at + Vector3(sin(a), 0, cos(a)) * game.rng.randf_range(1.0, 2.5), Critter.RADIUS, r)
		add_child(c)
		pack.append(c)
		critters.append(c)

func critter_died(c: Critter) -> void:
	critters.erase(c)
	c.pack.erase(c)
	if not critters.any(func(o): return o.room == c.room):
		c.room.cleared = true
		c.room.respawn_at = clock + PACK_RESPAWN

func boss_died(b: Boss) -> void:
	if b.variant == "giant":
		giant.dead = GIANT_RESPAWN
		_draw_tracks()
	else:
		b.room.cleared = true
		nest_state = "cleared"
		nest_timer = NEST_RESPAWN
		_add_lift(_far_side(b.room))  # nie direkt unter dem Spieler
	# Das Wrack versinkt nach einer Weile.
	var t := b.create_tween()
	t.tween_interval(7.0)
	t.tween_property(b, "position:y", -5.0, 1.5)
	t.tween_callback(func():
		if boss == b:
			boss = null
		b.queue_free())

# ---------------------------------------------------------------- Giant

func _giant_room() -> Room:
	return rooms[Rooms.ROUTE[giant.step]]

func _update_giant(delta: float, focus: Vector3) -> void:
	if giant.dead > 0.0:
		giant.dead -= delta
		if giant.dead <= 0.0:
			var away: Array = range(Rooms.ROUTE.size()).filter(func(i): return not rooms[Rooms.ROUTE[i]].live)
			giant = {"step": away[game.rng.randi() % away.size()], "timer": GIANT_STAY, "hp": -1.0, "broken": [], "dead": 0.0}
			_draw_tracks()
		return
	if boss and boss.variant == "giant":
		return
	var here := _giant_room()
	if here.live and not boss:
		_spawn_boss("giant", here, _far_side(here), giant)
		return
	giant.timer -= delta
	if giant.timer > 0.0:
		return
	var step: int = (giant.step + 1) % Rooms.ROUTE.size()
	var next: Room = rooms[Rooms.ROUTE[step]]
	if next.live:
		# Er kommt sichtbar durch den Gang herein, aber nur, wenn der Eingang nicht im Bild ist.
		var mouth := next.mouth(here)
		if boss or Kit.flat(mouth - focus).length() < 22.0:
			giant.timer = 4.0
			return
		_spawn_boss("giant", next, confine(mouth, 2.0, next), giant)
	giant.step = step
	giant.timer = GIANT_STAY
	_draw_tracks()

## Fußspuren in den Nachbarräumen, durch den Gang bis zum Giant.
func _draw_tracks() -> void:
	if tracks:
		tracks.queue_free()
		tracks = null
	if giant.dead > 0.0:
		return
	var here := _giant_room()
	var prints := Kit.Batch.new()
	for l in here.links:
		var from := here.other(l)
		var pts := PackedVector2Array([Vector2(from.center.x, from.center.z).lerp(from.half(l)[0], 0.3)])
		pts.append_array(from.half(l))
		var back := here.half(l)
		back.reverse()
		pts.append_array(back.slice(1))
		var walked := 0.0
		var side := 1.0
		for i in pts.size() - 1:
			var length := pts[i].distance_to(pts[i + 1])
			var dir := (pts[i + 1] - pts[i]).normalized()
			while walked < length:
				var q := pts[i] + dir * walked + dir.orthogonal() * 0.75 * side
				var yaw := atan2(dir.x, dir.y)
				for toe in [-0.22, 0.22]:
					prints.box(Vector3(0.3, 0.02, 0.75), Kit.ENEMY.darkened(0.12), Vector3(q.x, 0.022, q.y) + Vector3(toe, 0, 0).rotated(Vector3.UP, yaw), Vector3(0, yaw + toe * 0.6, 0))
				side = -side
				walked += 2.1
			walked -= length
	tracks = Node3D.new()
	add_child(tracks)
	prints.commit(tracks, Kit.batch_mat("glow"))

# ---------------------------------------------------------------- Nest

func _place_nest(spot: String) -> void:
	nest_spot = spot
	nest_state = "open"
	alpha = {"hp": -1.0, "broken": []}
	var node := Node3D.new()
	node.position = rooms[spot].nest_pos
	add_child(node)
	# Loch im Boden, umringt von Kristallen; offen zur Raummitte.
	var b := Kit.Batch.new()
	var ink := Kit.Batch.new()
	var glow := Kit.Batch.new()
	var open_dir: Vector3 = Kit.flat(rooms[spot].center - node.position).normalized()
	for k in 3:
		glow.cyl(2.3 - k * 0.55, 2.3 - k * 0.55, 0.01, [Color("7b61d1"), Color("463a6b"), Color("1c1830")][k], Vector3(0, 0.024 + k * 0.006, 0), 6)
	for i in 11:
		var d := Vector3(0, 0, 1).rotated(Vector3.UP, TAU * i / 11.0)
		if d.angle_to(open_dir) < 0.75:
			continue
		var h := 1.2 + 1.7 * fposmod(i * 0.37, 1.0)
		var rot := Vector3(d.z, 0, -d.x) * 0.3
		b.cyl(0.75, 0.3, h, Color("5d5270"), d * 2.9 + Vector3(0, h * 0.4, 0), 5, rot)
		ink.cyl(0.82, 0.37, h + 0.13, Kit.INK, d * 2.9 + Vector3(0, h * 0.4, 0), 5, rot)
		if i % 2 == 0:
			b.cyl(0.26, 0.0, h * 1.2, Color("b48cff"), d * 2.5 + Vector3(0, h * 0.5, 0), 5, -rot)
	b.commit(node, Kit.batch_mat("toon"))
	ink.commit(node, Kit.batch_mat("ink"))
	glow.commit(node, Kit.batch_mat("glow"))
	portals.append({"pos": node.position, "range": 1.7, "armed": false, "node": node, "action": _go_down})

func _clear_nest() -> void:
	for p in portals:
		p.node.queue_free()
	portals.clear()
	for r in nest_rooms:
		_sleep(r)
		r.queue_free()
	nest_rooms.clear()

func _update_nest(delta: float) -> void:
	if nest_state != "cleared" or in_nest():
		return
	nest_timer -= delta
	if nest_timer > 0.0 or rooms[nest_spot].live:
		return
	var spots: Array = Rooms.NEST_SPOTS.filter(func(s): return s != nest_spot and not rooms[s].live)
	if spots.is_empty():
		return
	_clear_nest()
	_place_nest(spots[game.rng.randi() % spots.size()])
	GameLog.add("nest", {"ort": nest_spot})

func _go_down(p: Dictionary) -> void:
	if nest_state == "cleared":
		game.show_title("Nest geräumt", "Hier ist nichts mehr")
		return
	game.travel(p.pos, func():
		if nest_rooms.is_empty():
			for data in Rooms.build_nest(game.rng):
				var r := Room.new()
				r.setup("nest%d" % (nest_rooms.size() + 1), data, NEST_ORIGIN)
				nest_rooms.append(r)
			for i in 2:
				Room.connect_rooms(nest_rooms[i], nest_rooms[i + 1], game.rng.randf_range(-4.0, 4.0))
			for r in nest_rooms:
				add_child(r)
				r.build()
			_add_lift(nest_rooms[0].center + Room.to_world(nest_rooms[0].data.entry))
		var at: Vector3 = nest_rooms[0].center + Room.to_world(nest_rooms[0].data.entry)
		_put_player(nest_rooms[0], at))

func _go_up(p: Dictionary) -> void:
	game.travel(p.pos, func():
		_put_player(rooms[nest_spot], rooms[nest_spot].nest_pos))

## Neben ein Portal stellen, Blick zur Raummitte.
func _put_player(r: Room, portal: Vector3) -> void:
	var dir := Kit.flat(r.center - portal).normalized()
	game.player.position = portal + dir * 3.4
	game.player.facing = dir
	game.player.knock = Vector3.ZERO
	for p in portals:
		p.armed = false
	enter(r)

## Aufstieg: Lichtschacht zurück zum Nesteingang.
func _add_lift(at: Vector3) -> void:
	var node := Node3D.new()
	node.position = at
	add_child(node)
	Kit.sector(node, 0.0, 1.7, 360, Kit.CHROME, 6)
	Kit.sector(node, 1.25, 1.5, 360, Kit.SHIELD, 6).position.y = 0.05
	for i in 3:
		Kit.cyl(node, 1.45 - i * 0.3, 7.0, Color(Kit.OVERSHIELD, 0.16), Vector3(0, 3.5, 0), 6, 0.0)
	portals.append({"pos": at, "range": 1.4, "armed": false, "node": node, "action": _go_up})
