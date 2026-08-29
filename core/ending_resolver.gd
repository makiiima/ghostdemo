class_name EndingResolver
extends RefCounted
## 纯逻辑：结局判定。按 priority 升序取第一个满足条件的结局，保证唯一。

static func resolve(endings: Array, stats: Dictionary) -> Dictionary:
	var sorted := endings.duplicate()
	sorted.sort_custom(func(a, b): return int(a.get("priority", 99)) < int(b.get("priority", 99)))
	for e in sorted:
		if _match(str(e.get("condition", "always")), stats):
			return e
	return { "ending_id": "ENDING_MVP", "name": "MVP 验证完成", "condition": "always", "text": "流程结束。" }

static func _match(cond: String, stats: Dictionary) -> bool:
	if cond == "always":
		return true
	var parts := cond.split(">=")
	if parts.size() == 2:
		var key := parts[0].strip_edges()
		var value := int(parts[1].strip_edges())
		return int(stats.get(key, 0)) >= value
	return false
