extends Control

func _ready() -> void:
	var ending := EndingResolver.resolve(DataCatalog.get_table("endings"), Campaign.state["stats"])
	var stats: Dictionary = Campaign.state["stats"]

	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 16)
	add_child(v)

	var subtitle := Label.new()
	subtitle.text = "结局"
	subtitle.add_theme_font_size_override("font_size", 20)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(subtitle)

	var title := Label.new()
	title.text = str(ending.get("name", ""))
	title.add_theme_font_size_override("font_size", 40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)

	var text := Label.new()
	text.text = str(ending.get("text", ""))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(620, 0)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(text)

	var stat_line := Label.new()
	stat_line.text = "最终档案：流量 %d · 信誉 %d · 争议 %d · 暴露风险 %d · 累计点赞 %d" % [
		int(stats.get("fame", 0)), int(stats.get("credibility", 0)),
		int(stats.get("controversy", 0)), int(stats.get("exposure", 0)),
		int(stats.get("likes_total", 0)),
	]
	stat_line.modulate = Color(0.7, 0.7, 0.7)
	stat_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(stat_line)

	var btn := Button.new()
	btn.text = "返回主菜单"
	btn.custom_minimum_size = Vector2(220, 48)
	btn.pressed.connect(func(): GameFlow.goto("main_menu"))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(btn)
	v.add_child(row)
