extends SceneTree
## Plays the game by itself for a test video: taps like a player, shows a caption and a
## ring at each tap, and checks what happened. tools/record_video.sh runs it.
## A demo extends this file and fills in play(). See tools/demo_fight.gd.

const TAP_COLOR := Color(1.0, 0.88, 0.3)

var _checks: int = 0
var _failures: int = 0
var _caption: Label
var _ring: Line2D


func _initialize() -> void:
	_run()


## Override this with the steps to show.
func play() -> void:
	check(false, "this demo has no play() steps")


func _run() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	_add_overlay()
	await wait(1.0)
	await play()
	if _checks == 0:
		check(false, "the demo checked something")
	await wait(1.5)
	print("DEMO FINISHED, failed checks: %d" % _failures)
	quit(1 if _failures > 0 else 0)


## Seconds of video, not of real time.
func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


## Say on screen what the viewer is about to see.
func caption(text: String) -> void:
	_caption.text = text
	await wait(1.5)


## A real check: a failed one makes the recording script fail.
func check(passed: bool, what: String) -> void:
	print(("CHECK OK: " if passed else "CHECK FAILED: ") + what)
	_checks += 1
	if not passed:
		_failures += 1


## An autoload by name. Demos cannot write MatchState directly: this script is loaded
## before the autoloads exist.
func autoload(autoload_name: String) -> Node:
	return root.get_node(autoload_name)


## A node of the running scene by its unique name, for example ui("EndTurnButton").
func ui(unique_name: String) -> Node:
	return current_scene.get_node("%" + unique_name)


func tap_cell(cell: Vector2i) -> void:
	var board: Node2D = ui("Board")
	var centre: Vector2 = (Vector2(cell) + Vector2.ONE * 0.5) * board.CELL_SIZE
	await tap(board.get_global_transform_with_canvas() * centre)


func tap_button(unique_name: String) -> void:
	var button: Button = ui(unique_name)
	# A panel that was just shown gets its final place a moment later.
	await wait(0.1)
	# Only a failure counts as a check here: pressing a button proves nothing by itself.
	if not button.is_visible_in_tree() or button.disabled:
		check(false, "%s can be pressed" % unique_name)
	await tap(button.get_global_rect().get_center())


## Wait until the die has stopped, so the attack's result is there to check.
func wait_for_roll() -> void:
	while current_scene.is_rolling:
		await process_frame


## Send a real click, so it goes through InputSetup and the buttons like a player's tap.
func tap(point: Vector2) -> void:
	_ring.position = point
	_ring.show()
	await wait(0.4)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = root.get_final_transform() * point
		event.global_position = event.position
		Input.parse_input_event(event)
		await process_frame
	await wait(0.4)
	_ring.hide()


func _add_overlay() -> void:
	# On the root, not in the game scene, so "Play again" does not remove it.
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)

	_caption = Label.new()
	_caption.position = Vector2(20.0, 80.0)
	_caption.size = Vector2(300.0, 0.0)
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption.add_theme_font_size_override("font_size", 22)
	_caption.add_theme_color_override("font_color", TAP_COLOR)
	layer.add_child(_caption)

	_ring = Line2D.new()
	_ring.width = 4.0
	_ring.closed = true
	_ring.default_color = TAP_COLOR
	for i in 24:
		_ring.add_point(Vector2.from_angle(TAU * i / 24.0) * 20.0)
	_ring.hide()
	layer.add_child(_ring)
