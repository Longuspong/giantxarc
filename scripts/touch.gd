class_name TouchControls
extends Control
## Querformat-Touch: links virtueller Stick, rechts Aktionsknöpfe.

var stick := Vector2.ZERO
var stick_finger := -1
var stick_origin := Vector2.ZERO
var held := {}  # finger -> action

const BUTTONS := [
	{"action": "attack", "label": "SCHLAG", "off": Vector2(150, 140), "r": 82.0},
	{"action": "heavy", "label": "SCHWER", "off": Vector2(330, 110), "r": 66.0},
	{"action": "dodge", "label": "DASH", "off": Vector2(120, 320), "r": 66.0},
	{"action": "module", "label": "IMPULS", "off": Vector2(290, 280), "r": 52.0},
	{"action": "repair", "label": "KIT", "off": Vector2(440, 230), "r": 46.0},
]

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _exit_tree() -> void:
	for a in held.values():
		Input.action_release(a)

func _center(b: Dictionary) -> Vector2:
	return size - b.off

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var pos: Vector2 = make_input_local(event).position
		if event.pressed:
			for b in BUTTONS:
				if pos.distance_to(_center(b)) <= b.r:
					held[event.index] = b.action
					Input.action_press(b.action)
					return
			if pos.x < size.x * 0.45:
				stick_finger = event.index
				stick_origin = pos
		else:
			if held.has(event.index):
				Input.action_release(held[event.index])
				held.erase(event.index)
			if event.index == stick_finger:
				stick_finger = -1
				stick = Vector2.ZERO
	elif event is InputEventScreenDrag and event.index == stick_finger:
		stick = ((make_input_local(event).position - stick_origin) / 80.0).limit_length(1.0)

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	var font := ThemeDB.fallback_font
	for b in BUTTONS:
		var c := _center(b)
		draw_circle(c, b.r, Color(1, 0.99, 0.96, 0.75 if not held.values().has(b.action) else 1.0))
		draw_arc(c, b.r, 0, TAU, 8 + 1, Kit.INK, 3.0)
		var tw := font.get_string_size(b.label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		draw_string(font, c + Vector2(-tw * 0.5, 6), b.label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Kit.INK)
	var o := stick_origin if stick_finger >= 0 else Vector2(170, size.y - 170)
	draw_arc(o, 90, 0, TAU, 9, Color(Kit.INK, 0.5), 3.0)
	draw_circle(o + stick * 60.0, 36, Color(Kit.PLAYER, 0.7))
