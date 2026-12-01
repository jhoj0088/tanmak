extends Node2D
## 전투 화면의 양옆 칸과 글자 (HUD). 전장(battle.gd) 위에 1배로 그린다.
##   왼쪽 칸  = 적 초상화 · 이름 · HP · 챕터와 장소
##   오른쪽 칸 = 내 초상화 · 스탯 · 대사 칸 · 행동 단추 2×2
##   전장 위   = 적 말풍선, 피해 숫자, 안내 글, 적 위치 표시, 게임 오버
## 전투 상태는 전부 b (battle.gd) 에서 읽는다. 여기에는 그리는 코드만 있다.
## 틀과 색은 필드 UI 와 같은 부품(scripts/ui/ui_kit.gd)의 밤 테마를 쓴다.
const P = preload("res://scripts/art/palette.gd")
const Kit = preload("res://scripts/ui/ui_kit.gd")

const SCREEN_W := 640.0
const SCREEN_H := 480.0
const SIDE_W := 170.0
const RIGHT_X := SCREEN_W - SIDE_W
const FIELD := Rect2(SIDE_W, 0.0, SCREEN_W - SIDE_W * 2.0, SCREEN_H)
const PORTRAIT := 128.0               # 초상화 한 변 (2배 픽셀 원본 64×64)
const DIALOG := Rect2(RIGHT_X + 6.0, 236.0, SIDE_W - 12.0, 172.0)
const DIALOG_LINES := 10

var b                                  # battle.gd 노드
var th: Dictionary = Kit.NIGHT
var portrait_box: SubViewportContainer # 초상화 그림이 없는 적: 코드 그림을 절반 해상도로 그려 칸에 넣는다
var portrait_inner: Node2D


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait_box = SubViewportContainer.new()
	portrait_box.size = Vector2(PORTRAIT, PORTRAIT)
	portrait_box.stretch = true
	portrait_box.stretch_shrink = 2
	portrait_box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := SubViewport.new()
	vp.transparent_bg = true
	portrait_box.add_child(vp)
	portrait_inner = Node2D.new()
	portrait_inner.position = Vector2(PORTRAIT / 4.0, PORTRAIT / 4.0 + 4.0)
	portrait_inner.scale = Vector2(0.4, 0.4)
	portrait_inner.draw.connect(_draw_enemy_portrait)
	vp.add_child(portrait_inner)
	add_child(portrait_box)


func _process(_delta: float) -> void:
	if b == null or b.enemy == null:
		return
	position = b.position            # 맞았을 때 화면 흔들림을 같이 따라간다
	portrait_box.visible = b.enemy.portrait == "" and b.mode != "gameover" and b.mode != "done"
	portrait_box.position = _slot(0.0).position + Vector2(_slide(-1.0), 0)
	portrait_inner.queue_redraw()
	queue_redraw()


## 시작 연출: 칸이 화면 밖에서 밀려 들어온다. side = -1 왼쪽 칸, +1 오른쪽 칸.
func _slide(side: float) -> float:
	return roundf(side * SIDE_W * (1.0 - b.intro_k) / 2.0) * 2.0


func _draw() -> void:
	if b == null or b.enemy == null or b.mode == "done" or b.mode == "":
		return
	var f: Font = Game.font
	if b.mode == "gameover":
		_draw_gameover(f)
		return

	# 전장 위에 얹는 글자 (전장은 절반 해상도라 작은 글자는 여기서 그린다)
	if b.dmg_timer > 0.0:
		var col: Color = th["muted"] if b.dmg_label == "MISS" else th["signal"]
		var dp := Vector2(b.enemy_pos.x - 80, b.enemy_pos.y + 70 - (1.2 - b.dmg_timer) * 12.0).round()
		draw_string(f, dp + Vector2(2, 2), b.dmg_label, HORIZONTAL_ALIGNMENT_CENTER, 160, Game.FL, P.NIGHT_950)
		draw_string(f, dp, b.dmg_label, HORIZONTAL_ALIGNMENT_CENTER, 160, Game.FL, col)
	if b.mode == "attack" and b.note != "":
		var ny := maxf(b.box.position.y + 24.0, b.enemy_pos.y + 62.0)
		draw_multiline_string(f, Vector2(b.box.position.x + 10, ny), Game.wrap(b.note, b.box.size.x - 20, Game.FS), HORIZONTAL_ALIGNMENT_CENTER, b.box.size.x - 20, Game.FS, -1, th["muted"])

	# 양옆 칸은 전장보다 나중에 그린다: 전장 밖에서 날아오는 탄을 가려 준다.
	draw_set_transform(Vector2(_slide(-1.0), 0))
	_draw_boss_panel(f)
	draw_set_transform(Vector2(_slide(1.0), 0))
	_draw_player_panel(f)
	draw_set_transform(Vector2.ZERO)

	if b.intro_k >= 1.0:
		# 전장 아래의 적 위치 표시
		var mx := roundf(b.enemy_pos.x / 2.0) * 2.0
		for i in 3:
			draw_rect(Rect2(mx - 2 - i * 2, FIELD.end.y - 6 + i * 2, 4 + i * 4, 2), th["signal"])
	if b.mode == "talk":
		_draw_bubble(f)


# ---------------------------------------------------------------- 공통 조각
## 초상화가 들어가는 자리 (x0 = 그 칸의 왼쪽 끝)
func _slot(x0: float) -> Rect2:
	return Rect2(x0 + roundf((SIDE_W - PORTRAIT) / 4.0) * 2.0, 22, PORTRAIT, PORTRAIT)


func _draw_side_bg(x0: float) -> void:
	draw_rect(Rect2(x0, 0, SIDE_W, SCREEN_H), th["panel"])
	# 초상화 뒤에 한 단계 밝은 띠, 그 아래 얇은 선
	draw_rect(Rect2(x0, 0, SIDE_W, 96), th["panel2"])
	draw_rect(Rect2(x0, 96, SIDE_W, 2), th["line"])
	# 전장 쪽 가장자리
	var edge := x0 + SIDE_W - 4.0 if x0 == 0.0 else x0
	draw_rect(Rect2(edge, 0, 4, SCREEN_H), th["bg"])
	draw_rect(Rect2(edge + (0.0 if x0 == 0.0 else 2.0), 0, 2, SCREEN_H), th["edge"])


## 초상화 칸: 틀 + 그림 + 위에 걸친 이름표
func _draw_portrait(f: Font, slot: Rect2, tex_name: String, label: String, tab_bg: Color, tab_ink: Color) -> void:
	Kit.panel(self, slot.grow(4), th, th["bg"])
	if tex_name != "":
		var tx: Texture2D = b.tex(tex_name)
		if b.tex_scale(tex_name) > 1.0:
			draw_texture_rect(tx, slot, false)        # 2배 픽셀 원본 64×64 → 128×128
		else:
			# 예전 1배 그림: 칸보다 크면 가운데만 잘라서, 늘리지 않고 그린다
			var s := tx.get_size()
			var w := minf(s.x, slot.size.x)
			var h := minf(s.y, slot.size.y)
			var src := Rect2(floorf((s.x - w) / 2.0), floorf((s.y - h) / 2.0), w, h)
			draw_texture_rect_region(tx, Rect2(slot.position + ((slot.size - Vector2(w, h)) / 2.0).floor(), Vector2(w, h)), src)
	var tw := ceilf(f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS).x / 2.0) * 2.0 + 20.0
	Kit.tab(self, Vector2(roundf((slot.get_center().x - tw / 2.0) / 2.0) * 2.0, slot.position.y - 16), label, tab_bg, tab_ink, th)


## 초상화 그림이 없는 적은 전장의 모습을 초상화 칸에 그대로 그린다.
func _draw_enemy_portrait() -> void:
	if b != null and b.enemy != null and b.enemy.portrait == "":
		b.enemy.draw(portrait_inner, Vector2.ZERO, b.t, 0.0, 1.0)


## 보스 표정: 맞은 직후 당황, 살려 줄 수 있으면 기쁨, 체력이 적으면 슬픔, 공격 중이면 결의(체력이 줄면 분노),
## 첫 차례는 차가운 얼굴. 표정 그림이 없으면 기본 초상화.
func _mood_portrait(e) -> String:
	if e.moods == "":
		return e.portrait
	var m := ""
	if b.mode == "gameover":
		m = "01-joy"
	elif b.dmg_timer > 0.5:
		m = "04-flustered" if e.hp > e.max_hp * 0.3 else "05-surprise"
	elif e.spareable:
		m = "01-joy"
	elif e.hp <= e.max_hp * 0.3:
		m = "03-sadness"
	elif b.mode == "attack":
		m = "07-determined" if e.hp > e.max_hp * 0.6 else "02-anger"
	elif b.turn <= 1:
		m = "06-cold"
	if m != "" and ResourceLoader.exists("res://art/battle_ui/%s/%s.png" % [e.moods, m]):
		return e.moods + "/" + m
	return e.portrait


# ---------------------------------------------------------------- 왼쪽 칸: 적
func _draw_boss_panel(f: Font) -> void:
	var e = b.enemy
	_draw_side_bg(0.0)
	var slot := _slot(0.0)
	_draw_portrait(f, slot, _mood_portrait(e), "BOSS" if e.boss else "ENEMY", P.SIGNAL if e.boss else P.VIOLET_500, P.PAPER)

	var x := 12.0
	var w := SIDE_W - 26.0
	var y := slot.end.y + 14.0
	var nm: String = e.panel_name if e.panel_name != "" else e.name
	var name_col: Color = th["accent"] if e.spareable else th["ink"]
	if f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FL).x <= w:
		draw_string(f, Vector2(x, y + 22), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FL, name_col)
		y += 30.0
	else:
		var wn: String = Game.wrap(nm, w, Game.FS)
		draw_multiline_string(f, Vector2(x, y + 11), wn, HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, 2, name_col)
		y += 16.0 * mini(2, wn.count("\n") + 1) + 2.0
	if e.title != "":
		var wt: String = Game.wrap(e.title, w, Game.FS)
		draw_multiline_string(f, Vector2(x, y + 11), wt, HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, 3, th["accent2"])
		y += 16.0 * mini(3, wt.count("\n") + 1)
	y = roundf((y + 8.0) / 2.0) * 2.0
	draw_string(f, Vector2(x, y + 11), "HP", HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, th["muted"])
	Kit.bar(self, Rect2(x + 24, y, w - 24, 14), float(e.hp) / maxf(1.0, e.max_hp), th["signal"], th, b._segs())
	if e.spareable:
		draw_string(f, Vector2(x, y + 34), "화해할 수 있다", HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, th["accent"])
	y += 14.0

	# 남은 자리 가운데: 챕터와 장소
	var cy := roundf((y + SCREEN_H) / 4.0) * 2.0
	draw_string(f, Vector2(0, cy - 12), "CHAPTER %d" % Game.chapter, HORIZONTAL_ALIGNMENT_CENTER, SIDE_W - 4, Game.FS, th["muted"])
	draw_rect(Rect2(x + 20, cy - 4, w - 40, 2), th["edge"])
	draw_rect(Rect2(roundf((SIDE_W - 4) / 4.0) * 2.0 - 3, cy - 6, 6, 6), th["accent"])
	if e.stage != "":
		var ws: String = Game.wrap(e.stage, w, Game.FS)
		draw_multiline_string(f, Vector2(x, cy + 22), ws, HORIZONTAL_ALIGNMENT_CENTER, w, Game.FS, 3, th["ink"])


# ---------------------------------------------------------------- 오른쪽 칸: 나
func _draw_player_panel(f: Font) -> void:
	var x0 := RIGHT_X
	_draw_side_bg(x0)
	var slot := _slot(x0)
	_draw_portrait(f, slot, "player_portrait", Game.DIFF_TAGS[Game.difficulty], th["accent"], th["on_accent"])

	var x := x0 + 14.0
	var vx := x + 44.0
	var right := x0 + SIDE_W - 10.0
	var y := slot.end.y + 12.0
	draw_string(f, Vector2(x, y + 11), "LV", HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, th["muted"])
	draw_string(f, Vector2(vx, y + 11), str(Game.lv), HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, th["ink"])
	draw_string(f, Vector2(x0 + 98, y + 11), "ATK", HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, th["muted"])
	draw_string(f, Vector2(right - 40, y + 11), str(Game.attack_power()), HORIZONTAL_ALIGNMENT_RIGHT, 40, Game.FS, th["ink"])
	y += 18.0
	if not b.ui_hide.has("hp"):
		var low: bool = Game.hp * 4 <= Game.max_hp
		draw_string(f, Vector2(x, y + 11), "HP", HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, th["signal"] if low else th["muted"])
		Kit.bar(self, Rect2(vx, y, 52, 14), float(Game.hp) / maxf(1.0, Game.max_hp), th["signal"] if low else th["accent"], th)
		draw_string(f, Vector2(right - 44, y + 11), "%d/%d" % [Game.hp, Game.max_hp], HORIZONTAL_ALIGNMENT_RIGHT, 44, Game.FS, th["ink"])
	y += 18.0
	if not b.ui_hide.has("gauge"):
		# 집중 게이지: 스칠 때마다 한 칸씩 차고, 다섯 칸이 차면 폭탄 하나가 된다 (폭탄은 둘까지)
		var bombs := int(b.gauge / b.BOMB_COST)
		var filled := 5 if b.gauge >= 100.0 else int((b.gauge - bombs * b.BOMB_COST) / (b.BOMB_COST / 5.0))
		draw_string(f, Vector2(x, y + 11), "GRAZE", HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, th["muted"])
		for i in 5:
			_pip(Vector2(vx + i * 12, y + 2), i < filled, P.SKY_100)
		y += 18.0
		var ready: bool = bombs > 0 and b.mode == "attack" and int(b.t * 4.0) % 2 == 0
		draw_string(f, Vector2(x, y + 11), "BOMB", HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, th["accent"] if ready else th["muted"])
		for i in int(100.0 / b.BOMB_COST):
			_pip(Vector2(vx + i * 12, y + 2), i < bombs, th["accent2"])
		if bombs > 0 and b.mode == "attack":
			draw_string(f, Vector2(right - 44, y + 11), "X 키", HORIZONTAL_ALIGNMENT_RIGHT, 44, Game.FS, th["accent"] if ready else th["muted"])

	# 대사 칸
	Kit.well(self, DIALOG, th)
	var tp := DIALOG.position + Vector2(8, 18)
	if b.mode == "text":
		draw_multiline_string(f, tp, b.text_cur.substr(0, int(b.text_shown)), HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, DIALOG_LINES, th["ink"])
		if b.text_shown >= b.text_cur.length():
			var bob := 2.0 if int(b.t * 3.0) % 2 == 0 else 0.0
			Kit.arrow_down(self, Vector2(DIALOG.end.x - 16, DIALOG.end.y - 14 + bob), th["accent"])
	elif b.mode == "list":
		_draw_list(f)
	else:
		var shown: String = b.flavor_wrapped.substr(0, int(b.flavor_shown)) if b.mode == "menu" else b.flavor_wrapped
		draw_multiline_string(f, tp, shown, HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, DIALOG_LINES - 2, th["ink"] if b.mode == "menu" else th["muted"])
		if b.mode == "attack":
			Kit.keys(self, Vector2(tp.x, DIALOG.end.y - 26.0), [["Z", "쏘기"], ["X", "폭탄"]], th)
			Kit.keys(self, Vector2(tp.x, DIALOG.end.y - 8.0), [["Shift", "천천히"]], th)

	# 행동 단추 2×2
	for i in 4:
		var r := Rect2(x0 + 6 + (i % 2) * 80, DIALOG.end.y + 6 + (i / 2) * 32, 76, 28)
		var selected: bool = i == b.btn and b.mode in ["menu", "list"]
		Kit.chip(self, r, th["accent"] if selected else th["edge"])
		Kit.chip(self, r.grow(-2), th["panel2"] if selected else th["panel"])
		var col: Color = th["accent"] if selected else th["muted"]
		if selected and b.mode == "menu":
			Kit.heart(self, r.position + Vector2(5, 9), th["signal"], 1.0)
			draw_rect(Rect2(r.position.x + 4, r.end.y - 4, r.size.x - 8, 2), th["accent"])
		else:
			draw_texture(b.tex(b.ICONS[i] + ("_on" if selected else "")), r.position + Vector2(4, 8))
		draw_string(f, r.position + Vector2(19, 19), b.BUTTONS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, col)


## 게이지 한 칸 (마름모). on 이면 채워진다.
func _pip(pos: Vector2, on: bool, col: Color) -> void:
	for i in 4:
		var w: float = [2.0, 6.0, 6.0, 2.0][i]
		draw_rect(Rect2(pos.x + (8.0 - w) / 2.0, pos.y + i * 2.0 + 1.0, w, 2), col if on else th["line"])
	if on:
		draw_rect(Rect2(pos.x + 2, pos.y + 3, 2, 2), Color(P.PAPER, 0.8))


## 선택지는 오른쪽 대사 칸에 뜬다. 고른 항목만 전부 펼치고, 나머지 긴 항목은 첫 줄만 보여 준다.
func _draw_list(f: Font) -> void:
	var x := DIALOG.position.x + 8.0
	var y := DIALOG.position.y + 8.0
	var width: float = b.DIALOG_W - 14.0
	for i in b.list_opts.size():
		var txt: String = Game.wrap(str(b.list_opts[i]), width, Game.FS)
		if i != b.list_sel and txt.contains("\n"):
			var first := txt.get_slice("\n", 0)
			txt = first.substr(0, first.length() - 1) + ".."
		var rows := txt.count("\n") + 1
		var c: Color = th["accent"] if (i == b.list_sel or i in b.list_yellow) else th["ink"]
		if i == b.list_sel:
			draw_rect(Rect2(DIALOG.position.x + 4, y - 1, DIALOG.size.x - 8, 16.0 * rows + 2), th["panel"])
			Kit.heart(self, Vector2(x, y + 4.0), th["signal"], 1.0)
		draw_multiline_string(f, Vector2(x + 14.0, y + 11.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, -1, c)
		y += 16.0 * rows + 3.0
	if b.list_cancel:
		Kit.keys(self, Vector2(x, DIALOG.end.y - 8.0), [["X", "뒤로"]], th)


# ---------------------------------------------------------------- 전장 위
## 적의 말풍선: 어두운 전장 위에서 잘 보이게 종이색으로.
func _draw_bubble(f: Font) -> void:
	var day: Dictionary = Kit.DAY
	var lines: int = b.bubble.count("\n") + 1
	var r := Rect2(FIELD.position.x + 12, roundf((b.enemy_pos.y + 50) / 2.0) * 2.0, 206, 14 + lines * 16)
	# 꼬리: 적 쪽을 가리키는 계단 모양 세모
	var tx := clampf(roundf(b.enemy_pos.x / 2.0) * 2.0, r.position.x + 14, r.end.x - 14)
	for i in 4:
		draw_rect(Rect2(tx - 2 - i * 2, r.position.y - 8 + i * 2, 4 + i * 4, 2), day["ink"])
	Kit.panel(self, r, day)
	for i in 3:
		draw_rect(Rect2(tx - i * 2, r.position.y - 4 + i * 2, i * 4, 2), day["panel"])
	Kit.text(self, r.position + Vector2(10, 19), b.bubble, day["ink"], Game.FS, Kit.LH_S)


func _draw_gameover(f: Font) -> void:
	draw_rect(Rect2(-20, -20, SCREEN_W + 40, SCREEN_H + 40), th["panel"])
	var c := Vector2(320, 110)
	var px := 6.0
	var o := c - Vector2(7, 6) * px / 2.0
	if b.mode_t < 0.7:
		Kit.heart(self, o, th["signal"], px)
	elif b.mode_t < 1.6:
		# 하트가 둘로 갈라져 벌어진다
		var spread := roundf((b.mode_t - 0.7) * 30.0 / 2.0) * 2.0
		for y in Kit.HEART_ROWS.size():
			var row: String = Kit.HEART_ROWS[y]
			for x in row.length():
				if row[x] != "1":
					continue
				var dx := -spread if x < 3 else spread
				if x == 3:
					dx = -spread if y % 2 == 0 else spread      # 가운데 줄은 톱니처럼 갈라진다
				draw_rect(Rect2(o.x + x * px + dx, o.y + y * px + (y * 2.0 if x >= 3 else 0.0) * (b.mode_t - 0.7), px, px), th["signal"])
	var a := clampf((b.mode_t - 1.2) / 0.8, 0.0, 1.0)
	draw_string(f, Vector2(4, 204), "GAME OVER", HORIZONTAL_ALIGNMENT_CENTER, SCREEN_W, 60, Color(P.NIGHT_950, a))
	draw_string(f, Vector2(0, 200), "GAME OVER", HORIZONTAL_ALIGNMENT_CENTER, SCREEN_W, 60, Color(th["ink"], a))
	if b.mode_t > 1.8:
		var r := Rect2(110, 252, 420, 96)
		Kit.panel(self, r, Kit.BOX)
		Kit.tab(self, r.position + Vector2(14, -14), "나머지", P.LIME_500, P.DAY_INK, Kit.BOX)
		Kit.text(self, r.position + Vector2(22, 44), "포기하지 마...\n아직 증명은 끝나지 않았어!", Kit.BOX["ink"], Game.FL, Kit.LH)
		Kit.keys(self, Vector2(282, 400), [["Z", "다시 도전"]], th)
