class_name VideoParams
extends RefCounted
## 四项视频参数的显示名与方向箭头（选项只预览方向；永久技能解锁精确数值）。

const NAMES := {
	"accuracy": "准确度",
	"professionalism": "专业度",
	"rumor": "造谣度",
	"value": "上价值",
}

static func param_name(key: String) -> String:
	return str(NAMES.get(key, key))

static func delta_text(key: String, delta: int, exact: bool) -> String:
	if exact:
		return "%s %+d" % [param_name(key), delta]
	if delta == 0:
		return "%s →" % param_name(key)
	return "%s %s" % [param_name(key), "↑" if delta > 0 else "↓"]
