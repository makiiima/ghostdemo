class_name CardDraw
extends RefCounted
## 纯逻辑：抽卡。同轮槽位保证 1 目标卡 + 1 剧情卡 + 1 机制卡，其余自由；
## 同轮不重复；排除最近两轮用过的卡（连续 3 轮不重复）。

const SLOT_ORDER := ["target", "story", "mechanic", "free", "free", "free"]

static func draw_choices(cards: Array, rng_seed: int, history: Array) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed

	var banned := {}
	for prev in history:
		for id in prev:
			banned[str(id)] = true
	var pool := cards.filter(func(c): return not banned.has(str(c["card_id"])))

	var used := {}
	var picks: Array = []
	var warnings: Array = []
	for slot_type in SLOT_ORDER:
		var card := _pick(pool, used, slot_type, rng)
		if card.is_empty():
			card = _pick(pool, used, "any", rng)
			if card.is_empty():
				warnings.append("槽位 %s 无可用卡牌（数据池不足）" % slot_type)
				continue
		used[str(card["card_id"])] = true
		picks.append({ "card": card, "slot_type": slot_type })

	# 打乱展示顺序（仍由同一 rng 驱动，保持可复现）
	for i in range(picks.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = picks[i]
		picks[i] = picks[j]
		picks[j] = tmp

	return { "picks": picks, "warnings": warnings }

static func _pick(pool: Array, used: Dictionary, card_type: String, rng: RandomNumberGenerator) -> Dictionary:
	var cands: Array = []
	for c in pool:
		if used.has(str(c["card_id"])):
			continue
		if card_type == "any" or str(c.get("card_type", "free")) == card_type:
			cands.append(c)
	if cands.is_empty():
		return {}
	return cands[rng.randi_range(0, cands.size() - 1)]
