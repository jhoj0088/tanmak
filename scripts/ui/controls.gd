extends Node2D
## 조작법 화면. 새 게임을 시작할 때 프롤로그 전에 한 번 뜨고, 타이틀의 '조작법'으로 언제든 다시 볼 수 있다.
## Z / Space / Enter (또는 X) 로 닫는다. 닫히면 closed 신호.
const P = preload("res://scripts/art/palette.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")

signal closed

const BOX := Rect2(40, 28, 560, 424)
const ROW_H := 34.0

## [하는 일, [키...], 덧붙임]
const KEYBOARD := [
	["이동", ["↑ ↓ ← →", "W A S D"], ""],
	["확인 · 조사 · 말 걸기", ["Z", "Space", "Enter"], ""],
	["취소", ["X", "Backspace"], ""],
	["메뉴 (가방 · 휴대폰)", ["C", "Esc"], ""],
	["달리기", ["Shift"], "누르고 있기"],
	["학교 지도", ["M"], ""],
	["대화 빨리 넘기기", ["Ctrl"], "누르고 있기"],
]
const TOUCH := [
	["이동", ["패드"], ""],
	["확인 · 조사 · 말 걸기", ["Z"], ""],
	["취소 · 폭탄", ["X"], ""],
	["메뉴", ["C"], ""],
	["달리기 · 정밀 이동", ["S"], "누르고 있기"],
]
const BATTLE := [
	"* 전투: 하트를 움직여 탄을 피한다. 하트 가운데 점에 맞을 때만 다친다.",
	"* Z 를 누르고 있으면 위로 쏜다. Shift 를 누르고 있으면 천천히 움직이며 판정점이 보인다.",
	"* 탄을 아슬아슬하게 스치면(그레이즈) 집중이 찬다. 집중 50 으로 X = 폭탄 (화면의 탄을 지운다).",
]

var t := 0.0
var open_frame := 0
var start := true            # false 면 '닫는다' 로 안내 (타이틀·메뉴에서 다시 볼 때)


func _ready() -> void:
	open_frame = Engine.get_process_frames()


func _process(delta: float) -> void:
	t += delta
	queue_redraw()
	if t < 0.4 or Engine.get_process_frames() == open_frame:
		return
	if Input.is_action_just_pressed("confirm") or Input.is_action_just_pressed("cancel"):
		Snd.play("select")
		closed.emit()
		queue_free()


func _draw() -> void:
	var f: Font = Game.font
	var th: Dictionary = UI.BOX
	draw_rect(Rect2(0, 0, 640, 480), P.NIGHT_950)
	UI.panel(self, BOX, th)
	UI.tab(self, BOX.position + Vector2(14, -14), "조작법", P.PILLAR_300, P.DAY_INK, th)
	var rows: Array = TOUCH if Touch.enabled else KEYBOARD
	var y := BOX.position.y + 44.0
	for r in rows:
		draw_string(f, Vector2(BOX.position.x + 26, y), r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FL, th["ink"])
		var x := BOX.position.x + 300.0
		var ks: Array = r[1]
		for i in ks.size():
			x = _key(Vector2(x, y), ks[i], th)
			if i < ks.size() - 1:
				draw_string(f, Vector2(x + 2, y - 4), "/", HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, th["muted"])
				x += 16.0
		if r[2] != "":
			draw_string(f, Vector2(x + 4, y - 4), r[2], HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, th["muted"])
		y += ROW_H
	y += 4.0
	draw_rect(Rect2(BOX.position.x + 18, y - 18, BOX.size.x - 36, 2), th["line"])
	for line in BATTLE:
		var w: String = Game.wrap(line, BOX.size.x - 52, Game.FS)
		UI.text(self, Vector2(BOX.position.x + 26, y + 4), w, th["muted"], Game.FS, UI.LH_S)
		y += UI.LH_S * (w.count("\n") + 1) + 4.0
	# 닫기 안내 (깜빡임)
	if int(t * 2.0) % 2 == 0 or t < 0.4:
		var verb := "시작한다" if start else "닫는다"
		var msg := ("Z 를 누르면 " if not Touch.enabled else "Z 버튼을 누르면 ") + verb
		draw_string(f, Vector2(BOX.position.x, BOX.end.y - 18), msg, HORIZONTAL_ALIGNMENT_CENTER, BOX.size.x, Game.FS, th["accent"])


## 키 뚜껑 하나 (큰 글씨). 오른쪽 끝 x 를 돌려준다.
func _key(pos: Vector2, label: String, th: Dictionary) -> float:
	var f: Font = Game.font
	var w := ceilf(f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS).x / 2.0) * 2.0 + 14.0
	var r := Rect2(pos.x, pos.y - 18, w, 22)
	UI.chip(self, r, th["muted"])
	UI.chip(self, Rect2(r.position, r.size - Vector2(0, 2)), th["ink"])
	draw_string(f, Vector2(pos.x + 7, pos.y - 4), label, HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, th["panel"])
	return r.end.x + 6.0
