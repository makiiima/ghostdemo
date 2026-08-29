---
document_type: developer_tech_design
version: 0.2
status: draft_for_vertical_slice
engine: Godot 4.x + GDScript
target_platform: PC（键鼠）
companion: GDD.md
---

# 技术设计 v0.2（Godot）

> v0.1 → v0.2：引擎已定为 Godot 4.x（仓库已建 4.7 项目）。
> 删除引擎无关伪类型、视图模型／事件总线、输入抽象、事务式存档、
> 完整本地化 Key 系统、性能压测基线、自动模拟器。
> 原 v0.1 保留在 `../舆论创作者双循环_开发者技术设计说明_v0.1.md`。

## 1. 结构原则

只分三层，不做四层架构：

```text
纯逻辑（RefCounted／静态函数，不引用场景、节点、渲染、输入）
    ↑ 可脱离场景运行并单测
场景脚本（Autoload + Scene，只做输入、表现、流程接线）
    ↑ 只通过服务接口调用纯逻辑
数据（JSON + 稳定 ID；文本直接写中文，不建 Key 系统）
```

- 编译、结算、结局判定必须是纯逻辑；战斗运行是唯一例外（允许场景依赖）。
- 流程切换只由 `GameFlowController`（Autoload）负责，其余只提交完成事件。
- 玩家可见文本直接写在 JSON 数据里；将来做多语言再迁移 Key，不动 ID 语义。

## 2. 主状态机

```mermaid
stateDiagram-v2
    [*] --> Boot
    Boot --> MainMenu
    MainMenu --> Briefing: New Game / Continue
    Briefing --> VideoDraft
    VideoDraft --> PublishPreview: Six choices completed
    PublishPreview --> Combat: Confirm publish
    Combat --> Settlement: Timer ended or player defeated
    Settlement --> Briefing: Odd round and round less than 18
    Settlement --> MetaGrowth: Even round and round less than 18
    MetaGrowth --> Briefing: Skill selected
    Settlement --> FinalSpecialization: Round 18 completed
    FinalSpecialization --> Ending
    Ending --> Credits
    Credits --> MainMenu
```

## 3. 服务清单（Autoload）

| 服务 | 职责 | 不负责 |
|---|---|---|
| `GameFlowController` | 状态切换、轮次推进、异常回退 | 抽卡、敌人、结局 |
| `DataCatalog` | 加载 JSON、索引、校验 | 存档 |
| `CampaignService` | 新档、长期状态、轮次上下文、抽卡、草稿应用 | UI |
| `SettlementService` | 结算、成长选项、结局判定（纯逻辑） | 演出 |
| `BattleCompiler` | 纯函数：草稿 → 战斗配置 | 运行战斗 |
| `BattleRuntime` | 战斗：移动、敌人、掉落、升级、计时 | 永久成长 |
| `SaveService` | 单 JSON 读写、备份、版本识别 | 生成数据 |

行为差异（技能、敌人、结算）通过数据表 + 小型注册表（`effect_id → handler`）实现，避免为每种敌人写完整脚本。

## 4. 关键实现规则

### 4.1 编译器（纯函数）

```text
CompileBattle(round_def, target_def, draft, campaign_snapshot, rules, round_seed) -> config
```

输出：敌人权重表、生成曲线、精英／Boss 规则、收益倍率、预览提示、规则轨迹、`config_hash`。

固定顺序：目标基础 → 四参数 → 标签 → 技能 → 章节 → 清理 → 归一化 → 预览 → 轨迹。同输入同 Seed 必须同结果。规则轨迹只实现一份，发布预览、结算回顾、调试共用，禁止分别推导三套。

### 4.2 卡片与草稿

```gdscript
new_value = clampi(old_value + delta + skill_modifier, 0, 100)
```

- 每张卡 ≥ 2 项参数变化、≥ 1 标签；连续 3 轮不重复；同轮不重复。
- 同轮槽位：1 目标卡 + 1 剧情卡 + 1 机制卡，其余带权随机。
- 候选不足：记录数据错误，用明确定义的备用池补齐，不静默跳过。
- 发布前冻结草稿并生成哈希，战斗开始后禁止修改。

### 4.3 随机数

`campaign_seed` 派生三个独立流：`card_rng`、`combat_rng`、`meta_rng`（`seed = derive(campaign_seed, round_index, stream)`）。禁止使用引擎全局随机。

日志记录：Seed、六次选择、配置哈希、成长选择。QA 复制 Seed 与选择序列即可复现。

### 4.4 存档

- 单文件 `user://save.json` 备份为 `save.bak`；先写临时文件，校验后替换。
- 字段带 `version`；旧版本直接重建或丢弃，不写迁移链。
- 保存点 3 个：结算后、成长选择后、结局后。
- 战斗中途不存档；退出再进从本轮简报重开，不推进历史。
- 不做事务 ID：单机顺序流程由状态机防重复结算；结算函数仍保持幂等（同输入同产出）。

### 4.5 战斗

- 约 5 分钟；对象池预热；升级时暂停（设置可切慢速，切片只做暂停）。
- 上限 100 个活动敌人；只做空间分离或视觉避让，不做完整物理碰撞。
- 生命归零：停止生成 → 结算已获收益 → 应用失败惩罚但不清空 → 正常进入结算。
- 玩家可见文本不遮挡碰撞体与危险预警；视频参数用图标 + 文字，不能只用颜色。

## 5. 数据表（`data/*.json`）

| 数据 | 主键 | 用途 |
|---|---|---|
| `rounds` | `round_id` | 18 轮章节、目标、时长、Boss |
| `cards` | `card_id` | 卡片、选项、参数变化、标签 |
| `targets` | `target_id` | 舒适区、基础权重、专属规则 |
| `compiler_rules` | `rule_id` | 参数／标签 → 战斗映射 |
| `enemies` | `enemy_id` | 行为、属性、资源引用 |
| `upgrades` | `upgrade_id` | 单场回复策略与等级 |
| `meta_skills` | `skill_id` | 永久节点、前置、互斥 |
| `settlement_rules` | `rule_id` | 战斗结果 → 长期指标 |
| `endings` | `ending_id` | 条件、优先级、演出引用 |

通用规范：稳定 ASCII ID；所有权重为非负整数；区间统一 `[min, max]`；规则带 `priority` + `rule_id`。构建前校验脚本对以下情况报错退出：ID 重复或引用缺失、参数越界、权重和为 0、技能前置成环、某轮抽不满合法卡、偶数轮缺成长、第 18 轮缺职业定型。

## 6. 调试工具（切片前必须）

1. 参数实验台 + 规则轨迹（合并一个面板）。
2. Seed 输入／复制／重放。
3. 数据校验命令（`godot --headless --script tools/validate.gd`，错误返回非零退出码）。
4. 轮次跳转器（可选，方便验证）。

自动 18 轮模拟器延后到 60 分钟 Alpha，不作切片依赖。

## 7. 测试

单元（无场景，最小断言脚本即可，不必引入测试框架）：参数 clamp；卡片筛选；同种子同序列；编译器哈希；结算幂等；结局唯一。

集成：状态流转；偶数轮进入成长；第 18 轮收束；存档重载不重复结算。

切片退出条件：

- 两轮胜利／失败路径均可完成；
- 成长后战斗出现肉眼可辨变化；
- 至少两组参数产生明显不同敌群；
- 开发者能从轨迹解释差异来源；
- 纯改 JSON 可新增卡／敌，不改代码。

人工验证：自己 5 局 + 2 名外部试玩各 1 局（关注 10 分钟轮次感与因果可读性）。

## 8. 目录结构

```text
res://
  autoload/      # game_flow.gd data_catalog.gd campaign_service.gd save_service.gd
  core/          # battle_compiler.gd settlement.gd ending_resolver.gd（纯逻辑）
  scenes/        # briefing/ draft/ preview/ battle/ settlement/ meta/ ending/
  data/          # *.json（策划唯一源，改这里不加代码）
  tools/         # parameter_lab.tscn seed_replay.gd validate.gd
  tests/         # test_*.gd
```

## 9. 风险与对策（简版）

| 风险 | 对策 |
|---|---|
| 双玩法脱节 | 编译器 + 预览 + 轨迹一条数据链，纯函数单测 |
| 内容产能不足／重复 | 60 分钟 Alpha 先行；按 GDD §8 砍量 |
| 参数 × 目标平衡爆炸 | 每章只让 1–2 个参数主导，其余微调 |
| 影射返工 | 全程原创 ID 与名称，文本在 JSON 里好改 |
| 战斗性能 | 对象池 + 100 敌上限；正式压测延后 |

## 10. 明确不做（v1）

本地化 Key 系统、手柄／触屏输入层、完整可访问性基线（保留：四参数图标 + 文字、闪烁削弱）、存档迁移链、事务 ID、自动模拟器、300 敌人压测、成就与云存档。

## 11. 开工前需确认

名称与主角、四个群体正式名、媒体结局含义、讽刺尺度、“造谣度”显示名、美术占位方案、视频阶段交互（点击／滑动）。以上只影响内容与表现，不阻塞 T01–T03 的逻辑与数据模型。
