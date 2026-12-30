extends Node2D
## Procedural shinobi renderer.
##
## A character is described by a "look" dictionary (see looks.gd) and an
## animation pose. Poses are plain dictionaries of joint angles that are
## blended over time, so every transition is smooth. Everything is drawn with
## outlined vector shapes, which keeps the art crisp at any resolution and
## lets afterimages reuse the exact same drawing code.

const Looks = preload("res://scripts/render/looks.gd")

const INK := Color("140c1c")
const THIGH := 23.0
const SHIN := 23.0
const UPPER := 17.0
const FORE := 16.0
const TORSO := 31.0
const NECK := 20.0
const HEAD_R := 15.5
const HIP_Y := -46.0
const LEG_W := 12.0
const ARM_W := 9.0
const BLEND := 18.0

## Joint angles: 0 points straight down, +PI/2 points forward.
## l1/l2 thigh, k1/k2 knee bend, a1/a2 upper arm, e1/e2 elbow bend.
const POSES := {
	"idle": {"l1": 0.28, "k1": 0.4, "l2": -0.22, "k2": 0.35, "a1": 0.5, "e1": 1.15, "a2": 0.15, "e2": 1.3, "crouch": 4.0, "lean": 0.06},
	"jump": {"l1": 0.95, "k1": 1.6, "l2": -0.15, "k2": 0.9, "a1": -0.9, "e1": 0.6, "a2": -1.7, "e2": 0.3, "crouch": 0.0, "lean": 0.12},
	"fall": {"l1": 0.45, "k1": 0.6, "l2": -0.3, "k2": 0.45, "a1": -2.3, "e1": 0.4, "a2": -2.0, "e2": 0.3, "crouch": 0.0, "lean": 0.02},
	"atk0": {"l1": 0.55, "k1": 0.25, "l2": -0.5, "k2": 0.2, "a1": 1.58, "e1": 0.0, "a2": -0.3, "e2": 1.4, "crouch": 5.0, "lean": 0.22},
	"atk1": {"l1": 0.45, "k1": 0.3, "l2": -0.48, "k2": 0.2, "a1": 2.35, "e1": -0.25, "a2": 0.1, "e2": 1.2, "crouch": 3.0, "lean": 0.06},
	"atk2": {"l1": 1.62, "k1": 0.05, "l2": -0.12, "k2": 0.1, "a1": -0.6, "e1": 0.8, "a2": -1.0, "e2": 0.4, "crouch": 0.0, "lean": -0.28},
	"throw": {"l1": 0.42, "k1": 0.3, "l2": -0.42, "k2": 0.3, "a1": 1.45, "e1": -0.1, "a2": -0.9, "e2": 0.5, "crouch": 3.0, "lean": 0.16},
	"charge": {"l1": 0.55, "k1": 0.95, "l2": -0.55, "k2": 0.95, "a1": 0.75, "e1": 1.0, "a2": 0.65, "e2": 1.1, "crouch": 8.0, "lean": 0.1},
	"hurt": {"l1": 0.3, "k1": 0.3, "l2": -0.5, "k2": 0.25, "a1": -0.8, "e1": 0.5, "a2": -1.6, "e2": 0.3, "crouch": 0.0, "lean": -0.38},
	"windup": {"l1": 0.48, "k1": 0.4, "l2": -0.42, "k2": 0.3, "a1": -2.75, "e1": 0.3, "a2": 0.5, "e2": 1.0, "crouch": 4.0, "lean": -0.14},
	"slamup": {"l1": 0.4, "k1": 0.4, "l2": -0.4, "k2": 0.4, "a1": -3.0, "e1": 0.2, "a2": -2.8, "e2": 0.2, "crouch": 2.0, "lean": -0.2},
	"cast": {"l1": 0.5, "k1": 0.6, "l2": -0.5, "k2": 0.6, "a1": 0.8, "e1": 1.0, "a2": 0.7, "e2": 1.1, "crouch": 5.0, "lean": 0.05},
	"dash": {"l1": 0.9, "k1": 0.3, "l2": -0.9, "k2": 0.6, "a1": 1.5, "e1": 0.05, "a2": -1.4, "e2": 0.1, "crouch": 6.0, "lean": 0.42},
	"guard": {"l1": 0.5, "k1": 0.5, "l2": -0.45, "k2": 0.4, "a1": 1.1, "e1": 0.5, "a2": 0.3, "e2": 1.2, "crouch": 7.0, "lean": 0.12},
	"stagger": {"l1": 0.35, "k1": 0.8, "l2": -0.4, "k2": 0.7, "a1": -0.5, "e1": 0.4, "a2": -1.2, "e2": 0.5, "crouch": 12.0, "lean": -0.2},
	"fuse": {"l1": 0.5, "k1": 0.9, "l2": -0.5, "k2": 0.9, "a1": 2.6, "e1": 0.6, "a2": 2.4, "e2": 0.6, "crouch": 10.0, "lean": 0.2},
	"hover": {"l1": 0.15, "k1": 0.5, "l2": -0.05, "k2": 0.35, "a1": 0.9, "e1": 0.9, "a2": 0.6, "e2": 1.0, "crouch": 0.0, "lean": 0.02},
	"breath": {"l1": 0.6, "k1": 0.5, "l2": -0.5, "k2": 0.4, "a1": 1.35, "e1": 0.2, "a2": 1.1, "e2": 0.3, "crouch": 10.0, "lean": 0.35},
	"heavy_wind": {"l1": 0.35, "k1": 0.5, "l2": -0.45, "k2": 0.5, "a1": -2.9, "e1": 0.5, "a2": 0.4, "e2": 1.0, "crouch": 6.0, "lean": -0.24},
	"heavy": {"l1": 0.9, "k1": 0.5, "l2": -0.7, "k2": 0.2, "a1": 1.15, "e1": -0.2, "a2": -1.0, "e2": 0.6, "crouch": 9.0, "lean": 0.4},
	"dive": {"l1": 0.5, "k1": 1.3, "l2": -0.2, "k2": 1.2, "a1": 0.35, "e1": 0.1, "a2": -2.6, "e2": 0.3, "crouch": 0.0, "lean": 0.3},
}
const ATTACK_POSES: Array = ["atk0", "atk1", "atk2", "windup", "slamup", "throw", "dash", "breath", "heavy_wind", "heavy", "dive"]

var look: Dictionary = {}
var pose := "idle"
var face := 1
var flash := 0.0
var speed := 0.0
var eye_glow := 0.0
var outline_col := INK
var weapon_shown := true
var shield_up := false
var dead_rot := 0.0
var squash := Vector2.ONE
var ground_y := 0.0
var has_shadow := true

var _p := {}
var _t := 0.0
var _run_ph := 0.0
var _scarf := PackedVector2Array()
var _scarf_prev := PackedVector2Array()
var _pony := PackedVector2Array()
var _pony_prev := PackedVector2Array()


func _ready() -> void:
	if look.is_empty():
		look = Looks.hero()
	if _p.is_empty():
		_p = POSES["idle"].duplicate()


func setup(new_look: Dictionary) -> void:
	look = new_look
	_p = POSES["idle"].duplicate()
	_scarf = PackedVector2Array()
	_scarf_prev = PackedVector2Array()
	_pony = PackedVector2Array()
	_pony_prev = PackedVector2Array()


## Teleports (decoy swap, blinks) should not drag the cloth across the map.
func reset_cloth() -> void:
	_scarf = PackedVector2Array()
	_pony = PackedVector2Array()


func hand_global() -> Vector2:
	var sh := _skeleton()
	return to_global(Vector2((sh.x + 20.0) * face, sh.y + 4.0))


func _skeleton() -> Vector2:
	var lean: float = _p["lean"]
	var hip := Vector2(0.0, HIP_Y + float(_p["crouch"]))
	return hip + Vector2(sin(lean), -cos(lean)) * TORSO


func _process(dt: float) -> void:
	_t += dt
	_run_ph += absf(speed) * dt * 0.036
	var tgt := _target_pose()
	var rate := 30.0 if pose.begins_with("atk") or pose == "dash" or pose == "throw" else BLEND
	var k := 1.0 - exp(-rate * dt)
	for key in tgt.keys():
		_p[key] = lerpf(_p[key], tgt[key], k)
	_update_cloth(dt)
	queue_redraw()


func _target_pose() -> Dictionary:
	if pose == "run":
		var sw := sin(_run_ph)
		var d: Dictionary = POSES["idle"].duplicate()
		d["l1"] = sw * 0.95
		d["l2"] = -sw * 0.95
		d["k1"] = maxf(0.0, -sw) * 1.3 + 0.25
		d["k2"] = maxf(0.0, sw) * 1.3 + 0.25
		d["crouch"] = 2.0
		if bool(look.get("ninja_run", false)):
			d["lean"] = 0.42
			d["a1"] = -1.35 + sw * 0.08
			d["e1"] = 0.12
			d["a2"] = -1.55 - sw * 0.08
			d["e2"] = 0.1
		else:
			d["lean"] = 0.2
			d["a1"] = -sw * 0.9
			d["e1"] = 1.0
			d["a2"] = sw * 0.9
			d["e2"] = 1.0
		return d
	return POSES.get(pose, POSES["idle"])


func _update_cloth(dt: float) -> void:
	var sh := _skeleton()
	var wind := Vector2(-face * 760.0 + sin(_t * 5.3) * 160.0, cos(_t * 4.1) * 120.0 - 40.0)
	if look.has("scarf"):
		var anchor := to_global(Vector2(sh.x - 7.0, sh.y - 1.0))
		if _scarf.is_empty() or _scarf[0].distance_to(anchor) > 220.0:
			_scarf = _hanging(anchor, 11, 10.0, -face)
			_scarf_prev = _scarf.duplicate()
		_chain(_scarf, _scarf_prev, anchor, 10.0, dt, 190.0, wind, 420.0)
	if String(look.get("hair_style", "")) == "pony":
		var panchor := to_global(Vector2(sh.x - 13.0, sh.y - 28.0))
		if _pony.is_empty() or _pony[0].distance_to(panchor) > 220.0:
			_pony = _hanging(panchor, 5, 7.0, -face)
			_pony_prev = _pony.duplicate()
		_chain(_pony, _pony_prev, panchor, 7.0, dt, 380.0, wind * 0.45, 120.0)


static func _hanging(anchor: Vector2, n: int, seg: float, dir: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		pts.append(anchor + Vector2(dir * seg * 0.95, seg * 0.25) * i)
	return pts


static func _chain(pts: PackedVector2Array, prev: PackedVector2Array, anchor: Vector2, seg: float, dt: float, grav: float, wind: Vector2, flutter := 0.0) -> void:
	var n := pts.size()
	if n < 2:
		return
	var step := minf(dt, 0.033)
	var phase := Time.get_ticks_msec() * 0.001
	pts[0] = anchor
	for i in range(1, n):
		var cur := pts[i]
		var vel := (cur - prev[i]) * 0.94
		prev[i] = cur
		var force := Vector2(0.0, grav + sin(phase * 9.0 - i * 0.9) * flutter * float(i) / float(n))
		pts[i] = cur + vel + (force + wind) * step * step
	for it in 3:
		for i in range(1, n):
			var d := pts[i] - pts[i - 1]
			var l := d.length()
			if l > 0.001:
				pts[i] = pts[i - 1] + d / l * seg


func _local(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(to_local(p))
	return out


func snapshot() -> Dictionary:
	return {
		"look": look,
		"p": _p.duplicate(),
		"face": face,
		"bob": _bob(),
		"time": _t,
		"weapon": String(look.get("weapon", "")) if weapon_shown else "",
		"weapon_ang": _weapon_angle(),
		"scarf": _local(_scarf),
		"pony": _local(_pony),
		"shield_up": shield_up,
		"eye_glow": eye_glow,
		"dead_rot": dead_rot,
	}


func _bob() -> float:
	if pose == "run":
		return -absf(cos(_run_ph)) * 3.0
	if pose == "idle":
		return sin(_t * 3.2) * 1.5
	if pose == "hover":
		return sin(_t * 2.4) * 4.0 - 6.0
	return 0.0


func _weapon_angle() -> float:
	var forearm: float = float(_p["a1"]) + float(_p["e1"])
	if pose in ATTACK_POSES or pose == "recover":
		return forearm
	var rest: float = {"katana": -2.55, "blade": -2.4, "club": 0.2, "sickle": 0.5, "spear": 0.55, "kunai": 0.0, "greatsword": -2.5, "axe": -2.3, "twin": 0.4}.get(String(look.get("weapon", "")), 0.5)
	return forearm + rest


func _draw() -> void:
	if has_shadow:
		var sy := (ground_y - global_position.y) / maxf(scale.y, 0.01)
		var k := clampf(1.0 - (-sy) / 420.0, 0.3, 1.0)
		var bulk: float = look.get("bulk", 1.0)
		draw_set_transform(Vector2(0.0, sy), 0.0, Vector2(1.0, 0.26))
		draw_circle(Vector2.ZERO, 25.0 * k * bulk, Color(0.0, 0.0, 0.0, 0.30 * k))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var st := snapshot()
	st["flash"] = flash
	st["outline"] = outline_col
	var oc: Color = outline_col
	if look.has("scarf") and _scarf.size() > 1:
		_ribbon(self, _local(_scarf), 11.0, 4.5, _f(look["scarf"], flash), _f(look["scarf_dark"], flash), _f(oc, flash * 0.5))
	if String(look.get("hair_style", "")) == "pony" and _pony.size() > 1:
		_ribbon(self, _local(_pony), 9.0, 2.5, _f(look["hair"], flash), _f(look["hair_dark"], flash), _f(oc, flash * 0.5))
	draw_set_transform(Vector2(0.0, -6.0 * dead_rot), -1.45 * dead_rot * face, Vector2(face * squash.x, squash.y))
	draw_ninja(self, st)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ---------------------------------------------------------------------------
# static drawing
# ---------------------------------------------------------------------------
static func _f(c: Color, fl: float) -> Color:
	return c.lerp(Color.WHITE, fl) if fl > 0.0 else c


static func _sh(c: Color) -> Color:
	return c.darkened(0.26)


static func _poly(ci: CanvasItem, pts: PackedVector2Array, col: Color, oc: Color, w := 2.0) -> void:
	if pts.size() < 3 or Geometry2D.triangulate_polygon(pts).is_empty():
		return
	ci.draw_colored_polygon(pts, col)
	var closed := pts.duplicate()
	closed.append(pts[0])
	ci.draw_polyline(closed, oc, w, true)


## Antialiasing only the larger circles keeps the triangle count per
## character low; the small joints sit on thick ink outlines anyway.
static func _circle(ci: CanvasItem, c: Vector2, r: float, col: Color, oc: Color, w := 2.0) -> void:
	var aa := r >= 9.0
	ci.draw_circle(c, r + w * 0.5, oc, true, -1.0, aa)
	ci.draw_circle(c, r, col, true, -1.0, aa)


static func _limb(ci: CanvasItem, a: Vector2, ang1: float, ang2: float, l1: float, l2: float, w: float, col: Color, oc: Color, flare := 0.0) -> Vector2:
	var k := a + Vector2(sin(ang1), cos(ang1)) * l1
	var e := k + Vector2(sin(ang2), cos(ang2)) * l2
	var pts := PackedVector2Array([a, k, e])
	ci.draw_polyline(pts, oc, w + 3.0, true)
	ci.draw_circle(k, (w + 3.0) * 0.5, oc)
	ci.draw_polyline(pts, col, w, true)
	ci.draw_circle(k, w * 0.5, col)
	if flare > 0.0:
		var d := (e - k).normalized()
		var n := Vector2(-d.y, d.x)
		_poly(ci, PackedVector2Array([k - n * w * 0.5, e - n * w * flare, e + n * w * flare, k + n * w * 0.5]), col, oc)
	return e


static func _ribbon(ci: CanvasItem, pts: PackedVector2Array, w0: float, w1: float, col: Color, col_dark: Color, oc: Color) -> void:
	var n := pts.size()
	if n < 2:
		return
	for i in range(n - 1):
		var w := lerpf(w0, w1, float(i) / float(n - 1))
		ci.draw_line(pts[i], pts[i + 1], oc, w + 3.0, true)
		ci.draw_circle(pts[i + 1], (w + 3.0) * 0.5, oc)
	for i in range(n - 1):
		var w := lerpf(w0, w1, float(i) / float(n - 1))
		var c := col if i % 2 == 0 else col_dark
		ci.draw_line(pts[i], pts[i + 1], c, w, true)
		ci.draw_circle(pts[i + 1], w * 0.5, c)


static func draw_ninja(ci: CanvasItem, st: Dictionary) -> void:
	var L: Dictionary = st["look"]
	var p: Dictionary = st["p"]
	var bulk: float = L.get("bulk", 1.0)
	var fl: float = st.get("flash", 0.0)
	var oc := _f(st.get("outline", INK), fl * 0.6)
	var t: float = st.get("time", 0.0)
	var lean: float = p["lean"]
	var hip := Vector2(0.0, HIP_Y + float(p["crouch"]) + float(st.get("bob", 0.0)))
	var axis := Vector2(sin(lean), -cos(lean))
	var nrm := Vector2(-axis.y, axis.x)
	var sh := hip + axis * TORSO
	var hd := sh + axis * NECK
	var lw := LEG_W * bulk
	var aw := ARM_W * bulk
	var skin := _f(L["skin"], fl)
	var body := _f(L["body"], fl)
	var top := _f(L.get("top", L["body"]), fl)
	var pants := _f(L["pants"], fl)
	var shoe := _f(L["shoe"], fl)
	var hair := _f(L.get("hair", Color("222222")), fl)
	var hair_d := _f(L.get("hair_dark", L.get("hair", Color("222222"))), fl)
	var style: String = L.get("hair_style", "short")
	var gear: String = L.get("headgear", "")
	var sleeve_flare := 1.25 if String(L.get("sleeves", "")) == "wide" else 0.0

	# --- cloak (behind everything) ---
	if L.has("cloak"):
		var w1 := sin(t * 7.0) * 3.0
		var w2 := cos(t * 5.3) * 3.0
		var cpts := PackedVector2Array([
			sh + Vector2(-10.0, -5.0), sh + Vector2(10.0, -5.0),
			Vector2(17.0 + lean * 8.0, -22.0), Vector2(19.0 + w1, -7.0),
			Vector2(6.0 + w2, -11.0), Vector2(-6.0 + w1, -6.0), Vector2(-20.0 - w2, -8.0),
			Vector2(-17.0, -26.0),
		])
		_poly(ci, cpts, _f(L["cloak"], fl), oc)
		ci.draw_polyline(PackedVector2Array([cpts[3], cpts[4], cpts[5], cpts[6]]), _f(L.get("cloak_trim", L["cloak"]), fl), 2.5, true)

	# --- backpack (bomber) ---
	if L.has("pack"):
		_poly(ci, PackedVector2Array([sh + Vector2(-19.0, -4.0), sh + Vector2(-7.0, -6.0), sh + Vector2(-7.0, 22.0), sh + Vector2(-19.0, 20.0)]), _f(L["pack"], fl), oc)
		var spark := sh + Vector2(-14.0, -9.0)
		ci.draw_line(sh + Vector2(-14.0, -4.0), spark, oc, 2.5, true)
		ci.draw_circle(spark, 3.0 + sin(t * 40.0) * 1.5, _f(Color("ffb13b"), fl), true, -1.0, true)
		ci.draw_circle(spark, 1.5, _f(Color("fff3c2"), fl), true, -1.0, true)

	# --- back limbs ---
	var hand_b := _limb(ci, sh + Vector2(-2.0, 3.0), p["a2"], float(p["a2"]) + float(p["e2"]), UPPER, FORE, aw, _sh(top), oc, sleeve_flare)
	_circle(ci, hand_b, aw * 0.58, _sh(skin), oc)
	var foot_b := _limb(ci, hip + Vector2(-2.0, 0.0), p["l2"], float(p["l2"]) - float(p["k2"]), THIGH, SHIN, lw, _sh(pants), oc)
	_circle(ci, foot_b + Vector2(3.0, 0.0), lw * 0.62, _sh(shoe), oc)

	# --- shield carried on the back ---
	if bool(L.get("shield", false)) and not bool(st.get("shield_up", false)):
		_shield(ci, Vector2(-15.0, -52.0), fl, oc)

	# --- torso ---
	var hw := 9.0 * bulk
	var sw := 12.0 * bulk
	_poly(ci, PackedVector2Array([hip - nrm * hw, sh - nrm * sw + axis * 2.0, sh + nrm * sw + axis * 2.0, hip + nrm * hw]), body, oc)
	if top != body:
		var m := hip.lerp(sh, 0.42)
		var mh := lerpf(hw, sw, 0.42)
		_poly(ci, PackedVector2Array([m - nrm * mh, sh - nrm * sw + axis * 2.0, sh + nrm * sw + axis * 2.0, m + nrm * mh]), top, oc)
		ci.draw_line(sh + axis * 1.0 + nrm * 2.0, m + nrm * mh * 0.3, _f(L.get("trim", L.get("top", L["body"])), fl), 2.0, true)
	if L.has("sash"):
		ci.draw_line(hip - nrm * hw + axis * 3.0, hip + nrm * hw + axis * 3.0, _f(L["sash"], fl), 4.0 * bulk, true)

	# --- front leg ---
	var foot_f := _limb(ci, hip + Vector2(2.0, 0.0), p["l1"], float(p["l1"]) - float(p["k1"]), THIGH, SHIN, lw, pants, oc)
	_circle(ci, foot_f + Vector2(3.0, 0.0), lw * 0.62, shoe, oc)

	# --- neck ---
	ci.draw_line(sh, hd, skin if not L.has("mask") else _f(L["mask"], fl), 6.0, true)

	# --- hair behind the head ---
	var r := HEAD_R
	if style == "long":
		var sway := sin(t * 4.0) * 2.0
		_poly(ci, PackedVector2Array([hd + Vector2(-r, -4.0), hd + Vector2(4.0, -r), hd + Vector2(-2.0, 6.0), hd + Vector2(-6.0 + sway, 30.0), hd + Vector2(-15.0 + sway, 26.0), hd + Vector2(-r - 3.0, 4.0)]), hair, oc)
	elif style == "hood":
		_circle(ci, hd + Vector2(-2.0, -1.0), r + 3.0, _f(L.get("hood", L["body"]), fl), oc)

	# --- head ---
	var face_col := skin
	if gear == "oni" and L.has("mask"):
		face_col = _f(L["mask"], fl)
	_circle(ci, hd, r, face_col, oc)
	if L.has("mask") and gear != "oni" and gear != "beak":
		var mp := PackedVector2Array()
		for i in range(13):
			var a := deg_to_rad(-12.0 + i * 17.0)
			mp.append(hd + Vector2(cos(a), sin(a)) * r)
		_poly(ci, mp, _f(L["mask"], fl), oc)

	# --- eye ---
	var eye := _f(L.get("eye", Color("222222")), fl)
	var glow: float = st.get("eye_glow", 0.0)
	if glow > 0.0:
		ci.draw_circle(hd + Vector2(5.0, -2.3), 9.5, Color(eye.r, eye.g, eye.b, 0.25 * glow))
		ci.draw_circle(hd + Vector2(5.0, -2.3), 5.5, Color(eye.r, eye.g, eye.b, 0.4 * glow))
	ci.draw_rect(Rect2(hd.x + 2.5, hd.y - 5.5, 5.0, 6.5), eye)
	ci.draw_rect(Rect2(hd.x + 5.3, hd.y - 4.8, 1.8, 2.2), Color(1.0, 1.0, 1.0, 0.9))
	if gear != "oni" and gear != "goggles":
		ci.draw_line(hd + Vector2(1.5, -8.6), hd + Vector2(9.5, -6.2), hair_d, 1.8, true)

	# --- hair in front ---
	_hair(ci, hd, r, style, hair, hair_d, oc, t, _f(L.get("hood", L.get("hair", Color("222222"))), fl))

	# --- headgear ---
	_headgear(ci, hd, r, gear, L, fl, oc, t)

	# --- shield in front ---
	if bool(L.get("shield", false)) and bool(st.get("shield_up", false)):
		_shield(ci, Vector2(17.0, -52.0), fl, oc)

	# --- off-hand blade (twin blades) ---
	if String(L.get("weapon", "")) == "twin" and String(st.get("weapon", "")) != "":
		_weapon(ci, hand_b, float(p["a2"]) + float(p["e2"]), "blade", fl, oc)

	# --- front arm, weapon and hand ---
	var weapon: String = st.get("weapon", "")
	var forearm := float(p["a1"]) + float(p["e1"])
	var hand_f := sh + Vector2(2.0, 3.0) + Vector2(sin(float(p["a1"])), cos(float(p["a1"]))) * UPPER + Vector2(sin(forearm), cos(forearm)) * FORE
	if weapon != "":
		_weapon(ci, hand_f, float(st.get("weapon_ang", forearm)), weapon, fl, oc)
	_limb(ci, sh + Vector2(2.0, 3.0), p["a1"], forearm, UPPER, FORE, aw, top, oc, sleeve_flare)
	_circle(ci, hand_f, aw * 0.58, skin, oc)


static func _hair(ci: CanvasItem, hd: Vector2, r: float, style: String, hair: Color, hair_d: Color, oc: Color, t: float, hood: Color) -> void:
	match style:
		"pony":
			var pts := PackedVector2Array()
			for i in range(9):
				var a := deg_to_rad(165.0 + i * 20.0)
				pts.append(hd + Vector2(cos(a), sin(a)) * (r + 1.5))
			pts.append_array(PackedVector2Array([hd + Vector2(9.0, -3.0), hd + Vector2(6.0, -8.0), hd + Vector2(2.0, -3.5), hd + Vector2(-2.0, -8.0), hd + Vector2(-6.0, -2.0), hd + Vector2(-12.0, 4.0)]))
			_poly(ci, pts, hair, oc)
			ci.draw_line(hd + Vector2(-12.5, -7.0), hd + Vector2(-10.0, 1.0), _f(Color("e23b4e"), 0.0), 3.0, true)
		"spiky":
			var sp := PackedVector2Array([hd + Vector2(-9.0, 5.0)])
			for i in range(8):
				var a := 3.0 + i * 0.35
				var rr := (21.0 if i < 3 else 18.0) - i * 0.5
				var wv := sin(t * 9.0 + i) * 1.2
				sp.append(hd + Vector2(cos(a) * (rr + wv), -2.0 + sin(a) * (rr + wv)))
				var a2 := a + 0.17
				sp.append(hd + Vector2(cos(a2) * 10.0, -2.0 + sin(a2) * 10.0))
			sp.append(hd + Vector2(12.0, -3.0))
			sp.append(hd + Vector2(6.0, -6.0))
			_poly(ci, sp, hair, oc)
		"short":
			var sh_pts := PackedVector2Array()
			for i in range(7):
				var a := deg_to_rad(160.0 + i * 28.0)
				sh_pts.append(hd + Vector2(cos(a), sin(a)) * (r + 1.2))
			sh_pts.append_array(PackedVector2Array([hd + Vector2(4.0, -6.0), hd + Vector2(-9.0, 3.0)]))
			_poly(ci, sh_pts, hair, oc)
		"long":
			var lp := PackedVector2Array()
			for i in range(7):
				var a := deg_to_rad(170.0 + i * 26.0)
				lp.append(hd + Vector2(cos(a), sin(a)) * (r + 1.5))
			lp.append_array(PackedVector2Array([hd + Vector2(10.0, -6.0), hd + Vector2(7.0, -2.0), hd + Vector2(3.0, -8.0), hd + Vector2(-8.0, 4.0)]))
			_poly(ci, lp, hair, oc)
		"mane":
			var mp := PackedVector2Array([hd + Vector2(-10.0, 8.0)])
			for i in range(7):
				var a := 2.6 + i * 0.42
				var wv := sin(t * 6.0 + i * 1.3) * 2.0
				mp.append(hd + Vector2(cos(a) * (27.0 + wv), -1.0 + sin(a) * (25.0 + wv)))
				mp.append(hd + Vector2(cos(a + 0.2) * 12.0, -1.0 + sin(a + 0.2) * 12.0))
			mp.append(hd + Vector2(10.0, -5.0))
			_poly(ci, mp, hair, oc)
		"hood":
			var hp := PackedVector2Array()
			for i in range(8):
				var a := deg_to_rad(150.0 + i * 26.0)
				hp.append(hd + Vector2(cos(a), sin(a)) * (r + 2.5))
			hp.append_array(PackedVector2Array([hd + Vector2(9.0, -5.0), hd + Vector2(2.0, -9.0), hd + Vector2(-9.0, 5.0)]))
			_poly(ci, hp, hood, oc)


static func _headgear(ci: CanvasItem, hd: Vector2, r: float, gear: String, L: Dictionary, fl: float, oc: Color, t: float) -> void:
	match gear:
		"kasa":
			var hat := _f(L.get("hat", Color("d9b56c")), fl)
			var hat_d := _f(L.get("hat_dark", Color("9a7a3e")), fl)
			_poly(ci, PackedVector2Array([hd + Vector2(-23.0, -4.0), hd + Vector2(1.0, -23.0), hd + Vector2(24.0, -4.0)]), hat, oc)
			ci.draw_line(hd + Vector2(-12.0, -7.5), hd + Vector2(13.0, -7.5), hat_d, 1.6, true)
			ci.draw_line(hd + Vector2(-5.0, -14.0), hd + Vector2(6.0, -14.0), hat_d, 1.6, true)
		"oni":
			var horn := _f(L.get("horn", Color("f1e3c4")), fl)
			_poly(ci, PackedVector2Array([hd + Vector2(-8.0, -11.0), hd + Vector2(-5.0, -27.0), hd + Vector2(0.0, -13.0)]), horn, oc)
			_poly(ci, PackedVector2Array([hd + Vector2(2.0, -13.0), hd + Vector2(9.0, -26.0), hd + Vector2(11.0, -10.0)]), horn, oc)
			ci.draw_line(hd + Vector2(1.0, -9.0), hd + Vector2(10.5, -6.0), oc, 2.4, true)
			_poly(ci, PackedVector2Array([hd + Vector2(3.0, 4.0), hd + Vector2(5.0, -1.0), hd + Vector2(7.0, 4.0)]), _f(Color("ffffff"), fl), oc, 1.2)
			ci.draw_line(hd + Vector2(1.0, 6.0), hd + Vector2(10.0, 5.0), oc, 2.0, true)
		"helmet":
			var hm := _f(L.get("helmet", Color("aab8cf")), fl)
			var hm_d := _f(L.get("helmet_dark", Color("6a7890")), fl)
			var cp := PackedVector2Array()
			for i in range(9):
				var a := deg_to_rad(172.0 + i * 22.0)
				cp.append(hd + Vector2(cos(a), sin(a)) * (r + 2.5))
			cp.append_array(PackedVector2Array([hd + Vector2(13.0, -1.0), hd + Vector2(-12.0, 9.0)]))
			_poly(ci, cp, hm, oc)
			ci.draw_line(hd + Vector2(-13.0, 2.0), hd + Vector2(13.0, -1.5), hm_d, 2.0, true)
			_poly(ci, PackedVector2Array([hd + Vector2(-4.0, -15.0), hd + Vector2(2.0, -27.0), hd + Vector2(6.0, -15.0)]), _f(Color("ffd23a"), fl), oc, 1.5)
		"beak":
			var bone := _f(Color("e8dcc0"), fl)
			_poly(ci, PackedVector2Array([hd + Vector2(6.0, -7.0), hd + Vector2(30.0, 3.0), hd + Vector2(6.0, 8.0)]), bone, oc)
			ci.draw_line(hd + Vector2(8.0, 1.0), hd + Vector2(27.0, 3.0), oc, 1.4, true)
		"goggles":
			var band := _f(Color("2a2422"), fl)
			ci.draw_line(hd + Vector2(-r, -3.0), hd + Vector2(r, -3.0), band, 5.0, true)
			ci.draw_circle(hd + Vector2(6.0, -3.0), 5.5, oc, true, -1.0, true)
			ci.draw_circle(hd + Vector2(6.0, -3.0), 4.2, _f(Color("6fe3ff"), fl), true, -1.0, true)
			ci.draw_circle(hd + Vector2(7.2, -4.2), 1.4, Color(1, 1, 1, 0.9), true, -1.0, true)
		"band":
			var bc := _f(L.get("band", Color("22304a")), fl)
			ci.draw_line(hd + Vector2(-r, -6.5), hd + Vector2(r + 1.0, -6.5), bc, 5.0, true)
			ci.draw_rect(Rect2(hd.x + 2.0, hd.y - 10.0, 9.0, 7.0), _f(L.get("plate", Color("cfd8e2")), fl))
			ci.draw_rect(Rect2(hd.x + 2.0, hd.y - 10.0, 9.0, 7.0), oc, false, 1.2)
			var wv := sin(t * 9.0) * 2.5
			ci.draw_line(hd + Vector2(-r, -6.5), hd + Vector2(-r - 12.0, -4.0 + wv), bc, 2.5, true)
			ci.draw_line(hd + Vector2(-r, -5.5), hd + Vector2(-r - 10.0, 1.0 - wv), bc, 2.5, true)


static func _shield(ci: CanvasItem, c: Vector2, fl: float, oc: Color) -> void:
	var wood := _f(Color("7a4a26"), fl)
	var rim := _f(Color("b8c4d4"), fl)
	var pts := PackedVector2Array([c + Vector2(-7.0, -34.0), c + Vector2(7.0, -30.0), c + Vector2(9.0, 0.0), c + Vector2(7.0, 30.0), c + Vector2(-7.0, 34.0)])
	_poly(ci, pts, wood, rim, 3.0)
	ci.draw_line(c + Vector2(0.0, -29.0), c + Vector2(0.0, 29.0), rim, 2.0, true)
	ci.draw_circle(c, 6.0, rim, true, -1.0, true)
	ci.draw_circle(c, 3.0, _f(Color("5a6470"), fl), true, -1.0, true)


static func _weapon(ci: CanvasItem, hand: Vector2, ang: float, kind: String, fl: float, oc: Color) -> void:
	var d := Vector2(sin(ang), cos(ang))
	var n := Vector2(-d.y, d.x)
	var steel := _f(Color("dfe6ee"), fl)
	var dark := _f(Color("2a2a33"), fl)
	match kind:
		"kunai":
			ci.draw_line(hand - d * 3.0, hand + d * 5.0, dark, 3.0, true)
			_poly(ci, PackedVector2Array([hand + d * 5.0 - n * 3.5, hand + d * 17.0, hand + d * 5.0 + n * 3.5]), steel, oc, 1.5)
		"blade":
			ci.draw_line(hand - d * 2.0, hand + d * 7.0, dark, 4.0, true)
			ci.draw_line(hand + d * 7.0, hand + d * 27.0, oc, 5.5, true)
			ci.draw_line(hand + d * 7.0, hand + d * 27.0, steel, 3.2, true)
		"katana":
			ci.draw_line(hand - d * 4.0, hand + d * 9.0, dark, 4.0, true)
			ci.draw_line(hand + d * 9.0 - n * 4.0, hand + d * 9.0 + n * 4.0, _f(Color("c9a23a"), fl), 2.5, true)
			var b0 := hand + d * 10.0
			var b1 := hand + d * 34.0 + n * 2.5
			var b2 := hand + d * 58.0 + n * 7.0
			ci.draw_polyline(PackedVector2Array([b0, b1, b2]), oc, 5.5, true)
			ci.draw_polyline(PackedVector2Array([b0, b1, b2]), steel, 3.2, true)
		"club":
			var c := hand + d * 44.0
			_poly(ci, PackedVector2Array([hand - n * 3.5, c - n * 8.0, c + n * 8.0, hand + n * 3.5]), _f(Color("5a3a2a"), fl), oc)
			for i in 3:
				var sp := hand + d * (22.0 + i * 9.0)
				ci.draw_circle(sp + n * 6.0, 2.2, steel, true, -1.0, true)
				ci.draw_circle(sp - n * 6.0, 2.2, steel, true, -1.0, true)
		"sickle":
			ci.draw_line(hand - d * 6.0, hand + d * 22.0, oc, 6.0, true)
			ci.draw_line(hand - d * 6.0, hand + d * 22.0, _f(Color("6a4a30"), fl), 3.5, true)
			var tip := hand + d * 22.0
			var curve := PackedVector2Array([tip, tip + d * 6.0 + n * 9.0, tip + d * 2.0 + n * 19.0])
			ci.draw_polyline(curve, oc, 5.0, true)
			ci.draw_polyline(curve, steel, 2.8, true)
		"spear":
			ci.draw_line(hand - d * 26.0, hand + d * 44.0, oc, 5.5, true)
			ci.draw_line(hand - d * 26.0, hand + d * 44.0, _f(Color("7a5636"), fl), 3.2, true)
			_poly(ci, PackedVector2Array([hand + d * 44.0 - n * 4.5, hand + d * 62.0, hand + d * 44.0 + n * 4.5]), steel, oc, 1.5)
		"greatsword":
			ci.draw_line(hand - d * 8.0, hand + d * 12.0, dark, 5.0, true)
			ci.draw_line(hand + d * 12.0 - n * 6.0, hand + d * 12.0 + n * 6.0, _f(Color("c9a23a"), fl), 3.0, true)
			var g0 := hand + d * 13.0
			var g1 := hand + d * 60.0
			var g2 := hand + d * 70.0
			_poly(ci, PackedVector2Array([g0 - n * 5.0, g1 - n * 5.0, g2, g1 + n * 5.0, g0 + n * 5.0]), steel, oc, 1.6)
			ci.draw_line(g0, g1, _f(Color("aab4c4"), fl), 1.4, true)
		"axe":
			ci.draw_line(hand - d * 20.0, hand + d * 58.0, oc, 6.5, true)
			ci.draw_line(hand - d * 20.0, hand + d * 58.0, _f(Color("6a4a30"), fl), 4.0, true)
			var head := hand + d * 50.0
			for sgn in [-1.0, 1.0]:
				_poly(ci, PackedVector2Array([head - d * 9.0 + n * sgn * 3.0, head - d * 15.0 + n * sgn * 22.0, head + d * 15.0 + n * sgn * 22.0, head + d * 9.0 + n * sgn * 3.0]), steel, oc, 1.6)
			ci.draw_circle(head, 3.2, dark)
