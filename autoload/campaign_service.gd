extends Node
## 战役服务：新档、长期状态、轮次上下文、抽卡、草稿应用、成长。不做 UI。

const START_PARAM := 35
const DRAFT_SLOTS := 6

var state: Dictionary = {}

func has_game() -> bool:
	return not state.is_empty()

func new_game(seed_value: int = -1) -> void:
	state = {
		"version": 1,
		"campaign_seed": seed_value if seed_value >= 0 else int(Time.get_unix_time_from_system()),
		"round_index": 1,
		"stats": { "fame": 0, "credibility": 0, "controversy": 0, "corporate": 0, "exposure": 0, "likes_total": 0 },
		"skills": [],
		"card_history": {},
		"round_targets": {},
		"current_draft": null,
		"last_battle_result": null,
		"last_settlement": null,
	}

func total_rounds() -> int:
	return DataCatalog.get_table("rounds").size()

func current_round() -> Dictionary:
	return DataCatalog.get_by_id("rounds", "round_id", "round_%02d" % int(state["round_index"]))

func target_def() -> Dictionary:
	return DataCatalog.get_by_id("targets", "target_id", resolve_target())

## 从轮次候选池随机决定本轮受众（种子派生，结果写档固化）。
func resolve_target() -> String:
	var r := current_round()
	var pool: Array = r.get("target_pool", [])
	if pool.is_empty():
		pool = [str(r.get("target_id", "FACTION_A"))]
	var key := str(state["round_index"])
	if not state.get("round_targets", {}).has(key):
		var rng := rng_for("target")
		state["round_targets"] = state.get("round_targets", {})
		state["round_targets"][key] = str(pool[rng.randi_range(0, pool.size() - 1)])
		SaveService.save_campaign(state)
	return str(state["round_targets"][key])

func is_final_round_done() -> bool:
	return int(state["round_index"]) >= total_rounds()

func is_growth_round() -> bool:
	return int(state["round_index"]) % 2 == 0 and not is_final_round_done()

# --- 随机流：campaign_seed 派生，禁止使用引擎全局随机 ---

func rng_for(stream: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:%d:%s" % [int(state["campaign_seed"]), int(state["round_index"]), stream])
	return rng

# --- 抽卡与草稿（按槽位惰性抽卡：前面卡写入的标签会影响后面卡的候选） ---

func draw_choices() -> Dictionary:
	# 新草稿开始：清除上一轮残留，保证重玩同轮可重新战斗与结算
	state["last_settlement"] = null
	state["last_battle_result"] = null
	var slot_types: Array = CardDraw.SLOT_ORDER.duplicate()
	var rng := rng_for("card")
	for i in range(slot_types.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = slot_types[i]
		slot_types[i] = slot_types[j]
		slot_types[j] = tmp
	state["current_draft"] = {
		"params": { "accuracy": START_PARAM, "professionalism": START_PARAM, "rumor": START_PARAM, "value": START_PARAM },
		"tags": [],
		"choices": [],
		"slot_types": slot_types,
		"drawn": {},
		"draw_count": 0,
		"reroll_used": false,
	}
	return {}

func current_draft() -> Dictionary:
	return state.get("current_draft", {})

## 取指定槽位的卡；首次访问时按当前状态惰性抽取并缓存。
func current_card(slot_index: int) -> Dictionary:
	var d := current_draft()
	if d.is_empty() or slot_index < 0 or slot_index >= d["slot_types"].size():
		return {}
	if d["drawn"].has(slot_index):
		return d["drawn"][slot_index]
	var card := _draw_card_for(str(d["slot_types"][slot_index]))
	if card.is_empty():
		card = _draw_card_for("any")
	if card.is_empty():
		push_warning("Campaign: 槽位 %d 无可用卡（数据池不足，属数据错误）" % slot_index)
	d["drawn"][slot_index] = card
	d["draw_count"] = int(d["draw_count"]) + 1
	return card

func _draw_card_for(slot_type: String) -> Dictionary:
	var d := current_draft()
	var used := {}
	for k in d["drawn"]:
		var c: Dictionary = d["drawn"][k]
		if not c.is_empty():
			used[str(c["card_id"])] = true
	var ctx := {
		"chapter_index": int(current_round().get("chapter_index", 1)),
		"target_id": resolve_target(),
		"tags": d.get("tags", []),
	}
	var seed := int(rng_for("card").seed) + int(d["draw_count"]) * 7919
	return CardDraw.draw_one(DataCatalog.get_table("cards"), ctx, used, _cooldown_banned(), slot_type, seed)

## 跨轮冷却：cooldown_runs=3 表示用过的卡在接下来 2 轮内不可再出现。
func _cooldown_banned() -> Dictionary:
	var banned := {}
	var r := int(state["round_index"])
	for round_key in state["card_history"]:
		var age := r - int(round_key)
		if age < 1:
			continue
		for cid in state["card_history"][round_key]:
			if age < _card_cooldown(str(cid)):
				banned[str(cid)] = true
	return banned

func _card_cooldown(card_id: String) -> int:
	for c in DataCatalog.get_table("cards"):
		if str(c["card_id"]) == card_id:
			return int(c.get("cooldown_runs", 3))
	return 3

func apply_option(slot_index: int, option_id: String) -> void:
	var d := current_draft()
	if d.is_empty():
		return
	var card: Dictionary = d["drawn"].get(slot_index, {})
	if card.is_empty():
		return
	for opt in card["options"]:
		if str(opt["option_id"]) == option_id:
			for k in opt["deltas"]:
				d["params"][k] = clampi(int(d["params"][k]) + int(opt["deltas"][k]), 0, 100)
			d["tags"].append(str(opt["tag"]))
			d["choices"].append({ "slot_index": slot_index, "card_id": str(card["card_id"]), "option_id": option_id })
			return

func all_chosen() -> bool:
	return current_draft().get("choices", []).size() >= DRAFT_SLOTS

func has_reroll() -> bool:
	return has_skill("skill_source_habit") and not bool(current_draft().get("reroll_used", false))

func reroll_slot(slot_index: int) -> bool:
	if not has_reroll():
		return false
	var d := current_draft()
	d["drawn"].erase(slot_index)
	d["reroll_used"] = true
	return not current_card(slot_index).is_empty()

func draft_core() -> Dictionary:
	var d := current_draft()
	return { "params": d.get("params", {}), "tags": d.get("tags", []), "choices": d.get("choices", []) }

func snapshot() -> Dictionary:
	return {
		"exposure": int(state["stats"].get("exposure", 0)),
		"skills": state.get("skills", []),
		"round_index": int(state["round_index"]),
		"round_seed": rng_for("combat").seed,
	}

func compile_preview() -> Dictionary:
	return BattleCompiler.compile(
		current_round(), target_def(), draft_core(), snapshot(),
		DataCatalog.get_dict("compiler_rules"), _enemy_defs(), tuning()
	)

func tuning() -> Dictionary:
	return DataCatalog.get_dict("tuning").get("tuning", {})

## 收集本轮草稿已选选项绑定的战斗事件（去重，按选择顺序）。
func draft_events() -> Array:
	var d := current_draft()
	if d.is_empty():
		return []
	var by_id := {}
	for e in DataCatalog.get_table("combat_events"):
		by_id[str(e["event_id"])] = e
	var out: Array = []
	var seen := {}
	for c in d.get("choices", []):
		var opt := _option_def(str(c.get("card_id", "")), str(c.get("option_id", "")))
		if opt.is_empty() or not opt.has("combat_event"):
			continue
		var eid := str(opt["combat_event"])
		if by_id.has(eid) and not seen.has(eid):
			seen[eid] = true
			out.append(by_id[eid])
	return out

func _option_def(card_id: String, option_id: String) -> Dictionary:
	for c in DataCatalog.get_table("cards"):
		if str(c["card_id"]) == card_id:
			for opt in c.get("options", []):
				if str(opt["option_id"]) == option_id:
					return opt
	return {}

func _enemy_defs() -> Dictionary:
	var defs := {}
	for e in DataCatalog.get_table("enemies"):
		defs[str(e["enemy_id"])] = e
	return defs

# --- 战斗结果与结算 ---

func record_battle_result(result: Dictionary) -> void:
	state["last_battle_result"] = result

func settle_round() -> Dictionary:
	if state.get("last_settlement") != null:
		return state["last_settlement"]
	var result := Settlement.settle(state["last_battle_result"], draft_core(), skill_defs(), tuning())
	var battle: Dictionary = state["last_battle_result"]
	result["battle"] = {
		"likes": int(battle.get("likes", 0)),
		"kills": int(battle.get("kills", 0)),
		"level": int(battle.get("level", 1)),
	}
	var s: Dictionary = state["stats"]
	s["fame"] = int(s.get("fame", 0)) + int(result["deltas"]["fame"])
	s["credibility"] = int(s.get("credibility", 0)) + int(result["deltas"]["credibility"])
	s["controversy"] = int(s.get("controversy", 0)) + int(result["deltas"]["controversy"])
	s["exposure"] = maxi(0, int(s.get("exposure", 0)) + int(result["deltas"]["exposure"]))
	s["likes_total"] = int(s.get("likes_total", 0)) + int(battle.get("likes", 0))
	var ids: Array = []
	for k in current_draft().get("drawn", {}):
		var c: Dictionary = current_draft()["drawn"][k]
		if not c.is_empty():
			ids.append(str(c["card_id"]))
	state["card_history"][str(state["round_index"])] = ids
	state["last_settlement"] = result
	state["current_draft"] = null
	state["last_battle_result"] = null
	SaveService.save_campaign(state)
	return result

# --- 永久成长 ---

func has_skill(skill_id: String) -> bool:
	return state.get("skills", []).has(skill_id)

func skill_defs() -> Array:
	var defs: Array = []
	for sid in state.get("skills", []):
		for s in DataCatalog.get_table("meta_skills"):
			if str(s["skill_id"]) == str(sid):
				defs.append(s)
	return defs

func growth_options() -> Array:
	var owned: Array = state.get("skills", [])
	var pool: Array = []
	for s in DataCatalog.get_table("meta_skills"):
		if not owned.has(str(s["skill_id"])):
			pool.append(s)
	var rng := rng_for("meta")
	var picks: Array = []
	while picks.size() < 3 and not pool.is_empty():
		picks.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	while picks.size() < 3:
		picks.append({ "skill_id": "", "name": "已无可学技能", "desc": "技能池已空", "effect": {} })
	return picks

func apply_growth(skill_id: String) -> void:
	if str(skill_id) == "":
		return
	state["skills"].append(str(skill_id))
	SaveService.save_campaign(state)

# --- 流程推进 ---

func advance_round() -> void:
	if not is_final_round_done():
		state["round_index"] = int(state["round_index"]) + 1
		state["last_settlement"] = null
		SaveService.save_campaign(state)

func finish_game() -> void:
	state["finished"] = true
	SaveService.save_campaign(state)
