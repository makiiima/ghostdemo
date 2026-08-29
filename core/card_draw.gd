class_name CardDraw
extends RefCounted
## 纯逻辑：按槽位惰性抽卡（v0.1 GDD 6.1：每次展示新卡时筛选候选）。
## 候选过滤：章节区间、目标群体、required/blocked_tags（对本轮已写入标签生效）、
## 跨轮冷却（cooldown_runs）、同轮不重复；命中后按 weight 带权随机。

const SLOT_ORDER := ["target", "story", "mechanic", "free", "free", "free"]

## ctx: {chapter_index:int, target_id:String, tags:Array(本轮已写入标签)}
static func eligible(cards: Array, ctx: Dictionary, used_ids: Dictionary, banned_ids: Dictionary, slot_type: String) -> Array:
	var cands: Array = []
	for c in cards:
		var cid := str(c["card_id"])
		if used_ids.has(cid) or banned_ids.has(cid):
			continue
		if slot_type != "any" and slot_type != "free" and str(c.get("card_type", "free")) != slot_type:
			continue
		var chapter := int(ctx.get("chapter_index", 1))
		if chapter < int(c.get("chapter_min", 1)) or chapter > int(c.get("chapter_max", 99)):
			continue
		var targets: Array = c.get("target_ids", [])
		if not targets.is_empty() and not targets.has(str(ctx.get("target_id", ""))):
			continue
		var tags: Array = ctx.get("tags", [])
		var blocked := false
		for rt in c.get("required_tags", []):
			if not tags.has(str(rt)):
				blocked = true
				break
		if not blocked:
			for bt in c.get("blocked_tags", []):
				if tags.has(str(bt)):
					blocked = true
					break
		if blocked:
			continue
		cands.append(c)
	return cands

## 带权随机抽一张；候选为空返回 {}（调用方负责兜底与告警，不静默跳过）。
static func draw_one(cards: Array, ctx: Dictionary, used_ids: Dictionary, banned_ids: Dictionary, slot_type: String, rng_seed: int) -> Dictionary:
	var cands := eligible(cards, ctx, used_ids, banned_ids, slot_type)
	if cands.is_empty():
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var total := 0
	for c in cands:
		total += maxi(1, int(c.get("weight", 100)))
	var roll := rng.randi_range(1, total)
	for c in cands:
		roll -= maxi(1, int(c.get("weight", 100)))
		if roll <= 0:
			return c
	return cands[cands.size() - 1]
