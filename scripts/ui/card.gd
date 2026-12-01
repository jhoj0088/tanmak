extends Node2D
## 챕터 카드 (검은 화면에 큰 글씨). main.show_card() 가 사용한다.
const P = preload("res://scripts/art/palette.gd")

signal done
var big := ""
var small := ""
var t := 0.0
var dur := 0.0
var active := false
var finished := true
var backdrop_only := false     # 기억 장면: 검은 바탕 + 위쪽 그림 칸
var picture: Texture2D = null  # 기억 장면의 그림 (없으면 빈 칸)


func start(b: String, s: String, sec: float) -> void:
	big = b
	small = s
	t = 0.0
	dur = sec
	active = true
	finished = false


func stop() -> void:
	active = false
	queue_redraw()


func _process(delta: float) -> void:
	if not active:
		return
	queue_redraw()
	if backdrop_only:
		t += delta          # 컷신 그림이 흘러가는 시간
		return
	if finished:
		return
	t += delta
	if t >= dur or (t > 0.8 and Input.is_action_just_pressed("confirm")):
		finished = true
		done.emit()


func _draw() -> void:
	if not active:
		return
	var f: Font = Game.font
	if backdrop_only:
		# 컷신·기억 장면: 위아래 검은 띠 사이에 16:9 그림 칸 (화면 640×360). 대화창은 그 아래쪽에 겹쳐 뜬다.
		#   그림: art/cutscene/<이름>.png, 2배 픽셀. 320×180 이면 딱 맞고,
		#         그보다 크면 (권장 352×198) 남는 만큼 천천히 흘러간다 (그림 1픽셀씩, 화면 2px 단위).
		#   쓰는 법: story 에서 cutscene("이름", [대사...]) 또는 memory([대사...], "이름")
		draw_rect(Rect2(0, 0, 640, 480), P.NIGHT_950)
		var view := Rect2(0, 20, 640, 360)
		if picture != null:
			var extra := (picture.get_size() - view.size / 2.0).max(Vector2.ZERO)
			var k := clampf(t / 14.0, 0.0, 1.0)
			var off := Vector2(roundf(extra.x * k), roundf(extra.y * (1.0 - k)))
			draw_texture_rect_region(picture, view, Rect2(off, view.size / 2.0))
		else:
			draw_rect(view, P.UI_BG)
			for i in 30:
				if sin(t * 0.8 + i) > -0.3:
					draw_rect(Rect2(float((i * 211) % 320) * 2.0, view.position.y + float((i * 97) % 170) * 2.0, 2, 2), Color(P.UI_INK, 0.35 if i % 3 == 0 else 0.18))
		draw_rect(Rect2(0, view.position.y - 2, 640, 2), P.UI_LINE_SOFT)
		draw_rect(Rect2(0, view.end.y, 640, 2), P.UI_LINE_SOFT)
		if small != "":
			draw_string(f, Vector2(10, 14), small, HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, P.UI_MUTED)
		return
	# 챕터 카드: 교실 벽에 걸린 칠판에 분필로 쓴 제목
	draw_rect(Rect2(0, 0, 640, 480), P.WALL_100)
	draw_rect(Rect2(0, 330, 640, 150), P.WALL_300)                 # 징두리
	draw_rect(Rect2(0, 326, 640, 4), P.WOOD_500)
	draw_rect(Rect2(0, 462, 640, 18), P.INLAY_900)                 # 걸레받이
	var board := Rect2(70, 96, 500, 236)
	draw_rect(Rect2(board.position + Vector2(6, 6), board.size), Color(P.NIGHT_950, 0.25))
	draw_rect(board, P.WOOD_900)
	draw_rect(board.grow(-2), P.WOOD_500)
	draw_rect(Rect2(board.position.x + 2, board.position.y + 2, board.size.x - 4, 2), P.WOOD_300)
	var slate := board.grow(-10)
	draw_rect(slate, P.BENCH_700)
	draw_rect(Rect2(slate.position, Vector2(slate.size.x, 2)), P.BENCH_700.darkened(0.3))
	for i in 9:                                                    # 지우개 자국
		draw_rect(Rect2(slate.position.x + 20 + (i * 137) % 420, slate.position.y + 14 + (i * 53) % 180, 40 + (i * 29) % 60, 2), Color(P.PAPER, 0.04))
	# 분필 받침과 분필
	draw_rect(Rect2(board.position.x + 30, board.end.y - 2, board.size.x - 60, 8), P.WOOD_700)
	draw_rect(Rect2(board.position.x + 30, board.end.y - 2, board.size.x - 60, 2), P.WOOD_300)
	var chalk := [P.PAPER, P.PILLAR_300, P.PEACH_300]
	for i in 3:
		draw_rect(Rect2(board.position.x + 60 + i * 22, board.end.y - 6, 14, 4), chalk[i])
	draw_rect(Rect2(board.end.x - 110, board.end.y - 10, 32, 8), P.INLAY_900)       # 지우개
	draw_rect(Rect2(board.end.x - 110, board.end.y - 4, 32, 2), P.WALL_300)
	# 글자
	draw_string(f, Vector2(0, 186), small, HORIZONTAL_ALIGNMENT_CENTER, 640, Game.FL, P.PILLAR_300)
	draw_string(f, Vector2(0, 240), big, HORIZONTAL_ALIGNMENT_CENTER, 640, 36, P.PAPER)
	var k := clampf(t / 1.2, 0.0, 1.0)
	var lw := roundf(240.0 * k / 2.0) * 2.0
	draw_rect(Rect2(200, 262, lw, 2), Color(P.PAPER, 0.9))
	draw_rect(Rect2(200, 266, roundf(lw * 0.6 / 2.0) * 2.0, 2), Color(P.PILLAR_300, 0.8))
