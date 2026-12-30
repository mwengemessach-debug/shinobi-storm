extends CanvasLayer
## In-game heads-up display, drawn with the canvas API for a consistent
## comic-book look: skewed bars, ability slots, banners and combo counter.

const UI = preload("res://scripts/ui/ui_kit.gd")

const ABILITIES: Array = [
	{"key": "I", "glyph": "球", "name": "SKILL", "cost": 35.0},
	{"key": "O", "glyph": "影", "name": "CLONES", "cost": 45.0},
	{"key": "H", "glyph": "替", "name": "SWAP", "cost": 15.0},
	{"key": "SHIFT", "glyph": "瞬", "name": "DASH", "cost": 0.0},
	{"key": "Y", "glyph": "嵐", "name": "MANTLE", "cost": 0.0},
	{"key": "E", "glyph": "極", "name": "ULT", "cost": 100.0},
]
const TIPS: Array = [
	"A / D  move      SPACE  jump, again in the air",
	"J  strike combo      K  heavy: launches and breaks guards",
	"L  throw kunai      B  block, press just before a hit to parry",
	"I  signature skill      O  Echo Clones      H  decoy swap",
	"Hold U  focus chakra      Y  Storm Mantle      E  ultimate",
]
const TOUCH_TIPS: Array = [
	"LEFT THUMB  move   ·   pull the stick down to drop through a platform",
	"RIGHT THUMB  strike · heavy · jump (x2) · dash · kunai · block",
	"SKILL RING  signature skill · Echo Clones · Decoy Swap",
	"HOLD the FOCUS button to restore chakra",
	"MANTLE and ULT buttons appear when charged",
]
const SLOT := 58.0
const SLOT_GAP := 10.0

var world: Node2D = null
## On touch devices the ability bar is replaced by the on-screen buttons.
var touch_mode := false

var _canvas: Control
var _slot_style: StyleBoxFlat
var _badge_style: StyleBoxFlat
var _tip_style: StyleBoxFlat
var _banner_title := ""
var _banner_sub := ""
var _banner_col := Color.WHITE
var _banner_t := -1.0
var _combo_pop := 0.0
var _score_shown := 0.0
var _hp_ghost := 100.0
var _last_combo := 0
var _t := 0.0


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_canvas = Control.new()
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_hud)
	add_child(_canvas)
	_slot_style = UI.box(Color(0.05, 0.03, 0.08, 0.78), Color(1.0, 1.0, 1.0, 0.25), 2, 12, 0.0)
	_badge_style = UI.box(Color(0.05, 0.03, 0.08, 0.8), Color(1.0, 1.0, 1.0, 0.3), 1, 6, 0.0)
	_tip_style = UI.box(Color(0.05, 0.03, 0.08, 0.7), Color(1.0, 1.0, 1.0, 0.15), 1, 10, 0.0)


func show_banner(title: String, sub: String, style: String) -> void:
	_banner_title = title
	_banner_sub = sub
	_banner_t = 0.0
	match style:
		"boss":
			_banner_col = G.C_RED
		"clear":
			_banner_col = G.C_HP
		"biome":
			_banner_col = G.C_CYAN
		"mantle", "ult":
			_banner_col = Color("8fd8ff")
		_:
			_banner_col = G.C_GOLD


func reset_counters() -> void:
	_score_shown = 0.0
	_hp_ghost = 100.0
	_last_combo = 0
	_banner_t = -1.0


func clear_banner() -> void:
	_banner_t = -1.0


func _process(dt: float) -> void:
	if world == null:
		return
	_t += dt
	_score_shown = move_toward(_score_shown, float(world.score), maxf(240.0, absf(world.score - _score_shown) * 8.0) * dt)
	var hp: float = world.player.hp
	if hp < _hp_ghost:
		_hp_ghost = move_toward(_hp_ghost, hp, 55.0 * dt)
	else:
		_hp_ghost = hp
	if world.combo > _last_combo:
		_combo_pop = 1.0
	_last_combo = world.combo
	_combo_pop = maxf(0.0, _combo_pop - dt * 5.0)
	if _banner_t >= 0.0:
		_banner_t += dt
		if _banner_t > 2.5:
			_banner_t = -1.0
	_canvas.queue_redraw()


func _draw_hud() -> void:
	if world == null or not visible:
		return
	var c := _canvas
	var w := c.size.x
	var h := c.size.y
	var p: Node2D = world.player
	var f := UI.display_font()
	var kf := UI.kanji_font()
	var body := ThemeDB.fallback_font
	var ink := UI.INK

	# --- portrait ---
	var frame: Color = G.C_CYAN if p.mantle else G.hero["color"]
	c.draw_rect(Rect2(9.0, 9.0, 78.0, 78.0), ink)
	UI.draw_avatar(c, G.hero["id"], Rect2(13.0, 13.0, 70.0, 70.0), frame)
	c.draw_rect(Rect2(9.0, 9.0, 78.0, 78.0), frame, false, 2.0)

	# --- bars ---
	_bar(c, 96.0, 16.0, 280.0, 21.0, p.hp / p.max_hp, _hp_ghost / p.max_hp, Color("22a83a"), Color("9dff8a"), "HEALTH",
		"%d / %d" % [ceili(p.hp), int(p.max_hp)], 0.0)
	_bar(c, 96.0, 43.0, 236.0, 14.0, p.chakra / p.max_chakra, -1.0, Color("1f6ee0"), Color("9fe8ff"), "CHAKRA", "", 0.0)
	var storm_ready: bool = p.storm >= 100.0 and not p.mantle
	var storm_frac: float = (p.mantle_t / 10.0) if p.mantle else p.storm / 100.0
	var storm_label := "MANTLE ACTIVE" if p.mantle else ("MANTLE READY" if (storm_ready and touch_mode) else ("MANTLE READY  ·  PRESS O" if storm_ready else "STORM MANTLE"))
	var pulse := 0.5 + 0.5 * sin(_t * 9.0)
	_bar(c, 96.0, 62.0, 236.0, 14.0, storm_frac, -1.0, Color("ff7b1c") if not p.mantle else Color("1b6fc0"), G.C_GOLD if not p.mantle else Color("7fc8f5"),
		storm_label, "", pulse if storm_ready else 0.0)

	# --- guard meter ---
	if p.blocking or p.guard_hp < float(p.stats["guard"]) - 0.5:
		var gf := clampf(p.guard_hp / maxf(1.0, float(p.stats["guard"])), 0.0, 1.0)
		c.draw_rect(Rect2(96.0, 81.0, 200.0, 7.0), Color(0.0, 0.0, 0.0, 0.6))
		c.draw_rect(Rect2(96.0, 81.0, 200.0 * gf, 7.0), Color("cfd6de"))
		c.draw_rect(Rect2(96.0, 81.0, 200.0, 7.0), ink, false, 2.0)
		c.draw_string_outline(body, Vector2(304.0, 89.0), "GUARD", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, ink)
		c.draw_string(body, Vector2(304.0, 89.0), "GUARD", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)

	# --- boon badges ---
	var bx := 96.0
	var by := 94.0
	for b in G.BOONS:
		var stacks: int = p.boon_stacks(b["id"])
		if stacks <= 0:
			continue
		var col: Color = b["color"]
		c.draw_style_box(_badge_style, Rect2(bx, by, 26.0, 26.0))
		c.draw_rect(Rect2(bx + 2.0, by + 2.0, 22.0, 22.0), Color(col, 0.28))
		c.draw_string(kf, Vector2(bx + 2.0, by + 20.0), b["glyph"], HORIZONTAL_ALIGNMENT_CENTER, 22, 17, col)
		if stacks > 1:
			c.draw_string_outline(body, Vector2(bx + 12.0, by + 27.0), str(stacks), HORIZONTAL_ALIGNMENT_CENTER, 14, 11, 3, ink)
			c.draw_string(body, Vector2(bx + 12.0, by + 27.0), str(stacks), HORIZONTAL_ALIGNMENT_CENTER, 14, 11, Color.WHITE)
		bx += 30.0
		if bx > 320.0:
			bx = 96.0
			by += 30.0

	# --- wave ---
	c.draw_string_outline(f, Vector2(w * 0.5 - 300.0, 42.0), "WAVE %d" % world.wave, HORIZONTAL_ALIGNMENT_CENTER, 600, 38, 8, ink)
	c.draw_string(f, Vector2(w * 0.5 - 300.0, 42.0), "WAVE %d" % world.wave, HORIZONTAL_ALIGNMENT_CENTER, 600, 38, G.C_GOLD)
	var sub := ""
	if world.state == "fight":
		sub = "%d enemies left" % world.enemies_left()
	elif world.state == "cleared" or world.state == "transition":
		sub = "next wave…"
	if sub != "":
		c.draw_string_outline(body, Vector2(w * 0.5 - 300.0, 64.0), sub, HORIZONTAL_ALIGNMENT_CENTER, 600, 15, 4, ink)
		c.draw_string(body, Vector2(w * 0.5 - 300.0, 64.0), sub, HORIZONTAL_ALIGNMENT_CENTER, 600, 15, UI.MUTED)

	if world.modifier != "":
		var mod: Dictionary = G.MODIFIERS[world.modifier]
		c.draw_string_outline(f, Vector2(w * 0.5 - 300.0, 88.0), mod["name"], HORIZONTAL_ALIGNMENT_CENTER, 600, 20, 5, ink)
		c.draw_string(f, Vector2(w * 0.5 - 300.0, 88.0), mod["name"], HORIZONTAL_ALIGNMENT_CENTER, 600, 20, G.C_RED)

	# --- boss bar ---
	var boss: Node2D = world.boss
	if boss != null and is_instance_valid(boss):
		var bw := minf(560.0, w * 0.46)
		var name_text := String(boss.boss_name) + "  ·  " + String(boss.boss_title)
		c.draw_string_outline(f, Vector2(w * 0.5 - 400.0, 100.0), name_text, HORIZONTAL_ALIGNMENT_CENTER, 800, 26, 7, ink)
		c.draw_string(f, Vector2(w * 0.5 - 400.0, 100.0), name_text, HORIZONTAL_ALIGNMENT_CENTER, 800, 26, G.C_RED)
		_bar(c, (w - bw) * 0.5, 108.0, bw, 15.0, boss.hp / boss.max_hp, -1.0, Color("b40000"), Color("ff6a6a"), "", "", 0.0)

	# --- score and combo ---
	var score_text := str(int(_score_shown))
	var sx := w - 424.0 - (72.0 if touch_mode else 0.0)
	c.draw_string_outline(f, Vector2(sx, 46.0), score_text, HORIZONTAL_ALIGNMENT_RIGHT, 400, 42, 9, ink)
	c.draw_string(f, Vector2(sx, 46.0), score_text, HORIZONTAL_ALIGNMENT_RIGHT, 400, 42, Color.WHITE)
	if world.combo >= 2:
		var combo_text := "%d HITS" % world.combo
		if world.mult() > 1.0:
			combo_text += "  ×%.2f" % world.mult()
		var size := int(27.0 * (1.0 + _combo_pop * 0.4))
		c.draw_string_outline(f, Vector2(sx, 80.0), combo_text, HORIZONTAL_ALIGNMENT_RIGHT, 400, size, 7, ink)
		c.draw_string(f, Vector2(sx, 80.0), combo_text, HORIZONTAL_ALIGNMENT_RIGHT, 400, size, G.C_ORANGE)
		var rank := "D"
		var rank_col := Color("b8b0c6")
		if world.combo >= 35:
			rank = "S"
			rank_col = G.C_GOLD
		elif world.combo >= 20:
			rank = "A"
			rank_col = G.C_RED
		elif world.combo >= 10:
			rank = "B"
			rank_col = G.C_ORANGE
		elif world.combo >= 5:
			rank = "C"
			rank_col = G.C_CYAN
		var rc := Vector2(w - 150.0 - (72.0 if touch_mode else 0.0), 112.0)
		c.draw_colored_polygon(PackedVector2Array([rc + Vector2(0.0, -19.0), rc + Vector2(19.0, 0.0), rc + Vector2(0.0, 19.0), rc + Vector2(-19.0, 0.0)]), ink)
		c.draw_string(f, rc + Vector2(-18.0, 9.0), rank, HORIZONTAL_ALIGNMENT_CENTER, 36, 26, rank_col)

	# --- missions ---
	var my := 152.0
	var mx := w - 300.0 - (72.0 if touch_mode else 0.0)
	for m in world.missions:
		var m_done: bool = m["done"]
		var m_text := String(m["text"]) + ("   DONE" if m_done else "   %d/%d" % [int(m["progress"]), int(m["n"])])
		var m_col := G.C_HP if m_done else Color(1.0, 1.0, 1.0, 0.85)
		c.draw_string_outline(body, Vector2(mx, my), m_text, HORIZONTAL_ALIGNMENT_RIGHT, 290, 13, 3, ink)
		c.draw_string(body, Vector2(mx, my), m_text, HORIZONTAL_ALIGNMENT_RIGHT, 290, 13, m_col)
		my += 17.0

	# --- ability bar ---
	if not touch_mode:
		_draw_abilities(c, w, h, p, f, kf, body, ink)

	# --- tips during the first wave ---
	if world.wave <= 1 and world.running and world.state != "dead":
		var tips: Array = TOUCH_TIPS if touch_mode else TIPS
		var tip: String = String(tips[int(_t / 4.5) % tips.size()]).replace("Gale Sphere", G.hero["skill_name"])
		var tw := maxf(520.0, body.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 48.0)
		c.draw_style_box(_tip_style, Rect2((w - tw) * 0.5, 78.0, tw, 30.0))
		c.draw_string(body, Vector2((w - tw) * 0.5, 99.0), tip, HORIZONTAL_ALIGNMENT_CENTER, tw, 16, UI.PAPER)

	# --- finishing blow prompt ---
	if world.finish_target() != null:
		var fpulse := 0.5 + 0.5 * sin(_t * 10.0)
		c.draw_string_outline(f, Vector2(w * 0.5 - 400.0, h * 0.42), "FINISH!   PRESS ULT", HORIZONTAL_ALIGNMENT_CENTER, 800, 62, 12, ink)
		c.draw_string(f, Vector2(w * 0.5 - 400.0, h * 0.42), "FINISH!   PRESS ULT", HORIZONTAL_ALIGNMENT_CENTER, 800, 62, G.C_RED.lerp(Color.WHITE, fpulse))

	# --- banner ---
	if _banner_t >= 0.0:
		var t := _banner_t
		var a := clampf(t / 0.16, 0.0, 1.0) * clampf((2.5 - t) / 0.5, 0.0, 1.0)
		var sc := lerpf(2.1, 1.0, clampf(t / 0.22, 0.0, 1.0)) if t < 0.22 else 1.0 + (t - 0.22) * 0.02
		c.draw_set_transform(Vector2(w * 0.5, h * 0.31), -0.035, Vector2(sc, sc))
		c.draw_string_outline(f, Vector2(-700.0, 6.0), _banner_title, HORIZONTAL_ALIGNMENT_CENTER, 1400, 86, 16, Color(0.35, 0.08, 0.0, a))
		c.draw_string_outline(f, Vector2(-700.0, 0.0), _banner_title, HORIZONTAL_ALIGNMENT_CENTER, 1400, 86, 12, Color(ink, a))
		c.draw_string(f, Vector2(-700.0, 0.0), _banner_title, HORIZONTAL_ALIGNMENT_CENTER, 1400, 86, Color(_banner_col, a))
		if _banner_sub != "":
			c.draw_string_outline(body, Vector2(-700.0, 40.0), _banner_sub, HORIZONTAL_ALIGNMENT_CENTER, 1400, 22, 6, Color(ink, a))
			c.draw_string(body, Vector2(-700.0, 40.0), _banner_sub, HORIZONTAL_ALIGNMENT_CENTER, 1400, 22, Color(1.0, 1.0, 1.0, a))
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _bar(c: Control, x: float, y: float, w: float, h: float, frac: float, ghost: float, col_a: Color, col_b: Color, label: String, value: String, glow: float) -> void:
	var sk := h * 0.32
	frac = clampf(frac, 0.0, 1.0)
	var bg := PackedVector2Array([Vector2(x + sk, y), Vector2(x + w + sk, y), Vector2(x + w, y + h), Vector2(x, y + h)])
	c.draw_colored_polygon(bg, Color(0.0, 0.0, 0.0, 0.64))
	if ghost > frac:
		var gw := w * clampf(ghost, 0.0, 1.0)
		c.draw_colored_polygon(PackedVector2Array([Vector2(x + sk, y), Vector2(x + gw + sk, y), Vector2(x + gw, y + h), Vector2(x, y + h)]), Color(1.0, 1.0, 1.0, 0.8))
	if frac > 0.0:
		var fw := w * frac
		var d := h * 0.45
		var off := sk * 0.55
		c.draw_colored_polygon(PackedVector2Array([Vector2(x + sk, y), Vector2(x + fw + sk, y), Vector2(x + fw, y + h), Vector2(x, y + h)]), col_a)
		c.draw_colored_polygon(PackedVector2Array([Vector2(x + sk, y), Vector2(x + fw + sk, y), Vector2(x + fw + off, y + d), Vector2(x + off, y + d)]), col_b)
	var closed := bg.duplicate()
	closed.append(bg[0])
	c.draw_polyline(closed, UI.INK, 3.0, true)
	if glow > 0.0:
		c.draw_polyline(closed, Color(G.C_GOLD, glow), 2.0, true)
	var fs := maxi(11, int(h * 0.66))
	var ol := 2 if fs < 13 else 3
	if label != "":
		c.draw_string_outline(ThemeDB.fallback_font, Vector2(x + sk + 8.0, y + h - 3.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ol, UI.INK)
		c.draw_string(ThemeDB.fallback_font, Vector2(x + sk + 8.0, y + h - 3.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	if value != "":
		c.draw_string_outline(ThemeDB.fallback_font, Vector2(x + w - 110.0, y + h - 3.5), value, HORIZONTAL_ALIGNMENT_RIGHT, 100, fs, ol, UI.INK)
		c.draw_string(ThemeDB.fallback_font, Vector2(x + w - 110.0, y + h - 3.5), value, HORIZONTAL_ALIGNMENT_RIGHT, 100, fs, Color.WHITE)


func _draw_abilities(c: Control, w: float, h: float, p: Node2D, f: Font, kf: Font, body: Font, ink: Color) -> void:
	var n := ABILITIES.size()
	var total := n * SLOT + (n - 1) * SLOT_GAP
	var sx := (w - total) * 0.5
	var sy := h - 84.0
	var cdr: float = p.stats["cdr"]
	for i in n:
		var ab: Dictionary = ABILITIES[i]
		var pos := Vector2(sx + i * (SLOT + SLOT_GAP), sy)
		var cost: float = ab["cost"]
		var ready := true
		var cd := 0.0
		var accent := G.C_CYAN
		match i:
			0:
				cost = p.orb_cost()
				ready = p.chakra >= cost and p.orb_t <= 0.0
			1:
				ready = p.chakra >= cost and p.clone_cd_t <= 0.0
				cd = clampf(p.clone_cd_t / (1.2 * cdr), 0.0, 1.0)
			2:
				ready = p.chakra >= cost and p.swap_cd_t <= 0.0
				cd = clampf(p.swap_cd_t / (0.8 * cdr), 0.0, 1.0)
			3:
				ready = p.dash_cd_t <= 0.0
				cd = clampf(p.dash_cd_t / maxf(0.05, float(p.stats["dash_cd"]) * cdr), 0.0, 1.0)
				accent = Color("bfe8ff")
			4:
				ready = p.storm >= 100.0 and not p.mantle
				cd = clampf(p.mantle_t / 10.0, 0.0, 1.0) if p.mantle else 0.0
				accent = G.C_GOLD
			5:
				cost = p.max_chakra
				ready = p.chakra >= p.max_chakra - 0.5
				accent = Color("b79bff")
				if world.finish_target() != null:
					ready = true
					cost = 0.0
					accent = G.C_RED
		c.draw_style_box(_slot_style, Rect2(pos, Vector2(SLOT, SLOT)))
		if ready and (i == 4 or i == 5):
			c.draw_rect(Rect2(pos + Vector2(3.0, 3.0), Vector2(SLOT - 6.0, SLOT - 6.0)), Color(accent, 0.12 + 0.12 * sin(_t * 8.0)))
		var glyph_col := accent if ready else Color(0.55, 0.52, 0.62, 0.55)
		c.draw_string(kf, pos + Vector2(0.0, 38.0), ab["glyph"], HORIZONTAL_ALIGNMENT_CENTER, SLOT, 30, Color(glyph_col, 0.2))
		var slot_name := String(G.hero["skill"]) if i == 0 else String(ab["name"])
		if i == 5 and world.finish_target() != null:
			slot_name = "FINISH"
		c.draw_string_outline(f, pos + Vector2(-8.0, 37.0), slot_name, HORIZONTAL_ALIGNMENT_CENTER, SLOT + 16.0, 13, 4, ink)
		c.draw_string(f, pos + Vector2(-8.0, 37.0), slot_name, HORIZONTAL_ALIGNMENT_CENTER, SLOT + 16.0, 13, glyph_col)
		if cd > 0.0:
			c.draw_rect(Rect2(pos.x + 3.0, pos.y + 3.0 + (SLOT - 6.0) * (1.0 - cd), SLOT - 6.0, (SLOT - 6.0) * cd), Color(0.0, 0.0, 0.0, 0.62))
		var border := accent if ready else Color(1.0, 1.0, 1.0, 0.18)
		if ready and (i == 4 or i == 5):
			border = Color(accent, 0.6 + 0.4 * sin(_t * 8.0))
		c.draw_rect(Rect2(pos + Vector2(1.0, 1.0), Vector2(SLOT - 2.0, SLOT - 2.0)), border, false, 2.0)
		if cost > 0.0:
			var afford: bool = p.chakra >= cost
			c.draw_string_outline(body, pos + Vector2(2.0, 13.0), str(int(cost)), HORIZONTAL_ALIGNMENT_RIGHT, SLOT - 6.0, 11, 3, ink)
			c.draw_string(body, pos + Vector2(2.0, 13.0), str(int(cost)), HORIZONTAL_ALIGNMENT_RIGHT, SLOT - 6.0, 11, G.C_CYAN if afford else G.C_RED)
		c.draw_string_outline(f, pos + Vector2(-8.0, SLOT + 15.0), ab["key"], HORIZONTAL_ALIGNMENT_CENTER, SLOT + 16.0, 13, 4, ink)
		c.draw_string(f, pos + Vector2(-8.0, SLOT + 15.0), ab["key"], HORIZONTAL_ALIGNMENT_CENTER, SLOT + 16.0, 13, UI.MUTED)
