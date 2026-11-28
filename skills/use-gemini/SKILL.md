---
name: use-gemini
description: Use when the user wants to install, configure, troubleshoot, or stably run Google Gemini models (gemini-4-carbon/argon/pro/flash) inside an AI coding agent (DeepSeek Harness/DSH, Claude Code, Codex, CodeBuddy, or any OpenAI-compatible client), or when Gemini fails with timeout/hang, empty replies, 429 RESOURCE_EXHAUSTED quota errors, subagent failures under parallelism, or needs proxy setup (HTTP_PROXY/HTTPS_PROXY/NO_PROXY, TUN, v2rayN/V2Ray/Clash/Veee). Also use when tuning stream idle timeout, retry policy, maxTokens, or deciding safe subagent concurrency against Google rate limits.
license: MIT
metadata:
  author: Lueyu
  version: "1.0.0"
  language: zh-CN
compatibility: Agent hosts that read Agent Skills (DeepSeek Harness, Claude Code, Codex, compatible clients). Troubleshooting scripts require Node.js 18+ (connectivity/quota) and optionally PowerShell 5.1+ on Windows.
---

# 🚀 use-gemini — 让 Gemini 在你的 Agent 里真正跑稳

> 这个 skill 是从 **一连串真实事故** 里长出来的：代理不生效、carbon 思考到假死、5 个子代理并发瞬间 429、`NO_PROXY` 里一个 `::1` 搞崩 Python 网关……每一条结论都流过血，不是文档搬运。

## 🎯 什么时候用

- 用户要在 agent 里**接入/配置 Gemini**（给 API key、选模型、选 agent 平台）
- Gemini **跑不起来 / 不稳定**：超时、转圈假死、空回复、断流、自动被切回别的模型
- 报 **`429 RESOURCE_EXHAUSTED`**、`quota exceeded`、`Please retry in Ns`，或子代理批量失败
- 要配**代理**（系统代理不生效、TUN 疑问、NO_PROXY 坑）
- 要调 **streamIdleTimeoutMs / retryPolicy / maxTokens**，或要定**子代理并发数**

不适用：Google AI Studio 网页版本身的问题；非 Gemini 模型的路由。

---

## 🧭 总流程（四阶段）

```
① 问诊收集  →  ② 落地配置  →  ③ 调参（超时/重试）  →  ④ 用的时候守并发
 (多轮对话)     (备份→改→验证)      (多轮问偏好)           (429 防护)
```

**铁律（每次都遵守）：**

1. **多轮对话收集，不要一次问完，更不要假设**。用 `ask_user_question`（或等价提问工具）一轮一个主题；用户没答的不许编。
2. **改任何配置文件前先备份**（`xxx.bak-YYYYMMDD`）。
3. **永不自动消耗用户的一次性资源**：不点 reset、不升套餐、不花余额，哪怕报错也不行——必须先问。
4. **密钥只进该进的地方**：优先宿主的密钥存储/环境变量/`.env`，**绝不**写进会被 git 跟踪的文件，绝不回显完整 key。
5. 改完告知用户**哪些需要重启才生效**（DSH 的 yml 只在启动时读）。
6. 平台**没有把握的配置不要编**：腾讯 CodeBuddy（codebuddy.cn）这类闭源宿主，只写"以官方设置面板为准"，让用户截图确认，不要凭空给路径。

---

## 阶段 ① 多轮问诊

按下面顺序，一轮一个主题，把答案记到工作笔记。**问题原文和各平台选项见 [references/in-take-questions.md](references/in-take-questions.md)。**

1. **用哪个 agent 宿主？**（DSH / Claude Code / Codex / CodeBuddy / OpenAI 兼容通用客户端 / 多个）
2. **Key 类型？** AI Studio key（`AIza...`）还是 OAuth/第三方网关签发（如 `AQ.Ab8...`）？Key 从哪来、额度档位（Tier）知道吗？
3. **模型偏好？** 强推理（carbon/pro，慢）还是性价比（flash，快）？主力干活还是备用？
4. **网络环境？** 在中国大陆吗？现在用什么代理软件、本地端口多少（如 Veee/Clash/v2rayN 的 7890/混合端口）？系统代理能上 Google 吗？
5. **使用形态？** 会不会开多个并行子代理 / workflow？上下文大概多大（整仓阅读 vs 小改）？
6. **稳定性偏好？** 能接受单轮等多久？失败想自动重试几次（重试 = 重新花 token）？

> 问诊后先判断：这是**网络问题、配额问题、还是超时参数问题**——三者症状像，但药完全不同。参考 [references/troubleshooting.md](references/troubleshooting.md) 的症状对照表。

---

## 阶段 ② 落地配置

### A. 先修网络（中国大陆几乎都是这一步）

**核心事实（DSH 实测）：很多 agent 的 HTTP 层只认进程环境变量 `HTTP_PROXY/HTTPS_PROXY`，不读 Windows 系统代理 / 注册表。** 浏览器能上 Google ≠ agent 能上。

- 验证直连与代理：跑 `scripts/check-gemini.sh`（或 Windows 下的 PowerShell 版命令），它会分别测直连和走代理。
- 永久方案（用户偏好"不另点脚本、照旧启动"时）：把代理写进**用户级环境变量**，开机自启代理软件即可对所有新进程透明生效。
  - Windows：`scripts/setup-proxy-windows.ps1`（HKCU `Environment` + `WM_SETTINGCHANGE` 广播）。
  - macOS/Linux：`scripts/setup-proxy-unix.sh`（写入 shell rc）。
- **⚠️ NO_PROXY 致命坑（Python httpx）**：环回只写 `localhost,127.0.0.1`，**绝对不要放裸 IPv6 字面量 `::1`**。httpx/rfc3986 会把 `::1` 解析成坏端口（`Invalid port: ':1]'`），导致用 httpx 的本地网关**启动即崩**；而 curl/Node/undici 容忍它。本地/国内要直连的域名也一并放 NO_PROXY。

**关于 TUN（用户常问）：**
- TUN **不会让模型本身更快**。延迟 = 本地转发（~1ms，可忽略）+ 代理线路 + **Gemini 自己的思考/prefill 时间**（carbon 实测 TTFB 可达 40s+，单轮 224s）。
- TUN 的价值是"不依赖应用读不读代理环境变量，整机透明"。如果已经把环境变量永久化，就**没必要**为了 Gemini 专门开 TUN。
- **v2rayN 6.x** 用 sing-box/xray 内核，支持 TUN（需管理员 + wintun.dll）；Clash Verge/mihomo、Veee 等也有 TUN/增强模式。开了 TUN 就不要同时再依赖 HTTP_PROXY，二选一即可。

### B. 配置各宿主

各宿主的**确切文件路径、字段、配置片段**见对应参考页，配置前先 `cat`/读取确认实际版本，不要照抄旧字段名：

| 宿主 | 参考页 | Gemini 接入方式 |
| --- | --- | --- |
| **DeepSeek Harness (DSH)** | [references/platform-deepseek-harness.md](references/platform-deepseek-harness.md) | `cordis.patch.yml` 加 provider + 模型行（openai-completions 指向 `generativelanguage.googleapis.com/v1beta/openai`），key 走 `apiKeyEnv` |
| **Codex / 通用 OpenAI 兼容** | [references/platform-openai-compatible.md](references/platform-openai-compatible.md) | `config.toml` / 任何能填 `base_url + api_key + model` 的客户端 |
| **CodeBuddy（腾讯云代码助手）** | [references/platform-codebuddy.md](references/platform-codebuddy.md) | ⚠️ 闭源、按账号供模型，**能否自带 Gemini key 以官方设置面板为准**，勿臆造字段 |
| **Claude Code / 其他 agent** | [references/platform-openai-compatible.md](references/platform-openai-compatible.md) | 经 OpenAI 兼容层 / 网关（Vertex、第三方网关或自建代理） |

### C. 配置后验证

1. 跑 `scripts/check-gemini.sh`：直连应超时（大陆）、走代理应拿到非 5xx（401/404 在无 key 探测时也算"网络通"）。
2. 在宿主里发一句最小请求（"说一个字"），确认非流式 200。
3. 再发一个需要思考的问题，确认流式有 delta、不断流。
4. 告诉用户：**完全退出宿主进程再重启**，yml 类配置才生效。

---

## 阶段 ③ 调参：超时与重试（多轮问偏好）

配置能通之后，再问用户使用偏好（一轮一个）：**单轮最长愿意等多久？失败重试几次？** 然后改对应字段。DSH 的完整字段、取值范围、推荐档位见平台页。

实测出来的**因果链**（务必讲给用户）：

- carbon 这类**重思考模型 + 大上下文**，首 token 可能 >5 分钟。默认 `streamIdleTimeoutMs=300000`（5 分钟）会在 prefill 阶段误判 `TIMEOUT`。
- 默认 `maxRetries=5`、退避上限只有 ~10s：超时后会**把整份大上下文原样重打**，连环重试 5×5 分钟 → 表现为"假死 30 分钟到 1 小时，最后自动切回别的模型"。
- **修法**：google provider 单独放大 idle timeout（实测定稿 900000ms / 15 分钟）、重试降到 3 次（退避 1s→30s）；**只挂在 google provider 下，其他 provider 保持出厂**。
- `maxTokens` 要显式给（如 32768）：太小（如 200）会在长回答时 `IncompleteRead` 断流；不写则吃宿主默认值（DSH 默认 128000，一般没问题，但显式更稳）。

> 字段只作用于"读不读得到"——它治不了配额 429。429 要靠阶段④。

---

## 阶段 ④ 用 Gemini 时守并发，防 429 ⚠️

**429 不是网络故障，重试只能等、不能硬冲。** 子代理批量死亡的真实事故根因：

```
5 个 carbon 子代理同一秒启动
  × 每个都整文件读源码（单请求 30–60 万 input tokens）
  × 失败重试整份重发（放大因子）
= 一分钟内冲破 Tier 1 的 200 万 input tokens/分钟 → 全部 RESOURCE_EXHAUSTED
```

**能不能"改个配置"消除 429？——不能根除，只能抬高天花板 + 控制流量：**

| 手段 | 性质 | 说明 |
| --- | --- | --- |
| 升级 AI Studio 计费 Tier | 抬高天花板 | 免费层速率最低；付费 Tier 越高 RPM/TPM 上限越高（**需用户明确同意，涉及账单，绝不自动操作**） |
| Prompt Caching | 降重复输入 | 大上下文重复部分命中缓存，减少计费输入（各模型支持情况以官方为准） |
| **控制并发（本 skill 的主手段）** | 控制流量 | 见下，零成本、立刻生效 |
| 缩小单请求 | 控制流量 | grep 定位 + 小窗口 read，别整文件灌；单请求压到 ~10 万 input token 内 |
| 串行/分批 + 错峰 | 控制流量 | 多子代理分批起，间隔 ≥ Google 提示的 retryDelay |

**召唤本 skill 时，对 agent 自己的硬性并发约束：**

1. 同一个 Google key 下，**Gemini 子代理默认最多 2 个并行**；Tier 不明或免费层时**串行（并发=1）**。
2. 需要 3 个以上并行子代理时：把**批量并行审计/重活交给不限这种输入 TPM 的模型**（如国内网关模型），Gemini 只做少量、需要强推理的汇总判断。
3. 起子代理前先用 `scripts/quota-calc.py` 估算：`Σ(每请求输入token) × 重试放大(按1.5) ÷ 并发窗口(60s)`，确保低于已知 TPM 的 **70%**（留余量给重试和突发）。
4. 已经撞 429：**读错误里的 `Please retry in Ns`，就等够 N 秒**；退避窗口（DSH 默认 maxDelay 10s）小于 Google 要求（实测 40–47s）时，手动等够，别让它空转重试把配额继续打爆。
5. 正在跑的子代理陷入 `TIMEOUT→retry→retry-started` 环且持续刷调用时，停掉它们（重启宿主最干净），否则它们会持续消耗配额。

配额维度、计算器、各 Tier 去哪里查：[references/rate-limits.md](references/rate-limits.md)。

---

## 🩺 排障速查（完整版见 troubleshooting 参考页）

| 症状 | 大概率根因 | 第一步动作 |
| --- | --- | --- |
| 一直转圈/假死最后切模型 | idle timeout < carbon prefill，连环重试 | 看 usage ledger 有没有大量 0 输出调用；放大 streamIdleTimeoutMs |
| `429 RESOURCE_EXHAUSTED` | 并发×大上下文冲爆 TPM | 降并发、等 `retryDelay`，别硬重试 |
| 浏览器能上 Google、agent 不行 | agent 不读系统代理 | 永久化 `HTTPS_PROXY` 环境变量 |
| `httpx.InvalidURL: Invalid port ':1]'` / 本地网关卡死 | NO_PROXY 里有裸 `::1` | 从 NO_PROXY 删掉 `::1`，只留 localhost,127.0.0.1 |
| 空回复 / `IncompleteRead` | maxTokens 太小或被截断 | 显式设 maxTokens（如 32768） |
| 直连报 WinError 10060 / connect timeout | 大陆直连 Google 被墙 | 走代理 |
| 重启后配置"没生效" | yml 仅启动时读取 | 完全退出宿主进程再启动 |

判障数据在哪：DSH 用量账本 `~/.dsh/dsh-usage/usage-ledger.json`（看某天某模型 calls / inputTokens / outputTokens——**请求到了但输出≈0** 是超时/配额的典型信号）；子代理会话存档 `~/.dsh/sessions/<workspace>/<subagent-id>/session.v4.jsonl.zstd`（看 `turn/end` 的 error 和 `assistant/attempt` 的 finish reason）。

---

## 📂 参考与脚本（按需加载，别一次全读）

- [references/in-take-questions.md](references/in-take-questions.md) — 四阶段多轮问卷原文
- [references/platform-deepseek-harness.md](references/platform-deepseek-harness.md) — DSH 配置全细节
- [references/platform-openai-compatible.md](references/platform-openai-compatible.md) — Codex/通用/Claude Code
- [references/platform-codebuddy.md](references/platform-codebuddy.md) — 腾讯 CodeBuddy（注意事项）
- [references/rate-limits.md](references/rate-limits.md) — 配额维度 + 并发计算
- [references/troubleshooting.md](references/troubleshooting.md) — 完整排障手册（含真实事故时间线）
- `scripts/setup-proxy-windows.ps1` / `setup-proxy-unix.sh` — 永久化代理
- `scripts/check-gemini.sh` — 直连/代理连通性体检
- `scripts/quota-calc.py` — 并发×上下文的 429 风险估算

## ⚠️ 常见错误

- ❓ 拿到"配不上"就猜字段名 → ✅ 先读实际配置文件/官方面板，版本不同字段会变。
- 🔁 把 429 当网络问题疯狂重试 → ✅ 429 要等 `retryDelay` + 降并发。
- 🌐 只设系统代理就以为 agent 能上 → ✅ agent 常只认环境变量。
- 🧨 NO_PROXY 写 `::1` → ✅ 只写 localhost,127.0.0.1。
- 🔧 改完 yml 不重启 → ✅ 完全退出宿主再启动。
- 💸 顺手帮用户点 reset/升级 → ✅ 一次性/计费资源必须先征得同意。
