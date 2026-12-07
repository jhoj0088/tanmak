extends Node
## 소리 (자동 로드 "Snd"). 효과음은 코드로 합성하고, 음악은 assets/music/*.ogg 를 튼다.
## 음악 파일을 같은 이름의 다른 .ogg 로 바꾸면 그대로 교체된다.

var _sfx := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _music: AudioStreamPlayer
var _music_name := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_sfx["blip"] = _tone(620.0, 0.035, 0.12, "square")
	_sfx["move"] = _tone(440.0, 0.04, 0.15, "square")
	_sfx["select"] = _tone(880.0, 0.07, 0.2, "square")
	_sfx["hurt"] = _tone(160.0, 0.25, 0.4, "noise")
	_sfx["hit"] = _tone(320.0, 0.2, 0.3, "square", -900.0)
	_sfx["graze"] = _tone(1500.0, 0.03, 0.08, "sine")
	_sfx["heal"] = _tone(500.0, 0.3, 0.2, "square", 1200.0)
	_sfx["door"] = _tone(260.0, 0.12, 0.2, "square", -600.0)
	_sfx["encounter"] = _tone(900.0, 0.3, 0.25, "square", -1500.0)
	_sfx["bomb"] = _tone(200.0, 0.5, 0.4, "noise", 0.0)
	_sfx["correct"] = _tone(660.0, 0.25, 0.2, "square", 900.0)
	_sfx["wrong"] = _tone(220.0, 0.3, 0.25, "square", -300.0)
	_sfx["save"] = _tone(780.0, 0.4, 0.2, "sine", 600.0)
	_sfx["warn"] = _tone(1100.0, 0.08, 0.15, "square")
	_sfx["scream"] = _tone(1300.0, 0.7, 0.22, "square", 700.0)   # 이스터 에그: 여학생 비명
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	add_child(_music)
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) == OK:
		music_vol = clampi(int(cf.get_value("sound", "music", 10)), 0, 10)
		sfx_vol = clampi(int(cf.get_value("sound", "sfx", 10)), 0, 10)
		master_vol = clampi(int(cf.get_value("sound", "master", 10)), 0, 10)
	_apply_volume()


## 음량 0~10 (메뉴의 설정 칸). 바꾸면 바로 적용하고 user://settings.cfg 에 남긴다.
## master 는 전체(Master 버스), music / sfx 는 그 안에서 따로.
const SETTINGS_PATH := "user://settings.cfg"
var master_vol := 10
var music_vol := 10
var sfx_vol := 10


func set_volume(music: int, sfx: int, master := -1) -> void:
	music_vol = clampi(music, 0, 10)
	sfx_vol = clampi(sfx, 0, 10)
	if master >= 0:
		master_vol = clampi(master, 0, 10)
	_apply_volume()
	var cf := ConfigFile.new()
	cf.load(SETTINGS_PATH)
	cf.set_value("sound", "master", master_vol)
	cf.set_value("sound", "music", music_vol)
	cf.set_value("sound", "sfx", sfx_vol)
	cf.save(SETTINGS_PATH)


func _apply_volume() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(master_vol / 10.0) if master_vol > 0 else -80.0)
	AudioServer.set_bus_mute(0, master_vol == 0)
	_music.volume_db = -8.0 + linear_to_db(music_vol / 10.0) if music_vol > 0 else -80.0
	for p in _players:
		p.volume_db = linear_to_db(sfx_vol / 10.0) if sfx_vol > 0 else -80.0


func play(n: String) -> void:
	if not _sfx.has(n):
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _sfx[n]
	p.play()


func play_music(n: String) -> void:
	if n == _music_name:
		return
	_music_name = n
	_music.stop()
	if n == "":
		return
	var path := "res://assets/music/%s.ogg" % n
	if not ResourceLoader.exists(path):
		return
	var s = load(path)
	if s is AudioStreamOggVorbis:
		s.loop = true
	_music.stream = s
	_music.play()


func stop_music() -> void:
	play_music("")


func music_name() -> String:
	return _music_name


## 지금 재생 중인 음악의 위치(초). 박자 맞추기에 쓴다. 재생 중이 아니면 -1.
func music_time() -> float:
	if not _music.playing:
		return -1.0
	return maxf(0.0, _music.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency())


func _tone(freq: float, dur: float, vol: float, kind: String, slide := 0.0) -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * dur)
	var data := PackedByteArray()
	data.resize(n)
	var phase := 0.0
	for i in n:
		var tt := float(i) / rate
		phase += maxf(20.0, freq + slide * tt) / rate
		var v := 0.0
		match kind:
			"square":
				v = 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
			"noise":
				v = randf() * 2.0 - 1.0
			_:
				v = sin(phase * TAU)
		var env := 1.0 - float(i) / n
		data[i] = int(clampf(v * vol * env, -1.0, 1.0) * 127.0) & 0xFF
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_8_BITS
	s.mix_rate = rate
	s.data = data
	return s
