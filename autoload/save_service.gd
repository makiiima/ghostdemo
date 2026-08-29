extends Node
## 存档服务：单 JSON 读写 + 备份。先写临时文件，成功后替换。

const SAVE_PATH := "user://save.json"
const BAK_PATH := "user://save.bak"
const VERSION := 1

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func save_campaign(state: Dictionary) -> bool:
	var tmp := SAVE_PATH + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("SaveService: 无法写入临时文件")
		return false
	f.store_string(JSON.stringify({ "version": VERSION, "state": state }))
	f.close()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.rename_absolute(SAVE_PATH, BAK_PATH)
	return DirAccess.rename_absolute(tmp, SAVE_PATH) == OK

func load_campaign() -> Dictionary:
	if not has_save():
		return {}
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary) or int(parsed.get("version", 0)) != VERSION:
		return {}
	return parsed.get("state", {})

func delete_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)
	if FileAccess.file_exists(BAK_PATH):
		DirAccess.remove_absolute(BAK_PATH)
