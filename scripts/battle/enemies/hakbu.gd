extends "res://scripts/battle/enemy_base.gd"
## 학생부 선생 — 이스터 에그 보스. 여자 화장실 문을 열면 비명 소리를 듣고 나타난다.
## 흰머리 섞인 2:8 가르마, 두꺼운 사각 안경, 빨간 '선도' 완장, 원목 지시봉. 웃는 얼굴을 본 학생이 없다.
##
## 공격 4종:
##   1) 벌점 카드     '벌' 카드가 줄지어 떨어진다. 한 칸만 비어 있다
##   2) 지시봉        지시봉 두 개가 상자를 훑는다 + 느린 조준탄
##   3) 반성문 원고지  원고지 한 줄(글자 칸)이 옆으로 지나간다. 빈칸으로 빠져나간다
##   4) 훈화 말씀     '학생은학생다워야' 글자가 소용돌이로 퍼진다
## 살려 주는 방법: 진심으로 사과하고, 솔직하게 사정을 말하고, 반성문을 끝까지 쓴다 (순서 무관).

const SPEECH := "학생은학생다워야지복장단정두발단정바른생활"
const ESSAY := "반성합니다다시는그러지않겠습니다"

var apologized := false
var explained := false
var wrote := false
var angry := false
var hurt := false
var pattern := 0
var wave := 0
var char_i := 0
var gap := 2
var aim_t := 0.0


func _init() -> void:
	id = "hakbu"
	name = "학생부 선생"
	title = "웃는 얼굴을 본 학생이 없다"
	stage = "여자 화장실 앞"
	max_hp = 150
	hp = 150
	atk = 4
	def = 1
	exp_reward = 30
	boss = true
	music = "boss"
	can_flee = false
	bg = Color(0.34, 0.1, 0.13)
	acts = ["살펴보기", "사과하기", "사정 설명하기", "반성문 쓰기"]


func intro() -> String:
	return "* 학생부 선생이 지시봉으로 바닥을 탁 쳤다!"


func _progress() -> int:
	return int(apologized) + int(explained) + int(wrote)


func _check_spare() -> void:
	if _progress() >= 3 and not spareable:
		spareable = true
		Snd.play("correct")


func flavor(_b) -> String:
	if spareable:
		return "* 학생부 선생이 지시봉을 겨드랑이에 끼웠다. (화해할 수 있다)"
	if hp < max_hp / 3:
		return "* 학생부 선생의 안경이 조금 흘러내렸다. 바로 고쳐 쓴다."
	return ["* 학생부 선생이 내 명찰을 노려본다.", "* 어딘가에서 아까 그 여학생이 '변태!'라고 외치는 소리가 들린다.",
			"* 학생부 선생의 완장이 형광등 아래에서 번쩍인다.", "* 한 일: %d / 3  (사과 · 사정 설명 · 반성문)" % _progress()][randi() % 4]


func bubble(b) -> String:
	pattern = (b.turn - 1) % 4
	if spareable:
		return "...됐다.\n반성문은 내일 아침까지\n학생부로 가져와라."
	var head := ""
	if angry:
		head = "말대꾸는 벌점 추가!\n"
	elif hurt:
		head = "어디서 선생님한테!\n"
	hurt = false
	match pattern:
		0:
			return head + "벌점이다.\n하나, 둘, 셋...\n세다 보면 끝이 없군."
		1:
			return head + "지시봉 끝을 봐라.\n여기! 여기! 그리고\n여기도 문제다!"
		2:
			return head + "반성문 원고지 열 장.\n한 칸도 비우지 말고\n꽉 채워 와라."
		_:
			return head + "자, 훈화 말씀이 있겠다.\n...길다. 각오해라."


func on_hurt(_b, _dmg: int) -> void:
	hurt = true


func on_act(b, i: int) -> void:
	match i:
		0:
			await b.say(["* 학생부 선생 - 공격 4 방어 1", "* 학생부 선생님이다. 복도에서 발소리만 들려도 모두 명찰을 고쳐 단다.",
				"* 진심으로 사과하고, 사정을 솔직히 말하고, 반성문을 끝까지 쓰면 물러날지도 모른다."])
		1:
			if apologized:
				await b.say(["* 이미 사과했다. 같은 말을 또 하면 성의 없어 보인다."])
				return
			await b.say(["학생부 선생: 할 말 있나."])
			var k: int = await b.choose(["정말 죄송합니다!", "저 아무것도 못 봤습니다", "급해서 그랬습니다"])
			if k == 0:
				apologized = true
				Snd.play("correct")
				await b.say(["* 허리를 90도로 숙였다.", "학생부 선생: ...목소리에 진심은 있군."])
			else:
				angry = true
				Snd.play("wrong")
				await b.say(["학생부 선생: 그건 사과가 아니라 변명이다!", "* (다음 공격이 거세진다)"])
		2:
			if explained:
				await b.say(["* 사정은 이미 말했다. 학생부 선생이 수첩에 적어 두었다."])
				return
			await b.say(["학생부 선생: 여자 화장실 문을 왜 열었지?"])
			var k2: int = await b.choose(["...그냥 궁금했습니다", "남자 화장실인 줄 알았습니다", "누가 들어가 보라고 했습니다"])
			if k2 == 0:
				explained = true
				Game.logic += 1
				Snd.play("correct")
				await b.say(["* 있는 그대로 말했다. 얼굴이 화끈거린다.", "학생부 선생: ...한심하지만, 솔직하군. 거짓말보다는 낫다. (논리 +1)"])
			else:
				angry = true
				Snd.play("wrong")
				await b.say(["학생부 선생: 문에 분홍색으로 크게 그려져 있는데? 거짓말은 벌점 두 배다!", "* (다음 공격이 거세진다)"])
		3:
			if wrote:
				await b.say(["* 반성문은 이미 냈다. 원고지 열 장이 빼곡하다."])
				return
			await b.say(["* 원고지를 받아 들었다. 마지막 줄에는 뭐라고 쓸까?"])
			var k3: int = await b.choose(["다시는 그러지 않겠습니다.", "그래도 궁금하긴 했습니다.", "(빈칸으로 둔다)"])
			if k3 == 0:
				wrote = true
				Snd.play("correct")
				await b.say(["* 마지막 칸까지 꾹꾹 눌러 썼다.", "학생부 선생: 글씨는 엉망인데... 끝까지 썼군."])
			else:
				angry = true
				Snd.play("wrong")
				await b.say(["학생부 선생: 다시 써 와라! 처음부터!", "* (다음 공격이 거세진다)"])
	_check_spare()


func begin_attack(b) -> void:
	b.attack_len = 5.0 if spareable else 8.0
	pt = 0.3
	wave = 0
	aim_t = 1.0
	gap = randi() % 5
	if spareable:
		return
	if pattern == 1:
		var box: Rect2 = b.attack_box
		for side in 2:
			var from := Vector2(box.position.x + box.size.x * (0.15 if side == 0 else 0.85), box.position.y - 8)
			var base := PI * 0.5
			var l = b.laser(from, base, 1.0, b.attack_len, 16, Color(0.85, 0.6, 0.3))
			l.length = 520.0
			l.data["base"] = base
			l.data["ph"] = side * PI
			l.fn = func(q, _d): q.angle = q.data["base"] + sin(q.age * 1.3 + q.data["ph"]) * 0.55


func end_attack(_b) -> void:
	angry = false


func update_attack(b, delta: float) -> void:
	var k: float = b.hard() * (1.25 if angry else 1.0) * (1.1 if hp < max_hp / 3 else 1.0)
	var box: Rect2 = b.box
	pt -= delta
	if spareable:
		if pt <= 0.0:
			pt = 0.9
			_glyph(b, Vector2(randf_range(box.position.x + 20, box.end.x - 20), box.position.y - 10), Vector2(0, 70), ESSAY)
		return
	match pattern:
		0:
			# 벌점 카드: 다섯 칸 중 한 칸만 비운 줄이 떨어진다. 빈칸은 한 칸씩 옮겨 간다
			if pt <= 0.0:
				pt = 0.95 / k
				wave += 1
				gap = clampi(gap + [-1, 1][randi() % 2], 0, 4)
				var w5 := box.size.x / 5.0
				for j in 5:
					if j == gap:
						continue
					var bl = b.add(Vector2(box.position.x + w5 * (j + 0.5), box.position.y - 12), Vector2(0, 105.0 * k), 11, Color(0.9, 0.2, 0.25), 2)
					bl.text = "벌"
				if b.level() >= 2 and wave % 2 == 0:
					var src: Vector2 = b.enemy_pos + Vector2(0, 40)
					b.add(src, Vector2.RIGHT.rotated(b.aim(src)) * 95.0 * k, 5, Color(1.0, 0.8, 0.8))
		1:
			# 지시봉(레이저)은 begin_attack 에서. 여기서는 느린 조준탄
			aim_t -= delta
			if aim_t <= 0.0:
				aim_t = 1.1 / k
				var src2: Vector2 = b.enemy_pos + Vector2(30, 30)
				for s in [-0.18, 0.0, 0.18]:
					b.add(src2, Vector2.RIGHT.rotated(b.aim(src2) + s) * 85.0 * k, 5, Color(1.0, 0.85, 0.5), 1)
		2:
			# 반성문 원고지: 글자 칸이 한 줄로 옆에서 지나간다. 한 칸만 비어 있다
			if pt <= 0.0:
				pt = 1.25 / k
				wave += 1
				var ltr := wave % 2 == 0
				var rows := 7
				var hole := randi() % rows
				var hgt := box.size.y / rows
				for j in rows:
					if j == hole:
						continue
					var x: float = box.position.x - 14 if ltr else box.end.x + 14
					var y := box.position.y + hgt * (j + 0.5)
					_glyph(b, Vector2(x, y), Vector2(90.0 * k * (1 if ltr else -1), 0), ESSAY)
		_:
			# 훈화 말씀: 소용돌이로 퍼지는 글자
			if pt <= 0.0:
				pt = 0.16 / k
				spin += 0.42
				var c: Vector2 = b.enemy_pos + Vector2(0, 50)
				for j in 2:
					_glyph(b, c, Vector2.RIGHT.rotated(spin + PI * j) * 80.0 * k, SPEECH)


func _glyph(b, pos: Vector2, vel: Vector2, src: String) -> void:
	var bl = b.add(pos, vel, 9, Color(1.0, 0.92, 0.85), 2)
	bl.text = src[char_i % src.length()]
	char_i += 1


func not_yet_text() -> Array:
	return ["* 화해하려 했다.", "* 학생부 선생: '지도가 아직 안 끝났다!' (사과하고, 사정을 말하고, 반성문을 써 보자)"]


func kill_text() -> Array:
	return ["* 학생부 선생이 안경을 벗고 비틀거렸다.", "* '...내일 아침, 학생부로.' 그 말만은 끝까지 또렷했다."]


func spare_text() -> Array:
	return ["* 학생부 선생이 지시봉을 내려놓고 긴 한숨을 쉬었다."]


func draw(ci: CanvasItem, pos: Vector2, t: float, fl: float, alpha: float) -> void:
	battle_pic(ci, "hakbu", pos, t, fl, alpha, 1.0, false)
