extends SceneTree
## 모든 방의 모든 인물을 네 방향에서 실제 이동 규칙대로 걸어가 부딪친 뒤, Z(interact_target)가 그 인물에 닿는지 본다.
## (Z 를 누르면 말이 걸리는 자리에서는 머리 위에 [Z 말 걸기] 안내도 뜬다: 같은 함수를 쓴다)
##   godot --headless --path . -s tools/audit_npcs.gd
## 같은 자리에 플래그로 번갈아 서는 인물(예: s5_math_office 의 redpen / redpen_friend)은 서로 가려 '일부실패'로 나올 수 있다.
var main
func _initialize() -> void:
	run.call_deferred()

func walk_into(ow, start: Vector2, dir: Vector2) -> Vector2:
	var p := start
	var pl = ow.player
	for i in 200:
		var np := p + dir * 2.0
		if ow.rect_blocked(pl.hitbox(np)):
			break
		p = np
	return p

func run() -> void:
	var game = root.get_node("Game")
	var Rooms = load("res://data/rooms.gd")
	var ActorScript = load("res://scripts/world/actor.gd")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.4).timeout
	main.title.queue_free(); main.title = null
	game.new_game()
	var rooms: Dictionary = Rooms.all_rooms()
	var problems := 0
	var total := 0
	for rid in rooms:
		var data: Dictionary = rooms[rid]
		if not data.has("actors") or data["actors"].is_empty():
			continue
		main._load_room(rid, "")
		await process_frame
		var ow = main.world
		# 조건 무시하고 전부 세운다
		for a in ow.actors:
			a.queue_free()
		ow.actors.clear()
		for n in data["actors"]:
			var a = ActorScript.new()
			a.info = n
			a.ow = ow
			a.position = ow.feet_of(n["pos"][0], n["pos"][1])
			ow.entities.add_child(a)
			ow.actors.append(a)
		await process_frame
		for a in ow.actors:
			if not a.info.has("event") and not a.info.has("lines"):
				continue
			total += 1
			var sides := []
			var dirs := {0: Vector2.UP, 1: Vector2.DOWN, 2: Vector2.RIGHT, 3: Vector2.LEFT}  # facing -> 걷는 방향
			# facing 0(아래 보기)이면 위에서 아래로 걸어온다 = 걷는 방향 DOWN
			var walk := {0: Vector2.DOWN, 1: Vector2.UP, 2: Vector2.LEFT, 3: Vector2.RIGHT}
			var reach := 0
			var ok := 0
			var bad := []
			for facing in [0, 1, 2, 3]:
				var wd: Vector2 = walk[facing]
				var start: Vector2 = a.position - wd * 72.0
				if not a.is_solid():
					start = a.position - wd * 72.0
				if ow.rect_blocked(ow.player.hitbox(start)):
					continue
				var stop := walk_into(ow, start, wd)
				# 실제로 이 인물 앞에서 멈췄나 (벽에 먼저 막힌 경우 제외)
				var near: bool = stop.distance_to(a.position) < 48.0
				if not near and a.is_solid():
					continue
				if not a.is_solid():
					# 통과 가능한 것: 가장 가까이 지나가는 자리에서 본다
					stop = a.position - wd * 14.0
				reach += 1
				var tg: Dictionary = ow.interact_target(stop, facing)
				if tg.get("actor") == a:
					ok += 1
				else:
					bad.append(["아래","위","왼","오"][facing])
			var tag := "OK"
			if reach == 0:
				tag = "닿을수없음"
			elif ok < reach:
				tag = "일부실패"
			if tag != "OK":
				problems += 1
				print("%s  %s/%s  pos=%s hw=%s solid=%s  reach=%d ok=%d 실패방향=%s" % [tag, rid, a.info.get("id", "?"), str(a.info["pos"]), str(a.info.get("half_width", 12)), str(a.is_solid()), reach, ok, str(bad)])
	print("총 %d 명, 문제 %d" % [total, problems])
	quit()
