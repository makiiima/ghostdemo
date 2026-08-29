class_name Settlement
extends RefCounted
## 纯逻辑：结算。幂等（同输入同产出），战斗结果 → 长期指标变化 + 因果轨迹。

static func settle(battle_result: Dictionary, draft: Dictionary, skill_defs: Array) -> Dictionary:
	var params: Dictionary = draft.get("params", {})
	var accuracy := int(params.get("accuracy", 0))
	var rumor := int(params.get("rumor", 0))
	var failed := bool(battle_result.get("failed", false))

	var fame := int(round(float(battle_result.get("likes", 0)) * float(battle_result.get("reward_multiplier", 1.0))))
	var cred := int(round(float(accuracy - 50) / 8.0))
	var cont := int(round(float(rumor - 50) / 8.0))
	var expo := int(ceil(float(battle_result.get("exposure_gained", 0)) * _exposure_mult(skill_defs)))
	if failed:
		fame = int(fame * 0.5)
		expo += 3

	var causes: Array = []
	if failed:
		causes.append("舆情失控：人气收益减半，暴露风险+3")
	for line in battle_result.get("cause_lines", []):
		causes.append(str(line))
	causes.append("准确度%d → 信誉%+d" % [accuracy, cred])
	causes.append("造谣度%d → 争议%+d" % [rumor, cont])

	return {
		"deltas": { "fame": fame, "credibility": cred, "controversy": cont, "exposure": expo },
		"cause_lines": causes.slice(0, 5),
		"failed": failed,
	}

static func _exposure_mult(skill_defs: Array) -> float:
	for s in skill_defs:
		var eff = s.get("effect", {})
		if eff is Dictionary and eff.has("exposure_mult"):
			return float(eff["exposure_mult"])
	return 1.0
