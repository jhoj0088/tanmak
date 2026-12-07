extends SceneTree
## 화면 캡처 도구 (게임에 포함되지 않는다). UI 를 고친 뒤 화면을 한꺼번에 찍어 확인할 때 쓴다.
##   godot --path . -s tools/shots.gd -- out=C:/어딘가/shots
## 창이 잠깐 떴다가 꺼진다. --headless 로는 그림이 나오지 않는다.
## 찍는 화면: 타이틀, 복도, 대화, 선택지, 메뉴(가방/휴대폰), 큰 지도, 챕터 카드, 기억 장면,
##           전투(시작 연출, 메뉴, 목록, 말풍선, 패턴, 잡몹, 게임 오버)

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
	# 프레임이 시작될 때 눌러야 그 프레임의 _process 에서 is_action_just_pressed 가 참이 된다
	await process_frame
	Input.action_press(action)
	await process_frame
	await process_frame
	Input.action_release(action)
	await process_frame


func pause(sec: float) -> void:
	await create_timer(sec).timeout


func run() -> void:
	game = root.get_node("Game")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await pause(1.2)
	await shot("01_title")

	# 필드
	main.title.queue_free()
	main.title = null
	game.new_game()
	game.set_flag("met_namoji")
	game.objective = "S동 서쪽 끝에 있는 S512 수학 강의실에 들어가자."
	game.items = ["매점 빵", "딸기 우유", "초코바"]
	for id in ["mom1", "jk1", "mom2"]:
		game.set_flag("msg_" + id)
	main._load_room("f5_hall", "start")
	main.fade.modulate.a = 0.0
	await pause(0.6)
	await shot("02_hall")
	await pause(3.2)          # 방 이름 알림이 사라질 때까지

	# 대화
	main.say(["나머지: 메인 서버인 〈코어〉가 학교를 '완벽하게' 되도록 다시 계산했거든.", "* 작은 마름모 모양의 빛으로 된 나머지는 내 명찰 뒤로 쏙 숨었다."])
	await pause(2.2)
	await shot("03_dialogue")
	await tap("confirm")
	await pause(1.6)
	await shot("04_narration")
	await tap("confirm")
	await pause(0.3)

	# 초상화가 있는 대사 (역전재판식: 창 위에 선다)
	main.say(["KJ BIM: 증명되지 않은 것은 지나갈 수 없다.", "나: ...증명하면 되잖아요."])
	await pause(1.6)
	await shot("04b_portrait")
	await tap("confirm")
	await pause(1.2)
	await shot("04c_portrait_me")
	await tap("confirm")
	await pause(0.3)

	# 선택지
	main.choose("* 정답은?", ["1개", "42,698,076개", "2의 30제곱 개 (1,073,741,824개)"])
	await pause(0.3)
	await tap("move_down")
	await shot("05_choice")
	await tap("confirm")
	await pause(0.4)

	# 알림
	main.toast("목표: 멀티디자인실을 나가자.")
	await pause(0.3)
	await shot("06_toast")
	await pause(3.4)

	# 메뉴
	await tap("menu")
	await pause(0.3)
	await shot("07_menu_icons")
	await tap("confirm")
	await pause(0.1)
	await shot("07b_menu_bag")
	await tap("confirm")
	await pause(0.1)
	await shot("07c_menu_bag_use")
	await tap("cancel")
	await tap("cancel")
	await tap("move_right")
	await tap("move_right")
	await tap("confirm")
	await pause(0.1)
	await shot("08_menu_phone")
	await tap("cancel")
	await tap("move_right")
	await tap("confirm")
	await pause(0.1)
	await shot("08b_menu_card")
	await tap("cancel")
	await tap("move_right")
	await tap("confirm")
	await pause(0.1)
	await shot("08c_menu_settings")
	await tap("menu")
	await pause(0.4)

	# 큰 지도
	await tap("map_toggle")
	await pause(0.2)
	await shot("09_map")
	await tap("map_toggle")
	await pause(0.4)

	# 교실 한 곳
	main._load_room("s5_multimedia", "start")
	await pause(0.5)
	await shot("10_classroom")

	# 챕터 카드
	main.card.start("집합과 명제의 방", "Chapter 1", 99.0)
	await pause(1.6)
	await shot("11_card")
	main.card.stop()

	# 기억 장면
	main.show_memory(["* 칠판 앞에 선 누군가의 뒷모습.", "* '틀려도 괜찮다. 틀린 곳에서 시작하면 된다.'"])
	await pause(3.0)
	await shot("12_memory")
	await tap("confirm")
	await tap("confirm")
	await pause(0.4)
	await tap("confirm")
	await pause(2.0)

	# 컷신 (전체 화면 그림 + 대화창)
	main.world.visible = false
	main.cutscene_on("prologue_sleep")
	main.say(["[ 융합 프로토콜 v6.0 을 실행합니다. ]"])
	await pause(1.5)
	await shot("12b_cutscene")
	await tap("confirm")
	await pause(0.3)
	main.cutscene_off()
	main.world.visible = true

	# 걷기 / 달리기 / 반응 (주인공 그림)
	main._load_room("f5_hall", "start")
	await pause(3.6)
	Input.action_press("move_right")
	Input.action_press("move_down")
	await pause(0.45)
	await shot("12c_walk_diag")
	Input.action_press("focus")
	await pause(0.4)
	await shot("12d_run")
	Input.action_release("move_down")
	await pause(0.3)
	await shot("12d2_run_side")
	Input.action_release("focus")
	Input.action_release("move_right")
	main.world.player.emote("!")
	await pause(0.2)
	await shot("12e_emote")
	await pause(0.8)

	# 전투 (보스: 그림이 있는 적)
	main.battle("owl")
	await pause(0.22)
	await shot("13_battle_intro")
	await pause(1.5)
	await shot("14_battle_menu")
	await tap("move_right")          # 대화
	await tap("confirm")
	await pause(0.3)
	await shot("15_battle_list")
	await tap("cancel")
	await tap("move_left")
	await tap("confirm")             # 계속 전투 → 적의 말풍선
	await pause(0.6)
	await shot("16_battle_talk")
	await tap("confirm")
	await pause(2.6)
	await process_frame
	Input.action_press("focus")
	Input.action_press("confirm")
	await pause(1.4)
	await shot("17_battle_attack")
	Input.action_release("focus")
	Input.action_release("confirm")
	main.battle_node.mode = "done"
	main.battle_node.finished.emit("fled")
	await pause(1.6)

	# 전투 (잡몹: 코드로 그린 적)
	main.battle("venn")
	await pause(2.4)
	await tap("confirm")
	await pause(0.6)
	await tap("confirm")
	await pause(3.2)
	await shot("18_battle_mob")
	main.battle_node._set_mode("gameover")
	await pause(2.3)
	await shot("19_gameover")
	quit()
