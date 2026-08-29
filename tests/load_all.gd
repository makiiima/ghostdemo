extends SceneTree
## 全资源加载冒烟：确认所有脚本与场景可解析。
## Godot --headless --path . --script res://tests/load_all.gd

func _initialize() -> void:
	var failures := 0
	var paths: Array = []
	_collect("res://autoload", paths)
	_collect("res://core", paths)
	_collect("res://scenes", paths)
	_collect("res://tests", paths)
	_collect("res://tools", paths)
	for p in paths:
		if p.ends_with(".gd"):
			var s = load(p)
			# --script 模式下 autoload 脚本与本脚本自身无法重新编译（缺全局单例），跳过严格检查
			var strict: bool = not p.begins_with("res://autoload/") and p != "res://tests/load_all.gd"
			if s == null or not (s is Script) or (strict and (s as Script).reload() != OK):
				printerr("LOAD FAIL: " + p)
				failures += 1
		elif p.ends_with(".tscn"):
			var s2 = load(p)
			if s2 == null:
				printerr("LOAD FAIL: " + p)
				failures += 1
	if failures == 0:
		print("ALL RESOURCES LOAD OK (%d)" % paths.size())
		quit(0)
	else:
		printerr("%d RESOURCES FAILED" % failures)
		quit(1)

func _collect(dir_path: String, out: Array) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var f := dir.get_next()
	while f != "":
		var full := dir_path + "/" + f
		if dir.current_is_dir():
			if not f.begins_with("."):
				_collect(full, out)
		else:
			if f.ends_with(".gd") or f.ends_with(".tscn"):
				out.append(full)
		f = dir.get_next()
