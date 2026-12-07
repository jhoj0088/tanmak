extends RefCounted
## 모든 적의 부모. 새 적을 만들 때는 이 파일을 상속해서 필요한 함수만 덮어쓴다.
## (scripts/battle/enemies/ 안의 파일들을 예시로 볼 것)
##
## b = 전투 화면(battle.gd). 자주 쓰는 것:
##   b.add(위치, 속도, 반지름, 색, 모양)      탄 하나 추가 (Bullet 을 돌려준다)
##   b.ring(중심, 개수, 속력, 반지름, 색, 시작각)  원형으로 퍼지는 탄
##   b.aim(위치)                              그 위치에서 하트를 향하는 각도
##   b.level()                                난이도 단계 (0 쉬움, 1 보통, 2 어려움). 높은 난이도에서만 더하는 탄에 쓴다
##   b.dense(개수)                            한 묶음의 탄 개수를 난이도에 맞게 늘린 값 (b.ring 은 알아서 늘어난다)
##   b.burst(탄, 개수, 속력, 반지름, 색)       그 탄을 터뜨려 여러 조각으로 (분열)
##   b.laser(시작점, 각도, 예고 시간, 발사 시간, 굵기, 색)   레이저
##   b.hurt()                                 하트에게 피해 (안전 구역 밖에 있을 때 등)
##   b.effect("hit", 위치, 길이, 배율)          시트 효과 (종류는 scripts/art/fx_sheet.gd 의 SHEETS)
##   b.dark = 70.0                            이번 공격은 어둠 속 (숫자 = 보이는 반지름)
##   b.beat_hit / b.beat_i                    박자가 바뀐 순간 true / 몇 번째 박자인지 (bpm 을 정한 적만)
##   b.box / b.soul / b.turn / b.attack_t     하트가 움직이는 범위(보통 전장 전체 300×480) / 하트 위치 / 몇 번째 턴 / 이번 공격이 시작된 뒤 흐른 시간
##   await b.say([...])                       오른쪽 대사 칸에 문장 출력
##   var i = await b.choose([...])            선택지

var id := ""
var name := "???"
var max_hp := 20
var hp := 20
var atk := 3
var def := 0
var exp_reward := 3
var boss := false
var music := "battle"
var can_flee := true
var spareable := false          # true 가 되면 '화해 > 살려 주기'가 통한다
var acts: Array = ["살펴보기"]
var bg := Color(0.35, 0.1, 0.3)  # 배경 모눈 색
var bpm := 0.0                   # 0 보다 크면 음악 박자에 맞춘 전투 (b.beat_hit, b.beat_i 사용)
var pt := 0.0                    # 패턴용 타이머
var spin := 0.0
## 전투 시작 연출: 대화창이 정사각형으로 넓어질 때 들어오는 방식
##   "fly"  = 대화창 안의 작은 아이콘이 전투 자리로 날아 들어온다
##   "fade" = 전투 자리에서 서서히 나타난다
var enter_player := "fly"
var enter_enemy := "fade"

# 전투 화면에 쓰는 그림과 글 (전부 비워 둬도 된다). 그림 이름은 art/battle_ui/ 안의 PNG 이름 (확장자 없이).
var panel_name := ""             # 왼쪽 칸에 크게 쓰는 이름. 비우면 name
var title := ""                  # 이름 아래 수식어 (예: "안드로메다 237번 행성에서 온 외계인 선생")
var stage := ""                  # 왼쪽 칸 아래에 쓰는 장소 (예: "집합과 명제의 방")
var portrait := ""               # 초상화 (128×128). 비우면 draw() 로 그린 모습을 칸에 넣는다
var moods := ""                  # 표정 그림 폴더 (01-joy, 02-anger, 03-sadness, 04-flustered, 05-surprise, 06-cold, 07-determined)
var sprite := ""                 # 전장에 서 있는 모습. 비우면 draw() 로 그린다
var field := ""                  # 전장 바탕 (300×480). 비우면 bg 색의 흐르는 모눈
var sway := 50.0                 # 패턴 동안 좌우로 움직이는 폭. 0 이면 제자리


## enemies.gd 에서 같은 스크립트를 여러 id 로 쓸 때 (예: 과목별 시험지)
func setup(_enemy_id: String) -> void:
	pass


func intro() -> String:
	return "* %s이(가) 나타났다!" % name


func flavor(_b) -> String:
	return "* %s이(가) 이쪽을 보고 있다." % name


## 공격 직전에 말풍선으로 하는 말. "" 이면 말풍선 없이 바로 공격.
func bubble(_b) -> String:
	return ""


## '대화'에서 i번째를 골랐을 때. 안에서 await b.say([...]) 를 쓴다.
func on_act(b, _i: int) -> void:
	await b.say(["* 아무 일도 일어나지 않았다."])


## 패턴이 끝났을 때, 그 패턴 동안 플레이어의 탄에 맞았다면 한 번 불린다 (_dmg = 그동안 깎인 HP)
func on_hurt(_b, _dmg: int) -> void:
	pass


func on_graze(_b) -> void:
	pass


## 패턴 시작. b.attack_len(초), b.attack_box, b.note 를 바꿀 수 있다.
## 패턴은 attack_len 초가 지나거나, 플레이어가 Z 로 쏴서 HP 한 칸을 다 깎으면 끝난다.
func begin_attack(_b) -> void:
	pass


## 공격 중 매 프레임. 여기서 탄을 만든다.
func update_attack(_b, _delta: float) -> void:
	pass


func end_attack(_b) -> void:
	pass


## 공격 중 상자 위에 덧그릴 것 (안전 구역, 렌즈 등). ci 는 전투 화면.
func draw_attack(_b) -> void:
	pass


func not_yet_text() -> Array:
	return ["* 화해하려 했다.", "* 하지만 %s은(는) 아직 물러설 마음이 없다." % name]


func spare_text() -> Array:
	return ["* %s와(과) 화해했다." % name]


func kill_text() -> Array:
	return ["* %s은(는) 흩어져 사라졌다..." % name]


func draw(_ci: CanvasItem, _pos: Vector2, _t: float, _flash: float, _alpha: float) -> void:
	pass


## 내 탄이 맞는 자리들 (전장 좌표). 기본은 적 한 마리 = enemy_pos 하나.
## 여럿으로 갈라지는 적(바이러스)은 그려진 자리마다 하나씩 돌려준다.
func hit_points(b) -> Array:
	return [b.enemy_pos]


## 전장에 은수 초상과 같은 그림을 그린다 (art/battle_ui/px2/mon/<name>.png, tools/make_battle_sprites.py).
## px2 그림이라 화면에서 2배로 보이게 enemy_view 의 배율을 되돌려 그린다. k 는 크기 배율.
static var _pic_cache := {}
func battle_pic(ci: CanvasItem, name: String, pos: Vector2, t: float, fl: float, alpha: float, k := 1.0, bob := true) -> void:
	var path := "res://art/battle_ui/px2/mon/%s.png" % name
	if not _pic_cache.has(path):
		_pic_cache[path] = load(path) if ResourceLoader.exists(path) else null
	var tex: Texture2D = _pic_cache[path]
	if tex == null:
		return
	var vs: float = (ci as Node2D).scale.x if ci is Node2D else 1.0
	var s := 2.0 * k / maxf(vs, 0.01)
	var y := roundf(sin(t * 2.0)) * 2.0 if bob else 0.0
	ci.draw_set_transform(pos + Vector2(0, y / maxf(vs, 0.01)), 0.0, Vector2(s, s))
	var c := Color(3, 3, 3, alpha) if fl > 0.0 else Color(1, 1, 1, alpha)
	ci.draw_texture(tex, -tex.get_size() / 2.0, c)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
