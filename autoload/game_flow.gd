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

func goto(state_name: String) -> void:
	if state_name != current:
		previous = current
		current = state_name
	get_tree().change_scene_to_file(SCENES[state_name])
