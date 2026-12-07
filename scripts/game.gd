class_name Game
extends RefCounted
## All gameplay rules: wave phases, steering, foam, hazards, the director, goals, combos, upgrades.
## Positions are in "game px" like the web prototype: x across the face (C = crest), y along the wave
## (SY = surfer; smaller y = ahead). Main.gd converts to world units for drawing.

const C := 62.0
const U := 0.037
const ZF := 0.06
const ZB := 0.02
const SY := 410.0
const LH := 600.0
const OT := {"rocha": {"r": 15.0, "vf": 1.0}, "tubarao": {"r": 12.0, "vf": 0.75}, "orca": {"r": 22.0, "vf": 0.6}, "surfista": {"r": 11.0, "vf": 0.55}, "seccao": {"r": 10.0, "vf": 1.0}}
const FISH := {"tubarao": true, "orca": true}
const HB := {"tubarao": 13.0, "orca": 28.0}
const NAMES := {"surfista": "outros surfistas", "seccao": "secções a fechar", "orca": "orcas", "tubarao": "tubarões", "rocha": "rochas"}
const HOW := {"tubo": "Fica junto à parede quando a espuma se aproxima: o lábio fecha-se por cima de ti.",
	"aereo": "Desce a face para ganhar velocidade (barra amarela), sobe à crista e larga o dedo.",
	"pouco": "Passa muito perto de rochas, tubarões ou surfistas sem lhes tocar.",
	"golpe": "Quando um tubarão ou orca estiver perto, toca rapidamente no ecrã ou no botão golpe.",
	"combo": "Faz manobras seguidas (tubo, aéreo, golpe, por pouco) sem parar mais de 4 s.",
	"limpo": "Não caias até ao fim da onda."}

var wave := 1
var wt := 0.0
var WAVE := 20.0
var score := 0.0
var gap := 240.0
var size := 1.0
var size_t := 1.0
var size_tm := 0.0
var tube := false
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
var combo := 0
var combo_t := 0.0
var perfect_t := 0.0
var tube_acc := 0.0
var wave_hits := 0
var goal := {}
var ann := {}
var texts := []      # floating texts {x, y, m, c, l}
var log := []
var offer := []      # upgrade options at the end of a wave
var hk := 0.3
var lipk := 0.0
var brkk := 0.0
var events := []     # one-off things for the renderer: "hit", "ko", "air", "goal"

func _init() -> void:
	new_game()

# ------------------------------------------------------------------ setup
func new_game() -> void:
	wave = 1; wt = 0.0; score = 0.0; size = 1.0; size_t = 1.0; size_tm = 0.0; tube = false; t = 0.0
	s = {"x": 102.0, "tx": 102.0, "vx": 0.0, "accs": 0.0, "spd": 150.0, "cruise": 140.0, "fr": 0.35, "agi": 430.0, "pump": 0.9,
		"lives": 4, "max": 4, "inv": 2.0, "air": 0.0, "airD": 0.8, "airCd": 0.0, "airM": 1.0, "airOk": true, "airP": 0, "wipe_t": 0.0, "wipe_d": 1.9, "wipe_k": "", "tubeM": 1.0, "ang": 0.0, "esc": 0.0, "scd": 0.0, "sk": 0.0, "alt": 0}
	ob = []; pu = []; pods = []; texts = []; log = []; taken = []
	d = {"ten": 40.0, "int": 0.6, "curl": 1.0, "tick": 0.0, "w": {"hits": 0, "near": 0, "air": 0}, "state": "flow", "flow_t": 0.0, "rest": 0.0,
		"focus": {}, "pool": ["rocha", "tubarao"], "last": "", "quiet": 0}
	tot = {"hits": 0, "near": 0, "airs": 0, "ko": 0, "tube_t": 0.0, "best_combo": 0, "goals": 0}
	combo = 0; combo_t = 0.0; perfect_t = 0.0; ann = {}; run = true; pause = false; over = false; spawn_t = 2.0
	add_log("Onda média, só rochas e um ou outro tubarão. Vou ver como fazes pump.")
	start_goal(); start_forming()

func trx() -> float: return minf(340.0, C + 232.0 * size)

func add_log(m: String) -> void:
	log.push_front(m)
	if log.size() > 12: log.pop_back()

func txt(x: float, y: float, m: String, c: Color) -> void:
	texts.append({"x": x, "y": y, "m": m, "c": c, "l": 1.1})

func announce(m: String, sub := "", dur := 2.6, c := Color.WHITE) -> void:
	ann = {"m": m, "sub": sub, "t": dur, "d": dur, "c": c}

func say(m: String, sub := "", dur := 2.6, c := Color.WHITE) -> void:
	if ann.get("t", 0.0) > 0.4: return
	announce(m, sub, dur, c)

# ------------------------------------------------------------------ wave life
func start_forming() -> void:
	hk = 0.3; lipk = 0.0; brkk = 0.0; ph = "forma"; ph_t = 0.0; catch_v = 0.0
	s.x = C + 60.0; s.tx = s.x; s.vx = 0.0; s.spd = 150.0; s.air = 0.0; gap = 240.0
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
	if hk >= 0.6 and hk <= 0.85:
		var b := 50 * wave; score += b; m = "remada no tempo certo +%d" % b
	announce("De pé!", m, 1.8, Color("#ffd35a"))
	add_log("Apanhaste a onda. Agora é surfá-la.")

# ------------------------------------------------------------------ goals & combos
const GOALS := [
	{"id": "tubo", "k": "tube", "b": 2, "why": "Quase não entras no tubo."},
	{"id": "aereo", "k": "air", "b": 1, "why": "Ainda fazes poucos aéreos."},
	{"id": "pouco", "k": "near", "b": 3, "why": "Passas longe dos perigos. Arrisca mais."},
	{"id": "golpe", "k": "ko", "b": 1, "why": "Ainda não usaste o golpe a sério."},
	{"id": "combo", "k": "combo", "b": 3, "why": "Encadeia manobras para multiplicar os pontos."},
	{"id": "limpo", "k": "clean", "b": 1, "why": "Tens caído muito. Desta vez, foco em ficar de pé."}]

func _goal_seen(id: String) -> float:
	match id:
		"tubo": return tot.tube_t
		"aereo": return tot.airs * 2.0
		"pouco": return tot.near * 0.6
		"golpe": return tot.ko * 2.0
		"combo": return float(tot.best_combo)
		_: return 10.0 - tot.hits * 2.0

func _goal_n(g: Dictionary) -> int:
	match g.id:
		"tubo", "aereo": return g.b + (wave - 1) / 2
		"pouco": return g.b + wave - 1
		"golpe", "combo": return g.b + wave / 2
		_: return 1

func _goal_text(id: String, n: int) -> String:
	match id:
		"tubo": return "Fica %d s dentro do tubo" % n
		"aereo": return "Faz %d %s" % [n, "aéreos" if n > 1 else "aéreo"]
		"pouco": return "Passa %d perigos por pouco" % n
		"golpe": return "Derruba %d %s" % [n, "predadores" if n > 1 else "predador"]
		"combo": return "Chega a um combo x%d" % n
		_: return "Acaba a onda sem cair"

func start_goal() -> void:
	var last: String = goal.get("id", "")
	var best: Dictionary = GOALS[0]; var bv := 1e9
	for g in GOALS:
		if g.id == last: continue
		var v := _goal_seen(g.id) + randf() * 1.5
		if v < bv: bv = v; best = g
	var n := _goal_n(best)
	goal = {"id": best.id, "k": best.k, "N": n, "p": 0.0, "done": false, "txt": _goal_text(best.id, n), "why": best.why}
	wave_hits = 0
	if best.id == "golpe":
		d.focus["tubarao"] = d.focus.get("tubarao", 0.0) + 3.0
		if not d.pool.has("tubarao"): d.pool.append("tubarao")
	add_log("Objetivo da onda %d: %s. %s" % [wave, goal.txt, best.why])

func goal_add(k: String, v: float) -> void:
	if goal.is_empty() or goal.done or goal.k != k: return
	goal.p = maxf(goal.p, v) if k == "combo" else goal.p + v
	if goal.p >= goal.N: goal_done()

func goal_done() -> void:
	goal.done = true; goal.p = goal.N
	var bonus := 150 * wave; score += bonus
	var m := "+%d pontos" % bonus
	if s.lives < s.max: s.lives += 1; m += " e +1 prancha"
	announce("Objetivo cumprido!", m, 2.8, Color("#ffd35a")); tot.goals += 1; events.append("goal")
	add_log("Objetivo cumprido: %s. %s." % [goal.txt, m])

func mult() -> float: return 1.0 + combo * 0.25

func combo_add(n: int, lbl := "") -> void:
	combo += n; combo_t = 4.0; tot.best_combo = maxi(tot.best_combo, combo); goal_add("combo", combo)
	if lbl != "" and combo >= 2: txt(s.x - 30, SY - 58, "%s · combo x%d" % [lbl, combo], Color("#ffe9a8"))

func combo_lose() -> void:
	if combo >= 3: announce("Combo x%d perdido" % combo, "caíste e o multiplicador voltou a zero", 1.8, Color("#ffd1c4"))
	combo = 0; combo_t = 0.0

# ------------------------------------------------------------------ actions
func try_air() -> bool:
	if not run or pause or ph != "ride" or s.air > 0.0 or s.airCd > 0.0 or s.wipe_t > 0.0 or s.x > C + AIR_ZONE: return false
	var q := clampf((s.spd - 120.0) / (AIR_SPD - 120.0), 0.0, 1.0)   # 0 = no speed, 1 = enough
	s.airD = 0.45 + 0.35 * q + clampf((s.spd - AIR_SPD) / 260.0, 0.0, 0.6); s.air = s.airD; s.airCd = 1.0
	s.airOk = randf() < 0.25 + 0.75 * q   # decided now, revealed on landing
	s.airP = roundi(40.0 * s.airM * maxf(s.spd, 150.0) / 200.0 * (0.5 + 0.5 * q))
	return true

const AIR_ZONE := 70.0
const AIR_SPD := 175.0

func _land() -> void:
	if s.airOk:
		var p: int = roundi(s.airP * mult()); score += p; tot.airs += 1; d.w.air += 1
		txt(s.x + 30, SY - 40, "aéreo +%d" % p, Color("#fff3c4")); goal_add("air", 1); combo_add(2, "aéreo"); events.append("air")
	else:
		combo_lose(); s.spd = maxf(100.0, s.spd * 0.55); gap -= 30.0; events.append("fall"); s.inv = maxf(s.inv, 2.4)
		txt(s.x + 30, SY - 40, "aterragem falhada", Color("#ffd1c4")); start_wipe("barriga")
		add_log("Aéreo sem velocidade: a aterragem falhou. Desce a face primeiro para ganhar balanço.")

func strike() -> void:
	if not run or pause: return
	if ph == "forma": paddle(); return
	if s.scd > 0.0: return
	s.scd = 0.9; s.sk = 0.3; s.alt = 1 - s.alt; s.spd = maxf(100.0, s.spd - 20.0)
	var got := 0
	for o in ob:
		if not FISH.has(o.type) or o.has("ko") or o.warn > 0.0: continue
		var k: float = o.r / HB[o.type]
		if Vector2(o.x - s.x, (o.y - SY) * k).length() < o.r + 40.0:
			got += 1
			if o.type == "orca":
				o.hp -= 1
				if o.hp > 0:
					o.vx = (-1.0 if o.x < s.x else 1.0) * 140.0; txt(o.x, o.y - 30, "mais um!", Color("#ffd1c4")); continue
			o.ko = 1.0; tot.ko += 1; score += (60.0 if o.type == "orca" else 25.0) * mult()
			goal_add("ko", 1); combo_add(1, "golpe"); events.append("ko")
			txt(o.x, o.y - 30, "pontapé!" if s.alt else "bastonada!", Color("#fff3c4"))
	if got == 0: txt(s.x + 26, SY - 20, "falhou", Color(1, 1, 1, 0.8))

const WIPES := {"catapulta": ["Catapulta!", "voaste por cima da prancha"], "maquina": ["Máquina de lavar!", "a onda engoliu-te"],
	"barriga": ["Chapão de barriga!", "isso deve ter doído"]}

func start_wipe(kind: String) -> void:
	s.wipe_t = 1.9; s.wipe_d = 1.9; s.wipe_k = kind; s.air = 0.0
	var w: Array = WIPES[kind]; announce(w[0], w[1], 1.8, Color("#ffd1c4"))

func wipe(why: String, kind := "") -> void:
	if s.inv > 0.0: return
	combo_lose(); wave_hits += 1; s.lives -= 1; s.inv = 3.2; s.spd = maxf(110.0, s.spd * 0.6)
	d.w.hits += 1; tot.hits += 1; txt(s.x, SY - 34, why, Color("#ffd1c4")); events.append("hit")
	if kind == "": kind = ["catapulta", "catapulta", "barriga"].pick_random()
	start_wipe(kind)
	if s.lives <= 0:
		run = false; over = true
		add_log("Fim da sessão. Passaste %d%% do tempo em flow." % roundi(d.flow_t / maxf(t, 1.0) * 100.0))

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
		"seccao": e.frac = randf_range(0.35, 0.55); e.x = C
	if e.has("bx"): e.x = e.bx
	ob.append(e)

func pod() -> void: pods.append({"x": randf_range(C + 50.0, trx() - 20.0), "y": -30.0, "t": 0.0, "id": randi()})

func pick() -> String:
	var p: Array = d.pool; var w := []; var total := 0.0
	for k in p:
		var v: float = 1.0 + d.focus.get(k, 0.0); w.append(v); total += v
	var r := randf() * total
	for i in p.size():
		r -= w[i]
		if r <= 0.0: return p[i]
	return p[0]

const SIT := ["serie", "fila", "recife", "fecho", "cardume", "orca"]
const SIT_NAME := {"serie": "uma série maior", "fila": "fila de surfistas", "recife": "recife raso", "fecho": "duas secções a fechar seguidas", "cardume": "tubarões em patrulha", "orca": "uma orca a caçar"}

func variation() -> String:
	var ks := []
	for k in SIT: if k != d.last: ks.append(k)
	var k: String = ks.pick_random(); d.last = k
	match k:
		"serie": size_t = 1.16; size_tm = 9.0
		"fila": for i in 3: mk("surfista", {"y": -40.0 - i * 110.0})
		"recife": for i in 4: mk("rocha", {"y": -40.0 - i * 85.0})
		"fecho": mk("seccao"); mk("seccao", {"y": -210.0})
		"cardume": for i in 3: mk("tubarao", {"y": -40.0 - i * 90.0})
		"orca": mk("orca")
	return SIT_NAME[k]

func novelty() -> String:
	for k in ["surfista", "seccao", "orca"]:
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
	if st == "aborrecido":
		d.int = minf(2.3, d.int + 0.12)
		var nv := novelty()
		add_log("Pareces aborrecido (longe da espuma, sem sustos). A onda quebra mais depressa. " + nv)
		say("Vais folgado: a onda vai apertar", nv.trim_suffix("."), 3.0)
	elif st == "aflito":
		d.int = maxf(0.4, d.int - 0.32)
		var m := "A onda abranda"
		if w.hits > 0: d.rest = 2.5; m += " e limpei o caminho 2,5 s"
		if s.lives <= 1 and pu.is_empty():
			pu.append({"x": randf_range(C + 40.0, trx() - 20.0), "y": -20.0, "id": randi()}); m += ", e vem aí uma prancha extra"
		elif pods.is_empty() and s.esc <= 0.0:
			pod(); m += ", e mandei golfinhos para te escoltar"
		add_log("Estás aflito. " + m + "."); say("Estás aflito: vou ajudar", m + ".", 3.0, Color("#bdf6ff"))
	else:
		d.int = minf(3.0, d.int + 0.03); d.quiet += 1
		if d.state != "flow":
			add_log("Entraste em flow. Mantenho a onda assim."); say("Estás em flow", "mantenho a onda assim", 2.2, Color("#7ff0dd"))
		elif d.quiet >= 2 and perfect_t <= 0.0 and randf() < 0.4:
			d.quiet = 0; perfect_tube()
		elif d.quiet >= 3 and randf() < 0.5:
			d.quiet = 0; var v := variation(); add_log("Uma variação para não ficar repetitivo: " + v + "."); say("Para variar", v, 2.4)
	d.state = st; d.w = {"hits": 0, "near": 0, "air": 0}

# ------------------------------------------------------------------ upgrades between waves
const UPG := [
	{"id": "curta", "n": "Prancha curta", "g": "Mais ágil e aéreos valem o dobro", "c": "Perdes velocidade 40% mais depressa", "f": "seccao", "m": "Com prancha curta vais querer manobras, por isso vou fechar mais secções."},
	{"id": "long", "n": "Longboard", "g": "Velocidade de cruzeiro +20%", "c": "30% menos ágil", "f": "surfista", "m": "O longboard custa a virar, por isso vou pôr mais surfistas no teu caminho."},
	{"id": "quilhas", "n": "Quilhas grandes", "g": "Cada pump rende 40% mais", "c": "Aéreos valem metade", "f": "tubarao", "m": "Com mais tração andas a meio da onda, onde os tubarões patrulham."},
	{"id": "leash", "n": "Leash reforçado", "g": "+1 prancha e recuperas todas", "c": "Velocidade de cruzeiro −10%", "f": "rocha", "m": "Aguentas mais quedas, por isso a maré baixou e o recife ficou mais raso."},
	{"id": "cera", "n": "Cera nova", "g": "O tubo dá pontos a dobrar", "c": "A onda quebra 8% mais depressa", "f": "orca", "m": "Vais querer ficar no tubo, e é junto à rebentação que as orcas caçam."}]

func wave_end() -> void:
	pause = true
	if goal.k == "clean" and wave_hits == 0 and not goal.done: goal_done()
	offer = []
	var pool := []
	for u in UPG: if not taken.has(u.id): pool.append(u)
	pool.shuffle(); offer = pool.slice(0, 2)
	add_log("Fim da onda %d. Vou ver que material escolhes." % wave)
	if offer.is_empty(): next_wave()

func choose(u: Dictionary) -> void:
	match u.id:
		"curta": s.agi *= 1.3; s.airM *= 2.0; s.fr *= 1.4
		"long": s.cruise *= 1.2; s.agi *= 0.7
		"quilhas": s.pump *= 1.4; s.airM *= 0.5
		"leash": s.max += 1; s.lives = s.max; s.cruise *= 0.9
		"cera": s.tubeM *= 2.0; d.curl *= 1.08
	taken.append(u.id); d.focus[u.f] = d.focus.get(u.f, 0.0) + 2.5
	if not d.pool.has(u.f): d.pool.append(u.f)
	add_log("Escolheste %s. %s" % [u.n, u.m]); next_wave()

func next_wave() -> void:
	wave += 1; wt = 0.0; s.inv = 1.5; combo = 0; perfect_t = 0.0; s.spd = 150.0; spawn_t = 2.0; pause = false; offer = []
	start_goal(); start_forming()

# ------------------------------------------------------------------ update
func update(dt: float) -> void:
	if not run or pause: return
	events.clear()
	if ann.has("t"): ann.t -= dt
	for x in texts: x.y -= 40.0 * dt; x.l -= dt
	texts = texts.filter(func(x): return x.l > 0.0)
	t += dt
	if ph == "forma": _forma(dt); return
	if combo_t > 0.0:
		combo_t -= dt
		if combo_t <= 0.0: combo = 0
	ph_t += dt
	hk = minf(1.0, hk + dt * 0.6); lipk = minf(1.0, lipk + dt * 0.45); brkk = minf(1.0, brkk + dt * 0.35)
	if ph == "drop" and ph_t < 0.5: s.tx = s.x; s.vx = 0.0
	elif ph == "drop" and ph_t < 0.6: s.tx = C + 200.0
	if ph == "drop" and ph_t > 2.2 and lipk > 0.6:
		ph = "ride"; ph_t = 0.0; announce("Objetivo: " + goal.txt, HOW[goal.id], 3.2, Color("#7ff0dd"))
	if ph == "ride": wt += dt
	if d.state == "flow": d.flow_t += dt
	size_tm -= dt
	if size_tm <= 0.0: size_t = 1.0
	size += (size_t - size) * dt * 0.8
	var T := trx()
	# steering: spring towards the target set by the finger
	if s.wipe_t > 0.0:
		s.wipe_t -= dt; s.tx = s.x; s.vx *= 0.9
		if s.wipe_t <= 0.0: s.tx = s.x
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
	# the curl chases you
	var curl_spd: float = (100.0 + 30.0 * d.int) * d.curl * (0.9 + 0.1 * size)
	if ph == "drop": gap = 220.0
	elif perfect_t > 0.0: perfect_t -= dt; gap += (62.0 - gap) * minf(1.0, dt * 1.1)
	else: gap = minf(260.0, gap + (s.spd - curl_spd) * dt)
	if gap < 20.0:
		if s.inv <= 0.0: wipe("a espuma apanhou-te", "maquina")
		gap = 180.0
	var in_tube: bool = gap < 85.0 and s.x < C + 110.0
	if in_tube and not tube:
		d.w.near += 1; tot.near += 1; txt(s.x + 20, SY - 34, "no tubo!", Color("#7ff0dd")); combo_add(1, "tubo"); tube_acc = 0.0
	tube = in_tube
	if tube:
		score += 25.0 * dt * s.tubeM * mult(); goal_add("tube", dt); tot.tube_t += dt; tube_acc += dt; combo_t = maxf(combo_t, 1.5)
		if tube_acc >= 1.2: tube_acc = 0.0; combo_add(1)
	score += s.spd * dt * 0.02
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
		if o.type == "tubarao":
			if s.esc > 0.0: o.bx += (-1.0 if o.bx < s.x else 1.0) * 70.0 * dt
			else: o.bx += (s.x - o.bx) * 0.14 * minf(1.2, d.int) * dt
			o.bx = clampf(o.bx, C + 12.0, T + 30.0); o.x = o.bx + sin(o.t * 1.3 + o.ph) * 30.0
		elif o.type == "surfista": o.x = o.bx + sin(o.t * 1.5 + o.ph) * 24.0
		elif o.type == "orca":
			if o.warn > 0.0: o.warn -= dt
			else:
				if s.esc > 0.0: o.vx += (-1.0 if o.x < s.x else 1.0) * 60.0 * dt
				o.x = clampf(o.x + o.vx * dt, C + 20.0, T + 20.0)
		if o.type == "seccao":
			var wr: float = C + (T - C) * o.frac
			if absf(o.y - SY) < 20.0 and s.x < wr + 10.0:
				if not o.get("hit", false): o.hit = true; wipe("a secção fechou", "maquina")
			elif absf(o.y - SY) < 20.0 and s.x < wr + 34.0 and not o.near:
				o.near = true; d.w.near += 1; tot.near += 1; goal_add("near", 1); combo_add(1); score += 5.0 * mult(); txt(s.x, SY - 34, "por pouco!", Color("#7ff0dd"))
			continue
		if o.get("hit", false) or (o.type == "orca" and o.warn > 0.0) or s.air > 0.0: continue
		var hb: float = HB.get(o.type, 0.0)
		var dd := Vector2(o.x - s.x, (o.y - SY) * (o.r / hb if hb > 0.0 else 1.0)).length()
		if dd < o.r + 5.0:
			if FISH.has(o.type) and s.esc > 0.0:
				o.vx = (-1.0 if o.x < s.x else 1.0) * 120.0; o.bx = o.x + (-60.0 if o.x < s.x else 60.0)
			else:
				o.hit = true; wipe("tubarão!" if o.type == "tubarao" else ("orca!" if o.type == "orca" else "caíste!"))
		elif dd < o.r + 30.0 and not o.near:
			o.near = true; d.w.near += 1; tot.near += 1; score += 5.0 * mult(); goal_add("near", 1); combo_add(1); txt(s.x, SY - 34, "por pouco!", Color("#7ff0dd"))
	ob = ob.filter(func(o): return o.y < LH + 50.0 and not (o.has("ko") and o.ko <= 0.0))
	for p in pods:
		p.t += dt; p.y += s.spd * dt * 0.4
		if Vector2(p.x - s.x, p.y - SY).length() < 34.0:
			p.dead = true; s.esc = 6.0; s.spd += 60.0; gap += 40.0; txt(s.x, SY - 40, "golfinhos!", Color("#bdf6ff"))
			add_log("Apanhaste os golfinhos. Escolta de 6 s: mais velocidade e os predadores afastam-se.")
	pods = pods.filter(func(p): return p.y < LH + 60.0 and not p.get("dead", false))
	for p in pu:
		p.y += s.spd * dt
		if Vector2(p.x - s.x, p.y - SY).length() < 24.0:
			p.dead = true; s.lives = mini(s.max, s.lives + 1); txt(s.x, SY - 34, "+1 prancha", Color("#ffd35a"))
	pu = pu.filter(func(p): return p.y < LH + 40.0 and not p.get("dead", false))
	if ph == "ride" and wt >= WAVE - 2.5 and wt - dt < WAVE - 2.5: say("A onda vai fechar", "aguenta até ao fim", 2.0)
	if ph == "ride" and wt >= WAVE and (ob.is_empty() or wt >= WAVE + 3.0): ob.clear(); wave_end()

func _forma(dt: float) -> void:
	ph_t += dt
	hk = minf(1.0, hk + dt * 0.12); lipk = maxf(0.0, (hk - 0.75) * 1.2); brkk = 0.0
	catch_v = maxf(0.0, catch_v - dt * 0.22); stroke = maxf(0.0, stroke - dt)
	s.x = C + 60.0 - 40.0 * hk; s.tx = s.x; s.vx = 0.0; gap = 240.0
	if hk >= 1.0 and ph_t > 2.0:
		announce("A onda passou por baixo de ti", "começa a remar quando ela levanta (zona verde)", 3.0, Color("#ffd1c4"))
		add_log("Perdeste a onda: remaste tarde. Vem outra.")
		hk = 0.3; lipk = 0.0; ph_t = 0.0; catch_v = 0.0

## world position helpers
static func X(x: float) -> float: return (x - C) * U
static func Z(y: float) -> float: return (SY - y) * ZF if y <= SY else -(y - SY) * ZB
