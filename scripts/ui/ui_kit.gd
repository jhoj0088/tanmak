extends RefCounted
## 화면 UI 를 그리는 공용 부품. 모든 창이 같은 틀·같은 색을 쓰게 한다.
##   const UI = preload("res://scripts/ui/ui_kit.gd")
##   UI.panel(self, rect, UI.DAY)
##
## 규칙 (docs/RESTRUCTURE.md 2장, 5장)
##   - 필드 UI(대화·선택지·메뉴·지도·타이틀)는 BOX: 검은 바탕 + 흰 테두리 (언더테일식 창).
##     전투 UI 는 NIGHT. DAY(공책·종이)는 전투의 말풍선처럼 종이가 필요한 곳에만 남아 있다.
##   - 동그라미·사선은 draw_circle / draw_line 대신 disc / ring / seg 로 2픽셀 칸에 찍는다.
##   - 선과 모서리는 2픽셀 단위 (그림 1픽셀 = 화면 2×2). 좌표는 짝수로 맞춘다.
##   - 색은 palette.gd 의 값만 쓴다.
const P = preload("res://scripts/art/palette.gd")

const DAY := {
	"bg": P.DAY_BG, "panel": P.DAY_PANEL, "panel2": P.DAY_PANEL_2,
	"ink": P.DAY_INK, "muted": P.DAY_MUTED,
	"line": P.DAY_LINE, "edge": P.DAY_LINE_STRONG,
	"accent": P.UI_ACCENT, "accent_text": P.DAY_ACCENT_TEXT, "on_accent": P.DAY_INK,
	"accent2": P.DAY_ACCENT_2, "signal": P.DAY_SIGNAL,
	"shadow": Color(P.NIGHT_950, 0.35),
}
const NIGHT := {
	"bg": P.NIGHT_950, "panel": P.UI_BG, "panel2": P.UI_PANEL,
	"ink": P.UI_INK, "muted": P.UI_MUTED,
	"line": P.UI_LINE_SOFT, "edge": P.UI_LINE,
	"accent": P.UI_ACCENT, "accent_text": P.UI_ACCENT, "on_accent": P.DAY_INK,
	"accent2": P.UI_ACCENT_2, "signal": P.UI_SIGNAL,
	"shadow": Color(P.NIGHT_950, 0.5),
}

## 언더테일식 창: 검은 바탕, 흰 테두리 4px, 모서리는 각지게. 선택된 글자는 노랑.
const BOX := {
	"bg": P.NIGHT_950, "panel": P.NIGHT_950, "panel2": P.UI_BG,
	"ink": P.PAPER, "muted": P.UI_MUTED,
	"line": P.UI_LINE_SOFT, "edge": P.UI_LINE,
	"accent": P.UI_ACCENT, "accent_text": P.UI_ACCENT, "on_accent": P.DAY_INK,
	"accent2": P.UI_ACCENT_2, "signal": P.UI_SIGNAL,
	"shadow": P.NIGHT_950,
	"border": 4.0, "cut": 0.0, "outline": true,
}

const LH := 30.0      # 큰 글씨 줄 높이
const LH_S := 16.0    # 작은 글씨 줄 높이


## 좌표를 2픽셀 격자에 맞춘다
static func snap(r: Rect2) -> Rect2:
	return Rect2((r.position / 2.0).round() * 2.0, (r.size / 2.0).round() * 2.0)


## 모서리를 2픽셀 깎은 네모 (도트 느낌의 둥근 모서리)
static func chip(ci: CanvasItem, r: Rect2, col: Color, cut := 2.0) -> void:
	if cut <= 0.0:
		ci.draw_rect(r, col)
		return
	ci.draw_rect(Rect2(r.position.x + cut, r.position.y, r.size.x - cut * 2.0, r.size.y), col)
	ci.draw_rect(Rect2(r.position.x, r.position.y + cut, r.size.x, r.size.y - cut * 2.0), col)


## 기본 창. th 는 BOX / DAY / NIGHT.
##   BOX  : 바깥 검은 선 2px + 흰 테두리(border) + 검은 바탕. border 를 넘기면 그 굵기로 (작은 창은 2).
##   그 외: 그림자 + 테두리 2px + 바탕, 모서리 2px 깎기.
static func panel(ci: CanvasItem, rect: Rect2, th: Dictionary, fill = null, shadow := true, border := -1.0) -> void:
	var r := snap(rect)
	var b: float = th.get("border", 2.0) if border < 0.0 else border
	var cut: float = th.get("cut", 2.0)
	if th.get("outline", false):
		chip(ci, r.grow(2), th["shadow"], cut)
	elif shadow:
		chip(ci, Rect2(r.position + Vector2(4, 4), r.size), th["shadow"], cut)
	chip(ci, r, th["ink"], cut)
	chip(ci, r.grow(-b), th["panel"] if fill == null else fill, cut)


## 창 안의 가라앉은 칸 (얇은 테두리)
static func well(ci: CanvasItem, rect: Rect2, th: Dictionary) -> void:
	var r := snap(rect)
	chip(ci, r, th["edge"])
	chip(ci, r.grow(-2), th["panel2"])


## 공책 줄: 창 안쪽에 가로줄을 긋는다. first_y 는 첫 줄의 y, step 은 간격.
static func ruled(ci: CanvasItem, rect: Rect2, th: Dictionary, first_y: float, step := LH, margin := 12.0) -> void:
	var y := first_y
	while y < rect.end.y - 8.0:
		ci.draw_rect(Rect2(rect.position.x + margin, y, rect.size.x - margin * 2.0, 2), Color(th["line"], 0.55))
		y += step


## 이름표: 창 위에 얹는 색 딱지. 글자 폭에 맞춰 그리고, 차지한 네모를 돌려준다.
static func tab(ci: CanvasItem, pos: Vector2, text: String, bg: Color, ink: Color, th: Dictionary, size := 12) -> Rect2:
	var f: Font = Game.font
	var w := ceilf(f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2.0) * 2.0
	var h := 22.0 if size <= 12 else 34.0
	var r := Rect2(pos.x, pos.y, w + 20.0, h)
	chip(ci, r, th["ink"])
	chip(ci, r.grow(-2), bg)
	ci.draw_rect(Rect2(r.position.x + 4, r.position.y + 2, r.size.x - 8, 2), Color(P.PAPER, 0.35))   # 윗면 빛
	ci.draw_string(f, Vector2(r.position.x + 10, r.position.y + (16.0 if size <= 12 else 25.0)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)
	return r


## 선택된 줄 뒤에 까는 노란 띠
static func highlight(ci: CanvasItem, rect: Rect2, th: Dictionary) -> void:
	if th.get("outline", false):
		return          # BOX: 띠를 깔지 않는다. 고른 줄은 pick() 색(노랑)으로 쓴다.
	var r := snap(rect)
	chip(ci, r, th["accent"])
	ci.draw_rect(Rect2(r.position.x + 2, r.end.y - 2, r.size.x - 4, 2), Color(P.PILLAR_500, 0.9))


## 목록 글자색: 고른 줄 / 나머지 줄. BOX 는 노랑 / 흰색 (언더테일), 종이 테마는 진한 글자 / 흐린 글자.
static func pick(th: Dictionary, selected: bool, dim := false) -> Color:
	if th.get("outline", false):
		return th["accent"] if selected else (th["muted"] if dim else th["ink"])
	return th["ink"] if (selected or not dim) else th["muted"]


## 도트 하트 (선택 커서, 영혼). 7×6 칸을 px 크기 네모로 찍는다. pos 는 왼쪽 위.
const HEART_ROWS := ["0110110", "1111111", "1111111", "0111110", "0011100", "0001000"]

static func heart(ci: CanvasItem, pos: Vector2, col: Color, px := 2.0) -> void:
	for y in HEART_ROWS.size():
		var row: String = HEART_ROWS[y]
		for x in row.length():
			if row[x] == "1":
				ci.draw_rect(Rect2(pos.x + x * px, pos.y + y * px, px, px), col)
	ci.draw_rect(Rect2(pos.x + px, pos.y + px, px, px), Color(P.PAPER, 0.7))   # 반짝임


## 아래를 가리키는 도트 세모 ("다음" 표시). pos 는 가운데 위.
static func arrow_down(ci: CanvasItem, pos: Vector2, col: Color) -> void:
	for i in 4:
		ci.draw_rect(Rect2(pos.x - 8 + i * 2, pos.y + i * 2, 16 - i * 4, 2), col)


## 오른쪽을 가리키는 도트 세모 (목록 커서). pos 는 왼쪽 가운데.
static func arrow_right(ci: CanvasItem, pos: Vector2, col: Color) -> void:
	for i in 4:
		ci.draw_rect(Rect2(pos.x + i * 2, pos.y - 8 + i * 2, 2, 16 - i * 4), col)


## 입체 띠 막대 (HP, EXP, 음량). frac = 0~1.
##   테두리 없이 빈 칸은 같은 색을 어둡게, 아래에 그림자 한 줄.
##   cells 가 있으면 자 눈금: 위에서 내려오는 짧은 검은 눈금, 5칸마다 긴 눈금.
static func bar(ci: CanvasItem, rect: Rect2, frac: float, col: Color, th: Dictionary, cells := 0) -> void:
	var r := snap(rect)
	ci.draw_rect(Rect2(r.position.x, r.end.y, r.size.x, 2), col.darkened(0.82))     # 그림자
	ci.draw_rect(r, col.darkened(0.65))                                             # 빈 칸
	var w := roundf(r.size.x * clampf(frac, 0.0, 1.0) / 2.0) * 2.0
	if w > 0.0:
		ci.draw_rect(Rect2(r.position, Vector2(w, r.size.y)), col)
		ci.draw_rect(Rect2(r.position.x, r.end.y - 2, w, 2), col.darkened(0.25))    # 아래 면
	if cells > 1:
		var short := maxf(2.0, roundf(r.size.y * 0.35 / 2.0) * 2.0)
		var long := maxf(4.0, roundf(r.size.y * 0.7 / 2.0) * 2.0)
		for i in range(1, cells):
			var x := r.position.x + roundf(r.size.x * i / cells / 2.0) * 2.0
			ci.draw_rect(Rect2(x, r.position.y, 2, long if i % 5 == 0 else short), th["shadow"])


## 픽셀 동그라미: 가운데 center, 반지름 r 인 원을 px 크기 칸으로 찍는다 (draw_circle 대신).
## 한 줄에 네모 하나씩만 그리므로 가볍다.
static func disc(ci: CanvasItem, center: Vector2, r: float, col: Color, px := 2.0) -> void:
	var n := int(ceil(r / px))
	for j in range(-n, n):
		var dy := (j + 0.5) * px
		if absf(dy) > r:
			continue
		var half := roundf(sqrt(r * r - dy * dy) / px) * px
		if half > 0.0:
			ci.draw_rect(Rect2(_grid(center.x - half, px), _grid(center.y + j * px, px), half * 2.0, px), col)


## 픽셀 고리 (draw_arc 대신). thick 은 선 굵기. dash > 0 이면 그 수만큼 끊긴 점선 고리.
static func ring(ci: CanvasItem, center: Vector2, r: float, col: Color, thick := 2.0, px := 2.0, dash := 0) -> void:
	var n := int(ceil(r / px))
	for j in range(-n, n):
		for i in range(-n, n):
			var d := Vector2((i + 0.5) * px, (j + 0.5) * px)
			var l := d.length()
			if l > r or l < r - thick:
				continue
			if dash > 0 and int(floor((d.angle() + PI) / TAU * dash * 2.0)) % 2 == 1:
				continue
			ci.draw_rect(Rect2(_grid(center.x + i * px, px), _grid(center.y + j * px, px), px, px), col)


## 픽셀 사선: a 에서 b 까지 굵기 w 인 선을 px 칸 계단으로 찍는다 (draw_line 대신).
static func seg(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, w := 2.0, px := 2.0) -> void:
	var d := b - a
	var steps := int(maxf(absf(d.x), absf(d.y)) / px)
	var tall := absf(d.y) > absf(d.x)
	for i in steps + 1:
		var p := a + d * (float(i) / maxf(1.0, steps))
		var sz := Vector2(w, px) if tall else Vector2(px, w)
		ci.draw_rect(Rect2(_grid(p.x - sz.x / 2.0, px), _grid(p.y - sz.y / 2.0, px), sz.x, sz.y), col)


static func _grid(v: float, px: float) -> float:
	return roundf(v / px) * px


## 도장: 받은 인증은 빨간 도장, 아직이면 점선 동그라미 자리만.
static func stamp(ci: CanvasItem, center: Vector2, text: String, on: bool, th: Dictionary) -> void:
	var f: Font = Game.font
	if on:
		ring(ci, center, 12.0, th["signal"], 2.0)
		ci.draw_string(f, Vector2(center.x - 11, center.y + 5), text, HORIZONTAL_ALIGNMENT_CENTER, 22, 12, th["signal"])
	else:
		ring(ci, center, 12.0, th["edge"], 2.0, 2.0, 6)
		ci.draw_string(f, Vector2(center.x - 11, center.y + 5), text, HORIZONTAL_ALIGNMENT_CENTER, 22, 12, th["edge"])


## 키 안내 한 줄: [["Z", "확인"], ["X", "닫기"]] → 작은 키 모양 + 설명. 오른쪽 끝 x 를 돌려준다.
static func keys(ci: CanvasItem, pos: Vector2, pairs: Array, th: Dictionary) -> float:
	var f: Font = Game.font
	var x := pos.x
	for p in pairs:
		var kw := ceilf(f.get_string_size(p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x / 2.0) * 2.0 + 10.0
		var kr := Rect2(x, pos.y - 12, kw, 16)
		# 키 뚜껑: 글자색으로 채우고 바탕색으로 글자를 쓴다 (작아도 읽히게), 아래에 두께 한 줄
		chip(ci, kr, th["muted"])
		chip(ci, Rect2(kr.position, kr.size - Vector2(0, 2)), th["ink"])
		ci.draw_string(f, Vector2(x + 5, pos.y - 1), p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, th["panel"])
		x += kw + 6.0
		ci.draw_string(f, Vector2(x, pos.y), p[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, th["muted"])
		x += f.get_string_size(p[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 14.0
	return x


## 여러 줄 글자를 줄 높이를 정해서 그린다. shown 이 0 이상이면 그 글자 수까지만 (타자기 효과).
static func text(ci: CanvasItem, pos: Vector2, s: String, col: Color, size := 24, lh := LH, shown := -1) -> void:
	var f: Font = Game.font
	var left := shown
	var y := pos.y
	for line in s.split("\n"):
		var part: String = line
		if shown >= 0:
			if left <= 0:
				break
			part = line.substr(0, left)
			left -= line.length() + 1
		ci.draw_string(f, Vector2(pos.x, y), part, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
		y += lh
