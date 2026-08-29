class_name BattleCompiler
extends RefCounted
## 纯逻辑：发布编译器。同输入必须同输出（确定性）。
## 固定顺序：目标基础 → 四参数 → 标签 → 清理 → 预览 → 轨迹。

static func compile(round_def: Dictionary, target_def: Dictionary, draft: Dictionary,
		snapshot: Dictionary, rules: Dictionary, enemy_defs: Dictionary, tuning: Dictionary = {}) -> Dictionary:
	var comp: Dictionary = tuning.get("compiler", {})
	var weights := {}
	var base: Dictionary = target_def.get("base_weights", {})
	for id in base:
		weights[id] = int(base[id])

	var params: Dictionary = draft.get("params", {})
	var tags: Array = draft.get("tags", [])
	var causes: Array = []

	_apply_rule_list(rules.get("param_rules", []), params, tags, weights, causes, false)
	_apply_rule_list(rules.get("tag_rules", []), params, tags, weights, causes, true)
	# 目标群体专属规则（同一 schema，叠加在全局规则之后）
	var exclusive: Dictionary = target_def.get("exclusive_rules", {})
	_apply_rule_list(exclusive.get("param_rules", []), params, tags, weights, causes, false)
	_apply_rule_list(exclusive.get("tag_rules", []), params, tags, weights, causes, true)

	for id in weights.keys():
		weights[id] = maxi(0, int(weights[id]))

	var total := 0
	for id in weights:
		total += int(weights[id])
	if total <= 0:
		weights = { "casual_comment": 10 }
		causes.append({ "cause": "所有敌权重被清零：兜底生成路人评论", "impact": 0 })

	var rumor := int(params.get("rumor", 0))
	var accuracy := int(params.get("accuracy", 0))
	var exposure := int(snapshot.get("exposure", 0))

	var budget := float(round_def.get("budget_base", 10.0)) + rumor / float(comp.get("budget_rumor_div", 10.0)) + exposure / float(comp.get("budget_exposure_div", 5.0))
	var reward := 1.0 + rumor / float(comp.get("reward_rumor_div", 120.0)) + maxf(0.0, float(accuracy - 50)) / float(comp.get("reward_accuracy_div", 200.0))

	var risk := rumor * 0.5 + exposure * 2.0
	if tags.has("unverified_claim"):
		risk += float(comp.get("risk_tag_bonus", 8.0))
	var risk_levels: Array = comp.get("risk_levels", [15.0, 30.0, 45.0])
	var risk_level := "低"
	if risk >= float(risk_levels[2]):
		risk_level = "极高"
	elif risk >= float(risk_levels[1]):
		risk_level = "高"
	elif risk >= float(risk_levels[0]):
		risk_level = "中"

	var preview_list := []
	for id in weights:
		var edef: Dictionary = enemy_defs.get(id, {})
		var ename := str(edef.get("name", id))
		preview_list.append({ "enemy_id": id, "name": ename, "weight": int(weights[id]) })
	preview_list.sort_custom(func(a, b): return int(a["weight"]) > int(b["weight"]))
	var top: Array = preview_list.slice(0, 3)

	causes.sort_custom(func(a, b): return absi(int(a["impact"])) > absi(int(b["impact"])))
	var cause_lines: Array = []
	for c in causes.slice(0, 4):
		cause_lines.append(str(c["cause"]))

	var hash_src := JSON.stringify({
		"weights": weights,
		"budget": budget,
		"reward": reward,
		"seed": int(snapshot.get("round_seed", 0)),
	})

	return {
		"enemy_weights": weights,
		"budget": budget,
		"reward_multiplier": reward,
		"spawn_interval": clampf(2.4 - budget * 0.06, 0.6, 2.6),
		"risk_level": risk_level,
		"preview_enemies": top,
		"cause_lines": cause_lines,
		"config_hash": str(hash(hash_src)),
	}

static func _apply_rule_list(rule_list: Array, params: Dictionary, tags: Array, weights: Dictionary, causes: Array, is_tag: bool) -> void:
	for rule in rule_list:
		var triggered := false
		if is_tag:
			triggered = tags.has(str(rule["tag"]))
		else:
			var v := int(params.get(str(rule["param"]), 0))
			var threshold := int(rule["threshold"])
			triggered = (v < threshold) if str(rule["op"]) == "below" else (v > threshold)
		if triggered:
			var eid := str(rule["enemy"])
			weights[eid] = int(weights.get(eid, 0)) + int(rule["weight_add"])
			causes.append({ "cause": str(rule["cause"]), "impact": int(rule["weight_add"]) })
