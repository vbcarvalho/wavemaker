class_name FaceCustomizer
extends RefCounted
## Camera/Gallery Selfie Capture (Android Native Plugin + Web HTML5 + Desktop),
## Oval Eye/Mouth Alignment Studio, Auto Full-Body Skin-Tone Synthesis, and Feathered 3D Face Baker.

const RAW_PATH := "user://face_raw.png"
const BAKED_PATH := "user://face_baked.png"
const CFG_PATH := "user://face_cfg.cfg"
const FLAG_PATH := "user://face_new.flag"
const OUT_SZ := 256

static var _web_hooked := false
static var _waiting := false

static func load_saved_state() -> Dictionary:
	var cf := ConfigFile.new()
	var st := {
		"enabled": false,
		"ox": 0.0,
		"oy": 0.0,
		"zoom": 1.25,
		"tan_bias": 0.04,
		"skin": Color("#c98e6b"),
		"tex": null,
	}
	if cf.load(CFG_PATH) == OK:
		st.enabled = bool(cf.get_value("face", "enabled", false))
		st.ox = float(cf.get_value("face", "ox", 0.0))
		st.oy = float(cf.get_value("face", "oy", 0.0))
		st.zoom = clampf(float(cf.get_value("face", "zoom", 1.25)), 0.7, 3.2)
		st.tan_bias = clampf(float(cf.get_value("face", "tan_bias", 0.04)), -0.18, 0.24)
		st.skin = cf.get_value("face", "skin", Color("#c98e6b")) as Color
	if bool(st.enabled) and FileAccess.file_exists(BAKED_PATH):
		var img := Image.load_from_file(ProjectSettings.globalize_path(BAKED_PATH))
		if img != null and not img.is_empty():
			st.tex = ImageTexture.create_from_image(img)
		else:
			st.enabled = false
	else:
		st.enabled = false
	return st

static func load_raw_image() -> Image:
	if not FileAccess.file_exists(RAW_PATH):
		return null
	var img := Image.load_from_file(ProjectSettings.globalize_path(RAW_PATH))
	if img != null and not img.is_empty():
		return img
	return null

static func import_external_image(path: String) -> Image:
	var img := Image.new()
	if img.load(path) != OK or img.is_empty():
		return null
	return store_raw_image(img)

static func store_raw_image(img_in: Image) -> Image:
	var img := img_in.duplicate() as Image
	img.convert(Image.FORMAT_RGBA8)
	var mx := maxi(img.get_width(), img.get_height())
	if mx > 512:
		var sc := 512.0 / float(mx)
		img.resize(maxi(64, roundi(float(img.get_width()) * sc)), maxi(64, roundi(float(img.get_height()) * sc)), Image.INTERPOLATE_BILINEAR)
	img.save_png(ProjectSettings.globalize_path(RAW_PATH))
	return img

static func clear_saved() -> void:
	var cf := ConfigFile.new()
	cf.set_value("face", "enabled", false)
	cf.save(CFG_PATH)

static func save_baked(baked_img: Image, skin_col: Color, ox: float, oy: float, zoom: float, tan_bias: float) -> void:
	baked_img.save_png(ProjectSettings.globalize_path(BAKED_PATH))
	var cf := ConfigFile.new()
	cf.set_value("face", "enabled", true)
	cf.set_value("face", "ox", ox)
	cf.set_value("face", "oy", oy)
	cf.set_value("face", "zoom", zoom)
	cf.set_value("face", "tan_bias", tan_bias)
	cf.set_value("face", "skin", skin_col)
	cf.save(CFG_PATH)

## Estimates initial face center (ox, oy) from human skin-tone cluster so off-center landscape/portrait selfies land on the surfer's face immediately.
static func auto_frame_selfie(raw: Image) -> Dictionary:
	var w := raw.get_width()
	var h := raw.get_height()
	if w < 32 or h < 32:
		return {"ox": 0.0, "oy": 0.0, "zoom": 1.25}
	var sum_u := 0.0; var sum_v := 0.0; var sum_w := 0.0
	var N := 48
	for iy in N:
		var v := (float(iy) + 0.5) / float(N)
		if v < 0.08 or v > 0.88: continue
		var py := clampi(roundi(v * float(h - 1)), 0, h - 1)
		for ix in N:
			var u := (float(ix) + 0.5) / float(N)
			if u < 0.10 or u > 0.90: continue
			var px := clampi(roundi(u * float(w - 1)), 0, w - 1)
			var c := raw.get_pixel(px, py)
			var lum := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			if lum > 0.16 and lum < 0.88 and c.r > c.g and (c.r - c.b) > 0.055 and c.g > c.b * 0.82:
				var dx := u - 0.50; var dy := v - 0.46
				var prior := maxf(0.18, 1.0 - (dx * dx + dy * dy) * 1.45)
				var wt := prior * clampf((c.r - c.b) * 4.5, 0.25, 1.4)
				sum_u += u * wt; sum_v += v * wt; sum_w += wt
	if sum_w < 14.0:
		return {"ox": 0.0, "oy": 0.0, "zoom": 1.25}
	var mu_u := sum_u / sum_w
	var mu_v := sum_v / sum_w
	return {
		"ox": clampf(mu_u - 0.50, -0.20, 0.20),
		"oy": clampf(mu_v - 0.46, -0.16, 0.16),
		"zoom": 1.28,
	}

## Bakes normalized 3D face texture, extracts matched full-body surfer skin tone, and builds oval alignment preview.
static func bake_face(raw: Image, ox: float, oy: float, zoom: float, tan_bias: float) -> Dictionary:
	var w := raw.get_width()
	var h := raw.get_height()
	var side := float(mini(w, h)) / clampf(zoom, 0.7, 3.2)
	var cx := float(w) * (0.5 + ox)
	var cy := float(h) * (0.46 + oy)
	var x0 := cx - side * 0.5
	var y0 := cy - side * 0.5

	var crop := Image.create(OUT_SZ, OUT_SZ, false, Image.FORMAT_RGBA8)
	var sum_r := 0.0; var sum_g := 0.0; var sum_b := 0.0; var n_sk := 0.0
	# Coarse 4x4 illumination grid to gently flatten harsh one-sided indoor shadows
	var grid_l := PackedFloat32Array(); grid_l.resize(16); grid_l.fill(0.55)
	var grid_n := PackedFloat32Array(); grid_n.resize(16); grid_n.fill(0.001)

	for py in OUT_SZ:
		var v := (float(py) + 0.5) / float(OUT_SZ)
		var sy := clampi(roundi(y0 + v * side), 0, h - 1)
		for px in OUT_SZ:
			var u := (float(px) + 0.5) / float(OUT_SZ)
			var sx := clampi(roundi(x0 + u * side), 0, w - 1)
			var c := raw.get_pixel(sx, sy)
			crop.set_pixel(px, py, Color(c.r, c.g, c.b, 1.0))
			var dx := (u - 0.5) / 0.34
			var dy := (v - 0.52) / 0.38
			var r2 := dx * dx + dy * dy
			if r2 < 0.85:
				var lum := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
				var gi := mini(3, int(v * 4.0)) * 4 + mini(3, int(u * 4.0))
				if lum > 0.14 and lum < 0.94:
					grid_l[gi] += lum; grid_n[gi] += 1.0
				# Cheek, nose-bridge & forehead skin zones (excluding eyes v=0.32..0.44 and mouth v=0.66..0.77)
				var is_eye_band := v > 0.31 and v < 0.45
				var is_mouth_band := v > 0.65 and v < 0.79
				if not is_eye_band and not is_mouth_band and lum > 0.18 and lum < 0.91:
					sum_r += c.r; sum_g += c.g; sum_b += c.b; n_sk += 1.0

	var avg_lum := 0.55
	var sk_col := Color("#c98e6b")
	if n_sk >= 12.0:
		sk_col = Color(sum_r / n_sk, sum_g / n_sk, sum_b / n_sk)
		avg_lum = clampf(sk_col.r * 0.299 + sk_col.g * 0.587 + sk_col.b * 0.114, 0.26, 0.82)
	for gi in 16:
		grid_l[gi] = clampf(grid_l[gi] / grid_n[gi], 0.22, 0.88)

	# Harmonize extracted skin tone into a natural sun-kissed surfer palette so body & face match 100%
	var warm_tan := Color("#c6865e") if tan_bias >= 0.0 else Color("#dfb092")
	var bias_amt := clampf(absf(tan_bias) * 1.45, 0.0, 0.42)
	sk_col = sk_col.lerp(warm_tan, 0.18 + bias_amt)
	var s_lum := sk_col.r * 0.299 + sk_col.g * 0.587 + sk_col.b * 0.114
	if s_lum > 0.78:
		sk_col = sk_col * (0.78 / s_lum)
	elif s_lum < 0.24:
		sk_col = sk_col * (0.24 / maxf(s_lum, 0.04))
	sk_col.a = 1.0

	var baked := Image.create(OUT_SZ, OUT_SZ, false, Image.FORMAT_RGBA8)
	var guide := Image.create(OUT_SZ, OUT_SZ, false, Image.FORMAT_RGBA8)

	for py in OUT_SZ:
		var v := (float(py) + 0.5) / float(OUT_SZ)
		var gy := clampf(v * 4.0 - 0.5, 0.0, 2.999)
		var gy0 := int(gy); var gyf := gy - float(gy0)
		for px in OUT_SZ:
			var u := (float(px) + 0.5) / float(OUT_SZ)
			var gx := clampf(u * 4.0 - 0.5, 0.0, 2.999)
			var gx0 := int(gx); var gxf := gx - float(gx0)
			var l00 := grid_l[gy0 * 4 + gx0]
			var l10 := grid_l[gy0 * 4 + gx0 + 1]
			var l01 := grid_l[(gy0 + 1) * 4 + gx0]
			var l11 := grid_l[(gy0 + 1) * 4 + gx0 + 1]
			var loc_l := lerpf(lerpf(l00, l10, gxf), lerpf(l01, l11, gxf), gyf)

			# Crisp facial detail preservation + mild indoor shadow flattening
			var c0 := crop.get_pixel(px, py)
			var cl := crop.get_pixel(maxi(0, px - 1), py)
			var cr := crop.get_pixel(mini(OUT_SZ - 1, px + 1), py)
			var cu := crop.get_pixel(px, maxi(0, py - 1))
			var cd := crop.get_pixel(px, mini(OUT_SZ - 1, py + 1))
			var sm := (c0 * 0.84 + (cl + cr + cu + cd) * 0.04)
			var eq_gain := clampf(lerpf(1.0, avg_lum / maxf(loc_l, 0.18), 0.32), 0.78, 1.28)
			var fc := Color(
				clampf((sm.r * eq_gain - 0.5) * 1.06 + 0.5, 0.0, 1.0),
				clampf((sm.g * eq_gain - 0.5) * 1.06 + 0.5, 0.0, 1.0),
				clampf((sm.b * eq_gain - 0.5) * 1.06 + 0.5, 0.0, 1.0), 1.0)
			fc = fc.lerp(sk_col * clampf((fc.r + fc.g + fc.b) / maxf(sk_col.r + sk_col.g + sk_col.b, 0.2), 0.30, 1.32), 0.07)

			# Feather outer rim cleanly into sk_col so 3D border never shows background pixels
			var rx := (u - 0.5) / 0.45
			var ry := (v - 0.52) / 0.46
			var r2 := rx * rx + ry * ry
			var rim_blend := smoothstep(0.66, 1.02, r2)
			var out_c := fc.lerp(sk_col, rim_blend)
			out_c.r = clampf(out_c.r, 0.0, 1.0); out_c.g = clampf(out_c.g, 0.0, 1.0); out_c.b = clampf(out_c.b, 0.0, 1.0)
			baked.set_pixel(px, py, out_c)

			# Build alignment preview overlay (darkened outside oval + crisp cyan oval + Eye & Mouth crosshairs)
			var gc := fc * (0.38 if r2 > 1.0 else 1.0)
			if absf(r2 - 0.96) < 0.065:
				gc = Color("#7ff0dd")
			elif r2 < 0.90:
				if absf(v - 0.38) < 0.008 and absf(u - 0.5) < 0.30:
					gc = Color("#ffd35a")
				elif absf(v - 0.71) < 0.008 and absf(u - 0.5) < 0.18:
					gc = Color("#ff8a66")
				elif absf(u - 0.5) < 0.006 and v > 0.30 and v < 0.76:
					gc = gc.lerp(Color(0.5, 0.94, 0.87), 0.45)
			gc.a = 1.0
			guide.set_pixel(px, py, gc)

	baked.generate_mipmaps()
	return {
		"baked_img": baked,
		"face_tex": ImageTexture.create_from_image(baked),
		"guide_tex": ImageTexture.create_from_image(guide),
		"skin_col": sk_col,
	}

static func can_use_native_camera() -> bool:
	if OS.has_feature("web"):
		return true
	if OS.has_feature("android"):
		return Engine.has_singleton("WavemakerCamera")
	return false

static func trigger_capture(use_camera: bool) -> bool:
	if OS.has_feature("android") and Engine.has_singleton("WavemakerCamera"):
		var plug := Engine.get_singleton("WavemakerCamera")
		var dst := ProjectSettings.globalize_path(RAW_PATH)
		_waiting = true
		if use_camera:
			plug.call("captureSelfie", dst)
		else:
			plug.call("pickPhoto", dst)
		return true
	if OS.has_feature("web"):
		_ensure_web_hook()
		_waiting = true
		var cap_attr := "input.setAttribute('capture','user');" if use_camera else "input.removeAttribute('capture');"
		JavaScriptBridge.eval("""
		(function(){
			window._wmFaceStatus = '';
			var input = document.getElementById('_wmFaceInput');
			%s
			input.value = '';
			input.click();
		})();
		""" % cap_attr)
		return true
	return false

static func _ensure_web_hook() -> void:
	if _web_hooked or not OS.has_feature("web"):
		return
	_web_hooked = true
	JavaScriptBridge.eval("""
	(function(){
		if (document.getElementById('_wmFaceInput')) return;
		var inp = document.createElement('input');
		inp.type = 'file';
		inp.accept = 'image/*';
		inp.id = '_wmFaceInput';
		inp.style.display = 'none';
		inp.onchange = function(e) {
			var f = e.target.files && e.target.files[0];
			if (!f) { window._wmFaceStatus = 'CANCEL'; return; }
			var reader = new FileReader();
			reader.onload = function(ev) {
				var img = new Image();
				img.onload = function() {
					var mx = 512;
					var sc = Math.min(1.0, mx / Math.max(img.width, img.height));
					var cw = Math.max(64, Math.round(img.width * sc));
					var ch = Math.max(64, Math.round(img.height * sc));
					var cv = document.createElement('canvas');
					cv.width = cw; cv.height = ch;
					var ctx = cv.getContext('2d');
					ctx.drawImage(img, 0, 0, cw, ch);
					var durl = cv.toDataURL('image/png');
					window._wmFaceB64 = durl.split(',')[1] || '';
					window._wmFaceStatus = 'OK';
				};
				img.src = ev.target.result;
			};
			reader.readAsDataURL(f);
		};
		document.body.appendChild(inp);
	})();
	""")

## Checks sentinel flag written by native Android plugin (survives Activity recreation after returning from portrait Camera app).
static func consume_pending_flag() -> Image:
	if FileAccess.file_exists(FLAG_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(FLAG_PATH))
		_waiting = false
		return load_raw_image()
	return null

## Polls async Android / Web capture completion. Returns loaded raw Image when ready, or null.
static func poll_capture() -> Image:
	var flagged := consume_pending_flag()
	if flagged != null:
		return flagged
	if not _waiting:
		return null
	if OS.has_feature("android") and Engine.has_singleton("WavemakerCamera"):
		var plug := Engine.get_singleton("WavemakerCamera")
		var res := str(plug.call("pollResult"))
		if res == "":
			return null
		_waiting = false
		if res == "OK":
			if FileAccess.file_exists(FLAG_PATH):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(FLAG_PATH))
			return load_raw_image()
		return null
	if OS.has_feature("web"):
		var st := str(JavaScriptBridge.eval("window._wmFaceStatus || ''"))
		if st == "":
			return null
		_waiting = false
		JavaScriptBridge.eval("window._wmFaceStatus = '';")
		if st == "OK":
			var b64 := str(JavaScriptBridge.eval("window._wmFaceB64 || ''"))
			JavaScriptBridge.eval("window._wmFaceB64 = '';")
			if b64 != "":
				var raw_b := Marshalls.base64_to_raw(b64)
				var img := Image.new()
				if img.load_png_from_buffer(raw_b) == OK and not img.is_empty():
					return store_raw_image(img)
		return null
	_waiting = false
	return null
