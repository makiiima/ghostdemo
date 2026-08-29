extends Control
## 结算：胜、败都结算；显示关键因果。

const STAT_NAMES := { "fame": "流量", "credibility": "信誉", "controversy": "争议", "exposure": "暴露风险" }

func _ready() -> void:
	var result := Campaign.settle_round()
	var battle: Dictionary = result.get("battle", {})

	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 10)
	add_child(v)

	var round_def := Campaign.current_round()
	var title := Label.new()
	title.text = str(round_def.get("title", "")) + (" —— 舆情失控" if bool(result.get("failed", false)) else " —— 结算")
	title.add_theme_font_size_override("font_size", 28)
	v.add_child(title)

	var battle_line := Label.new()
	battle_line.text = "点赞 %d · 击杀 %d · 等级 %d" % [int(battle.get("likes", 0)), int(battle.get("kills", 0)), int(battle.get("level", 1))]
	battle_line.add_theme_font_size_override("font_size", 20)
	v.add_child(battle_line)

	v.add_child(HSeparator.new())

	var delta_title := Label.new()
	delta_title.text = "长期指标变化："
	delta_title.add_theme_font_size_override("font_size", 20)
	v.add_child(delta_title)
	for k in result["deltas"]:
		var dl := Label.new()
		var dv := int(result["deltas"][k])
		dl.text = "· %s %+d" % [STAT_NAMES.get(str(k), str(k)), dv]
		dl.modulate = Color(0.5, 1.0, 0.6) if dv >= 0 else Color(1.0, 0.5, 0.5)
		v.add_child(dl)

	v.add_child(HSeparator.new())

	var cause_title := Label.new()
	cause_title.text = "关键因果："
	cause_title.add_theme_font_size_override("font_size", 20)
	v.add_child(cause_title)
	for line in result.get("cause_lines", []):
		var ll := Label.new()
		ll.text = "· " + str(line)
		ll.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(ll)

	var stats: Dictionary = Campaign.state["stats"]
	var total_line := Label.new()
	total_line.text = "累计：流量 %d · 信誉 %d · 争议 %d · 暴露风险 %d" % [
		int(stats.get("fame", 0)), int(stats.get("credibility", 0)),
		int(stats.get("controversy", 0)), int(stats.get("exposure", 0)),
	]
	total_line.modulate = Color(0.7, 0.7, 0.7)
	v.add_child(total_line)

	var btn := Button.new()
	if Campaign.is_growth_round():
		btn.text = "进入永久成长"
	elif Campaign.is_final_round_done():
		btn.text = "查看结局"
	else:
		btn.text = "下一期视频"
	btn.custom_minimum_size = Vector2(260, 52)
	btn.pressed.connect(_on_continue)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(btn)
	v.add_child(row)

func _on_continue() -> void:
	if Campaign.is_growth_round():
		GameFlow.goto("meta")
	elif Campaign.is_final_round_done():
		Campaign.finish_game()
		GameFlow.goto("ending")
	else:
		Campaign.advance_round()
		GameFlow.goto("briefing")
