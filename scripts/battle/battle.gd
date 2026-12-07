extends Node2D
## 전투 화면: 언더테일식 턴 메뉴 + 동방식 탄막 회피.
## 적마다 다른 부분(대사, 행동, 탄막)은 scripts/battle/enemies/*.gd 에 있다.
##
## 한 턴의 흐름:  메뉴(계속 전투/대화/아이템/화해) → 적의 말풍선 → 패턴(탄막을 피하면서 Z 로 쏜다) → 다시 메뉴
## 패턴은 적의 HP 한 칸을 다 깎거나, 정해진 시간을 버티면 끝난다. 그러면 메뉴에서 다음 행동을 고른다.
##
## 화면 배치 (시안: '전투 화면 UI 시안'):  왼쪽 칸 = 적 초상화·이름·HP / 가운데 = 탄막 전장 / 오른쪽 칸 = 내 초상화·스탯·대사 칸·행동 단추
## 그림은 art/battle_ui/ 의 PNG 를 쓴다 (원본은 같은 이름의 .aseprite).
## 화면 비율을 바꾸려면 아래 SCREEN_W / SCREEN_H / SIDE_W 만 고치면 나머지 자리가 따라온다.
##
## 이 노드는 가운데 전장만 그린다. 전장은 절반 해상도(150×240)로 그려서 2배로 키운다:
## 탄·적·하트·효과가 모두 '그림 1픽셀 = 화면 2×2' 격자에 맞는다 (docs/RESTRUCTURE.md 5장).
## 좌표는 예전과 같은 화면 좌표(640×480)를 그대로 쓴다. 줄이는 것은 mount() 가 만든 SubViewport 가 한다.
## 양옆 칸·말풍선·글자는 scripts/battle/battle_hud.gd 가 그 위에 1배로 그린다.
const P = preload("res://scripts/art/palette.gd")
const Kit = preload("res://scripts/ui/ui_kit.gd")

signal finished(result: String)     # "spared" / "killed" / "fled"
signal step(value)
signal intro_done                   # 시작 연출이 끝나 필드를 가려도 될 때

const Art = preload("res://scripts/art/art.gd")
const FxSheet = preload("res://scripts/art/fx_sheet.gd")
const Bullet = preload("res://scripts/battle/bullet.gd")
const Laser = preload("res://scripts/battle/laser.gd")
const Items = preload("res://data/items.gd")
const Enemies = preload("res://scripts/battle/enemies.gd")

const SCREEN_W := 640.0
const SCREEN_H := 480.0
const SIDE_W := 170.0                 # 양옆 정보 칸의 너비
const RIGHT_X := SCREEN_W - SIDE_W    # 오른쪽 칸이 시작하는 곳
const FIELD := Rect2(SIDE_W, 0.0, SCREEN_W - SIDE_W * 2.0, SCREEN_H)   # 가운데 탄막 전장
const PORTRAIT := 128.0               # 초상화 한 변
const DIALOG := Rect2(RIGHT_X + 6.0, 236.0, SIDE_W - 12.0, 172.0)      # 오른쪽 칸의 대사 칸
const DIALOG_W := SIDE_W - 12.0 - 16.0
const DIALOG_LINES := 10
const DEFAULT_ATTACK_BOX := FIELD     # 하트가 움직이는 범위. 적이 b.attack_box 로 줄일 수 있다
const ENEMY_SCALE := 0.6              # 그림 파일이 없는 적(코드로 그린 적)을 전장에 놓을 때의 배율
const ART := "res://art/battle_ui/"
const ART_PX2 := "res://art/battle_ui/px2/"   # 2배 픽셀 원본. 같은 이름이 여기 있으면 이것을 2배로 그린다
const NO_SPIN := ["bullet_round", "bullet_danger"]   # 날아가는 방향으로 돌리지 않는 동그란 탄 그림
const BUTTONS := ["계속 전투", "대화", "아이템", "화해"]
const ICONS := ["icon_fight", "icon_talk", "icon_item", "icon_mercy"]
const SOUL_SPEED := 165.0
const SOUL_FOCUS_SPEED := 65.0    # Shift 를 누르고 있을 때
const SOUL_R := 2.5               # 실제 피격 판정 (하트 그림보다 훨씬 작다)
const GRAZE_GAIN := 4.0           # 스칠 때마다 차는 집중 게이지
const BOMB_COST := 50.0           # 폭탄에 드는 게이지
const SHOT_GAP := 0.1             # Z 를 누르고 있을 때 탄이 나가는 간격(초)
const SHOT_SPEED := 520.0
const SHOT_POWER := 0.03          # 탄 한 발의 피해 = (공격력 - 적 방어) × 이 값. 1초 내내 맞히면 그 10배
const ENEMY_HIT := Vector2(24, 34)   # 내 탄이 적에게 맞는 범위 (적 위치에서 좌우·위아래)
const MOB_RATE := 1.4             # 보스가 아닌 적(잡몹)은 탄 묶음이 이만큼 더 자주 나온다 (난이도 배율에 더 곱한다)
const EXTRA_KINDS := 5            # 추가 패턴의 종류 수 (_extra_patterns)
# 탄막 보상: 버티고 스치는 실력이 HP 막대 말고도 보상으로 돌아오게 한다
const CANCEL_GAIN := 0.5          # 패턴이 끝날 때 화면에 남은 탄 하나가 집중 게이지로 바뀌는 양
const CANCEL_MAX := 20.0          # 탄 소거로 한 번에 차는 게이지의 최대
const NO_MISS_GAIN := 12.0        # 한 패턴을 한 번도 안 맞고 버티면 차는 게이지
const PERFECT_EXP := 0.5          # 전투 내내 한 번도 안 맞으면 EXP 를 이만큼 더 준다 (비율)

# 시작 연출: 필드가 보이는 채로 양옆 칸이 밖에서 밀려 들어오고, 가운데 전장이 서서히 덮인다.
const INTRO_SLIDE := 0.45         # 양옆 칸이 들어오는 시간
const INTRO_SETTLE := 0.3         # 다 들어온 뒤 잠깐 멈추는 시간

var main: Node
var enemy_id := ""
var enemy
var intro_from := Rect2()      # 필드에서 바로 시작할 때 main 이 넣어 준다. 비어 있으면 연출 없이 시작
var intro_k := 1.0             # 시작 연출 진행 (0 = 칸이 화면 밖, 1 = 제자리)

var mode := ""
var mode_t := 0.0
var input_frame := 0
var t := 0.0
var turn := 0

var box := FIELD
var attack_box := DEFAULT_ATTACK_BOX
var enemy_pos := Vector2(SCREEN_W / 2.0, 58)
var shake := 0.0
var flash := 0.0
var enemy_alpha := 1.0
var screen_shake := 0.0
var particles: Array = []
var effects: Array = []          # 시트 효과 (FxSheet): {"id", "pos", "t", "len", "scale"}
var bubble := ""

var btn := 0
var flavor := ""
var flavor_wrapped := ""
var flavor_shown := 0.0

var list_opts: Array = []
var list_yellow: Array = []
var list_sel := 0
var list_cancel := true

var text_lines: Array = []
var text_idx := 0
var text_cur := ""
var text_shown := 0.0

var shots: Array = []          # 내가 쏜 탄의 위치들
var shot_cd := 0.0
var shot_side := 1.0
var dmg_acc := 0.0             # 아직 HP 1 이 안 된 피해
var dealt := 0                 # 이번 패턴에서 준 피해
var seg_floor := 0             # 적 HP 가 여기까지 내려가면 이번 패턴이 끝난다
var sway_t := 0.0
var extra_t: Array = [0.0, 0.0, 0.0]   # 추가 패턴(난이도 보통·어려움·탄막 지옥)마다의 타이머
var extra_spin := 0.0
var dmg_label := ""
var skip_t := 0.0             # Ctrl 빨리 넘기기 타이머
var dmg_timer := 0.0

var soul := Vector2(SCREEN_W / 2.0, 360)
var soul_moving := false
var invuln := 0.0
var gauge := 0.0
var graze_total := 0
var bullets: Array = []
var attack_t := 0.0
var attack_len := 7.0
var note := ""
var bomb_flash := 0.0
var items_backup: Array = []
var lasers: Array = []
var pending: Array = []        # 탄 목록을 도는 중에 새로 생긴 탄
var iterating := false
var dark := 0.0                # 0 보다 크면 어둠 속 전투 (보이는 반지름)
var look_dir := Vector2.UP     # 손전등 방향 (마지막으로 움직인 방향)
var beat_clock := 0.0
var beat_i := 0
var beat_hit := false
var beat_frac := 0.0
var dev_autowin := false       # 개발자 모드 F4: 다음 내 차례에 바로 살려 주고 끝낸다
var dev_autokill := false      # 개발자 메뉴 '바로 이기기': 다음 내 차례에 처치로 끝낸다
var dev_autoflee := false      # 개발자 메뉴 '도망치기': 다음 내 차례에 도망으로 끝낸다
var dev_pop := false           # 전투 개발 메뉴 (F1 / 휴대폰 '개발')
var dev_sel := 0
const DEV_OPTS := ["바로 이기기 (처치)", "바로 화해 (살려 주기)", "도망치기 (전투 없이 나가기)", "적 HP 1", "살려 줄 수 있게", "닫기"]
var force_end := ""            # 적 스크립트가 "spared" 를 넣으면 전투가 그 결과로 끝난다
var ui_hide := {}              # 최종전 연출: "hp", "gauge", "border" 를 넣으면 그 UI 가 사라진다
var hits_this_attack := 0
var hits_battle := 0            # 이번 전투에서 맞은 횟수 (0 이면 퍼펙트 보너스)
var ally_queue: Array = []      # 최종전에서 도와주러 오는 동료들 (Game.allies 에서 복사)
var ally_shield := 0            # 동료가 막아 주는 피격 횟수

var _tex := {}
var _px2 := {}                  # px2 폴더에서 읽은 그림 이름
var bg_view: Node2D             # 전장 바탕 (이 노드보다 뒤에 그려진다)
var enemy_view: Node2D          # 전장의 적 (바탕 위, 탄 아래)


## 전투 화면을 세운다: 절반 해상도 전장(SubViewport) 안에 node 를 넣고, 그 위에 양옆 칸(HUD)을 얹는다.
## 돌려준 뿌리 노드를 queue_free 하면 전부 사라진다.
static func mount(parent: Node, node: Node2D) -> Node:
	var root := Node2D.new()
	var holder := SubViewportContainer.new()
	holder.position = FIELD.position
	holder.size = FIELD.size
	holder.stretch = true
	holder.stretch_shrink = 2
	holder.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := SubViewport.new()
	vp.transparent_bg = true          # 시작 연출 동안 뒤의 필드가 비쳐 보인다
	holder.add_child(vp)
	vp.add_child(node)
	root.add_child(holder)
	var hud: Node2D = load("res://scripts/battle/battle_hud.gd").new()
	hud.b = node
	root.add_child(hud)
	parent.add_child(root)
	# 화면 좌표를 그대로 쓰되 절반으로 줄여 그린다 (트리에 들어간 뒤에 정해야 한다)
	vp.canvas_transform = Transform2D(0.0, Vector2(0.5, 0.5), 0.0, -FIELD.position * 0.5)
	return root


func _ready() -> void:
	items_backup = Game.items.duplicate()
	ally_queue = Game.allies.duplicate(true)
	enemy = Enemies.create(enemy_id)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	bg_view = Node2D.new()
	bg_view.show_behind_parent = true
	bg_view.draw.connect(_draw_field_bg)
	add_child(bg_view)
	enemy_view = Node2D.new()
	enemy_view.show_behind_parent = true
	enemy_view.draw.connect(_draw_enemy)
	add_child(enemy_view)
	run.call_deferred()


# ================================================================ 전투 진행 (코루틴)
func run() -> void:
	if intro_from.has_area():
		await _intro()
	else:
		intro_done.emit()
	Snd.play_music(enemy.music)
	turn = 0
	gauge = 0.0
	graze_total = 0
	hits_battle = 0
	enemy_alpha = 1.0
	box = FIELD
	bullets.clear()
	lasers.clear()
	effects.clear()
	force_end = ""
	ui_hide = {}
	dark = 0.0
	beat_clock = 0.0
	_set_flavor(enemy.intro())
	var result: String = await _battle_loop()
	if result == "retry":
		# 다시 도전: 체력과 아이템을 전투 시작 때로 되돌리고, 전투 전 화면으로 나간다.
		# 전투는 main.battle 이 처음부터(시작 연출 포함) 다시 연다.
		Game.hp = Game.max_hp
		Game.items = items_backup.duplicate()
	mode = "done"
	finished.emit(result)


func _battle_loop() -> String:
	while true:
		var r: String = await _player_turn()
		if r != "":
			return r
		await _enemy_turn()
		if Game.hp <= 0:
			await _game_over()
			return "retry"
		if enemy.hp <= 0:
			await _kill()
			return "killed"
	return ""


func _player_turn() -> String:
	if dev_autokill:
		enemy.hp = 0
		await _kill()
		return "killed"
	if dev_autoflee:
		await say(["* [개발] 전투에서 빠져나왔다."])
		return "fled"
	if dev_autowin:
		await _spare()
		return "spared"
	while true:
		var b: int = await _pick_button()
		if b == -2:
			await _spare()
			return "spared"
		if b == -3:
			enemy.hp = 0
			await _kill()
			return "killed"
		if b == -4:
			await say(["* [개발] 전투에서 빠져나왔다."])
			return "fled"
		match b:
			0:
				# 계속 전투: 바로 다음 패턴으로
				return ""
			1:
				var i: int = await pick(enemy.acts)
				if i < 0:
					continue
				await enemy.on_act(self, i)
				if force_end == "spared":
					await _spare()
				if force_end != "":
					return force_end
				return ""
			2:
				if Game.items.is_empty():
					await say(["* 가방이 텅 비었다."])
					continue
				var k: int = await pick(Game.items.slice(0, 6))
				if k < 0:
					continue
				await _use_item(k)
				return ""
			3:
				var m: int = await pick(["화해하기", "도망치기"], [0] if enemy.spareable else [])
				if m < 0:
					continue
				if m == 0:
					if enemy.spareable:
						await _spare()
						return "spared"
					await say(enemy.not_yet_text())
					return ""
				if not enemy.can_flee:
					await say(["* 도망칠 수 없다!"])
					return ""
				if randf() < 0.6:
					await say(["* 슬금슬금 뒷걸음질 쳐서 도망쳤다..."])
					return "fled"
				await say(["* 도망치려 했지만 길이 막혔다!"])
				return ""
	return ""


func _enemy_turn() -> void:
	turn += 1
	bubble = Game.wrap(enemy.bubble(self), 190, Game.FS)
	if bubble != "":
		_set_mode("talk")
		await step
	attack_box = DEFAULT_ATTACK_BOX
	attack_len = 7.0
	note = ""
	dark = 0.0
	hits_this_attack = 0
	dealt = 0
	shots.clear()
	seg_floor = _seg_floor()
	extra_t = [0.8, 1.6, 2.4]
	enemy.pt = 0.0
	enemy.begin_attack(self)
	var tw := create_tween()
	tw.tween_property(self, "box", attack_box, 0.25)
	soul = attack_box.get_center() + Vector2(0, attack_box.size.y * 0.25)
	bullets.clear()
	attack_t = -0.5
	_set_mode("attack")
	await step
	var bonus := _attack_bonus()
	bullets.clear()
	lasers.clear()
	shots.clear()
	dark = 0.0
	if dealt > 0:
		enemy.on_hurt(self, dealt)
		dmg_label = str(dealt)
		dmg_timer = 1.2
		if enemy.hp <= seg_floor:
			# HP 한 칸을 다 깎았다
			shake = 0.5
			flash = 0.15
			Snd.play("hit")
	var tw2 := create_tween()
	tw2.tween_property(self, "box", FIELD, 0.25)
	enemy.end_attack(self)
	_set_flavor((enemy.flavor(self) + bonus).strip_edges())
	_ally_help()


## 패턴이 끝났을 때의 탄막 보상. 대사 칸에 덧붙일 문장을 돌려준다.
##   탄 소거: 화면에 남은 탄이 반짝이며 사라지고, 그만큼 집중 게이지가 찬다.
##   노 미스: 이번 패턴에서 한 번도 맞지 않았으면 게이지가 더 찬다.
func _attack_bonus() -> String:
	if Game.hp <= 0:
		return ""
	var left := 0
	for b in bullets:
		if b.delay <= 0.0:
			left += 1
			if left <= 60:
				particles.append({"pos": b.pos, "vel": Vector2(randf_range(-20, 20), randf_range(-70, -30)), "a": 0.9})
	var gain := minf(CANCEL_MAX, left * CANCEL_GAIN)
	var out := ""
	if hits_this_attack == 0 and attack_t > 1.0:
		gain += NO_MISS_GAIN
		out = "
* 노 미스! 집중 +%d" % int(gain)
		Snd.play("graze")
	elif gain >= 1.0:
		out = "
* 남은 탄이 흩어졌다. 집중 +%d" % int(gain)
	gauge = minf(100.0, gauge + gain)
	return out


## 전투 내내 한 번도 맞지 않았으면 EXP 를 더 준다. 보상 문장 목록에 덧붙인다.
func _perfect_bonus(lines: Array) -> int:
	if hits_battle > 0 or turn == 0:
		return 0
	var extra := maxi(1, int(ceil(enemy.exp_reward * PERFECT_EXP)))
	lines.append("* 한 번도 맞지 않았다! 퍼펙트 보너스 EXP +%d." % extra)
	return extra


## 시작 연출: 양옆 칸이 밖에서 밀려 들어오고 전장이 덮인다. 다 덮이면 intro_done 을 알려 필드를 숨기게 한다.
func _intro() -> void:
	intro_k = 0.0
	_set_mode("intro")
	var tw := create_tween()
	tw.tween_property(self, "intro_k", 1.0, INTRO_SLIDE).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_interval(INTRO_SETTLE)
	await tw.finished
	intro_done.emit()


## 살려 준 이들이 도와주러 온다 (두 턴에 한 명씩)
func _ally_help() -> void:
	if ally_queue.is_empty() or turn % 2 == 0:
		return
	var a: Dictionary = ally_queue.pop_front()
	match a.get("effect", "heal"):
		"gauge":
			gauge = 100.0
		"shield":
			ally_shield += 1
		_:
			Game.heal(int(a.get("amount", 15)))
	Snd.play("heal")
	_set_flavor(a.get("line", "* 누군가 도와주러 왔다."))


## 적의 HP 막대는 몇 칸인가 (보스 4칸, 그 밖에는 2칸)
func _segs() -> int:
	return 4 if enemy.boss else 2


## 지금 깎고 있는 칸의 바닥. HP 가 여기까지 내려가면 패턴이 끝난다.
func _seg_floor() -> int:
	var size := float(enemy.max_hp) / _segs()
	return maxi(0, int(floor((ceil(enemy.hp / size) - 1.0) * size)))


func _use_item(i: int) -> void:
	var item: String = Game.items[i]
	Game.items.remove_at(i)
	var d: Dictionary = Items.get_item(item)
	Game.heal(d["heal"])
	Snd.play("heal")
	var extra := "* HP가 가득 찼다." if Game.hp == Game.max_hp else "* HP를 %d 회복했다." % d["heal"]
	await say([d["text"], extra])


func _spare() -> void:
	enemy_alpha = 0.45
	effect("spare", enemy_pos, -1.0, 2.0)
	Snd.play("correct")
	var gain := 3 if enemy.boss else 1
	Game.emotion += gain
	var lines: Array = enemy.spare_text()
	lines.append("* 싸움이 끝났다! EXP %d, 감성 +%d." % [enemy.exp_reward, gain])
	var bonus_exp := _perfect_bonus(lines)
	if Game.add_exp(enemy.exp_reward + bonus_exp):
		lines.append("* LV가 %d(으)로 올랐다! 최대 HP가 늘었다." % Game.lv)
	await say(lines)


func _kill() -> void:
	for i in 80:
		particles.append({
			"pos": enemy_pos + Vector2(randf_range(-30, 30), randf_range(-40, 40)),
			"vel": Vector2(randf_range(-30, 30), randf_range(-60, -10)),
			"a": randf_range(0.8, 1.4),
		})
	_set_mode("dying")
	await main.wait(1.6)
	var gain := 3 if enemy.boss else 1
	Game.logic += gain
	var lines: Array = enemy.kill_text()
	lines.append("* 이겼다. EXP %d, 논리 +%d." % [enemy.exp_reward, gain])
	var bonus_exp := _perfect_bonus(lines)
	if Game.add_exp(enemy.exp_reward + bonus_exp):
		lines.append("* LV가 %d(으)로 올랐다! 최대 HP가 늘었다." % Game.lv)
	await say(lines)


func _game_over() -> void:
	bullets.clear()
	Snd.stop_music()
	_set_mode("gameover")
	await step


# ---------------------------------------------------------------- 적 스크립트가 쓰는 함수
## 오른쪽 대사 칸에 문장을 차례로 보여 준다.
func say(lines: Array) -> void:
	if lines.is_empty():
		return
	# 대사 칸을 넘는 문장은 여러 쪽으로 나눈다
	text_lines = []
	for one in lines:
		text_lines.append_array(Game.pages(str(one), DIALOG_W, Game.FS, DIALOG_LINES))
	text_idx = 0
	_set_text()
	_set_mode("text")
	await step


## 목록에서 하나 고른다. 취소하면 -1.
func pick(opts: Array, yellow: Array = [], cancellable := true) -> int:
	list_opts = opts
	list_yellow = yellow
	list_sel = 0
	list_cancel = cancellable
	_set_mode("list")
	var v: int = await step
	return v


## 취소할 수 없는 선택지 (퀴즈 등)
func choose(opts: Array) -> int:
	return await pick(opts, [], false)


func add(pos: Vector2, vel: Vector2, r: float, col: Color, shape := 0):
	var b = Bullet.new()
	b.pos = pos
	b.vel = vel
	b.r = r
	b.color = col
	b.shape = shape
	if iterating:
		pending.append(b)
	else:
		bullets.append(b)
	return b


## 탄 하나를 터뜨려 n 개의 조각으로 만든다. random 이 클수록 방향·속력이 제멋대로.
func burst(bl, n: int, speed: float, r: float, col: Color, random := 0.0, shape := 0) -> Array:
	bl.life = 0.0
	var out: Array = []
	var base := randf() * TAU
	for i in n:
		var ang := base + TAU * i / n + randf_range(-random, random)
		var sp := speed * randf_range(1.0 - random * 0.4, 1.0 + random * 0.4)
		out.append(add(bl.pos, Vector2.RIGHT.rotated(ang) * sp, r, col, shape))
	for i in 5:
		particles.append({"pos": bl.pos, "vel": Vector2(randf_range(-60, 60), randf_range(-60, 60)), "a": 0.6})
	return out


func laser(from: Vector2, angle: float, warn: float, active: float, width: float, col: Color):
	var l = Laser.new()
	l.from = from
	l.angle = angle
	l.warn = warn
	l.active = active
	l.width = width
	l.color = col
	lasers.append(l)
	return l


## 개발자 모드: F1 = 전투 개발 메뉴, F2 = 지금 바로 살려 줄 수 있게, F3 = 적 HP 를 1로, F4 = 바로 끝내기(화해)
func _dev_keys() -> void:
	if not Game.dev or enemy == null:
		return
	if dev_pop:
		var n := DEV_OPTS.size()
		if Input.is_action_just_pressed("move_up"):
			dev_sel = (dev_sel - 1 + n) % n
			Snd.play("move")
		elif Input.is_action_just_pressed("move_down"):
			dev_sel = (dev_sel + 1) % n
			Snd.play("move")
		elif Input.is_action_just_pressed("dev") or Input.is_action_just_pressed("cancel"):
			dev_pop = false
		elif Input.is_action_just_pressed("confirm"):
			dev_pop = false
			input_frame = Engine.get_process_frames()     # 같은 Z 가 메뉴 단추로 넘어가지 않게
			_dev_do(dev_sel)
		return
	if Input.is_action_just_pressed("dev") and mode in ["menu", "attack", "talk", "text", "list"]:
		dev_pop = true
		dev_sel = 0
		Snd.play("select")
		return
	if Input.is_action_just_pressed("dev_spare"):
		enemy.spareable = true
		Snd.play("correct")
	elif Input.is_action_just_pressed("dev_win"):
		enemy.hp = mini(enemy.hp, 1)
		Snd.play("correct")
	elif Input.is_action_just_pressed("dev_next"):
		# 전투 바로 끝내기: 탄을 지우고 공격을 끝낸 뒤, 다음 내 차례에 살려 주고 끝난다
		dev_autowin = true
		enemy.spareable = true
		bullets.clear()
		lasers.clear()
		if mode == "attack":
			attack_t = attack_len
		Snd.play("correct")
		if mode == "menu":
			step.emit(-2)   # 메뉴에서 기다리는 중이면 바로 '살려 주기'로


## 전투 개발 메뉴에서 고른 것
func _dev_do(i: int) -> void:
	match i:
		0, 1, 2:
			if i == 0:
				dev_autokill = true
			elif i == 1:
				dev_autowin = true
				enemy.spareable = true
			else:
				dev_autoflee = true
			bullets.clear()
			lasers.clear()
			Snd.play("correct")
			if mode == "attack":
				attack_t = attack_len
			elif mode == "menu":
				step.emit([-3, -2, -4][i])
		3:
			enemy.hp = mini(enemy.hp, 1)
			Snd.play("correct")
		4:
			enemy.spareable = true
			Snd.play("correct")


## 전투 개발 메뉴 그리기. 전장은 절반 해상도라 글자가 뭉개지므로 battle_hud.gd 가 자기 _draw 에서 부른다 (ci = HUD)
func draw_dev_pop(ci: CanvasItem) -> void:
	if not Game.dev or mode == "done":
		return
	var f: Font = Game.font
	if not dev_pop:
		ci.draw_string(f, Vector2(FIELD.position.x + 8, FIELD.end.y - 10), "F1 개발", HORIZONTAL_ALIGNMENT_LEFT, -1, Game.FS, Color(P.PAPER, 0.45))
		return
	var r := Rect2(FIELD.position.x + 14, FIELD.position.y + 120, FIELD.size.x - 28, 44 + DEV_OPTS.size() * 30)
	ci.draw_rect(r, Color(P.NIGHT_950, 0.94))
	ci.draw_rect(r, P.UI_INK, false, 2)
	ci.draw_string(f, r.position + Vector2(12, 26), "[개발] 전투  (Z 고르기 · X 닫기)", HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 20, Game.FS, P.UI_SIGNAL)
	for k in DEV_OPTS.size():
		var y := r.position.y + 62 + k * 30
		var on := k == dev_sel
		if on:
			Kit.heart(ci, Vector2(r.position.x + 10, y - 13), P.UI_SIGNAL)
		ci.draw_string(f, Vector2(r.position.x + 32, y), DEV_OPTS[k], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 40, Game.FS, P.PILLAR_300 if on else P.PAPER)


## 하트에게 피해를 준다 (무적 시간 중이면 무시)
func hurt() -> void:
	if invuln <= 0.0 and mode == "attack":
		_player_hit()


## 박자 하나의 길이(초)
func beat_len() -> float:
	return 60.0 / enemy.bpm if enemy.bpm > 0.0 else 0.5


func ring(center: Vector2, n: int, speed: float, r: float, col: Color, offset := 0.0, shape := 0) -> Array:
	# 난이도가 높으면 한 고리의 탄이 더 많다 (살려 줄 수 있게 된 적의 느긋한 탄은 그대로)
	n = dense(n)
	var out: Array = []
	for i in n:
		out.append(add(center, Vector2.RIGHT.rotated(offset + TAU * i / n) * speed, r, col, shape))
	return out


## 난이도 단계: 0 쉬움, 1 보통, 2 어려움, 3 탄막 지옥. 적 스크립트가 "보통부터는 한 줄 더" 같은 차이를 둘 때 쓴다.
func level() -> int:
	return Game.difficulty


## 한 묶음의 탄 개수 n 을 난이도에 맞게 늘린다 (쉬움 1배, 보통 1.25배, 어려움 1.5배, 탄막 지옥 1.8배). b.ring 은 알아서 이걸 쓴다.
func dense(n: int) -> int:
	if enemy.spareable:
		return n
	return int(round(n * Game.DIFF_DENSITY[Game.difficulty]))


func aim(from: Vector2) -> float:
	return (soul - from).angle()


## 시트 효과 하나 띄우기 (scripts/art/fx_sheet.gd). len 을 주지 않으면 효과 한 번 길이만큼.
func effect(id: String, pos: Vector2, len := -1.0, scale := 1.0) -> void:
	effects.append({"id": id, "pos": pos, "t": 0.0, "len": len if len > 0.0 else FxSheet.length(id), "scale": scale})


## 턴이 지날수록 조금씩 빨라지는 배율
func hard() -> float:
	return 1.0 + minf(turn, 8) * 0.03


# ---------------------------------------------------------------- 내부
func _pick_button() -> int:
	flavor_shown = 0.0
	_set_mode("menu")
	var v: int = await step
	return v


func _set_mode(m: String) -> void:
	mode = m
	mode_t = 0.0
	input_frame = Engine.get_process_frames()


func _set_flavor(s: String) -> void:
	flavor = s
	flavor_wrapped = Game.wrap(s, DIALOG_W, Game.FS)


func _set_text() -> void:
	text_cur = Game.wrap(str(text_lines[text_idx]), DIALOG_W, Game.FS)
	text_shown = 0.0


func _ok() -> bool:
	return Engine.get_process_frames() != input_frame and Input.is_action_just_pressed("confirm")


func _back() -> bool:
	return Engine.get_process_frames() != input_frame and Input.is_action_just_pressed("cancel")


# ================================================================ 매 프레임
func _process(delta: float) -> void:
	t += delta
	mode_t += delta
	shake = maxf(0.0, shake - delta)
	flash = maxf(0.0, flash - delta)
	invuln = maxf(0.0, invuln - delta)
	screen_shake = maxf(0.0, screen_shake - delta)
	dmg_timer = maxf(0.0, dmg_timer - delta)
	bomb_flash = maxf(0.0, bomb_flash - delta)
	position = Vector2(randf_range(-4, 4), randf_range(-4, 4)) if screen_shake > 0.0 else Vector2.ZERO
	for p in particles:
		p["pos"] += p["vel"] * delta
		p["a"] -= delta * 0.7
	particles = particles.filter(func(p): return p["a"] > 0.0)
	for e in effects:
		e["t"] += delta
	effects = effects.filter(func(e): return e["t"] < e["len"])
	queue_redraw()
	_update_views()
	_dev_keys()
	if dev_pop:
		return          # 개발 메뉴가 열려 있는 동안 전투는 멈춘다
	_update_beat(delta)

	match mode:
		"menu":
			flavor_shown = minf(flavor_shown + delta * 45.0, flavor_wrapped.length())
			# 단추는 2×2: 좌우로 옆 칸, 위아래로 윗줄·아랫줄
			if Input.is_action_just_pressed("move_left") or Input.is_action_just_pressed("move_right"):
				btn ^= 1
				Snd.play("move")
			elif Input.is_action_just_pressed("move_up") or Input.is_action_just_pressed("move_down"):
				btn ^= 2
				Snd.play("move")
			elif _ok():
				Snd.play("select")
				step.emit(btn)
		"list":
			var n := list_opts.size()
			if n == 0:
				step.emit(-1)
			elif Input.is_action_just_pressed("move_up"):
				list_sel = (list_sel - 1 + n) % n
				Snd.play("move")
			elif Input.is_action_just_pressed("move_down"):
				list_sel = (list_sel + 1) % n
				Snd.play("move")
			elif _ok():
				Snd.play("select")
				step.emit(list_sel)
			elif list_cancel and _back():
				step.emit(-1)
		"text":
			# Ctrl 을 누르고 있으면 대사를 빠르게 넘긴다
			if Input.is_action_pressed("skip"):
				text_shown = text_cur.length()
				skip_t += delta
				if skip_t >= 0.07:
					skip_t = 0.0
					text_idx += 1
					if text_idx >= text_lines.size():
						step.emit(0)
					else:
						_set_text()
				return
			var before := int(text_shown)
			text_shown = minf(text_shown + delta * 45.0, text_cur.length())
			var now := int(text_shown)
			if now != before and now % 2 == 0 and now > 0 and text_cur[now - 1] != " ":
				Snd.play("blip")
			if _ok():
				if text_shown < text_cur.length():
					text_shown = text_cur.length()
				else:
					text_idx += 1
					if text_idx >= text_lines.size():
						step.emit(0)
					else:
						_set_text()
			elif _back():
				text_shown = text_cur.length()
		"talk":
			if _ok() or mode_t > 5.0 or (Input.is_action_pressed("skip") and mode_t > 0.15):
				step.emit(0)
		"attack":
			_process_attack(delta)
		"dying":
			enemy_alpha = maxf(0.0, 1.0 - mode_t / 1.2)
		"gameover":
			if mode_t > 1.8 and _ok():
				step.emit(0)


## 뒤에 깔린 그림들(전장 바탕, 적)의 자리를 맞추고 다시 그리게 한다.
func _update_views() -> void:
	var show := mode != "gameover" and mode != "done"
	bg_view.visible = show
	enemy_view.visible = show
	bg_view.modulate.a = intro_k
	enemy_view.modulate.a = intro_k
	var ep := enemy_pos
	if shake > 0.0:
		ep.x += sin(t * 60.0) * 6.0 * shake
	enemy_view.position = (ep / 2.0).round() * 2.0
	if enemy.sprite != "":
		var k := tex_scale(enemy.sprite)
		enemy_view.scale = Vector2(k, k)
	else:
		enemy_view.scale = Vector2(ENEMY_SCALE, ENEMY_SCALE)
	bg_view.queue_redraw()
	enemy_view.queue_redraw()


func _update_beat(delta: float) -> void:
	beat_hit = false
	if enemy == null or enemy.bpm <= 0.0:
		return
	beat_clock += delta
	var mt := Snd.music_time()
	if mt >= 0.0 and absf(fposmod(mt - beat_clock + 30.0, 60.0) - 30.0) > 0.06:
		beat_clock = mt        # 음악과 어긋나면 음악에 맞춘다
	var bp: float = beat_clock * enemy.bpm / 60.0
	var bi := int(floor(bp))
	beat_frac = bp - bi
	if bi != beat_i:
		beat_i = bi
		beat_hit = true


func _process_attack(delta: float) -> void:
	attack_t += delta
	var dir := Vector2(Input.get_axis("move_left", "move_right"), Input.get_axis("move_up", "move_down"))
	soul_moving = dir != Vector2.ZERO
	if soul_moving:
		look_dir = dir.normalized()
	var spd := SOUL_FOCUS_SPEED if Input.is_action_pressed("focus") else SOUL_SPEED
	soul += dir.normalized() * spd * delta
	var inner := box.grow(-9)
	soul = soul.clamp(inner.position, inner.end)

	# 적은 패턴 동안 좌우로 천천히 움직인다 (전장 아래의 표시가 지금 위치를 알려 준다)
	if attack_t > 0.0:
		sway_t += delta
		enemy_pos.x = SCREEN_W / 2.0 + sin(sway_t * 0.8) * enemy.sway

	# 사격: Z 를 누르고 있는 동안 위로 탄이 나간다. 적에게 맞으면 HP 가 깎인다.
	shot_cd -= delta
	if Input.is_action_pressed("confirm") and shot_cd <= 0.0 and attack_t > 0.0 and attack_t < attack_len:
		shot_cd = SHOT_GAP
		shot_side = -shot_side
		shots.append(soul + Vector2(3.0 * shot_side, -8.0))
	var flying: Array = []
	var hit_pts: Array = enemy.hit_points(self)    # 갈라진 적은 개체마다 맞는 자리가 있다
	for s in shots:
		var sp: Vector2 = s
		sp.y -= SHOT_SPEED * delta
		if enemy_alpha > 0.0 and _shot_hits(sp, hit_pts):
			_shot_hit(sp)
		elif sp.y > -10.0:
			flying.append(sp)
	shots = flying
	if enemy.hp <= seg_floor:
		step.emit(0)
		return

	# 폭탄: 게이지를 써서 화면의 탄을 전부 지운다
	if Input.is_action_just_pressed("cancel") and gauge >= BOMB_COST and attack_t > 0.0:
		gauge -= BOMB_COST
		for b in bullets:
			particles.append({"pos": b.pos, "vel": Vector2(randf_range(-40, 40), randf_range(-40, 40)), "a": 0.8})
		bullets.clear()
		lasers.clear()
		invuln = 1.0
		bomb_flash = 0.4
		effect("bomb", soul, -1.0, 2.0)
		Snd.play("bomb")

	# 난이도: 패턴 타이머만 빠르게 돌린다. 탄 속도는 그대로이고 탄 묶음이 더 자주 나와서 촘촘해진다.
	var rate: float = Game.DIFF_RATE[Game.difficulty] * (1.0 if enemy.boss else MOB_RATE)
	var bd := delta
	if attack_t >= 0.0 and attack_t < attack_len:
		enemy.update_attack(self, delta * rate)
		_extra_patterns(delta)

	var alive: Array = []
	iterating = true
	for b in bullets:
		b.age += bd
		if b.age > b.life:
			continue
		if b.delay > 0.0:
			b.delay -= bd
			alive.append(b)
			continue
		if b.fn.is_valid():
			b.fn.call(b, bd)
		if b.curve != 0.0:
			b.vel = b.vel.rotated(b.curve * bd)
		if b.accel != 0.0:
			b.vel += b.vel.normalized() * b.accel * bd
		if b.gravity != 0.0:
			b.vel.y += b.gravity * bd
		b.pos += b.vel * bd
		if b.pos.x < -60 or b.pos.x > SCREEN_W + 60 or b.pos.y < -60 or b.pos.y > SCREEN_H + 60:
			continue
		var d: float = b.pos.distance_to(soul)
		var dangerous := true
		if b.kind == 1:
			dangerous = soul_moving
		elif b.kind == 2:
			dangerous = not soul_moving
		if invuln <= 0.0 and dangerous and d < b.r * 0.6 + SOUL_R:
			_player_hit()
			if Game.hp <= 0:
				iterating = false
				pending.clear()
				step.emit(0)
				return
			continue
		if not b.grazed and d < b.r + 14.0:
			b.grazed = true
			graze_total += 1
			gauge = minf(100.0, gauge + GRAZE_GAIN)
			enemy.on_graze(self)
			Snd.play("graze")
		alive.append(b)
	iterating = false
	alive.append_array(pending)
	pending.clear()
	bullets = alive

	# 레이저
	var live_lasers: Array = []
	for l in lasers:
		l.age += bd
		if l.fn.is_valid():
			l.fn.call(l, bd)
		if l.age >= l.warn + l.active:
			continue
		live_lasers.append(l)
		if not l.is_firing() or invuln > 0.0:
			continue
		if (l.kind == 1 and not soul_moving) or (l.kind == 2 and soul_moving):
			continue
		if l.dist_to(soul) < l.width * 0.5 + SOUL_R:
			_player_hit()
			if Game.hp <= 0:
				step.emit(0)
				return
	lasers = live_lasers

	if Game.hp <= 0:
		step.emit(0)
		return
	if attack_t >= attack_len + 0.5:
		step.emit(0)


## 난이도 보통·어려움·탄막 지옥: 적의 패턴 위에 추가 패턴을 겹친다 (보통 1개, 어려움 2개, 탄막 지옥 3개).
## 어떤 패턴이 겹칠지는 턴마다 돌아가며 바뀐다. 추가 탄은 전부 보라색이라 적의 탄과 구별된다.
##   0 조준탄 세 갈래   1 위에서 내리는 비   2 느린 고리   3 옆에서 지나가는 탄   4 나선
func _extra_patterns(delta: float) -> void:
	var count: int = Game.DIFF_EXTRA[Game.difficulty]
	if count == 0 or enemy.spareable:
		return
	var pace: float = [1.0, 1.0, 1.3, 1.5][count]
	var src := enemy_pos + Vector2(0, 30)
	var col := P.UI_ACCENT_2
	for i in count:
		extra_t[i] -= delta * pace
		if extra_t[i] > 0.0:
			continue
		match (turn + i * 2 + enemy.id.length()) % EXTRA_KINDS:
			0:
				extra_t[i] = 1.3
				var a := aim(src)
				for j in [-1, 0, 1]:
					add(src, Vector2.RIGHT.rotated(a + j * 0.22) * 115.0, 5, col)
			1:
				extra_t[i] = 0.4
				var x := randf_range(box.position.x + 8, box.end.x - 8)
				add(Vector2(x, box.position.y - 10), Vector2(randf_range(-15, 15), randf_range(85, 125)), 4, col)
			2:
				extra_t[i] = 2.4
				extra_spin += 0.5
				ring(src, 10, 70.0, 5, col, extra_spin)
			3:
				extra_t[i] = 0.7
				var left := randi() % 2 == 0
				var y := randf_range(box.position.y + box.size.y * 0.35, box.end.y - 10)
				add(Vector2(box.position.x - 8 if left else box.end.x + 8, y), Vector2(95.0 if left else -95.0, 0), 5, col, 1)
			_:
				extra_t[i] = 0.14
				extra_spin += 0.37
				add(src, Vector2.RIGHT.rotated(extra_spin) * 80.0, 4, col)


func _shot_hits(sp: Vector2, pts: Array) -> bool:
	for p in pts:
		var c: Vector2 = p
		if absf(sp.x - c.x) < ENEMY_HIT.x and absf(sp.y - c.y) < ENEMY_HIT.y:
			return true
	return false


## 내 탄 한 발이 적에게 맞았다. 스쳐서 모은 집중 게이지가 높을수록 세다 (최대 1.5배).
func _shot_hit(p: Vector2) -> void:
	var power := Game.attack_power() * (1.0 + gauge / 200.0)
	dmg_acc += maxf(power - enemy.def, 1.0) * SHOT_POWER
	particles.append({"pos": p, "vel": Vector2(randf_range(-50, 50), randf_range(-10, 50)), "a": 0.45})
	var n := int(dmg_acc)
	if n > 0:
		dmg_acc -= n
		enemy.hp = maxi(0, enemy.hp - n)
		dealt += n
		flash = 0.05


func _player_hit() -> void:
	if ally_shield > 0:
		ally_shield -= 1
		invuln = 1.2
		Snd.play("graze")
		return
	if Game.dev_god:
		invuln = 0.4
		Snd.play("graze")
		return
	var dmg := maxi(1, int(ceil(enemy.atk * Game.DIFF_DAMAGE[Game.difficulty])))
	Game.hp = maxi(0, Game.hp - dmg)
	hits_this_attack += 1
	hits_battle += 1
	invuln = 1.2
	screen_shake = 0.3
	effect("hit", soul)
	Snd.play("hurt")


# ================================================================ 그리기 (전장만. 양옆 칸은 battle_hud.gd)
func _draw() -> void:
	var f: Font = Game.font
	if mode == "gameover":
		return

	# 전장 바탕과 적은 이 노드보다 뒤에 있는 bg_view / enemy_view 가 그린다 (_draw_field_bg, _draw_enemy).
	for p in particles:
		draw_rect(Rect2((p["pos"] / 2.0).round() * 2.0, Vector2(2, 2)), Color(P.PAPER, clampf(p["a"], 0.0, 1.0)))

	# 전장보다 작은 공격 상자 (적이 b.attack_box 를 줄였을 때)
	if box != FIELD:
		draw_rect(box, Color(P.NIGHT_950, 0.6))
		if not ui_hide.has("border"):
			draw_rect(box.grow(-1), P.UI_INK, false, 2)

	# 하트 + 탄
	if mode == "attack":
		if dark > 0.0:
			draw_rect(FIELD, Color(P.NIGHT_950, 0.55))
			_draw_light()
		enemy.draw_attack(self)
		if invuln <= 0.0 or int(t * 15.0) % 2 == 0:
			Kit.heart(self, ((soul - Vector2(7, 6)) / 2.0).round() * 2.0, P.UI_SIGNAL)
		if Input.is_action_pressed("focus"):
			# 판정점: 실제 판정 크기의 흰 점. 고리는 밤 테마의 보라 (탄 색과 겹치지 않게)
			draw_arc(soul, 10, t * 3.0, t * 3.0 + TAU * 0.8, 24, Color(P.UI_ACCENT_2, 0.7), 2.0)
			var c := (soul / 2.0).round() * 2.0
			draw_rect(Rect2(c - Vector2(4, 4), Vector2(8, 8)), P.UI_BG)
			draw_rect(Rect2(c - Vector2(2, 2), Vector2(4, 4)), P.PAPER)
	for sh in shots:
		var sp: Vector2 = (sh / 2.0).round() * 2.0
		draw_rect(Rect2(sp.x - 2.0, sp.y - 6.0, 2, 10), P.UI_ACCENT)
		draw_rect(Rect2(sp.x - 2.0, sp.y - 6.0, 2, 4), P.PAPER)
	for l in lasers:
		_draw_laser(l)
	for b in bullets:
		if dark <= 0.0 or b.delay > 0.0 or _lit(b.pos):
			_draw_bullet(f, b)
	for e in effects:
		# 끝나기 전 30% 동안 흐려진다 (반복 효과를 정해진 길이에서 자연스럽게 끊는다)
		var a := clampf((e["len"] - e["t"]) / (e["len"] * 0.3), 0.0, 1.0)
		FxSheet.draw(self, e["id"], e["pos"], e["t"], e["scale"], a)
	if bomb_flash > 0.0:
		draw_rect(FIELD, Color(P.UI_INK, bomb_flash * 1.5))

	# 전장 테두리. 박자가 있는 적은 박자에 맞춰 빛난다.
	if not ui_hide.has("border") and intro_k >= 1.0:
		var edge := P.NIGHT_900
		if enemy.bpm > 0.0 and mode == "attack":
			edge = P.NIGHT_900.lerp(P.SKY_100, clampf(1.0 - beat_frac * 2.5, 0.0, 1.0))
		draw_rect(FIELD.grow(-1), edge, false, 2)


# ---------------------------------------------------------------- 그림 불러오기
## art/battle_ui/ 의 그림 한 장. px2 폴더에 같은 이름이 있으면 그것(2배 픽셀 원본)을 쓴다. 한 번 읽은 것은 다시 읽지 않는다.


func tex(n: String) -> Texture2D:
	if not _tex.has(n):
		if ResourceLoader.exists(ART_PX2 + n + ".png"):
			_tex[n] = load(ART_PX2 + n + ".png")
			_px2[n] = true
		else:
			_tex[n] = load(ART + n + ".png")
	return _tex[n]


## 그 그림을 화면에 몇 배로 그리나 (px2 원본은 2배, 예전 1배 그림은 그대로)
func tex_scale(n: String) -> float:
	tex(n)
	return 2.0 if _px2.has(n) else 1.0


# ---------------------------------------------------------------- 전장 (가운데)
func _draw_field_bg() -> void:
	if enemy == null:
		return
	if enemy.field != "":
		bg_view.draw_texture_rect(tex(enemy.field), FIELD, false)
		return
	# 그림이 없는 적: 흐르는 모눈
	bg_view.draw_rect(FIELD, P.NIGHT_950)
	var grid_col: Color = enemy.bg
	grid_col.a = 0.35
	var gy := roundf(fmod(t * 12.0, 40.0) / 2.0) * 2.0
	for i in 14:
		var y := i * 40 + gy - 40
		if y >= 0.0 and y <= SCREEN_H:
			bg_view.draw_rect(Rect2(FIELD.position.x, y, FIELD.size.x, 2), grid_col)
	var x := FIELD.position.x + 30.0
	while x < FIELD.end.x:
		bg_view.draw_rect(Rect2(x, 0, 2, SCREEN_H), grid_col)
		x += 40.0


func _draw_enemy() -> void:
	if enemy == null or enemy_alpha <= 0.0:
		return
	if enemy.sprite != "":
		var tx := tex(enemy.sprite)
		var c := Color(3, 3, 3, enemy_alpha) if flash > 0.0 else Color(1, 1, 1, enemy_alpha)
		enemy_view.draw_texture(tx, (-tx.get_size() / 2.0 + Vector2(0, roundf(sin(t * 2.0)))).round(), c)
	else:
		enemy.draw(enemy_view, Vector2.ZERO, t, flash, enemy_alpha)


func _draw_bullet(f: Font, b) -> void:
	var col: Color = b.color
	if b.kind == 1:
		col = Color(0.25, 0.7, 1.0)
	elif b.kind == 2:
		col = Color(1.0, 0.6, 0.1)
	if b.delay > 0.0:
		col.a = 0.35 + 0.4 * absf(sin(b.age * 14.0))
	if b.tex != "":
		# 그림 탄: 날아가는 쪽을 보게 돌린다 (그림은 오른쪽을 보고 있어야 한다).
		# 아무 각도로나 돌리면 픽셀이 뭉개지므로 8방향(45도)으로만 돌리고, 동그란 그림은 돌리지 않는다.
		var tx := tex(b.tex)
		var ts := tex_scale(b.tex)
		var ang := 0.0
		if b.vel != Vector2.ZERO and not NO_SPIN.has(b.tex):
			ang = snappedf(b.vel.angle(), PI / 4.0)
		draw_set_transform((b.pos / 2.0).round() * 2.0, ang, Vector2(ts, ts))
		draw_texture(tx, (-tx.get_size() / 2.0).round(), Color(1, 1, 1, col.a))
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		return
	match b.shape:
		1:
			draw_set_transform((b.pos / 2.0).round() * 2.0, snappedf(b.vel.angle(), PI / 4.0), Vector2(1.9, 0.75))
			draw_circle(Vector2.ZERO, b.r + 1.5, col.darkened(0.3))
			draw_circle(Vector2.ZERO, b.r, col)
			draw_circle(Vector2.ZERO, b.r * 0.45, Color(1, 1, 1, col.a))
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		2:
			px_disc(b.pos, b.r + 3.0, Color(col, 0.25 * col.a))
			draw_string(f, b.pos + Vector2(-12, 8), b.text, HORIZONTAL_ALIGNMENT_CENTER, 24, Game.FL, col)
		3:
			px_ring(b.pos, b.r, col)
		4:
			# 플라스크: 곧 터진다
			var k: float = b.r / 8.0
			var wob: float = sin(b.age * 20.0) * 0.15
			draw_set_transform(b.pos, wob, Vector2(k, k))
			draw_colored_polygon(PackedVector2Array([Vector2(-3, -11), Vector2(3, -11), Vector2(3, -4), Vector2(9, 8), Vector2(-9, 8), Vector2(-3, -4)]), Color(0.85, 0.95, 1.0, 0.9 * col.a))
			draw_colored_polygon(PackedVector2Array([Vector2(-5, 0), Vector2(5, 0), Vector2(8, 7), Vector2(-8, 7)]), col)
			draw_rect(Rect2(-4, -13, 8, 2), Color(0.6, 0.4, 0.2, col.a))
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		5:
			# 세포: 말랑한 덩어리
			var wob2: float = 1.0 + sin(b.age * 6.0) * 0.08
			px_disc(b.pos, b.r * wob2 - 2.0, Color(col, 0.45 * col.a))
			px_ring(b.pos, b.r * wob2, col)
			px_disc(b.pos + Vector2(b.r * 0.2, -b.r * 0.15), b.r * 0.35, col.darkened(0.3))
		_:
			# 동그란 탄: 짙은 테두리 1칸 + 몸통 + 흰 속. 모두 2픽셀 격자의 같은 가운데에 맞춘다
			px_disc(b.pos, b.r + 2.0, Color(col.darkened(0.55), col.a))
			px_disc(b.pos, b.r, col)
			if b.kind == 0:
				px_disc(b.pos, b.r * 0.5, Color(1, 1, 1, col.a))


## 2픽셀 격자에 맞춘 꽉 찬 원. r 은 화면 크기(그림 1칸 = 2). 가운데 칸을 기준으로 좌우·위아래가 똑같다.
## draw_circle 은 작은 원을 칸마다 다른 모양으로 찍어서 흐릿해 보이므로 탄은 이것으로 그린다.
func px_disc(pos: Vector2, r: float, col: Color) -> void:
	var c := (pos / 2.0).round()
	var n := maxi(0, roundi(r / 2.0))
	for dy in range(-n, n + 1):
		var w := int(floor(sqrt(float(n * n + n - dy * dy))))
		draw_rect(Rect2((c.x - w) * 2.0, (c.y + dy) * 2.0, (w * 2 + 1) * 2.0, 2.0), col)


## 2픽셀 격자에 맞춘 두께 1칸짜리 고리
func px_ring(pos: Vector2, r: float, col: Color) -> void:
	var c := (pos / 2.0).round()
	var n := maxi(1, roundi(r / 2.0))
	var m := n - 1
	for dy in range(-n, n + 1):
		var w := int(floor(sqrt(float(n * n + n - dy * dy))))
		if absi(dy) > m:
			draw_rect(Rect2((c.x - w) * 2.0, (c.y + dy) * 2.0, (w * 2 + 1) * 2.0, 2.0), col)
			continue
		var wi := int(floor(sqrt(float(m * m + m - dy * dy))))
		var y := (c.y + dy) * 2.0
		draw_rect(Rect2((c.x - w) * 2.0, y, (w - wi) * 2.0, 2.0), col)
		draw_rect(Rect2((c.x + wi + 1) * 2.0, y, (w - wi) * 2.0, 2.0), col)


func _draw_laser(l) -> void:
	var col: Color = l.color
	if l.kind == 1:
		col = Color(0.25, 0.7, 1.0)
	elif l.kind == 2:
		col = Color(1.0, 0.6, 0.1)
	var to: Vector2 = l.from + Vector2.RIGHT.rotated(l.angle) * l.length
	if l.age < l.warn:
		var a: float = 0.4 + 0.5 * absf(sin(l.age * 16.0))
		draw_line(l.from, to, Color(col, a), 2.0)
		if l.kind != 0:
			draw_line(l.from, to, Color(col, 0.08), l.width)
	else:
		var k: float = 1.0 - (l.age - l.warn) / l.active
		var wdt: float = l.width * (0.6 + 0.4 * k)
		draw_line(l.from, to, Color(col, 0.55 if l.kind != 0 else 0.9), wdt)
		if l.kind == 0:
			draw_line(l.from, to, Color(1, 1, 1, 0.9), wdt * 0.35)


## 어둠 속 전투: 그 위치가 하트 주변이나 손전등 불빛 안에 있는가
func _lit(p: Vector2) -> bool:
	var d := p.distance_to(soul)
	if d < dark:
		return true
	return d < dark * 2.8 and absf(angle_difference(look_dir.angle(), (p - soul).angle())) < 0.5


func _draw_light() -> void:
	draw_circle(soul, dark, Color(P.PAPER, 0.06))
	var pts := PackedVector2Array([soul])
	for i in 9:
		pts.append(soul + look_dir.rotated(-0.5 + i * 0.125) * dark * 2.8)
	draw_colored_polygon(pts, Color(P.PAPER, 0.07))
