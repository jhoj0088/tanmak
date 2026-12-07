extends SceneTree
## 데이터 전체의 일관성 검사: 이벤트·방·스폰·플래그·아이템·말하는 사람.
##   godot --headless --path . -s tools/audit_data.gd
## 문제가 없으면 '총 문제 0'.
## 코드에서 이름을 이어 붙여 켜는 플래그 (set_flag("jk_found_" + id) 등)
const DYNAMIC_FLAGS := ["jk_found_", "jk_back_", "seq_open_", "board_", "cut_", "solved_", "principal_"]
## "이름: ..." 처럼 보이지만 말하는 사람이 아닌 글 (엔딩 크레딧·안내문)
const NOT_SPEAKERS := ["다른 결말", "탄막 RPG", "이번 플레이"]
var issues := {}
func note(kind: String, msg: String) -> void:
	if not issues.has(kind):
		issues[kind] = []
	if not issues[kind].has(msg):
		issues[kind].append(msg)

func files(dir: String, out: Array) -> void:
	var d := DirAccess.open(dir)
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for sub in d.get_directories():
		if sub.begins_with(".") or sub == "old" or sub == "addons" or sub == "tools":
			continue
		files(dir.path_join(sub), out)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var Rooms = load("res://data/rooms.gd")
	var Items = load("res://data/items.gd")
	var Chars = load("res://data/characters.gd")
	var rooms: Dictionary = Rooms.all_rooms()
	# 이야기 스크립트의 이벤트
	var events := {}
	var paths := []
	files("res://", paths)
	var texts := {}
	for p in paths:
		var src := FileAccess.get_file_as_string(p)
		texts[p] = src
	var re_ev := RegEx.create_from_string(r"func ev_(\w+)\(")
	for p in texts:
		if p.begins_with("res://story/"):
			for m in re_ev.search_all(texts[p]):
				events[m.get_string(1)] = p
	# 1) 방 데이터가 부르는 이벤트, 문, 스폰
	for rid in rooms:
		var r: Dictionary = rooms[rid]
		var refs := []
		if r.has("on_enter"):
			refs.append(r["on_enter"])
		for a in r.get("actors", []):
			if a.has("event"): refs.append(a["event"])
			if a.has("patrol") and a["patrol"].has("caught"): refs.append(a["patrol"]["caught"])
		for tr in r.get("triggers", []):
			if tr.has("event"): refs.append(tr["event"])
		for k in r.get("signs", {}):
			var v = r["signs"][k]
			if v is Dictionary and v.has("event"): refs.append(v["event"])
		for k in r.get("signs_at", {}):
			var v = r["signs_at"][k]
			if v is Dictionary and v.has("event"): refs.append(v["event"])
		for k in r.get("doors", {}):
			var d: Dictionary = r["doors"][k]
			if d.has("event"): refs.append(d["event"])
			if d.has("to"):
				if not rooms.has(d["to"]):
					note("없는 방으로 가는 문", "%s 문 '%s' -> %s" % [rid, k, d["to"]])
				elif d.has("spawn") and not rooms[d["to"]].get("spawns", {}).has(d["spawn"]):
					note("없는 스폰", "%s 문 '%s' -> %s:%s" % [rid, k, d["to"], d["spawn"]])
			# 문 글자가 지도에 있는가
			var found := false
			for row in r.get("map", []):
				if String(row).contains(k):
					found = true
					break
			if not found:
				note("지도에 없는 문 글자", "%s '%s'" % [rid, k])
		for e in refs:
			if not events.has(e):
				note("없는 이벤트", "%s -> ev_%s" % [rid, e])
		# 인물 위치가 지도 밖/벽 안인가
		var mp: Array = r.get("map", [])
		for a in r.get("actors", []):
			var x := int(floor(a["pos"][0])); var y := int(floor(a["pos"][1]))
			if y < 0 or y >= mp.size() or x < 0 or x >= String(mp[y]).length():
				note("지도 밖 인물", "%s/%s %s" % [rid, a.get("id", "?"), str(a["pos"])])
		for sp in r.get("spawns", {}):
			var s: Array = r["spawns"][sp]
			var x := int(s[0]); var y := int(s[1])
			if y < 0 or y >= mp.size() or x < 0 or x >= String(mp[y]).length():
				note("지도 밖 스폰", "%s:%s %s" % [rid, sp, str(s)])
	# 2) 이야기에서 부르는 이벤트·방·아이템·플래그
	var re_run := RegEx.create_from_string(r"run_event\(\"(\w+)\"")
	var re_goto := RegEx.create_from_string(r"(?:goto|_load_room|goto_room)\(\"(\w+)\",\s*\"(\w*)\"")
	var re_give := RegEx.create_from_string(r"(?:give|add_item)\(\"([^\"]+)\"")
	var re_set := RegEx.create_from_string(r"set_flag\(\"(\w+)\"")
	var re_get := RegEx.create_from_string(r"(?:[^_]flag|has_flag)\(\"(\w+)\"")
	var re_dataflag := RegEx.create_from_string(r"\"(?:if_flag|unless_flag|need_flag|once)\":\s*\"(\w+)\"")
	var set_flags := {}
	var used_flags := {}
	for p in texts:
		var src: String = texts[p]
		for m in re_run.search_all(src):
			if not events.has(m.get_string(1)):
				note("없는 이벤트", "%s -> ev_%s" % [p.get_file(), m.get_string(1)])
		for m in re_goto.search_all(src):
			var rid := m.get_string(1)
			if not rooms.has(rid):
				note("없는 방", "%s -> %s" % [p.get_file(), rid])
			elif m.get_string(2) != "" and not rooms[rid].get("spawns", {}).has(m.get_string(2)):
				note("없는 스폰", "%s -> %s:%s" % [p.get_file(), rid, m.get_string(2)])
		for m in re_give.search_all(src):
			if Items.get_item(m.get_string(1)).is_empty():
				note("없는 아이템", "%s -> %s" % [p.get_file(), m.get_string(1)])
		for m in re_set.search_all(src):
			set_flags[m.get_string(1)] = p.get_file()
		for m in re_get.search_all(src):
			used_flags[m.get_string(1)] = p.get_file()
		for m in re_dataflag.search_all(src):
			if m.get_string(0).begins_with("\"once\""):
				set_flags[m.get_string(1)] = p.get_file()     # once 는 밟으면 켜진다
			else:
				used_flags[m.get_string(1)] = p.get_file()
	# solved("x") 는 x 플래그를 켠다
	var re_solved := RegEx.create_from_string(r"solved\(\"(\w+)\"")
	for p in texts:
		for m in re_solved.search_all(texts[p]):
			set_flags[m.get_string(1)] = p.get_file()
	for f in used_flags:
		var dyn := false
		for pre in DYNAMIC_FLAGS:
			if f.begins_with(pre):
				dyn = true
		if not set_flags.has(f) and not dyn:
			note("켜지지 않는 플래그 (읽기만 함)", "%s (%s)" % [f, used_flags[f]])
	# 3) 말하는 사람 이름
	var re_line := RegEx.create_from_string(r"\"([^\"*:\n]{1,12}?)(?:\([^)]*\))?: ")
	var speakers := {}
	for p in texts:
		if p.begins_with("res://story/") or (p.begins_with("res://data/rooms_")):
			for m in re_line.search_all(texts[p]):
				speakers[m.get_string(1)] = p.get_file()
	for s in speakers:
		if s.begins_with("[") or NOT_SPEAKERS.has(s):
			continue
		if not Chars.LIST.has(s) and s != "나":
			note("등록 안 된 말하는 사람 (이름표 색/초상 없음)", "%s (%s)" % [s, speakers[s]])
	var n := 0
	for k in issues:
		print("== ", k, " (", issues[k].size(), ")")
		for m in issues[k]:
			print("   ", m)
			n += 1
	print("총 문제 ", n)
	quit()
