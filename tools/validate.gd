extends SceneTree
## 数据校验命令：godot --headless --path . --script res://tools/validate.gd
## 错误返回非零退出码。

func _initialize() -> void:
	var catalog_script := load("res://autoload/data_catalog.gd")
	var catalog: Node = catalog_script.new()
	catalog.load_all()
	var errors: Array = catalog.validate()
	catalog.free()
	if errors.is_empty():
		print("DATA OK")
		quit(0)
	else:
		for e in errors:
			printerr("DATA ERROR: " + str(e))
		quit(1)
