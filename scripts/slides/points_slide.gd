class_name PointsSlide
extends Slide
## Shared layout for the two points screens: every award in tiers on the
## left (PointsBoard), the points table and a note panel on the right.
##   • PointsAtStakeSlide opens the show: what each award is worth.
##   • PointsTallySlide closes it: winners revealed with their points.
## What each award is worth is set in Config.AWARD_POINTS.

const RIGHT_W := 470.0
const COL_GAP := 36.0
const TABLE_H := 390.0

var board: PointsBoard
var table: StandingsTable
var note: Control
var entries := []


## [eyebrow, title, subtitle]
func header_text() -> Array:
	return ["", "", ""]


func build() -> void:
	var h := header_text()
	var top := add_header(h[0], h[1], h[2]) + 30.0
	var bottom := H - 94.0
	entries = Points.entries(ceremony)

	board = PointsBoard.new()
	board.position = Vector2(MARGIN, top)
	board.size = Vector2(W - MARGIN * 2 - RIGHT_W - COL_GAP, bottom - top)
	add(board)
	board.setup(data, Points.tiers(entries))

	var x := W - MARGIN - RIGHT_W
	table = StandingsTable.new()
	table.position = Vector2(x, top)
	table.size = Vector2(RIGHT_W, TABLE_H)
	add(table)
	table.setup(data, [{"key": "points", "header": "Points", "width": 150}])

	var note_y := top + TABLE_H + 20.0
	add(UI.panel(Rect2(x, note_y, RIGHT_W, bottom - note_y)))
	note = Control.new()
	note.position = Vector2(x, note_y)
	note.size = Vector2(RIGHT_W, bottom - note_y)
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add(note)


## Fills the note panel: eyebrow, a big line, then smaller lines beneath.
## `big_colour` tints the big line (a winner's colour, say). `score`
## ("+5") sits at the right of the big line, in gold.
func set_note(eyebrow: String, big: String, lines: Array, big_colour := Config.SAND, score := "") -> void:
	for c in note.get_children():
		c.queue_free()
	var pad := 30.0
	var w := RIGHT_W - pad * 2
	var e := UI.eyebrow(eyebrow, 13, Config.GOLD)
	e.position = Vector2(pad, 26)
	e.size = Vector2(w, 22)
	e.clip_text = true
	note.add_child(e)
	if score != "":
		var sc := UI.label(score, UI.Face.NUMBER, 44, Config.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_RIGHT)
		sc.position = Vector2(pad, 52)
		sc.size = Vector2(w, 58)
		note.add_child(sc)
		w -= UI.font(UI.Face.NUMBER).get_string_size(score, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x + 20
	var f := UI.font(UI.Face.SERIF_BOLD)
	var px := 44
	while px > 30 and f.get_string_size(big, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w:
		px -= 2
	var b := UI.label(big, UI.Face.SERIF_BOLD, px, big_colour)
	b.position = Vector2(pad - 1, 52)
	b.size = Vector2(w, 58)
	var y := 116.0
	# Still too long (an award's full name): two lines, the rest move down.
	if f.get_string_size(big, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w:
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.max_lines_visible = 2
		b.size.y = f.get_height(px) * 2 + 4
		y += b.size.y - 58
	else:
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	note.add_child(b)
	w = RIGHT_W - pad * 2
	for line in lines:
		var l := UI.label(line, UI.Face.ITALIC, 24, Config.SAND_DIM)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		l.position = Vector2(pad, y)
		l.size = Vector2(w, 0)
		note.add_child(l)
		y += l.get_line_count() * UI.font(UI.Face.ITALIC).get_height(24) + 4.0
	note.modulate.a = 0.0
	note.create_tween().tween_property(note, "modulate:a", 1.0, 0.4)
