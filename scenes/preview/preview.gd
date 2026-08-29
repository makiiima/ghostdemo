extends Control
## 发布预览：主要敌人、风险等级、预期收益倍率、规则轨迹（编译器确定性输出）。

func _ready() -> void:
	var config := Campaign.compile_preview()
	var params: Dictionary = Campaign.current_draft()["params"]

	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 10)
	add_child(v)

	var title := Label.new()
	title.text = "发布预览"
	title.add_theme_font_size_override("font_size", 26)
	v.add_child(title)

	var param_line: Array = []
	for k in VideoParams.NAMES:
		param_line.append("%s %d" % [VideoParams.param_name(k), int(params.get(k, 0))])
	var pl := Label.new()
	pl.text = "最终参数：" + "，".join(param_line)
	pl.add_theme_font_size_override("font_size", 20)
	v.add_child(pl)

	v.add_child(HSeparator.new())

	var enemy_title := Label.new()
	enemy_title.text = "预计主要敌人（评论区战场）："
	enemy_title.add_theme_font_size_override("font_size", 20)
	v.add_child(enemy_title)
	for e in config["preview_enemies"]:
		var el := Label.new()
		el.text = "· %s（威胁权重 %d）" % [str(e["name"]), int(e["weight"])]
		v.add_child(el)

	var risk := Label.new()
	risk.text = "风险等级：%s      预期收益倍率：x%.2f" % [str(config["risk_level"]), float(config["reward_multiplier"])]
	risk.add_theme_font_size_override("font_size", 22)
	v.add_child(risk)

	var rule_title := Label.new()
	rule_title.text = "规则轨迹（你的选择导致了什么）："
	rule_title.add_theme_font_size_override("font_size", 20)
	v.add_child(rule_title)
	for line in config["cause_lines"]:
		var ll := Label.new()
		ll.text = "· " + str(line)
		ll.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(ll)

	var hash_lbl := Label.new()
	hash_lbl.text = "配置哈希：%s" % str(config["config_hash"])
	hash_lbl.modulate = Color(0.6, 0.6, 0.6)
	v.add_child(hash_lbl)

	v.add_child(HSeparator.new())
	var events := Campaign.draft_events()
	var ev_title := Label.new()
	ev_title.text = "本场事件预告" if not events.is_empty() else "本场事件预告：无（未选择会引发事件的选项）"
	ev_title.add_theme_font_size_override("font_size", 20)
	v.add_child(ev_title)
	for ev in events:
		var el := Label.new()
		el.text = "· [%s] %s：%s" % [str(ev["rarity"]), str(ev["name"]), str(ev["desc"])]
		el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		el.modulate = Color(1.0, 0.85, 0.3) if str(ev["rarity"]) != "common" else Color(0.75, 0.75, 0.75)
		v.add_child(el)

	var btn := Button.new()
	btn.text = "发布视频"
	btn.custom_minimum_size = Vector2(260, 52)
	btn.pressed.connect(func(): GameFlow.goto("battle"))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(btn)
	v.add_child(row)
