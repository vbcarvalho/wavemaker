class_name Hud
extends Control
## Everything drawn on top of the 3D scene (adaptive to Landscape 16:9..21:9 and Portrait Web).

var main
var font: Font
var font_disp: Font
var font_bold: Font
var card_sb: StyleBoxFlat
var pill_sb: StyleBoxFlat
var lens_drops: Array = []
var drop_acc := 0.0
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

func is_land() -> bool: return size.x >= size.y

func col_w() -> float: return minf(size.x - (88.0 if is_land() else 40.0), 680.0)

func col_x() -> float: return (size.x - col_w()) * 0.5

func edge_l() -> float: return 44.0 if is_land() else col_x()

func edge_r() -> float: return (size.x - 44.0) if is_land() else (col_x() + col_w())

func pause_rect() -> Rect2:
	if is_land(): return Rect2(size.x * 0.5 - 168.0, 14.0, 92.0, 36.0)
	return Rect2(244.0, 20.0, 86.0, 38.0)

func hit_pause(p: Vector2) -> bool: return pause_rect().grow(5.0).has_point(p)

func cam_rect() -> Rect2:
	if is_land():
		if main and not main.replay.is_empty(): return Rect2(size.x * 0.5 - 122.0, 14.0, 114.0, 36.0)
		return Rect2(size.x * 0.5 - 68.0, 14.0, 112.0, 36.0)
	if main and not main.replay.is_empty(): return Rect2(size.x * 0.5 - 110.0, 20.0, 104.0, 38.0)
	return Rect2(336.0, 20.0, 102.0, 38.0)

func hit_cam(p: Vector2) -> bool: return cam_rect().grow(5.0).has_point(p)

func mute_rect() -> Rect2:
	if is_land():
		if main and not main.replay.is_empty(): return Rect2(size.x * 0.5 + 2.0, 14.0, 120.0, 36.0)
		return Rect2(size.x * 0.5 + 52.0, 14.0, 116.0, 36.0)
	if main and not main.replay.is_empty(): return Rect2(size.x * 0.5 + 2.0, 20.0, 108.0, 38.0)
	return Rect2(444.0, 20.0, 104.0, 38.0)

func hit_mute(p: Vector2) -> bool: return mute_rect().grow(5.0).has_point(p)

func strike_radius() -> float: return 54.0 if is_land() else 56.0

func strike_center() -> Vector2:
	if is_land(): return Vector2(edge_r() - 56.0, size.y - 76.0)
	return Vector2(edge_r() - 68.0, size.y - 104.0)

func hit_strike(p: Vector2) -> bool:
	if main.g.pure_surf(): return false
	return main.g.ph != "forma" and main.replay.is_empty() and p.distance_to(strike_center()) < strike_radius() + 10.0

func air_radius() -> float:
	if main and main.g and main.g.pure_surf(): return 54.0 if is_land() else 52.0
	return 48.0 if is_land() else 46.0

func air_center() -> Vector2:
	if main and main.g and main.g.pure_surf():
		if is_land(): return Vector2(edge_r() - 62.0, size.y - 76.0)
		return Vector2(edge_r() - 72.0, size.y - 102.0)
	if is_land(): return Vector2(edge_r() - 178.0, size.y - 72.0)
	return Vector2(edge_r() - 186.0, size.y - 98.0)

func hit_air(p: Vector2) -> bool:
	return main.g.ph != "forma" and main.replay.is_empty() and p.distance_to(air_center()) < air_radius() + 10.0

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
	var ty_off := 24.0 if is_land() else 26.0
	if not in_replay:
		var pr := pause_rect()
		draw_style_box(card_sb, pr)
		_txt(Vector2(pr.position.x, pr.position.y + ty_off), "PAUSA (P)" if kb else "II PAUSA", 13, INK, HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, font_bold)
	var cr := cam_rect()
	var cm: String = main.cam_mode if main else "auto"
	var sh: String = main.shot if main else "lateral"
	var fixed := cm != "auto"
	var act_sub := sh in ["pov", "housing", "tele"]
	draw_style_box(pill_sb if (fixed or act_sub) else card_sb, cr)
	var m_names := {"pov": "POV", "housing": "ÁGUA", "tele": "TELE"}
	var clbl := ""
	if fixed:
		clbl = "%s (C)" % m_names.get(cm, "AUTO") if kb else "CÂM: %s" % m_names.get(cm, "AUTO")
	elif act_sub:
		clbl = "AUTO·%s" % m_names.get(sh, "")
	else:
		clbl = "AUTO (C)" if kb else "CÂM: AUTO"
	_txt(Vector2(cr.position.x, cr.position.y + ty_off), clbl, 13, GOLD if fixed else (TEAL if act_sub else INK), HORIZONTAL_ALIGNMENT_CENTER, cr.size.x, font_bold)
	var mr := mute_rect()
	var off: bool = main.sound and main.sound.muted
	draw_style_box(card_sb, mr)
	var lbl := ("SEM SOM (M)" if kb else "SEM SOM") if off else ("SOM: ON (M)" if kb else "SOM: ON")
	_txt(Vector2(mr.position.x, mr.position.y + ty_off), lbl, 13, Color("#ffb38a") if off else TEAL, HORIZONTAL_ALIGNMENT_CENTER, mr.size.x, font_bold)

func step_lens_drops(dt: float, active: bool, rate: float) -> void:
	if not active:
		lens_drops.clear(); drop_acc = 0.0; return
	if dt <= 0.0: return
	drop_acc += rate * dt
	while drop_acc >= 1.0:
		drop_acc -= 1.0
		if lens_drops.size() < 22:
			# Bias water droplets toward the outer 72% of the GoPro glass so center sightline stays crisp
			var ang := randf() * TAU
			var rad := lerpf(0.28, 0.49, pow(randf(), 0.55))
			var uv := Vector2(0.5 + cos(ang) * rad, clampf(0.50 + sin(ang) * rad * 0.92, 0.12, 0.88))
			lens_drops.append({"uv": uv, "r": randf_range(4.5, 13.5), "t": 0.0, "d": randf_range(1.3, 2.4), "sl": randf_range(0.014, 0.038)})
	var keep := []
	for drp: Dictionary in lens_drops:
		drp.t = float(drp.t) + dt
		if float(drp.t) >= float(drp.d): continue
		var uv_p: Vector2 = drp.uv
		uv_p.y += float(drp.sl) * dt * (0.4 + 0.6 * clampf(float(drp.t) / 0.5, 0.0, 1.0))
		drp.uv = uv_p
		keep.append(drp)
	lens_drops = keep

func _draw_lens_drops(W: float, H: float) -> void:
	for drp: Dictionary in lens_drops:
		var k := float(drp.t) / maxf(float(drp.d), 0.1)
		var al := smoothstep(0.0, 0.08, k) * (1.0 - smoothstep(0.55, 1.0, k))
		if al <= 0.01: continue
		var uv_p: Vector2 = drp.uv
		var p := Vector2(uv_p.x * W, uv_p.y * H)
		var r := float(drp.r) * (1.0 - 0.18 * k)
		# Micro water trail bead above sliding droplet
		if k > 0.22 and r > 7.0:
			draw_circle(p - Vector2(0.0, r * 1.35), r * 0.26, Color(0.86, 0.98, 1.0, 0.14 * al))
		# Outer dark ocean-refraction crescent + translucent lens interior + bright caustics bottom + solar specular dot
		draw_arc(p, r, PI * 1.08, PI * 1.92, 12, Color(0.01, 0.14, 0.20, 0.26 * al), 1.8)
		draw_circle(p, r, Color(0.80, 0.96, 1.0, 0.13 * al))
		draw_arc(p, r * 0.92, PI * 0.12, PI * 0.88, 12, Color(0.92, 0.99, 1.0, 0.30 * al), 2.0)
		draw_circle(p - Vector2(r * 0.30, r * 0.32), maxf(1.5, r * 0.22), Color(1.0, 1.0, 0.96, 0.76 * al))

func _draw() -> void:
	if main == null or not main.started: return
	var g: Game = main.g; var s: Dictionary = g.s; var W := size.x; var H := size.y; var kb: bool = main.kb_mode
	var land := is_land(); var cw := col_w(); var cx := col_x(); var lx := edge_l(); var rx := edge_r()
	if not main.replay.is_empty():
		var bt := 84.0 if land else 120.0; var bb := 114.0 if land else 160.0
		draw_rect(Rect2(0, 0, W, bt), Color(0, 0, 0, 0.85)); draw_rect(Rect2(0, H - bb, W, bb), Color(0, 0, 0, 0.85))
		_txt(Vector2(0, 58 if land else 80), "REPETIÇÃO · GOPRO POV" if main.shot == "pov" else "REPETIÇÃO", 30 if land else 36, Color("#ff6b4a"), HORIZONTAL_ALIGNMENT_CENTER, W, font_disp)
		_draw_top_pills(kb, true)
		_txt(Vector2(0, H - (64 if land else 92)), main.replay_name.to_upper(), 34 if land else 42, GOLD, HORIZONTAL_ALIGNMENT_CENTER, W, font_disp)
		_txt(Vector2(0, H - (26 if land else 44)), "Espaço ou clique para saltar" if kb else "toca para saltar", 18 if land else 20, INK, HORIZONTAL_ALIGNMENT_CENTER, W)
		return
	# Wet-lens water droplets (POV, housing barrel spray & heavy wipeout splashes) + hit-flash
	if not lens_drops.is_empty():
		_draw_lens_drops(W, H)
	if main.golpe_flash > 0.01:
		var fl_a := clampf(main.golpe_flash, 0.0, 1.0) * 0.28
		draw_rect(Rect2(0, 0, W, H), Color(1.0, 0.78, 0.32, fl_a * 0.35))
		draw_rect(Rect2(0, 0, 16, H), Color(1.0, 0.42, 0.24, fl_a))
		draw_rect(Rect2(W - 16, 0, 16, H), Color(1.0, 0.42, 0.24, fl_a))
	if g.ph == "ride" and g.flow_zone_t > 0.0:
		var fz_a := (0.14 + 0.08 * sin(g.t * 11.0)) * clampf(g.flow_zone_t / 1.2, 0.25, 1.0)
		draw_rect(Rect2(0, 0, 12, H), Color(0.32, 0.98, 0.90, fz_a))
		draw_rect(Rect2(W - 12, 0, 12, H), Color(0.32, 0.98, 0.90, fz_a))
	if g.ph == "ride" and g.closeout_k > 0.02 and not g.banked_exit:
		var ck_p := g.closeout_k * (0.65 + 0.35 * sin(g.t * 16.0))
		var c_vig := Color(1.0, 0.36, 0.20, 0.34 * ck_p)
		draw_rect(Rect2(0, 0, 18.0 + 20.0 * g.closeout_k, H), c_vig)
		draw_rect(Rect2(W - (18.0 + 20.0 * g.closeout_k), 0, 18.0 + 20.0 * g.closeout_k, H), c_vig)
	if main.shot == "pov" and g.ph == "ride" and g.gap < 105.0:
		var prox := clampf(1.0 - (g.gap - 20.0) / 85.0, 0.0, 1.0)
		var danger: bool = g.gap < 45.0
		var pulse := 0.62 + 0.38 * sin(g.t * 15.0) if danger else 1.0
		var vcol := Color(1.0, 0.38, 0.24, 0.46 * prox * pulse) if danger else Color(0.55, 0.96, 0.89, 0.28 * prox)
		var ew := 20.0 + 34.0 * prox
		draw_rect(Rect2(0, 0, ew, H), vcol)
		draw_rect(Rect2(W - ew, 0, ew, H), vcol)
		draw_rect(Rect2(0, 66.0 if land else 78.0, W, (14.0 if g.tube else 8.0) + 18.0 * prox), vcol)
	# hazard warnings: things ahead that are not on screen yet
	for o in g.ob:
		if o.has("ko") or o.y >= Game.SY - 30.0: continue
		var p: Vector2 = main.screen(o.x, o.y)
		var off: bool = main.behind_cam(o.x, o.y) or p.x < 20 or p.x > W - 20 or p.y > H - 20
		if not off: continue
		var near := clampf(1.0 - (absf(Game.Z(o.y)) - 8.0) / 20.0, 0.2, 1.0)
		var y := clampf(p.y, 130.0 if land else 200.0, H - (170.0 if land else 260.0))
		var x := 26.0 if p.x < W * 0.5 else W - 26.0
		var col: Color = {"tubarao": Color("#c9d6df"), "orca": Color("#111111"), "surfista": Color("#ff9a6b"), "boia": Color("#ffd35a"), "rocha": Color("#7e868d"), "anel": Color("#7ff0dd")}.get(o.type, Color("#ffd35a"))
		col.a = 0.4 + 0.6 * near; var sz := 14.0 + near * 12.0; var dir := -1.0 if x < W * 0.5 else 1.0
		draw_colored_polygon(PackedVector2Array([Vector2(x + dir * sz, y), Vector2(x - dir * sz * 0.4, y - sz * 0.8), Vector2(x - dir * sz * 0.4, y + sz * 0.8)]), col)
	# floating texts
	for x in g.texts:
		var tx_y: float = x.y if x.y > 0 else Game.SY - 36.0
		if main.behind_cam(x.x, tx_y, 2.4): continue
		var p: Vector2 = main.screen(x.x, tx_y, 2.4 + (Game.SY - tx_y) * 0.02)
		if p.x < -120.0 or p.x > W + 120.0 or p.y < -60.0 or p.y > H + 60.0: continue
		var c: Color = x.c; c.a *= clampf(x.l / 0.3, 0.0, 1.0)
		var big: bool = x.get("big", false)
		_txt(p, x.m, (38 if land else 44) if big else (26 if land else 29), c, HORIZONTAL_ALIGNMENT_CENTER, 0, font_disp if big else font_bold)
	# 3D Ghost Surfer live floating tag
	if main.ghost_vis and main.cam != null and not main.cam.is_position_behind(main.ghost_head_w):
		var gp: Vector2 = main.cam.unproject_position(main.ghost_head_w)
		if gp.x > 30.0 and gp.x < W - 30.0 and gp.y > 72.0 and gp.y < H - 40.0:
			var glbl := "%s · %.2f" % [g.ghost_author if g.ghost_author != "" else "Fantasma", g.ghost_score]
			_txt(gp, glbl, 15 if land else 17, Color(0.50, 0.98, 0.90, 0.92), HORIZONTAL_ALIGNMENT_CENTER, 0, font_bold)
	# top bar
	var top_h := 66.0 if land else 78.0
	draw_rect(Rect2(0, 0, W, top_h), BG)
	var bar_col := GOLD if g.banked_exit else (Color("#ff482e") if g.closeout_k > 0.05 else (TEAL if g.ph == "saida" else Color("#ff6b4a")))
	draw_rect(Rect2(0, 0, W * minf(1.0, g.wt / g.WAVE), 6), bar_col)
	var sub_l: String = "FREE SURF" if g.free_surf() else ("ARCADE" if g.arcade_mode() else Game.ROUNDS[g.rnd])
	var meta_l := ("onda %d · sessão livre" % g.heat_wave) if g.free_surf() else ("onda %d/%d · ×%d combo" % [g.heat_wave, Game.HEAT_WAVES, g.arc_mult] if g.arcade_mode() else ("onda %d/%d · %d.º lugar" % [g.heat_wave, Game.HEAT_WAVES, g.my_place()]))
	if g.special_mode == "daily":
		sub_l = "SWELL DO DIA"
		meta_l = ("treino livre · recorde %.2f" % g.daily_best) if g.daily_practice else ("tentativa %d/%d · recorde %.2f" % [mini(Game.DAILY_MAX_TRIES, g.daily_tries + 1), Game.DAILY_MAX_TRIES, g.daily_best])
	elif g.special_mode == "challenge":
		sub_l = "DESAFIO WAVEMAKER"
		meta_l = "onda %d/%d · bater %s (%.2f)" % [g.heat_wave, Game.HEAT_WAVES, g.ghost_author, g.ghost_score]
	elif g.special_mode == "custom":
		sub_l = "LABORATÓRIO"
		meta_l = "onda %d/%d · %s" % [g.heat_wave, Game.HEAT_WAVES, "com Fantasma" if not g.ghost_target.is_empty() else "onda criada"]
	_txt(Vector2(lx + 2, 28 if land else 33), ("%s · %s" % [g.spot_cfg().name, sub_l]).to_upper(), 17 if land else 18, TEAL, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_disp)
	_txt(Vector2(lx + 2, 53 if land else 62), meta_l, 16 if land else 18, INK, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_bold)
	_draw_top_pills(kb, false)
	if g.arcade_mode():
		_txt(Vector2(rx - 4 - 230, 36 if land else 42), "%d pts" % g.arc_pts, 33 if land else 38, GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 230, font_disp)
		var abest := int(g.arc_best.get(g.spot, 0))
		_txt(Vector2(rx - 4 - 230, 57 if land else 66), "onda +%d · máx %d" % [g.arc_wave_pts, abest], 14 if land else 16, INK, HORIZONTAL_ALIGNMENT_RIGHT, 230)
	else:
		_txt(Vector2(rx - 4 - 210, 36 if land else 42), "%.2f" % g.estimate(), 35 if land else 40, GOLD if g.estimate() >= 7.0 else Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 210, font_disp)
		_txt(Vector2(rx - 4 - 210, 57 if land else 66), "estilo na onda" if g.free_surf() else "nota desta onda", 14 if land else 16, INK, HORIZONTAL_ALIGNMENT_RIGHT, 210)
	# goal line (compact top-left ticker in Landscape so center fits the POV wave radar cleanly)
	if not g.mission.is_empty() and g.ph != "forma":
		var gl: Dictionary = g.mission
		var mx := lx if land else cx
		var mw := minf(404.0, W * 0.33) if land else cw
		var my := 74.0 if land else 86.0
		var mh := 42.0 if land else 48.0
		var msz := 17 if land else 21
		draw_style_box(card_sb, Rect2(mx, my, mw, mh))
		draw_rect(Rect2(mx + 8, my + mh - 6, (mw - 16) * minf(1.0, gl.p / gl.N), 4), GOLD if gl.done else TEAL)
		_txt(Vector2(mx + 14, my + (27 if land else 32)), ("Cumprida: " if gl.done else "Missão: ") + gl.txt, msz, GOLD if gl.done else INK, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_bold)
		if not gl.done:
			_txt(Vector2(mx + mw - 14 - 96, my + (27 if land else 32)), ("%.1f" % gl.p if gl.k == "tubo_s" else str(int(gl.p))) + "/" + str(gl.N), msz, TEAL, HORIZONTAL_ALIGNMENT_RIGHT, 96, font_bold)
	# POV Wave-Proximity Radar: shows advancing whitewater behind your back, tube pocket zone, and relative speed
	if main.shot == "pov" and g.ph == "ride":
		var rw := 348.0 if land else minf(cw, 368.0)
		var rx0 := (W - rw) * 0.5
		var ry0 := 74.0 if land else 142.0
		var rh := 44.0
		var rel_spd := float(s.spd) - g.curl_rate()
		var danger_r: bool = g.gap < 44.0
		var gaining: bool = rel_spd < -6.0 and g.gap < 175.0
		draw_style_box(pill_sb if (danger_r or gaining or g.tube) else card_sb, Rect2(rx0, ry0, rw, rh))
		var rlbl := "ESPUMA: DISTÂNCIA SEGURA"
		var rcol := INK
		if danger_r:
			rlbl = "ESPUMA EM CIMA — DESCE / ACELERA!"
			rcol = Color("#ff7b5c") if int(g.t * 10.0) % 2 == 0 else GOLD
		elif g.tube:
			rlbl = "NO TUBO (%.1f s) · vigia o fecho" % g.tube_time
			rcol = TEAL
		elif gaining:
			rlbl = "▶▶ A ONDA ESTÁ A ALCANÇAR-TE!"
			rcol = GOLD
		elif g.gap < 105.0:
			rlbl = "ESPACO CURTO — ZONA DO TUBO"
			rcol = TEAL
		_txt(Vector2(rx0, ry0 + 18), rlbl, 13, rcol, HORIZONTAL_ALIGNMENT_CENTER, rw, font_bold)
		var tx0 := rx0 + 16.0; var tw := rw - 32.0; var ty0 := ry0 + 27.0
		draw_rect(Rect2(tx0, ty0, tw, 9.0), Color(1, 1, 1, 0.16))
		# Tube pocket zone on the right ~36% of the track (gap 20..85 out of 20..200)
		var tube_u0 := 1.0 - (85.0 - 20.0) / 180.0
		draw_rect(Rect2(tx0 + tw * tube_u0, ty0 - 1.0, tw * (1.0 - tube_u0) - 8.0, 11.0), Color(0.50, 0.94, 0.87, 0.25))
		# Advancing whitewater bar from left toward the surfer marker on the right
		var foam_u := clampf(1.0 - (g.gap - 20.0) / 180.0, 0.05, 0.98)
		var fw_px := (tw - 8.0) * foam_u
		var fcol := Color("#ff6b4a") if danger_r else (TEAL if g.tube else (GOLD if gaining else Color(0.82, 0.96, 0.98, 0.88)))
		draw_rect(Rect2(tx0, ty0, fw_px, 9.0), fcol)
		draw_rect(Rect2(tx0 + maxf(0.0, fw_px - 4.0), ty0 - 2.0, 5.0, 13.0), Color.WHITE)
		# Surfer marker at the right end
		draw_rect(Rect2(tx0 + tw - 7.0, ty0 - 3.0, 7.0, 15.0), Color("#ff6b4a"))
	# Arrisca-ou-Sai (Bank-or-Burn) Risk Multiplier + Hydro-Flow Gauge (Top-Right below header)
	if g.risk_active() and g.ph in ["ride", "saida"]:
		var rw_b := 274.0 if land else 280.0
		var rx_b := rx - rw_b
		var ry_b := 74.0 if land else 86.0
		var rh_b := 48.0 if land else 52.0
		var hot_close: bool = g.closeout_k > 0.02 and not g.banked_exit and g.ph == "ride"
		draw_style_box(pill_sb if (hot_close or g.flow_zone_t > 0.0 or g.banked_exit) else card_sb, Rect2(rx_b, ry_b, rw_b, rh_b))
		var r_txt := "EM RISCO ×%.1f" % g.risk_mult
		var r_col := GOLD if g.risk_mult >= 1.8 else INK
		if g.banked_exit:
			r_txt = "★ BANCADO ×%.1f" % g.last_bank_mult
			r_col = GOLD
		elif g.burned_pot and float(s.get("wipe_t", 0.0)) > 0.0:
			r_txt = "✖ QUEIMADO!"
			r_col = Color("#ff7b5c")
		elif hot_close:
			r_txt = "⚠ FECHO ×%.1f" % g.risk_mult
			r_col = Color("#ff6b4a") if int(g.t * 10.0) % 2 == 0 else GOLD
		_txt(Vector2(rx_b + 12.0, ry_b + 21.0), r_txt, 15 if land else 16, r_col, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_disp)
		var fl_lbl := "⚡ FLOW!" if g.flow_zone_t > 0.0 else ("FLOW %d%%" % roundi(g.flow_v * 100.0))
		var fl_col := Color("#64f7e8") if g.flow_zone_t > 0.0 else Color(0.75, 0.94, 0.92, 0.85)
		_txt(Vector2(rx_b + rw_b - 92.0, ry_b + 20.0), fl_lbl, 12 if land else 13, fl_col, HORIZONTAL_ALIGNMENT_RIGHT, 80.0, font_bold)
		var bx0 := rx_b + 12.0; var bw0 := rw_b - 24.0; var by0 := ry_b + rh_b - 13.0
		draw_rect(Rect2(bx0, by0, bw0, 6.0), Color(1, 1, 1, 0.16))
		if hot_close:
			var rem_k := clampf(1.0 - g.closeout_k, 0.0, 1.0)
			draw_rect(Rect2(bx0, by0, bw0 * rem_k, 6.0), Color("#ff6b4a") if rem_k < 0.38 else GOLD)
		else:
			var f_fill := clampf(g.flow_zone_t / 6.5, 0.0, 1.0) if g.flow_zone_t > 0.0 else clampf(g.flow_v, 0.0, 1.0)
			draw_rect(Rect2(bx0, by0, bw0 * f_fill, 6.0), Color("#64f7e8") if g.flow_zone_t > 0.0 else TEAL)
	# combo
	if g.chain >= 1 and g.chain_t > 0.0:
		var crx := rx - 8.0; var cy0 := (152.0 if g.risk_active() else 112.0) if land else (218.0 if g.risk_active() else 190.0)
		_txt(Vector2(crx - 200, cy0), "×%d" % (g.chain + 1), 42 if land else 48, Color("#ffe9a8"), HORIZONTAL_ALIGNMENT_RIGHT, 200, font_disp)
		_txt(Vector2(crx - 200, cy0 + 26), "manobras seguidas", 16 if land else 18, INK, HORIZONTAL_ALIGNMENT_RIGHT, 200)
		draw_rect(Rect2(crx - 96, cy0 + 36, 96, 6), Color(1, 1, 1, 0.25)); draw_rect(Rect2(crx - 96, cy0 + 36, 96 * clampf(g.chain_t / 2.8, 0, 1), 6), Color("#ffe9a8"))
	if s.esc > 0.0: _txt(Vector2(0, 100 if land else 170), "escolta de golfinhos %d s" % ceili(s.esc), 22 if land else 24, Color("#bdf6ff"), HORIZONTAL_ALIGNMENT_CENTER, W)
	# floater, stall & aerial prompts
	var req_air := g.air_spd(); var req_360 := g.air_360_spd()
	var stall_v: float = s.get("stall", 0.0)
	var in_pov: bool = main.shot == "pov"
	var pov_pt := Vector2(W * 0.5, H * (0.29 if land else 0.32))
	if g.ph == "ride" and g.risk_active() and g.closeout_k > 0.02 and not g.banked_exit and s.wipe_t <= 0.0:
		var cp_exit: Vector2 = Vector2(W * 0.5, H * 0.25) if in_pov else main.screen(Game.C + 10.0, Game.SY - 36.0, 1.55)
		cp_exit.x = clampf(cp_exit.x, 260.0, W - 340.0)
		cp_exit.y = clampf(cp_exit.y, 156.0, H * 0.48)
		var c_pulse := Color("#ff6b4a") if int(g.t * 11.0) % 2 == 0 else GOLD
		_txt(cp_exit, "▲ SALTA PELA CRISTA — BANCA ×%.1f!" % g.risk_mult, 25 if land else 28, c_pulse, HORIZONTAL_ALIGNMENT_CENTER, 0, font_disp)
	if g.ph == "ride" and not g.tube and s.get("floater", false) and s.air <= 0.0 and s.wipe_t <= 0.0:
		var pf: Vector2 = pov_pt if in_pov else main.screen(s.x, Game.SY, 3.1)
		_txt(pf, "floater pronto — desce (↓/S)!" if kb else "floater pronto — desce!", 26 if land else 28, GOLD, HORIZONTAL_ALIGNMENT_CENTER, 0)
	elif g.ph == "ride" and not g.tube and stall_v >= 0.35 and s.air <= 0.0 and s.wipe_t <= 0.0:
		var ps: Vector2 = pov_pt if in_pov else main.screen(s.x, Game.SY, 3.0)
		_txt(ps, "a travar para o tubo…", 24 if land else 26, TEAL, HORIZONTAL_ALIGNMENT_CENTER, 0)
	elif g.ph == "ride" and not g.tube and stall_v < 0.35 and s.air <= 0.0 and s.airCd <= 0.0 and s.x <= Game.C + Game.AIR_ZONE:
		var p: Vector2 = pov_pt if in_pov else main.screen(s.x, Game.SY, 3.2); var fast: bool = s.spd >= req_air; var fast360: bool = s.spd >= req_360
		var m := ""
		if not kb:
			if fast360: m = "toca Aéreo · arrasta: 360!"
			elif fast: m = "toca Aéreo ou larga!"
			elif main.touch_down and s.vx < -45.0: m = "pouco balanço para aéreo"
		else:
			m = "aéreo: E · 360: R!" if fast360 else ("aéreo: E" if fast else ("pouco balanço" if s.vx < -45.0 else ""))
		if m != "":
			_txt(p, m, (27 if land else 30) if fast else 22, Color(1, 0.91, 0.66, 0.65 + 0.35 * sin(g.t * 12.0)) if fast else Color(1, 1, 1, 0.78), HORIZONTAL_ALIGNMENT_CENTER, 0)
	if g.tube:
		var closing: bool = g.gap < 40.0
		var tmsg := ("no tubo  %.1f s · desce para sair!" if closing else "no tubo  %.1f s") % g.tube_time
		var tcol := Color("#ffb38a") if (closing and int(g.t * 8.0) % 2 == 0) else (GOLD if closing else TEAL)
		_txt(Vector2(0, H * (0.58 if land else 0.62)), tmsg, 30 if land else 34, tcol, HORIZONTAL_ALIGNMENT_CENTER, W)
	# paddling panel
	if g.ph == "forma": _forma(g, cx, cw, H, land)
	# announcement
	if g.ann.get("t", 0.0) > 0.0:
		var A: Dictionary = g.ann; var al := clampf(minf(A.t / 0.4, (A.d - A.t) / 0.25 + 0.2), 0.0, 1.0)
		var aw := minf(620.0, cw - 20.0); var ax := (W - aw) * 0.5
		var sub_sz := 20 if land else 22
		var lines := _wrap(A.sub, sub_sz, aw - 40.0)
		var y := (236.0 if g.ph == "forma" else H - 210.0) if land else (300.0 if g.ph == "forma" else H - 420.0)
		var lstep := 26 if land else 30
		draw_rect(Rect2(ax, y - 42, aw, 62 + lines.size() * lstep), Color(0.02, 0.13, 0.17, 0.78 * al))
		var c: Color = A.c; c.a = al
		_txt(Vector2(ax, y), A.m, 29 if land else 33, c, HORIZONTAL_ALIGNMENT_CENTER, aw, font_disp)
		for i in lines.size(): _txt(Vector2(ax, y + 30 + i * lstep), lines[i], sub_sz, Color(INK, al), HORIZONTAL_ALIGNMENT_CENTER, aw)
	# speed bar (markers adapt to board upgrades: 1st = aéreo, 2nd = aéreo 360)
	var sb_w := 292.0 if land else 308.0; var sb_y := H - (62.0 if land else 66.0)
	# contextual first-round coach banner (centered cleanly between speed bar and action buttons in Landscape)
	var hint := g.coach_hint(kb)
	if hint != "":
		var gap_l := lx + sb_w + 16.0; var gap_r := air_center().x - air_radius() - 16.0
		var hw := (minf(480.0, W * 0.42) if in_pov else minf(600.0, maxf(360.0, gap_r - gap_l))) if land else (cw - 8.0)
		var hx := (lx if in_pov else ((gap_l + gap_r - hw) * 0.5)) if land else (cx + 4.0)
		var hsz := 18 if (land and in_pov) else (19 if land else 21)
		var hstep := 23 if (land and in_pov) else (24 if land else 27)
		var hlines := _wrap(hint, hsz, hw - 36.0)
		var hh := (20.0 if land else 24.0) + hlines.size() * hstep
		var hy := (124.0 if in_pov else (H - 16.0 - hh)) if land else (H - 208.0 - hh)
		draw_style_box(pill_sb, Rect2(hx, hy, hw, hh))
		draw_rect(Rect2(hx + 2, hy + 6, 4, hh - 12), GOLD)
		for i in hlines.size():
			_txt(Vector2(hx + 16, hy + (24 if land else 28) + i * hstep), hlines[i], hsz, INK)
	var bar_w := sb_w - 34.0
	draw_style_box(card_sb, Rect2(lx, sb_y, sb_w, 48.0 if land else 50.0))
	var ok360: bool = s.spd >= req_360; var ok: bool = s.spd >= req_air
	var slbl := "velocidade: aéreo 360!" if ok360 else ("velocidade: chega para aéreo" if ok else "velocidade")
	_txt(Vector2(lx + 16, sb_y + 25), slbl, 17 if land else 18, GOLD if ok360 else (TEAL if ok else INK), HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_bold)
	draw_rect(Rect2(lx + 16, sb_y + 36, bar_w, 8), Color(1, 1, 1, 0.22))
	draw_rect(Rect2(lx + 16, sb_y + 36, bar_w * clampf((s.spd - 90.0) / 250.0, 0, 1), 8), GOLD if ok360 else (TEAL if ok else INK))
	draw_rect(Rect2(lx + 16 + bar_w * clampf((req_air - 90.0) / 250.0, 0.0, 1.0), sb_y + 33, 2, 14), Color(0.5, 0.94, 0.87, 0.9))
	draw_rect(Rect2(lx + 16 + bar_w * clampf((req_360 - 90.0) / 250.0, 0.0, 1.0), sb_y + 33, 2, 14), Color(1.0, 0.83, 0.35, 0.95))
	# right-thumb action buttons: AÉREO / 360 + GOLPE
	if g.ph in ["drop", "ride"]:
		var ac := air_center(); var ar := air_radius()
		var near_lip: bool = not g.tube and s.air <= 0.0 and s.airCd <= 0.0 and s.wipe_t <= 0.0 and s.x <= Game.C + Game.AIR_ZONE + 30.0
		var rdy360: bool = ok360 and s.airCd <= 0.0 and not g.tube and s.wipe_t <= 0.0
		var rdy_air: bool = ok and s.airCd <= 0.0 and not g.tube and s.wipe_t <= 0.0
		var abg := Color(0.02, 0.13, 0.17, 0.62)
		if near_lip and rdy360: abg = Color(0.95, 0.72, 0.16, 0.94)
		elif near_lip and rdy_air: abg = Color(0.11, 0.72, 0.66, 0.92)
		elif rdy_air: abg = Color(0.03, 0.24, 0.28, 0.82)
		draw_circle(ac, ar, abg)
		if s.air > 0.0:
			draw_arc(ac, ar, 0.0, TAU, 36, GOLD if bool(s.get("grab", false)) else TEAL, 3.5)
			_txt(Vector2(ac.x - ar, ac.y + 1), "GRAB" if bool(s.get("grab", false)) else "AGARRA", 18, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, ar * 2.0, font_disp)
			_txt(Vector2(ac.x - ar, ac.y + 21), "solta p/ aterrar" if bool(s.get("grab", false)) else ("segura [E/Esp]" if kb else "segura: rail grab"), 11, GOLD, HORIZONTAL_ALIGNMENT_CENTER, ar * 2.0, font_bold)
		else:
			if s.airCd > 0.0:
				draw_arc(ac, ar, -PI / 2, -PI / 2 + TAU * clampf(1.0 - s.airCd / 1.0, 0.0, 1.0), 36, Color(0.5, 0.94, 0.87, 0.55), 4)
			elif rdy_air:
				draw_arc(ac, ar, 0.0, TAU, 36, GOLD if rdy360 else TEAL, 3.5)
			else:
				draw_arc(ac, ar, 0.0, TAU, 36, Color(0.5, 0.94, 0.87, 0.25), 2.0)
			_txt(Vector2(ac.x - ar, ac.y + 1), "AÉREO", 19, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, ar * 2.0, font_disp)
			var asub := "[E / R]" if kb else ("arrasta: 360" if rdy360 else ("sobe crista" if (rdy_air and not near_lip) else "360 ↻"))
			_txt(Vector2(ac.x - ar, ac.y + 21), asub, 12, GOLD if (rdy360 and not near_lip) else Color(1, 1, 1, 0.88), HORIZONTAL_ALIGNMENT_CENTER, ar * 2.0, font_bold)

		if not g.pure_surf() and g.ph in ["drop", "ride"]:
			var sc := strike_center(); var sr := strike_radius()
			draw_circle(sc, sr, Color(0.02, 0.12, 0.16, 0.65) if s.scd > 0.0 else Color(1.0, 0.42, 0.29, 0.94))
			if s.scd > 0.0: draw_arc(sc, sr, -PI / 2, -PI / 2 + TAU * (1.0 - s.scd / 0.9), 40, Color("#ffd1c4"), 5)
			_txt(Vector2(sc.x - sr, sc.y + (3 if kb else 8)), "GOLPE", 22 if land else 24, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, sr * 2.0, font_disp)
			if kb: _txt(Vector2(sc.x - sr, sc.y + 25), "[Espaço]", 14, Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_CENTER, sr * 2.0)

func _forma(g: Game, cx: float, cw: float, H: float, land: bool) -> void:
	var kb: bool = main.kb_mode
	var pw := minf(cw - 8.0, 640.0) if land else (cw - 8.0)
	var px := (size.x - pw) * 0.5 if land else (cx + 4.0)
	var hsz := 19 if land else 22
	var hstep := 24 if land else 28
	var has_m := not g.free_surf and not g.mission.is_empty()
	var how := _wrap(g.mission_how(kb), hsz, pw - 48.0) if has_m else _wrap("Remar ao ritmo · procura velocidade na parede e tubos", hsz, pw - 48.0)
	var ch := (88.0 if land else 112.0) + how.size() * hstep + ((22.0 if land else 26.0) if has_m else 0.0)
	var pad_h := 124.0 if land else 150.0
	var in_pov: bool = main.shot == "pov"
	var y1_def := (H - 196.0) if land else (H - 330.0)
	var y0 := 74.0 if land else (y1_def - 16.0 - ch)
	var y1 := (y0 + ch + 12.0) if (land and in_pov) else y1_def
	draw_style_box(card_sb, Rect2(px, y0, pw, ch))
	var m_hdr := ("%s · ONDA %d/%d · MISSÃO DA BATERIA" % [Game.ROUNDS[g.rnd].to_upper(), g.heat_wave, Game.HEAT_WAVES]) if has_m else ("SESSÃO LIVRE · %s" % str(g.spot_cfg().name).to_upper())
	var m_title := (str(g.mission.get("txt", "")) + ("  ✓" if bool(g.mission.get("done", false)) else "")) if has_m else "Surfa ao teu ritmo"
	_txt(Vector2(px + 20, y0 + (26 if land else 34)), m_hdr, 15 if land else 17, TEAL, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_disp)
	_txt(Vector2(px + 20, y0 + (58 if land else 74)), m_title, 24 if land else 30, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_bold)
	var hy0 := y0 + (84.0 if land else 108.0)
	for i in how.size(): _txt(Vector2(px + 20, hy0 + i * hstep), how[i], hsz, Color("#cfe6e4"))
	if has_m: _txt(Vector2(px + 20, hy0 + how.size() * hstep), "Recompensa: +1,0 no total da bateria", 17 if land else 20, Color("#ffe9a8"), HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_bold)
	draw_style_box(card_sb, Rect2(px, y1, pw, pad_h))
	var pad_msg := ("AGORA! CARREGA EM ESPAÇO" if kb else "AGORA! TOCA DEPRESSA PARA REMAR") if g.hk >= 0.5 else "A onda está a formar-se…"
	_txt(Vector2(px, y1 + (34 if land else 42)), pad_msg, (24 if land else 28) if g.hk >= 0.5 else (25 if land else 30), GOLD if g.hk >= 0.5 else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, pw, font_disp if g.hk >= 0.5 else font_bold)
	var bx := px + 24.0; var bw := pw - 48.0; var by := y1 + (50.0 if land else 62.0)
	draw_rect(Rect2(bx, by, bw, 12 if land else 14), Color(1, 1, 1, 0.18)); draw_rect(Rect2(bx + bw * 0.5, by, bw * 0.5, 12 if land else 14), Color(TEAL, 0.4)); draw_rect(Rect2(bx + bw * 0.6, by - 4, bw * 0.25, 20 if land else 22), TEAL)
	draw_rect(Rect2(bx + bw * g.hk - 3, by - 7, 6, 26 if land else 30), Color.WHITE)
	_txt(Vector2(bx, by + (34 if land else 42)), "altura da onda", 16 if land else 18, Color("#cfe6e4")); _txt(Vector2(bx, by + (34 if land else 42)), "momento ideal", 16 if land else 18, Color("#cfe6e4"), HORIZONTAL_ALIGNMENT_RIGHT, bw * 0.85)
	draw_rect(Rect2(bx, by + (46 if land else 56), bw, 9 if land else 10), Color(1, 1, 1, 0.18)); draw_rect(Rect2(bx, by + (46 if land else 56), bw * minf(1.0, g.catch_v), 9 if land else 10), GOLD)
	_txt(Vector2(bx, by + (70 if land else 84)), "remada", 16 if land else 18, Color("#cfe6e4"))
