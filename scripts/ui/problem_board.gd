extends Node2D
## 문제판: 퍼즐 문제를 한 화면에 통째로 띄워 둔다. 대화창·선택지는 그 아래에 뜬다.
##   이야기에서:  board("제목", ["문제 줄", ...], "아래 작은 안내")  …  board_off()
## 줄 앞에 "▶" 를 붙이면 그 줄을 노랗게 강조한다 (예: 방금 읽은 표지판).
## 글이 많으면 작은 글씨로 바꿔서라도 창 안에 다 넣는다.
const P = preload("res://scripts/art/palette.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")

const X := 24.0
const Y := 16.0
const W := 592.0
const MAX_H := 286.0          # 아래쪽 선택지 창(최대 약 170px)과 겹치지 않는 높이
const PAD := 22.0

var active := false
var title := ""
var rows: Array = []          # [{"text", "hl"}] (줄바꿈 끝난 글)
var note := ""
var size := 24
var lh := 30.0


func show_board(t: String, lines: Array, n := "") -> void:
	title = t
	note = n
	for big in [true, false]:
		size = Game.FL if big else Game.FS
		lh = UI.LH if big else UI.LH_S + 2.0
		rows = []
		for one in lines:
			var s := str(one)
			var hl := s.begins_with("▶")
			if hl:
				s = s.substr(1).strip_edges()
			rows.append({"text": Game.wrap(s, W - PAD * 2.0 - 18.0, size), "hl": hl})
		if _height() <= MAX_H:
			break
	active = true
	queue_redraw()


func hide_board() -> void:
	active = false
	queue_redraw()


func _height() -> float:
	var h := PAD + 30.0 + 14.0             # 제목
	for r in rows:
		h += lh * (r["text"].count("\n") + 1) + 6.0
	if note != "":
		h += 8.0 + UI.LH_S * (Game.wrap(note, W - PAD * 2.0, Game.FS).count("\n") + 1)
	return h + PAD - 6.0


func _draw() -> void:
	if not active:
		return
	var th: Dictionary = UI.BOX
	var r := Rect2(X, Y, W, minf(_height(), MAX_H + 40.0))
	UI.panel(self, r, th)
	var y := Y + PAD + 18.0
	UI.text(self, Vector2(X + PAD, y), title, th["accent"], Game.FL, UI.LH)
	draw_rect(Rect2(X + PAD, y + 10.0, W - PAD * 2.0, 2.0), th["line"])
	y += 30.0 + 14.0
	for row in rows:
		var col: Color = th["accent"] if row["hl"] else th["ink"]
		if row["hl"]:
			UI.heart(self, Vector2(X + PAD - 4.0, y - (18.0 if size == Game.FL else 10.0)), th["signal"])
		UI.text(self, Vector2(X + PAD + 18.0, y if size == Game.FL else y - 6.0), row["text"], col, size, lh)
		y += lh * (row["text"].count("\n") + 1) + 6.0
	if note != "":
		UI.text(self, Vector2(X + PAD, y + 2.0), Game.wrap(note, W - PAD * 2.0, Game.FS), th["muted"], Game.FS, UI.LH_S)
