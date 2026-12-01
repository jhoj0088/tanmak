extends Node2D
## 필드에서 조작하는 주인공. position = 발 위치.
##
## 그림: art/chars/player.png (한 칸 24×32, 화면에는 2배. tools/make_player.py 머리말에 칸 배치)
##   행: 0 앞 / 1 앞-대각선 / 2 옆 / 3 뒤-대각선 / 4 뒤   (왼쪽을 볼 때는 좌우로 뒤집는다)
##   열: 0~1 대기 / 2~5 걷기 / 6~9 달리기
## 그림 파일이 없으면 예전의 코드 그림(Art.draw_student)으로 그린다.
##
## 움직임
##   - 8방향: 대각선으로 걸으면 대각선 그림을 쓴다. 조사(Z)에 쓰는 facing 은 그대로 4방향.
##   - 대기: 숨쉬듯 두 장이 천천히 번갈아 나온다.
##   - 걷기 / 달리기(Shift): 그림도 빠르기도 다르다. 달릴 때는 몸이 더 튀고 발밑에 먼지가 인다.
##   - 반응: emote("!") 처럼 부르면 머리 위에 말풍선이 뜨고 살짝 뛴다 (조사·대화·이벤트 때 overworld 가 부른다).

const Art = preload("res://scripts/art/art.gd")
const P = preload("res://scripts/art/palette.gd")
const SHEET_PATH := "res://art/chars/player.png"
const CELL := Vector2(24, 32)
const FOOT_Y := 30.0          # 칸 안에서 발이 닿는 줄
const SPEED := 120.0
const RUN := 1.7              # Shift 를 누르고 있으면 이만큼 빨리 달린다
const WALK_FPS := 7.0
const RUN_FPS := 12.0
const EMOTE_SEC := 0.75

var ow
var facing := 0      # 0 아래, 1 위, 2 왼쪽, 3 오른쪽 (조사 방향)
var look := Vector2.DOWN      # 보고 있는 8방향 (그림 고르기)
var moving := false
var running := false
var anim := 0.0
var idle_t := 0.0
var last_safe := Vector2.ZERO

var emote_kind := ""
var emote_t := 0.0
var dust: Array = []          # 달릴 때 발밑 먼지 [{pos(방 좌표), t}]
var _last_step := -1
var _sheet: Texture2D = null
var _sheet_checked := false


func _process(delta: float) -> void:
	var dir := Vector2.ZERO
	if ow.can_move():
		dir = Vector2(Input.get_axis("move_left", "move_right"), Input.get_axis("move_up", "move_down"))
	moving = dir != Vector2.ZERO
	running = moving and Input.is_action_pressed("focus")
	if moving:
		look = Vector2(signf(dir.x) if absf(dir.x) > 0.3 else 0.0, signf(dir.y) if absf(dir.y) > 0.3 else 0.0)
		if absf(dir.x) > absf(dir.y):
			facing = 2 if dir.x < 0 else 3
		else:
			facing = 1 if dir.y < 0 else 0
		var run := RUN if running else 1.0
		var v := dir.normalized() * SPEED * run * delta * (2.5 if Game.dev_fast else 1.0)
		# 가로/세로를 따로 움직여서 벽에 비비며 미끄러지게
		var np := position + Vector2(v.x, 0)
		if Game.dev_noclip or not ow.rect_blocked(hitbox(np)):
			position = np
		np = position + Vector2(0, v.y)
		if Game.dev_noclip or not ow.rect_blocked(hitbox(np)):
			position = np
		anim += delta * (RUN_FPS if running else WALK_FPS)
		idle_t = 0.0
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
		idle_t += delta
		_last_step = -1

	for d in dust:
		d["t"] += delta
	dust = dust.filter(func(d: Dictionary) -> bool: return d["t"] < 0.35)
	if emote_t > 0.0:
		emote_t = maxf(0.0, emote_t - delta)

	if ow.can_move() and ow.cooldown <= 0.0 and Input.is_action_just_pressed("confirm"):
		ow.interact(position, facing)
	queue_redraw()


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
		if running and f % 2 == 1:
			bob = -2.0          # 달릴 때는 발이 뜨는 장에서 몸이 더 튄다
	else:
		col = 1 if fmod(idle_t, 1.6) > 0.8 else 0
	var src := Rect2(col * CELL.x, row * CELL.y, CELL.x, CELL.y)
	var flip := look.x < 0.0
	draw_set_transform(Vector2(0, hop + bob), 0.0, Vector2(-1.0 if flip else 1.0, 1.0))
	draw_texture_rect_region(tex, Rect2(-CELL.x, -FOOT_Y * 2.0, CELL.x * 2.0, CELL.y * 2.0), src)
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
