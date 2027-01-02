class_name World
extends Node3D
## Die zusammenhängende Welt: alle Räume liegen an echten Orten, dazwischen laufen
## Gänge. Gezeichnet wird nur, was die Kamera sieht; belebt (Gegner) sind
## nur der aktuelle Raum und der, auf den man gerade zuläuft.

const NEST_ORIGIN := Vector3(2000, 0, 0)
const WAKE := 20.0          # Abstand Kamera–Raumrand, ab dem ein Raum belebt wird
const SLEEP := 28.0
const GIANT_STAY := 45.0
const GIANT_RESPAWN := 90.0
const PACK_RESPAWN := 60.0
const NEST_RESPAWN := 90.0
const PYLON_MAX := 4
const PYLON_TIME := 40.0     # danach versinkt ein stehen gebliebener Pylon
const REARM := 6.5          # so weit muss man nach einer Reise weg sein, ehe das Portal wieder greift

var game
var rooms := {}             # feste Oberwelt
var nest_rooms: Array = []
var room: Room              # hier ist der Spieler
var bosses: Array = []
## Der wichtigste Giant für Anzeige und Kamera: erst wer kämpft, dann wer nah ist.
var boss: Boss:
	get:
		var best: Boss = null
		var best_rank := INF
		for b in bosses:
			if b.def.has("practice"):
				continue
			var rank: float = Kit.flat(b.position - game.player.position).length() + (1000.0 if b.state in ["roam", "dead"] else 0.0)
			if rank < best_rank:
				best_rank = rank
				best = b
		return best
var critters: Array = []
var finds: Array = []       # Fundstellen, je Ausflug neu
var clock := 0.0
var giants := {}            # id -> Stand; sie wandern auch, wenn niemand hinsieht
var alpha := {}             # Stand des Alphas im Nest
var nest_spot := ""
var nest_state := "open"    # open, cleared
var nest_timer := 0.0
var portals: Array = []     # {"pos", "range", "action", "armed", "node"}
var tracks := {}            # id -> Fußspuren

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
	giants.clear()
	for id in Giants.DEFS:
		giants[id] = _new_giant(id)
		_draw_tracks(id)
	_place_nest(Rooms.NEST_SPOTS[game.rng.randi() % Rooms.NEST_SPOTS.size()])
	for f in finds:
		f.queue_free()
	finds.clear()
	for r in all_rooms():
		for spot in r.find_spots:
			var f := Find.new()
			f.game = game
			f.item = spot[1]
			f.position = spot[0]
			f.rotation.y = game.rng.randf() * TAU
			add_child(f)
			finds.append(f)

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
	_update_giants(delta, focus)
	_update_nest(delta)
	for p in portals:
		var d: float = Kit.flat(pos - p.pos).length()
		if not p.armed and d > p.get("rearm", p.range + 1.0):
			p.armed = true
			p.erase("rearm")
		for n in p.get("beam", []):
			n.visible = p.armed
		if p.armed and d < p.range:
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

## Ein Mörsergeschoss bleibt als Pylon stecken. Ergebnis: stand der Platz frei?
func plant_pylon(at: Vector3, home: Room) -> bool:
	if home.pylons.size() >= PYLON_MAX or not home.contains(at, 1.5) or home.blocked(at, 2.0):
		return false
	if home.pylons.any(func(n): return Kit.flat(at - n.position).length() < 4.0):
		return false
	var n := Node3D.new()
	n.position = Kit.flat(at)
	add_child(n)
	Kit.cyl(n, 0.95, 2.6, Kit.FRAME, Vector3(0, 1.1, 0), 6, 0.06).rotation = Vector3(0.09, game.rng.randf() * TAU, 0.07)
	Kit.cyl(n, 1.0, 0.3, Kit.SHIELD, Vector3(0, 2.0, 0), 6, 0.0, true)
	Kit.sector(n, 0.0, 1.6, 360, Color(Kit.INK, 0.25), 9).position.y = 0.03
	home.pylons.append(n)
	n.scale = Vector3(1, 0.1, 1)
	n.create_tween().tween_property(n, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var t := n.create_tween()
	t.tween_interval(PYLON_TIME)
	t.tween_callback(sink_pylon.bind(n, home))
	return true

func sink_pylon(n: Node3D, home: Room) -> void:
	if not n in home.pylons:
		return
	home.pylons.erase(n)
	var t := n.create_tween()
	t.tween_property(n, "position:y", -3.2, 0.8)
	t.tween_callback(n.queue_free)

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
	if r.data.has("practice"):
		_spawn_boss("pruefstand", false, r, r.center + Room.to_world(r.data.practice), {})
		bosses[-1].rotation.y = Kit.yaw(Room.to_world(Vector2(-0.6, -1.0)))
	if r.data.get("alpha", false):
		if not r.cleared:
			_spawn_boss(Rooms.NATIVE, true, r, _far_side(r), alpha)
		return
	# Im Raum eines Giants hält sich kein Kleinvieh auf.
	if _giant_at(r) != "":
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
	for b in bosses.filter(func(b): return b.room == r):
		b.clear_telegraphs()
		if b.state != "dead" and not b.def.has("practice"):
			var state: Dictionary = alpha if b.alpha else giants[b.id]
			state["hp"] = b.hp
			state["broken"] = b.parts.keys().filter(b.broken)
		bosses.erase(b)
		b.queue_free()

## Punkt auf der dem Spieler abgewandten Seite.
func _far_side(r: Room) -> Vector3:
	var away := Kit.flat(r.center - game.player.position).normalized()
	return confine(r.center + away * r.radius * 0.3, 2.6, r)

func _spawn_boss(id: String, is_alpha: bool, r: Room, pos: Vector3, state: Dictionary) -> void:
	var b := Boss.new()
	b.game = game
	b.room = r
	b.id = id
	b.alpha = is_alpha
	b.position = pos
	b.rotation.y = game.rng.randf() * TAU
	add_child(b)
	bosses.append(b)
	for part in state.get("broken", []):
		b._break(part, true)
	if state.get("hp", -1.0) > 0.0:
		b.hp = state.hp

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
	for n in b.room.pylons.duplicate():
		sink_pylon(n, b.room)
	if not b.alpha:
		giants[b.id].dead = GIANT_RESPAWN
		_draw_tracks(b.id)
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
		bosses.erase(b)
		b.queue_free())

# ---------------------------------------------------------------- Giant

func _giant_room(id: String) -> Room:
	return rooms[Giants.DEFS[id].route[giants[id].step]]

## Wer hier gerade lebt, sonst "".
func _giant_at(r: Room) -> String:
	for id in giants:
		if giants[id].dead <= 0.0 and _giant_room(id) == r:
			return id
	return ""

func whereabouts() -> Dictionary:
	var out := {}
	for id in giants:
		out[id] = _giant_room(id).id
	return out

func _update_giants(delta: float, focus: Vector3) -> void:
	for id in giants:
		_update_giant(id, delta, focus)

func _new_giant(id: String) -> Dictionary:
	var route: Array = Giants.DEFS[id].route
	var away: Array = range(route.size()).filter(func(i): return not rooms[route[i]].live and _free_for(id, rooms[route[i]]))
	if away.is_empty():
		return {}
	return {"step": away[game.rng.randi() % away.size()], "dir": 1, "timer": GIANT_STAY, "hp": -1.0, "broken": [], "dead": 0.0}

## Zwei Giants teilen sich nie einen Raum.
func _free_for(id: String, r: Room) -> bool:
	var other := _giant_at(r)
	return (other == "" or other == id) and not bosses.any(func(b): return b.room == r and b.id != id)

func _update_giant(id: String, delta: float, focus: Vector3) -> void:
	var giant: Dictionary = giants[id]
	if giant.dead > 0.0:
		giant.dead -= delta
		if giant.dead <= 0.0:
			giant.dead = 0.001
			var fresh := _new_giant(id)
			if fresh:
				giants[id] = fresh
				_draw_tracks(id)
		return
	if bosses.any(func(b): return b.id == id and not b.alpha):
		return
	var here := _giant_room(id)
	if here.live:
		_spawn_boss(id, false, here, _far_side(here), giant)
		return
	giant.timer -= delta
	if giant.timer > 0.0:
		return
	var route: Array = Giants.DEFS[id].route
	var step: int = posmod(giant.step + giant.dir, route.size())
	var next: Room = rooms[route[step]]
	if not _free_for(id, next):
		giant.dir = -giant.dir  # ausweichen statt sich gegenüberzustehen
		giant.timer = 4.0
		return
	if next.live:
		# Er kommt sichtbar durch den Gang herein, aber nur, wenn der Eingang nicht im Bild ist.
		var mouth := next.mouth(here)
		if Kit.flat(mouth - focus).length() < 22.0:
			giant.timer = 4.0
			return
		_spawn_boss(id, false, next, confine(mouth, 2.0, next), giant)
	giant.step = step
	giant.timer = GIANT_STAY
	_draw_tracks(id)

## Fußspuren in den Nachbarräumen, durch den Gang bis zum Giant.
func _draw_tracks(id: String) -> void:
	if tracks.has(id):
		tracks[id].queue_free()
		tracks.erase(id)
	if giants[id].dead > 0.0:
		return
	var here := _giant_room(id)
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
					prints.box(Vector3(0.3, 0.02, 0.75), (Giants.DEFS[id].color as Color).darkened(0.12), Vector3(q.x, 0.022, q.y) + Vector3(toe, 0, 0).rotated(Vector3.UP, yaw), Vector3(0, yaw + toe * 0.6, 0))
				side = -side
				walked += 2.1
			walked -= length
	var node := Node3D.new()
	add_child(node)
	tracks[id] = node
	prints.commit(node, Kit.batch_mat("glow"))

# ---------------------------------------------------------------- Nest

func _place_nest(spot: String) -> void:
	nest_spot = spot
	nest_state = "open"
	alpha = {"hp": -1.0, "broken": []}
	var node := Node3D.new()
	node.position = rooms[spot].nest_pos
	add_child(node)
	# Loch im Boden, umringt von Kristallen; offen zur Raummitte.
	var b := Kit.Batch.new(true)
	var ink := Kit.Batch.new()
	var glow := Kit.Batch.new()
	var open_dir: Vector3 = Kit.flat(rooms[spot].center - node.position).normalized()
	for k in 3:
		glow.cyl(2.3 - k * 0.55, 2.3 - k * 0.55, 0.01, [Color("7b61d1"), Color("463a6b"), Color("1c1830")][k], Vector3(0, 0.05 + k * 0.006, 0), 9)
	for i in 11:
		var d := Vector3(0, 0, 1).rotated(Vector3.UP, TAU * i / 11.0)
		if d.angle_to(open_dir) < 0.75:
			continue
		var h := 1.2 + 1.7 * fposmod(i * 0.37, 1.0)
		var rot := Vector3(d.z, 0, -d.x) * 0.3
		b.rock(0.85, 0.42, h, Color("5d5270"), d * 2.9 + Vector3(0, h * 0.4, 0), rot, i)
		ink.rock(0.92, 0.49, h + 0.13, Kit.INK, d * 2.9 + Vector3(0, h * 0.4, 0), rot, i)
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
		p["rearm"] = REARM
	enter(r)

## Aufstieg: Lichtschacht zurück zum Nesteingang.
func _add_lift(at: Vector3) -> void:
	var node := Node3D.new()
	node.position = at
	add_child(node)
	Kit.sector(node, 0.0, 1.7, 360, Kit.CHROME, 6)
	Kit.sector(node, 1.25, 1.5, 360, Kit.SHIELD, 6).position.y = 0.05
	# Der Lichtschacht leuchtet nur, wenn der Aufstieg auch greift.
	var beam := []
	for i in 3:
		beam.append(Kit.cyl(node, 1.45 - i * 0.3, 7.0, Color(Kit.OVERSHIELD, 0.16), Vector3(0, 3.5, 0), 6, 0.0))
	portals.append({"pos": at, "range": 1.4, "armed": false, "node": node, "beam": beam, "action": _go_up})
