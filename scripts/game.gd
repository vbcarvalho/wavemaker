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
const OT := {"tubarao": {"r": 9.0, "vf": 0.75}, "orca": {"r": 16.0, "vf": 0.6}, "surfista": {"r": 11.0, "vf": 0.55}, "boia": {"r": 10.0, "vf": 0.48}, "rocha": {"r": 14.0, "vf": 0.42}, "anel": {"r": 18.0, "vf": 0.46}}
const FISH := {"tubarao": true, "orca": true}
const HB := {"tubarao": 10.0, "orca": 20.0}
const NAMES := {"surfista": "outros surfistas", "orca": "orcas", "tubarao": "tubarões", "boia": "bóias slalom", "rocha": "rochas rasas", "anel": "anéis bónus"}
const AIR_ZONE := 70.0
const AIR_SPD := 175.0
const HEAT_WAVES := 3
const SAIDA_DUR := 1.85
const ROUNDS := ["Ronda 1", "Ronda 2", "Meias-finais", "Final"]
static var base_face := 232.0

const SPOTS := {
	"pipeline": {
		"id": "pipeline", "name": "Pipeline", "sub": "Oahu, Havai · Tubos ocos no recife", "tag": "Esq · Tubos de recife",
		"champ": "CAMPEÃO DE PIPELINE!", "hw": 6.6, "xw": 7.2, "exp": 4.5, "dir": 1.0, "face": 232.0,
		"wave_s": 22.0, "cruise": 140.0, "pump": 0.90, "curl": 1.0, "grav": 0.0, "climb_k": 1.0, "max_spd": 340.0, "tube_m": 1.0, "air_m": 1.0, "mu0": 3.8,
		"rivals": ["Kai", "Leilani", "Noa", "Mia", "Joel", "Malia", "Koa"],
		"intro": "Pipeline. Vou ver como surfas antes de apertar.",
	},
	"ericeira": {
		"id": "ericeira", "name": "Ericeira · Coxos", "sub": "Ericeira, Portugal · Point-break rápido de recife", "tag": "Dir · Point-break & floaters",
		"champ": "CAMPEÃO DA ERICEIRA!", "hw": 5.4, "xw": 6.4, "exp": 3.75, "dir": -1.0, "face": 224.0,
		"wave_s": 24.5, "cruise": 152.0, "pump": 1.02, "curl": 0.98, "grav": 10.0, "climb_k": 1.05, "max_spd": 356.0, "tube_m": 1.0, "air_m": 1.06, "mu0": 3.9,
		"rivals": ["Salvador", "Carolina", "Martim", "Beatriz", "Tomás", "Inês", "Duarte"],
		"intro": "Coxos, Ericeira. Parede rápida e limpa — encadeia batidas, cutbacks e floaters!",
	},
	"supertubos": {
		"id": "supertubos", "name": "Supertubos", "sub": "Peniche, Portugal · Tubos pesados no banco de areia", "tag": "Dir · Tubos quadrados",
		"champ": "CAMPEÃO DE SUPERTUBOS!", "hw": 6.8, "xw": 6.8, "exp": 5.15, "dir": -1.0, "face": 226.0,
		"wave_s": 24.0, "cruise": 148.0, "pump": 0.96, "curl": 1.16, "grav": 18.0, "climb_k": 0.96, "max_spd": 358.0, "tube_m": 1.15, "air_m": 1.0, "mu0": 3.95,
		"rivals": ["Frederico", "Yolanda", "Francisca", "Tiago", "Matilde", "Guilherme", "Camila"],
		"intro": "Supertubos, Peniche. Tubos quadrados a correr para o Molhe Leste — encaixa fundo no tubo!",
	},
	"noronha": {
		"id": "noronha", "name": "Fernando de Noronha", "sub": "Cacimba do Padre, Brasil · Tubos em água cristalina", "tag": "Esq · Tubos tropicais",
		"champ": "CAMPEÃO DE NORONHA!", "hw": 6.0, "xw": 6.6, "exp": 4.65, "dir": 1.0, "face": 226.0,
		"wave_s": 23.0, "cruise": 146.0, "pump": 0.94, "curl": 1.04, "grav": 6.0, "climb_k": 1.02, "max_spd": 350.0, "tube_m": 1.08, "air_m": 1.04, "mu0": 3.95,
		"rivals": ["Gabriel", "Tatiana", "Ítalo", "Luana", "Filipe", "Silvana", "Yago"],
		"intro": "Cacimba do Padre, Fernando de Noronha. Tubos cristalinos com vista para os Dois Irmãos!",
	},
	"teahupoo": {
		"id": "teahupoo", "name": "Teahupo'o", "sub": "Taiti, Polinésia · Slab mutante de recife raso", "tag": "Esq · Slab ultrapesado",
		"champ": "CAMPEÃO DE TEAHUPO'O!", "hw": 7.4, "xw": 7.2, "exp": 5.45, "dir": 1.0, "face": 242.0,
		"wave_s": 22.0, "cruise": 150.0, "pump": 0.92, "curl": 1.24, "grav": 22.0, "climb_k": 0.92, "max_spd": 368.0, "tube_m": 1.28, "air_m": 0.96, "mu0": 4.10,
		"rivals": ["Kauli", "Vahine", "Michel", "Taina", "Matahi", "Poerava", "Arii"],
		"intro": "Teahupo'o, Taiti. Lábio espesso em recife raso — encaixa em pigdog e sobrevive ao fecho!",
	},
	"jbay": {
		"id": "jbay", "name": "Jeffreys Bay · J-Bay", "sub": "África do Sul · Parede interminável de velocidade", "tag": "Dir · Combos & Aéreos",
		"champ": "CAMPEÃO DE J-BAY!", "hw": 5.8, "xw": 6.8, "exp": 3.45, "dir": -1.0, "face": 244.0,
		"wave_s": 30.0, "cruise": 158.0, "pump": 1.08, "curl": 0.94, "grav": 14.0, "climb_k": 1.06, "max_spd": 374.0, "tube_m": 1.0, "air_m": 1.12, "mu0": 4.00,
		"rivals": ["Jordy", "Bianca", "Matthew", "Sarah", "Mikey", "Tanika", "Ethan"],
		"intro": "Supertubes, J-Bay. Onda longa e velocíssima — acelera na parede e dispara aéreos 360!",
	},
	"uluwatu": {
		"id": "uluwatu", "name": "Uluwatu", "sub": "Bali, Indonésia · Esquerda de recife sob falésias", "tag": "Esq · Carves & Tubos",
		"champ": "CAMPEÃO DE ULUWATU!", "hw": 6.2, "xw": 6.9, "exp": 4.25, "dir": 1.0, "face": 236.0,
		"wave_s": 25.5, "cruise": 154.0, "pump": 1.04, "curl": 1.04, "grav": 10.0, "climb_k": 1.04, "max_spd": 362.0, "tube_m": 1.12, "air_m": 1.08, "mu0": 3.98,
		"rivals": ["Rio", "Kailani", "Made", "Caitlin", "Mega", "Betty", "Darma"],
		"intro": "Uluwatu, Bali. Esquerda clássica sob o templo da falésia — rasga a parede e encaixa no Racetrack!",
	},
	"snapper": {
		"id": "snapper", "name": "Snapper Rocks", "sub": "Gold Coast, Austrália · Superbank de tubos seguidos", "tag": "Dir · Superbank & Tubos",
		"champ": "CAMPEÃO DE SNAPPER!", "hw": 5.6, "xw": 6.5, "exp": 4.30, "dir": -1.0, "face": 228.0,
		"wave_s": 29.0, "cruise": 156.0, "pump": 1.06, "curl": 1.02, "grav": 10.0, "climb_k": 1.06, "max_spd": 368.0, "tube_m": 1.16, "air_m": 1.06, "mu0": 4.02,
		"rivals": ["Mick", "Stephanie", "Ethan", "Tyler", "Jack", "Molly", "Callum"],
		"intro": "Superbank, Snapper Rocks. Direita interminável sobre banco de areia — liga tubos e batidas sem parar!",
	},
	"mavericks": {
		"id": "mavericks", "name": "Mavericks", "sub": "Califórnia, EUA · Direita gelada de ondas gigantes", "tag": "Dir · Big-Wave & Tubo",
		"champ": "CAMPEÃO DE MAVERICKS!", "hw": 13.8, "xw": 15.2, "exp": 3.25, "dir": -1.0, "face": 385.0,
		"wave_s": 27.0, "cruise": 160.0, "pump": 0.86, "curl": 1.18, "grav": 86.0, "climb_k": 0.72, "max_spd": 386.0, "tube_m": 1.20, "air_m": 0.94, "mu0": 4.10,
		"rivals": ["Lucas", "Bianca", "Peter", "Paige", "Grant", "Justine", "Kai"],
		"intro": "Mavericks, Half Moon Bay. Muralha pesada no Pacífico Norte — desce forte e foge às rochas do Cauldron!",
	},
	"nazare": {
		"id": "nazare", "name": "Nazaré", "sub": "Praia do Norte, Portugal · Ondas Gigantes do Canhão", "tag": "Dir · Ondas gigantes",
		"champ": "CAMPEÃO DA NAZARÉ!", "hw": 16.5, "xw": 18.0, "exp": 2.65, "dir": -1.0, "face": 430.0,
		"wave_s": 28.0, "cruise": 164.0, "pump": 0.80, "curl": 1.12, "grav": 118.0, "climb_k": 0.62, "max_spd": 395.0, "tube_m": 1.0, "air_m": 0.95, "mu0": 4.15,
		"rivals": ["Vasco", "Teresa", "Nicolau", "Maya", "Lucas", "Justine", "Afonso"],
		"intro": "Praia do Norte, Nazaré. O Canhão acordou — desce a muralha a fugir ao Promontório!",
	},
}
const SPOT_ORDER := ["pipeline", "ericeira", "supertubos", "noronha", "teahupoo", "jbay", "uluwatu", "snapper", "mavericks", "nazare"]

const STYLES := [
	{"n": "Remy · Tronco Nu & Calções", "id": "remy", "fem": false, "long": true},
	{"n": "Bryce · Calções & Rashguard", "id": "bryce", "fem": false, "long": false},
	{"n": "Sophie · Biquíni", "id": "sophie", "fem": true, "long": true},
	{"n": "Kate · Fato Neoprene 3/2", "id": "kate", "fem": true, "long": false},
	{"n": "Adam · Fato Nazaré 4/3", "id": "adam", "fem": false, "long": false},
]
const JERSEYS := [
	{"n": "Coral", "c": "#ff5a3c"},
	{"n": "Azul Atlântico", "c": "#1e88e5"},
	{"n": "Turquesa", "c": "#00b8a9"},
	{"n": "Esmeralda", "c": "#1fa463"},
	{"n": "Ouro", "c": "#f4b400"},
	{"n": "Rosa Tropical", "c": "#eb4d88"},
	{"n": "Preto Oceano", "c": "#1d252c"},
]
const BOARD_TYPES := [
	{"id": "short", "n": "Shortboard", "tag": "3 quilhas · Aéreos ágeis", "agi": 1.0, "cruise": 1.0, "pump": 1.0, "air": 1.05, "tube": 1.0},
	{"id": "fish", "n": "Twin-Fin Fish", "tag": "2 quilhas · Carves soltos", "agi": 1.08, "cruise": 1.04, "pump": 1.08, "air": 0.96, "tube": 1.02},
	{"id": "long", "n": "Longboard", "tag": "Single-fin · Trim estável", "agi": 0.88, "cruise": 1.06, "pump": 0.94, "air": 0.86, "tube": 1.08},
	{"id": "gun", "n": "Gun Big-Wave", "tag": "3 quilhas · Velocidade máxima", "agi": 0.85, "cruise": 1.14, "pump": 0.96, "air": 0.92, "tube": 1.05},
]
const BOARDS := [
	{"n": "Clássica Creme", "b": "#f6f1e4", "r": "#e0663a", "wood": false},
	{"n": "Turquesa Reef", "b": "#c8f7f0", "r": "#146b78", "wood": false},
	{"n": "Resina Azeite", "b": "#697e48", "r": "#3d4e29", "wood": false},
	{"n": "Madeira Artesanal", "b": "#c98b51", "r": "#6d3f1d", "wood": true},
	{"n": "Carbono & Ouro", "b": "#232b30", "r": "#e3b84c", "wood": false},
	{"n": "Coral Sunset", "b": "#ffd4c8", "r": "#c93b5b", "wood": false},
]
const HAIRS := [
	{"n": "Original", "c": "#ffffff"},
	{"n": "Loiro de sol", "c": "#d9b066"},
	{"n": "Castanho", "c": "#7c5636"},
	{"n": "Ruivo", "c": "#b8552a"},
	{"n": "Preto", "c": "#262220"},
]

## manoeuvres: name shown, base value for the judges
const MAN := {"bottom": ["Bottom turn", 0.9], "cutback": ["Cutback", 1.3], "batida": ["Batida", 1.6], "floater": ["Floater", 1.8],
	"drop": ["Drop gigante", 2.2], "tubo": ["Tubo", 1.2], "aereo": ["Aéreo", 2.6], "aereo360": ["Aéreo 360", 4.0], "golpe": ["Golpe", 0.8], "pouco": ["Por pouco", 0.3]}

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
var sec := "parede"  # "parede", "tubo_oco", "rampa"
var sec_t := 6.0
var catch_v := 0.0
var stroke := 0.0
var pad_target := 0.0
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
var turn_min_x := 137.0
var turn_max_x := 137.0
var turn_spd := 150.0
var last_ext_x := 137.0
var crest_t := 0.0
var floater_armed := false
var drop_armed := false
var kb_hint := false
var spot := "pipeline"
var game_mode := "tour"  # "tour" (Circuito Puro), "arcade" (Tubarões & Golpes) or "free" (Free Surf)
var tod := "day"         # "day" (Meio-Dia) or "golden" (Golden Hour)
var cam_pref := "auto"
var haptic_on := true
var music_on := true
var profile := {"name": "Tu", "style": 0, "jersey": 0, "board": 0, "board_type": 0, "hair": 0}
var save_records := true
var rec_best := 0.0
var rec_heat := 0.0
var rec_titles := 0
var rec_spot_titles := {}
var is_new_record := false
var arc_pts := 0
var arc_wave_pts := 0
var arc_mult := 1
var arc_mult_t := 0.0
var arc_best := {}
var arc_board := {}

# Arrisca-ou-Sai (Bank-or-Burn), Hydro-Flow, Lab WaveDNA, Daily Swell & 3D Ghost
const DAILY_MAX_TRIES := 3
var special_mode := ""   # "", "daily", "custom", "challenge"
var custom_spec := {}
var custom_cfg := {}
var challenge_code := ""
var daily_date := ""
var daily_tries := 0
var daily_best := 0.0
var daily_best_code := ""
var daily_practice := false
var risk_raw := 0.0
var risk_arc := 0
var risk_mult := 1.0
var banked_raw := 0.0
var closeout_k := 0.0
var closeout_warned := false
var closeout_wipe := false
var banked_exit := false
var burned_pot := false
var last_bank_mult := 1.0
var flow_v := 0.0
var flow_zone_t := 0.0
var flow_slow_cd := 0.0
var ghost_target := []
var ghost_author := ""
var ghost_score := 0.0
var ghost_cur := []
var ghost_acc := 0.0
var last_ghost := []
var best_ghost := []

const SAVE_PATH := "user://wavemaker.cfg"

func _init() -> void:
	custom_spec = WaveDNA.default_spec()
	_load_records()
	_sync_daily_date()
	set_spot(spot)

func _sync_daily_date() -> void:
	var dk := WaveDNA.daily_key()
	if daily_date != dk:
		daily_date = dk
		daily_tries = 0
		daily_best = 0.0
		daily_best_code = ""

func daily_tries_left() -> int:
	_sync_daily_date()
	return maxi(0, DAILY_MAX_TRIES - daily_tries)

func risk_active() -> bool:
	return not free_surf()

func pure_surf() -> bool:
	if special_mode != "" and not custom_cfg.is_empty():
		return not bool(custom_cfg.get("custom_arcade", false))
	return game_mode == "tour" or game_mode == "free"

func free_surf() -> bool:
	return special_mode == "" and game_mode == "free"

func arcade_mode() -> bool:
	if special_mode != "" and not custom_cfg.is_empty():
		return bool(custom_cfg.get("custom_arcade", false))
	return game_mode == "arcade"

func arcade_leaderboard(sid := "") -> Array:
	var k := sid if sid != "" else spot
	return arc_board.get(k, [])

func arc_award(base_pts: int, label := "", col := Color("#ffd35a"), at_x := NAN, at_y := NAN) -> void:
	if not arcade_mode(): return
	var pts := base_pts * arc_mult
	arc_pts += pts
	arc_wave_pts += pts
	if risk_active():
		risk_arc += pts
		_boost_risk_and_flow(0.22, 0.16)
	arc_mult = mini(6, arc_mult + 1)
	arc_mult_t = 4.6
	if label != "":
		var px: float = float(s.x) if is_nan(at_x) else at_x
		var py := SY - 42.0 if is_nan(at_y) else at_y
		txt(px, py, "%s +%d" % [label, pts], col, true)

func _record_arcade_score() -> void:
	if not arcade_mode() or arc_pts <= 0: return
	var prev := int(arc_best.get(spot, 0))
	if arc_pts > prev:
		arc_best[spot] = arc_pts
		is_new_record = true
	var arr: Array = (arc_board.get(spot, []) as Array).duplicate()
	arr.append({"n": player_name(), "pts": arc_pts})
	arr.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("pts", 0)) > int(b.get("pts", 0)))
	if arr.size() > 5: arr = arr.slice(0, 5)
	arc_board[spot] = arr
	_save_records()

func is_golden() -> bool:
	if special_mode != "" and not custom_cfg.is_empty():
		return str(custom_cfg.get("tod", tod)) == "golden"
	return tod == "golden"

func set_tod(m: String) -> void:
	tod = m if m in ["day", "golden"] else "day"

func set_game_mode(m: String) -> void:
	special_mode = ""
	custom_cfg = {}
	ghost_target = []
	game_mode = m if m in ["tour", "arcade", "free"] else "tour"
	new_game()

func spot_cfg() -> Dictionary:
	if special_mode != "" and not custom_cfg.is_empty():
		return custom_cfg
	return SPOTS.get(spot, SPOTS.pipeline)

func set_spot(id: String) -> void:
	special_mode = ""
	custom_cfg = {}
	ghost_target = []
	spot = id if SPOTS.has(id) else "pipeline"
	var cfg := spot_cfg()
	Wave.HW = float(cfg.hw)
	Wave.XW = float(cfg.xw)
	Wave.exp_p = float(cfg.get("exp", 4.5))
	Wave.dir = float(cfg.get("dir", 1.0))
	Game.base_face = float(cfg.get("face", 232.0))
	new_game()

func start_custom_wave(sp: Dictionary, mode_tag := "custom", g_frames := [], g_author := "", g_sc := 0.0) -> void:
	custom_spec = WaveDNA.clamp_spec(sp)
	special_mode = mode_tag
	custom_cfg = WaveDNA.spec_to_cfg(custom_spec, mode_tag == "daily")
	spot = str(custom_cfg.get("biome_id", "pipeline"))
	ghost_target = g_frames.duplicate()
	ghost_author = g_author
	ghost_score = g_sc
	best_ghost = g_frames.duplicate()
	Wave.HW = float(custom_cfg.hw)
	Wave.XW = float(custom_cfg.xw)
	Wave.exp_p = float(custom_cfg.get("exp", 4.5))
	Wave.dir = float(custom_cfg.get("dir", 1.0))
	Game.base_face = float(custom_cfg.get("face", 232.0))
	new_game()

func start_daily_swell(practice := false) -> void:
	_sync_daily_date()
	daily_practice = practice
	var sp := WaveDNA.daily_spec(daily_date)
	var g_fr := []
	var g_au := ""
	var g_sc := 0.0
	if daily_best_code != "":
		var dec := WaveDNA.decode_challenge(daily_best_code)
		if bool(dec.get("ok", false)):
			g_fr = dec.get("ghost", [])
			g_au = "Teu Recorde"
			g_sc = float(dec.get("score", daily_best))
	start_custom_wave(sp, "daily", g_fr, g_au, g_sc)

func start_challenge_from_code(raw_txt: String) -> bool:
	var dec := WaveDNA.decode_challenge(raw_txt)
	if not bool(dec.get("ok", false)):
		return false
	challenge_code = str(dec.get("code", ""))
	var m_tag := "daily" if bool(dec.get("is_daily", false)) else "challenge"
	if m_tag == "daily":
		_sync_daily_date()
		daily_practice = daily_tries_left() <= 0
	start_custom_wave(dec.spec, m_tag, dec.get("ghost", []), str(dec.get("author", "Amigo")), float(dec.get("score", 0.0)))
	return true

func export_current_challenge() -> String:
	var sp := custom_spec if special_mode != "" else {
		"biome": maxi(0, SPOT_ORDER.find(spot)),
		"height": 4 if Wave.HW > 15.0 else (3 if Wave.HW > 12.0 else (2 if Wave.HW > 8.0 else (1 if Wave.HW > 6.0 else 0))),
		"tube": 3 if Wave.exp_p > 5.4 else (2 if Wave.exp_p > 4.9 else (1 if Wave.exp_p > 4.0 else 0)),
		"dir": 0 if Wave.dir < 0.0 else 1,
		"speed": 1,
		"hazard": 4 if arcade_mode() else 0,
		"tod": 1 if is_golden() else 0,
		"name": str(spot_cfg().name),
	}
	var g_use := last_ghost if not last_ghost.is_empty() else best_ghost
	var sc_use: float = last_score if last_score > 0.0 else float(tot.get("best", 0.0))
	return WaveDNA.encode_challenge(sp, player_name(), sc_use, arc_pts, g_use, special_mode == "daily")

func player_name() -> String:
	var nm := str(profile.get("name", "Tu")).strip_edges()
	return nm if nm != "" else "Tu"

func player_palette() -> Dictionary:
	var j: Dictionary = JERSEYS[posmod(int(profile.get("jersey", 0)), JERSEYS.size())]
	var b: Dictionary = BOARDS[posmod(int(profile.get("board", 0)), BOARDS.size())]
	var h: Dictionary = HAIRS[posmod(int(profile.get("hair", 1)), HAIRS.size())]
	var bt: Dictionary = BOARD_TYPES[posmod(int(profile.get("board_type", 0)), BOARD_TYPES.size())]
	return {"top": Color(j.c), "board": Color(b.b), "rail": Color(b.r), "hair": Color(h.c), "wood": bool(b.get("wood", false)), "bkind": str(bt.id)}

func player_board_type() -> Dictionary:
	return BOARD_TYPES[posmod(int(profile.get("board_type", 0)), BOARD_TYPES.size())]

func player_style() -> Dictionary:
	return STYLES[posmod(int(profile.get("style", 0)), STYLES.size())]

func _load_records() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) == OK:
		rec_best = float(cf.get_value("records", "best_wave", 0.0))
		rec_heat = float(cf.get_value("records", "best_heat", 0.0))
		rec_titles = int(cf.get_value("records", "titles", 0))
		for sid in SPOT_ORDER:
			rec_spot_titles[sid] = int(cf.get_value("records", "titles_" + sid, 0))
			arc_best[sid] = int(cf.get_value("arcade", "best_" + sid, 0))
			var lb_raw = cf.get_value("arcade", "board_" + sid, [])
			if lb_raw is Array: arc_board[sid] = lb_raw
		spot = str(cf.get_value("player", "spot", "pipeline"))
		if not SPOTS.has(spot): spot = "pipeline"
		game_mode = str(cf.get_value("player", "mode", "tour"))
		if not (game_mode in ["tour", "arcade", "free"]): game_mode = "tour"
		tod = str(cf.get_value("player", "tod", "day"))
		if not (tod in ["day", "golden"]): tod = "day"
		cam_pref = str(cf.get_value("player", "cam", "auto"))
		if not (cam_pref in ["auto", "pov", "housing", "tele"]): cam_pref = "auto"
		haptic_on = bool(cf.get_value("player", "haptic", true))
		music_on = bool(cf.get_value("player", "music", true))
		profile.name = str(cf.get_value("player", "name", "Tu")).substr(0, 16)
		profile.style = clampi(int(cf.get_value("player", "style", 0)), 0, STYLES.size() - 1)
		profile.jersey = clampi(int(cf.get_value("player", "jersey", 0)), 0, JERSEYS.size() - 1)
		profile.board = clampi(int(cf.get_value("player", "board", 0)), 0, BOARDS.size() - 1)
		profile.board_type = clampi(int(cf.get_value("player", "board_type", 0)), 0, BOARD_TYPES.size() - 1)
		profile.hair = clampi(int(cf.get_value("player", "hair", 0)), 0, HAIRS.size() - 1)
		daily_date = str(cf.get_value("daily", "date", ""))
		daily_tries = int(cf.get_value("daily", "tries", 0))
		daily_best = float(cf.get_value("daily", "best", 0.0))
		daily_best_code = str(cf.get_value("daily", "code", ""))
		var saved_sp = cf.get_value("lab", "spec", {})
		if saved_sp is Dictionary and not (saved_sp as Dictionary).is_empty():
			custom_spec = WaveDNA.clamp_spec(saved_sp)

func save_state() -> void:
	_save_records()

func _save_records() -> void:
	if not save_records: return
	var cf := ConfigFile.new()
	cf.set_value("records", "best_wave", rec_best)
	cf.set_value("records", "best_heat", rec_heat)
	cf.set_value("records", "titles", rec_titles)
	for sid in SPOT_ORDER:
		cf.set_value("records", "titles_" + sid, int(rec_spot_titles.get(sid, 0)))
		cf.set_value("arcade", "best_" + sid, int(arc_best.get(sid, 0)))
		cf.set_value("arcade", "board_" + sid, arc_board.get(sid, []))
	cf.set_value("player", "spot", spot)
	cf.set_value("player", "mode", game_mode)
	cf.set_value("player", "tod", tod)
	cf.set_value("player", "cam", cam_pref)
	cf.set_value("player", "haptic", haptic_on)
	cf.set_value("player", "music", music_on)
	cf.set_value("player", "name", player_name())
	cf.set_value("player", "style", int(profile.style))
	cf.set_value("player", "jersey", int(profile.jersey))
	cf.set_value("player", "board", int(profile.board))
	cf.set_value("player", "board_type", int(profile.get("board_type", 0)))
	cf.set_value("player", "hair", int(profile.hair))
	cf.set_value("daily", "date", daily_date)
	cf.set_value("daily", "tries", daily_tries)
	cf.set_value("daily", "best", daily_best)
	cf.set_value("daily", "code", daily_best_code)
	cf.set_value("lab", "spec", custom_spec)
	cf.save(SAVE_PATH)

# ------------------------------------------------------------------ setup
func new_game() -> void:
	var cfg := spot_cfg()
	Wave.HW = float(cfg.hw); Wave.XW = float(cfg.xw)
	Wave.exp_p = float(cfg.get("exp", 4.5)); Wave.dir = float(cfg.get("dir", 1.0))
	Game.base_face = float(cfg.get("face", 232.0))
	WAVE = float(cfg.wave_s) * (1.42 if free_surf() else 1.0)
	rnd = 0; rep = 0; t = 0.0; size = 1.0; size_t = 1.0; size_tm = 0.0; tube = false
	var cr := float(cfg.cruise) * float(player_board_type().get("cruise", 1.0))
	var bt := player_board_type()
	s = {"x": 102.0, "tx": 102.0, "vx": 0.0, "accs": 0.0, "spd": cr + 10.0, "cruise": cr, "fr": 0.35, "agi": 430.0 * float(bt.get("agi", 1.0)), "pump": float(cfg.pump) * float(bt.get("pump", 1.0)),
		"inv": 0.0, "air": 0.0, "airD": 0.8, "airCd": 0.0, "airM": float(cfg.get("air_m", 1.0)) * float(bt.get("air", 1.0)), "airOk": true, "air360": false, "tubeM": float(cfg.get("tube_m", 1.0)) * float(bt.get("tube", 1.0)),
		"ang": 0.0, "esc": 0.0, "scd": 0.0, "sk": 0.0, "alt": 0, "wipe_t": 0.0, "wipe_d": 1.9, "wipe_k": "", "pop_t": 0.0,
		"stall": 0.0, "pocket_t": 0.0, "brake": false, "drive": false, "floater": false, "saida_k": "", "grab": false, "grab_t": 0.0}
	texts = []; log = []; taken = []
	var init_pool: Array = [] if free_surf() else (["surfista"] if pure_surf() else ["surfista", "tubarao", "boia", "rocha", "anel"])
	if special_mode != "" and custom_cfg.has("custom_pool"):
		init_pool = (custom_cfg.custom_pool as Array).duplicate()
	d = {"ten": 40.0, "int": 0.6, "curl": float(cfg.curl), "tick": 0.0, "w": {"hits": 0, "near": 0, "air": 0}, "state": "flow", "flow_t": 0.0, "rest": 0.0,
		"focus": {}, "pool": init_pool, "last": "", "quiet": 0}
	arc_pts = 0; arc_wave_pts = 0; arc_mult = 1; arc_mult_t = 0.0
	tot = {"hits": 0, "near": 0, "airs": 0, "ko": 0, "tube_t": 0.0, "man": {}, "push": 0, "best": 0.0, "missions": 0}
	ann = {}; run = true; pause = false; over = false; won_tour = false; stage = ""
	add_log("Sessão livre em %s." % cfg.name if free_surf() else str(cfg.intro))
	new_heat()

func new_heat() -> void:
	heat_wave = 1; my_scores = []; heat_over = false
	rivals = []
	if not free_surf():
		var cfg := spot_cfg()
		var pnm := player_name().to_lower()
		var names := []
		for nm in cfg.rivals:
			if str(nm).to_lower() != pnm: names.append(nm)
		names.shuffle()
		var mu0 := float(cfg.mu0)
		for i in 2:
			rivals.append({"n": names[i], "mu": mu0 + rnd * 0.95 + randf_range(-0.4, 0.4), "scores": []})
		start_mission()
		rep = maxi(0, rep - 1)
	else:
		mission = {}
	start_wave()

func start_wave() -> void:
	wt = 0.0; wave_log = []; pen = 0.0; pen_log = []; chain = 0; chain_t = 0.0; perfect_t = 0.0; tube_time = 0.0
	sec = "parede"; sec_t = 5.5
	arc_wave_pts = 0; arc_mult = 1; arc_mult_t = 0.0
	risk_raw = 0.0; risk_arc = 0; risk_mult = 1.0; banked_raw = 0.0
	closeout_k = 0.0; closeout_warned = false; closeout_wipe = false
	banked_exit = false; burned_pot = false; last_bank_mult = 1.0
	flow_v = 0.0; flow_zone_t = 0.0; flow_slow_cd = 0.0
	ghost_cur = []; ghost_acc = 0.0
	s.inv = 1.5; s.spd = 150.0; spawn_t = 2.0; pause = false; stage = ""; offer = []
	start_forming()

func trx() -> float: return minf(C + Game.base_face * 1.22, C + Game.base_face * size)

func curl_rate() -> float:
	return (100.0 + 30.0 * float(d.get("int", 0.6))) * float(d.get("curl", 1.0)) * (0.9 + 0.1 * size)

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
	hk = 0.3; lipk = 0.0; brkk = 0.0; ph = "forma"; ph_t = 0.0; catch_v = 0.0; stroke = 0.0; pad_target = 0.0
	var big_w := Game.base_face > 300.0
	# Line up high right near the top crest (~85% wave height) so every take-off drops down from the peak
	s.x = C + (8.0 if big_w else 14.0); s.tx = s.x; s.vx = 0.0; s.spd = 148.0; s.air = 0.0; s.wipe_t = 0.0; s.pop_t = 0.0
	s.stall = 0.0; s.pocket_t = 0.0; s.brake = false; s.drive = false; s.floater = false; s.saida_k = ""; s.grab = false; s.grab_t = 0.0; gap = 240.0
	vdir = 0; turn_min_x = s.x; turn_max_x = s.x; turn_spd = s.spd; last_ext_x = s.x; crest_t = 0.0; floater_armed = false
	drop_armed = big_w
	ob.clear(); pods.clear()

func paddle() -> void:
	if ph != "forma" or pause or not run: return
	stroke = 0.35
	pad_target += 0.5
	var good := hk >= 0.5
	catch_v += 0.16 if good else 0.07
	events.append({"e": "paddle", "good": good, "v": minf(1.0, catch_v)})
	if catch_v >= 1.0:
		if not good:
			catch_v = 0.92; txt(s.x, SY - 40, "ainda cedo", Color(1, 1, 1, 0.85))
		else: takeoff()

func takeoff() -> void:
	ph = "drop"; ph_t = 0.0; s.spd = 225.0; s.tx = s.x; s.inv = 2.0
	var m := "desce a onda"
	var ideal := hk >= 0.6 and hk <= 0.85
	if ideal: m = "remada no tempo certo"; s.spd = 245.0
	events.append({"e": "takeoff", "ideal": ideal})
	announce("De pé!", m, 1.8, Color("#ffd35a"))

func _boost_risk_and_flow(r_add: float, f_add: float) -> void:
	if risk_active():
		var mult_scale := 1.45 if flow_zone_t > 0.0 else 1.0
		risk_mult = clampf(risk_mult + r_add * mult_scale, 1.0, 6.0)
	if flow_zone_t <= 0.0:
		flow_v = clampf(flow_v + f_add, 0.0, 1.0)
		if flow_v >= 1.0:
			flow_zone_t = 6.5
			flow_slow_cd = 0.0
			txt(s.x, SY - 76.0, "⚡ HYDRO-FLOW!", Color("#64f7e8"), true)
			events.append({"e": "flow_on"})

func bank_kickout() -> void:
	if ph != "ride" or banked_exit: return
	banked_exit = true
	last_bank_mult = risk_mult
	if risk_active():
		banked_raw += risk_raw * (0.82 + 0.38 * risk_mult)
		if arcade_mode() and risk_arc > 0 and risk_mult > 1.05:
			var bonus_pts := roundi(float(risk_arc) * (risk_mult - 1.0) * 0.65)
			arc_pts += bonus_pts; arc_wave_pts += bonus_pts
			txt(s.x, SY - 66.0, "BANCADO +%d!" % bonus_pts, Color("#ffd35a"), true)
		risk_raw = 0.0; risk_arc = 0
	events.append({"e": "bank", "mult": last_bank_mult})
	start_saida(true)

# ------------------------------------------------------------------ judging
func man(k: String, extra := 1.0) -> void:
	var n := 0
	for m in wave_log: if m.k == k: n += 1
	var v: float = MAN[k][1] * extra * pow(0.55, n)
	if k == "pouco":
		# near-misses keep an active combo alive and award risk points, without inflating combo count on straight glides
		if chain_t > 0.0: chain_t = maxf(chain_t, 2.0)
		wave_log.append({"k": k, "v": v, "t": t})
		if risk_active():
			banked_raw += v * 0.35; risk_raw += v * 0.65
		_boost_risk_and_flow(0.28, 0.20)
		tot.man[k] = tot.man.get(k, 0) + 1
		txt(s.x + 18, SY - 44, "por pouco! ×%.1f" % risk_mult if risk_active() else "por pouco!", Color("#cfefff"), false)
		events.append({"e": "man", "k": k, "v": v, "chain": chain})
		return
	if chain_t > 0.0: chain = mini(chain + 1, 4)
	else: chain = 0
	v *= 1.0 + chain * 0.15
	chain_t = 2.8
	wave_log.append({"k": k, "v": v, "t": t})
	if risk_active():
		banked_raw += v * 0.35
		risk_raw += v * 0.65
	var f_gain := 0.32 if k in ["aereo", "aereo360", "tubo"] else 0.22
	_boost_risk_and_flow(0.32 + 0.08 * float(chain), f_gain)
	tot.man[k] = tot.man.get(k, 0) + 1
	mission_add(k, 1.0)
	mission_add("chain", float(chain + 1))
	txt(s.x - 20, SY - 60, MAN[k][0] + (" ×%d" % (chain + 1) if chain > 0 else ""), Color("#ffe9a8"), true)
	if arcade_mode():
		arc_award(roundi(v * 140.0))
	events.append({"e": "man", "k": k, "v": v, "chain": chain})

func raw_score() -> float:
	var raw := 0.0; var kinds := {}
	for m in wave_log:
		raw += m.v
		if m.k != "pouco": kinds[m.k] = true
	if risk_active():
		raw = banked_raw + risk_raw * (0.68 + 0.34 * risk_mult)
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
	var rows := [{"n": player_name(), "me": true, "tot": best_two(my_scores) + mission_bonus(), "scores": my_scores}]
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
	{"id": "batida", "k": "batida", "n": 2, "txt": "Faz %d batidas no lábio", "why": "Ainda quase não bates no lábio.",
		"how": "Sobe até à crista sem largar e puxa logo para baixo.", "how_kb": "Sobe até à crista (↑/W) e vira logo para baixo (↓/S)."},
	{"id": "floater", "k": "floater", "n": 2, "txt": "Faz %d floaters na crista", "why": "Ainda não planas sobre o lábio.",
		"how": "Sobe à crista, plana meio segundo no topo e volta a descer.", "how_kb": "Sobe à crista (↑/W), mantém no topo meio segundo e desce (↓/S)."},
	{"id": "bottom", "k": "bottom", "n": 3, "txt": "Faz %d bottom turns", "why": "Desces e sobes sem força na base da onda.",
		"how": "Desce até ao fundo da onda e vira logo para cima com velocidade.", "how_kb": "Desce até ao fundo (↓/S) e vira para cima (↑/W) com velocidade."},
	{"id": "cutback", "k": "cutback", "n": 2, "txt": "Faz %d cutbacks", "why": "Foges sempre da espuma. Volta ao sítio onde a onda tem força.",
		"how": "A meio da face, com velocidade, inverte e volta a descer.", "how_kb": "A meio da face, com velocidade, inverte (↑→↓ / W→S) para voltar à força da onda."},
	{"id": "tubo", "k": "tubo_s", "n": 4, "txt": "Fica %d s dentro do tubo", "why": "Quase não entras no tubo.",
		"how": "Encosta-te à parte alta da parede para travar e entrar no tubo, e desce antes que feche.",
		"how_kb": "Segura ←/A (ou fica alto na parede) para travar e entrar no tubo, e desce (↓/S) antes que feche."},
	{"id": "aereo", "k": "aereo_any", "n": 2, "txt": "Faz %d aéreos", "why": "Ainda fazes poucos aéreos.",
		"how": "Desce para ganhar velocidade, sobe à crista e toca em Aéreo (ou larga o dedo).", "how_kb": "Desce para ganhar velocidade, sobe à crista (↑/W) e carrega em E."},
	{"id": "aereo360", "k": "aereo360", "n": 1, "txt": "Faz %d aéreo 360", "why": "Já sabes voar. Agora roda.",
		"how": "Com balanço máximo, sobe à crista e arrasta no botão Aéreo (ou desliza ao largar).", "how_kb": "Com balanço máximo, sobe à crista (↑/W) e carrega em R."},
	{"id": "chain", "k": "chain", "n": 4, "txt": "Encadeia %d manobras seguidas", "why": "As tuas manobras estão soltas. Os juízes querem fluidez.",
		"how": "Faz a manobra seguinte menos de 3 s depois da anterior.", "how_kb": "Faz a manobra seguinte menos de 3 s depois da anterior."},
	{"id": "nota", "k": "nota", "n": 7, "txt": "Consegue uma onda de %d pontos ou mais", "why": "Hora de uma onda completa.",
		"how": "Varia as manobras e não caias.", "how_kb": "Varia as manobras e não caias."}]

func mission_how(kb := false) -> String:
	if mission.is_empty(): return ""
	return mission.get("how_kb", mission.how) if kb else mission.how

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
	mission = {"id": best.id, "k": best.k, "N": n, "p": 0.0, "done": false, "txt": best.txt % n, "why": best.why, "how": best.how, "how_kb": best.get("how_kb", best.how)}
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
func air_spd() -> float:
	var sec_m := 0.88 if sec == "rampa" else 1.0
	return AIR_SPD * sec_m / maxf(s.get("airM", 1.0), 0.25)

func air_360_spd() -> float:
	var sec_m := 0.88 if sec == "rampa" else 1.0
	return AIR_SPD * 1.26 * sec_m / maxf(s.get("airM", 1.0), 0.25)

func try_air(spin := false) -> bool:
	if not run or pause or ph != "ride" or s.air > 0.0 or s.airCd > 0.0 or s.wipe_t > 0.0 or s.x > C + AIR_ZONE: return false
	var req := air_360_spd() if spin else air_spd()
	var lo := 125.0 if spin else 110.0
	var q := clampf((s.spd - lo) / maxf(req - lo, 1.0), 0.0, 1.0)
	s.air360 = spin; s.grab_t = 0.0; s.grab = false
	var air_boost := 1.14 if sec == "rampa" else 1.0
	s.airD = (0.45 + 0.35 * q + clampf((s.spd - air_spd()) / 260.0, 0.0, 0.6) + (0.12 if spin else 0.0)) * air_boost; s.air = s.airD; s.airCd = 1.0
	s.airOk = true if q >= 0.999 else (randf() < 0.22 + 0.78 * q)
	events.append({"e": "air", "spin": spin, "q": q})
	return true

func _land() -> void:
	var held_g := float(s.get("grab_t", 0.0))
	s.grab = false; s.grab_t = 0.0
	if s.airOk:
		tot.airs += 1; d.w.air += 1
		events.append({"e": "land", "spin": s.air360, "grab": held_g >= 0.22})
		var g_bonus := clampf(held_g * 0.95, 0.0, 0.75) if held_g >= 0.22 else 0.0
		if held_g >= 0.22:
			txt(s.x, SY - 44, "RAIL GRAB!", Color("#ffe9a8"))
		man("aereo360" if s.air360 else "aereo", 0.6 + 0.4 * clampf((s.spd - air_spd() * 0.85) / 100.0, 0.0, 1.0) + g_bonus)
	else:
		s.spd = maxf(100.0, s.spd * 0.55); gap -= 30.0; s.inv = maxf(s.inv, 2.4)
		_penalty(0.8, "queda no aéreo"); start_wipe("barriga")
		add_log("Aéreo sem velocidade: a aterragem falhou. Desce a face primeiro para ganhar balanço.")

func strike() -> void:
	if not run or pause: return
	if ph == "forma": paddle(); return
	if pure_surf(): return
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
			if arcade_mode():
				arc_award(450 if o.type == "orca" else 300, "+GOLPE!", Color("#ffb25a"), o.x, o.y - 36)
			events.append({"e": "ko", "id": o.id, "kind": o.type})
			txt(o.x, o.y - 30, "PONTAPÉ!" if s.alt else "BASTONADA!", Color("#fff3c4"), true)
	if got == 0:
		txt(s.x + 26, SY - 20, "falhou", Color(1, 1, 1, 0.8))
		events.append({"e": "whiff"})

func _penalty(v: float, why: String) -> void:
	pen += v; pen_log.append(why)

const WIPES := {"catapulta": ["Catapulta!", "voaste por cima da prancha"], "maquina": ["Máquina de lavar!", "a onda engoliu-te"],
	"barriga": ["Chapão de barriga!", "isso deve ter doído"],
	"mordida_tubarao": ["Mordida de tubarão!", "os dentes apanharam-te!"],
	"mordida_orca": ["Ataque de orca!", "a baleia fechou a boca!"]}

func start_wipe(kind: String) -> void:
	arc_mult = 1; arc_mult_t = 0.0
	flow_v = 0.0; flow_zone_t = 0.0
	if risk_active() and (risk_raw > 0.15 or risk_mult > 1.25):
		burned_pot = true
		txt(s.x, SY - 68.0, "POTE QUEIMADO! ×%.1f" % risk_mult, Color("#ff6b4a"), true)
		risk_raw = 0.0; risk_arc = 0; risk_mult = 1.0
	var dur := 2.35 if kind.begins_with("mordida_") else 1.9
	s.wipe_t = dur; s.wipe_d = dur; s.wipe_k = kind; s.air = 0.0; s.stall = 0.0; s.pocket_t = 0.0; s.floater = false
	crest_t = 0.0; floater_armed = false; chain = 0; chain_t = 0.0
	events.append({"e": "wipe", "k": kind})
	var w: Array = WIPES[kind]
	var sub_w := "fechou tudo — perdeste o pote em risco!" if closeout_wipe else str(w[1])
	announce("FECHOU EM CIMA!" if closeout_wipe else str(w[0]), sub_w, 1.85, Color("#ffd1c4"))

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
		"tubarao": e.bx = e.get("x", randf_range(C + 30.0, T))
		"surfista": e.bx = e.get("x", randf_range(C + 30.0, T - 20.0))
		"boia": e.bx = e.get("x", randf_range(C + 42.0, T - 18.0))
		"rocha": e.bx = e.get("x", randf_range(C + 48.0, C + Game.base_face * 0.65))
		"anel": e.bx = e.get("x", randf_range(C + 26.0, C + Game.base_face * 0.56))
		"orca":
			if not e.has("x"): e.x = randf_range(C + 40.0, T - 20.0)
			e.vx = randf_range(-25, 25); e.warn = 1.4; e.hp = 2
	if e.has("bx"): e.x = e.bx
	ob.append(e)

func pod() -> void: pods.append({"x": randf_range(C + 50.0, trx() - 20.0), "y": -30.0, "t": 0.0, "id": randi()})

func pick() -> String:
	var p: Array = d.pool
	if p.is_empty(): return ""
	var w := []; var total := 0.0
	for k in p:
		var v: float = (0.45 if FISH.has(k) else 1.0) + d.focus.get(k, 0.0) * (0.5 if FISH.has(k) else 1.0) + (rep * 1.5 if k == "surfista" else 0.0); w.append(v); total += v
	var r := randf() * total
	for i in p.size():
		r -= w[i]
		if r <= 0.0: return p[i]
	return p[0]

const SIT_ARCADE := ["serie", "fila", "cardume", "orca", "slalom", "recife"]
const SIT_TOUR := ["serie", "rapida", "tubo_oco", "fila"]
const SIT_NAME := {
	"serie": "uma série maior",
	"rapida": "uma secção mais rápida a fechar",
	"tubo_oco": "um banco raso com tubo oco",
	"fila": "tráfego de surfistas no pico",
	"cardume": "dois tubarões em patrulha",
	"orca": "uma orca a caçar",
	"slalom": "bóias slalom & anéis na parede",
	"recife": "bancos de rocha para saltar",
}

func variation() -> String:
	var src := SIT_TOUR if pure_surf() else SIT_ARCADE
	var ks := []
	for k in src: if k != d.last: ks.append(k)
	var k: String = ks.pick_random(); d.last = k
	match k:
		"serie": size_t = 1.18; size_tm = 9.0
		"rapida": gap = maxf(68.0, gap - 36.0)
		"tubo_oco": perfect_t = maxf(perfect_t, 5.5)
		"fila": for i in (2 if pure_surf() else 3): mk("surfista", {"y": -40.0 - i * 125.0})
		"cardume": for i in 2: mk("tubarao", {"y": -40.0 - i * 120.0})
		"orca": mk("orca")
		"slalom":
			mk("boia", {"y": -40.0})
			mk("boia", {"y": -155.0})
			mk("anel", {"y": -95.0})
		"recife":
			mk("rocha", {"y": -40.0})
			mk("anel", {"y": -130.0})
	return SIT_NAME[k]

func novelty() -> String:
	if not pure_surf():
		for k in ["orca"]:
			if not d.pool.has(k):
				d.pool.append(k); return "Novo perigo: %s. Obriga-te a mudar de linha." % NAMES[k]
	return "Mudança no mar: %s." % variation()

func perfect_tube() -> void:
	perfect_t = 6.5
	announce("Tubo perfeito a formar-se", "encosta-te à parede da onda e desce antes de ela fechar", 3.0, Color("#7ff0dd"))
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
	{"id": "curta", "n": "Prancha curta", "g": "Mais ágil e aéreos mais fáceis", "c": "Perdes velocidade mais depressa", "f": "tubarao"},
	{"id": "long", "n": "Gun de ondas grandes", "g": "Velocidade de cruzeiro +20%", "c": "30% menos ágil", "f": "surfista"},
	{"id": "quilhas", "n": "Quilhas grandes", "g": "Cada pump rende 40% mais", "c": "Aéreos mais difíceis", "f": "tubarao"},
	{"id": "cera", "n": "Cera nova", "g": "Tubos valem mais para os juízes", "c": "A onda quebra 8% mais depressa", "f": "orca"}]

func start_saida(from_bank := false) -> void:
	ob.clear(); pods.clear()
	if tube:
		_tube_exit(true); tube = false
	s.stall = 0.0; s.pocket_t = 0.0; s.brake = false; s.drive = false; s.floater = false
	crest_t = 0.0; floater_armed = false; s.air = 0.0; gap = maxf(gap, 95.0)
	var ek := "crest" if (from_bank or float(s.x) < C + Game.base_face * 0.55) else "channel"
	s.saida_k = ek
	ph = "saida"; ph_t = 0.0; s.inv = 4.0
	events.append({"e": "saida", "kind": ek})
	if from_bank and risk_active():
		announce("BANCADO! ×%.1f" % last_bank_mult, "kick-out no limite antes do fecho!", 1.9, Color("#ffd35a"))
	else:
		announce("Onda completa!", "kick-out por cima da crista!" if ek == "crest" else "saída limpa para o canal!", 1.85, Color("#7ff0dd"))

## called when the ride ends: judge it, rivals ride theirs
func end_wave() -> void:
	pause = true
	if tube: _tube_exit(not closeout_wipe)
	var sc := judge_wave()
	last_ghost = ghost_cur.duplicate()
	if sc >= tot.get("best", 0.0) or best_ghost.is_empty():
		best_ghost = last_ghost.duplicate()
	my_scores.append(sc); tot.best = maxf(tot.best, sc)
	mission_add("nota", sc)
	var prev_best := rec_best
	var dirty := false
	if sc > rec_best:
		rec_best = sc; dirty = true
	is_new_record = sc > prev_best and prev_best > 0.0
	var htot := best_two(my_scores) + mission_bonus()
	if not free_surf() and htot > rec_heat:
		rec_heat = htot; dirty = true
	if special_mode == "daily" and not daily_practice:
		_sync_daily_date()
		daily_tries = mini(DAILY_MAX_TRIES, daily_tries + 1)
		if sc > daily_best:
			daily_best = sc
			daily_best_code = WaveDNA.encode_challenge(custom_spec, player_name(), sc, arc_pts, last_ghost, true)
			is_new_record = true
		dirty = true
	if special_mode in ["daily", "custom"] and (sc > ghost_score or ghost_target.is_empty()):
		ghost_target = last_ghost.duplicate()
		ghost_score = sc
		ghost_author = "Teu Recorde"
	if dirty: _save_records()
	_record_arcade_score()
	if not free_surf():
		for r in rivals: r.scores.append(clampf(snappedf(randfn(r.mu, 1.4), 0.01), 0.5, 9.8))
	stage = "judges"
	add_log("Onda %d%s: %.2f." % [heat_wave, (" (Free Surf)" if free_surf() else " da bateria"), sc])

func after_judges() -> void:
	if special_mode == "daily" and not daily_practice and daily_tries_left() <= 0:
		heat_over = true; over = true; run = false; won_tour = true; stage = "over"
		return
	if special_mode in ["custom", "challenge", "daily"] and heat_wave >= HEAT_WAVES:
		heat_over = true; over = true; run = false
		won_tour = float(tot.get("best", 0.0)) >= ghost_score
		stage = "over"
		return
	if free_surf() or heat_wave < HEAT_WAVES:
		heat_wave += 1; start_wave()
	else:
		heat_over = true; stage = "heat"

func after_heat() -> void:
	var place := my_place()
	var final := rnd == ROUNDS.size() - 1
	if (final and place == 1) or (not final and place <= 2):
		if final:
			won_tour = true; over = true; run = false; stage = "over"
			rec_titles += 1
			rec_spot_titles[spot] = int(rec_spot_titles.get(spot, 0)) + 1
			_save_records(); return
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
		"curta": s.agi *= 1.3; s.fr *= 1.4; s.airM *= 1.25
		"long": s.cruise *= 1.2; s.agi *= 0.7
		"quilhas": s.pump *= 1.4; s.airM *= 0.85
		"cera": s.tubeM *= 1.5; d.curl *= 1.08
	taken.append(u.id)
	if not pure_surf():
		d.focus[u.f] = d.focus.get(u.f, 0.0) + 2.5
		if not d.pool.has(u.f): d.pool.append(u.f)
	add_log("Escolheste %s." % u.n); new_heat()

# ------------------------------------------------------------------ update
func _tube_exit(clean := true) -> void:
	if clean and tube_time >= 0.8:
		man("tubo", minf(tube_time, 4.2) * s.tubeM)
		events.append({"e": "tube_out", "d": tube_time})
	elif not clean and tube_time >= 0.5:
		txt(s.x, SY - 56, "fechou em cima!", Color("#ffb38a"))
	tube_time = 0.0
	last_ext_x = s.x; turn_min_x = s.x; turn_max_x = s.x; crest_t = 0.0; floater_armed = false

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
	if ph == "saida":
		hk = maxf(0.56, hk - dt * 0.24)
		lipk = maxf(0.0, lipk - dt * 1.6)
		brkk = maxf(0.0, brkk - dt * 0.90)
	else:
		var want_hk := (1.08 + 0.06 * closeout_k) if closeout_k > 0.0 else (1.06 if sec == "rampa" else 1.0)
		var want_lip := (1.16 + 0.18 * closeout_k) if closeout_k > 0.0 else (1.12 if sec == "tubo_oco" else 1.0)
		hk += (want_hk - hk) * minf(1.0, dt * 1.4)
		lipk += (want_lip - lipk) * minf(1.0, dt * (1.8 if closeout_k > 0.0 else 1.1))
		brkk = minf(1.25 if closeout_k > 0.0 else 1.0, brkk + dt * (0.65 if closeout_k > 0.0 else 0.35))
	var big_w := Game.base_face > 300.0
	var drop_dur := 1.65 if big_w else 1.35
	if ph == "drop":
		if ph_t < 0.32:
			s.tx = C + (18.0 if big_w else 30.0)
		elif ph_t < 0.92:
			# Accelerate progressively down the upper face during the pop-up instead of snapping straight to the bottom
			var du := (ph_t - 0.32) / 0.60
			var drop_tgt := C + Game.base_face * (0.74 if big_w else 0.58)
			s.tx = maxf(s.tx, lerpf(C + 22.0, drop_tgt, du))
		if ph_t > drop_dur and lipk > (0.40 if big_w else 0.52):
			ph = "ride"; ph_t = 0.0; vdir = 1 if big_w else 0
			last_ext_x = C + 18.0 if big_w else float(s.x)
			turn_min_x = s.x; turn_max_x = s.x; turn_spd = s.spd
			if not mission.is_empty():
				announce("Missão: " + mission.txt, mission_how(kb_hint), 3.0, Color("#7ff0dd"))
			elif free_surf():
				announce("FREE SURF · %s" % str(spot_cfg().name).to_upper(), "onda longa sem juízes nem rivais — curte a parede!", 2.6, Color("#7ff0dd"))
	if ph == "ride":
		wt += dt
		if risk_active():
			closeout_k = clampf((wt - (WAVE - 3.8)) / 3.8, 0.0, 1.0)
			if closeout_k > 0.02 and not closeout_warned:
				closeout_warned = true
				announce("A FECHAR! SALTA PELA CRISTA!", "sobe ao topo agora para bancar ×%.1f!" % risk_mult, 2.2, Color("#ffd35a"))
				events.append({"e": "closeout_warn"})
		else:
			closeout_k = 0.0
		if flow_zone_t > 0.0:
			flow_zone_t = maxf(0.0, flow_zone_t - dt)
			if flow_zone_t <= 0.0: flow_v = 0.0
		flow_slow_cd = maxf(0.0, flow_slow_cd - dt)
		if arc_mult_t > 0.0:
			arc_mult_t -= dt
			if arc_mult_t <= 0.0: arc_mult = 1
		sec_t -= dt
		if sec_t <= 0.0 and wt < WAVE - 4.0 and not tube:
			var next_s := "parede"
			if sec == "parede":
				next_s = "tubo_oco" if randf() < 0.55 else "rampa"
			sec = next_s
			sec_t = randf_range(5.2, 7.8)
			if sec == "tubo_oco":
				say("Secção oca à frente!", "trava na linha para encaixar no tubo", 2.1, Color("#7ff0dd"))
			elif sec == "rampa":
				say("Secção em rampa!", "ganha balanço e salta na crista", 2.1, Color("#ffd35a"))
	if d.state == "flow": d.flow_t += dt
	size_tm -= dt
	if size_tm <= 0.0: size_t = 1.0
	size += (size_t - size) * dt * 0.8
	var T := trx()
	var cfg := spot_cfg()
	var grav := float(cfg.get("grav", 0.0))
	var climb_k := float(cfg.get("climb_k", 1.0))
	var max_spd := float(cfg.get("max_spd", 340.0))
	# steering (on Nazaré's giant wall, mountain gravity pulls you into long high-speed diagonal descents)
	if s.wipe_t > 0.0:
		drop_armed = false
		s.wipe_t -= dt; s.tx = s.x; s.vx *= 0.9
		if s.wipe_t <= 0.0:
			if closeout_wipe:
				end_wave()
				return
			s.pop_t = 0.65; events.append({"e": "remount"})
	elif s.get("pop_t", 0.0) > 0.0:
		s.pop_t = maxf(0.0, s.pop_t - dt)
	elif ph == "saida":
		if str(s.get("saida_k", "channel")) == "crest":
			s.tx = C - 96.0
		else:
			s.tx = maxf(T + 38.0, C + Game.base_face * 1.24)
	elif ph == "ride" and grav > 0.0 and s.air <= 0.0 and not tube:
		var slope_f := clampf(1.0 - (float(s.x) - C) / (Game.base_face * 0.92), 0.0, 1.0)
		if float(s.tx) >= float(s.x) - 18.0:
			s.tx = minf(T + 10.0, float(s.tx) + grav * (0.36 + 0.64 * slope_f) * dt)
	if ph != "saida":
		s.tx = clampf(s.tx, C + 10.0, T + 20.0)
	var w: float = 6.5 + s.agi / 110.0
	var acc: float = (s.tx - s.x) * w * w - 2.0 * 0.9 * w * s.vx
	s.vx = clampf(s.vx + acc * dt, -s.agi * 1.25 * climb_k, s.agi * 1.25)
	var px: float = s.x
	s.x += s.vx * dt; s.accs += (acc - s.accs) * minf(1.0, dt * 7.0)
	if ph != "saida":
		if s.x < C + 10.0: s.x = C + 10.0; s.vx = maxf(0.0, s.vx)
	else:
		s.x = clampf(s.x, C - 105.0, C + Game.base_face * 1.32)
	var dx: float = s.x - px
	if s.air <= 0.0 and ph != "saida": s.spd += dx * s.pump if dx > 0.0 else dx * (0.52 if big_w else 0.45)
	if s.x > T and ph != "saida": s.spd -= (s.x - T) * 0.8 * dt
	var curl_spd: float = (100.0 + 30.0 * d.int) * d.curl * (0.9 + 0.1 * size) * (1.08 if sec == "tubo_oco" else (0.94 if sec == "rampa" else 1.0)) * (1.0 + 0.36 * closeout_k)
	# pocket stall: holding a high line on the wall (or explicit braking) drags the inside hand to pull into the tube
	var stall_delay := 0.95 if s.x <= C + 42.0 else 0.42
	if ph == "ride" and not s.drive and s.air <= 0.0 and s.wipe_t <= 0.0 and s.x < C + 95.0 and absf(s.vx) < 85.0:
		s.pocket_t = minf(1.8, s.pocket_t + dt)
	else:
		s.pocket_t = maxf(0.0, s.pocket_t - dt * 3.0)
	var want_stall := 0.0
	if ph == "ride" and s.air <= 0.0 and s.wipe_t <= 0.0:
		want_stall = 1.0 if s.brake else (clampf((C + 95.0 - s.x) / 45.0, 0.0, 1.0) if s.pocket_t > stall_delay else 0.0)
	s.stall += (want_stall - s.stall) * minf(1.0, dt * (4.0 if want_stall > s.stall else 7.0))
	var braking: bool = s.brake; s.brake = false; s.drive = false
	if ph == "saida":
		s.spd = maxf(54.0, s.spd - 74.0 * dt)
	elif s.stall > 0.05:
		var stall_spd := maxf(65.0, (curl_spd - 16.0) if gap < 82.0 else (curl_spd - (105.0 if braking else 88.0)))
		if stall_spd < s.spd: s.spd += (stall_spd - s.spd) * s.stall * (4.5 if braking else 3.6) * dt
		else: s.spd += (s.cruise - s.spd) * s.fr * dt
	else:
		s.spd += (s.cruise - s.spd) * s.fr * dt
	s.esc = maxf(0.0, s.esc - dt)
	if s.esc > 0.0: s.spd = maxf(s.spd, s.cruise + 50.0)
	if flow_zone_t > 0.0 and ph == "ride" and s.stall < 0.15:
		s.spd = maxf(s.spd, s.cruise + 34.0)
	s.spd = clampf(s.spd, 54.0 if ph == "saida" else (65.0 if s.stall > 0.05 else 90.0), max_spd)
	s.ang += (atan2(dx / maxf(dt, 0.001), s.spd) * 0.8 - s.ang) * minf(1.0, dt * 10.0)
	s.inv = maxf(0.0, s.inv - dt); s.airCd -= dt; s.scd = maxf(0.0, s.scd - dt); s.sk = maxf(0.0, s.sk - dt)
	if s.air > 0.0:
		if s.get("grab", false): s.grab_t = float(s.get("grab_t", 0.0)) + dt
		s.grab = false
		s.air -= dt
		if s.air <= 0.0: s.spd *= 0.92; _land()
	# crest floater, giant Nazaré peak-to-base drop & apex-based manoeuvres
	if ph == "ride" and s.air <= 0.0 and s.wipe_t <= 0.0:
		if big_w:
			if float(s.x) <= C + 68.0: drop_armed = true
			elif drop_armed and float(s.x) >= C + Game.base_face * 0.70 and float(s.spd) >= 195.0:
				drop_armed = false; man("drop")
		if tube:
			crest_t = 0.0; floater_armed = false
		elif s.x <= C + 42.0 and s.spd >= 115.0 and s.vx < 45.0 and not braking:
			crest_t += dt
			if crest_t >= 0.34: floater_armed = true
		elif floater_armed and (s.x > C + 48.0 or s.vx > 55.0):
			man("floater"); events.append({"e": "snap"})
			floater_armed = false; crest_t = 0.0
			last_ext_x = C + 20.0; turn_max_x = s.x; turn_spd = s.spd; vdir = 1
		elif s.x > C + 50.0:
			crest_t = 0.0; floater_armed = false
		s.floater = floater_armed and not tube

		if vdir == 1 and s.x > turn_max_x:
			turn_max_x = s.x; turn_spd = maxf(turn_spd, s.spd)
		elif vdir == -1 and s.x < turn_min_x:
			turn_min_x = s.x; turn_spd = maxf(turn_spd, s.spd)
		if absf(s.vx) < 80.0: turn_spd = maxf(turn_spd, s.spd)
		var nd := vdir
		if s.vx > 55.0: nd = 1
		elif s.vx < -55.0: nd = -1
		var bot_x := C + Game.base_face * 0.62
		if nd != vdir:
			if vdir == 1 and nd == -1:
				if turn_max_x > bot_x and (turn_max_x - last_ext_x) >= 40.0 and maxf(s.spd, turn_spd) >= 138.0:
					man("bottom")
				last_ext_x = turn_max_x; turn_min_x = s.x; turn_spd = s.spd
			elif vdir == -1 and nd == 1:
				if not floater_armed and not tube and (last_ext_x - turn_min_x) >= 40.0:
					var pk_spd := maxf(s.spd, turn_spd)
					if turn_min_x <= C + 48.0 and pk_spd >= 142.0:
						man("batida"); s.spd = maxf(120.0, s.spd - 10.0); events.append({"e": "snap"})
					elif turn_min_x > C + 48.0 and turn_min_x < bot_x and pk_spd >= 160.0:
						man("cutback"); gap = maxf(40.0, gap - 25.0); s.spd *= 0.92
				last_ext_x = turn_min_x; turn_max_x = s.x; turn_spd = s.spd
			else:
				turn_min_x = s.x; turn_max_x = s.x; turn_spd = s.spd
			vdir = nd
	else:
		s.floater = false; crest_t = 0.0; floater_armed = false
	# the curl chases you (or dissipates during clean wave exit)
	if ph == "drop": gap = 220.0
	elif ph == "saida": gap = minf(260.0, gap + 70.0 * dt)
	elif perfect_t > 0.0: perfect_t -= dt; gap += (62.0 - gap) * minf(1.0, dt * 1.1)
	else: gap = minf(260.0, gap + (s.spd - curl_spd) * dt)
	if ph == "ride" and gap < 20.0:
		if s.inv <= 0.0: wipe("a espuma apanhou-te", "maquina")
		gap = 180.0
	var in_tube: bool = ph == "ride" and gap < 85.0 and s.x < C + 110.0 and s.wipe_t <= 0.0
	if in_tube and not tube:
		d.w.near += 1; tot.near += 1; txt(s.x + 20, SY - 34, "no tubo!", Color("#7ff0dd"))
		events.append({"e": "tube_in"})
	if tube and not in_tube: _tube_exit(s.wipe_t <= 0.0)
	tube = in_tube
	if tube:
		tube_time += dt; tot.tube_t += dt; mission_add("tubo_s", dt); chain_t = maxf(chain_t, 1.0)
		_boost_risk_and_flow(0.42 * dt, 0.22 * dt)
	# Hydro-Flow tactical bullet-time window right at critical lip / tight barrel / closeout escape!
	if ph == "ride" and flow_zone_t > 0.0 and flow_slow_cd <= 0.0 and s.wipe_t <= 0.0 and s.air <= 0.0:
		var lip_crit: bool = not tube and float(s.x) <= C + 48.0 and float(s.vx) < -36.0 and float(s.spd) >= air_spd() * 0.90
		var close_crit: bool = (tube and gap < 46.0) or (closeout_k >= 0.52 and not banked_exit)
		if lip_crit or close_crit:
			flow_slow_cd = 2.6
			events.append({"e": "flow_bullet"})
	# Active Kick-Out over the crest to BANK the risk multiplier before closeout!
	if ph == "ride" and risk_active() and not banked_exit and s.wipe_t <= 0.0 and not tube:
		var in_exit_win := closeout_k > 0.02 or (wt >= WAVE * 0.58 and float(s.tx) <= C + 14.0)
		if in_exit_win and float(s.x) <= C + 30.0 and (float(s.vx) <= 12.0 or s.air > 0.0):
			bank_kickout()
			return
	# Ghost trajectory sampler (4.5 Hz compact normalized coordinates across the face)
	if ph in ["drop", "ride", "saida"]:
		ghost_acc += dt
		if ghost_cur.is_empty() or ghost_acc >= WaveDNA.SAMPLE_DT:
			ghost_acc = 0.0
			var u_f := (float(s.x) - C) / maxf(Game.base_face, 100.0)
			ghost_cur.append(WaveDNA.pack_ghost_step(u_f, tube, float(s.air) > 0.0, bool(s.air360), float(s.wipe_t) > 0.0, ph == "saida", float(s.ang)))
	# hazards
	if ph == "ride": d.tick += dt
	if d.tick >= 4.0: d.tick = 0.0; director()
	d.rest = maxf(0.0, d.rest - dt); spawn_t -= dt
	if spawn_t <= 0.0 and d.rest <= 0.0 and ph == "ride" and wt < WAVE - 2.0:
		if not d.pool.is_empty(): mk(pick())
		if randf() < (0.20 if free_surf() else (0.10 if pure_surf() else 0.06)) and pods.is_empty(): pod()
		var base_iv := 4.8 if pure_surf() else 2.2
		spawn_t = base_iv / d.int * randf_range(0.80, 1.35)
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
		elif o.type == "boia":
			o.x = o.bx + sin(o.t * 1.1 + o.ph) * 6.0
		if o.type == "anel" and not o.get("hit", false) and s.wipe_t <= 0.0:
			var dr_a := Vector2(o.x - s.x, o.y - SY).length()
			if dr_a < o.r + 14.0:
				o.hit = true; s.spd += 28.0; gap += 18.0
				arc_award(350, "ANEL!", Color("#7ff0dd"), o.x, o.y - 32.0)
				events.append({"e": "pod"})
		if o.type == "rocha" and s.air > 0.0 and s.wipe_t <= 0.0 and not o.get("hopped", false):
			if absf(o.x - s.x) < 34.0 and absf(o.y - SY) < 22.0:
				o.hopped = true; d.w.near += 1; tot.near += 1
				arc_award(500, "SALTO NA ROCHA!", Color("#ffe9a8"), o.x, o.y - 38.0)
		if o.get("hit", false) or (o.type == "orca" and o.warn > 0.0) or s.air > 0.0 or s.wipe_t > 0.0 or o.type == "anel": continue
		var hb: float = HB.get(o.type, 0.0)
		var dd := Vector2(o.x - s.x, (o.y - SY) * (o.r / hb if hb > 0.0 else 1.0)).length()
		if dd < o.r + 5.0:
			if o.type == "boia":
				o.hit = true; s.spd = maxf(120.0, s.spd * 0.78); arc_mult = 1
				txt(o.x, SY - 32, "BATEU NA BÓIA!", Color("#ffb38a"))
				events.append({"e": "bump", "id": o.id})
			elif FISH.has(o.type) and s.esc > 0.0:
				o.vx = (-1.0 if o.x < s.x else 1.0) * 120.0; o.bx = o.x + (-60.0 if o.x < s.x else 60.0)
			else:
				o.hit = true
				if o.type == "surfista" and pure_surf():
					_penalty(0.8, "interferência")
					wipe("interferência!", "catapulta")
				else:
					var wk_t := "mordida_tubarao" if o.type == "tubarao" else ("mordida_orca" if o.type == "orca" else "catapulta")
					wipe("tubarão!" if o.type == "tubarao" else ("orca!" if o.type == "orca" else ("rocha rasa!" if o.type == "rocha" else "choque!")), wk_t)
		elif dd < o.r + 36.0 and not o.near:
			o.near = true; d.w.near += 1; tot.near += 1
			if o.type == "boia":
				arc_award(220, "SLALOM!", Color("#ffd35a"), o.x, o.y - 28.0)
			else:
				man("pouco")
	ob = ob.filter(func(o): return o.y < LH + 50.0 and not (o.has("ko") and o.ko <= 0.0))
	for p in pods:
		p.t += dt; p.y += s.spd * dt * 0.4
		if Vector2(p.x - s.x, p.y - SY).length() < 34.0:
			p.dead = true; s.esc = 6.0; s.spd += 60.0; gap += 40.0; txt(s.x, SY - 40, "golfinhos!", Color("#bdf6ff"))
			events.append({"e": "pod"})
	pods = pods.filter(func(p): return p.y < LH + 60.0 and not p.get("dead", false))
	if ph == "ride" and wt >= WAVE and s.wipe_t <= 0.0:
		if risk_active():
			closeout_wipe = true
			s.inv = 0.0
			wipe("A ONDA FECHOU!", "maquina")
		else:
			start_saida()
	if ph == "saida" and ph_t >= SAIDA_DUR: end_wave()

func _forma(dt: float) -> void:
	ph_t += dt
	hk = minf(1.0, hk + dt * 0.12); lipk = maxf(0.0, (hk - 0.75) * 1.2); brkk = 0.0
	catch_v = maxf(0.0, catch_v - dt * 0.22); stroke = maxf(0.0, stroke - dt)
	var big_w := Game.base_face > 300.0
	s.x = C + ((10.0 - 4.0 * hk) if big_w else (18.0 - 6.0 * hk)); s.tx = s.x; s.vx = 0.0; gap = 240.0
	if hk >= 1.0 and ph_t > 2.0:
		announce("A onda passou por baixo de ti", "começa a remar quando ela levanta (zona verde)", 3.0, Color("#ffd1c4"))
		hk = 0.3; lipk = 0.0; ph_t = 0.0; catch_v = 0.0

## contextual first-round coach tip that adapts to device and disappears once learned
func coach_hint(kb: bool) -> String:
	if rnd > 0 or heat_wave > 2 or ph != "ride" or s.wipe_t > 0.0 or ann.get("t", 0.0) > 0.05:
		return ""
	if not pure_surf() and tot.ko == 0:
		for o in ob:
			if FISH.has(o.type) and not o.has("ko") and o.y > 40.0 and o.y < SY - 15.0:
				return "Perigo à frente! Desvia-te ou carrega Espaço perto dele para pontapear" if kb else "Perigo à frente! Desvia-te ou toca rápido / botão Golpe para pontapear"
	elif pure_surf():
		for o in ob:
			if o.type == "surfista" and o.y > 40.0 and o.y < SY - 15.0:
				return "Surfista no pico! Contorna-o com limpeza para evitar interferência"
	if int(tot.man.get("bottom", 0)) == 0:
		return "Desce a onda (↓ ou S) para ganhar velocidade e vira no fundo" if kb else "Arrasta para baixo para ganhar velocidade e vira para cima no fundo"
	if int(tot.man.get("batida", 0)) + int(tot.man.get("floater", 0)) + int(tot.airs) == 0:
		return "Sobe à crista (↑/W): vira logo (batida), plana (floater) ou E/R (aéreo)" if kb else "Sobe à crista: puxa já para baixo (batida) ou toca em Aéreo com velocidade"
	if tot.tube_t < 0.5 and wt > 7.0:
		return "Tubo: segura ← ou A (ou fica alto na parede) e desce antes de fechar" if kb else "Tubo: mantém-te alto na parede (ou puxa para trás) e desce antes de fechar"
	return ""

## live estimate shown while riding
func estimate() -> float: return raw_score() if not wave_log.is_empty() or wt > 2.0 else 0.0

## world position helpers
static func ux() -> float: return (Wave.XW * 0.715) / maxf(base_face, 100.0)
static func X(x: float) -> float: return (x - C) * ux()
static func Z(y: float) -> float: return ((SY - y) * ZF if y <= SY else -(y - SY) * ZB) * Wave.dir
