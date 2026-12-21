class_name MoneyPopup
extends Control
## Cash notes on the right edge of the screen: "+$450" when money comes in and
## "-$150" when it goes out. Each note eases up a little, holds, then fades.
## It only redraws while a note is on screen, so it costs nothing when quiet.

const LIFETIME: float = 2.0
const RISE: float = 26.0
const ROW: float = 34.0
const MAX_NOTES: int = 5

var _notes: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Keep animating while the tree is paused (the shop menu pauses the game).
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(true)


## Add a note for a change in Liam's cash. Positive amounts show "+$N".
func pop(amount: int) -> void:
	if amount == 0:
		return
	_notes.append({"amount": amount, "t": 0.0})
	while _notes.size() > MAX_NOTES:
		_notes.pop_front()
	queue_redraw()


func _process(delta: float) -> void:
	if _notes.is_empty():
		return
	for i in range(_notes.size() - 1, -1, -1):
		var note: Dictionary = _notes[i]
		var next_t: float = float(note["t"]) + delta
		if next_t >= LIFETIME:
			_notes.remove_at(i)
		else:
			note["t"] = next_t
			_notes[i] = note
	queue_redraw()


## Text of the newest note ("" when none is showing). Used by the self-test.
func active_text() -> String:
	if _notes.is_empty():
		return ""
	return label_for(int((_notes[_notes.size() - 1] as Dictionary)["amount"]))


func note_count() -> int:
	return _notes.size()


static func label_for(amount: int) -> String:
	if amount > 0:
		return "+$%d" % amount
	return "-$%d" % -amount


func _draw() -> void:
	if _notes.is_empty():
		return
	var font: Font = ThemeDB.fallback_font
	var width: float = size.x - 6.0
	for slot in range(_notes.size()):
		# Newest note on top; older notes slide down one row.
		var note: Dictionary = _notes[_notes.size() - 1 - slot]
		var t: float = float(note["t"])
		var amount: int = int(note["amount"])
		var k: float = clampf(t / LIFETIME, 0.0, 1.0)
		var alpha: float = clampf((1.0 - k) * 4.0, 0.0, 1.0)
		var rise: float = RISE * (1.0 - (1.0 - k) * (1.0 - k))
		var y: float = 34.0 + float(slot) * ROW + (ROW - 26.0) - rise
		var txt: String = label_for(amount)
		var fsize: int = 28 if amount > 0 else 23
		var col: Color = Color(0.55, 0.96, 0.60, alpha) if amount > 0 else Color(1.0, 0.58, 0.48, alpha)
		var pos: Vector2 = Vector2(0.0, y)
		draw_string_outline(font, pos, txt, HORIZONTAL_ALIGNMENT_RIGHT, width, fsize, 6, Color(0.02, 0.05, 0.03, 0.80 * alpha))
		draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_RIGHT, width, fsize, col)
