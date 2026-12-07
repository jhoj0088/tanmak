extends Node2D
## 필드에서 조작하는 주인공. position = 발 위치.
##
## 그림: art/chars/player.png (한 칸 24×32, 화면에는 2배. tools/player_pixels.py 의 글자 그림으로 만든다)
##   행: 0 앞 / 1 앞-대각선 / 2 옆 / 3 뒤-대각선 / 4 뒤   (왼쪽을 볼 때는 좌우로 뒤집는다)
##   열: 0~1 대기(같은 그림) / 2~5 걷기 / 6~9 달리기 — 한 방향 안에서는 다리만 바뀐다
## 그림 파일이 없으면 예전의 코드 그림(Art.draw_student)으로 그린다.
##
## 움직임
##   - 8방향: 대각선으로 걸으면 대각선 그림을 쓴다. 조사(Z)에 쓰는 facing 은 그대로 4방향.
##   - 대기: 한 장 그대로. 움직이는 픽셀이 없다.
##   - 걷기 / 달리기(Shift): 그림도 빠르기도 다르다. 달릴 때는 발밑에 먼지가 인다.
##   - 걸음 박자는 시간이 아니라 실제로 움직인 거리(STEP_PX 마다 한 장)로 넘긴다:
##     발이 바닥에서 미끄러지지 않고, 벽에 막혀 서 있으면 제자리걸음을 하지 않는다.
##   - 두 발이 땅에 닿은 장(0, 2)에서는 몸통(머리~허리)만 1칸 내려앉는다. 다리는 그대로라 발이 뜨지 않는다.
##   - 화면에 그리는 위치는 정수 픽셀에 맞춘다 (카메라가 주인공을 따라가므로 배경 픽셀이 번지거나 떨리지 않는다).
##   - 반응: emote("!") 처럼 부르면 머리 위에 말풍선이 뜨고 살짝 뛴다 (조사·대화·이벤트 때 overworld 가 부른다).

const Art = preload("res://scripts/art/art.gd")
const P = preload("res://scripts/art/palette.gd")
const SHEET_PATH := "res://art/chars/player.png"
const CELL := Vector2(24, 32)
const FOOT_Y := 30.0          # 칸 안에서 발이 닿는 줄
const SPEED := 120.0
const RUN := 1.7              # Shift 를 누르고 있으면 이만큼 빨리 달린다
const STEP_PX := 16.0          # 이만큼 움직일 때마다 걷기 그림을 한 장 넘긴다 (걷기 약 7.5장/초, 달리기 약 12.7장/초)
const LEG_ROW := 25           # 칸 안에서 다리가 시작하는 줄 (tools/player_pixels.py 의 LEG_Y)
const CORNER_PX := 24         # 막혔을 때 옆으로 비켜 줄 수 있는 거리 (계단 모양 벽 한 단 높이보다 조금 작게)
const EMOTE_SEC := 0.75
# 대각선 이동의 기울기 (세로 / 가로). 복도 맵(tools/halls.json)의 사선 복도에서 잰 값이다.
#   대각선 키를 누르면 45도가 아니라 그 자리 복도의 기울기로 걷는다 (가로·세로 빠르기를 다르게 나눈다).
#   한 방향만 누를 때의 빠르기는 그대로다.
const SLOPE_A := 0.622        # A동 사선 복도 (약 32도)
const SLOPE_MATH := 0.753     # 서쪽 수학 구역 (약 37도)

var ow
var facing := 0      # 0 아래, 1 위, 2 왼쪽, 3 오른쪽 (조사 방향)
var look := Vector2.DOWN      # 보고 있는 8방향 (그림 고르기)
var moving := false
var running := false
var anim := 0.0
var last_safe := Vector2.ZERO

var emote_kind := ""
var emote_t := 0.0
var dust: Array = []          # 달릴 때 발밑 먼지 [{pos(방 좌표), t}]
var _last_step := -1
var _sheet: Texture2D = null
var _sheet_checked := false
var _fpos := Vector2.ZERO     # 소수점까지 있는 실제 위치 (position 은 정수 픽셀에 맞춘 값)
var _shown := Vector2.INF     # 마지막으로 격자에 맞춰 놓은 position (밖에서 position 을 바꾸면 달라진다)


func _process(delta: float) -> void:
	var dir := Vector2.ZERO
	if ow.can_move():
		dir = Vector2(Input.get_axis("move_left", "move_right"), Input.get_axis("move_up", "move_down"))
	moving = dir != Vector2.ZERO
	running = moving and Input.is_action_pressed("focus")
	# 키보드 대각선(두 축이 거의 같은 세기)은 복도 기울기에 맞춘다. 아날로그 패드로 비스듬히 민 것은 그대로.
	if absf(dir.x) > 0.3 and absf(dir.y) > 0.3 and absf(absf(dir.x) - absf(dir.y)) < 0.25:
		var k := _diag_slope()
		dir = Vector2(signf(dir.x), signf(dir.y) * k).normalized()
	if moving:
		look = Vector2(signf(dir.x) if absf(dir.x) > 0.3 else 0.0, signf(dir.y) if absf(dir.y) > 0.3 else 0.0)
		if absf(dir.x) > absf(dir.y):
			facing = 2 if dir.x < 0 else 3
		else:
			facing = 1 if dir.y < 0 else 0
		var run := RUN if running else 1.0
		var v := dir.normalized() * SPEED * run * delta * (2.5 if Game.dev_fast else 1.0)
		# 방 이동·되돌리기처럼 밖에서 position 을 바꿨으면 그 자리에서 다시 시작
		if position != _shown:
			_fpos = position
		var before := _fpos
		# 가로/세로를 따로 움직여서 벽에 비비며 미끄러지게
		var np := _fpos + Vector2(v.x, 0)
		if Game.dev_noclip or not ow.rect_blocked(hitbox(np)):
			_fpos = np
		np = _fpos + Vector2(0, v.y)
		if Game.dev_noclip or not ow.rect_blocked(hitbox(np)):
			_fpos = np
		# 한 방향(가로나 세로)만 눌렀는데 막혔으면, 옆으로 조금(최대 CORNER_PX) 비키면 지나갈 수 있는지 보고
		# 그쪽으로 비켜 준다. 계단 모양으로 꺾인 사선 복도 벽과 문 모서리에 걸리지 않는다.
		if _fpos == before and not Game.dev_noclip and (v.x == 0.0) != (v.y == 0.0):
			var side := Vector2(1, 0) if v.x == 0.0 else Vector2(0, 1)
			var step := v.length()
			for off in range(2, CORNER_PX + 1, 2):
				var done := false
				for sg in [-1.0, 1.0]:
					if ow.rect_blocked(hitbox(_fpos + side * sg * off + v)):
						continue
					np = _fpos + side * sg * minf(step, float(off))
					if not ow.rect_blocked(hitbox(np)):
						_fpos = np
						done = true
						break
				if done:
					break
		position = _fpos.round()
		_shown = position
		var moved := _fpos.distance_to(before)
		if moved < 0.01:
			moving = false          # 벽에 막혀 못 움직이면 서 있는 그림
			anim = 0.0
		else:
			anim += moved / STEP_PX
		# 달리기: 발이 땅에 닿는 장(0, 2)마다 먼지 한 점
		var step := int(anim) % 4
		if running and step != _last_step and step % 2 == 0:
			dust.append({"pos": position - Vector2(look.x * 6.0, 2.0), "t": 0.0})
		_last_step = step
		if not ow.check_door(position):
			last_safe = position
		ow.check_triggers(position)
	else:
		anim = 0.0
		_last_step = -1

	for d in dust:
		d["t"] += delta
	dust = dust.filter(func(d: Dictionary) -> bool: return d["t"] < 0.35)
	if emote_t > 0.0:
		emote_t = maxf(0.0, emote_t - delta)

	if ow.can_move() and ow.cooldown <= 0.0 and Input.is_action_just_pressed("confirm"):
		ow.interact(position, facing)
	queue_redraw()


## 지금 자리에서 대각선으로 걸을 때의 기울기 (세로 / 가로). 사선 복도 밖에서는 45도(1.0).
##   복도 맵은 층마다 같은 모양이다 (칸 좌표 구역은 minimap.gd 의 _where_text 와 같다).
func _diag_slope() -> float:
	if ow == null or not ow.data.get("where", {}).get("hall", false):
		return 1.0
	var tile := _fpos / 32.0 if _fpos != Vector2.ZERO else position / 32.0
	if tile.x < 27.0 and tile.y > 47.0:
		return SLOPE_MATH
	if tile.y < 45.0 and tile.x < 76.0:
		return SLOPE_A
	return 1.0


## 머리 위 말풍선 + 살짝 뛰기.  kind: "!" 발견 / "?" 살펴보기 / "…" 말 걸기
func emote(kind: String) -> void:
	emote_kind = kind
	emote_t = EMOTE_SEC


## 방에 들어올 때처럼 바깥에서 방향을 정해 줄 때 (facing 0~3)
func face(f: int) -> void:
	facing = f
	look = [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT][f]


func hitbox(p: Vector2) -> Rect2:
	return Rect2(p.x - 8, p.y - 8, 16, 8)


func _texture() -> Texture2D:
	if not _sheet_checked:
		_sheet_checked = true
		if ResourceLoader.exists(SHEET_PATH):
			_sheet = load(SHEET_PATH)
	return _sheet


func _draw() -> void:
	# 먼지 (방 좌표에 남는다)
	for d in dust:
		var k: float = d["t"] / 0.35
		var p: Vector2 = ((d["pos"] - position) / 2.0).round() * 2.0
		var sz := 4.0 if k < 0.5 else 2.0
		draw_rect(Rect2(p.x - sz - k * 6.0, p.y - 2.0 - k * 4.0, sz, sz), Color(P.GRANITE_100, 0.8 * (1.0 - k)))
		draw_rect(Rect2(p.x + k * 6.0, p.y - k * 6.0, sz, sz), Color(P.GRANITE_100, 0.6 * (1.0 - k)))
	# 뛰어오르기 (반응): 처음 0.25초 동안 2px 단위로 톡
	var hop := 0.0
	if emote_t > 0.0 and emote_kind == "!":
		var e := (EMOTE_SEC - emote_t) / 0.25
		if e < 1.0:
			hop = -roundf(sin(e * PI) * 3.0) * 2.0
	var tex := _texture()
	if tex == null:
		if look.x != 0.0 and look.y == 0.0:
			facing = 2 if look.x < 0 else 3
		draw_set_transform(Vector2(0, hop))
		Art.draw_student(self, facing, int(anim) % 4, moving)
		draw_set_transform(Vector2.ZERO)
		_draw_emote(-50.0 + hop)
		return
	# 그림자 (2픽셀 격자)
	draw_rect(Rect2(-10, -2, 20, 4), Color(P.NIGHT_950, 0.28))
	draw_rect(Rect2(-6, -4, 12, 8), Color(P.NIGHT_950, 0.18))
	# 행: 방향
	var row := 0
	if look.y == 0.0:
		row = 2
	elif look.x == 0.0:
		row = 0 if look.y > 0.0 else 4
	else:
		row = 1 if look.y > 0.0 else 3
	# 열: 대기 / 걷기 / 달리기
	var col := 0
	var bob := 0.0
	if moving:
		var f := int(anim) % 4
		col = (6 if running else 2) + f
		if f % 2 == 0:
			bob = 2.0           # 두 발이 땅에 닿은 장(0, 2): 몸통이 1칸 내려앉는다
	else:
		col = 0             # 가만히 있을 때는 한 장 그대로 (움직이는 픽셀 없음)
	var flip := look.x < 0.0
	draw_set_transform(Vector2(0, hop), 0.0, Vector2(-1.0 if flip else 1.0, 1.0))
	var top := -FOOT_Y * 2.0
	# 다리 (발은 늘 땅에) → 그 위에 몸통 (bob 만큼 내려와 허리 줄을 덮는다)
	var legs_h := CELL.y - LEG_ROW
	draw_texture_rect_region(tex, Rect2(-CELL.x, top + LEG_ROW * 2.0, CELL.x * 2.0, legs_h * 2.0),
		Rect2(col * CELL.x, row * CELL.y + LEG_ROW, CELL.x, legs_h))
	draw_texture_rect_region(tex, Rect2(-CELL.x, top + bob, CELL.x * 2.0, LEG_ROW * 2.0),
		Rect2(col * CELL.x, row * CELL.y, CELL.x, LEG_ROW))
	draw_set_transform(Vector2.ZERO)
	_draw_emote(-62.0 + hop)


## 머리 위 말풍선 (2픽셀 격자의 흰 네모 + 꼬리). 0.1초 동안 아래에서 톡 올라온다.
func _draw_emote(top: float) -> void:
	if emote_t <= 0.0:
		return
	var age := EMOTE_SEC - emote_t
	var rise := 0.0 if age > 0.1 else 4.0
	var a := clampf(emote_t / 0.12, 0.0, 1.0)
	var w := 20.0 if emote_kind != "…" else 26.0
	var r := Rect2(-w / 2.0, top - 22.0 + rise, w, 18.0)
	var ink := Color(P.NIGHT_950, a)
	var paper := Color(P.PAPER, a)
	draw_rect(Rect2(r.position.x + 2, r.position.y - 2, r.size.x - 4, r.size.y + 4), ink)
	draw_rect(Rect2(r.position.x - 2, r.position.y + 2, r.size.x + 4, r.size.y - 4), ink)
	draw_rect(r, ink)
	draw_rect(Rect2(-2, r.end.y + 2, 6, 2), ink)
	draw_rect(Rect2(0, r.end.y + 4, 2, 2), ink)
	draw_rect(Rect2(r.position.x + 2, r.position.y, r.size.x - 4, r.size.y), paper)
	draw_rect(Rect2(r.position.x, r.position.y + 2, r.size.x, r.size.y - 4), paper)
	draw_rect(Rect2(0, r.end.y, 2, 2), paper)
	match emote_kind:
		"!":
			draw_rect(Rect2(-2, r.position.y + 2, 4, 8), Color(P.SIGNAL, a))
			draw_rect(Rect2(-2, r.position.y + 12, 4, 4), Color(P.SIGNAL, a))
		"?":
			var c := Color(P.BLUE_500, a)
			draw_rect(Rect2(-4, r.position.y + 2, 8, 2), c)
			draw_rect(Rect2(2, r.position.y + 4, 4, 4), c)
			draw_rect(Rect2(-2, r.position.y + 8, 4, 2), c)
			draw_rect(Rect2(-2, r.position.y + 12, 4, 4), c)
		_:
			# 말줄임표: 점 세 개가 차례로 찍힌다
			for i in 3:
				if age > 0.1 * i:
					draw_rect(Rect2(-9 + i * 8, r.position.y + 8, 4, 4), Color(P.DAY_INK, a))
