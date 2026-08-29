extends Control

const STAT_NAMES := { "fame": "流量", "credibility": "信誉", "controversy": "争议", "corporate": "公司好感", "exposure": "暴露风险", "likes_total": "累计点赞" }

func _ready() -> void:
	var round_def := Campaign.current_round()
	var target := Campaign.target_def()
	var stats: Dictionary = Campaign.state["stats"]

	var wrap := MarginContainer.new()
	wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	wrap.add_theme_constant_override("margin_left", 40)
	wrap.add_theme_constant_override("margin_right", 40)
	wrap.add_theme_constant_override("margin_top", 24)
	wrap.add_theme_constant_override("margin_bottom", 24)
	add_child(wrap)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	wrap.add_child(v)

	var header := Label.new()
	header.text = "%s · %s（第%d/%d轮）  Seed:%d" % [
		str(round_def.get("chapter", "")), str(round_def.get("title", "")),
		int(Campaign.state["round_index"]), Campaign.total_rounds(),
		int(Campaign.state["campaign_seed"]),
	]
	header.add_theme_font_size_override("font_size", 24)
	v.add_child(header)

	var stat_line := Label.new()
	var parts: Array = []
	for k in STAT_NAMES:
		parts.append("%s %d" % [STAT_NAMES[k], int(stats.get(k, 0))])
	stat_line.text = "  |  ".join(parts)
	stat_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(stat_line)

	v.add_child(HSeparator.new())

	var brief := Label.new()
	brief.text = str(round_def.get("briefing", ""))
	brief.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	brief.add_theme_font_size_override("font_size", 20)
	v.add_child(brief)

	var tname := Label.new()
	tname.text = "目标群体：%s" % str(target.get("name", ""))
	tname.add_theme_font_size_override("font_size", 22)
	v.add_child(tname)

	var tdesc := Label.new()
	tdesc.text = str(target.get("description", ""))
	tdesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(tdesc)

	var comfort := Label.new()
	var cz: Dictionary = target.get("comfort_zone", {})
	var cz_parts: Array = []
	for k in cz:
		cz_parts.append("%s %d~%d" % [VideoParams.param_name(k), int(cz[k][0]), int(cz[k][1])])
	comfort.text = "受众舒适区：" + "，".join(cz_parts)
	comfort.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(comfort)

	v.add_child(HSeparator.new())

	var sens_title := Label.new()
	sens_title.text = "本轮敏感点："
	sens_title.add_theme_font_size_override("font_size", 20)
	v.add_child(sens_title)
	for sp in round_def.get("sensitive_points", []):
		var sl := Label.new()
		sl.text = "· " + str(sp)
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(sl)

	var skills := Campaign.skill_defs()
	if not skills.is_empty():
		var sk := Label.new()
		var names: Array = []
		for s in skills:
			names.append(str(s["name"]))
		sk.text = "已掌握技能：" + "、".join(names)
		v.add_child(sk)

	var btn := Button.new()
	btn.text = "开始制作视频"
	btn.custom_minimum_size = Vector2(260, 52)
	btn.pressed.connect(_on_start)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(btn)
	v.add_child(row)

func _on_start() -> void:
	Campaign.draw_choices()
	GameFlow.goto("draft")
