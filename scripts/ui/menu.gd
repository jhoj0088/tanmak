extends Node2D
## C / ESC 메뉴 (델타룬식).
##   위 띠  : 아이콘 여섯 개 (가방 / 소지품 / 휴대폰 / 학생증 / 설정 / 게임). ←→ 로 고르고 Z 로 연다.
##            게임: 저장하기 / 타이틀로 돌아가기 / 게임 종료 (뒤의 둘은 한 번 더 묻는다)
##   가운데 : 고른 칸의 창. 가방은 Z 로 한 번 더 들어가 "사용 / 버리기".
##   아래 띠: 얼굴, 이름, LV, HP, 지금 할 일. 메뉴가 열려 있는 동안 늘 보인다.
##   X 는 한 단계씩 뒤로, C / ESC 는 어디서든 닫기. 맵은 가리지 않는다.
const P = preload("res://scripts/art/palette.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")
const Chars = preload("res://data/characters.gd")
const Items = preload("res://data/items.gd")
const JK = preload("res://data/junkyu.gd")
const Phone = preload("res://data/phone.gd")

const NAMES := ["가방", "소지품", "휴대폰", "학생증", "설정", "게임"]
enum { BAG, JUNK, PHONE, CARD, SETTINGS, SYSTEM }
const SYSTEM_ROWS := ["저장하기", "타이틀로 돌아가기", "게임 종료"]
const YES_NO := ["예", "아니요"]
const SUB := ["사용", "버리기"]
const SETTING_ROWS := ["전체 음량", "음악", "효과음", "조작법 보기"]

## 12×12 도트 아이콘 (1 칸 = 화면 3px)
const ICONS := [
	["....####....", "...#....#...", ".##########.", "#..........#", "#..######..#", "#..#....#..#",
	 "#..######..#", "#..........#", "#..........#", "#..........#", "############", "............"],
	["............", "..########..", ".#........#.", "############", "#....##....#", "#....##....#",
	 "#..........#", "#..........#", "#..........#", "#..........#", "############", "............"],
	["...######...", "..#......#..", "..#.####.#..", "..#.#..#.#..", "..#.#..#.#..", "..#.#..#.#..",
	 "..#.####.#..", "..#......#..", "..#..##..#..", "..#......#..", "...######...", "............"],
	["............", "############", "#..........#", "#.###......#", "#.#.#.####.#", "#.###......#",
	 "#.###.###..#", "#..........#", "#.########.#", "#..........#", "############", "............"],
	[".....##.....", "..#..##..#..", ".##########.", "..##....##..", "..#......#..", "###..##..###",
	 "###..##..###", "..#......#..", "..##....##..", ".##########.", "..#..##..#..", ".....##....."],
	[".....##.....", "..#..##..#..", ".##..##..##.", "##...##...##", "#....##....#", "#..........#",
	 "#..........#", "#..........#", "##........##", ".##......##.", "..########..", "............"],
]

const TOP_H := 70.0
const BOT_H := 76.0
const MID := Rect2(100, 94, 440, 286)
const SUB_BOX := Rect2(0, 0, 150, 82)      # 크기만 쓴다. 자리는 고른 물건 옆
const BAG_ROWS := 5          # 가방은 두 줄 × 5칸이 한 화면
const LIST_ROWS := 6

var main: Node
var open := false            # 메뉴가 떠 있는 동안 true (닫히는 중에도)
var closing := false
var slide := 0.0             # 0 = 띠가 화면 밖, 1 = 다 들어옴
var layer := 0               # 0 아이콘 줄, 1 가운데 창, 2 사용/버리기
var icon := 0
var sel := 0
var sub := 0
var note := ""
var open_frame := 0
var showing_controls := false   # 설정 > 조작법 보기 가 떠 있는 동안


func _list() -> Array:
	match icon:
		BAG:
			return Game.items
		JUNK:
			return JK.carried()
		PHONE:
			var r: Array = Phone.received()
			r.reverse()
			return r
		SETTINGS:
			return SETTING_ROWS
		SYSTEM:
			return SYSTEM_ROWS
	return []


func _process(delta: float) -> void:
	if not open:
		if Input.is_action_just_pressed("menu") and not main.is_busy() and not main.dialogue.active and main.world \
				and not main.minimap.blocking():
			open = true
			closing = false
			layer = 0
			sel = 0
			note = ""
			open_frame = Engine.get_process_frames()
			Snd.play("select")
		return
	slide = move_toward(slide, 0.0 if closing else 1.0, delta / 0.12)
	queue_redraw()
	if closing:
		if slide <= 0.0:
			open = false
			closing = false
		return
	if Engine.get_process_frames() == open_frame or showing_controls:
		return
	if Input.is_action_just_pressed("menu"):
		_close()
		return
	match layer:
		0:
			_input_icons()
		1:
			_input_window()
		2:
			_input_sub()


## 타이틀로 돌아갈 때: 띠가 빠지는 연출 없이 바로 닫는다
func force_close() -> void:
	open = false
	closing = false
	slide = 0.0
	layer = 0
	note = ""
	queue_redraw()


func _close() -> void:
	closing = true
	layer = 0
	note = ""
	if main.world:
		main.world.cooldown = 0.2


func _input_icons() -> void:
	if Input.is_action_just_pressed("cancel"):
		_close()
	elif Input.is_action_just_pressed("move_left") or Input.is_action_just_pressed("move_right"):
		icon = (icon + (1 if Input.is_action_just_pressed("move_right") else NAMES.size() - 1)) % NAMES.size()
		Snd.play("move")
	elif Input.is_action_just_pressed("confirm"):
		layer = 1
		sel = 0
		note = ""
		Snd.play("select")


func _input_window() -> void:
	if Input.is_action_just_pressed("cancel"):
		layer = 0
		note = ""
		Snd.play("move")
		return
	var n := _list().size()
	if n == 0:
		return
	var up := Input.is_action_just_pressed("move_up")
	var down := Input.is_action_just_pressed("move_down")
	var left := Input.is_action_just_pressed("move_left")
	var right := Input.is_action_just_pressed("move_right")
	var old := sel
	if icon == BAG:          # 두 줄: 왼쪽 0,2,4… 오른쪽 1,3,5…
		if left or right:
			sel = sel ^ 1
		elif up:
			sel -= 2
		elif down:
			sel += 2
		if sel < 0 or sel >= n:
			sel = old
	elif icon == SETTINGS:
		if up or down:
			sel = (sel + (1 if down else n - 1)) % n
		elif (left or right) and sel < 3:
			var d := 1 if right else -1
			match sel:
				0:
					Snd.set_volume(Snd.music_vol, Snd.sfx_vol, Snd.master_vol + d)
				1:
					Snd.set_volume(Snd.music_vol + d, Snd.sfx_vol)
				2:
					Snd.set_volume(Snd.music_vol, Snd.sfx_vol + d)
			Snd.play("move")
			return
		elif sel == 3 and Input.is_action_just_pressed("confirm"):
			Snd.play("select")
			_open_controls()
			return
	elif icon == SYSTEM:
		if up or down:
			sel = (sel + (1 if down else n - 1)) % n
		elif Input.is_action_just_pressed("confirm"):
			if sel == 0:
				main.save_here()
				Snd.play("save")
				note = "저장했다. (별빛에서 저장하면 HP도 모두 회복된다.)"
			else:
				layer = 2
				sub = 1            # 실수로 누르지 않게 '아니요'에서 시작
				Snd.play("select")
			return
	elif up:
		sel = (sel - 1 + n) % n
	elif down:
		sel = (sel + 1) % n
	if sel != old:
		note = ""
		Snd.play("move")
	elif Input.is_action_just_pressed("confirm") and icon == BAG:
		layer = 2
		sub = 0
		Snd.play("select")


func _open_controls() -> void:
	showing_controls = true
	visible = false
	await main.show_controls(false)
	visible = true
	showing_controls = false
	open_frame = Engine.get_process_frames()   # 닫은 키가 메뉴까지 닫지 않게 한 프레임 쉰다


func _input_sub() -> void:
	if icon == SYSTEM:
		_input_confirm()
		return
	if Input.is_action_just_pressed("cancel"):
		layer = 1
		Snd.play("move")
	elif Input.is_action_just_pressed("move_up") or Input.is_action_just_pressed("move_down"):
		sub ^= 1
		Snd.play("move")
	elif Input.is_action_just_pressed("confirm"):
		layer = 1
		var item: String = Game.items[sel]
		if sub == 0:
			var d: Dictionary = Items.get_item(item)
			if Game.hp >= Game.max_hp:
				note = "HP가 이미 가득 차 있다."
				Snd.play("wrong")
				return
			Game.items.remove_at(sel)
			Game.heal(d["heal"])
			Snd.play("heal")
			note = "%s 사용! HP %d / %d" % [item, Game.hp, Game.max_hp]
		else:
			Game.items.remove_at(sel)
			Snd.play("door")
			note = "%s을(를) 버렸다." % item
		sel = clampi(sel, 0, maxi(0, Game.items.size() - 1))
		if Game.items.is_empty():
			layer = 1


## 게임 > 타이틀로 / 게임 종료 의 '정말?' 확인
func _input_confirm() -> void:
	if Input.is_action_just_pressed("cancel"):
		layer = 1
		Snd.play("move")
	elif Input.is_action_just_pressed("move_up") or Input.is_action_just_pressed("move_down") 			or Input.is_action_just_pressed("move_left") or Input.is_action_just_pressed("move_right"):
		sub ^= 1
		Snd.play("move")
	elif Input.is_action_just_pressed("confirm"):
		if sub == 1:
			layer = 1
			Snd.play("move")
			return
		Snd.play("select")
		if sel == 1:
			main.back_to_title()
		else:
			get_tree().quit()


# ---------------------------------------------------------------- 그리기
func _draw() -> void:
	if not open:
		return
	var e := 1.0 - pow(1.0 - slide, 3.0)
	_draw_top(-(1.0 - e) * (TOP_H + 8.0))
	_draw_bottom((1.0 - e) * (BOT_H + 8.0))
	if closing or slide < 1.0:
		return
	if layer >= 1:
		_draw_window()
	if layer == 2 and icon == SYSTEM:
		_draw_confirm()
	elif layer == 2:      # 고른 물건 바로 오른쪽 아래에 붙인다
		var row0 := clampi((sel >> 1) - BAG_ROWS + 1, 0, maxi(0, ((Game.items.size() + 1) >> 1) - BAG_ROWS))
		var ix := MID.position.x + 20 + (sel % 2) * 206
		var iy := MID.position.y + 62 + ((sel >> 1) - row0) * 32
		var sb := Rect2(ix + 110, minf(iy + 8, MID.end.y - SUB_BOX.size.y - 8), SUB_BOX.size.x, SUB_BOX.size.y)
		UI.panel(self, sb, UI.BOX, null, true, 2.0)
		for i in SUB.size():
			var y := sb.position.y + 32 + i * 30
			if i == sub:
				UI.heart(self, Vector2(sb.position.x + 16, y - 16), UI.BOX["signal"])
			draw_string(Game.font, Vector2(sb.position.x + 40, y), SUB[i], HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FL, UI.pick(UI.BOX, i == sub))


## 띠: 가장자리에 붙는 BOX 창. 옆과 바깥쪽 테두리는 화면 밖으로 밀어낸다.
func _band(r: Rect2) -> void:
	UI.panel(self, r, UI.BOX)


func _draw_top(dy: float) -> void:
	var th: Dictionary = UI.BOX
	var f: Font = Game.font
	_band(Rect2(-8, -8 + dy, 656, TOP_H + 8))
	var step := 82.0
	var x0 := 320.0 - step * (NAMES.size() - 1) / 2.0
	for i in NAMES.size():
		var on := i == icon
		var col: Color = th["accent"] if on else (th["edge"] if layer == 0 else Color(th["edge"], 0.6))
		var c := Vector2(x0 + i * step, 26 + dy)
		_icon(ICONS[i], c - Vector2(18, 18), col)
		if on:
			draw_string(f, Vector2(c.x - 40, 60 + dy), NAMES[i], HORIZONTAL_ALIGNMENT_CENTER, 80, Game.FS, th["accent"])
	# 키 안내 (왼쪽 구석)
	var hint := [["Z", "열기"], ["X", "닫기"]] if layer == 0 else [["Z", "확인"], ["X", "뒤로"]]
	UI.keys(self, Vector2(8, 24 + dy), [hint[0]], th)
	UI.keys(self, Vector2(8, 48 + dy), [hint[1]], th)


func _icon(rows: Array, pos: Vector2, col: Color) -> void:
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if row[x] == "#":
				draw_rect(Rect2(pos.x + x * 3, pos.y + y * 3, 3, 3), col)


func _draw_bottom(dy: float) -> void:
	var th: Dictionary = UI.BOX
	var f: Font = Game.font
	var top := 480.0 - BOT_H + dy
	_band(Rect2(-8, top, 656, BOT_H + 8))
	# 얼굴
	var face := Rect2(16, top + 14, 48, 48)
	var tex: Texture2D = Chars.portrait(Game.player_name)
	if tex:
		draw_rect(face.grow(2), th["edge"])
		draw_rect(face, P.VIOLET_500)
		draw_texture_rect(tex, face, false)
	else:
		UI.heart(self, face.position + Vector2(10, 12), th["signal"], 4.0)
	# 이름 · LV · HP
	draw_string(f, Vector2(78, top + 36), Game.player_name, HORIZONTAL_ALIGNMENT_LEFT, 110, Game.FL, th["ink"])
	var nw := minf(110.0, f.get_string_size(Game.player_name, HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FL).x)
	draw_string(f, Vector2(86 + nw, top + 34), "LV %d" % Game.lv, HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, th["accent"])
	draw_string(f, Vector2(78, top + 58), "HP", HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, th["muted"])
	UI.bar(self, Rect2(104, top + 47, 104, 12), float(Game.hp) / maxf(1.0, Game.max_hp), th["signal"], th, 10)
	draw_string(f, Vector2(216, top + 58), "%d/%d" % [Game.hp, Game.max_hp], HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, th["ink"])
	# 지금 할 일
	draw_rect(Rect2(290, top + 14, 2, 50), th["line"])
	draw_string(f, Vector2(306, top + 28), "지금 할 일", HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, th["accent"])
	var obj := Game.objective if Game.objective != "" else "..."
	UI.text(self, Vector2(306, top + 46), Game.wrap(obj, 318, Game.FS), th["ink"], Game.FS, UI.LH_S)


func _draw_window() -> void:
	var th: Dictionary = UI.BOX
	var f: Font = Game.font
	var r := MID
	UI.panel(self, r, th)
	draw_string(f, r.position + Vector2(20, 26), NAMES[icon], HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, th["muted"])
	var list := _list()
	var foot := note
	match icon:
		BAG:
			if list.is_empty():
				_empty("(비어 있음)")
			var row0 := clampi((sel >> 1) - BAG_ROWS + 1, 0, maxi(0, ((list.size() + 1) >> 1) - BAG_ROWS))
			for i in range(row0 * 2, mini(list.size(), (row0 + BAG_ROWS) * 2)):
				var x := r.position.x + 20 + (i % 2) * 206
				var y := r.position.y + 62 + ((i >> 1) - row0) * 32
				_row(Vector2(x, y), str(list[i]), i == sel, layer == 1, 170)
			_more(row0 > 0, (row0 + BAG_ROWS) * 2 < list.size())
			if foot == "" and not list.is_empty():
				foot = Items.get_item(list[sel])["desc"]
		JUNK:
			if list.is_empty():
				_empty("(찾은 물건 없음)")
			var s := _scroll(list.size())
			for k in mini(list.size() - s, LIST_ROWS):
				_row(Vector2(r.position.x + 20, r.position.y + 62 + k * 30), JK.item(list[s + k])["name"], s + k == sel, true, 380)
			_more(s > 0, s + LIST_ROWS < list.size())
			if foot == "" and not list.is_empty():
				foot = JK.item(list[sel])["desc"]
			if Game.flag("met_junkyu"):
				draw_string(f, r.position + Vector2(0, 26), "절규에게 돌려준 물건 %d / 11" % JK.returned_count(), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 20, Game.FS, th["accent2"])
		PHONE:
			if list.is_empty():
				_empty("(메시지 없음)")
			else:
				var s := _scroll(list.size(), 7)
				for k in mini(list.size() - s, 7):
					var m: Dictionary = Phone.get_msg(list[s + k])
					var y := r.position.y + 58 + k * 30
					_row(Vector2(r.position.x + 20, y), m["from"], s + k == sel, true, 120, Game.FS)
				_more(s > 0, s + 7 < list.size(), r.position.x + 150)
				draw_rect(Rect2(r.position.x + 166, r.position.y + 40, 2, r.size.y - 60), th["line"])
				var msg: Dictionary = Phone.get_msg(list[sel])
				var who: String = msg["from"]
				UI.tab(self, r.position + Vector2(182, 38), who, Chars.tab_color(who), Chars.tab_ink(who), th)
				draw_string(f, r.position + Vector2(0, 54), msg["time"], HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 20, Game.FS, th["muted"])
				UI.text(self, r.position + Vector2(184, 90), Game.wrap(msg["text"], 236, Game.FS), th["ink"], Game.FS, UI.LH_S)
		CARD:
			_draw_card(r)
		SETTINGS:
			for i in list.size():
				var y := r.position.y + 66 + i * 38
				if i == 3:
					y += 8.0
					draw_rect(Rect2(r.position.x + 16, y - 34, r.size.x - 32, 2), th["line"])
				_row(Vector2(r.position.x + 20, y), list[i], i == sel, true, 140)
				if i < 3:
					var v: int = [Snd.master_vol, Snd.music_vol, Snd.sfx_vol][i]
					UI.bar(self, Rect2(r.position.x + 180, y - 16, 190, 14), v / 10.0, th["accent"] if i == sel else th["edge"], th, 10)
					draw_string(f, Vector2(r.position.x + 384, y), str(v), HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, UI.pick(th, i == sel))
			if foot == "":
				foot = "Z 로 조작키 설명을 다시 본다." if sel == 3 else "← → 로 크기를 바꾼다. 바꾼 값은 저장된다."
		SYSTEM:
			for i in list.size():
				_row(Vector2(r.position.x + 20, r.position.y + 70 + i * 40), list[i], i == sel, true, 300)
			if foot == "":
				var unsaved_s := "저장한 뒤로 진행이 있다." if Game.unsaved() else "마지막 저장 뒤로 바뀐 것은 없다."
				foot = ["지금 자리에서 저장한다. " + unsaved_s, "타이틀 화면으로 돌아간다. " + unsaved_s, "게임을 끝낸다. " + unsaved_s][sel]
	if foot != "" and icon != PHONE and icon != CARD:
		draw_rect(Rect2(r.position.x + 16, r.end.y - 66, r.size.x - 32, 2), th["line"])
		UI.text(self, Vector2(r.position.x + 20, r.end.y - 42), Game.wrap(foot, r.size.x - 40, Game.FS), th["signal"] if note != "" else th["accent2"], Game.FS, UI.LH_S)


## 게임 > 타이틀로 / 게임 종료 확인 창 (가운데 창 위에 겹친다)
func _draw_confirm() -> void:
	var th: Dictionary = UI.BOX
	var f: Font = Game.font
	var r := Rect2(150, 170, 340, 150)
	UI.panel(self, r, th, null, true, 2.0)
	var q := "타이틀로 돌아갈까?" if sel == 1 else "게임을 끝낼까?"
	draw_string(f, Vector2(r.position.x, r.position.y + 40), q, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, Game.FL, th["ink"])
	var warn := "저장하지 않은 진행은 사라진다." if Game.unsaved() else "마지막 저장 뒤로 바뀐 것은 없다."
	draw_string(f, Vector2(r.position.x, r.position.y + 70), warn, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, Game.FS,
		th["signal"] if Game.unsaved() else th["muted"])
	for i in YES_NO.size():
		var x := r.position.x + 90 + i * 130
		var y := r.position.y + 118
		if i == sub:
			UI.heart(self, Vector2(x - 24, y - 16), th["signal"])
		draw_string(f, Vector2(x, y), YES_NO[i], HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FL, UI.pick(th, i == sub))


## 목록 한 줄: 고른 줄은 하트 + 노란 글자
func _row(pos: Vector2, label: String, on: bool, cursor: bool, w: float, size := 24) -> void:
	if on and cursor:
		UI.heart(self, Vector2(pos.x, pos.y - (16 if size == Game.FL else 11)), UI.BOX["signal"])
	draw_string(Game.font, Vector2(pos.x + 22, pos.y), label, HORIZONTAL_ALIGNMENT_LEFT, w, size, UI.pick(UI.BOX, on))


func _scroll(n: int, rows := LIST_ROWS) -> int:
	return clampi(sel - rows + 1, 0, maxi(0, n - rows))


func _more(up: bool, down: bool, x := -1.0) -> void:
	var px := MID.end.x - 26 if x < 0 else x
	if up:
		draw_string(Game.font, Vector2(px, MID.position.y + 46), "▲", HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, UI.BOX["edge"])
	if down:
		draw_string(Game.font, Vector2(px, MID.end.y - 74), "▼", HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, UI.BOX["edge"])


func _empty(s: String) -> void:
	draw_string(Game.font, MID.position + Vector2(0, 130), s, HORIZONTAL_ALIGNMENT_CENTER, MID.size.x, Game.FL, UI.BOX["edge"])


## 학생증: 예전 메뉴 왼쪽 카드를 가운데 창으로 옮긴 것
func _draw_card(r: Rect2) -> void:
	var th: Dictionary = UI.BOX
	var f: Font = Game.font
	var x := r.position.x + 24
	var y := r.position.y
	draw_string(f, Vector2(x, y + 66), Game.player_name, HORIZONTAL_ALIGNMENT_LEFT, 200, Game.FL, th["ink"])
	draw_string(f, Vector2(x + 210, y + 64), "SASA %d학년" % 2, HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, th["muted"])
	UI.tab(self, Vector2(r.end.x - 90, y + 44), "LV %d" % Game.lv, th["accent"], th["on_accent"], th)
	_stat_bar(Vector2(x, y + 100), "HP", float(Game.hp) / maxf(1.0, Game.max_hp), th["signal"], "%d/%d" % [Game.hp, Game.max_hp], 10)
	_stat_bar(Vector2(x, y + 124), "EXP", float(Game.exp_points) / maxf(1.0, Game.exp_needed(Game.lv)), P.PILLAR_500, "%d/%d" % [Game.exp_points, Game.exp_needed(Game.lv)], 10)
	draw_rect(Rect2(r.position.x + 16, y + 140, r.size.x - 32, 2), th["line"])
	_stat_row(Vector2(x, y + 172), "논리", Game.logic, P.BLUE_500)
	_stat_row(Vector2(x + 200, y + 172), "감성", Game.emotion, P.PEACH_500)
	draw_rect(Rect2(r.position.x + 16, y + 188, r.size.x - 32, 2), th["line"])
	draw_string(f, Vector2(x, y + 220), "인증", HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, th["muted"])
	var certs := [["cert_math", "수"], ["cert_bio", "생"], ["cert_phys", "물"], ["cert_dorm", "점"], ["cert_astro", "천"]]
	for i in certs.size():
		UI.stamp(self, Vector2(x + 56 + i * 34, y + 216), certs[i][1], Game.flag(certs[i][0]), th)
	if Game.flag("met_junkyu"):
		draw_string(f, Vector2(x, y + 260), "절규에게 돌려준 물건  %d / 11" % JK.returned_count(), HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, th["accent_text"])


func _stat_bar(pos: Vector2, label: String, frac: float, col: Color, num: String, cells: int) -> void:
	var f: Font = Game.font
	draw_string(f, pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, UI.BOX["muted"])
	UI.bar(self, Rect2(pos.x + 40, pos.y - 11, 220, 12), frac, col, UI.BOX, cells)
	draw_string(f, Vector2(pos.x + 272, pos.y), num, HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, UI.BOX["ink"])


func _stat_row(pos: Vector2, label: String, value: int, col: Color) -> void:
	var f: Font = Game.font
	draw_rect(Rect2(pos.x, pos.y - 16, 12, 12), UI.BOX["ink"])
	draw_rect(Rect2(pos.x + 2, pos.y - 14, 8, 8), col)
	draw_string(f, Vector2(pos.x + 22, pos.y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FL, UI.BOX["ink"])
	draw_string(f, Vector2(pos.x + 100, pos.y), str(value), HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FL, col.lightened(0.25))
