extends Control
## 数据调试台（Implementation.md §6 调试工具）：
##   Tab1 参数实验台：滑杆 + 标签 + 暴露/Seed → 实时跑发布编译器，看权重/风险/倍率/轨迹/哈希
##   Tab2 结构化编辑：树状 JSON 编辑器（字段级控件、增删节点、键重命名、数组排序）
##   Tab3 JSON 源码：直接编辑 data/*.json 文本并写回
##   Tab4 数据校验：随时运行 validate，查看各表行数
## 打开方式：主菜单 → 调试工具，或 GameFlow.goto("lab")

const TABLE_FILES := ["rounds", "cards", "targets", "compiler_rules", "enemies", "upgrades", "meta_skills", "endings", "combat_events", "tuning"]
const TABLE_NAMES := {
	"rounds": "轮次", "cards": "视频卡", "targets": "目标群体", "compiler_rules": "编译规则",
	"enemies": "敌人", "upgrades": "局内升级", "meta_skills": "永久技能",
	"endings": "结局", "combat_events": "战斗事件", "tuning": "全局调参",
}

var tabs: TabContainer

# Tab1 实验台
var round_option: OptionButton
var round_ids: Array = []
var target_option: OptionButton
var target_ids: Array = []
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

# Tab2/Tab3 编辑器（共享表选择）
var table_option: OptionButton
var table_option_s: OptionButton
var code_edit: CodeEdit
var editor_status: Label
var struct_data: Variant = null
var struct_box: VBoxContainer
var struct_status: Label

# Tab4 校验
var counts_label: Label
var validate_output: Label

# 进入调试台尝试切横屏；嵌入运行（编辑器内嵌窗口）改不动时回退竖屏基准，退出恢复竖屏
var _prev_window_size := Vector2i(720, 1280)

func _enter_tree() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_prev_window_size = DisplayServer.window_get_size()
	var win := get_window()
	win.content_scale_size = Vector2i(1280, 720)
	win.size = Vector2i(1280, 720)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	_center_window()
	_check_landscape_fallback.call_deferred()

func _center_window() -> void:
	var screen := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	DisplayServer.window_set_position(screen.position + (screen.size - Vector2i(1280, 720)) / 2)

func _check_landscape_fallback() -> void:
	var win := get_window()
	await get_tree().process_frame
	await get_tree().process_frame
	# 窗口仍是竖形（如编辑器嵌入式运行）：放弃横屏基准，回退竖屏保证可用
	if win.size.y > win.size.x:
		win.content_scale_size = Vector2i(720, 1280)

func _exit_tree() -> void:
	if DisplayServer.get_name() == "headless":
		return
	get_window().content_scale_size = Vector2i(720, 1280)
	DisplayServer.window_set_size(_prev_window_size)

func _ready() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	# 常驻顶栏：任意 Tab 都能直接返回主菜单
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	root.add_child(bar)
	bar.add_child(_mk_label("数据调试台", 18))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(spacer)
	var back_btn := Button.new()
	back_btn.text = "返回主菜单 (ESC)"
	back_btn.pressed.connect(func(): GameFlow.goto("main_menu"))
	bar.add_child(back_btn)

	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(tabs)
	_add_tab(_build_lab(), "参数实验台")
	_add_tab(_build_struct_editor(), "结构化编辑")
	_add_tab(_build_raw_editor(), "JSON 源码")
	_add_tab(_build_validator(), "数据校验")
	if OS.get_cmdline_user_args().has("--selftest"):
		_selftest.call_deferred()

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
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	scroll.add_child(v)

	v.add_child(_mk_label("调整视频向量 → 实时查看发布编译器输出（与正式流程完全同一份代码）", 20))

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	v.add_child(top)

	var round_box := VBoxContainer.new()
	round_box.add_child(_mk_label("轮次"))
	round_option = OptionButton.new()
	round_option.custom_minimum_size = Vector2(220, 0)
	round_option.item_selected.connect(func(_i): _recompile())
	round_box.add_child(round_option)
	top.add_child(round_box)

	var target_box := VBoxContainer.new()
	target_box.add_child(_mk_label("目标群体"))
	target_option = OptionButton.new()
	target_option.custom_minimum_size = Vector2(170, 0)
	target_option.item_selected.connect(func(_i): _recompile())
	target_box.add_child(target_option)
	top.add_child(target_box)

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
	var tid := "FACTION_A"
	if target_option.selected >= 0 and target_option.selected < target_ids.size():
		tid = str(target_ids[target_option.selected])
	var target := DataCatalog.get_by_id("targets", "target_id", tid)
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
	_rebuild_target_option()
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

func _rebuild_target_option() -> void:
	var keep := ""
	if target_option.selected >= 0 and target_option.selected < target_ids.size():
		keep = str(target_ids[target_option.selected])
	target_option.clear()
	target_ids = []
	for t in DataCatalog.get_table("targets"):
		target_ids.append(str(t["target_id"]))
		target_option.add_item(str(t["name"]))
	target_option.select(maxi(0, target_ids.find(keep)))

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

# ---------------- 表选择与文件读写（两页编辑器共享） ----------------

func _selected_table() -> String:
	var idx := clampi(table_option_s.selected, 0, TABLE_FILES.size() - 1)
	return TABLE_FILES[idx]

func _select_table(t: String) -> void:
	var idx := TABLE_FILES.find(t)
	table_option.select(idx)
	table_option_s.select(idx)
	_load_table_text()
	_load_structured()

func _read_table_text(t: String) -> String:
	var f := FileAccess.open("res://data/%s.json" % t, FileAccess.READ)
	if f == null:
		return ""
	return f.get_as_text()

func _write_table(t: String, parsed: Variant, status: Label) -> void:
	var path := "res://data/%s.json" % t
	if FileAccess.file_exists(path):
		var old := FileAccess.open(path, FileAccess.READ)
		var bak := FileAccess.open(path + ".bak", FileAccess.WRITE)
		bak.store_string(old.get_as_text())
		bak.close()
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		status.text = "保存失败：无法写入（环境只读？）"
		status.modulate = Color(1, 0.5, 0.5)
		return
	f.store_string(JSON.stringify(parsed, "  ") + "\n")
	f.close()
	DataCatalog.load_all()
	var errors := DataCatalog.validate()
	_refresh_lab_data()
	if errors.is_empty():
		status.text = "已保存 %s.json，全表校验通过" % t
		status.modulate = Color(0.5, 1, 0.5)
	else:
		status.text = "已保存 %s.json，但有 %d 条校验错误（见“数据校验”页）" % [t, errors.size()]
		status.modulate = Color(1, 0.7, 0.3)

# ---------------- Tab2 结构化编辑器 ----------------

func _build_struct_editor() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	v.add_child(top)

	top.add_child(_mk_label("数据表："))
	table_option_s = OptionButton.new()
	table_option_s.custom_minimum_size = Vector2(200, 0)
	for t in TABLE_FILES:
		table_option_s.add_item("%s (%s)" % [TABLE_NAMES[t], t])
	table_option_s.item_selected.connect(func(i): _select_table(TABLE_FILES[i]))
	top.add_child(table_option_s)

	var reload := Button.new()
	reload.text = "重新加载"
	reload.pressed.connect(_load_structured)
	top.add_child(reload)

	var save := Button.new()
	save.text = "保存到 data/"
	save.pressed.connect(_save_structured)
	top.add_child(save)

	struct_status = Label.new()
	struct_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(struct_status)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)

	var page_margin := MarginContainer.new()
	page_margin.add_theme_constant_override("margin_left", 16)
	page_margin.add_theme_constant_override("margin_right", 24)
	scroll.add_child(page_margin)

	var inner := VBoxContainer.new()
	page_margin.add_child(inner)

	struct_box = VBoxContainer.new()
	struct_box.add_theme_constant_override("separation", 4)
	inner.add_child(struct_box)

	var hint := Label.new()
	hint.text = "树状编辑：字典可改键名/添加键，数组可增删元素并上下排序；数值自动区分整数/小数。保存前自动写 .bak 并全表校验。res:// 仅开发环境可写。"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.modulate = Color(0.65, 0.65, 0.65)
	v.add_child(hint)

	_load_structured()
	return v

func _load_structured() -> void:
	var t := _selected_table()
	var parsed: Variant = JSON.parse_string(_read_table_text(t))
	if parsed == null:
		struct_data = null
		struct_status.text = "加载失败：JSON 解析错误（请用“JSON 源码”页修复）"
		struct_status.modulate = Color(1, 0.5, 0.5)
		_rebuild_struct()
		return
	struct_data = parsed
	struct_status.text = "已加载 %s.json（结构化）" % t
	struct_status.modulate = Color(0.7, 0.9, 0.7)
	_rebuild_struct()

func _rebuild_struct() -> void:
	for c in struct_box.get_children():
		c.queue_free()
	if struct_data == null:
		var l := Label.new()
		l.text = "（无数据）"
		struct_box.add_child(l)
		return
	_build_struct_node(struct_box, "", struct_data, null, null, 0)

func _mark_struct_dirty() -> void:
	struct_status.text = "有未保存修改（记得保存到 data/）"
	struct_status.modulate = Color(1, 0.8, 0.3)

## 递归构建树节点。container/key 描述本节点在父级中的位置（键名或数组下标）。
func _build_struct_node(parent: VBoxContainer, key_display: String, value: Variant, container: Variant, key, depth: int) -> void:
	var wrap := MarginContainer.new()
	wrap.add_theme_constant_override("margin_left", depth * 22)
	parent.add_child(wrap)
	var node_box := VBoxContainer.new()
	node_box.add_theme_constant_override("separation", 2)
	wrap.add_child(node_box)

	var is_branch := value is Dictionary or value is Array
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	node_box.add_child(header)

	# 键名：字典子项可重命名，数组项显示下标，根节点显示表名
	if container is Dictionary and key != null:
		var key_edit := LineEdit.new()
		key_edit.text = str(key)
		key_edit.custom_minimum_size = Vector2(200, 0)
		key_edit.text_submitted.connect(func(s): _rename_key(container, str(key), s))
		header.add_child(key_edit)
	else:
		var klabel := Label.new()
		klabel.text = key_display if key_display != "" else "(root)"
		klabel.custom_minimum_size = Vector2(200, 0)
		header.add_child(klabel)

	if is_branch:
		var shape := "{}" if value is Dictionary else "[]"
		var info := Label.new()
		info.text = "%s × %d" % [shape, (value as Variant).size()]
		info.modulate = Color(0.6, 0.75, 0.9)
		header.add_child(info)
	else:
		header.add_child(_scalar_editor(value, container, key))

	if container != null:
		var del := Button.new()
		del.text = "×"
		del.tooltip_text = "删除此节点"
		del.pressed.connect(func(): _delete_struct_node(container, key))
		header.add_child(del)
	if container is Array and key != null:
		var idx := int(key)
		var up := Button.new()
		up.text = "↑"
		up.pressed.connect(func(): _move_struct_item(container, idx, -1))
		header.add_child(up)
		var down := Button.new()
		down.text = "↓"
		down.pressed.connect(func(): _move_struct_item(container, idx, 1))
		header.add_child(down)

	if is_branch:
		var children := VBoxContainer.new()
		node_box.add_child(children)
		if value is Dictionary:
			for k in (value as Dictionary):
				_build_struct_node(children, str(k), value[k], value, k, depth + 1)
			var add_row := HBoxContainer.new()
			add_row.add_theme_constant_override("separation", 6)
			children.add_child(add_row)
			var name_edit := LineEdit.new()
			name_edit.placeholder_text = "新键名"
			name_edit.custom_minimum_size = Vector2(200, 0)
			add_row.add_child(name_edit)
			var add_btn := Button.new()
			add_btn.text = "＋添加键"
			var template: Variant = null
			for k in (value as Dictionary):
				template = value[k]
				break
			add_btn.pressed.connect(func(): _add_struct_key(value, name_edit, template))
			add_row.add_child(add_btn)
		else:
			for i in (value as Array).size():
				_build_struct_node(children, "[%d]" % i, value[i], value, i, depth + 1)
			var add_btn2 := Button.new()
			add_btn2.text = "＋添加元素"
			add_btn2.pressed.connect(func(): _add_struct_element(value))
			children.add_child(add_btn2)

func _scalar_editor(value: Variant, container: Variant, key) -> Control:
	if value is bool:
		var cb := CheckBox.new()
		cb.button_pressed = value
		cb.toggled.connect(func(v): container[key] = v; _mark_struct_dirty())
		return cb
	if value is int or value is float:
		var sb := SpinBox.new()
		var as_int: bool = value is int or (value is float and value == floorf(value) and absf(value) < 1e9)
		sb.step = 1.0 if as_int else 0.05
		sb.min_value = -1000000.0
		sb.max_value = 1000000.0
		sb.value = float(value)
		sb.custom_minimum_size = Vector2(130, 0)
		sb.value_changed.connect(func(v): container[key] = int(v) if as_int else v; _mark_struct_dirty())
		return sb
	# 字符串：自动换行 + 手动按换行行数撑高（scroll_fit_content_height 在容器嵌套下不可靠）
	var te := TextEdit.new()
	te.text = str(value)
	te.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	te.scroll_fit_content_height = true
	te.custom_minimum_size = Vector2(560, 38)
	te.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var refit := func():
		var lines := 1
		for i in te.get_line_count():
			lines += int(te.call("get_line_wrap_count", i))
		var h: float = maxf(38.0, lines * float(te.call("get_line_height")) + 10.0)
		if absf(te.custom_minimum_size.y - h) > 1.0:
			te.custom_minimum_size.y = h
	te.text_changed.connect(func():
		container[key] = te.text
		_mark_struct_dirty()
		refit.call()
	)
	te.resized.connect(refit)
	refit.call_deferred()
	return te

func _delete_struct_node(container: Variant, key) -> void:
	if container is Dictionary:
		(container as Dictionary).erase(key)
	elif container is Array:
		(container as Array).remove_at(int(key))
	_mark_struct_dirty()
	_rebuild_struct()

func _move_struct_item(arr: Array, idx: int, dir: int) -> void:
	var j := idx + dir
	if j < 0 or j >= arr.size():
		return
	var tmp = arr[idx]
	arr[idx] = arr[j]
	arr[j] = tmp
	_mark_struct_dirty()
	_rebuild_struct()

func _add_struct_key(container: Dictionary, name_edit: LineEdit, template: Variant) -> void:
	var k := name_edit.text.strip_edges()
	if k == "":
		struct_status.text = "添加失败：键名为空"
		struct_status.modulate = Color(1, 0.5, 0.5)
		return
	if container.has(k):
		struct_status.text = "添加失败：键 %s 已存在" % k
		struct_status.modulate = Color(1, 0.5, 0.5)
		return
	container[k] = _default_like(template)
	_mark_struct_dirty()
	_rebuild_struct()

func _add_struct_element(arr: Array) -> void:
	if arr.is_empty():
		arr.append("")
	else:
		arr.append(_default_like(arr[arr.size() - 1]))
	_mark_struct_dirty()
	_rebuild_struct()

func _rename_key(container: Dictionary, old_key: String, new_key: String) -> void:
	var nk := new_key.strip_edges()
	if nk == "" or nk == old_key:
		return
	if container.has(nk):
		struct_status.text = "重命名失败：键 %s 已存在" % nk
		struct_status.modulate = Color(1, 0.5, 0.5)
		return
	var ordered := {}
	for k in container:
		ordered[nk if k == old_key else str(k)] = container[k]
	container.clear()
	for k in ordered:
		container[k] = ordered[k]
	_mark_struct_dirty()
	_rebuild_struct()

## 按模板值的形状生成默认值（字典保留键、数值归零、字符串留空）。
func _default_like(v: Variant) -> Variant:
	if v is Dictionary:
		var d := {}
		for k in v:
			d[k] = _default_like(v[k])
		return d
	if v is Array:
		var a: Array = []
		if not (v as Array).is_empty():
			a.append(_default_like(v[0]))
		return a
	if v is bool:
		return false
	if v is int or v is float:
		return 0
	return ""

func _save_structured() -> void:
	if struct_data == null:
		struct_status.text = "保存失败：当前无有效数据"
		struct_status.modulate = Color(1, 0.5, 0.5)
		return
	_write_table(_selected_table(), struct_data, struct_status)
	_load_table_text()

# ---------------- Tab3 JSON 源码 ----------------

func _build_raw_editor() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	v.add_child(top)

	top.add_child(_mk_label("数据表："))
	table_option = OptionButton.new()
	table_option.custom_minimum_size = Vector2(200, 0)
	for t in TABLE_FILES:
		table_option.add_item("%s (%s)" % [TABLE_NAMES[t], t])
	table_option.item_selected.connect(func(i): _select_table(TABLE_FILES[i]))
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
	editor_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(editor_status)

	code_edit = CodeEdit.new()
	code_edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_edit.placeholder_text = "在此直接编辑 JSON……"
	v.add_child(code_edit)

	var hint := Label.new()
	hint.text = "提示：保存前自动做 JSON 语法检查（语法错误不写入）；保存后写 .bak 备份、重载数据并全表校验。推荐日常用“结构化编辑”页，此页用于批量粘贴与兜底修复。"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.modulate = Color(0.65, 0.65, 0.65)
	v.add_child(hint)

	_load_table_text()
	return v

func _load_table_text() -> void:
	var t := _selected_table()
	var text := _read_table_text(t)
	code_edit.text = text
	var parsed: Variant = JSON.parse_string(text)
	var count_txt := "?"
	if parsed is Dictionary:
		var rows = (parsed as Dictionary).get(t, [])
		if rows is Array:
			count_txt = "%d 条记录" % (rows as Array).size()
		else:
			count_txt = "%d 个键" % (parsed as Dictionary).keys().size()
	editor_status.text = "已加载 %s.json（%s）" % [t, count_txt]
	editor_status.modulate = Color(0.7, 0.9, 0.7)

func _save_table() -> void:
	var t := _selected_table()
	var parsed: Variant = JSON.parse_string(code_edit.text)
	if parsed == null:
		editor_status.text = "保存失败：JSON 语法错误，未写入"
		editor_status.modulate = Color(1, 0.5, 0.5)
		return
	if not (parsed is Dictionary) or not (parsed as Dictionary).has(t):
		editor_status.text = "保存失败：顶层应包含 \"%s\" 数组/对象" % t
		editor_status.modulate = Color(1, 0.5, 0.5)
		return
	_write_table(t, parsed, editor_status)
	_load_structured()

# ---------------- Tab4 数据校验 ----------------

func _build_validator() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)

	var btn := Button.new()
	btn.text = "运行全表校验（重载数据后检查 ID/引用/越界/约束）"
	btn.pressed.connect(_run_validate)
	v.add_child(btn)

	counts_label = Label.new()
	counts_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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

# ---------------- 自检 ----------------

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
		_select_table(TABLE_FILES[i])
		if JSON.parse_string(code_edit.text) == null:
			printerr("SELFTEST FAIL: %s JSON 解析失败" % TABLE_FILES[i])
			failures += 1
		if struct_data == null:
			printerr("SELFTEST FAIL: %s 结构化加载失败" % TABLE_FILES[i])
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
