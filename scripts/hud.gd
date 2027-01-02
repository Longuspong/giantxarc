class_name Hud
extends Control
## Jagd-HUD: Boss oben, Teile rechts, Monarc unten links.

var game

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(_delta: float) -> void:
	queue_redraw()

func _text(pos: Vector2, text: String, size_px: int, color := Kit.INK, center := false, halo := false) -> void:
	var font := ThemeDB.fallback_font
	if center:
		pos.x -= font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x * 0.5
	if halo:  # frei über der Welt, auch auf dunklem Boden lesbar
		draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 8, Color("fdf8ef"))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)

func _bar(rect: Rect2, value: float, color: Color) -> void:
	draw_rect(rect, Color("f3ecdf"))
	draw_rect(Rect2(rect.position, Vector2(rect.size.x * clamp(value, 0.0, 1.0), rect.size.y)), color)
	draw_rect(rect, Kit.INK, false, 2.0)

func _plate(rect: Rect2) -> void:
	draw_rect(rect, Color(1.0, 0.988, 0.961, 0.88))
	draw_rect(rect, Kit.INK, false, 2.0)

func _draw() -> void:
	if not game or not game.player:
		return
	var p: Player = game.player
	var b: Boss = game.boss
	if b and b.state == "roam":
		b = null  # noch nicht im Kampf
	var mg: Vector3 = game.touch.margins() if game.touch else Vector3.ZERO
	var w := size.x
	var h := size.y

	var bw: float = min(440.0 if game.touch else 640.0, w * 0.45)
	var bx := (w - bw) * 0.5
	if game.touch:
		# Zwischen Monarc-Tafel links und Pause-Knopf rechts.
		bx = clamp(bx, 372.0 + mg.x, w - mg.y - 362.0 - bw)
	var right := w - mg.y
	_text(Vector2(bx + bw * 0.5, h - 40), game.room.data.name, 20, Kit.INK, true, true)
	if b:
		_plate(Rect2(bx - 14, 10, bw + 28, 94 if b.load_ > 0.0 or b.burning > 0.0 else 78))
		var name_text: String = b.def.name + ("  [OVERCLOCK]" if b.overclock else "")
		var name_color := Kit.DANGER if b.overclock else Kit.INK
		_text(Vector2(bx + bw * 0.5, 34), name_text, 22, name_color, true)
		_bar(Rect2(bx, 44, bw, 20), b.hp / b.max_hp, Kit.ENEMY)
		_bar(Rect2(bx, 70, bw, 8), b.stagger / b.def.stagger, Kit.SHIELD)
		if b.load_ > 0.0 or b.burning > 0.0:  # Belastung durch Feuer
			_bar(Rect2(bx, 88, bw, 8), b.load_ / b.load_limit if b.burning <= 0.0 else b.burning / Damage.BURN.time, Kit.FIRE)
	else:
		_goal(Vector2(mg.x + 24, 232 if game.touch else 74))
	if b:
		# Verdeckte Teile tauchen erst auf, wenn man an sie herankommt.
		var known: Array = b.parts.keys().filter(func(k): return not b.covered(k))
		_plate(Rect2(right - 262, 10, 250, 10 + 30 * known.size()))
		var y := 36.0
		for id in known:
			var part: Dictionary = b.parts[id]
			var mark := "✔ " if b.broken(id) else ("✂ " if part.kind == "sever" else "◆ ")
			_text(Vector2(right - 250, y), mark + part.name + ("  Kern ×2" if b.broken(id) and not b.gone(id) else ""), 18, Color("8a5f00") if b.broken(id) else Kit.INK)
			y += 30.0
	elif game.room.id == "home":
		_practice_board(Vector2(bx, 10), bw)
	_compass(Vector2(right - 62, 222))
	_title(Vector2(w * 0.5, h * 0.3))
	var lesson: String = game.lesson_text()
	if lesson != "" and not game.over:
		var lw := ThemeDB.fallback_font.get_string_size(lesson, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		_plate(Rect2(bx + bw * 0.5 - lw * 0.5 - 16, 96, lw + 32, 40))
		_text(Vector2(bx + bw * 0.5, 123), lesson, 20, Kit.INK, true)
	if not game.order.is_empty():
		_text(Vector2(bx + bw * 0.5, 118), "Auftrag: " + Orders.text(game.order), 16, Kit.INK, true, true)

	var t := int(game.hunt_time)
	var top := h - 168.0
	if game.touch:
		top = 10.0
		_text(Vector2(mg.x + 24, 196), "%02d:%02d" % [t / 60, t % 60], 26, Kit.INK, false, true)
		# Am Touchscreen rückt die Tafel aus Notch und Rundung.
		draw_set_transform(Vector2(mg.x, 0))
	else:
		_text(Vector2(20, 34), "%02d:%02d" % [t / 60, t % 60], 26, Kit.INK, false, true)
	_plate(Rect2(12, top, 340, 108 if game.touch else 156))
	_text(Vector2(24, top + 26), "MONARC · " + Items.WEAPONS[p.item].name, 18)
	_bar(Rect2(24, top + 36, 316, 20), p.hp / p.max_hp, Kit.PLAYER)
	_bar(Rect2(24, top + 62, 316, 10), p.stamina / Player.MAX_STAMINA, Color("e0a100"))
	_text(Vector2(24, top + 94), p.stance.name + " STANCE" if p.stance else Weapons.DEFS[p.weapon].meter_name, 14, Color("5a6480"))
	if p.weapon == "hammer":
		# Hell: Diese Patronen zündet der Schlag, wenn man jetzt loslässt.
		var fires: int = p.shells() if p.state == "charge" else 0
		for i in 4:
			_bar(Rect2(160 + i * 46, top + 82, 40, 14), clampf(p.meter - i, 0.0, 1.0), Player.CHARGE_COLORS[3] if i >= int(p.meter + 0.01) - fires and i < int(p.meter + 0.01) else Kit.ENEMY)
	else:
		var running: bool = p.overdrive > 0.0 or p.stance_time > 0.0
		_bar(Rect2(160, top + 82, 180, 14), p.skill_level(), Color("2fa893") if running else Kit.PHASE)
	if game.touch:
		return
	var skill: String = Weapons.DEFS[p.weapon].skill.capitalize()
	if p.stance_pick > 0.0:
		_text(Vector2(w * 0.5, h * 0.72), "LMB Speed · RMB Rupture · Q Energy", 22, Kit.INK, true, true)
	_text(Vector2(24, top + 120), "Q  %s: %s" % [skill, "bereit" if p.skill_ready() else ("%d s" % ceil(p.module_cd) if p.weapon == "hammer" else "%d %%" % (p.skill_level() * 100))], 16)
	_text(Vector2(24, top + 144), "E  Reparatur-Kit: %d" % p.repairs, 16)

	var help := "WASD laufen · Maus zielen · LMB leicht · RMB schwer · LEERTASTE ausweichen · R Waffe weg/ziehen · ESC Pause"
	var help_w := ThemeDB.fallback_font.get_string_size(help, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	_text(Vector2(w - 16 - help_w, h - 16), help, 14)

## Gemerktes Stück aus der Schmiede: was noch fehlt. Nur außerhalb der Kämpfe.
func _goal(at: Vector2) -> void:
	var cost := Items.goal_cost(game.save.pin, game.save)
	if cost.is_empty():
		return
	var ready: bool = game.can_pay(cost)
	_text(at, Items.goal_name(game.save.pin) + (": bereit!" if ready else ""), 18, Kit.INK, false, true)
	for item in cost:
		if game.stock(item) < cost[item]:
			at.y += 24
			_text(at, "%d/%d  %s" % [game.stock(item), cost[item], item], 16, Kit.INK, false, true)

## Anzeige des Prüfstands: Schaden je Art und Sekunde, letzte Unterbrechung.
func _practice_board(at: Vector2, bw: float) -> void:
	for b in game.world.bosses:
		if not b.def.has("practice") or Kit.flat(b.position - game.player.position).length() > 9.0:
			continue
		_plate(Rect2(at.x - 14, at.y, bw + 28, 78))
		_text(at + Vector2(0, 24), "PRÜFSTAND", 16)
		_text(at + Vector2(110, 24), b.verdict if b.verdict else {"blades": "Leuchtet der Ring: Er zählt als offen", "sword": "Leuchtet der Ring: schwer schlagen", "axe": "Block loslassen, kurz bevor es trifft: Konter", "hammer": "Leuchtet der Ring: schwer schlagen"}[game.player.weapon], 16, Color("12806c"))
		var out: Dictionary = b.readout()
		var x := at.x
		for type in out:
			_text(Vector2(x, at.y + 62), "%s %d/s" % [Damage.NAMES[type], out[type]], 20)
			draw_rect(Rect2(x, at.y + 67, bw / 3.0 - 16.0, 5), Damage.COLORS[type].darkened(0.1))
			x += bw / 3.0

## Kompass: Norden ist oben; der blaue Zeiger weist nach Hause.
func _compass(c: Vector2) -> void:
	draw_set_transform(Vector2.ZERO)
	draw_circle(c, 44, Color(1.0, 0.988, 0.961, 0.88))
	draw_arc(c, 44, 0, TAU, 48, Kit.INK, 2.0)
	_text(c + Vector2(0, -24), "N", 16, Kit.DANGER, true)
	var to: Vector2 = game.world.home_direction()
	if to == Vector2.ZERO:
		return
	var d := Vector2(to.x, -to.y).normalized()
	var side := d.orthogonal()
	draw_colored_polygon(PackedVector2Array([c + d * 32, c + side * 9, c - side * 9]), Kit.PLAYER)

## Ortsname beim Betreten eines Raums.
func _title(c: Vector2) -> void:
	var t: float = game.title.time
	if t <= 0.0:
		return
	var a: float = min(1.0, t / 0.6) * clampf((2.6 - t) / 0.25, 0.0, 1.0)
	var font := ThemeDB.fallback_font
	for line in [[game.title.text.to_upper(), 46, 0.0, Color("fdf8ef")], [game.title.sub, 22, 36.0, Kit.F10]]:
		var size_px: int = line[1]
		var x: float = c.x - font.get_string_size(line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x * 0.5
		draw_string_outline(font, Vector2(x, c.y + line[2]), line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 12, Color(Kit.INK, a))
		draw_string(font, Vector2(x, c.y + line[2]), line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color(line[3], a))
