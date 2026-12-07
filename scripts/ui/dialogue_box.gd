extends Node2D
## 대화창 (타자기 효과) + 선택지 + 화면 왼쪽 위 알림
const P = preload("res://scripts/art/palette.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")
const Chars = preload("res://data/characters.gd")
##
## 대사 한 줄의 모양은 글의 첫머리로 정해진다 (story/*.gd 의 표기를 그대로 읽는다):
##   "나머지: 안녕!"         말하는 사람이 있는 대사 → 창 위에 이름표, 본문에서는 "나머지: " 를 뺀다
##   "KJ BIM(화남): 틀렸다!"  괄호 안은 표정. 그 표정의 초상화가 있으면 그것을, 없으면 기본 초상화를 쓴다
##   "* 문이 열렸다."        지문
##   "[ 코어 : ... ]"        시스템 메시지 → 보라색 글자
## 창은 언더테일식(검은 바탕 + 흰 테두리, scripts/ui/ui_kit.gd 의 BOX),
## 초상화는 역전재판식: 창 안이 아니라 창 위에 상반신이 크게 서고, 이름은 창 왼쪽 위 명패에 쓴다.
## 초상화 그림을 넣는 곳과 규격은 data/characters.gd 머리말.

signal done
signal chosen(index: int)

const SPEED := 38.0    # 초당 글자 수
const BOX_W := 592.0
const BOX_H := 134.0
const TEXT_W := BOX_W - 44.0
const TOAST_SEC := 3.5
const SKIP_GAP := 0.07   # Ctrl 을 누르고 있을 때 한 쪽을 보여 주는 시간 (초)

var main: Node
var active := false
var lines: Array = []        # 쪽 단위로 나눈 대사. 각 칸은 {"who", "kind", "text"}
var idx := 0
var shown := 0.0
var text := ""
var who := ""                # 지금 쪽의 말하는 사람 ("" 이면 이름표 없음)
var mood := ""               # 지금 쪽의 표정 ("" 이면 기본)
var face: Texture2D = null   # 지금 쪽의 초상화 (없으면 null)
var face_t := 0.0            # 초상화가 바뀐 뒤 흐른 시간 (등장 연출)
var has_face := false        # 이번 대화에 초상화가 한 번이라도 나온다 → 창을 아래에 고정
var kind := "say"            # "say" 대사 / "note" 지문 / "sys" 시스템
var open_frame := 0
var t := 0.0
var skip_t := 0.0

var choosing := false
var prompt := ""
var options: Array = []
var opt_text: Array = []     # 줄바꿈한 선택지
var opt_size := 24
var opt_lh := 30.0
var sel := 0

var title := ""
var title_t := 0.0
var memory_mode := false      # 기억 장면: 테두리 없이 회색 글씨


func run(l: Array) -> void:
	if l.is_empty():
		return
	# 3줄을 넘는 문장은 여러 쪽으로 나눠서 보여 준다 (창을 넘지 않게)
	lines = []
	for one in l:
		var d := parse(str(one))
		for page in Game.pages(d["text"], TEXT_W, Game.FL):
			lines.append({"who": d["who"], "mood": d["mood"], "kind": d["kind"], "text": page})
	has_face = false
	for d2 in lines:
		if Chars.portrait(d2["who"], d2["mood"]) != null:
			has_face = true
	face = null
	idx = 0
	_set_line()
	choosing = false
	active = true
	open_frame = Engine.get_process_frames()
	await done


## 대사 한 줄을 {"who", "mood", "kind", "text"} 로 나눈다.
static func parse(line: String) -> Dictionary:
	var s := line.strip_edges()
	if s.begins_with("[") and s.ends_with("]"):
		return {"who": "", "mood": "", "kind": "sys", "text": line}
	if s.begins_with("*") or s.begins_with("("):
		return {"who": "", "mood": "", "kind": "note", "text": line}
	var k := line.find(": ")
	if k >= 1 and k <= 20:
		var name := line.substr(0, k)
		var m := ""
		var open := name.find("(")
		if open >= 1 and name.ends_with(")"):          # "KJ BIM(화남)" → 이름 + 표정
			m = name.substr(open + 1, name.length() - open - 2)
			name = name.substr(0, open)
		# 한 글자짜리("Z: 확인" 같은 안내)는 이름으로 보지 않는다
		if name.length() <= 12 and (Chars.LIST.has(name) or name == Game.player_name or (name.length() >= 2 and not name.contains("\n"))):
			return {"who": name, "mood": m, "kind": "say", "text": line.substr(k + 2)}
	return {"who": "", "mood": "", "kind": "note", "text": line}


func choose(p: String, opts: Array) -> int:
	prompt = Game.wrap(p, BOX_W - 44, Game.FL)
	options = opts
	# 긴 선택지는 줄을 바꾸고, 그래도 화면에 안 들어가면 작은 글씨로
	opt_size = Game.FL
	opt_lh = 30.0
	opt_text = []
	for o in opts:
		opt_text.append(Game.wrap(str(o), BOX_W - 80, Game.FL))
	var n_lines := prompt.count("\n") + 1
	for o in opt_text:
		n_lines += o.count("\n") + 1
	if 30.0 * n_lines + 30.0 > 448.0:
		opt_size = Game.FS
		opt_lh = 18.0
		for i in opt_text.size():
			opt_text[i] = Game.wrap(str(opts[i]), BOX_W - 80, Game.FS)
	sel = 0
	choosing = true
	active = true
	open_frame = Engine.get_process_frames()
	var i: int = await chosen
	return i


func show_title(s: String) -> void:
	title = s
	title_t = TOAST_SEC


func _set_line() -> void:
	var d: Dictionary = lines[idx]
	var tex: Texture2D = Chars.portrait(d["who"], d["mood"])
	if tex != face or d["who"] != who:
		face_t = 0.0
	face = tex
	who = d["who"]
	mood = d["mood"]
	kind = d["kind"]
	text = Game.wrap(d["text"], TEXT_W, Game.FL)
	shown = 0.0
	if text.count("\n") > 2:
		push_warning("대사가 3줄을 넘습니다: " + d["text"])


func _process(delta: float) -> void:
	title_t = maxf(0.0, title_t - delta)
	t += delta
	face_t += delta
	queue_redraw()
	if not active or Engine.get_process_frames() == open_frame:
		return
	# 개발자 모드: F4 = 남은 대사를 한꺼번에 넘긴다 (선택지에서는 지금 고른 것으로 정한다)
	if Game.dev and Input.is_action_just_pressed("dev_next"):
		active = false
		_cooldown()
		if choosing:
			choosing = false
			chosen.emit(sel)
		else:
			done.emit()
		return
	if choosing:
		if Input.is_action_just_pressed("move_up"):
			sel = (sel - 1 + options.size()) % options.size()
			Snd.play("move")
		elif Input.is_action_just_pressed("move_down"):
			sel = (sel + 1) % options.size()
			Snd.play("move")
		elif Input.is_action_just_pressed("confirm"):
			Snd.play("select")
			active = false
			choosing = false
			_cooldown()
			chosen.emit(sel)
		return
	# Ctrl 을 누르고 있으면 쪽을 바로 다 보여 주고 빠르게 넘긴다 (선택지가 나오면 거기서 멈춘다)
	if Input.is_action_pressed("skip"):
		shown = text.length()
		skip_t += delta
		if skip_t >= SKIP_GAP:
			skip_t = 0.0
			_next()
		return
	skip_t = 0.0
	var before := int(shown)
	shown = minf(shown + delta * SPEED, text.length())
	var now := int(shown)
	if now != before and now % 2 == 0 and now > 0 and text[now - 1] != " ":
		Snd.play("blip")
	if Input.is_action_just_pressed("confirm"):
		if shown < text.length():
			shown = text.length()
		else:
			_next()
	elif Input.is_action_just_pressed("cancel"):
		shown = text.length()


## 다음 쪽으로 (마지막 쪽이면 대화를 끝낸다)
func _next() -> void:
	idx += 1
	if idx >= lines.size():
		active = false
		_cooldown()
		done.emit()
	else:
		_set_line()


func _cooldown() -> void:
	if main.world:
		main.world.cooldown = 0.2


func _box_y(height: float) -> float:
	# 주인공이 화면 아래쪽에 있으면 대화창을 위로 올린다.
	# 초상화가 나오는 대화는 창 위에 상반신이 서야 하므로 늘 아래에 둔다.
	# 문제판이 위에 떠 있으면 대화창·선택지는 늘 아래에 둔다
	if main.problem and main.problem.active:
		return 480.0 - 16.0 - height
	if not (has_face and not choosing) and main.world and main.world.visible and main.world.player:
		var py: float = main.world.player.get_global_transform_with_canvas().origin.y
		if py > 300.0:
			return 30.0          # 이름표가 창 위로 올라오므로 그만큼 내려 둔다
	return 480.0 - 16.0 - height


## 대사 상자의 화면 위치. 전투 시작 연출이 이 자리에서 넓어진다.
func box_rect() -> Rect2:
	return Rect2(24, _box_y(BOX_H), BOX_W, BOX_H)


func _draw() -> void:
	if not active:
		_draw_toast()
		return
	if choosing:
		_draw_choice()
		return
	var th: Dictionary = UI.BOX
	var r := box_rect()
	if memory_mode:
		# 기억 장면: 같은 창을 흐린 테두리로 (컷신 그림은 card.gd 가 위쪽에 그린다)
		r = UI.snap(Rect2(24, 480.0 - 16.0 - BOX_H, BOX_W, BOX_H))
		draw_rect(r, th["edge"])
		draw_rect(r.grow(-4), th["panel"])
		UI.text(self, r.position + Vector2(22, 44), text, P.UI_MUTED, Game.FL, UI.LH, int(shown))
		_draw_next(r, th["muted"])
		_draw_skip_hint(r, th)
		return
	if face != null and not (main.problem and main.problem.active):    # 문제판을 가리지 않게
		_draw_face(r, th)
	UI.panel(self, r, th)
	if who != "":
		UI.tab(self, r.position + Vector2(14, -14), who, Chars.tab_color(who), Chars.tab_ink(who), th)
	elif kind == "sys":
		UI.tab(self, r.position + Vector2(14, -14), "SYSTEM", P.VIOLET_500, P.UI_INK, th)
	var col: Color = th["accent2"] if kind == "sys" else th["ink"]
	UI.text(self, r.position + Vector2(22, 44), text, col, Game.FL, UI.LH, int(shown))
	_draw_next(r, th["accent"])
	_draw_skip_hint(r, th)


## 창 오른쪽 아래 작은 안내: Ctrl 을 누르고 있으면 빨리 넘긴다 (터치 화면에는 Ctrl 이 없어서 그리지 않는다)
func _draw_skip_hint(r: Rect2, th: Dictionary) -> void:
	if Touch.enabled:
		return
	var w := Game.font.get_string_size("Ctrl빨리 넘기기", HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS).x + 30.0
	UI.keys(self, Vector2(roundf((r.end.x - 44.0 - w) / 2.0) * 2.0, r.end.y - 12.0), [["Ctrl", "빨리 넘기기"]], th)


## "다음" 세모: 글자가 다 나오면 오른쪽 아래에서 깜빡인다
func _draw_next(r: Rect2, col: Color) -> void:
	if shown >= text.length():
		var bob := 2.0 if int(t * 3.0) % 2 == 0 else 0.0
		UI.arrow_down(self, Vector2(r.end.x - 26, r.end.y - 22 + bob), col)


## 역전재판식 초상화: 창 위에 2배 픽셀로 선다. 주인공은 왼쪽, 나머지는 오른쪽.
##   - 등장: 옆에서 16px 밀려 들어오며 나타난다 (0.12초, 2px 단위로 끊어서)
##   - 말하는 동안: 2px 씩 까딱인다 (입 모양 애니메이션 대신)
##   - 배경이 칠해진 그림(네모 사진)이면 흰 액자를 두르고, 투명 배경 상반신이면 그대로 세운다
func _draw_face(r: Rect2, th: Dictionary) -> void:
	var sz := face.get_size() * 2.0
	var left := who == Game.player_name
	var k := clampf(face_t / 0.12, 0.0, 1.0)
	var slide := roundf((1.0 - k) * 8.0) * 2.0 * (-1.0 if left else 1.0)
	var talk := 2.0 if (shown < text.length() and int(t * 8.0) % 2 == 0) else 0.0
	var framed := Chars.portrait_framed(face)
	var x := (r.position.x + 20.0) if left else (r.end.x - 20.0 - sz.x)
	var y := r.position.y - sz.y - (2.0 if framed else 0.0)
	var dst := Rect2(x + slide, y - talk, sz.x, sz.y)
	if framed:
		draw_rect(dst.grow(6), Color(th["shadow"], k))
		draw_rect(dst.grow(4), Color(th["ink"], k))
		draw_rect(dst, Color(th["panel"], k))
	draw_texture_rect(face, dst, false, Color(1, 1, 1, k))


## 화면 왼쪽 위 알림: 방 이름, 목표, 휴대폰. 왼쪽에서 밀려 들어왔다가 다시 나간다.
func _draw_toast() -> void:
	if title_t <= 0.0 or title == "" or main.card.active:
		return
	var f: Font = Game.font
	var th: Dictionary = UI.BOX
	var label := title
	var stripe: Color = P.VIOLET_300          # 방 이름
	if title.begins_with("목표: "):
		stripe = P.PILLAR_300
	elif title.begins_with("휴대폰"):
		stripe = P.BENCH_500
	var w := ceilf(f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS).x / 2.0) * 2.0 + 34.0
	var slide := clampf(minf(TOAST_SEC - title_t, title_t) / 0.18, 0.0, 1.0)
	var x := roundf(lerpf(-w, 8.0, slide) / 2.0) * 2.0
	var r := Rect2(x, 8, w, 24)
	UI.panel(self, r, th, null, true, 2.0)
	draw_rect(Rect2(r.position.x + 4, r.position.y + 4, 6, r.size.y - 8), stripe)
	draw_string(f, Vector2(r.position.x + 18, r.position.y + 17), label, HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, th["ink"])


func _draw_choice() -> void:
	var th: Dictionary = UI.BOX
	var n_prompt := prompt.count("\n") + 1 if prompt != "" else 0
	var opt_h := 0.0
	for o in opt_text:
		opt_h += opt_lh * (o.count("\n") + 1) + (30.0 - opt_lh)
	var hgt := 30.0 * n_prompt + opt_h + 34.0
	var r := Rect2(24, _box_y(hgt), BOX_W, hgt)
	UI.panel(self, r, th)
	var y := r.position.y + 42.0
	if prompt != "":
		UI.text(self, Vector2(r.position.x + 22, y), prompt, th["ink"], Game.FL, UI.LH)
		y += 30.0 * n_prompt
	for i in opt_text.size():
		var rows: int = opt_text[i].count("\n") + 1
		if i == sel:
			UI.heart(self, Vector2(r.position.x + 36, y - 16), th["signal"])
		var y0 := y if opt_size == Game.FL else y - 6.0
		UI.text(self, Vector2(r.position.x + 58, y0), opt_text[i], UI.pick(th, i == sel), opt_size, opt_lh)
		y += opt_lh * rows + (30.0 - opt_lh)
