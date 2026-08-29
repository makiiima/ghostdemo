extends Node
## 数据目录服务：加载 JSON、索引、校验。不负责存档。

const TABLES := ["rounds", "cards", "targets", "compiler_rules", "enemies", "upgrades", "meta_skills", "settlement_rules", "endings", "combat_events", "tuning"]
const PARAM_KEYS := ["accuracy", "professionalism", "rumor", "value"]

var data: Dictionary = {}

func _ready() -> void:
	load_all()
	for e in validate():
		push_warning("DataCatalog 校验: " + str(e))

func load_all() -> void:
	data.clear()
	for t in TABLES:
		var path := "res://data/%s.json" % t
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null:
			push_error("DataCatalog: 无法打开 %s" % path)
			continue
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		if parsed is Dictionary:
			data[t] = parsed
		else:
			push_error("DataCatalog: JSON 解析失败 %s" % path)

func get_table(table: String) -> Array:
	var v: Variant = data.get(table, {}).get(table, [])
	return v if v is Array else []

func get_dict(table: String) -> Dictionary:
	return data.get(table, {})

func get_by_id(table: String, id_field: String, id_value: String) -> Dictionary:
	for row in get_table(table):
		if str(row.get(id_field, "")) == id_value:
			return row
	return {}

func validate() -> Array:
	var errors: Array = []
	for t in TABLES:
		if not data.has(t):
			errors.append("缺少数据表: %s" % t)
	if not errors.is_empty():
		return errors

	var rounds: Array = data["rounds"]["rounds"]
	var cards: Array = data["cards"]["cards"]
	var targets: Array = data["targets"]["targets"]
	var enemies: Array = data["enemies"]["enemies"]
	var upgrades: Array = data["upgrades"]["upgrades"]
	var skills: Array = data["meta_skills"]["meta_skills"]
	var endings: Array = data["endings"]["endings"]
	var rules: Dictionary = data["compiler_rules"]
	var combat_events_arr: Array = data["combat_events"]["combat_events"]

	var target_ids := _check_unique(errors, targets, "target_id", "targets")
	var enemy_ids := _check_unique(errors, enemies, "enemy_id", "enemies")
	var event_ids := _check_unique(errors, combat_events_arr, "event_id", "combat_events")
	_check_unique(errors, rounds, "round_id", "rounds")
	_check_unique(errors, cards, "card_id", "cards")
	_check_unique(errors, upgrades, "upgrade_id", "upgrades")
	_check_unique(errors, skills, "skill_id", "meta_skills")
	_check_unique(errors, endings, "ending_id", "endings")

	var tags: Dictionary = rules.get("tags", {})

	var expected_index := 1
	for r in rounds:
		var rid := str(r.get("round_id", ""))
		if int(r.get("round_index", -1)) != expected_index:
			errors.append("%s: round_index 应为 %d" % [rid, expected_index])
		expected_index += 1
		if int(r.get("chapter_index", 0)) < 1:
			errors.append("%s: chapter_index 必须 ≥ 1" % rid)
		var pool: Array = r.get("target_pool", [])
		if pool.is_empty():
			errors.append("%s: 缺少 target_pool" % rid)
		else:
			for tid in pool:
				if not target_ids.has(str(tid)):
					errors.append("%s: target_pool 引用缺失 %s" % [rid, str(tid)])
		if float(r.get("combat_duration", 0)) <= 0:
			errors.append("%s: combat_duration 必须为正" % rid)

	var known_behaviors := ["chase", "ranged", "reporter", "tracker"]
	for e in enemies:
		var eid := str(e.get("enemy_id", ""))
		if int(e.get("hp", 0)) <= 0:
			errors.append("%s: hp 必须为正" % eid)
		if float(e.get("speed", 0)) <= 0:
			errors.append("%s: speed 必须为正" % eid)
		if not known_behaviors.has(str(e.get("behavior", ""))):
			errors.append("%s: 未知 behavior %s" % [eid, str(e.get("behavior", ""))])

	for rule in rules.get("param_rules", []):
		var prid := str(rule.get("rule_id", ""))
		if not PARAM_KEYS.has(str(rule.get("param", ""))):
			errors.append("%s: 未知参数 %s" % [prid, str(rule.get("param", ""))])
		if str(rule.get("op", "")) != "below" and str(rule.get("op", "")) != "above":
			errors.append("%s: op 必须为 below/above" % prid)
		if not enemy_ids.has(str(rule.get("enemy", ""))):
			errors.append("%s: 敌人引用缺失 %s" % [prid, str(rule.get("enemy", ""))])

	for rule in rules.get("tag_rules", []):
		var trid := str(rule.get("rule_id", ""))
		if not tags.has(str(rule.get("tag", ""))):
			errors.append("%s: 未知标签 %s" % [trid, str(rule.get("tag", ""))])
		if not enemy_ids.has(str(rule.get("enemy", ""))):
			errors.append("%s: 敌人引用缺失 %s" % [trid, str(rule.get("enemy", ""))])

	for c in cards:
		var cid := str(c.get("card_id", ""))
		if not ["target", "story", "mechanic"].has(str(c.get("card_type", ""))):
			errors.append("%s: 未知 card_type %s" % [cid, str(c.get("card_type", ""))])
		if int(c.get("weight", 0)) < 1:
			errors.append("%s: weight 必须 ≥ 1" % cid)
		if int(c.get("cooldown_runs", 0)) < 1:
			errors.append("%s: cooldown_runs 必须 ≥ 1" % cid)
		var cmin := int(c.get("chapter_min", 1))
		var cmax := int(c.get("chapter_max", 99))
		if cmin < 1 or cmax < cmin:
			errors.append("%s: 章节区间非法 [%d, %d]" % [cid, cmin, cmax])
		for tid in c.get("target_ids", []):
			if not target_ids.has(str(tid)):
				errors.append("%s: target_ids 引用缺失 %s" % [cid, str(tid)])
		for rt in c.get("required_tags", []):
			if not tags.has(str(rt)):
				errors.append("%s: required_tags 未知标签 %s" % [cid, str(rt)])
		for bt in c.get("blocked_tags", []):
			if not tags.has(str(bt)):
				errors.append("%s: blocked_tags 未知标签 %s" % [cid, str(bt)])
		if str(c.get("card_type", "")) == "target" and (c.get("target_ids", []) as Array).is_empty():
			errors.append("%s: 目标卡必须配置 target_ids" % cid)
		var opts: Array = c.get("options", [])
		if opts.size() < 2:
			errors.append("%s: 选项不足 2 个" % cid)
		for opt in opts:
			var oid := str(opt.get("option_id", ""))
			var nonzero := 0
			var deltas: Dictionary = opt.get("deltas", {})
			for k in deltas:
				if not PARAM_KEYS.has(k):
					errors.append("%s/%s: 未知参数 %s" % [cid, oid, k])
				var dv := int(deltas[k])
				if absi(dv) > 100:
					errors.append("%s/%s: 参数变化越界 %s=%d" % [cid, oid, k, dv])
				if dv != 0:
					nonzero += 1
			if nonzero < 2:
				errors.append("%s/%s: 有效参数变化不足 2 项" % [cid, oid])
			if not tags.has(str(opt.get("tag", ""))):
				errors.append("%s/%s: 未知标签 %s" % [cid, oid, str(opt.get("tag", ""))])
			if opt.has("combat_event") and not event_ids.has(str(opt["combat_event"])):
				errors.append("%s/%s: combat_event 引用缺失 %s" % [cid, oid, str(opt["combat_event"])])

	for u in upgrades:
		var uid := str(u.get("upgrade_id", ""))
		var levels: Array = u.get("levels", [])
		if levels.size() != int(u.get("max_level", 0)):
			errors.append("%s: levels 数量与 max_level 不符" % uid)
		var ln := 1
		for l in levels:
			if int(l.get("level", -1)) != ln:
				errors.append("%s: level 编号应为 %d" % [uid, ln])
			ln += 1

	if skills.size() < 3:
		errors.append("meta_skills 不足 3 个，偶数轮成长无法三选一")

	var has_always := false
	var priorities := {}
	for e in endings:
		var eid2 := str(e.get("ending_id", ""))
		var p := int(e.get("priority", 99))
		if priorities.has(p):
			errors.append("%s: 结局优先级重复 %d" % [eid2, p])
		priorities[p] = true
		if str(e.get("condition", "")) == "always":
			has_always = true
	if not has_always:
		errors.append("endings 缺少 always 兜底结局")

	var known_kinds := ["fire_rate_mult", "spawn_wave", "like_mult", "remove_enemy", "enemy_speed_mult", "faction_war", "freeze", "purge", "troll_mode"]
	var known_rarity := ["common", "rare", "epic"]
	for ev in combat_events_arr:
		var evid := str(ev.get("event_id", ""))
		if not known_kinds.has(str(ev.get("kind", ""))):
			errors.append("%s: 未知 kind %s" % [evid, str(ev.get("kind", ""))])
		if not known_rarity.has(str(ev.get("rarity", ""))):
			errors.append("%s: 未知 rarity %s" % [evid, str(ev.get("rarity", ""))])
		var p: Dictionary = ev.get("params", {})
		match str(ev.get("kind", "")):
			"fire_rate_mult":
				if not p.has("mult") or not p.has("duration"):
					errors.append("%s: fire_rate_mult 需要 mult/duration" % evid)
			"spawn_wave":
				if not enemy_ids.has(str(p.get("enemy_id", ""))):
					errors.append("%s: spawn_wave 敌人引用缺失" % evid)
			"like_mult":
				if not p.has("mult") or not p.has("duration"):
					errors.append("%s: like_mult 需要 mult/duration" % evid)
				if p.has("wave_enemy") and not enemy_ids.has(str(p["wave_enemy"])):
					errors.append("%s: like_mult wave_enemy 引用缺失" % evid)
			"remove_enemy":
				if not enemy_ids.has(str(p.get("enemy_id", ""))):
					errors.append("%s: remove_enemy 敌人引用缺失" % evid)
			"enemy_speed_mult":
				if not p.has("mult") or not p.has("duration"):
					errors.append("%s: enemy_speed_mult 需要 mult/duration" % evid)
			"faction_war":
				if not p.has("count"):
					errors.append("%s: faction_war 需要 count" % evid)
			"freeze":
				if not p.has("duration"):
					errors.append("%s: freeze 需要 duration" % evid)
			"purge":
				if not p.has("ratio"):
					errors.append("%s: purge 需要 ratio" % evid)
			"troll_mode":
				if not p.has("speed_mult") or not p.has("like_mult") or not p.has("duration"):
					errors.append("%s: troll_mode 需要 speed_mult/like_mult/duration" % evid)

	var tuning: Dictionary = data["tuning"]["tuning"]
	var required_tuning := {
		"player": ["base_hp", "move_speed", "invuln_time"],
		"attack": ["base_damage", "base_interval", "bullet_speed", "attack_range"],
		"spawn": ["late_acceleration", "late_min_factor", "max_enemies"],
		"compiler": ["reward_rumor_div", "reward_accuracy_div", "budget_rumor_div", "budget_exposure_div", "risk_tag_bonus", "risk_levels"],
		"settlement": ["credibility_div", "controversy_div", "failed_fame_factor", "failed_exposure"],
		"leveling": ["xp_base", "xp_growth"],
		"battle_misc": ["report_escape_exposure"],
	}
	for section in required_tuning:
		if not tuning.has(section):
			errors.append("tuning 缺少分组 %s" % str(section))
			continue
		for key in required_tuning[section]:
			if not tuning[section].has(key):
				errors.append("tuning.%s 缺少 %s" % [str(section), str(key)])
			elif str(key) == "risk_levels":
				var rl: Array = tuning[section][key]
				if rl.size() != 3 or float(rl[0]) >= float(rl[1]) or float(rl[1]) >= float(rl[2]):
					errors.append("tuning.compiler.risk_levels 必须为严格递增的 3 个阈值")
			elif float(tuning[section][key]) <= 0.0:
				errors.append("tuning.%s.%s 必须为正" % [str(section), str(key)])

	return errors

func _check_unique(errors: Array, rows: Array, id_field: String, table: String) -> Array:
	var seen := {}
	var ids: Array = []
	for row in rows:
		var id := str(row.get(id_field, ""))
		if id == "":
			errors.append("%s: 存在空 %s" % [table, id_field])
		elif seen.has(id):
			errors.append("%s: %s 重复 %s" % [table, id_field, id])
		else:
			seen[id] = true
			ids.append(id)
	return ids
