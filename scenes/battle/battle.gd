extends Node2D
## 评论战斗（类雷电 / 竖屏）：复刻评论区体验——
## 敌人是自上而下刷出来的"评论气泡"，玩家在底部回复框上方左右移动，
## 回复弹自动向上发射；敌人触底回卷（评论区滚不到头），举报机触底额外+1暴露。
## 手动移动 + 距离判定，不使用物理引擎；上限 100 个活动敌人。

const PLAYER_RADIUS := 12.0
const PLAYER_Y_FROM_BOTTOM := 90.0
const ORBIT_RADIUS := 70.0
const ORB_RADIUS := 9.0

var config: Dictionary = {}
var round_def: Dictionary = {}
var enemy_defs := {}
var upgrade_defs := {}
var player := {}
var enemies: Array = []
var bullets: Array = []
var enemy_bullets: Array = []
var pickups: Array = []
var bursts: Array = []

var likes := 0
var kills := 0
var xp := 0
var level := 1
var xp_need := 5
var upgrades := {}
var time_left := 0.0
var elapsed := 0.0
var spawn_timer := 1.0
var attack_cd := 0.0
var burst_timer := 1.0
var invuln := 0.0
var exposure_gained := 0.0
var rng := RandomNumberGenerator.new()
var running := true
var finishing := false
var smoke := false

# tuning.json 可调参数（缺省回退到括号内默认值）
var t_move_speed := 420.0
var t_invuln := 0.6
var t_pickup_radius := 70.0
var t_base_damage := 1
var t_base_interval := 0.5
var t_bullet_speed := 540.0
var t_attack_range := 560.0
var t_max_enemies := 100
var t_late_accel := 0.55
var t_late_min := 0.5
var t_xp_base := 5
var t_xp_growth := 1.5
var t_report_escape_exposure := 1.0

var lbl_time: Label
var lbl_hp: Label
var lbl_level: Label
var lbl_likes: Label
var lbl_exposure: Label
var lbl_strategies: Label
var level_layer: CanvasLayer
var level_box: VBoxContainer

func _ready() -> void:
	smoke = OS.get_cmdline_user_args().has("--smoke")
	if smoke:
		# 无头冒烟：自动开新局并选完 6 张卡，使战斗可独立运行
		Campaign.new_game(42)
		Campaign.draw_choices()
		for i in Campaign.DRAFT_SLOTS:
			var card := Campaign.current_card(i)
			if card.is_empty():
				continue
			Campaign.apply_option(i, str(card["options"][0]["option_id"]))
	round_def = Campaign.current_round()
	config = Campaign.compile_preview()
	for e in DataCatalog.get_table("enemies"):
		enemy_defs[str(e["enemy_id"])] = e
	for u in DataCatalog.get_table("upgrades"):
		upgrade_defs[str(u["upgrade_id"])] = u

	var tuning: Dictionary = Campaign.tuning()
	var tp: Dictionary = tuning.get("player", {})
	var ta: Dictionary = tuning.get("attack", {})
	var tsp: Dictionary = tuning.get("spawn", {})
	var tl: Dictionary = tuning.get("leveling", {})
	var tm: Dictionary = tuning.get("battle_misc", {})
	t_move_speed = float(tp.get("move_speed", 420.0))
	t_invuln = float(tp.get("invuln_time", 0.6))
	t_pickup_radius = float(tp.get("pickup_radius", 70.0))
	t_base_damage = int(ta.get("base_damage", 1))
	t_base_interval = float(ta.get("base_interval", 0.5))
	t_bullet_speed = float(ta.get("bullet_speed", 540.0))
	t_attack_range = float(ta.get("attack_range", 560.0))
	t_max_enemies = int(tsp.get("max_enemies", 100))
	t_late_accel = float(tsp.get("late_acceleration", 0.55))
	t_late_min = float(tsp.get("late_min_factor", 0.5))
	t_xp_base = int(tl.get("xp_base", 5))
	t_xp_growth = float(tl.get("xp_growth", 1.5))
	t_report_escape_exposure = float(tm.get("report_escape_exposure", 1.0))

	var max_hp := float(tp.get("base_hp", 10.0))
	for s in Campaign.skill_defs():
		var eff = s.get("effect", {})
		if eff is Dictionary and eff.has("max_hp_mult"):
			max_hp *= float(eff["max_hp_mult"])
	var vp := get_viewport_rect().size
	player = { "pos": Vector2(vp.x / 2.0, vp.y - PLAYER_Y_FROM_BOTTOM), "hp": max_hp, "max_hp": max_hp }
	time_left = float(round_def.get("combat_duration", 90.0))
	rng = Campaign.rng_for("combat")
	xp_need = t_xp_base
	_build_hud()
	_build_level_panel()

func _process(delta: float) -> void:
	if finishing:
		return
	if not running:
		queue_redraw()
		return
	elapsed += delta
	time_left = maxf(0.0, time_left - delta)
	invuln = maxf(0.0, invuln - delta)
	_move_player(delta)
	_auto_attack(delta)
	_update_burst(delta)
	_update_orbits(delta)
	_update_enemies(delta)
	_update_bullets(delta)
	_update_pickups(delta)
	_check_level_up()
	_spawn(delta)
	_update_hud()
	if smoke and elapsed >= 8.0:
		print("BATTLE SMOKE: likes=%d kills=%d enemies_alive=%d exposure=%.0f level=%d" % [likes, kills, enemies.size(), exposure_gained, level])
		print("BATTLE SMOKE PASSED")
		get_tree().quit(0)
		return
	if time_left <= 0.0:
		_finish(false)
	elif float(player["hp"]) <= 0.0:
		_finish(true)
	queue_redraw()

# --- 输入与移动：仅底部左右 ---

func _move_player(delta: float) -> void:
	var dir := 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		dir -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		dir += 1
	var vp := get_viewport_rect().size
	var pos: Vector2 = player["pos"]
	pos.y = vp.y - PLAYER_Y_FROM_BOTTOM
	pos.x = clampf(pos.x + dir * t_move_speed * delta, 30.0, vp.x - 30.0)
	player["pos"] = pos

# --- 攻击：回复弹自动向上 ---

func _upgrade_effects() -> Dictionary:
	var agg := { "damage_add": 0, "interval_mult": 1.0, "pierce": 0, "burst_cd": 0.0, "burst_radius": 0.0, "burst_dmg": 0, "orbs": 0, "orb_dmg": 0 }
	for id in upgrades:
		var lv := int(upgrades[id])
		var udef: Dictionary = upgrade_defs.get(id, {})
		for l in udef.get("levels", []):
			if int(l["level"]) == lv:
				for k in l["effects"]:
					var v = l["effects"][k]
					if not agg.has(k):
						continue
					if k == "interval_mult":
						agg[k] = float(agg[k]) * float(v)
					elif k in ["damage_add", "pierce", "orbs", "burst_dmg"]:
						agg[k] = int(agg[k]) + int(v)
					else:
						agg[k] = maxf(float(agg[k]), float(v))
	var dmg_mult := 1.0
	for s in Campaign.skill_defs():
		var eff = s.get("effect", {})
		if eff is Dictionary and eff.has("damage_mult"):
			dmg_mult *= float(eff["damage_mult"])
	agg["damage_mult"] = dmg_mult
	return agg

func _nearest_enemy(max_dist: float) -> Variant:
	var best: Variant = null
	var best_d := max_dist
	for e in enemies:
		if float(e["hp"]) <= 0.0:
			continue
		var d: float = (e["pos"] as Vector2).distance_to(player["pos"])
		if d < best_d:
			best_d = d
			best = e
	return best

func _auto_attack(delta: float) -> void:
	var eff := _upgrade_effects()
	attack_cd -= delta
	if attack_cd > 0.0:
		return
	var origin: Vector2 = (player["pos"] as Vector2) + Vector2(0, -PLAYER_RADIUS - 2)
	# 自动瞄准：优先朝最近的敌人；无目标时回退直上
	var dir := Vector2(0, -1)
	var nearest = _nearest_enemy(t_attack_range)
	if nearest != null:
		dir = ((nearest["pos"] as Vector2) - origin).normalized()
	var dmg := int(ceil((t_base_damage + int(eff["damage_add"])) * float(eff["damage_mult"])))
	bullets.append({ "pos": origin, "vel": dir * t_bullet_speed, "dmg": dmg, "pierce": int(eff["pierce"]), "hit": {} })
	attack_cd = t_base_interval * float(eff["interval_mult"])

func _update_burst(delta: float) -> void:
	var eff := _upgrade_effects()
	for b in bursts:
		b["life"] = float(b["life"]) - delta
	bursts = bursts.filter(func(b): return float(b["life"]) > 0.0)
	if float(eff["burst_cd"]) <= 0.0:
		return
	burst_timer -= delta
	if burst_timer > 0.0:
		return
	burst_timer = float(eff["burst_cd"])
	var r := float(eff["burst_radius"])
	bursts.append({ "pos": player["pos"], "radius": r, "life": 0.35 })
	var dmg := int(ceil(float(eff["burst_dmg"]) * float(eff["damage_mult"])))
	for e in enemies:
		if float(e["hp"]) > 0.0 and (e["pos"] as Vector2).distance_to(player["pos"]) <= r + float(e["def"]["radius"]):
			_damage_enemy(e, dmg)

func _update_orbits(delta: float) -> void:
	var eff := _upgrade_effects()
	var orbs := int(eff["orbs"])
	if orbs <= 0:
		return
	var dmg := int(ceil(float(eff["orb_dmg"]) * float(eff["damage_mult"])))
	for i in orbs:
		var ang := elapsed * 3.0 + TAU * i / float(orbs)
		var opos: Vector2 = (player["pos"] as Vector2) + Vector2(cos(ang), sin(ang)) * ORBIT_RADIUS
		for e in enemies:
			if float(e["hp"]) <= 0.0 or float(e.get("orb_cd", 0.0)) > 0.0:
				continue
			if (e["pos"] as Vector2).distance_to(opos) < ORB_RADIUS + float(e["def"]["radius"]):
				_damage_enemy(e, dmg)
				e["orb_cd"] = 0.4

func _damage_enemy(e: Dictionary, dmg: int) -> void:
	if float(e["hp"]) <= 0.0:
		return
	e["hp"] = float(e["hp"]) - float(dmg)
	e["flash"] = 0.1
	if float(e["hp"]) <= 0.0:
		kills += 1
		pickups.append({ "pos": e["pos"], "value": int(e["def"].get("like_value", 1)), "pulling": false, "collected": false })

# --- 敌人：自上而下 ---

func _update_enemies(delta: float) -> void:
	var vp := get_viewport_rect().size
	for e in enemies:
		if float(e["hp"]) <= 0.0:
			continue
		e["orb_cd"] = maxf(0.0, float(e.get("orb_cd", 0.0)) - delta)
		e["touch_cd"] = maxf(0.0, float(e.get("touch_cd", 0.0)) - delta)
		e["flash"] = maxf(0.0, float(e.get("flash", 0.0)) - delta)
		var d: Dictionary = e["def"]
		var speed := float(d["speed"])
		var to_p: Vector2 = (player["pos"] as Vector2) - (e["pos"] as Vector2)
		var dist := to_p.length()
		match str(d.get("behavior", "chase")):
			"ranged":
				# 悬停在上方，向下投射"证据"
				var hold_y := float(d.get("hold_y", 300.0))
				if (e["pos"] as Vector2).y < hold_y:
					e["pos"] = (e["pos"] as Vector2) + Vector2(0, speed * delta)
				else:
					e["atk_cd"] = float(e.get("atk_cd", 0.0)) - delta
					if float(e["atk_cd"]) <= 0.0:
						e["atk_cd"] = float(d.get("attack_interval", 2.2))
						enemy_bullets.append({ "pos": e["pos"], "vel": to_p.normalized() * float(d.get("projectile_speed", 260.0)), "dmg": int(d.get("damage", 1)) })
			"tracker":
				# 高速追踪玩家
				e["pos"] = (e["pos"] as Vector2) + to_p.normalized() * speed * delta
				if dist < PLAYER_RADIUS + float(d["radius"]) and invuln <= 0.0:
					player["hp"] = float(player["hp"]) - float(d.get("damage", 1))
					invuln = t_invuln
					e["pos"] = (e["pos"] as Vector2) - to_p.normalized() * 40.0
			"reporter":
				# 贴着玩家的横向位置下压，接触加暴露
				var dx: float = (player["pos"] as Vector2).x - (e["pos"] as Vector2).x
				var vx := clampf(dx * 2.0, -speed, speed)
				e["pos"] = (e["pos"] as Vector2) + Vector2(vx * delta, speed * 0.9 * delta)
				if dist < PLAYER_RADIUS + float(d["radius"]) and float(e["touch_cd"]) <= 0.0:
					exposure_gained += float(d.get("exposure_per_hit", 2.0))
					e["touch_cd"] = 2.0
					e["pos"] = (e["pos"] as Vector2) - to_p.normalized() * 80.0
			_:
				# 直线下坠 + 左右轻摆
				e["pos"] = (e["pos"] as Vector2) + Vector2(0, speed * delta)
				e["pos"].x += sin(elapsed * 1.7 + float(e.get("phase", 0.0))) * speed * 0.35 * delta
				if dist < PLAYER_RADIUS + float(d["radius"]) and invuln <= 0.0:
					player["hp"] = float(player["hp"]) - float(d.get("damage", 1))
					invuln = t_invuln
					e["pos"] = (e["pos"] as Vector2) - to_p.normalized() * 40.0

		# 触底回卷：评论区滚不到头；举报机触底 = 举报成功，+1 暴露
		if (e["pos"] as Vector2).y > vp.y + 40.0:
			if str(d.get("behavior", "")) == "reporter":
				exposure_gained += t_report_escape_exposure
			e["pos"] = Vector2(rng.randf_range(30.0, vp.x - 30.0), -40.0)

	# 空间分离：软性推开重叠敌人
	for i in enemies.size():
		var a: Dictionary = enemies[i]
		if float(a["hp"]) <= 0.0:
			continue
		for j in range(i + 1, enemies.size()):
			var b: Dictionary = enemies[j]
			if float(b["hp"]) <= 0.0:
				continue
			var dd: Vector2 = (b["pos"] as Vector2) - (a["pos"] as Vector2)
			var min_dist := float(a["def"]["radius"]) + float(b["def"]["radius"])
			var ls := dd.length_squared()
			if ls < min_dist * min_dist and ls > 0.001:
				var push := (min_dist - sqrt(ls)) * 0.5
				var n := dd.normalized()
				a["pos"] = (a["pos"] as Vector2) - n * push
				b["pos"] = (b["pos"] as Vector2) + n * push
	enemies = enemies.filter(func(e): return float(e["hp"]) > 0.0)

func _spawn(delta: float) -> void:
	spawn_timer -= delta
	if spawn_timer > 0.0:
		return
	var base := float(config.get("spawn_interval", 2.0))
	var duration := maxf(1.0, float(round_def.get("combat_duration", 90.0)))
	spawn_timer = base * maxf(t_late_min, 1.0 - (elapsed / duration) * t_late_accel)
	if enemies.size() < t_max_enemies:
		_spawn_enemy()

func _spawn_enemy() -> void:
	var weights: Dictionary = config["enemy_weights"]
	var total := 0
	for id in weights:
		total += int(weights[id])
	var roll := rng.randi_range(1, maxi(1, total))
	var chosen := "casual_comment"
	for id in weights:
		roll -= int(weights[id])
		if roll <= 0:
			chosen = str(id)
			break
	var def: Dictionary = enemy_defs.get(chosen, enemy_defs["casual_comment"])
	var vp := get_viewport_rect().size
	enemies.append({
		"id": chosen, "def": def,
		"pos": Vector2(rng.randf_range(30.0, vp.x - 30.0), -40.0),
		"hp": float(def["hp"]), "max_hp": float(def["hp"]),
		"atk_cd": rng.randf_range(0.5, 2.0), "touch_cd": 0.0, "orb_cd": 0.0,
		"flash": 0.0, "phase": rng.randf_range(0.0, TAU),
	})

# --- 子弹 / 点赞 ---

func _update_bullets(delta: float) -> void:
	var keep: Array = []
	for b in bullets:
		b["pos"] = (b["pos"] as Vector2) + (b["vel"] as Vector2) * delta
		if (b["pos"] as Vector2).y < -20.0:
			continue
		var consumed := false
		for e in enemies:
			if float(e["hp"]) <= 0.0 or b["hit"].has(e):
				continue
			if (b["pos"] as Vector2).distance_to(e["pos"]) < float(e["def"]["radius"]) + 5.0:
				_damage_enemy(e, int(b["dmg"]))
				b["hit"][e] = true
				if int(b["pierce"]) <= 0:
					consumed = true
					break
				b["pierce"] = int(b["pierce"]) - 1
		if not consumed:
			keep.append(b)
	bullets = keep

	var ekeep: Array = []
	for b in enemy_bullets:
		b["pos"] = (b["pos"] as Vector2) + (b["vel"] as Vector2) * delta
		var vp := get_viewport_rect().size
		if (b["pos"] as Vector2).y > vp.y + 20.0 or (b["pos"] as Vector2).y < -20.0 or (b["pos"] as Vector2).x < -20.0 or (b["pos"] as Vector2).x > vp.x + 20.0:
			continue
		if invuln <= 0.0 and (b["pos"] as Vector2).distance_to(player["pos"]) < PLAYER_RADIUS + 5.0:
			player["hp"] = float(player["hp"]) - float(b["dmg"])
			invuln = t_invuln
			continue
		ekeep.append(b)
	enemy_bullets = ekeep

func _pickup_radius_mult() -> float:
	var m := 1.0
	for s in Campaign.skill_defs():
		var eff = s.get("effect", {})
		if eff is Dictionary and eff.has("pickup_radius_mult"):
			m *= float(eff["pickup_radius_mult"])
	return m

func _update_pickups(delta: float) -> void:
	var magnet := t_pickup_radius * _pickup_radius_mult()
	for p in pickups:
		if bool(p["collected"]):
			continue
		var d: float = (p["pos"] as Vector2).distance_to(player["pos"])
		if d < magnet or bool(p["pulling"]):
			p["pulling"] = true
			p["pos"] = (p["pos"] as Vector2).move_toward(player["pos"], 460.0 * delta)
		if d < 18.0:
			p["collected"] = true
			likes += int(p["value"])
			xp += int(p["value"])
	pickups = pickups.filter(func(p): return not bool(p["collected"]))

# --- 升级 ---

func _check_level_up() -> void:
	while xp >= xp_need:
		xp -= xp_need
		level += 1
		xp_need = int(ceil(float(xp_need) * t_xp_growth))
		_open_level_choice()

func _open_level_choice() -> void:
	running = false
	var opts := _generate_options()
	if smoke:
		_apply_choice.call_deferred(opts[0])
		return
	for c in level_box.get_children():
		if c is HBoxContainer:
			c.queue_free()
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 16)
	for opt in opts:
		var btn := Button.new()
		btn.text = str(opt["label"])
		btn.custom_minimum_size = Vector2(200, 96)
		btn.pressed.connect(_apply_choice.bind(opt))
		hbox.add_child(btn)
	level_box.add_child(hbox)
	level_layer.visible = true

func _generate_options() -> Array:
	var opts: Array = []
	for id in upgrade_defs:
		var lv := int(upgrades.get(id, 0))
		var udef: Dictionary = upgrade_defs[id]
		if lv < int(udef["max_level"]):
			var next_lv: Dictionary = udef["levels"][lv]
			opts.append({ "id": id, "next_level": lv + 1, "label": "%s Lv%d\n%s" % [str(udef["name"]), lv + 1, str(next_lv["desc"])] })
	if opts.size() > 3:
		var picked: Array = []
		while picked.size() < 3:
			var o = opts[rng.randi_range(0, opts.size() - 1)]
			if not picked.has(o):
				picked.append(o)
		opts = picked
	while opts.size() < 3:
		opts.append({ "id": "", "label": "深呼吸\n回复2点生命" })
	return opts

func _apply_choice(opt: Dictionary) -> void:
	if str(opt.get("id", "")) == "":
		player["hp"] = minf(float(player["max_hp"]), float(player["hp"]) + 2.0)
	else:
		upgrades[str(opt["id"])] = int(opt["next_level"])
	level_layer.visible = false
	running = true

# --- 结束 ---

func _finish(failed: bool) -> void:
	if finishing:
		return
	finishing = true
	var final_likes := int(likes * 0.5) if failed else likes
	if failed:
		exposure_gained += 3.0
	Campaign.record_battle_result({
		"likes": final_likes, "kills": kills, "level": level,
		"exposure_gained": int(ceil(exposure_gained)),
		"failed": failed,
		"reward_multiplier": float(config.get("reward_multiplier", 1.0)),
		"cause_lines": config.get("cause_lines", []),
	})
	await get_tree().create_timer(0.6).timeout
	GameFlow.goto("settlement")

# --- HUD 与绘制 ---

func _build_hud() -> void:
	var hud := CanvasLayer.new()
	add_child(hud)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_TOP_LEFT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_top", 12)
	hud.add_child(margin)
	var v := VBoxContainer.new()
	margin.add_child(v)
	lbl_time = Label.new()
	lbl_hp = Label.new()
	lbl_level = Label.new()
	lbl_likes = Label.new()
	lbl_exposure = Label.new()
	lbl_strategies = Label.new()
	for l in [lbl_time, lbl_hp, lbl_level, lbl_likes, lbl_exposure, lbl_strategies]:
		v.add_child(l)
	var preview_names: Array = []
	for e in config.get("preview_enemies", []):
		preview_names.append(str(e["name"]))
	var enemy_line := Label.new()
	enemy_line.text = "预计敌人：" + "、".join(preview_names)
	enemy_line.modulate = Color(0.8, 0.8, 0.8)
	v.add_child(enemy_line)
	var hint := Label.new()
	hint.text = "A/D 或 ←/→ 左右移动，回复弹自动发射"
	hint.modulate = Color(0.6, 0.6, 0.6)
	v.add_child(hint)

func _build_level_panel() -> void:
	level_layer = CanvasLayer.new()
	level_layer.layer = 10
	level_layer.visible = false
	add_child(level_layer)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	level_layer.add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	level_box = VBoxContainer.new()
	level_box.add_theme_constant_override("separation", 14)
	panel.add_child(level_box)
	var t := Label.new()
	t.text = "升级！选择一项回复策略"
	t.add_theme_font_size_override("font_size", 24)
	level_box.add_child(t)

func _update_hud() -> void:
	lbl_time.text = "剩余时间：%.0f 秒" % time_left
	lbl_hp.text = "生命：%.0f / %.0f" % [float(player["hp"]), float(player["max_hp"])]
	lbl_level.text = "等级 %d（经验 %d/%d）" % [level, xp, xp_need]
	lbl_likes.text = "点赞：%d    击杀：%d" % [likes, kills]
	lbl_exposure.text = "暴露风险获取：%.0f" % exposure_gained
	var parts: Array = []
	for id in upgrades:
		var udef: Dictionary = upgrade_defs.get(id, {})
		parts.append("%s Lv%d" % [str(udef.get("name", id)), int(upgrades[id])])
	lbl_strategies.text = "回复策略：" + ("、".join(parts) if not parts.is_empty() else "回复弹 Lv0")

func _draw() -> void:
	var vp := get_viewport_rect().size

	# 评论区滚动背景：缓慢下移的分割线，营造"评论流"滚动感
	var spacing := 46.0
	var off := fmod(elapsed * 34.0, spacing)
	var yy := off
	while yy < vp.y:
		draw_line(Vector2(0, yy), Vector2(vp.x, yy), Color(1, 1, 1, 0.05), 1.0)
		yy += spacing

	# 底部回复输入条
	var bar_rect := Rect2(Vector2(12, vp.y - 64), Vector2(vp.x - 24, 44))
	draw_rect(bar_rect, Color(1, 1, 1, 0.08))
	draw_rect(bar_rect, Color(1, 1, 1, 0.18), false, 1.5)

	for p in pickups:
		draw_circle(p["pos"], 6.0, Color(1.0, 0.85, 0.2))
	for b in bullets:
		draw_circle(b["pos"], 4.0, Color(0.6, 1.0, 0.6))
	for b in enemy_bullets:
		draw_circle(b["pos"], 5.0, Color(0.4, 0.7, 1.0))
	for e in enemies:
		var col := Color.html(str(e["def"].get("color", "#ffffff")))
		if float(e.get("flash", 0.0)) > 0.0:
			col = Color(1, 1, 1)
		# 评论气泡：圆角感矩形 + 底部小尾巴
		var size := Vector2(float(e["def"]["radius"]) * 2.4, float(e["def"]["radius"]) * 1.8)
		var r := Rect2((e["pos"] as Vector2) - size / 2.0, size)
		draw_rect(r, col)
		draw_rect(r, Color(1, 1, 1, 0.25), false, 1.5)
		var tail := PackedVector2Array([
			(e["pos"] as Vector2) + Vector2(-size.x * 0.2, size.y / 2.0),
			(e["pos"] as Vector2) + Vector2(size.x * 0.1, size.y / 2.0),
			(e["pos"] as Vector2) + Vector2(-size.x * 0.25, size.y / 2.0 + 8.0),
		])
		draw_colored_polygon(tail, col)
		var ratio := float(e["hp"]) / float(e["max_hp"])
		if ratio < 1.0:
			draw_rect(Rect2((e["pos"] as Vector2) + Vector2(-size.x / 2.0, -size.y / 2.0 - 7.0), Vector2(size.x * ratio, 3.0)), Color(0.2, 1.0, 0.3))

	var eff := _upgrade_effects()
	if int(eff["orbs"]) > 0:
		for i in int(eff["orbs"]):
			var ang := elapsed * 3.0 + TAU * i / float(int(eff["orbs"]))
			draw_circle((player["pos"] as Vector2) + Vector2(cos(ang), sin(ang)) * ORBIT_RADIUS, ORB_RADIUS, Color(0.55, 0.85, 1.0))
	for b in bursts:
		var t := float(b["life"]) / 0.35
		draw_arc(b["pos"], float(b["radius"]) * (1.2 - 0.2 * t), 0, TAU, 40, Color(1, 0.6, 0.2, 0.8 * t), 3.0)

	# 玩家：向上的"回复"三角
	var pp: Vector2 = player["pos"]
	var tri := PackedVector2Array([pp + Vector2(0, -14), pp + Vector2(-11, 10), pp + Vector2(11, 10)])
	draw_colored_polygon(tri, Color(1, 1, 1) if invuln <= 0.0 else Color(1, 0.4, 0.4))
