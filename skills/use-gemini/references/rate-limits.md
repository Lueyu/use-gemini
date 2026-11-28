# 📊 Gemini 配额、429 与并发安全

## 429 长什么样（真实报文）

```
429 RESOURCE_EXHAUSTED
Quota exceeded for metric:
generativelanguage.googleapis.com/generate_content_paid_tier_input_token_count
limit: 2,000,000, model: gemini-4-carbon
Generate content input tokens per minute limit exceeded on Tier 1.
Please retry in 40.36655865s.
```

关键信息：
- 超的是 **input tokens per minute（TPM）**，不是次数；维度通常是 **模型 × 项目/计费账号 × 区域（global）**。
- `Please retry in Ns` 是 Google 给的**明确退避时间**，就等够它。
- 多个子代理共用同一个 key / 同一个 Google Cloud 项目时，配额是**共享**的，不是每个进程一份。

> 上面 2,000,000 TPM 是事故当时 gemini-4-carbon 在 Tier 1 的观测值。**具体数值以账户在 Google AI Studio / ai.dev rate-limit 页面显示为准，不同模型、免费/付费层差异很大，不要把这个数字写死给用户当承诺。**

## 为什么 agent 场景特别容易撞

1. **上下文大**：agent 每轮把历史+整文件读结果都带进 input，单请求几十万 input token 很常见。
2. **重试放大**：TIMEOUT/429 默认都可重试，且重发整份输入。一次失败 ×5 重试 = 输入 ×6。
3. **并发叠加**：N 个子代理同一秒起跑，共享同一个分钟桶。
4. **多模型/主代理也在花同一配额**：主会话 + 子代理 + 别的工具同时调 Google。

## 能"改配置"根除吗？

**不能根除，只能两端做文章：**

| 方向 | 手段 | 成本 | 根治程度 |
| --- | --- | --- | --- |
| 抬高天花板 | 启用计费、升到更高 Tier；申请提额 | 钱 + 账号动作（**必须用户自己决定**） | 更高但仍有上限 |
| 降低重复输入 | Prompt Caching（重复前缀命中缓存）；把大文件检索结果沉淀、别每轮重读 | 工程改造 | 有效，取决于模型是否支持 |
| 控制单请求体积 | grep 定位 + 小窗口 read；上下文压缩/摘要后再交给 Gemini | 零成本 | 高 |
| 控制并发 | 串行或 ≤2 并发；分批 + 错峰 ≥ retryDelay | 零成本 | 高（本 skill 默认策略） |
| 换模型分流 | 批量并行重活用别的厂商/网关模型，Gemini 只做关键推理 | 零成本 | 高 |
| 客户端限流 | 在网关/SDK 层做 TPM 令牌桶，从源头排队 | 工程量 | 最稳 |

## 并发安全速算（配 scripts/quota-calc.py）

保守公式：

```
需要的 TPM = 并发数 × 单请求输入 token × 每轮重试放大(建议按 1.5 估) × 每分钟轮数
安全条件   : 需要的 TPM ≤ 已知配额 × 0.7      # 留 30% 给主会话/突发/重试
```

例子（Tier1，TPM=2,000,000）：
- 5 并发 × 50 万输入 × 1.5 = 375 万/分钟（若同一分钟齐发）→ **必炸**（真实事故）。
- 2 并发 × 10 万输入 × 1.5 = 30 万/分钟 → 安全（约 15%）。
- 1 并发 × 40 万输入 × 1.5 = 60 万/分钟 → 安全（30%），但几乎没有给主会话余量，建议压缩到 30 万输入。

经验默认：
- **不知道用户 Tier / 免费层：Gemini 并发 = 1（串行）。**
- 已知付费 Tier1（200 万 TPM 档）：单请求 ≤10 万 token 时并发 ≤2。
- 任何时候单请求想上 30 万+ 输入：并发回到 1，并优先让别的模型做并行。

## 撞了 429 的处置流程

1. **先停火**：别再立刻重试；把正在 `retry-started` 空转的子代理停掉（重启宿主最干净），否则它们继续烧配额。
2. 读报文里的 `retryDelay`，等够（实测 40~47s；保守等到整分钟边界更稳）。
3. 降并发 / 拆小请求后再继续。
4. 同一分钟反复撞：说明持续需求 > 配额，要么串行化，要么和用户讨论升 Tier（不代办）。
5. 记录是哪个维度超的（input TPM / output TPM / RPM / RPD），对症：input 超→缩上下文/缓存；RPM 超→降并发加间隔；RPD 超→当天额度用尽，只能等或升级。

## 去哪里看自己的真实配额

- Google AI Studio → 用量/速率限制页
- https://ai.dev/rate-limit
- 报错 details 里的 `quotaMetric` / `quotaId` / `quotaValue`（最权威，就是这次被拒的那一项）
