extends SceneTree
## 퍼즐 문제판 확인용 캡처 (게임에 포함되지 않는다)
##   godot --path . -s tools/puzzle_shots.gd -- out=폴더
var main: Node
var game: Node
var out := "user://shots"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	DirAccess.make_dir_recursive_absolute(out)
	run.call_deferred()


func shot(name: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/" + name + ".png")
	print("SHOT ", name)


func tap(action: String) -> void:
	await process_frame
	Input.action_press(action)
	await process_frame
	await process_frame
	Input.action_release(action)
	await process_frame


func pause(sec: float) -> void:
	await create_timer(sec).timeout


## 대사를 넘기다가 선택지가 뜨면 멈춘다
func to_choice(limit := 12) -> void:
	for i in limit:
		if main.dialogue.choosing:
			return
		await pause(1.4)
		await tap("confirm")
	await pause(0.5)


func run() -> void:
	game = root.get_node("Game")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await pause(1.0)
	main.title.queue_free()
	main.title = null
	game.new_game()
	main.fade.modulate.a = 0.0
	var only_spdc := OS.get_cmdline_user_args().has("spdc")
	for spec in [] if OS.get_cmdline_user_args().has("jk") else ([["optics_1", Vector2i(18, 7), "ch3_spdc_bbo", {}, "spdc"], ["optics_1", Vector2i(17, 9), "ch3_spdc_counter", {}, "counter"]] if only_spdc else [["forest_1", Vector2i(11, 5), "ch1_gate1", {}, "gate"],
			["forest_2", Vector2i(12, 3), "ch1_fork_board", {"which": 1}, "fork"],
			["forest_4", Vector2i(6, 6), "seq_gate", {"q": 0}, "seq"]]):
		main._load_room(spec[0], "")
		main.world.player.position = main.world.feet_of(spec[1].x, spec[1].y)
		await pause(3.8)
		main.run_event(spec[2], spec[3])
		await pause(1.6)
		await shot(spec[4] + "_1")
		await to_choice()
		await pause(0.6)
		await shot(spec[4] + "_2")
		main.dialogue.active = false
		main.dialogue.choosing = false
		main.problem.hide_board()
		main.busy = 0
		await pause(0.5)
	if only_spdc:
		quit()
		return
	# 절규: 안경 없을 때 / 돌려준 뒤, KJ BIM 이름표
	game.chapter = 1
	game.set_flag("met_junkyu")
	game.set_flag("met_namoji")
	main._load_room("f5_hall", "")
	main.world.player.position = main.world.feet_of(46, 47)
	await pause(4.0)
	await shot("jk_before")
	game.set_flag("jk_found_glasses")
	game.set_flag("jk_back_glasses")
	await pause(0.5)
	await shot("jk_after")
	main.say(["KJ BIM: 나는 KJ BIM. 안드로메다 237번 행성에서 왔다. 나에게는 시각이 없다."])
	await pause(2.0)
	await shot("kjbim")
	quit()
