extends Control
## 数据调试台（Implementation.md §6 调试工具）：
##   Tab1 参数实验台：滑杆 + 标签 + 暴露/Seed → 实时跑发布编译器，看权重/风险/倍率/轨迹/哈希
##   Tab2 数据表编辑：直接编辑 data/*.json 并写回（保存前语法检查，自动 .bak 备份，保存后全表校验）
##   Tab3 数据校验：随时运行 validate，查看各表行数
## 打开方式：主菜单 → 调试工具，或 GameFlow.goto("lab")

const TABLE_FILES := ["rounds", "cards", "targets", "compiler_rules", "enemies", "upgrades", "meta_skills", "settlement_rules", "endings", "tuning"]
const TABLE_NAMES := {
	"rounds": "轮次", "cards": "视频卡", "targets": "目标群体", "compiler_rules": "编译规则",
	"enemies": "敌人", "upgrades": "局内升级", "meta_skills": "永久技能",
	"settlement_rules": "结算规则", "endings": "结局", "tuning": "全局调参",
}

var tabs: TabContainer

# Tab1 实验台
var round_option: OptionButton
var round_ids: Array = []
var seed_spin: SpinBox
var exposure_spin: SpinBox
var param_sliders := {}
var param_value_labels := {}
var tag_flow: HFlowContainer
var tag_checks := {}
var enemy_bars_box: VBoxContainer
var risk_label: Label
var reward_label: Label
var spawn_label: Label
var hash_label: Label
var cause_label: Label
var compare_box: VBoxContainer

# Tab2 编辑器
var table_option: OptionButton
var code_edit: CodeEdit
var editor_status: Label

# Tab3 校验
var counts_label: Label
var validate_output: Label

func _ready() -> void:
	tabs = TabContainer.new()
	tabs.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(tabs)
	_add_tab(_build_lab(), "参数实验台")
	_add_tab(_build_editor(), "数据表编辑")
	_add_tab(_build_validator(), "数据校验")
	if OS.get_cmdline_user_args().has("--selftest"):
		_selftest.call_deferred()

func _selftest() -> void:
	var failures := 0
	_recompile()
	if enemy_bars_box.get_child_count() == 0:
		printerr("SELFTEST FAIL: 实验台无权重输出")
		failures += 1
	_compare_vectors()
	if compare_box.get_child_count() != 3:
		printerr("SELFTEST FAIL: 向量对比未输出3组")
		failures += 1
	for i in TABLE_FILES.size():
		table_option.select(i)
		_load_table_text()
		if JSON.parse_string(code_edit.text) == null:
			printerr("SELFTEST FAIL: %s JSON 解析失败" % TABLE_FILES[i])
			failures += 1
	_run_validate()
	if validate_output.text != "DATA OK":
		printerr("SELFTEST FAIL: 全表校验未通过")
		failures += 1
	if failures == 0:
		print("LAB SELFTEST PASSED")
		get_tree().quit(0)
	else:
		printerr("LAB SELFTEST FAILED: %d" % failures)
		get_tree().quit(1)

func _add_tab(child: Control, title: String) -> void:
	child.name = title
	tabs.add_child(child)

func _mk_label(text: String, font_size: int = 16) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	return l

# ---------------- Tab1 参数实验台 ----------------

func _build_lab() -> Control:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(660, 0)
	v.add_theme_constant_override("separation", 8)
	scroll.add_child(v)

	v.add_child(_mk_label("调整视频向量 → 实时查看发布编译器输出（与正式流程完全同一份代码）", 20))

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	v.add_child(top)

	var round_box := VBoxContainer.new()
	round_box.add_child(_mk_label("轮次"))
	round_option = OptionButton.new()
	round_option.custom_minimum_size = Vector2(240, 0)
	round_option.item_selected.connect(func(_i): _recompile())
	round_box.add_child(round_option)
	top.add_child(round_box)

	var seed_box := VBoxContainer.new()
	seed_box.add_child(_mk_label("round_seed"))
	seed_spin = SpinBox.new()
	seed_spin.min_value = 0
	seed_spin.max_value = 999999
	seed_spin.value = 42
	seed_spin.value_changed.connect(func(_f): _recompile())
	seed_box.add_child(seed_spin)
	top.add_child(seed_box)

	var expo_box := VBoxContainer.new()
	expo_box.add_child(_mk_label("累计暴露风险"))
	exposure_spin = SpinBox.new()
	exposure_spin.min_value = 0
	exposure_spin.max_value = 60
	exposure_spin.value = 0
	exposure_spin.value_changed.connect(func(_f): _recompile())
	expo_box.add_child(exposure_spin)
	top.add_child(expo_box)

	v.add_child(_mk_label("四项视频参数", 18))
	var sliders := GridContainer.new()
	sliders.columns = 2
	sliders.add_theme_constant_override("h_separation", 28)
	sliders.add_theme_constant_override("v_separation", 10)
	v.add_child(sliders)
	for k in VideoParams.NAMES:
		var cell := VBoxContainer.new()
		var row := HBoxContainer.new()
		row.add_child(_mk_label(VideoParams.param_name(k)))
		var val := Label.new()
		param_value_labels[k] = val
		row.add_child(val)
		cell.add_child(row)
		var s := HSlider.new()
		s.min_value = 0
		s.max_value = 100
		s.step = 1
		s.value = 35
		s.custom_minimum_size = Vector2(280, 24)
		s.value_changed.connect(_on_param_changed.bind(k))
		param_sliders[k] = s
		cell.add_child(s)
		sliders.add_child(cell)

	v.add_child(_mk_label("标签（模拟草稿写入）", 18))
	tag_flow = HFlowContainer.new()
	v.add_child(tag_flow)

	var btn := Button.new()
	btn.text = "三组典型向量对比（验证：不存在通用最优序列）"
	btn.pressed.connect(_compare_vectors)
	v.add_child(btn)

	compare_box = VBoxContainer.new()
	v.add_child(compare_box)

	v.add_child(HSeparator.new())
	v.add_child(_mk_label("编译器输出", 18))

	risk_label = Label.new()
	reward_label = Label.new()
	spawn_label = Label.new()
	hash_label = Label.new()
	for l in [risk_label, reward_label, spawn_label, hash_label]:
		v.add_child(l)

	v.add_child(_mk_label("敌权重分布", 16))
	enemy_bars_box = VBoxContainer.new()
	v.add_child(enemy_bars_box)

	v.add_child(_mk_label("规则轨迹", 16))
	cause_label = Label.new()
	cause_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(cause_label)

	var back := Button.new()
	back.text = "返回主菜单"
	back.pressed.connect(func(): GameFlow.goto("main_menu"))
	v.add_child(back)

	_refresh_lab_data()
	return scroll

func _on_param_changed(value: float, key: String) -> void:
	param_value_labels[key].text = str(int(value))
	_recompile()

func _current_params() -> Dictionary:
	var params := {}
	for k in param_sliders:
		params[k] = int(param_sliders[k].value)
	return params

func _current_tags() -> Array:
	var tags: Array = []
	for t in tag_checks:
		if tag_checks[t].button_pressed:
			tags.append(str(t))
	return tags

func _enemy_defs() -> Dictionary:
	var defs := {}
	for e in DataCatalog.get_table("enemies"):
		defs[str(e["enemy_id"])] = e
	return defs

func _compile_for(round_idx: int, params: Dictionary, tags: Array) -> Dictionary:
	var rounds := DataCatalog.get_table("rounds")
	var idx := clampi(round_idx, 0, rounds.size() - 1)
	var round_def: Dictionary = rounds[idx]
	var target := DataCatalog.get_by_id("targets", "target_id", str(round_def["target_id"]))
	var snapshot := {
		"exposure": int(exposure_spin.value),
		"skills": [],
		"round_index": idx + 1,
		"round_seed": int(seed_spin.value),
	}
	return BattleCompiler.compile(
		round_def, target, { "params": params, "tags": tags, "choices": [] },
		snapshot, DataCatalog.get_dict("compiler_rules"), _enemy_defs(), Campaign.tuning()
	)

func _recompile() -> void:
	var config := _compile_for(round_option.selected, _current_params(), _current_tags())
	risk_label.text = "风险等级：%s" % str(config["risk_level"])
	reward_label.text = "收益倍率：x%.2f" % float(config["reward_multiplier"])
	spawn_label.text = "难度预算：%.1f    基础生成间隔：%.2f 秒（随时间加快）" % [float(config["budget"]), float(config["spawn_interval"])]
	hash_label.text = "config_hash：%s" % str(config["config_hash"])

	for c in enemy_bars_box.get_children():
		c.queue_free()
	var weights: Dictionary = config["enemy_weights"]
	var names := {}
	for e in DataCatalog.get_table("enemies"):
		names[str(e["enemy_id"])] = str(e["name"])
	var list: Array = []
	var maxw := 1
	for id in weights:
		list.append({ "id": id, "name": names.get(id, id), "w": int(weights[id]) })
		maxw = maxi(maxw, int(weights[id]))
	list.sort_custom(func(a, b): return int(a["w"]) > int(b["w"]))
	for item in list:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var lbl := Label.new()
		lbl.custom_minimum_size = Vector2(230, 0)
		lbl.text = "%s（%s）：%d" % [str(item["name"]), str(item["id"]), int(item["w"])]
		row.add_child(lbl)
		var bar := ProgressBar.new()
		bar.max_value = maxw
		bar.value = float(item["w"])
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(320, 16)
		row.add_child(bar)
		enemy_bars_box.add_child(row)

	var causes: Array = config["cause_lines"]
	if causes.is_empty():
		cause_label.text = "（无规则触发）"
	else:
		cause_label.text = "· " + "\n· ".join(causes)

func _compare_vectors() -> void:
	for c in compare_box.get_children():
		c.queue_free()
	var presets := [
		{ "name": "A 稳健考据向", "params": { "accuracy": 85, "professionalism": 75, "rumor": 15, "value": 30 }, "tags": ["cited_source", "data_table"] },
		{ "name": "B 爆点造谣向", "params": { "accuracy": 25, "professionalism": 30, "rumor": 85, "value": 60 }, "tags": ["unverified_claim", "personal_attack"] },
		{ "name": "C 立场上价值向", "params": { "accuracy": 50, "professionalism": 45, "rumor": 45, "value": 85 }, "tags": ["split_faction"] },
	]
	for p in presets:
		var cfg := _compile_for(round_option.selected, p["params"], p["tags"])
		var top_txt: Array = []
		for e in cfg["preview_enemies"]:
			top_txt.append("%s:%d" % [str(e["name"]), int(e["weight"])])
		var lbl := Label.new()
		lbl.text = "%s → 主敌[%s]  风险=%s  倍率=x%.2f" % [
			str(p["name"]), "，".join(top_txt), str(cfg["risk_level"]), float(cfg["reward_multiplier"]),
		]
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		compare_box.add_child(lbl)

func _refresh_lab_data() -> void:
	_rebuild_round_option()
	_rebuild_tags()
	for k in param_value_labels:
		param_value_labels[k].text = str(int(param_sliders[k].value))
	_recompile()

func _rebuild_round_option() -> void:
	var keep := ""
	if round_option.selected >= 0 and round_option.selected < round_ids.size():
		keep = str(round_ids[round_option.selected])
	round_option.clear()
	round_ids = []
	for r in DataCatalog.get_table("rounds"):
		round_ids.append(str(r["round_id"]))
		round_option.add_item("%s · %s" % [str(r["chapter"]), str(r["title"])])
	round_option.select(maxi(0, round_ids.find(keep)))

func _rebuild_tags() -> void:
	var checked := {}
	for t in tag_checks:
		if tag_checks[t].button_pressed:
			checked[str(t)] = true
	for c in tag_flow.get_children():
		c.queue_free()
	tag_checks = {}
	var tags: Dictionary = DataCatalog.get_dict("compiler_rules").get("tags", {})
	for tag_id in tags:
		var cb := CheckBox.new()
		cb.text = "%s (%s)" % [str(tags[tag_id]), str(tag_id)]
		cb.button_pressed = checked.has(str(tag_id))
		cb.toggled.connect(func(_on): _recompile())
		tag_checks[str(tag_id)] = cb
		tag_flow.add_child(cb)

# ---------------- Tab2 数据表编辑 ----------------

func _build_editor() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	v.add_child(top)

	top.add_child(_mk_label("数据表："))
	table_option = OptionButton.new()
	table_option.custom_minimum_size = Vector2(220, 0)
	for t in TABLE_FILES:
		table_option.add_item("%s (%s)" % [TABLE_NAMES[t], t])
	table_option.item_selected.connect(func(_i): _load_table_text())
	top.add_child(table_option)

	var reload := Button.new()
	reload.text = "重新加载"
	reload.pressed.connect(_load_table_text)
	top.add_child(reload)

	var save := Button.new()
	save.text = "保存到 data/"
	save.pressed.connect(_save_table)
	top.add_child(save)

	editor_status = Label.new()
	editor_status.custom_minimum_size = Vector2(420, 0)
	top.add_child(editor_status)

	code_edit = CodeEdit.new()
	code_edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_edit.placeholder_text = "在此直接编辑 JSON……"
	v.add_child(code_edit)

	var hint := Label.new()
	hint.text = "提示：保存前自动做 JSON 语法检查（语法错误不写入）；保存后写 .bak 备份、重载数据并全表校验。res:// 仅在开发环境可写，导出版只读。"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(hint)

	_load_table_text()
	return v

func _current_table() -> String:
	return TABLE_FILES[clampi(table_option.selected, 0, TABLE_FILES.size() - 1)]

func _load_table_text() -> void:
	var t := _current_table()
	var path := "res://data/%s.json" % t
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		editor_status.text = "无法读取 %s" % path
		editor_status.modulate = Color(1, 0.5, 0.5)
		return
	code_edit.text = f.get_as_text()
	var parsed: Variant = JSON.parse_string(code_edit.text)
	var count_txt := "?"
	if parsed is Dictionary:
		var rows = parsed.get(t, [])
		if rows is Array:
			count_txt = "%d 条记录" % rows.size()
		else:
			count_txt = "%d 个键" % (parsed as Dictionary).keys().size()
	editor_status.text = "已加载 %s.json（%s）" % [t, count_txt]
	editor_status.modulate = Color(0.7, 0.9, 0.7)

func _save_table() -> void:
	var t := _current_table()
	var path := "res://data/%s.json" % t
	var parsed: Variant = JSON.parse_string(code_edit.text)
	if parsed == null:
		editor_status.text = "保存失败：JSON 语法错误，未写入"
		editor_status.modulate = Color(1, 0.5, 0.5)
		return
	if not (parsed is Dictionary) or not (parsed as Dictionary).has(t):
		editor_status.text = "保存失败：顶层应包含 \"%s\" 数组/对象" % t
		editor_status.modulate = Color(1, 0.5, 0.5)
		return
	if FileAccess.file_exists(path):
		var old := FileAccess.open(path, FileAccess.READ)
		var bak := FileAccess.open(path + ".bak", FileAccess.WRITE)
		bak.store_string(old.get_as_text())
		bak.close()
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		editor_status.text = "保存失败：无法写入（环境只读？）"
		editor_status.modulate = Color(1, 0.5, 0.5)
		return
	f.store_string(JSON.stringify(parsed, "  ") + "\n")
	f.close()
	DataCatalog.load_all()
	var errors := DataCatalog.validate()
	_refresh_lab_data()
	if errors.is_empty():
		editor_status.text = "已保存 %s.json，全表校验通过" % t
		editor_status.modulate = Color(0.5, 1, 0.5)
	else:
		editor_status.text = "已保存 %s.json，但有 %d 条校验错误（见“数据校验”页）" % [t, errors.size()]
		editor_status.modulate = Color(1, 0.7, 0.3)

# ---------------- Tab3 数据校验 ----------------

func _build_validator() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)

	var btn := Button.new()
	btn.text = "运行全表校验（重载数据后检查 ID/引用/越界/约束）"
	btn.pressed.connect(_run_validate)
	v.add_child(btn)

	counts_label = Label.new()
	v.add_child(counts_label)

	validate_output = Label.new()
	validate_output.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	validate_output.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(validate_output)
	return v

func _run_validate() -> void:
	DataCatalog.load_all()
	var errors := DataCatalog.validate()
	var lines: Array = []
	for t in TABLE_FILES:
		var rows := DataCatalog.get_table(t)
		var count := rows.size()
		if count == 0:
			count = DataCatalog.get_dict(t).keys().size()
		lines.append("%s: %s" % [TABLE_NAMES[t], str(count)])
	counts_label.text = " | ".join(lines)
	if errors.is_empty():
		validate_output.text = "DATA OK"
		validate_output.modulate = Color(0.5, 1, 0.5)
	else:
		validate_output.text = "发现 %d 条错误：\n" % errors.size() + "\n".join(errors)
		validate_output.modulate = Color(1, 0.5, 0.5)
