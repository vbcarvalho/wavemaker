class_name Hud
extends Control
## Everything drawn on top of the 3D scene.

var main
var font: Font
const TEAL := Color("#7ff0dd")
const GOLD := Color("#ffd35a")
const INK := Color("#e9fbf8")
const BG := Color(0.02, 0.12, 0.16, 0.62)

func _ready() -> void:
	font = ThemeDB.fallback_font

func strike_center() -> Vector2: return Vector2(size.x - 96, size.y - 110)

func hit_strike(p: Vector2) -> bool:
	return main.g.ph != "forma" and p.distance_to(strike_center()) < 74.0

func _txt(p: Vector2, s: String, sz: int, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	draw_string_outline(font, p, s, align, w, sz, 6, Color(0.02, 0.1, 0.14, 0.85))
	draw_string(font, p, s, align, w, sz, c)

func _wrap(s: String, sz: int, w: float) -> PackedStringArray:
	var out := PackedStringArray(); var line := ""
	for word in s.split(" "):
		var cand := (line + " " + word).strip_edges()
		if font.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > w and line != "":
			out.append(line); line = word
		else: line = cand
	if line != "": out.append(line)
	return out

func _draw() -> void:
	if main == null or not main.started: return
	var g: Game = main.g; var s: Dictionary = g.s; var W := size.x; var H := size.y
	if not main.replay.is_empty():
		# replay: letterbox and a label, nothing else
		draw_rect(Rect2(0, 0, W, 120), Color(0, 0, 0, 0.85)); draw_rect(Rect2(0, H - 160, W, 160), Color(0, 0, 0, 0.85))
		_txt(Vector2(0, 80), "REPETIÇÃO", 40, Color("#ff6b4a"), HORIZONTAL_ALIGNMENT_CENTER, W)
		_txt(Vector2(0, H - 92), main.replay_name, 44, GOLD, HORIZONTAL_ALIGNMENT_CENTER, W)
		_txt(Vector2(0, H - 44), "toca para saltar", 20, INK, HORIZONTAL_ALIGNMENT_CENTER, W)
		return
	# hazard warnings: things ahead that are not on screen yet
	for o in g.ob:
		if o.has("ko") or o.y >= Game.SY - 30.0: continue
		var p: Vector2 = main.screen(o.x if o.type != "seccao" else Game.C + 20.0, o.y)
		var off: bool = main.behind_cam(o.x, o.y) or p.x < 20 or p.x > W - 20 or p.y > H - 20
		if not off: continue
		var near := clampf(1.0 - (Game.Z(o.y) - 8.0) / 20.0, 0.2, 1.0)
		var y := clampf(p.y, 200.0, H - 260.0); var x := 26.0 if p.x < W * 0.5 else W - 26.0
		var col: Color = {"tubarao": Color("#c9d6df"), "orca": Color("#111111"), "rocha": Color("#7a6a55"), "surfista": Color("#ff9a6b"), "seccao": Color.WHITE}[o.type]
		col.a = 0.4 + 0.6 * near; var sz := 14.0 + near * 12.0; var dir := -1.0 if x < W * 0.5 else 1.0
		draw_colored_polygon(PackedVector2Array([Vector2(x + dir * sz, y), Vector2(x - dir * sz * 0.4, y - sz * 0.8), Vector2(x - dir * sz * 0.4, y + sz * 0.8)]), col)
	# label the closing sections so it is clear what they are
	for o in g.ob:
		if o.type != "seccao" or o.get("done", false) or o.y > Game.SY + 10.0: continue
		var xm: float = Game.C + (g.trx() - Game.C) * o.frac * 0.5
		if main.behind_cam(xm, o.y): continue
		var p: Vector2 = main.screen(xm, o.y, 5.0)
		if p.x > 10 and p.x < W - 10 and p.y > 90 and p.y < H - 200:
			_txt(p, "secção!", 26, Color("#ffe9a8"), HORIZONTAL_ALIGNMENT_CENTER, 0)
	# floating texts
	for x in g.texts:
		var p: Vector2 = main.screen(x.x, x.y if x.y > 0 else Game.SY, 2.4 + (Game.SY - x.y) * 0.02)
		var c: Color = x.c; c.a *= clampf(x.l / 0.3, 0.0, 1.0)
		_txt(p, x.m, 46 if x.get("big", false) else 30, c, HORIZONTAL_ALIGNMENT_CENTER, 0)
	# top bar
	draw_rect(Rect2(0, 0, W, 76), BG)
	draw_rect(Rect2(0, 0, W * minf(1.0, g.wt / g.WAVE), 6), Color("#ff6b4a"))
	_txt(Vector2(22, 34), Game.ROUNDS[g.rnd], 22, TEAL)
	_txt(Vector2(22, 62), "onda %d/%d · %d.º lugar" % [g.heat_wave, Game.HEAT_WAVES, g.my_place()], 20, INK)
	_txt(Vector2(W - 24 - 200, 40), "%.2f" % g.estimate(), 40, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 200)
	_txt(Vector2(W - 24 - 200, 66), "nota desta onda", 16, INK, HORIZONTAL_ALIGNMENT_RIGHT, 200)
	# goal line
	if not g.mission.is_empty() and g.ph != "forma":
		var gl: Dictionary = g.mission
		draw_rect(Rect2(20, 86, W - 40, 46), BG)
		draw_rect(Rect2(20, 128, (W - 40) * minf(1.0, gl.p / gl.N), 4), GOLD if gl.done else TEAL)
		_txt(Vector2(36, 118), ("Cumprida: " if gl.done else "Missão: ") + gl.txt, 22, GOLD if gl.done else INK)
		if not gl.done:
			_txt(Vector2(W - 36 - 120, 118), ("%.1f" % gl.p if gl.k == "tubo_s" else str(int(gl.p))) + "/" + str(gl.N), 22, INK, HORIZONTAL_ALIGNMENT_RIGHT, 120)
	# combo
	if g.chain >= 1 and g.chain_t > 0.0:
		_txt(Vector2(W - 28 - 200, 190), "×%d" % (g.chain + 1), 48, Color("#ffe9a8"), HORIZONTAL_ALIGNMENT_RIGHT, 200)
		_txt(Vector2(W - 28 - 200, 218), "manobras seguidas", 18, INK, HORIZONTAL_ALIGNMENT_RIGHT, 200)
		draw_rect(Rect2(W - 28 - 96, 228, 96, 6), Color(1, 1, 1, 0.25)); draw_rect(Rect2(W - 28 - 96, 228, 96 * clampf(g.chain_t / 2.8, 0, 1), 6), Color("#ffe9a8"))
	if s.esc > 0.0: _txt(Vector2(0, 170), "escolta de golfinhos %d s" % ceili(s.esc), 24, Color("#bdf6ff"), HORIZONTAL_ALIGNMENT_CENTER, W)
	# aerial prompt
	if g.ph == "ride" and s.air <= 0.0 and s.airCd <= 0.0 and s.x <= Game.C + Game.AIR_ZONE:
		var p: Vector2 = main.screen(s.x, Game.SY, 3.2); var fast: bool = s.spd >= Game.AIR_SPD
		var m := ("larga para o aéreo!" if fast else "larga para saltar (pouco balanço)") if main.touch_down else "aéreo: E"
		_txt(p, m, 30 if fast else 24, Color(1, 0.91, 0.66, 0.65 + 0.35 * sin(g.t * 12.0)) if fast else Color(1, 1, 1, 0.8), HORIZONTAL_ALIGNMENT_CENTER, 0)
	if g.tube: _txt(Vector2(0, H * 0.62), "no tubo  %.1f s" % g.tube_time, 34, TEAL, HORIZONTAL_ALIGNMENT_CENTER, W)
	# paddling panel
	if g.ph == "forma": _forma(g, W, H)
	# announcement
	if g.ann.get("t", 0.0) > 0.0:
		var A: Dictionary = g.ann; var al := clampf(minf(A.t / 0.4, (A.d - A.t) / 0.25 + 0.2), 0.0, 1.0)
		var lines := _wrap(A.sub, 22, W - 100); var y := 300.0 if g.ph == "forma" else H - 420.0
		draw_rect(Rect2(30, y - 44, W - 60, 64 + lines.size() * 30), Color(BG, 0.7 * al))
		var c: Color = A.c; c.a = al
		_txt(Vector2(30, y), A.m, 34, c, HORIZONTAL_ALIGNMENT_CENTER, W - 60)
		for i in lines.size(): _txt(Vector2(30, y + 34 + i * 30), lines[i], 22, Color(INK, al), HORIZONTAL_ALIGNMENT_CENTER, W - 60)
	# speed bar
	draw_rect(Rect2(20, H - 64, 290, 48), BG)
	var ok: bool = s.spd >= Game.AIR_SPD
	_txt(Vector2(36, H - 40), "velocidade: chega para aéreo" if ok else "velocidade", 18, INK)
	draw_rect(Rect2(36, H - 30, 258, 8), Color(1, 1, 1, 0.25)); draw_rect(Rect2(36, H - 30, 258 * clampf((s.spd - 90.0) / 250.0, 0, 1), 8), GOLD if ok else INK)
	draw_rect(Rect2(36 + 258 * (Game.AIR_SPD - 90.0) / 250.0, H - 33, 2, 14), Color(1, 1, 1, 0.8))
	# strike button
	if g.ph != "forma":
		var c := strike_center()
		draw_circle(c, 60, Color(0.02, 0.12, 0.16, 0.6) if s.scd > 0.0 else Color(1.0, 0.42, 0.29, 0.92))
		if s.scd > 0.0: draw_arc(c, 60, -PI / 2, -PI / 2 + TAU * (1.0 - s.scd / 0.9), 40, Color("#ffd1c4"), 6)
		_txt(Vector2(c.x - 60, c.y + 10), "golpe", 28, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 120)

func _forma(g: Game, W: float, H: float) -> void:
	var how := _wrap(g.mission.how, 22, W - 100)
	var ch := 120.0 + how.size() * 28.0; var y1 := H - 330.0; var y0 := y1 - 16.0 - ch
	draw_rect(Rect2(24, y0, W - 48, ch), Color(BG, 0.78))
	_txt(Vector2(48, y0 + 34), "%s · ONDA %d/%d · MISSÃO DA BATERIA" % [Game.ROUNDS[g.rnd].to_upper(), g.heat_wave, Game.HEAT_WAVES], 18, TEAL)
	_txt(Vector2(48, y0 + 74), g.mission.txt + ("  ✓" if g.mission.done else ""), 32, Color.WHITE)
	for i in how.size(): _txt(Vector2(48, y0 + 108 + i * 28), how[i], 22, Color("#cfe6e4"))
	_txt(Vector2(48, y0 + 108 + how.size() * 28), "Recompensa: +1,0 no total da bateria", 20, Color("#ffe9a8"))
	draw_rect(Rect2(24, y1, W - 48, 150), Color(BG, 0.78))
	_txt(Vector2(24, y1 + 42), "Agora! Toca depressa para remar" if g.hk >= 0.5 else "A onda está a formar-se…", 32, GOLD if g.hk >= 0.5 else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, W - 48)
	var bx := 48.0; var bw := W - 96.0; var by := y1 + 62.0
	draw_rect(Rect2(bx, by, bw, 14), Color(1, 1, 1, 0.18)); draw_rect(Rect2(bx + bw * 0.5, by, bw * 0.5, 14), Color(TEAL, 0.4)); draw_rect(Rect2(bx + bw * 0.6, by - 4, bw * 0.25, 22), TEAL)
	draw_rect(Rect2(bx + bw * g.hk - 3, by - 8, 6, 30), Color.WHITE)
	_txt(Vector2(bx, by + 42), "altura da onda", 18, Color("#cfe6e4")); _txt(Vector2(bx, by + 42), "momento ideal", 18, Color("#cfe6e4"), HORIZONTAL_ALIGNMENT_RIGHT, bw * 0.85)
	draw_rect(Rect2(bx, by + 56, bw, 10), Color(1, 1, 1, 0.18)); draw_rect(Rect2(bx, by + 56, bw * minf(1.0, g.catch_v), 10), GOLD)
	_txt(Vector2(bx, by + 84), "remada", 18, Color("#cfe6e4"))
