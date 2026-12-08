class_name Game
extends RefCounted
## All gameplay rules: a tour of heats judged like pro surfing, the wave's life (forming, paddle,
## take-off, ride), steering, the chasing foam, manoeuvres, hazards, the director, missions,
## reputation. Positions are in "game px" like the web prototype: x across the face (C = crest),
## y along the wave (SY = surfer; smaller y = ahead). Main.gd converts to world units for drawing.

const C := 62.0
const U := 0.037
const ZF := 0.06
const ZB := 0.02
const SY := 410.0
const LH := 600.0
const OT := {"rocha": {"r": 15.0, "vf": 1.0}, "tubarao": {"r": 9.0, "vf": 0.75}, "orca": {"r": 16.0, "vf": 0.6}, "surfista": {"r": 11.0, "vf": 0.55}, "seccao": {"r": 10.0, "vf": 1.0}}
const FISH := {"tubarao": true, "orca": true}
const HB := {"tubarao": 10.0, "orca": 20.0}
const NAMES := {"surfista": "outros surfistas", "seccao": "secções a rebentar", "orca": "orcas", "tubarao": "tubarões", "rocha": "rochas"}
const AIR_ZONE := 70.0
const AIR_SPD := 175.0
const HEAT_WAVES := 3
const ROUNDS := ["Ronda 1", "Ronda 2", "Meias-finais", "Final"]

## manoeuvres: name shown, base value for the judges
const MAN := {"bottom": ["Bottom turn", 0.9], "cutback": ["Cutback", 1.3], "batida": ["Batida", 1.6], "floater": ["Floater", 1.8],
	"tubo": ["Tubo", 1.2], "aereo": ["Aéreo", 2.6], "aereo360": ["Aéreo 360", 4.0], "golpe": ["Golpe", 0.8], "pouco": ["Por pouco", 0.3]}

# tour / heat
var rnd := 0              # index in ROUNDS
var heat_wave := 1        # 1..HEAT_WAVES
var my_scores := []       # judged scores of my waves in this heat
var rivals := []          # [{n, mu, scores}]
var last_judges := []     # the five judges' cards of the last wave
var last_score := 0.0
var heat_over := false
var won_tour := false
var mission := {}
var rep := 0              # how much of a snake you have been
var wave_log := []        # manoeuvres of the current wave {k, v, t}
var pen := 0.0            # judges' penalties this wave
var pen_log := []
var chain := 0            # manoeuvres chained without a gap
var chain_t := 0.0

var wt := 0.0
var WAVE := 22.0
var gap := 240.0
var size := 1.0
var size_t := 1.0
var size_tm := 0.0
var tube := false
var tube_time := 0.0
var t := 0.0
var s := {}
var ob := []
var pu := []
var pods := []
var d := {}
var tot := {}
var taken := []
var spawn_t := 2.0
var run := true
var pause := false
var over := false
var ph := "forma"
var ph_t := 0.0
var catch_v := 0.0
var stroke := 0.0
var perfect_t := 0.0
var ann := {}
var texts := []      # floating texts {x, y, m, c, l, big}
var log := []
var offer := []      # gear options between heats
var stage := ""      # "", "judges", "heat", "gear", "over"
var hk := 0.3
var lipk := 0.0
var brkk := 0.0
var events := []     # one-off things for the renderer: {"e": "ko"|"hit"|"man"|"push"|"snap"..., ...}
var vdir := 0        # direction of travel across the face: 1 down, -1 up

func _init() -> void:
	new_game()

# ------------------------------------------------------------------ setup
func new_game() -> void:
	rnd = 0; rep = 0; t = 0.0; size = 1.0; size_t = 1.0; size_tm = 0.0; tube = false
	s = {"x": 102.0, "tx": 102.0, "vx": 0.0, "accs": 0.0, "spd": 150.0, "cruise": 140.0, "fr": 0.35, "agi": 430.0, "pump": 0.9,
		"inv": 0.0, "air": 0.0, "airD": 0.8, "airCd": 0.0, "airM": 1.0, "airOk": true, "air360": false, "tubeM": 1.0,
		"ang": 0.0, "esc": 0.0, "scd": 0.0, "sk": 0.0, "alt": 0, "wipe_t": 0.0, "wipe_d": 1.9, "wipe_k": ""}
	texts = []; log = []; taken = []
	d = {"ten": 40.0, "int": 0.6, "curl": 1.0, "tick": 0.0, "w": {"hits": 0, "near": 0, "air": 0}, "state": "flow", "flow_t": 0.0, "rest": 0.0,
		"focus": {}, "pool": ["surfista", "tubarao"], "last": "", "quiet": 0}
	tot = {"hits": 0, "near": 0, "airs": 0, "ko": 0, "tube_t": 0.0, "man": {}, "push": 0, "best": 0.0, "missions": 0}
	ann = {}; run = true; pause = false; over = false; won_tour = false; stage = ""
	add_log("Pipeline. Vou ver como surfas antes de apertar.")
	new_heat()

func new_heat() -> void:
	heat_wave = 1; my_scores = []; heat_over = false
	rivals = []
	var names := ["Kai", "Leilani", "Tomás", "Mia", "Noa", "Joel", "Ana"]; names.shuffle()
	for i in 2:
		rivals.append({"n": names[i], "mu": 3.8 + rnd * 0.95 + randf_range(-0.4, 0.4), "scores": []})
	start_mission()
	rep = maxi(0, rep - 1)
	start_wave()

func start_wave() -> void:
	wt = 0.0; wave_log = []; pen = 0.0; pen_log = []; chain = 0; chain_t = 0.0; perfect_t = 0.0; tube_time = 0.0
	s.inv = 1.5; s.spd = 150.0; spawn_t = 2.0; pause = false; stage = ""; offer = []
	start_forming()

func trx() -> float: return minf(340.0, C + 232.0 * size)

func add_log(m: String) -> void:
	log.push_front(m)
	if log.size() > 12: log.pop_back()

func txt(x: float, y: float, m: String, c: Color, big := false) -> void:
	texts.append({"x": x, "y": y, "m": m, "c": c, "l": 1.3 if big else 1.1, "big": big})

func announce(m: String, sub := "", dur := 2.6, c := Color.WHITE) -> void:
	ann = {"m": m, "sub": sub, "t": dur, "d": dur, "c": c}

func say(m: String, sub := "", dur := 2.6, c := Color.WHITE) -> void:
	if ann.get("t", 0.0) > 0.4: return
	announce(m, sub, dur, c)

# ------------------------------------------------------------------ wave life
func start_forming() -> void:
	hk = 0.3; lipk = 0.0; brkk = 0.0; ph = "forma"; ph_t = 0.0; catch_v = 0.0
	s.x = C + 75.0; s.tx = s.x; s.vx = 0.0; s.spd = 150.0; s.air = 0.0; s.wipe_t = 0.0; gap = 240.0
	ob.clear(); pods.clear(); pu.clear()

func paddle() -> void:
	if ph != "forma" or pause or not run: return
	stroke = 0.35
	var good := hk >= 0.5
	catch_v += 0.16 if good else 0.07
	if catch_v >= 1.0:
		if not good:
			catch_v = 0.92; txt(s.x, SY - 40, "ainda cedo", Color(1, 1, 1, 0.85))
		else: takeoff()

func takeoff() -> void:
	ph = "drop"; ph_t = 0.0; s.spd = 225.0; s.tx = s.x; s.inv = 2.0
	var m := "desce a onda"
	if hk >= 0.6 and hk <= 0.85: m = "remada no tempo certo"; s.spd = 245.0
	announce("De pé!", m, 1.8, Color("#ffd35a"))

# ------------------------------------------------------------------ judging
func man(k: String, extra := 1.0) -> void:
	var n := 0
	for m in wave_log: if m.k == k: n += 1
	var v: float = MAN[k][1] * extra * pow(0.55, n)
	if chain_t > 0.0: chain = mini(chain + 1, 4)
	else: chain = 0
	v *= 1.0 + chain * 0.15
	chain_t = 2.8
	wave_log.append({"k": k, "v": v, "t": t})
	tot.man[k] = tot.man.get(k, 0) + 1
	mission_add(k, 1.0)
	mission_add("chain", float(chain + 1))
	if k != "pouco": txt(s.x - 20, SY - 60, MAN[k][0] + (" ×%d" % (chain + 1) if chain > 0 else ""), Color("#ffe9a8"), true)
	events.append({"e": "man", "k": k, "v": v})

func raw_score() -> float:
	var raw := 0.0; var kinds := {}
	for m in wave_log: raw += m.v; kinds[m.k] = true
	var sc := 10.0 * (1.0 - exp(-raw / 9.0)) + 0.3 * maxf(0.0, kinds.size() - 1) - pen
	return clampf(sc + minf(1.0, wt * 0.04), 0.3, 10.0)

func judge_wave() -> float:
	var base := raw_score()
	last_judges = []
	for i in 5: last_judges.append(clampf(snappedf(base + randfn(0.0, 0.35), 0.1), 0.1, 10.0))
	var sorted := last_judges.duplicate(); sorted.sort()
	last_score = snappedf((sorted[1] + sorted[2] + sorted[3]) / 3.0, 0.01)
	return last_score

static func best_two(a: Array) -> float:
	var b := a.duplicate(); b.sort(); b.reverse()
	var sum := 0.0
	for i in mini(2, b.size()): sum += b[i]
	return sum

func standings() -> Array:
	var rows := [{"n": "Tu", "me": true, "tot": best_two(my_scores) + mission_bonus(), "scores": my_scores}]
	for r in rivals: rows.append({"n": r.n, "me": false, "tot": best_two(r.scores), "scores": r.scores})
	rows.sort_custom(func(a, b): return a.tot > b.tot)
	return rows

func my_place() -> int:
	var rows := standings()
	for i in rows.size(): if rows[i].me: return i + 1
	return 3

func mission_bonus() -> float: return 1.0 if mission.get("done", false) else 0.0

# ------------------------------------------------------------------ missions (last a whole heat)
const MISSIONS := [
	{"id": "batida", "k": "batida", "n": 2, "txt": "Faz %d batidas no lábio", "why": "Ainda quase não bates no lábio.", "how": "Sobe até à crista sem largar o dedo e puxa logo para baixo."},
	{"id": "bottom", "k": "bottom", "n": 3, "txt": "Faz %d bottom turns", "why": "Desces e sobes sem força na base da onda.", "how": "Desce até ao fundo da onda e vira logo para cima com velocidade."},
	{"id": "cutback", "k": "cutback", "n": 2, "txt": "Faz %d cutbacks", "why": "Foges sempre da espuma. Volta ao sítio onde a onda tem força.", "how": "A meio da face, com velocidade, inverte e volta a descer."},
	{"id": "tubo", "k": "tubo_s", "n": 4, "txt": "Fica %d s dentro do tubo nesta bateria", "why": "Quase não entras no tubo.", "how": "Fica junto à parede quando a espuma se aproxima."},
	{"id": "aereo", "k": "aereo_any", "n": 2, "txt": "Faz %d aéreos", "why": "Ainda fazes poucos aéreos.", "how": "Desce para ganhar velocidade, sobe à crista e larga o dedo."},
	{"id": "aereo360", "k": "aereo360", "n": 1, "txt": "Faz %d aéreo 360", "why": "Já sabes voar. Agora roda.", "how": "Ao largar o dedo na crista, desliza-o para o lado."},
	{"id": "floater", "k": "floater", "n": 1, "txt": "Faz %d floater", "why": "Quando um bocado da onda rebenta à frente, passa-lhe por cima.", "how": "Quando uma secção rebentar, fica bem em cima, junto à crista."},
	{"id": "chain", "k": "chain", "n": 4, "txt": "Encadeia %d manobras seguidas", "why": "As tuas manobras estão soltas. Os juízes querem fluidez.", "how": "Faz a manobra seguinte menos de 3 s depois da anterior."},
	{"id": "nota", "k": "nota", "n": 7, "txt": "Consegue uma onda de %d pontos ou mais", "why": "Hora de uma onda completa.", "how": "Varia as manobras e não caias."}]

func start_mission() -> void:
	var last: String = mission.get("id", "")
	var best: Dictionary = MISSIONS[0]; var bv := 1e9
	for m in MISSIONS:
		if m.id == last: continue
		var seen := float(tot.man.get(m.k, 0))
		if m.k == "tubo_s": seen = tot.tube_t * 0.5
		if m.k == "aereo_any": seen = float(tot.airs)
		if m.k == "chain" or m.k == "nota": seen = 1.5 + rnd
		var v := seen + randf() * 1.2
		if v < bv: bv = v; best = m
	var n: int = best.n + (rnd if best.k in ["tubo_s", "bottom"] else 0)
	mission = {"id": best.id, "k": best.k, "N": n, "p": 0.0, "done": false, "txt": best.txt % n, "why": best.why, "how": best.how}
	add_log("Missão da bateria: %s. %s" % [mission.txt, best.why])

func mission_add(k: String, v: float) -> void:
	if mission.is_empty() or mission.done: return
	var mk_: String = mission.k
	var ok := mk_ == k or (mk_ == "aereo_any" and (k == "aereo" or k == "aereo360"))
	if not ok: return
	mission.p = maxf(mission.p, v) if mk_ in ["chain", "nota"] else mission.p + v
	if mission.p >= mission.N:
		mission.done = true; mission.p = mission.N; tot.missions += 1
		announce("Missão cumprida!", "+1,0 no total da bateria", 2.8, Color("#ffd35a")); events.append({"e": "mission"})
		add_log("Missão cumprida: %s." % mission.txt)

# ------------------------------------------------------------------ actions
func try_air(spin := false) -> bool:
	if not run or pause or ph != "ride" or s.air > 0.0 or s.airCd > 0.0 or s.wipe_t > 0.0 or s.x > C + AIR_ZONE: return false
	var q := clampf((s.spd - 120.0) / (AIR_SPD - 120.0), 0.0, 1.0)
	s.air360 = spin
	s.airD = 0.45 + 0.35 * q + clampf((s.spd - AIR_SPD) / 260.0, 0.0, 0.6) + (0.1 if spin else 0.0); s.air = s.airD; s.airCd = 1.0
	s.airOk = randf() < (0.25 + 0.75 * q) * (0.8 if spin else 1.0)
	return true

func _land() -> void:
	if s.airOk:
		tot.airs += 1; d.w.air += 1
		man("aereo360" if s.air360 else "aereo", 0.6 + 0.4 * clampf((s.spd - 150.0) / 100.0, 0.0, 1.0))
	else:
		s.spd = maxf(100.0, s.spd * 0.55); gap -= 30.0; s.inv = maxf(s.inv, 2.4)
		_penalty(0.8, "queda no aéreo"); start_wipe("barriga")
		add_log("Aéreo sem velocidade: a aterragem falhou. Desce a face primeiro para ganhar balanço.")

func strike() -> void:
	if not run or pause: return
	if ph == "forma": paddle(); return
	if s.scd > 0.0 or s.wipe_t > 0.0: return
	s.scd = 0.9; s.sk = 0.35; s.alt = 1 - s.alt; s.spd = maxf(100.0, s.spd - 20.0)
	var got := 0
	for o in ob:
		if o.has("ko") or o.get("fall", 0.0) > 0.0: continue
		if o.type == "surfista":
			if Vector2(o.x - s.x, o.y - SY).length() < o.r + 46.0:
				got += 1; o.fall = 1.9; o.hit = true; rep += 1; tot.push += 1
				_penalty(0.8, "interferência")
				events.append({"e": "push", "id": o.id})
				txt(o.x, o.y - 30, "empurrão!", Color("#ffb38a"), true)
				if rep >= 2: announce("Os locais não gostaram", "vais ter companhia nas próximas ondas", 2.6, Color("#ffb38a"))
				else: announce("Malandro!", "os juízes viram isso: −0,8", 2.2, Color("#ffb38a"))
			continue
		if not FISH.has(o.type) or o.warn > 0.0: continue
		var k: float = o.r / HB[o.type]
		if Vector2(o.x - s.x, (o.y - SY) * k).length() < o.r + 40.0:
			got += 1
			if o.type == "orca":
				o.hp -= 1
				if o.hp > 0:
					o.vx = (-1.0 if o.x < s.x else 1.0) * 140.0; txt(o.x, o.y - 30, "mais um!", Color("#ffd1c4")); events.append({"e": "bump", "id": o.id}); continue
			o.ko = 1.6; tot.ko += 1; man("golpe", 1.5 if o.type == "orca" else 1.0)
			events.append({"e": "ko", "id": o.id, "kind": o.type})
			txt(o.x, o.y - 30, "PONTAPÉ!" if s.alt else "BASTONADA!", Color("#fff3c4"), true)
	if got == 0: txt(s.x + 26, SY - 20, "falhou", Color(1, 1, 1, 0.8))

func _penalty(v: float, why: String) -> void:
	pen += v; pen_log.append(why)

const WIPES := {"catapulta": ["Catapulta!", "voaste por cima da prancha"], "maquina": ["Máquina de lavar!", "a onda engoliu-te"],
	"barriga": ["Chapão de barriga!", "isso deve ter doído"]}

func start_wipe(kind: String) -> void:
	s.wipe_t = 1.9; s.wipe_d = 1.9; s.wipe_k = kind; s.air = 0.0; chain = 0; chain_t = 0.0
	var w: Array = WIPES[kind]; announce(w[0], w[1], 1.8, Color("#ffd1c4"))

func wipe(why: String, kind := "") -> void:
	if s.inv > 0.0: return
	s.inv = 3.2; s.spd = maxf(110.0, s.spd * 0.6)
	d.w.hits += 1; tot.hits += 1; txt(s.x, SY - 34, why, Color("#ffd1c4")); events.append({"e": "hit"})
	_penalty(1.2, "queda")
	if kind == "": kind = ["catapulta", "catapulta", "barriga"].pick_random()
	start_wipe(kind)

# ------------------------------------------------------------------ hazards
func mk(type: String, o := {}) -> void:
	var T := trx()
	var e := {"type": type, "y": -40.0, "r": OT[type].r, "vf": OT[type].vf, "t": 0.0, "ph": randf_range(0, 6), "near": false, "warn": 0.0, "vx": 0.0, "id": randi()}
	for k in o: e[k] = o[k]
	match type:
		"rocha": if not e.has("x"): e.x = randf_range(T - 50.0, T + 25.0)
		"tubarao": e.bx = e.get("x", randf_range(C + 30.0, T))
		"surfista": e.bx = e.get("x", randf_range(C + 30.0, T - 20.0))
		"orca":
			if not e.has("x"): e.x = randf_range(C + 40.0, T - 20.0)
			e.vx = randf_range(-25, 25); e.warn = 1.4; e.hp = 2
		"seccao":
			e.frac = randf_range(0.35, 0.55); e.x = C
			if not tot.get("seen_sec", false):
				tot.seen_sec = true
				announce("Secção à frente!", "um bocado da onda rebenta antes e deixa espuma: passa por baixo, por cima junto à crista, ou atravessa com velocidade", 3.6, Color("#ffe9a8"))
	if e.has("bx"): e.x = e.bx
	ob.append(e)

func pod() -> void: pods.append({"x": randf_range(C + 50.0, trx() - 20.0), "y": -30.0, "t": 0.0, "id": randi()})

func pick() -> String:
	var p: Array = d.pool; var w := []; var total := 0.0
	for k in p:
		var v: float = (0.45 if FISH.has(k) else 1.0) + d.focus.get(k, 0.0) * (0.5 if FISH.has(k) else 1.0) + (rep * 1.5 if k == "surfista" else 0.0); w.append(v); total += v
	var r := randf() * total
	for i in p.size():
		r -= w[i]
		if r <= 0.0: return p[i]
	return p[0]

const SIT := ["serie", "fila", "fecho", "cardume", "orca"]
const SIT_NAME := {"serie": "uma série maior", "fila": "fila de surfistas", "recife": "recife raso", "fecho": "duas secções a rebentar seguidas", "cardume": "dois tubarões em patrulha", "orca": "uma orca a caçar"}

func variation() -> String:
	var ks := []
	for k in SIT: if k != d.last: ks.append(k)
	var k: String = ks.pick_random(); d.last = k
	match k:
		"serie": size_t = 1.16; size_tm = 9.0
		"fila": for i in 3: mk("surfista", {"y": -40.0 - i * 110.0})
		"fecho": mk("seccao"); mk("seccao", {"y": -210.0})
		"cardume": for i in 2: mk("tubarao", {"y": -40.0 - i * 120.0})
		"orca": mk("orca")
	return SIT_NAME[k]

func novelty() -> String:
	for k in ["seccao", "orca"]:
		if not d.pool.has(k):
			d.pool.append(k); return "Novo perigo: %s. Obriga-te a mudar de linha." % NAMES[k]
	return "Situação nova: %s." % variation()

func perfect_tube() -> void:
	perfect_t = 6.5
	announce("Tubo perfeito a formar-se", "fica junto à parede da onda e deixa a espuma aproximar-se", 3.0, Color("#7ff0dd"))
	add_log("Estás em flow: preparei-te um tubo perfeito.")

func director() -> void:
	var w: Dictionary = d.w
	var target: float = 14.0 + w.near * 9 + w.hits * 38 + w.air * 6 + ob.size() * 2 + ((110.0 - gap) * 0.35 if gap < 110.0 else 0.0) - (12.0 if w.near == 0 and w.hits == 0 and gap > 170.0 else 0.0)
	target = clampf(target, 0.0, 100.0)
	d.ten = d.ten * 0.55 + target * 0.45
	var st := "aborrecido" if d.ten < 30.0 else ("aflito" if d.ten > 60.0 else "flow")
	# locals come for you if you have been a snake
	if rep >= 2 and randf() < 0.35 and ph == "ride":
		mk("surfista", {"y": SY - 160.0, "x": clampf(s.x + randf_range(-30, 30), C + 20.0, trx()), "aggro": true})
		say("Um local larga-te em cima", "está a roubar-te a onda: tira-o do caminho ou contorna-o", 2.4, Color("#ffb38a"))
	if st == "aborrecido":
		d.int = minf(2.3, d.int + 0.12)
		var nv := novelty()
		add_log("Pareces aborrecido. A onda vai apertar. " + nv)
		say("Vais folgado: a onda vai apertar", nv.trim_suffix("."), 3.0)
	elif st == "aflito":
		d.int = maxf(0.4, d.int - 0.32)
		var m := "A onda abranda"
		if w.hits > 0: d.rest = 2.5; m += " e limpei o caminho 2,5 s"
		if pods.is_empty() and s.esc <= 0.0:
			pod(); m += ", e mandei golfinhos para te escoltar"
		add_log("Estás aflito. " + m + "."); say("Estás aflito: vou ajudar", m + ".", 3.0, Color("#bdf6ff"))
	else:
		d.int = minf(3.0, d.int + 0.03); d.quiet += 1
		if d.state != "flow":
			add_log("Entraste em flow."); say("Estás em flow", "mantenho a onda assim", 2.2, Color("#7ff0dd"))
		elif d.quiet >= 2 and perfect_t <= 0.0 and randf() < 0.4:
			d.quiet = 0; perfect_tube()
		elif d.quiet >= 3 and randf() < 0.5:
			d.quiet = 0; var v := variation(); add_log("Uma variação: " + v + "."); say("Para variar", v, 2.4)
	d.state = st; d.w = {"hits": 0, "near": 0, "air": 0}

# ------------------------------------------------------------------ between waves and heats
const UPG := [
	{"id": "curta", "n": "Prancha curta", "g": "Mais ágil e aéreos mais fáceis", "c": "Perdes velocidade mais depressa", "f": "seccao"},
	{"id": "long", "n": "Gun de ondas grandes", "g": "Velocidade de cruzeiro +20%", "c": "30% menos ágil", "f": "surfista"},
	{"id": "quilhas", "n": "Quilhas grandes", "g": "Cada pump rende 40% mais", "c": "Aéreos mais difíceis", "f": "tubarao"},
	{"id": "cera", "n": "Cera nova", "g": "Tubos valem mais para os juízes", "c": "A onda quebra 8% mais depressa", "f": "orca"}]

## called when the ride ends: judge it, rivals ride theirs
func end_wave() -> void:
	pause = true
	if tube: _tube_exit()
	var sc := judge_wave()
	my_scores.append(sc); tot.best = maxf(tot.best, sc)
	mission_add("nota", sc)
	for r in rivals: r.scores.append(clampf(snappedf(randfn(r.mu, 1.4), 0.01), 0.5, 9.8))
	stage = "judges"
	add_log("Onda %d da bateria: %.2f." % [heat_wave, sc])

func after_judges() -> void:
	if heat_wave < HEAT_WAVES:
		heat_wave += 1; start_wave()
	else:
		heat_over = true; stage = "heat"

func after_heat() -> void:
	var place := my_place()
	var final := rnd == ROUNDS.size() - 1
	if (final and place == 1) or (not final and place <= 2):
		if final:
			won_tour = true; over = true; run = false; stage = "over"; return
		rnd += 1
		var pool := []
		for u in UPG: if not taken.has(u.id): pool.append(u)
		pool.shuffle(); offer = pool.slice(0, 2)
		if offer.is_empty(): new_heat()
		else: stage = "gear"
	else:
		over = true; run = false; stage = "over"

func choose(u: Dictionary) -> void:
	match u.id:
		"curta": s.agi *= 1.3; s.fr *= 1.4
		"long": s.cruise *= 1.2; s.agi *= 0.7
		"quilhas": s.pump *= 1.4
		"cera": s.tubeM *= 1.5; d.curl *= 1.08
	taken.append(u.id); d.focus[u.f] = d.focus.get(u.f, 0.0) + 2.5
	if not d.pool.has(u.f): d.pool.append(u.f)
	add_log("Escolheste %s." % u.n); new_heat()

# ------------------------------------------------------------------ update
func _tube_exit() -> void:
	if tube_time >= 0.8: man("tubo", tube_time)
	tube_time = 0.0

func update(dt: float) -> void:
	if not run or pause: return
	if ann.has("t"): ann.t -= dt
	for x in texts: x.y -= 40.0 * dt; x.l -= dt
	texts = texts.filter(func(x): return x.l > 0.0)
	t += dt
	for o in ob:
		if o.get("fall", 0.0) > 0.0: o.fall -= dt
	if ph == "forma": _forma(dt); return
	chain_t = maxf(0.0, chain_t - dt)
	ph_t += dt
	hk = minf(1.0, hk + dt * 0.6); lipk = minf(1.0, lipk + dt * 0.45); brkk = minf(1.0, brkk + dt * 0.35)
	if ph == "drop" and ph_t < 0.5: s.tx = s.x; s.vx = 0.0
	elif ph == "drop" and ph_t < 0.6: s.tx = C + 200.0
	if ph == "drop" and ph_t > 2.2 and lipk > 0.6:
		ph = "ride"; ph_t = 0.0; announce("Missão: " + mission.txt, mission.how, 3.0, Color("#7ff0dd"))
	if ph == "ride": wt += dt
	if d.state == "flow": d.flow_t += dt
	size_tm -= dt
	if size_tm <= 0.0: size_t = 1.0
	size += (size_t - size) * dt * 0.8
	var T := trx()
	# steering
	if s.wipe_t > 0.0:
		s.wipe_t -= dt; s.tx = s.x; s.vx *= 0.9
	s.tx = clampf(s.tx, C + 10.0, T + 20.0)
	var w: float = 6.5 + s.agi / 110.0
	var acc: float = (s.tx - s.x) * w * w - 2.0 * 0.9 * w * s.vx
	s.vx = clampf(s.vx + acc * dt, -s.agi * 1.25, s.agi * 1.25)
	var px: float = s.x
	s.x += s.vx * dt; s.accs += (acc - s.accs) * minf(1.0, dt * 7.0)
	if s.x < C + 10.0: s.x = C + 10.0; s.vx = maxf(0.0, s.vx)
	var dx: float = s.x - px
	if s.air <= 0.0: s.spd += dx * s.pump if dx > 0.0 else dx * 0.45
	if s.x > T: s.spd -= (s.x - T) * 0.8 * dt
	s.spd += (s.cruise - s.spd) * s.fr * dt
	s.esc = maxf(0.0, s.esc - dt)
	if s.esc > 0.0: s.spd = maxf(s.spd, s.cruise + 50.0)
	s.spd = clampf(s.spd, 90.0, 340.0)
	s.ang += (atan2(dx / maxf(dt, 0.001), s.spd) * 0.8 - s.ang) * minf(1.0, dt * 10.0)
	s.inv = maxf(0.0, s.inv - dt); s.airCd -= dt; s.scd = maxf(0.0, s.scd - dt); s.sk = maxf(0.0, s.sk - dt)
	if s.air > 0.0:
		s.air -= dt
		if s.air <= 0.0: s.spd *= 0.92; _land()
	# manoeuvres from changes of direction on the face
	if ph == "ride" and s.air <= 0.0 and s.wipe_t <= 0.0:
		var nd := vdir
		if s.vx > 70.0: nd = 1
		elif s.vx < -70.0: nd = -1
		if nd != vdir and vdir != 0:
			if vdir == 1 and nd == -1 and s.x > C + 150.0 and s.spd >= 140.0:
				man("bottom")
			elif vdir == -1 and nd == 1 and s.x <= C + 44.0 and s.spd >= 145.0:
				man("batida"); s.spd = maxf(120.0, s.spd - 10.0); events.append({"e": "snap"})
			elif vdir == -1 and nd == 1 and s.x > C + 44.0 and s.x < C + 140.0 and s.spd >= 165.0:
				man("cutback"); gap = maxf(40.0, gap - 25.0); s.spd *= 0.92
		vdir = nd
	# the curl chases you
	var curl_spd: float = (100.0 + 30.0 * d.int) * d.curl * (0.9 + 0.1 * size)
	if ph == "drop": gap = 220.0
	elif perfect_t > 0.0: perfect_t -= dt; gap += (62.0 - gap) * minf(1.0, dt * 1.1)
	else: gap = minf(260.0, gap + (s.spd - curl_spd) * dt)
	if gap < 20.0:
		if s.inv <= 0.0: wipe("a espuma apanhou-te", "maquina")
		gap = 180.0
	var in_tube: bool = gap < 85.0 and s.x < C + 110.0 and s.wipe_t <= 0.0
	if in_tube and not tube:
		d.w.near += 1; tot.near += 1; txt(s.x + 20, SY - 34, "no tubo!", Color("#7ff0dd"))
	if tube and not in_tube: _tube_exit()
	tube = in_tube
	if tube:
		tube_time += dt * s.tubeM; tot.tube_t += dt; mission_add("tubo_s", dt); chain_t = maxf(chain_t, 1.0)
	# hazards
	if ph == "ride": d.tick += dt
	if d.tick >= 4.0: d.tick = 0.0; director()
	d.rest = maxf(0.0, d.rest - dt); spawn_t -= dt
	if spawn_t <= 0.0 and d.rest <= 0.0 and ph == "ride" and wt < WAVE - 2.0:
		mk(pick())
		if randf() < 0.06 and pods.is_empty(): pod()
		spawn_t = 2.2 / d.int * randf_range(0.75, 1.3)
	for o in ob:
		o.t += dt; o.y += s.spd * dt * o.vf
		if o.has("ko"): o.ko -= dt; continue
		if o.get("fall", 0.0) > 0.0: continue
		if o.type == "tubarao":
			if s.esc > 0.0: o.bx += (-1.0 if o.bx < s.x else 1.0) * 70.0 * dt
			else: o.bx += (s.x - o.bx) * 0.14 * minf(1.2, d.int) * dt
			o.bx = clampf(o.bx, C + 12.0, T + 30.0); o.x = o.bx + sin(o.t * 1.3 + o.ph) * 30.0
		elif o.type == "surfista":
			if o.get("aggro", false): o.bx += (s.x - o.bx) * 0.9 * dt
			o.x = o.bx + sin(o.t * 1.5 + o.ph) * (8.0 if o.get("aggro", false) else 24.0)
		elif o.type == "orca":
			if o.warn > 0.0: o.warn -= dt
			else:
				if s.esc > 0.0: o.vx += (-1.0 if o.x < s.x else 1.0) * 60.0 * dt
				o.x = clampf(o.x + o.vx * dt, C + 20.0, T + 20.0)
		if o.type == "seccao":
			var wr: float = C + (T - C) * o.frac
			if absf(o.y - SY) < 20.0 and not o.get("done", false):
				# by the time it reaches you the lip has fallen and left a band of whitewater on the face.
				# Over it at the crest = floater; through the foam = big slowdown (a wipeout if too slow);
				# below where it landed = clean pass
				if s.x < C + 45.0 and s.wipe_t <= 0.0:
					o.done = true; man("floater")
				elif s.x < wr + 8.0:
					o.done = true
					if s.spd >= 140.0:
						s.spd *= 0.6; txt(s.x, SY - 40, "atravessaste a espuma", Color("#cfefff"))
					else:
						o.hit = true; wipe("a espuma apanhou-te", "maquina")
				elif s.x < wr + 30.0:
					o.done = true; d.w.near += 1; tot.near += 1; man("pouco")
			continue
		if o.get("hit", false) or (o.type == "orca" and o.warn > 0.0) or s.air > 0.0 or s.wipe_t > 0.0: continue
		var hb: float = HB.get(o.type, 0.0)
		var dd := Vector2(o.x - s.x, (o.y - SY) * (o.r / hb if hb > 0.0 else 1.0)).length()
		if dd < o.r + 5.0:
			if FISH.has(o.type) and s.esc > 0.0:
				o.vx = (-1.0 if o.x < s.x else 1.0) * 120.0; o.bx = o.x + (-60.0 if o.x < s.x else 60.0)
			else:
				o.hit = true; wipe("tubarão!" if o.type == "tubarao" else ("orca!" if o.type == "orca" else ("choque!" if o.type == "surfista" else "rocha!")), "catapulta")
		elif dd < o.r + 30.0 and not o.near:
			o.near = true; d.w.near += 1; tot.near += 1; man("pouco")
	ob = ob.filter(func(o): return o.y < LH + 50.0 and not (o.has("ko") and o.ko <= 0.0))
	for p in pods:
		p.t += dt; p.y += s.spd * dt * 0.4
		if Vector2(p.x - s.x, p.y - SY).length() < 34.0:
			p.dead = true; s.esc = 6.0; s.spd += 60.0; gap += 40.0; txt(s.x, SY - 40, "golfinhos!", Color("#bdf6ff"))
	pods = pods.filter(func(p): return p.y < LH + 60.0 and not p.get("dead", false))
	if ph == "ride" and wt >= WAVE - 2.5 and wt - dt < WAVE - 2.5: say("A onda vai fechar", "aguenta até ao fim", 2.0)
	if ph == "ride" and wt >= WAVE and s.wipe_t <= 0.0: ob.clear(); end_wave()

func _forma(dt: float) -> void:
	ph_t += dt
	hk = minf(1.0, hk + dt * 0.12); lipk = maxf(0.0, (hk - 0.75) * 1.2); brkk = 0.0
	catch_v = maxf(0.0, catch_v - dt * 0.22); stroke = maxf(0.0, stroke - dt)
	s.x = C + 80.0 - 18.0 * hk; s.tx = s.x; s.vx = 0.0; gap = 240.0
	if hk >= 1.0 and ph_t > 2.0:
		announce("A onda passou por baixo de ti", "começa a remar quando ela levanta (zona verde)", 3.0, Color("#ffd1c4"))
		hk = 0.3; lipk = 0.0; ph_t = 0.0; catch_v = 0.0

## live estimate shown while riding
func estimate() -> float: return raw_score() if not wave_log.is_empty() or wt > 2.0 else 0.0

## world position helpers
static func X(x: float) -> float: return (x - C) * U
static func Z(y: float) -> float: return (SY - y) * ZF if y <= SY else -(y - SY) * ZB
