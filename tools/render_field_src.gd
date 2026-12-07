extends SceneTree
## 초상이 없는 필드 인물(외계인·로봇·책벌레)을 코드 그림에서 크게 그려 art/src/field/*.png 로 저장한다.
## tools/field_sprites.py 가 이것을 줄여 art/field/ 의 픽셀 그림으로 만든다.
##   godot --path . -s tools/render_field_src.gd
var Art
const SIZE := 256

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	Art = load("res://scripts/art/art.gd")
	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE, SIZE)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var jobs := {
		"owl": func(ci): Art.draw_alien(ci, Vector2(128, 120), 0.0, 1.0),
		"robot": func(ci): ci.draw_set_transform(Vector2(128, 230), 0.0, Vector2(5, 5)); Art.draw_robot(ci, 0.0),
		"bookworm": func(ci): ci.draw_set_transform(Vector2(128, 236), 0.0, Vector2(5, 5)); Art.draw_bookworm(ci, 0.0),
	}
	for n in jobs:
		var n2 := Node2D.new()
		var fn: Callable = jobs[n]
		n2.draw.connect(func(): fn.call(n2))
		vp.add_child(n2)
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png("res://art/src/field/%s.png" % n)
		print("saved ", n)
		n2.queue_free()
		await process_frame
	quit()
