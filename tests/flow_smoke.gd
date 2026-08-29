extends Node
## 流程冒烟测试（无头运行整个游戏逻辑，不含战斗场景实时部分）：
## Godot --headless --path . res://tests/flow_smoke.tscn

func _ready() -> void:
	var failures := 0
	Campaign.new_game(42)
	print("seed=", Campaign.state["campaign_seed"])

	while not Campaign.is_final_round_done():
		var r := int(Campaign.state["round_index"])
		Campaign.draw_choices()
		var slot_types: Array = Campaign.current_draft()["slot_types"]
		failures += _check(slot_types.size() == 6, "第%d轮共6个槽位" % r)
		for i in Campaign.DRAFT_SLOTS:
			var card := Campaign.current_card(i)
			failures += _check(not card.is_empty(), "第%d轮槽位%d有卡" % [r, i])
			if card.is_empty():
				continue
			var opt: Dictionary = card["options"][0]
			Campaign.apply_option(i, str(opt["option_id"]))
		failures += _check(Campaign.all_chosen(), "第%d轮草稿完成" % r)

		var config := Campaign.compile_preview()
		failures += _check(str(config["config_hash"]) != "", "第%d轮编译哈希非空" % r)
		var s := 0
		for id in config["enemy_weights"]:
			s += int(config["enemy_weights"][id])
		failures += _check(s > 0, "第%d轮敌权重和>0" % r)
		print("第%d轮: 参数=%s 风险=%s 倍率=%.2f 主敌=%s" % [
			r, Campaign.current_draft()["params"], str(config["risk_level"]),
			float(config["reward_multiplier"]), str(config["preview_enemies"][0]["name"]),
		])

		Campaign.record_battle_result({
			"likes": 30 + r * 5, "kills": 20 + r * 3, "level": 2 + r,
			"exposure_gained": r, "failed": r == 3, "reward_multiplier": float(config["reward_multiplier"]),
			"cause_lines": config["cause_lines"],
		})
		var result := Campaign.settle_round()
		failures += _check(not result["deltas"].is_empty(), "第%d轮结算有产出" % r)
		print("  结算: %s 失控=%s" % [result["deltas"], str(result["failed"])])

		if Campaign.is_growth_round():
			var opts := Campaign.growth_options()
			failures += _check(opts.size() == 3 and str(opts[0]["skill_id"]) != "", "第%d轮后成长三选一" % r)
			print("  成长: %s / %s / %s" % [opts[0]["name"], opts[1]["name"], opts[2]["name"]])
			Campaign.apply_growth(str(opts[0]["skill_id"]))
		Campaign.advance_round()

	failures += _check(int(Campaign.state["round_index"]) == Campaign.total_rounds(), "轮次推进到末轮")
	var ending := EndingResolver.resolve(DataCatalog.get_table("endings"), Campaign.state["stats"])
	print("结局: %s（%s）" % [str(ending["name"]), str(ending["ending_id"])])
	print("最终档案: %s" % str(Campaign.state["stats"]))

	Campaign.finish_game()
	failures += _check(bool(Campaign.state.get("finished", false)), "结束标记写入")

	if failures == 0:
		print("FLOW SMOKE PASSED")
		get_tree().quit(0)
	else:
		printerr("FLOW SMOKE FAILED: %d" % failures)
		get_tree().quit(1)

func _check(cond: bool, msg: String) -> int:
	if not cond:
		printerr("FAIL: " + msg)
		return 1
	return 0
