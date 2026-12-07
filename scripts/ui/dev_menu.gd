extends Node2D
## 개발자 메뉴 (개발자 모드에서 필드에 있을 때 F1 또는 ` 키, 휴대폰은 '개발' 버튼)
##   - 자유 이동 (기본 켜짐): 모든 층 계단이 열리고 이야기 없이 바로 오르내린다. 인증이 필요한 문도 열린다
##   - 방으로 이동 / 챕터로 건너뛰기 / 아무 적과 전투
##   - 무적 · 빠르게 걷기 · 벽 통과 · 정보 표시 (켜고 끄기)
##   - HP 가득 + 레벨 업, 논리·감성 +5, 모든 인증, 여기서 저장
##   - 진행 단계: 이야기를 한 단계씩 고르거나 넘긴다 (scripts/ui/dev_steps.gd)
##   - 층으로 순간이동: 1~5층 복도(중앙 홀 계단 앞), 옥상 천문대, 기숙사
## 단축키: 필드에서 F4 = 다음 단계, F5 = 이전 단계, PageUp/F6 = 위층, PageDown/F7 = 아래층
##         이야기 중 F4 = 남은 대사 건너뛰기 (선택지는 지금 고른 것으로)
##         전투 중 F1(휴대폰 '개발') = 전투 개발 메뉴 (바로 이기기 / 바로 화해 / 도망 / 적 HP 1)
##                F2 = 지금 바로 살려 줄 수 있게, F3 = 적 HP 1, F4 = 전투 바로 끝내기(화해) (battle.gd 의 _dev_keys)
## 개발자 모드 자체는 타이틀 화면의 '개발자 모드' 또는 실행 인자 `-- dev` 로 켠다.
const P = preload("res://scripts/art/palette.gd")
const Rooms = preload("res://data/rooms.gd")
const Enemies = preload("res://scripts/battle/enemies.gd")
const Steps = preload("res://scripts/ui/dev_steps.gd")

## 챕터로 건너뛰기: [이름, 챕터 번호, 켜 둘 플래그(앞 챕터 것까지 누적), 방, 스폰]
const CHAPTERS := [
	["1장 집합과 명제의 방 (5층)", 1, [], "f5_hall", "start"],
	["2장 생명 실험실 (4층)", 2, ["met_namoji", "cert_math", "owl_done"], "f4_hall", "from_up"],
	["3장 단일광자 실험실 (3·2층)", 3, ["f4_intro", "cert_bio", "phage_done"], "f3_hall", "from_up"],
	["4장 기숙사 점호 (2층 데크)", 4, ["f3_intro", "f2_intro", "cert_phys", "lens_done"], "f2_hall", "from_phys"],
	["5장 천문대 (5층 옥상 계단)", 5, ["cert_dorm", "jut_done"], "f5_hall", "from_stairs"],
	["6장 서버실 · 교장실 (2층)", 6, ["ch5_started", "roof_intro", "cert_astro", "astro_done"], "f2_hall", "from_up"],
]

## 층으로 순간이동: [보이는 글자, 방, 칸(복도는 중앙 홀 계단 앞) 또는 null(그 방의 처음 자리)]
const FLOORS := [
	["1층 복도 (중앙 홀)", "f1_hall", Vector2i(84, 33)],
	["2층 복도 (중앙 홀)", "f2_hall", Vector2i(84, 33)],
	["3층 복도 (중앙 홀)", "f3_hall", Vector2i(84, 33)],
	["4층 복도 (중앙 홀)", "f4_hall", Vector2i(84, 33)],
	["5층 복도 (중앙 홀)", "f5_hall", Vector2i(84, 33)],
	["옥상 천문대", "roof", null],
	["기숙사", "dorm_hall", null],
]
const FLOOR_ORDER := ["f1_hall", "f2_hall", "f3_hall", "f4_hall", "f5_hall", "roof"]

var main: Node
var open := false
var page := "main"
var sel := 0
var top := 0
var note := ""
var open_frame := 0
var list: Array = []      # [[보이는 글자, 할 일], ...]

const ROWS := 12      # 아래 쪽수 줄과 겹치지 않게


func _ready() -> void:
	# 실행 인자 `-- room=f5_hall dev devmenu` 로 시작하면 개발자 메뉴가 열린 채로 시작한다 (화면 확인용)
	if Game.dev and OS.get_cmdline_user_args().has("devmenu"):
		await get_tree().create_timer(0.6).timeout
		Game.dev_info = true
		_open()


func _process(_delta: float) -> void:
	queue_redraw()
	if not open:
		var free: bool = Game.dev and main.world != null and not main.is_busy() and not main.dialogue.active \
				and not main.menu.open and main.battle_node == null and not main.minimap.blocking()
		if free and Input.is_action_just_pressed("dev"):
			_open()
		elif free and Input.is_action_just_pressed("dev_next"):
			goto_step(Steps.current() + 1)
		elif free and Input.is_action_just_pressed("dev_prev"):
			goto_step(Steps.current() - 1)
		elif free and Input.is_action_just_pressed("dev_up"):
			_floor_step(1)
		elif free and Input.is_action_just_pressed("dev_down"):
			_floor_step(-1)
		return
	if Engine.get_process_frames() == open_frame:
		return
	if Input.is_action_just_pressed("dev"):
		_close()
		return
	if Input.is_action_just_pressed("cancel") or Input.is_action_just_pressed("menu"):
		if page == "main":
			_close()
		else:
			_show("main")
		return
	var n := list.size()
	if Input.is_action_just_pressed("move_up"):
		sel = (sel - 1 + n) % n
		Snd.play("move")
	elif Input.is_action_just_pressed("move_down"):
		sel = (sel + 1) % n
		Snd.play("move")
	elif Input.is_action_just_pressed("move_left"):
		sel = maxi(0, sel - ROWS)
	elif Input.is_action_just_pressed("move_right"):
		sel = mini(n - 1, sel + ROWS)
	elif Input.is_action_just_pressed("confirm"):
		_pick(list[sel][1])
	top = clampi(top, sel - ROWS + 1, sel)


func _open() -> void:
	open = true
	open_frame = Engine.get_process_frames()
	note = ""
	_show("main")
	Snd.play("select")


func _close() -> void:
	open = false
	if main.world:
		main.world.cooldown = 0.2


func _onoff(v: bool) -> String:
	return "켜짐" if v else "꺼짐"


func _show(p: String) -> void:
	page = p
	sel = 0
	top = 0
	list = []
	match p:
		"main":
			list = [
				["자유 이동 (모든 층·문 열림): " + _onoff(Game.dev_open), "open"],
				["진행 단계... (지금: %d. %s)" % [Steps.current() + 1, Steps.STEPS[Steps.current()]["n"]], "page:steps"],
				["다음 단계로 넘기기  (F4)", "next"], ["이전 단계로 되돌리기  (F5)", "prev"],
				["층으로 순간이동...  (PgUp/PgDn)", "page:floors"],
				["방으로 이동...", "page:rooms"], ["챕터로 건너뛰기...", "page:chapters"], ["전투 시작...", "page:battles"],
				["무적: " + _onoff(Game.dev_god), "god"], ["빠르게 걷기: " + _onoff(Game.dev_fast), "fast"],
				["벽 통과: " + _onoff(Game.dev_noclip), "noclip"], ["정보 표시: " + _onoff(Game.dev_info), "info"],
				["HP 가득 + 레벨 업", "heal"], ["논리 +5", "logic"], ["감성 +5", "emotion"],
				["모든 과목 인증 받기", "certs"], ["여기서 저장", "save"], ["닫기", "close"],
			]
		"rooms":
			var all: Dictionary = Rooms.all_rooms()
			var ids: Array = all.keys()
			ids.sort()
			for id in ids:
				list.append(["%s  %s" % [id, all[id].get("name", "")], "room:" + id])
		"steps":
			var cur := Steps.current()
			for i in Steps.STEPS.size():
				var mark := "v " if Steps.is_done(i) else ("> " if i == cur else "  ")
				list.append(["%s%2d. %s" % [mark, i + 1, Steps.STEPS[i]["n"]], "step:%d" % i])
			sel = cur
			top = maxi(0, cur - ROWS / 2)
		"floors":
			for i in FLOORS.size():
				list.append([FLOORS[i][0], "floor:%d" % i])
		"chapters":
			for i in CHAPTERS.size():
				list.append([CHAPTERS[i][0], "chapter:%d" % i])
		"battles":
			var ids2: Array = Enemies.LIST.keys()
			ids2.sort()
			for id in ids2:
				list.append([id, "battle:" + id])


func _pick(what: String) -> void:
	Snd.play("select")
	if what.begins_with("page:"):
		_show(what.substr(5))
		return
	if what.begins_with("room:"):
		_close()
		main.goto_room(what.substr(5), "")
		return
	if what.begins_with("floor:"):
		_close()
		_goto_floor(int(what.substr(6)))
		return
	if what.begins_with("chapter:"):
		_close()
		_jump(int(what.substr(8)))
		return
	if what.begins_with("battle:"):
		_close()
		main.battle(what.substr(7))
		return
	match what:
		"open":
			Game.dev_open = not Game.dev_open
			if main.world:
				main.world.queue_redraw()
		"god":
			Game.dev_god = not Game.dev_god
		"fast":
			Game.dev_fast = not Game.dev_fast
		"noclip":
			Game.dev_noclip = not Game.dev_noclip
		"info":
			Game.dev_info = not Game.dev_info
		"heal":
			Game.lv += 1
			Game.max_hp += 4
			Game.hp = Game.max_hp
			note = "LV %d, HP %d / %d" % [Game.lv, Game.hp, Game.max_hp]
		"logic":
			Game.logic += 5
			note = "논리 %d" % Game.logic
		"emotion":
			Game.emotion += 5
			note = "감성 %d" % Game.emotion
		"certs":
			for f in ["cert_math", "cert_bio", "cert_phys", "cert_dorm", "cert_astro"]:
				Game.set_flag(f)
			if main.world:
				main.world.refresh_actors()
			note = "수학 · 생명 · 물리 · 점호 · 천문 인증을 받았다."
		"save":
			main.save_here()
			note = "저장했다: " + main.world.room_id
		"close":
			_close()
			return
	var keep := sel
	_show("main")
	sel = keep


## 진행 단계 i 로: 앞 단계는 끝난 것으로 하고 그 단계의 시작 위치로 간다
func goto_step(i: int) -> void:
	i = clampi(i, 0, Steps.STEPS.size() - 1)
	var s: Dictionary = Steps.STEPS[i]
	Steps.apply(i)
	Snd.play("select")
	if s.has("event"):
		main.busy += 1
		await main.fade_to(1.0, 0.22)
		await main.run_event(s["event"])
		main.busy -= 1
	else:
		var at: Array = s["at"]
		if at[1] is String:
			await main.goto_room(at[0], at[1])
		else:
			await main.goto_at(at[0], Vector2i(at[1][0], at[1][1]))
	if main.world:
		main.world.refresh_actors()
	main.toast("[개발] %d / %d  %s" % [i + 1, Steps.STEPS.size(), s["n"]])


## 층 i 로 순간이동 (FLOORS 순서)
func _goto_floor(i: int) -> void:
	var f: Array = FLOORS[i]
	if f[2] == null:
		await main.goto_room(f[1], "")
	else:
		await main.goto_at(f[1], f[2])
	main.toast("[개발] " + f[0])


## 지금 층에서 위(+1)/아래(-1) 층으로. 교실 안이면 그 교실이 있는 층을 기준으로 한다
func _floor_step(d: int) -> void:
	var id: String = main.world.room_id
	var cur := FLOOR_ORDER.find(id)
	if cur < 0:
		var m := RegEx.create_from_string("^[fsa](\\d)_").search(id)
		cur = int(m.get_string(1)) - 1 if m else 4
	var nxt := clampi(cur + d, 0, FLOOR_ORDER.size() - 1)
	if nxt == cur and FLOOR_ORDER.find(id) >= 0:
		Snd.play("wrong")
		return
	for i in FLOORS.size():
		if FLOORS[i][1] == FLOOR_ORDER[nxt]:
			_goto_floor(i)
			return


## 챕터 시작 지점으로: 앞 챕터의 인증·보스 플래그를 켜고 그 층 복도로 간다
func _jump(i: int) -> void:
	for k in i + 1:
		for f in CHAPTERS[k][2]:
			Game.set_flag(f)
	Game.chapter = CHAPTERS[i][1]
	Game.hp = Game.max_hp
	main.goto_room(CHAPTERS[i][3], CHAPTERS[i][4])


func _draw() -> void:
	if Game.dev and Game.dev_info and main.world and main.world.player and main.battle_node == null:
		_draw_info()
	if not open:
		return
	var f: Font = Game.font
	draw_rect(Rect2(0, 0, 640, 480), Color(P.UI_BG, 0.6))
	var r := Rect2(70, 36, 500, 408)
	draw_rect(r, P.UI_BG)
	draw_rect(r, P.UI_ACCENT_2, false, 3)
	var heading: String = {"main": "개발자 메뉴", "rooms": "방으로 이동", "chapters": "챕터로 건너뛰기", "battles": "전투 시작", "steps": "진행 단계 (v 끝남  > 지금)"}[page]
	draw_string(f, Vector2(r.position.x + 16, r.position.y + 28), heading, HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FL, P.UI_ACCENT_2)
	draw_string(f, Vector2(r.position.x + 16, r.position.y + 28), "F1 닫기  X 뒤로", HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 32, Game.FS, P.UI_MUTED)
	for i in range(top, mini(list.size(), top + ROWS)):
		var y := r.position.y + 62 + (i - top) * 26
		var me := i == sel
		if me:
			draw_rect(Rect2(r.position.x + 10, y - 18, r.size.x - 20, 24), Color(P.UI_ACCENT, 0.15))
			draw_string(f, Vector2(r.position.x + 16, y), "♥", HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, P.UI_SIGNAL)
		draw_string(f, Vector2(r.position.x + 36, y), list[i][0], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 50, Game.FS, P.UI_ACCENT if me else P.UI_INK)
	if list.size() > ROWS:
		draw_string(f, Vector2(r.position.x + 16, r.end.y - 30), "%d / %d   ←→ 한 쪽씩" % [sel + 1, list.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, P.UI_MUTED)
	if note != "":
		draw_string(f, Vector2(r.position.x + 16, r.end.y - 12), note, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 32, Game.FS, P.UI_ACCENT)


func _draw_info() -> void:
	var f: Font = Game.font
	var w: Node2D = main.world
	var p: Vector2 = w.player.position
	var lines := [
		"%s  (%s)" % [w.room_id, w.data.get("name", "")],
		"칸 %d, %d   픽셀 %d, %d" % [int(p.x / 32), int(p.y / 32), int(p.x), int(p.y)],
		"%d장  LV %d  HP %d/%d  논리 %d  감성 %d  플래그 %d개" % [Game.chapter, Game.lv, Game.hp, Game.max_hp, Game.logic, Game.emotion, Game.flags.size()],
		"%s%s%s  FPS %d" % ["무적 " if Game.dev_god else "", "빠름 " if Game.dev_fast else "", "벽통과 " if Game.dev_noclip else "", Engine.get_frames_per_second()],
	]
	var box := Rect2(4, 480 - 18 * lines.size() - 8, 400, 18 * lines.size() + 4)
	draw_rect(box, Color(P.NIGHT_950, 0.7))
	for i in lines.size():
		draw_string(f, Vector2(8, box.position.y + 15 + i * 18), lines[i], HORIZONTAL_ALIGNMENT_LEFT, 392, Game.FS, P.UI_INK)
