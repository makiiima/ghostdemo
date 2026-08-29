extends Control

func _ready() -> void:
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 16)
	add_child(v)

	var title := Label.new()
	title.text = "舆论创作者：双循环 MVP"
	title.add_theme_font_size_override("font_size", 42)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)

	var sub := Label.new()
	sub.text = "三轮验证版 · 视频参数决定敌群，评论区兑现后果"
	sub.add_theme_font_size_override("font_size", 18)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)

	v.add_child(_spacer(24))

	var new_btn := Button.new()
	new_btn.text = "新游戏"
	new_btn.custom_minimum_size = Vector2(240, 48)
	new_btn.pressed.connect(_on_new_game)
	_center(v, new_btn)

	var save := SaveService.load_campaign()
	if not save.is_empty() and not bool(save.get("finished", false)):
		var cont_btn := Button.new()
		cont_btn.text = "继续（第%d轮）" % int(save.get("round_index", 1))
		cont_btn.custom_minimum_size = Vector2(240, 48)
		cont_btn.pressed.connect(_on_continue.bind(save))
		_center(v, cont_btn)

	var help_btn := Button.new()
	help_btn.text = "游戏说明（参数影响 / 敌人图鉴）"
	help_btn.custom_minimum_size = Vector2(240, 48)
	help_btn.pressed.connect(func(): GameFlow.goto("help"))
	_center(v, help_btn)

	var lab_btn := Button.new()
	lab_btn.text = "调试工具（参数实验台 / 写表）"
	lab_btn.custom_minimum_size = Vector2(240, 48)
	lab_btn.pressed.connect(func(): GameFlow.goto("lab"))
	_center(v, lab_btn)

	var quit_btn := Button.new()
	quit_btn.text = "退出"
	quit_btn.custom_minimum_size = Vector2(240, 48)
	quit_btn.pressed.connect(func(): get_tree().quit())
	_center(v, quit_btn)

func _center(parent: VBoxContainer, child: Control) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(child)
	parent.add_child(row)

func _spacer(height: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, height)
	return c

func _on_new_game() -> void:
	Campaign.new_game()
	GameFlow.goto("briefing")

func _on_continue(save: Dictionary) -> void:
	Campaign.state = save
	GameFlow.goto("briefing")
