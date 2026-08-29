extends SceneTree
## 最小断言单元测试（无场景）：
## godot --headless --path . --script res://tests/test_core.gd

var failures := 0

func _initialize() -> void:
	_test_clamp()
	_test_draw_reproducible()
	_test_draw_slots()
	_test_draw_gating()
	_test_draw_weight()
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
	var ctx := { "chapter_index": 1, "target_id": "FACTION_A", "tags": [] }
	var a := CardDraw.draw_one(cards, ctx, {}, {}, "target", 12345)
	var b := CardDraw.draw_one(cards, ctx, {}, {}, "target", 12345)
	check(not a.is_empty() and str(a["card_id"]) == str(b["card_id"]), "同 Seed 抽卡结果一致")

func _test_draw_slots() -> void:
	var cards := _load_table("cards", "cards")
	var ctx := { "chapter_index": 1, "target_id": "FACTION_A", "tags": [] }
	var used := {}
	var types := {}
	for st in ["target", "story", "mechanic", "free", "free", "free"]:
		var c := CardDraw.draw_one(cards, ctx, used, {}, st, 1000 + used.size() * 7919)
		check(not c.is_empty(), "槽位 %s 能抽到卡" % st)
		if c.is_empty():
			continue
		types[str(c["card_type"])] = true
		used[str(c["card_id"])] = true
	check(used.size() == 6, "同轮 6 卡不重复")
	check(types.has("target") and types.has("story") and types.has("mechanic"), "每轮含目标/剧情/机制卡")

func _test_draw_gating() -> void:
	var cards := _load_table("cards", "cards")
	var ctx := { "chapter_index": 1, "target_id": "FACTION_A", "tags": [] }
	# 跨轮冷却：封禁所有目标卡后，target 槽位只能靠 any 兑底
	var banned := {}
	for c in cards:
		if str(c["card_type"]) == "target":
			banned[str(c["card_id"])] = true
	for seed_i in 20:
		var c := CardDraw.draw_one(cards, ctx, {}, banned, "target", seed_i)
		check(c.is_empty(), "封禁后 target 槽位无候选（不静默换类型）")
		break
	# required_tags：未满足前置的卡不可入选
	var gating := CardDraw.eligible(cards, { "chapter_index": 1, "target_id": "FACTION_A", "tags": [] }, {}, {}, "mechanic")
	for c in gating:
		check(str(c["card_id"]) != "card_m01", "required_tags 未满足时 card_m01 不入选")
	var gated_on := CardDraw.eligible(cards, { "chapter_index": 1, "target_id": "FACTION_A", "tags": ["hot_topic"] }, {}, {}, "mechanic")
	var found := false
	for c in gated_on:
		if str(c["card_id"]) == "card_m01":
			found = true
	check(found, "满足 required_tags 后 card_m01 入选")
	# 章节门控
	var late := CardDraw.eligible(cards, { "chapter_index": 99, "target_id": "FACTION_A", "tags": [] }, {}, {}, "target")
	check(late.is_empty(), "章节超出 chapter_max 时无候选")

func _test_draw_weight() -> void:
	var cards := [
		{ "card_id": "light", "card_type": "free", "chapter_min": 1, "chapter_max": 99, "target_ids": [], "required_tags": [], "blocked_tags": [], "weight": 1 },
		{ "card_id": "heavy", "card_type": "free", "chapter_min": 1, "chapter_max": 99, "target_ids": [], "required_tags": [], "blocked_tags": [], "weight": 99 },
	]
	var heavy := 0
	for i in 100:
		var c := CardDraw.draw_one(cards, { "chapter_index": 1, "target_id": "", "tags": [] }, {}, {}, "free", i * 7919 + 3)
		if str(c["card_id"]) == "heavy":
			heavy += 1
	check(heavy > 80, "带权抽取偏向高权重（heavy=%d/100）" % heavy)

func _make_compiler_args(rumor: int) -> Array:
	var rounds := _load_table("rounds", "rounds")
	var targets := _load_table("targets", "targets")
	var enemies := _load_table("enemies", "enemies")
	var rules: Dictionary = JSON.parse_string(FileAccess.open("res://data/compiler_rules.json", FileAccess.READ).get_as_text())
	var tuning: Dictionary = JSON.parse_string(FileAccess.open("res://data/tuning.json", FileAccess.READ).get_as_text())["tuning"]
	var enemy_defs := {}
	for e in enemies:
		enemy_defs[str(e["enemy_id"])] = e
	var draft := {
		"params": { "accuracy": 60, "professionalism": 55, "rumor": rumor, "value": 40 },
		"tags": ["cited_source"],
		"choices": [],
	}
	var snapshot := { "exposure": 0, "skills": [], "round_index": 1, "round_seed": 42 }
	return [rounds[0], targets[0], draft, snapshot, rules, enemy_defs, tuning]

func _test_compiler_deterministic() -> void:
	var args := _make_compiler_args(30)
	var a: Dictionary = BattleCompiler.compile(args[0], args[1], args[2], args[3], args[4], args[5], args[6])
	var b: Dictionary = BattleCompiler.compile(args[0], args[1], args[2], args[3], args[4], args[5], args[6])
	check(str(a["config_hash"]) == str(b["config_hash"]), "同输入编译器哈希一致")
	check(a["enemy_weights"] == b["enemy_weights"], "同输入敌权重一致")

func _test_compiler_param_changes_weights() -> void:
	var la := _make_compiler_args(30)
	var ha := _make_compiler_args(90)
	var low: Dictionary = BattleCompiler.compile(la[0], la[1], la[2], la[3], la[4], la[5], la[6])
	var high: Dictionary = BattleCompiler.compile(ha[0], ha[1], ha[2], ha[3], ha[4], ha[5], ha[6])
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
	var a := Settlement.settle(battle, draft, [], {})
	var b := Settlement.settle(battle, draft, [], {})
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
