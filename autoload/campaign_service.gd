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
		"current_draft": null,
		"last_battle_result": null,
		"last_settlement": null,
	}

func total_rounds() -> int:
	return DataCatalog.get_table("rounds").size()

func current_round() -> Dictionary:
	return DataCatalog.get_by_id("rounds", "round_id", "round_%02d" % int(state["round_index"]))

func target_def() -> Dictionary:
	return DataCatalog.get_by_id("targets", "target_id", str(current_round().get("target_id", "")))

func is_final_round_done() -> bool:
	return int(state["round_index"]) >= total_rounds()

func is_growth_round() -> bool:
	return int(state["round_index"]) % 2 == 0 and not is_final_round_done()

# --- 随机流：campaign_seed 派生，禁止使用引擎全局随机 ---

func rng_for(stream: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:%d:%s" % [int(state["campaign_seed"]), int(state["round_index"]), stream])
	return rng

# --- 抽卡与草稿 ---

func draw_choices() -> Dictionary:
	var rng := rng_for("card")
	var history: Array = []
	var r := int(state["round_index"])
	for i in range(maxi(1, r - 2), r):
		history.append(state["card_history"].get(str(i), []))
	var result := CardDraw.draw_choices(DataCatalog.get_table("cards"), int(rng.seed), history)
	# 新草稿开始：清除上一轮残留，保证重玩同轮可重新战斗与结算
	state["last_settlement"] = null
	state["last_battle_result"] = null
	state["current_draft"] = {
		"params": { "accuracy": START_PARAM, "professionalism": START_PARAM, "rumor": START_PARAM, "value": START_PARAM },
		"tags": [],
		"choices": [],
		"picks": result["picks"],
		"warnings": result["warnings"],
		"reroll_used": false,
	}
	return result

func current_draft() -> Dictionary:
	return state.get("current_draft", {})

func apply_option(slot_index: int, option_id: String) -> void:
	var d := current_draft()
	if d.is_empty():
		return
	var pick: Dictionary = d["picks"][slot_index]
	for opt in pick["card"]["options"]:
		if str(opt["option_id"]) == option_id:
			for k in opt["deltas"]:
				d["params"][k] = clampi(int(d["params"][k]) + int(opt["deltas"][k]), 0, 100)
			d["tags"].append(str(opt["tag"]))
			d["choices"].append({ "slot_index": slot_index, "card_id": str(pick["card"]["card_id"]), "option_id": option_id })
			return

func all_chosen() -> bool:
	return current_draft().get("choices", []).size() >= DRAFT_SLOTS

func has_reroll() -> bool:
	return has_skill("skill_source_habit") and not bool(current_draft().get("reroll_used", false))

func reroll_slot(slot_index: int) -> bool:
	if not has_reroll():
		return false
	var d := current_draft()
	var slot_type := str(d["picks"][slot_index]["slot_type"])
	var used := {}
	for p in d["picks"]:
		used[str(p["card"]["card_id"])] = true
	for c in d["choices"]:
		used[str(c["card_id"])] = true
	var cands: Array = []
	for c in DataCatalog.get_table("cards"):
		if used.has(str(c["card_id"])):
			continue
		if slot_type == "free" or str(c.get("card_type", "free")) == slot_type:
			cands.append(c)
	if cands.is_empty():
		return false
	var rng := rng_for("card_reroll")
	var card: Dictionary = cands[rng.randi_range(0, cands.size() - 1)]
	d["picks"][slot_index] = { "card": card, "slot_type": slot_type }
	d["reroll_used"] = true
	return true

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
		DataCatalog.get_dict("compiler_rules"), _enemy_defs()
	)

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
	var result := Settlement.settle(state["last_battle_result"], draft_core(), skill_defs())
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
	for p in current_draft().get("picks", []):
		ids.append(str(p["card"]["card_id"]))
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
