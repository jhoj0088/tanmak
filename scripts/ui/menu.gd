extends Node2D
## C 키 메뉴: 스탯 / 지금 할 일 / 가방·소지품·휴대폰 (←→ 로 탭 전환)
const P = preload("res://scripts/art/palette.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")
const Chars = preload("res://data/characters.gd")

const Items = preload("res://data/items.gd")
const JK = preload("res://data/junkyu.gd")
const Phone = preload("res://data/phone.gd")
const TABS := ["가방", "소지품", "휴대폰"]

var main: Node
var open := false
var tab := 0
var sel := 0
var note := ""
var open_frame := 0


func _list() -> Array:
	match tab:
		0:
			return Game.items
		1:
			return JK.carried()
		_:
			var r: Array = Phone.received()
			r.reverse()
			return r


func _process(_delta: float) -> void:
	if not open:
		if Input.is_action_just_pressed("menu") and not main.is_busy() and not main.dialogue.active and main.world \
				and not main.minimap.blocking():
			open = true
			sel = 0
			note = ""
			open_frame = Engine.get_process_frames()
			Snd.play("select")
			queue_redraw()
		return
	queue_redraw()
	if Engine.get_process_frames() == open_frame:
		return
	if Input.is_action_just_pressed("menu") or Input.is_action_just_pressed("cancel"):
		open = false
		if main.world:
			main.world.cooldown = 0.2
		return
	if Input.is_action_just_pressed("move_left") or Input.is_action_just_pressed("move_right"):
		tab = (tab + (1 if Input.is_action_just_pressed("move_right") else 2)) % 3
		sel = 0
		note = ""
		Snd.play("move")
		return
	var list := _list()
	var n := list.size()
	if n == 0:
		return
	if Input.is_action_just_pressed("move_up"):
		sel = (sel - 1 + n) % n
		note = ""
		Snd.play("move")
	elif Input.is_action_just_pressed("move_down"):
		sel = (sel + 1) % n
		note = ""
		Snd.play("move")
	elif Input.is_action_just_pressed("confirm") and tab == 0:
		var item: String = Game.items[sel]
		var d: Dictionary = Items.get_item(item)
		if Game.hp >= Game.max_hp:
			note = "HP가 이미 가득 차 있다."
			Snd.play("wrong")
		else:
			Game.items.remove_at(sel)
			Game.heal(d["heal"])
			Snd.play("heal")
			note = "%s 사용! HP %d / %d" % [item, Game.hp, Game.max_hp]
			sel = clampi(sel, 0, maxi(0, Game.items.size() - 1))


func _draw() -> void:
	if not open:
		return
	var f: Font = Game.font
	var th: Dictionary = UI.BOX
	draw_rect(Rect2(0, 0, 640, 480), Color(P.NIGHT_950, 0.6))
	var a := Rect2(32, 36, 230, 258)      # 학생증
	var b := Rect2(276, 58, 332, 236)     # 가방·소지품·휴대폰 (위에 색인 탭)
	var c := Rect2(32, 318, 576, 128)     # 메모: 지금 할 일 / 설명 / 메시지

	# ---- 학생증
	UI.panel(self, a, th)
	draw_rect(Rect2(a.position.x + 4, a.position.y + 4, a.size.x - 8, 24), P.VIOLET_500)
	draw_rect(Rect2(a.position.x + 4, a.position.y + 28, a.size.x - 8, 2), P.PILLAR_300)
	draw_string(f, a.position + Vector2(12, 20), "SASA 학생증", HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, P.PAPER)
	draw_string(f, a.position + Vector2(0, 20), "%d학년" % 2, HORIZONTAL_ALIGNMENT_RIGHT, a.size.x - 12, Game.FS, Color(P.PAPER, 0.7))
	draw_string(f, a.position + Vector2(16, 64), Game.player_name, HORIZONTAL_ALIGNMENT_LEFT, 130, Game.FL, th["ink"])
	UI.tab(self, Vector2(a.end.x - 66, a.position.y + 42), "LV %d" % Game.lv, th["accent"], th["on_accent"], th)
	_stat_bar(a.position + Vector2(16, 90), "HP", float(Game.hp) / maxf(1.0, Game.max_hp), th["signal"], "%d/%d" % [Game.hp, Game.max_hp], 10)
	_stat_bar(a.position + Vector2(16, 110), "EXP", float(Game.exp_points) / maxf(1.0, Game.exp_needed(Game.lv)), P.PILLAR_500, "%d/%d" % [Game.exp_points, Game.exp_needed(Game.lv)], 0)
	draw_rect(Rect2(a.position.x + 12, a.position.y + 124, a.size.x - 24, 2), th["line"])
	_stat_row(a, 154, "논리", Game.logic, P.BLUE_500)
	_stat_row(a, 184, "감성", Game.emotion, P.PEACH_500)
	draw_rect(Rect2(a.position.x + 12, a.position.y + 196, a.size.x - 24, 2), th["line"])
	draw_string(f, a.position + Vector2(16, 222), "인증", HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, th["muted"])
	var certs := [["cert_math", "수"], ["cert_bio", "생"], ["cert_phys", "물"], ["cert_dorm", "점"], ["cert_astro", "천"]]
	for i in certs.size():
		UI.stamp(self, a.position + Vector2(66 + i * 32, 218), certs[i][1], Game.flag(certs[i][0]), th)
	if Game.flag("met_junkyu"):
		draw_string(f, a.position + Vector2(16, 248), "절규에게 돌려준 물건  %d / 11" % JK.returned_count(), HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, th["accent_text"])

	# ---- 색인 탭 + 목록
	for i in 3:
		if i == tab:
			continue
		var tr := Rect2(b.position.x + 10 + i * 86, b.position.y - 18, 82, 22)
		UI.chip(self, tr, th["edge"])
		UI.chip(self, tr.grow(-2), th["panel2"])
		draw_string(f, tr.position + Vector2(0, 15), TABS[i], HORIZONTAL_ALIGNMENT_CENTER, tr.size.x, Game.FS, th["muted"])
	UI.panel(self, b, th)
	var on := Rect2(b.position.x + 10 + tab * 86, b.position.y - 22, 82, 26)
	UI.chip(self, on, th["ink"])
	draw_rect(Rect2(on.position + Vector2(2, 2), on.size - Vector2(4, -2)), th["panel"])     # 아래쪽은 창과 이어진다
	draw_rect(Rect2(on.position.x + 2, on.position.y + 2, on.size.x - 4, 4), [P.PILLAR_300, P.LIME_500, P.BLUE_500][tab])
	draw_string(f, on.position + Vector2(0, 19), TABS[tab], HORIZONTAL_ALIGNMENT_CENTER, on.size.x, Game.FS, th["accent"])
	var list := _list()
	if list.is_empty():
		draw_string(f, b.position + Vector2(0, 120), ["(비어 있음)", "(찾은 물건 없음)", "(메시지 없음)"][tab], HORIZONTAL_ALIGNMENT_CENTER, b.size.x, Game.FL, th["edge"])
	var rows := 7
	var row_h := 30.0 if tab == 0 else 28.0
	var start := clampi(sel - 5, 0, maxi(0, list.size() - rows))
	for k in mini(list.size() - start, rows):
		var i := start + k
		var label := ""
		var side := ""
		match tab:
			0:
				label = str(list[i])
			1:
				label = JK.item(list[i])["name"]
			_:
				var m: Dictionary = Phone.get_msg(list[i])
				label = m["from"]
				side = m["time"]
		var size := Game.FL if tab == 0 else Game.FS
		var y := b.position.y + 40 + k * row_h
		if i == sel:
			UI.highlight(self, Rect2(b.position.x + 10, y - 24, b.size.x - 20, row_h - 2), th)
			if tab == 0:
				UI.heart(self, Vector2(b.position.x + 18, y - 16), th["signal"])
			else:
				UI.heart(self, Vector2(b.position.x + 18, y - 15), th["signal"])
		var ty := y if tab == 0 else y - 5
		draw_string(f, Vector2(b.position.x + 40, ty), label, HORIZONTAL_ALIGNMENT_LEFT, b.size.x - 110, size, UI.pick(th, i == sel))
		if side != "":
			draw_string(f, Vector2(b.position.x, ty), side, HORIZONTAL_ALIGNMENT_RIGHT, b.size.x - 22, Game.FS, UI.pick(th, i == sel, true))
	if list.size() > rows:      # 더 있음 표시
		if start > 0:
			draw_string(f, Vector2(b.end.x - 22, b.position.y + 16), "▲", HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, th["edge"])
		if start + rows < list.size():
			draw_string(f, Vector2(b.end.x - 22, b.end.y - 8), "▼", HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, th["edge"])

	# ---- 메모: 지금 할 일 / 설명 / 메시지 내용
	UI.panel(self, c, th)
	if tab == 2 and not list.is_empty():
		var m2: Dictionary = Phone.get_msg(list[sel])
		var who: String = m2["from"]
		UI.tab(self, c.position + Vector2(14, -14), who, Chars.tab_color(who), Chars.tab_ink(who), th)
		draw_string(f, c.position + Vector2(0, 20), m2["time"], HORIZONTAL_ALIGNMENT_RIGHT, c.size.x - 16, Game.FS, th["muted"])
		var mt: Array = Game.fit(m2["text"], 536, 3)
		if mt[1] == Game.FL:
			UI.text(self, c.position + Vector2(20, 44), mt[0], th["ink"], Game.FL, UI.LH)
		else:
			UI.text(self, c.position + Vector2(20, 40), mt[0], th["ink"], Game.FS, UI.LH_S)
	else:
		UI.tab(self, c.position + Vector2(14, -14), "지금 할 일", P.PILLAR_300, P.DAY_INK, th)
		var obj := Game.objective if Game.objective != "" else "..."
		var ot: Array = Game.fit(obj, 536, 2)
		if ot[1] == Game.FL:
			UI.text(self, c.position + Vector2(20, 44), ot[0], th["ink"], Game.FL, UI.LH)
		else:
			UI.text(self, c.position + Vector2(20, 40), ot[0], th["ink"], Game.FS, UI.LH_S)
		var foot := note
		if foot == "" and not list.is_empty():
			if tab == 0:
				foot = Items.get_item(list[sel])["desc"]
			elif tab == 1:
				foot = JK.item(list[sel])["desc"]
		if foot != "":
			var fw := Game.wrap(foot, 540, Game.FS)
			var two := fw.count("
") >= 1
			UI.text(self, c.position + Vector2(20, 88 if two else 104), fw, th["accent2"] if note == "" else th["signal"], Game.FS, UI.LH_S)
	UI.keys(self, Vector2(34, 470), [["Z", "사용"], ["← →", "탭"], ["X", "닫기"], ["C", "닫기"]], UI.NIGHT)


## 학생증의 막대 한 줄: 이름표 + 막대 + 숫자
func _stat_bar(pos: Vector2, label: String, frac: float, col: Color, num: String, cells: int) -> void:
	var f: Font = Game.font
	draw_string(f, pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, UI.BOX["muted"])
	UI.bar(self, Rect2(pos.x + 34, pos.y - 11, 104, 12), frac, col, UI.BOX, cells)
	draw_string(f, Vector2(pos.x + 144, pos.y), num, HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, UI.BOX["ink"])


## 학생증의 숫자 한 줄: 색 네모 + 이름 + 오른쪽 정렬 숫자
func _stat_row(a: Rect2, y: float, label: String, value: int, col: Color) -> void:
	var f: Font = Game.font
	draw_rect(Rect2(a.position.x + 16, a.position.y + y - 16, 12, 12), UI.BOX["ink"])
	draw_rect(Rect2(a.position.x + 18, a.position.y + y - 14, 8, 8), col)
	draw_string(f, a.position + Vector2(38, y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FL, UI.BOX["ink"])
	draw_string(f, a.position + Vector2(0, y), str(value), HORIZONTAL_ALIGNMENT_RIGHT, a.size.x - 18, Game.FL, col.lightened(0.25))
