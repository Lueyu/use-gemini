<div align="center">

# 💎 use-gemini

### 让 Google Gemini 在你的 AI 编程助手里，**真正稳定地跑起来**

*DeepSeek Harness · Codex · Claude Code · CodeBuddy · 任意 OpenAI 兼容客户端*

[![License: MIT](https://img.shields.io/badge/License-MIT-42b883?style=for-the-badge)](LICENSE)
[![Skill](https://img.shields.io/badge/Agent%20Skill-SKILL.md-6c5ce7?style=for-the-badge)](skills/use-gemini/SKILL.md)
[![Platform: Windows / macOS / Linux](https://img.shields.io/badge/Platform-Win%20%7C%20macOS%20%7C%20Linux-0984e3?style=for-the-badge)](#-支持的平台)
[![PRs Welcome](https://img.shields.io/badge/PRs-welcome-fd79a8?style=for-the-badge)](CONTRIBUTING.md)

**接入配置 · 代理排障 · 超时重试调优 · 429 并发限流** —— 一个 Skill 全包

</div>

---

## 😵 你是不是也经历过这些？

> "浏览器明明能打开 Google，为什么我的 agent 一直转圈？"
>
> "Gemini carbon 想了 40 秒……5 分钟……1 小时，最后悄悄切回了别的模型 😭"
>
> "我开了 5 个子代理并行读代码，下一秒**全军覆没**，全是 `429 RESOURCE_EXHAUSTED`。"
>
> "配了个代理，结果顺手把自己 Codex 的本地网关搞崩了：`Invalid port: ':1]'`？？？"

这些不是玄学，每一个都有**确定的根因**，而这个 Skill 就是从这些真实事故里一天天长出来的 —— 不是官方文档的搬运工。

## ✨ 它能帮你做什么

| 🔧 能力 | 解决的问题 |
| --- | --- |
| 🗣️ **多轮对话式接入** | 一步步问你：用哪个 agent、Key 类型、模型偏好（强推理 or 高性价比），不假设、不瞎填 |
| 🌐 **代理自动落地** | 诊断"系统代理开了但 agent 不认"，做成**系统级永久生效** —— 照常点图标启动，不用额外脚本 |
| ⏱️ **超时 & 重试调优** | 讲清"假死 1 小时"的完整因果链，只给 Google 单独放宽（15 分钟 / 3 次重试），其他模型不动 |
| 🚦 **429 并发护栏** | 告诉你"改配置能不能根治限流"的真实答案；默认 Gemini 子代理 ≤2 并发，附配额风险计算器 |
| 🩺 **体检 & 排障手册** | 一键连通性体检脚本 + 12 种症状对照表 + 真实事故时间线 |
| 🧩 **多平台覆盖** | DSH、Codex、Claude Code、腾讯 CodeBuddy（含闭源产品的避坑说明）、通用 OpenAI 兼容客户端 |

## 🚀 30 秒安装

```bash
git clone https://github.com/Lueyu/use-gemini.git
cd use-gemini
bash install.sh              # 自动探测 ~/.agents/skills 或 ~/.claude/skills（也可 chmod +x 后 ./install.sh）
# Windows PowerShell 用户：
# powershell -ExecutionPolicy Bypass -File install.ps1
```

然后**重启你的 agent**，对它说：

> "帮我在 DSH 里配置 Gemini，我在中国大陆"

Agent 会自动加载本 Skill，开始一轮轮问诊 → 配置 → 验证 → 调参。

<details>
<summary>📦 手动安装（点我展开）</summary>

把 `skills/use-gemini/` 整个目录复制到你的 skills 目录即可：

- **DeepSeek Harness / Codex / 通用**：`~/.agents/skills/use-gemini/`
- **Claude Code**：`~/.claude/skills/use-gemini/`

</details>

## 🧭 工作流程（四阶段）

```mermaid
flowchart LR
    A["① 多轮问诊<br/>宿主/Key/模型/网络"] --> B["② 落地配置<br/>备份→改→验证"]
    B --> C["③ 调参<br/>超时/重试/maxTokens"]
    C --> D["④ 使用护栏<br/>限并发，防 429"]
    D -.撞墙了.-> E["🩺 排障手册<br/>症状对照表"]
    E --> D
```

**贯穿全程的铁律：**

1. 🗣️ 多轮收集信息，一轮一个主题，绝不替用户猜
2. 💾 改配置前先备份（`xxx.bak-YYYYMMDD`）
3. 🔒 永不自动消耗 reset / 升套餐等一次性或计费资源
4. 🤫 API Key 只进密钥存储/环境变量，绝不入库、绝不回显
5. 🔁 改完明确告知：哪些配置需要**完全重启**才生效

## 📂 里面有什么

```
skills/use-gemini/
├── SKILL.md                              # 主文档（Agent 激活时加载）
├── references/
│   ├── in-take-questions.md              # 🗣️ 四阶段多轮问卷原文
│   ├── platform-deepseek-harness.md      # 🛠 DSH 配置全细节（实测）
│   ├── platform-openai-compatible.md     # 🔌 Codex/Claude Code/通用客户端
│   ├── platform-codebuddy.md             # ⚠️ 腾讯 CodeBuddy 避坑
│   ├── rate-limits.md                    # 📊 配额机制 + 并发安全速算
│   └── troubleshooting.md                # 🩺 完整排障手册 + 事故时间线
└── scripts/
    ├── check-gemini.sh                   # 🔎 直连/代理连通性体检
    ├── quota-calc.py                     # 🧮 并发×上下文的 429 风险计算器
    ├── setup-proxy-windows.ps1           # 🪟 Windows 永久化代理（HKCU）
    └── setup-proxy-unix.sh               # 🐧 macOS/Linux 永久化代理（rc 管理块）
```

## 🧮 先算一笔账，再开子代理

Google AI Studio 的限流维度里，agent 场景最容易撞的是 **input tokens / 分钟（TPM）**，而且**同一 Key 的所有子代理共享一个桶**，重试还会把整份大上下文重发：

```bash
# 真实事故复盘：5 个 carbon 子代理 × 50 万输入 × 重试放大 1.5 = 375 万/分钟
$ python skills/use-gemini/scripts/quota-calc.py --tpm 2000000 -c 5 -i 500000
  estimated input burn : 3,750,000 tokens/min
  utilization          : 188%
  ❌ WILL 429

# 推荐姿势：2 并发 × 10 万输入
$ python skills/use-gemini/scripts/quota-calc.py --tpm 2000000 -c 2 -i 100000
  utilization          : 15%
  ✅ looks safe
```

> 💡 **"能不能改个配置根治 429？"** —— 不能根除。升 Tier 只是抬高天花板，真正零成本且立刻有效的是**控制并发 + 缩小单请求 + 批量重活分流给别的模型**。详见 [rate-limits.md](skills/use-gemini/references/rate-limits.md)。

## 🩺 排障速查（节选）

| 症状 | 根因 | 药方 |
| --- | --- | --- |
| 转圈假死几十分钟后自动切模型 | idle 超时 < carbon 思考时间，连环重试重发整份上下文 | google provider `streamIdleTimeoutMs: 900000`、`maxRetries: 3` |
| `429 RESOURCE_EXHAUSTED` | 并发 × 大上下文冲爆共享 TPM | 停火、等够 `retryDelay`、降到 ≤2 并发 |
| 浏览器能上 Google，agent 不行 | agent 只认 `HTTP(S)_PROXY` 环境变量 | 永久化环境变量（脚本已备好） |
| `httpx.InvalidURL: Invalid port: ':1]'` | `NO_PROXY` 里写了裸 `::1` | 只保留 `localhost,127.0.0.1` |
| 长回答中途断流 / `IncompleteRead` | maxTokens 太小 | 显式设 32768 |

完整 12 条 + 真实事故时间线见 [troubleshooting.md](skills/use-gemini/references/troubleshooting.md)。

## 🧩 支持的平台

| 平台 | 接入方式 | 说明 |
| --- | --- | --- |
| 🛠 **DeepSeek Harness** | `cordis.patch.yml` provider 配置 | 本 Skill 的主要实测平台，字段/账本/存档路径齐全 |
| 🤖 **Codex CLI** | `~/.codex/config.toml` / 本地网关 | 含本地统一网关的环境变量避坑 |
| 🟣 **Claude Code** | OpenAI 兼容层 / 网关 | 以宿主版本支持的自定义模型入口为准 |
| 🐧 **腾讯云 CodeBuddy** | 官方模型面板 | ⚠️ 闭源按账号供模型，**能否自带 Key 以官方面板为准**，Skill 不臆造字段 |
| 🧪 **通用客户端** | Base URL + Key + Model | Cherry Studio / ChatBox / LobeChat / 自研 SDK 均可 |

## ❓ FAQ

**Q1：TUN 模式会让 Gemini 更快吗？**
不会。模型延迟 = 本地转发（~1ms，可忽略）+ 代理线路 + **Gemini 自己的思考时间**（carbon 实测 TTFB 42.6s、单轮 224s）。环境变量永久化后没必要专门为它开 TUN；v2rayN 6.x / Clash Verge 等也确实支持 TUN（需管理员 + wintun）。

**Q2：为什么 NO_PROXY 不能写 `::1`？**
curl / Node / undici 容忍它，但 Python 的 httpx（rfc3986）会把 `::1` 解析成坏端口，导致任何用 httpx 的本地服务**启动即崩**。环回写 `localhost,127.0.0.1` 就够了。

**Q3：改完配置怎么还不生效？**
DSH 的 yml 只在启动时读取；已运行的程序（甚至旧 explorer 派生的进程）持有旧环境块。**完全退出 agent 再启动**，必要时注销重登。

**Q4：免费层能开几个 Gemini 子代理？**
不知道账户 Tier 时默认 **1 个（串行）**；已知 Tier 1 且单请求 ≤10 万 token 时可 ≤2 个。大批量并行审计请交给没有这种输入 TPM 墙的模型。

## 🤝 参与贡献

欢迎 PR！特别欢迎：更多 agent 平台的实测配置、新模型的配额数据、新的事故案例。提交前请确认配置片段来自**真实机器验证**，不要臆造字段。

## 📜 License

[MIT](LICENSE) © 2026 Lueyu

<div align="center">

⭐ 如果这个 Skill 帮你省下了一个下午的排查时间，给个 Star 吧 ⭐

</div>
