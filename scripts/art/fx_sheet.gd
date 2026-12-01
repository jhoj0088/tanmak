extends RefCounted
## 효과 스프라이트 시트 (assets/fx/). pixelfx(https://github.com/patch-gg/pixelfx, MIT)로 뽑은 PNG를 그린다.
## 시트는 같은 크기 칸이 격자로 놓인 모양이라 칸 크기·열 수·프레임 수만 알면 된다 (값은 같은 이름 .json 의 meta.pixelfx).
## 전투는 위에서 내려다보는 탄막이라, 바닥선·중력이 있는 옆모습 효과 대신 사방으로 퍼지는 효과만 쓴다.
##
## 새 효과 넣기 (pixelfx 폴더에서, 색은 scripts/art/palette.gd 의 값으로):
##   node tools/render.mjs ui/heart-lost --sheet --no-actor --opts '{"palette":["#2b2338","#7a1f30","#bd2d43","#e0566a","#ece7dc","#fbfaf6"]}'
##   → 나온 .png / .json 을 assets/fx/ 에 넣고 아래 SHEETS 에 한 줄 추가.
##   "from" / "len" 을 주면 시트의 일부 구간(초)만 쓴다.
## 쓰기:  FxSheet.draw(ci, "hit", 위치, 지난 시간, 배율, 투명도)   /   FxSheet.length("hit")

const HEART := preload("res://assets/fx/heart_lost.png")

const SHEETS := {
	# 하트 피격: 하트가 하얗게 번쩍이며 불꽃이 튀는 구간 (ui/heart-lost 0.15~0.5초, UI_SIGNAL 계열)
	"hit": {"tex": HEART, "size": Vector2(96, 88), "cols": 7, "frames": 46, "fps": 30.0, "loop": false, "pivot": Vector2(48, 34), "from": 0.15, "len": 0.35},
	# 하트가 깨져 흩어짐: 게임 오버용 (ui/heart-lost 전체)
	"heart_break": {"tex": HEART, "size": Vector2(96, 88), "cols": 7, "frames": 46, "fps": 30.0, "loop": false, "pivot": Vector2(48, 34)},
	# 폭탄: 빛이 터지며 고리가 바깥으로 퍼지는 구간 (explosions/implosion 1.0초~, SKY 계열)
	"bomb": {"tex": preload("res://assets/fx/implosion.png"), "size": Vector2(208, 184), "cols": 7, "frames": 51, "fps": 30.0, "loop": false, "pivot": Vector2(104, 92), "from": 1.0, "len": 0.65},
	# 살려 주기: 빛과 함께 깃털이 사방으로 흩날림 (holy/feather-burst, PILLAR 계열)
	"spare": {"tex": preload("res://assets/fx/feather_burst.png"), "size": Vector2(160, 160), "cols": 10, "frames": 91, "fps": 30.0, "loop": false, "pivot": Vector2(80, 60), "len": 2.4},
}


## 효과 길이(초). "len" 이 없으면 시트 한 번 길이.
static func length(id: String) -> float:
	var s: Dictionary = SHEETS[id]
	return s.get("len", s["frames"] / s["fps"])


## pos 가 효과의 기준점(pivot)에 오게 그린다. 한 번짜리 효과가 끝났으면 아무것도 그리지 않는다.
static func draw(ci: CanvasItem, id: String, pos: Vector2, t: float, scale := 1.0, alpha := 1.0) -> void:
	var s: Dictionary = SHEETS[id]
	var n: int = s["frames"]
	var f := int((t + s.get("from", 0.0)) * s["fps"])
	if s["loop"]:
		f = posmod(f, n)
	elif f >= n or f < 0:
		return
	var size: Vector2 = s["size"]
	var region := Rect2(Vector2(f % int(s["cols"]), f / int(s["cols"])) * size, size)
	var dest := Rect2((pos - Vector2(s["pivot"]) * scale).round(), size * scale)
	ci.draw_texture_rect_region(s["tex"], dest, region, Color(1, 1, 1, alpha))
