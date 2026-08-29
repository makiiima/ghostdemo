extends Node
## 流程控制器：状态切换唯一入口。其余场景只提交完成事件。

const SCENES := {
	"main_menu": "res://scenes/main_menu.tscn",
	"briefing": "res://scenes/briefing/briefing.tscn",
	"draft": "res://scenes/draft/draft.tscn",
	"preview": "res://scenes/preview/preview.tscn",
	"battle": "res://scenes/battle/battle.tscn",
	"settlement": "res://scenes/settlement/settlement.tscn",
	"meta": "res://scenes/meta/meta.tscn",
	"ending": "res://scenes/ending/ending.tscn",
	"help": "res://scenes/help/help.tscn",
	"lab": "res://tools/data_lab.tscn",
}

var current := "main_menu"
var previous := ""
var pause_root: Control
var pause_dim: ColorRect

func _ready() -> void:
	# 暂停菜单要在 get_tree().paused 时仍可响应
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_pause_ui()

func _build_pause_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)

	var corner := Button.new()
	corner.text = "☰"
	corner.tooltip_text = "暂停菜单 (ESC)"
	corner.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	corner.offset_left = -46.0
	corner.offset_top = 6.0
	corner.offset_right = -10.0
	corner.offset_bottom = 34.0
	corner.focus_mode = Control.FOCUS_NONE
	corner.pressed.connect(_toggle_pause)
	layer.add_child(corner)

	pause_root = Control.new()
	pause_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_root.visible = false
	pause_root.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.add_child(pause_root)

	pause_dim = ColorRect.new()
	pause_dim.color = Color(0, 0, 0, 0.55)
	pause_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_root.add_child(pause_dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_root.add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)

	var title := Label.new()
	title.text = "已暂停（ESC 继续）"
	title.add_theme_font_size_override("font_size", 26)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)

	var cont := Button.new()
	cont.text = "继续"
	cont.custom_minimum_size = Vector2(220, 44)
	cont.pressed.connect(_toggle_pause)
	v.add_child(cont)

	var home := Button.new()
	home.text = "返回主菜单"
	home.custom_minimum_size = Vector2(220, 44)
	home.pressed.connect(_go_home)
	v.add_child(home)

func _toggle_pause() -> void:
	var paused := not get_tree().paused
	get_tree().paused = paused
	pause_root.visible = paused

func _go_home() -> void:
	get_tree().paused = false
	pause_root.visible = false
	goto("main_menu")

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if current == "main_menu":
			return
		_toggle_pause()
		get_viewport().set_input_as_handled()

func goto(state_name: String) -> void:
	if state_name != current:
		previous = current
		current = state_name
	get_tree().change_scene_to_file(SCENES[state_name])
