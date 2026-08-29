# 《舆论创作者：双循环》WIKI

> 面向两类读者：**玩家**（第一部分：规则与系统）和**配表者**（第二部分：数据表修改指南）。
> 文档对应仓库当前实现；所有数值以 `data/*.json` 为唯一权威源，本文只做解释。
> 更新约定：改了表里的机制 → 同步改本文对应章节。

---

## 目录

- Part A 玩家手册
  - A1 游戏一句话
  - A2 一轮的流程
  - A3 四项视频参数
  - A4 叙事标签
  - A5 目标群体（三大雷区）
  - A6 评论区战斗（操作 / 敌人图鉴 / 回复弹强化 / 派系内战 / 突发事件）
  - A7 结算与长期指标
  - A8 永久成长与结局
- Part B 配表者手册
  - B1 数据文件总览
  - B2 通用规范
  - B3 抽卡算法（选择如何影响候选）
  - B4 发布编译器公式
  - B5 结算公式
  - B6 新增/修改卡牌
  - B7 新增/修改敌人
  - B8 新增/修改战斗事件
  - B9 新增/修改目标群体
  - B10 tuning.json 全字段
  - B11 工具链（调试台 / 校验 / 冒烟 / Seed 复现）

---

# Part A 玩家手册

## A1 游戏一句话

你是一个二次区视频主：用**六次二选一**捏出 videos 的参数 → 参数决定**评论区刷出什么敌人** → 在竖屏评论区里开炮求生、收割点赞 → 三轮之后，数据决定你的结局。

## A2 一轮的流程

| 阶段 | 你做什么 | 关键反馈 |
|---|---|---|
| 简报 | 看本轮随机受众、舒适区、敏感点 | 明确本轮雷区 |
| 视频制作 | 6 次二选一，实时改四参数、写标签 | 参数条变化；选项只显示方向箭头（永久技能可解锁精确数值） |
| 发布预览 | 看编译结果：主要敌人、风险等级、收益倍率、规则轨迹 | 这页就是"你的选择 → 评论区"的账单 |
| 评论战斗 | 竖屏走位 + 自动瞄准开炮 + 升级强化子弹 | 敌人构成 = 你刚才的选择 |
| 结算 | 点赞×倍率→流量；准确度→信誉；造谣度→争议；暴露风险累计 | 2~5 条关键因果 |
| 成长（偶数轮后） | 三选一永久技能 | 下一轮立刻生效 |

## A3 四项视频参数（0–100，每轮从 35 起步）

| 参数 | 偏低 | 较高 | 过高 |
|---|---|---|---|
| 准确度 accuracy | 被查证，信誉下降，招来查证党 | 提高信誉，克制查证党 | 内容平直，流量下降 |
| 专业度 professionalism | 被挑错，招来杠精 | 论证强，说服核心受众 | 门槛高，观众离场 |
| 造谣度 rumor | 话题平淡，只有路人 | 争议与收益倍率上涨 | 举报机增多，暴露风险大涨 |
| 上价值 value | 缺乏号召 | 阵营凝聚与转发 | 立场反噬，小作文审判 |

没有万能安全区——**每个目标群体的舒适区不同**（见 A5）。

## A4 叙事标签

每次选择会写入一个标签，标签直接改写敌人权重，还可能埋下战斗中的"惊喜"：

| 标签 | 通用效果（所有群体） |
|---|---|
| 未证实说法 | 举报机 +25 |
| 人身攻击 | 杠精 +20 |
| 分裂阵营 | 小作文墙 +20（派系群体还有额外增援） |
| 粉丝服务 | 路人 +15 |
| 数据表格 | 杠精 -15 |
| 引用来源 / 匿名爆料 / 横向对比 / 蹭热点 / 商务合作 / 更新计划 | 群体专属效果，见 A5 |

## A5 目标群体（每轮从候选池随机）

| | 软脑网络 (A) | 饭盒游戏 (B) | 卡了网络 (C) |
|---|---|---|---|
| 一句话 | 逐帧找漏洞的核心玩家 | 立场审判的内容党 | 一点就着的派系战场 |
| 舒适区 | 准确 55~100 / 专业 45~80 / 造谣 0~35 / 价值 15~55 | 准确 50~90 / 专业 55~90 / 造谣 0~40 / 价值 35~75 | 准确 30~70 / 专业 20~60 / 造谣 30~80 / 价值 40~90 |
| 专属雷区 | 准确<40：查证党+22；准确>70：查证党-20；专业<35：杠精+25 | 价值>70：小作文+20；造谣>60：路人-15 | 造谣>50：红蓝派系各+15 |
| 专属标签反应 | 引用来源：查证-15；匿名爆料：查证+20 | 分裂阵营：小作文+15；数据表格：小作文-10 | 分裂阵营：红蓝各+20；人身攻击：蓝派+15；引用来源：红派-10 |
| 舆论规律 | "讲不通就会被逐帧审判" | "内容可以吵，屁股不能歪" | "不看逻辑，看谁声音大" |

轮次候选池：第 1 轮固定 A；第 2 轮 A/B 随机；第 3 轮 A/B/C 随机。**先读简报再定打法**。

## A6 评论区战斗

**操作**：A/D 或 ←/→ 在底部左右移动；回复弹自动瞄准最近的敌人；击杀直接获得点赞与经验，无需拾取。

**敌人图鉴**（颜色即战场气泡颜色）：

| 敌人 | 行为 | 数值 | 出现条件 |
|---|---|---|---|
| 路人评论（灰） | 直线下坠+左右轻摆 | HP2 伤1 赞1 | 常驻；造谣<20 增多 |
| 查证党（蓝） | 悬停高空发射"证据"弹 | HP4 伤1 赞2 | 准确<40 增多；准确>70/引用来源减少 |
| 杠精（橙） | 高速追踪 | HP1 伤1 赞1 | 专业<35 成群；人身攻击+；数据表格- |
| 小作文墙（紫） | 慢速肉盾 | HP12 伤2 赞4 | 价值>70 或分裂阵营 |
| 举报机（红） | 压你的横线，接触+2暴露，触底再+1 | HP3 伤0 赞2 | 造谣>60 或未证实说法 |
| 红派卡了人（红） | 追击；同派阵亡→存活者加速15%（可叠加） | HP3 伤1 赞2 | 仅卡了网络 |
| 蓝派卡了人（靛） | 同上 | HP3 伤1 赞2 | 仅卡了网络 |

**回复弹强化**（升级三选一，全部改造同一颗子弹）：

| 强化 | 每级效果 | 定位 |
|---|---|---|
| 长文重锤 | 伤害+1 | 单体爆发（基数越大边际越低） |
| 快速回评 | 射速 +20/25/30% | 射速流 |
| 多发齐射 | +1 发，各自索敌（额外弹伤害-20%） | 多目标覆盖 |
| 逐条穿透 | 穿透 1/2/3 人 | 直线清排 |
| 转发连锁 | 命中后弹射到 200px 内下一个敌人，伤害×0.65/跳 | 弹幕连携 |
| 爆点引爆 | 命中爆炸，范围 60/100/140，伤害 1/2/3 | AOE |

命中结算链：直伤 → 爆点 AOE → 物理弹射。**弹体大小与伤害成正比**——看弹幕就知道自己多凶。

**派系内战**：红蓝接触互相掉血。同派阵亡会让存活同派狂化加速——滚雪球式混战。

**突发事件**：部分稀有选项会在战斗中**毫无预警**地触发节目效果事件（横幅突入播报）。没有预告，只有巨魔。

## A7 结算与长期指标

| 指标 | 来源 | 作用 |
|---|---|---|
| 流量 fame | 点赞 × 收益倍率 | 结局判定 |
| 信誉 credibility | (准确度-50)/8 | 结局判定、媒体路线 |
| 争议 controversy | (造谣度-50)/8 | 结局判定 |
| 暴露风险 exposure | 战斗中累计（举报机为主） | ≥15 触发最坏结局 |
| 公司好感 | （MVP 中恒为 0） | 未来路线 |

舆情失控（生命归零）：收益减半、暴露+3，**流程继续**，不重开。

## A8 永久成长与结局

偶数轮后三选一（每轮 1 次，效果立即可感）：

| 技能 | 效果 |
|---|---|
| 数据直觉 | 制作时显示参数精确变化数值 |
| 抗压训练 | 生命上限+25% |
| 快速回评 | 回复弹伤害+25% |
| 查证习惯 | 每轮可重抽当前卡一次 |
| 冷处理 | 结算暴露风险-20% |
| 热度收割 | 击杀点赞+25% |

三轮结束结局判定（优先级从上到下）：**被开盒围殴**（暴露≥15）→ **成为二游 KOL**（累计点赞≥120）→ **MVP 验证完成**（兜底）。

---

# Part B 配表者手册

## B1 数据文件总览

| 文件 | 主键 | 职责 |
|---|---|---|
| `data/rounds.json` | round_id | 轮次：章节、时长、难度预算、受众候选池 |
| `data/cards.json` | card_id | 视频卡：左右选项、参数变化、标签、门控、事件绑定 |
| `data/targets.json` | target_id | 目标群体：舒适区、基础权重、专属规则 |
| `data/compiler_rules.json` | rule_id | 全局编译规则（通用舆论物理） |
| `data/enemies.json` | enemy_id | 敌人：行为、数值、颜色、图鉴文案 |
| `data/upgrades.json` | upgrade_id | 回复弹强化池（等级效果） |
| `data/meta_skills.json` | skill_id | 永久成长技能 |
| `data/endings.json` | ending_id | 结局条件（priority 升序首个满足者） |
| `data/combat_events.json` | event_id | 战斗突发事件 |
| `data/tuning.json` | — | 全局调参（战斗手感/编译/结算/升级曲线） |

## B2 通用规范

- ID 一律小写蛇形（`card_t01`、`ev_viral_boost`），**发布后不得复用为其他含义**
- 所有权重为非负整数；区间一律 `[min, max]` 双闭
- 参数键固定 4 个：`accuracy / professionalism / rumor / value`
- 标签键必须在 `compiler_rules.tags` 里登记（显示名也在这）
- 玩家可见文案直接写中文（含敌人的 `desc`/`trigger`，会同步显示在游戏内帮助页）
- 保存走调试台：自动 `.bak` 备份 + 保存后全表校验（ID 重复/引用缺失/越界会直接报出来）

## B3 抽卡算法（选择如何影响候选）

每轮 6 个槽位 = 目标卡 + 剧情卡 + 机制卡 + 3 自由槽（顺序已打乱）。**逐槽惰性抽卡**：展示每张卡时才实时筛选，因此**前面选择写入的标签会改变后面卡的候选池**。

候选过滤链（全部满足才入选）：

1. `chapter_min ≤ 当前章节 ≤ chapter_max`
2. `target_ids` 为空 = 通用；否则须包含本轮受众
3. `required_tags` ⊆ 本轮已写入标签；`blocked_tags` 与本轮已写入标签无交集
4. 不在跨轮冷却中：`cooldown_runs=3` 表示用过之后**接下来 2 轮**不可再现
5. 本轮未被抽过

命中后按 `weight` 带权随机。候选枯竭会回退到任意类型卡；仍无卡 = 数据错误（会告警，流程不死锁）。

**设计含义**：想让某张卡"只在造谣流里出现"，给它 `required_tags: ["unverified_claim"]`；想禁止"引用来源之后再煽动"，给煽动卡 `blocked_tags: ["cited_source"]`。

## B4 发布编译器公式

```
基础权重 = target.base_weights
+ 全局 param_rules（compiler_rules）+ 全局 tag_rules
+ 专属 param_rules/tag_rules（target.exclusive_rules，同 schema）
→ 权重 clamp 到 ≥0；总和为 0 时兜底路人评论

难度预算 budget = budget_base + 造谣度/10 + 暴露风险/5
生成间隔 = clamp(2.4 − budget×0.06, 0.6, 2.6) 秒，随战斗时间再加速
收益倍率 = 1 + 造谣度/120 + max(0, 准确度−50)/200
风险 = 造谣度×0.5 + 暴露×2 (+8 若有未证实说法标签) → 低/中/高/极高（阈值 15/30/45）
```

规则可加负数（压制类）。全局规则放"通识"，群体个性放 `exclusive_rules`，**不要两边重复**。

## B5 结算公式

```
流量   += round(点赞 × 收益倍率)
信誉   += round((准确度 − 50) / 8)
争议   += round((造谣度 − 50) / 8)
暴露   += ceil(战斗获取 × 冷处理乘数)
失控时：流量×0.5，暴露+3
```

## B6 新增/修改卡牌

最小可用模板：

```json
{
  "card_id": "card_t15",
  "card_type": "target",            // target / story / mechanic
  "target_ids": ["FACTION_B"],      // 空 = 全群体通用
  "chapter_min": 1, "chapter_max": 9,
  "weight": 100,                    // 带权抽取，1 起步
  "cooldown_runs": 3,               // 用过后不可再现的轮数
  "required_tags": [],              // 本轮已有这些标签才出现
  "blocked_tags": [],               // 本轮已有这些标签则禁出
  "title": "卡牌标题",
  "options": [                      // 必须恰好 2 个
    {
      "option_id": "t15_a",         // 卡内唯一
      "text": "选项文案",
      "deltas": { "accuracy": 8, "professionalism": 6, "rumor": -4, "value": 0 },
      "tag": "cited_source",        // 写入的标签
      "hint": "方向提示（玩家可见）",
      "combat_event": "ev_xxx"      // 可选：绑定战斗突发事件
    },
    { "...第二个选项..." }
  ]
}
```

校验规则：`weight≥1`、`cooldown_runs≥1`、`chapter_min≤chapter_max`、每个选项 ≥2 项非零参数变化、`|delta|≤100`、标签与事件引用必须存在、目标卡必须有 `target_ids`。
**注意池子深度**：轮次要从候选池抽 6 张（含槽位类型约束 + 跨轮冷却），加新群体/新池子时先在调试台跑一轮流程冒烟确认抽得满。

## B7 新增/修改敌人

```json
{
  "enemy_id": "faction_red",
  "name": "红派卡了人",
  "hp": 3, "speed": 95.0, "damage": 1, "radius": 10.0,
  "behavior": "chase",              // chase / ranged / tracker / reporter
  "like_value": 2,
  "color": "#ef5350",               // 战场气泡与图鉴色块
  "faction": "red",                 // 可选：同派阵亡→存活者加速；异派接触互殴
  "desc": "行为描述（帮助页显示）",
  "trigger": "出现条件（帮助页显示）",
  "hold_y": 300.0,                  // 仅 ranged：悬停高度
  "attack_interval": 2.0,           // 仅 ranged
  "projectile_speed": 260.0,        // 仅 ranged
  "exposure_per_hit": 2.0           // 仅 reporter
}
```

行为语义：`chase` 直线下坠+横摆并撞击；`ranged` 下落到 hold_y 悬停射击；`tracker` 全程追踪；`reporter` 贴横线压制、接触加暴露。新增敌人后记得：目标群体的 `base_weights` 里给它权重，否则永远刷不出来。

## B8 新增/修改战斗事件

```json
{
  "event_id": "ev_xxx", "name": "事件名", "desc": "触发时横幅播报的文案",
  "rarity": "common",               // common / rare / epic（决定横幅颜色与强度定位）
  "kind": "spawn_wave", "params": { "enemy_id": "report_bot", "count": 4 }
}
```

kind 与 params 契约：

| kind | params | 效果 |
|---|---|---|
| fire_rate_mult | mult, duration, spawn_mult? | 射速×mult；spawn_mult 同步提高刷怪密度 |
| spawn_wave | enemy_id, count | 立即刷一波指定敌人 |
| like_mult | mult, duration, wave_enemy?, wave_count? | 点赞×mult；可附带刷波 |
| remove_enemy | enemy_id | 场上该类敌人全部退场 |
| enemy_speed_mult | mult, duration | 全体敌人速度×mult |
| faction_war | count, hp_mult? | 红蓝各刷 count 个（成对同 x 落地），立即接战 |
| freeze | duration | 全场敌人石化（仍可被打） |
| purge | ratio | 随机删除 ratio 比例的敌人 |
| troll_mode | speed_mult, like_mult, duration | 敌人提速 + 点赞加成同时生效 |

事件**不做预告**（设计决定：突入感）。绑定方式：卡牌选项加 `"combat_event": "事件ID"`；触发时刻由战斗种子在时长的 25%~70% 之间随机。
强度分级基准：common=温和干扰 / rare=明显改变节奏 / epic=足以翻盘。

## B9 新增/修改目标群体

```json
{
  "target_id": "FACTION_D",
  "name": "显示名",
  "description": "图鉴描述", "briefing": "一句话雷区提示",
  "comfort_zone": { "accuracy": [x,y], "professionalism": [x,y], "rumor": [x,y], "value": [x,y] },
  "base_weights": { "casual_comment": 40, "...": ... },
  "exclusive_rules": {
    "param_rules": [ { "rule_id": "...", "priority": 10, "param": "rumor", "op": "above", "threshold": 50, "enemy": "...", "weight_add": 15, "cause": "轨迹文案" } ],
    "tag_rules": [ { "rule_id": "...", "priority": 10, "tag": "hot_topic", "enemy": "...", "weight_add": 10, "cause": "..." } ]
  }
}
```

接入轮次：把新 target_id 加进 `rounds.json` 对应轮的 `target_pool`。同时确认卡池里有 `target_ids` 包含它的目标卡（每群体建议 ≥3 张起步），否则目标槽会枯竭。群体差异 = 专属规则 + 基础权重 + 专属卡，三条腿缺一不可。

## B10 tuning.json 全字段

| 分组.键 | 默认 | 说明 |
|---|---|---|
| player.base_hp | 10.0 | 玩家基础生命 |
| player.move_speed | 420.0 | 横移速度 |
| player.invuln_time | 0.6 | 受击无敌帧（秒） |
| attack.base_damage | 1 | 回复弹基础伤害 |
| attack.base_interval | 0.45 | 基础射击间隔（秒） |
| attack.bullet_speed | 720.0 | 弹速 |
| attack.attack_range | 1100.0 | 自动瞄准索敌范围 |
| spawn.late_acceleration | 0.55 | 战斗后期刷怪加速比例 |
| spawn.late_min_factor | 0.5 | 刷怪间隔下限系数 |
| spawn.max_enemies | 100 | 场上敌人上限 |
| compiler.reward_rumor_div | 120 | 收益倍率的造谣除数 |
| compiler.reward_accuracy_div | 200 | 收益倍率的准确除数 |
| compiler.budget_rumor_div | 10 | 预算的造谣除数 |
| compiler.budget_exposure_div | 5 | 预算的暴露除数 |
| compiler.risk_tag_bonus | 8 | 未证实说法标签的风险加成 |
| compiler.risk_levels | [15,30,45] | 中/高/极高阈值 |
| settlement.credibility_div | 8 | 信誉换算除数 |
| settlement.controversy_div | 8 | 争议换算除数 |
| settlement.failed_fame_factor | 0.5 | 失控流量折减 |
| settlement.failed_exposure | 3 | 失控暴露惩罚 |
| leveling.xp_base | 5 | 一级所需经验基数 |
| leveling.xp_growth | 1.5 | 每级经验成长系数 |
| battle_misc.report_escape_exposure | 1.0 | 举报机触底暴露 |

## B11 工具链

- **调试台**（主菜单 → 调试工具；进入自动切 1280×720 横屏，返回游戏恢复竖屏）：
  - 参数实验台：滑杆/标签/暴露/Seed → 实时编译，支持切换目标群体对比权重分布；"三组典型向量对比"验证无通用最优解
  - 结构化编辑：树状 JSON 编辑器（增删节点/改键/排序，数值自动区分整小数），保存自动备份+校验
  - JSON 源码：批量粘贴与兜底修复
  - 数据校验：全表 ID/引用/越界/约束检查
- **命令行**（Godot 4.7）：

```bash
# 数据校验（错误退出码非 0，可接 CI）
Godot --headless --path . --script res://tools/validate.gd

# 纯逻辑单元测试
Godot --headless --path . --script res://tests/test_core.gd

# 全流程逻辑冒烟（3 轮抽卡→编译→结算→成长→结局）
Godot --headless --path . res://tests/flow_smoke.tscn

# 战斗冒烟（自动选卡打一场，秒数可调）
Godot --headless --path . res://scenes/battle/battle.tscn -- --smoke --smoke-time=30
```

- **Seed 复现**：简报页左上角显示 `Seed`。同 Seed = 同抽卡、同受众、同事件时刻；复制 Seed + 选择序列即可复现任意一轮。
- **改表即改游戏**：所有玩法内容（卡/敌/事件/规则/数值）都在 `data/*.json`，不改代码。改完用调试台保存（自动校验），再跑一次 flow_smoke 确认 3 轮抽得满、打得通。
