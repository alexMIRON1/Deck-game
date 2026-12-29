class_name DieView
extends Control
## One 3D die, drawn with flat shaded triangles: a d20 is an icosahedron, a d8 an octahedron.
## Hidden until it is rolled. It never rolls anything itself: it is told what to land on,
## and the tumble is a fixed motion, so no Rng is used.

const COLOR_BODY := Color(0.42, 0.47, 0.62)
const COLOR_BODY_CRITICAL := Color(0.66, 0.48, 0.12)
const COLOR_EDGE := Color(0.82, 0.85, 0.94)
const COLOR_CRITICAL := Color(1.0, 0.80, 0.2)
const COLOR_NAME := Color(0.75, 0.77, 0.82)
const COLOR_SHADOW := Color(0.0, 0.0, 0.0, 0.35)
const COLOR_BONUS := Color(0.45, 0.95, 0.55)
const EDGE_WIDTH: float = 1.5
const NAME_FONT_SIZE: int = 20
const SIDE_NUMBER_ALPHA: float = 0.4 # numbers on the faces that did not come up
const MIN_NUMBER_FACING: float = 0.25 # faces seen more edge-on than this get no number
## Camera and light, in die sizes. x is right, y is up, z comes towards the player.
const CAMERA_DISTANCE: float = 6.0
const LIGHT := Vector3(-0.4, 0.6, 0.7)
const SHADE_DARK: float = 0.45
const SHADE_LIGHT: float = 1.2
const TUMBLE_AXIS := Vector3(0.8, 0.5, 0.33)
const TUMBLE_TURNS: float = 2.5
const TUMBLE_BOUNCES: float = 3.0
const HOP_HEIGHT: float = 16.0
const BONUS_FONT_SIZE: int = 32
## Shares of the bonus animation: it pops up, waits, then flies into the die.
const BONUS_GROWN: float = 0.2
const BONUS_LEAVES: float = 0.45
const BONUS_ARRIVES: float = 0.75
const NUMBER_POP: float = 0.4 # how much the number swells when the bonus lands

## Number of sides. 20 is drawn as a d20, anything else as the eight-sided die.
@export var sides: int = 20:
	set(value):
		sides = value
		_build_faces()
		_turn_to(1, 0.0)
		queue_redraw()

## What the face turned to the player says. Empty while the die tumbles, when every face
## shows its own number.
var face_text: String = ""
var highlighted: bool = false
## Where the die is in its tumble: `spin` radians from landed, lifted by `hop` pixels.
var spin: float = 0.0
var hop: float = 0.0
## The bonus on its way into the die ("+3", "x2"), empty when there is none.
var bonus_text: String = ""
var bonus_progress: float = 0.0 # 0 = just appeared, 1 = reached the number
var number_scale: float = 1.0
var orientation := Basis.IDENTITY

var _faces: Array[Face] = []
## The face the die lands on, and the roll it stands for.
var _landing_face: Face
var _landing_value: int = 1


class Face:
	extends RefCounted

	var corners: PackedVector3Array
	var center: Vector3
	var normal: Vector3
	var up: Vector3 # where the top of its number points
	var number: int = 0


func _init() -> void:
	_build_faces()
	_turn_to(1, 0.0)


## One frame of the roll that ends on `value`; `progress` goes from 0 (thrown) to 1 (landed).
func animate(progress: float, value: int) -> void:
	var left := 1.0 - progress
	spin = TAU * TUMBLE_TURNS * left * left # fast at first, at rest at the end
	hop = absf(sin(progress * PI * TUMBLE_BOUNCES)) * HOP_HEIGHT * left
	_turn_to(value, spin)
	face_text = ""
	highlighted = false
	bonus_text = ""
	number_scale = 1.0
	show()
	queue_redraw()


## Turn to the rolled number, at rest; `gold` marks a critical hit.
func show_face(value: int, gold: bool = false) -> void:
	_turn_to(value, 0.0)
	face_text = str(value)
	highlighted = gold
	spin = 0.0
	hop = 0.0
	bonus_text = ""
	number_scale = 1.0
	show()
	queue_redraw()


## Write another number (a total) on the landed face. The die itself does not move.
func show_total(value: int) -> void:
	face_text = str(value)
	bonus_text = ""
	number_scale = 1.0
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


## The number printed on the face that is turned to the player.
func front_number() -> int:
	return _printed_number(_front_face())


## The landing face carries the roll. That only differs from the die's own numbering when
## the damage die is set to something other than a d8 or a d20 in the Inspector.
func _printed_number(face: Face) -> int:
	if face == _landing_face:
		return _landing_value
	return (face.number - 1) % sides + 1


## How far the middle of that face is from the middle of the die, seen by the player.
func front_offset() -> Vector2:
	var middle := orientation * _front_face().center
	return Vector2(middle.x, middle.y)


func _front_face() -> Face:
	var front: Face = _faces[0]
	for face in _faces:
		if (orientation * face.normal).z > (orientation * front.normal).z:
			front = face
	return front


## Turn the die so the face for `value` looks at the player, `angle` radians short of it.
func _turn_to(value: int, angle: float) -> void:
	_landing_value = value
	var wanted := posmod(value - 1, _faces.size()) + 1
	for face in _faces:
		if face.number == wanted:
			_landing_face = face
			var right := face.up.cross(face.normal)
			# The transpose turns the face's own directions into the screen's.
			var landed := Basis(right, face.up, face.normal).transposed()
			# Landed, the face looks straight at the player, so its number is in the middle.
			orientation = Basis(TUMBLE_AXIS.normalized(), angle) * landed


## Every three corners that are all one edge apart make a face.
func _build_faces() -> void:
	var corners := _icosahedron() if sides == 20 else _octahedron()
	var edge := INF
	for i in range(1, corners.size()):
		edge = minf(edge, corners[0].distance_to(corners[i]))
	_faces = []
	for a in corners.size():
		for b in range(a + 1, corners.size()):
			for c in range(b + 1, corners.size()):
				var longest := maxf(corners[a].distance_to(corners[b]), maxf(
						corners[b].distance_to(corners[c]), corners[a].distance_to(corners[c])))
				if longest < edge * 1.01:
					_faces.append(_make_face(corners[a], corners[b], corners[c]))
	_number_faces()


func _make_face(a: Vector3, b: Vector3, c: Vector3) -> Face:
	var face := Face.new()
	face.corners = PackedVector3Array([a, b, c])
	face.center = (a + b + c) / 3.0
	face.normal = face.center.normalized()
	face.up = (a - face.center).normalized()
	return face


## Like a real die, opposite faces add up to one more than the number of sides.
func _number_faces() -> void:
	var next := 1
	for face in _faces:
		if face.number != 0:
			continue
		face.number = next
		for other in _faces:
			if other.normal.dot(face.normal) < -0.99:
				other.number = _faces.size() + 1 - next
		next += 1


func _icosahedron() -> PackedVector3Array:
	var golden := (1.0 + sqrt(5.0)) / 2.0
	var corners := PackedVector3Array()
	for a: float in [-1.0, 1.0]:
		for b: float in [-golden, golden]:
			corners.append(Vector3(0.0, a, b).normalized())
			corners.append(Vector3(a, b, 0.0).normalized())
			corners.append(Vector3(b, 0.0, a).normalized())
	return corners


func _octahedron() -> PackedVector3Array:
	return PackedVector3Array([Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN,
			Vector3.BACK, Vector3.FORWARD])


func _draw() -> void:
	# The die fills a square as wide as the control; its name goes underneath.
	var radius := size.x * 0.44
	var rest := Vector2(size.x, size.x) / 2.0
	_draw_shadow(rest, radius)
	_draw_body(rest + Vector2(0.0, -hop), radius)
	draw_set_transform(Vector2.ZERO)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(0.0, size.x + NAME_FONT_SIZE), tr("d%d") % sides,
			HORIZONTAL_ALIGNMENT_CENTER, size.x, NAME_FONT_SIZE, COLOR_NAME)
	if not bonus_text.is_empty():
		_draw_bonus(font, rest)


## A flat oval on the table that stays put while the die hops.
func _draw_shadow(rest: Vector2, radius: float) -> void:
	var shrink := 1.0 - hop / (HOP_HEIGHT * 3.0)
	draw_set_transform(rest + Vector2(0.0, radius), 0.0, Vector2(1.0, 0.22) * shrink)
	draw_circle(Vector2.ZERO, radius * 0.8, COLOR_SHADOW)


## The die is convex, so drawing only the faces that look at the camera is enough.
func _draw_body(center: Vector2, radius: float) -> void:
	var camera := Vector3(0.0, 0.0, CAMERA_DISTANCE)
	var front := _front_face()
	var edge := COLOR_CRITICAL if highlighted else COLOR_EDGE
	for face in _faces:
		var normal := orientation * face.normal
		var middle := orientation * face.center
		if normal.dot(camera - middle) <= 0.05:
			continue
		var points := PackedVector2Array()
		for corner in face.corners:
			points.append(center + _project(orientation * corner, radius))
		var body := COLOR_BODY_CRITICAL if highlighted else COLOR_BODY
		var light := lerpf(SHADE_DARK, SHADE_LIGHT, maxf(normal.dot(LIGHT.normalized()), 0.0))
		var shade := Color(body.r * light, body.g * light, body.b * light)
		draw_set_transform(Vector2.ZERO)
		draw_primitive(points, PackedColorArray([shade, shade, shade]), PackedVector2Array())
		points.append(points[0])
		draw_polyline(points, edge, EDGE_WIDTH, true)
		if normal.z > MIN_NUMBER_FACING:
			_draw_number(face, center + _project(middle, radius), face == front)


## The number lies flat on its face, so it turns and squashes with the die.
func _draw_number(face: Face, at: Vector2, is_front: bool) -> void:
	var right := orientation * face.up.cross(face.normal)
	var up := orientation * face.up
	# Screen y points down, the die's y points up.
	draw_set_transform_matrix(Transform2D(
			Vector2(right.x, -right.y), Vector2(-up.x, up.y), at))
	var text := str(_printed_number(face))
	var font_size := 24 if sides == 20 else 34
	var color := Color.WHITE
	var outline := Color.BLACK
	var landed := not face_text.is_empty()
	if landed and is_front:
		text = face_text
		font_size = roundi(font_size * 1.15 * number_scale)
		color = COLOR_CRITICAL if highlighted else Color.WHITE
	elif landed:
		color.a = SIDE_NUMBER_ALPHA
		outline.a = SIDE_NUMBER_ALPHA
	var font := ThemeDB.fallback_font
	var baseline := Vector2(-size.x / 2.0, font_size * 0.35)
	draw_string_outline(font, baseline, text, HORIZONTAL_ALIGNMENT_CENTER, size.x,
			font_size, 6, outline)
	draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, color)


## Screen offset of a point of the die: nearer points are drawn a little larger.
func _project(point: Vector3, radius: float) -> Vector2:
	var depth := CAMERA_DISTANCE / (CAMERA_DISTANCE - point.z)
	return Vector2(point.x, -point.y) * radius * depth


## The bonus starts at the die's upper right corner and ends on its number.
func _draw_bonus(font: Font, die_center: Vector2) -> void:
	var corner := Vector2(size.x - 8.0, 12.0)
	var time := bonus_progress * BONUS_ARRIVES
	var flight := clampf((time - BONUS_LEAVES) / (BONUS_ARRIVES - BONUS_LEAVES), 0.0, 1.0)
	var grown := clampf(time / BONUS_GROWN, 0.0, 1.0)
	var font_size := roundi(BONUS_FONT_SIZE * lerpf(0.4, 1.0, grown))
	var at := corner.lerp(die_center, flight * flight)
	var baseline := at + Vector2(-size.x / 2.0, font_size * 0.35)
	draw_string_outline(font, baseline, bonus_text, HORIZONTAL_ALIGNMENT_CENTER, size.x,
			font_size, 8, Color.BLACK)
	draw_string(font, baseline, bonus_text, HORIZONTAL_ALIGNMENT_CENTER, size.x,
			font_size, COLOR_BONUS)
