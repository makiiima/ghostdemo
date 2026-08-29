extends Control
## 游戏说明：四项参数影响什么 + 敌人图鉴。全部内容来自 data/*.json，改表即改文案。

func _ready() -> void:
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(660, 0)
	v.add_theme_constant_override("separation", 8)
	scroll.add_child(v)

	var title := Label.new()
	title.text = "游戏说明"
	title.add_theme_font_size_override("font_size", 30)
	v.add_child(title)

	var intro := Label.new()
	intro.text = "每轮流程：看简报 → 六次二选一决定四项视频参数 → 发布后，参数与标签决定评论区刷出哪些敌人 → 在评论区（类雷电竖屏）中存活并收割点赞 → 结算转化为长期指标；偶数轮结束获得永久成长。"
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(intro)

	v.add_child(HSeparator.new())
	v.add_child(_mk_label("四项视频参数：影响什么？", 22))

	var rules := DataCatalog.get_dict("compiler_rules")
	for p in rules.get("param_help", []):
		var box := VBoxContainer.new()
		var head := Label.new()
		head.text = "%s（%s）" % [str(p.get("name", "")), str(p.get("param", ""))]
		head.add_theme_font_size_override("font_size", 19)
		box.add_child(head)
		for line in [
			"偏低：" + str(p.get("low", "")),
			"较高：" + str(p.get("high", "")),
			"过高：" + str(p.get("over", "")),
		]:
			var l := Label.new()
			l.text = "· " + line
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			box.add_child(l)
		v.add_child(box)

	v.add_child(HSeparator.new())
	v.add_child(_mk_label("目标群体舒适区（在舒适区内收益最好）", 18))
	for t in DataCatalog.get_table("targets"):
		var cz: Dictionary = t.get("comfort_zone", {})
		var parts: Array = []
		for k in cz:
			parts.append("%s %d~%d" % [VideoParams.param_name(str(k)), int(cz[k][0]), int(cz[k][1])])
		var cl := Label.new()
		cl.text = "%s：%s" % [str(t.get("name")), "，".join(parts)]
		cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cl.modulate = Color(0.75, 0.9, 0.75)
		v.add_child(cl)

	v.add_child(HSeparator.new())
	v.add_child(_mk_label("敌人图鉴（颜色对应战场气泡）", 22))

	for e in DataCatalog.get_table("enemies"):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var swatch := ColorRect.new()
		swatch.color = Color.html(str(e.get("color", "#ffffff")))
		swatch.custom_minimum_size = Vector2(28, 28)
		row.add_child(swatch)

		var box := VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var head := Label.new()
		head.text = str(e.get("name", ""))
		head.add_theme_font_size_override("font_size", 19)
		box.add_child(head)
		var lines: Array = [
			str(e.get("desc", "")),
			"出现条件：" + str(e.get("trigger", "未知")),
			"生命 %d · 速度 %.0f · 掉落点赞 %d" % [int(e.get("hp", 1)), float(e.get("speed", 1.0)), int(e.get("like_value", 1))],
		]
		for line in lines:
			var l := Label.new()
			l.text = "· " + str(line)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			box.add_child(l)
		row.add_child(box)
		v.add_child(row)

	v.add_child(HSeparator.new())
	var battle_tip := Label.new()
	 battle_tip.text = "战斗操作：A/D 或 ←/→ 左右移动，回复弹自动瞄准最近的敌人；击杀直接获得点赞与经验，升级三选一强化你的回复弹（齐射/穿透/转发连锁/爆点引爆/射速/重击）。"
	battle_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	battle_tip.modulate = Color(0.8, 0.8, 0.8)
	v.add_child(battle_tip)

	var back := Button.new()
	back.text = "返回"
	back.custom_minimum_size = Vector2(200, 48)
	back.pressed.connect(_on_back)
	v.add_child(back)

func _mk_label(text: String, font_size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	return l

func _on_back() -> void:
	var target := str(GameFlow.previous)
	if target == "" or target == "help":
		target = "main_menu"
	GameFlow.goto(target)
