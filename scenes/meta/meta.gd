extends Control
## 永久成长：偶数轮结算后三选一。效果必须在下一轮可感知。

func _ready() -> void:
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 20)
	add_child(v)

	var title := Label.new()
	title.text = "永久成长：三选一（立即生效于下一轮）"
	title.add_theme_font_size_override("font_size", 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)

	var row := VBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	v.add_child(row)

	for skill in Campaign.growth_options():
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 130)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.text = "%s\n\n%s" % [str(skill.get("name", "")), str(skill.get("desc", ""))]
		btn.pressed.connect(_on_pick.bind(str(skill.get("skill_id", ""))))
		row.add_child(btn)

func _on_pick(skill_id: String) -> void:
	Campaign.apply_growth(skill_id)
	Campaign.advance_round()
	GameFlow.goto("briefing")
