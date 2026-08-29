extends SceneTree
## 最小断言单元测试（无场景）：
## godot --headless --path . --script res://tests/test_core.gd

var failures := 0

func _initialize() -> void:
	_test_clamp()
	_test_draw_reproducible()
	_test_draw_slots()
	_test_compiler_deterministic()
	_test_compiler_param_changes_weights()
	_test_settlement_idempotent()
	_test_ending_unique()

	if failures == 0:
		print("ALL TESTS PASSED")
		quit(0)
	else:
		printerr("%d TEST(S) FAILED" % failures)
		quit(1)

func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		printerr("FAIL: " + msg)

func _load_table(table: String, key: String) -> Array:
	var f := FileAccess.open("res://data/%s.json" % table, FileAccess.READ)
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed[key]

func _test_clamp() -> void:
	check(clampi(200 + 5, 0, 100) == 100, "参数 clamp 上界")
	check(clampi(10 - 50, 0, 100) == 0, "参数 clamp 下界")

func _test_draw_reproducible() -> void:
	var cards := _load_table("cards", "cards")
	var a := CardDraw.draw_choices(cards, 12345, [])
	var b := CardDraw.draw_choices(cards, 12345, [])
	var ids_a: Array = []
	var ids_b: Array = []
	for p in a["picks"]:
		ids_a.append(str(p["card"]["card_id"]))
	for p in b["picks"]:
		ids_b.append(str(p["card"]["card_id"]))
	check(ids_a == ids_b, "同 Seed 抽卡序列一致")

func _test_draw_slots() -> void:
	var cards := _load_table("cards", "cards")
	var r := CardDraw.draw_choices(cards, 777, [])
	var picks: Array = r["picks"]
	check(picks.size() == 6, "每轮抽 6 张")
	var types := {}
	var ids := {}
	for p in picks:
		types[str(p["slot_type"])] = true
		ids[str(p["card"]["card_id"])] = true
	check(types.has("target") and types.has("story") and types.has("mechanic"), "每轮含目标/剧情/机制卡各1")
	check(ids.size() == 6, "同轮卡不重复")
	# 排除最近两轮
	var used := []
	for p in picks:
		used.append(str(p["card"]["card_id"]))
	var r2 := CardDraw.draw_choices(cards, 888, [used])
	for p in r2["picks"]:
		check(not used.has(str(p["card"]["card_id"])), "历史轮次卡被排除")

func _make_compiler_args(rumor: int) -> Array:
	var rounds := _load_table("rounds", "rounds")
	var targets := _load_table("targets", "targets")
	var enemies := _load_table("enemies", "enemies")
	var rules: Dictionary = JSON.parse_string(FileAccess.open("res://data/compiler_rules.json", FileAccess.READ).get_as_text())
	var enemy_defs := {}
	for e in enemies:
		enemy_defs[str(e["enemy_id"])] = e
	var draft := {
		"params": { "accuracy": 60, "professionalism": 55, "rumor": rumor, "value": 40 },
		"tags": ["cited_source"],
		"choices": [],
	}
	var snapshot := { "exposure": 0, "skills": [], "round_index": 1, "round_seed": 42 }
	return [rounds[0], targets[0], draft, snapshot, rules, enemy_defs]

func _test_compiler_deterministic() -> void:
	var args := _make_compiler_args(30)
	var a: Dictionary = BattleCompiler.compile(args[0], args[1], args[2], args[3], args[4], args[5])
	var b: Dictionary = BattleCompiler.compile(args[0], args[1], args[2], args[3], args[4], args[5])
	check(str(a["config_hash"]) == str(b["config_hash"]), "同输入编译器哈希一致")
	check(a["enemy_weights"] == b["enemy_weights"], "同输入敌权重一致")

func _test_compiler_param_changes_weights() -> void:
	var la := _make_compiler_args(30)
	var ha := _make_compiler_args(90)
	var low: Dictionary = BattleCompiler.compile(la[0], la[1], la[2], la[3], la[4], la[5])
	var high: Dictionary = BattleCompiler.compile(ha[0], ha[1], ha[2], ha[3], ha[4], ha[5])
	var w_low: Dictionary = low["enemy_weights"]
	var w_high: Dictionary = high["enemy_weights"]
	check(int(w_high.get("report_bot", 0)) > int(w_low.get("report_bot", 0)), "高造谣度 → 举报机权重上升")
	check(str(low["risk_level"]) != str(high["risk_level"]) or float(high["reward_multiplier"]) > float(low["reward_multiplier"]), "风险/收益随参数变化")
	var s1 := 0
	for id in w_low:
		s1 += int(w_low[id])
	check(s1 > 0, "敌权重总和为正")

func _test_settlement_idempotent() -> void:
	var battle := { "likes": 40, "kills": 30, "level": 3, "exposure_gained": 4, "failed": false, "reward_multiplier": 1.25, "cause_lines": ["测试因果"] }
	var draft := { "params": { "accuracy": 70, "professionalism": 50, "rumor": 60, "value": 40 }, "tags": [], "choices": [] }
	var a := Settlement.settle(battle, draft, [])
	var b := Settlement.settle(battle, draft, [])
	check(a["deltas"] == b["deltas"], "结算幂等")
	check(int(a["deltas"]["fame"]) == 50, "点赞×倍率计算正确")

func _test_ending_unique() -> void:
	var endings := _load_table("endings", "endings")
	var e1 := EndingResolver.resolve(endings, { "exposure": 20, "likes_total": 200 })
	check(str(e1["ending_id"]) == "ENDING_DOXXED", "高暴露优先判开盒结局")
	var e2 := EndingResolver.resolve(endings, { "exposure": 0, "likes_total": 200 })
	check(str(e2["ending_id"]) == "ENDING_KOL", "高点赞判KOL结局")
	var e3 := EndingResolver.resolve(endings, { "exposure": 0, "likes_total": 0 })
	check(str(e3["ending_id"]) == "ENDING_MVP", "兜底结局存在")
