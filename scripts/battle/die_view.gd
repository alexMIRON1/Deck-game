class_name DieView
extends Control
## One drawn die: a flat shape with the rolled number on it. Placeholder art for now.
## It only shows the numbers it is given; it never rolls anything.

const COLOR_FILL := Color(0.26, 0.28, 0.33)
const COLOR_EDGE := Color(0.75, 0.77, 0.82)
const COLOR_CRITICAL := Color(1.0, 0.80, 0.2)
const IDLE_ALPHA: float = 0.45
const EDGE_WIDTH: float = 3.0
const NUMBER_FONT_SIZE: int = 34
const NAME_FONT_SIZE: int = 20

## Number of sides. 20 is drawn as a d20, anything else as the eight-sided diamond.
@export var sides: int = 20:
	set(value):
		sides = value
		queue_redraw()

## What is written on the die. Empty before the first attack.
var face_text: String = ""
var highlighted: bool = false


## Show a rolled number; `gold` marks a critical hit.
func show_face(value: int, gold: bool = false) -> void:
	_set_look(str(value), gold, 1.0)


## A die that did not count, because the attack missed.
func show_unused() -> void:
	_set_look("-", false, IDLE_ALPHA)


## Before the first attack.
func show_idle() -> void:
	_set_look("", false, IDLE_ALPHA)


func _set_look(new_text: String, gold: bool, alpha: float) -> void:
	face_text = new_text
	highlighted = gold
	modulate.a = alpha
	queue_redraw()


func _draw() -> void:
	# The shape fills a square as wide as the control; the die's name goes underneath.
	var radius := size.x / 2.0 - EDGE_WIDTH
	var center := Vector2(size.x, size.x) / 2.0
	var edge := COLOR_CRITICAL if highlighted else COLOR_EDGE
	if sides == 20:
		_draw_d20(center, radius, edge)
	else:
		_draw_d8(center, radius, edge)

	var font := ThemeDB.fallback_font
	var baseline := Vector2(0.0, center.y + NUMBER_FONT_SIZE * 0.35)
	draw_string_outline(font, baseline, face_text, HORIZONTAL_ALIGNMENT_CENTER, size.x,
			NUMBER_FONT_SIZE, 8, Color.BLACK)
	draw_string(font, baseline, face_text, HORIZONTAL_ALIGNMENT_CENTER, size.x,
			NUMBER_FONT_SIZE, COLOR_CRITICAL if highlighted else Color.WHITE)
	draw_string(font, Vector2(0.0, size.x + NAME_FONT_SIZE), tr("d%d") % sides,
			HORIZONTAL_ALIGNMENT_CENTER, size.x, NAME_FONT_SIZE, COLOR_EDGE)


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
