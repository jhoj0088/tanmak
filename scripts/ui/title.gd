extends Node2D
## 타이틀 화면
const P = preload("res://scripts/art/palette.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")

var main: Node
var sel := 0
var t := 0.0
var chosen := false
var options: Array = []
var picking := false      # '새 게임'을 고른 뒤 난이도를 고르는 중
var diff_sel := 0
var showing_controls := false   # 조작법 화면이 떠 있다


func _ready() -> void:
	options = ["새 게임", "조작법", "개발자 모드"]
	if Game.has_save():
		options = ["이어하기", "새 게임", "조작법", "개발자 모드"]
	diff_sel = Game.difficulty


func _process(delta: float) -> void:
	t += delta
	queue_redraw()
	if chosen or t < 0.5 or showing_controls:
		return
	if picking:
		var n := Game.DIFF_NAMES.size()
		if Input.is_action_just_pressed("move_up"):
			diff_sel = (diff_sel - 1 + n) % n
			Snd.play("move")
		elif Input.is_action_just_pressed("move_down"):
			diff_sel = (diff_sel + 1) % n
			Snd.play("move")
		elif Input.is_action_just_pressed("cancel"):
			picking = false
			Snd.play("move")
		elif Input.is_action_just_pressed("confirm"):
			Snd.play("select")
			chosen = true
			main.start_new_game(diff_sel)
		return
	if Input.is_action_just_pressed("move_up"):
		sel = (sel - 1 + options.size()) % options.size()
		Snd.play("move")
	elif Input.is_action_just_pressed("move_down"):
		sel = (sel + 1) % options.size()
		Snd.play("move")
	elif Input.is_action_just_pressed("confirm"):
		Snd.play("select")
		if options[sel] == "개발자 모드":
			Game.set_dev(not Game.dev)
			return
		if options[sel] == "조작법":
			showing_controls = true
			visible = false
			await main.show_controls(false)
			visible = true
			showing_controls = false
			t = 0.3
			return
		if options[sel] == "이어하기":
			chosen = true
			main.continue_game()
		else:
			picking = true


## 로고: 글자를 6배 픽셀(72px)로 쓰고, 한 칸(6px)씩 밀어 찍어서 테두리와 두께를 만든다.
##   짙은 테두리 → 아래로 한 칸 두께(보라) → 글자 (위 절반 흰색, 아래 절반 노랑)
## 손으로 찍은 로고 그림이 생기면 art/ui/logo.png (2배 픽셀, 폭 320 이하) 로 넣으면 이 글자 대신 그 그림이 나온다.
## 위·아래 색을 가르려고 자르는 칸(Control, clip_contents) 두 개에 같은 글자를 그린다.
const LOGO := "탄막 RPG"
const LOGO_SIZE := 72
const LOGO_PX := 6.0
const LOGO_Y := 122.0          # 글자 밑줄(baseline)
const LOGO_SPLIT := 92.0       # 이 y 위는 흰색, 아래는 노랑
var _logo_top: Control
var _logo_low: Control
var _logo_tex: Texture2D = null
var _logo_checked := false


func _make_logo() -> void:
	_logo_top = _clip_text(Rect2(0, 0, 640, LOGO_SPLIT), P.PAPER)
	_logo_low = _clip_text(Rect2(0, LOGO_SPLIT, 640, 80), P.PILLAR_300)


func _clip_text(area: Rect2, col: Color) -> Control:
	var c := Control.new()
	c.position = area.position
	c.size = area.size
	c.clip_contents = true
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		c.draw_string(Game.font, Vector2(0, LOGO_Y - area.position.y), LOGO, HORIZONTAL_ALIGNMENT_CENTER, 640, LOGO_SIZE, col))
	add_child(c)
	return c


func _draw_logo_back() -> void:
	var f: Font = Game.font
	var u := LOGO_PX
	# 두께: 아래로 한 칸 (보라), 그 둘레도 짙은 테두리
	for ox in [-1, 0, 1]:
		draw_string(f, Vector2(ox * u, LOGO_Y + 2 * u), LOGO, HORIZONTAL_ALIGNMENT_CENTER, 640, LOGO_SIZE, P.NIGHT_950)
	draw_string(f, Vector2(0, LOGO_Y + u), LOGO, HORIZONTAL_ALIGNMENT_CENTER, 640, LOGO_SIZE, P.VIOLET_300)
	# 테두리: 여덟 방향으로 한 칸
	for oy in [-1, 0, 1]:
		for ox in [-1, 0, 1]:
			if ox != 0 or oy != 0:
				draw_string(f, Vector2(ox * u, LOGO_Y + oy * u), LOGO, HORIZONTAL_ALIGNMENT_CENTER, 640, LOGO_SIZE, P.NIGHT_950)


## 창문 한 칸 (2픽셀 격자): 불 켜진 창은 위에 밝은 줄, 꺼진 창은 짙은 남색
func _window(r: Rect2, lit: bool, col: Color) -> void:
	if lit:
		draw_rect(r, col)
		draw_rect(Rect2(r.position, Vector2(r.size.x, 2)), col.lightened(0.4))
		draw_rect(Rect2(r.position.x + r.size.x / 2.0 - 1, r.position.y, 2, r.size.y), col.darkened(0.25))
	else:
		draw_rect(r, P.NIGHT_900)
		draw_rect(Rect2(r.position, Vector2(r.size.x, 2)), P.NIGHT_950)


func _draw() -> void:
	var f: Font = Game.font
	var logo_png := "res://art/ui/logo.png"
	if _logo_tex == null and not _logo_checked:
		_logo_checked = true
		if ResourceLoader.exists(logo_png):
			_logo_tex = load(logo_png)
	if _logo_tex == null and _logo_top == null:
		_make_logo()
	# 밤하늘: 띠 사이를 바둑판 점(디더)으로 잇는다
	var bands := 12
	for i in bands:
		var c0: Color = P.NIGHT_900.lerp(P.VIOLET_500, i / float(bands) * 0.7)
		var c1: Color = P.NIGHT_900.lerp(P.VIOLET_500, (i + 1) / float(bands) * 0.7)
		var y0 := i * 36.0
		draw_rect(Rect2(0, y0, 640, 36), c0)
		for row in 4:
			var yy := y0 + 28.0 + row * 2.0
			var gap := 8 if row < 2 else 4
			var x := float((row % 2) * 2 + (2 if row >= 2 else 0))
			while x < 640.0:
				draw_rect(Rect2(x, yy, 2, 2), c1)
				x += gap
	for i in 70:
		var sx := float((i * 197) % 320) * 2.0
		var sy := float((i * 89) % 115) * 2.0
		var on := sin(t * (1.0 + (i % 5) * 0.4) + i) > -0.2
		if i % 9 == 0:      # 큰 별은 십자
			draw_rect(Rect2(sx - 2, sy, 6, 2), P.PAPER if on else P.UI_LINE)
			draw_rect(Rect2(sx, sy - 2, 2, 6), P.PAPER if on else P.UI_LINE)
		elif on:
			draw_rect(Rect2(sx, sy, 2, 2), P.UI_MUTED if i % 2 == 0 else P.UI_LINE)
	UI.disc(self, Vector2(560, 60), 18, P.PAPER)
	UI.disc(self, Vector2(552, 54), 16, P.NIGHT_900.lerp(P.VIOLET_500, 0.1))
	# 운동장 (천연 잔디) + 골대
	draw_rect(Rect2(0, 410, 640, 70), P.BENCH_700.darkened(0.5))
	for i in 8:
		draw_rect(Rect2(i * 80, 410, 40, 70), P.BENCH_700.darkened(0.4))
	draw_rect(Rect2(0, 410, 640, 2), P.BENCH_700)
	draw_rect(Rect2(38, 418, 44, 2), P.WALL_500)
	draw_rect(Rect2(38, 418, 2, 24), P.WALL_500)
	draw_rect(Rect2(80, 418, 2, 24), P.WALL_500)
	var base := P.UI_PANEL
	var edge := P.UI_LINE
	# 기숙사 (뒤쪽 오른편)
	draw_rect(Rect2(500, 280, 120, 130), P.UI_BG.lerp(P.UI_PANEL, 0.5))
	draw_rect(Rect2(500, 280, 120, 2), P.UI_LINE_SOFT)
	for fl in 5:
		for i in 6:
			_window(Rect2(508 + i * 18, 288 + fl * 24, 8, 10), (i * 5 + fl * 7) % 4 == 0, P.PILLAR_500)
	# S동 (왼쪽) + 천문대 돔
	draw_rect(Rect2(110, 214, 60, 26), base)
	UI.disc(self, Vector2(140, 214), 28, edge)
	UI.disc(self, Vector2(140, 214), 26, base)
	draw_rect(Rect2(112, 214, 56, 26), base)
	draw_rect(Rect2(110, 214, 2, 26), edge)
	draw_rect(Rect2(168, 214, 2, 26), edge)
	draw_rect(Rect2(138, 188, 4, 18), P.NIGHT_950)                                    # 돔이 열린 틈
	draw_rect(Rect2(138, 188, 4, 6 + (4 if int(t * 1.5) % 2 == 0 else 0)), P.UI_ACCENT_2)
	draw_rect(Rect2(60, 240, 230, 170), base)
	draw_rect(Rect2(60, 240, 230, 4), edge)
	draw_rect(Rect2(60, 244, 230, 2), P.UI_LINE_SOFT)
	# A동 (오른쪽) + 연결 다리
	draw_rect(Rect2(330, 250, 170, 160), base)
	draw_rect(Rect2(330, 250, 170, 4), edge)
	draw_rect(Rect2(330, 254, 170, 2), P.UI_LINE_SOFT)
	draw_rect(Rect2(290, 330, 40, 22), P.NIGHT_900)
	draw_rect(Rect2(290, 330, 40, 2), edge)
	draw_rect(Rect2(290, 334, 40, 6), P.NIGHT_900.lerp(P.BLUE_500, 0.4))
	for fl in 5:
		for i in 9:
			var lit2 := (i * 7 + fl * 13) % 3 != 0 or (fl == 0 and i == 1)
			var flick := lit2 and sin(t * 3.0 + i) > -0.6
			_window(Rect2(72 + i * 24, 256 + fl * 30, 14, 16), flick, P.PILLAR_300)
		for i in 6:
			_window(Rect2(342 + i * 26, 264 + fl * 28, 14, 14), (i * 3 + fl * 5) % 3 != 1, P.SKY_100)
	# 연못과 분수 (가로 줄을 쌓아 만든 타원)
	var pond := [[226, 426, 80], [206, 430, 116], [196, 434, 134], [192, 438, 140], [196, 442, 132], [208, 446, 108], [230, 450, 64]]
	for pr in pond:
		draw_rect(Rect2(pr[0], pr[1], pr[2], 4), P.NIGHT_900)
	draw_rect(Rect2(214, 432, 40, 2), P.NIGHT_900.lerp(P.SKY_100, 0.25))
	draw_rect(Rect2(254, 426, 2, 12), P.SKY_300)
	draw_rect(Rect2(250, 424 + (2 if int(t * 4.0) % 2 == 0 else 0), 2, 2), P.SKY_100)
	draw_rect(Rect2(258, 426 - (2 if int(t * 4.0) % 2 == 0 else 0), 2, 2), P.SKY_100)

	# 제목 (글자 앞면은 _logo_top / _logo_low 가 그린다) + 부제 딱지
	if _logo_tex != null:
		var ls := _logo_tex.get_size() * 2.0
		draw_texture_rect(_logo_tex, Rect2(roundf((640.0 - ls.x) / 4.0) * 2.0, 146.0 - ls.y, ls.x, ls.y), false)
	else:
		_draw_logo_back()
	var sub := "융합 프로토콜"
	var sw := f.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FL).x
	UI.tab(self, Vector2(roundf((640 - sw - 20) / 4.0) * 2.0, 156), sub, P.VIOLET_500, P.PAPER, UI.BOX, Game.FL)
	var cl: Dictionary = Game.clears()
	if cl.has("true") or cl.has("normal") or cl.has("bad"):
		var marks := ""
		for pair in [["true", "TRUE"], ["normal", "NORMAL"], ["bad", "BAD"]]:
			marks += ("★ " if cl.has(pair[0]) else "☆ ") + pair[1] + "   "
		draw_string(f, Vector2(0, 212), "본 결말:  " + marks.strip_edges(), HORIZONTAL_ALIGNMENT_CENTER, 640, Game.FS, P.UI_ACCENT)

	# 메뉴: 검은 창. 고른 줄은 노란 글자 + 하트. '새 게임'을 고르면 같은 창에 난이도가 뜬다.
	var th: Dictionary = UI.BOX
	var labels: Array = []
	var cur := sel
	if picking:
		labels = Game.DIFF_NAMES.duplicate()
		cur = diff_sel
	else:
		for o in options:
			labels.append(("개발자 모드: 켜짐 (F1)" if Game.dev else "개발자 모드: 꺼짐") if o == "개발자 모드" else o)
	var n := labels.size()
	var foot := 40.0 if picking else 0.0          # 난이도 설명 칸
	var box := Rect2(174, 436 - n * 32 - 22 - foot, 292, n * 32 + 18 + foot)
	UI.panel(self, box, th)
	if picking:
		UI.tab(self, box.position + Vector2(14, -14), "난이도", P.PILLAR_300, P.DAY_INK, th)
	for i in n:
		var y := box.position.y + 38 + i * 32
		var tw := f.get_string_size(labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FL).x
		if i == cur:
			UI.heart(self, Vector2(roundf((box.position.x + (box.size.x - tw) / 2.0 - 26.0) / 2.0) * 2.0, y - 16), th["signal"])
		draw_string(f, Vector2(box.position.x, y), labels[i], HORIZONTAL_ALIGNMENT_CENTER, box.size.x, Game.FL, UI.pick(th, i == cur))
	if picking:
		draw_rect(Rect2(box.position.x + 12, box.end.y - 46, box.size.x - 24, 2), th["line"])
		var note: String = Game.wrap(Game.DIFF_NOTES[diff_sel], box.size.x - 28, Game.FS)
		UI.text(self, Vector2(box.position.x + 14, box.end.y - 28), note, th["muted"], Game.FS, UI.LH_S)

	var hints: Array = [["패드", "이동"], ["Z", "확인"], ["X", "취소·폭탄"], ["C", "메뉴"], ["S", "달리기·정밀 이동"]] if Touch.enabled else [["방향키·WASD", "이동"], ["Z", "확인"], ["X", "취소"], ["C", "메뉴"], ["Shift", "달리기"]]
	if picking:
		hints = [["Z", "시작"], ["X", "뒤로"]]
	draw_rect(Rect2(0, 452, 640, 28), P.NIGHT_950)
	UI.keys(self, Vector2(250 if picking else 110, 471), hints, UI.NIGHT)
