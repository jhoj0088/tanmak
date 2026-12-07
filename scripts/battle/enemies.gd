extends RefCounted
## 적 목록. 새 적 파일을 만들면 여기에 한 줄 추가한다.

const LIST := {
	"empty_set": "res://scripts/battle/enemies/empty_set.gd",
	"venn": "res://scripts/battle/enemies/venn.gd",
	"swan": "res://scripts/battle/enemies/swan.gd",
	"owl": "res://scripts/battle/enemies/owl.gd",
	"redpen": "res://scripts/battle/enemies/redpen.gd",
	# 2챕터
	"flies": "res://scripts/battle/enemies/flies.gd",
	"butterfly": "res://scripts/battle/enemies/butterfly.gd",
	"virus": "res://scripts/battle/enemies/virus.gd",
	"phage": "res://scripts/battle/enemies/phage.gd",
	# 3챕터
	"photon": "res://scripts/battle/enemies/photon.gd",
	"prism": "res://scripts/battle/enemies/prism.gd",
	"lens": "res://scripts/battle/enemies/lens.gd",
	# 4챕터
	"alarm": "res://scripts/battle/enemies/alarm.gd",
	"jut": "res://scripts/battle/enemies/jut.gd",
	# 5챕터: 같은 스크립트를 과목별로
	"exam_math": "res://scripts/battle/enemies/exam.gd",
	"exam_bio": "res://scripts/battle/enemies/exam.gd",
	"exam_phys": "res://scripts/battle/enemies/exam.gd",
	"exam_hanja": "res://scripts/battle/enemies/exam.gd",
	# 6챕터
	"core": "res://scripts/battle/enemies/core.gd",
	"principal": "res://scripts/battle/enemies/principal.gd",
	# 확장판 잡몹
	"infinity": "res://scripts/battle/enemies/infinity.gd",
	"enzyme": "res://scripts/battle/enemies/enzyme.gd",
	"curry": "res://scripts/battle/enemies/curry.gd",
	"mirror": "res://scripts/battle/enemies/mirror.gd",
	"washer": "res://scripts/battle/enemies/washer.gd",
	"trash": "res://scripts/battle/enemies/trash.gd",
	"frog": "res://scripts/battle/enemies/frog.gd",
	# 5챕터 「천문대」
	"meteor": "res://scripts/battle/enemies/meteor.gd",
	"lamp": "res://scripts/battle/enemies/lamp.gd",
	"astro": "res://scripts/battle/enemies/astro.gd",
	# 이스터 에그: 여자 화장실
	"hakbu": "res://scripts/battle/enemies/hakbu.gd",
}


static func create(id: String):
	if not LIST.has(id):
		push_error("없는 적: " + id)
		return null
	var e = load(LIST[id]).new()
	e.setup(id)
	# 은수가 그린 초상화 (art/battle_ui/portraits/<id>.png, 128×128). 적 스크립트가 따로 정하지 않았으면 이것을 쓴다.
	# 보스는 표정 7가지(portraits/moods/<id>/01-joy.png ...)도 있어서 전투 상황에 따라 바뀐다 (battle_hud.gd 의 _mood_portrait).
	if e.portrait == "" and ResourceLoader.exists("res://art/battle_ui/portraits/%s.png" % id):
		e.portrait = "portraits/" + id
		if ResourceLoader.exists("res://art/battle_ui/portraits/moods/%s/01-joy.png" % id):
			e.moods = "portraits/moods/" + id
	return e
