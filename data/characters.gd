extends RefCounted
## 캐릭터 등록부. 대사의 "이름: ..." 에서 이름을 찾아 이름표 색과 초상화를 정한다.
##
## 초상화 (대화창 위에 서는 역전재판식 상반신) 넣는 법 — 코드는 건드리지 않아도 된다:
##   art/portraits/<id>.png            기본 표정      예) art/portraits/bjkim.png
##   art/portraits/<id>_<표정>.png     표정           예) art/portraits/phage_anger.png  ← 대사 "파지 T4(분노): ..." (MOOD_FILE)
##   규격: 96×96 (2배 픽셀로 화면 192×192), 투명 배경 PNG, 아래 끝이 대화창 위에 닿는다.
##         배경을 칠한 네모 그림을 넣으면 자동으로 흰 액자가 둘러진다.
##   주인공은 id "player". 그림이 없는 캐릭터는 초상화 없이 명패만 나온다.
##   아직 96×96 이 없는 캐릭터는 FALLBACK_FACE 의 전투용 64×64 그림을 대신 쓴다.
##
##   "tab"  이름표 바탕색      "ink"  이름표 글자색 (없으면 PAPER)
const P = preload("res://scripts/art/palette.gd")

const LIST := {
	"나머지": {"id": "namoji", "tab": P.LIME_500, "ink": P.DAY_INK},
	"절규": {"id": "junkyu", "tab": P.BLUE_500},
	"KJ BIM": {"id": "bjkim", "tab": P.BENCH_500},
	"주T": {"id": "jut", "tab": P.WOOD_700},
	"코어": {"id": "core", "tab": P.VIOLET_500},
	"교장": {"id": "principal", "tab": P.PILLAR_500, "ink": P.DAY_INK},
	"엄마": {"id": "mom", "tab": P.PEACH_500, "ink": P.DAY_INK},
	"천문 선생": {"id": "astro", "tab": P.NIGHT_900},
	"렌즈 선생": {"id": "lens", "tab": P.BLUE_500},
	"파지 T4": {"id": "phage", "tab": P.VIOLET_300},
	"GIL": {"id": "gil", "tab": P.SIGNAL},
	"반 친구": {"id": "classmate", "tab": P.WALL_500, "ink": P.DAY_INK},
	"책벌레": {"id": "bookworm", "tab": P.WOOD_500},
	"카레 냄비": {"id": "curry", "tab": P.PEACH_500, "ink": P.DAY_INK},
	"로봇": {"id": "robot", "tab": P.WALL_500, "ink": P.DAY_INK},
	"가로등": {"id": "lamp", "tab": P.PILLAR_500, "ink": P.DAY_INK},
	"무한대": {"id": "infinity", "tab": P.VIOLET_500},
	"거울 속의 나": {"id": "mirror", "tab": P.WOOD_700},
	"효소 가위": {"id": "enzyme", "tab": P.PEACH_500, "ink": P.DAY_INK},
	"세탁기": {"id": "washer", "tab": P.BLUE_500},
	"휴지통": {"id": "trash", "tab": P.WALL_500, "ink": P.DAY_INK},
	"개구리 #7": {"id": "frog", "tab": P.LIME_700},
	"졸업한 선배": {"id": "ghost_senior", "tab": P.VIOLET_300},
	"학생부 선생": {"id": "hakbu", "tab": P.SIGNAL},
	"여학생": {"id": "girl", "tab": P.PEACH_500, "ink": P.DAY_INK},
	"???": {"id": "unknown", "tab": P.DAY_MUTED},
}

## 등록되지 않은 이름에 돌아가며 쓰는 색 (이름이 같으면 늘 같은 색)
const FALLBACK := [P.VIOLET_300, P.BENCH_500, P.WOOD_500, P.BLUE_500, P.LIME_700, P.VIOLET_500]


static func tab_color(name: String) -> Color:
	if LIST.has(name):
		return LIST[name]["tab"]
	return FALLBACK[absi(hash(name)) % FALLBACK.size()]


static func tab_ink(name: String) -> Color:
	if LIST.has(name) and LIST[name].has("ink"):
		return LIST[name]["ink"]
	return P.PAPER


## 96×96 초상화가 아직 없을 때 대신 쓰는 그림 (전투 화면 옆 칸의 64×64)
const FALLBACK_FACE := {
	"bjkim": "res://art/battle_ui/px2/bjkim_portrait.png",
	"player": "res://art/battle_ui/px2/player_portrait_m.png",
}
const PORTRAIT_DIR := "res://art/portraits/"

## 대사의 한글 표정 → 파일 이름. "파지 T4(분노): ..." 는 art/portraits/phage_anger.png 를 쓴다.
## (보스 7명 표정 그림: artworks/boss-expressions 에서 옮겨 온 것. 나머지는 tools/namoji_portrait.py 로 그린 5종)
const MOOD_FILE := {
	"기쁨": "joy", "웃음": "joy", "분노": "anger", "화남": "anger", "슬픔": "sadness", "당황": "flustered",
	"놀람": "surprise", "냉정": "cold", "결의": "determined",
}

static var _faces := {}      # "id|표정" -> Texture2D 또는 null
static var _framed := {}     # Texture2D -> 배경이 칠해진 그림인가


## 이름 → id ("나머지" → "namoji"). 주인공 이름은 "player". 등록되지 않았으면 "".
static func id_of(name: String) -> String:
	if name == "":
		return ""
	if name == Game.player_name:
		return "player"
	return LIST[name]["id"] if LIST.has(name) else ""


## 초상화 그림. 표정 그림 → 기본 그림 → 대신 쓰는 그림 순서로 찾고, 없으면 null.
static func portrait(name: String, mood := "") -> Texture2D:
	var id := id_of(name)
	if id == "":
		return null
	var key := id + "|" + mood
	if _faces.has(key):
		return _faces[key]
	var paths: Array = []
	if mood != "":
		paths.append(PORTRAIT_DIR + id + "_" + MOOD_FILE.get(mood, mood) + ".png")
	paths.append(PORTRAIT_DIR + id + ".png")
	if FALLBACK_FACE.has(id):
		paths.append(FALLBACK_FACE[id])
	var tex: Texture2D = null
	for p in paths:
		if ResourceLoader.exists(p):
			tex = load(p)
			break
	_faces[key] = tex
	return tex


## 네 귀퉁이가 칠해져 있으면 "네모 사진"으로 보고 액자를 두른다 (투명 배경 상반신은 false)
static func portrait_framed(tex: Texture2D) -> bool:
	if not _framed.has(tex):
		var img := tex.get_image()
		_framed[tex] = img != null and img.get_pixel(0, 0).a > 0.5 and img.get_pixel(img.get_width() - 1, 0).a > 0.5
	return _framed[tex]
