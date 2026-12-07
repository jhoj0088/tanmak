extends Node2D
## 필드. 방 데이터(data/rooms_*.gd)를 읽어서 그리고, 충돌/문/조사/이벤트 발동을 처리한다.

const TILE := 32
const Rooms = preload("res://data/rooms.gd")
const Tiles = preload("res://scripts/world/tiles.gd")
const P = preload("res://scripts/art/palette.gd")
const PlayerScript = preload("res://scripts/world/player.gd")
const ActorScript = preload("res://scripts/world/actor.gd")
const OverheadScript = preload("res://scripts/world/overhead.gd")

var main: Node
var room_id := ""
var spawn_name := ""
var spawn_pos = null        # Vector2 가 들어오면 spawn_name 대신 이 위치에 등장 (세이브 불러오기)
var spawn_facing := 0

var data: Dictionary
var grid: Array = []
var w := 0
var h := 0
var theme := "school"
var floor_style := "terrazzo"
var doors: Dictionary = {}
var player: Node2D
var entities: Node2D
var actors: Array = []
var cam: Camera2D
var cooldown := 0.0
var t := 0.0
var inside := {}
var bg: Texture2D = null      # 미리 그린 배경 그림 (tools/render_halls.py 가 그린 assets/halls/*.png, assets/rooms/*.png). 있으면 타일 대신 이 그림을 깐다
var bg_over: Texture2D = null # 키 큰 물건만 남긴 투명 그림 (<bg>_over.png). 주인공이 물건 뒤로 지나갈 때 이것만 위에 얹는다
var bg_oy := 0                # 그림 위쪽 여백 (맨 윗줄 벽 면이 맵 위로 올라가는 만큼)
## 배경 그림에 이미 그려 둔 글자. 여기 없는 글자(움직이는 것: 별자리판, 노래방 기계)는 그림 위에 타일로 따로 그린다
const BAKED := "#.=wbBjNFECuLQKAJpvSofgPls*_x^andTkcimZeWhtGz"


func _ready() -> void:
	data = Rooms.get_room(room_id)
	grid = data["map"]
	h = grid.size()
	w = grid[0].length()
	for row in grid:
		if row.length() != w:
			push_error("[%s] 맵의 줄 길이가 서로 다릅니다: %s" % [room_id, row])
	theme = data.get("theme", "school")
	floor_style = data.get("floor", "terrazzo")
	doors = data.get("doors", {})
	if data.has("bg") and ResourceLoader.exists(data["bg"]):
		bg = load(data["bg"])
		bg_oy = int(data.get("bg_oy", 0))
		var over_path: String = String(data["bg"]).replace(".png", "_over.png")
		if ResourceLoader.exists(over_path):
			bg_over = load(over_path)

	entities = Node2D.new()
	entities.y_sort_enabled = true
	add_child(entities)

	player = PlayerScript.new()
	player.ow = self
	if spawn_pos != null:
		player.position = spawn_pos
		player.face(spawn_facing)
	else:
		var spawns: Dictionary = data.get("spawns", {})
		var s: Array = spawns.get(spawn_name, spawns.values()[0])
		player.position = feet_of(s[0], s[1])
		player.face(s[2] if s.size() > 2 else 0)
	player.last_safe = player.position
	entities.add_child(player)

	refresh_actors()

	var oh := OverheadScript.new()
	oh.ow = self
	oh.z_index = 10
	add_child(oh)

	# 카메라: 방이 화면보다 작으면 가운데 정렬
	cam = Camera2D.new()
	player.add_child(cam)
	var room_px := Vector2(w, h) * TILE
	var view := Vector2(640, 480)
	var pad := ((view - room_px) / 2.0).max(Vector2.ZERO)
	cam.limit_left = int(-pad.x)
	cam.limit_right = int(room_px.x + pad.x)
	cam.limit_top = int(-pad.y)
	cam.limit_bottom = int(room_px.y + pad.y)
	cam.make_current()


## 플래그가 바뀐 뒤 부르면, 조건(if_flag / unless_flag)에 맞게 인물을 다시 배치한다.
func refresh_actors() -> void:
	for a in actors:
		a.queue_free()
	actors.clear()
	for n in data.get("actors", []):
		if not _cond(n):
			continue
		var a = ActorScript.new()
		a.info = n
		a.ow = self
		a.position = feet_of(n["pos"][0], n["pos"][1])
		entities.add_child(a)
		actors.append(a)


func _cond(d: Dictionary) -> bool:
	if d.has("chapter"):
		var ch: Array = d["chapter"]
		if Game.chapter < ch[0] or Game.chapter > ch[1]:
			return false
	if d.has("if_flag") and not Game.flag(d["if_flag"]):
		return false
	if d.has("unless_flag") and Game.flag(d["unless_flag"]):
		return false
	return true


func _process(delta: float) -> void:
	t += delta
	cooldown = maxf(0.0, cooldown - delta)
	_check_patrols()
	queue_redraw()


# ---------------------------------------------------------------- 좌표/충돌
func feet_of(tx: float, ty: float) -> Vector2:
	return Vector2(tx * TILE + TILE / 2.0, ty * TILE + 26)


func tile_at(tx: int, ty: int) -> String:
	if tx < 0 or ty < 0 or tx >= w or ty >= h:
		return "#"
	return grid[ty][tx]


func tile_at_point(p: Vector2) -> String:
	return tile_at(int(floor(p.x / TILE)), int(floor(p.y / TILE)))


func door_blocked(d: Dictionary) -> bool:
	if d.get("locked", false):
		return true
	if Game.dev and Game.dev_open:
		return false
	return d.has("need_flag") and not Game.flag(d["need_flag"])


## 개발자 모드 자유 이동: 계단은 이야기 이벤트 없이 바로 위/아래층으로
const DEV_STAIRS := {
	"f1_hall": {"U": ["f2_hall", "from_down"]},
	"f2_hall": {"U": ["f3_hall", "from_down"], "D": ["f1_hall", "from_up"]},
	"f3_hall": {"U": ["f4_hall", "from_down"], "D": ["f2_hall", "from_up"]},
	"f4_hall": {"U": ["f5_hall", "from_stairs"], "D": ["f3_hall", "from_up"]},
	"f5_hall": {"D": ["f4_hall", "from_up"], "R": ["roof", "from_hall"]},
}


func is_solid_char(c: String) -> bool:
	if doors.has(c):
		return door_blocked(doors[c])
	return Tiles.is_solid(theme, c)


func rect_blocked(r: Rect2) -> bool:
	var x0 := int(floor(r.position.x / TILE))
	var x1 := int(floor((r.end.x - 0.01) / TILE))
	var y0 := int(floor(r.position.y / TILE))
	var y1 := int(floor((r.end.y - 0.01) / TILE))
	for ty in range(y0, y1 + 1):
		for tx in range(x0, x1 + 1):
			if is_solid_char(tile_at(tx, ty)):
				return true
	for a in actors:
		if a.is_solid() and a.get_rect().intersects(r):
			return true
	return false


func can_move() -> bool:
	return not main.is_busy() and not main.dialogue.active and not main.menu.open and not main.dev_menu.open \
		and not main.minimap.blocking()


# ---------------------------------------------------------------- 문 / 발동 구역
## 문 타일을 밟았으면 true
func check_door(feet: Vector2) -> bool:
	var c := tile_at_point(feet - Vector2(0, 4))
	if not doors.has(c):
		return false
	var d: Dictionary = doors[c]
	if Game.dev and Game.dev_open and DEV_STAIRS.get(room_id, {}).has(c):
		var dest: Array = DEV_STAIRS[room_id][c]
		Snd.play("door")
		main.goto_room(dest[0], dest[1])
		return true
	if d.has("event"):
		player.position = player.last_safe
		main.run_event(d["event"], d)
	else:
		Snd.play("door")
		main.goto_room(d["to"], d["spawn"])
	return true


func check_triggers(feet: Vector2) -> void:
	var list: Array = data.get("triggers", [])
	for i in list.size():
		var tr: Dictionary = list[i]
		var rc: Array = tr["rect"]
		var r := Rect2(rc[0] * TILE, rc[1] * TILE, rc[2] * TILE, rc[3] * TILE)
		var now_in := r.has_point(feet - Vector2(0, 4))
		var was_in: bool = inside.get(i, false)
		inside[i] = now_in
		if not now_in or was_in or not _cond(tr):
			continue
		if tr.has("once"):
			if Game.flag(tr["once"]):
				continue
			Game.set_flag(tr["once"])
		player.emote("!")              # 무언가 일어났다
		main.run_event(tr["event"], tr)
		return


# ---------------------------------------------------------------- 조사 (Z)
func interact(feet: Vector2, facing: int) -> void:
	var tg := interact_target(feet, facing)
	if tg.is_empty():
		return
	if tg.has("actor"):
		var a = tg["actor"]
		player.emote("…")          # 말 걸기: 주인공 머리 위 말풍선, 상대는 살짝 움찔
		a.react()
		_run_entry(a.info, a.info)
	else:
		_interact_tile(tg["tx"], tg["ty"])


## 지금 Z 를 누르면 무엇과 상호작용하나. 아무 일도 일으키지 않고 알아보기만 한다.
## 돌려주는 것: {} (없음) / {"actor", "verb", "top"} / {"tx", "ty", "verb", "top"}  (top = 안내를 띄울 자리)
func interact_target(feet: Vector2, facing: int) -> Dictionary:
	var dirs := [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]
	# 가까운 곳부터 차례로 더듬어 본다 (위쪽은 발 기준이라 조금 더 멀리)
	var reaches := [12.0, 22.0, 30.0] if facing == 1 else [12.0, 22.0]
	for reach in reaches:
		var p: Vector2 = feet + dirs[facing] * reach + Vector2(0, -4)
		for a in actors:
			if a.get_rect().grow(6).has_point(p):
				var look: String = a.info.get("look", "")
				var verb := "줍기" if look == "lost" or a.info.has("item") else ("조사" if look in ["gate", "sparkle"] else "말 걸기")
				return {"actor": a, "verb": verb, "top": a.position + Vector2(0, -72)}
		var tx := int(floor(p.x / TILE))
		var ty := int(floor(p.y / TILE))
		var verb := _tile_verb(tx, ty)
		if verb != "":
			return {"tx": tx, "ty": ty, "verb": verb, "top": Vector2(tx * TILE + TILE / 2.0, ty * TILE - 6)}
	return {}


## 그 칸을 조사하면 무엇을 하나 ("" = 아무것도). _interact_tile 과 같은 순서로 본다.
func _tile_verb(tx: int, ty: int) -> String:
	if data.get("signs_at", {}).has("%d,%d" % [tx, ty]):
		return "조사"
	var c := tile_at(tx, ty)
	if c == "*":
		return "저장"
	if doors.has(c):
		var d: Dictionary = doors[c]
		return "조사" if door_blocked(d) and d.has("text") else ""
	if data.get("signs", {}).has(c):
		return "조사"
	# 벽(=)은 어디에나 있어서 안내를 띄우지 않는다 (눌러 보면 여전히 대사는 나온다)
	if theme == "school" and DEFAULT_SIGNS.has(c) and c != "=":
		return "살펴보기"
	return ""


func _interact_tile(tx: int, ty: int) -> bool:
	var at: Dictionary = data.get("signs_at", {})
	var key := "%d,%d" % [tx, ty]
	if at.has(key):
		player.emote("!")
		_run_entry(at[key], at[key] if at[key] is Dictionary else null)
		return true
	var c := tile_at(tx, ty)
	if c == "*":
		player.emote("!")
		main.run_event("save_point")
		return true
	if doors.has(c):
		var d: Dictionary = doors[c]
		if door_blocked(d) and d.has("text"):
			main.say(d["text"])
			return true
		return false
	var signs: Dictionary = data.get("signs", {})
	if signs.has(c):
		player.emote("!")
		_run_entry(signs[c], signs[c] if signs[c] is Dictionary else null)
		return true
	if theme == "school" and DEFAULT_SIGNS.has(c):
		var lines: Array = DEFAULT_SIGNS[c]
		player.emote("?")          # 흔한 물건(칠판·사물함 등)은 "살펴보기"
		main.say([lines[(tx * 7 + ty * 3) % lines.size()]] if c in ["N", "="] else lines)
		return true
	return false


## 방마다 따로 적지 않아도 되는 학교 소품의 조사 대사
const DEFAULT_SIGNS := {
	"N": [
		"* 'SASA R&E 중간발표회 - 질문은 발표자를 키웁니다'라는 포스터다.",
		"* '천문 동아리 신입 모집: 600mm 망원경, 직접 만져 볼 수 있음!'",
		"* '융합 축제 부스 신청 마감 D-3.' 누군가 3을 지우고 '-1'로 고쳐 놓았다.",
		"* '창의설계실 3D 프린터 예약표.' 이번 주는 전부 '절규(필라멘트 찾는 중)'으로 차 있다.",
		"* '기숙사 택배 수령 안내: 급식실 앞 택배실. 이름표 확인 필수.'",
		"* '수학 경시 대비반 - 틀린 문제를 가져오세요. 그게 제일 좋은 교재입니다.'",
	],
	"F": ["* 소화기다. 점검표에 매달 같은 서명이 있다. '학교지킴이 - 이상 없음.'"],
	"E": ["* 비상구 유도등이다. 초록색 사람이 영원히 문을 향해 달리고 있다.", "* 이 학교에서 가장 성실한 존재일지도 모른다."],
	"C": ["* CCTV다. 빨간 불이 깜빡인다.", "* ...렌즈 너머에서 코어가 보고 있는 것 같다."],
	"Q": ["* 정수기다. 물을 한 모금 마셨다. 차갑다.", "* 컵 놓는 자리에 누군가의 텀블러가 두고 가져가지 않은 채 남아 있다."],
	"I": ["* 신발장이다. 실내화마다 이름이 매직으로 적혀 있다.", "* 한 칸은 이름 대신 '찾으면 연락 주세요 - 절규'라고 적혀 있다."],
	"i": ["* 아이맥이다. 화면 보호기에 '오늘 할 일: 1. 과제 2. 과제 3. 잠'이 떠 있다."],
	"Z": ["* 레이저 커팅기다. '트로텍'이라고 적힌 기계가 아크릴판에 무언가를 새기고 있다."],
	"j": ["* 화이트보드다. 반쯤 지워진 수식이 남아 있다. 지운 사람도 끝까지 못 푼 모양이다."],
	"=": [
		"* 벽이다. 누군가 연필로 작게 '여기서 졸면 안 됨'이라고 적어 놓았다.",
		"* 벽에 붙은 시간표다. 7교시 다음 칸에 '야자', 그 다음 칸에 '야자', 그 다음 칸에 '잠'.",
		"* 미색 페인트가 군데군데 벗겨져 있다. 개교 이후 몇 번이나 덧칠했을까.",
	],
}


func _run_entry(entry, arg) -> void:
	if entry is Array:
		main.say(entry)
	elif entry is Dictionary:
		if entry.has("event"):
			main.run_event(entry["event"], arg)
		elif entry.has("lines"):
			main.say(entry["lines"])


# ---------------------------------------------------------------- 그리기
## 지금 화면에 보이는 칸 범위 (큰 복도 맵에서 보이는 곳만 그린다)
func _vis() -> Rect2i:
	var center: Vector2 = cam.get_screen_center_position() if cam else Vector2(w, h) * TILE / 2.0
	var half: Vector2 = get_viewport_rect().size / (cam.zoom if cam else Vector2.ONE) / 2.0
	var x0 := clampi(int((center.x - half.x) / TILE) - 3, 0, w)
	var y0 := clampi(int((center.y - half.y) / TILE) - 3, 0, h)
	var x1 := clampi(int((center.x + half.x) / TILE) + 4, 0, w)
	var y1 := clampi(int((center.y + half.y) / TILE) + 4, 0, h)
	return Rect2i(x0, y0, x1 - x0, y1 - y0)


func _draw() -> void:
	var bg_cols := {"forest": Color(0.02, 0.05, 0.05), "bio": Color(0.05, 0.01, 0.06), "optics": Color(0.0, 0.0, 0.02), "server": Color(0.01, 0.02, 0.03)}
	# 학교 방의 바깥(벽 너머)은 새까맣게 두지 않고 건물 그늘색으로 둔다. 화면이 훨씬 덜 어둡다.
	draw_rect(Rect2(-1000, -1000, w * TILE + 2000, h * TILE + 2000), bg_cols.get(theme, P.SHADE_800))
	if data.get("sky", false):
		_draw_sky()
	var vr := _vis()
	if bg:
		_draw_bg(vr)
		_draw_labels()
		_draw_plates()
		return
	for ty in range(vr.position.y, vr.end.y):
		var row: String = grid[ty]
		for tx in range(vr.position.x, vr.end.x):
			var c := row[tx]
			var r := Rect2(tx * TILE, ty * TILE, TILE, TILE)
			if doors.has(c):
				var d: Dictionary = doors[c]
				if theme == "school":
					Tiles.draw_school_door(self, d, r, tx, ty, floor_style, door_blocked(d), t)
				else:
					Tiles.draw_exit(self, theme, r, tx, ty, t)
			else:
				Tiles.draw(self, theme, c, r, tx, ty, floor_style, t)
	if theme == "school":
		_draw_labels()
	_draw_plates()


## 미리 그린 복도 그림 + 움직이는 것만 (불 켜진 교실 문, 잠긴 계단 셔터, 세이브 별)
func _draw_bg(vr: Rect2i) -> void:
	var dst := Rect2(vr.position.x * TILE, vr.position.y * TILE - 64, vr.size.x * TILE, vr.size.y * TILE + 64)
	dst = dst.intersection(Rect2(Vector2(0, -bg_oy), bg.get_size()))
	draw_texture_rect_region(bg, dst, Rect2(dst.position + Vector2(0, bg_oy), dst.size))
	for ty in range(vr.position.y, vr.end.y):
		var row: String = grid[ty]
		for tx in range(vr.position.x, vr.end.x):
			var c := row[tx]
			var p := Vector2(tx * TILE, ty * TILE)
			if c == "*":
				Tiles.star(self, p + Vector2(16, 16), 8.0 + sin(t * 4.0) * 1.5, P.PILLAR_300, t)
			elif not doors.has(c) and not BAKED.contains(c):
				Tiles.skip_floor = true
				Tiles.draw(self, theme, c, Rect2(p, Vector2(TILE, TILE)), tx, ty, floor_style, t)
				Tiles.skip_floor = false
			elif doors.has(c):
				var d: Dictionary = doors[c]
				if d.get("style", "door") == "stairs" and door_blocked(d):
					# 계단 셔터 (내려와 있다)
					var sr := Rect2(p + Vector2(0, -26), Vector2(TILE, 58))
					draw_rect(sr, P.GRANITE_700)
					for i in 10:
						draw_line(sr.position + Vector2(0, i * 5.8 + 2), sr.position + Vector2(TILE, i * 5.8 + 2), P.INLAY_900, 1)
					draw_rect(Rect2(sr.position, Vector2(TILE, 3)), P.INLAY_900)
					if grid[ty][tx - 1] != c:
						var blink := 0.5 + 0.5 * sin(t * 4.0)
						draw_rect(Rect2(p + Vector2(26, -6), Vector2(8, 8)), Color(P.SIGNAL, 0.4 + 0.6 * blink))
				elif d.has("glow") and grid[ty][tx - 1] != c:
					# 불이 새는 교실: 문의 세로 유리창과 채광창이 빛난다
					var gc: Color = d["glow"]
					gc.a = 0.55 + 0.35 * sin(t * 3.0)
					draw_rect(Rect2(p + Vector2(8, -7), Vector2(4, 18)), gc)
					draw_rect(Rect2(p + Vector2(5, -23), Vector2(TILE - 7, 9)), Color(gc, gc.a * 0.6))


## 미리 그린 그림에서 키 큰 물건(기둥·자판기·화분)은 주인공이 그 뒤에 있을 때 주인공 위에 다시 그린다
func _draw_tall_over(ci: CanvasItem) -> void:
	# 배경 그림을 통째로 오려 얹으면 바닥 타일까지 주인공 위에 덮이므로, 물건만 있는 bg_over 를 쓴다
	if bg_over == null or player == null:
		return
	var pf: Vector2 = player.position
	var ptx := int(pf.x / TILE)
	var pty := int(pf.y / TILE)
	for ty in range(pty, mini(h, pty + 3)):
		for tx in range(maxi(0, ptx - 1), mini(w, ptx + 2)):
			var c: String = grid[ty][tx]
			if c in "JvpkLAQWmZG" and pf.y < ty * TILE + 18:
				var r := Rect2(tx * TILE + 2, ty * TILE - 58, TILE - 4, 58 + 26)
				ci.draw_texture_rect_region(bg_over, r, Rect2(r.position + Vector2(0, bg_oy), r.size))


## 옥상의 밤하늘 (방 데이터 "sky": true)
func _draw_sky() -> void:
	var r := Rect2(-1000, -1000, w * TILE + 2000, h * TILE + 2000)
	draw_rect(r, P.NIGHT_900)
	for i in 420:
		var x := float((i * 7919) % int(r.size.x)) + r.position.x
		var y := float((i * 104729) % int(r.size.y)) + r.position.y
		var tw := 0.45 + 0.4 * sin(t * (1.0 + float(i % 7) * 0.3) + i)
		var sz := 2.0 if i % 11 == 0 else 1.0
		draw_rect(Rect2(x, y, sz, sz), Color(P.PAPER, tw))
	# 은하수 띠
	for k in 60:
		var cxk := -200.0 + k * 28.0
		draw_circle(Vector2(cxk, -120.0 + k * 9.0), 46, Color(P.SKY_100, 0.025))
	draw_circle(Vector2(w * TILE - 120, -160), 26, P.PAPER)
	draw_circle(Vector2(w * TILE - 110, -166), 23, P.NIGHT_900)


## 방 데이터 "plates": [[x, y, "글자"], ...]  타일 위에 작은 명패 (S동 / A동 구분 등)
func _draw_plates() -> void:
	var f: Font = Game.font
	for pl in data.get("plates", []):
		var label: String = pl[2]
		var tw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS).x + 10
		var pr := Rect2(pl[0] * TILE + TILE / 2.0 - tw / 2.0, pl[1] * TILE + 4, tw, 17)
		draw_rect(pr, P.BLUE_500.darkened(0.5))
		draw_rect(pr, P.SKY_100, false, 1)
		draw_string(f, pr.position + Vector2(5, 13), label, HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, P.UI_INK)


func _draw_labels() -> void:
	var f: Font = Game.font
	var seen := {}
	var vr := _vis()
	for ty in range(vr.position.y, vr.end.y):
		var row: String = grid[ty]
		for tx in range(maxi(0, vr.position.x - 4), vr.end.x):
			var c := row[tx]
			if doors.has(c) and doors[c].has("label") and not seen.has(c):
				seen[c] = true
				var label: String = doors[c]["label"]
				var run := 1
				while tx + run < w and row[tx + run] == c:
					run += 1
				var tw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS).x + 8
				var cx := tx * TILE + run * TILE / 2.0
				var above: bool = doors[c].get("label_below", false) == false
				var py := (ty * TILE - (58.0 if bg else 15.0)) if above else ty * TILE + (TILE + 1.0 if not bg else 15.0)
				var pr := Rect2(cx - tw / 2.0, py, tw, 15)
				if theme == "school" and floor_style != "roof":
					# 학교 실 번호판 (사진): 남색 판 + 흰 글씨, 위쪽에 옅은 테
					draw_rect(Rect2(pr.position + Vector2(1, 1), pr.size), Color(0, 0, 0, 0.35))
					draw_rect(pr, Color("1f2f5c"))
					draw_rect(Rect2(pr.position, Vector2(pr.size.x, 2)), Color("3c5394"))
					draw_string(f, pr.position + Vector2(4, 12), label, HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, Color("f4f6fb"))
				else:
					draw_rect(pr, P.PAPER)
					draw_rect(pr, P.INLAY_900, false, 1)
					draw_string(f, pr.position + Vector2(4, 12), label, HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, P.UI_INK_DAY)
	# 칠판 글씨
	var board: String = data.get("board_text", "")
	if board != "":
		for ty in h:
			var row2: String = grid[ty]
			var start := row2.find("B")
			if start >= 0:
				var end := row2.rfind("B")
				draw_string(f, Vector2(start * TILE, ty * TILE + (-6 if bg else 19)), board, HORIZONTAL_ALIGNMENT_CENTER, (end - start + 1) * TILE, Game.FS, P.PAPER)


func draw_overhead(ci: CanvasItem) -> void:
	var f: Font = Game.font
	_draw_tall_over(ci)
	if theme == "forest":
		for ty in h:
			var row: String = grid[ty]
			for tx in w:
				Tiles.draw_forest_overhead(ci, row[tx], Rect2(tx * TILE, ty * TILE, TILE, TILE), tx, ty, t)
	# 공중에 떠다니는 것들
	var syms: Array = {"forest": ["∈", "⊂", "∩", "∪", "∴", "⇒", "∀", "∃"], "bio": ["A", "T", "G", "C", "○", "·"], "server": ["0", "1"]}.get(theme, [])
	for i in (14 if not syms.is_empty() else 0):
		var bx := float((i * 211) % (w * TILE))
		var by := float((i * 137) % (h * TILE))
		var p := Vector2(bx + sin(t * 0.4 + i) * 20.0, fposmod(by - t * (6.0 + i % 4), h * TILE))
		var a := 0.18 + 0.12 * sin(t * 1.5 + i * 2.0)
		ci.draw_string(f, p, syms[i % syms.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, Color(0.7, 1.0, 0.85, a))
	_draw_night(ci)
	_draw_darkness(ci)
	# 순찰의 시야
	for a2 in actors:
		if a2.info.has("patrol"):
			var eye: Vector2 = a2.position + Vector2(0, -12)
			var pts := PackedVector2Array([eye])
			var vis: float = a2.info["patrol"].get("vision", 120.0)
			for i in 9:
				pts.append(eye + a2.dir.rotated(-VISION_HALF + i * VISION_HALF / 4.0) * vis)
			ci.draw_colored_polygon(pts, Color(P.SKY_100, 0.2 + 0.06 * sin(t * 6.0)))
	_draw_interact_hint(ci)


## 상호작용할 수 있는 것 앞에 서 있으면 그 위에 [Z 말 걸기] 같은 작은 안내를 띄운다
var _hint_key := ""
var _hint_t := 0.0
func _draw_interact_hint(ci: CanvasItem) -> void:
	if player == null or not can_move():
		_hint_key = ""
		return
	var tg := interact_target(player.position, player.facing)
	if tg.is_empty():
		_hint_key = ""
		return
	var key := "%s|%s" % [tg.get("actor", "") if tg.has("actor") else "%d,%d" % [tg["tx"], tg["ty"]], tg["verb"]]
	if key != _hint_key:
		_hint_key = key
		_hint_t = t
	var age := t - _hint_t
	if age < 0.12:          # 잠깐 스쳐 지나갈 때는 띄우지 않는다
		return
	var f: Font = Game.font
	var cap := "Z"
	var verb: String = tg["verb"]
	var kw := ceilf(f.get_string_size(cap, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x / 2.0) * 2.0 + 10.0
	var vw := ceilf(f.get_string_size(verb, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x / 2.0) * 2.0
	var bw := kw + 6.0 + vw + 12.0
	var top: Vector2 = tg["top"]
	var bob := 2.0 if fmod(t, 1.0) < 0.5 else 0.0
	var x := roundf((top.x - bw / 2.0) / 2.0) * 2.0
	var y := roundf((top.y - 22.0 - bob) / 2.0) * 2.0
	var a := clampf((age - 0.12) / 0.12, 0.0, 1.0)
	var box := Rect2(x, y, bw, 22)
	ci.draw_rect(box.grow(2), Color(P.PAPER, a))
	ci.draw_rect(box, Color(P.NIGHT_950, 0.92 * a))
	# 아래로 꼬리 (2픽셀 격자)
	var cx := roundf(top.x / 2.0) * 2.0
	ci.draw_rect(Rect2(cx - 4, y + 24, 8, 2), Color(P.PAPER, a))
	ci.draw_rect(Rect2(cx - 2, y + 26, 4, 2), Color(P.PAPER, a))
	ci.draw_rect(Rect2(cx - 2, y + 22, 4, 2), Color(P.NIGHT_950, 0.92 * a))
	# 키 뚜껑 + 동사
	var kr := Rect2(x + 6, y + 3, kw, 16)
	ci.draw_rect(kr, Color(P.PILLAR_500, a))
	ci.draw_rect(Rect2(kr.position, kr.size - Vector2(0, 2)), Color(P.PILLAR_300, a))
	ci.draw_string(f, Vector2(kr.position.x + 5, y + 16), cap, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(P.NIGHT_950, a))
	ci.draw_string(f, Vector2(kr.end.x + 6, y + 16), verb, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(P.PAPER, a))


## 밤의 조명: 화면을 푸르스름하게 가라앉히고, 창문의 달빛·비상구·자판기·모니터 불빛을 얹는다.
## 방 데이터 "light": "night"(학교 기본) / "day"(아침) / "none"
func _draw_night(ci: CanvasItem) -> void:
	var mode: String = data.get("light", "night" if theme == "school" else "none")
	if mode == "none" or data.get("dark", 0.0) > 0.0:
		return
	var center: Vector2 = cam.get_screen_center_position()
	var view := Rect2(center - Vector2(330, 250), Vector2(660, 500))
	if mode == "day":
		ci.draw_rect(view, Color(P.PEACH_300, 0.08))
		var vd := _vis()
		for ty in range(vd.position.y, vd.end.y):
			var row: String = grid[ty]
			for tx in range(vd.position.x, vd.end.x):
				if row[tx] == "w":
					var o := Vector2(tx * TILE, ty * TILE + 20)
					ci.draw_colored_polygon(PackedVector2Array([o + Vector2(4, 0), o + Vector2(28, 0), o + Vector2(52, 70), o + Vector2(20, 70)]), Color(P.PILLAR_300.lightened(0.4), 0.13))
		return
	ci.draw_rect(view, Color(P.NIGHT_900, 0.18))
	var x0 := maxi(0, int(view.position.x / TILE) - 2)
	var x1 := mini(w, int(view.end.x / TILE) + 2)
	var vn := _vis()
	for ty in range(vn.position.y, vn.end.y):
		var row2: String = grid[ty]
		for tx in range(x0, x1):
			var c := row2[tx]
			var o2 := Vector2(tx * TILE, ty * TILE)
			match c:
				"w":
					ci.draw_colored_polygon(PackedVector2Array([o2 + Vector2(4, 20), o2 + Vector2(28, 20), o2 + Vector2(44, 84), o2 + Vector2(16, 84)]), Color(P.SKY_100, 0.16))
				"E":
					ci.draw_circle(o2 + Vector2(16, 10), 34, Color(P.BENCH_500.lightened(0.3), 0.12))
					ci.draw_circle(o2 + Vector2(16, 10), 16, Color(P.BENCH_500.lightened(0.3), 0.18))
				"v":
					ci.draw_circle(o2 + Vector2(16, 6), 40, Color(P.PEACH_300, 0.16))
				"c", "i":
					ci.draw_circle(o2 + Vector2(16, 0), 22, Color(P.SKY_100, 0.12))
				"*":
					ci.draw_circle(o2 + Vector2(16, 16), 26 + sin(t * 3.0) * 3.0, Color(P.PILLAR_300, 0.16))
				"Q":
					ci.draw_circle(o2 + Vector2(12, 4), 10, Color(P.BLUE_500, 0.18))
			if doors.has(c) and doors[c].has("glow"):
				var gc: Color = doors[c]["glow"]
				gc.a = 0.16 + 0.06 * sin(t * 3.0)
				ci.draw_circle(o2 + Vector2(16, 30), 30, gc)


## 어두운 방("dark": 반지름): 주인공 주변과 손전등 방향만 보인다
func _draw_darkness(ci: CanvasItem) -> void:
	var radius: float = data.get("dark", 0.0)
	if radius <= 0.0:
		return
	var center: Vector2 = cam.get_screen_center_position()
	var origin := (center - Vector2(320, 240)).snapped(Vector2(16, 16)) - Vector2(16, 16)
	var eye: Vector2 = player.position + Vector2(0, -16)
	var fdir: Vector2 = [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT][player.facing]
	for gy in 33:
		for gx in 43:
			var cell := origin + Vector2(gx * 16, gy * 16)
			var d := (cell + Vector2(8, 8)) - eye
			var dist := d.length()
			var reach := radius
			if absf(angle_difference(fdir.angle(), d.angle())) < 0.55:
				reach = radius * 2.6
			var a := clampf((dist - reach) / 48.0, 0.0, 0.93)
			if a > 0.02:
				ci.draw_rect(Rect2(cell, Vector2(16, 16)), Color(P.NIGHT_950, a))


const VISION_HALF := 0.5


## 순찰(patrol)이 주인공을 봤는가
func _check_patrols() -> void:
	if not can_move():
		return
	var c := tile_at_point(player.position - Vector2(0, 4))
	if c == "_":
		return        # 그늘에 숨어 있다
	for a in actors:
		if not a.info.has("patrol"):
			continue
		var eye: Vector2 = a.position + Vector2(0, -12)
		var d: Vector2 = (player.position + Vector2(0, -12)) - eye
		var vis: float = a.info["patrol"].get("vision", 120.0)
		if d.length() < vis and absf(angle_difference(a.dir.angle(), d.angle())) < VISION_HALF:
			main.run_event(a.info["patrol"].get("caught", "caught"), a.info)
			return
