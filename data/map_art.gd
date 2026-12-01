extends RefCounted
## 학교 지도 그림의 자리. tools/make_map.py 가 만든다 (손으로 고치지 말 것).
##   crop = 원본 안내도(가로 1000px)에서 잘라 낸 네모 [x, y, w, h]. 층마다 세로로 몇 px 씩 다르다.
##   big / mini = 그림 경로 (화면에는 2배로 그린다)

const FLOORS := {
	"1F": {"crop": [-65.9, 171.0, 852.7, 536.0], "big": "res://art/map/floor_1f.png", "mini": "res://art/map/mini_1f.png"},
	"2F": {"crop": [-65.9, 164.0, 852.7, 536.0], "big": "res://art/map/floor_2f.png", "mini": "res://art/map/mini_2f.png"},
	"3F": {"crop": [-65.9, 159.0, 852.7, 536.0], "big": "res://art/map/floor_3f.png", "mini": "res://art/map/mini_3f.png"},
	"4F": {"crop": [-65.9, 162.0, 852.7, 536.0], "big": "res://art/map/floor_4f.png", "mini": "res://art/map/mini_4f.png"},
	"5F": {"crop": [-65.9, 163.0, 852.7, 536.0], "big": "res://art/map/floor_5f.png", "mini": "res://art/map/mini_5f.png"},
}
