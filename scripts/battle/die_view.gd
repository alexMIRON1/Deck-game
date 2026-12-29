class_name DieView
extends Control
## One drawn die: a flat shape with the rolled number on it. Placeholder art for now.
## Hidden until it is rolled. It never rolls anything itself: the result is given to it.

const COLOR_FILL := Color(0.26, 0.28, 0.33)
const COLOR_EDGE := Color(0.75, 0.77, 0.82)
const COLOR_CRITICAL := Color(1.0, 0.80, 0.2)
const EDGE_WIDTH: float = 3.0
const NUMBER_FONT_SIZE: int = 34
const NAME_FONT_SIZE: int = 20
## Numbers that flash past while the die tumbles. A fixed list: no Rng, so the animation
## never changes what a match number gives.
const TUMBLE_FACES: Array[int] = [7, 18, 3, 12, 20, 5, 15, 1, 9, 16]
const TUMBLE_STEPS: int = 12
const TUMBLE_SPINS: float = 2.0
const TUMBLE_BOUNCES: float = 3.0
const HOP_HEIGHT: float = 14.0
const COLOR_BONUS := Color(0.45, 0.95, 0.55)
const BONUS_FONT_SIZE: int = 30
## Shares of the bonus animation: it pops up, waits, then flies into the die.
const BONUS_GROWN: float = 0.2
const BONUS_LEAVES: float = 0.45
const BONUS_ARRIVES: float = 0.75
const NUMBER_POP: float = 0.4 # how much the number swells when the bonus lands

## Number of sides. 20 is drawn as a d20, anything else as the eight-sided diamond.
@export var sides: int = 20:
	set(value):
		sides = value
		queue_redraw()

## What is written on the die. Empty before the first attack.
var face_text: String = ""
var highlighted: bool = false
## Where the shape is in its tumble: turned by `spin` radians, lifted by `hop` pixels.
var spin: float = 0.0
var hop: float = 0.0
## The bonus on its way into the die ("+3", "x2"), empty when there is none.
var bonus_text: String = ""
var bonus_progress: float = 0.0 # 0 = just appeared, 1 = reached the number
var number_scale: float = 1.0


## One frame of the roll; `progress` goes from 0 (thrown) to 1 (landed).
func animate(progress: float) -> void:
	var left := 1.0 - progress
	spin = -TAU * TUMBLE_SPINS * left * left # fast at first, upright at the end
	hop = absf(sin(progress * PI * TUMBLE_BOUNCES)) * HOP_HEIGHT * left
	var step := int(progress * TUMBLE_STEPS) % TUMBLE_FACES.size()
	face_text = str(TUMBLE_FACES[step] % sides + 1)
	highlighted = false
	bonus_text = ""
	number_scale = 1.0
	show()
	queue_redraw()


## Show the rolled number, at rest; `gold` marks a critical hit.
func show_face(value: int, gold: bool = false) -> void:
	face_text = str(value)
	highlighted = gold
	spin = 0.0
	hop = 0.0
	bonus_text = ""
	number_scale = 1.0
	show()
	queue_redraw()


## One frame of a bonus being added to a landed die: `label` appears beside it and flies in,
## then the number changes from `from_value` to `to_value`. `progress` goes from 0 to 1.
func animate_bonus(progress: float, label: String, from_value: int, to_value: int) -> void:
	if progress < BONUS_ARRIVES:
		face_text = str(from_value)
		bonus_text = label
		bonus_progress = progress / BONUS_ARRIVES
		number_scale = 1.0
	else:
		face_text = str(to_value)
		bonus_text = ""
		number_scale = 1.0 + NUMBER_POP * (1.0 - progress) / (1.0 - BONUS_ARRIVES)
	queue_redraw()


func _draw() -> void:
	# The shape fills a square as wide as the control; the die's name goes underneath.
	var radius := size.x / 2.0 - EDGE_WIDTH
	var rest := Vector2(size.x, size.x) / 2.0
	var edge := COLOR_CRITICAL if highlighted else COLOR_EDGE
	# The shape and its number are drawn around (0, 0), then turned and lifted together.
	draw_set_transform(rest + Vector2(0.0, -hop), spin)
	if sides == 20:
		_draw_d20(Vector2.ZERO, radius, edge)
	else:
		_draw_d8(Vector2.ZERO, radius, edge)

	var font := ThemeDB.fallback_font
	var number_size := roundi(NUMBER_FONT_SIZE * number_scale)
	var baseline := Vector2(-rest.x, number_size * 0.35)
	draw_string_outline(font, baseline, face_text, HORIZONTAL_ALIGNMENT_CENTER, size.x,
			number_size, 8, Color.BLACK)
	draw_string(font, baseline, face_text, HORIZONTAL_ALIGNMENT_CENTER, size.x,
			number_size, COLOR_CRITICAL if highlighted else Color.WHITE)
	# The die's name stays still under it.
	draw_set_transform(Vector2.ZERO)
	draw_string(font, Vector2(0.0, size.x + NAME_FONT_SIZE), tr("d%d") % sides,
			HORIZONTAL_ALIGNMENT_CENTER, size.x, NAME_FONT_SIZE, COLOR_EDGE)
	if not bonus_text.is_empty():
		_draw_bonus(font, rest)


## The bonus starts at the die's upper right corner and ends on its number.
func _draw_bonus(font: Font, die_center: Vector2) -> void:
	var corner := Vector2(size.x - 8.0, 12.0)
	var flight := clampf(
			(bonus_progress * BONUS_ARRIVES - BONUS_LEAVES) / (BONUS_ARRIVES - BONUS_LEAVES),
			0.0, 1.0)
	var grown := clampf(bonus_progress * BONUS_ARRIVES / BONUS_GROWN, 0.0, 1.0)
	var font_size := roundi(BONUS_FONT_SIZE * lerpf(0.4, 1.0, grown))
	var at := corner.lerp(die_center, flight * flight)
	var baseline := at + Vector2(-die_center.x, font_size * 0.35)
	draw_string_outline(font, baseline, bonus_text, HORIZONTAL_ALIGNMENT_CENTER, size.x,
			font_size, 8, Color.BLACK)
	draw_string(font, baseline, bonus_text, HORIZONTAL_ALIGNMENT_CENTER, size.x,
			font_size, COLOR_BONUS)


## A d20 seen face-on: a hexagon with one triangle face towards the player.
func _draw_d20(center: Vector2, radius: float, edge: Color) -> void:
	var outline := PackedVector2Array()
	for i in 6:
		outline.append(center + Vector2.from_angle(TAU * i / 6.0 - PI / 2.0) * radius)
	draw_colored_polygon(outline, COLOR_FILL)
	var face := PackedVector2Array()
	for i in 3:
		face.append(center + Vector2.from_angle(TAU * i / 3.0 - PI / 2.0) * radius * 0.8)
	face.append(face[0])
	draw_polyline(face, edge, EDGE_WIDTH / 2.0, true)
	for i in 3:
		draw_line(face[i], outline[i * 2], edge, EDGE_WIDTH / 2.0, true)
	outline.append(outline[0])
	draw_polyline(outline, edge, EDGE_WIDTH, true)


## A d8 seen face-on: a diamond with its lower edge showing.
func _draw_d8(center: Vector2, radius: float, edge: Color) -> void:
	var top := center + Vector2(0.0, -radius)
	var right := center + Vector2(radius, 0.0)
	var bottom := center + Vector2(0.0, radius)
	var left := center + Vector2(-radius, 0.0)
	draw_colored_polygon(PackedVector2Array([top, right, bottom, left]), COLOR_FILL)
	var ridge := center + Vector2(0.0, radius * 0.55)
	draw_polyline(PackedVector2Array([left, ridge, right]), edge, EDGE_WIDTH / 2.0, true)
	draw_line(ridge, bottom, edge, EDGE_WIDTH / 2.0, true)
	draw_polyline(PackedVector2Array([top, right, bottom, left, top]), edge, EDGE_WIDTH, true)
