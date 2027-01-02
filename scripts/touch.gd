class_name TouchControls
extends Control
## Touch-Steuerung (Querformat, Mehrfinger): schwebender Stick links,
## Aktionsknöpfe rechts, Pause oben. Hält Abstand zu Notch und Rundungen.

signal pause_pressed

const STICK_RADIUS := 90.0
const STICK_DEADZONE := 0.18

var game
var stick := Vector2.ZERO
var stick_finger := -1
var stick_origin := Vector2.ZERO
var held := {}  # Finger -> Aktion

## "off" = Abstand der Knopfmitte von der rechten unteren Ecke.
const BUTTONS := [
	{"action": "attack", "label": "SCHLAG", "off": Vector2(135, 130), "r": 84.0},
	{"action": "heavy", "label": "SCHWER", "off": Vector2(320, 100), "r": 68.0},
	{"action": "dodge", "label": "DASH", "off": Vector2(110, 310), "r": 68.0},
	{"action": "skill", "label": "", "off": Vector2(280, 260), "r": 58.0},
	{"action": "repair", "label": "KIT", "off": Vector2(430, 215), "r": 50.0},
]

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _exit_tree() -> void:
	release_all()

func _notification(what: int) -> void:
	# App im Hintergrund: keine hängenden Finger.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		release_all()

func release_all() -> void:
	for a in held.values():
		Input.action_release(a)
	held.clear()
	stick_finger = -1
	stick = Vector2.ZERO

## Mit weggesteckter Waffe gibt es nur Schlag, Rennen, Ziehen und Kit; die Klingen haben keine schwere Taste.
func _shown(action: String) -> bool:
	var p: Player = game.player
	match action:
		"heavy": return p.drawn and (Weapons.DEFS[p.weapon].heavy or p.stance_pick > 0.0)
		"skill": return p.drawn
	return true

## Kleiner Knopf oben rechts: Waffe ziehen oder wegstecken.
func _gear_center() -> Vector2:
	return Vector2(size.x - margins().y - 170.0, 226.0)

## Ränder (links, rechts, unten), die das Gerät verdeckt, in Spielkoordinaten.
func margins() -> Vector3:
	if not OS.has_feature("mobile"):
		return Vector3.ZERO
	var screen := Vector2(DisplayServer.screen_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	var k := size.x / screen.x
	return Vector3(max(0.0, safe.position.x), max(0.0, screen.x - safe.end.x), max(0.0, screen.y - safe.end.y)) * k

func _center(b: Dictionary) -> Vector2:
	var m := margins()
	return size - b.off - Vector2(m.y, m.z)

func _pause_center() -> Vector2:
	return Vector2(size.x - margins().y - 310.0, 48.0)

func _button_at(pos: Vector2) -> String:
	var best := ""
	var best_d := 1.0e9
	for b in BUTTONS.filter(func(b): return _shown(b.action)):
		# Etwas größere Trefferfläche als gezeichnet.
		var d: float = pos.distance_to(_center(b)) - b.r
		if d <= 16.0 and d < best_d:
			best_d = d
			best = b.action
	if best == "" and pos.distance_to(_gear_center()) <= 50.0:
		return "holster"
	return best

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var pos: Vector2 = make_input_local(event).position
		if event.pressed:
			if pos.distance_to(_pause_center()) <= 46.0:
				pause_pressed.emit()
				return
			var action := _button_at(pos)
			if action != "":
				held[event.index] = action
				Input.action_press(action)
			elif pos.x < size.x * 0.5:
				stick_finger = event.index
				stick_origin = pos
		else:
			if held.has(event.index):
				var a: String = held[event.index]
				held.erase(event.index)
				if not held.values().has(a):
					Input.action_release(a)
			if event.index == stick_finger:
				stick_finger = -1
				stick = Vector2.ZERO
	elif event is InputEventScreenDrag and event.index == stick_finger:
		var pos: Vector2 = make_input_local(event).position
		var pull := pos - stick_origin
		# Stick zieht nach, wenn der Daumen wegrutscht.
		if pull.length() > STICK_RADIUS:
			stick_origin = pos - pull.limit_length(STICK_RADIUS)
		var v := ((pos - stick_origin) / STICK_RADIUS).limit_length(1.0)
		stick = v if v.length() > STICK_DEADZONE else Vector2.ZERO

func _process(_delta: float) -> void:
	queue_redraw()

## Zu breite Beschriftungen werden kleiner, damit sie im Knopf bleiben.
func _text(center: Vector2, text: String, size_px: int, room := 999.0) -> void:
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	if w > room:
		size_px = int(size_px * room / w)
		w = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	draw_string(font, center + Vector2(-w * 0.5, size_px * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Kit.INK)

func _draw() -> void:
	var p: Player = game.player
	if not p:
		return
	for b in BUTTONS.filter(func(b): return _shown(b.action)):
		var c := _center(b)
		var label: String = b.label
		var ready := true
		var fill := Color(1, 0.99, 0.96, 0.7)
		match b.action:
			"dodge":
				label = Weapons.DODGE[p.weapon].label if p.drawn else "RENNEN"
				ready = p.stamina >= p.dodge_cost() if p.drawn else not p.winded
				if p.dash_free > 0.0:
					fill = Color(Kit.PHASE, 0.9)
			"skill":
				ready = p.skill_ready()
				label = p._boost().get("name", Weapons.DEFS[p.weapon].skill) if p.weapon == "blades" else Weapons.DEFS[p.weapon].skill
				if ready and p.weapon != "hammer":
					fill = Color(Kit.PHASE, 0.9)
				elif p.module_cd > 0.0 and p.weapon == "hammer":
					label = "%d s" % ceil(p.module_cd)
			"repair":
				ready = p.repairs > 0
				label = "KIT %d" % p.repairs
		if b.action == "heavy" and p.weapon == "axe":
			label = "BLOCK"
		if p.stance_pick > 0.0 and Weapons.STANCES.has(b.action):
			label = Weapons.STANCES[b.action].name
			ready = true
			fill = Color(Kit.PHASE, 0.95)
		if not ready:
			fill = Color(0.6, 0.57, 0.5, 0.55)
		if held.values().has(b.action):
			fill = Color(Kit.F10, 0.95)
		var charging: bool = b.action == "heavy" and p.state == "charge"
		if charging:
			label = "STUFE %d" % p.charge_level()
			var full: float = Weapons.HAMMER_CHARGE_TIMES[3]
			# Ring außen um den Knopf, damit der Daumen ihn nicht verdeckt.
			draw_arc(c, b.r + 14, -PI / 2, -PI / 2 + TAU * min(1.0, p.charge / full), 48, Kit.INK, 20.0)
			draw_arc(c, b.r + 14, -PI / 2, -PI / 2 + TAU * min(1.0, p.charge / full), 48, Player.CHARGE_COLORS[p.charge_level()], 14.0)
		draw_circle(c, b.r, fill)
		draw_arc(c, b.r, 0, TAU, 48, Kit.INK, 3.0)
		if b.action == "skill" and p.weapon != "hammer":
			# Füllstand der Leiste oder Restzeit als Ring am Knopf.
			var part := p.skill_level()
			draw_arc(c, b.r - 7.0, -PI / 2, -PI / 2 + TAU * part, 40, Color("2fa893"), 8.0)
		if b.action == "heavy" and p.weapon == "hammer" and p.drawn:
			# Patronen direkt am Knopf; rot sind die, die beim Loslassen zünden.
			var have := int(p.meter + 0.01)
			for i in 4:
				var at := c + Vector2(0, -(b.r + 34)).rotated((i - 1.5) * 0.24)
				var fires: bool = charging and i < have and i >= have - p.shells()
				draw_circle(at, 10.0, Kit.INK)
				draw_circle(at, 7.5, (Player.CHARGE_COLORS[3] if fires else Kit.ENEMY) if i < have else Color(1, 0.99, 0.96, 0.9))
		_text(c, label, 20, b.r * 1.55)
	var g := _gear_center()
	draw_circle(g, 38, Color(Kit.F10, 0.95) if held.values().has("holster") else Color(1, 0.99, 0.96, 0.8))
	draw_arc(g, 38, 0, TAU, 48, Kit.INK, 3.0)
	_text(g, "WEG" if p.drawn else "ZIEHEN", 16, 60.0)
	var pc := _pause_center()
	draw_circle(pc, 34, Color(1, 0.99, 0.96, 0.85))
	draw_arc(pc, 34, 0, TAU, 48, Kit.INK, 3.0)
	for x in [-9.0, 9.0]:
		draw_rect(Rect2(pc + Vector2(x - 4, -13), Vector2(8, 26)), Kit.INK)
	var m := margins()
	var o := stick_origin if stick_finger >= 0 else Vector2(180 + m.x, size.y - 170 - m.z)
	draw_arc(o, STICK_RADIUS, 0, TAU, 48, Color(Kit.INK, 0.5), 3.0)
	draw_circle(o + stick * (STICK_RADIUS - 25.0), 40, Color(Kit.PLAYER, 0.75))
