class_name FloatingText
extends Label
## A short word or number over a cell that rises, fades and removes itself.
## Add it to the Board (not to a Unit), so it stays when the unit under it dies.

const RISE_PIXELS: float = 40.0
const SHOW_TIME: float = 0.9
const OUTLINE_SIZE: int = 8


## Call right after creating it, before adding it to the board.
func setup(new_text: String, color: Color, font_size: int, cell: Vector2i) -> void:
	text = new_text
	# It covers a cell, so it must never catch the tap meant for that cell.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# A long word grows to both sides, so it stays centred over the cell.
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	position = Vector2(cell) * Board.CELL_SIZE
	size.x = Board.CELL_SIZE
	add_theme_font_size_override("font_size", font_size)
	add_theme_color_override("font_color", color)
	add_theme_color_override("font_outline_color", Color.BLACK)
	add_theme_constant_override("outline_size", OUTLINE_SIZE)


func _ready() -> void:
	# A tween made by this node stops with it, so a reloaded scene leaves nothing behind.
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "position:y", position.y - RISE_PIXELS, SHOW_TIME)
	# Fades late, so the number can be read first.
	tween.tween_property(self, "modulate:a", 0.0, SHOW_TIME) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(queue_free)
