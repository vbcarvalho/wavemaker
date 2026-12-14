class_name Hud
extends Control
## Everything drawn on top of the 3D scene.

var main
var font: Font
var font_disp: Font
var font_bold: Font
var card_sb: StyleBoxFlat
var pill_sb: StyleBoxFlat
const TEAL := Color("#7ff0dd")
const GOLD := Color("#ffd35a")
const INK := Color("#e9fbf8")
const BG := Color(0.02, 0.12, 0.16, 0.68)

func _ready() -> void:
	font = ThemeDB.fallback_font
	if font_disp == null: font_disp = font
	if font_bold == null: font_bold = font
	card_sb = StyleBoxFlat.new(); card_sb.bg_color = Color(0.02, 0.13, 0.17, 0.74)
	card_sb.set_corner_radius_all(14); card_sb.border_color = Color(0.5, 0.94, 0.87, 0.20); card_sb.set_border_width_all(1)
	pill_sb = StyleBoxFlat.new(); pill_sb.bg_color = Color(0.02, 0.14, 0.18, 0.80)
	pill_sb.set_corner_radius_all(12); pill_sb.border_color = Color(1.0, 0.83, 0.35, 0.35); pill_sb.set_border_width_all(1)

func col_w() -> float: return minf(size.x - 40.0, 680.0)

func col_x() -> float: return (size.x - col_w()) * 0.5

func pause_rect() -> Rect2: return Rect2(size.x * 0.5 - 112.0, 20.0, 96.0, 38.0)

func hit_pause(p: Vector2) -> bool: return pause_rect().grow(8.0).has_point(p)

func mute_rect() -> Rect2:
	if main and not main.replay.is_empty(): return Rect2(size.x * 0.5 - 64.0, 20.0, 128.0, 38.0)
	return Rect2(size.x * 0.5 - 8.0, 20.0, 118.0, 38.0)

func hit_mute(p: Vector2) -> bool: return mute_rect().grow(8.0).has_point(p)

func strike_center() -> Vector2: return Vector2(col_x() + col_w() - 76.0, size.y - 110.0)

func hit_strike(p: Vector2) -> bool:
	return main.g.ph != "forma" and main.replay.is_empty() and p.distance_to(strike_center()) < 74.0

func _txt(p: Vector2, s: String, sz: int, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0, fnt: Font = null) -> void:
	var f: Font = fnt if fnt != null else font
	draw_string_outline(f, p, s, align, w, sz, 6, Color(0.02, 0.1, 0.14, 0.88))
	draw_string(f, p, s, align, w, sz, c)

func _wrap(s: String, sz: int, w: float) -> PackedStringArray:
	var out := PackedStringArray(); var line := ""
	for word in s.split(" "):
		var cand := (line + " " + word).strip_edges()
		if font.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > w and line != "":
			out.append(line); line = word
		else: line = cand
	if line != "": out.append(line)
	return out

func _draw_top_pills(kb: bool, in_replay := false) -> void:
	if not in_replay:
		var pr := pause_rect()
		draw_style_box(card_sb, pr)
		_txt(Vector2(pr.position.x, pr.position.y + 26.0), "PAUSA (P)" if kb else "II PAUSA", 14, INK, HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, font_bold)
	var mr := mute_rect()
	var off: bool = main.sound and main.sound.muted
	draw_style_box(card_sb, mr)
	var lbl := ("SEM SOM (M)" if kb else "SEM SOM") if off else ("SOM: ON (M)" if kb else "SOM: ON")
	_txt(Vector2(mr.position.x, mr.position.y + 26.0), lbl, 14, Color("#ffb38a") if off else TEAL, HORIZONTAL_ALIGNMENT_CENTER, mr.size.x, font_bold)

func _draw() -> void:
	if main == null or not main.started: return
	var g: Game = main.g; var s: Dictionary = g.s; var W := size.x; var H := size.y; var kb: bool = main.kb_mode
	var cw := col_w(); var cx := col_x()
	if not main.replay.is_empty():
		# replay: letterbox and a label, nothing else
		draw_rect(Rect2(0, 0, W, 120), Color(0, 0, 0, 0.85)); draw_rect(Rect2(0, H - 160, W, 160), Color(0, 0, 0, 0.85))
		_txt(Vector2(0, 80), "REPETIÇÃO", 38, Color("#ff6b4a"), HORIZONTAL_ALIGNMENT_CENTER, W, font_disp)
		_draw_top_pills(kb, true)
		_txt(Vector2(0, H - 92), main.replay_name.to_upper(), 42, GOLD, HORIZONTAL_ALIGNMENT_CENTER, W, font_disp)
		_txt(Vector2(0, H - 44), "Espaço ou clique para saltar" if kb else "toca para saltar", 20, INK, HORIZONTAL_ALIGNMENT_CENTER, W)
		return
	# hazard warnings: things ahead that are not on screen yet
	for o in g.ob:
		if o.has("ko") or o.y >= Game.SY - 30.0: continue
		var p: Vector2 = main.screen(o.x, o.y)
		var off: bool = main.behind_cam(o.x, o.y) or p.x < 20 or p.x > W - 20 or p.y > H - 20
		if not off: continue
		var near := clampf(1.0 - (Game.Z(o.y) - 8.0) / 20.0, 0.2, 1.0)
		var y := clampf(p.y, 200.0, H - 260.0); var x := 26.0 if p.x < W * 0.5 else W - 26.0
		var col: Color = {"tubarao": Color("#c9d6df"), "orca": Color("#111111"), "surfista": Color("#ff9a6b")}[o.type]
		col.a = 0.4 + 0.6 * near; var sz := 14.0 + near * 12.0; var dir := -1.0 if x < W * 0.5 else 1.0
		draw_colored_polygon(PackedVector2Array([Vector2(x + dir * sz, y), Vector2(x - dir * sz * 0.4, y - sz * 0.8), Vector2(x - dir * sz * 0.4, y + sz * 0.8)]), col)
	# floating texts
	for x in g.texts:
		var p: Vector2 = main.screen(x.x, x.y if x.y > 0 else Game.SY, 2.4 + (Game.SY - x.y) * 0.02)
		var c: Color = x.c; c.a *= clampf(x.l / 0.3, 0.0, 1.0)
		var big: bool = x.get("big", false)
		_txt(p, x.m, 44 if big else 29, c, HORIZONTAL_ALIGNMENT_CENTER, 0, font_disp if big else font_bold)
	# top bar
	draw_rect(Rect2(0, 0, W, 78), BG)
	draw_rect(Rect2(0, 0, W * minf(1.0, g.wt / g.WAVE), 6), Color("#ff6b4a"))
	_txt(Vector2(cx + 2, 33), ("%s · %s" % [g.spot_cfg().name, Game.ROUNDS[g.rnd]]).to_upper(), 18, TEAL, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_disp)
	_txt(Vector2(cx + 2, 62), "onda %d/%d · %d.º lugar" % [g.heat_wave, Game.HEAT_WAVES, g.my_place()], 18, INK, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_bold)
	_draw_top_pills(kb, false)
	_txt(Vector2(cx + cw - 4 - 210, 42), "%.2f" % g.estimate(), 40, GOLD if g.estimate() >= 7.0 else Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 210, font_disp)
	_txt(Vector2(cx + cw - 4 - 210, 66), "nota desta onda", 16, INK, HORIZONTAL_ALIGNMENT_RIGHT, 210)
	# goal line
	if not g.mission.is_empty() and g.ph != "forma":
		var gl: Dictionary = g.mission
		draw_style_box(card_sb, Rect2(cx, 86, cw, 48))
		draw_rect(Rect2(cx + 8, 128, (cw - 16) * minf(1.0, gl.p / gl.N), 4), GOLD if gl.done else TEAL)
		_txt(Vector2(cx + 16, 118), ("Cumprida: " if gl.done else "Missão: ") + gl.txt, 21, GOLD if gl.done else INK, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_bold)
		if not gl.done:
			_txt(Vector2(cx + cw - 16 - 120, 118), ("%.1f" % gl.p if gl.k == "tubo_s" else str(int(gl.p))) + "/" + str(gl.N), 21, TEAL, HORIZONTAL_ALIGNMENT_RIGHT, 120, font_bold)
	# combo
	if g.chain >= 1 and g.chain_t > 0.0:
		var crx := cx + cw - 8
		_txt(Vector2(crx - 200, 190), "×%d" % (g.chain + 1), 48, Color("#ffe9a8"), HORIZONTAL_ALIGNMENT_RIGHT, 200, font_disp)
		_txt(Vector2(crx - 200, 218), "manobras seguidas", 18, INK, HORIZONTAL_ALIGNMENT_RIGHT, 200)
		draw_rect(Rect2(crx - 96, 228, 96, 6), Color(1, 1, 1, 0.25)); draw_rect(Rect2(crx - 96, 228, 96 * clampf(g.chain_t / 2.8, 0, 1), 6), Color("#ffe9a8"))
	if s.esc > 0.0: _txt(Vector2(0, 170), "escolta de golfinhos %d s" % ceili(s.esc), 24, Color("#bdf6ff"), HORIZONTAL_ALIGNMENT_CENTER, W)
	# floater, stall & aerial prompts (adapted to Keyboard vs Touch/Mouse)
	var req_air := g.air_spd(); var req_360 := g.air_360_spd()
	var stall_v: float = s.get("stall", 0.0)
	if g.ph == "ride" and not g.tube and s.get("floater", false) and s.air <= 0.0 and s.wipe_t <= 0.0:
		var pf: Vector2 = main.screen(s.x, Game.SY, 3.1)
		_txt(pf, "floater pronto — desce (↓/S)!" if kb else "floater pronto — desce!", 28, GOLD, HORIZONTAL_ALIGNMENT_CENTER, 0)
	elif g.ph == "ride" and not g.tube and stall_v >= 0.35 and s.air <= 0.0 and s.wipe_t <= 0.0:
		var ps: Vector2 = main.screen(s.x, Game.SY, 3.0)
		_txt(ps, "a travar para o tubo…", 26, TEAL, HORIZONTAL_ALIGNMENT_CENTER, 0)
	elif g.ph == "ride" and not g.tube and stall_v < 0.35 and s.air <= 0.0 and s.airCd <= 0.0 and s.x <= Game.C + Game.AIR_ZONE:
		var p: Vector2 = main.screen(s.x, Game.SY, 3.2); var fast: bool = s.spd >= req_air; var fast360: bool = s.spd >= req_360
		var m := ""
		if not kb:
			if main.touch_down:
				if fast360: m = "larga: aéreo · desliza: 360!"
				elif fast: m = "larga para o aéreo!"
				elif s.vx < -45.0: m = "pouco balanço para aéreo"
			elif fast:
				m = "crista: aéreo!"
		else:
			m = "aéreo: E · 360: R!" if fast360 else ("aéreo: E" if fast else ("pouco balanço" if s.vx < -45.0 else ""))
		if m != "":
			_txt(p, m, 30 if fast else 23, Color(1, 0.91, 0.66, 0.65 + 0.35 * sin(g.t * 12.0)) if fast else Color(1, 1, 1, 0.78), HORIZONTAL_ALIGNMENT_CENTER, 0)
	if g.tube:
		var closing: bool = g.gap < 40.0
		var tmsg := ("no tubo  %.1f s · desce para sair!" if closing else "no tubo  %.1f s") % g.tube_time
		var tcol := Color("#ffb38a") if (closing and int(g.t * 8.0) % 2 == 0) else (GOLD if closing else TEAL)
		_txt(Vector2(0, H * 0.62), tmsg, 34, tcol, HORIZONTAL_ALIGNMENT_CENTER, W)
	# paddling panel
	if g.ph == "forma": _forma(g, cx, cw, H)
	# announcement
	if g.ann.get("t", 0.0) > 0.0:
		var A: Dictionary = g.ann; var al := clampf(minf(A.t / 0.4, (A.d - A.t) / 0.25 + 0.2), 0.0, 1.0)
		var aw := cw - 20.0; var ax := cx + 10.0
		var lines := _wrap(A.sub, 22, aw - 40.0); var y := 300.0 if g.ph == "forma" else H - 420.0
		draw_rect(Rect2(ax, y - 46, aw, 68 + lines.size() * 30), Color(0.02, 0.13, 0.17, 0.78 * al))
		var c: Color = A.c; c.a = al
		_txt(Vector2(ax, y), A.m, 33, c, HORIZONTAL_ALIGNMENT_CENTER, aw, font_disp)
		for i in lines.size(): _txt(Vector2(ax, y + 34 + i * 30), lines[i], 22, Color(INK, al), HORIZONTAL_ALIGNMENT_CENTER, aw)
	# contextual first-round coach banner (replaces initial wall of text)
	var hint := g.coach_hint(kb)
	if hint != "":
		var hw := cw - 8.0; var hx := cx + 4.0
		var hlines := _wrap(hint, 21, hw - 48.0)
		var hh := 24.0 + hlines.size() * 27.0
		var hy := H - 208.0 - hh
		draw_style_box(pill_sb, Rect2(hx, hy, hw, hh))
		draw_rect(Rect2(hx + 2, hy + 6, 4, hh - 12), GOLD)
		for i in hlines.size():
			_txt(Vector2(hx + 18, hy + 28 + i * 27), hlines[i], 21, INK)
	# speed bar (markers adapt to board upgrades: 1st = aéreo, 2nd = aéreo 360)
	draw_style_box(card_sb, Rect2(cx, H - 66, 308, 50))
	var ok360: bool = s.spd >= req_360; var ok: bool = s.spd >= req_air
	var slbl := "velocidade: aéreo 360!" if ok360 else ("velocidade: chega para aéreo" if ok else "velocidade")
	_txt(Vector2(cx + 16, H - 40), slbl, 18, GOLD if ok360 else (TEAL if ok else INK), HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_bold)
	draw_rect(Rect2(cx + 16, H - 29, 274, 8), Color(1, 1, 1, 0.22))
	draw_rect(Rect2(cx + 16, H - 29, 274 * clampf((s.spd - 90.0) / 250.0, 0, 1), 8), GOLD if ok360 else (TEAL if ok else INK))
	draw_rect(Rect2(cx + 16 + 274 * clampf((req_air - 90.0) / 250.0, 0.0, 1.0), H - 32, 2, 14), Color(0.5, 0.94, 0.87, 0.9))
	draw_rect(Rect2(cx + 16 + 274 * clampf((req_360 - 90.0) / 250.0, 0.0, 1.0), H - 32, 2, 14), Color(1.0, 0.83, 0.35, 0.95))
	# strike button
	if g.ph != "forma":
		var c := strike_center()
		draw_circle(c, 60, Color(0.02, 0.12, 0.16, 0.65) if s.scd > 0.0 else Color(1.0, 0.42, 0.29, 0.94))
		if s.scd > 0.0: draw_arc(c, 60, -PI / 2, -PI / 2 + TAU * (1.0 - s.scd / 0.9), 40, Color("#ffd1c4"), 6)
		_txt(Vector2(c.x - 60, c.y + (4 if kb else 10)), "GOLPE", 24, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 120, font_disp)
		if kb: _txt(Vector2(c.x - 60, c.y + 28), "[Espaço]", 15, Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_CENTER, 120)

func _forma(g: Game, cx: float, cw: float, H: float) -> void:
	var kb: bool = main.kb_mode
	var px := cx + 4.0; var pw := cw - 8.0
	var how := _wrap(g.mission_how(kb), 22, pw - 52.0)
	var ch := 120.0 + how.size() * 28.0; var y1 := H - 330.0; var y0 := y1 - 16.0 - ch
	draw_style_box(card_sb, Rect2(px, y0, pw, ch))
	_txt(Vector2(px + 24, y0 + 34), "%s · ONDA %d/%d · MISSÃO DA BATERIA" % [Game.ROUNDS[g.rnd].to_upper(), g.heat_wave, Game.HEAT_WAVES], 17, TEAL, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_disp)
	_txt(Vector2(px + 24, y0 + 74), g.mission.txt + ("  ✓" if g.mission.done else ""), 30, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_bold)
	for i in how.size(): _txt(Vector2(px + 24, y0 + 108 + i * 28), how[i], 22, Color("#cfe6e4"))
	_txt(Vector2(px + 24, y0 + 108 + how.size() * 28), "Recompensa: +1,0 no total da bateria", 20, Color("#ffe9a8"), HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_bold)
	draw_style_box(card_sb, Rect2(px, y1, pw, 150))
	var pad_msg := ("AGORA! CARREGA EM ESPAÇO" if kb else "AGORA! TOCA DEPRESSA PARA REMAR") if g.hk >= 0.5 else "A onda está a formar-se…"
	_txt(Vector2(px, y1 + 42), pad_msg, 28 if g.hk >= 0.5 else 30, GOLD if g.hk >= 0.5 else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, pw, font_disp if g.hk >= 0.5 else font_bold)
	var bx := px + 24.0; var bw := pw - 48.0; var by := y1 + 62.0
	draw_rect(Rect2(bx, by, bw, 14), Color(1, 1, 1, 0.18)); draw_rect(Rect2(bx + bw * 0.5, by, bw * 0.5, 14), Color(TEAL, 0.4)); draw_rect(Rect2(bx + bw * 0.6, by - 4, bw * 0.25, 22), TEAL)
	draw_rect(Rect2(bx + bw * g.hk - 3, by - 8, 6, 30), Color.WHITE)
	_txt(Vector2(bx, by + 42), "altura da onda", 18, Color("#cfe6e4")); _txt(Vector2(bx, by + 42), "momento ideal", 18, Color("#cfe6e4"), HORIZONTAL_ALIGNMENT_RIGHT, bw * 0.85)
	draw_rect(Rect2(bx, by + 56, bw, 10), Color(1, 1, 1, 0.18)); draw_rect(Rect2(bx, by + 56, bw * minf(1.0, g.catch_v), 10), GOLD)
	_txt(Vector2(bx, by + 84), "remada", 18, Color("#cfe6e4"))
