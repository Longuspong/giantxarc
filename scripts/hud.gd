class_name Hud
extends Control
## Jagd-HUD: Boss oben, Teile rechts, Monarc unten links.

var game

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(_delta: float) -> void:
	queue_redraw()

func _text(pos: Vector2, text: String, size_px: int, color := Kit.INK, center := false) -> void:
	var font := ThemeDB.fallback_font
	if center:
		pos.x -= font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x * 0.5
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
	var w := size.x
	var h := size.y

	var mg: Vector3 = game.touch.margins() if game.touch else Vector3.ZERO
	var bw: float = min(440.0 if game.touch else 640.0, w * 0.45)
	var bx := (w - bw) * 0.5
	if game.touch:
		# Zwischen Monarc-Tafel links und Pause-Knopf rechts.
		bx = clamp(bx, 372.0 + mg.x, w - mg.y - 362.0 - bw)
	_plate(Rect2(bx - 14, 10, bw + 28, 78))
	_text(Vector2(bx + bw * 0.5, 34), "RAMMBOCK · Alpha-ARC" + ("  [OVERCLOCK]" if b.overclock else ""), 22, Kit.DANGER if b.overclock else Kit.INK, true)
	_bar(Rect2(bx, 44, bw, 20), b.hp / Boss.MAX_HP, Kit.ENEMY)
	_bar(Rect2(bx, 70, bw, 8), b.stagger / Boss.STAGGER_MAX, Kit.SHIELD)

	var right := w - mg.y
	_plate(Rect2(right - 262, 10, 250, 128))
	var y := 36.0
	for id in b.parts:
		var part: Dictionary = b.parts[id]
		_text(Vector2(right - 250, y), ("✔ " if b.broken(id) else "◆ ") + part.name, 18, Color("8a5f00") if b.broken(id) else Kit.INK)
		y += 30.0

	var t := int(game.hunt_time)
	var top := h - 168.0
	if game.touch:
		top = 10.0
		_text(Vector2(mg.x + 24, 196), "%02d:%02d" % [t / 60, t % 60], 26)
		# Am Touchscreen rückt die Tafel aus Notch und Rundung.
		draw_set_transform(Vector2(mg.x, 0))
	else:
		_text(Vector2(20, 34), "%02d:%02d" % [t / 60, t % 60], 26)
	_plate(Rect2(12, top, 340, 108 if game.touch else 156))
	_text(Vector2(24, top + 26), "MONARC · " + Weapons.DEFS[p.weapon].name, 18)
	_bar(Rect2(24, top + 36, 316, 20), p.hp / Player.MAX_HP, Kit.PLAYER)
	_bar(Rect2(24, top + 62, 316, 10), p.stamina / Player.MAX_STAMINA, Color("e0a100"))
	_text(Vector2(24, top + 94), Weapons.DEFS[p.weapon].meter_name, 14, Color("5a6480"))
	if p.weapon == "blades":
		_bar(Rect2(160, top + 82, 180, 14), 1.0 if p.overdrive > 0.0 else p.meter / 100.0, Kit.PHASE)
	else:
		for i in 3:
			_bar(Rect2(174 + i * 58, top + 82, 50, 14), 1.0 if p.meter > i else 0.0, Kit.ENEMY)
	if game.touch:
		return
	var mod := "bereit" if p.module_cd <= 0.0 else "%d s" % ceil(p.module_cd)
	_text(Vector2(24, top + 120), "Q  Rebond-Impuls: " + mod, 16)
	_text(Vector2(24, top + 144), "E  Reparatur-Kit: %d" % p.repairs, 16)

	var help := "WASD laufen · Maus zielen · LMB leicht · RMB schwer · LEERTASTE ausweichen · ESC Pause"
	var help_w := ThemeDB.fallback_font.get_string_size(help, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	_text(Vector2(w - 16 - help_w, h - 16), help, 14)
