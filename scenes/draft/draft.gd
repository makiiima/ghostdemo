extends Control
## 视频制作：6 次二选一。卡片、参数条、剩余次数；有技能时可重抽当前卡。

const SLOT_TYPE_NAMES := { "target": "目标卡", "story": "剧情卡", "mechanic": "机制卡", "free": "自由卡" }
const BAR_COLORS := { "accuracy": Color(0.4, 0.8, 0.5), "professionalism": Color(0.4, 0.6, 0.9), "rumor": Color(0.9, 0.5, 0.4), "value": Color(0.9, 0.8, 0.4) }

var slot_index := 0
var content: VBoxContainer
var bars := {}
var progress_label: Label
var reroll_btn: Button

func _ready() -> void:
	if Campaign.current_draft().is_empty():
		Campaign.draw_choices()
	# 从草稿进度恢复（离开再回来不丢选择进度）
	slot_index = Campaign.current_draft().get("choices", []).size()
	_build_static()
	_refresh_bars()
	_render_slot()

func _build_static() -> void:
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 10)
	add_child(v)

	var title := Label.new()
	title.text = "视频制作"
	title.add_theme_font_size_override("font_size", 26)
	v.add_child(title)

	progress_label = Label.new()
	v.add_child(progress_label)

	var bars_grid := GridContainer.new()
	bars_grid.columns = 2
	bars_grid.add_theme_constant_override("h_separation", 24)
	bars_grid.add_theme_constant_override("v_separation", 8)
	v.add_child(bars_grid)
	for k in VideoParams.NAMES:
		var cell := VBoxContainer.new()
		var lbl := Label.new()
		var bar := ProgressBar.new()
		bar.min_value = 0
		bar.max_value = 100
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(300, 18)
		bar.modulate = BAR_COLORS[k]
		cell.add_child(lbl)
		cell.add_child(bar)
		bars_grid.add_child(cell)
		bars[k] = { "label": lbl, "bar": bar }

	var warning := Label.new()
	warning.modulate = Color(1, 0.6, 0.4)
	v.add_child(warning)

	reroll_btn = Button.new()
	reroll_btn.text = "重抽当前卡（查证习惯）"
	reroll_btn.pressed.connect(_on_reroll)
	v.add_child(reroll_btn)

	content = VBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	v.add_child(content)

func _refresh_bars() -> void:
	var params: Dictionary = Campaign.current_draft()["params"]
	for k in bars:
		bars[k]["bar"].value = float(params[k])
		bars[k]["label"].text = "%s %d" % [VideoParams.param_name(k), int(params[k])]

func _render_slot() -> void:
	progress_label.text = "第 %d/%d 次选择" % [slot_index + 1, Campaign.DRAFT_SLOTS]
	reroll_btn.visible = Campaign.has_reroll() and slot_index < Campaign.DRAFT_SLOTS
	for c in content.get_children():
		c.queue_free()

	var d := Campaign.current_draft()
	var card := Campaign.current_card(slot_index)
	if card.is_empty():
		var err := Label.new()
		err.text = "数据错误：该槽位无可用卡牌（候选池不足），请检查 cards.json"
		err.modulate = Color(1, 0.4, 0.4)
		content.add_child(err)
		return

	var type_lbl := Label.new()
	var slot_type := str(d["slot_types"][slot_index]) if slot_index < d["slot_types"].size() else "free"
	type_lbl.text = "[%s]" % SLOT_TYPE_NAMES.get(slot_type, "自由卡")
	type_lbl.modulate = Color(0.7, 0.9, 1.0)
	content.add_child(type_lbl)

	var title := Label.new()
	title.text = str(card.get("title", ""))
	title.add_theme_font_size_override("font_size", 24)
	content.add_child(title)

	var exact := Campaign.has_skill("skill_sharp_eye")
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(col)

	for opt in card["options"]:
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 96)
		var delta_parts: Array = []
		for k in opt["deltas"]:
			var dv := int(opt["deltas"][k])
			if dv != 0:
				delta_parts.append(VideoParams.delta_text(str(k), dv, exact))
		var tag_name := str(DataCatalog.get_dict("compiler_rules").get("tags", {}).get(str(opt["tag"]), str(opt["tag"])))
		btn.text = "%s\n[%s] %s\n%s" % [str(opt["text"]), tag_name, str(opt["hint"]), "  ".join(delta_parts)]
		btn.pressed.connect(_choose.bind(opt, slot_index))
		col.add_child(btn)

func _choose(opt: Dictionary, slot: int) -> void:
	Campaign.apply_option(slot, str(opt["option_id"]))
	slot_index += 1
	if Campaign.all_chosen():
		GameFlow.goto("preview")
	else:
		_refresh_bars()
		_render_slot()

func _on_reroll() -> void:
	if Campaign.reroll_slot(slot_index):
		_render_slot()
