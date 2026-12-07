extends Node2D
## 오른쪽 위 미니맵: 학교 평면(5층 시설 안내도의 모양)에 지금 있는 층과 위치를 점으로 보여 준다.
##   아래쪽 긴 가로 복도 = S동, 서쪽 끝에서 비스듬히 내려가는 곳 = 수학 강의실 구역,
##   동쪽 세모 = 중앙 홀(아트리움), 중앙 홀에서 왼쪽 위로 뻗는 사선 = A동.
## 복도에서는 걷는 위치가 그대로 점이 되고, 교실 안에서는 그 교실 문 자리에 점이 찍힌다 ("where" 의 pos).
## 옥상·기숙사·운동장은 평면 대신 이름과 작은 그림으로 보여 준다.
## M 키(map_toggle)로 화면 전체 지도를 연다: 교실 번호·계단 자리가 보이고, ←→ 로 다른 층을 볼 수 있다.
## 전체 지도가 열려 있는 동안(big)은 주인공이 움직이지 않고 메뉴도 열리지 않는다 (blocking()).
##
## 지도 그림은 학교 시설안내도(1~5층)를 2배 픽셀로 옮긴 PNG 다:
##   art/map/floor_1f.png ~ floor_5f.png   큰 지도 (280×176 → 화면 560×352)
##   art/map/mini_1f.png  ~ mini_5f.png    작은 지도 (60×38 → 화면 120×76, 큰 지도와 같은 비율)
##   tools/make_map.py 가 old/docs/reference/classrooms-N.jpg 에서 만든다. Aseprite 로 직접 고쳐도 된다.
## 게임 속 복도는 실제 건물을 단순하게 편 모양이라, 걷는 위치(칸 좌표)를 지도 그림 위의 자리로
## 옮겨 주는 표(WINGS, ATRIUM)가 필요하다. 표의 그림 좌표는 REF_CROP 으로 자른 그림 기준이고,
## make_map.py 가 자르는 네모를 바꿔도 data/map_art.gd 의 crop 으로 알아서 옮겨 쓴다 (_ref).
const P = preload("res://scripts/art/palette.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")
const Section = preload("res://data/section.gd")
const Rooms = preload("res://data/rooms.gd")
const MapArt = preload("res://data/map_art.gd")

var main: Node
var t := 0.0
var big := false          # 전체 지도가 열려 있다
var view := 4             # 전체 지도에서 보고 있는 층 (Section.FLOORS 번호)
var open_frame := -1
var shut_frame := -1
var _doors := {}          # 복도 방 id -> 문 목록 (처음 볼 때 한 번 만든다)
var _tex := {}            # 그림 경로 -> Texture2D (없으면 null)
var _img := {}            # 작은 지도 경로 -> Image (위치 점을 건물 칸에 붙일 때 쓴다)

const PANEL := Rect2(482, 8, 150, 118)
const MAP_AREA := Rect2(497, 24, 120, 76)   # 작은 지도 그림 자리 (패널 안)
const MINI_ART := Vector2(60, 38)           # 작은 지도 그림의 크기 (그림 픽셀)
const BIG_PANEL := Rect2(16, 16, 608, 448)
const BIG_AREA := Rect2(40, 58, 560, 352)   # 큰 지도 그림 자리
const ART_SIZE := Vector2(280, 176)         # 큰 지도 그림의 크기 (그림 픽셀)
## 큰 지도의 구역 이름 [글자, 그림 x, 그림 y] (교실 번호와 겹치지 않는 빈자리)
const BIG_LABELS := [["S동", 222, 160], ["A동", 222, 52], ["수학", 58, 112], ["중앙 홀", 205, 82]]
## 서쪽 끝 구역 이름: 수학과 강의실은 5층에만 있다 (S512~S517). 1층은 입학관리부(학생 출입 금지), 2~4층은 그냥 S동 서쪽 교실
func _big_labels(floor_id: String) -> Array:
	var out: Array = []
	for lb in BIG_LABELS:
		if lb[0] == "수학" and floor_id == "1F":
			out.append(["입학관리부", lb[1], lb[2]])      # 1층 서쪽 끝: 학생 출입 금지
		elif lb[0] == "수학" and floor_id != "5F":
			out.append(["S동 서쪽", lb[1], lb[2]])
		else:
			out.append(lb)
	return out
## 게임 복도(칸 좌표)의 세 갈래 → 지도 그림(그림 픽셀) 위의 복도. [칸 시작, 칸 끝, 그림 시작, 그림 끝]
const WINGS := [
	[Vector2(26, 47.5), Vector2(74, 47.5), Vector2(86, 134), Vector2(163, 134)],     # S동 복도
	[Vector2(31, 3), Vector2(76, 31), Vector2(132, 62), Vector2(166, 92)],           # A동 사선 복도
	[Vector2(4, 63), Vector2(26, 47.5), Vector2(72, 168), Vector2(86, 136)],         # 수학 구역
]
## 중앙 홀: 칸 좌표의 네모 → 그림의 네모
const ATRIUM_TILE := Rect2(74, 29, 30, 19)
const ATRIUM_ART := Rect2(163, 92, 37, 44)
## 위 표(WINGS, ATRIUM_ART, BIG_LABELS)의 그림 좌표를 잰 때의 5층 자르기 네모 [x, y, w, h] (원본 안내도 픽셀)
const REF_CROP := [-65.8636, 163.0, 852.7273, 536.0]


func _process(delta: float) -> void:
	t += delta
	queue_redraw()
	if big:
		if not _can_open():
			_close()          # 이벤트·전투가 시작되면 그냥 닫는다
		elif Engine.get_process_frames() == open_frame:
			pass
		elif Input.is_action_just_pressed("map_toggle") or Input.is_action_just_pressed("cancel") \
				or Input.is_action_just_pressed("menu"):
			_close()
		elif Input.is_action_just_pressed("move_left") or Input.is_action_just_pressed("move_right"):
			var n := Section.FLOORS.size()
			view = (view + (1 if Input.is_action_just_pressed("move_right") else n - 1)) % n
			Snd.play("move")
	elif Input.is_action_just_pressed("map_toggle") and _can_open():
		big = true
		view = _floor_index(main.world.data.get("where", {}).get("floor", "?"))
		open_frame = Engine.get_process_frames()
		Snd.play("select")


func _close() -> void:
	big = false
	shut_frame = Engine.get_process_frames()
	if main.world:
		main.world.cooldown = 0.2


## 전체 지도가 열려 있거나 방금 닫힌 프레임이면 true (그 키 입력이 이동·메뉴로 새지 않게)
func blocking() -> bool:
	return big or Engine.get_process_frames() == shut_frame


func _can_open() -> bool:
	return _visible_now() and not main.is_busy() and not main.dialogue.active \
		and not main.menu.open and not main.dev_menu.open


func _visible_now() -> bool:
	if main == null or main.world == null or main.title != null or main.battle_node != null:
		return false
	if not main.world.visible:
		return false
	return true


## 층 id -> Section.FLOORS 번호. 옥상은 5층, 기숙사는 (연결 데크가 있는) 2층, 바깥은 1층 평면에 점을 찍는다.
func _floor_index(fl_id: String) -> int:
	for i in Section.FLOORS.size():
		if Section.FLOORS[i]["id"] == fl_id:
			return i
	match fl_id:
		"DORM":
			return 1
		"OUT":
			return 0
	return 4


## REF_CROP 기준 그림 좌표 -> 지금 지도 그림(data/map_art.gd 의 5층 crop) 의 그림 좌표
func _ref(v: Vector2) -> Vector2:
	var cur: Array = MapArt.FLOORS.get("5F", {}).get("crop", REF_CROP)
	var src := Vector2(REF_CROP[0], REF_CROP[1]) + v * (REF_CROP[2] / ART_SIZE.x)
	return (src - Vector2(cur[0], cur[1])) * (ART_SIZE.x / cur[2])


## 복도 맵의 칸 좌표 -> 지도 그림 위의 자리 (그림 픽셀)
func _to_art(tile: Vector2) -> Vector2:
	if ATRIUM_TILE.has_point(tile):
		var uv := (tile - ATRIUM_TILE.position) / ATRIUM_TILE.size
		return _ref(ATRIUM_ART.position + uv * ATRIUM_ART.size)
	var best := Vector2.ZERO
	var best_d := INF
	for w in WINGS:
		var a: Vector2 = w[0]
		var ab: Vector2 = w[1] - a
		var u := clampf((tile - a).dot(ab) / ab.length_squared(), -0.08, 1.08)
		var off := tile - (a + ab * u)                 # 복도 가운데 선에서 벗어난 만큼 (칸)
		if off.length() < best_d:
			best_d = off.length()
			var a2: Vector2 = _ref(w[2])
			var ab2: Vector2 = _ref(w[3]) - a2
			var k := ab2.length() / ab.length()          # 그림 픽셀 / 칸
			var side := off.dot(ab.orthogonal().normalized())
			best = a2 + ab2 * u + ab2.orthogonal().normalized() * clampf(side * k, -6.0, 6.0)
	return best


## 큰 지도 그림 1픽셀이 화면에서 차지하는 크기 (작은 지도는 가로·세로를 따로 줄인 비율)
func _art_scale(area: Rect2) -> Vector2:
	return Vector2(2.0, 2.0) if area == BIG_AREA else 2.0 * MINI_ART / ART_SIZE


## 그림 픽셀 좌표 -> 화면 좌표
func _art_to_screen(art: Vector2, area: Rect2 = MAP_AREA) -> Vector2:
	return area.position + art * _art_scale(area)


## 복도 맵의 칸 좌표 -> 미니맵 화면 좌표
func _to_mini(tile: Vector2, area: Rect2 = MAP_AREA) -> Vector2:
	return _art_to_screen(_to_art(tile), area)


## 지금 위치의 칸 좌표 (평면 위에 없으면 (-1, -1))
func _dot_tile(fl_id: String, tile: Vector2) -> Vector2:
	if fl_id.ends_with("F"):
		return tile
	match fl_id:
		"R":
			return Vector2(82, 31)       # 중앙 홀 위 옥상 계단 자리
		"DORM":
			return Vector2(30, 4)        # A동 끝의 기숙사 연결 데크 너머
		"OUT":
			return Vector2(89, 52)       # 정문 현관 바깥
	return Vector2(-1, -1)


func _draw() -> void:
	if not _visible_now() or (main.menu.open and not big):     # C 메뉴 띠 뒤로 비치지 않게
		return
	var sp: Vector2 = main.world.player.get_global_transform_with_canvas().origin if main.world.player else Vector2.ZERO
	var f: Font = Game.font
	var th: Dictionary = UI.BOX
	var wd: Dictionary = main.world.data.get("where", {})
	var fl_id: String = wd.get("floor", "?")
	var tile := Vector2(-1, -1)
	if wd.get("hall", false) and main.world.player:
		tile = main.world.player.position / 32.0
	elif wd.has("pos"):
		tile = Vector2(wd["pos"][0] + 0.5, wd["pos"][1] + 0.5)
	if big:
		modulate.a = 1.0
		_draw_big(fl_id, tile, wd.get("hall", false))
		return
	modulate.a = 0.3 if PANEL.grow(24).has_point(sp) else 1.0
	# 작은 지도 창
	UI.panel(self, PANEL, th, null, true, 2.0)
	var on_plan := fl_id.ends_with("F")
	_draw_plan(Section.FLOORS[_floor_index(fl_id)]["id"], on_plan, MAP_AREA)
	# 층 표시 (1F~5F 다섯 칸, 지금 층이 노랗게)
	for i in Section.FLOORS.size():
		var id: String = Section.FLOORS[i]["id"]
		var r := Rect2(PANEL.position.x + 18 + i * 14, PANEL.position.y + 4, 14, 14)
		_floor_cell(r, id[0], id == fl_id, th)
	# 옥상 · 기숙사 · 바깥: 그곳에 있을 때만 층 칸 옆에 이름을 통째로 (예전 '옥기바' 한 글자 칸 대신)
	var extra := {"R": "옥상", "DORM": "기숙사", "OUT": "바깥"}
	if extra.has(fl_id):
		var word: String = extra[fl_id]
		var ww := ceilf(f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS).x / 2.0) * 2.0 + 8.0
		var er := Rect2(PANEL.position.x + 92, PANEL.position.y + 4, ww, 14)
		draw_rect(er, th["accent"])
		draw_string(f, er.position + Vector2(4, 12), word, HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, th["on_accent"])
	draw_rect(Rect2(PANEL.position.x + 6, PANEL.position.y + 20, PANEL.size.x - 12, 2), th["line"])
	# 현재 위치 점
	var dt := _dot_tile(fl_id, tile)
	if dt.x >= 0:
		_draw_dot(_snap_to_plan(Section.FLOORS[_floor_index(fl_id)]["id"], _to_mini(dt)), 4.0)
	draw_rect(Rect2(PANEL.position.x + 6, PANEL.end.y - 20, PANEL.size.x - 12, 2), th["line"])
	draw_string(f, Vector2(PANEL.position.x + 8, PANEL.end.y - 5), _where_text(fl_id, tile, wd.get("hall", false)), HORIZONTAL_ALIGNMENT_LEFT, PANEL.size.x - 14, Game.FS, th["ink"])


## 층 칸 하나: 지금 있는 곳은 노란 칸에 진한 글자
func _floor_cell(r: Rect2, label: String, me: bool, th: Dictionary) -> void:
	if me:
		draw_rect(r, th["accent"])
	draw_string(Game.font, r.position + Vector2(1, 12), label, HORIZONTAL_ALIGNMENT_CENTER, 12, Game.FS, th["on_accent"] if me else th["edge"])


## 지금 위치: 빨간 네모가 깜빡인다 (도트 느낌이 나게 원 대신 네모)
func _draw_dot(p: Vector2, r: float) -> void:
	var q := (p / 2.0).round() * 2.0
	var on := int(t * 3.0) % 2 == 0
	var k := r + (2.0 if on else 0.0)
	draw_rect(Rect2(q - Vector2(k, k), Vector2(k, k) * 2.0), P.NIGHT_950)
	draw_rect(Rect2(q - Vector2(k - 2, k - 2), Vector2(k - 2, k - 2) * 2.0), P.UI_SIGNAL)
	draw_rect(Rect2(q - Vector2(k - 2, k - 2), Vector2(2, 2)), Color(P.PAPER, 0.8))


## 작은 지도에서 점이 건물 밖(투명한 칸)에 떨어지면 가장 가까운 건물 칸으로 옮긴다.
## (게임 복도는 실제 건물을 단순하게 편 모양이라, 작은 지도에서는 점이 가장자리 밖으로 한두 칸 나갈 수 있다)
func _snap_to_plan(floor_id: String, p: Vector2) -> Vector2:
	var path: String = MapArt.FLOORS.get(floor_id, {}).get("mini", "")
	if not _img.has(path):
		var tex: Texture2D = load(path) if path != "" and ResourceLoader.exists(path) else null
		_img[path] = tex.get_image() if tex != null else null
	var img: Image = _img[path]
	if img == null:
		return p
	var c := Vector2i(((p - MAP_AREA.position) / 2.0).floor())
	var best := c
	var bd := 99
	for dy in range(-4, 5):
		for dx in range(-4, 5):
			var q := c + Vector2i(dx, dy)
			if q.x < 0 or q.y < 0 or q.x >= img.get_width() or q.y >= img.get_height():
				continue
			if img.get_pixelv(q).a > 0.5 and absi(dx) + absi(dy) < bd:
				bd = absi(dx) + absi(dy)
				best = q
	if bd == 0 or bd == 99:
		return p
	return MAP_AREA.position + Vector2(best) * 2.0 + Vector2(1, 1)


## 그 층의 지도 그림을 그린다. 평면이 없는 곳(옥상 등)에서는 흐리게.
func _draw_plan(floor_id: String, active: bool, area: Rect2) -> void:
	var info: Dictionary = MapArt.FLOORS.get(floor_id, {})
	var path: String = info.get("big" if area == BIG_AREA else "mini", "")
	if not _tex.has(path):
		_tex[path] = load(path) if path != "" and ResourceLoader.exists(path) else null
	var tex: Texture2D = _tex[path]
	if tex != null:
		draw_texture_rect(tex, Rect2(area.position, tex.get_size() * 2.0), false, Color(1, 1, 1, 1.0 if active else 0.35))


# ---------------------------------------------------------------- 전체 지도 (M)
func _draw_big(fl_id: String, tile: Vector2, hall: bool) -> void:
	var f: Font = Game.font
	var fs: int = Game.FS
	var th: Dictionary = UI.BOX
	draw_rect(Rect2(Vector2.ZERO, Vector2(640, 480)), Color(P.NIGHT_950, 0.6))
	UI.panel(self, BIG_PANEL, th)
	var here := _floor_index(fl_id)
	var vid: String = Section.FLOORS[view]["id"]
	# 제목과 층 칸 (지금 있는 층 = 노란 칸, 보고 있는 층 = 진한 테두리)
	var head := UI.tab(self, BIG_PANEL.position + Vector2(14, -6), "학교 지도", P.VIOLET_500, P.PAPER, th, fs * 2)
	draw_string(f, Vector2(head.end.x + 12, BIG_PANEL.position.y + 30), "%s층" % vid[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs * 2, th["ink"])
	for i in Section.FLOORS.size():
		var id: String = Section.FLOORS[i]["id"]
		var r := Rect2(BIG_PANEL.end.x - 14 - (Section.FLOORS.size() - i) * 36, BIG_PANEL.position.y + 10, 32, 22)
		var me := i == here and fl_id.ends_with("F")
		if i == view:
			UI.chip(self, r, th["ink"])
			UI.chip(self, r.grow(-2), th["accent"] if me else th["panel"])
		else:
			UI.chip(self, r, th["accent"] if me else th["panel2"])
		draw_string(f, r.position + Vector2(0, 16), id, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, th["on_accent"] if me else (th["ink"] if i == view else th["muted"]))
	draw_rect(Rect2(BIG_PANEL.position.x + 10, BIG_AREA.position.y - 10, BIG_PANEL.size.x - 20, 2), th["line"])

	var hall_id: String = Section.FLOORS[view]["hall"]
	_draw_plan(vid, true, BIG_AREA)
	var doors := _hall_doors(hall_id)
	_layout_labels(doors)          # 잠긴 곳은 이야기 진행에 따라 바뀌므로 볼 때마다 자리를 다시 잡는다
	for d in doors:
		var p := (_to_mini(d["pos"], BIG_AREA) / 2.0).round() * 2.0
		var col: Color = th["accent2"] if d["stairs"] else (th["edge"] if _locked(d["info"]) else th["ink"])
		if d["stairs"]:
			draw_rect(Rect2(p - Vector2(6, 6), Vector2(12, 12)), th["panel"])
			draw_rect(Rect2(p - Vector2(4, 4), Vector2(8, 8)), col)
		else:
			# 잠긴 문은 어두운 칸 대신 흐린 선색 (검은 점이 지도에 구멍처럼 보이지 않게)
			draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), th["edge"] if _locked(d["info"]) else th["ink"])
		# 방이 색으로 보이므로 번호는 들어갈 수 있는 곳과 계단에만 단다 (잠긴 곳까지 달면 글자가 지도를 덮는다)
		if not d.has("rect") or (_locked(d["info"]) and not d["stairs"]):
			continue
		var r: Rect2 = d["rect"]
		# 글자가 문에서 멀리 밀려났으면 가는 선으로 잇는다
		var q := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
		if q.distance_to(p) > 10.0:      # 2px 굵기로 세로 → 가로 (사선을 쓰지 않는다)
			q = (q / 2.0).round() * 2.0
			draw_rect(Rect2(p.x - 1, minf(p.y, q.y), 2, absf(q.y - p.y)), th["edge"])
			draw_rect(Rect2(minf(p.x, q.x) - 1, q.y - 1, absf(q.x - p.x) + 2, 2), th["edge"])
		var back := Rect2(((r.position - Vector2(2, 2)) / 2.0).round() * 2.0, ((r.size + Vector2(4, 4)) / 2.0).ceil() * 2.0)
		draw_rect(back.grow(2), col)
		draw_rect(back, th["panel"])
		draw_string(f, r.position + Vector2(0, 11), d["short"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	# 구역 이름
	for lb in _big_labels(vid):
		var r2 := _label_rect(lb[0], _art_to_screen(_ref(Vector2(lb[1], lb[2])), BIG_AREA), Vector2.ZERO)
		draw_string(f, r2.position + Vector2(0, 11), lb[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, th["accent_text"])

	# 지금 위치
	var near := ""
	if view == here:
		var dt := _dot_tile(fl_id, tile)
		if dt.x >= 0:
			_draw_dot(_to_mini(dt, BIG_AREA), 6.0)
		if fl_id.ends_with("F") and tile.x >= 0:
			near = _near_door(doors, tile, 3.5 if hall else 1.5)
	var line := "지금: " + _where_text(fl_id, tile, hall)
	if near != "":
		line += "  ·  %s %s" % [near, "앞" if hall else ""]
	if view != here:
		line = "%s층을 보는 중  (지금: %s)" % [vid[0], _where_text(fl_id, tile, hall)]
	var fy := BIG_PANEL.end.y - 30
	draw_rect(Rect2(BIG_PANEL.position.x + 10, fy - 18, BIG_PANEL.size.x - 20, 2), th["line"])
	draw_string(f, Vector2(BIG_PANEL.position.x + 14, fy), line.strip_edges(), HORIZONTAL_ALIGNMENT_LEFT, BIG_PANEL.size.x - 28, fs, th["ink"])
	draw_string(f, Vector2(BIG_PANEL.position.x + 28, fy + 18), "계단   번호 = 들어갈 수 있는 곳", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, th["muted"])
	draw_rect(Rect2(BIG_PANEL.position.x + 14, fy + 8, 8, 8), th["accent2"])
	var kx := BIG_PANEL.end.x - 236
	UI.keys(self, Vector2(kx, fy + 18), [["← →", "다른 층"], ["M", "닫기"], ["X", "닫기"]], th)


func _locked(info: Dictionary) -> bool:
	if info.get("locked", false):
		return true
	return info.has("need_flag") and not Game.flag(info["need_flag"])


## 가장 가까운 문의 이름 (dist 칸 안에 없으면 "")
func _near_door(doors: Array, tile: Vector2, dist: float) -> String:
	var best := ""
	var bd := dist
	for d in doors:
		var dd: float = (d["pos"] as Vector2).distance_to(tile)
		if dd < bd:
			bd = dd
			best = d["label"]
	return best


## 복도 방 데이터의 지도에서 이름표가 있는 문을 찾아 [{pos, dir, label, short, stairs, info, show}] 로 만든다.
##   pos = 문 칸들의 가운데 (칸 좌표), dir = 복도 바닥에서 문 쪽으로 향하는 방향 (글자를 그쪽에 놓는다)
func _hall_doors(hall_id: String) -> Array:
	if _doors.has(hall_id):
		return _doors[hall_id]
	var room: Dictionary = Rooms.get_room(hall_id)
	var info_of: Dictionary = room.get("doors", {})
	var rows: Array = room.get("map", [])
	var groups: Array = []
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			if not info_of.has(ch) or not info_of[ch].has("label"):
				continue
			var g: Dictionary = {}
			for h in groups:
				var last: Vector2i = h["last"]
				if h["ch"] == ch and absi(last.x - x) <= 2 and absi(last.y - y) <= 2:
					g = h
					break
			if g.is_empty():
				g = {"ch": ch, "cells": []}
				groups.append(g)
			g["cells"].append(Vector2i(x, y))
			g["last"] = Vector2i(x, y)
	var out: Array = []
	for g in groups:
		var info: Dictionary = info_of[g["ch"]]
		var sum := Vector2.ZERO
		var away := Vector2.ZERO
		for cell in g["cells"]:
			sum += Vector2(cell) + Vector2(0.5, 0.5)
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					if _cell(rows, cell.x + dx, cell.y + dy) == ".":
						away -= Vector2(dx, dy)
		var pos: Vector2 = sum / float(g["cells"].size())
		var short := _short_label(info)
		# 같은 글자가 바로 옆에 또 있으면 (남녀 화장실 등) 글자는 한 번만
		var show := true
		for o in out:
			if o["short"] == short and (o["pos"] as Vector2).distance_to(pos) < 6.0:
				show = false
				break
		out.append({
			"pos": pos,
			"dir": away.normalized() if away.length() > 0.1 else Vector2.DOWN,
			"label": info["label"],
			"short": short,
			"stairs": info.get("style", "") == "stairs",
			"info": info,
			"show": show,
		})
	_doors[hall_id] = out
	return out


## 큰 지도에서 글자 자리("rect")를 정한다: 문에서 방 쪽으로 비켜 놓고,
## 이미 놓은 글자(구역 이름 포함)와 겹치면 같은 방향으로 한 줄씩 더 민다.
func _layout_labels(doors: Array) -> void:
	var placed: Array = []
	for lb in _big_labels(Section.FLOORS[view]["id"]):
		placed.append(_label_rect(lb[0], _art_to_screen(_ref(Vector2(lb[1], lb[2])), BIG_AREA), Vector2.ZERO))
	for d in doors:
		d.erase("rect")
		if not d["show"] or (_locked(d["info"]) and not d["stairs"]):
			continue
		var p := _to_mini(d["pos"], BIG_AREA)
		# 문이 난 방향도 지도 그림의 방향으로 옮긴다 (사선 복도는 그림에서 기울기가 다르다)
		var dir: Vector2 = (_to_mini(d["pos"] + d["dir"] * 2.0, BIG_AREA) - p).normalized()
		if dir == Vector2.ZERO:
			dir = d["dir"]
		var r := Rect2()
		for k in 4:
			r = _label_rect(d["short"], p + dir * (16.0 + 18.0 * k), dir)
			var hit := false
			for o in placed:
				if (o as Rect2).grow(5.0).intersects(r):
					hit = true
					break
			if not hit:
				break
		placed.append(r)
		d["rect"] = r


## 글자 상자: anchor 에서 dir 쪽으로 붙는다 (dir 이 0 이면 anchor 가 가운데)
func _label_rect(text: String, anchor: Vector2, dir: Vector2) -> Rect2:
	var tw := Game.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS).x
	var c := anchor + Vector2(dir.x * tw / 2.0, dir.y * 6.0)
	var x := clampf(c.x - tw / 2.0, BIG_PANEL.position.x + 6, BIG_PANEL.end.x - 6 - tw)
	return Rect2(x, c.y - 6.0, tw, 12.0)


static func _cell(rows: Array, x: int, y: int) -> String:
	if y < 0 or y >= rows.size():
		return "#"
	var r: String = rows[y]
	if x < 0 or x >= r.length():
		return "#"
	return r[x]


## 지도에 적을 짧은 이름: "S503 지구과학실험실1" -> "S503", "↓ 4층" -> "↓4층", 화장실 -> "WC"
static func _short_label(info: Dictionary) -> String:
	var label: String = info["label"]
	if info.get("style", "") == "stairs":
		return label.replace(" ", "")
	var first := label.split(" ")[0]
	if first.length() >= 2 and "ASM".contains(first[0]) and first[1].is_valid_int():
		return first
	if label.contains("화장실"):
		return "WC"
	return first


func _where_text(fl_id: String, tile: Vector2, hall: bool) -> String:
	match fl_id:
		"R":
			return "옥상 · 천문대"
		"DORM":
			return "기숙사"
		"OUT":
			return "운동장 · 바깥"
		"?":
			return ""
	var part := "S동"
	if tile.x >= 74 and tile.y <= 46:
		part = "중앙 홀"
	elif tile.y < 45:
		part = "A동"
	elif tile.x < 27 and tile.y > 48:
		part = "수학 구역" if fl_id == "5F" else ("입학관리부 앞" if fl_id == "1F" else "S동 서쪽")
	return "%s %s%s" % [fl_id, part, "" if hall else " (안)"]
